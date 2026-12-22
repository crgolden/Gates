Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$script:failedState = 'failed'
$script:anyFailedExitCode = 1
$script:allInstalledExitCode = 0
$library = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $library 'GatePaths.ps1')
. (Join-Path $library 'GateFileIO.ps1')
. (Join-Path $library 'GateFileWriteIO.ps1')
. (Join-Path $library 'GateProcessIO.ps1')
. (Join-Path $library 'GateVariableIO.ps1')
. (Join-Path $library 'GateFolderIO.ps1')
. (Join-Path $library 'GateRunspaceIO.ps1')
. (Join-Path $library 'GateDependencies.ps1')
$results = @(Get-GateDependency | Install-GateDependency)
foreach ($result in $results) {
    Write-Output ("{0,-9} {1} {2}{3}" -f $result.State.ToUpperInvariant(), $result.Name, $result.Version, $(if ($result.Detail) { ": $($result.Detail)" }))
}
exit $(if (@($results | Where-Object State -EQ $script:failedState).Count) { $script:anyFailedExitCode } else { $script:allInstalledExitCode })
