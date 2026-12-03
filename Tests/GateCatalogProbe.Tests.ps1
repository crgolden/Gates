#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
    Mock Copy-GateFile { throw 'Copy-GateFile is an adapter, which a unit test replaces' }
    Mock Move-GateFile { throw 'Move-GateFile is an adapter, which a unit test replaces' }
    Mock Read-GateCsv { throw 'Read-GateCsv is an adapter, which a unit test replaces' }
    Mock Read-GateFileText { throw 'Read-GateFileText is an adapter, which a unit test replaces' }
    Mock Remove-GateFile { throw 'Remove-GateFile is an adapter, which a unit test replaces' }
    Mock Remove-GateTree { throw 'Remove-GateTree is an adapter, which a unit test replaces' }
    Mock Test-GateFile { throw 'Test-GateFile is an adapter, which a unit test replaces' }
    Mock Write-GateFileLine { throw 'Write-GateFileLine is an adapter, which a unit test replaces' }
    Mock Write-GateFileText { throw 'Write-GateFileText is an adapter, which a unit test replaces' }
    function Invoke-OriginFastForward([string]$repoPath) { }
    function Invoke-OriginCurrencyStep { }
    function Invoke-DependencyOrderStep { }
    function Get-DefaultGateStateDirectory([string]$repoPath) { 'C:\state' }
    function Get-CleanRepoRefusal([string]$repoPath) { $null }
    function Get-GateManifest([string]$repoPath) { @{} }
    function Get-GateToolManifest { @{} }
    function Get-ProbeVerdictsFile([string]$repo, [string]$directory) { 'C:\state\probe.json' }
    function Assert-StepInputsDeclared { }
    function Enter-GateSlotForGate([string]$Repo, [string]$Verdict = 'GATE: FAILED') { }
    function Enter-SessionProbeLock([string]$SessionId) { }
    function Test-StepCarried([string]$name) { $true }
    function Test-ProbedStep([string]$name) { $name -cin @($script:gateProbeSteps) }
    function Test-ProbeStepSkipped([string]$name) { -not (Test-ProbedStep $name) }
    function Get-StepCarryDecision([string]$name) { [ordered]@{ decision = 'carried' } }
    function Enter-AlwaysStep([string]$name) { }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Get-GateOutputDirectory([string]$repo) { $TestDrive }
    function Get-GateCatalogScriptMap {
        [ordered]@{ 'Code-style catalog' = 'C:\w\library\CodeStyle\Get-CodeStyleCatalog.ps1'; 'Comment catalog' = 'C:\w\library\CommentAudit\Get-CommentCatalog.ps1' }
    }
}

Describe 'Initialize-GateState in a probe' {
    BeforeEach {
        $script:gateProbeSteps = $null
        $script:gateOriginStep = 'Current with origin'
        $script:gateDependencyOrderStep = 'Dependency order'
        $script:gateDeclaredSteps = @('Build', 'Unit tests')
        $script:order = [Collections.Generic.List[string]]::new()
        Mock Test-GatePath { $Path -like '*.git' }
        Mock New-GateDirectory { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Invoke-OriginFastForward { $script:order.Add('fast-forward') }
        Mock Get-GateManifest { $script:order.Add('manifest'); @{} }
    }

    It 'catches the checkout up to origin before it fingerprints the tree' {
        Initialize-GateState -repo 'App' -repoPath 'C:\w\App' -directory 'C:\state' -ProbeStep 'Unit tests' -Only 'the-test'
        Should -Invoke Invoke-OriginFastForward -Times 1 -ParameterFilter { $repoPath -eq 'C:\w\App' }
        $script:order | Should -Be @('fast-forward', 'manifest')
    }
    It 'takes no gate slot' {
        Mock Enter-GateSlotForGate { }
        Initialize-GateState -repo 'App' -repoPath 'C:\w\App' -directory 'C:\state' -ProbeStep 'Unit tests' -Only 'the-test'
        Should -Invoke Enter-GateSlotForGate -Times 0
    }
}

Describe 'Invoke-GateLibraryStep in a probe' {
    BeforeEach {
        $script:gateLibraryRoot = 'C:\w\library'
        $script:gateRepoPath = 'C:\w\App'
        $script:gateRepoName = 'App'
        $script:gateOriginStep = 'Current with origin'
        $script:gateDependencyOrderStep = 'Dependency order'
        $script:gateDeclaredSteps = @('Unit tests')
        $script:gateCarryDecisions = @{}
        Mock Invoke-OriginCurrencyStep { }
        Mock Invoke-DependencyOrderStep { }
    }

    It 'checks origin in a probe that names another step' {
        $script:gateProbeSteps = @('Unit tests')
        Invoke-GateLibraryStep
        Should -Invoke Invoke-OriginCurrencyStep -Times 1
    }
    It 'runs no dependency step in a probe that does not name it' {
        $script:gateProbeSteps = @('Unit tests')
        Invoke-GateLibraryStep
        Should -Invoke Invoke-DependencyOrderStep -Times 0
    }
    It 'runs both on a full gate' {
        $script:gateProbeSteps = $null
        Invoke-GateLibraryStep
        Should -Invoke Invoke-OriginCurrencyStep -Times 1
        Should -Invoke Invoke-DependencyOrderStep -Times 1
    }
}
