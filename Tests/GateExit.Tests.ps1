#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateExit.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
}

Describe 'Assert-StepExit' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Stop-GateRun { throw "stopped: $detail" }
    }
    AfterEach { $global:LASTEXITCODE = 0 }

    It 'records a command that exited 0 as passed' {
        $global:LASTEXITCODE = 0
        Assert-StepExit 'Build'
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq 'Build' -and $verdict -eq 'PASS' }
    }
    It 'control: the command returns nothing, so no caller can read a result from it' {
        $global:LASTEXITCODE = 0
        Assert-StepExit 'Build' | Should -BeNullOrEmpty
    }
    It 'stops on a nonzero exit, naming it' {
        $global:LASTEXITCODE = 3
        { Assert-StepExit 'Build' } | Should -Throw 'stopped: exit 3'
    }
    It 'records its own module, so an edit to GateExit.ps1 reruns the steps that called it' {
        $global:LASTEXITCODE = 0
        Assert-StepExit 'Build'
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq 'GateExit.ps1' }
    }
    It 'stops on a command that never ran' {
        $global:LASTEXITCODE = $null
        { Assert-StepExit 'Build' } | Should -Throw 'stopped: command never ran'
    }
}
