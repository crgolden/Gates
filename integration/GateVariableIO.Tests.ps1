#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
}

Describe 'Get-GateVariableTable' {
    It 'must-read: every variable of this process''s environment, a variable just set included' {
        $name, $value = "$(Get-UppercaseToken)$(Get-HexToken)", (Get-LowercaseToken)
        Set-GateVariable -Name $name -Value $value
        try { (Get-GateVariableTable)[$name] | Should -BeExactly $value }
        finally { Set-GateVariable -Name $name -Value $null }
    }
}
