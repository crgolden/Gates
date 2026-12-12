#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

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
    function Get-ModuleName { "$(Get-LowercaseToken)$script:dotSourcedSuffix" }
    function Get-ScriptAssignment([string]$Name) {
        @"
`$script:$Name = $(Get-GeneratedNumber)
"@
    }
    function Get-LocalAssignment([string]$Name) {
        @"
`$$Name = $(Get-GeneratedNumber)
"@
    }
    function Get-FunctionAssignment([string]$Name) {
        @"
function $(Get-LowercaseToken) {
    `$script:$Name = $(Get-GeneratedNumber)
}
"@
    }
    function Get-LoaderText([string[]]$Modules) { @($Modules | ForEach-Object { Get-DotSourceText $_ }) -join [Environment]::NewLine }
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

Describe 'Get-SharedScriptName' {
    BeforeEach {
        $script:name = Get-LowercaseToken
        $script:loader = Get-ModuleName
        $script:first = Get-ModuleName
        $script:second = Get-ModuleName
    }
    It 'must-report: a script name two files assign under two spellings, both loaded by one file' {
        $parsed = [ordered]@{
            $script:loader = ConvertTo-Ast (Get-LoaderText @($script:first, $script:second))
            $script:first  = ConvertTo-Ast (Get-ScriptAssignment $script:name)
            $script:second = ConvertTo-Ast (Get-ScriptAssignment $script:name.ToUpperInvariant())
        }
        $shared = @(Get-SharedScriptName -Parsed $parsed)
        $shared.Name | Should -Be @($script:name)
        $shared.Files | Should -HaveCount @($script:first, $script:second).Count
        $shared.Files | Should -Contain $script:first
        $shared.Files | Should -Contain $script:second
    }
    It 'must-report: a file a loaded file loads shares the loader''s scope' {
        $parsed = [ordered]@{
            $script:loader = ConvertTo-Ast (Get-LoaderText @($script:first))
            $script:first  = ConvertTo-Ast (@((Get-DotSourceText $script:second), (Get-ScriptAssignment $script:name)) -join [Environment]::NewLine)
            $script:second = ConvertTo-Ast (Get-ScriptAssignment $script:name)
        }
        @(Get-SharedScriptName -Parsed $parsed).Name | Should -Be @($script:name)
    }
    It 'control: two files assigning one script name that no file loads together' {
        $parsed = [ordered]@{
            $script:first  = ConvertTo-Ast (Get-ScriptAssignment $script:name)
            $script:second = ConvertTo-Ast (Get-ScriptAssignment $script:name)
        }
        @(Get-SharedScriptName -Parsed $parsed) | Should -BeNullOrEmpty
    }
    It 'control: a script name assigned inside a function is no top-level name' {
        $parsed = [ordered]@{
            $script:loader = ConvertTo-Ast (Get-LoaderText @($script:first, $script:second))
            $script:first  = ConvertTo-Ast (Get-ScriptAssignment $script:name)
            $script:second = ConvertTo-Ast (Get-FunctionAssignment $script:name)
        }
        @(Get-SharedScriptName -Parsed $parsed) | Should -BeNullOrEmpty
    }
    It 'control: a plain variable both loaded files assign is no script name' {
        $parsed = [ordered]@{
            $script:loader = ConvertTo-Ast (Get-LoaderText @($script:first, $script:second))
            $script:first  = ConvertTo-Ast (Get-LocalAssignment $script:name)
            $script:second = ConvertTo-Ast (Get-LocalAssignment $script:name)
        }
        @(Get-SharedScriptName -Parsed $parsed) | Should -BeNullOrEmpty
    }
}
