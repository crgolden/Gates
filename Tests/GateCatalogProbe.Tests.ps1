#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCatalog.ps1')
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGitWithError { throw [InvalidOperationException]::new() }
    Mock Copy-GateFile { throw [InvalidOperationException]::new() }
    Mock Move-GateFile { throw [InvalidOperationException]::new() }
    Mock Move-GateFileOver { throw [InvalidOperationException]::new() }
    Mock Read-GateCsv { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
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
    $script:gateCatalogToolFiles = [ordered]@{}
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
        $script:forwarded = [Collections.Generic.List[string]]::new()
        Mock Invoke-OriginFastForward { $script:order.Add($script:fastForward); $script:forwarded.Add($repoPath) }
        Mock Get-GateManifest { $script:order.Add($script:manifestRead); @{} }
    }

    It 'catches the checkout up to origin before it fingerprints the tree' {
        Initialize-GateState -repo $script:repo -repoPath $script:repoPath -directory $TestDrive -ProbeStep $script:probedStep -Only $script:test
        $script:forwarded | Should -Be $script:repoPath
        $script:order | Should -Be @($script:fastForward, $script:manifestRead)
    }
    It 'takes no gate slot' {
        Mock Enter-GateSlotForGate { }
        Initialize-GateState -repo $script:repo -repoPath $script:repoPath -directory $TestDrive -ProbeStep $script:probedStep -Only $script:test
        Should -Not -Invoke Enter-GateSlotForGate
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
        $script:ran = [Collections.Generic.List[string]]::new()
        Mock Invoke-OriginCurrencyStep { $script:ran.Add($script:gateOriginStep) }
        Mock Invoke-DependencyOrderStep { $script:ran.Add($script:gateDependencyOrderStep) }
    }

    It 'checks origin in a probe that names another step' {
        $script:gateProbeSteps = @($script:probedStep)
        Invoke-GateLibraryStep
        $script:ran | Should -Be $script:gateOriginStep
    }
    It 'runs no dependency step in a probe that does not name it' {
        $script:gateProbeSteps = @($script:probedStep)
        Invoke-GateLibraryStep
        Should -Not -Invoke Invoke-DependencyOrderStep
    }
    It 'runs both on a full gate' {
        $script:gateProbeSteps = $null
        Invoke-GateLibraryStep
        $script:ran | Should -Be @($script:gateOriginStep, $script:gateDependencyOrderStep)
    }
}
