#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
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
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Stop-GateRun { throw $detail }
        $script:step = Get-LowercaseToken
    }
    AfterEach { $global:LASTEXITCODE = 0 }

    It 'records a command that exited 0 as passed' {
        $global:LASTEXITCODE = 0
        Assert-StepExit $script:step
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $verdict -eq $script:gatePassVerdict }
    }
    It 'control: the command returns nothing, so no caller can read a result from it' {
        $global:LASTEXITCODE = 0
        Assert-StepExit $script:step | Should -BeNullOrEmpty
    }
    It 'stops on a nonzero exit, naming it' {
        $code = Get-GeneratedNumber
        $global:LASTEXITCODE = $code
        { Assert-StepExit $script:step } | Should -Throw ($script:commandExited -f $code)
    }
    It 'records the module that defines it, so an edit to that file reruns the steps that called it' {
        $global:LASTEXITCODE = 0
        Assert-StepExit $script:step
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq (Split-Path -Leaf (Get-Command Assert-StepExit).ScriptBlock.File) }
    }
    It 'stops on a command that never ran' {
        $global:LASTEXITCODE = $null
        { Assert-StepExit $script:step } | Should -Throw $script:commandNeverRan
    }
}
