Set-StrictMode -Version Latest
$script:gateSonarModule = Split-Path -Leaf $PSCommandPath
$script:sonarServer = 'https://sonarcloud.io'
$script:sonarTokenVariable = 'SONAR_TOKEN'
$script:sonarAuthorizationScheme = 'Basic'
$script:sonarScannerCommand = 'sonar-scanner'
$script:sonarJreFolder = 'jre'
$script:sonarJavaFolder = 'bin'
$script:sonarJavaName = 'java'
$script:windowsExecutableSuffix = '.exe'
$script:sonarJavaPath = Join-Path $script:sonarJavaFolder ($script:sonarJavaName + $(if ($IsWindows) { $script:windowsExecutableSuffix }))
$script:sonarNoJava = "$($script:sonarScannerCommand) is not on PATH with its bundled $(Join-Path $script:sonarJreFolder $script:sonarJavaPath) beside its bin folder"
$script:sonarBranchStep = 'Sonar branch'
$script:sonarLocalBranchFormat = 'branch-local-{0}'
$script:sonarTriageBranchFormat = 'branch-triage-{0}'
$script:sonarDateFormat = "yyyy-MM-dd'T'HH:mm:sszzz"
$script:sonarLinesMetric = 'ncloc'
$script:sonarPullRequestScope = 'pullRequest={0}'
$script:sonarBranchScope = 'branch={0}'
$script:sonarErrorStatus = 'ERROR'
$script:sonarBranchesUri = '{0}/api/project_branches/list?project={1}'
$script:sonarMeasuresUri = '{0}/api/measures/component?component={1}&{2}&metricKeys={3}'
$script:sonarIssuesUri = '{0}/api/issues/search?componentKeys={1}&{2}&issueStatuses=OPEN,CONFIRMED&ps=500'
$script:sonarQualityGateUri = '{0}/api/qualitygates/project_status?projectKey={1}&{2}'
$script:sonarNoCodeLine = '::error::the Sonar analysis on {0} holds no lines of code, so its sources were never analyzed'
$script:sonarCodeLine = '{0} lines of code analyzed on {1}'
$script:sonarPullRequestNote = 'a pull request analysis that changes no source carries no ncloc, so the lines-of-code check runs on the branch analysis after the merge'
$script:sonarIssueAnnotation = '::error file={0},line={1}::{2} {3}'
$script:sonarOpenIssuesLine = '{0} open Sonar issue(s) on {1}'
$script:sonarUnparsable = 'unparsable SonarCloud response: {0}'
$script:sonarNoAnalysis = 'SonarCloud holds no analysis of branch {0}'
$script:sonarStaleAnalysis = 'the latest analysis of {0} ({1}) predates this run ({2})'
$script:sonarNoCode = 'the analysis of {0} holds no lines of code, so its sources were never analyzed'
$script:sonarNoTotal = 'the issue search returned no total'
$script:sonarIssueListing = '    {0} {1}:{2} {3}'
$script:sonarCleanDetail = '0 open issues on {0}, {1} lines of code analyzed {2}'
$script:sonarOpenIssuesDetail = '{0} open issue(s) on {1} (listed above)'
$script:sonarUnreadableGate = 'exit {0}, and the quality gate could not be read: {1}'
$script:sonarConditionListing = '    quality gate: {0} {1} {2}, actual {3}'
$script:sonarRedGateDetail = 'exit {0}, quality gate {1}: {2} failing condition(s), {3} open issue(s) (listed above)'
$script:sonarQueryFailed = 'the SonarCloud query failed: {0}'
$script:sonarNoLines = 0
$script:sonarNoIssues = 0
$script:sonarOffsetSeparator = ':'
$script:sonarOffsetPattern = '([+-]\d{2})(\d{2})$'
$script:sonarOffsetReplacement = '$1' + $script:sonarOffsetSeparator + '$2'
$script:sonarSoleMatch = 1
$script:sonarComponentKey = 'component'
$script:sonarMeasuresKey = 'measures'
$script:sonarMetricKey = 'metric'
$script:sonarValueKey = 'value'
$script:sonarIssuesKey = 'issues'
$script:sonarLineKey = 'line'
$script:sonarRuleKey = 'rule'
$script:sonarMessageKey = 'message'
$script:sonarTotalKey = 'total'
$script:sonarBranchesKey = 'branches'
$script:sonarNameKey = 'name'
$script:sonarAnalysisDateKey = 'analysisDate'
$script:sonarProjectStatusKey = 'projectStatus'
$script:sonarConditionsKey = 'conditions'
$script:sonarStatusKey = 'status'
$script:sonarConditionMetricKey = 'metricKey'
$script:sonarComparatorKey = 'comparator'
$script:sonarThresholdKey = 'errorThreshold'
$script:sonarActualKey = 'actualValue'

function Find-SonarScannerJavaHome {
    $scanner = Find-GateCommandPath -Name $script:sonarScannerCommand
    if (-not $scanner) { return $null }
    $javaHome = Join-Path (Split-Path -Parent (Split-Path -Parent $scanner)) $script:sonarJreFolder
    if (Test-GatePath -Path (Join-Path $javaHome $script:sonarJavaPath)) { return $javaHome }
    return $null
}

function Get-SonarScannerJavaHome([string]$name) {
    Use-GateModule $script:gateSonarModule
    $javaHome = Find-SonarScannerJavaHome
    if (-not $javaHome) { Stop-GateRun $name $script:sonarNoJava }
    return $javaHome
}

function Get-SonarBranchName {
    $machine = ([string](Get-GateMachineName)).ToLowerInvariant()
    $kind = Get-GateVariable -Name $script:gateRunKindVariable
    if ([string]::IsNullOrWhiteSpace($kind)) { return $script:sonarLocalBranchFormat -f $machine }
    if ([string]::Equals($kind, $script:gateTriageRunKind, [StringComparison]::Ordinal)) { return $script:sonarTriageBranchFormat -f $machine }
    Stop-GateRun $script:sonarBranchStep ($script:gateRunKindRefusal -f $script:gateRunKindVariable, $kind, $script:gateTriageRunKind)
}

function ConvertFrom-SonarDate([string]$text) {
    return [DateTimeOffset]::ParseExact(($text -replace $script:sonarOffsetPattern, $script:sonarOffsetReplacement), $script:sonarDateFormat,
        [Globalization.CultureInfo]::InvariantCulture)
}

function Get-SonarHeader {
    $auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("$(Get-GateVariable -Name $script:sonarTokenVariable):"))
    @{ Authorization = "$($script:sonarAuthorizationScheme) $auth" }
}

function Get-SonarComponentPath([string]$Component) {
    $Component -replace '^[^:]*:'
}

function Read-SonarLinesOfCode($measures) {
    $component = $measures[$script:sonarComponentKey]
    $reported = if ($null -ne $component) { $component[$script:sonarMeasuresKey] }
    $ncloc = @($reported | Where-Object { $_ -and $_[$script:sonarMetricKey] -ceq $script:sonarLinesMetric })
    $lines = $script:sonarNoLines
    $measure, $null = $ncloc
    if ($ncloc.Count -ne $script:sonarSoleMatch -or -not [int]::TryParse([string]$measure[$script:sonarValueKey], [ref]$lines)) { return $script:sonarNoLines }
    return $lines
}

function Get-SonarAnalysisScope([string]$PullRequest, [string]$Branch) {
    if (-not [string]::IsNullOrWhiteSpace($PullRequest)) { return $script:sonarPullRequestScope -f [Uri]::EscapeDataString($PullRequest) }
    if (-not [string]::IsNullOrWhiteSpace($Branch)) { return $script:sonarBranchScope -f [Uri]::EscapeDataString($Branch) }
    return $null
}

function Get-SonarMeasuresUri([string]$Server, [string]$ProjectKey, [string]$Scope) {
    $script:sonarMeasuresUri -f $Server, [Uri]::EscapeDataString($ProjectKey), $Scope, $script:sonarLinesMetric
}

function Get-SonarIssuesUri([string]$Server, [string]$ProjectKey, [string]$Scope) {
    $script:sonarIssuesUri -f $Server, [Uri]::EscapeDataString($ProjectKey), $Scope
}

function Read-SonarResponse([string]$Json) {
    return $Json | ConvertFrom-Json -AsHashtable -DateKind String
}

function Get-SonarAnalysisVerdict($measures, $report, [string]$scope) {
    $lines = [Collections.Generic.List[string]]::new()
    if ($null -ne $measures) {
        $code = Read-SonarLinesOfCode $measures
        if ($code -le $script:sonarNoLines) {
            $lines.Add(($script:sonarNoCodeLine -f $scope))
            return [pscustomobject]@{ Lines = $lines.ToArray(); Failed = $true }
        }
        $lines.Add(($script:sonarCodeLine -f $code, $scope))
    }
    else { $lines.Add($script:sonarPullRequestNote) }
    foreach ($issue in @($report[$script:sonarIssuesKey] | Where-Object { $_ })) {
        $lines.Add(($script:sonarIssueAnnotation -f (Get-SonarComponentPath $issue[$script:sonarComponentKey]), $issue[$script:sonarLineKey], $issue[$script:sonarRuleKey], $issue[$script:sonarMessageKey]))
    }
    $total = $report[$script:sonarTotalKey]
    $lines.Add(($script:sonarOpenIssuesLine -f $total, $scope))
    [pscustomobject]@{ Lines = $lines.ToArray(); Failed = ($null -eq $total -or $total -ne $script:sonarNoIssues) }
}

function Read-SonarIssueReport([string]$branchesJson, [string]$measuresJson, [string]$issuesJson, [string]$branch, [DateTimeOffset]$since) {
    try {
        $branches = Read-SonarResponse $branchesJson
        $measures = Read-SonarResponse $measuresJson
        $report = Read-SonarResponse $issuesJson
    }
    catch { return [pscustomobject]@{ Problem = $script:sonarUnparsable -f $_ } }
    $analysis = @($branches[$script:sonarBranchesKey] | Where-Object { $_ -and $_[$script:sonarNameKey] -ceq $branch })
    $soleAnalysis, $null = $analysis
    $analysisDate = if ($analysis.Count -eq $script:sonarSoleMatch) { $soleAnalysis[$script:sonarAnalysisDateKey] }
    if (-not $analysisDate) { return [pscustomobject]@{ Problem = $script:sonarNoAnalysis -f $branch } }
    $analysedAt = ConvertFrom-SonarDate -text $analysisDate
    $floor = $since.AddTicks(-($since.Ticks % [TimeSpan]::TicksPerSecond))
    if ($analysedAt -lt $floor) { return [pscustomobject]@{ Problem = $script:sonarStaleAnalysis -f $branch, $analysedAt.ToString($script:gateMomentFormat), $floor.ToString($script:gateMomentFormat) } }
    $lines = Read-SonarLinesOfCode $measures
    if ($lines -le $script:sonarNoLines) { return [pscustomobject]@{ Problem = $script:sonarNoCode -f $branch } }
    if ($null -eq $report[$script:sonarTotalKey]) { return [pscustomobject]@{ Problem = $script:sonarNoTotal } }
    [pscustomobject]@{ Problem = $null; AnalysedAt = $analysedAt; Lines = $lines; Total = [int]$report[$script:sonarTotalKey]; Issues = @($report[$script:sonarIssuesKey]) }
}

function Show-SonarIssue($issues) {
    @($issues) | Where-Object { $_ } | ForEach-Object {
        Publish-GateLine -Text ($script:sonarIssueListing -f $_[$script:sonarRuleKey], (Get-SonarComponentPath $_[$script:sonarComponentKey]), $_[$script:sonarLineKey], $_[$script:sonarMessageKey])
    }
}

function Test-SonarIssueReport([string]$name, [string]$branchesJson, [string]$measuresJson, [string]$issuesJson, [string]$branch, [DateTimeOffset]$since) {
    Use-GateModule $script:gateSonarModule
    $read = Read-SonarIssueReport -branchesJson $branchesJson -measuresJson $measuresJson -issuesJson $issuesJson -branch $branch -since $since
    if ($read.Problem) { Stop-GateRun $name $read.Problem }
    if ($read.Total -eq $script:sonarNoIssues) { Write-Row $name $script:gatePassVerdict ($script:sonarCleanDetail -f $branch, $read.Lines, $read.AnalysedAt.ToString($script:gateMomentFormat)); return }
    Show-SonarIssue $read.Issues
    Stop-GateRun $name ($script:sonarOpenIssuesDetail -f $read.Total, $branch)
}

function Get-SonarIssueResponse([string]$projectKey, [string]$branch, [string]$server) {
    $headers = Get-SonarHeader
    $scope = Get-SonarAnalysisScope -Branch $branch
    [pscustomobject]@{
        Branches = Read-GateWebText -Uri ($script:sonarBranchesUri -f $server, [Uri]::EscapeDataString($projectKey)) -Headers $headers
        Measures = Read-GateWebText -Uri (Get-SonarMeasuresUri -Server $server -ProjectKey $projectKey -Scope $scope) -Headers $headers
        Issues   = Read-GateWebText -Uri (Get-SonarIssuesUri -Server $server -ProjectKey $projectKey -Scope $scope) -Headers $headers
    }
}

function Test-SonarQualityGateReport([string]$name, [int]$exitCode, [string]$statusJson, [string]$issuesJson) {
    Use-GateModule $script:gateSonarModule
    try {
        $status = (Read-SonarResponse $statusJson)[$script:sonarProjectStatusKey]
        $report = Read-SonarResponse $issuesJson
    }
    catch { Stop-GateRun $name ($script:sonarUnreadableGate -f $exitCode, ($script:sonarUnparsable -f $_)) }
    $conditions = if ($null -ne $status) { $status[$script:sonarConditionsKey] }
    $failing = @($conditions | Where-Object { $_ -and $_[$script:sonarStatusKey] -ceq $script:sonarErrorStatus })
    $failing | ForEach-Object {
        Publish-GateLine -Text ($script:sonarConditionListing -f $_[$script:sonarConditionMetricKey], $_[$script:sonarComparatorKey], $_[$script:sonarThresholdKey], $_[$script:sonarActualKey])
    }
    Show-SonarIssue $report[$script:sonarIssuesKey]
    Stop-GateRun $name ($script:sonarRedGateDetail -f $exitCode, $(if ($null -ne $status) { $status[$script:sonarStatusKey] }), $failing.Count, [int]$report[$script:sonarTotalKey])
}

function Assert-SonarScanExit([string]$name, [string]$projectKey, [string]$branch, [string]$server = $script:sonarServer) {
    Use-GateModule $script:gateSonarModule
    $exitCode = $global:LASTEXITCODE
    if ($null -eq $exitCode) { Stop-GateRun $name $script:commandNeverRan }
    if ($exitCode -eq $script:commandSucceeded) { Write-Row $name $script:gatePassVerdict $null; return }
    $headers = Get-SonarHeader
    $scope = Get-SonarAnalysisScope -Branch $branch
    try {
        $status = Read-GateWebText -Uri ($script:sonarQualityGateUri -f $server, [Uri]::EscapeDataString($projectKey), $scope) -Headers $headers
        $issues = Read-GateWebText -Uri (Get-SonarIssuesUri -Server $server -ProjectKey $projectKey -Scope $scope) -Headers $headers
    }
    catch { Stop-GateRun $name ($script:sonarUnreadableGate -f $exitCode, ($script:sonarQueryFailed -f $_)) }
    Test-SonarQualityGateReport -Name $name -exitCode $exitCode -statusJson $status -issuesJson $issues
}

function Assert-NoOpenSonarIssue([string]$name, [string]$projectKey, [string]$branch, [DateTimeOffset]$since, [string]$server = $script:sonarServer) {
    Use-GateModule $script:gateSonarModule
    try { $response = Get-SonarIssueResponse -projectKey $projectKey -branch $branch -server $server }
    catch { Stop-GateRun $name ($script:sonarQueryFailed -f $_) }
    Test-SonarIssueReport -Name $name -branchesJson $response.Branches -measuresJson $response.Measures -issuesJson $response.Issues -branch $branch -since $since
}
