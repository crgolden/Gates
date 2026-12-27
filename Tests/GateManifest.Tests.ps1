#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifest.ps1')
}

BeforeAll {
    $script:library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $script:library 'GateOutput.ps1')
    . (Join-Path $script:library 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path $script:library 'GateFileIO.ps1')
    . (Join-Path $script:library 'GateFileWriteIO.ps1')
    . (Join-Path $script:library 'GateProcessIO.ps1')
    . (Join-Path $script:library 'GateVariableIO.ps1')
    . (Join-Path $script:library 'GateFolderIO.ps1')
    . (Join-Path $script:library 'GateRunspaceIO.ps1')
    . (Join-Path $script:library 'GateCommand.ps1')
    . (Join-Path $script:library 'GateSteps.ps1')
    . (Join-Path $script:library 'GateDependencies.ps1')
    . (Join-Path $script:library 'GateSettings.ps1')
    . (Join-Path $script:library 'GateSlot.ps1')
    . (Join-Path $script:library 'GateManifest.ps1')
    . (Join-Path $script:library 'Testing\Generated.ps1')
    $script:files = @{}
    $script:data = @{}
    $script:schema, $null = $script:gateManifestSchemas
    function Add-FakeFile([string]$Path, [string]$Text = (Get-LowercaseToken)) { $script:files[$Path.Replace('/', '\')] = $Text }
    Mock Test-GateFile { $script:files.ContainsKey($Path.Replace('/', '\')) }
    Mock Test-GatePath {
        $key = $Path.Replace('/', '\')
        $script:files.ContainsKey($key) -or @($script:files.Keys | Where-Object { $_.StartsWith("$key\", [StringComparison]::OrdinalIgnoreCase) }).Count
    }
    Mock Read-GateFileText { $script:files[$Path.Replace('/', '\')] }
    Mock Read-GateDataFile { $script:data[$Path.Replace('/', '\')] }
    Mock Remove-GatePath { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Remove-GateFile { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Find-GateCommandPath { throw [InvalidOperationException]::new() }
    Mock Invoke-GateStreamedCommand { throw [InvalidOperationException]::new() }
    Mock Get-GateChildDirectory { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Start-GateScriptJob { [pscustomobject]@{ Command = $Command } }
    Mock Receive-GateJob { }
    Mock Install-GateModule { throw [InvalidOperationException]::new() }
    Mock Get-GateChildName { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    Mock Write-GateFileInPlace { throw [InvalidOperationException]::new() }
    Mock Open-GateLockFile { throw [InvalidOperationException]::new() }
    Mock Lock-GateFile { throw [InvalidOperationException]::new() }
    Mock Wait-GateFileLock { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Get-GateProcess { throw [InvalidOperationException]::new() }
    Mock Get-GateAccountName { throw [InvalidOperationException]::new() }
    Mock Expand-GateVariableText { $Text }
    Mock Publish-GateLine { }
    function Get-GateOutputDirectory([string]$repo) { }
    function Get-GateCheckoutKey([string]$Checkout) { }
    function Get-GateDependency([string]$Path) { }
    function Enter-SessionProbeLock([string]$SessionId) { }
    function Exit-GateSlot($Slot) { }
    function Assert-OriginCatchUp([string]$repoPath) { }
    function Get-GateCatalogScriptMap { [ordered]@{} }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Join-Only([string]$File, [string]$Test) { $File + $script:probeTestSeparator + $Test }
    function Test-CommandPrefix([object[]]$Command, [object[]]$Opening, [object[]]$Before = @()) { "$($Command | Select-Object -Skip $Before.Count -First $Opening.Count)" -eq "$Opening" }
    function Get-OptionValue([object[]]$Command, [string]$Option) {
        $named = $false
        foreach ($word in $Command) {
            if ($named) { return $word }
            $named = $word -eq $Option
        }
    }
    function Get-LastWord([object[]]$Words) {
        $last = $null
        foreach ($word in $Words) { $last = $word }
        $last
    }
    function Get-ScriptOpening { @($script:childPowerShell) + $script:childPowerShellFileArguments }
    function Get-RunStep([string]$Name = (Get-Word), [hashtable]$With = @{}) {
        $step = @{ Name = $Name; Run = @((Get-Word), (Get-Word)); Inputs = @($script:wholeRepoInput) }
        foreach ($key in $With.Keys) { $step[$key] = $With[$key] }
        return $step
    }
    function Get-Manifest([object[]]$Steps = @(Get-RunStep), [hashtable]$With = @{}) {
        $manifest = @{ Schema = $script:schema; Repo = Get-Name; Steps = $Steps }
        foreach ($key in $With.Keys) { $manifest[$key] = $With[$key] }
        return $manifest
    }
    function Get-SonarManifest([object[]]$Steps) { Get-Manifest -Steps $Steps -With @{ Sonar = @{ ProjectKey = Get-Word } } }
    function Get-BareKindStep([string]$Kind) {
        $values = @{
            Run = @(Get-Word); Tool = Get-Word; Delivery = $true; NodeInstall = @(); PlaywrightInstall = @{ DryRun = @(Get-Word); Install = @(Get-Word) }
            PublishCommand = @{ App = Get-Word; Messages = Get-Word }; Mutation = @{ Folder = Get-Word; Config = Get-Word; Output = Get-Word }
            Pester = @{ Paths = @(Get-Word) }; JsonSchema = @(Get-Word); ScriptAnalyzer = $true
        }
        @{ Name = Get-Name; Inputs = @($script:wholeRepoInput); $Kind = $values[$Kind] }
    }
}

Describe 'Read-GateManifest' {
    It 'must-read: the repo''s gate.steps.psd1 is read as data' {
        $path = Join-Path (Get-Folder) $script:gateManifestFile
        $name = Get-Name
        Add-FakeFile $path
        $script:data[$path] = @{ Schema = $script:schema; Repo = $name }
        $script:read = [Collections.Generic.List[string]]::new()
        Mock Read-GateDataFile { $script:read.Add($Path); $script:data[$Path.Replace('/', '\')] }
        (Read-GateManifest -RepoPath (Split-Path -Parent $path)).Repo | Should -Be $name
        $script:read | Should -Be $path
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
    It 'control: a manifest with no probe table uses none' {
        Test-ManifestUsesPowerShellModule -Manifest @{ Steps = @($script:step) } | Should -BeFalse
    }
}

Describe 'Get-GateManifestProblem' {
    BeforeEach { $script:step = Get-Word }
    It 'control: a manifest of one run step with inputs has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest) | Should -BeNullOrEmpty
    }
    It 'control: a <_> step naming none of its optional keys has no problem' -ForEach $script:gateManifestStepKinds {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-BareKindStep -Kind $_)) | Should -BeNullOrEmpty
    }
    It 'control: a <_> step naming none of its optional keys is tiered' -ForEach $script:gateManifestStepKinds {
        $step = Get-BareKindStep -Kind $_
        { Get-ManifestStepTier -Step $step } | Should -Not -Throw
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
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ $key = Get-Word }) | Should -Contain ($script:manifestUnreadKey -f $key)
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
    It 'must-pass: an Isolated Pester step whose files run one at a time has no problem' {
        $pester = @{ Name = $script:step; Pester = @{ Paths = @(Get-Word); Parallel = $false; Isolated = $true }; Inputs = @($script:wholeRepoInput) }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($pester)) | Should -BeNullOrEmpty
    }
    It 'must-fail: a Pester step whose Isolated is no boolean' {
        $pester = @{ Name = $script:step; Pester = @{ Paths = @(Get-Word); Parallel = $false; Isolated = Get-Word }; Inputs = @($script:wholeRepoInput) }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($pester)) | Should -Contain ($script:manifestPesterIsolated -f $script:step)
    }
    It 'must-fail: an Isolated Pester step that does not run its files one at a time' {
        $pester = @{ Name = $script:step; Pester = @{ Paths = @(Get-Word); Isolated = $true }; Inputs = @($script:wholeRepoInput) }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($pester)) | Should -Contain ($script:manifestPesterIsolatedParallel -f $script:step)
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
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ $key = Get-Word })) | Should -Contain ($script:manifestUnreadStepKey -f $script:step, $key)
    }
    It 'must-fail: a step that is both a run and a tool check' {
        $kinds = $script:gateManifestStepKinds -join $script:manifestListJoin
        $run, $tool, $null = $script:gateManifestStepKinds
        $both = @($run, $tool) -join $script:manifestKindJoin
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
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Check = @{ $check = Get-Word } })) | Should -Contain ($script:manifestUnreadCheck -f $script:step, $check)
    }
    It 'must-fail: a mutation step missing the key <Missing>' -ForEach @($script:gateManifestMutationRequired | ForEach-Object { @{ Missing = $_ } }) {
        $missing = $Missing
        $mutation = @{}
        @($script:gateManifestMutationRequired | Where-Object { $_ -ne $missing }) | ForEach-Object { $mutation[$_] = Get-Word }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = $script:step; Inputs = @($script:wholeRepoInput); Mutation = $mutation })) |
            Should -Contain ($script:manifestMutationMissing -f $script:step, $missing)
    }
    It 'must-fail: a mutation step that holds a key the library does not read' {
        $key = Get-Name
        $mutation = @{ Folder = Get-Word; Config = Get-Word; Output = Get-Word; $key = Get-Word }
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
    It 'must-fail: a run step whose Environment is no table' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -Name $script:step -With @{ Environment = Get-Word })) | Should -Contain ($script:manifestStepEnvironmentNoTable -f $script:step)
    }
    It 'must-fail: a manifest whose Environment is no table' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Environment = Get-Word }) | Should -Contain $script:manifestEnvironmentNoTable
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

Describe 'Initialize-ManifestRun' {
    BeforeAll {
        Mock Set-GateVariable { $script:set[$Name] = $Value }
        Mock Get-GateVariable { $script:set[$Name] }
        Mock Get-GateScopedVariable { $script:userSet[$Name] } -ParameterFilter { $Scope -eq [EnvironmentVariableTarget]::User }
        Mock Get-GateFolder { $script:folder }
        Mock Set-GateFolder { $script:folder = $Path }
        Mock Get-ManifestEntryProblem { }
        Mock Get-ManifestDependencyFailure { }
        Mock Get-GateStateRoot { }
    }
    BeforeEach {
        $script:set = @{}
        $script:userSet = @{}
        $script:caller = Get-Folder
        $script:folder = $script:caller
        $script:repo = Get-Folder
        $script:variable, $script:value = (Get-Name), (Get-Word)
        $script:manifest = Get-Manifest -With @{ Environment = @{ $script:variable = $script:value } }
    }
    It 'must-fail: a manifest problem stops the run, naming it, before the pins or the repo are touched' {
        $script:problem = Get-Word
        Mock Get-ManifestEntryProblem { $script:problem }
        (Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo).Failure | Should -Be ($script:manifestProblemFormat -f $script:problem)
        Should -Not -Invoke Get-ManifestDependencyFailure
        Should -Not -Invoke Set-GateFolder
    }
    It 'must-fail: an unmet pin stops the run, naming it, before the repo is entered' {
        $script:unmet = Get-Word
        Mock Get-ManifestDependencyFailure { $script:unmet }
        (Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo).Failure | Should -Be $script:unmet
        Should -Not -Invoke Set-GateFolder
    }
    It 'must-fail: a run with nowhere to keep its state stops, naming why' {
        $script:unnamed = Get-Word
        Mock Get-GateStateRoot { throw $script:unnamed }
        (Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo).Failure | Should -Be ($script:manifestNoStateRootFormat -f $script:unnamed)
    }
    It 'must-expand: a variable named inside a path variable''s value, before the path is made full' {
        $written, $script:expanded = (Get-Word), (Get-Word)
        $script:set[$script:gateStateVariable] = $written
        Mock Expand-GateVariableText { $script:expanded } -ParameterFilter { $Text -ceq $written }
        $null = Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo
        $script:set[$script:gateStateVariable] | Should -Be (Join-Path $script:caller $script:expanded)
    }
    It 'must-set: a run pins the time zone, fills each unset manifest variable and enters the repo' {
        (Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo).Failure | Should -BeNullOrEmpty
        @($script:set[$script:gateTimeZoneVariable], $script:set[$script:variable], $script:folder) | Should -Be @($script:gateTimeZone, $script:value, $script:repo)
    }
    It 'control: a manifest variable the process already sets keeps its value' {
        $existing = Get-Word
        $script:set[$script:variable] = $existing
        $null = Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo
        $script:set[$script:variable] | Should -Be $existing
    }
    It 'must-resolve: the state root, the environment folder and the fleet manifest named by relative paths are made full against the caller''s folder, before the repo is entered' {
        $state, $environment, $fleet = (Get-Word), (Get-Word), (Get-Word)
        $script:set = @{ $script:gateStateVariable = $state; $script:gateEnvironmentVariable = $environment; $script:fleetManifestVariable = $fleet }
        $null = Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo
        @($script:set[$script:gateStateVariable], $script:set[$script:gateEnvironmentVariable], $script:set[$script:fleetManifestVariable]) |
            Should -Be @((Join-Path $script:caller $state), (Join-Path $script:caller $environment), (Join-Path $script:caller $fleet))
    }
    It 'must-resolve: a probe''s run makes a relative path full against the caller''s folder too' {
        $fleet = Get-Word
        $script:set[$script:fleetManifestVariable] = $fleet
        $null = Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo -Probe
        $script:set[$script:fleetManifestVariable] | Should -Be (Join-Path $script:caller $fleet)
    }
    It 'must-resolve: a relative path only the User scope names reaches the process in full' {
        $environment = Get-Word
        $script:userSet[$script:gateEnvironmentVariable] = $environment
        $null = Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo
        $script:set[$script:gateEnvironmentVariable] | Should -Be (Join-Path $script:caller $environment)
    }
    It 'control: a full path keeps its value' {
        $fleet = Get-Folder
        $script:set[$script:fleetManifestVariable] = $fleet
        $null = Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo
        $script:set[$script:fleetManifestVariable] | Should -Be $fleet
    }
    It 'control: a path variable nothing sets stays unset' {
        $null = Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo
        $script:set.ContainsKey($script:gateStateVariable) | Should -BeFalse
    }
    It 'must-skip: a probe''s run makes no entry check, since it decides nothing about the manifest' {
        Mock Get-ManifestEntryProblem { Get-Word }
        (Initialize-ManifestRun -Manifest $script:manifest -RepoPath $script:repo -Probe).Failure | Should -BeNullOrEmpty
        Should -Not -Invoke Get-ManifestEntryProblem
    }
}

Describe 'Invoke-ManifestProbeEntry' {
    BeforeAll {
        Mock Publish-GateLine { $script:published.Add($Text) }
        Mock Read-GateManifest { Get-Manifest }
        Mock Initialize-ManifestRun { [pscustomobject]@{ Failure = $null; Pins = [TimeSpan]::Zero; Environment = [TimeSpan]::Zero } }
        Mock Invoke-ManifestProbe { $script:commandSucceeded }
    }
    BeforeEach {
        $script:published = [Collections.Generic.List[string]]::new()
        $script:clock = [pscustomobject]@{ Elapsed = [TimeSpan]::Zero }
        $script:before = @([pscustomobject]@{ Elapsed = [TimeSpan]::Zero; Name = Get-Word })
        $script:repo = Get-Folder
    }
    It 'must-pass: a probe that returns success exits with it' {
        Invoke-ManifestProbeEntry -RepoPath $script:repo -Only (Get-Word) -Clock $script:clock -Library ([TimeSpan]::Zero) -Before $script:before | Should -Be $script:commandSucceeded
    }
    It 'must-fail: a probe that throws fails, naming the error' {
        $script:reason = Get-Word
        Mock Invoke-ManifestProbe { throw [InvalidOperationException]::new($script:reason) }
        Invoke-ManifestProbeEntry -RepoPath $script:repo -Only (Get-Word) -Clock $script:clock -Library ([TimeSpan]::Zero) -Before $script:before | Should -Be $script:commandFailed
        $script:published | Should -Contain ($script:probeStoppedLine -f $script:reason)
    }
    It 'must-fail: a probe that returns no code fails' {
        Mock Invoke-ManifestProbe { }
        Invoke-ManifestProbeEntry -RepoPath $script:repo -Only (Get-Word) -Clock $script:clock -Library ([TimeSpan]::Zero) -Before $script:before | Should -Be $script:commandFailed
        $script:published | Should -Contain $script:probeNoCodeLine
    }
    It 'must-fail: a probe that returns more than one value fails' {
        Mock Invoke-ManifestProbe { $script:commandSucceeded; $script:commandSucceeded }
        Invoke-ManifestProbeEntry -RepoPath $script:repo -Only (Get-Word) -Clock $script:clock -Library ([TimeSpan]::Zero) -Before $script:before | Should -Be $script:commandFailed
    }
    It 'must-time: each phase before the clock started is a line under its own name, and the whole line adds the clock''s time to their sum' {
        $first, $second = [TimeSpan]::FromSeconds((Get-GeneratedNumber)), [TimeSpan]::FromSeconds((Get-GeneratedNumber))
        $script:before = @([pscustomobject]@{ Elapsed = $first; Name = Get-Word }, [pscustomobject]@{ Elapsed = $second; Name = Get-Word })
        $script:clock = [pscustomobject]@{ Elapsed = [TimeSpan]::FromSeconds((Get-GeneratedNumber)) }
        $null = Invoke-ManifestProbeEntry -RepoPath $script:repo -Only (Get-Word) -Clock $script:clock -Library ([TimeSpan]::Zero) -Before $script:before
        $script:published | Should -Contain (Get-ProbePhaseLine -Elapsed $first -Name $script:before[0].Name)
        $script:published | Should -Contain (Get-ProbePhaseLine -Elapsed $second -Name $script:before[1].Name)
        $script:published | Should -Contain (Get-ProbePhaseLine -Elapsed ($first + $second + $script:clock.Elapsed) -Name $script:probeWholePhase)
    }
    It 'must-fail: a failed opening check fails before the probe runs, naming it' {
        $script:failure = Get-Word
        Mock Initialize-ManifestRun { [pscustomobject]@{ Failure = $script:failure; Pins = [TimeSpan]::Zero; Environment = [TimeSpan]::Zero } }
        Invoke-ManifestProbeEntry -RepoPath $script:repo -Only (Get-Word) -Clock $script:clock -Library ([TimeSpan]::Zero) -Before $script:before | Should -Be $script:commandFailed
        $script:published | Should -Contain $script:failure
        Should -Not -Invoke Invoke-ManifestProbe
    }
}

Describe 'Get-ProbeBefore' {
    It 'must-name: the phases the probe host handed over, taken as given' {
        $handed = @([pscustomobject]@{ Elapsed = [TimeSpan]::FromSeconds((Get-GeneratedNumber)); Name = Get-Word }, [pscustomobject]@{ Elapsed = [TimeSpan]::FromSeconds((Get-GeneratedNumber)); Name = Get-Word })
        Mock Get-GateProcessAge { throw [InvalidOperationException]::new() }
        $before = @(Get-ProbeBefore -Handed $handed -Loaded ([TimeSpan]::FromSeconds((Get-GeneratedNumber))))
        $before | Should -Be $handed
    }
    It 'must-measure: with none handed over, the process''s own age less the library''s load is its own start''s' {
        $script:age, $loaded = [TimeSpan]::FromSeconds((Get-GeneratedNumber)), [TimeSpan]::FromSeconds((Get-GeneratedNumber))
        Mock Get-GateProcessAge { $script:age }
        $before, $more = @(Get-ProbeBefore -Handed $null -Loaded $loaded)
        $more | Should -BeNullOrEmpty
        $before.Elapsed | Should -Be ($script:age - $loaded)
        $before.Name | Should -BeExactly $script:probeStartPhase
    }
}

Describe 'Get-ProbeBeforeTotal' {
    It 'must-add: every phase before the clock started' {
        $first, $second = [TimeSpan]::FromSeconds((Get-GeneratedNumber)), [TimeSpan]::FromSeconds((Get-GeneratedNumber))
        Get-ProbeBeforeTotal -Before @([pscustomobject]@{ Elapsed = $first; Name = Get-Word }, [pscustomobject]@{ Elapsed = $second; Name = Get-Word }) | Should -Be ($first + $second)
    }
}

Describe 'Get-ManifestDependencyFailure' {
    BeforeAll {
        Mock Test-ManifestUsesPowerShellModule { $true }
        Mock Get-GateDependency { $script:pin }
    }
    BeforeEach {
        $script:pin = [pscustomobject]@{ name = Get-Name; version = "$(Get-GeneratedNumber)" }
    }
    It 'must-fail: a pin that did not install is named with its version and reason' {
        $script:reason = Get-Word
        Mock Install-GateDependency { [pscustomobject]@{ Name = $script:pin.name; Version = $script:pin.version; State = $script:dependencyFailed; Detail = $script:reason } }
        Get-ManifestDependencyFailure -Manifest (Get-Manifest) | Should -Be ($script:dependencyUnmetFormat -f ($script:dependencyUnmetEntryFormat -f $script:pin.name, $script:pin.version, $script:reason))
    }
    It 'control: a pin present at its version fails nothing' {
        Mock Install-GateDependency { [pscustomobject]@{ Name = $script:pin.name; Version = $script:pin.version; State = $script:dependencyPresent; Detail = $null } }
        Get-ManifestDependencyFailure -Manifest (Get-Manifest) | Should -BeNullOrEmpty
    }
    It 'control: a manifest that runs no PowerShell reads no pins' {
        Mock Test-ManifestUsesPowerShellModule { $false }
        Get-ManifestDependencyFailure -Manifest (Get-Manifest) | Should -BeNullOrEmpty
        Should -Not -Invoke Get-GateDependency
    }
}

Describe 'Get-ManifestEntryProblem' {
    BeforeAll {
        Mock Get-ManifestWorkflowGap { $script:gap }
        Mock Get-GateManifestProblem { }
    }
    BeforeEach {
        $script:gap = Get-Word
    }
    It 'must-fail: a gate reports a workflow step the manifest does not name' {
        Get-ManifestEntryProblem -Manifest (Get-Manifest) -RepoPath (Get-Folder) | Should -Be @($script:manifestWorkflowGapFormat -f $script:gap)
    }
    It 'must-fail: the manifest''s own problem is reported before the workflow is compared' {
        $problem = Get-Word
        Mock Get-GateManifestProblem { $problem }
        Get-ManifestEntryProblem -Manifest (Get-Manifest) -RepoPath (Get-Folder) | Should -Be @($problem)
        Should -Not -Invoke Get-ManifestWorkflowGap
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
        function Get-Verdict([string]$Runner, [string[]]$Passed, [string[]]$Failed = @(), [int]$ExitCode = $script:commandSucceeded) {
            $Report = if ($Runner -eq $script:playwrightRunner) { @{ stats = @{ expected = $Passed.Count; unexpected = $Failed.Count } } } else { @{ numPassedTests = $Passed.Count; numFailedTests = $Failed.Count } }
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
    It 'must-refuse: an npx runner command passes npx its no-install option before the runner''s name, so npx never installs a runner' {
        $script:vitestProbeCommand | Should -Contain $script:npxNoInstall
        [array]::IndexOf($script:vitestProbeCommand, $script:npxNoInstall) | Should -BeLessThan ([array]::IndexOf($script:vitestProbeCommand, $script:vitestRunner))
        $script:playwrightProbeCommand | Should -Contain $script:npxNoInstall
        [array]::IndexOf($script:playwrightProbeCommand, $script:npxNoInstall) | Should -BeLessThan ([array]::IndexOf($script:playwrightProbeCommand, $script:playwrightRunner))
    }
    It 'must-pass: vitest reporting one passed test, none failed, exit 0' {
        (Get-Verdict $script:vitestRunner -Passed @($script:test)).Code | Should -Be $script:commandSucceeded
    }
    It 'must-pass: vitest reporting every row of the test named passed' {
        (Get-Verdict $script:vitestRunner -Passed @((Get-Word), (Get-Word))).Code | Should -Be $script:commandSucceeded
    }
    It 'must-block: vitest reporting no test ran' {
        (Get-Verdict $script:vitestRunner -Passed @()).Code | Should -Be $script:commandFailed
    }
    It 'must-block: vitest reporting a failed test' {
        (Get-Verdict $script:vitestRunner -Passed @($script:test) -Failed @(Get-Word)).Code | Should -Be $script:commandFailed
    }
    It 'must-block: vitest leaving a failing exit code' {
        (Get-Verdict $script:vitestRunner -Passed @($script:test) -ExitCode (Get-GeneratedNumber)).Code | Should -Be $script:commandFailed
    }
    It 'must-pass: playwright reporting one passed test, none failed, exit 0' {
        (Get-Verdict $script:playwrightRunner -Passed @($script:test)).Code | Should -Be $script:commandSucceeded
    }
    It 'must-block: playwright reporting a failed test' {
        (Get-Verdict $script:playwrightRunner -Passed @($script:test) -Failed @(Get-Word)).Code | Should -Be $script:commandFailed
    }
    It 'must-block: no report written' {
        (Get-NodeProbeVerdict -Report $script:report -Runner $script:vitestRunner -ExitCode $script:commandSucceeded -Only (Join-Only $script:file $script:test)).Code | Should -Be $script:commandFailed
    }
    It 'must-run: the probe runs the runner''s command in the repo and returns the verdict''s code' {
        $script:code = Get-GeneratedNumber
        Mock Get-GateOutputDirectory { Get-Folder }
        $script:ran = [Collections.Generic.List[object]]::new()
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Folder = $Folder; Command = $Command }); $global:LASTEXITCODE = $script:commandSucceeded }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = $script:code; Line = Get-Word } }
        Invoke-ManifestProbe -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $script:test) | Should -Be $script:code
        $script:ran.Folder | Should -Be "$TestDrive"
        $script:ran | ForEach-Object { Test-CommandPrefix -Command $_.Command -Opening (@($script:vitestProbeCommand) + @($script:file)) } | Should -Be $true
    }
    It 'must-publish: a node probe times its runner''s setup before the runner and its verdict''s read after it' {
        $script:lines = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Get-ProbePhaseLine { $Name }
        Mock Get-GateOutputDirectory { Get-Folder }
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = $script:commandSucceeded }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = $script:commandSucceeded; Line = Get-Word } }
        $null = Invoke-ManifestProbe -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $script:test)
        $script:lines | Should -Contain $script:probeRunnerSetupPhase
        $script:lines.IndexOf($script:probeRunnerSetupPhase) | Should -BeLessThan $script:lines.IndexOf($script:probeRunPhase)
        $script:lines.IndexOf($script:probeRunPhase) | Should -BeLessThan $script:lines.IndexOf($script:probeVerdictPhase)
    }
    It 'control: a node probe whose root builds nothing before its runner times no build' {
        $script:lines = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Get-ProbePhaseLine { $Name }
        Mock Get-GateOutputDirectory { Get-Folder }
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = $script:commandSucceeded }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = $script:commandSucceeded; Line = Get-Word } }
        $null = Invoke-ManifestProbe -Manifest (Get-NodeManifest $script:vitestRunner) -RepoPath $TestDrive -Only (Join-Only $script:file $script:test)
        $script:lines | Should -Not -Contain $script:probeBuildPhase
    }
}

Describe 'a probe of a runner in a subfolder' {
    BeforeAll {
        Mock Get-GateOutputDirectory { Get-Folder }
        Mock Invoke-ManifestCommand { $script:commands.Add([pscustomobject]@{ Folder = $Folder; Command = $Command }); $global:LASTEXITCODE = $script:commandSucceeded }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = $script:commandSucceeded; Line = Get-Word } }
    }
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
    }
    It 'must-name: the runner sees the file relative to the probe folder' {
        (Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$($script:inner)" $script:test)).RunnerFile | Should -Be $script:inner
    }
    It 'must-run: the root''s command before its probe runs first, then the probe through its root''s wrapper, both in the folder' {
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$($script:inner)" $script:test)
        $folderPath = Join-Path $TestDrive $script:folder
        $script:commands.Folder | Should -Be @($folderPath, $folderPath)
        $before, $probe = $script:commands
        $before.Command | Should -Be @($script:before)
        $probe.Command | Should -Be (@($script:wrapper) + @($script:playwrightProbeCommand) + $script:playwrightProbeOptions + @($script:test))
    }
    It 'must-publish: the root''s build before the runner is timed under its own phase, after the runner''s setup and before the runner' {
        $script:lines = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Get-ProbePhaseLine { $Name }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$($script:inner)" $script:test)
        $script:lines.IndexOf($script:probeRunnerSetupPhase) | Should -BeLessThan $script:lines.IndexOf($script:probeBuildPhase)
        $script:lines.IndexOf($script:probeBuildPhase) | Should -BeLessThan $script:lines.IndexOf($script:probeRunPhase)
    }
    It 'must-block: a command before the probe that fails runs no probe' {
        Mock Invoke-ManifestCommand { $script:commands.Add([pscustomobject]@{ Folder = $Folder; Command = $Command }); $global:LASTEXITCODE = Get-GeneratedNumber }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$($script:inner)" $script:test) | Should -Be $script:commandFailed
        $script:commands.Command | Should -Be @($script:before)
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
            Get-NodeProbeVerdict -Report $script:report -Runner $script:nodeRunner -ExitCode $script:commandSucceeded -Only (Join-Only $script:file $script:test)
        }
    }
    It 'must-run: node runs the compiled file the source maps to, filtered to the test, writing a TAP report' {
        $target = Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only $script:file $script:test)
        $compiledFile = "$($script:compiled)$($script:name)/$($script:name)$($script:javaScriptSuffix)"
        Get-NodeProbeCommand -Target $target -Report $script:report |
            Should -Be (@($script:nodeProbeCommand) + @(($script:nodeReportOption -f $script:report), ($script:nodeNameOption -f $script:test), $compiledFile))
    }
    It 'must-pass: tests passed, none failed or skipped, exit 0' {
        $none = @()
        $tap = @"
# pass $(Get-GeneratedNumber)
# fail $($none.Count)
# skipped $($none.Count)
"@
        (Get-TapVerdict $tap).Code | Should -Be $script:commandSucceeded
    }
    It 'must-block: a TAP report with a failed test' {
        $tap = @"
# pass $(Get-GeneratedNumber)
# fail $(Get-GeneratedNumber)
"@
        (Get-TapVerdict $tap).Code | Should -Be $script:commandFailed
    }
    It 'must-block: a TAP report with a skipped test' {
        $none = @()
        $tap = @"
# pass $(Get-GeneratedNumber)
# fail $($none.Count)
# skipped $(Get-GeneratedNumber)
"@
        (Get-TapVerdict $tap).Code | Should -Be $script:commandFailed
    }
}

Describe 'a pytest probe' {
    BeforeEach {
        $script:report = Get-Folder
        function Get-JunitVerdict([string[]]$Passed, [string[]]$Failures = @(), [string[]]$Errors = @(), [string[]]$Skipped = @()) {
            $tests = $Passed.Count + $Failures.Count + $Errors.Count + $Skipped.Count
            Add-FakeFile $script:report @"
<testsuites><testsuite tests="$tests" failures="$($Failures.Count)" errors="$($Errors.Count)" skipped="$($Skipped.Count)" /></testsuites>
"@
            Get-NodeProbeVerdict -Report $script:report -Runner $script:pytestRunner -ExitCode $script:commandSucceeded -Only (Get-Word)
        }
    }
    It 'must-run: pytest runs the one test by its node id, without coverage, writing a JUnit report' {
        $file, $test = (Get-Word), (Get-Word)
        Get-NodeProbeCommand -Target ([pscustomobject]@{ Runner = $script:pytestRunner; RunnerFile = $file; Test = $test }) -Report $script:report |
            Should -Be (@($script:pytestProbeCommand) + @(($script:pytestNodeId -f $file, $test)) + $script:pytestProbeOptions + @($script:pytestReportOption, $script:report))
    }
    It 'must-run: the JUnit report path is an argument of its own, which a pwsh -File wrapper hands on whole' {
        $command = Get-NodeProbeCommand -Target ([pscustomobject]@{ Runner = $script:pytestRunner; RunnerFile = (Get-Word); Test = (Get-Word) }) -Report $script:report
        $command[-1] | Should -BeExactly $script:report
    }
    It 'must-pass: one test passed, none failed, errored or skipped, exit 0' {
        (Get-JunitVerdict -Passed @(Get-Word)).Code | Should -Be $script:commandSucceeded
    }
    It 'must-pass: every parametrized row of the test named passed' {
        (Get-JunitVerdict -Passed @((Get-Word), (Get-Word))).Code | Should -Be $script:commandSucceeded
    }
    It 'must-block: a JUnit report holding no test' {
        (Get-JunitVerdict -Passed @()).Code | Should -Be $script:commandFailed
    }
    It 'must-block: a JUnit report with a skipped test' {
        (Get-JunitVerdict -Passed @() -Skipped @(Get-Word)).Code | Should -Be $script:commandFailed
    }
    It 'must-block: a JUnit report with a failed test' {
        (Get-JunitVerdict -Passed @() -Failures @(Get-Word)).Code | Should -Be $script:commandFailed
    }
    It 'must-block: a JUnit report with an errored test' {
        (Get-JunitVerdict -Passed @() -Errors @(Get-Word)).Code | Should -Be $script:commandFailed
    }
}

Describe 'Get-DotnetProbeVerdict' {
    BeforeEach {
        $script:trx = Get-Folder
        function Get-TrxVerdict([string[]]$Passed, [string[]]$Failed = @(), [int]$ExitCode = $script:commandSucceeded) {
            $executed = $Passed.Count + $Failed.Count
            Add-FakeFile $script:trx @"
<TestRun><ResultSummary><Counters executed="$executed" failed="$($Failed.Count)" /></ResultSummary></TestRun>
"@
            Get-DotnetProbeVerdict -Trx $script:trx -ExitCode $ExitCode -Only (Get-Word)
        }
    }
    It 'must-pass: one executed test, none failed, exit 0' {
        (Get-TrxVerdict -Passed @(Get-Word)).Code | Should -Be $script:commandSucceeded
    }
    It 'must-pass: every row of a theory executed and passed' {
        (Get-TrxVerdict -Passed @((Get-Word), (Get-Word))).Code | Should -Be $script:commandSucceeded
    }
    It 'must-block: no test executed' {
        (Get-TrxVerdict -Passed @()).Code | Should -Be $script:commandFailed
    }
    It 'must-block: a failed test' {
        (Get-TrxVerdict -Passed @() -Failed @(Get-Word)).Code | Should -Be $script:commandFailed
    }
    It 'must-block: a failing exit code' {
        (Get-TrxVerdict -Passed @(Get-Word) -ExitCode (Get-GeneratedNumber)).Code | Should -Be $script:commandFailed
    }
    It 'must-block: no TRX written' {
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode $script:commandSucceeded -Only (Get-Word)).Code | Should -Be $script:commandFailed
    }
}

Describe 'Invoke-ManifestCommand' {
    It 'must-run: the command''s first word runs with the rest as its arguments in the folder named, its output passed on' {
        $script:folder, $script:tool, $script:argument, $line = (Get-Folder), (Get-Word), (Get-Word), (Get-Word)
        $script:streamed = [Collections.Generic.List[string]]::new()
        Mock Invoke-GateStreamedCommand { $script:streamed.Add("$Command $Arguments $WorkingDirectory"); $line }
        Invoke-ManifestCommand -Command @($script:tool, $script:argument) -Folder $script:folder | Should -Be $line
        $script:streamed | Should -Be "$($script:tool) $($script:argument) $($script:folder)"
    }
    It 'must-set: the command is handed the environment named, never the process''s' {
        $script:values = @{ (Get-Name) = Get-Word }
        $script:handed = [Collections.Generic.List[object]]::new()
        Mock Invoke-GateStreamedCommand { $script:handed.Add($Environment) }
        Invoke-ManifestCommand -Command @(Get-Word) -Folder (Get-Folder) -Environment $script:values
        $script:handed | ForEach-Object { [object]::ReferenceEquals($_, $script:values) } | Should -Be $true
    }
}

Describe 'Invoke-ManifestProbe' {
    BeforeAll {
        Mock Get-GateOutputDirectory { Get-Folder }
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Command = $Command; Environment = $Environment }); $global:LASTEXITCODE = $script:commandSucceeded; $script:app }
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = $script:commandSucceeded; Line = Get-Word } }
    }
    BeforeEach {
        $script:project, $script:class, $script:test, $script:extension = (Get-Name), (Get-Name), (Get-Name), (Get-Word)
        $script:file = "$($script:project)/$($script:class).$($script:extension)"
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = $script:dotnetProbeKind; Projects = @($script:project) } }
        $script:lines = [Collections.Generic.List[string]]::new()
        Add-FakeFile (Join-Path $TestDrive $script:file)
        $script:ran = [Collections.Generic.List[object]]::new()
        $script:app = Join-Path (Get-Folder) (Get-Name)
        $script:built = @(Get-DotnetBuiltApp -Lines @($script:app))
        $script:only = Join-Only $script:file $script:test
    }
    It 'must-run: the one test named, by its class, in the app its project''s build names, and returns the verdict''s code' {
        $script:code = Get-GeneratedNumber
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = $script:code; Line = Get-Word } }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:code
        $null, $tested = $script:ran
        Test-CommandPrefix -Command $tested.Command -Opening (@($script:dotnetHost) + $script:built) | Should -Be $true
        Get-OptionValue -Command $tested.Command -Option $script:xunitFilterOption | Should -Be ($script:xunitProbeFilter -f $script:class, $script:test)
        [IO.Path]::GetFileName((Get-OptionValue -Command $tested.Command -Option $script:xunitTrxOption)) | Should -Be $script:probeTrxFile
    }
    It 'must-run: the probe builds its project first with no restore, asking the build for its app, then runs that app itself, so neither fetches from the network nor evaluates the project again' {
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $built, $tested = $script:ran
        Test-CommandPrefix -Command $built.Command -Opening (@($script:dotnetProbeBuildCommand) + @($script:project)) | Should -Be $true
        $built.Command | Should -Contain $script:dotnetNoRestoreOption
        $script:dotnetBuiltAppOptions | Where-Object { $_ -notin $built.Command } | Should -BeNullOrEmpty
        $tested.Command | Should -Not -Contain $script:project
    }
    It 'must-run: the app is the last line the build prints, trimmed' {
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Command = $Command }); $global:LASTEXITCODE = $script:commandSucceeded; Get-Word; " $($script:app) " }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $null, $tested = $script:ran
        Test-CommandPrefix -Command $tested.Command -Opening (@($script:dotnetHost) + $script:built) | Should -Be $true
    }
    It 'must-block: a build that passes but names no app runs no test and fails the probe, naming the build' {
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Command = $Command }); $global:LASTEXITCODE = $script:commandSucceeded; ' ' }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $built, $tested = $script:ran
        $tested | Should -BeNullOrEmpty
        $script:lines | Should -Contain ($script:probeNoAppLine -f ($built.Command -join ' '))
        Should -Not -Invoke Get-DotnetProbeVerdict
    }
    It 'must-block: a build that fails runs no test and fails the probe, naming the build' {
        $script:code = Get-GeneratedNumber
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Command = $Command; Environment = $Environment }); $global:LASTEXITCODE = $script:code }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $built, $tested = $script:ran
        $tested | Should -BeNullOrEmpty
        $script:lines | Should -Contain ($script:probeBeforeFailedLine -f ($built.Command -join ' '), $script:code)
        Should -Not -Invoke Get-DotnetProbeVerdict
    }
    It 'must-run: a project''s own variables reach its build and its test, and the command its test runs through wraps the test alone' {
        $script:variable, $script:value, $script:wrapper = (Get-Name), (Get-Word), (Get-Word)
        $script:manifest.Probe.Environment = @{ $script:project = @{ $script:variable = $script:value } }
        $script:manifest.Probe.Wrap = @{ $script:project = @($script:wrapper) }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $built, $tested = $script:ran
        Test-CommandPrefix -Command $built.Command -Opening $script:dotnetProbeBuildCommand | Should -Be $true
        Test-CommandPrefix -Command $tested.Command -Opening (@($script:wrapper, $script:dotnetHost) + $script:built) | Should -Be $true
        $script:ran | Where-Object { $_.Environment[$script:variable] -ne $script:value } | Should -BeNullOrEmpty
    }
    It 'control: variables and a wrapper named for another project reach no probe of this one' {
        $other = Get-Name
        $script:manifest.Probe.Environment = @{ $other = @{ (Get-Name) = Get-Word } }
        $script:manifest.Probe.Wrap = @{ $other = @(Get-Word) }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $null, $tested = $script:ran
        Test-CommandPrefix -Command $tested.Command -Opening (@($script:dotnetHost) + $script:built) | Should -Be $true
        $script:ran | Where-Object { $null -ne $_.Environment } | Should -BeNullOrEmpty
    }
    It 'must-block: a name that is no test of a probe project runs nothing, naming the projects' {
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$(Get-Name)/$($script:class).$($script:extension)" $script:test) | Should -Be $script:commandFailed
        $script:ran | Should -BeNullOrEmpty
        Get-LastWord $script:lines | Should -Be ($script:probeNoTargetLine -f $script:project)
    }
    It 'must-run: a catalog named by its path in the library runs that one rule over the probed repo, which is no library folder' {
        $script:folder = Get-Name
        $script:catalog = Join-Path (Join-Path $script:library $script:folder) (Get-Name)
        $script:rule = "$(Get-GeneratedNumber)"
        Mock Get-GateCatalogScriptMap { [ordered]@{ (Get-Word) = $script:catalog } }
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Command = $Command }); $global:LASTEXITCODE = Get-GeneratedNumber }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only "$($script:folder)/$([IO.Path]::GetFileName($script:catalog))" $script:rule) | Should -Be $script:commandFailed
        $script:ran | ForEach-Object {
            (Test-CommandPrefix -Command $_.Command -Opening @($script:catalog) -Before (Get-ScriptOpening)) -and
            (Get-OptionValue -Command $_.Command -Option $script:repoPathOption) -eq "$TestDrive" -and (Get-LastWord $_.Command) -eq $script:rule
        } | Should -Be $true
    }
    It 'control: a catalog''s file name without its library folder is no catalog probe' {
        $script:catalog = Join-Path (Join-Path $script:library (Get-Name)) (Get-Name)
        Mock Get-GateCatalogScriptMap { [ordered]@{ (Get-Word) = $script:catalog } }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only (Join-Only ([IO.Path]::GetFileName($script:catalog)) "$(Get-GeneratedNumber)") | Should -Be $script:commandFailed
        $script:ran | Should -BeNullOrEmpty
    }
    It 'control: a test file that is no catalog script takes the probe kind of the manifest' {
        Mock Get-GateCatalogScriptMap { [ordered]@{ (Get-Word) = Get-Folder } }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $null, $tested = $script:ran
        Test-CommandPrefix -Command $tested.Command -Opening (@($script:dotnetHost) + $script:built) | Should -Be $true
    }
    It 'must-block: a manifest with no probe runs nothing' {
        Invoke-ManifestProbe -Manifest (Get-Manifest) -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $script:ran | Should -BeNullOrEmpty
    }
    It 'must-lock: a probe of any runner takes the session''s probe lock before its runner and gives it back after' {
        $script:lock = Get-Word
        $script:order = [Collections.Generic.List[string]]::new()
        Mock Enter-SessionProbeLock { $script:order.Add($script:probeLockPhase); $script:lock }
        Mock Invoke-ManifestCommand { $script:order.Add($script:probeRunPhase); $global:LASTEXITCODE = $script:commandSucceeded }
        Mock Exit-GateSlot { $script:order.Add($Slot) }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $script:order[0] | Should -Be $script:probeLockPhase
        $script:order | Should -Contain $script:probeRunPhase
        Get-LastWord $script:order | Should -Be $script:lock
    }
    It 'must-lock: a probe that fails before any runner still gives its lock back' {
        $script:lock = Get-Word
        Mock Enter-SessionProbeLock { $script:lock }
        $script:released = [Collections.Generic.List[object]]::new()
        Mock Exit-GateSlot { $script:released.Add($Slot) }
        $null = Invoke-ManifestProbe -Manifest (Get-Manifest) -RepoPath $TestDrive -Only $script:only
        $script:released | Should -Be @($script:lock)
    }
    It 'must-skip: a probe runs its test without catching the checkout up to origin, since it decides nothing about landing' {
        Mock Assert-OriginCatchUp { Get-Word }
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Command = $Command }); $global:LASTEXITCODE = $script:commandSucceeded; $script:app }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandSucceeded
        Should -Not -Invoke Assert-OriginCatchUp
        $script:ran | Should -Not -BeNullOrEmpty
    }
    It 'must-block: a lint finding in the probed test file of any runner fails the probe its runner passed' {
        $script:finding, $script:job = (Get-Word), (Get-Word)
        Mock Start-GateScriptJob { $script:job } -ParameterFilter { $Parameters.file -eq (Join-Path $TestDrive $script:file) }
        Mock Receive-GateJob { $script:finding } -ParameterFilter { $Job -eq $script:job }
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = $script:commandSucceeded; $script:app }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $script:lines | Should -Contain $script:finding
    }
    It 'must-overlap: the lint starts before the runner and is waited on only after the runner exits' {
        $script:order = [Collections.Generic.List[string]]::new()
        Mock Start-GateScriptJob { $script:order.Add($script:probeLintCommand); [pscustomobject]@{} }
        Mock Invoke-ManifestCommand { $script:order.Add($script:probeRunPhase); $global:LASTEXITCODE = $script:commandSucceeded; $script:app }
        Mock Receive-GateJob { $script:order.Add($script:probeLintPhase) }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $script:order[0] | Should -Be $script:probeLintCommand
        $script:order | Should -Contain $script:probeRunPhase
        Get-LastWord $script:order | Should -Be $script:probeLintPhase
    }
    It 'must-overlap: the lint starts before the session probe lock is taken, so a cold lint runs beside the wait for it' {
        $script:order = [Collections.Generic.List[string]]::new()
        Mock Start-GateScriptJob { $script:order.Add($script:probeLintCommand); [pscustomobject]@{} }
        Mock Enter-SessionProbeLock { $script:order.Add($script:probeLockPhase) }
        Mock Receive-GateJob { }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $script:order[0..1] | Should -Be @($script:probeLintCommand, $script:probeLockPhase)
    }
    It 'must-block: a lock that cannot be taken still waits out the lint it started before failing' {
        $script:job, $script:refusal = [pscustomobject]@{}, (Get-Word)
        Mock Start-GateScriptJob { $script:job }
        Mock Enter-SessionProbeLock { throw [InvalidOperationException]::new($script:refusal) }
        Mock Receive-GateJob { } -ParameterFilter { $Job -eq $script:job }
        { Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only } | Should -Throw -ExpectedMessage $script:refusal
        Should -Invoke Receive-GateJob -Times @($script:job).Count -Exactly
    }
    It 'must-publish: the runner''s own lines reach the console and only the verdict''s code is returned' {
        $script:runnerLine = Get-Word
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = $script:commandSucceeded; $script:runnerLine }
        @(Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only) | Should -Be @($script:commandSucceeded)
        $script:lines | Should -Contain $script:runnerLine
    }
    It 'must-publish: a dotnet probe times its runner''s setup, then its build, then the runner apart from it, then its verdict''s read' {
        Mock Get-ProbePhaseLine { $Name }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $script:lines.IndexOf($script:probeRunnerSetupPhase) | Should -BeLessThan $script:lines.IndexOf($script:probeBuildPhase)
        $script:lines.IndexOf($script:probeBuildPhase) | Should -BeLessThan $script:lines.IndexOf($script:probeRunPhase)
        $script:lines.IndexOf($script:probeRunPhase) | Should -BeLessThan $script:lines.IndexOf($script:probeVerdictPhase)
    }
}

Describe 'a Pester probe' {
    BeforeAll {
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Get-GateDependency { [pscustomobject]@{ name = $script:analyzerModule; version = Get-Word } }
        Mock Receive-GateJob { $script:pesterCode } -ParameterFilter { $Job.Command -eq $script:probePesterCommand }
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = $script:commandSucceeded }
    }
    BeforeEach {
        $script:root = "$(Get-Word)/"
        $script:file = "$($script:root)$(Get-Name)"
        $script:test = Get-Name
        Add-FakeFile (Join-Path $TestDrive $script:file)
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = $script:pesterProbeKind; Roots = @{ $script:root = $script:pesterRunner } } }
        $script:lines = [Collections.Generic.List[string]]::new()
        $script:only = Join-Only $script:file $script:test
        $script:pesterCode = $script:commandSucceeded
    }
    It 'must-run: the runner thread in the probe''s own process on the one file and test, loading the runner''s modules, returning 0 when it passes' {
        $script:started = [Collections.Generic.List[object]]::new()
        Mock Start-GateScriptJob { $script:started.Add([pscustomobject]@{ Loader = $Loader; Parameters = $Parameters }); [pscustomobject]@{ Command = $Command } } -ParameterFilter { $Command -eq $script:probePesterCommand }
        @(Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only) | Should -Be @($script:commandSucceeded)
        $script:started | ForEach-Object {
            "$($_.Loader)" -eq "$(@($script:probePesterModules | ForEach-Object { Join-Path $script:library $_ }))" -and
            $_.Parameters.RepoPath -eq "$TestDrive" -and $_.Parameters.OnlyFile -eq $script:file -and $_.Parameters.Only -eq $script:test -and -not $_.Parameters.Isolated
        } | Should -Be $true
        Should -Not -Invoke Invoke-ManifestCommand
    }
    It 'must-isolate: a probe of a file an Isolated step runs runs it on the thread under the isolation hook, starting no child' {
        $isolated = @{ Name = Get-Word; Pester = @{ Paths = @("$($script:root)*"); Parallel = $false; Isolated = $true }; Inputs = @($script:wholeRepoInput) }
        $manifest = Get-Manifest -Steps @($isolated) -With @{ Probe = @{ Kind = $script:pesterProbeKind; Roots = @{ $script:root = $script:pesterRunner } } }
        $script:started = [Collections.Generic.List[object]]::new()
        Mock Start-GateScriptJob { $script:started.Add($Parameters); [pscustomobject]@{ Command = $Command } } -ParameterFilter { $Command -eq $script:probePesterCommand }
        $null = Invoke-ManifestProbe -Manifest $manifest -RepoPath $TestDrive -Only $script:only
        $script:started | ForEach-Object { $_.Isolated } | Should -Be $true
        Should -Not -Invoke Invoke-ManifestCommand
    }
    It 'must-fail: a runner thread that returns a failing code fails the probe, naming it' {
        $script:pesterCode = Get-GeneratedNumber
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        Get-LastWord $script:lines | Should -Be ($script:probePesterFailedLine -f $script:test, $script:pesterCode)
    }
    It 'must-fail: a runner thread that stops on an error fails the probe, naming the error' {
        $script:message = Get-Word
        Mock Receive-GateJob { throw [InvalidOperationException]::new($script:message) } -ParameterFilter { $Job.Command -eq $script:probePesterCommand }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $script:lines | Should -Contain ($script:probePesterStoppedLine -f $script:message)
        Get-LastWord $script:lines | Should -Be ($script:probePesterFailedLine -f $script:test, $script:commandFailed)
    }
    It 'must-fail: a runner thread whose output is no single exit code fails the probe' {
        Mock Receive-GateJob { Get-Word } -ParameterFilter { $Job.Command -eq $script:probePesterCommand }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $script:lines | Should -Contain $script:probeNoCodeLine
    }
    It 'must-fail: a runner thread that writes another value before its 0 returns no single exit code' {
        Mock Receive-GateJob { Get-Word; $script:commandSucceeded } -ParameterFilter { $Job.Command -eq $script:probePesterCommand }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $script:lines | Should -Contain $script:probeNoCodeLine
    }
    It 'must-block: a lint finding in the probed file fails the probe its test passed' {
        $script:finding = Get-Word
        Mock Receive-GateJob { $script:finding }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        Get-LastWord $script:lines | Should -Be $script:finding
    }
    It 'must-publish: a lint finding beside a failing test shows both, the test''s failure last' {
        $script:finding, $script:pesterCode = (Get-Word), (Get-GeneratedNumber)
        Mock Receive-GateJob { $script:finding }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only | Should -Be $script:commandFailed
        $script:lines | Should -Contain $script:finding
        Get-LastWord $script:lines | Should -Be ($script:probePesterFailedLine -f $script:test, $script:pesterCode)
    }
    It 'must-publish: the time of the lock, the lookup, the lint and the runner, each before the verdict' {
        Mock Get-ProbePhaseLine { $Name }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only $script:only
        $script:lines | Should -Contain $script:probeTargetPhase
        $script:lines | Should -Contain $script:probeLintStartPhase
        $script:lines | Should -Contain $script:probeLockPhase
        $script:lines | Should -Contain $script:probeLintPhase
        $script:lines | Should -Contain $script:probeRunPhase
        Get-LastWord $script:lines | Should -Be $script:probeOnePassedLine
    }
}

Describe 'Get-ProbePhaseLine' {
    It 'must-name: the phase and its whole seconds' {
        $seconds, $name = (Get-GeneratedNumber), (Get-Word)
        Get-ProbePhaseLine -Elapsed ([TimeSpan]::FromSeconds($seconds)) -Name $name | Should -Be ($script:probePhaseLine -f "$seconds", $name)
    }
}

Describe 'Get-ProbeEntryLine' {
    It 'must-name: each start phase under its own name, the library''s load, the manifest''s read, the pins'' presence and the run''s environment, each its own span, in order' {
        $start, $handOff, $library, $read = (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)
        $pins, $environment = (Get-GeneratedNumber), (Get-GeneratedNumber)
        $startName, $handOffName = (Get-Word), (Get-Word)
        $phases = @([pscustomobject]@{ Elapsed = [TimeSpan]::FromSeconds($start); Name = $startName }, [pscustomobject]@{ Elapsed = [TimeSpan]::FromSeconds($handOff); Name = $handOffName })
        $lines = Get-ProbeEntryLine -Start $phases -Library ([TimeSpan]::FromSeconds($library)) -Read ([TimeSpan]::FromSeconds($read)) -Pins ([TimeSpan]::FromSeconds($pins)) -Environment ([TimeSpan]::FromSeconds($environment))
        $lines | Should -Be @(
            ($script:probePhaseLine -f "$start", $startName),
            ($script:probePhaseLine -f "$handOff", $handOffName),
            ($script:probePhaseLine -f "$library", $script:probeLibraryPhase),
            ($script:probePhaseLine -f "$read", $script:probeManifestReadPhase),
            ($script:probePhaseLine -f "$pins", $script:probeDependencyPhase),
            ($script:probePhaseLine -f "$environment", $script:probeEnvironmentPhase))
    }
}

Describe 'Get-ManifestTypeCheckRun' {
    It 'must-return: the whole command of a step running the type checker as a Python module' {
        $run = @((Get-Word), $script:pythonModuleOption, $script:typeCheckModule, (Get-Word))
        $found = Get-ManifestTypeCheckRun -Manifest (Get-Manifest -Steps @((Get-RunStep), (Get-RunStep -With @{ Run = $run })))
        $found | Should -BeExactly $run
    }
    It 'control: a step naming the type checker with no module option' {
        $step = Get-RunStep -With @{ Run = @((Get-Word), $script:typeCheckModule) }
        Get-ManifestTypeCheckRun -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: the module option running another module' {
        $step = Get-RunStep -With @{ Run = @((Get-Word), $script:pythonModuleOption, (Get-Word)) }
        Get-ManifestTypeCheckRun -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: the module option as a step''s last word' {
        $step = Get-RunStep -With @{ Run = @((Get-Word), $script:pythonModuleOption) }
        Get-ManifestTypeCheckRun -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: the type checker''s name in another case' {
        $step = Get-RunStep -With @{ Run = @((Get-Word), $script:pythonModuleOption, $script:typeCheckModule.ToUpperInvariant()) }
        Get-ManifestTypeCheckRun -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
}

Describe 'Start-ManifestProbeLint' {
    BeforeAll {
        Mock Get-GateDependency { }
        Mock Start-GateScriptJob { $script:started.Add([pscustomobject]@{ Loader = $Loader; Command = $Command; Parameters = $Parameters }) }
    }
    BeforeEach {
        $script:target = [pscustomobject]@{ File = Get-Word }
        $script:started = [Collections.Generic.List[object]]::new()
    }
    It 'must-name: a manifest that runs the type checker hands the probe the repo folder and that step''s own command checking only the probed file' {
        $run = @((Get-Word), $script:pythonModuleOption, $script:typeCheckModule, (Get-Word))
        Start-ManifestProbeLint -Manifest (Get-Manifest -Steps @((Get-RunStep -With @{ Run = $run }))) -RepoPath $TestDrive -Target $script:target
        @($script:started.Parameters.typeCheckFolder) + @($script:started.Parameters.typeCheckRun) | Should -BeExactly (@("$TestDrive") + $run + @($script:target.File))
    }
    It 'must-drop: a folder the step names that holds the probed file is left out, so the checker never names the file twice' {
        $folder, $kept = (Get-Word), (Get-Word)
        $script:target = [pscustomobject]@{ File = "$folder/$(Get-Word)" }
        $head = @((Get-Word), $script:pythonModuleOption, $script:typeCheckModule)
        Start-ManifestProbeLint -Manifest (Get-Manifest -Steps @((Get-RunStep -With @{ Run = $head + @($folder, $kept) }))) -RepoPath $TestDrive -Target $script:target
        @($script:started.Parameters.typeCheckRun) | Should -BeExactly ($head + @($kept, $script:target.File))
    }
    It 'must-drop: the probed file the step names itself is named once' {
        $script:target = [pscustomobject]@{ File = "$(Get-Word)/$(Get-Word)" }
        $head = @((Get-Word), $script:pythonModuleOption, $script:typeCheckModule)
        Start-ManifestProbeLint -Manifest (Get-Manifest -Steps @((Get-RunStep -With @{ Run = $head + @($script:target.File) }))) -RepoPath $TestDrive -Target $script:target
        @($script:started.Parameters.typeCheckRun) | Should -BeExactly ($head + @($script:target.File))
    }
    It 'control: a folder whose name only begins the probed file''s folder name is kept' {
        $folder = Get-Word
        $script:target = [pscustomobject]@{ File = "$folder$(Get-Word)/$(Get-Word)" }
        $run = @((Get-Word), $script:pythonModuleOption, $script:typeCheckModule, $folder)
        Start-ManifestProbeLint -Manifest (Get-Manifest -Steps @((Get-RunStep -With @{ Run = $run }))) -RepoPath $TestDrive -Target $script:target
        @($script:started.Parameters.typeCheckRun) | Should -BeExactly ($run + @($script:target.File))
    }
    It 'control: a manifest that runs no type checker hands the probe no folder and no command' {
        Start-ManifestProbeLint -Manifest (Get-Manifest) -RepoPath $TestDrive -Target $script:target
        $parameters = [Linq.Enumerable]::Single([object[]]@($script:started)).Parameters
        @($script:probeLintTypeCheckKeys | Where-Object { $parameters.Contains($_) }) | Should -BeNullOrEmpty
    }
    It 'must-load: the job loads only the lint''s own modules from the library it is handed and lints the probed file there' {
        $library = Get-Folder
        Start-ManifestProbeLint -Manifest (Get-Manifest) -RepoPath $TestDrive -Target $script:target -LibraryRoot $library
        @($script:started.Loader) + @($script:started.Command, $script:started.Parameters.file) |
            Should -Be (@($script:probeLintModules | ForEach-Object { Join-Path $library $_ }) + @($script:probeLintCommand, (Join-Path $TestDrive $script:target.File)))
    }
}

Describe 'Get-ProbeLintResult' {
    It 'must-fail: a lint whose thread never started fails the probe' {
        Get-ProbeLintResult -Job $null | Should -Be ($script:probeLintNotRunLine -f $script:probeLintNoJob)
    }
    It 'must-fail: a lint whose thread threw fails the probe naming the error' {
        $message = Get-Word
        Mock Receive-GateJob { throw [InvalidOperationException]::new($message) }
        Get-ProbeLintResult -Job ([pscustomobject]@{}) | Should -Be ($script:probeLintNotRunLine -f $message)
    }
    It 'must-pass-on: a finding the lint returns' {
        $finding = Get-Word
        Mock Receive-GateJob { $finding }
        Get-ProbeLintResult -Job ([pscustomobject]@{}) | Should -Be $finding
    }
    It 'control: a lint that ran and found nothing fails nothing' {
        Mock Receive-GateJob { }
        Get-ProbeLintResult -Job ([pscustomobject]@{}) | Should -BeNullOrEmpty
    }
}
