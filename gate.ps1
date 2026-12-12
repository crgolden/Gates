param([string]$Only)
Set-StrictMode -Version Latest

& (Join-Path $PSScriptRoot 'Invoke-RepoGate.ps1') -RepoPath $PSScriptRoot -Only $Only
exit $LASTEXITCODE
