Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CSharpLineRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\ConstantAliasRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CssRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\FleetLiteralRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\HostOutputRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LocalRunRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LoggingRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\OnePlaceRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PesterParallelRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RetiredWordRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleScope.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\StringTypeRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestBodyRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestLanguageRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TimeoutRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TypeScriptLineRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\UnitIsolationRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\WhereItRunsRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleArms.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function ConvertTo-Binding([int]$Rule, [string[]]$Languages, [bool]$TestsOnly) {
        [pscustomobject]@{ Rule = $Rule; Languages = $Languages; TestsOnly = $TestsOnly }
    }
    function Get-Language([string]$Extension) { (Get-ScanExtensionMap)[$Extension] }
    function Get-FreeRule { [int]::MaxValue - (Get-GeneratedNumber) }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
}

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleArms.ps1')
}

Describe 'Get-RuleBinding' {
    It 'must-read: the binding table is what the catalog checks' {
        Get-RuleBinding | Should -Be $script:ruleBindings
    }
    It 'must-read: <_> is a language the scan map reads' -ForEach $script:everyBoundLanguage {
        (Get-ScanExtensionMap).Values | Should -Contain $_
    }
}

Describe 'Get-RuleArmProblem' {
    BeforeAll {
        Mock Get-RuleArmExtension { @($script:powerShellScriptExtension) }
    }
    BeforeEach {
        $script:rule = Get-FreeRule
        $script:powerShell = Get-Language $script:powerShellScriptExtension
    }
    It 'must-fire: a bound extension the arm does not read' {
        $python = Get-Language $script:pythonModuleExtension
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($python) -TestsOnly $false) -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($script:rule)) | Should -Be @($script:unarmedRule -f $script:rule, $python, $script:pythonModuleExtension)
    }
    It 'must-fire: one extension of an armed language the arm misses' {
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($script:powerShell) -TestsOnly $false) -Present $script:powerShellExtensions -PresentInTests @() -Rules @($script:rule)) | Should -Be @($script:unarmedRule -f $script:rule, $script:powerShell, $script:powerShellModuleExtension)
    }
    It 'must-fire: a checked rule with no row in the binding table' {
        @(Get-RuleArmProblem -Bindings @() -Present @() -PresentInTests @() -Rules @($script:rule)) | Should -Be @($script:unboundRule -f $script:rule)
    }
    It 'control: an extension the arm reads' {
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($script:powerShell) -TestsOnly $false) -Present @($script:powerShellScriptExtension) -PresentInTests @() -Rules @($script:rule)) | Should -BeNullOrEmpty
    }
    It 'control: a bound language the scanned tree does not hold' {
        $python = Get-Language $script:pythonModuleExtension
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($python) -TestsOnly $false) -Present @($script:powerShellScriptExtension) -PresentInTests @() -Rules @($script:rule)) | Should -BeNullOrEmpty
    }
    It 'control: a language the rule does not bind' {
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($script:powerShell) -TestsOnly $false) -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($script:rule)) | Should -BeNullOrEmpty
    }
    It 'control: a rule an external enforcer holds' {
        $external = Get-First @($script:externalRuleEnforcers.Keys)
        $python = Get-Language $script:pythonModuleExtension
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $external -Languages @($python) -TestsOnly $false) -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($external)) | Should -BeNullOrEmpty
    }
    It 'control: a rule the run does not check' {
        $python = Get-Language $script:pythonModuleExtension
        $checked = $script:rule - (Get-GeneratedNumber)
        $bindings = @((ConvertTo-Binding -Rule $script:rule -Languages @($python) -TestsOnly $false), (ConvertTo-Binding -Rule $checked -Languages @($script:powerShell) -TestsOnly $false))
        @(Get-RuleArmProblem -Bindings $bindings -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($checked)) | Should -BeNullOrEmpty
    }
    It 'control: a tests-only rule judges only the extensions present in tests' {
        $python = Get-Language $script:pythonModuleExtension
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($python) -TestsOnly $true) -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($script:rule)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a tests-only rule leaves the next rule judging every file' {
        $python = Get-Language $script:pythonModuleExtension
        $testsOnly = $script:rule - (Get-GeneratedNumber)
        $bindings = @((ConvertTo-Binding -Rule $testsOnly -Languages @($python) -TestsOnly $true), (ConvertTo-Binding -Rule $script:rule -Languages @($python) -TestsOnly $false))
        @(Get-RuleArmProblem -Bindings $bindings -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($testsOnly, $script:rule)) | Should -Be @($script:unarmedRule -f $script:rule, $python, $script:pythonModuleExtension)
    }
}

Describe 'Get-RuleArmExtension' {
    It 'must-read: rule 1 reads every extension its dispatcher reaches' {
        Get-RuleArmExtension -Rule $script:emptyStringRule | Should -Be $script:emptyStringFileExtensions
    }
    It 'control: a rule with no arm reads nothing' {
        Get-RuleArmExtension -Rule (Get-FreeRule) | Should -BeNullOrEmpty
    }
}
