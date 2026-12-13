Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$library = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $library 'GatePaths.ps1')
. (Join-Path $library 'GateFileIO.ps1')
. (Join-Path $library 'GateProcessIO.ps1')
. (Join-Path $library 'GateDependencies.ps1')
$results = @(Get-GateDependency | Install-GateDependency)
foreach ($result in $results) {
    Write-Output ("{0,-9} {1} {2}{3}" -f $result.State.ToUpperInvariant(), $result.Name, $result.Version, $(if ($result.Detail) { ": $($result.Detail)" }))
}
exit $(if (@($results | Where-Object State -EQ 'failed').Count) { 1 } else { 0 })
