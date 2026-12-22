#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateExit.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
}

Describe 'Assert-StepExit' {
    BeforeAll {
        Mock Use-GateModule { $script:modules.Add($module) }
        Mock Write-Row { $script:rows.Add("$name $verdict") }
        Mock Stop-GateRun { throw $detail }
    }
    BeforeEach {
        $script:modules = [Collections.Generic.List[string]]::new()
        $script:rows = [Collections.Generic.List[string]]::new()
        $script:step = Get-LowercaseToken
    }
    AfterEach { $global:LASTEXITCODE = $script:commandSucceeded }

    It 'records a command that exited 0 as passed' {
        $global:LASTEXITCODE = $script:commandSucceeded
        Assert-StepExit $script:step
        $script:rows | Should -Be "$($script:step) $($script:gatePassVerdict)"
    }
    It 'control: the command returns nothing, so no caller can read a result from it' {
        $global:LASTEXITCODE = $script:commandSucceeded
        Assert-StepExit $script:step | Should -BeNullOrEmpty
    }
    It 'stops on a nonzero exit, naming it' {
        $code = Get-GeneratedNumber
        $global:LASTEXITCODE = $code
        { Assert-StepExit $script:step } | Should -Throw ($script:commandExited -f $code)
    }
    It 'records the module that defines it, so an edit to that file reruns the steps that called it' {
        $global:LASTEXITCODE = $script:commandSucceeded
        Assert-StepExit $script:step
        $script:modules | Should -Be (Split-Path -Leaf ${function:Assert-StepExit}.File)
    }
    It 'stops on a command that never ran' {
        $global:LASTEXITCODE = $null
        { Assert-StepExit $script:step } | Should -Throw $script:commandNeverRan
    }
}
