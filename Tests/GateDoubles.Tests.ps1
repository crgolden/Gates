#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\gate\DoubleContract.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Write-DoubleScript([string]$Body) {
        $path = Join-Path $TestDrive (Get-LowercaseToken)
        Set-Content -LiteralPath $path -Value $Body
        $path
    }
    function Get-FunctionSource([string]$Name, [string[]]$Parameter) {
        $list = @($Parameter | ForEach-Object { "`$$_" }) -join ', '
        @"
function $Name($list) { }
"@
    }
    $script:function = Get-LowercaseToken
    $script:parameters = @((Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
    $script:real = Write-DoubleScript (Get-FunctionSource $script:function $script:parameters)
}

Describe 'The gate doubles contract' {
    It 'control: a stand-in taking the real function''s parameters, in order, passes and is counted' {
        $double = Write-DoubleScript (Get-FunctionSource $script:function $script:parameters)
        $result = Get-ContractReport @($script:real) @($double)
        $result.Problems | Should -BeNullOrEmpty
        $result.Checked | Should -Be 1
    }
    It 'names a double with one parameter dropped' {
        $kept = $script:parameters | Select-Object -SkipLast 1
        $double = Write-DoubleScript (Get-FunctionSource $script:function $kept)
        $expected = $script:doubleContractProblem -f (Split-Path -Leaf $double), $script:function, ($kept -join $script:doubleParameterJoin), (Split-Path -Leaf $script:real), ($script:parameters -join $script:doubleParameterJoin)
        (Get-ContractReport @($script:real) @($double)).Problems | Should -Be @($expected)
    }
    It 'names a double with its parameters reordered' {
        $reordered = @($script:parameters)
        [array]::Reverse($reordered)
        $double = Write-DoubleScript (Get-FunctionSource $script:function $reordered)
        (Get-ContractReport @($script:real) @($double)).Problems | Should -HaveCount 1
    }
    It 'must-check: a stub a suite defines inside its BeforeAll block is checked' {
        $stub = Get-FunctionSource $script:function ($script:parameters | Select-Object -SkipLast 1)
        $double = Write-DoubleScript @"
BeforeAll {
$stub
}
"@
        (Get-ContractReport @($script:real) @($double)).Problems | Should -HaveCount 1
    }
    It 'control: a stand-in for no real function is not checked' {
        $double = Write-DoubleScript (Get-FunctionSource (Get-LowercaseToken) @(Get-LowercaseToken))
        (Get-ContractReport @($script:real) @($double)).Checked | Should -Be 0
    }
    It 'reads no suite or support script as a real module' {
        $root = Get-LowercaseToken
        $module = Join-Path $root "$script:gateModulePrefix$(Get-UppercaseToken)$script:gateModuleSuffix"
        $suite = Join-Path $root "$(Get-LowercaseToken)$script:standInSuffix"
        $support = Join-Path $root "$(Get-LowercaseToken)$script:gateModuleSuffix"
        Select-GateModule @($module, $suite, $support) | Should -Be @($module)
    }
    It 'must-take: every Pester suite as a stand-in, since its stubs stand in for library functions' {
        $root = Get-LowercaseToken
        $module = Join-Path $root "$script:gateModulePrefix$(Get-UppercaseToken)$script:gateModuleSuffix"
        $suite = Join-Path $root "$(Get-LowercaseToken)$script:standInSuffix"
        $nested = Join-Path (Join-Path $root (Get-LowercaseToken)) "$(Get-LowercaseToken)$script:standInSuffix"
        $support = Join-Path $root "$(Get-LowercaseToken)$script:gateModuleSuffix"
        Select-GateStandIn @($module, $suite, $nested, $support) | Should -Be @($suite, $nested)
    }
}
