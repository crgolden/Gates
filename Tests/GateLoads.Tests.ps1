#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\gate\LoadContract.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function ConvertTo-Ast([string]$Text) { [Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null) }
    function Get-DotSourceText([string]$Module) {
        @"
. (Join-Path `$PSScriptRoot '$Module')
"@
    }
    $script:function = Get-LowercaseToken
    $script:module = "$(Get-LowercaseToken)$script:dotSourcedSuffix"
    $script:consumer = Get-LowercaseToken
    $script:parsed = [ordered]@{ $script:module = ConvertTo-Ast @"
function $script:function { }
"@ }
    $script:definitions = Get-FunctionDefinitionTable $script:parsed
}

Describe 'Gate library load lists' {
    It 'must-block: a consumer calling a library function it never loads is named with the call' {
        $consumer = ConvertTo-Ast $script:function
        @(Get-MissingCall $consumer $script:consumer $script:parsed $script:definitions) | Should -Be @($script:missingCallLine -f $script:consumer, $script:function)
    }
    It 'control: a consumer that dot-sources the module defining the call passes' {
        $consumer = ConvertTo-Ast (@(Get-DotSourceText $script:module; $script:function) -join [Environment]::NewLine)
        @(Get-MissingCall $consumer $script:consumer $script:parsed $script:definitions) | Should -BeNullOrEmpty
    }
    It 'control: a call to no library function is never named' {
        $consumer = ConvertTo-Ast (Get-LowercaseToken)
        @(Get-MissingCall $consumer $script:consumer $script:parsed $script:definitions) | Should -BeNullOrEmpty
    }
    It 'finds the file each dot-source names' {
        @(Get-DotSourced (ConvertTo-Ast (Get-DotSourceText $script:module))) | Should -Be @($script:module)
    }
}
