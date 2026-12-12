Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleArms.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Binding([string]$Languages) { "$script:bindingLead $Languages." }
    function Get-RuleLine([int]$Number, [string]$Binding) {
        @'
{0}. **{1}.** {2} {3}
'@ -f $Number, (Get-UppercaseToken), (Get-LowercaseToken), $Binding
    }
    function ConvertTo-Binding([int]$Rule, [string[]]$Languages, [bool]$TestsOnly) {
        [pscustomobject]@{ Rule = $Rule; Stated = $true; Languages = $Languages; TestsOnly = $TestsOnly }
    }
    function Get-Language([string]$Extension) { (Get-ScanExtensionMap)[$Extension] }
    function Get-FreeRule { [int]::MaxValue - (Get-GeneratedNumber) }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-FirstWord { Get-First @($script:bindingLanguageWords.Keys) }
}

Describe 'Get-RuleBinding' {
    It 'must-read: a rule binding every language binds each language word' {
        (Get-RuleBinding -Lines @(Get-RuleLine (Get-FreeRule) (Get-Binding $script:everyLanguagePhrase))).Languages | Should -Be @($script:bindingLanguageWords.Values)
    }
    It 'must-read: a rule naming its languages binds exactly those' {
        $words = @($script:bindingLanguageWords.Keys | Select-Object -First (Get-GeneratedNumber -Maximum $script:bindingLanguageWords.Count))
        (Get-RuleBinding -Lines @(Get-RuleLine (Get-FreeRule) (Get-Binding ($words -join $script:bindingLanguageSeparator)))).Languages | Should -Be @($words | ForEach-Object { $script:bindingLanguageWords[$_] })
    }
    It 'must-read: in test files marks the rule as judging tests only' {
        (Get-RuleBinding -Lines @(Get-RuleLine (Get-FreeRule) (Get-Binding "$($script:everyLanguagePhrase)$($script:bindingLanguageSeparator)$($script:testFilesPhrase)"))).TestsOnly | Should -BeTrue
    }
    It 'control: a rule judging every file is not tests only' {
        (Get-RuleBinding -Lines @(Get-RuleLine (Get-FreeRule) (Get-Binding $script:everyLanguagePhrase))).TestsOnly | Should -BeFalse
    }
    It 'must-read: a rule with no binding sentence is unstated' {
        (Get-RuleBinding -Lines @(Get-RuleLine (Get-FreeRule) (Get-LowercaseToken))).Stated | Should -BeFalse
    }
    It 'must-read: a binding sentence on a continuation line belongs to its rule' {
        $lines = @((Get-RuleLine (Get-FreeRule) (Get-LowercaseToken)), (Get-Binding (Get-FirstWord)))
        (Get-RuleBinding -Lines $lines).Languages | Should -Be @($script:bindingLanguageWords[(Get-FirstWord)])
    }
    It 'control: a section heading ends the rule before a later binding' {
        $lines = @((Get-RuleLine (Get-FreeRule) (Get-LowercaseToken)), "$($script:ruleSectionMark)$(Get-UppercaseToken)", (Get-Binding (Get-FirstWord)))
        (Get-RuleBinding -Lines $lines).Stated | Should -BeFalse
    }
    It 'must-read: each rule keeps its own number' {
        $second = Get-FreeRule
        $first = $second - (Get-GeneratedNumber)
        $lines = @((Get-RuleLine $first (Get-Binding $script:everyLanguagePhrase)), (Get-RuleLine $second (Get-Binding $script:everyLanguagePhrase)))
        (Get-RuleBinding -Lines $lines).Rule | Should -Be @($first, $second)
    }
}

Describe 'Get-RuleArmProblem' {
    BeforeEach {
        $script:rule = Get-FreeRule
        $script:powerShell = Get-Language $script:powerShellScriptExtension
        Mock Get-RuleArmExtension { @($script:powerShellScriptExtension) }
    }
    It 'must-fire: a bound extension the arm does not read' {
        $python = Get-Language $script:pythonModuleExtension
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($python) -TestsOnly $false) -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($script:rule)) | Should -Be @($script:unarmedRule -f $script:rule, $python, $script:pythonModuleExtension)
    }
    It 'must-fire: one extension of an armed language the arm misses' {
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($script:powerShell) -TestsOnly $false) -Present $script:powerShellExtensions -PresentInTests @() -Rules @($script:rule)) | Should -Be @($script:unarmedRule -f $script:rule, $script:powerShell, $script:powerShellModuleExtension)
    }
    It 'must-fire: an unbound rule' {
        @(Get-RuleArmProblem -Bindings @([pscustomobject]@{ Rule = $script:rule; Stated = $false; Languages = @(); TestsOnly = $false }) -Present @() -PresentInTests @() -Rules @($script:rule)) | Should -Be @($script:unboundRule -f $script:rule)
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
        @(Get-RuleArmProblem -Bindings @(ConvertTo-Binding -Rule $script:rule -Languages @($python) -TestsOnly $false) -Present @($script:pythonModuleExtension) -PresentInTests @() -Rules @($script:rule - (Get-GeneratedNumber))) | Should -BeNullOrEmpty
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
