param([string]$Only)
Set-StrictMode -Version Latest
$script:repoGateEntryName = 'Invoke-RepoGate.ps1'

& (Join-Path $PSScriptRoot $script:repoGateEntryName) -RepoPath $PSScriptRoot -Only $Only
exit $LASTEXITCODE
