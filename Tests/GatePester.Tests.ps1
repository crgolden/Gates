#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCoverage.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\PureCommands.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateIsolation.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Show-GateConsoleLine { throw [InvalidOperationException]::new() }
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    Mock Get-GateCommandLookupAction { throw [InvalidOperationException]::new() }
    Mock Set-GateCommandLookupAction { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Get-LastWord([object[]]$Words) {
        $last = $null
        foreach ($word in $Words) { $last = $word }
        $last
    }
    function Get-Duration { [TimeSpan]::FromSeconds((Get-GeneratedNumber)) }
    function Get-PrecedingLine { "`$$(Get-Word) = '$(Get-Word)'" }
    $script:pinsPath = Get-Folder
    $script:pinsText = ConvertTo-FixtureJson @{ powershellModules = @(@{ name = $script:pesterModuleName; version = [version]::new((Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)).ToString() }) }
    $script:files = @{}
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileText { $script:pinsText } -ParameterFilter { $Path -eq $script:pinsPath }
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock New-GateDirectory { }
    function Get-GateDependenciesPath { $script:pinsPath }
    function ConvertTo-PesterResult {
        param([string]$Result = $script:pesterPassed, [object[]]$Failed = @(), [object[]]$Containers = @(), [int]$FailedContainers, [object[]]$Tests = @(), [int]$Total = $script:total)
        [pscustomobject]@{ Result = $Result; Failed = $Failed; Containers = $Containers; FailedCount = $Failed.Count; TotalCount = $Total
            PassedCount = $Total - $Failed.Count; FailedContainersCount = $FailedContainers; Duration = Get-Duration; Tests = $Tests }
    }
    function ConvertTo-RanTest([string]$Path, [string]$Result = $script:pesterPassed, $ErrorRecord = $null) {
        [pscustomobject]@{ ExpandedPath = $Path; Result = $Result; Duration = Get-Duration; ErrorRecord = $ErrorRecord }
    }
    function ConvertTo-OneTestResult([object[]]$Tests = @(ConvertTo-RanTest $script:named)) {
        $none = @()
        [pscustomobject]@{ Result = $script:pesterPassed; Failed = $none; Containers = $none; FailedCount = $none.Count; TotalCount = $Tests.Count
            PassedCount = $Tests.Count; SkippedCount = $none.Count; FailedContainersCount = $none.Count; Duration = Get-Duration; Tests = $Tests }
    }
    function ConvertTo-TimedTest([string]$Path, [double]$Seconds, [string]$Result = $script:pesterPassed) {
        [pscustomobject]@{ ExpandedPath = $Path; Result = $Result; Duration = [TimeSpan]::FromSeconds($Seconds) }
    }
    function ConvertTo-Suite([string]$Item, [double]$Discovery, [double]$User, [double]$Framework, [string]$Result = $script:pesterPassed, $ErrorRecord) {
        [pscustomobject]@{ Result = $Result; Item = $Item; ErrorRecord = $ErrorRecord; Duration = [TimeSpan]::FromSeconds($Discovery + $User + $Framework)
            DiscoveryDuration = [TimeSpan]::FromSeconds($Discovery); UserDuration = [TimeSpan]::FromSeconds($User) }
    }
}

Describe 'Invoke-GatePesterSuite' {
    BeforeEach {
        Mock Import-GateModule { }
        Mock Show-GateConsoleLine { }
        $script:files = @{}
        $script:label = Get-Name
        $script:suite = Get-Folder
        $script:total = Get-GeneratedNumber
        $script:only = Get-Word
        $script:named = "$(Get-Word) $($script:only)"
        $through = @((Get-PrecedingLine), "$($script:pesterItCommand) '$($script:only)' {")
        $script:files = @{ $script:suite = (@($through) + @('}')) -join [Environment]::NewLine }
        $script:definitionLine = $through.Count
        $script:configurations = [Collections.Generic.List[object]]::new()
    }
    It 'must-isolate: an isolated run goes through the isolation hook, rooted at the repo it is given' {
        $root = Get-Folder
        $script:roots = [Collections.Generic.List[string]]::new()
        Mock Invoke-GateIsolated { $script:roots.Add($RepoRoot); [pscustomobject]@{ Value = (ConvertTo-PesterResult); Refusals = [string[]]@() } }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -RepoRoot $root -Isolated
        @($result.ExitCode) + @($script:roots) | Should -Be @($script:commandSucceeded, $root)
    }
    It 'must-fail: an isolated run whose hook refused a call fails naming the call, though every test passed' {
        $call = Get-Word
        $refused = @($call)
        Mock Invoke-GateIsolated { [pscustomobject]@{ Value = (ConvertTo-PesterResult); Refusals = [string[]]$refused } }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Isolated
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailMark + $call)
        Get-LastWord $result.Lines | Should -Be ($script:isolationFailedLine -f $script:label, $refused.Count)
    }
    It 'must-fail: an isolated probe whose hook refused a call fails naming the call, though its test passed' {
        $call = Get-Word
        Mock Invoke-GateIsolated { [pscustomobject]@{ Value = (ConvertTo-OneTestResult); Refusals = [string[]]@($call) } }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only -Isolated
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailMark + $call)
    }
    It 'control: a run that is not isolated never installs the isolation hook' {
        Mock Invoke-GatePester { ConvertTo-PesterResult }
        Mock Invoke-GateIsolated { throw [InvalidOperationException]::new() }
        (Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label).ExitCode | Should -Be $script:commandSucceeded
        Should -Not -Invoke Invoke-GateIsolated
    }
    It 'must-fail: an Invoke-Pester that returned no run fails the step naming that, and converts no coverage report' {
        Mock Invoke-GatePester { }
        Mock Write-SonarGenericCoverage { throw [InvalidOperationException]::new() }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -CoveragePaths @(Get-Folder) -CoverageReport (Get-Folder) -Sequential
        $result.ExitCode | Should -Be $script:commandFailed
        Get-LastWord $result.Lines | Should -Be ($script:pesterNoRunLine -f $script:label)
        Should -Not -Invoke Write-SonarGenericCoverage
    }
    It 'must-fail: a probe whose Invoke-Pester returned no run fails naming that' {
        Mock Invoke-GatePester { }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be $script:commandFailed
        Get-LastWord $result.Lines | Should -Be ($script:pesterNoRunLine -f $script:label)
    }
    It 'must-pass: every test passing returns 0 and a PASSED verdict last' {
        Mock Invoke-GatePester { ConvertTo-PesterResult }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be $script:commandSucceeded
        Get-LastWord $result.Lines | Should -BeLike ($script:pesterPassedLine -f $script:label, $script:total, '*')
    }
    It 'control: running the suites prints nothing, since Show-GatePesterResult does' {
        Mock Invoke-GatePester { ConvertTo-PesterResult -Result $script:pesterFailed -Failed @(ConvertTo-RanTest -Path (Get-Word) -Result $script:pesterFailed -ErrorRecord (Get-Word)) }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        Should -Not -Invoke Show-GateConsoleLine
    }
    It 'must-block: a failing test reports its FAIL line and returns 1' {
        $failing, $message = (Get-Word), (Get-Word)
        Mock Invoke-GatePester { ConvertTo-PesterResult -Result $script:pesterFailed -Failed @(ConvertTo-RanTest -Path $failing -Result $script:pesterFailed -ErrorRecord $message) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailRow -f $failing, $message)
    }
    It 'must-block: a suite that never loaded reports a FAIL line naming it, though no test failed' {
        $item, $message = (Get-Folder), (Get-Word)
        $script:broken = @(ConvertTo-Suite -Item $item -Result $script:pesterFailed -ErrorRecord $message)
        $script:noFailure = @()
        Mock Invoke-GatePester { ConvertTo-PesterResult -Result $script:pesterFailed -Failed $script:noFailure -Containers $script:broken -FailedContainers $script:broken.Count }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailRow -f $item, $message)
        Get-LastWord $result.Lines | Should -Be ($script:pesterFailedLine -f $script:label, $script:noFailure.Count, $script:total, $script:broken.Count)
    }
    It 'control: a passing suite reports no container FAIL line' {
        $loaded = ConvertTo-Suite -Item (Get-Folder)
        Mock Invoke-GatePester { ConvertTo-PesterResult -Containers @($loaded) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be $script:commandSucceeded
        @($result.Lines | Where-Object { $_.StartsWith($script:pesterFailMark, [StringComparison]::Ordinal) }) | Should -BeNullOrEmpty
    }
    It 'must-fail: a run that skipped a test fails, naming the skipped test' {
        $name = Get-Word
        $tests = @((ConvertTo-RanTest (Get-Word)), (ConvertTo-RanTest $name $script:pesterSkipped))
        Mock Invoke-GatePester { ConvertTo-PesterResult -Tests $tests }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailRow -f $name, $script:pesterSkipReason)
    }
    It 'control: a run with no skipped test passes' {
        Mock Invoke-GatePester { ConvertTo-PesterResult -Tests @(ConvertTo-RanTest (Get-Word)) }
        (Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label).ExitCode | Should -Be $script:commandSucceeded
    }
    It 'must-pass: every row of the definition named passing passes the probe, counting each row' {
        $tests = @((ConvertTo-RanTest $script:named), (ConvertTo-RanTest $script:named))
        Mock Invoke-GatePester { ConvertTo-OneTestResult $tests }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be $script:commandSucceeded
        Get-LastWord $result.Lines | Should -BeLike ($script:pesterProbePassedLine -f $script:label, $tests.Count, '*')
    }
    It 'must-fail: one row of the definition failing fails the probe, naming that row' {
        $message = Get-Word
        $broken = ConvertTo-RanTest -Path (Get-Word) -Result $script:pesterFailed -ErrorRecord $message
        Mock Invoke-GatePester { ConvertTo-OneTestResult @((ConvertTo-RanTest $script:named), $broken) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailRow -f $broken.ExpandedPath, $message)
    }
    It 'must-select: -Only runs the definition titled exactly so, by its file and the start line of its body' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-OneTestResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $script:configurations | ForEach-Object { "$($_.Filter.Line) $($_.Run.Path)" } |
            Should -Be "$($script:pesterLineFilter -f $script:suite, $script:definitionLine) $($script:suite)"
    }
    It 'must-block: a title naming no It block fails without running Pester' {
        Mock Invoke-GatePester { ConvertTo-OneTestResult }
        $missing = Get-Word
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $missing
        $result.ExitCode | Should -Be $script:commandFailed
        Get-LastWord $result.Lines | Should -Be ($script:pesterNoDefinitionLine -f $script:label, $missing, $script:suite)
        Should -Not -Invoke Invoke-GatePester
    }
    It 'must-block: a definition that ran no test fails the probe rather than passing on nothing' {
        Mock Invoke-GatePester { ConvertTo-OneTestResult @() }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be $script:commandFailed
        Get-LastWord $result.Lines | Should -Be ($script:pesterNoRowLine -f $script:label, $script:only)
    }
    It 'must-fail: the test named failing fails the probe, naming its error' {
        $message = Get-Word
        Mock Invoke-GatePester { ConvertTo-OneTestResult @(ConvertTo-RanTest -Path $script:named -Result $script:pesterFailed -ErrorRecord $message) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailRow -f $script:named, $message)
        Get-LastWord $result.Lines | Should -Be ($script:pesterProbeFailedLine -f $script:label, $script:pesterFailed.ToLowerInvariant())
    }
    It 'must-fail: the test named being skipped fails the probe, naming the rule' {
        Mock Invoke-GatePester { ConvertTo-OneTestResult @(ConvertTo-RanTest $script:named $script:pesterSkipped) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be $script:commandFailed
        $result.Lines | Should -Contain ($script:pesterFailRow -f $script:named, $script:pesterSkipReason)
    }
    It 'must-block: suites that hold no test fail rather than passing on nothing' {
        $script:none = @()
        Mock Invoke-GatePester { ConvertTo-PesterResult -Tests $script:none -Total $script:none.Count }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be $script:commandFailed
        Get-LastWord $result.Lines | Should -Be ($script:pesterNoTestLine -f $script:label)
    }
    It 'must-measure: Cobertura coverage of the named sources into the named report, with the profiler tracer and never breakpoints' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-PesterResult }
        $script:converted = [Collections.Generic.List[string]]::new()
        $script:made = [Collections.Generic.List[string]]::new()
        Mock Write-SonarGenericCoverage { $script:converted.Add($Report) }
        Mock New-GateDirectory { $script:made.Add($Path) }
        $folder = Get-Folder
        $script:report = Join-Path $folder (Get-Word)
        $script:source = Get-Folder
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -CoveragePaths @($script:source) -CoverageReport $script:report
        $script:configurations | ForEach-Object {
            $_.CodeCoverage.Enabled -and -not $_.CodeCoverage.UseBreakpoints -and $_.CodeCoverage.OutputFormat -eq $script:pesterCoverageFormat -and
            $_.CodeCoverage.OutputPath -eq (Get-CoberturaPath -Report $script:report) -and "$($_.CodeCoverage.Path)" -eq $script:source
        } | Should -Be $true
        $script:made | Should -Be $folder
        $script:converted | Should -Be $script:report
    }
    It 'must-run: one Invoke-Pester call runs every suite of the step' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-PesterResult }
        $script:suites = @((Get-Folder), (Get-Folder))
        $null = Invoke-GatePesterSuite -Suites $script:suites -Label $script:label
        $script:configurations | ForEach-Object { "$($_.Run.Path)" } | Should -Be "$script:suites"
    }
    It 'control: a probe of one test measures no coverage and never runs in parallel' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-OneTestResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only -CoveragePaths @(Get-Folder) -CoverageReport (Get-Folder) -Throttle (Get-GeneratedNumber)
        $script:configurations | ForEach-Object { -not $_.CodeCoverage.Enabled -and -not $_.Run.Parallel } | Should -Be $true
        Should -Not -Invoke New-GateDirectory
    }
    It 'control: a run given no sources measures no coverage' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $script:configurations | ForEach-Object { -not $_.CodeCoverage.Enabled } | Should -Be $true
    }
    It 'must-block: no suite at all fails rather than passing on nothing' {
        Mock Invoke-GatePester { ConvertTo-PesterResult }
        $result = Invoke-GatePesterSuite -Suites @() -Label $script:label
        $result.ExitCode | Should -Be $script:commandFailed
        Get-LastWord $result.Lines | Should -Be ($script:pesterNoSuiteLine -f $script:label)
        Should -Not -Invoke Invoke-GatePester
    }
    It 'must-spread: a full run runs its files in parallel, at most the throttle it is given at once' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-PesterResult }
        $script:throttle = Get-GeneratedNumber
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Throttle $script:throttle
        $script:configurations | ForEach-Object { $_.Run.Parallel -and $_.Run.ParallelThrottleLimit -eq $script:throttle } | Should -Be $true
    }
    It 'must-hold: a step told to stay sequential runs every file in this session, whatever its throttle' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Throttle (Get-GeneratedNumber) -Sequential
        $script:configurations | ForEach-Object { -not $_.Run.Parallel } | Should -Be $true
    }
    It 'must-root: the run reads coverage paths against the repo it is given' {
        Mock Invoke-GatePester { $script:configurations.Add($Configuration); ConvertTo-PesterResult }
        $script:root = Get-Folder
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -RepoRoot $script:root
        $script:configurations | ForEach-Object { $_.Run.RepoRoot } | Should -Be $script:root
    }
}

Describe 'Get-GatePesterReportLine' {
    BeforeEach { $script:total = Get-GeneratedNumber }
    It 'must-time: each suite''s line names its discovery, test and framework time' {
        $name = Get-Word
        $discovery, $user, $framework = (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)
        $suite = ConvertTo-Suite -Item (Join-Path $TestDrive $name) -Discovery $discovery -User $user -Framework $framework
        Get-GatePesterReportLine -Result (ConvertTo-PesterResult -Containers @($suite)) | Should -Be ($script:pesterTimeLine -f $suite.Duration.TotalSeconds, $name, $discovery, $user, $framework)
    }
    It 'must-rank: the slowest tests only, slowest first' {
        $base = Get-GeneratedNumber
        $fastest = ConvertTo-TimedTest (Get-Word) $base
        $slow = @([Linq.Enumerable]::Range($base + $base, $script:pesterSlowCount) | ForEach-Object { ConvertTo-TimedTest (Get-Word) $_ })
        $lines = @(Get-GatePesterReportLine -Result (ConvertTo-PesterResult -Tests (@($fastest) + $slow)))
        $lines | Should -HaveCount $script:pesterSlowCount
        $slowest = Get-LastWord $slow
        $first, $null = $lines
        $first | Should -Be ($script:pesterSlowLine -f $slowest.Duration.TotalSeconds, $slowest.ExpandedPath)
        $lines | Should -Not -Contain ($script:pesterSlowLine -f $fastest.Duration.TotalSeconds, $fastest.ExpandedPath)
    }
    It 'must-block: a test that never ran is no SLOW row' {
        $ran = ConvertTo-TimedTest (Get-Word) (Get-GeneratedNumber)
        $notRun = ConvertTo-TimedTest -Path (Get-Word) -Seconds (Get-GeneratedNumber) -Result $script:pesterNotRun
        Get-GatePesterReportLine -Result (ConvertTo-PesterResult -Tests @($ran, $notRun)) | Should -Be ($script:pesterSlowLine -f $ran.Duration.TotalSeconds, $ran.ExpandedPath)
    }
}

Describe 'ConvertTo-GatePesterSuiteRecord' {
    It 'must-sum: discovery, test and suite time over every suite of a parallel run' {
        $script:total = Get-GeneratedNumber
        $first = ConvertTo-Suite -Item (Get-Folder) -Discovery (Get-GeneratedNumber) -User (Get-GeneratedNumber) -Framework (Get-GeneratedNumber)
        $second = ConvertTo-Suite -Item (Get-Folder) -Discovery (Get-GeneratedNumber) -User (Get-GeneratedNumber) -Framework (Get-GeneratedNumber)
        $record = ConvertTo-GatePesterSuiteRecord -Result (ConvertTo-PesterResult -Containers @($first, $second))
        $record.suites | Should -Be ($first.Duration.TotalSeconds + $second.Duration.TotalSeconds)
        $record.discovery | Should -Be ($first.DiscoveryDuration.TotalSeconds + $second.DiscoveryDuration.TotalSeconds)
        $record.user | Should -Be ($first.UserDuration.TotalSeconds + $second.UserDuration.TotalSeconds)
    }
}

Describe 'Get-GatePesterSplitLine' {
    It 'must-split: framework time comes from the summed suite times, never from the shorter wall time of a parallel run' {
        $discovery, $user, $framework, $run, $outside = (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)
        $suites = $discovery + $user + $framework
        $record = @{ suites = $suites; discovery = $discovery; user = $user; seconds = $run }
        $wall = [TimeSpan]::FromSeconds($run + $outside)
        Get-GatePesterSplitLine -Record $record -Wall $wall | Should -Be ($script:pesterSplitLine -f $wall.TotalSeconds, $run, $suites, $discovery, $user, $framework, $outside)
    }
}

Describe 'Get-PesterDefinitionLine' {
    BeforeEach {
        $script:title = Get-Word
        $script:column = Get-Name
    }
    It 'must-find: the start line of the body of the It titled exactly so, never another It' {
        $through = @((Get-PrecedingLine), "$($script:pesterItCommand) '$($script:title)' {")
        $text = (@($through) + @('}', "$($script:pesterItCommand) '$(Get-Word)' {", '}')) -join [Environment]::NewLine
        Get-PesterDefinitionLine -Text $text -Title $script:title | Should -Be $through.Count
    }
    It 'control: the same title later in the file is never found ahead of the first' {
        $text = @"
$($script:pesterItCommand) '$(Get-Word)' {
}
"@
        Get-PesterDefinitionLine -Text $text -Title $script:title | Should -BeNullOrEmpty
    }
    It 'must-find: an It whose title is given through its Name parameter' {
        $through = @((Get-PrecedingLine), "$($script:pesterItCommand) -$($script:pesterNameParameter) '$($script:title)' {")
        $text = (@($through) + @('}')) -join [Environment]::NewLine
        Get-PesterDefinitionLine -Text $text -Title $script:title | Should -Be $through.Count
    }
    It 'must-find: a data-driven It named by its title as written, template included' {
        $written = "$($script:title) <$($script:column)>"
        $definition = @"
$($script:pesterItCommand) '$written' -ForEach @(@{ $($script:column) = '$(Get-Word)' }) {
"@
        $through = @((Get-PrecedingLine), $definition)
        $text = (@($through) + @('}')) -join [Environment]::NewLine
        Get-PesterDefinitionLine -Text $text -Title $written | Should -Be $through.Count
    }
    It 'control: an It whose title only starts with the name is another test' {
        $text = @"
$($script:pesterItCommand) '$($script:title) $(Get-Word)' {
}
"@
        Get-PesterDefinitionLine -Text $text -Title $script:title | Should -BeNullOrEmpty
    }
    It 'control: a title quoted inside a string is text, never a definition' {
        $text = @"
`$$(Get-Word) = "$($script:pesterItCommand) '$($script:title)' { }"
"@
        Get-PesterDefinitionLine -Text $text -Title $script:title | Should -BeNullOrEmpty
    }
}

Describe 'Show-GatePesterResult' {
    BeforeEach {
        $script:printed = [Collections.Generic.List[string]]::new()
        Mock Show-GateConsoleLine { $script:printed.Add($Text) }
    }
    It 'must-print: every line of the result in order' {
        $lines = @((Get-Word), (Get-Word))
        Show-GatePesterResult -Result ([pscustomobject]@{ ExitCode = $script:commandFailed; Lines = $lines })
        @($script:printed) | Should -Be $lines
    }
    It 'control: a result holding no line prints nothing' {
        Show-GatePesterResult -Result ([pscustomobject]@{ ExitCode = $script:commandFailed; Lines = @() })
        $script:printed | Should -BeNullOrEmpty
    }
}

Describe 'Get-PesterItTitle' {
    It 'must-read: a title holding an apostrophe, written doubled in a single-quoted It, as the apostrophe' {
        $first, $second = (Get-Word), (Get-Word)
        $through = @((Get-PrecedingLine), "$($script:pesterItCommand) '$first''$second' {")
        $text = (@($through) + @('}')) -join [Environment]::NewLine
        Get-PesterDefinitionLine -Text $text -Title "$first'$second" | Should -Be $through.Count
    }
}
