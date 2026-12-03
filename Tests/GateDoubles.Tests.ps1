#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\gate\DoubleContract.ps1')
    function Write-DoubleScript([string]$Name, [string]$Body) {
        $path = Join-Path $TestDrive $Name
        Set-Content -LiteralPath $path -Value $Body
        $path
    }
    $script:function = 'Save-' + [guid]::NewGuid().ToString('N')
    $script:real = Write-DoubleScript 'GateFixture.ps1' "function $($script:function)([string]`$step, [string]`$verdict, [string]`$detail) { }"
}

Describe 'The gate doubles contract' {
    It 'control: a stand-in taking the real function''s parameters, in order, passes and is counted' {
        $double = Write-DoubleScript 'gate-matching-double.ps1' "function $($script:function)([string]`$step, [string]`$verdict, [string]`$detail) { }"
        $result = Get-ContractReport @($script:real) @($double)
        $result.Problems | Should -BeNullOrEmpty
        $result.Checked | Should -Be 1
    }
    It 'names a double with one parameter renamed' {
        $double = Write-DoubleScript 'gate-planted-double.ps1' "function $($script:function)([string]`$step, [string]`$verdict) { }"
        $result = Get-ContractReport @($script:real) @($double)
        $result.Problems.Count | Should -Be 1
        $result.Problems[0] | Should -BeLike "*$($script:function)(step,verdict)*"
    }
    It 'names a double with its parameters reordered' {
        $double = Write-DoubleScript 'gate-reordered-double.ps1' "function $($script:function)([string]`$verdict, [string]`$step, [string]`$detail) { }"
        (Get-ContractReport @($script:real) @($double)).Problems.Count | Should -Be 1
    }
    It 'must-check: a stub a suite defines inside its BeforeAll block is checked' {
        $double = Write-DoubleScript 'Nested.Tests.ps1' "BeforeAll { function $($script:function)([string]`$step, [string]`$verdict) { } }"
        (Get-ContractReport @($script:real) @($double)).Problems.Count | Should -Be 1
    }
    It 'control: a stand-in for no real function is not checked' {
        $double = Write-DoubleScript 'gate-other-double.ps1' "function Get-$([guid]::NewGuid().ToString('N'))([string]`$x) { }"
        (Get-ContractReport @($script:real) @($double)).Checked | Should -Be 0
    }
    It 'reads no suite or support script as a real module' {
        Select-GateModule @('C:\x\GateRun.ps1', 'C:\x\Tests\GateRun.Tests.ps1', 'C:\x\gate-run-support.ps1') | Should -Be @('C:\x\GateRun.ps1')
    }
    It 'must-take: every Pester suite as a stand-in, since its stubs stand in for library functions' {
        Select-GateStandIn @('C:\x\GateRun.ps1', 'C:\x\Tests\GateRun.Tests.ps1', 'C:\x\integration\GateSlot.Tests.ps1', 'C:\x\gate-run-support.ps1') | Should -Be @('C:\x\Tests\GateRun.Tests.ps1', 'C:\x\integration\GateSlot.Tests.ps1')
    }
}
