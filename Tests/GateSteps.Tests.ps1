#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
}

Describe 'Register-GateStep' {
    BeforeEach { $script:gateDeclaredSteps = @() }

    It 'must-block: a step registered twice fails, naming it' {
        $step = [guid]::NewGuid().ToString('N')
        Register-GateStep @($step)
        { Register-GateStep @($step) } | Should -Throw "*'$step' is already registered*"
    }
    It 'control: distinct steps from the pipeline register in order' {
        $first, $second = [guid]::NewGuid().ToString('N'), [guid]::NewGuid().ToString('N')
        $first, $second | Register-GateStep
        $script:gateDeclaredSteps | Should -Be @($first, $second)
    }
}

Describe 'Get-StepInputPattern' {
    BeforeEach {
        $script:gateStepInputs = @{}
        $script:folderGlob = "$([guid]::NewGuid().ToString('N'))/*"
        $script:carryFile = "$([guid]::NewGuid().ToString('N'))/$([guid]::NewGuid().ToString('N')).ps1"
    }

    It 'takes the patterns of the longest registered prefix' {
        Register-StepInput 'Gate' @($script:folderGlob); Register-StepInput 'Gate carry' @($script:carryFile)
        Get-StepInputPattern -Name 'Gate carry harness' | Should -Be @($script:carryFile)
    }
    It 'falls back to the shorter prefix' {
        Register-StepInput 'Gate' @($script:folderGlob); Register-StepInput 'Gate carry' @($script:carryFile)
        Get-StepInputPattern -Name 'Gate run harness' | Should -Be @($script:folderGlob)
    }
    It 'owes every file for a step with no declared inputs' {
        Get-StepInputPattern -Name 'Unknown step' | Should -Be @('*')
    }
    It 'matches a prefix only from the start of the name' {
        Register-StepInput 'carry' @('x')
        Get-StepInputPattern -Name 'Gate carry harness' | Should -Be @('*')
    }
}

Describe 'Test-VolatileStep and Test-ProbedStep' {
    It 'reads a step under a registered volatile prefix as volatile' {
        Register-VolatileStep -Name @('E2E')
        Test-VolatileStep 'E2E tests' | Should -BeTrue
        Test-VolatileStep 'Unit tests' | Should -BeFalse
    }
    It 'reads a probed step by prefix' {
        $script:gateProbeSteps = @('Gate Pester')
        Test-ProbedStep 'Gate Pester unit tests' | Should -BeTrue
        Test-ProbedStep 'Gate run harness' | Should -BeFalse
    }
    It 'reads no step as probed outside a probe' {
        $script:gateProbeSteps = $null
        Test-ProbedStep 'Gate Pester unit tests' | Should -BeFalse
    }
}
