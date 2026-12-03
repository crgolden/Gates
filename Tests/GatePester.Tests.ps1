#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCoverage.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePester.ps1')
    Mock Get-GateChildFile { throw 'a unit row reached Get-GateChildFile without faking it' }
    Mock Write-GateFileText { throw 'a unit row reached Write-GateFileText without faking it' }
    $script:pinsPath = 'C:\w\gate-dependencies.json'
    $script:pinsText = @{ powershellModules = @(@{ name = 'Pester'; version = [string](Get-Module Pester).Version }) } | ConvertTo-Json -Depth 4
    $script:files = @{}
    Mock Read-GateFileText { if ($Path -eq $script:pinsPath) { $script:pinsText } else { $script:files[$Path] } }
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock New-GateDirectory { }
    function Get-GateDependenciesPath { $script:pinsPath }
    function ConvertTo-PesterResult {
        param([string]$Result = 'Passed', [object[]]$Failed = @(), [object[]]$Containers = @(), [int]$FailedContainers = 0, [object[]]$Tests = @())
        [pscustomobject]@{ Result = $Result; Failed = $Failed; Containers = $Containers; FailedCount = $Failed.Count; TotalCount = 3
            PassedCount = 3 - $Failed.Count; FailedContainersCount = $FailedContainers; Duration = [TimeSpan]::FromSeconds(1); Tests = $Tests }
    }
    function ConvertTo-RanTest {
        param([string]$Path)
        [pscustomobject]@{ ExpandedPath = $Path; Result = 'Passed'; Duration = [TimeSpan]::FromSeconds(1) }
    }
    function ConvertTo-OneTestResult {
        param([object[]]$Tests = @(ConvertTo-RanTest 'Suite.the one row'))
        [pscustomobject]@{ Result = 'Passed'; Failed = @(); Containers = @(); FailedCount = 0; TotalCount = $Tests.Count
            PassedCount = $Tests.Count; SkippedCount = 0; FailedContainersCount = 0; Duration = [TimeSpan]::FromSeconds(1); Tests = $Tests }
    }
    function ConvertTo-TimedTest {
        param([string]$Path, [double]$Seconds)
        [pscustomobject]@{ ExpandedPath = $Path; Duration = [TimeSpan]::FromSeconds($Seconds) }
    }
}

Describe 'Invoke-GatePesterSuite' {
    BeforeEach {
        Mock Import-Module { }
        Mock Write-Host { }
    }

    It 'returns 0 and a PASSED verdict last when every test passes' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        $result.ExitCode | Should -Be 0
        $result.Lines[-1] | Should -BeLike 'GATE PESTER: PASSED (3 tests*'
    }
    It 'control: running the suites prints nothing, since Show-GatePesterResult does' {
        Mock Invoke-Pester { ConvertTo-PesterResult -Result 'Failed' -Failed @([pscustomobject]@{ ExpandedPath = 'Suite.row'; ErrorRecord = 'expected 1' }) }
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        Should -Invoke Write-Host -Times 0 -Exactly
    }
    It 'must-block: a failing test reports its FAIL line and returns 1' {
        Mock Invoke-Pester { ConvertTo-PesterResult -Result 'Failed' -Failed @([pscustomobject]@{ ExpandedPath = 'Suite.row'; ErrorRecord = 'expected 1' }) }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain 'FAIL  Suite.row: expected 1'
    }
    It 'must-block: a suite that never loaded (a parse error) reports a FAIL line naming it, though no test failed' {
        $broken = [pscustomobject]@{ Result = 'Failed'; Item = 'C:\t\Broken.Tests.ps1'; ErrorRecord = 'Missing argument in parameter list.' }
        Mock Invoke-Pester { ConvertTo-PesterResult -Result 'Failed' -Containers @($broken) -FailedContainers 1 }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain 'FAIL  C:\t\Broken.Tests.ps1: Missing argument in parameter list.'
        $result.Lines[-1] | Should -BeLike '*1 suite(s) that did not load or run*'
    }
    It 'control: a passing suite reports no container FAIL line' {
        $loaded = [pscustomobject]@{ Result = 'Passed'; Item = 'C:\t\Good.Tests.ps1'; ErrorRecord = $null }
        Mock Invoke-Pester { ConvertTo-PesterResult -Containers @($loaded) }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        $result.ExitCode | Should -Be 0
        @($result.Lines | Where-Object { $_ -like 'FAIL *' }) | Should -BeNullOrEmpty
    }
    It 'names the time of each suite and the five slowest tests, slowest first' {
        $suite = [pscustomobject]@{ Result = 'Passed'; Item = 'C:\t\Good.Tests.ps1'; ErrorRecord = $null; Duration = [TimeSpan]::FromSeconds(4)
            DiscoveryDuration = [TimeSpan]::FromSeconds(1); UserDuration = [TimeSpan]::FromSeconds(3) }
        $tests = @(1..6 | ForEach-Object { ConvertTo-TimedTest "Suite.row$_" $_ })
        Mock Invoke-Pester { ConvertTo-PesterResult -Containers @($suite) -Tests $tests }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        $result.ExitCode | Should -Be 0
        @($result.Lines | Where-Object { $_ -like 'TIME *4.00s  Good.Tests.ps1 (discovery 1.00s, setup and tests 3.00s, framework 0.00s)' }).Count | Should -Be 1
        $slow = @($result.Lines | Where-Object { $_ -like 'SLOW *' })
        $slow.Count | Should -Be 5
        $slow[0] | Should -BeLike 'SLOW *6.00s  Suite.row6'
        @($slow | Where-Object { $_ -like 'SLOW *Suite.row1' }) | Should -BeNullOrEmpty
    }
    It 'must-fail: a run that skipped a test fails, naming the skipped test' {
        $name = "Suite.$(New-Guid)"
        $tests = @((ConvertTo-RanTest 'Suite.ran'), [pscustomobject]@{ ExpandedPath = $name; Result = 'Skipped'; Duration = [TimeSpan]::Zero })
        Mock Invoke-Pester { ConvertTo-PesterResult -Tests $tests }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        $result.ExitCode | Should -Be 1
        @($result.Lines | Where-Object { $_ -like "FAIL  $name*skipped*" }) | Should -HaveCount 1
    }
    It 'control: a run with no skipped test passes' {
        Mock Invoke-Pester { ConvertTo-PesterResult -Tests @(ConvertTo-RanTest 'Suite.ran') }
        (Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE').ExitCode | Should -Be 0
    }
    It 'must-block: a test that never ran is no SLOW row' {
        $suite = [pscustomobject]@{ Item = 'Good.Tests.ps1'; Result = 'Passed'; Duration = [TimeSpan]::FromSeconds(4)
            DiscoveryDuration = [TimeSpan]::FromSeconds(1); UserDuration = [TimeSpan]::FromSeconds(3) }
        $notRun = [pscustomobject]@{ ExpandedPath = "Suite.$(New-Guid)"; Result = 'NotRun'; Duration = [TimeSpan]::Zero }
        Mock Invoke-Pester { ConvertTo-PesterResult -Containers @($suite) -Tests @((ConvertTo-TimedTest 'Suite.ran' 2), $notRun) }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        @($result.Lines | Where-Object { $_ -like 'SLOW *' }) | Should -Be @('SLOW     2.00s  Suite.ran')
    }
    It 'must-block: -Only selecting more than one test fails, since a probe runs exactly one' {
        Mock Invoke-Pester { ConvertTo-OneTestResult @((ConvertTo-RanTest 'Suite.row 1'), (ConvertTo-RanTest 'Suite.row 2'), (ConvertTo-RanTest 'Suite.row 3')) }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only 'row'
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -BeLike "HOOKS PESTER: FAILED ('row' selects 3 tests*"
    }
    It 'must-fail: a data row that ran beside the one test named fails the probe, since a probe runs exactly one' {
        Mock Invoke-Pester { ConvertTo-OneTestResult @((ConvertTo-RanTest 'Suite.the one row'), (ConvertTo-RanTest "Suite.$(New-Guid)")) }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only 'the one row'
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -BeLike "HOOKS PESTER: FAILED ('the one row' selects 1 tests and 2 ran*"
    }
    It 'must-fail: a row that failed beside the passing test named fails the probe' {
        $beside = [pscustomobject]@{ ExpandedPath = "Suite.$(New-Guid)"; Result = 'Failed'; Duration = [TimeSpan]::Zero; ErrorRecord = "$(New-Guid)" }
        Mock Invoke-Pester { (ConvertTo-OneTestResult @((ConvertTo-RanTest 'Suite.the one row'), $beside)) | Add-Member -NotePropertyName Result -NotePropertyValue 'Failed' -Force -PassThru }
        (Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only 'the one row').ExitCode | Should -Be 1
    }
    It 'must-fail: the test named failing fails the probe, naming its error' {
        $error1 = "expected $(New-Guid)"
        $named = [pscustomobject]@{ ExpandedPath = 'Suite.the one row'; Result = 'Failed'; Duration = [TimeSpan]::Zero; ErrorRecord = $error1 }
        Mock Invoke-Pester { ConvertTo-OneTestResult @($named) }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only 'the one row'
        $result.ExitCode | Should -Be 1
        $result.Lines | Should -Contain "FAIL  Suite.the one row: $error1"
        $result.Lines[-1] | Should -Be 'HOOKS PESTER: FAILED (the test named by the probe failed)'
    }
    It 'must-fail: the test named being skipped fails the probe' {
        $named = [pscustomobject]@{ ExpandedPath = 'Suite.the one row'; Result = 'Skipped'; Duration = [TimeSpan]::Zero }
        Mock Invoke-Pester { ConvertTo-OneTestResult @($named) }
        (Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only 'the one row').ExitCode | Should -Be 1
    }
    It 'control: -Only selecting exactly one test passes' {
        Mock Invoke-Pester { ConvertTo-OneTestResult }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only 'the one row'
        $result.ExitCode | Should -Be 0
        $result.Lines[-1] | Should -BeLike 'HOOKS PESTER: PASSED (1 tests*'
    }
    It 'must-find: -Only discovers only the suite files whose text holds the test' {
        $holding = 'C:\w\Holding.Tests.ps1'
        $other = 'C:\w\Other.Tests.ps1'
        $script:files = @{ $holding = "It 'the one row' { }"; $other = "It 'another row' { }" }
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @($holding, $other) -Label 'HOOKS' -Only 'the one row'
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { @($Configuration.Run.Path.Value) -join ',' -eq $holding }
    }
    It 'must-find: -Only filters the run to the tests whose full name holds its text, and nothing else' {
        $only = "row-$([guid]::NewGuid().ToString('N'))"
        Mock Invoke-Pester { $script:seenFilter = @($Configuration.Filter.FullName.Value); ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only $only
        $script:seenFilter | Should -Be @("*$only*")
    }
    It 'must-block: suites that hold no test fail rather than passing on nothing' {
        Mock Invoke-Pester { [pscustomobject]@{ Result = 'Passed'; Failed = @(); Containers = @(); FailedCount = 0; TotalCount = 0
                PassedCount = 0; SkippedCount = 0; FailedContainersCount = 0; Duration = [TimeSpan]::FromSeconds(1); Tests = @() } }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -BeLike 'GATE PESTER: FAILED (the suites ran no test*'
    }
    It 'measures Cobertura coverage of the named sources into the named report' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        Mock Write-SonarGenericCoverage { 1 }
        $report = 'C:\w\coverage\pester-gate.xml'
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE' -CoveragePaths @('C:\t\GateRun.ps1') -CoverageReport $report
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter {
            $Configuration.CodeCoverage.Enabled.Value -and $Configuration.CodeCoverage.OutputFormat.Value -eq 'Cobertura' -and
            $Configuration.CodeCoverage.OutputPath.Value -eq (Get-CoberturaPath -Report $report) -and (@($Configuration.CodeCoverage.Path.Value) -join ',') -eq 'C:\t\GateRun.ps1'
        }
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq 'C:\w\coverage' }
        Should -Invoke Write-SonarGenericCoverage -Times 1 -Exactly -ParameterFilter { $Report -eq 'C:\w\coverage\pester-gate.xml' }
    }
    It 'must-run: one Invoke-Pester call runs every suite of the step' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $script:suites = @("a-$(New-Guid).Tests.ps1", "b-$(New-Guid).Tests.ps1")
        $null = Invoke-GatePesterSuite -Suites $script:suites -Label 'GATE'
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { (@($Configuration.Run.Path.Value) -join ',') -eq ($script:suites -join ',') }
    }
    It 'measures coverage with the profiler tracer and never breakpoints' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        Mock Write-SonarGenericCoverage { 1 }
        $report = 'C:\w\coverage\pester-tracer.xml'
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE' -CoveragePaths @('C:\t\GateRun.ps1') -CoverageReport $report
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter {
            $Configuration.CodeCoverage.Enabled.Value -and -not $Configuration.CodeCoverage.UseBreakpoints.Value
        }
    }
    It 'control: a probe of one test measures no coverage' {
        Mock Invoke-Pester { ConvertTo-OneTestResult }
        $report = 'C:\w\coverage\pester-hooks.cobertura.xml'
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'HOOKS' -Only 'the one row' -CoveragePaths @('C:\t\X.ps1') -CoverageReport $report
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { -not $Configuration.CodeCoverage.Enabled.Value }
        Should -Invoke New-GateDirectory -Times 0
    }
    It 'control: a run given no sources measures no coverage' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { -not $Configuration.CodeCoverage.Enabled.Value }
    }
    It 'must-block: no suite at all fails rather than passing on nothing' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $result = Invoke-GatePesterSuite -Suites @() -Label 'GATE'
        $result.ExitCode | Should -Be 1
        $result.Lines[-1] | Should -BeLike 'GATE PESTER: FAILED (no suite found)'
        Should -Invoke Invoke-Pester -Times 0
    }
    It 'must-spread: a full run runs its files in parallel, at most the throttle it is given at once' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $script:throttle = Get-Random -Minimum 2 -Maximum 9
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE' -Throttle $script:throttle
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { $Configuration.Run.Parallel.Value -and $Configuration.Run.ParallelThrottleLimit.Value -eq $script:throttle }
    }
    It 'must-hold: a step told to stay sequential runs every file in this session, whatever its throttle' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE' -Throttle (Get-Random -Minimum 2 -Maximum 9) -Sequential
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { -not $Configuration.Run.Parallel.Value }
    }
    It 'control: a probe of one test runs in this session, never in parallel' {
        Mock Invoke-Pester { ConvertTo-OneTestResult }
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'PROBE' -Only 'the one row' -Throttle (Get-Random -Minimum 2 -Maximum 9)
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { -not $Configuration.Run.Parallel.Value }
    }
    It 'must-root: the run reads coverage paths against the repo it is given' {
        Mock Invoke-Pester { ConvertTo-PesterResult }
        $script:root = "C:\w\repo-$(New-Guid)"
        $null = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE' -RepoRoot $script:root
        Should -Invoke Invoke-Pester -Times 1 -Exactly -ParameterFilter { $Configuration.Run.RepoRoot.Value -eq $script:root }
    }
    It 'must-split: the run names its discovery, test and framework time summed over the suites, and the rest of its wall time' {
        $discovery, $user, $framework = (Get-Random -Minimum 1 -Maximum 9), (Get-Random -Minimum 10 -Maximum 99), (Get-Random -Minimum 1 -Maximum 9)
        $suite = [pscustomobject]@{ Result = 'Passed'; Item = 'C:\t\Good.Tests.ps1'; ErrorRecord = $null; Duration = [TimeSpan]::FromSeconds($discovery + $user + $framework)
            DiscoveryDuration = [TimeSpan]::FromSeconds($discovery); UserDuration = [TimeSpan]::FromSeconds($user) }
        Mock Invoke-Pester { (ConvertTo-PesterResult -Containers @($suite)) | Add-Member -NotePropertyName Duration -NotePropertyValue $suite.Duration -Force -PassThru }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        @($result.Lines | Where-Object { $_ -like ('SPLIT *; summed over the suites {0:N2}s: discovery {1:N2}s, setup and tests {2:N2}s, framework {3:N2}s; *' -f ($discovery + $user + $framework), $discovery, $user, $framework) }) | Should -HaveCount 1
    }
    It 'must-split-units: the framework time comes from the summed suite times, never from the shorter wall time of a parallel run' {
        $discovery, $user, $framework = (Get-Random -Minimum 1 -Maximum 9), (Get-Random -Minimum 10 -Maximum 99), (Get-Random -Minimum 1 -Maximum 9)
        $suiteSeconds = $discovery + $user + $framework
        $containers = foreach ($name in 'First', 'Second') {
            [pscustomobject]@{ Result = 'Passed'; Item = "C:\t\$name.Tests.ps1"; ErrorRecord = $null; Duration = [TimeSpan]::FromSeconds($suiteSeconds)
                DiscoveryDuration = [TimeSpan]::FromSeconds($discovery); UserDuration = [TimeSpan]::FromSeconds($user) }
        }
        $wall = [TimeSpan]::FromSeconds($suiteSeconds + (Get-Random -Minimum 1 -Maximum $suiteSeconds))
        Mock Invoke-Pester { (ConvertTo-PesterResult -Containers $containers) | Add-Member -NotePropertyName Duration -NotePropertyValue $wall -Force -PassThru }
        $result = Invoke-GatePesterSuite -Suites @('a.Tests.ps1') -Label 'GATE'
        @($result.Lines | Where-Object { $_ -like ('SPLIT *; summed over the suites {0:N2}s: discovery {1:N2}s, setup and tests {2:N2}s, framework {3:N2}s; *' -f (2 * $suiteSeconds), (2 * $discovery), (2 * $user), (2 * $framework)) }) | Should -HaveCount 1
    }
}

Describe 'Test-PesterDataTable' {
    It 'must-find: an It that takes its rows through -ForEach' {
        $text = "Describe 'x' {`n    It 'reads <Line>' -ForEach @(@{ Line = '$([guid]::NewGuid().ToString('N'))' }) { }`n}`n"
        Test-PesterDataTable -Text $text | Should -BeTrue
    }
    It 'must-find: an It that takes its rows through -TestCases' {
        $text = "Describe 'x' {`n    It 'reads <Line>' -TestCases @(@{ Line = '$([guid]::NewGuid().ToString('N'))' }) { }`n}`n"
        Test-PesterDataTable -Text $text | Should -BeTrue
    }
    It 'control: an It written as its own row is no table' {
        $text = "Describe 'x' {`n    It 'reads $([guid]::NewGuid().ToString('N'))' { }`n}`n"
        Test-PesterDataTable -Text $text | Should -BeFalse
    }
    It 'control: a table quoted inside a string is text, never a table' {
        $text = "`$fixture = `"It 'reads <Line>' -ForEach @(@{ Line = '$([guid]::NewGuid().ToString('N'))' }) { }`"`n"
        Test-PesterDataTable -Text $text | Should -BeFalse
    }
}

Describe 'Show-GatePesterResult' {
    BeforeEach {
        $script:printed = [Collections.Generic.List[string]]::new()
        Mock Write-Host { $script:printed.Add("$Object") }
    }
    It 'prints every line of the result in order, the verdict last' {
        $lines = @('FAIL  Suite.row: expected 1', 'GATE PESTER: FAILED (1 of 3 tests, 0 suite(s) that did not load or run)')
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
        $script:word = [guid]::NewGuid().ToString('N')
        $script:suite = "C:\w\$script:word.Tests.ps1"
        $script:files = @{ $script:suite = "It 'must-pass: the $script:word''s row' { }" }
    }

    It 'must-pass: a name holding an apostrophe finds the suite that writes it doubled in a single-quoted It' {
        Test-SuiteNamesTest -Suite $script:suite -Name "must-pass: the $script:word's row" | Should -BeTrue
    }
    It 'control: a name the suite does not hold finds nothing' {
        Test-SuiteNamesTest -Suite $script:suite -Name "must-pass: the $([guid]::NewGuid().ToString('N'))'s row" | Should -BeFalse
    }
    It 'control: a suite that does not exist holds nothing' {
        Test-SuiteNamesTest -Suite 'C:\w\missing.Tests.ps1' -Name "must-pass: the $script:word's row" | Should -BeFalse
    }
}
