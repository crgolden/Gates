#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCoverage.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Show-GateConsoleLine { throw [InvalidOperationException]::new() }
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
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
            PassedCount = $Total - $Failed.Count; FailedContainersCount = $FailedContainers; Duration = [TimeSpan]::FromSeconds(1); Tests = $Tests }
    }
    function ConvertTo-RanTest([string]$Path, [string]$Result = $script:pesterPassed, $ErrorRecord = $null) {
        [pscustomobject]@{ ExpandedPath = $Path; Result = $Result; Duration = [TimeSpan]::FromSeconds(1); ErrorRecord = $ErrorRecord }
    }
    function ConvertTo-OneTestResult([object[]]$Tests = @(ConvertTo-RanTest $script:named)) {
        [pscustomobject]@{ Result = $script:pesterPassed; Failed = @(); Containers = @(); FailedCount = 0; TotalCount = $Tests.Count
            PassedCount = $Tests.Count; SkippedCount = 0; FailedContainersCount = 0; Duration = [TimeSpan]::FromSeconds(1); Tests = $Tests }
    }
    function ConvertTo-TimedTest([string]$Path, [double]$Seconds, [string]$Result = $script:pesterPassed) {
        [pscustomobject]@{ ExpandedPath = $Path; Result = $Result; Duration = [TimeSpan]::FromSeconds($Seconds) }
    }
    function ConvertTo-Suite([string]$Item, [double]$Discovery, [double]$User, [double]$Framework) {
        [pscustomobject]@{ Result = $script:pesterPassed; Item = $Item; ErrorRecord = $null; Duration = [TimeSpan]::FromSeconds($Discovery + $User + $Framework)
            DiscoveryDuration = [TimeSpan]::FromSeconds($Discovery); UserDuration = [TimeSpan]::FromSeconds($User) }
    }
}

Describe 'Invoke-GatePesterSuite' {
    BeforeEach {
        Mock Import-Module { }
        Mock Show-GateConsoleLine { }
        $script:files = @{}
        $script:label = Get-Name
        $script:suite = Get-Folder
        $script:total = Get-GeneratedNumber
        $script:only = Get-Word
        $script:named = "$(Get-Word) $($script:only)"
    }
    It 'must-pass: every test passing returns 0 and a PASSED verdict last' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be 0
        $result.Lines[-1] | Should -BeLike ($script:pesterPassedLine -f $script:label, $script:total, '*')
    }
    It 'control: running the suites prints nothing, since Show-GatePesterResult does' {
        Mock Invoke-Pester { ConvertTo-PesterResult -Result $script:pesterFailed -Failed @(ConvertTo-RanTest -Path (Get-Word) -Result $script:pesterFailed -ErrorRecord (Get-Word)) }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        Should -Invoke Show-GateConsoleLine -Times 0 -Exactly
    }
    It 'must-block: a failing test reports its FAIL line and returns 1' {
        $failing, $message = (Get-Word), (Get-Word)
        Mock Invoke-Pester { ConvertTo-PesterResult -Result $script:pesterFailed -Failed @(ConvertTo-RanTest -Path $failing -Result $script:pesterFailed -ErrorRecord $message) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain ($script:pesterFailRow -f $failing, $message)
    }
    It 'must-block: a suite that never loaded reports a FAIL line naming it, though no test failed' {
        $item, $message = (Get-Folder), (Get-Word)
        $broken = [pscustomobject]@{ Result = $script:pesterFailed; Item = $item; ErrorRecord = $message }
        Mock Invoke-Pester { ConvertTo-PesterResult -Result $script:pesterFailed -Containers @($broken) -FailedContainers 1 }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain ($script:pesterFailRow -f $item, $message)
        $result.Lines[-1] | Should -Be ($script:pesterFailedLine -f $script:label, 0, $script:total, 1)
    }
    It 'control: a passing suite reports no container FAIL line' {
        $loaded = [pscustomobject]@{ Result = $script:pesterPassed; Item = (Get-Folder); ErrorRecord = $null }
        Mock Invoke-Pester { ConvertTo-PesterResult -Containers @($loaded) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be 0
        @($result.Lines | Where-Object { $_.StartsWith($script:pesterFailMark, [StringComparison]::Ordinal) }) | Should -BeNullOrEmpty
    }
    It 'must-fail: a run that skipped a test fails, naming the skipped test' {
        $name = Get-Word
        $tests = @((ConvertTo-RanTest (Get-Word)), (ConvertTo-RanTest $name $script:pesterSkipped))
        Mock Invoke-Pester { ConvertTo-PesterResult -Tests $tests }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain ($script:pesterFailRow -f $name, $script:pesterSkipReason)
    }
    It 'control: a run with no skipped test passes' {
        Mock Invoke-Pester { ConvertTo-PesterResult -Tests @(ConvertTo-RanTest (Get-Word)) }
        (Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label).ExitCode | Should -Be 0
    }
    It 'must-block: -Only naming more than one test fails, since a probe runs exactly one' {
        $tests = @((ConvertTo-RanTest "$(Get-Word) $($script:only)"), (ConvertTo-RanTest "$(Get-Word) $($script:only)"))
        Mock Invoke-Pester { ConvertTo-OneTestResult $tests }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -Be ($script:pesterProbeCountLine -f $script:label, $script:only, $tests.Count, $tests.Count)
    }
    It 'must-fail: a row that ran beside the one test named fails the probe, since a probe runs exactly one' {
        $tests = @((ConvertTo-RanTest $script:named), (ConvertTo-RanTest (Get-Word)))
        Mock Invoke-Pester { ConvertTo-OneTestResult $tests }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -Be ($script:pesterProbeCountLine -f $script:label, $script:only, 1, $tests.Count)
    }
    It 'must-fail: the test named failing fails the probe, naming its error' {
        $message = Get-Word
        Mock Invoke-Pester { ConvertTo-OneTestResult @(ConvertTo-RanTest -Path $script:named -Result $script:pesterFailed -ErrorRecord $message) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain ($script:pesterFailRow -f $script:named, $message)
        $result.Lines[-1] | Should -Be ($script:pesterProbeFailedLine -f $script:label, $script:pesterFailed.ToLowerInvariant())
    }
    It 'must-fail: the test named being skipped fails the probe, naming the rule' {
        Mock Invoke-Pester { ConvertTo-OneTestResult @(ConvertTo-RanTest $script:named $script:pesterSkipped) }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain ($script:pesterFailRow -f $script:named, $script:pesterSkipReason)
    }
    It 'control: -Only naming exactly one test passes' {
        Mock Invoke-Pester { ConvertTo-OneTestResult }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $result.ExitCode | Should -Be 0
        $result.Lines[-1] | Should -BeLike ($script:pesterProbePassedLine -f $script:label, 1, '*')
    }
    It 'must-find: -Only discovers only the suite files whose text holds the test' {
        $holding, $other = (Get-Folder), (Get-Folder)
        $script:files = @{ $holding = $script:only; $other = Get-Word }
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @($holding, $other) -Label $script:label -Only $script:only
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { "$($Configuration.Run.Path.Value)" -eq $holding }
    }
    It 'must-find: -Only filters the run to the tests whose full name holds its text, and nothing else' {
        Mock Invoke-Pester { $script:seenFilter = @($Configuration.Filter.FullName.Value); ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only
        $script:seenFilter | Should -Be @("*$($script:only)*")
    }
    It 'must-block: suites that hold no test fail rather than passing on nothing' {
        $script:total = 0
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $result = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -Be ($script:pesterNoTestLine -f $script:label)
    }
    It 'must-measure: Cobertura coverage of the named sources into the named report, with the profiler tracer and never breakpoints' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        Mock Write-SonarGenericCoverage { 1 }
        $folder = Get-Folder
        $script:report = Join-Path $folder (Get-Word)
        $script:source = Get-Folder
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -CoveragePaths @($script:source) -CoverageReport $script:report
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter {
            $Configuration.CodeCoverage.Enabled.Value -and -not $Configuration.CodeCoverage.UseBreakpoints.Value -and $Configuration.CodeCoverage.OutputFormat.Value -eq $script:pesterCoverageFormat -and
            $Configuration.CodeCoverage.OutputPath.Value -eq (Get-CoberturaPath -Report $script:report) -and "$($Configuration.CodeCoverage.Path.Value)" -eq $script:source
        }
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq $folder }
        Should -Invoke Write-SonarGenericCoverage -Times 1 -Exactly -ParameterFilter { $Report -eq $script:report }
    }
    It 'must-run: one Invoke-Pester call runs every suite of the step' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $script:suites = @((Get-Folder), (Get-Folder))
        $null = Invoke-GatePesterSuite -Suites $script:suites -Label $script:label
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { "$($Configuration.Run.Path.Value)" -eq "$script:suites" }
    }
    It 'control: a probe of one test measures no coverage and never runs in parallel' {
        Mock Invoke-Pester { ConvertTo-OneTestResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Only $script:only -CoveragePaths @(Get-Folder) -CoverageReport (Get-Folder) -Throttle (Get-GeneratedNumber)
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { -not $Configuration.CodeCoverage.Enabled.Value -and -not $Configuration.Run.Parallel.Value }
        Should -Invoke New-GateDirectory -Times 0
    }
    It 'control: a run given no sources measures no coverage' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { -not $Configuration.CodeCoverage.Enabled.Value }
    }
    It 'must-block: no suite at all fails rather than passing on nothing' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $result = Invoke-GatePesterSuite -Suites @() -Label $script:label
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -Be ($script:pesterNoSuiteLine -f $script:label)
        Should -Invoke Invoke-Pester -Times 0
    }
    It 'must-spread: a full run runs its files in parallel, at most the throttle it is given at once' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $script:throttle = Get-GeneratedNumber
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Throttle $script:throttle
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { $Configuration.Run.Parallel.Value -and $Configuration.Run.ParallelThrottleLimit.Value -eq $script:throttle }
    }
    It 'must-hold: a step told to stay sequential runs every file in this session, whatever its throttle' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -Throttle (Get-GeneratedNumber) -Sequential
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { -not $Configuration.Run.Parallel.Value }
    }
    It 'must-root: the run reads coverage paths against the repo it is given' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $script:root = Get-Folder
        $null = Invoke-GatePesterSuite -Suites @($script:suite) -Label $script:label -RepoRoot $script:root
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { $Configuration.Run.RepoRoot.Value -eq $script:root }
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
        $tests = @(1..($script:pesterSlowCount + 1) | ForEach-Object { ConvertTo-TimedTest (Get-Word) $_ })
        $lines = @(Get-GatePesterReportLine -Result (ConvertTo-PesterResult -Tests $tests))
        $lines.Count | Should -Be $script:pesterSlowCount
        $lines[0] | Should -Be ($script:pesterSlowLine -f $tests[-1].Duration.TotalSeconds, $tests[-1].ExpandedPath)
        $lines | Should -Not -Contain ($script:pesterSlowLine -f $tests[0].Duration.TotalSeconds, $tests[0].ExpandedPath)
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

Describe 'Test-PesterDataTable' {
    BeforeEach {
        $script:column = Get-Name
    }
    It 'must-find: an It that takes its rows through ForEach' {
        $text = @"
$($script:pesterItCommand) '$(Get-Word) <$($script:column)>' -$($script:pesterTableParameters[0]) @(@{ $($script:column) = '$(Get-Word)' }) { }
"@
        Test-PesterDataTable -Text $text | Should -BeTrue
    }
    It 'must-find: an It that takes its rows through TestCases' {
        $text = @"
$($script:pesterItCommand) '$(Get-Word) <$($script:column)>' -$($script:pesterTableParameters[-1]) @(@{ $($script:column) = '$(Get-Word)' }) { }
"@
        Test-PesterDataTable -Text $text | Should -BeTrue
    }
    It 'control: an It written as its own row is no table' {
        $text = @"
$($script:pesterItCommand) '$(Get-Word)' { }
"@
        Test-PesterDataTable -Text $text | Should -BeFalse
    }
    It 'control: a table quoted inside a string is text, never a table' {
        $text = @"
`$$(Get-Word) = "$($script:pesterItCommand) '$(Get-Word) <$($script:column)>' -$(Get-Random -InputObject $script:pesterTableParameters) @(@{ $($script:column) = '$(Get-Word)' }) { }"
"@
        Test-PesterDataTable -Text $text | Should -BeFalse
    }
}

Describe 'Show-GatePesterResult' {
    BeforeEach {
        $script:printed = [Collections.Generic.List[string]]::new()
        Mock Show-GateConsoleLine { $script:printed.Add($Text) }
    }
    It 'must-print: every line of the result in order' {
        $lines = @((Get-Word), (Get-Word))
        Show-GatePesterResult -Result ([pscustomobject]@{ ExitCode = 1; Lines = $lines })
        @($script:printed) | Should -Be $lines
    }
    It 'control: a result holding no line prints nothing' {
        Show-GatePesterResult -Result ([pscustomobject]@{ ExitCode = 1; Lines = @() })
        $script:printed.Count | Should -Be 0
    }
}

Describe 'Test-SuiteNamesTest' {
    BeforeEach {
        $script:first, $script:second = (Get-Word), (Get-Word)
        $script:suite = Get-Folder
        $script:files = @{ $script:suite = @"
$($script:pesterItCommand) '$($script:first)''$($script:second)' { }
"@ }
    }
    It 'must-pass: a name holding an apostrophe finds the suite that writes it doubled in a single-quoted It' {
        Test-SuiteNamesTest -Suite $script:suite -Name "$($script:first)'$($script:second)" | Should -BeTrue
    }
    It 'control: a name the suite does not hold finds nothing' {
        Test-SuiteNamesTest -Suite $script:suite -Name "$(Get-Word)'$($script:second)" | Should -BeFalse
    }
    It 'control: a suite that does not exist holds nothing' {
        Test-SuiteNamesTest -Suite (Get-Folder) -Name "$($script:first)'$($script:second)" | Should -BeFalse
    }
}
