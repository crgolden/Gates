#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifest.ps1')
    $script:files = @{}
    $script:data = @{}
    function Add-FakeFile([string]$Path, [string]$Text = (New-Guid).Guid) { $script:files[$Path.Replace('/', '\')] = $Text }
    Mock Test-GateFile { $script:files.ContainsKey($Path.Replace('/', '\')) }
    Mock Test-GatePath {
        $key = $Path.Replace('/', '\')
        $script:files.ContainsKey($key) -or @($script:files.Keys | Where-Object { $_.StartsWith("$key\", [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
    }
    Mock Read-GateFileText { $script:files[$Path.Replace('/', '\')] }
    Mock Read-GateDataFile { $script:data[$Path.Replace('/', '\')] }
    Mock Remove-GatePath { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Remove-GateFile { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Find-GateCommandPath { if ($Name -notlike 'missing-*') { "C:\tools\$Name.exe" } }
    Mock Invoke-GateStreamedCommand { throw "unexpected command $Command" }
    Mock Set-GateVariable { throw 'Set-GateVariable is an adapter, which a unit test replaces' }
    Mock Enter-GateFolder { throw 'Enter-GateFolder is an adapter, which a unit test replaces' }
    Mock Exit-GateFolder { throw 'Exit-GateFolder is an adapter, which a unit test replaces' }
    Mock Invoke-GateNative { throw 'Invoke-GateNative is an adapter, which a unit test replaces' }
    Mock Invoke-GateCommandWithError { throw 'Invoke-GateCommandWithError is an adapter, which a unit test replaces' }
    function Use-GateModule([string]$module) { }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Assert-StepExit([string]$name) { }
    function Get-StepConcurrency($Settings) { 2 }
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
        if ($PSCmdlet.ShouldProcess($gateOutput, 'Create')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Get-NodeInstallDrift([string]$packageRoot) { }
    function Install-PlaywrightBrowser([string]$name, [scriptblock]$dryRun, [scriptblock]$install) { }
    function Test-PublishCommandLine([string]$name, [string]$workflowPath, [string]$app, [string]$workingDirectory, [string]$messagesPath) { }
    function Publish-GateLine([string]$Text) { }
    function Test-JsonSchemaStep([string]$Name, [string]$RepoPath, [string[]]$Patterns, [string[]]$Files) { }
    function Get-GateDependency([string]$Path) { }
    function Get-ProbeLintFailure([string]$file, [string]$analyzerVersion, [string]$analyzerSettings) { }
    function Enter-SessionProbeLock([string]$SessionId) { }
    function Exit-GateSlot($Slot) { }
    function Assert-OriginCatchUp([string]$repoPath) { }
    function Invoke-SlotFreeStep([scriptblock]$Step, [int]$TimeoutMinutes = 1440) { & $Step }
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
    function Get-StepName { "step-$([guid]::NewGuid().ToString('N'))" }
    function Get-RunStep {
        param([string]$Name = (Get-StepName), [hashtable]$With = @{})
        $step = @{ Name = $Name; Run = @('tool', "argument-$(New-Guid)"); Inputs = @('*') }
        foreach ($key in $With.Keys) { $step[$key] = $With[$key] }
        return $step
    }
    function Get-Manifest {
        param([object[]]$Steps = @(Get-RunStep), [hashtable]$With = @{})
        $manifest = @{ Schema = 1; Repo = "Repo$([guid]::NewGuid().ToString('N'))"; Steps = $Steps }
        foreach ($key in $With.Keys) { $manifest[$key] = $With[$key] }
        return $manifest
    }
    function Get-TokenTable { @{ repo = "$TestDrive"; output = (Join-Path $TestDrive 'output'); sonarBranch = "branch-$(New-Guid)"; sonarProject = "project-$(New-Guid)"; workflow = "ci-$(New-Guid).yml" } }
    function Initialize-NodeRepo([string[]]$Tool) {
        $repo = Join-Path $TestDrive "node-$(New-Guid)"
        Add-FakeFile (Join-Path $repo 'node_modules\.package-lock.json') '{}'
        foreach ($name in $Tool) { Add-FakeFile (Join-Path $repo "node_modules\.bin\$name.cmd") }
        return $repo
    }
}

Describe 'Read-GateManifest' {
    It 'must-read: the repo''s gate.steps.psd1 is read as data' {
        $path = Join-Path $TestDrive "repo-$(New-Guid)\gate.steps.psd1"
        $name = "Repo$([guid]::NewGuid().ToString('N'))"
        Add-FakeFile $path
        $script:data[$path] = @{ Schema = 1; Repo = $name }
        (Read-GateManifest -RepoPath (Split-Path -Parent $path)).Repo | Should -Be $name
        Should -Invoke Read-GateDataFile -Times 1 -Exactly -ParameterFilter { $Path -eq $path }
    }
    It 'control: a repo with no manifest reads as none' {
        Read-GateManifest -RepoPath (Join-Path $TestDrive "repo-$(New-Guid)") | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateManifestProblem' {
    It 'control: a manifest of one run step with inputs has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest) | Should -BeNullOrEmpty
    }
    It 'must-fail: no manifest is one problem' {
        @(Get-GateManifestProblem -Manifest $null).Count | Should -Be 1
    }
    It 'must-fail: a schema this library does not read' {
        $With = @{ Schema = 2 }
        $Expected = 'Schema'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a blank repo' {
        $With = @{ Repo = ' ' }
        $Expected = 'Repo names no repository'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: no steps' {
        $With = @{ Steps = @() }
        $Expected = 'Steps is empty'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a Steps key holding nothing' {
        $With = @{ Steps = $null }
        $Expected = 'Steps is empty'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a probe kind this library does not read' {
        $With = @{ Probe = @{ Kind = 'other' } }
        $Expected = 'Probe.Kind'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a probe root run by no known runner' {
        $With = @{ Probe = @{ Kind = 'node'; Roots = @{ 'src/' = 'other' } } }
        $Expected = "runs 'src/' with 'other'"
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: probe roots that are no table' {
        $With = @{ Probe = @{ Kind = 'pytest'; Roots = @("tests-$(New-Guid)/") } }
        $Expected = 'it is no table'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a manifest key this library does not read' {
        $With = @{ "Key$([guid]::NewGuid().ToString('N'))" = 1 }
        $Expected = 'the manifest holds the key'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a probe key this library does not read' {
        $With = @{ Probe = @{ Kind = 'node'; "Key$([guid]::NewGuid().ToString('N'))" = @{} } }
        $Expected = 'Probe holds the key'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With $With)) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-pass: a probe naming every key this library reads has no problem' {
        $root = "root-$(New-Guid)/"
        $probe = @{ Kind = 'node'; Projects = @(); Roots = @{ $root = 'node' }; Folder = "folder-$(New-Guid)"; PlaywrightArguments = @(); Environment = @{}; Wrap = @{}; Before = @{}; Compiled = @{ $root = "compiled-$(New-Guid)/" } }
        @(Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = $probe; Environment = @{}; Settings = "settings-$(New-Guid).json" })).Count | Should -Be 0
    }
    It 'must-pass: a Pester step whose files run one at a time beside its coverage has no problem' {
        $step = @{ Name = (Get-StepName); Pester = @{ Paths = @("tests-$(New-Guid)/*"); Parallel = $false; Coverage = @('*.ps1'); Report = "{output}/r-$(New-Guid).xml" }; Inputs = @('*') }
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step))) | Should -BeNullOrEmpty
    }
    It 'must-fail: a Pester step whose Parallel is no boolean' {
        $step = @{ Name = (Get-StepName); Pester = @{ Paths = @("tests-$(New-Guid)/*"); Parallel = "word-$(New-Guid)" }; Inputs = @('*') }
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step))) -join ' ' | Should -BeLike "*'$($step.Name)' is a Pester step whose Parallel is neither*"
    }
    It 'must-fail: two Pester steps writing one coverage report' {
        $report = "{output}/r-$(New-Guid).xml"
        $steps = @(
            @{ Name = (Get-StepName); Pester = @{ Paths = @("tests-$(New-Guid)/*"); Coverage = @('*.ps1'); Report = $report }; Inputs = @('*') }
            @{ Name = (Get-StepName); Pester = @{ Paths = @("tests-$(New-Guid)/*"); Coverage = @('*.ps1'); Report = $report }; Inputs = @('*') })
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps $steps)) | Should -Be @("two Pester steps write the coverage report '$report', so the second overwrites the first")
    }
    It 'control: two Pester steps writing their own coverage reports' {
        $steps = @(
            @{ Name = (Get-StepName); Pester = @{ Paths = @("tests-$(New-Guid)/*"); Coverage = @('*.ps1'); Report = "{output}/r-$(New-Guid).xml" }; Inputs = @('*') }
            @{ Name = (Get-StepName); Pester = @{ Paths = @("tests-$(New-Guid)/*"); Coverage = @('*.ps1'); Report = "{output}/r-$(New-Guid).xml" }; Inputs = @('*') })
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps $steps)) | Should -BeNullOrEmpty
    }
    It 'must-fail: two steps of one name' {
        $name = Get-StepName
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @((Get-RunStep -Name $name), (Get-RunStep -Name $name)))) | Should -Be @("two steps are named '$name'")
    }
    It 'must-fail: a step that has no name' {
        $With = @{ Name = ' ' }
        $Expected = 'has no Name'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a step that holds a key the library does not read' {
        $With = @{ Extra = 1 }
        $Expected = "holds the key 'Extra'"
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a step that is both a run and a tool check' {
        $With = @{ Tool = 'tool' }
        $Expected = 'Run and Tool'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a step that needs a step that does not exist' {
        $With = @{ Needs = @('missing') }
        $Expected = "needs 'missing'"
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a step that has an unknown Sonar role' {
        $With = @{ Sonar = 'other' }
        $Expected = "the Sonar role 'other'"
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a step that has a Sonar role with no project key' {
        $With = @{ Sonar = 'begin' }
        $Expected = 'no Sonar.ProjectKey'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a step that declares no inputs' {
        $With = @{ Inputs = @() }
        $Expected = 'declares no Inputs'
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a step that holds a check the library does not read' {
        $With = @{ Check = @{ Other = 1 } }
        $Expected = "holds the check 'Other'"
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(Get-RunStep -With $With))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a mutation step that names no config' {
        $Mutation = @{ Folder = "folder-$(New-Guid)"; Output = "output-$(New-Guid)" }
        $Expected = 'names no Config'
        $step = @{ Name = (Get-StepName); Inputs = @('*'); Mutation = $Mutation }
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a mutation step that holds a key the library does not read' {
        $Mutation = @{ Folder = "folder-$(New-Guid)"; Config = "config-$(New-Guid).json"; Output = "output-$(New-Guid)"; Extra = 1 }
        $Expected = "the Mutation key 'Extra'"
        $step = @{ Name = (Get-StepName); Inputs = @('*'); Mutation = $Mutation }
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step))) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'control: a dotnet probe naming no roots has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = 'dotnet'; Projects = @("Project$([guid]::NewGuid().ToString('N'))") } }) | Should -BeNullOrEmpty
    }
    It 'must-fail: a step that is none of the kinds' {
        $step = @{ Name = (Get-StepName); Inputs = @('*') }
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step))) -join ' ' | Should -BeLike '*it is none*'
    }
    It 'must-fail: a step that names environment variables and runs no command' {
        $step = @{ Name = (Get-StepName); Inputs = @('*'); Tool = 'tool'; Environment = @{ "NAME_$([guid]::NewGuid().ToString('N'))" = "$(New-Guid)" } }
        @(Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step))) -join ' ' | Should -BeLike '*runs no command of its own*'
    }
    It 'control: a run step that names environment variables has no problem' {
        $step = Get-RunStep -With @{ Environment = @{ "NAME_$([guid]::NewGuid().ToString('N'))" = "$(New-Guid)" } }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: a step of the kind NodeInstall has no problem' {
        $Value = @('tsc')
        $Kind = 'NodeInstall'
        $step = @{ Name = (Get-StepName); Inputs = @('*'); $Kind = $Value }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: a step of the kind PlaywrightInstall has no problem' {
        $Value = @{ DryRun = @('npx'); Install = @('npm') }
        $Kind = 'PlaywrightInstall'
        $step = @{ Name = (Get-StepName); Inputs = @('*'); $Kind = $Value }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: a step of the kind PublishCommand has no problem' {
        $Value = @{ App = 'App'; Messages = 'messages.ndjson' }
        $Kind = 'PublishCommand'
        $step = @{ Name = (Get-StepName); Inputs = @('*'); $Kind = $Value }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: a step of the kind JsonSchema has no problem' {
        $Value = @('*.json')
        $Kind = 'JsonSchema'
        $step = @{ Name = (Get-StepName); Inputs = @('*'); $Kind = $Value }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: a step of the kind Mutation has no problem' {
        $Value = @{ Folder = "folder-$(New-Guid)"; Config = "config-$(New-Guid).json"; Output = "output-$(New-Guid)"; Dashboard = $true }
        $Kind = 'Mutation'
        $step = @{ Name = (Get-StepName); Inputs = @('*'); $Kind = $Value }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step)) | Should -BeNullOrEmpty
    }
    It 'control: a node probe whose roots name known runners has no problem' {
        Get-GateManifestProblem -Manifest (Get-Manifest -With @{ Probe = @{ Kind = 'node'; Roots = @{ 'src/' = 'vitest'; 'e2e/' = 'playwright' } } }) | Should -BeNullOrEmpty
    }
    It 'control: a delivery step needs no inputs' {
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @(@{ Name = (Get-StepName); Delivery = $true })) | Should -BeNullOrEmpty
    }
    It 'control: the Sonar issues check needs no command' {
        $step = @{ Name = (Get-StepName); Sonar = 'issues'; Inputs = @('*') }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($step) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }) | Should -BeNullOrEmpty
    }
    It 'must-fail: a tier step that names a tier that is none' {
        $Steps = { @(Get-RunStep -With @{ Tier = 'Other' }) }
        $Expected = "the Tier 'Other'"
        $manifest = Get-Manifest -Steps (& $Steps) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }
        @(Get-GateManifestProblem -Manifest $manifest) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a tier step that is a delivery step given a tier' {
        $Steps = { @(@{ Name = (Get-StepName); Delivery = $true; Tier = 'Full' }) }
        $Expected = 'runs in no tier'
        $manifest = Get-Manifest -Steps (& $Steps) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }
        @(Get-GateManifestProblem -Manifest $manifest) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a tier step that has a Sonar role in the fast tier' {
        $Steps = { @(Get-RunStep -With @{ Tier = 'Fast'; Sonar = 'build' }) }
        $Expected = 'runs in the full tier'
        $manifest = Get-Manifest -Steps (& $Steps) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }
        @(Get-GateManifestProblem -Manifest $manifest) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'must-fail: a tier step that is fast and needs a full step' {
        $Steps = { $slow = Get-RunStep; @($slow, (Get-RunStep -With @{ Tier = 'Fast'; Needs = @($slow.Name) })) }
        $Expected = 'is in the fast tier and needs'
        $manifest = Get-Manifest -Steps (& $Steps) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }
        @(Get-GateManifestProblem -Manifest $manifest) -join ' ' | Should -BeLike "*$Expected*"
    }
    It 'control: a fast step that needs a tool check, itself fast, has no problem' {
        $tool = @{ Name = (Get-StepName); Tool = "tool-$(New-Guid)"; Inputs = @('*') }
        Get-GateManifestProblem -Manifest (Get-Manifest -Steps @($tool, (Get-RunStep -With @{ Tier = 'Fast'; Needs = @($tool.Name) }))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ManifestStepTier' {
    It 'must-tier: a step naming its tier is in it' {
        $Expected = 'Fast'
        $Step = @{ Run = @('tool'); Tier = 'Fast' }
        Get-ManifestStepTier -Step $Step | Should -BeExactly $Expected
    }
    It 'must-tier: a tool check is fast' {
        $Expected = 'Fast'
        $Step = @{ Tool = 'tool' }
        Get-ManifestStepTier -Step $Step | Should -BeExactly $Expected
    }
    It 'must-tier: a node install is fast' {
        $Expected = 'Fast'
        $Step = @{ NodeInstall = @('tsc') }
        Get-ManifestStepTier -Step $Step | Should -BeExactly $Expected
    }
    It 'must-tier: a tool check naming the full tier is full' {
        $Expected = 'Full'
        $Step = @{ Tool = 'tool'; Tier = 'Full' }
        Get-ManifestStepTier -Step $Step | Should -BeExactly $Expected
    }
    It 'must-tier: control: a run step naming no tier is full' {
        $Expected = 'Full'
        $Step = @{ Run = @('tool') }
        Get-ManifestStepTier -Step $Step | Should -BeExactly $Expected
    }
}

Describe 'Get-WorkflowRunStepName' {
    BeforeEach {
        $script:first, $script:second, $script:action = (Get-StepName), (Get-StepName), (Get-StepName)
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
        Get-WorkflowRunStepName -Text "steps:`n  - name: $($script:action)`n    uses: actions/checkout@v4" | Should -BeNullOrEmpty
    }
}

Describe 'Get-ManifestWorkflowGap' {
    BeforeEach {
        $script:repo = Join-Path $TestDrive "repo-$(New-Guid)"
        $script:workflow = "ci-$(New-Guid).yml"
        $script:stepName = Get-StepName
        Add-FakeFile (Join-Path $script:repo $script:workflow) "steps:`n  - name: $($script:stepName)`n    run: dotnet build"
    }
    It 'must-fail: a workflow run step the manifest does not name is a gap' {
        Get-ManifestWorkflowGap -Manifest (Get-Manifest -With @{ Workflow = $script:workflow }) -RepoPath $script:repo | Should -Be @("the workflow step '$($script:stepName)'")
    }
    It 'control: a manifest naming every workflow run step has no gap' {
        $manifest = Get-Manifest -Steps @(Get-RunStep -Name $script:stepName) -With @{ Workflow = $script:workflow }
        Get-ManifestWorkflowGap -Manifest $manifest -RepoPath $script:repo | Should -BeNullOrEmpty
    }
    It 'must-fail: a workflow that is no file is a gap' {
        @(Get-ManifestWorkflowGap -Manifest (Get-Manifest -With @{ Workflow = "missing-$(New-Guid).yml" }) -RepoPath $script:repo).Count | Should -Be 1
    }
    It 'control: a manifest naming no workflow has no gap' {
        Get-ManifestWorkflowGap -Manifest (Get-Manifest) -RepoPath $script:repo | Should -BeNullOrEmpty
    }
}

Describe 'manifest paths and inputs' {
    It 'must-expand: every token in a text is replaced by its value' {
        $tokens = Get-TokenTable
        Expand-ManifestToken -Text '--output={output};{sonarBranch}' -Tokens $tokens | Should -Be "--output=$($tokens.output);$($tokens.sonarBranch)"
    }
    It 'must-resolve: a relative path is under the repo' {
        $tokens, $leaf = (Get-TokenTable), "file-$(New-Guid)"
        Resolve-ManifestPath -Path $leaf -Tokens $tokens | Should -Be (Join-Path $tokens.repo $leaf)
    }
    It 'control: a path rooted by a token stays where the token points' {
        $tokens, $leaf = (Get-TokenTable), "file-$(New-Guid)"
        Resolve-ManifestPath -Path "{output}\$leaf" -Tokens $tokens | Should -Be (Join-Path $tokens.output $leaf)
    }
    It 'must-add: a step with narrowed inputs also reads the manifest' {
        $pattern = "src-$(New-Guid)/*"
        Get-ManifestStepInput -Step (Get-RunStep -With @{ Inputs = @($pattern) }) | Should -Be @($pattern, 'gate.steps.psd1')
    }
    It 'control: a whole-repo step already reads the manifest' {
        Get-ManifestStepInput -Step (Get-RunStep) | Should -Be @('*')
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
        $script:expectedFloor, $script:leaf = (Get-Random -Minimum 2 -Maximum 99), "results-$(New-Guid).trx"
        $script:checked = Get-RunStep -With @{ Check = @{ Trx = $script:leaf; Floor = $script:expectedFloor } }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        Should -Invoke Test-Trx -Times 1 -Exactly -ParameterFilter {
            $name -eq $script:checked.Name -and $trx -eq (Join-Path $script:tokens.repo $script:leaf) -and $floor -eq $script:expectedFloor
        }
    }
    It 'must-check: a SARIF check reads the report under the step''s own name' {
        $leaf = "inspect-$(New-Guid).sarif"
        $script:checked = Get-RunStep -With @{ Check = @{ Sarif = "{output}\$leaf" } }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        Should -Invoke Test-Sarif -Times 1 -Exactly -ParameterFilter { $name -eq $script:checked.Name -and $sarif -eq (Join-Path $script:tokens.output $leaf) }
    }
    It 'must-check: a Sonar scan step is judged by the Sonar scan exit check' {
        Complete-ManifestStep -Step (Get-RunStep -With @{ Sonar = 'scan' }) -Tokens $script:tokens
        Should -Invoke Assert-SonarScanExit -Times 1 -Exactly -ParameterFilter { $projectKey -eq $script:tokens.sonarProject -and $branch -eq $script:tokens.sonarBranch }
    }
    It 'must-check: a Sonar end step is judged by the Sonar scan exit check' {
        Complete-ManifestStep -Step (Get-RunStep -With @{ Sonar = 'end' }) -Tokens $script:tokens
        Should -Invoke Assert-SonarScanExit -Times 1 -Exactly -ParameterFilter { $projectKey -eq $script:tokens.sonarProject -and $branch -eq $script:tokens.sonarBranch }
    }
    It 'control: a Sonar begin step is judged by its exit code' {
        $step = Get-RunStep -With @{ Sonar = 'begin' }
        Complete-ManifestStep -Step $step -Tokens $script:tokens
        Should -Invoke Assert-SonarScanExit -Times 0 -Exactly
        Should -Invoke Assert-StepExit -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name }
    }
    It 'control: any other step is judged by its exit code' {
        $step = Get-RunStep
        Complete-ManifestStep -Step $step -Tokens $script:tokens
        Should -Invoke Assert-StepExit -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name }
    }
}

Describe 'Invoke-ManifestStepBody' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:state = @{}
        Mock Invoke-ManifestCommand { }
        Mock Complete-ManifestStep { }
        Mock Write-Row { }
        Mock Stop-GateRun { }
        Mock Assert-NoOpenSonarIssue { }
        Mock Get-SonarScannerJavaHome { }
    }
    It 'must-run: a run step runs its command, tokens expanded, in the repo' {
        $step = Get-RunStep -With @{ Run = @('tool', '--output={output}') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { ($Command -join ' ') -eq "tool --output=$($script:tokens.output)" -and $Folder -eq $script:tokens.repo }
        Should -Invoke Complete-ManifestStep -Times 1 -Exactly
    }
    It 'must-run: a step with a working directory runs there' {
        $script:working = "folder-$(New-Guid)"
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ WorkingDirectory = $script:working }) -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Folder -eq (Join-Path $script:tokens.repo $script:working) }
    }
    It 'must-run: a step that names environment variables hands them to its command' {
        $script:variable = "NAME_$([guid]::NewGuid().ToString('N'))"
        $script:value = "$(New-Guid)"
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Environment = @{ $script:variable = $script:value } }) -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment[$script:variable] -eq $script:value }
    }
    It 'control: a step that names no environment variables hands its command none' {
        Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment.Count -eq 0 }
    }
    It 'must-remove: a path the step removes is gone before its command runs' {
        $script:stale = Join-Path $TestDrive "stale-$(New-Guid).trx"
        Add-FakeFile $script:stale
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Remove = @(Split-Path -Leaf $script:stale) }) -Tokens $script:tokens -State $script:state
        Should -Invoke Remove-GatePath -Times 1 -Exactly -ParameterFilter { $Path -eq $script:stale }
    }
    It 'control: a path the step removes that is not there is left alone' {
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Remove = @("absent-$(New-Guid).trx") }) -Tokens $script:tokens -State $script:state
        Should -Invoke Remove-GatePath -Times 0
    }
    It 'must-pass: a tool on PATH passes its row and runs nothing' {
        $step = @{ Name = (Get-StepName); Tool = 'pwsh'; Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name -and $verdict -eq 'PASS' }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-fail: a tool not on PATH stops the step' {
        $step = @{ Name = (Get-StepName); Tool = "missing-$([guid]::NewGuid().ToString('N'))"; Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name }
    }
    It 'must-pass: a node install holding its markers and matching the lockfile passes its row' {
        $script:tokens.repo = Initialize-NodeRepo -Tool @('tsc')
        Mock Get-NodeInstallDrift { }
        $step = @{ Name = (Get-StepName); NodeInstall = @('tsc'); Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 0 -Exactly
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name -and $verdict -eq 'PASS' }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-fail: a node install missing a tool''s marker stops the step, naming it' {
        $script:tokens.repo = Initialize-NodeRepo -Tool @()
        Mock Get-NodeInstallDrift { }
        $step = @{ Name = (Get-StepName); NodeInstall = @('vitest'); Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name -and $detail -like '*vitest.cmd missing*' }
    }
    It 'must-fail: a node install that is not the lockfile''s tree stops the step, naming the difference' {
        $script:tokens.repo = Initialize-NodeRepo -Tool @('tsc')
        $script:drift = "package-$(New-Guid)"
        Mock Get-NodeInstallDrift { $script:drift }
        $step = @{ Name = (Get-StepName); NodeInstall = @('tsc'); Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name -and $detail -like "*$($script:drift)*" }
    }
    It 'must-run: a Playwright install hands its dry run and its install to the browser check, each run in the repo' {
        $script:dryRunWord, $script:installWord = "dry-$(New-Guid)", "install-$(New-Guid)"
        Mock Install-PlaywrightBrowser { & $dryRun; & $install }
        $step = @{ Name = (Get-StepName); PlaywrightInstall = @{ DryRun = @('npx', $script:dryRunWord); Install = @('npm', $script:installWord) }; Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Install-PlaywrightBrowser -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name }
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { ($Command -join ' ') -eq "npx $($script:dryRunWord)" -and $Folder -eq $script:tokens.repo }
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { ($Command -join ' ') -eq "npm $($script:installWord)" -and $Folder -eq $script:tokens.repo }
        Should -Invoke Complete-ManifestStep -Times 0 -Exactly
    }
    It 'must-run: a publish-command check reads the manifest''s workflow, its app and its messages file, tokens expanded' {
        $script:app, $script:messages = "App$([guid]::NewGuid().ToString('N'))", "messages-$(New-Guid).ndjson"
        $script:tokens['setting:messagesFile'] = $script:messages
        Mock Test-PublishCommandLine { }
        $step = @{ Name = (Get-StepName); PublishCommand = @{ App = $script:app; Messages = '{setting:messagesFile}' }; Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Test-PublishCommandLine -Times 1 -Exactly -ParameterFilter {
            $name -eq $step.Name -and $workflowPath -eq (Join-Path $script:tokens.repo $script:tokens.workflow) -and $app -eq $script:app -and
            $workingDirectory -eq $script:tokens.repo -and $messagesPath -eq $script:messages
        }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-read: a node install with a working directory reads its markers and its lockfile there' {
        $script:packageRoot = Initialize-NodeRepo -Tool @('tsc')
        Mock Get-NodeInstallDrift { }
        $step = @{ Name = (Get-StepName); NodeInstall = @('tsc'); WorkingDirectory = (Split-Path -Leaf $script:packageRoot); Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Stop-GateRun -Times 0 -Exactly
        Should -Invoke Get-NodeInstallDrift -Times 1 -Exactly -ParameterFilter { $packageRoot -eq $script:packageRoot }
    }
    It 'must-run: a Playwright install with a working directory runs its commands there' {
        $script:working = "client-$(New-Guid)"
        Mock Install-PlaywrightBrowser { & $dryRun; & $install }
        $step = @{ Name = (Get-StepName); PlaywrightInstall = @{ DryRun = @('npx', "dry-$(New-Guid)"); Install = @('npm', "install-$(New-Guid)") }; WorkingDirectory = $script:working; Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times 2 -Exactly -ParameterFilter { $Folder -eq (Join-Path $script:tokens.repo $script:working) }
    }
    It 'must-run: a publish-command check with a working directory reads its messages file from there' {
        $script:working = "client-$(New-Guid)"
        Mock Test-PublishCommandLine { }
        $step = @{ Name = (Get-StepName); PublishCommand = @{ App = "App$([guid]::NewGuid().ToString('N'))"; Messages = "messages-$(New-Guid).ndjson" }; WorkingDirectory = $script:working; Inputs = @('*') }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        Should -Invoke Test-PublishCommandLine -Times 1 -Exactly -ParameterFilter { $workingDirectory -eq (Join-Path $script:tokens.repo $script:working) }
    }
    It 'must-check: a JsonSchema step checks the fingerprinted files its patterns name, under its own name' {
        Mock Test-JsonSchemaStep { }
        $script:gateManifest = [ordered]@{ "data-$(New-Guid).json" = 'a'; "other-$(New-Guid).txt" = 'b' }
        $script:schemaStep = @{ Name = (Get-StepName); JsonSchema = @("pattern-$(New-Guid)"); Inputs = @('*') }
        Invoke-ManifestStepBody -Step $script:schemaStep -Tokens $script:tokens -State $script:state
        Should -Invoke Test-JsonSchemaStep -Times 1 -Exactly -ParameterFilter {
            $Name -eq $script:schemaStep.Name -and $RepoPath -eq $script:tokens.repo -and "$Patterns" -eq "$($script:schemaStep.JsonSchema)" -and
            "$Files" -eq "$(@($script:gateManifest.Keys))"
        }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-publish: a Pester step''s runner lines leave the step body, where the step runner prints them' {
        $script:runnerLine = "runner-$(New-Guid)"
        Mock Invoke-ManifestCommand { $script:runnerLine }
        $step = @{ Name = (Get-StepName); Pester = @{ Paths = @("tests-$(New-Guid)/*") }; Inputs = @('*') }
        @(Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state) | Should -Contain $script:runnerLine
        Should -Invoke Complete-ManifestStep -Times 0 -Exactly
    }
    It 'control: a run step''s command lines leave the step body the same way' {
        $script:runnerLine = "runner-$(New-Guid)"
        Mock Invoke-ManifestCommand { $script:runnerLine }
        @(Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state) | Should -Contain $script:runnerLine
    }
    It 'must-record: a Sonar begin records when the analysis started, which the issues check reads' {
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = 'begin' }) -Tokens $script:tokens -State $script:state
        $issues = @{ Name = (Get-StepName); Sonar = 'issues'; Inputs = @('*') }
        Invoke-ManifestStepBody -Step $issues -Tokens $script:tokens -State $script:state
        Should -Invoke Assert-NoOpenSonarIssue -Times 1 -Exactly -ParameterFilter { $name -eq $issues.Name -and $since -eq $script:state.SonarStartedAt -and $null -ne $since }
    }
    Context 'the scanner JRE' {
        BeforeEach {
            $script:javaHome = Join-Path $TestDrive "jre-$(New-Guid)"
            Mock Get-SonarScannerJavaHome { $script:javaHome }
        }
        It 'must-set: a Sonar scan step runs with the scanner''s bundled JRE as JAVA_HOME' {
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = 'scan' }) -Tokens $script:tokens -State $script:state
            Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment['JAVA_HOME'] -eq $script:javaHome }
        }
        It 'must-set: a Sonar begin step runs with the scanner''s bundled JRE as JAVA_HOME' {
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = 'begin' }) -Tokens $script:tokens -State $script:state
            Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment['JAVA_HOME'] -eq $script:javaHome }
        }
        It 'must-set: a Sonar end step, which a begin no longer leaves its JRE to, runs with it too' {
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = 'end' }) -Tokens $script:tokens -State $script:state
            Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment['JAVA_HOME'] -eq $script:javaHome }
        }
        It 'must-keep: a Sonar step''s own environment variables beside the JRE' {
            $script:variable = "NAME_$([guid]::NewGuid().ToString('N'))"
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = 'scan'; Environment = @{ $script:variable = $script:javaHome } }) -Tokens $script:tokens -State $script:state
            Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { $Environment['JAVA_HOME'] -eq $script:javaHome -and $Environment[$script:variable] -eq $script:javaHome }
        }
        It 'control: a step that runs no Sonar analysis never looks up the scanner JRE' {
            Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state
            Should -Invoke Get-SonarScannerJavaHome -Times 0 -Exactly
        }
    }
}

Describe 'Get-ManifestProbeTarget' {
    BeforeEach {
        $script:project = "Project$([guid]::NewGuid().ToString('N'))"
        $script:class = "Class$([guid]::NewGuid().ToString('N'))"
        $script:test = "Test$([guid]::NewGuid().ToString('N'))"
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = 'dotnet'; Projects = @($script:project) } }
        Add-FakeFile (Join-Path $TestDrive "$($script:project)\$($script:class).cs")
    }
    It 'must-name: a test file under a probe project names its project, class and test' {
        $target = Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)\$($script:class).cs::$($script:test)"
        ($target.Project, $target.Class, $target.Test) | Should -Be @($script:project, $script:class, $script:test)
    }
    It 'must-block: no test named' {
        $Only = { "$($script:project)/$($script:class).cs" }
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (& $Only) | Should -BeNullOrEmpty
    }
    It 'must-block: two tests named' {
        $Only = { "$($script:project)/$($script:class).cs::$($script:test),$($script:test)" }
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (& $Only) | Should -BeNullOrEmpty
    }
    It 'must-block: a file outside every probe project' {
        $Only = { "Other/$($script:class).cs::$($script:test)" }
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (& $Only) | Should -BeNullOrEmpty
    }
    It 'must-block: a file that does not exist' {
        $Only = { "$($script:project)/Missing.cs::$($script:test)" }
        Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only (& $Only) | Should -BeNullOrEmpty
    }
}

Describe 'a node probe' {
    BeforeEach {
        $script:root = "root$([guid]::NewGuid().ToString('N'))/"
        $script:file = "$($script:root)spec-$(New-Guid).spec.ts"
        $script:test = "Test$([guid]::NewGuid().ToString('N'))"
        $script:argument = "--project=$(New-Guid)"
        $script:report = Join-Path $TestDrive "report-$(New-Guid).json"
        Add-FakeFile (Join-Path $TestDrive $script:file)
        function Get-NodeManifest([string]$Runner) {
            Get-Manifest -With @{ Probe = @{ Kind = 'node'; Roots = @{ $script:root = $Runner }; PlaywrightArguments = @($script:argument) } }
        }
    }
    It 'must-name: a test file under a probe root names its runner' {
        $target = Get-ManifestProbeTarget -Manifest (Get-NodeManifest 'vitest') -RepoPath $TestDrive -Only "$($script:file)::$($script:test)"
        ($target.File, $target.Test, $target.Runner) | Should -Be @($script:file, $script:test, 'vitest')
    }
    It 'must-name: a test title holding a comma under a probe root names one test of its runner' {
        $titled = "$($script:test), $(New-Guid)"
        (Get-ManifestProbeTarget -Manifest (Get-NodeManifest 'vitest') -RepoPath $TestDrive -Only "$($script:file)::$titled").Test | Should -Be $titled
    }
    It 'must-block: a file under no probe root names no target' {
        Get-ManifestProbeTarget -Manifest (Get-NodeManifest 'vitest') -RepoPath $TestDrive -Only "other/$(New-Guid).spec.ts::$($script:test)" | Should -BeNullOrEmpty
    }
    It 'must-run: vitest runs the one file, filtered to the test, writing the report' {
        $target = Get-ManifestProbeTarget -Manifest (Get-NodeManifest 'vitest') -RepoPath $TestDrive -Only "$($script:file)::$($script:test)"
        (Get-NodeProbeCommand -Target $target -Report $script:report) -join ' ' |
            Should -Be "npx vitest run $($script:file) --coverage.enabled=false --reporter=json --outputFile=$($script:report) -t $($script:test)"
    }
    It 'must-run: playwright runs with the manifest''s arguments, filtered to the test' {
        $target = Get-ManifestProbeTarget -Manifest (Get-NodeManifest 'playwright') -RepoPath $TestDrive -Only "$($script:file)::$($script:test)"
        (Get-NodeProbeCommand -Target $target -Report $script:report) -join ' ' |
            Should -Be "npx playwright test $($script:argument) --reporter=json --grep $($script:test)"
    }
    It 'must-pass: vitest reporting one passed test, none failed, exit 0' {
        $Json = '{"numPassedTests":1,"numFailedTests":0}'
        $Runner = 'vitest'
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode 0 -Only 'a::b').Code | Should -Be 0
    }
    It 'must-pass: playwright reporting one passed test, none failed, exit 0' {
        $Json = '{"stats":{"expected":1,"unexpected":0}}'
        $Runner = 'playwright'
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode 0 -Only 'a::b').Code | Should -Be 0
    }
    It 'must-block: vitest reporting no passed test' {
        $Json = '{"numPassedTests":0,"numFailedTests":0}'
        $Runner = 'vitest'
        $ExitCode = 0
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: vitest reporting two passed tests' {
        $Json = '{"numPassedTests":2,"numFailedTests":0}'
        $Runner = 'vitest'
        $ExitCode = 0
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: vitest reporting a failed test' {
        $Json = '{"numPassedTests":1,"numFailedTests":1}'
        $Runner = 'vitest'
        $ExitCode = 0
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: vitest leaving a failing exit code' {
        $Json = '{"numPassedTests":1,"numFailedTests":0}'
        $Runner = 'vitest'
        $ExitCode = 2
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: playwright reporting no passed test' {
        $Json = '{"stats":{"expected":0,"unexpected":0}}'
        $Runner = 'playwright'
        $ExitCode = 0
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: playwright reporting a failed test' {
        $Json = '{"stats":{"expected":1,"unexpected":1}}'
        $Runner = 'playwright'
        $ExitCode = 0
        Add-FakeFile $script:report $Json
        (Get-NodeProbeVerdict -Report $script:report -Runner $Runner -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: no report written' {
        (Get-NodeProbeVerdict -Report $script:report -Runner 'vitest' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
    It 'must-run: the probe runs the runner''s command in the repo and returns the verdict''s code' {
        $script:code = Get-Random -Minimum 2 -Maximum 99
        Mock Get-GateOutputDirectory { Join-Path $TestDrive 'output' }
        Mock Publish-GateLine { }
        Mock Invoke-ManifestCommand { }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = $script:code; Line = "line-$(New-Guid)" } }
        Invoke-ManifestProbe -Manifest (Get-NodeManifest 'vitest') -RepoPath $TestDrive -Only "$($script:file)::$($script:test)" | Should -Be $script:code
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { ($Command -join ' ') -like "npx vitest run $($script:file) *" -and $Folder -eq "$TestDrive" }
    }
}

Describe 'a probe of a runner in a subfolder' {
    BeforeEach {
        $script:folder = "client$([guid]::NewGuid().ToString('N'))"
        $script:root = "$($script:folder)/e2e/"
        $script:inner = "e2e/spec-$(New-Guid).spec.ts"
        $script:test = "Test$([guid]::NewGuid().ToString('N'))"
        $script:before = "bddgen-$(New-Guid)"
        $script:wrapper = "wrapper-$(New-Guid)"
        $script:commands = [Collections.Generic.List[string]]::new()
        Add-FakeFile (Join-Path $TestDrive "$($script:folder)/$($script:inner)")
        $script:manifest = Get-Manifest -With @{ Probe = @{
                Kind = 'node'; Roots = @{ $script:root = 'playwright' }; Folder = $script:folder
                Before = @{ $script:root = @($script:before) }; Wrap = @{ $script:root = @($script:wrapper) }
            } }
        Mock Get-GateOutputDirectory { Join-Path $TestDrive 'output' }
        Mock Publish-GateLine { }
        Mock Invoke-ManifestCommand { $script:commands.Add("$Folder|$($Command -join ' ')"); $global:LASTEXITCODE = 0 }
        Mock Get-NodeProbeVerdict { [pscustomobject]@{ Code = 0; Line = "line-$(New-Guid)" } }
    }
    It 'must-name: the runner sees the file relative to the probe folder' {
        (Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:folder)/$($script:inner)::$($script:test)").RunnerFile | Should -Be $script:inner
    }
    It 'must-run: the root''s command before its probe runs first, then the probe through its root''s wrapper, both in the folder' {
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:folder)/$($script:inner)::$($script:test)"
        $folderPath = Join-Path $TestDrive $script:folder
        $script:commands[0] | Should -Be "$folderPath|$($script:before)"
        $script:commands[1] | Should -BeLike "$folderPath|$($script:wrapper) npx playwright test *--grep $($script:test)"
    }
    It 'must-block: a command before the probe that fails runs no probe' {
        Mock Invoke-ManifestCommand { $script:commands.Add("$Folder|$($Command -join ' ')"); $global:LASTEXITCODE = 1 }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:folder)/$($script:inner)::$($script:test)" | Should -Be 1
        $script:commands.Count | Should -Be 1
    }
}

Describe 'a node test-runner probe' {
    BeforeEach {
        $script:name = "module$([guid]::NewGuid().ToString('N'))"
        $script:file = "src/$($script:name)/$($script:name).test.ts"
        $script:test = "Test$([guid]::NewGuid().ToString('N'))"
        $script:report = Join-Path $TestDrive "report-$(New-Guid).tap"
        Add-FakeFile (Join-Path $TestDrive $script:file)
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = 'node'; Roots = @{ 'src/' = 'node' }; Compiled = @{ 'src/' = 'dist-test/' } } }
    }
    It 'must-run: node runs the compiled file the source maps to, filtered to the test, writing a TAP report' {
        $target = Get-ManifestProbeTarget -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:file)::$($script:test)"
        (Get-NodeProbeCommand -Target $target -Report $script:report) -join ' ' |
            Should -Be "node --test --test-reporter=tap --test-reporter-destination=$($script:report) --test-name-pattern=$($script:test) dist-test/$($script:name)/$($script:name).test.js"
    }
    It 'must-pass: one test passed, none failed or skipped, exit 0' {
        Add-FakeFile $script:report "# tests 1`n# pass 1`n# fail 0`n# skipped 0`n# todo 0"
        (Get-NodeProbeVerdict -Report $script:report -Runner 'node' -ExitCode 0 -Only 'a::b').Code | Should -Be 0
    }
    It 'must-block: a TAP report with no passed test' {
        $Tap = "# pass 0`n# fail 0"
        Add-FakeFile $script:report $Tap
        (Get-NodeProbeVerdict -Report $script:report -Runner 'node' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a TAP report with a failed test' {
        $Tap = "# pass 1`n# fail 1"
        Add-FakeFile $script:report $Tap
        (Get-NodeProbeVerdict -Report $script:report -Runner 'node' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a TAP report with a skipped test' {
        $Tap = "# pass 1`n# fail 0`n# skipped 1"
        Add-FakeFile $script:report $Tap
        (Get-NodeProbeVerdict -Report $script:report -Runner 'node' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a TAP report with two passed tests' {
        $Tap = "# pass 2`n# fail 0"
        Add-FakeFile $script:report $Tap
        (Get-NodeProbeVerdict -Report $script:report -Runner 'node' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
}

Describe 'a pytest probe' {
    BeforeEach {
        $script:report = Join-Path $TestDrive "report-$(New-Guid).xml"
        function Write-JunitFixture([int]$Tests, [int]$Failures, [int]$Errors, [int]$Skipped) {
            Add-FakeFile $script:report "<testsuites><testsuite tests=`"$Tests`" failures=`"$Failures`" errors=`"$Errors`" skipped=`"$Skipped`" /></testsuites>"
        }
    }
    It 'must-run: pytest runs the one test by its node id, without coverage, writing a JUnit report' {
        $file, $test = "tests/test_$([guid]::NewGuid().ToString('N')).py", "test_$([guid]::NewGuid().ToString('N'))"
        (Get-NodeProbeCommand -Target ([pscustomobject]@{ Runner = 'pytest'; RunnerFile = $file; Test = $test }) -Report $script:report) -join ' ' |
            Should -Be "python -m pytest $($file)::$test -q --no-cov --junitxml=$($script:report)"
    }
    It 'must-pass: one test passed, none failed, errored or skipped, exit 0' {
        Write-JunitFixture -Tests 1 -Failures 0 -Errors 0 -Skipped 0
        (Get-NodeProbeVerdict -Report $script:report -Runner 'pytest' -ExitCode 0 -Only 'a::b').Code | Should -Be 0
    }
    It 'must-block: a JUnit report with a skipped test' {
        $Tests = 1
        $Failures = 0
        $Errors = 0
        $Skipped = 1
        Write-JunitFixture -Tests $Tests -Failures $Failures -Errors $Errors -Skipped $Skipped
        (Get-NodeProbeVerdict -Report $script:report -Runner 'pytest' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a JUnit report with a failed test' {
        $Tests = 1
        $Failures = 1
        $Errors = 0
        $Skipped = 0
        Write-JunitFixture -Tests $Tests -Failures $Failures -Errors $Errors -Skipped $Skipped
        (Get-NodeProbeVerdict -Report $script:report -Runner 'pytest' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a JUnit report with an errored test' {
        $Tests = 1
        $Failures = 0
        $Errors = 1
        $Skipped = 0
        Write-JunitFixture -Tests $Tests -Failures $Failures -Errors $Errors -Skipped $Skipped
        (Get-NodeProbeVerdict -Report $script:report -Runner 'pytest' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a JUnit report with two passed tests' {
        $Tests = 2
        $Failures = 0
        $Errors = 0
        $Skipped = 0
        Write-JunitFixture -Tests $Tests -Failures $Failures -Errors $Errors -Skipped $Skipped
        (Get-NodeProbeVerdict -Report $script:report -Runner 'pytest' -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
}

Describe 'a mutation step' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:config = "stryker-$(New-Guid).json"
        $script:project = "github.com/owner/repo-$(New-Guid)"
        $script:reporter = "reporter$([guid]::NewGuid().ToString('N'))"
        Add-FakeFile (Join-Path $TestDrive $script:config) (@{ 'stryker-config' = @{ reporters = @($script:reporter, 'dashboard'); 'project-info' = @{ name = $script:project } } } | ConvertTo-Json -Depth 4)
        $script:folder = "folder-$(New-Guid)"
        $script:output = "output-$(New-Guid)"
        $script:commands = [Collections.Generic.List[string]]::new()
        function Get-MutationStep([bool]$Dashboard) { @{ Name = (Get-StepName); Inputs = @('*'); Mutation = @{ Folder = $script:folder; Config = $script:config; Output = $script:output; Dashboard = $Dashboard } } }
        Mock Invoke-ManifestCommand { $script:commands.Add("$Folder|$($Command -join ' ')"); $global:LASTEXITCODE = 0 }
        Mock Assert-StepExit { }
        Mock Stop-GateRun { }
        $script:strykerKey = $null
        Mock Get-GateVariable { throw "unexpected read of $Name" }
        Mock Get-GateVariable { $script:strykerKey } -ParameterFilter { $Name -eq 'STRYKER_DASHBOARD_API_KEY' }
        $script:gateManifestStrykerUploader = Join-Path $TestDrive "uploader-$(New-Guid).mjs"
    }
    AfterEach { $script:gateManifestStrykerUploader = $null }
    It 'must-run: a run with no dashboard runs Stryker on its config and output alone' {
        (Get-ManifestMutationCommand -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens) -join ' ' |
            Should -Be "dotnet stryker --config-file $(Join-Path $TestDrive $script:config) --output $(Join-Path $TestDrive $script:output)"
    }
    It 'must-run: a dashboard run versions the report by the Sonar branch and keeps every reporter but the dashboard' {
        (Get-ManifestMutationCommand -Step (Get-MutationStep -Dashboard $true) -Tokens $script:tokens) -join ' ' |
            Should -Be "dotnet stryker --config-file $(Join-Path $TestDrive $script:config) --output $(Join-Path $TestDrive $script:output) --version $($script:tokens.sonarBranch) --reporter $($script:reporter)"
    }
    It 'must-fail: a dashboard run with no API key stops the step and runs nothing' {
        $script:strykerKey = $null
        $step = Get-MutationStep -Dashboard $true
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State @{}
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name -and $detail -like '*STRYKER_DASHBOARD_API_KEY*' }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-run: a dashboard run runs Stryker in its folder, then uploads the report under the project and the Sonar branch' {
        $script:strykerKey = "key-$(New-Guid)"
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $true) -Tokens $script:tokens -State @{}
        $script:commands[0] | Should -BeLike "$(Join-Path $TestDrive $script:folder)|dotnet stryker *"
        $script:commands[1] | Should -Be "$($script:tokens.repo)|node $($script:gateManifestStrykerUploader) $(Join-Path $TestDrive $script:output)\reports\mutation-report.json $($script:project) $($script:tokens.sonarBranch)"
        Should -Invoke Assert-StepExit -Times 1 -Exactly
    }
    It 'must-fail: a dashboard run with no uploader named by the entry point stops the step and runs nothing' {
        $script:strykerKey = "key-$(New-Guid)"
        $script:gateManifestStrykerUploader = $null
        $step = Get-MutationStep -Dashboard $true
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State @{}
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $step.Name -and $detail -like '*uploader*' }
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-free: Stryker runs with the gate slot given back, so a peer''s gate runs beside the mutation run' {
        $script:strykerKey = $null
        Mock Invoke-SlotFreeStep { $script:commands.Add('slot-free'); & $Step }
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens -State @{}
        $script:commands[0] | Should -Be 'slot-free'
        $script:commands[1] | Should -BeLike "$(Join-Path $TestDrive $script:folder)|dotnet stryker *"
    }
    It 'control: a run with no dashboard uploads nothing' {
        $script:strykerKey = $null
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens -State @{}
        $script:commands.Count | Should -Be 1
        Should -Invoke Stop-GateRun -Times 0 -Exactly
    }
}

Describe 'Get-DotnetProbeVerdict' {
    BeforeEach {
        $script:trx = Join-Path $TestDrive "probe-$(New-Guid).trx"
        function Write-TrxFixture([int]$Executed, [int]$Failed) {
            Add-FakeFile $script:trx "<TestRun><ResultSummary><Counters executed=`"$Executed`" failed=`"$Failed`" /></ResultSummary></TestRun>"
        }
    }
    It 'must-pass: one executed test, none failed, exit 0' {
        Write-TrxFixture -Executed 1 -Failed 0
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode 0 -Only 'a::b').Code | Should -Be 0
    }
    It 'must-block: two executed tests' {
        $Failed = 0
        $ExitCode = 0
        $Executed = 2
        Write-TrxFixture -Executed $Executed -Failed $Failed
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: no executed test' {
        $Failed = 0
        $ExitCode = 0
        $Executed = 0
        Write-TrxFixture -Executed $Executed -Failed $Failed
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a failed test' {
        $Failed = 1
        $ExitCode = 0
        $Executed = 1
        Write-TrxFixture -Executed $Executed -Failed $Failed
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: a failing exit code' {
        $Failed = 0
        $ExitCode = 2
        $Executed = 1
        Write-TrxFixture -Executed $Executed -Failed $Failed
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode $ExitCode -Only 'a::b').Code | Should -Be 1
    }
    It 'must-block: no TRX written' {
        (Get-DotnetProbeVerdict -Trx $script:trx -ExitCode 0 -Only 'a::b').Code | Should -Be 1
    }
}

Describe 'Invoke-ManifestCommand' {
    It 'must-run: the command''s first word runs with the rest as its arguments in the folder named, its output passed on' {
        $script:folder, $script:argument, $line = "C:\w\folder-$(New-Guid)", "argument-$(New-Guid)", "line-$(New-Guid)"
        Mock Invoke-GateStreamedCommand { $line }
        $printed = Invoke-ManifestCommand -Command @('tool', $script:argument) -Folder $script:folder
        $printed | Should -Be $line
        Should -Invoke Invoke-GateStreamedCommand -Times 1 -Exactly -ParameterFilter { $Command -eq 'tool' -and "$Arguments" -eq $script:argument -and $WorkingDirectory -eq $script:folder }
    }
    It 'must-set: the command is handed the environment named, never the process''s' {
        $script:values = @{ "NAME_$([guid]::NewGuid().ToString('N'))" = "$(New-Guid)" }
        Mock Invoke-GateStreamedCommand { }
        Invoke-ManifestCommand -Command @('tool') -Folder 'C:\w' -Environment $script:values
        Should -Invoke Invoke-GateStreamedCommand -Times 1 -Exactly -ParameterFilter { [object]::ReferenceEquals($Environment, $script:values) }
    }
}

Describe 'Get-ManifestTokenTable' {
    It 'must-name: the repo, the output folder, the inspection cache, and the Sonar branch and project' {
        $script:output, $script:cache, $script:branch, $key = "output-$(New-Guid)", "cache-$(New-Guid)", "branch-$(New-Guid)", "key-$(New-Guid)"
        Mock Get-GateOutputDirectory { $script:output }
        Mock New-InspectCodeCache { $script:cache }
        Mock Get-SonarBranchName { $script:branch }
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Sonar = @{ ProjectKey = $key } }) -RepoPath $TestDrive
        ($tokens.repo, $tokens.output, $tokens.inspectCache, $tokens.sonarBranch, $tokens.sonarProject) |
            Should -Be @("$TestDrive", $script:output, $script:cache, $script:branch, $key)
    }
    It 'must-name: the workflow, and each top-level property of the settings file as a setting token' {
        $workflow, $leaf, $property, $value = "ci-$(New-Guid).yml", "settings-$(New-Guid).json", "property$([guid]::NewGuid().ToString('N'))", "value-$(New-Guid)"
        Add-FakeFile (Join-Path $TestDrive $leaf) (@{ $property = $value } | ConvertTo-Json)
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Workflow = $workflow; Settings = $leaf }) -RepoPath $TestDrive
        ($tokens.workflow, $tokens["setting:$property"]) | Should -Be @($workflow, $value)
    }
    It 'control: a manifest naming no settings file adds no setting token' {
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest) -RepoPath $TestDrive
        @($tokens.Keys | Where-Object { $_ -like 'setting:*' }) | Should -BeNullOrEmpty
    }
    It 'control: no token names a folder outside the repo and the gate output, so a manifest reaches no other checkout' {
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest) -RepoPath $TestDrive
        $tokens.ContainsKey('library') | Should -BeFalse
    }
}

Describe 'Register-ManifestStep' {
    BeforeEach {
        Mock Register-GateStep { }
        Mock Register-StepInput { }
        Mock Register-VolatileStep { }
    }
    It 'must-register: every step that is no delivery, with its inputs' {
        $script:registered, $delivery = (Get-RunStep), @{ Name = (Get-StepName); Delivery = $true }
        Register-ManifestStep -Manifest (Get-Manifest -Steps @($script:registered, $delivery))
        Should -Invoke Register-GateStep -Times 1 -Exactly -ParameterFilter { ($Name -join ',') -eq $script:registered.Name }
        Should -Invoke Register-StepInput -Times 1 -Exactly -ParameterFilter { $Step -eq $script:registered.Name -and ($Pattern -join ',') -eq '*' }
        Should -Invoke Register-VolatileStep -Times 0 -Exactly
    }
    It 'must-register: a volatile step as volatile' {
        $script:registered = Get-RunStep -With @{ Volatile = $true }
        Register-ManifestStep -Manifest (Get-Manifest -Steps @($script:registered))
        Should -Invoke Register-VolatileStep -Times 1 -Exactly -ParameterFilter { ($Name -join ',') -eq $script:registered.Name }
    }
}

Describe 'Invoke-ManifestGate' {
    BeforeEach {
        $script:exit = Get-Random -Minimum 2 -Maximum 99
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
        $script:build = Get-RunStep -With @{ Sonar = 'build' }
        $script:test = Get-RunStep -With @{ Needs = @($script:build.Name) }
        $script:issues = @{ Name = (Get-StepName); Sonar = 'issues'; Inputs = @('*') }
        $script:delivery = @{ Name = (Get-StepName); Delivery = $true }
        $script:manifest = Get-Manifest -Steps @($script:build, $script:test, $script:issues, $script:delivery) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }
    }
    It 'must-run: every step that is no delivery, in order, and returns the gate''s exit code' {
        Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive | Should -Be $script:exit
        $script:ran | Should -Be @($script:build.Name, $script:test.Name, $script:issues.Name)
        Should -Invoke Invoke-ManifestStepBody -Times 3 -Exactly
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
        $fast, $tool = (Get-RunStep -With @{ Tier = 'Fast' }), @{ Name = (Get-StepName); Tool = "tool-$(New-Guid)"; Inputs = @('*') }
        Mock Invoke-GateLibraryStep { $script:ran.Add('origin and dependency order') }
        Mock Complete-FastTier { $script:ran.Add('tier boundary') }
        Mock Invoke-GateCatalogStep { $script:ran.Add('catalogs') }
        $manifest = Get-Manifest -Steps @($script:build, $fast, $script:test, $tool, $script:issues) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }
        $null = Invoke-ManifestGate -Manifest $manifest -RepoPath $TestDrive
        $script:ran | Should -Be @('origin and dependency order', $fast.Name, $tool.Name, 'catalogs', 'tier boundary', $script:build.Name, $script:test.Name, $script:issues.Name)
        $script:always | Should -Be @($fast.Name, $tool.Name, $script:build.Name, $script:issues.Name)
    }
    It 'must-stop: a fast tier that ends the gate, catalogs included, runs no full-tier step' {
        $fast = Get-RunStep -With @{ Tier = 'Fast' }
        Mock Complete-FastTier { throw 'the fail-fast tier failed' }
        Mock Invoke-Gate { try { & $Body } catch { $null = $_ }; $script:exit }
        $manifest = Get-Manifest -Steps @($fast, $script:build, $script:test, $script:issues, $script:delivery) -With @{ Sonar = @{ ProjectKey = "key-$(New-Guid)" } }
        Mock Invoke-GateCatalogStep { $script:ran.Add('catalogs') }
        $null = Invoke-ManifestGate -Manifest $manifest -RepoPath $TestDrive
        $script:ran | Should -Be @($fast.Name, 'catalogs')
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:delivery.Name -and $verdict -eq 'NOT RUN' }
    }
    It 'must-report: a delivery step is a row that did not run' {
        $null = Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:delivery.Name -and $verdict -eq 'NOT RUN' }
    }
}

Describe 'Invoke-ManifestProbe' {
    BeforeEach {
        $script:project = "Project$([guid]::NewGuid().ToString('N'))"
        $script:class = "Class$([guid]::NewGuid().ToString('N'))"
        $script:test = "Test$([guid]::NewGuid().ToString('N'))"
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = 'dotnet'; Projects = @($script:project) } }
        $script:lines = [Collections.Generic.List[string]]::new()
        Add-FakeFile (Join-Path $TestDrive "$($script:project)\$($script:class).cs")
        Mock Get-GateOutputDirectory { Join-Path $TestDrive 'output' }
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Invoke-ManifestCommand { }
    }
    It 'must-run: the one test named, by its class, in its project, and returns the verdict''s code' {
        $script:code = Get-Random -Minimum 2 -Maximum 99
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = $script:code; Line = "line-$(New-Guid)" } }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)" | Should -Be $script:code
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            ($Command -join ' ') -like "dotnet test --project $($script:project) *--filter-query /`*/`*/$($script:class)/$($script:test) *"
        }
    }
    It 'must-run: a project''s own variables and the command its test runs through reach the probe' {
        $script:variable = "NAME_$([guid]::NewGuid().ToString('N'))"
        $script:value = "$(New-Guid)"
        $script:wrapper = "wrapper-$(New-Guid)"
        $script:manifest.Probe.Environment = @{ $script:project = @{ $script:variable = $script:value } }
        $script:manifest.Probe.Wrap = @{ $script:project = @($script:wrapper) }
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = 0; Line = "line-$(New-Guid)" } }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)"
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            ($Command -join ' ') -like "$($script:wrapper) dotnet test --project $($script:project) *" -and $Environment[$script:variable] -eq $script:value
        }
    }
    It 'control: variables and a wrapper named for another project reach no probe of this one' {
        $other = "Project$([guid]::NewGuid().ToString('N'))"
        $script:manifest.Probe.Environment = @{ $other = @{ "NAME_$([guid]::NewGuid().ToString('N'))" = "$(New-Guid)" } }
        $script:manifest.Probe.Wrap = @{ $other = @("wrapper-$(New-Guid)") }
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = 0; Line = "line-$(New-Guid)" } }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)"
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { ($Command -join ' ') -like 'dotnet test *' -and $null -eq $Environment }
    }
    It 'must-block: a name that is no test of a probe project runs nothing' {
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "Other/$($script:class).cs::$($script:test)" | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
        $script:lines[-1] | Should -BeLike 'PROBE: FAILED*'
    }
    It 'must-run: a catalog named by its path in the library runs that one rule over the probed repo, which is no library folder' {
        $script:folder = "Folder$([guid]::NewGuid().ToString('N'))"
        $script:catalog = Join-Path (Split-Path -Parent $PSScriptRoot) "$($script:folder)\Catalog$([guid]::NewGuid().ToString('N')).ps1"
        $script:rule = "$(Get-Random -Minimum 1 -Maximum 99)"
        Mock Get-GateCatalogScriptMap { [ordered]@{ 'Code-style catalog' = $script:catalog } }
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = 1 }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:folder)/$([IO.Path]::GetFileName($script:catalog))::$($script:rule)" | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            $Command[3] -eq $script:catalog -and ($Command -join ' ') -like "* -RepoPath $TestDrive *-Only $($script:rule)"
        }
    }
    It 'control: a catalog''s file name without its library folder is no catalog probe' {
        $script:catalog = Join-Path (Split-Path -Parent $PSScriptRoot) "Folder$([guid]::NewGuid().ToString('N'))\Catalog$([guid]::NewGuid().ToString('N')).ps1"
        Mock Get-GateCatalogScriptMap { [ordered]@{ 'Code-style catalog' = $script:catalog } }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$([IO.Path]::GetFileName($script:catalog))::$(Get-Random -Minimum 1 -Maximum 99)" | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'control: a test file that is no catalog script takes the probe kind of the manifest' {
        Mock Get-GateCatalogScriptMap { [ordered]@{ 'Code-style catalog' = (Join-Path $TestDrive "Catalog$([guid]::NewGuid().ToString('N')).ps1") } }
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = 0; Line = "line-$(New-Guid)" } }
        $null = Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)"
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter { ($Command -join ' ') -like 'dotnet test *' }
    }
    It 'must-block: a manifest with no probe runs nothing' {
        Invoke-ManifestProbe -Manifest (Get-Manifest) -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)" | Should -Be 1
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-block: a checkout behind origin fails the probe with the catch-up''s remedy before its test runs' {
        $script:remedy = "GATE: FAILED (Current with origin: $(New-Guid))"
        Mock Assert-OriginCatchUp { $script:remedy } -ParameterFilter { $repoPath -eq "$TestDrive" }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)" | Should -Be 1
        $script:lines[-1] | Should -Be "PROBE: FAILED ($($script:remedy))"
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-block: a lint finding in a probed test file of any runner fails the probe before its test runs' {
        $script:finding = "PROBE: FAILED (lint $(New-Guid))"
        Mock Get-ProbeLintFailure { $script:finding } -ParameterFilter { $file -eq (Join-Path $TestDrive "$($script:project)/$($script:class).cs") }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)" | Should -Be 1
        $script:lines | Should -Contain $script:finding
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
    It 'must-publish: the runner''s own lines reach the console and only the verdict''s code is returned' {
        $script:runnerLine = "runner-$(New-Guid)"
        Mock Invoke-ManifestCommand { $script:runnerLine }
        Mock Get-DotnetProbeVerdict { [pscustomobject]@{ Code = 0; Line = "line-$(New-Guid)" } }
        $returned = @(Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:project)/$($script:class).cs::$($script:test)")
        $returned | Should -Be @(0)
        $script:lines | Should -Contain $script:runnerLine
    }
}

Describe 'Get-ManifestPesterCommand' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:paths = @("a-$(New-Guid)/*", "b-$(New-Guid)/*")
        $script:throttle = Get-Random -Minimum 2 -Maximum 9
    }
    It 'must-run: a full run hands the step runner its repo, paths and throttle' {
        (Get-ManifestPesterCommand -Pester @{ Paths = $script:paths } -Tokens $script:tokens -Throttle $script:throttle) -join ' ' |
            Should -BeLike "pwsh -NoProfile -File *Invoke-PesterStep.ps1 -RepoPath $($script:tokens.repo) -Paths $($script:paths -join ',') -Throttle $($script:throttle)"
    }
    It 'must-hold: a step whose Parallel is false tells the step runner to run its files one at a time' {
        (Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Parallel = $false } -Tokens $script:tokens -Throttle $script:throttle) |
            Should -Contain '-Sequential'
    }
    It 'control: a step whose Parallel is true runs its files in parallel' {
        (Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Parallel = $true } -Tokens $script:tokens -Throttle $script:throttle) |
            Should -Not -Contain '-Sequential'
    }
    It 'must-name: a step with coverage hands the step runner its sources and its own report, under the repo' {
        $report = "coverage-$(New-Guid).xml"
        $command = @(Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Coverage = @('*.ps1'); Report = $report } -Tokens $script:tokens -Throttle $script:throttle)
        @($command[[array]::IndexOf($command, '-Coverage') + 1], $command[[array]::IndexOf($command, '-Report') + 1]) | Should -Be @('*.ps1', (Join-Path $script:tokens.repo $report))
    }
}

Describe 'a Pester probe' {
    BeforeEach {
        $script:root = "root$([guid]::NewGuid().ToString('N'))/"
        $script:file = "$($script:root)Widget$([guid]::NewGuid().ToString('N')).Tests.ps1"
        $script:test = "Test$([guid]::NewGuid().ToString('N'))"
        Add-FakeFile (Join-Path $TestDrive $script:file)
        $script:manifest = Get-Manifest -With @{ Probe = @{ Kind = 'pester'; Roots = @{ $script:root = 'pester' } } }
        $script:lines = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Get-GateDependency { [pscustomobject]@{ name = 'PSScriptAnalyzer'; version = "1.$(Get-Random -Maximum 99).0" } }
    }
    It 'must-run: the Pester step runner on the one file and test, publishing its lines and returning 0 when it passes' {
        $script:runnerLine = "runner-$(New-Guid)"
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = 0; $script:runnerLine }
        $returned = @(Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:file)::$($script:test)")
        $returned | Should -Be @(0)
        $script:lines | Should -Contain $script:runnerLine
        Should -Invoke Invoke-ManifestCommand -Times 1 -Exactly -ParameterFilter {
            $Command[3] -like '*Invoke-PesterStep.ps1' -and ($Command -join ' ') -like "* -Only $($script:test) -OnlyFile $($script:file)"
        }
    }
    It 'must-fail: a runner that exits non-zero fails the probe' {
        Mock Invoke-ManifestCommand { $global:LASTEXITCODE = 1 }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:file)::$($script:test)" | Should -Be 1
        $script:lines[-1] | Should -BeLike 'PROBE: FAILED*'
    }
    It 'must-block: a lint finding in the probed file fails the probe before its test runs' {
        $script:finding = "PROBE: FAILED (lint $(New-Guid))"
        Mock Get-ProbeLintFailure { $script:finding }
        Mock Invoke-ManifestCommand { }
        Invoke-ManifestProbe -Manifest $script:manifest -RepoPath $TestDrive -Only "$($script:file)::$($script:test)" | Should -Be 1
        $script:lines | Should -Contain $script:finding
        Should -Invoke Invoke-ManifestCommand -Times 0 -Exactly
    }
}
