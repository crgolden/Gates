Set-StrictMode -Version Latest
$script:gateManifestFile = 'gate.steps.psd1'
$script:gateLibraryScript = 'GateCommon.ps1'
$script:gateEntryScript = 'Invoke-RepoGate.ps1'
$script:gateManifestAnalyzerSettings = 'PSScriptAnalyzerSettings.psd1'
$script:gateManifestSchemas = @(1)
$script:gateManifestAnalyzerEntry = 'Invoke-GateScriptAnalyzer.ps1'
$script:gateManifestAnalyzerToolFiles = @($script:gateManifestAnalyzerEntry, 'ScriptAnalyzerReport.ps1', 'gate-dependencies.json')
$script:gateManifestAnalyzerPathOption = '-Path'
$script:gateManifestAnalyzerSettingsOption = '-Settings'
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
$script:tokenFormat = '{{{0}}}'
$script:repoToken = 'repo'
$script:outputToken = 'output'
$script:inspectCacheToken = 'inspectCache'
$script:sonarBranchToken = 'sonarBranch'
$script:sonarProjectToken = 'sonarProject'
$script:workflowToken = 'workflow'
$script:settingTokenFormat = 'setting:{0}'
$script:nodeLockMarker = 'node_modules\.package-lock.json'
$script:nodeBinMarker = 'node_modules\.bin\{0}.cmd'
$script:nodeIncomplete = 'incomplete install ({0} missing); run npm ci deliberately first'
$script:nodeDrift = "node_modules is not the lockfile's tree ({0} difference(s): {1}); run npm ci deliberately first"
$script:nodeDriftShown = 3
$script:nodeDriftJoin = '; '
$script:nodeInstalledDetail = '{0} present; every package matches package-lock.json'
$script:toolPresentDetail = 'present on PATH'
$script:toolMissingDetail = 'not on PATH'
$script:deliveryDetail = 'a delivery step, not a check'
$script:pesterStepRunner = 'Invoke-PesterStep.ps1'
$script:repoPathOption = '-RepoPath'
$script:pathsOption = '-Paths'
$script:onlyOption = '-Only'
$script:onlyFileOption = '-OnlyFile'
$script:throttleOption = '-Throttle'
$script:sequentialOption = '-Sequential'
$script:isolatedOption = '-Isolated'
$script:coverageOption = '-Coverage'
$script:reportOption = '-Report'
$script:repoOption = '-Repo'
$script:outputPathOption = '-OutputPath'
$script:optionValueJoin = ','
$script:strykerCommand = @('dotnet', 'stryker')
$script:strykerConfigOption = '--config-file'
$script:strykerOutputOption = '--output'
$script:strykerVersionOption = '--version'
$script:strykerReporterOption = '--reporter'
$script:strykerDashboardReporter = 'dashboard'
$script:strykerConfigKey = 'stryker-config'
$script:strykerProjectInfoKey = 'project-info'
$script:strykerReport = 'reports\mutation-report.json'
$script:strykerKeyVariable = 'STRYKER_DASHBOARD_API_KEY'
$script:strykerKeyMissing = '{0} is not in the environment'
$script:strykerNoUploader = 'the entry point named no Stryker report uploader'
$script:nodeCommand = 'node'
$script:javaHomeVariable = 'JAVA_HOME'
$script:probeTestSeparator = '::'
$script:probeTestJoin = ','
$script:typeScriptSuffix = '.ts'
$script:javaScriptSuffix = '.js'
$script:vitestProbeCommand = @('npx', 'vitest', 'run')
$script:vitestProbeOptions = @('--coverage.enabled=false', '--reporter=json')
$script:vitestReportOption = '--outputFile={0}'
$script:vitestTestOption = '-t'
$script:pytestProbeCommand = @('python', '-m', 'pytest')
$script:pytestNodeId = '{0}::{1}'
$script:pytestProbeOptions = @('-q', '--no-cov')
$script:pytestReportOption = '--junitxml={0}'
$script:nodeProbeCommand = @('node', '--test', '--test-reporter=tap')
$script:nodeReportOption = '--test-reporter-destination={0}'
$script:nodeNameOption = '--test-name-pattern={0}'
$script:playwrightProbeCommand = @('npx', 'playwright', 'test')
$script:playwrightProbeOptions = @('--reporter=json', '--grep')
$script:playwrightReportVariable = 'PLAYWRIGHT_JSON_OUTPUT_NAME'
$script:tapPassLabel = 'pass'
$script:tapFailLabels = @('fail', 'skipped', 'todo')
$script:tapCountPattern = '(?m)^# {0} (\d+)'
$script:junitSuitePath = '//testsuite'
$script:probeReportFormat = 'probe-report.{0}'
$script:probeReportExtensions = @{ pytest = 'xml'; node = 'tap' }
$script:probeJsonExtension = 'json'
$script:dotnetProbeCommand = @('dotnet', 'test', '--project')
$script:dotnetProbeConfiguration = @('--configuration', 'Release', '--')
$script:dotnetFilterOption = '--filter-query'
$script:dotnetProbeFilter = '/*/*/{0}/{1}'
$script:dotnetTrxOptions = @('--report-xunit-trx', '--report-xunit-trx-filename')
$script:dotnetResultsOption = '--results-directory={0}'
$script:probeResultsFolder = 'probe-results'
$script:probeTrxFile = 'probe.trx'
$script:probeCatalogFile = 'probe-catalog.csv'
$script:analyzerModule = 'PSScriptAnalyzer'
$script:probeRunningLine = "PROBE: running one test, '{0}' of {1}; no gate record or verdict is written"
$script:probeRunningDotnetLine = "PROBE: running one test, '{0}' of {1} in {2}; no gate record or verdict is written"
$script:probeRunningRuleLine = "PROBE: running one test, rule '{0}' of {1} over {2}; no gate record or verdict is written"
$script:probeLeastRun = 1
$script:defaultTestFloor = 1
$script:probeNoReportLine ='PROBE: FAILED (no report, exit {0})'
$script:probeNoTrxLine = 'PROBE: FAILED (no TRX, exit {0})'
$script:probeCountLine = "PROBE: FAILED (a probe passes when its test ran and nothing failed, and '{0}' passed {1}, failed {2}, exit {3})"
$script:probeExecutedLine = "PROBE: FAILED (a probe passes when its test ran and nothing failed, and '{0}' executed {1}, failed {2}, exit {3})"
$script:probeNodePassedLine = 'PROBE: PASSED for the test named, against the last build; no verdict was saved'
$script:probeOnePassedLine = 'PROBE: PASSED for the test named; no verdict was saved'
$script:probeBeforeFailedLine = 'PROBE: FAILED ({0} exit {1})'
$script:probePesterFailedLine = "PROBE: FAILED ('{0}' exit {1}; a probe passes only when every test of its definition passed)"
$script:probeRulePassedLine = "PROBE: PASSED for rule '{0}'; no verdict was saved"
$script:probeRuleFailedLine = "PROBE: FAILED (rule '{0}' exit {1})"
$script:probeBehindLine = 'PROBE: FAILED ({0})'
$script:probeNoTargetLine = "PROBE: FAILED (a probe runs one test definition, named by the file it lives in: -Only '<a test file under {0}>::<test>')"
$script:probeRootJoin = ' | '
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
$script:gateManifestModule = 'GateManifest.ps1'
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
    $Manifest = Complete-GateManifest -Manifest $Manifest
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
    $Manifest = Complete-GateManifest -Manifest $Manifest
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
    $Manifest = Complete-GateManifest -Manifest $Manifest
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

function Expand-ManifestToken([string]$Text, [hashtable]$Tokens) {
    foreach ($name in $Tokens.Keys) { $Text = $Text.Replace(($script:tokenFormat -f $name), [string]$Tokens[$name]) }
    return $Text
}

function Resolve-ManifestPath([string]$Path, [hashtable]$Tokens) {
    $expanded = Expand-ManifestToken -Text $Path -Tokens $Tokens
    if ([IO.Path]::IsPathRooted($expanded)) { return $expanded }
    return Join-Path $Tokens.repo $expanded
}

function Get-ManifestStepInput($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    $patterns = @($Step.Inputs)
    if ($patterns -contains $script:wholeRepoInput) { return $patterns }
    return @($patterns) + $script:gateManifestFile
}

function Get-ManifestSonarBranch($Manifest) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    if (-not [string]::IsNullOrWhiteSpace($Manifest.Sonar.Branch)) { return [string]$Manifest.Sonar.Branch }
    Get-SonarBranchName
}

function Get-ManifestTokenTable($Manifest, [string]$RepoPath) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $output = Get-GateOutputDirectory $Manifest.Repo
    $tokens = @{
        $script:repoToken = $RepoPath; $script:outputToken = $output; $script:inspectCacheToken = (New-InspectCodeCache $output); $script:sonarBranchToken = (Get-ManifestSonarBranch -Manifest $Manifest)
        $script:sonarProjectToken = [string]$Manifest.Sonar.ProjectKey; $script:workflowToken = [string]$Manifest.Workflow
    }
    foreach ($setting in @(Get-ManifestSetting -Manifest $Manifest -RepoPath $RepoPath)) { $tokens[($script:settingTokenFormat -f $setting.Name)] = [string]$setting.Value }
    return $tokens
}

function Get-ManifestSetting($Manifest, [string]$RepoPath) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    if ([string]::IsNullOrWhiteSpace($Manifest.Settings)) { return @() }
    return @((Read-GateFileText -Path (Join-Path $RepoPath $Manifest.Settings) | ConvertFrom-Json).PSObject.Properties)
}

function Get-ManifestWorkingFolder($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    if ($Step.WorkingDirectory) { return Resolve-ManifestPath -Path $Step.WorkingDirectory -Tokens $Tokens }
    return $Tokens.repo
}

function Invoke-ManifestNodeInstall($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    Use-GateModule $script:gateNodeModule
    $name = [string]$Step.Name
    $packageRoot = Get-ManifestWorkingFolder -Step $Step -Tokens $Tokens
    $markers = @($script:nodeLockMarker) + @($Step.NodeInstall | ForEach-Object { $script:nodeBinMarker -f $_ })
    $absent = @($markers | Where-Object { -not (Test-GatePath -Path (Join-Path $packageRoot $_)) })
    if ($absent.Count) { Stop-GateRun $name ($script:nodeIncomplete -f ($absent -join $script:manifestListJoin)) }
    $drift = @(Get-NodeInstallDrift -packageRoot $packageRoot)
    if ($drift.Count) { Stop-GateRun $name ($script:nodeDrift -f $drift.Count, (($drift | Select-Object -First $script:nodeDriftShown) -join $script:nodeDriftJoin)) }
    Write-Row $name $script:gatePassVerdict ($script:nodeInstalledDetail -f (@($Step.NodeInstall) -join $script:manifestListJoin))
}

function Test-ManifestKindStep($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    [bool]($Step.Tool -or $null -ne $Step.NodeInstall -or $Step.PlaywrightInstall -or $Step.PublishCommand -or $Step.Mutation -or $Step.JsonSchema -or $Step.ScriptAnalyzer -or $Step.Pester)
}

function Get-ManifestScriptAnalyzerCommand([hashtable]$Tokens, [string]$LibraryRoot = $PSScriptRoot) {
    @($script:childPowerShell) + $script:childPowerShellFileArguments + @(
        (Join-Path $LibraryRoot $script:gateManifestAnalyzerEntry), $script:gateManifestAnalyzerPathOption, $Tokens.repo,
        $script:gateManifestAnalyzerSettingsOption, (Join-Path $Tokens.repo $script:gateManifestAnalyzerSettings))
}

function Invoke-ManifestKindStep($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    if ($Step.Tool) {
        if (Find-GateCommandPath -Name $Step.Tool) { Write-Row $name $script:gatePassVerdict $script:toolPresentDetail } else { Stop-GateRun $name $script:toolMissingDetail }
        return
    }
    if ($null -ne $Step.NodeInstall) { Invoke-ManifestNodeInstall -Step $Step -Tokens $Tokens; return }
    $folder = Get-ManifestWorkingFolder -Step $Step -Tokens $Tokens
    if ($Step.PlaywrightInstall) {
        $manifestDryRun, $manifestInstall = @($Step.PlaywrightInstall.DryRun), @($Step.PlaywrightInstall.Install)
        Install-PlaywrightBrowser $name { Invoke-ManifestCommand -Command $manifestDryRun -Folder $folder } { Invoke-ManifestCommand -Command $manifestInstall -Folder $folder }
        return
    }
    if ($Step.PublishCommand) {
        Test-PublishCommandLine $name (Join-Path $Tokens.repo $Tokens.workflow) ([string]$Step.PublishCommand.App) $folder (Expand-ManifestToken -Text ([string]$Step.PublishCommand.Messages) -Tokens $Tokens)
        return
    }
    if ($Step.Mutation) {
        $mutationStep, $mutationTokens = $Step, $Tokens
        Invoke-SlotFreeStep -Step { Invoke-ManifestMutation -Step $mutationStep -Tokens $mutationTokens }
        return
    }
    if ($Step.JsonSchema) {
        Test-JsonSchemaStep -Name $name -RepoPath $Tokens.repo -Patterns @($Step.JsonSchema) -Files @($script:gateManifest.Keys)
        return
    }
    if ($Step.ScriptAnalyzer) {
        foreach ($file in $script:gateManifestAnalyzerToolFiles) { Use-GateModule $file }
        Invoke-ManifestCommand -Command (Get-ManifestScriptAnalyzerCommand -Tokens $Tokens) -Folder $Tokens.repo
        Assert-StepExit $name
        return
    }
    Invoke-ManifestCommand -Command (Get-ManifestPesterCommand -Pester $Step.Pester -Tokens $Tokens -Throttle (Get-StepConcurrency)) -Folder $Tokens.repo
    Assert-StepExit $name
}

function Get-ManifestPesterCommand($Pester, [hashtable]$Tokens, [string]$Only, [string]$OnlyFile, [int]$Throttle, [string]$LibraryRoot = $PSScriptRoot) {
    $Pester = Complete-GateTable -Table $Pester -Keys $script:gateManifestPesterKeys
    $command = @($script:childPowerShell) + $script:childPowerShellFileArguments + @((Join-Path $LibraryRoot $script:pesterStepRunner), $script:repoPathOption, $Tokens.repo, $script:pathsOption, (@($Pester.Paths) -join $script:optionValueJoin))
    if ($Pester.Isolated -eq $true) { $command += $script:isolatedOption }
    if ($Only) { return $command + @($script:onlyOption, $Only, $script:onlyFileOption, $OnlyFile) }
    $command += @($script:throttleOption, "$Throttle")
    if ($null -ne $Pester.Parallel -and -not $Pester.Parallel) { $command += $script:sequentialOption }
    if ($Pester.Coverage) { $command += @($script:coverageOption, (@($Pester.Coverage) -join $script:optionValueJoin), $script:reportOption, (Resolve-ManifestPath -Path $Pester.Report -Tokens $Tokens)) }
    return $command
}

function Get-ManifestMutationCommand($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $config = Resolve-ManifestPath -Path $Step.Mutation.Config -Tokens $Tokens
    $strykerConfig = (Read-GateFileText -Path $config | ConvertFrom-Json).$($script:strykerConfigKey)
    $command = @($script:strykerCommand) + @($script:strykerConfigOption, $config, $script:strykerOutputOption, (Resolve-ManifestPath -Path $Step.Mutation.Output -Tokens $Tokens))
    if (-not $Step.Mutation.Dashboard) { return $command }
    return $command + @($script:strykerVersionOption, $Tokens.sonarBranch) + @($strykerConfig.reporters | Where-Object { $_ -cne $script:strykerDashboardReporter } | ForEach-Object { $script:strykerReporterOption, $_ })
}

function Invoke-ManifestMutation($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    if ($Step.Mutation.Dashboard -and [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:strykerKeyVariable))) { Stop-GateRun $name ($script:strykerKeyMissing -f $script:strykerKeyVariable); return }
    if ($Step.Mutation.Dashboard -and [string]::IsNullOrWhiteSpace($script:gateManifestStrykerUploader)) { Stop-GateRun $name $script:strykerNoUploader; return }
    $output = Resolve-ManifestPath -Path $Step.Mutation.Output -Tokens $Tokens
    if (Test-GatePath -Path $output) { Remove-GatePath -Path $output }
    Invoke-ManifestCommand -Command (Get-ManifestMutationCommand -Step $Step -Tokens $Tokens) -Folder (Resolve-ManifestPath -Path $Step.Mutation.Folder -Tokens $Tokens)
    if (-not $Step.Mutation.Dashboard) { Assert-StepExit $name; return }
    if ($global:LASTEXITCODE -ne $script:commandSucceeded) { Assert-StepExit $name; return }
    $project = (Read-GateFileText -Path (Resolve-ManifestPath -Path $Step.Mutation.Config -Tokens $Tokens) | ConvertFrom-Json).$($script:strykerConfigKey).$($script:strykerProjectInfoKey).name
    Invoke-ManifestCommand -Command @($script:nodeCommand, $script:gateManifestStrykerUploader, (Join-Path $output $script:strykerReport), $project, $Tokens.sonarBranch) -Folder $Tokens.repo
    Assert-StepExit $name
}

function Complete-ManifestStep($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    if ($Step.Check.Trx) {
        $floor = if ($null -ne $Step.Check.Floor) { [int]$Step.Check.Floor } else { $script:defaultTestFloor }
        Test-Trx $name (Resolve-ManifestPath -Path $Step.Check.Trx -Tokens $Tokens) $global:LASTEXITCODE -floor $floor
        return
    }
    if ($Step.Check.Sarif) { Test-Sarif $name (Resolve-ManifestPath -Path $Step.Check.Sarif -Tokens $Tokens); return }
    if ([string]$Step.Sonar -cin $script:sonarScanRole, $script:sonarEndRole) { Assert-SonarScanExit $name $Tokens.sonarProject $Tokens.sonarBranch; return }
    Assert-StepExit $name
}

function Invoke-ManifestCommand([string[]]$Command, [string]$Folder, [hashtable]$Environment) {
    $program, $programArguments = $Command
    Invoke-GateStreamedCommand -Command $program -Arguments @($programArguments | Where-Object { $null -ne $_ }) -WorkingDirectory $Folder -Environment $Environment
}

function Get-ManifestStepEnvironment($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    $environment = @{}
    if ($null -ne $Step.Environment) {
        foreach ($name in @($Step.Environment.Keys | Where-Object { $_ })) { $environment[$name] = [string]$Step.Environment[$name] }
    }
    if ($Step.Sonar -cin $script:sonarBeginRole, $script:sonarBuildRole, $script:sonarScanRole, $script:sonarEndRole) { $environment[$script:javaHomeVariable] = Get-SonarScannerJavaHome ([string]$Step.Name) }
    return $environment
}

function Invoke-ManifestStepBody($Step, [hashtable]$Tokens, [hashtable]$State) {
    $Step = Complete-GateManifestStep -Step $Step
    Use-GateModule $script:gateManifestModule
    $name = [string]$Step.Name
    if (Test-ManifestKindStep -Step $Step) {
        Invoke-ManifestKindStep -Step $Step -Tokens $Tokens
        return
    }
    if ([string]::Equals([string]$Step.Sonar, $script:sonarIssuesRole, [StringComparison]::Ordinal)) {
        Assert-NoOpenSonarIssue $name $Tokens.sonarProject $Tokens.sonarBranch $State.SonarStartedAt
        return
    }
    if ($Step.Sonar -cin $script:sonarBeginRole, $script:sonarScanRole) { $State.SonarStartedAt = [DateTimeOffset]::UtcNow }
    foreach ($path in @($Step.Remove | Where-Object { $_ } | ForEach-Object { Resolve-ManifestPath -Path $_ -Tokens $Tokens })) {
        if (Test-GatePath -Path $path) { Remove-GatePath -Path $path }
    }
    $folder = if ($Step.WorkingDirectory) { Resolve-ManifestPath -Path $Step.WorkingDirectory -Tokens $Tokens } else { $Tokens.repo }
    Invoke-ManifestCommand -Command @($Step.Run | ForEach-Object { Expand-ManifestToken -Text $_ -Tokens $Tokens }) -Folder $folder -Environment (Get-ManifestStepEnvironment -Step $Step)
    Complete-ManifestStep -Step $Step -Tokens $Tokens
}

function Register-ManifestStep($Manifest) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $steps = @($Manifest.Steps | Where-Object { -not $_.Delivery })
    Register-GateStep @($steps | ForEach-Object { [string]$_.Name })
    foreach ($step in $steps) { Register-StepInput ([string]$step.Name) @(Get-ManifestStepInput -Step $step) }
    $volatile = @($steps | Where-Object { $_.Volatile } | ForEach-Object { [string]$_.Name })
    if ($volatile.Count) { Register-VolatileStep $volatile }
}

function Invoke-ManifestGate($Manifest, [string]$RepoPath) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    Register-ManifestStep -Manifest $Manifest
    return Invoke-Gate {
        Initialize-GateState $Manifest.Repo $RepoPath
        Invoke-GateLibraryStep
        $tierTokens = Get-ManifestTokenTable -Manifest $Manifest -RepoPath $RepoPath
        $tierState = @{ SonarStartedAt = $null }
        $checks = @($Manifest.Steps | Where-Object { -not $_.Delivery })
        $fast = @($checks | Where-Object { (Get-ManifestStepTier -Step $_) -ceq $script:fastTier })
        Invoke-ManifestTier -Steps $fast -Tokens $tierTokens -State $tierState -Fast
        Invoke-GateCatalogStep
        foreach ($delivery in @($Manifest.Steps | Where-Object { $_.Delivery })) { Write-Row ([string]$delivery.Name) $script:gateNotRunVerdict $script:deliveryDetail }
        Complete-FastTier
        Invoke-ManifestTier -Steps @($checks | Where-Object { (Get-ManifestStepTier -Step $_) -cne $script:fastTier }) -Tokens $tierTokens -State $tierState
        Complete-Gate
    }
}

function Invoke-ManifestTier([object[]]$Steps, [hashtable]$Tokens, [hashtable]$State, [switch]$Fast) {
    $manifestTokens, $manifestState = $Tokens, $State
    foreach ($manifestStep in $Steps) {
        Invoke-GateStep -Name ([string]$manifestStep.Name) -Needs @($manifestStep.Needs | Where-Object { $_ }) -Always:([bool]($Fast -or $manifestStep.Always -or $manifestStep.Sonar)) -Body {
            Invoke-ManifestStepBody -Step $manifestStep -Tokens $manifestTokens -State $manifestState
        }
    }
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
        return @($script:pytestProbeCommand) + @(($script:pytestNodeId -f $Target.RunnerFile, $Target.Test)) + $script:pytestProbeOptions + @(($script:pytestReportOption -f $Report))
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
    if ($before.Count) {
        Invoke-ManifestCommand -Folder $folder -Environment $reportName -Command $before | Publish-ManifestOutput
        if ($global:LASTEXITCODE -ne $script:commandSucceeded) { Publish-GateLine -Text ($script:probeBeforeFailedLine -f ($before -join ' '), $global:LASTEXITCODE); return $script:commandFailed }
    }
    Invoke-ManifestCommand -Folder $folder -Environment $variables -Command ($wrap + @(Get-NodeProbeCommand -Target $Target -Report $report)) | Publish-ManifestOutput
    $verdict = Get-NodeProbeVerdict -Report $report -Runner $Target.Runner -ExitCode $global:LASTEXITCODE -Only $Only
    Publish-GateLine -Text $verdict.Line
    return $verdict.Code
}

function Get-ManifestProbeLintFailure($Manifest, [string]$RepoPath, $Target) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $pin, $null = @(Get-GateDependency | Where-Object name -EQ $script:analyzerModule)
    $analyzer = if ($pin) { [string]$pin.version }
    $settings = Join-Path $RepoPath $script:gateManifestAnalyzerSettings
    $typeChecked = if (Test-ManifestTypeChecked -Manifest $Manifest) { $RepoPath }
    return Get-ProbeLintFailure -file (Join-Path $RepoPath $Target.File) -analyzerVersion $analyzer -analyzerSettings $(if (Test-GateFile -Path $settings) { $settings }) -typeCheckFolder $typeChecked
}

function Test-ManifestTypeChecked($Manifest) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    foreach ($step in @($Manifest.Steps | Where-Object { $_ })) {
        $run = [string[]]@($step.Run)
        $option = [array]::IndexOf($run, $script:pythonModuleOption)
        $module = $option + $script:optionValueOffset
        if ($option -ge $script:optionAbsent -and $module -lt $run.Count -and [string]::Equals($run[$module], $script:typeCheckModule, [StringComparison]::Ordinal)) { return $true }
    }
    return $false
}

function Test-ManifestIsolatedFile($Manifest, [string]$File) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    foreach ($step in @($Manifest.Steps | Where-Object { $_ })) {
        $pester = (Complete-GateManifestStep -Step $step).Pester
        if ($null -ne $pester -and $pester.Isolated -eq $true -and (Test-StepInputMatch -file $File -patterns @($pester.Paths))) { return $true }
    }
    return $false
}

function Invoke-ManifestPesterProbe([string]$RepoPath, $Target, [bool]$Isolated) {
    Publish-GateLine -Text ($script:probeRunningLine -f $Target.Test, $Target.File)
    $command = Get-ManifestPesterCommand -Pester @{ Paths = @($Target.File); Isolated = $Isolated } -Tokens @{ $script:repoToken = $RepoPath } -Only $Target.Test -OnlyFile $Target.File
    $lock = Enter-SessionProbeLock
    try { Invoke-ManifestCommand -Command $command -Folder $RepoPath | Publish-ManifestOutput }
    finally { Exit-GateSlot -Slot $lock }
    $code = if ($global:LASTEXITCODE -eq $script:commandSucceeded) { $script:commandSucceeded } else { $script:commandFailed }
    Publish-GateLine -Text $(if ($code -eq $script:commandSucceeded) { $script:probeOnePassedLine } else { $script:probePesterFailedLine -f $Target.Test, $global:LASTEXITCODE })
    return $code
}

function Publish-ManifestOutput {
    param([Parameter(ValueFromPipeline)]$Line)
    process { Publish-GateLine -Text "$Line" }
}

function Get-ManifestProbeKeyed([Collections.IDictionary]$Table, [string]$Key) {
    return $Table[$Key]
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

function Invoke-ManifestProbe($Manifest, [string]$RepoPath, [string]$Only) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $behind = Assert-OriginCatchUp $RepoPath
    if ($behind) { Publish-GateLine -Text ($script:probeBehindLine -f $behind); return $script:commandFailed }
    $catalog = Get-ManifestCatalogProbeScript -Only $Only
    if ($catalog) { return Invoke-ManifestCatalogProbe -Manifest $Manifest -RepoPath $RepoPath -Script $catalog -Only $Only }
    $target = if ($Manifest.Probe) { Get-ManifestProbeTarget -Manifest $Manifest -RepoPath $RepoPath -Only $Only }
    if (-not $target) {
        $named = if ($Manifest.Probe) { @($Manifest.Probe.Projects) + @($Manifest.Probe.Roots.Keys) } else { @() }
        Publish-GateLine -Text ($script:probeNoTargetLine -f ((@($named) | Where-Object { $_ }) -join $script:probeRootJoin))
        return $script:commandFailed
    }
    $lintFailure = Get-ManifestProbeLintFailure -Manifest $Manifest -RepoPath $RepoPath -Target $target
    if ($lintFailure) { Publish-GateLine -Text $lintFailure; return $script:commandFailed }
    if ([string]::Equals($target.Runner, $script:pesterRunner, [StringComparison]::Ordinal)) { return Invoke-ManifestPesterProbe -RepoPath $RepoPath -Target $target -Isolated (Test-ManifestIsolatedFile -Manifest $Manifest -File $target.File) }
    if ($target.Runner) { return Invoke-ManifestNodeProbe -Manifest $Manifest -RepoPath $RepoPath -Target $target -Only $Only }
    $results = Join-Path (Get-GateOutputDirectory $Manifest.Repo) $script:probeResultsFolder
    $trx = Join-Path $results $script:probeTrxFile
    if (Test-GatePath -Path $trx) { Remove-GateFile -Path $trx }
    Publish-GateLine -Text ($script:probeRunningDotnetLine -f $target.Test, $target.Class, $target.Project)
    [string[]]$wrap = @(Get-ManifestProbeKeyed -Table $Manifest.Probe.Wrap -Key $target.Key | Where-Object { $_ })
    $variables = Get-ManifestProbeKeyed -Table $Manifest.Probe.Environment -Key $target.Key
    $dotnet = @($script:dotnetProbeCommand) + @($target.Project) + $script:dotnetProbeConfiguration + @($script:dotnetFilterOption, ($script:dotnetProbeFilter -f $target.Class, $target.Test)) +
        $script:dotnetTrxOptions + @($script:probeTrxFile, ($script:dotnetResultsOption -f $results))
    Invoke-ManifestCommand -Folder $RepoPath -Environment $variables -Command ($wrap + $dotnet) | Publish-ManifestOutput
    $verdict = Get-DotnetProbeVerdict -Trx $trx -ExitCode $global:LASTEXITCODE -Only $Only
    Publish-GateLine -Text $verdict.Line
    return $verdict.Code
}
