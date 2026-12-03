param(
    [Parameter(Mandatory)][string]$ProjectKey,
    [string]$PullRequest,
    [string]$Branch,
    [string]$Server = 'https://sonarcloud.io'
)

$library = Split-Path -Parent (Split-Path -Parent $PSScriptRoot)
. (Join-Path $library 'GateProcessIO.ps1')
. (Join-Path $library 'GateWebIO.ps1')
. (Join-Path $library 'GateSonar.ps1')

$token = Get-GateVariable -Name 'SONAR_TOKEN'
if ([string]::IsNullOrWhiteSpace($token)) {
    Write-Output '::error::SONAR_TOKEN is not set'
    exit 1
}
$scope = Get-SonarAnalysisScope -PullRequest $PullRequest -Branch $Branch
if (-not $scope) {
    Write-Output '::error::name the -PullRequest or the -Branch the analysis ran on'
    exit 1
}
$project = [Uri]::EscapeDataString($ProjectKey)
$auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("$($token):"))
$headers = @{ Authorization = "Basic $auth" }
$measures = $null
if ([string]::IsNullOrWhiteSpace($PullRequest)) {
    $measures = Read-GateWebText -Uri "$Server/api/measures/component?component=$project&$scope&metricKeys=ncloc" -Headers $headers | ConvertFrom-Json
}
$report = Read-GateWebText -Uri "$Server/api/issues/search?componentKeys=$project&$scope&issueStatuses=OPEN,CONFIRMED&ps=500" -Headers $headers | ConvertFrom-Json
$verdict = Get-SonarAnalysisVerdict -measures $measures -report $report -Scope $scope
$verdict.Lines | Write-Output
if ($verdict.Failed) { exit 1 }
exit 0
