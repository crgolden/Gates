#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    $script:library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $script:library 'GateOutput.ps1')
    . (Join-Path $script:library 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path $script:library 'GateFileIO.ps1')
    . (Join-Path $script:library 'GateProcessIO.ps1')
    . (Join-Path $script:library 'GateCommand.ps1')
    . (Join-Path $script:library 'GateManifest.ps1')
    . (Join-Path $script:library 'Testing\Generated.ps1')
    $script:files = @{}
    $script:data = @{}
    function Add-FakeFile([string]$Path, [string]$Text = (Get-LowercaseToken)) { $script:files[$Path.Replace('/', '\')] = $Text }
    Mock Test-GateFile { $script:files.ContainsKey($Path.Replace('/', '\')) }
    Mock Test-GatePath {
        $key = $Path.Replace('/', '\')
        $script:files.ContainsKey($key) -or @($script:files.Keys | Where-Object { $_.StartsWith("$key\", [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
    }
    Mock Read-GateFileText { $script:files[$Path.Replace('/', '\')] }
    Mock Read-GateDataFile { $script:data[$Path.Replace('/', '\')] }
    Mock Remove-GatePath { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Remove-GateFile { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Find-GateCommandPath { if ($Name -cne $script:missingTool) { Join-Path $TestDrive $Name } }
    Mock Invoke-GateStreamedCommand { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Publish-GateLine { }
    function Use-GateModule([string]$module) { }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Assert-StepExit([string]$name) { }
    function Get-StepConcurrency($Settings) { Get-GeneratedNumber }
    function Test-Trx([string]$name, [string]$trx, [int]$exit, [int]$floor) { }
    function Test-Sarif([string]$name, [string]$sarif) { }
    function Assert-SonarScanExit([string]$name, [string]$projectKey, [string]$branch, [string]$server) { }
    function Assert-NoOpenSonarIssue([string]$name, [string]$projectKey, [string]$branch, $since, [string]$server) { }
    function Get-SonarScannerJavaHome([string]$name) { }
    function Get-SonarBranchName { }
    function Get-GateOutputDirectory([string]$repo) { }
    function New-InspectCodeCache {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$gateOutput)
        if ($PSCmdlet.ShouldProcess($gateOutput)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Get-NodeInstallDrift([string]$packageRoot) { }
    function Install-PlaywrightBrowser([string]$name, [scriptblock]$dryRun, [scriptblock]$install) { }
    function Test-PublishCommandLine([string]$name, [string]$workflowPath, [string]$app, [string]$workingDirectory, [string]$messagesPath) { }
    function Test-JsonSchemaStep([string]$Name, [string]$RepoPath, [string[]]$Patterns, [string[]]$Files) { }
    function Get-GateDependency([string]$Path) { }
    function Get-ProbeLintFailure([string]$file, [string]$analyzerVersion, [string]$analyzerSettings) { }
    function Enter-SessionProbeLock([string]$SessionId) { }
    function Exit-GateSlot($Slot) { }
    function Assert-OriginCatchUp([string]$repoPath) { }
    function Invoke-SlotFreeStep([scriptblock]$Step) { & $Step }
    function Invoke-StoppedGateBody([scriptblock]$Body) {
        try { & $Body }
        catch [OperationCanceledException] { $null = $_ }
        $script:exit
    }
    function Register-GateStep([string[]]$Name) { }
    function Register-StepInput([string]$Step, [string[]]$Pattern) { }
    function Register-VolatileStep([string[]]$Name) { }
    function Initialize-GateState([string]$repo, [string]$repoPath, [string]$directory, [string]$ProbeStep, [string]$Only) { }
    function Invoke-GateLibraryStep { }
    function Invoke-GateCatalogStep { }
    function Get-GateCatalogScriptMap { [ordered]@{} }
    function Complete-Gate { }
    function Complete-FastTier { }
    function Test-StepCarried([string]$name) { }
    function Invoke-Gate([scriptblock]$Body) { }
    function Invoke-GateStep([string]$Name, [string[]]$Needs, [scriptblock]$Body, [switch]$Always) { }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Get-Token([string]$Name) { $script:tokenFormat -f $Name }
    function Join-Only([string]$File, [string]$Test) { $File + $script:probeTestSeparator + $Test }
    function Test-CommandPrefix([object[]]$Command, [object[]]$Opening, [int]$From = 0) { "$($Command[$From..($From + $Opening.Count - 1)])" -eq "$Opening" }
    function Get-RunStep([string]$Name = (Get-Word), [hashtable]$With = @{}) {
        $step = @{ Name = $Name; Run = @((Get-Word), (Get-Word)); Inputs = @($script:wholeRepoInput) }
        foreach ($key in $With.Keys) { $step[$key] = $With[$key] }
        return $step
    }
    function Get-Manifest([object[]]$Steps = @(Get-RunStep), [hashtable]$With = @{}) {
        $manifest = @{ Schema = 1; Repo = Get-Name; Steps = $Steps }
        foreach ($key in $With.Keys) { $manifest[$key] = $With[$key] }
        return $manifest
    }
    function Get-SonarManifest([object[]]$Steps) { Get-Manifest -Steps $Steps -With @{ Sonar = @{ ProjectKey = Get-Word } } }
    function Get-TokenTable { @{ repo = "$TestDrive"; output = Get-Folder; sonarBranch = Get-Word; sonarProject = Get-Word; workflow = Get-Word } }
    function Initialize-NodeRepo([string[]]$Tool) {
        $repo = Get-Folder
        Add-FakeFile (Join-Path $repo $script:nodeLockMarker)
        foreach ($name in $Tool) { Add-FakeFile (Join-Path $repo ($script:nodeBinMarker -f $name)) }
        return $repo
    }
}

Describe 'Read-GateManifest' {
    It 'must-read: the repo''s gate.steps.psd1 is read as data' {
        $path = Join-Path (Get-Folder) $script:gateManifestFile
        $name = Get-Name
        Add-FakeFile $path
        $script:data[$path] = @{ Schema = 1; Repo = $name }
        (Read-GateManifest -RepoPath (Split-Path -Parent $path)).Repo | Should -Be $name
        Should -Invoke Read-GateDataFile -Times 1 -Exactly -ParameterFilter { $Path -eq $path }
    }
    It 'control: a repo with no manifest reads as none' {
        Read-GateManifest -RepoPath (Get-Folder) | Should -BeNullOrEmpty
    }
}

Describe 'Test-ManifestUsesPowerShellModule' {
    BeforeEach {
        $script:step = @{ Name = Get-Name; Run = @(Get-Name) }
    }
    It 'must-find: a manifest with a Pester step uses the pinned modules' {
        Test-ManifestUsesPowerShellModule -Manifest @{ Steps = @(@{ Name = Get-Name; Pester = @{ Paths = @(Get-Name) } }) } | Should -BeTrue
    }
    It 'must-find: a manifest whose probe runs a folder with Pester uses the pinned modules' {
        $manifest = @{ Steps = @($script:step); Probe = @{ Kind = Get-Name; Roots = @{ (Get-Name) = $script:pesterRunner } } }
        Test-ManifestUsesPowerShellModule -Manifest $manifest | Should -BeTrue
    }
    It 'must-find: a manifest with a ScriptAnalyzer step uses the pinned modules' {
        Test-ManifestUsesPowerShellModule -Manifest @{ Steps = @(@{ Name = Get-Name; ScriptAnalyzer = $true }) } | Should -BeTrue
    }
    It 'control: a manifest with neither uses none' {
        $manifest = @{ Steps = @($script:step); Probe = @{ Kind = Get-Name; Roots = @{ (Get-Name) = Get-Name } } }
        Test-ManifestUsesPowerShellModule -Manifest $manifest | Should -BeFalse
    }
}

Describe 'Get-GateManifestProblem' {
    BeforeEach { $script:step = Get-Word }
    It 'control: a manifest of one run step with inputs has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest) | Should -BeNullOrEmpty
    }
    It 'must-fail: no manifest is one problem, naming the file' {
        Get-GateManifestProblem -Manifest $null | Should -Be @($script:manifestAbsent -f $script:gateManifestFile)
    }
    It 'must-fail: a schema this library does not read' {
        $schema = Get-GeneratedNumber
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Schema = $schema }) | Should -Contain ($script:manifestUnknownSchema -f $schema, ($script:gateManifestSchemas -join $script:manifestListJoin))
    }
    It 'must-fail: a blank repo' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Repo = ' ' }) | Should -Contain $script:manifestNoRepo
    }
    It 'must-fail: a Steps key holding nothing' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Steps = $null }) | Should -Contain $script:manifestNoSteps
    }
    It 'must-fail: a probe kind this library does not read' {
        $kind = Get-Word
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = $kind } }) |
            Should -Contain ($script:manifestUnknownProbeKind -f $kind, ($script:gateManifestProbeKinds -join $script:manifestListJoin))
    }
    It 'must-fail: a probe root run by no known runner' {
        $root, $runner = (Get-Word), (Get-Word)
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = $script:nodeProbeKind; Roots = @{ $root = $runner } } }) |
            Should -Contain ($script:manifestUnknownRunner -f $root, $runner, ($script:gateManifestNodeRunners -join $script:manifestListJoin))
    }
    It 'must-fail: probe roots that are no table' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = $script:pytestProbeKind; Roots = @(Get-Word) } }) | Should -Contain $script:manifestProbeRootsNoTable
    }
    It 'must-fail: a manifest key this library does not read' {
        $key = Get-Name
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ $key = 1 }) | Should -Contain ($script:manifestUnreadKey -f $key)
    }
    It 'must-fail: a probe key this library does not read' {
        $key = Get-Name
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = $script:nodeProbeKind; $key = @{} } }) | Should -Contain ($script:manifestUnreadProbeKey -f $key)
    }
    It 'must-pass: a probe naming every key this library reads has no problem' {
        $root = Get-Word
        $probe = @{ Kind = $script:nodeProbeKind; Projects = @(); Roots = @{ $root = $script:nodeRunner }; Folder = Get-Word; PlaywrightArguments = @(); Environment = @{}; Wrap = @{}; Before = @{}; Compiled = @{ $root = Get-Word } }
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = $probe; Environment = @{}; Settings = Get-Word }) | Should -BeNullOrEmpty
    }
    It 'must-pass: a Pester step whose files run one at a time beside its coverage has no problem' {
        $pester = @{ Name = $script:step; Pester = @{ Paths = @(Get-Word); Parallel = $false; Coverage = @(Get-Word); Report = Get-Word }; Inputs = @($script:wholeRepoInput) }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($pester)) | Should -BeNullOrEmpty
    }
    It 'must-fail: a Pester step whose Parallel is no boolean' {
        $pester = @{ Name = $script:step; Pester = @{ Paths = @(Get-Word); Parallel = Get-Word }; Inputs = @($script:wholeRepoInput) }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($pester)) | Should -Contain ($script:manifestPesterParallel -f $script:step)
    }
    It 'must-fail: two Pester steps writing one coverage report' {
        $report = Get-Word
        $steps = @(
            @{ Name = Get-Word; Pester = @{ Paths = @(Get-Word); Coverage = @(Get-Word); Report = $report }; Inputs = @($script:wholeRepoInput) }
            @{ Name = Get-Word; Pester = @{ Paths = @(Get-Word); Coverage = @(Get-Word); Report = $report }; Inputs = @($script:wholeRepoInput) })
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps $steps) | Should -Be @($script:manifestDuplicateReport -f $report)
    }
    It 'control: two Pester steps writing their own coverage reports' {
        $steps = @(
            @{ Name = Get-Word; Pester = @{ Paths = @(Get-Word); Coverage = @(Get-Word); Report = Get-Word }; Inputs = @($script:wholeRepoInput) }
            @{ Name = Get-Word; Pester = @{ Paths = @(Get-Word); Coverage = @(Get-Word); Report = Get-Word }; Inputs = @($script:wholeRepoInput) })
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps $steps) | Should -BeNullOrEmpty
    }
    It 'must-fail: two steps of one name' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @((Get-RunStep -Name $script:step), (Get-RunStep -Name $script:step))) | Should -Be @($script:manifestDuplicateStep -f $script:step)
    }
    It 'must-fail: a step that has no name' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name ' ')) | Should -Contain $script:manifestNoStepName
    }
    It 'must-fail: a step that holds a key the library does not read' {
        $key = Get-Name
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ $key = 1 })) | Should -Contain ($script:manifestUnreadStepKey -f $script:step, $key)
    }
    It 'must-fail: a step that is both a run and a tool check' {
        $kinds = $script:gateManifestStepKinds -join $script:manifestListJoin
        $both = $script:gateManifestStepKinds[0..1] -join $script:manifestKindJoin
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Tool = Get-Word })) | Should -Contain ($script:manifestKindCount -f $script:step, $kinds, $both)
    }
    It 'must-fail: a step that is none of the kinds' {
        $kinds = $script:gateManifestStepKinds -join $script:manifestListJoin
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = $script:step; Inputs = @($script:wholeRepoInput) })) | Should -Contain ($script:manifestKindCount -f $script:step, $kinds, $script:manifestNoKind)
    }
    It 'must-fail: a step that needs a step that does not exist' {
        $missing = Get-Word
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Needs = @($missing) })) | Should -Contain ($script:manifestMissingNeed -f $script:step, $missing)
    }
    It 'must-fail: a step that has an unknown Sonar role' {
        $role = Get-Word
        Get-GateManifestProblem -Manifest (Get-SonarManifest -Steps @(Get-RunStep -Name $script:step -With @{ Sonar = $role })) |
            Should -Contain ($script:manifestUnknownSonarRole -f $script:step, $role, ($script:gateManifestSonarRoles -join $script:manifestListJoin))
    }
    It 'must-fail: a step that has a Sonar role with no project key' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Sonar = $script:sonarBeginRole })) | Should -Contain ($script:manifestNoProjectKey -f $script:step)
    }
    It 'must-fail: a step that declares no inputs' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Inputs = @() })) | Should -Contain ($script:manifestNoInputs -f $script:step)
    }
    It 'must-fail: a step that holds a check the library does not read' {
        $check = Get-Name
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Check = @{ $check = 1 } })) | Should -Contain ($script:manifestUnreadCheck -f $script:step, $check)
    }
    It 'must-fail: a mutation step missing a key it needs' {
        $missing = $script:gateManifestMutationRequired | Get-Random
        $mutation = @{}
        @($script:gateManifestMutationRequired | Where-Object { $_ -ne $missing }) | ForEach-Object { $mutation[$_] = Get-Word }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = $script:step; Inputs = @($script:wholeRepoInput); Mutation = $mutation })) |
            Should -Contain ($script:manifestMutationMissing -f $script:step, $missing)
    }
    It 'must-fail: a mutation step that holds a key the library does not read' {
        $key = Get-Name
        $mutation = @{ Folder = Get-Word; Config = Get-Word; Output = Get-Word; $key = 1 }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = $script:step; Inputs = @($script:wholeRepoInput); Mutation = $mutation })) |
            Should -Contain ($script:manifestUnreadMutationKey -f $script:step, $key)
    }
    It 'control: a step of one kind, holding every key that kind needs, has no problem' {
        $mutation = @{ Folder = Get-Word; Config = Get-Word; Output = Get-Word; Dashboard = $true }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = $script:step; Inputs = @($script:wholeRepoInput); Mutation = $mutation })) | Should -BeNullOrEmpty
    }
    It 'control: a dotnet probe naming no roots has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = $script:dotnetProbeKind; Projects = @(Get-Name) } }) | Should -BeNullOrEmpty
    }
    It 'must-fail: a step that names environment variables and runs no command' {
        $tool = @{ Name = $script:step; Inputs = @($script:wholeRepoInput); Tool = Get-Word; Environment = @{ (Get-Name) = Get-Word } }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($tool)) | Should -Contain ($script:manifestEnvironmentWithoutRun -f $script:step)
    }
    It 'control: a run step that names environment variables has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With @{ Environment = @{ (Get-Name) = Get-Word } })) | Should -BeNullOrEmpty
    }
    It 'control: a node probe whose roots name known runners has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = $script:nodeProbeKind; Roots = @{ (Get-Word) = $script:vitestRunner; (Get-Word) = $script:playwrightRunner } } }) |
            Should -BeNullOrEmpty
    }
    It 'control: a delivery step needs no inputs' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = $script:step; Delivery = $true })) | Should -BeNullOrEmpty
    }
    It 'control: the Sonar issues check needs no command' {
        Get-GateManifestProblem -Manifest (Get-SonarManifest -Steps @(@{ Name = $script:step; Sonar = $script:sonarIssuesRole; Inputs = @($script:wholeRepoInput) })) | Should -BeNullOrEmpty
    }
    It 'must-fail: a step naming a tier that is none' {
        $tier = Get-Word
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Tier = $tier })) |
            Should -Contain ($script:manifestUnknownTier -f $script:step, $tier, ($script:gateManifestTiers -join $script:manifestListJoin))
    }
    It 'must-fail: a delivery step given a tier' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = $script:step; Delivery = $true; Tier = $script:fullTier })) | Should -Contain ($script:manifestDeliveryTier -f $script:step)
    }
    It 'must-fail: a step with a Sonar role in the fast tier' {
        Get-GateManifestProblem -Manifest (Get-SonarManifest -Steps @(Get-RunStep -Name $script:step -With @{ Tier = $script:fastTier; Sonar = $script:sonarBuildRole })) |
            Should -Contain ($script:manifestFastSonar -f $script:step)
    }
    It 'must-fail: a fast step that needs a full step' {
        $slow = Get-RunStep
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($slow, (Get-RunStep -Name $script:step -With @{ Tier = $script:fastTier; Needs = @($slow.Name) }))) |
            Should -Contain ($script:manifestFastNeedsFull -f $script:step, $slow.Name)
    }
    It 'control: a fast step that needs a tool check, itself fast, has no problem' {
        $tool = @{ Name = Get-Word; Tool = Get-Word; Inputs = @($script:wholeRepoInput) }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($tool, (Get-RunStep -With @{ Tier = $script:fastTier; Needs = @($tool.Name) }))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ManifestStepTier' {
    It 'must-tier: a step naming its tier is in it' {
        Get-ManifestStepTier -Step @{ Run = @(Get-Word); Tier = $script:fastTier } | Should -BeExactly $script:fastTier
    }
    It 'must-tier: a fast kind is fast' {
        Get-ManifestStepTier -Step @{ Tool = Get-Word } | Should -BeExactly $script:fastTier
    }
    It 'must-tier: a fast kind naming the full tier is full' {
        Get-ManifestStepTier -Step @{ Tool = Get-Word; Tier = $script:fullTier } | Should -BeExactly $script:fullTier
    }
    It 'control: a run step naming no tier is full' {
        Get-ManifestStepTier -Step @{ Run = @(Get-Word) } | Should -BeExactly $script:fullTier
    }
}

Describe 'Get-WorkflowRunStepName' {
    BeforeEach {
        $script:first, $script:second, $script:action = (Get-Word), (Get-Word), (Get-Word)
    }
    It 'must-name: every named step holding a run key, in file order, quoted or not' {
        $text = @"
jobs:
  build:
    steps:
      - name: $($script:first)
        run: dotnet build
      - name: $($script:action)
        uses: actions/checkout@v4
      - run: echo unnamed
      - name: '$($script:second)'
        if: always()
        run: |
          dotnet test
"@
        Get-WorkflowRunStepName -Text $text | Should -Be @($script:first, $script:second)
    }
    It 'control: a workflow with no run step names none' {
        $text = @"
steps:
  - name: $($script:action)
    uses: actions/checkout@v4
"@
        Get-WorkflowRunStepName -Text $text | Should -BeNullOrEmpty
    }
}

Describe 'Get-ManifestWorkflowGap' {
    BeforeEach {
        $script:repo = Get-Folder
        $script:workflow = Get-Word
        $script:stepName = Get-Word
        Add-FakeFile (Join-Path $script:repo $script:workflow) @"
steps:
  - name: $($script:stepName)
    run: dotnet build
"@
    }
    It 'must-fail: a workflow run step the manifest does not name is a gap' {
        Get-ManifestWorkflowGap -Manifest (Get-Manifest -With @{ Workflow = $script:workflow }) -RepoPath $script:repo | Should -Be @($script:workflowGapLine -f $script:stepName)
    }
    It 'control: a manifest naming every workflow run step has no gap' {
        Get-ManifestWorkflowGap -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:stepName) -With @{ Workflow = $script:workflow }) -RepoPath $script:repo | Should -BeNullOrEmpty
    }
    It 'must-fail: a workflow that is no file is a gap' {
        $missing = Get-Word
        Get-ManifestWorkflowGap -Manifest (Get-Manifest -With @{ Workflow = $missing }) -RepoPath $script:repo | Should -Be @($script:workflowMissing -f $missing)
    }
    It 'control: a manifest naming no workflow has no gap' {
        Get-ManifestWorkflowGap -Manifest (Get-Manifest) -RepoPath $script:repo | Should -BeNullOrEmpty
    }
}

Describe 'manifest paths and inputs' {
    BeforeEach { $script:tokens = Get-TokenTable }
    It 'must-expand: every token in a text is replaced by its value' {
        $before, $between = (Get-Word), (Get-Word)
        Expand-ManifestToken -Text "$before$(Get-Token $script:outputToken)$between$(Get-Token $script:sonarBranchToken)" -Tokens $script:tokens |
            Should -Be "$before$($script:tokens.output)$between$($script:tokens.sonarBranch)"
    }
    It 'must-resolve: a relative path is under the repo' {
        $leaf = Get-Word
        Resolve-ManifestPath -Path $leaf -Tokens $script:tokens | Should -Be (Join-Path $script:tokens.repo $leaf)
    }
    It 'control: a path rooted by a token stays where the token points' {
        $leaf = Get-Word
        Resolve-ManifestPath -Path (Join-Path (Get-Token $script:outputToken) $leaf) -Tokens $script:tokens | Should -Be (Join-Path $script:tokens.output $leaf)
    }
    It 'must-add: a step with narrowed inputs also reads the manifest' {
        $pattern = Get-Word
        Get-ManifestStepInput -Step (Get-RunStep -With @{ Inputs = @($pattern) }) | Should -Be @($pattern, $script:gateManifestFile)
    }
    It 'control: a whole-repo step already reads the manifest' {
        Get-ManifestStepInput -Step (Get-RunStep) | Should -Be @($script:wholeRepoInput)
    }
}

Describe 'Complete-ManifestStep' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        Mock Test-Trx { }
        Mock Test-Sarif { }
        Mock Assert-SonarScanExit { }
        Mock Assert-StepExit { }
    }
    It 'must-check: a TRX check reads the TRX with its floor' {
        $script:expectedFloor, $script:leaf = (Get-GeneratedNumber), (Get-Word)
        $script:checked = Get-RunStep -With @{ Check = @{ Trx = $script:leaf; Floor = $script:expectedFloor } }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        Should -Invoke Test-Trx -Times 1 -Exactly -ParameterFilter {
            $name -eq $script:checked.Name -and $trx -eq (Join-Path $script:tokens.repo $script:leaf) -and $floor -eq $script:expectedFloor
        }
    }
    It 'must-check: a SARIF check reads the report under the step''s own name' {
        $script:leaf = Get-Word
        $script:checked = Get-RunStep -With @{ Check = @{ Sarif = Join-Path (Get-Token $script:outputToken) $script:leaf } }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        Should -Invoke Test-Sarif -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $sarif -eq (Join-Path $script:tokens.output $script:leaf) }
    }
    It 'must-check: a Sonar scan step is judged by the Sonar scan exit check' {
        Complete-ManifestStep -Step (Get-RunStep -With @{ Sonar = $script:sonarScanRole }) -Tokens $script:tokens
        Should -Invoke Assert-SonarScanExit -Times 1 -Exactly -ParameterFilter { $projectKey -eq $script:tokens.sonarProject -and $branch -eq $script:tokens.sonarBranch }
    }
    It 'control: a Sonar begin step is judged by its exit code' {
        $script:checked = Get-RunStep -With @{ Sonar = $script:sonarBeginRole }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        Should -Invoke Assert-SonarScanExit -Times 0 -Exactly
        Should -Invoke Assert-StepExit -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name }
    }
}

Describe 'Invoke-ManifestStepBody' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:state = @{}
        $script:missingTool = $null
        Mock Invoke-ManifestCommand { }
        Mock Complete-ManifestStep { }
        Mock Write-Row { }
        Mock Stop-GateRun { }
        Mock Assert-NoOpenSonarIssue { }
        Mock Get-SonarScannerJavaHome { }
    }
    It 'must-run: a run step runs its command, tokens expanded, in the repo' {
        $script:tool, $script:option = (Get-Word), "--$(Get-Word)="
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Run = @($script:tool, "$($script:option)$(Get-Token $script:outputToken)") }) -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { "$Command" -eq "$($script:tool) $($script:option)$($script:tokens.output)" -and $Folder -eq $script:tokens.repo }
        Should -Invoke Complete-ManifestStep -Times 1 -Exactly
    }
    It 'must-run: a step with a working directory runs there' {
        $script:working = Get-Word
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ WorkingDirectory = $script:working }) -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Folder -eq (Join-Path $script:tokens.repo $script:working) }
    }
    It 'must-run: a step that names environment variables hands them to its command' {
        $script:variable, $script:value = (Get-Name), (Get-Word)
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Environment = @{ $script:variable = $script:value } }) -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment[$script:variable] -eq $script:value }
    }
    It 'control: a step that names no environment variables hands its command none' {
        Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment.Count -eq 0 }
    }
    It 'must-remove: a path the step removes is gone before its command runs' {
        $script:stale = Get-Folder
        Add-FakeFile $script:stale
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Remove = @(Split-Path -Leaf $script:stale) }) -Tokens $script:tokens -State $script:state
        Should -Invoke Remove-GatePath -Times 1 -Exactly -ParameterFilter { $Path -eq $script:stale }
    }
    It 'control: a path the step removes that is not there is left alone' {
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Remove = @(Get-Word) }) -Tokens $script:tokens -State $script:state
        Should -Invoke Remove-GatePath -Times 0
    }
    It 'must-pass: a tool on PATH passes its row and runs nothing' {
        $script:checked = @{ Name = Get-Word; Tool = Get-Word; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $verdict -eq $script:gatePassVerdict -and $detail -eq $script:toolPresentDetail }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-fail: a tool not on PATH stops the step' {
        $script:missingTool = Get-Word
        $script:checked = @{ Name = Get-Word; Tool = $script:missingTool; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $detail -eq $script:toolMissingDetail }
    }
    It 'must-pass: a node install holding its markers and matching the lockfile passes its row' {
        $tool = Get-Word
        $script:tokens.repo = Initialize-NodeRepo -Tool @($tool)
        Mock Get-NodeInstallDrift { }
        $script:checked = @{ Name = Get-Word; NodeInstall = @($tool); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 0 -Exactly
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $verdict -eq $script:gatePassVerdict }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-fail: a node install missing a tool''s marker stops the step, naming it' {
        $script:tool = Get-Word
        $script:tokens.repo = Initialize-NodeRepo -Tool @()
        Mock Get-NodeInstallDrift { }
        $script:checked = @{ Name = Get-Word; NodeInstall = @($script:tool); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $detail -eq ($script:nodeIncomplete -f ($script:nodeBinMarker -f $script:tool)) }
    }
    It 'must-fail: a node install that is not the lockfile''s tree stops the step, naming the difference' {
        $tool = Get-Word
        $script:tokens.repo = Initialize-NodeRepo -Tool @($tool)
        $script:drift = Get-Word
        Mock Get-NodeInstallDrift { $script:drift }
        $script:checked = @{ Name = Get-Word; NodeInstall = @($tool); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $detail -eq ($script:nodeDrift -f 1, $script:drift) }
    }
    It 'must-run: a Playwright install hands its dry run and its install to the browser check, each run in the repo' {
        $script:dryRun, $script:install = @((Get-Word), (Get-Word)), @((Get-Word), (Get-Word))
        Mock Install-PlaywrightBrowser { & $dryRun; & $install }
        $script:checked = @{ Name = Get-Word; PlaywrightInstall = @{ DryRun = $script:dryRun; Install = $script:install }; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        Should -Invoke Install-PlaywrightBrowser -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name }
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { "$Command" -eq "$($script:dryRun)" -and $Folder -eq $script:tokens.repo }
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { "$Command" -eq "$($script:install)" -and $Folder -eq $script:tokens.repo }
        Should -Invoke Complete-ManifestStep -Times 0 -Exactly
    }
    It 'must-run: a publish-command check reads the manifest''s workflow, its app and its messages file, tokens expanded' {
        $script:app, $script:messages, $setting = (Get-Name), (Get-Word), (Get-Word)
        $script:tokens[($script:settingTokenFormat -f $setting)] = $script:messages
        Mock Test-PublishCommandLine { }
        $script:checked = @{ Name = Get-Word; PublishCommand = @{ App = $script:app; Messages = Get-Token ($script:settingTokenFormat -f $setting) }; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        Should -Invoke Test-PublishCommandLine -Times 1 -Exactly -ParameterFilter {
            $name -eq $script:checked.Name -and $workflowPath -eq (Join-Path $script:tokens.repo $script:tokens.workflow) -and $app -eq $script:app -and
            $workingDirectory -eq $script:tokens.repo -and $messagesPath -eq $script:messages
        }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-read: a node install with a working directory reads its markers and its lockfile there' {
        $tool = Get-Word
        $script:packageRoot = Initialize-NodeRepo -Tool @($tool)
        Mock Get-NodeInstallDrift { }
        $checked = @{ Name = Get-Word; NodeInstall = @($tool); WorkingDirectory = (Split-Path -Leaf $script:packageRoot); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 0 -Exactly
        Should -Invoke Get-NodeInstallDrift -Times 1 -Exactly -ParameterFilter { $packageRoot -eq $script:packageRoot }
    }
    It 'must-run: a Playwright install with a working directory runs its commands there' {
        $script:working = Get-Word
        Mock Install-PlaywrightBrowser { & $dryRun; & $install }
        $checked = @{ Name = Get-Word; PlaywrightInstall = @{ DryRun = @(Get-Word); Install = @(Get-Word) }; WorkingDirectory = $script:working; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times $checked.PlaywrightInstall.Count -Exactly -ParameterFilter { $Folder -eq (Join-Path $script:tokens.repo $script:working) }
    }
    It 'must-run: a publish-command check with a working directory reads its messages file from there' {
        $script:working = Get-Word
        Mock Test-PublishCommandLine { }
        $checked = @{ Name = Get-Word; PublishCommand = @{ App = Get-Name; Messages = Get-Word }; WorkingDirectory = $script:working; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state
        Should -Invoke Test-PublishCommandLine -Times 1 -Exactly -ParameterFilter { $workingDirectory -eq (Join-Path $script:tokens.repo $script:working) }
    }
    It 'must-check: a JsonSchema step checks the fingerprinted files its patterns name, under its own name' {
        Mock Test-JsonSchemaStep { }
        $script:gateManifest = [ordered]@{ (Get-Word) = Get-Word; (Get-Word) = Get-Word }
        $script:schemaStep = @{ Name = Get-Word; JsonSchema = @(Get-Word); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:schemaStep -Tokens $script:tokens -State $script:state
        Should -Invoke Test-JsonSchemaStep -Times 1 -Exactly -ParameterFilter {
            $Name -eq $script:schemaStep.Name -and $RepoPath -eq $script:tokens.repo -and "$Patterns" -eq "$($script:schemaStep.JsonSchema)" -and
            "$Files" -eq "$(@($script:gateManifest.Keys))"
        }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-run: a ScriptAnalyzer step runs the library''s analyzer entry over the repo with its root settings file, judged by its exit' {
        Mock Assert-StepExit { }
        Mock Use-GateModule { }
        $script:analyzerStep = @{ Name = Get-Word; ScriptAnalyzer = $true; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:analyzerStep -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            "$Command" -eq "$(Get-ManifestScriptAnalyzerCommand -Tokens $script:tokens)" -and $Folder -eq $script:tokens.repo
        }
        Should -Invoke Assert-StepExit -Times 1 -Exactly -ParameterFilter { $name -eq $script:analyzerStep.Name }
        Should -Invoke Use-GateModule -Times $script:gateManifestAnalyzerToolFiles.Count -Exactly -ParameterFilter { $module -cin $script:gateManifestAnalyzerToolFiles }
    }
    It 'must-publish: a Pester step''s runner lines leave the step body, where the step runner prints them' {
        $script:runnerLine = Get-Word
        Mock Invoke-ManifestCommand { $script:runnerLine }
        $checked = @{ Name = Get-Word; Pester = @{ Paths = @(Get-Word) }; Inputs = @($script:wholeRepoInput) }
        @(Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state) | Should -Contain $script:runnerLine
        Should -Invoke Complete-ManifestStep -Times 0 -Exactly
    }
    It 'control: a run step''s command lines leave the step body the same way' {
        $script:runnerLine = Get-Word
        Mock Invoke-ManifestCommand { $script:runnerLine }
        @(Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state) | Should -Contain $script:runnerLine
    }
    It 'must-record: a Sonar begin records when the analysis started, which the issues check reads' {
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = $script:sonarBeginRole }) -Tokens $script:tokens -State $script:state
        $script:issues = @{ Name = Get-Word; Sonar = $script:sonarIssuesRole; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:issues -Tokens $script:tokens -State $script:state
        Should -Invoke Assert-NoOpenSonarIssue -Times 1 -Exactly -ParameterFilter { $name -eq $script:issues.Name -and $since -eq $script:state.SonarStartedAt -and $null -ne $since }
    }
    Context 'the scanner JRE' {
        BeforeEach {
            $script:javaHome = Get-Folder
            Mock Get-SonarScannerJavaHome { $script:javaHome }
        }
        It 'must-set: a Sonar analysis step runs with the scanner''s bundled JRE as JAVA_HOME' {
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = $script:sonarScanRole }) -Tokens $script:tokens -State $script:state
            Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment[$script:javaHomeVariable] -eq $script:javaHome }
        }
        It 'must-keep: a Sonar step''s own environment variables beside the JRE' {
            $script:variable = Get-Name
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = $script:sonarScanRole; Environment = @{ $script:variable = $script:javaHome } }) -Tokens $script:tokens -State $script:state
            Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment[$script:javaHomeVariable] -eq $script:javaHome -and $Environment[$script:variable] -eq $script:javaHome }
        }
        It 'control: a step that runs no Sonar analysis never looks up the scanner JRE' {
            Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state
            Should -Invoke Get-SonarScannerJavaHome -Times 0 -Exactly
        }
    }
}

Describe 'Get-ManifestProbeTarget' {
    BeforeEach {
        $script:project, $script:class, $script:test, $script:extension = (Get-Name), (Get-Name), (Get-Name), (Get-Word)
        $script:file = "$($script:project)/$($script:class).$($script:extension)"
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = $script:dotnetProbeKind; Projects = @($script:project) } }
        Add-FakeFile (Join-Path $TestDrive $script:file)
    }
    It 'must-name: a test file under a probe project names its project, class and test' {
        $target = Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only $script:file.Replace('/', '\') $script:test)
        ($target.Project, $target.Class, $target.Test) | Should -Be @($script:project, $script:class, $script:test)
    }
    It 'must-block: no test named' {
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only $script:file | Should -BeNullOrEmpty
    }
    It 'must-block: two tests named' {
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only $script:file ($script:test + $script:probeTestJoin + $script:test)) | Should -BeNullOrEmpty
    }
    It 'must-block: a file outside every probe project' {
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$(Get-Name)/$($script:class).$($script:extension)" $script:test) | Should -BeNullOrEmpty
    }
    It 'must-block: a file that does not exist' {
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:project)/$(Get-Name).$($script:extension)" $script:test) | Should -BeNullOrEmpty
    }
}

Describe 'a node probe' {
    BeforeEach {
        $script:root = "$(Get-Word)/"
        $script:file = "$($script:root)$(Get-Word)"
        $script:test = Get-Name
        $script:argument = Get-Word
        $script:report = Get-Folder
        Add-FakeFile (Join-Path $TestDrive $script:file)
        function Get-NodeManifest([string]$Runner) {
            Get-Manifest -With @{ Probe = @{ Kind = $script:nodeProbeKind; Roots = @{ $script:root = $Runner }; PlaywrightArguments = @($script:argument) } }
        }
        function Get-Verdict([string]$Runner, $Report, [int]$ExitCode = 0) {
            Add-FakeFile $script:report (ConvertTo-FixtureJson $Report)
            Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode $ExitCode -Only (Join-Only $script:file $script:test)
        }
    }
    It 'must-name: a test file under a probe root names its runner' {
        $target = Get-ManifestProbeTarget -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $script:test)
        ($target.File, $target.Test, $target.Runner) | Should -Be @($script:file, $script:test, $script:vitestRunner)
    }
    It 'must-name: a test title holding a comma under a probe root names one test of its runner' {
        $titled = $script:test + $script:probeTestJoin + (Get-Word)
        (Get-ManifestProbeTarget -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $titled)).Test | Should -Be $titled
    }
    It 'must-block: a file under no probe root names no target' {
        Get-ManifestProbeTarget -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only "$(Get-Word)/$(Get-Word)" $script:test) | Should -BeNullOrEmpty
    }
    It 'must-run: vitest runs the one file, filtered to the test, writing the report' {
        $target = Get-ManifestProbeTarget -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $script:test)
        Get-NodeProbeCommand -Target $target -Report $script:report |
            Should -Be (@($script:vitestProbeCommand) + @($script:file) + $script:vitestProbeOptions + @(($script:vitestReportOption -f $script:report), $script:vitestTestOption, $script:test))
    }
    It 'must-run: playwright runs with the manifest''s arguments, filtered to the test' {
        $target = Get-ManifestProbeTarget -Manifest (Get-NodeManifest $script:playwrightRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $script:test)
        Get-NodeProbeCommand -Target $target -Report $script:report |
            Should -Be (@($script:playwrightProbeCommand) + @($script:argument) + $script:playwrightProbeOptions + @($script:test))
    }
    It 'must-pass: vitest reporting one passed test, none failed, exit 0' {
        (Get-Verdict $script:vitestRunner @{ numPassedTests = 1; numFailedTests = 0 }).Code | Should -Be 0
    }
    It 'must-block: vitest reporting more than one passed test' {
        (Get-Verdict $script:vitestRunner @{ numPassedTests = Get-GeneratedNumber; numFailedTests = 0 }).Code | Should -Be 1
    }
    It 'must-block: vitest reporting a failed test' {
        (Get-Verdict $script:vitestRunner @{ numPassedTests = 1; numFailedTests = 1 }).Code | Should -Be 1
    }
    It 'must-block: vitest leaving a failing exit code' {
        (Get-Verdict $script:vitestRunner @{ numPassedTests = 1; numFailedTests = 0 } -ExitCode (Get-GeneratedNumber)).Code | Should -Be 1
    }
    It 'must-pass: playwright reporting one passed test, none failed, exit 0' {
        (Get-Verdict $script:playwrightRunner @{ stats = @{ expected = 1; unexpected = 0 } }).Code | Should -Be 0
    }
    It 'must-block: playwright reporting a failed test' {
        (Get-Verdict $script:playwrightRunner @{ stats = @{ expected = 1; unexpected = 1 } }).Code | Should -Be 1
    }
    It 'must-block: no report written' {
        (Get-NodeProbeVerdict -Report $script:report -Runner $script:vitestRunner -ExitCode 0 -Only (Join-Only $script:file $script:test)).Code | Should -Be 1
    }
    It 'must-run: the probe runs the runner''s command in the repo and returns the verdict''s code' {
        $script:code = Get-GeneratedNumber
        Mock Get-GateOutputDirectory { Get-Folder }
        Mock Invoke-ManifestCommand { }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = $script:code; Line = Get-Word } }
        Invoke-ManifestProbe -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $script:test) | Should -Be $script:code
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            (Test-CommandPrefix $Command $script:vitestProbeCommand) -and $Command[$script:vitestProbeCommand.Count] -eq $script:file -and $Folder -eq "$TestDrive"
        }
    }
}

Describe 'a probe of a runner in a subfolder' {
    BeforeEach {
        $script:folder, $sub = (Get-Word), (Get-Word)
        $script:root = "$($script:folder)/$sub/"
        $script:inner = "$sub/$(Get-Word)"
        $script:test = Get-Name
        $script:before, $script:wrapper = (Get-Word), (Get-Word)
        $script:commands = [Collections.Generic.List[object]]::new()
        Add-FakeFile (Join-Path $TestDrive "$($script:folder)/$($script:inner)")
        $script:manifest = Get-Manifest -With @{ Probe = @{
                Kind = $script:nodeProbeKind; Roots = @{ $script:root = $script:playwrightRunner }; Folder = $script:folder
                Before = @{ $script:root = @($script:before) }; Wrap = @{ $script:root = @($script:wrapper) }
            } }
        Mock Get-GateOutputDirectory { Get-Folder }
        Mock Invoke-ManifestCommand { $script:commands.Add([pscustomobject]@{ Folder = $Folder; Command = $Command }); $global:LASTEXITCODE = 0 }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = 0; Line = Get-Word } }
    }
    It 'must-name: the runner sees the file relative to the probe folder' {
        (Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$($script:inner)" $script:test)).RunnerFile | Should -Be $script:inner
    }
    It 'must-run: the root''s command before its probe runs first, then the probe through its root''s wrapper, both in the folder' {
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$($script:inner)" $script:test)
        $folderPath = Join-Path $TestDrive $script:folder
        $script:commands.Folder | Should -Be @($folderPath, $folderPath)
        $script:commands[0].Command | Should -Be @($script:before)
        $script:commands[1].Command[0] | Should -Be $script:wrapper
        Test-CommandPrefix -Command $script:commands[1].Command -Opening $script:playwrightProbeCommand -From 1 | Should -BeTrue
        $script:commands[1].Command[-1] | Should -Be $script:test
    }
    It 'must-block: a command before the probe that fails runs no probe' {
        Mock Invoke-ManifestCommand { $script:commands.Add([pscustomobject]@{ Folder = $Folder; Command = $Command }); $global:LASTEXITCODE = 1 }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$($script:inner)" $script:test) | Should -Be 1
        $script:commands.Count | Should -Be 1
    }
}

Describe 'a node test-runner probe' {
    BeforeEach {
        $script:name = Get-Word
        $script:source, $script:compiled = "$(Get-Word)/", "$(Get-Word)/"
        $script:file = "$($script:source)$($script:name)/$($script:name)$($script:typeScriptSuffix)"
        $script:test = Get-Name
        $script:report = Get-Folder
        Add-FakeFile (Join-Path $TestDrive $script:file)
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = $script:nodeProbeKind; Roots = @{ $script:source = $script:nodeRunner }; Compiled = @{ $script:source = $script:compiled } } }
        function Get-TapVerdict([string]$Tap) {
            Add-FakeFile $script:report $Tap
            Get-NodeProbeVerdict -Report $script:report -Runner $script:nodeRunner -ExitCode 0 -Only (Join-Only $script:file $script:test)
        }
    }
    It 'must-run: node runs the compiled file the source maps to, filtered to the test, writing a TAP report' {
        $target = Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only $script:file $script:test)
        $compiledFile = "$($script:compiled)$($script:name)/$($script:name)$($script:javaScriptSuffix)"
        Get-NodeProbeCommand -Target $target -Report $script:report |
            Should -Be (@($script:nodeProbeCommand) + @(($script:nodeReportOption -f $script:report), ($script:nodeNameOption -f $script:test), $compiledFile))
    }
    It 'must-pass: one test passed, none failed or skipped, exit 0' {
        $tap = @"
# pass 1
# fail 0
# skipped 0
"@
        (Get-TapVerdict $tap).Code | Should -Be 0
    }
    It 'must-block: a TAP report with a failed test' {
        $tap = @"
# pass 1
# fail 1
"@
        (Get-TapVerdict $tap).Code | Should -Be 1
    }
    It 'must-block: a TAP report with a skipped test' {
        $tap = @"
# pass 1
# fail 0
# skipped 1
"@
        (Get-TapVerdict $tap).Code | Should -Be 1
    }
}

Describe 'a pytest probe' {
    BeforeEach {
        $script:report = Get-Folder
        function Get-JunitVerdict([int]$Tests, [int]$Failures, [int]$Errors, [int]$Skipped) {
            Add-FakeFile $script:report @"
<testsuites><testsuite tests="$Tests" failures="$Failures" errors="$Errors" skipped="$Skipped" /></testsuites>
"@
            Get-NodeProbeVerdict -Report $script:report -Runner $script:pytestRunner -ExitCode 0 -Only (Get-Word)
        }
    }
    It 'must-run: pytest runs the one test by its node id, without coverage, writing a JUnit report' {
        $file, $test = (Get-Word), (Get-Word)
        Get-NodeProbeCommand -Target ([pscustomobject]@{ Runner = $script:pytestRunner; RunnerFile = $file; Test = $test }) -Report $script:report |
            Should -Be (@($script:pytestProbeCommand) + @(($script:pytestNodeId -f $file, $test)) + $script:pytestProbeOptions + @(($script:pytestReportOption -f $script:report)))
    }
    It 'must-pass: one test passed, none failed, errored or skipped, exit 0' {
        (Get-JunitVerdict -Tests 1 -Failures 0 -Errors 0 -Skipped 0).Code | Should -Be 0
    }
    It 'must-block: a JUnit report with a skipped test' {
        (Get-JunitVerdict -Tests 1 -Failures 0 -Errors 0 -Skipped 1).Code | Should -Be 1
    }
    It 'must-block: a JUnit report with a failed test' {
        (Get-JunitVerdict -Tests 1 -Failures 1 -Errors 0 -Skipped 0).Code | Should -Be 1
    }
    It 'must-block: a JUnit report with an errored test' {
        (Get-JunitVerdict -Tests 1 -Failures 0 -Errors 1 -Skipped 0).Code | Should -Be 1
    }
}

Describe 'a mutation step' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:config, $script:project, $script:reporter = (Get-Word), (Get-Word), (Get-Word)
        Add-FakeFile (Join-Path $TestDrive $script:config) (ConvertTo-FixtureJson @{
                $script:strykerConfigKey = @{ reporters = @($script:reporter, $script:strykerDashboardReporter); $script:strykerProjectInfoKey = @{ name = $script:project } }
            })
        $script:folder, $script:output = (Get-Word), (Get-Word)
        $script:commands = [Collections.Generic.List[object]]::new()
        function Get-MutationStep([bool]$Dashboard) { @{ Name = Get-Word; Inputs = @($script:wholeRepoInput); Mutation = @{ Folder = $script:folder; Config = $script:config; Output = $script:output; Dashboard = $Dashboard } } }
        Mock Invoke-ManifestCommand { $script:commands.Add([pscustomobject]@{ Folder = $Folder; Command = $Command }); $global:LASTEXITCODE = 0 }
        Mock Assert-StepExit { }
        Mock Stop-GateRun { }
        $script:strykerKey = $null
        Mock Get-GateVariable { $script:strykerKey } -ParameterFilter { $Name -eq $script:strykerKeyVariable }
        $script:gateManifestStrykerUploader = Get-Folder
        $script:configPath, $script:outputPath = (Join-Path $TestDrive $script:config), (Join-Path $TestDrive $script:output)
    }
    AfterEach { $script:gateManifestStrykerUploader = $null }
    It 'must-run: a run with no dashboard runs Stryker on its config and output alone' {
        Get-ManifestMutationCommand -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens |
            Should -Be (@($script:strykerCommand) + @($script:strykerConfigOption, $script:configPath, $script:strykerOutputOption, $script:outputPath))
    }
    It 'must-run: a dashboard run versions the report by the Sonar branch and keeps every reporter but the dashboard' {
        Get-ManifestMutationCommand -Step (Get-MutationStep -Dashboard $true) -Tokens $script:tokens |
            Should -Be (@($script:strykerCommand) + @($script:strykerConfigOption, $script:configPath, $script:strykerOutputOption, $script:outputPath,
                    $script:strykerVersionOption, $script:tokens.sonarBranch, $script:strykerReporterOption, $script:reporter))
    }
    It 'must-fail: a dashboard run with no API key stops the step and runs nothing' {
        $script:checked = Get-MutationStep -Dashboard $true
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State @{}
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $detail -eq ($script:strykerKeyMissing -f $script:strykerKeyVariable) }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-run: a dashboard run runs Stryker in its folder, then uploads the report under the project and the Sonar branch' {
        $script:strykerKey = Get-Word
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $true) -Tokens $script:tokens -State @{}
        $script:commands[0].Folder | Should -Be (Join-Path $TestDrive $script:folder)
        "$($script:commands[0].Command[0..1])" | Should -Be "$($script:strykerCommand)"
        $script:commands[1].Folder | Should -Be $script:tokens.repo
        $script:commands[1].Command | Should -Be @($script:nodeCommand, $script:gateManifestStrykerUploader, (Join-Path $script:outputPath $script:strykerReport), $script:project, $script:tokens.sonarBranch)
        Should -Invoke Assert-StepExit -Times 1 -Exactly
    }
    It 'must-fail: a dashboard run with no uploader named by the entry point stops the step and runs nothing' {
        $script:strykerKey = Get-Word
        $script:gateManifestStrykerUploader = $null
        $script:checked = Get-MutationStep -Dashboard $true
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State @{}
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $detail -eq $script:strykerNoUploader }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-free: Stryker runs with the gate slot given back, so a peer''s gate runs beside the mutation run' {
        $script:freed = Get-Word
        Mock Invoke-SlotFreeStep { $script:commands.Add($script:freed); & $Step }
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens -State @{}
        $script:commands[0] | Should -Be $script:freed
        $script:commands[1].Folder | Should -Be (Join-Path $TestDrive $script:folder)
    }
    It 'control: a run with no dashboard uploads nothing' {
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens -State @{}
        $script:commands.Count | Should -Be 1
        Should -Invoke Stop-GateRun -Times 0 -Exactly
    }
}

Describe 'Get-DotnetProbeVerdict' {
    BeforeEach {
        $script:trx = Get-Folder
        function Get-TrxVerdict([int]$Executed, [int]$Failed, [int]$ExitCode = 0) {
            Add-FakeFile $script:trx @"
<TestRun><ResultSummary><Counters executed="$Executed" failed="$Failed" /></ResultSummary></TestRun>
"@
            Get-DotnetProbeVerdict -Trx $script:trx -ExitCode $ExitCode -Only (Get-Word)
        }
    }
    It 'must-pass: one executed test, none failed, exit 0' {
        (Get-TrxVerdict -Executed 1 -Failed 0).Code | Should -Be 0
    }
    It 'must-block: more than one executed test' {
        (Get-TrxVerdict -Executed (Get-GeneratedNumber) -Failed 0).Code | Should -Be 1
    }
    It 'must-block: a failed test' {
        (Get-TrxVerdict -Executed 1 -Failed 1).Code | Should -Be 1
    }
    It 'must-block: a failing exit code' {
        (Get-TrxVerdict -Executed 1 -Failed 0 -ExitCode (Get-GeneratedNumber)).Code | Should -Be 1
    }
    It 'must-block: no TRX written' {
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode 0 -Only (Get-Word)).Code | Should -Be 1
    }
}

Describe 'Invoke-ManifestCommand' {
    It 'must-run: the command''s first word runs with the rest as its arguments in the folder named, its output passed on' {
        $script:folder, $script:tool, $script:argument, $line = (Get-Folder), (Get-Word), (Get-Word), (Get-Word)
        Mock Invoke-GateStreamedCommand { $line }
        Invoke-ManifestCommand -Command @($script:tool, $script:argument) -Folder $script:folder | Should -Be $line
        Should -Invoke Invoke-GateStreamedCommand -Times 1 -Exactly -ParameterFilter { $Command -eq $script:tool -and "$Arguments" -eq $script:argument -and $WorkingDirectory -eq $script:folder }
    }
    It 'must-set: the command is handed the environment named, never the process''s' {
        $script:values = @{ (Get-Name) = Get-Word }
        Mock Invoke-GateStreamedCommand { }
        Invoke-ManifestCommand -Command @(Get-Word) -Folder (Get-Folder) -Environment $script:values
        Should -Invoke Invoke-GateStreamedCommand -Times 1 -Exactly -ParameterFilter { [object]::ReferenceEquals($Environment, $script:values) }
    }
}

Describe 'Get-ManifestTokenTable' {
    BeforeEach {
        $script:output, $script:cache, $script:branch = (Get-Folder), (Get-Folder), (Get-Word)
        Mock Get-GateOutputDirectory { $script:output }
        Mock New-InspectCodeCache { $script:cache }
        Mock Get-SonarBranchName { $script:branch }
    }
    It 'must-name: the repo, the output folder, the inspection cache, and the Sonar branch and project' {
        $key = Get-Word
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Sonar = @{ ProjectKey = $key } }) -RepoPath $TestDrive
        ($tokens.repo, $tokens.output, $tokens.inspectCache, $tokens.sonarBranch, $tokens.sonarProject) |
            Should -Be @("$TestDrive", $script:output, $script:cache, $script:branch, $key)
    }
    It 'must-name: the Sonar branch the manifest names, over the machine''s own branch' {
        $named = Get-Word
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Sonar = @{ ProjectKey = (Get-Word); Branch = $named } }) -RepoPath $TestDrive
        $tokens.sonarBranch | Should -BeExactly $named
    }
    It 'control: a blank Sonar branch is the machine''s own branch' {
        $blank = Get-BlankLine
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Sonar = @{ ProjectKey = (Get-Word); Branch = $blank } }) -RepoPath $TestDrive
        $tokens.sonarBranch | Should -BeExactly $script:branch
    }
    It 'must-name: the workflow, and each top-level property of the settings file as a setting token' {
        $workflow, $leaf, $property, $value = (Get-Word), (Get-Word), (Get-Word), (Get-Word)
        Add-FakeFile (Join-Path $TestDrive $leaf) (ConvertTo-FixtureJson @{ $property = $value })
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Workflow = $workflow; Settings = $leaf }) -RepoPath $TestDrive
        ($tokens.workflow, $tokens[($script:settingTokenFormat -f $property)]) | Should -Be @($workflow, $value)
    }
    It 'control: a manifest naming no settings file has only the repo, output, cache, Sonar and workflow tokens, so it reaches no other checkout' {
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest) -RepoPath $TestDrive
        @($tokens.Keys | Sort-Object) | Should -Be @(@($script:repoToken, $script:outputToken, $script:inspectCacheToken, $script:sonarBranchToken, $script:sonarProjectToken, $script:workflowToken) | Sort-Object)
    }
}

Describe 'Register-ManifestStep' {
    BeforeEach {
        Mock Register-GateStep { }
        Mock Register-StepInput { }
        Mock Register-VolatileStep { }
    }
    It 'must-register: every step that is no delivery, with its inputs' {
        $script:registered = Get-RunStep
        Register-ManifestStep -Manifest (Get-Manifest -Steps @($script:registered, @{ Name = Get-Word; Delivery = $true }))
        Should -Invoke Register-GateStep -Times 1 -Exactly -ParameterFilter { "$Name" -eq $script:registered.Name }
        Should -Invoke Register-StepInput -Times 1 -Exactly -ParameterFilter { $Step -eq $script:registered.Name -and "$Pattern" -eq $script:wholeRepoInput }
        Should -Invoke Register-VolatileStep -Times 0 -Exactly
    }
    It 'must-register: a volatile step as volatile' {
        $script:registered = Get-RunStep -With @{ Volatile = $true }
        Register-ManifestStep -Manifest (Get-Manifest -Steps @($script:registered))
        Should -Invoke Register-VolatileStep -Times 1 -Exactly -ParameterFilter { "$Name" -eq $script:registered.Name }
    }
}

Describe 'Invoke-ManifestGate' {
    BeforeEach {
        $script:exit = Get-GeneratedNumber
        $script:ran = [Collections.Generic.List[string]]::new()
        $script:always = [Collections.Generic.List[string]]::new()
        $script:carried = @()
        Mock Invoke-Gate { & $Body; $script:exit }
        Mock Invoke-GateStep { $script:ran.Add($Name); if ($Always) { $script:always.Add($Name) }; & $Body }
        Mock Invoke-ManifestStepBody { }
        Mock Test-StepCarried { $name -in $script:carried }
        Mock Get-ManifestTokenTable { @{} }
        Mock Write-Row { }
        Mock Complete-Gate { }
        Mock Initialize-GateState { }
        $script:build = Get-RunStep -With @{ Sonar = $script:sonarBuildRole }
        $script:test = Get-RunStep -With @{ Needs = @($script:build.Name) }
        $script:issues = @{ Name = Get-Word; Sonar = $script:sonarIssuesRole; Inputs = @($script:wholeRepoInput) }
        $script:delivery = @{ Name = Get-Word; Delivery = $true }
        $script:manifest = Get-SonarManifest -Steps @($script:build, $script:test, $script:issues, $script:delivery)
    }
    It 'must-run: every step that is no delivery, in order, and returns the gate''s exit code' {
        Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive | Should -Be $script:exit
        $script:ran | Should -Be @($script:build.Name, $script:test.Name, $script:issues.Name)
        Should -Invoke Invoke-ManifestStepBody -Times $script:ran.Count -Exactly
        Should -Invoke Initialize-GateState -Times 1 -Exactly -ParameterFilter { $repo -eq $script:manifest.Repo -and $repoPath -eq "$TestDrive" }
        Should -Invoke Complete-Gate -Times 1 -Exactly
    }
    It 'must-run: a Sonar step every time, and any other full-tier step only when owed' {
        $null = Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive
        $script:always | Should -Be @($script:build.Name, $script:issues.Name)
    }
    It 'must-run: every Sonar step even when the open-issue check carried' {
        $script:carried = @($script:issues.Name)
        $null = Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive
        $script:ran | Should -Be @($script:build.Name, $script:test.Name, $script:issues.Name)
        Should -Invoke Test-StepCarried -Times 0 -Exactly
    }
    It 'must-run: the fast tier first, every fast step every time and the catalogs last within it, then the tier boundary and the full tier' {
        $fast, $tool = (Get-RunStep -With @{ Tier = $script:fastTier }), @{ Name = Get-Word; Tool = Get-Word; Inputs = @($script:wholeRepoInput) }
        $script:origin, $script:boundary, $script:catalogs = (Get-Word), (Get-Word), (Get-Word)
        Mock Invoke-GateLibraryStep { $script:ran.Add($script:origin) }
        Mock Complete-FastTier { $script:ran.Add($script:boundary) }
        Mock Invoke-GateCatalogStep { $script:ran.Add($script:catalogs) }
        $null = Invoke-ManifestGate -Manifest (Get-SonarManifest -Steps @($script:build, $fast, $script:test, $tool, $script:issues)) -RepoPath $TestDrive
        $script:ran | Should -Be @($script:origin, $fast.Name, $tool.Name, $script:catalogs, $script:boundary, $script:build.Name, $script:test.Name, $script:issues.Name)
        $script:always | Should -Be @($fast.Name, $tool.Name, $script:build.Name, $script:issues.Name)
    }
    It 'must-stop: a fast tier that ends the gate, catalogs included, runs no full-tier step' {
        $fast = Get-RunStep -With @{ Tier = $script:fastTier }
        $script:catalogs = Get-Word
        Mock Complete-FastTier { throw [OperationCanceledException]::new() }
        Mock Invoke-Gate { Invoke-StoppedGateBody -Body $Body }
        Mock Invoke-GateCatalogStep { $script:ran.Add($script:catalogs) }
        $null = Invoke-ManifestGate -Manifest (Get-SonarManifest -Steps @($fast, $script:build, $script:test, $script:issues, $script:delivery)) -RepoPath $TestDrive
        $script:ran | Should -Be @($fast.Name, $script:catalogs)
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:delivery.Name -and $verdict -eq $script:gateNotRunVerdict }
    }
    It 'must-report: a delivery step is a row that did not run' {
        $null = Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:delivery.Name -and $verdict -eq $script:gateNotRunVerdict -and $detail -eq $script:deliveryDetail }
    }
}

Describe 'Invoke-ManifestProbe' {
    BeforeEach {
        $script:project, $script:class, $script:test, $script:extension = (Get-Name), (Get-Name), (Get-Name), (Get-Word)
        $script:file = "$($script:project)/$($script:class).$($script:extension)"
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = $script:dotnetProbeKind; Projects = @($script:project) } }
        $script:lines = [Collections.Generic.List[string]]::new()
        Add-FakeFile (Join-Path $TestDrive $script:file)
        Mock Get-GateOutputDirectory { Get-Folder }
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Invoke-ManifestCommand { }
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = 0; Line = Get-Word } }
        $script:only = Join-Only $script:file $script:test
    }
    It 'must-run: the one test named, by its class, in its project, and returns the verdict''s code' {
        $script:code = Get-GeneratedNumber
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = $script:code; Line = Get-Word } }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:code
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            (Test-CommandPrefix $Command $script:dotnetProbeCommand) -and $Command[$script:dotnetProbeCommand.Count] -eq $script:project -and
            $Command[[array]::IndexOf($Command, $script:dotnetFilterOption) + 1] -eq ($script:dotnetProbeFilter -f $script:class, $script:test)
        }
    }
    It 'must-run: a project''s own variables and the command its test runs through reach the probe' {
        $script:variable, $script:value, $script:wrapper = (Get-Name), (Get-Word), (Get-Word)
        $script:manifest.Probe.Environment = @{ $script:project = @{ $script:variable = $script:value } }
        $script:manifest.Probe.Wrap = @{ $script:project = @($script:wrapper) }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            $Command[0] -eq $script:wrapper -and (Test-CommandPrefix -Command $Command -Opening $script:dotnetProbeCommand -From 1) -and $Environment[$script:variable] -eq $script:value
        }
    }
    It 'control: variables and a wrapper named for another project reach no probe of this one' {
        $other = Get-Name
        $script:manifest.Probe.Environment = @{ $other = @{ (Get-Name) = Get-Word } }
        $script:manifest.Probe.Wrap = @{ $other = @(Get-Word) }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { (Test-CommandPrefix $Command $script:dotnetProbeCommand) -and $null -eq $Environment }
    }
    It 'must-block: a name that is no test of a probe project runs nothing, naming the projects' {
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$(Get-Name)/$($script:class).$($script:extension)" $script:test) | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
        $script:lines[-1] | Should -Be ($script:probeNoTargetLine -f $script:project)
    }
    It 'must-run: a catalog named by its path in the library runs that one rule over the probed repo, which is no library folder' {
        $script:folder = Get-Name
        $script:catalog = Join-Path (Join-Path $script:library $script:folder) (Get-Name)
        $script:rule = "$(Get-GeneratedNumber)"
        Mock Get-GateCatalogScriptMap { [ordered]@{ (Get-Word) = $script:catalog } }
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = 1 }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$([IO.Path]::GetFileName($script:catalog))" $script:rule) | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            $Command[$script:childPowerShellFileArguments.Count + 1] -eq $script:catalog -and $Command[[array]::IndexOf($Command, $script:repoPathOption) + 1] -eq "$TestDrive" -and $Command[-1] -eq $script:rule
        }
    }
    It 'control: a catalog''s file name without its library folder is no catalog probe' {
        $script:catalog = Join-Path (Join-Path $script:library (Get-Name)) (Get-Name)
        Mock Get-GateCatalogScriptMap { [ordered]@{ (Get-Word) = $script:catalog } }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only ([IO.Path]::GetFileName($script:catalog)) "$(Get-GeneratedNumber)") | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'control: a test file that is no catalog script takes the probe kind of the manifest' {
        Mock Get-GateCatalogScriptMap { [ordered]@{ (Get-Word) = Get-Folder } }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { Test-CommandPrefix $Command $script:dotnetProbeCommand }
    }
    It 'must-block: a manifest with no probe runs nothing' {
        Invoke-ManifestProbe -Manifest (Get-Manifest) -RepoPath $TestDrive -Only $script:only | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-block: a checkout behind origin fails the probe with the catch-up''s remedy before its test runs' {
        $script:remedy = Get-Word
        Mock Assert-OriginCatchUp { $script:remedy } -ParameterFilter { $repoPath -eq "$TestDrive" }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be 1
        $script:lines[-1] | Should -Be ($script:probeBehindLine -f $script:remedy)
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-block: a lint finding in a probed test file of any runner fails the probe before its test runs' {
        $script:finding = Get-Word
        Mock Get-ProbeLintFailure { $script:finding } -ParameterFilter { $file -eq (Join-Path $TestDrive $script:file) }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be 1
        $script:lines | Should -Contain $script:finding
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-publish: the runner''s own lines reach the console and only the verdict''s code is returned' {
        $script:runnerLine = Get-Word
        Mock Invoke-ManifestCommand { $script:runnerLine }
        @(Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only) | Should -Be @(0)
        $script:lines | Should -Contain $script:runnerLine
    }
}

Describe 'Get-ManifestScriptAnalyzerCommand' {
    It 'must-name: the analyzer entry in the library folder, the repo, and the settings file at the repo root' {
        $library, $repo = (Get-Folder), (Get-Folder)
        $command = Get-ManifestScriptAnalyzerCommand -Tokens @{ $script:repoToken = $repo } -LibraryRoot $library
        $command | Should -Be (@($script:childPowerShell) + $script:childPowerShellFileArguments + @(
                (Join-Path $library $script:gateManifestAnalyzerEntry), $script:gateManifestAnalyzerPathOption, $repo,
                $script:gateManifestAnalyzerSettingsOption, (Join-Path $repo $script:gateManifestAnalyzerSettings)))
    }
    It 'control: the default library folder is the one holding the gate library' {
        $repo = Get-Folder
        (Get-ManifestScriptAnalyzerCommand -Tokens @{ $script:repoToken = $repo })[$script:childPowerShellFileArguments.Count + 1] |
            Should -BeExactly (Join-Path (Split-Path -Parent (Get-Command Get-ManifestScriptAnalyzerCommand).ScriptBlock.File) $script:gateManifestAnalyzerEntry)
    }
}

Describe 'Get-ManifestPesterCommand' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:paths = @((Get-Word), (Get-Word))
        $script:throttle = Get-GeneratedNumber
    }
    It 'must-run: a full run hands the step runner its repo, paths and throttle' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths } -Tokens $script:tokens -Throttle $script:throttle |
            Should -Be (@($script:childPowerShell) + $script:childPowerShellFileArguments + @((Join-Path $script:library $script:pesterStepRunner), $script:repoPathOption, $script:tokens.repo,
                    $script:pathsOption, ($script:paths -join $script:optionValueJoin), $script:throttleOption, "$($script:throttle)"))
    }
    It 'must-hold: a step whose Parallel is false tells the step runner to run its files one at a time' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Parallel = $false } -Tokens $script:tokens -Throttle $script:throttle | Should -Contain $script:sequentialOption
    }
    It 'control: a step whose Parallel is true runs its files in parallel' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Parallel = $true } -Tokens $script:tokens -Throttle $script:throttle | Should -Not -Contain $script:sequentialOption
    }
    It 'must-name: a step with coverage hands the step runner its sources and its own report, under the repo' {
        $coverage, $report = (Get-Word), (Get-Word)
        $command = @(Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Coverage = @($coverage); Report = $report } -Tokens $script:tokens -Throttle $script:throttle)
        @($command[[array]::IndexOf($command, $script:coverageOption) + 1], $command[[array]::IndexOf($command, $script:reportOption) + 1]) | Should -Be @($coverage, (Join-Path $script:tokens.repo $report))
    }
}

Describe 'a Pester probe' {
    BeforeEach {
        $script:root = "$(Get-Word)/"
        $script:file = "$($script:root)$(Get-Name)"
        $script:test = Get-Name
        Add-FakeFile (Join-Path $TestDrive $script:file)
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = $script:pesterProbeKind; Roots = @{ $script:root = $script:pesterRunner } } }
        $script:lines = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Get-GateDependency { [pscustomobject]@{ name = $script:analyzerModule; version = Get-Word } }
        $script:only = Join-Only $script:file $script:test
    }
    It 'must-run: the Pester step runner on the one file and test, publishing its lines and returning 0 when it passes' {
        $script:runnerLine = Get-Word
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = 0; $script:runnerLine }
        @(Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only) | Should -Be @(0)
        $script:lines | Should -Contain $script:runnerLine
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            $Command[$script:childPowerShellFileArguments.Count + 1] -eq (Join-Path $script:library $script:pesterStepRunner) -and
            $Command[[array]::IndexOf($Command, $script:onlyOption) + 1] -eq $script:test -and $Command[-1] -eq $script:file
        }
    }
    It 'must-fail: a runner that exits non-zero fails the probe' {
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = 1 }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be 1
        $script:lines[-1] | Should -Be ($script:probePesterFailedLine -f $script:test, 1)
    }
    It 'must-block: a lint finding in the probed file fails the probe before its test runs' {
        $script:finding = Get-Word
        Mock Get-ProbeLintFailure { $script:finding }
        Mock Invoke-ManifestCommand { }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be 1
        $script:lines | Should -Contain $script:finding
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
}
