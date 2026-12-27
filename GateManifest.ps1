Set-StrictMode -Version Latest
$script:gateManifestFile = 'gate.steps.psd1'
$script:gateLibraryScript = 'GateCommon.ps1'
$script:gateEntryScript = 'Invoke-RepoGate.ps1'
$script:gateManifestAnalyzerSettings = 'PSScriptAnalyzerSettings.psd1'
$script:gateManifestSchemas = @(1)
$script:gateManifestStepKinds = @('Run', 'Tool', 'Delivery', 'NodeInstall', 'PlaywrightInstall', 'PublishCommand', 'Mutation', 'Pester', 'JsonSchema', 'ScriptAnalyzer')
$script:gateManifestStepKeys = @('Name', 'Sonar', 'Inputs', 'Needs', 'Always', 'Volatile', 'Check', 'Remove', 'WorkingDirectory', 'Environment', 'Tier') + $script:gateManifestStepKinds
$script:fastTier = 'Fast'
$script:fullTier = 'Full'
$script:gateManifestTiers = @($script:fastTier, $script:fullTier)
$script:gateManifestFastKinds = @('Tool', 'NodeInstall')
$script:gateManifestCheckKeys = @('Trx', 'Floor', 'Sarif')
$script:gateManifestMutationKeys = @('Folder', 'Config', 'Output', 'Dashboard')
$script:gateManifestMutationRequired = @('Folder', 'Config', 'Output')
$script:gateManifestPesterKeys = @('Paths', 'Coverage', 'Report', 'Parallel', 'Isolated')
$script:sonarBeginRole = 'begin'
$script:sonarBuildRole = 'build'
$script:sonarScanRole = 'scan'
$script:sonarEndRole = 'end'
$script:sonarIssuesRole = 'issues'
$script:sonarIssuesKind = 'Sonar issues'
$script:gateManifestSonarRoles = @($script:sonarBeginRole, $script:sonarBuildRole, $script:sonarScanRole, $script:sonarEndRole, $script:sonarIssuesRole)
$script:dotnetProbeKind = 'dotnet'
$script:nodeProbeKind = 'node'
$script:pytestProbeKind = 'pytest'
$script:pesterProbeKind = 'pester'
$script:gateManifestProbeKinds = @($script:dotnetProbeKind, $script:nodeProbeKind, $script:pytestProbeKind, $script:pesterProbeKind)
$script:vitestRunner = 'vitest'
$script:playwrightRunner = 'playwright'
$script:pytestRunner = 'pytest'
$script:nodeRunner = 'node'
$script:pesterRunner = 'pester'
$script:gateManifestNodeRunners = @($script:vitestRunner, $script:playwrightRunner, $script:pytestRunner, $script:nodeRunner, $script:pesterRunner)
$script:gateManifestKeys = @('Schema', 'Repo', 'Workflow', 'Sonar', 'Probe', 'Environment', 'Settings', 'Steps')
$script:gateManifestProbeKeys = @('Kind', 'Projects', 'Roots', 'Folder', 'PlaywrightArguments', 'Environment', 'Wrap', 'Before', 'Compiled')
$script:gateManifestProbeMaps = @('Roots', 'Environment', 'Wrap', 'Before', 'Compiled')
$script:gateManifestSonarKeys = @('ProjectKey', 'Branch')
$script:gateManifestPlaywrightKeys = @('DryRun', 'Install')
$script:gateManifestPublishKeys = @('App', 'Messages')
$script:wholeRepoInput = '*'
$script:manifestListJoin = ', '
$script:manifestKindJoin = ' and '
$script:manifestNoKind = 'none'
$script:manifestNoStepName = 'a step has no Name'
$script:manifestUnreadStepKey = "'{0}' holds the key '{1}', which this library does not read"
$script:manifestKindCount = "'{0}' is exactly one of {1} or the Sonar issues check, and it is {2}"
$script:manifestMissingNeed = "'{0}' needs '{1}', which is no step"
$script:manifestNoInputs = "'{0}' declares no Inputs"
$script:manifestEnvironmentWithoutRun = "'{0}' names Environment variables and runs no command of its own to give them to"
$script:manifestUnreadCheck = "'{0}' holds the check '{1}', which this library does not read"
$script:manifestUnreadPesterKey = "'{0}' holds the Pester key '{1}', which this library does not read"
$script:manifestPesterNoPaths = "'{0}' is a Pester step that names no Paths"
$script:manifestPesterHalfCoverage = "'{0}' is a Pester step that names Coverage or Report without the other"
$script:manifestPesterParallel = "'{0}' is a Pester step whose Parallel is neither `$true nor `$false"
$script:manifestPesterIsolated = "'{0}' is a Pester step whose Isolated is neither `$true nor `$false"
$script:manifestPesterIsolatedParallel = "'{0}' is an Isolated Pester step that does not say Parallel = `$false, and the isolation hook reaches no parallel worker"
$script:manifestUnreadMutationKey = "'{0}' holds the Mutation key '{1}', which this library does not read"
$script:manifestMutationMissing = "'{0}' is a Mutation step that names no {1}"
$script:manifestUnknownSonarRole = "'{0}' has the Sonar role '{1}', which is none of {2}"
$script:manifestNoProjectKey = "'{0}' has a Sonar role and the manifest names no Sonar.ProjectKey"
$script:manifestUnknownTier = "'{0}' has the Tier '{1}', which is none of {2}"
$script:manifestDeliveryTier = "'{0}' is a delivery step, which runs in no tier"
$script:manifestFastSonar = "'{0}' has a Sonar role, which runs in the full tier"
$script:manifestFastNeedsFull = "'{0}' is in the fast tier and needs '{1}', which is not"
$script:manifestUnreadProbeKey = "Probe holds the key '{0}', which this library does not read"
$script:manifestUnknownProbeKind = "Probe.Kind '{0}' is none of {1}"
$script:manifestProbeRootsNoTable = 'Probe.Roots maps each folder to the runner of its tests, and it is no table'
$script:manifestEnvironmentNoTable = 'Environment maps each variable to its value, and it is no table'
$script:manifestStepEnvironmentNoTable = "'{0}' Environment maps each variable to its value, and it is no table"
$script:manifestUnknownRunner = "Probe.Roots runs '{0}' with '{1}', which is none of {2}"
$script:manifestAbsent = 'the repo holds no {0}'
$script:manifestUnknownSchema = "Schema '{0}' is none this library reads ({1})"
$script:manifestNoRepo = 'Repo names no repository'
$script:manifestUnreadKey = "the manifest holds the key '{0}', which this library does not read"
$script:manifestNoSteps = 'Steps is empty'
$script:manifestDuplicateStep = "two steps are named '{0}'"
$script:manifestDuplicateReport = "two Pester steps write the coverage report '{0}', so the second overwrites the first"
$script:workflowGapLine = "the workflow step '{0}'"
$script:workflowMissing = 'the workflow {0} is no file of the repo'
$script:repoPathOption = '-RepoPath'
$script:onlyOption = '-Only'
$script:repoOption = '-Repo'
$script:outputPathOption = '-OutputPath'
$script:probeTestSeparator = '::'
$script:probeTestJoin = ','
$script:typeScriptSuffix = '.ts'
$script:javaScriptSuffix = '.js'
$script:npxNoInstall = '--no'
$script:npxInstalledRunner = @('npx', $script:npxNoInstall, '--')
$script:vitestProbeCommand = $script:npxInstalledRunner + @('vitest', 'run')
$script:vitestProbeOptions = @('--coverage.enabled=false', '--reporter=json')
$script:vitestReportOption = '--outputFile={0}'
$script:vitestTestOption = '-t'
$script:pytestProbeCommand = @('python', '-m', 'pytest')
$script:pytestNodeId = '{0}::{1}'
$script:pytestProbeOptions = @('-q', '--no-cov')
$script:pytestReportOption = '--junitxml'
$script:nodeProbeCommand = @('node', '--test', '--test-reporter=tap')
$script:nodeReportOption = '--test-reporter-destination={0}'
$script:nodeNameOption = '--test-name-pattern={0}'
$script:playwrightProbeCommand = $script:npxInstalledRunner + @('playwright', 'test')
$script:playwrightProbeOptions = @('--reporter=json', '--grep')
$script:playwrightReportVariable = 'PLAYWRIGHT_JSON_OUTPUT_NAME'
$script:tapPassLabel = 'pass'
$script:tapFailLabels = @('fail', 'skipped', 'todo')
$script:tapCountPattern = '(?m)^# {0} (\d+)'
$script:junitSuitePath = '//testsuite'
$script:probeReportFormat = 'probe-report.{0}'
$script:probeReportExtensions = @{ pytest = 'xml'; node = 'tap' }
$script:probeJsonExtension = 'json'
$script:dotnetHost = 'dotnet'
$script:dotnetProbeBuildCommand = @($script:dotnetHost, 'build')
$script:dotnetNoRestoreOption = '--no-restore'
$script:dotnetBuiltAppOptions = @('-target:Build', '-getProperty:TargetPath')
$script:dotnetReleaseConfiguration = @('--configuration', 'Release')
$script:dotnetProbeBuildOptions = $script:dotnetReleaseConfiguration + @($script:dotnetNoRestoreOption) + $script:dotnetBuiltAppOptions
$script:xunitFilterOption = '-filter'
$script:xunitProbeFilter = '/*/*/{0}/{1}'
$script:xunitTrxOption = '-result-trx'
$script:probeResultsFolder = 'probe-results'
$script:probeTrxFile = 'probe.trx'
$script:probeCatalogFile = 'probe-catalog.csv'
$script:analyzerModule = 'PSScriptAnalyzer'
$script:probeRunningLine = "PROBE: running one test, '{0}' of {1}; no gate record or verdict is written"
$script:probeRunningDotnetLine = "PROBE: running one test, '{0}' of {1} in {2}; no gate record or verdict is written"
$script:probeRunningRuleLine = "PROBE: running one test, rule '{0}' of {1} over {2}; no gate record or verdict is written"
$script:probeLeastRun = 1
$script:probeNoReportLine = 'PROBE: FAILED (no report, exit {0})'
$script:probeNoTrxLine = 'PROBE: FAILED (no TRX, exit {0})'
$script:probeCountLine = "PROBE: FAILED (a probe passes when its test ran and nothing failed, and '{0}' passed {1}, failed {2}, exit {3})"
$script:probeExecutedLine = "PROBE: FAILED (a probe passes when its test ran and nothing failed, and '{0}' executed {1}, failed {2}, exit {3})"
$script:probeNodePassedLine = 'PROBE: PASSED for the test named, against the last build; no verdict was saved'
$script:probeOnePassedLine = 'PROBE: PASSED for the test named; no verdict was saved'
$script:probeBeforeFailedLine = 'PROBE: FAILED ({0} exit {1})'
$script:probeNoAppLine = 'PROBE: FAILED ({0} named no test app)'
$script:probePesterFailedLine = "PROBE: FAILED ('{0}' exit {1}; a probe passes only when every test of its definition passed)"
$script:probeRulePassedLine = "PROBE: PASSED for rule '{0}'; no verdict was saved"
$script:probeRuleFailedLine = "PROBE: FAILED (rule '{0}' exit {1})"
$script:probeNoTargetLine = "PROBE: FAILED (a probe runs one test definition, named by the file it lives in: -Only '<a test file under {0}>::<test>')"
$script:probeRootJoin = ' | '
$script:probePhaseLine = 'PROBE TIME {0}s  {1}'
$script:probePhaseDigits = 2
$script:probeLibraryPhase = 'the gate library''s load into the probe''s runspace'
$script:probeManifestReadPhase = 'the manifest''s read'
$script:probeEnvironmentPhase = 'the run''s time zone, variables and folder'
$script:manifestWorkflowGapFormat = '{0} is no step of the manifest (a delivery step is listed with Delivery)'
$script:manifestProblemFormat = 'GATE: FAILED (gate.steps.psd1: {0})'
$script:manifestProblemSeparator = '; '
$script:manifestNoStateRootFormat = 'GATE: FAILED ({0})'
$script:dependencyUnmetFormat = 'GATE: FAILED (the pinned PowerShell modules did not install: {0})'
$script:dependencyUnmetEntryFormat = '{0} {1}: {2}'
$script:gateTimeZoneVariable = 'TZ'
$script:gateTimeZone = 'UTC'
$script:probeDependencyPhase = 'the pinned PowerShell modules'' presence'
$script:probeTargetPhase = 'the probed test''s lookup in its file'
$script:probeLintStartPhase = 'the lint thread''s start beside the runner'
$script:probeLockPhase = 'the session''s probe lock'
$script:probeStartPhase = 'the probe''s own pwsh start, before its first line'
$script:probeWholePhase = 'the whole probe, from its pwsh start to its verdict'
$script:probeStoppedLine = 'PROBE: FAILED (the probe stopped on an error: {0})'
$script:probeNoCodeLine = 'PROBE: FAILED (the probe returned no exit code)'
$script:probeLintPhase = 'lint of the probed file, waited on past the runner''s exit'
$script:probeLintCommand = 'Get-ProbeLintFailure'
$script:probeLintStartAction = 'Start its lint thread'
$script:probeLintTypeCheckFolderKey = 'typeCheckFolder'
$script:probeLintTypeCheckRunKey = 'typeCheckRun'
$script:probeParentSegment = '..'
$script:probeLintTypeCheckKeys = @($script:probeLintTypeCheckFolderKey, $script:probeLintTypeCheckRunKey)
$script:probeLintModules = @('GateProcessIO.ps1', 'GateVariableIO.ps1', 'GateFolderIO.ps1', 'GateRunspaceIO.ps1', 'GateCommand.ps1', 'GateRun.ps1')
$script:probePesterModules = @('GatePaths.ps1', 'GateFileIO.ps1', 'GateFileWriteIO.ps1', 'GateProcessIO.ps1', 'GateVariableIO.ps1', 'GateFolderIO.ps1', 'GateRunspaceIO.ps1', 'GateConsoleIO.ps1', 'Shared\PureCommands.ps1', 'GateIsolation.ps1', 'GatePester.ps1')
$script:probePesterCommand = 'Invoke-GatePesterProbe'
$script:probePesterStoppedLine = 'PROBE: FAILED (the Pester probe''s thread stopped on an error: {0})'
$script:probeLintNotRunLine = 'PROBE: FAILED (the lint of the probed file did not run: {0})'
$script:probeLintNoJob = 'its thread never started'
$script:probeRunPhase = 'the test runner, from its start to its exit'
$script:probeRunnerSetupPhase = 'the runner''s report, folder and command, before its start'
$script:probeBuildPhase = 'the probed code''s build, before the runner'
$script:probeVerdictPhase = 'the runner''s report, read into the probe''s verdict'
$script:soleStepKind = 1
$script:soleStepName = 1
$script:workflowItemPattern = '^(?<indent>\s*)-\s+(?<key>[\w-]+):\s*(?<value>.*)$'
$script:workflowKeyPattern = '^(?<indent>\s+)(?<key>[\w-]+):\s*(?<value>.*)$'
$script:workflowKeyIndent = 2
$script:workflowIndentGroup = 'indent'
$script:workflowKeyGroup = 'key'
$script:workflowValueGroup = 'value'
$script:workflowNameKey = 'name'
$script:workflowStepRunKey = 'run'
$script:workflowValueQuotes = [char[]]@("'", '"')
$script:commandProgramCount = 1
$script:probePathSeparator = '/'
$script:projectSegmentIndex = 0
$script:probeTargetParts = 2
$script:probeRuleIndex = 1
$script:noCount = 0
$script:countGroup = 1
$script:optionAbsent = 0
$script:optionValueOffset = 1

function Read-GateManifest([string]$RepoPath) {
    $path = Join-Path $RepoPath $script:gateManifestFile
    if (-not (Test-GateFile -Path $path)) { return $null }
    return Complete-GateManifest -Manifest (Read-GateDataFile -Path $path)
}

function Complete-GateTable($Table, [string[]]$Keys) {
    if ($Table -isnot [Collections.IDictionary]) { return $Table }
    $complete = @{}
    foreach ($key in $Table.Keys) { $complete[$key] = $Table[$key] }
    foreach ($key in @($Keys | Where-Object { -not $complete.ContainsKey($_) })) { $complete[$key] = $null }
    return $complete
}

function Complete-GateManifestStep($Step) {
    $complete = Complete-GateTable -Table $Step -Keys $script:gateManifestStepKeys
    if ($complete -isnot [Collections.IDictionary]) { return $complete }
    $check = if ($null -eq $complete.Check) { @{} } else { $complete.Check }
    $complete.Check = Complete-GateTable -Table $check -Keys $script:gateManifestCheckKeys
    $complete.Pester = Complete-GateTable -Table $complete.Pester -Keys $script:gateManifestPesterKeys
    $complete.Mutation = Complete-GateTable -Table $complete.Mutation -Keys $script:gateManifestMutationKeys
    $complete.PlaywrightInstall = Complete-GateTable -Table $complete.PlaywrightInstall -Keys $script:gateManifestPlaywrightKeys
    $complete.PublishCommand = Complete-GateTable -Table $complete.PublishCommand -Keys $script:gateManifestPublishKeys
    return $complete
}

function Complete-GateManifest($Manifest) {
    $complete = Complete-GateTable -Table $Manifest -Keys $script:gateManifestKeys
    if ($complete -isnot [Collections.IDictionary]) { return $complete }
    if ($null -eq $complete.Environment) { $complete.Environment = @{} }
    $sonar = if ($null -eq $complete.Sonar) { @{} } else { $complete.Sonar }
    $complete.Sonar = Complete-GateTable -Table $sonar -Keys $script:gateManifestSonarKeys
    $complete.Probe = Complete-GateTable -Table $complete.Probe -Keys $script:gateManifestProbeKeys
    if ($complete.Probe -is [Collections.IDictionary]) {
        foreach ($map in $script:gateManifestProbeMaps) { if ($null -eq $complete.Probe[$map]) { $complete.Probe[$map] = @{} } }
    }
    $complete.Steps = @($complete.Steps | Where-Object { $_ } | ForEach-Object { Complete-GateManifestStep -Step $_ })
    return $complete
}

function Test-ManifestUsesPowerShellModule($Manifest) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    if (@($Manifest.Steps | Where-Object { $null -ne $_.Pester -or $_.ScriptAnalyzer }).Count) { return $true }
    if ($Manifest.Probe -isnot [Collections.IDictionary]) { return $false }
    $roots = $Manifest.Probe.Roots
    return $null -ne $roots -and @($roots.Values | Where-Object { [string]::Equals([string]$_, $script:pesterRunner, [StringComparison]::Ordinal) }).Count
}

function Get-ManifestStepKind($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    $kinds = @($script:gateManifestStepKinds | Where-Object { $null -ne $Step[$_] })
    if ([string]::Equals([string]$Step.Sonar, $script:sonarIssuesRole, [StringComparison]::Ordinal)) { $kinds += $script:sonarIssuesKind }
    return @($kinds)
}

function Get-ManifestStepProblem($Step, [string[]]$Names, $Manifest) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    if ([string]::IsNullOrWhiteSpace($name)) { return @($script:manifestNoStepName) }
    $problems = [Collections.Generic.List[string]]::new()
    foreach ($key in @($Step.Keys | Where-Object { $_ -notin $script:gateManifestStepKeys })) { $problems.Add(($script:manifestUnreadStepKey -f $name, $key)) }
    $kinds = @(Get-ManifestStepKind -Step $Step)
    if ($kinds.Count -ne $script:soleStepKind) {
        $found = if ($kinds.Count) { $kinds -join $script:manifestKindJoin } else { $script:manifestNoKind }
        $problems.Add(($script:manifestKindCount -f $name, ($script:gateManifestStepKinds -join $script:manifestListJoin), $found))
    }
    foreach ($needed in @($Step.Needs | Where-Object { $_ -and $_ -notin $Names })) { $problems.Add(($script:manifestMissingNeed -f $name, $needed)) }
    foreach ($problem in @(Get-ManifestSonarRoleProblem -Step $Step -Manifest $Manifest)) { $problems.Add($problem) }
    foreach ($problem in @(Get-ManifestTierProblem -Step $Step -Manifest $Manifest)) { $problems.Add($problem) }
    if (-not $Step.Delivery -and -not @($Step.Inputs).Count) { $problems.Add(($script:manifestNoInputs -f $name)) }
    foreach ($problem in @(Get-ManifestStepEnvironmentProblem -Step $Step)) { $problems.Add($problem) }
    foreach ($problem in @(Get-ManifestStepTableProblem -Step $Step)) { $problems.Add($problem) }
    return @($problems)
}

function Get-ManifestStepEnvironmentProblem($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    if ($null -eq $Step.Environment) { return @() }
    $name = [string]$Step.Name
    if ($null -eq $Step.Run) { $script:manifestEnvironmentWithoutRun -f $name }
    if ($Step.Environment -isnot [Collections.IDictionary]) { $script:manifestStepEnvironmentNoTable -f $name }
}

function Get-ManifestPesterTableProblem($Pester, [string]$Name) {
    if ($null -eq $Pester) { return @() }
    @($Pester.Keys | Where-Object { $_ -notin $script:gateManifestPesterKeys }) | ForEach-Object { $script:manifestUnreadPesterKey -f $Name, $_ }
    if (-not @($Pester.Paths | Where-Object { $_ }).Count) { $script:manifestPesterNoPaths -f $Name }
    if ([bool]$Pester.Coverage -ne [bool]$Pester.Report) { $script:manifestPesterHalfCoverage -f $Name }
    if ($null -ne $Pester.Parallel -and $Pester.Parallel -isnot [bool]) { $script:manifestPesterParallel -f $Name }
    if ($null -ne $Pester.Isolated -and $Pester.Isolated -isnot [bool]) { $script:manifestPesterIsolated -f $Name }
    if ($Pester.Isolated -eq $true -and $Pester.Parallel -ne $false) { $script:manifestPesterIsolatedParallel -f $Name }
}

function Get-ManifestMutationTableProblem($Mutation, [string]$Name) {
    if ($null -eq $Mutation) { return @() }
    @($Mutation.Keys | Where-Object { $_ -notin $script:gateManifestMutationKeys }) | ForEach-Object { $script:manifestUnreadMutationKey -f $Name, $_ }
    @($script:gateManifestMutationRequired | Where-Object { [string]::IsNullOrWhiteSpace([string]$Mutation[$_]) }) | ForEach-Object { $script:manifestMutationMissing -f $Name, $_ }
}

function Get-ManifestStepTableProblem($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    $checkKeys = if ($Step.Check -is [Collections.IDictionary]) { @($Step.Check.Keys) } else { @() }
    $problems = @(@($checkKeys | Where-Object { $_ -and $_ -notin $script:gateManifestCheckKeys }) | ForEach-Object { $script:manifestUnreadCheck -f $name, $_ })
    $problems += @(Get-ManifestPesterTableProblem -Pester $Step.Pester -Name $name)
    $problems += @(Get-ManifestMutationTableProblem -Mutation $Step.Mutation -Name $name)
    return @($problems)
}

function Get-ManifestSonarRoleProblem($Step, $Manifest) {
    $Step = Complete-GateManifestStep -Step $Step
    if (-not $Step.Sonar) { return @() }
    $name = [string]$Step.Name
    $problems = @()
    if ($Step.Sonar -cnotin $script:gateManifestSonarRoles) { $problems += $script:manifestUnknownSonarRole -f $name, $Step.Sonar, ($script:gateManifestSonarRoles -join $script:manifestListJoin) }
    if ([string]::IsNullOrWhiteSpace($Manifest.Sonar.ProjectKey)) { $problems += $script:manifestNoProjectKey -f $name }
    return @($problems)
}

function Get-ManifestStepTier($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    if ($Step.Tier) { return [string]$Step.Tier }
    if (@($script:gateManifestFastKinds | Where-Object { $null -ne $Step[$_] }).Count) { return $script:fastTier }
    return $script:fullTier
}

function Get-ManifestTierProblem($Step, $Manifest) {
    $Step = Complete-GateManifestStep -Step $Step
    if ($null -eq $Step.Tier -and $Step.Delivery) { return @() }
    $name = [string]$Step.Name
    if ($null -ne $Step.Tier -and $Step.Tier -cnotin $script:gateManifestTiers) { return @($script:manifestUnknownTier -f $name, $Step.Tier, ($script:gateManifestTiers -join $script:manifestListJoin)) }
    if ($Step.Delivery) { return @($script:manifestDeliveryTier -f $name) }
    if ((Get-ManifestStepTier -Step $Step) -cne $script:fastTier) { return @() }
    if ($Step.Sonar) { return @($script:manifestFastSonar -f $name) }
    $full = @($Manifest.Steps | Where-Object { [string]$_.Name -cin @($Step.Needs) -and (Get-ManifestStepTier -Step $_) -cne $script:fastTier } | ForEach-Object { [string]$_.Name })
    return @($full | ForEach-Object { $script:manifestFastNeedsFull -f $name, $_ })
}

function Get-ManifestProbeProblem($Probe) {
    if (-not $Probe) { return @() }
    $Probe = Complete-GateTable -Table $Probe -Keys $script:gateManifestProbeKeys
    $problems = [Collections.Generic.List[string]]::new()
    if ($Probe -isnot [Collections.IDictionary]) { $Probe = Complete-GateTable -Table @{} -Keys $script:gateManifestProbeKeys }
    foreach ($key in @($Probe.Keys | Where-Object { $_ -cnotin $script:gateManifestProbeKeys })) { $problems.Add(($script:manifestUnreadProbeKey -f $key)) }
    if ($Probe.Kind -cnotin $script:gateManifestProbeKinds) { $problems.Add(($script:manifestUnknownProbeKind -f $Probe.Kind, ($script:gateManifestProbeKinds -join $script:manifestListJoin))) }
    $roots = $Probe.Roots
    if (-not $roots) { return @($problems) }
    if ($roots -isnot [hashtable]) { $problems.Add($script:manifestProbeRootsNoTable); return @($problems) }
    foreach ($root in @($roots.Keys | Where-Object { $roots[$_] -cnotin $script:gateManifestNodeRunners })) {
        $problems.Add(($script:manifestUnknownRunner -f $root, $roots[$root], ($script:gateManifestNodeRunners -join $script:manifestListJoin)))
    }
    return @($problems)
}

function Get-GateManifestProblem($Manifest) {
    if ($null -eq $Manifest) { return @($script:manifestAbsent -f $script:gateManifestFile) }
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $problems = [Collections.Generic.List[string]]::new()
    if ($Manifest.Schema -notin $script:gateManifestSchemas) { $problems.Add(($script:manifestUnknownSchema -f $Manifest.Schema, ($script:gateManifestSchemas -join $script:manifestListJoin))) }
    if ([string]::IsNullOrWhiteSpace($Manifest.Repo)) { $problems.Add($script:manifestNoRepo) }
    foreach ($key in @($Manifest.Keys | Where-Object { $_ -cnotin $script:gateManifestKeys })) { $problems.Add(($script:manifestUnreadKey -f $key)) }
    if ($Manifest.Environment -isnot [Collections.IDictionary]) { $problems.Add($script:manifestEnvironmentNoTable) }
    foreach ($problem in @(Get-ManifestProbeProblem -Probe $Manifest.Probe)) { $problems.Add($problem) }
    $steps = @($Manifest.Steps | Where-Object { $_ })
    if (-not $steps.Count) { $problems.Add($script:manifestNoSteps) }
    $names = @($steps | ForEach-Object { [string]$_.Name })
    foreach ($group in @($names | Group-Object | Where-Object { $_.Count -gt $script:soleStepName })) { $problems.Add(($script:manifestDuplicateStep -f $group.Name)) }
    $reports = @($steps | Where-Object { $null -ne $_.Pester -and $_.Pester.Report } | ForEach-Object { [string]$_.Pester.Report })
    foreach ($group in @($reports | Group-Object | Where-Object { $_.Count -gt $script:soleStepName })) { $problems.Add(($script:manifestDuplicateReport -f $group.Name)) }
    foreach ($step in $steps) {
        foreach ($problem in @(Get-ManifestStepProblem -Step $step -Names $names -Manifest $Manifest)) { $problems.Add($problem) }
    }
    return @($problems)
}

function Get-WorkflowRunStepName([string]$Text) {
    $names = [Collections.Generic.List[string]]::new()
    $item = $null
    foreach ($line in @($Text -split "`r?`n")) {
        $opened = [regex]::Match($line, $script:workflowItemPattern)
        $nested = [regex]::Match($line, $script:workflowKeyPattern)
        if ($opened.Success) {
            $item = @{ Indent = $opened.Groups[$script:workflowIndentGroup].Length; Name = $null; Run = $false; Counted = $false }
            $found = $opened
        }
        elseif ($item -and $nested.Success -and $nested.Groups[$script:workflowIndentGroup].Length -eq $item.Indent + $script:workflowKeyIndent) {
            $found = $nested
        }
        else { continue }
        $key, $value = $found.Groups[$script:workflowKeyGroup].Value, $found.Groups[$script:workflowValueGroup].Value
        if ($key -ceq $script:workflowNameKey) { $item.Name = $value.Trim().Trim($script:workflowValueQuotes) }
        if ($key -ceq $script:workflowStepRunKey) { $item.Run = $true }
        if ($item.Name -and $item.Run -and -not $item.Counted) { $names.Add($item.Name); $item.Counted = $true }
    }
    return @($names)
}

function Get-ManifestWorkflowGap($Manifest, [string]$RepoPath) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    if ([string]::IsNullOrWhiteSpace($Manifest.Workflow)) { return @() }
    $path = Join-Path $RepoPath $Manifest.Workflow
    if (-not (Test-GateFile -Path $path)) { return @($script:workflowMissing -f $Manifest.Workflow) }
    $named = @($Manifest.Steps | ForEach-Object { [string]$_.Name })
    return @(Get-WorkflowRunStepName -Text (Read-GateFileText -Path $path) | Where-Object { $_ -notin $named } | ForEach-Object { $script:workflowGapLine -f $_ })
}

function Get-ManifestEntryProblem($Manifest, [string]$RepoPath) {
    $problems = @(Get-GateManifestProblem -Manifest $Manifest)
    if ($problems.Count) { return $problems }
    return @(Get-ManifestWorkflowGap -Manifest $Manifest -RepoPath $RepoPath | ForEach-Object { $script:manifestWorkflowGapFormat -f $_ })
}

function Get-ManifestDependencyFailure($Manifest) {
    if (-not (Test-ManifestUsesPowerShellModule -Manifest $Manifest)) { return $null }
    $unmet = @(Get-GateDependency | Install-GateDependency | Where-Object State -EQ $script:dependencyFailed)
    if (-not $unmet.Count) { return $null }
    $entries = @($unmet | ForEach-Object { $script:dependencyUnmetEntryFormat -f $_.Name, $_.Version, $_.Detail })
    return $script:dependencyUnmetFormat -f ($entries -join $script:manifestProblemSeparator)
}

function Resolve-GatePathVariable([string]$Folder) {
    foreach ($name in $script:gatePathVariables) {
        $value = Get-GateVariable -Name $name
        if ([string]::IsNullOrWhiteSpace($value)) { $value = Get-GateScopedVariable -Name $name -Scope User }
        if ([string]::IsNullOrWhiteSpace($value)) { continue }
        Set-GateVariable -Name $name -Value ([IO.Path]::GetFullPath((Expand-GateVariableText -Text $value), $Folder))
    }
}

function Initialize-ManifestRun($Manifest, [string]$RepoPath, [switch]$Probe) {
    $problems = @(if (-not $Probe) { Get-ManifestEntryProblem -Manifest $Manifest -RepoPath $RepoPath })
    if ($problems.Count) { return [pscustomobject]@{ Failure = ($script:manifestProblemFormat -f ($problems -join $script:manifestProblemSeparator)); Pins = [TimeSpan]::Zero; Environment = [TimeSpan]::Zero } }
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $failure = Get-ManifestDependencyFailure -Manifest $Manifest
    $pins = $clock.Elapsed
    if (-not $failure) {
        Set-GateVariable -Name $script:gateTimeZoneVariable -Value $script:gateTimeZone
        foreach ($name in @($Manifest.Environment.Keys | Where-Object { $_ })) {
            if ([string]::IsNullOrWhiteSpace((Get-GateVariable -Name $name))) { Set-GateVariable -Name $name -Value $Manifest.Environment[$name] }
        }
        Resolve-GatePathVariable -Folder (Get-GateFolder)
        try { $null = Get-GateStateRoot }
        catch { $failure = $script:manifestNoStateRootFormat -f $_.Exception.Message }
        Set-GateFolder -Path $RepoPath
    }
    return [pscustomobject]@{ Failure = $failure; Pins = $pins; Environment = $clock.Elapsed - $pins }
}

function Invoke-ManifestCommand([string[]]$Command, [string]$Folder, [hashtable]$Environment) {
    $program, $programArguments = $Command
    Invoke-GateStreamedCommand -Command $program -Arguments @($programArguments | Where-Object { $null -ne $_ }) -WorkingDirectory $Folder -Environment $Environment
}

function Get-ManifestProbeRoot($Probe, [string]$File) {
    $roots = $Probe.Roots
    $root, $null = @($roots.Keys | Where-Object { $_ -and $File.StartsWith([string]$_, [StringComparison]::Ordinal) })
    return [pscustomobject]@{ Root = [string]$root; Runner = $(if ($root) { [string]$roots[$root] }) }
}

function Test-ManifestProbeAccepted($Probe, [string]$Test, [string]$Project, [string]$Runner) {
    if (-not $Test) { return $false }
    if ($Runner) { return $true }
    return -not $Test.Contains($script:probeTestJoin) -and $Project -in @($Probe.Projects)
}

function ConvertTo-CompiledProbeFile([string]$Path) {
    if (-not $Path.EndsWith($script:typeScriptSuffix, [StringComparison]::Ordinal)) { return $Path }
    return $Path.Remove($Path.Length - $script:typeScriptSuffix.Length) + $script:javaScriptSuffix
}

function Get-ManifestProbeRunnerFile($Probe, [string]$File, [string]$Root, [string]$Runner) {
    if (-not $Runner) { return $File }
    $compiled = Get-ManifestProbeKeyed -Table $Probe.Compiled -Key $Root
    if ($compiled) { return [string]$compiled + (ConvertTo-CompiledProbeFile -Path $File.Substring($Root.Length)) }
    $folder = ([string]$Probe.Folder).TrimEnd('/')
    $prefix = $folder + $script:probePathSeparator
    if ($folder -and $File.StartsWith($prefix, [StringComparison]::Ordinal)) { return $File.Substring($prefix.Length) }
    return $File
}

function Get-ManifestProbeTarget($Manifest, [string]$RepoPath, [string]$Only) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $file, $test = $Only -split $script:probeTestSeparator, $script:probeTargetParts
    $file = "$file".Trim().Replace('\', '/')
    $test = "$test".Trim()
    $project = $file.Split($script:probePathSeparator)[$script:projectSegmentIndex]
    $probeRoot = Get-ManifestProbeRoot -Probe $Manifest.Probe -File $file
    $root, $runner = $probeRoot.Root, $probeRoot.Runner
    if (-not (Test-ManifestProbeAccepted -Probe $Manifest.Probe -Test $test -Project $project -Runner $runner)) { return $null }
    if (-not (Test-GateFile -Path (Join-Path $RepoPath $file))) { return $null }
    $runnerFile = Get-ManifestProbeRunnerFile -Probe $Manifest.Probe -File $file -Root $root -Runner $runner
    return [pscustomobject]@{
        File = $file; RunnerFile = $runnerFile; Test = $test; Project = $project; Class = [IO.Path]::GetFileNameWithoutExtension($file); Runner = $runner
        Key = $(if ($runner) { [string]$root } else { $project }); PlaywrightArguments = @($Manifest.Probe.PlaywrightArguments | Where-Object { $_ })
    }
}

function Get-NodeProbeCommand($Target, [string]$Report) {
    if ([string]::Equals($Target.Runner, $script:vitestRunner, [StringComparison]::Ordinal)) {
        return @($script:vitestProbeCommand) + @($Target.RunnerFile) + $script:vitestProbeOptions + @(($script:vitestReportOption -f $Report), $script:vitestTestOption, $Target.Test)
    }
    if ([string]::Equals($Target.Runner, $script:pytestRunner, [StringComparison]::Ordinal)) {
        return @($script:pytestProbeCommand) + @(($script:pytestNodeId -f $Target.RunnerFile, $Target.Test)) + $script:pytestProbeOptions + @($script:pytestReportOption, $Report)
    }
    if ([string]::Equals($Target.Runner, $script:nodeRunner, [StringComparison]::Ordinal)) {
        return @($script:nodeProbeCommand) + @(($script:nodeReportOption -f $Report), ($script:nodeNameOption -f $Target.Test), $Target.RunnerFile)
    }
    return @($script:playwrightProbeCommand) + @($Target.PlaywrightArguments) + $script:playwrightProbeOptions + @($Target.Test)
}

function Get-PytestProbeCount([string]$Report) {
    $suite = ([xml](Read-GateFileText -Path $Report)).SelectSingleNode($script:junitSuitePath)
    $failed = [int]$suite.failures + [int]$suite.errors + [int]$suite.skipped
    return @(([int]$suite.tests - $failed), $failed)
}

function Get-TapProbeCount([string]$Report) {
    $text = Read-GateFileText -Path $Report
    $failed = [Linq.Enumerable]::Sum([int[]]@($script:tapFailLabels | ForEach-Object { Get-TapCount -Text $text -Label $_ }))
    return @((Get-TapCount -Text $text -Label $script:tapPassLabel), $failed)
}

function Get-TapCount([string]$Text, [string]$Label) {
    $found = [regex]::Match($Text, ($script:tapCountPattern -f [regex]::Escape($Label)))
    if ($found.Success) { return [int]$found.Groups[$script:countGroup].Value }
    return $script:noCount
}

function Get-NodeProbeVerdict([string]$Report, [string]$Runner, $ExitCode, [string]$Only) {
    if (-not (Test-GateFile -Path $Report)) { return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probeNoReportLine -f $ExitCode) } }
    $passed, $failed = if ([string]::Equals($Runner, $script:pytestRunner, [StringComparison]::Ordinal)) { Get-PytestProbeCount -Report $Report }
    elseif ([string]::Equals($Runner, $script:nodeRunner, [StringComparison]::Ordinal)) { Get-TapProbeCount -Report $Report }
    elseif ([string]::Equals($Runner, $script:vitestRunner, [StringComparison]::Ordinal)) { $document = Read-GateFileText -Path $Report | ConvertFrom-Json; [int]$document.numPassedTests, [int]$document.numFailedTests }
    else { $document = Read-GateFileText -Path $Report | ConvertFrom-Json; [int]$document.stats.expected, [int]$document.stats.unexpected }
    if ($ExitCode -ne $script:commandSucceeded -or $passed -lt $script:probeLeastRun -or $failed -ne $script:noCount) {
        return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probeCountLine -f $Only, $passed, $failed, $ExitCode) }
    }
    return [pscustomobject]@{ Code = $script:commandSucceeded; Line = $script:probeNodePassedLine }
}

function Get-ManifestProbeReportName([string]$Runner) {
    $extension = $script:probeReportExtensions[$Runner] ?? $script:probeJsonExtension
    return $script:probeReportFormat -f $extension
}

function Invoke-ManifestNodeProbe($Manifest, [string]$RepoPath, $Target, [string]$Only) {
    $setup = [Diagnostics.Stopwatch]::StartNew()
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $report = Join-Path (Get-GateOutputDirectory $Manifest.Repo) (Get-ManifestProbeReportName -Runner $Target.Runner)
    if (Test-GatePath -Path $report) { Remove-GateFile -Path $report }
    Publish-GateLine -Text ($script:probeRunningLine -f $Target.Test, $Target.File)
    $folder = if ($Manifest.Probe.Folder) { Join-Path $RepoPath $Manifest.Probe.Folder } else { $RepoPath }
    [string[]]$wrap = @(Get-ManifestProbeKeyed -Table $Manifest.Probe.Wrap -Key $Target.Key | Where-Object { $_ })
    $reportName = @{ $script:playwrightReportVariable = $report }
    $variables = @{} + $reportName
    $keyed = Get-ManifestProbeKeyed -Table $Manifest.Probe.Environment -Key $Target.Key
    if ($null -ne $keyed) { foreach ($name in @($keyed.Keys | Where-Object { $_ })) { $variables[$name] = [string]$keyed[$name] } }
    [string[]]$before = @(Get-ManifestProbeKeyed -Table $Manifest.Probe.Before -Key $Target.Key | Where-Object { $_ })
    Publish-GateLine -Text (Get-ProbePhaseLine -Elapsed $setup.Elapsed -Name $script:probeRunnerSetupPhase)
    if ($before.Count) {
        $null = Invoke-ProbePhase -Name $script:probeBuildPhase -Body { Invoke-ManifestCommand -Folder $folder -Environment $reportName -Command $before | Publish-ManifestOutput }
        if ($global:LASTEXITCODE -ne $script:commandSucceeded) { return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probeBeforeFailedLine -f ($before -join ' '), $global:LASTEXITCODE) } }
    }
    $null = Invoke-ProbePhase -Name $script:probeRunPhase -Body { Invoke-ManifestCommand -Folder $folder -Environment $variables -Command ($wrap + @(Get-NodeProbeCommand -Target $Target -Report $report)) | Publish-ManifestOutput }
    $exitCode = $global:LASTEXITCODE
    return Invoke-ProbePhase -Name $script:probeVerdictPhase -Body { Get-NodeProbeVerdict -Report $report -Runner $Target.Runner -ExitCode $exitCode -Only $Only }
}

function Start-ManifestProbeLint {
    [OutputType([pscustomobject])]
    [CmdletBinding(SupportsShouldProcess)]
    param($Manifest, [string]$RepoPath, $Target, [string]$LibraryRoot = $PSScriptRoot)
    if (-not $PSCmdlet.ShouldProcess($Target.File, $script:probeLintStartAction)) { return }
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $pin, $null = @(Get-GateDependency | Where-Object name -EQ $script:analyzerModule)
    $settings = Join-Path $RepoPath $script:gateManifestAnalyzerSettings
    $parameters = @{
        file = Join-Path $RepoPath $Target.File
        analyzerVersion = $(if ($pin) { [string]$pin.version })
        analyzerSettings = $(if (Test-GateFile -Path $settings) { $settings })
    }
    $typeCheck = Get-ManifestTypeCheckRun -Manifest $Manifest
    if ($typeCheck) {
        $parameters[$script:probeLintTypeCheckFolderKey] = $RepoPath
        $parameters[$script:probeLintTypeCheckRunKey] = Get-ProbeTypeCheckRun -Run $typeCheck -RepoPath $RepoPath -File $Target.File
    }
    return Start-GateScriptJob -Loader @($script:probeLintModules | ForEach-Object { Join-Path $LibraryRoot $_ }) -Command $script:probeLintCommand -Parameters $parameters
}

function Get-ProbeLintResult($Job) {
    if (-not $Job) { return $script:probeLintNotRunLine -f $script:probeLintNoJob }
    try { return Receive-GateJob -Job $Job }
    catch { return $script:probeLintNotRunLine -f $_.Exception.Message }
}

function Get-ManifestTypeCheckRun($Manifest) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    foreach ($step in @($Manifest.Steps | Where-Object { $_ })) {
        $run = [string[]]@($step.Run)
        $option = [array]::IndexOf($run, $script:pythonModuleOption)
        $module = $option + $script:optionValueOffset
        if ($option -ge $script:optionAbsent -and $module -lt $run.Count -and [string]::Equals($run[$module], $script:typeCheckModule, [StringComparison]::Ordinal)) { return , $run }
    }
    return $null
}

function Get-ProbeTypeCheckRun([string[]]$Run, [string]$RepoPath, [string]$File) {
    $probed = [IO.Path]::GetFullPath($File, $RepoPath)
    $kept = @($Run | Where-Object { -not (Test-ProbedFileHeldBy -Holder ([IO.Path]::GetFullPath($_, $RepoPath)) -Probed $probed) })
    return [string[]]($kept + @($File))
}

function Test-ProbedFileHeldBy([string]$Holder, [string]$Probed) {
    $relative = [IO.Path]::GetRelativePath($Holder, $Probed)
    $first, $null = $relative.Split([char[]]@([IO.Path]::DirectorySeparatorChar, [IO.Path]::AltDirectorySeparatorChar))
    return -not [IO.Path]::IsPathRooted($relative) -and -not [string]::Equals($first, $script:probeParentSegment, [StringComparison]::Ordinal)
}

function Test-ManifestIsolatedFile($Manifest, [string]$File) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    foreach ($step in @($Manifest.Steps | Where-Object { $_ })) {
        $pester = (Complete-GateManifestStep -Step $step).Pester
        if ($null -ne $pester -and $pester.Isolated -eq $true -and (Test-StepInputMatch -file $File -patterns @($pester.Paths))) { return $true }
    }
    return $false
}

function Get-ProbePhaseLine([TimeSpan]$Elapsed, [string]$Name) {
    $seconds = [Math]::Round($Elapsed.TotalSeconds, $script:probePhaseDigits).ToString([Globalization.CultureInfo]::InvariantCulture)
    return $script:probePhaseLine -f $seconds, $Name
}

function Get-ProbeBefore([object[]]$Handed, [TimeSpan]$Loaded) {
    if ($null -ne $Handed) { return $Handed }
    return , @([pscustomobject]@{ Elapsed = (Get-GateProcessAge) - $Loaded; Name = $script:probeStartPhase })
}

function Get-ProbeBeforeTotal([object[]]$Before) {
    $total = [TimeSpan]::Zero
    foreach ($phase in $Before) { $total += $phase.Elapsed }
    return $total
}

function Get-ProbeEntryLine([object[]]$Start, [TimeSpan]$Library, [TimeSpan]$Read, [TimeSpan]$Pins, [TimeSpan]$Environment) {
    foreach ($phase in $Start) { Get-ProbePhaseLine -Elapsed $phase.Elapsed -Name $phase.Name }
    Get-ProbePhaseLine -Elapsed $Library -Name $script:probeLibraryPhase
    Get-ProbePhaseLine -Elapsed $Read -Name $script:probeManifestReadPhase
    Get-ProbePhaseLine -Elapsed $Pins -Name $script:probeDependencyPhase
    Get-ProbePhaseLine -Elapsed $Environment -Name $script:probeEnvironmentPhase
}

function Invoke-ProbePhase([string]$Name, [scriptblock]$Body) {
    $clock = [Diagnostics.Stopwatch]::StartNew()
    $result = & $Body
    Publish-GateLine -Text (Get-ProbePhaseLine -Elapsed $clock.Elapsed -Name $Name)
    return $result
}

function Invoke-ManifestPesterProbe([string]$RepoPath, $Target, [bool]$Isolated, [string]$LibraryRoot = $PSScriptRoot) {
    Publish-GateLine -Text ($script:probeRunningLine -f $Target.Test, $Target.File)
    $code = Invoke-ProbePhase -Name $script:probeRunPhase -Body { Invoke-ManifestPesterThread -RepoPath $RepoPath -Target $Target -Isolated $Isolated -LibraryRoot $LibraryRoot }
    if ($code -eq $script:commandSucceeded) { return [pscustomobject]@{ Code = $script:commandSucceeded; Line = $script:probeOnePassedLine } }
    return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probePesterFailedLine -f $Target.Test, $code) }
}

function Invoke-ManifestPesterThread([string]$RepoPath, $Target, [bool]$Isolated, [string]$LibraryRoot) {
    $loader = @($script:probePesterModules | ForEach-Object { Join-Path $LibraryRoot $_ })
    $job = Start-GateScriptJob -Loader $loader -Command $script:probePesterCommand -Parameters @{ RepoPath = $RepoPath; OnlyFile = $Target.File; Only = $Target.Test; Isolated = $Isolated }
    try { $output = @(Receive-GateJob -Job $job) }
    catch {
        Publish-GateLine -Text ($script:probePesterStoppedLine -f $_.Exception.Message)
        return $script:commandFailed
    }
    $code, $rest = $output
    if ($code -is [int] -and $null -eq $rest) { return $code }
    Publish-GateLine -Text $script:probeNoCodeLine
    return $script:commandFailed
}

function Publish-ManifestOutput {
    param([Parameter(ValueFromPipeline)]$Line)
    process { Publish-GateLine -Text "$Line" }
}

function Get-ManifestProbeKeyed([Collections.IDictionary]$Table, [string]$Key) {
    return $Table[$Key]
}

function Get-DotnetBuiltApp([string[]]$Lines) {
    $printed = @($Lines | Where-Object { -not [string]::IsNullOrWhiteSpace($_) })
    if ($printed) { return $printed[-1].Trim() }
}

function Get-DotnetProbeVerdict([string]$Trx, $ExitCode, [string]$Only) {
    if (-not (Test-GateFile -Path $Trx)) { return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probeNoTrxLine -f $ExitCode) } }
    [xml]$document = Read-GateFileText -Path $Trx
    $counters = $document.TestRun.ResultSummary.Counters
    if ($ExitCode -ne $script:commandSucceeded -or [int]$counters.executed -lt $script:probeLeastRun -or [int]$counters.failed -ne $script:noCount) {
        return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probeExecutedLine -f $Only, $counters.executed, $counters.failed, $ExitCode) }
    }
    return [pscustomobject]@{ Code = $script:commandSucceeded; Line = $script:probeOnePassedLine }
}

function Get-ManifestCatalogProbeScript([string]$Only, [string]$LibraryRoot = $PSScriptRoot) {
    $file, $rule = $Only -split $script:probeTestSeparator, $script:probeTargetParts
    if ([string]::IsNullOrWhiteSpace($rule)) { return $null }
    $named = "$file".Trim().Replace('\', '/')
    $catalogs = Get-GateCatalogScriptMap
    $found, $null = @($catalogs.Values | Where-Object { [string]::Equals([IO.Path]::GetRelativePath($LibraryRoot, $_).Replace('\', '/'), $named, [StringComparison]::OrdinalIgnoreCase) })
    return $found
}

function Invoke-ManifestCatalogProbe($Manifest, [string]$RepoPath, [string]$Script, [string]$Only) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $rule = ($Only -split $script:probeTestSeparator, $script:probeTargetParts)[$script:probeRuleIndex].Trim()
    $output = Get-GateOutputDirectory $Manifest.Repo
    Publish-GateLine -Text ($script:probeRunningRuleLine -f $rule, [IO.Path]::GetFileName($Script), $Manifest.Repo)
    $command = @($script:childPowerShell) + $script:childPowerShellFileArguments + @($Script, $script:repoPathOption, $RepoPath, $script:repoOption, $Manifest.Repo, $script:outputPathOption, (Join-Path $output $script:probeCatalogFile), $script:onlyOption, $rule)
    Invoke-ManifestCommand -Folder $RepoPath -Command $command | Publish-ManifestOutput
    $code = if ($global:LASTEXITCODE -eq $script:commandSucceeded) { $script:commandSucceeded } else { $script:commandFailed }
    Publish-GateLine -Text $(if ($code -eq $script:commandSucceeded) { $script:probeRulePassedLine -f $rule } else { $script:probeRuleFailedLine -f $rule, $global:LASTEXITCODE })
    return $code
}

function Invoke-ManifestProbeEntry([string]$RepoPath, [string]$Only, $Clock, [TimeSpan]$Library, [object[]]$Before) {
    try {
        $manifest = Read-GateManifest -RepoPath $RepoPath
        $read = $Clock.Elapsed - $Library
        $run = Initialize-ManifestRun -Manifest $manifest -RepoPath $RepoPath -Probe
        if ($run.Failure) {
            Publish-GateLine -Text $run.Failure
            return $script:commandFailed
        }
        Get-ProbeEntryLine -Start $Before -Library $Library -Read $read -Pins $run.Pins -Environment $run.Environment | ForEach-Object { Publish-GateLine -Text $_ }
        $code = @(Invoke-ManifestProbe -Manifest $manifest -RepoPath $RepoPath -Only $Only)
        Publish-GateLine -Text (Get-ProbePhaseLine -Elapsed ((Get-ProbeBeforeTotal -Before $Before) + $Clock.Elapsed) -Name $script:probeWholePhase)
    }
    catch {
        Publish-GateLine -Text ($script:probeStoppedLine -f $_.Exception.Message)
        return $script:commandFailed
    }
    $first, $rest = $code
    if ($first -is [int] -and $null -eq $rest) { return $first }
    Publish-GateLine -Text $script:probeNoCodeLine
    return $script:commandFailed
}

function Invoke-ManifestProbe($Manifest, [string]$RepoPath, [string]$Only) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $catalog = Get-ManifestCatalogProbeScript -Only $Only
    $target, $lint = $null, $null
    if (-not $catalog) {
        $target = Invoke-ProbePhase -Name $script:probeTargetPhase -Body { if ($Manifest.Probe) { Get-ManifestProbeTarget -Manifest $Manifest -RepoPath $RepoPath -Only $Only } }
        if ($target) { $lint = Invoke-ProbePhase -Name $script:probeLintStartPhase -Body { Start-ManifestProbeLint -Manifest $Manifest -RepoPath $RepoPath -Target $target } }
    }
    try { $lock = Invoke-ProbePhase -Name $script:probeLockPhase -Body { Enter-SessionProbeLock } }
    catch {
        if ($lint) { $null = Get-ProbeLintResult -Job $lint }
        throw
    }
    try {
        if ($catalog) { return Invoke-ManifestCatalogProbe -Manifest $Manifest -RepoPath $RepoPath -Script $catalog -Only $Only }
        return Invoke-ManifestProbeInTurn -Manifest $Manifest -RepoPath $RepoPath -Only $Only -Target $target -Lint $lint
    }
    finally { Exit-GateSlot -Slot $lock }
}

function Invoke-ManifestProbeInTurn($Manifest, [string]$RepoPath, [string]$Only, $Target, $Lint) {
    if (-not $Target) {
        $named = if ($Manifest.Probe) { @($Manifest.Probe.Projects) + @($Manifest.Probe.Roots.Keys) } else { @() }
        Publish-GateLine -Text ($script:probeNoTargetLine -f ((@($named) | Where-Object { $_ }) -join $script:probeRootJoin))
        return $script:commandFailed
    }
    $verdict = Invoke-ManifestProbeRunner -Manifest $Manifest -RepoPath $RepoPath -Target $Target -Only $Only
    $lintFailure = Invoke-ProbePhase -Name $script:probeLintPhase -Body { Get-ProbeLintResult -Job $Lint }
    if ($lintFailure) { Publish-GateLine -Text $lintFailure }
    if (-not $lintFailure -or $verdict.Code -ne $script:commandSucceeded) { Publish-GateLine -Text $verdict.Line }
    if ($lintFailure) { return $script:commandFailed }
    return $verdict.Code
}

function Invoke-ManifestProbeRunner($Manifest, [string]$RepoPath, $Target, [string]$Only) {
    if ([string]::Equals($target.Runner, $script:pesterRunner, [StringComparison]::Ordinal)) { return Invoke-ManifestPesterProbe -RepoPath $RepoPath -Target $target -Isolated (Test-ManifestIsolatedFile -Manifest $Manifest -File $target.File) }
    if ($target.Runner) { return Invoke-ManifestNodeProbe -Manifest $Manifest -RepoPath $RepoPath -Target $target -Only $Only }
    $setup = [Diagnostics.Stopwatch]::StartNew()
    $results = Join-Path (Get-GateOutputDirectory $Manifest.Repo) $script:probeResultsFolder
    $trx = Join-Path $results $script:probeTrxFile
    if (Test-GatePath -Path $trx) { Remove-GateFile -Path $trx }
    Publish-GateLine -Text ($script:probeRunningDotnetLine -f $target.Test, $target.Class, $target.Project)
    [string[]]$wrap = @(Get-ManifestProbeKeyed -Table $Manifest.Probe.Wrap -Key $target.Key | Where-Object { $_ })
    $variables = Get-ManifestProbeKeyed -Table $Manifest.Probe.Environment -Key $target.Key
    $build = @($script:dotnetProbeBuildCommand) + @($target.Project) + $script:dotnetProbeBuildOptions
    Publish-GateLine -Text (Get-ProbePhaseLine -Elapsed $setup.Elapsed -Name $script:probeRunnerSetupPhase)
    [string[]]$named = @(Invoke-ProbePhase -Name $script:probeBuildPhase -Body { Invoke-ManifestCommand -Folder $RepoPath -Environment $variables -Command $build })
    $buildExit = $global:LASTEXITCODE
    if ($buildExit -ne $script:commandSucceeded) {
        $named | Publish-ManifestOutput
        return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probeBeforeFailedLine -f ($build -join ' '), $buildExit) }
    }
    $app = Get-DotnetBuiltApp -Lines $named
    if (-not $app) { return [pscustomobject]@{ Code = $script:commandFailed; Line = ($script:probeNoAppLine -f ($build -join ' ')) } }
    $dotnet = @($script:dotnetHost, $app, $script:xunitFilterOption, ($script:xunitProbeFilter -f $target.Class, $target.Test), $script:xunitTrxOption, $trx)
    $null = Invoke-ProbePhase -Name $script:probeRunPhase -Body { Invoke-ManifestCommand -Folder $RepoPath -Environment $variables -Command ($wrap + $dotnet) | Publish-ManifestOutput }
    $exitCode = $global:LASTEXITCODE
    return Invoke-ProbePhase -Name $script:probeVerdictPhase -Body { Get-DotnetProbeVerdict -Trx $trx -ExitCode $exitCode -Only $Only }
}
