Set-StrictMode -Version Latest
$script:pesterModuleName = 'Pester'
$script:pesterPassed = 'Passed'
$script:pesterFailed = 'Failed'
$script:pesterSkipped = 'Skipped'
$script:pesterNotRun = 'NotRun'
$script:pesterRanResults = @($script:pesterPassed, $script:pesterFailed, $script:pesterSkipped)
$script:pesterItCommand = 'It'
$script:pesterNameParameter = 'Name'
$script:pesterLineFilter = '{0}:{1}'
$script:pesterVerbosity = 'Normal'
$script:pesterCoverageFormat = 'Cobertura'
$script:pesterCoverageEncoding = 'UTF8'
$script:pesterSlowCount = 5
$script:pesterSecondsDigits = 2
$script:pesterFailMark = 'FAIL  '
$script:pesterFailRow = $script:pesterFailMark + '{0}: {1}'
$script:pesterSkipReason = 'skipped, and no test may skip (CODE-STYLE rule 21)'
$script:pesterNoSuiteLine = '{0} PESTER: FAILED (no suite found)'
$script:pesterNoDefinitionLine = "{0} PESTER: FAILED ('{1}' is the title of no It block in {2})"
$script:pesterNoRowLine = "{0} PESTER: FAILED ('{1}' ran no test)"
$script:pesterFailedLine = '{0} PESTER: FAILED ({1} of {2} tests, {3} suite(s) that did not load or run)'
$script:pesterSkippedLine = '{0} PESTER: FAILED ({1} of {2} tests skipped)'
$script:pesterNoTestLine = '{0} PESTER: FAILED (the suites ran no test, so nothing was proven)'
$script:pesterNoRunLine = '{0} PESTER: FAILED (Invoke-Pester returned no run, so the error it printed above is the failure)'
$script:pesterContainersProperty = 'Containers'
$script:pesterPassedLine = '{0} PESTER: PASSED ({1} tests in {2}s)'
$script:pesterProbePassedLine = '{0} PESTER: PASSED (the test named by the probe, {1} run in {2}s)'
$script:pesterProbeFailedLine = '{0} PESTER: FAILED (the test named by the probe {1})'
$script:pesterTimeLine = 'TIME  {0,7:N2}s  {1} (discovery {2:N2}s, setup and tests {3:N2}s, framework {4:N2}s)'
$script:pesterSlowLine = 'SLOW  {0,7:N2}s  {1}'
$script:pesterSplitLine = 'SPLIT  {0:N2}s wall, the Pester run {1:N2}s of it; summed over the suites {2:N2}s: discovery {3:N2}s, setup and tests {4:N2}s, ' +
    'framework {5:N2}s; outside the Pester run (coverage, report and Pester import) {6:N2}s'

$script:pesterFirstArgumentIndex = 1
$script:pesterParameterValueOffset = 1
$script:pesterUnthrottled = 0

function ConvertTo-GatePesterResult([int]$ExitCode, [string[]]$Lines) {
    [pscustomobject]@{ ExitCode = $ExitCode; Lines = @($Lines) }
}

function Get-FirstPesterError($ErrorRecord) {
    $first, $null = @($ErrorRecord)
    $first
}

function Get-PesterItTitle([Management.Automation.Language.CommandAst]$Command) {
    $elements = @($Command.CommandElements)
    for ($index = $script:pesterFirstArgumentIndex; $index -lt $elements.Count; $index++) {
        $element = $elements[$index]
        if ($element -is [Management.Automation.Language.CommandParameterAst]) {
            if ($element.ParameterName -ne $script:pesterNameParameter) { $index++; continue }
            $element = $elements[$index + $script:pesterParameterValueOffset]
        }
        if ($element -is [Management.Automation.Language.StringConstantExpressionAst] -or $element -is [Management.Automation.Language.ExpandableStringExpressionAst]) {
            return [string]$element.Value
        }
    }
    return $null
}

function Get-PesterDefinitionLine([string]$Text, [string]$Title) {
    $tree = [Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null)
    $named = @($tree.FindAll({ param($node)
                $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq $script:pesterItCommand -and
                [string]::Equals((Get-PesterItTitle -Command $node), $Title, [StringComparison]::Ordinal)
            }, $true))
    if (-not $named.Count) { return $null }
    $definition, $null = $named
    $body, $null = @($definition.CommandElements | Where-Object { $_ -is [Management.Automation.Language.ScriptBlockExpressionAst] })
    if (-not $body) { return $null }
    return $body.Extent.StartLineNumber
}

function Get-GatePesterPin([string]$Path = (Get-GateDependenciesPath)) {
    $pins = Read-GateFileText -Path $Path | ConvertFrom-Json
    $pin, $null = @(@($pins.powershellModules) | Where-Object { $_.name -eq $script:pesterModuleName })
    return $pin
}

function Import-GatePester {
    Import-GateModule -Name $script:pesterModuleName -RequiredVersion (Get-GatePesterPin).version -Force
}

function Get-RanTest($Result) {
    return @($Result.Tests | Where-Object { $_.Result -in $script:pesterRanResults })
}

function ConvertTo-GatePesterSecond([TimeSpan]$Duration) {
    [Math]::Round($Duration.TotalSeconds, $script:pesterSecondsDigits).ToString([Globalization.CultureInfo]::InvariantCulture)
}

function Test-GatePesterRun($Value) {
    $null -ne $Value -and $null -ne $Value.PSObject.Properties[$script:pesterContainersProperty]
}

function Get-GatePesterNoRunResult($Run, [string]$Label) {
    Add-GateIsolationVerdict -Result (ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines @($script:pesterNoRunLine -f $Label)) -Refusals $Run.Refusals -Label $Label
}

function Invoke-GatePesterRun([hashtable]$Configuration, [string]$RepoRoot, [switch]$Isolated) {
    if (-not $Isolated) { return [pscustomobject]@{ Value = Invoke-GatePester -Configuration $Configuration; Refusals = [string[]]@() } }
    return Invoke-GateIsolated -RepoRoot $RepoRoot -Body { Invoke-GatePester -Configuration $Configuration }
}

function Invoke-GatePesterSuite {
    param([string[]]$Suites, [string]$Label, [string]$Only, [string[]]$CoveragePaths, [string]$CoverageReport, [int]$Throttle, [string]$RepoRoot, [switch]$Sequential, [switch]$Isolated)
    Import-GatePester
    $suites = @($Suites | Where-Object { $_ })
    if (-not $suites.Count) { return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines @($script:pesterNoSuiteLine -f $Label) }
    if ($Only) {
        $suite, $null = $suites
        $line = Get-PesterDefinitionLine -Text (Read-GateFileText -Path $suite) -Title $Only
        if (-not $line) { return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines @($script:pesterNoDefinitionLine -f $Label, $Only, $suite) }
        $config = ConvertTo-GatePesterConfiguration -Suites @($suite) -DefinitionLine ($script:pesterLineFilter -f $suite, $line) -RepoRoot $RepoRoot
        $run = Invoke-GatePesterRun -Configuration $config -RepoRoot $RepoRoot -Isolated:$Isolated
        if (-not (Test-GatePesterRun -Value $run.Value)) { return Get-GatePesterNoRunResult -Run $run -Label $Label }
        $ran = @(Get-RanTest -Result $run.Value)
        if (-not $ran.Count) { return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines @($script:pesterNoRowLine -f $Label, $Only) }
        return Add-GateIsolationVerdict -Result (Get-GatePesterProbeResult -Result $run.Value -Tests $ran -Label $Label) -Refusals $run.Refusals -Label $Label
    }
    $stepReport = if ($CoverageReport) { Get-CoberturaPath -Report $CoverageReport }
    $config = ConvertTo-GatePesterConfiguration -Suites $suites -CoveragePaths $CoveragePaths -CoverageReport $stepReport -Throttle $Throttle -RepoRoot $RepoRoot -Sequential:$Sequential
    if ($config.CodeCoverage.Enabled) { New-GateDirectory -Path (Split-Path -Parent $CoverageReport) }
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $run = Invoke-GatePesterRun -Configuration $config -RepoRoot $RepoRoot -Isolated:$Isolated
    if (-not (Test-GatePesterRun -Value $run.Value)) { return Get-GatePesterNoRunResult -Run $run -Label $Label }
    if ($config.CodeCoverage.Enabled) { $null = Write-SonarGenericCoverage -Report $CoverageReport -RepoRoot $RepoRoot }
    $clock.Stop()
    $result = Join-GatePesterSuiteRecord -Record (ConvertTo-GatePesterSuiteRecord -Result $run.Value) -Wall $clock.Elapsed -Label $Label
    return Add-GateIsolationVerdict -Result $result -Refusals $run.Refusals -Label $Label
}

function ConvertTo-GatePesterSuiteRecord($Result) {
    $containers = @($Result.Containers)
    $suites = [Linq.Enumerable]::Sum([double[]]@($containers | ForEach-Object { [double]$_.Duration.TotalSeconds }))
    $discovery = [Linq.Enumerable]::Sum([double[]]@($containers | ForEach-Object { [double]$_.DiscoveryDuration.TotalSeconds }))
    $user = [Linq.Enumerable]::Sum([double[]]@($containers | ForEach-Object { [double]$_.UserDuration.TotalSeconds }))
    $report = @(Get-GatePesterReportLine -Result $Result)
    [ordered]@{
        passed = ([string]$Result.Result -eq $script:pesterPassed)
        passedTests = [int]$Result.PassedCount
        failedTests = [int]$Result.FailedCount
        totalTests = [int]$Result.TotalCount
        failedSuites = [int]$Result.FailedContainersCount
        seconds = [double]$Result.Duration.TotalSeconds
        suites = $suites
        discovery = $discovery
        user = $user
        report = $report
        skipped = @($Result.Tests | Where-Object { $_.Result -eq $script:pesterSkipped } | ForEach-Object { [string]$_.ExpandedPath })
    }
}

function Join-GatePesterSuiteRecord($Record, [TimeSpan]$Wall, [string]$Label) {
    $lines = [Collections.Generic.List[string]]::new()
    foreach ($line in @($Record.report)) { $lines.Add($line) }
    $lines.Add((Get-GatePesterSplitLine -Record $Record -Wall $Wall))
    $total = [int]$Record.totalTests
    if (-not $Record.passed) {
        $lines.Add(($script:pesterFailedLine -f $Label, [int]$Record.failedTests, $total, [int]$Record.failedSuites))
        return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines $lines
    }
    $skipped = @($Record.skipped)
    if ($skipped.Count) {
        foreach ($name in $skipped) { $lines.Add(($script:pesterFailRow -f $name, $script:pesterSkipReason)) }
        $lines.Add(($script:pesterSkippedLine -f $Label, $skipped.Count, $total))
        return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines $lines
    }
    if (-not [int]$Record.passedTests) {
        $lines.Add(($script:pesterNoTestLine -f $Label))
        return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines $lines
    }
    $lines.Add(($script:pesterPassedLine -f $Label, [int]$Record.passedTests, (ConvertTo-GatePesterSecond $Wall)))
    return ConvertTo-GatePesterResult -ExitCode $script:commandSucceeded -Lines $lines
}

function Get-GatePesterProbeResult($Result, [object[]]$Tests, [string]$Label) {
    $lines = [Collections.Generic.List[string]]::new()
    foreach ($line in @(Get-GatePesterReportLine -Result $Result | Where-Object { -not $_.StartsWith($script:pesterFailMark, [StringComparison]::Ordinal) })) { $lines.Add($line) }
    $broken = @($Tests | Where-Object { $_.Result -ne $script:pesterPassed })
    if (-not $broken.Count) {
        $lines.Add(($script:pesterProbePassedLine -f $Label, $Tests.Count, (ConvertTo-GatePesterSecond $Result.Duration)))
        return ConvertTo-GatePesterResult -ExitCode $script:commandSucceeded -Lines $lines
    }
    foreach ($test in $broken) {
        $why = if ($test.Result -eq $script:pesterSkipped) { $script:pesterSkipReason } else { [string](Get-FirstPesterError $test.ErrorRecord) }
        $lines.Add(($script:pesterFailRow -f $test.ExpandedPath, $why))
    }
    $firstBroken, $null = $broken
    $lines.Add(($script:pesterProbeFailedLine -f $Label, $firstBroken.Result.ToLowerInvariant()))
    return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines $lines
}

function ConvertTo-GatePesterConfiguration {
    param([string[]]$Suites, [string]$DefinitionLine, [string[]]$CoveragePaths, [string]$CoverageReport, [int]$Throttle, [string]$RepoRoot, [switch]$Sequential)
    $config = @{
        Run          = @{ Path = $Suites; PassThru = $true; Parallel = $false }
        Output       = @{ Verbosity = $script:pesterVerbosity }
        Filter       = @{}
        CodeCoverage = @{ Enabled = $false }
    }
    if ($RepoRoot) { $config.Run.RepoRoot = $RepoRoot }
    if ($DefinitionLine) {
        $config.Filter.Line = @($DefinitionLine)
        return $config
    }
    if (-not $Sequential) {
        $config.Run.Parallel = $true
        if ($Throttle -gt $script:pesterUnthrottled) { $config.Run.ParallelThrottleLimit = $Throttle }
    }
    $paths = @($CoveragePaths | Where-Object { $_ })
    if ($paths.Count -and $CoverageReport) {
        $config.CodeCoverage = @{
            Enabled        = $true
            UseBreakpoints = $false
            Path           = $paths
            OutputFormat   = $script:pesterCoverageFormat
            OutputPath     = $CoverageReport
            OutputEncoding = $script:pesterCoverageEncoding
        }
    }
    return $config
}

function Get-GatePesterReportLine($Result) {
    foreach ($container in @($Result.Containers)) {
        $script:pesterTimeLine -f $container.Duration.TotalSeconds,
            (Split-Path -Leaf ([string]$container.Item)), $container.DiscoveryDuration.TotalSeconds, $container.UserDuration.TotalSeconds,
            ($container.Duration - $container.DiscoveryDuration - $container.UserDuration).TotalSeconds
    }
    $ran = @($Result.Tests | Where-Object { $_.Result -ne $script:pesterNotRun })
    foreach ($test in @($ran | Sort-Object { $_.Duration } -Descending | Select-Object -First $script:pesterSlowCount)) {
        $script:pesterSlowLine -f $test.Duration.TotalSeconds, $test.ExpandedPath
    }
    foreach ($container in @($Result.Containers | Where-Object { $_.Result -eq $script:pesterFailed -and $_.ErrorRecord })) { $script:pesterFailRow -f $container.Item, (Get-FirstPesterError $container.ErrorRecord) }
    foreach ($test in @($Result.Failed)) { $script:pesterFailRow -f $test.ExpandedPath, (Get-FirstPesterError $test.ErrorRecord) }
}

function Get-GatePesterSplitLine($Record, [TimeSpan]$Wall) {
    $suites = [double]$Record.suites
    $discovery = [double]$Record.discovery
    $user = [double]$Record.user
    $pester = [double]$Record.seconds
    $script:pesterSplitLine -f $Wall.TotalSeconds, $pester, $suites, $discovery, $user, ($suites - $discovery - $user), ($Wall.TotalSeconds - $pester)
}

function Show-GatePesterResult($Result) {
    foreach ($line in @($Result.Lines)) { Show-GateConsoleLine -Text $line }
}
