#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
}

Describe 'GateRow' {
    It 'renders as the gate table line, with the step seconds when it has them' {
        $name, $verdict, $detail, $seconds = (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        "$([GateRow]::new($name, $verdict, $detail, $seconds))" | Should -BeExactly ($script:gateRowFormat -f $name, $verdict, $detail, ($script:gateRowTimingFormat -f $seconds))
    }
    It 'control: a row with no seconds renders with no timing' {
        $name, $verdict, $detail = (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken)
        "$([GateRow]::new($name, $verdict, $detail, $null))" | Should -BeExactly ($script:gateRowFormat -f $name, $verdict, $detail, $null)
    }
}

Describe 'Exit-GateFailure' {
    It 'publishes the failure line and stops the run with it' {
        $script:published = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { $script:published.Add($Text) }
        $text = Get-LowercaseToken
        { Exit-GateFailure -Text $text } | Should -Throw -ExpectedMessage $text
        $script:published | Should -Be $text
    }
}
