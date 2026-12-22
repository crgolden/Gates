param(
    [Parameter(Mandatory)][string]$ProjectKey,
    [string]$PullRequest,
    [string]$Branch,
    [string]$Server
)
Set-StrictMode -Version Latest

$library = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $library 'GateProcessIO.ps1')
. (Join-Path $library 'GateVariableIO.ps1')
. (Join-Path $library 'GateFolderIO.ps1')
. (Join-Path $library 'GateRunspaceIO.ps1')
. (Join-Path $library 'GateWebIO.ps1')
. (Join-Path $library 'GateSonar.ps1')
$script:sonarTokenUnset = '::error::{0} is not set'
$script:sonarScopeUnnamed = '::error::name the -PullRequest or the -Branch the analysis ran on'

if (-not $Server) { $Server = $script:sonarServer }
if ([string]::IsNullOrWhiteSpace((Get-GateVariable -Name $script:sonarTokenVariable))) {
    Write-Output ($script:sonarTokenUnset -f $script:sonarTokenVariable)
    exit $script:commandFailed
}
$scope = Get-SonarAnalysisScope -PullRequest $PullRequest -Branch $Branch
if (-not $scope) {
    Write-Output $script:sonarScopeUnnamed
    exit $script:commandFailed
}
$headers = Get-SonarHeader
$measures = $null
if ([string]::IsNullOrWhiteSpace($PullRequest)) {
    $measures = Read-SonarResponse (Read-GateWebText -Uri (Get-SonarMeasuresUri -Server $Server -ProjectKey $ProjectKey -Scope $scope) -Headers $headers)
}
$report = Read-SonarResponse (Read-GateWebText -Uri (Get-SonarIssuesUri -Server $Server -ProjectKey $ProjectKey -Scope $scope) -Headers $headers)
$verdict = Get-SonarAnalysisVerdict -measures $measures -report $report -Scope $scope
$verdict.Lines | Write-Output
if ($verdict.Failed) { exit $script:commandFailed }
exit $script:commandSucceeded
