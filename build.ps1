param(
    [string]$OutputDirectory = (Join-Path $PSScriptRoot 'bin'),
    [switch]$Test,
    [switch]$Package,
    [switch]$Force,
    [switch]$VerifyChanged,
    [switch]$Run
)
& (Join-Path $PSScriptRoot "scripts/build/windows.ps1") @PSBoundParameters
