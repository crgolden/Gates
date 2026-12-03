function ConvertTo-GatePesterResult([int]$ExitCode, [string[]]$Lines) {
    [pscustomobject]@{ ExitCode = $ExitCode; Lines = @($Lines) }
}

function Test-PesterDataTable([string]$Text) {
    $tree = [Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null)
    $tables = $tree.FindAll({ param($node)
            $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq 'It' -and
            @($node.CommandElements | Where-Object { $_ -is [Management.Automation.Language.CommandParameterAst] -and $_.ParameterName -in 'ForEach', 'TestCases' }).Count
        }, $true)
    return @($tables).Count -gt 0
}

function Get-GatePesterPin([string]$Path = (Get-GateDependenciesPath)) {
    $pins = Read-GateFileText -Path $Path | ConvertFrom-Json
    return @($pins.powershellModules) | Where-Object { $_.name -eq 'Pester' } | Select-Object -First 1
}

function Import-GatePester {
    Import-Module Pester -RequiredVersion (Get-GatePesterPin).version -Force
}

function Test-SuiteNamesTest([string]$Suite, [string]$Name) {
    if (-not (Test-GateFile -Path $Suite)) { return $false }
    $text = Read-GateFileText -Path $Suite
    return $text.Contains($Name) -or $text.Contains($Name.Replace("'", "''"))
}

function Get-RanTest($Result) {
    return @($Result.Tests | Where-Object { $_.Result -in @('Passed', 'Failed', 'Skipped') })
}

function Get-ProbedTest($Result, [string]$Only) {
    if (-not $Only) { return @() }
    return @($Result.Tests | Where-Object { ([string]$_.ExpandedPath).Contains($Only) -and $_.Result -in @('Passed', 'Failed', 'Skipped') })
}

function Invoke-GatePesterSuite {
    param([string[]]$Suites, [string]$Label, [string]$Only, [string[]]$CoveragePaths, [string]$CoverageReport, [int]$Throttle, [string]$RepoRoot, [switch]$Sequential)
    Import-GatePester
    $suites = @($Suites | Where-Object { $_ })
    if ($suites.Count -eq 0) { return ConvertTo-GatePesterResult -ExitCode 1 -Lines @("$Label PESTER: FAILED (no suite found)") }
    if ($Only) {
        $config = ConvertTo-GatePesterConfiguration -Suites $suites -Only $Only -RepoRoot $RepoRoot
        $result = Invoke-Pester -Configuration $config
        $named = @(Get-ProbedTest -Result $result -Only $Only)
        $ran = @(Get-RanTest -Result $result)
        if ($named.Count -ne 1 -or $ran.Count -ne 1) {
            return ConvertTo-GatePesterResult -ExitCode 1 -Lines @("$Label PESTER: FAILED ('$Only' selects $($named.Count) tests and $($ran.Count) ran; a probe runs exactly one)")
        }
        return Get-GatePesterProbeResult -Result $result -Test $named[0] -Label $Label
    }
    $stepReport = if ($CoverageReport) { Get-CoberturaPath -Report $CoverageReport }
    $config = ConvertTo-GatePesterConfiguration -Suites $suites -CoveragePaths $CoveragePaths -CoverageReport $stepReport -Throttle $Throttle -RepoRoot $RepoRoot -Sequential:$Sequential
    if ($config.CodeCoverage.Enabled.Value) { New-GateDirectory -Path (Split-Path -Parent $CoverageReport) }
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $result = Invoke-Pester -Configuration $config
    if ($config.CodeCoverage.Enabled.Value) { $null = Write-SonarGenericCoverage -Report $CoverageReport -RepoRoot $RepoRoot }
    $clock.Stop()
    return Join-GatePesterSuiteRecord -Record (ConvertTo-GatePesterSuiteRecord -Result $result) -Wall $clock.Elapsed -Label $Label
}

function ConvertTo-GatePesterSuiteRecord($Result) {
    $suites = 0.0
    $discovery = 0.0
    $user = 0.0
    foreach ($container in @($Result.Containers)) {
        $suites += [double]$container.Duration.TotalSeconds
        $discovery += [double]$container.DiscoveryDuration.TotalSeconds
        $user += [double]$container.UserDuration.TotalSeconds
    }
    $report = @(Get-GatePesterReportLine -Result $Result)
    [ordered]@{
        passed = ([string]$Result.Result -eq 'Passed')
        passedTests = [int]$Result.PassedCount
        failedTests = [int]$Result.FailedCount
        totalTests = [int]$Result.TotalCount
        failedSuites = [int]$Result.FailedContainersCount
        seconds = [double]$Result.Duration.TotalSeconds
        suites = $suites
        discovery = $discovery
        user = $user
        report = $report
        skipped = @($Result.Tests | Where-Object { $_.Result -eq 'Skipped' } | ForEach-Object { [string]$_.ExpandedPath })
    }
}

function Join-GatePesterSuiteRecord($Record, [TimeSpan]$Wall, [string]$Label) {
    $lines = [Collections.Generic.List[string]]::new()
    foreach ($line in @($Record.report)) { $lines.Add($line) }
    $lines.Add((Get-GatePesterSplitLine -Record $Record -Wall $Wall))
    $total = [int]$Record.totalTests
    if (-not $Record.passed) {
        $lines.Add("$Label PESTER: FAILED ($([int]$Record.failedTests) of $total tests, $([int]$Record.failedSuites) suite(s) that did not load or run)")
        return ConvertTo-GatePesterResult -ExitCode 1 -Lines $lines
    }
    $skipped = @($Record.skipped)
    if ($skipped.Count) {
        foreach ($name in $skipped) { $lines.Add("FAIL  ${name}: skipped, and no test may skip (CODE-STYLE rule 21)") }
        $lines.Add("$Label PESTER: FAILED ($($skipped.Count) of $total tests skipped)")
        return ConvertTo-GatePesterResult -ExitCode 1 -Lines $lines
    }
    if ([int]$Record.passedTests -eq 0) {
        $lines.Add("$Label PESTER: FAILED (the suites ran no test, so nothing was proven)")
        return ConvertTo-GatePesterResult -ExitCode 1 -Lines $lines
    }
    $lines.Add("$Label PESTER: PASSED ($([int]$Record.passedTests) tests in $([Math]::Round($Wall.TotalSeconds, 2))s)")
    return ConvertTo-GatePesterResult -ExitCode 0 -Lines $lines
}

function Get-GatePesterProbeResult($Result, $Test, [string]$Label) {
    $lines = [Collections.Generic.List[string]]::new()
    foreach ($line in @(Get-GatePesterReportLine -Result $Result | Where-Object { $_ -notlike 'FAIL  *' })) { $lines.Add($line) }
    if ($Test.Result -eq 'Passed') {
        $lines.Add("$Label PESTER: PASSED (1 tests named by the probe, $($Result.PassedCount) run in $([Math]::Round($Result.Duration.TotalSeconds, 2))s)")
        return ConvertTo-GatePesterResult -ExitCode 0 -Lines $lines
    }
    $why = if ($Test.Result -eq 'Skipped') { 'skipped, and no test may skip (CODE-STYLE rule 21)' } else { [string]($Test.ErrorRecord | Select-Object -First 1) }
    $lines.Add("FAIL  $($Test.ExpandedPath): $why")
    $lines.Add("$Label PESTER: FAILED (the test named by the probe $($Test.Result.ToLowerInvariant()))")
    return ConvertTo-GatePesterResult -ExitCode 1 -Lines $lines
}

function ConvertTo-GatePesterConfiguration {
    param([string[]]$Suites, [string]$Only, [string[]]$CoveragePaths, [string]$CoverageReport, [int]$Throttle, [string]$RepoRoot, [switch]$Sequential)
    $config = New-PesterConfiguration
    $config.Run.Path = $Suites
    $config.Run.PassThru = $true
    $config.Output.Verbosity = 'Normal'
    if ($RepoRoot) { $config.Run.RepoRoot = $RepoRoot }
    if ($Only) {
        $holding = @($Suites | Where-Object { Test-SuiteNamesTest -Suite $_ -Name $Only })
        if ($holding.Count) { $config.Run.Path = $holding }
        $config.Filter.FullName = @("*$Only*")
        return $config
    }
    if (-not $Sequential) {
        $config.Run.Parallel = $true
        if ($Throttle -gt 0) { $config.Run.ParallelThrottleLimit = $Throttle }
    }
    $paths = @($CoveragePaths | Where-Object { $_ })
    if ($paths.Count -and $CoverageReport) {
        $config.CodeCoverage.Enabled = $true
        $config.CodeCoverage.UseBreakpoints = $false
        $config.CodeCoverage.Path = $paths
        $config.CodeCoverage.OutputFormat = 'Cobertura'
        $config.CodeCoverage.OutputPath = $CoverageReport
        $config.CodeCoverage.OutputEncoding = 'UTF8'
    }
    return $config
}

function Get-GatePesterReportLine($Result) {
    foreach ($container in @($Result.Containers)) {
        "TIME  {0,7:N2}s  {1} (discovery {2:N2}s, setup and tests {3:N2}s, framework {4:N2}s)" -f $container.Duration.TotalSeconds,
            (Split-Path -Leaf ([string]$container.Item)), $container.DiscoveryDuration.TotalSeconds, $container.UserDuration.TotalSeconds,
            ($container.Duration - $container.DiscoveryDuration - $container.UserDuration).TotalSeconds
    }
    $ran = @($Result.Tests | Where-Object { $_.Result -ne 'NotRun' })
    foreach ($test in @($ran | Sort-Object { $_.Duration } -Descending | Select-Object -First 5)) {
        "SLOW  {0,7:N2}s  {1}" -f $test.Duration.TotalSeconds, $test.ExpandedPath
    }
    foreach ($container in @($Result.Containers | Where-Object { $_.Result -eq 'Failed' -and $_.ErrorRecord })) { "FAIL  $($container.Item): $($container.ErrorRecord | Select-Object -First 1)" }
    foreach ($test in @($Result.Failed)) { "FAIL  $($test.ExpandedPath): $($test.ErrorRecord | Select-Object -First 1)" }
}

function Get-GatePesterSplitLine($Record, [TimeSpan]$Wall) {
    $suites = [double]$Record.suites
    $discovery = [double]$Record.discovery
    $user = [double]$Record.user
    $pester = [double]$Record.seconds
    ('SPLIT  {0:N2}s wall, the Pester run {1:N2}s of it; summed over the suites {2:N2}s: discovery {3:N2}s, setup and tests {4:N2}s, ' +
        'framework {5:N2}s; outside the Pester run (coverage, report and Pester import) {6:N2}s') -f $Wall.TotalSeconds, $pester, $suites, $discovery, $user,
    ($suites - $discovery - $user), ($Wall.TotalSeconds - $pester)
}

function Show-GatePesterResult($Result) {
    foreach ($line in @($Result.Lines)) { Write-Host $line }
}
