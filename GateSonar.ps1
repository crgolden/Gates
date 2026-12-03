function Find-SonarScannerJavaHome {
    $scanner = Find-GateCommandPath -Name 'sonar-scanner'
    if (-not $scanner) { return $null }
    $javaHome = Join-Path (Split-Path -Parent (Split-Path -Parent $scanner)) 'jre'
    if (Test-GatePath -Path (Join-Path $javaHome 'bin\java.exe')) { return $javaHome }
    return $null
}

function Get-SonarScannerJavaHome([string]$name) {
    Use-GateModule 'GateSonar.ps1'
    $javaHome = Find-SonarScannerJavaHome
    if (-not $javaHome) { Stop-GateRun $name 'sonar-scanner is not on PATH with its bundled jre\bin\java.exe beside its bin folder' }
    return $javaHome
}

function Get-SonarBranchName {
    $machine = ([string](Get-GateVariable -Name 'COMPUTERNAME')).ToLowerInvariant()
    if ([string]::IsNullOrWhiteSpace($(Get-GateVariable 'GATE_RUN_KIND'))) { return "branch-local-$machine" }
    if ([string]::Equals($(Get-GateVariable 'GATE_RUN_KIND'), 'triage', [StringComparison]::Ordinal)) { return "branch-triage-$machine" }
    Stop-GateRun 'Sonar branch' "GATE_RUN_KIND '$(Get-GateVariable 'GATE_RUN_KIND')' is neither unset nor triage"
}

function ConvertFrom-SonarDate([string]$text) {
    return [DateTimeOffset]::ParseExact(($text -replace '([+-]\d{2})(\d{2})$', '$1:$2'), "yyyy-MM-dd'T'HH:mm:sszzz",
        [Globalization.CultureInfo]::InvariantCulture)
}

function Read-SonarLinesOfCode($measures) {
    $ncloc = @($measures.component.measures | Where-Object { $_.metric -ceq 'ncloc' })
    $lines = 0
    if ($ncloc.Count -ne 1 -or -not [int]::TryParse([string]$ncloc[0].value, [ref]$lines)) { return 0 }
    return $lines
}

function Get-SonarAnalysisScope([string]$PullRequest, [string]$Branch) {
    if (-not [string]::IsNullOrWhiteSpace($PullRequest)) { return "pullRequest=$([Uri]::EscapeDataString($PullRequest))" }
    if (-not [string]::IsNullOrWhiteSpace($Branch)) { return "branch=$([Uri]::EscapeDataString($Branch))" }
    return $null
}

function Get-SonarAnalysisVerdict($measures, $report, [string]$scope) {
    $lines = [Collections.Generic.List[string]]::new()
    if ($null -ne $measures) {
        $code = Read-SonarLinesOfCode $measures
        if ($code -le 0) {
            $lines.Add("::error::the Sonar analysis on $scope holds no lines of code, so its sources were never analyzed")
            return [pscustomobject]@{ Lines = $lines.ToArray(); Failed = $true }
        }
        $lines.Add("$code lines of code analyzed on $scope")
    }
    else { $lines.Add('a pull request analysis that changes no source carries no ncloc, so the lines-of-code check runs on the branch analysis after the merge') }
    foreach ($issue in @($report.issues)) {
        $lines.Add("::error file=$($issue.component -replace '^[^:]*:'),line=$($issue.line)::$($issue.rule) $($issue.message)")
    }
    $lines.Add("$($report.total) open Sonar issue(s) on $scope")
    [pscustomobject]@{ Lines = $lines.ToArray(); Failed = ($null -eq $report.total -or $report.total -ne 0) }
}

function Read-SonarIssueReport([string]$branchesJson, [string]$measuresJson, [string]$issuesJson, [string]$branch, [DateTimeOffset]$since) {
    try {
        $branches = $branchesJson | ConvertFrom-Json -DateKind String
        $measures = $measuresJson | ConvertFrom-Json -DateKind String
        $report = $issuesJson | ConvertFrom-Json -DateKind String
    }
    catch { return [pscustomobject]@{ Problem = "unparsable SonarCloud response: $_" } }
    $analysis = @($branches.branches | Where-Object { $_.name -ceq $branch })
    if ($analysis.Count -ne 1 -or -not $analysis[0].analysisDate) { return [pscustomobject]@{ Problem = "SonarCloud holds no analysis of branch $branch" } }
    $analysedAt = ConvertFrom-SonarDate -text $analysis[0].analysisDate
    $floor = $since.AddTicks(-($since.Ticks % [TimeSpan]::TicksPerSecond))
    if ($analysedAt -lt $floor) { return [pscustomobject]@{ Problem = "the latest analysis of $branch ($($analysedAt.ToString('o'))) predates this run ($($floor.ToString('o')))" } }
    $lines = Read-SonarLinesOfCode $measures
    if ($lines -le 0) { return [pscustomobject]@{ Problem = "the analysis of $branch holds no lines of code, so its sources were never analyzed" } }
    if ($null -eq $report.total) { return [pscustomobject]@{ Problem = 'the issue search returned no total' } }
    [pscustomobject]@{ Problem = $null; AnalysedAt = $analysedAt; Lines = $lines; Total = [int]$report.total; Issues = @($report.issues) }
}

function Show-SonarIssue($issues) {
    $issues | ForEach-Object {
        Publish-GateLine -Text ("    {0} {1}:{2} {3}" -f $_.rule, ($_.component -replace '^[^:]*:'), $_.line, $_.message)
    }
}

function Test-SonarIssueReport([string]$name, [string]$branchesJson, [string]$measuresJson, [string]$issuesJson, [string]$branch, [DateTimeOffset]$since) {
    Use-GateModule 'GateSonar.ps1'
    $read = Read-SonarIssueReport -branchesJson $branchesJson -measuresJson $measuresJson -issuesJson $issuesJson -branch $branch -since $since
    if ($read.Problem) { Stop-GateRun $name $read.Problem }
    if ($read.Total -eq 0) { Write-Row $name 'PASS' "0 open issues on $branch, $($read.Lines) lines of code analyzed $($read.AnalysedAt.ToString('o'))"; return }
    Show-SonarIssue $read.Issues
    Stop-GateRun $name "$($read.Total) open issue(s) on $branch (listed above)"
}

function Get-SonarIssueResponse([string]$projectKey, [string]$branch, [string]$server) {
    $auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("$(Get-GateVariable -Name 'SONAR_TOKEN'):"))
    $headers = @{ Authorization = "Basic $auth" }
    $project = [Uri]::EscapeDataString($projectKey)
    $branchQuery = [Uri]::EscapeDataString($branch)
    [pscustomobject]@{
        Branches = Read-GateWebText -Uri "$server/api/project_branches/list?project=$project" -Headers $headers
        Measures = Read-GateWebText -Uri "$server/api/measures/component?component=$project&branch=$branchQuery&metricKeys=ncloc" -Headers $headers
        Issues   = Read-GateWebText -Headers $headers `
            -Uri "$server/api/issues/search?componentKeys=$project&branch=$branchQuery&issueStatuses=OPEN,CONFIRMED&ps=500"
    }
}

function Test-SonarQualityGateReport([string]$name, [int]$exitCode, [string]$statusJson, [string]$issuesJson) {
    Use-GateModule 'GateSonar.ps1'
    try {
        $status = ($statusJson | ConvertFrom-Json -DateKind String).projectStatus
        $report = $issuesJson | ConvertFrom-Json -DateKind String
    }
    catch { Stop-GateRun $name "exit $exitCode, and the quality gate could not be read: unparsable SonarCloud response: $_" }
    $failing = @($status.conditions | Where-Object { $_.status -ceq 'ERROR' })
    $failing | ForEach-Object {
        Publish-GateLine -Text ("    quality gate: {0} {1} {2}, actual {3}" -f $_.metricKey, $_.comparator, $_.errorThreshold, $_.actualValue)
    }
    @($report.issues) | Where-Object { $_ } | ForEach-Object {
        Publish-GateLine -Text ("    {0} {1}:{2} {3}" -f $_.rule, ($_.component -replace '^[^:]*:'), $_.line, $_.message)
    }
    Stop-GateRun $name "exit $exitCode, quality gate $($status.status): $($failing.Count) failing condition(s), $([int]$report.total) open issue(s) (listed above)"
}

function Assert-SonarScanExit([string]$name, [string]$projectKey, [string]$branch, [string]$server = 'https://sonarcloud.io') {
    Use-GateModule 'GateSonar.ps1'
    $exitCode = $global:LASTEXITCODE
    if ($null -eq $exitCode) { Stop-GateRun $name 'command never ran' }
    if ($exitCode -eq 0) { Write-Row $name 'PASS' ''; return }
    $auth = [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("$(Get-GateVariable -Name 'SONAR_TOKEN'):"))
    $headers = @{ Authorization = "Basic $auth" }
    $query = "projectKey=$([Uri]::EscapeDataString($projectKey))&branch=$([Uri]::EscapeDataString($branch))"
    try {
        $status = Read-GateWebText -Uri "$server/api/qualitygates/project_status?$query" -Headers $headers
        $issues = Read-GateWebText -Headers $headers `
            -Uri "$server/api/issues/search?componentKeys=$([Uri]::EscapeDataString($projectKey))&branch=$([Uri]::EscapeDataString($branch))&issueStatuses=OPEN,CONFIRMED&ps=500"
    }
    catch { Stop-GateRun $name "exit $exitCode, and the quality gate could not be read: the SonarCloud query failed: $_" }
    Test-SonarQualityGateReport -Name $name -exitCode $exitCode -statusJson $status -issuesJson $issues
}

function Assert-NoOpenSonarIssue([string]$name, [string]$projectKey, [string]$branch, [DateTimeOffset]$since, [string]$server = 'https://sonarcloud.io') {
    Use-GateModule 'GateSonar.ps1'
    try { $response = Get-SonarIssueResponse -projectKey $projectKey -branch $branch -server $server }
    catch { Stop-GateRun $name "the SonarCloud query failed: $_" }
    Test-SonarIssueReport -Name $name -branchesJson $response.Branches -measuresJson $response.Measures -issuesJson $response.Issues -branch $branch -since $since
}
