param([string]$Only)

& (Join-Path $PSScriptRoot 'Invoke-RepoGate.ps1') -RepoPath $PSScriptRoot -Only $Only
exit $LASTEXITCODE
