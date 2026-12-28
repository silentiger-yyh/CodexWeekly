param([Parameter(Mandatory=$true)][string]$Destination)
$ErrorActionPreference = 'Stop'
$root = [IO.Path]::GetFullPath((Join-Path $PSScriptRoot '../..'))
if ($env:OS -ne 'Windows_NT') { throw 'Windows deployment only. On macOS use sh start.command.' }
$timer = [Diagnostics.Stopwatch]::StartNew()
$folder = (Get-Item -LiteralPath $Destination).FullName
$target = Join-Path $folder 'CodexWeekly.exe'
$archive = Join-Path $folder 'CodexWeekly-Source.zip'
$bin = Join-Path $root 'bin'
$candidate = Join-Path $bin 'CodexWeekly.exe'
$sourceZip = Join-Path $bin 'CodexWeekly-Source.zip'

function Test-IdenticalFile($first,$second) {
    return ([IO.File]::Exists($second) -and (Get-FileHash -LiteralPath $first).Hash -eq (Get-FileHash -LiteralPath $second).Hash)
}
function Copy-CheckedFile($from,$to) {
    Copy-Item -LiteralPath $from -Destination $to -Force
    if (!(Test-IdenticalFile $from $to)) { throw "Copy verification failed: $to" }
}

& (Join-Path $root 'build.ps1') -Package -VerifyChanged | Where-Object { $_ -notmatch '^OK ' }
$buildMs = $timer.ElapsedMilliseconds
$readyMs = 0
if (!(Test-IdenticalFile $candidate $target)) {
    $existing = [IO.File]::Exists($target)
    $backup = Join-Path $root 'obj\previous.exe'
    if ($existing) {
        if ([Diagnostics.FileVersionInfo]::GetVersionInfo($target).ProductName -ne 'Codex Weekly') {
            throw "Unrecognized executable: $target"
        }
        Copy-CheckedFile $target $backup
    }
    $session = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $own = @(Get-Process -Name CodexWeekly -ErrorAction SilentlyContinue |
        Where-Object { $_.SessionId -eq $session -and $_.Path -eq $target })
    if ($own.Count -gt 1) { throw 'Multiple copies of the widget are running.' }

    $id = [guid]::NewGuid().ToString('N')
    $ready = [Threading.EventWaitHandle]::new($false,'ManualReset',('Local\CodexWeekly-Ready-'+$id))
    $started = $null
    try {
        foreach ($old in $own) {
            if (!$old.HasExited -and $old.Path -eq $target) {
                if (!$old.CloseMainWindow()) { Stop-Process -InputObject $old -ErrorAction Stop }
                if (!$old.WaitForExit(5000)) { throw 'Previous widget is still running.' }
            }
        }
        try {
            Copy-CheckedFile $candidate $target
            if ($own.Count) {
                $launch = [Diagnostics.Stopwatch]::StartNew()
                $started = Start-Process -FilePath $target -WorkingDirectory $folder -WindowStyle Normal -ArgumentList @('--notify-ready',$id) -PassThru
                while (!$ready.WaitOne(30)) {
                    if ($started.HasExited) { throw "Widget exited with code $($started.ExitCode)" }
                    if ($launch.ElapsedMilliseconds -gt 8000) { throw 'Widget did not signal readiness.' }
                }
                $readyMs = $launch.ElapsedMilliseconds
                "Widget ready (PID $($started.Id))"
            }
        } catch {
            if ($started -and !$started.HasExited -and $started.Path -eq $target) {
                Stop-Process -InputObject $started
                if (!$started.WaitForExit(5000)) { throw 'Failed to close the new widget for rollback.' }
            }
            if ($existing) {
                Copy-CheckedFile $backup $target
                if ($own.Count) { Start-Process -FilePath $target -WorkingDirectory $folder -WindowStyle Normal }
            }
            throw
        }
    } finally { $ready.Dispose() }
} else {
    'Application unchanged, no restart.'
}
if (!(Test-IdenticalFile $sourceZip $archive)) { Copy-CheckedFile $sourceZip $archive }
"Build and checks $buildMs ms, launch $readyMs ms, total $($timer.ElapsedMilliseconds) ms"
