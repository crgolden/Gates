#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
    Mock Copy-GateFile { throw [InvalidOperationException]::new() }
    Mock Move-GateFile { throw [InvalidOperationException]::new() }
    Mock Move-GateFileOver { throw [InvalidOperationException]::new() }
    Mock Read-GateCsv { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Read-GateSharedText { throw [InvalidOperationException]::new() }
    Mock Remove-GateFile { throw [InvalidOperationException]::new() }
    Mock Remove-GateTree { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Write-GateFileLine { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    function Invoke-OriginFastForward([string]$repoPath) { }
    function Invoke-OriginCurrencyStep { }
    function Invoke-DependencyOrderStep { }
    function Get-DefaultGateStateDirectory([string]$repoPath) { $TestDrive }
    function Get-CleanRepoRefusal([string]$repoPath) { $null }
    function Get-GateManifest([string]$repoPath) { @{} }
    function Get-GateToolManifest { @{} }
    function Assert-StepInputsDeclared { }
    function Enter-GateSlotForGate([string]$Repo, [string]$Verdict) { }
    function Enter-SessionProbeLock([string]$SessionId) { }
    function Test-StepCarried([string]$name) { $true }
    function Test-ProbedStep([string]$name) { $name -cin @($script:gateProbeSteps) }
    function Test-ProbeStepSkipped([string]$name) { -not (Test-ProbedStep $name) }
    function Enter-AlwaysStep([string]$name) { }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Get-GateOutputDirectory([string]$repo) { $TestDrive }
    function Get-GateCatalogScriptMap {
        [ordered]@{ (Get-LowercaseToken) = $TestDrive; (Get-LowercaseToken) = $TestDrive }
    }
}

Describe 'Initialize-GateState in a probe' {
    BeforeEach {
        $script:gateProbeSteps = $null
        $script:gateOriginStep, $script:gateDependencyOrderStep = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:probedStep = Get-LowercaseToken
        $script:gateDeclaredSteps = @((Get-LowercaseToken), $script:probedStep)
        $script:repo, $script:test = (Get-UppercaseToken), (Get-LowercaseToken)
        $script:repoPath = Join-Path $TestDrive $script:repo
        $script:fastForward, $script:manifestRead = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:order = [Collections.Generic.List[string]]::new()
        Mock Test-GatePath { $true }
        Mock New-GateDirectory { }
        Mock Publish-GateLine { }
        Mock Invoke-OriginFastForward { $script:order.Add($script:fastForward) }
        Mock Get-GateManifest { $script:order.Add($script:manifestRead); @{} }
    }

    It 'catches the checkout up to origin before it fingerprints the tree' {
        Initialize-GateState -repo $script:repo -repoPath $script:repoPath -directory $TestDrive -ProbeStep $script:probedStep -Only $script:test
        Should -Invoke Invoke-OriginFastForward -Times 1 -ParameterFilter { $repoPath -eq $script:repoPath }
        $script:order | Should -Be @($script:fastForward, $script:manifestRead)
    }
    It 'takes no gate slot' {
        Mock Enter-GateSlotForGate { }
        Initialize-GateState -repo $script:repo -repoPath $script:repoPath -directory $TestDrive -ProbeStep $script:probedStep -Only $script:test
        Should -Invoke Enter-GateSlotForGate -Times 0
    }
}

Describe 'Invoke-GateLibraryStep in a probe' {
    BeforeEach {
        $script:gateLibraryRoot = $TestDrive
        $script:gateRepoName = Get-UppercaseToken
        $script:gateRepoPath = Join-Path $TestDrive $script:gateRepoName
        $script:gateOriginStep, $script:gateDependencyOrderStep = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:probedStep = Get-LowercaseToken
        $script:gateDeclaredSteps = @($script:probedStep)
        $script:gateCarryDecisions = @{}
        Mock Invoke-OriginCurrencyStep { }
        Mock Invoke-DependencyOrderStep { }
    }

    It 'checks origin in a probe that names another step' {
        $script:gateProbeSteps = @($script:probedStep)
        Invoke-GateLibraryStep
        Should -Invoke Invoke-OriginCurrencyStep -Times 1
    }
    It 'runs no dependency step in a probe that does not name it' {
        $script:gateProbeSteps = @($script:probedStep)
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
