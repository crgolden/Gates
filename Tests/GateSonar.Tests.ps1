#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateExit.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateWebIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSonar.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing/Generated.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Read-GateWebText { throw [InvalidOperationException]::new() }
    Mock Find-GateCommandPath { throw [InvalidOperationException]::new() }
    Mock Test-GatePath { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Escaped([string]$Text) { [WildcardPattern]::Escape($Text) }
    function Get-Moment { [DateTimeOffset]::FromUnixTimeSeconds([DateTimeOffset]::UtcNow.ToUnixTimeSeconds() - (Get-GeneratedNumber)) }
    function ConvertTo-SonarWire([DateTimeOffset]$Moment) {
        $text = $Moment.ToString($script:sonarDateFormat, [Globalization.CultureInfo]::InvariantCulture)
        $text.Remove($text.LastIndexOf($script:sonarOffsetSeparator), $script:sonarOffsetSeparator.Length)
    }
    function Get-Measure([string]$Value) { @{ component = @{ measures = @(@{ metric = $script:sonarLinesMetric; value = $Value }) } } }
    function Get-Issue { @{ rule = (Get-Word); component = "$(Get-Name):$(Get-Word)/$(Get-Word)"; line = (Get-GeneratedNumber); message = (Get-Word) } }
    function Get-Report([object[]]$Issues = @()) { @{ total = $Issues.Count; issues = $Issues } }
    $script:noIssues = @()
    function Format-Issue($Issue) { $script:sonarIssueListing -f $Issue.rule, (Get-SonarComponentPath $Issue.component), $Issue.line, $Issue.message }
}

Describe 'ConvertFrom-SonarDate' {
    It 'reads an offset without a colon' {
        $moment = Get-Moment
        ConvertFrom-SonarDate -text (ConvertTo-SonarWire $moment) | Should -Be $moment
    }
    It 'reads a negative offset' {
        $moment = Get-Moment
        $local = $moment.ToOffset([TimeSpan]::FromMinutes(-(Get-GeneratedCount)))
        (ConvertFrom-SonarDate -text (ConvertTo-SonarWire $local)).UtcDateTime | Should -Be $moment.UtcDateTime
    }
}

Describe 'Get-SonarAnalysisScope' {
    It 'scopes a pull request analysis by its number' {
        $number = [string](Get-GeneratedNumber)
        Get-SonarAnalysisScope -PullRequest $number -Branch (Get-Word) | Should -BeExactly ($script:sonarPullRequestScope -f $number)
    }
    It 'scopes a branch analysis by its escaped name' {
        $branch = "$(Get-Word)/$(Get-Word)"
        Get-SonarAnalysisScope -PullRequest $null -Branch $branch | Should -BeExactly ($script:sonarBranchScope -f [Uri]::EscapeDataString($branch))
    }
    It 'control: names no scope when neither a pull request nor a branch is given' {
        Get-SonarAnalysisScope -PullRequest $null -Branch $null | Should -BeNullOrEmpty
    }
}

Describe 'Get-SonarAnalysisVerdict' {
    BeforeAll {
        function ConvertTo-Wire($Value) { Read-SonarResponse ($Value | ConvertTo-FixtureJson) }
    }
    BeforeEach { $script:scope = Get-Word }

    It 'passes a branch analysis holding code and no open issue' {
        $code = Get-GeneratedNumber
        $verdict = Get-SonarAnalysisVerdict -measures (ConvertTo-Wire (Get-Measure ([string]$code))) -report (ConvertTo-Wire (Get-Report)) -Scope $script:scope
        $verdict.Failed | Should -BeFalse
        $verdict.Lines | Should -Be @(($script:sonarCodeLine -f $code, $script:scope), ($script:sonarOpenIssuesLine -f $script:noIssues.Count, $script:scope))
    }
    It 'must-block: a branch analysis whose ncloc is zero fails before the issues are read' {
        $verdict = Get-SonarAnalysisVerdict -measures (ConvertTo-Wire (Get-Measure ([string]$script:sonarNoLines))) -report (ConvertTo-Wire (Get-Report)) -Scope $script:scope
        $verdict.Failed | Should -BeTrue
        $verdict.Lines | Should -Be @($script:sonarNoCodeLine -f $script:scope)
    }
    It 'must-block: a branch analysis with no ncloc measure fails' {
        $measures = ConvertTo-Wire @{ component = @{ measures = @() } }
        (Get-SonarAnalysisVerdict -measures $measures -report (ConvertTo-Wire (Get-Report)) -Scope $script:scope).Failed | Should -BeTrue
    }
    It 'control: a pull request analysis is judged on its issues alone' {
        $verdict = Get-SonarAnalysisVerdict -measures $null -report (ConvertTo-Wire (Get-Report)) -Scope $script:scope
        $verdict.Failed | Should -BeFalse
        $note, $null = $verdict.Lines
        $note | Should -BeExactly $script:sonarPullRequestNote
    }
    It 'must-block: an open issue fails and is named at its file and line' {
        $issue = Get-Issue
        $verdict = Get-SonarAnalysisVerdict -measures $null -report (ConvertTo-Wire (Get-Report @($issue))) -Scope $script:scope
        $verdict.Failed | Should -BeTrue
        $verdict.Lines | Should -Contain ($script:sonarIssueAnnotation -f (Get-SonarComponentPath $issue.component), $issue.line, $issue.rule, $issue.message)
    }
    It 'must-block: an issue Sonar files on no line is named at its file' {
        $issue = @{ rule = (Get-Word); component = "$(Get-Name):$(Get-Word)"; message = (Get-Word) }
        $verdict = Get-SonarAnalysisVerdict -measures $null -report (ConvertTo-Wire (Get-Report @($issue))) -Scope $script:scope
        $verdict.Failed | Should -BeTrue
        $verdict.Lines | Should -Contain ($script:sonarIssueAnnotation -f (Get-SonarComponentPath $issue.component), $null, $issue.rule, $issue.message)
    }
    It 'must-block: an issue search with no total fails' {
        $report = ConvertTo-Wire @{ issues = @() }
        (Get-SonarAnalysisVerdict -measures $null -report $report -Scope $script:scope).Failed | Should -BeTrue
    }
}

Describe 'Get-SonarBranchName' {
    BeforeAll {
        Mock Get-GateVariable { $script:runKind } -ParameterFilter { $Name -eq $script:gateRunKindVariable }
        Mock Get-GateMachineName { $script:machine }
    }
    BeforeEach {
        $script:runKind = $null
        $script:machine = Get-Name
    }

    It 'names a session gate''s branch for its machine' {
        Get-SonarBranchName | Should -Be ($script:sonarLocalBranchFormat -f $script:machine.ToLowerInvariant())
    }
    It 'names a triage gate''s branch for its machine' {
        $script:runKind = $script:gateTriageRunKind
        Get-SonarBranchName | Should -Be ($script:sonarTriageBranchFormat -f $script:machine.ToLowerInvariant())
    }
    It 'must-block: any other run kind fails the gate rather than analyze onto the operator''s branch' {
        $script:stopped = [Collections.Generic.List[string]]::new()
        Mock Stop-GateRun { $script:stopped.Add($name); throw $detail }
        $script:runKind = [cultureinfo]::InvariantCulture.TextInfo.ToTitleCase($script:gateTriageRunKind)
        $expected = $script:gateRunKindRefusal -f $script:gateRunKindVariable, $script:runKind, $script:gateTriageRunKind
        { Get-SonarBranchName } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
        $script:stopped | Should -Be $script:sonarBranchStep
    }
}

Describe 'Find-SonarScannerJavaHome' {
    BeforeAll {
        Mock Find-GateCommandPath { Join-Path (Join-Path $script:scannerHome (Get-Word)) (Get-Word) } -ParameterFilter { $Name -eq $script:sonarScannerCommand }
        Mock Test-GatePath { $script:existing -contains $Path }
    }
    BeforeEach {
        $script:scannerHome = Join-Path $TestDrive (Get-Word)
        $script:javaHome = Join-Path $script:scannerHome $script:sonarJreFolder
        $script:existing = @()
    }

    It 'must-not-find: no sonar-scanner on PATH yields none' {
        Mock Find-GateCommandPath { $null } -ParameterFilter { $Name -eq $script:sonarScannerCommand }
        Find-SonarScannerJavaHome | Should -BeNullOrEmpty
    }
    It 'must-not-find: a scanner with no jre beside it yields none' {
        Find-SonarScannerJavaHome | Should -BeNullOrEmpty
    }
    It 'the jre beside the scanner on PATH is found, whatever version names its folder' {
        $script:existing = @(Join-Path $script:javaHome $script:sonarJavaPath)
        Find-SonarScannerJavaHome | Should -BeExactly $script:javaHome
    }
}

Describe 'Test-SonarIssueReport' {
    BeforeAll {
        function Invoke-Report([string]$Branch = $script:branch, [DateTimeOffset]$Since = $script:since, [string]$Measures = $script:measures, [string]$Issues = $script:issues, [string]$Branches = $script:branches) {
            Test-SonarIssueReport -Name $script:step -branchesJson $Branches -measuresJson $Measures -issuesJson $Issues -branch $Branch -since $Since
        }
        Mock Use-GateModule { $script:modules.Add($module) }
        Mock Write-Row { }
        Mock Publish-GateLine { $script:published.Add($Text) }
        Mock Stop-GateRun { throw $detail }
    }
    BeforeEach {
        $script:modules = [Collections.Generic.List[string]]::new()
        $script:published = [Collections.Generic.List[string]]::new()
        $script:step = Get-Name
        $script:branch = Get-Word
        $script:analyzed = Get-Moment
        $script:since = $script:analyzed.AddSeconds(-(Get-GeneratedNumber))
        $script:lines = Get-GeneratedNumber
        $script:branches = @{ branches = @(@{ name = $script:branch; analysisDate = (ConvertTo-SonarWire $script:analyzed) }) } | ConvertTo-FixtureJson
        $script:measures = Get-Measure ([string]$script:lines) | ConvertTo-FixtureJson
        $script:issues = Get-Report | ConvertTo-FixtureJson
    }

    It 'passes a fresh analysis with no open issue' {
        Invoke-Report
        Should -Invoke Write-Row -ParameterFilter {
            $verdict -eq $script:gatePassVerdict -and $detail -eq ($script:sonarCleanDetail -f $script:branch, $script:lines, $script:analyzed.ToString($script:gateMomentFormat)) }
    }
    It 'records its own module, so an edit to GateSonar.ps1 reruns the Sonar step' {
        Invoke-Report
        $script:gateSonarModule | Should -BeExactly (Split-Path -Leaf ${function:Test-SonarIssueReport}.File)
        $script:modules | Should -Be $script:gateSonarModule
    }
    It 'prints each open issue and stops' {
        $script:first, $script:second = (Get-Issue), (Get-Issue)
        $open = @($script:first, $script:second)
        $expected = $script:sonarOpenIssuesDetail -f $open.Count, $script:branch
        { Invoke-Report -Issues (Get-Report $open | ConvertTo-FixtureJson) } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
        $script:published | Should -Be @((Format-Issue $script:first), (Format-Issue $script:second))
    }
    It 'stops on a branch SonarCloud holds no analysis of' {
        $other = Get-Word
        { Invoke-Report -Branch $other } | Should -Throw -ExpectedMessage (Get-Escaped ($script:sonarNoAnalysis -f $other))
    }
    It 'stops on an analysis older than this run' {
        $late = $script:analyzed.AddSeconds((Get-GeneratedNumber))
        $expected = $script:sonarStaleAnalysis -f $script:branch, $script:analyzed.ToString($script:gateMomentFormat), $late.ToString($script:gateMomentFormat)
        { Invoke-Report -Since $late } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
    }
    It 'counts an analysis in the run''s own second as fresh' {
        Invoke-Report -Since $script:analyzed.AddTicks((Get-GeneratedNumber -Maximum ([TimeSpan]::TicksPerSecond)))
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict }
    }
    It 'must-block: an analysis with no ncloc measure stops though it holds no open issue' {
        $measures = @{ component = @{ measures = @() } } | ConvertTo-FixtureJson
        { Invoke-Report -Measures $measures } | Should -Throw -ExpectedMessage (Get-Escaped ($script:sonarNoCode -f $script:branch))
    }
    It 'must-block: an analysis whose ncloc is zero stops though it holds no open issue' {
        { Invoke-Report -Measures (Get-Measure ([string]$script:sonarNoLines) | ConvertTo-FixtureJson) } | Should -Throw -ExpectedMessage (Get-Escaped ($script:sonarNoCode -f $script:branch))
    }
    It 'stops on a search that returned no total' {
        { Invoke-Report -Issues (@{ issues = @() } | ConvertTo-FixtureJson) } | Should -Throw -ExpectedMessage (Get-Escaped $script:sonarNoTotal)
    }
    It 'stops on a response that is not JSON' {
        { Invoke-Report -Branches (Get-Word) } | Should -Throw -ExpectedMessage "$(Get-Escaped ($script:sonarUnparsable -f $null))*"
    }
}

Describe 'Assert-SonarScanExit' {
    BeforeAll {
        Mock Use-GateModule { }
        Mock Write-Row { $script:rows.Add($verdict) }
        Mock Publish-GateLine { $script:published.Add($Text) }
        Mock Stop-GateRun { throw $detail }
        Mock Get-GateVariable { $script:token } -ParameterFilter { $Name -eq $script:sonarTokenVariable }
    }
    BeforeEach {
        $script:rows = [Collections.Generic.List[string]]::new()
        $script:published = [Collections.Generic.List[string]]::new()
        $script:step = Get-Name
        $script:projectKey = Get-Name
        $script:branch = Get-Word
        $script:token = Get-Word
        $script:exitCode = Get-GeneratedNumber
        $script:scope = Get-SonarAnalysisScope -Branch $script:branch
    }
    AfterEach { $global:LASTEXITCODE = $script:commandSucceeded }

    It 'must-send: the quality gate query carries SONAR_TOKEN as its basic credential' {
        $expected = "$($script:sonarAuthorizationScheme) " + [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes("$($script:token):"))
        $global:LASTEXITCODE = $script:exitCode
        { Assert-SonarScanExit -Name $script:step -projectKey $script:projectKey -branch $script:branch } | Should -Throw
        Should -Invoke Read-GateWebText -ParameterFilter { $Headers.Authorization -eq $expected }
    }
    It 'must-list: a red quality gate prints each failing condition and open issue and stops naming both counts' {
        $failed = @{ status = $script:sonarErrorStatus; metricKey = (Get-Word); comparator = (Get-Name); errorThreshold = [string](Get-GeneratedNumber); actualValue = [string](Get-GeneratedNumber) }
        $kept = @{ status = (Get-Name); metricKey = (Get-Word); comparator = (Get-Name); errorThreshold = [string](Get-GeneratedNumber); actualValue = [string](Get-GeneratedNumber) }
        $conditions = @($failed, $kept)
        $failing = @($conditions | Where-Object { $_.status -eq $script:sonarErrorStatus })
        $script:status = @{ projectStatus = @{ status = $script:sonarErrorStatus; conditions = $conditions } } | ConvertTo-FixtureJson
        $script:issue = Get-Issue
        $open = @($script:issue)
        $script:openIssues = Get-Report $open | ConvertTo-FixtureJson
        $script:gateUri = $script:sonarQualityGateUri -f $script:sonarServer, [Uri]::EscapeDataString($script:projectKey), $script:scope
        $script:issuesUri = Get-SonarIssuesUri -Server $script:sonarServer -ProjectKey $script:projectKey -Scope $script:scope
        Mock Read-GateWebText { $script:status } -ParameterFilter { $Uri -eq $script:gateUri }
        Mock Read-GateWebText { $script:openIssues } -ParameterFilter { $Uri -eq $script:issuesUri }
        $global:LASTEXITCODE = $script:exitCode
        $expected = $script:sonarRedGateDetail -f $script:exitCode, $script:sonarErrorStatus, $failing.Count, $open.Count
        { Assert-SonarScanExit -Name $script:step -projectKey $script:projectKey -branch $script:branch } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
        $script:failedLine = $script:sonarConditionListing -f $failed.metricKey, $failed.comparator, $failed.errorThreshold, $failed.actualValue
        $script:published | Should -Be @($script:failedLine, (Format-Issue $script:issue))
    }
    It 'control: a zero exit passes without querying SonarCloud' {
        $global:LASTEXITCODE = $script:commandSucceeded
        Assert-SonarScanExit -Name $script:step -projectKey $script:projectKey -branch $script:branch
        $script:rows | Should -Be $script:gatePassVerdict
        Should -Not -Invoke Read-GateWebText
    }
    It 'stops naming the exit when the quality gate cannot be read' {
        $reason = Get-Word
        Mock Read-GateWebText { throw $reason }
        $global:LASTEXITCODE = $script:exitCode
        $expected = $script:sonarUnreadableGate -f $script:exitCode, ($script:sonarQueryFailed -f $reason)
        { Assert-SonarScanExit -Name $script:step -projectKey $script:projectKey -branch $script:branch } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
    }
}

Describe 'Assert-NoOpenSonarIssue' {
    BeforeAll {
        Mock Use-GateModule { }
        Mock Stop-GateRun { throw $detail }
        Mock Test-SonarIssueReport { $script:judged.Add("$branchesJson $measuresJson $issuesJson") }
        Mock Get-GateVariable { Get-Word } -ParameterFilter { $Name -eq $script:sonarTokenVariable }
    }
    BeforeEach {
        $script:judged = [Collections.Generic.List[string]]::new()
        $script:step = Get-Name
        $script:projectKey = Get-Name
        $script:branch = Get-Word
        $script:since = Get-Moment
    }

    It 'queries the branch list, the lines of code and the open issues, then judges the report' {
        $scope = Get-SonarAnalysisScope -Branch $script:branch
        $script:branchesUri = $script:sonarBranchesUri -f $script:sonarServer, [Uri]::EscapeDataString($script:projectKey)
        $script:measuresUri = Get-SonarMeasuresUri -Server $script:sonarServer -ProjectKey $script:projectKey -Scope $scope
        $script:issuesUri = Get-SonarIssuesUri -Server $script:sonarServer -ProjectKey $script:projectKey -Scope $scope
        $script:branchesAnswer, $script:measuresAnswer, $script:issuesAnswer = (Get-Word), (Get-Word), (Get-Word)
        Mock Read-GateWebText { $script:branchesAnswer } -ParameterFilter { $Uri -eq $script:branchesUri }
        Mock Read-GateWebText { $script:measuresAnswer } -ParameterFilter { $Uri -eq $script:measuresUri }
        Mock Read-GateWebText { $script:issuesAnswer } -ParameterFilter { $Uri -eq $script:issuesUri }
        Assert-NoOpenSonarIssue -Name $script:step -projectKey $script:projectKey -branch $script:branch -since $script:since
        $script:judged | Should -Be "$($script:branchesAnswer) $($script:measuresAnswer) $($script:issuesAnswer)"
    }
    It 'stops when SonarCloud cannot be queried' {
        $reason = Get-Word
        Mock Read-GateWebText { throw $reason }
        { Assert-NoOpenSonarIssue -Name $script:step -projectKey $script:projectKey -branch $script:branch -since $script:since } |
            Should -Throw -ExpectedMessage (Get-Escaped ($script:sonarQueryFailed -f $reason))
    }
}
