#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\gate\DoubleContract.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function ConvertTo-DoubleSource([string]$Body) {
        [ordered]@{ (Join-Path (Get-LowercaseToken) (Get-LowercaseToken)) = $Body }
    }
    function Get-SourceName([Collections.IDictionary]$Source) {
        $name, $null = @($Source.Keys)
        $name
    }
    function Get-FunctionSource([string]$Name, [string[]]$Parameter) {
        $list = @($Parameter | ForEach-Object { "`$$_" }) -join ', '
        @"
function $Name($list) { }
"@
    }
    $script:function = Get-LowercaseToken
    $script:kept = @((Get-LowercaseToken), (Get-LowercaseToken))
    $script:parameters = $script:kept + @(Get-LowercaseToken)
    $script:none = @()
    function Get-ProblemOf([Collections.IDictionary]$Double, [string[]]$Parameter) {
        $script:doubleContractProblem -f (Split-Path -Leaf (Get-SourceName $Double)), $script:function, ($Parameter -join $script:doubleParameterJoin), (Split-Path -Leaf (Get-SourceName $script:real)), ($script:parameters -join $script:doubleParameterJoin)
    }
    $script:real = ConvertTo-DoubleSource (Get-FunctionSource $script:function $script:parameters)
}

Describe 'The gate doubles contract' {
    It 'control: a stand-in taking the real function''s parameters, in order, passes and is counted' {
        $doubles = ConvertTo-DoubleSource (Get-FunctionSource $script:function $script:parameters)
        $result = Get-ContractReport $script:real $doubles
        $result.Problems | Should -BeNullOrEmpty
        $result.Checked | Should -Be $doubles.Count
    }
    It 'names a double with one parameter dropped' {
        $double = ConvertTo-DoubleSource (Get-FunctionSource $script:function $script:kept)
        (Get-ContractReport $script:real $double).Problems | Should -Be @(Get-ProblemOf $double $script:kept)
    }
    It 'names a double with its parameters reordered' {
        $reordered = @($script:parameters)
        [array]::Reverse($reordered)
        $double = ConvertTo-DoubleSource (Get-FunctionSource $script:function $reordered)
        (Get-ContractReport $script:real $double).Problems | Should -Be @(Get-ProblemOf $double $reordered)
    }
    It 'must-check: a stub a suite defines inside its BeforeAll block is checked' {
        $stub = Get-FunctionSource $script:function $script:kept
        $double = ConvertTo-DoubleSource @"
BeforeAll {
$stub
}
"@
        (Get-ContractReport $script:real $double).Problems | Should -Be @(Get-ProblemOf $double $script:kept)
    }
    It 'control: a stand-in for no real function is not checked' {
        $double = ConvertTo-DoubleSource (Get-FunctionSource (Get-LowercaseToken) @(Get-LowercaseToken))
        (Get-ContractReport $script:real $double).Checked | Should -Be $script:none.Count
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
