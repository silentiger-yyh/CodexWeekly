param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'bin'),
    [switch]$Test,
    [switch]$Package,
    [switch]$Force,
    [switch]$VerifyChanged,
    [switch]$Run
)
$ErrorActionPreference = 'Stop'
if ($IsMacOS) {
    $options = @('--build','--output',$ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath($OutputDirectory))
    if ($Test -or $VerifyChanged) { $options += '--test' }
    if ($Force) { $options += '--force' }
    if ($Package) { $options += '--package' }
    if ($Run) { $options += '--run' }
    & /bin/sh (Join-Path $PSScriptRoot 'start.command') @options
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
$build = New-Item -ItemType Directory -Force -Path (Join-Path $PSScriptRoot 'obj')
$dest = New-Item -ItemType Directory -Force -Path $OutputDirectory
$icon = Join-Path $build.FullName 'weekly.ico'
$helper = Join-Path $build.FullName 'IconBuilder.exe'
$exe = Join-Path $dest.FullName 'CodexWeekly.exe'
$tests = Join-Path $build.FullName 'Tests.exe'
$packagePath = Join-Path $dest.FullName 'CodexWeekly-Source.zip'
$cachePath = Join-Path $build.FullName 'build-cache.json'
# Match the Mac build's Themes/*/* convention. Use forward slashes in
# archive entry names so source packages also unpack correctly on macOS.
function Get-ThemeSources([string]$extension) {
    $root = Join-Path $PSScriptRoot 'Themes'
    foreach ($folder in (Get-ChildItem -LiteralPath $root -Directory | Sort-Object Name)) {
        foreach ($source in (Get-ChildItem -LiteralPath $folder.FullName -File -Filter "*.$extension" | Sort-Object Name)) {
            "Themes/$($folder.Name)/$($source.Name)"
        }
    }
}

$sources = 'Quota.cs','Sources.cs','LiquidOrb.cs','Card.cs','EdgeDock.cs','Monitor.cs','Widget.cs',
           'OrbArt.cs','OrbThemes.cs','ThemeMenu.cs','DesktopFrame.cs','BallWindow.cs','PanelWindow.cs'
$sources += @(Get-ThemeSources 'cs')
$resources = 'Card.xaml','app.manifest'
$testFiles = 'Tests.cs','BallTests.cs'
$files = $sources + $resources + $testFiles + @('IconBuilder.cs','build.ps1')
if ($Package) {
    $files += 'README.md','themes.png','publish.ps1','start.cmd','start.command',
              'MacInfo.plist','MacQuota.swift','MacOrb.swift','MacThemes.swift','MacCard.swift','MacWidget.swift','MacChecks.swift','OrbRenderer.cpp','OrbRenderer.h'
    $files += 'Themes/README.md'
    $files += @(Get-ThemeSources 'swift')
    foreach ($extra in '.gitignore','.gitattributes') {
        if ([IO.File]::Exists((Join-Path $PSScriptRoot $extra))) { $files += $extra }
    }
}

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
                [void][IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip,(Join-Path $PSScriptRoot $name),$name)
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
Push-Location -LiteralPath $PSScriptRoot
try {
    $cache = @{}
    if (!$Force -and [IO.File]::Exists($cachePath)) {
        try {
            $saved = [IO.File]::ReadAllText($cachePath) | ConvertFrom-Json -ErrorAction Stop
            foreach ($field in $saved.PSObject.Properties) { $cache[$field.Name] = $field.Value }
        } catch { $cache = @{} }
    }
    $hashes = @{}
    foreach ($file in $files) { $hashes[$file] = Get-Digest (Join-Path $PSScriptRoot $file) }
    $hashes.compiler = (Get-Item -LiteralPath $compiler).LastWriteTimeUtc.Ticks
    $base = 'compiler','build.ps1'
    $appInputs = $base + $sources + $resources
    $widgetKey = Get-Key ($appInputs + 'IconBuilder.cs')
    $testKey = Get-Key ($appInputs + $testFiles)
    $iconKey = Get-Key ($base + 'IconBuilder.cs')
    $built = @()

    # The tests use a separate entry point. Run them while compiling the widget and packing sources.
    if ($Test -or $VerifyChanged) {
        if (!(Test-Current 'tests' $testKey $tests)) {
            & $compiler @common /target:exe "/out:$tests" /main:Tests /define:VERIFY /win32manifest:app.manifest /resource:Card.xaml,Card.xaml @sources @testFiles
            if ($LASTEXITCODE -ne 0) { throw 'Test compilation failed.' }
            Save-Target 'tests' $testKey $tests
            $built += 'tests'
        }
        if ($Test -or $cache.passed -ne $cache.tests.digest -or !(Test-Current 'widget' $widgetKey $exe)) {
            $info = [Diagnostics.ProcessStartInfo]::new($tests,('"'+$build.FullName+'"'))
            $info.WorkingDirectory = $PSScriptRoot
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
        & $compiler @common /target:exe "/out:$helper" IconBuilder.cs
        if ($LASTEXITCODE -ne 0) { throw 'Could not build icon renderer.' }
        & $helper $icon
        if ($LASTEXITCODE -ne 0) { throw 'Could not render icon.' }
        Save-Target 'icon' $iconKey $icon
        $built += 'icon'
    }
    if (!(Test-Current 'widget' $widgetKey $exe)) {
        & $compiler @common /target:winexe "/out:$exe" "/win32icon:$icon" /win32manifest:app.manifest /resource:Card.xaml,Card.xaml @sources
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
        $cache.passed = $cache.tests.digest
    }
    if ($built.Count -or $runner) {
        foreach ($file in $files) {
            if ($hashes[$file] -ne (Get-Digest (Join-Path $PSScriptRoot $file))) { throw "Source changed during build: $file" }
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
