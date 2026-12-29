param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot '../../bin'),
    [switch]$Test,
    [switch]$Package,
    [switch]$Force,
    [switch]$VerifyChanged,
    [switch]$Run
)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
if ($IsMacOS) {
    $options = @('--build','--output',$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory))
    if ($Test -or $VerifyChanged) { $options += '--test' }
    if ($Force) { $options += '--force' }
    if ($Package) { $options += '--package' }
    if ($Run) { $options += '--run' }
    & /bin/sh (Join-Path $root 'start.command') @options
    if ($LASTEXITCODE -ne 0) { throw 'macOS build failed.' }
    return
}
if ($env:OS -ne 'Windows_NT') { throw 'CodexWeekly supports Windows and macOS.' }
$framework = Join-Path $env:WINDIR 'Microsoft.NET\Framework64\v4.0.30319'
$compiler = Join-Path $framework 'csc.exe'
if (-not (Test-Path -LiteralPath $compiler)) { throw 'Requires .NET Framework 4.8 on 64-bit Windows.' }
$common = @('/nologo','/codepage:65001','/optimize+','/platform:anycpu','/warn:4',
            '/reference:System.Xaml.dll','/reference:System.Windows.Forms.dll',
            '/reference:System.Drawing.dll','/reference:System.Web.Extensions.dll')
foreach ($lib in 'PresentationCore','PresentationFramework','WindowsBase') {
    $common += "/reference:$framework\WPF\$lib.dll"
}
$build = New-Item -ItemType Directory -Force -Path (Join-Path $root 'obj')
$dest = New-Item -ItemType Directory -Force -Path $OutputDirectory
$icon = Join-Path $build.FullName 'weekly.ico'
$helper = Join-Path $build.FullName 'IconBuilder.exe'
$exe = Join-Path $dest.FullName 'CodexWeekly.exe'
$tests = Join-Path $build.FullName 'Tests.exe'
$packagePath = Join-Path $dest.FullName 'CodexWeekly-Source.zip'
$cachePath = Join-Path $build.FullName 'build-cache.json'
. (Join-Path $PSScriptRoot 'inputs.ps1')

$sources = @(Get-WeeklySources $root @('src/Windows', 'themes') @('.cs'))
$testFiles = @(Get-WeeklySources $root @('tests/Windows', 'tests/Performance') @('.cs'))
$resources = 'src/Windows/Views/Card.xaml','src/Windows/App/app.manifest'
$thumbnails = @(Get-WeeklySources $root @('assets/previews/ThemeIcons') @('.png'))
$materials = @(Get-WeeklySources $root @('themes', 'src/Windows/Rendering') @('.inc', '.hlsl'))
$materialBuilder = 'scripts/build/MaterialCompiler.cs'
$resources += $thumbnails + $materials + @($materialBuilder)
$fixtures = @(Get-WeeklySources $root @('tests/Fixtures') @('.json'))
$base = 'build.ps1','scripts/build/windows.ps1','scripts/build/inputs.ps1'
$iconBuilder = 'scripts/build/IconBuilder.cs'
$iconArtwork = 'assets/icon/CodexWeekly.png'
$iconSource = @($iconBuilder, $iconArtwork)
$catalog = 'scripts/generate/catalog.ps1','themes/catalog.json'
$files = $base + $sources + $resources + $testFiles + $fixtures + $catalog + $iconSource
if ($Package) { $files = @(Get-WeeklyPackageFiles $root) }

function Get-Digest([string]$path) {
    if ([IO.File]::Exists($path)) {
        return [BitConverter]::ToString($sha.ComputeHash([IO.File]::ReadAllBytes($path)))
    }
}
function Get-Key([string[]]$names) {
    $parts = foreach ($name in $names) { $name + '=' + $hashes[$name] }
    return [BitConverter]::ToString($sha.ComputeHash([Text.Encoding]::UTF8.GetBytes(($parts -join '|'))))
}
function Test-Current($name,$key,$path) {
    $record = $cache[$name]
    return (!$Force -and $record.key -eq $key -and $record.digest -and $record.digest -eq (Get-Digest $path))
}
function Save-Target($name,$key,$path) {
    $cache[$name] = @{key=$key; digest=(Get-Digest $path)}
}
function New-SourceArchive {
    Add-Type -AssemblyName System.IO.Compression,System.IO.Compression.FileSystem
    $temp = $packagePath + '.tmp'
    $stream = [IO.File]::Create($temp)
    try {
        $zip = [IO.Compression.ZipArchive]::new($stream,[IO.Compression.ZipArchiveMode]::Create)
        try {
            foreach ($name in $files) {
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $root $name),$name)
            }
        } finally { $zip.Dispose() }
    } finally { $stream.Dispose() }
    $zip = [IO.Compression.ZipFile]::OpenRead($temp)
    try {
        foreach ($name in $files) {
            $entry = $zip.GetEntry($name).Open()
            try {
                if ([BitConverter]::ToString($sha.ComputeHash($entry)) -ne $hashes[$name]) { throw "Archive mismatch: $name" }
            } finally { $entry.Dispose() }
        }
    } finally { $zip.Dispose() }
    Move-Item -LiteralPath $temp -Destination $packagePath -Force
}

$sha = [Security.Cryptography.SHA256]::Create()
$runner = $null
$lock = [IO.File]::Open((Join-Path $build.FullName 'build.lock'),'OpenOrCreate','ReadWrite','None')
Push-Location -LiteralPath $root
try {
    $cache = @{}
    if (!$Force -and [IO.File]::Exists($cachePath)) {
        try {
            $saved = [IO.File]::ReadAllText($cachePath) | ConvertFrom-Json -ErrorAction Stop
            foreach ($field in $saved.PSObject.Properties) { $cache[$field.Name] = $field.Value }
        } catch { $cache = @{} }
    }
    $hashes = @{}
    foreach ($file in $files) {
        $hashes[$file] = Get-Digest (Join-Path $root $file)
        if (!$hashes[$file]) { throw "Missing input: $file" }
    }
    $hashes.compiler = (Get-Item -LiteralPath $compiler).LastWriteTimeUtc.Ticks
    $base += 'compiler'
    $appInputs = $base + $sources + $resources + $catalog
    $widgetKey = Get-Key ($appInputs + $iconSource)
    $testKey = Get-Key ($appInputs + $testFiles + $fixtures)
    $iconKey = Get-Key ($base + $iconSource)
    $built = @()
    $generated = Join-Path $build.FullName 'ThemeCatalog.cs'
    & ./scripts/generate/catalog.ps1 -CatalogPath (Join-Path $root 'themes/catalog.json') -OutputPath $generated
    # The .NET Framework compiler needs Windows separators for source paths.
    # Keep the repository paths unchanged for cache keys and ZIP entries.
    $compilerSources = ($sources -replace '/', '\') + $generated
    $compilerTests = $testFiles -replace '/', '\'
    $compilerIcon = $iconBuilder.Replace('/', '\')
    $appResources = '/win32manifest:src\Windows\App\app.manifest','/resource:src\Windows\Views\Card.xaml,Card.xaml'

    foreach ($image in $thumbnails) {
        $name = [IO.Path]::GetFileName($image)
        $appResources += "/resource:$($image.Replace('/', '\')),ThemeIcons.$name"
    }
    $artDir = Join-Path $build.FullName 'Materials'
    $artTool = Join-Path $build.FullName 'MaterialCompiler.exe'
    $artKey = Get-Key ($base + $materials + $catalog + @($materialBuilder))
    $ids = @((Get-Content -LiteralPath 'themes/catalog.json' -Raw -Encoding UTF8 |
              ConvertFrom-Json).sections | ForEach-Object { $_.themes } | ForEach-Object { $_.id })
    $changed = @($ids | Where-Object {
        !(Test-Current "material-$_" $artKey (Join-Path $artDir "$_.bin"))
    })
    if ($changed.Count) {
        $builderSource = $materialBuilder.Replace('/', '\')
        & $compiler /nologo /optimize+ /target:exe "/out:$artTool" $builderSource
        if ($LASTEXITCODE -ne 0) { throw 'Could not build material compiler.' }
        & $artTool $artDir @changed
        if ($LASTEXITCODE -ne 0) { throw 'Could not prepare material shaders.' }
        foreach ($id in $changed) { Save-Target "material-$id" $artKey (Join-Path $artDir "$id.bin") }
    }
    foreach ($id in $ids) {
        $path = Join-Path $artDir "$id.bin"
        $appResources += "/resource:$path,Materials.$id.bin"
    }

    # The tests use a separate entry point. Run them while compiling the widget and packing sources.
    if ($Test -or $VerifyChanged) {
        if (!(Test-Current 'tests' $testKey $tests)) {
            & $compiler @common /target:exe "/out:$tests" /main:Tests /define:VERIFY @appResources @compilerSources @compilerTests
            if ($LASTEXITCODE -ne 0) { throw 'Test compilation failed.' }
            Save-Target 'tests' $testKey $tests
            $built += 'tests'
        }
        if ($Test -or $cache.passed -ne $testKey -or !(Test-Current 'widget' $widgetKey $exe)) {
            $info = [Diagnostics.ProcessStartInfo]::new($tests,('"'+$build.FullName+'"'))
            $info.WorkingDirectory = $root
            $info.UseShellExecute = $false
            $info.CreateNoWindow = $true
            $info.RedirectStandardOutput = $true
            $info.RedirectStandardError = $true
            $runner = [Diagnostics.Process]::Start($info)
            $stdout = $runner.StandardOutput.ReadToEndAsync()
            $stderr = $runner.StandardError.ReadToEndAsync()
        }
    }
    if (!(Test-Current 'icon' $iconKey $icon)) {
        & $compiler @common /target:exe "/out:$helper" $compilerIcon
        if ($LASTEXITCODE -ne 0) { throw 'Could not build icon renderer.' }
        & $helper $icon $iconArtwork
        if ($LASTEXITCODE -ne 0) { throw 'Could not render icon.' }
        Save-Target 'icon' $iconKey $icon
        $built += 'icon'
    }
    if (!(Test-Current 'widget' $widgetKey $exe)) {
        & $compiler @common /target:winexe "/out:$exe" "/win32icon:$icon" @appResources @compilerSources
        if ($LASTEXITCODE -ne 0) { throw 'Widget compilation failed.' }
        Save-Target 'widget' $widgetKey $exe
        $built += 'widget'
    }
    if ($Package) {
        $zipKey = Get-Key $files
        if (!(Test-Current 'zip' $zipKey $packagePath)) {
            New-SourceArchive
            Save-Target 'zip' $zipKey $packagePath
            $built += 'zip'
        }
    }
    if ($runner) {
        $runner.WaitForExit()
        $stdout.Result.TrimEnd() -split '\r?\n'
        if ($runner.ExitCode -ne 0) {
            $cache.Remove('passed')
            [IO.File]::WriteAllText($cachePath,($cache | ConvertTo-Json -Depth 4 -Compress))
            throw "Widget test failure: $($stderr.Result)"
        }
        $cache.passed = $testKey
    }
    if ($built.Count -or $runner) {
        foreach ($file in $files) {
            if ($hashes[$file] -ne (Get-Digest (Join-Path $root $file))) { throw "Source changed during build: $file" }
        }
        [IO.File]::WriteAllText($cachePath,($cache | ConvertTo-Json -Depth 4 -Compress))
    }
    if ($built.Count) { "Built $($built -join ', ') in $($dest.FullName)" } else { "Up to date: $exe" }
} finally {
    if ($runner) { $runner.WaitForExit(); $runner.Dispose() }
    $lock.Dispose()
    $sha.Dispose()
    Pop-Location
}
if ($Run) {
    Start-Process -FilePath $exe -WorkingDirectory $dest.FullName -WindowStyle Normal
}
