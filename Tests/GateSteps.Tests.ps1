#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
}

Describe 'Register-GateStep' {
    BeforeEach { $script:gateDeclaredSteps = @() }

    It 'must-block: a step registered twice fails, naming it' {
        $step = Get-LowercaseToken
        Register-GateStep @($step)
        { Register-GateStep @($step) } | Should -Throw ($script:gateStepRegisteredTwice -f $step)
    }
    It 'control: distinct steps from the pipeline register in order' {
        $first, $second = (Get-LowercaseToken), (Get-LowercaseToken)
        $first, $second | Register-GateStep
        $script:gateDeclaredSteps | Should -Be @($first, $second)
    }
}

Describe 'Get-StepInputPattern' {
    BeforeEach {
        $script:gateStepInputs = @{}
        $script:folderGlob = "$(Get-LowercaseToken)/*"
        $script:carryFile = "$(Get-LowercaseToken)/$(Get-LowercaseToken)"
        $script:shortStep = Get-UppercaseToken
        $script:longStep = "$script:shortStep $(Get-LowercaseToken)"
    }

    It 'takes the patterns of the longest registered prefix' {
        Register-StepInput $script:shortStep @($script:folderGlob); Register-StepInput $script:longStep @($script:carryFile)
        Get-StepInputPattern -Name "$script:longStep $(Get-LowercaseToken)" | Should -Be @($script:carryFile)
    }
    It 'falls back to the shorter prefix' {
        Register-StepInput $script:shortStep @($script:folderGlob); Register-StepInput $script:longStep @($script:carryFile)
        Get-StepInputPattern -Name "$script:shortStep $(Get-LowercaseToken)" | Should -Be @($script:folderGlob)
    }
    It 'owes every file for a step with no declared inputs' {
        Get-StepInputPattern -Name (Get-UppercaseToken) | Should -Be @('*')
    }
    It 'matches a prefix only from the start of the name' {
        $inner = Get-LowercaseToken
        Register-StepInput $inner @($script:carryFile)
        Get-StepInputPattern -Name "$script:shortStep $inner $(Get-LowercaseToken)" | Should -Be @('*')
    }
}

Describe 'Test-VolatileStep and Test-ProbedStep' {
    BeforeEach {
        $script:prefix = Get-UppercaseToken
    }
    It 'reads a step under a registered volatile prefix as volatile' {
        Register-VolatileStep -Name @($script:prefix)
        Test-VolatileStep "$script:prefix $(Get-LowercaseToken)" | Should -BeTrue
        Test-VolatileStep (Get-LowercaseToken) | Should -BeFalse
    }
    It 'reads a probed step by prefix' {
        $script:gateProbeSteps = @($script:prefix)
        Test-ProbedStep "$script:prefix $(Get-LowercaseToken)" | Should -BeTrue
        Test-ProbedStep (Get-LowercaseToken) | Should -BeFalse
    }
    It 'reads no step as probed outside a probe' {
        $script:gateProbeSteps = $null
        Test-ProbedStep "$script:prefix $(Get-LowercaseToken)" | Should -BeFalse
    }
}
