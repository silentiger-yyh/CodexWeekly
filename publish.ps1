param([Parameter(Mandatory=$true)][string]$Destination)
& (Join-Path $PSScriptRoot "scripts/release/publish.ps1") @PSBoundParameters
