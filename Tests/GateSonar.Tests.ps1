#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateWebIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSonar.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing/Generated.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    Mock Get-GateVariable { throw 'Get-GateVariable is an adapter, which a unit test replaces' }
    $script:since = [DateTimeOffset]::Parse('2026-10-29T10:00:00Z')
    $script:branches = '{"branches":[{"name":"branch-local-pc","analysisDate":"2026-10-29T10:05:00+0000"}]}'
    $script:analyzedLines = Get-GeneratedNumber
    $script:measures = '{"component":{"measures":[{"metric":"ncloc","value":"' + $script:analyzedLines + '"}]}}'
}

Describe 'ConvertFrom-SonarDate' {
    It 'reads an offset without a colon' {
        ConvertFrom-SonarDate -text '2026-10-29T10:05:00+0000' | Should -Be ([DateTimeOffset]::Parse('2026-10-29T10:05:00Z'))
    }
    It 'reads a negative offset' {
        (ConvertFrom-SonarDate -text '2026-10-29T05:05:00-0500').UtcDateTime | Should -Be ([DateTime]::Parse('2026-10-29T10:05:00Z').ToUniversalTime())
    }
}

Describe 'Get-SonarAnalysisScope' {
    It 'scopes a pull request analysis by its number' {
        $number = [string](Get-GeneratedNumber)
        Get-SonarAnalysisScope -PullRequest $number -Branch (Get-LowercaseToken) | Should -BeExactly "pullRequest=$number"
    }
    It 'scopes a branch analysis by its escaped name' {
        $first, $second = (Get-LowercaseToken), (Get-LowercaseToken)
        Get-SonarAnalysisScope -PullRequest $null -Branch "$first/$second" | Should -BeExactly "branch=$first%2F$second"
    }
    It 'control: names no scope when neither a pull request nor a branch is given' {
        Get-SonarAnalysisScope -PullRequest $null -Branch $null | Should -BeNullOrEmpty
    }
}

Describe 'Get-SonarAnalysisVerdict' {
    BeforeAll {
        function Get-SonarReport([int]$Total, [object[]]$Issues) { [pscustomobject]@{ total = $Total; issues = $Issues } }
        function Get-SonarMeasure([string]$Value) {
            [pscustomobject]@{ component = [pscustomobject]@{ measures = @([pscustomobject]@{ metric = 'ncloc'; value = $Value }) } }
        }
    }

    It 'passes a branch analysis holding code and no open issue' {
        $code, $scope = (Get-GeneratedNumber), (Get-LowercaseToken)
        $verdict = Get-SonarAnalysisVerdict -measures (Get-SonarMeasure ([string]$code)) -report (Get-SonarReport 0 @()) -Scope $scope
        $verdict.Failed | Should -BeFalse
        $verdict.Lines | Should -Be @("$code lines of code analyzed on $scope", "0 open Sonar issue(s) on $scope")
    }
    It 'must-block: a branch analysis whose ncloc is zero fails before the issues are read' {
        $scope = Get-LowercaseToken
        $verdict = Get-SonarAnalysisVerdict -measures (Get-SonarMeasure '0') -report (Get-SonarReport 0 @()) -Scope $scope
        $verdict.Failed | Should -BeTrue
        $verdict.Lines | Should -Be @("::error::the Sonar analysis on $scope holds no lines of code, so its sources were never analyzed")
    }
    It 'must-block: a branch analysis with no ncloc measure fails' {
        $measures = [pscustomobject]@{ component = [pscustomobject]@{ measures = @() } }
        (Get-SonarAnalysisVerdict -measures $measures -report (Get-SonarReport 0 @()) -Scope (Get-LowercaseToken)).Failed | Should -BeTrue
    }
    It 'control: a pull request analysis is judged on its issues alone' {
        $verdict = Get-SonarAnalysisVerdict -measures $null -report (Get-SonarReport 0 @()) -Scope (Get-LowercaseToken)
        $verdict.Failed | Should -BeFalse
        $verdict.Lines[0] | Should -BeLike 'a pull request analysis that changes no source carries no ncloc*'
    }
    It 'must-block: an open issue fails and is named at its file and line' {
        $rule, $message, $file, $line = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        $issue = [pscustomobject]@{ component = "$(Get-LowercaseToken):$file"; line = $line; rule = $rule; message = $message }
        $verdict = Get-SonarAnalysisVerdict -measures $null -report (Get-SonarReport 1 @($issue)) -Scope (Get-LowercaseToken)
        $verdict.Failed | Should -BeTrue
        $verdict.Lines | Should -Contain "::error file=$file,line=$line::$rule $message"
    }
    It 'must-block: an issue search with no total fails' {
        $report = [pscustomobject]@{ issues = @() }
        (Get-SonarAnalysisVerdict -measures $null -report $report -Scope (Get-LowercaseToken)).Failed | Should -BeTrue
    }
}

Describe 'Get-SonarBranchName' {
    BeforeEach {
        $script:runKind = $null
        $script:machine = Get-UppercaseToken
        Mock Get-GateVariable { $null }
        Mock Get-GateVariable { $script:runKind } -ParameterFilter { $Name -eq 'GATE_RUN_KIND' }
        Mock Get-GateVariable { $script:machine } -ParameterFilter { $Name -eq 'COMPUTERNAME' }
    }
    AfterEach { $global:LASTEXITCODE = 0 }

    It 'names a session gate''s branch for its machine' {
        Get-SonarBranchName | Should -Be "branch-local-$($script:machine.ToLowerInvariant())"
    }
    It 'names a triage gate''s branch for its machine' {
        $script:runKind = 'triage'
        Get-SonarBranchName | Should -Be "branch-triage-$($script:machine.ToLowerInvariant())"
    }
    It 'must-block: any other run kind fails the gate rather than analyze onto the operator''s branch' {
        Mock Stop-GateRun { throw "stopped: $detail" }
        $script:runKind = 'Triage'
        { Get-SonarBranchName } | Should -Throw "stopped: GATE_RUN_KIND 'Triage' is neither unset nor triage"
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq 'Sonar branch' }
    }
}

Describe 'Find-SonarScannerJavaHome' {
    BeforeEach {
        $script:scannerHome = "C:\w\$(New-Guid)\sonar-scanner-9.9.9.9-windows-x64"
        $script:java = Join-Path $script:scannerHome 'jre\bin\java.exe'
        $script:existing = @()
        Mock Find-GateCommandPath { throw "unexpected lookup of $Name" }
        Mock Find-GateCommandPath { Join-Path $script:scannerHome 'bin\sonar-scanner.bat' } -ParameterFilter { $Name -eq 'sonar-scanner' }
        Mock Test-GatePath { $script:existing -contains $Path }
    }

    It 'must-not-find: no sonar-scanner on PATH yields none' {
        Mock Find-GateCommandPath { $null } -ParameterFilter { $Name -eq 'sonar-scanner' }
        Find-SonarScannerJavaHome | Should -BeNullOrEmpty
    }
    It 'must-not-find: a scanner with no jre beside it yields none' {
        Find-SonarScannerJavaHome | Should -BeNullOrEmpty
    }
    It 'the jre beside the scanner on PATH is found, whatever version names its folder' {
        $script:existing = @($script:java)
        Find-SonarScannerJavaHome | Should -BeExactly (Join-Path $script:scannerHome 'jre')
    }
}

Describe 'Test-SonarIssueReport' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw "stopped: $detail" }
    }

    It 'passes a fresh analysis with no open issue' {
        Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson $script:measures -issuesJson '{"total":0,"issues":[]}' -branch 'branch-local-pc' -since $script:since
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -like "0 open issues on branch-local-pc, $($script:analyzedLines) lines of code analyzed*" }
    }
    It 'records its own module, so an edit to GateSonar.ps1 reruns the Sonar step' {
        Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson $script:measures -issuesJson '{"total":0,"issues":[]}' -branch 'branch-local-pc' -since $script:since
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq 'GateSonar.ps1' }
    }
    It 'prints each open issue and stops' {
        $issues = '{"total":2,"issues":[{"rule":"csharpsquid:S1481","component":"fleet_App:src/A.cs","line":7,"message":"Remove x"},' +
            '{"rule":"typescript:S2","component":"fleet_App:web/b.ts","line":3,"message":"second smell"}]}'
        { Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson $script:measures -issuesJson $issues -branch 'branch-local-pc' -since $script:since } | Should -Throw 'stopped: 2 open issue(s)*'
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*csharpsquid:S1481 src/A.cs:7 Remove x*' }
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*typescript:S2 web/b.ts:3 second smell*' }
    }
    It 'stops on a branch SonarCloud holds no analysis of' {
        { Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson $script:measures -issuesJson '{"total":0}' -branch 'branch-triage-pc' -since $script:since } | Should -Throw 'stopped:*no analysis of branch branch-triage-pc*'
    }
    It 'stops on an analysis older than this run' {
        $late = [DateTimeOffset]::Parse('2026-10-29T10:06:00Z')
        { Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson $script:measures -issuesJson '{"total":0}' -branch 'branch-local-pc' -since $late } | Should -Throw 'stopped:*predates this run*'
    }
    It 'counts an analysis in the run''s own second as fresh' {
        $within = [DateTimeOffset]::Parse('2026-10-29T10:05:00.700Z')
        Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson $script:measures -issuesJson '{"total":0}' -branch 'branch-local-pc' -since $within
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' }
    }
    It 'must-block: an analysis with no ncloc measure stops though it holds no open issue' {
        { Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson '{"component":{"measures":[]}}' -issuesJson '{"total":0,"issues":[]}' -branch 'branch-local-pc' -since $script:since } | Should -Throw 'stopped: the analysis of branch-local-pc holds no lines of code*'
    }
    It 'must-block: an analysis whose ncloc is zero stops though it holds no open issue' {
        { Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson '{"component":{"measures":[{"metric":"ncloc","value":"0"}]}}' -issuesJson '{"total":0,"issues":[]}' -branch 'branch-local-pc' -since $script:since } | Should -Throw 'stopped: the analysis of branch-local-pc holds no lines of code*'
    }
    It 'stops on a search that returned no total' {
        { Test-SonarIssueReport -Name 'Sonar' -branchesJson $script:branches -measuresJson $script:measures -issuesJson '{"issues":[]}' -branch 'branch-local-pc' -since $script:since } | Should -Throw 'stopped: the issue search returned no total'
    }
    It 'stops on a response that is not JSON' {
        { Test-SonarIssueReport -Name 'Sonar' -branchesJson 'not json' -measuresJson '{}' -issuesJson '{}' -branch 'branch-local-pc' -since $script:since } | Should -Throw 'stopped: unparsable SonarCloud response*'
    }
}

Describe 'Assert-SonarScanExit' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }
        Mock Stop-GateRun { throw "stopped: $detail" }
        $script:metric = [guid]::NewGuid().ToString('N')
        $script:rule = [guid]::NewGuid().ToString('N')
        $script:token = Get-LowercaseToken
        Mock Get-GateVariable { $script:token } -ParameterFilter { $Name -eq 'SONAR_TOKEN' }
    }
    AfterEach { $global:LASTEXITCODE = 0 }

    It 'must-send: the quality gate query carries SONAR_TOKEN as its basic credential' {
        $expected = 'Basic ' + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("$($script:token):"))
        Mock Read-GateWebText { throw 'refused' }
        $global:LASTEXITCODE = 1
        { Assert-SonarScanExit -Name 'Sonar' -projectKey 'fleet_App' -branch 'main' } | Should -Throw
        Should -Invoke Read-GateWebText -ParameterFilter { $Headers.Authorization -eq $expected }
    }

    It 'must-list: a red quality gate prints each failing condition and open issue and stops naming both counts' {
        $status = '{"projectStatus":{"status":"ERROR","conditions":[{"status":"ERROR","metricKey":"' + $script:metric +
            '","comparator":"LT","errorThreshold":"80","actualValue":"64.8"},{"status":"OK","metricKey":"kept","comparator":"GT","errorThreshold":"1","actualValue":"1"}]}}'
        $issues = '{"total":1,"issues":[{"rule":"' + $script:rule + '","component":"fleet_App:src/A.ps1","line":61,"message":"Change case"}]}'
        Mock Read-GateWebText { throw "unexpected query $Uri" }
        Mock Read-GateWebText { $status } -ParameterFilter { $Uri -eq 'https://sonarcloud.io/api/qualitygates/project_status?projectKey=fleet_App&branch=main' }
        Mock Read-GateWebText { $issues } -ParameterFilter { $Uri -eq 'https://sonarcloud.io/api/issues/search?componentKeys=fleet_App&branch=main&issueStatuses=OPEN,CONFIRMED&ps=500' }
        $global:LASTEXITCODE = 1
        { Assert-SonarScanExit -Name 'Sonar' -projectKey 'fleet_App' -branch 'main' } | Should -Throw 'stopped: exit 1, quality gate ERROR: 1 failing condition(s), 1 open issue(s)*'
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -like "*quality gate: $($script:metric) LT 80, actual 64.8*" }
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { $Text -like '*quality gate: kept*' }
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -like "*$($script:rule) src/A.ps1:61 Change case*" }
    }
    It 'control: a zero exit passes without querying SonarCloud' {
        Mock Read-GateWebText { throw 'queried' }
        $global:LASTEXITCODE = 0
        Assert-SonarScanExit -Name 'Sonar' -projectKey 'fleet_App' -branch 'main'
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $verdict -eq 'PASS' }
        Should -Invoke Read-GateWebText -Times 0
    }
    It 'stops naming the exit when the quality gate cannot be read' {
        Mock Read-GateWebText { throw 'offline' }
        $global:LASTEXITCODE = 3
        { Assert-SonarScanExit -Name 'Sonar' -projectKey 'fleet_App' -branch 'main' } | Should -Throw 'stopped: exit 3, and the quality gate could not be read*'
    }
}

Describe 'Assert-NoOpenSonarIssue' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Stop-GateRun { throw "stopped: $detail" }
        Mock Test-SonarIssueReport { }
        Mock Get-GateVariable { Get-LowercaseToken } -ParameterFilter { $Name -eq 'SONAR_TOKEN' }
    }

    It 'queries the branch list, the lines of code and the open issues, then judges the report' {
        Mock Read-GateWebText { throw "unexpected query $Uri" }
        Mock Read-GateWebText { 'branches' } -ParameterFilter { $Uri -eq 'https://sonarcloud.io/api/project_branches/list?project=fleet_App' }
        Mock Read-GateWebText { 'measures' } -ParameterFilter { $Uri -eq 'https://sonarcloud.io/api/measures/component?component=fleet_App&branch=branch-local-pc&metricKeys=ncloc' }
        Mock Read-GateWebText { 'issues' } -ParameterFilter { $Uri -eq 'https://sonarcloud.io/api/issues/search?componentKeys=fleet_App&branch=branch-local-pc&issueStatuses=OPEN,CONFIRMED&ps=500' }
        Assert-NoOpenSonarIssue -Name 'Sonar' -projectKey 'fleet_App' -branch 'branch-local-pc' -since $script:since
        Should -Invoke Test-SonarIssueReport -ParameterFilter { $branchesJson -eq 'branches' -and $measuresJson -eq 'measures' -and $issuesJson -eq 'issues' }
    }
    It 'stops when SonarCloud cannot be queried' {
        Mock Read-GateWebText { throw 'offline' }
        { Assert-NoOpenSonarIssue -Name 'Sonar' -projectKey 'fleet_App' -branch 'branch-local-pc' -since $script:since } | Should -Throw 'stopped: the SonarCloud query failed*'
    }
}
