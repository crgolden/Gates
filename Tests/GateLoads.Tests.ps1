#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\gate\LoadContract.ps1')
    function ConvertTo-Ast([string]$Text) { [Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null) }
    $script:function = 'Write-' + [guid]::NewGuid().ToString('N')
    $script:module = 'Gate' + [guid]::NewGuid().ToString('N') + '.ps1'
    $script:parsed = [ordered]@{ $script:module = ConvertTo-Ast "function $($script:function) { }" }
    $script:definitions = Get-FunctionDefinitionTable $script:parsed
}

Describe 'Gate library load lists' {
    It 'must-block: a consumer calling a library function it never loads is named with the call' {
        $consumer = ConvertTo-Ast "$($script:function)"
        @(Get-MissingCall $consumer 'consumer.ps1' $script:parsed $script:definitions) | Should -Be @("consumer.ps1: $($script:function)")
    }
    It 'control: a consumer that dot-sources the module defining the call passes' {
        $consumer = ConvertTo-Ast ". (Join-Path `$PSScriptRoot '$($script:module)')`n$($script:function)"
        @(Get-MissingCall $consumer 'consumer.ps1' $script:parsed $script:definitions) | Should -BeNullOrEmpty
    }
    It 'control: a call to no library function is never named' {
        $consumer = ConvertTo-Ast "Get-$([guid]::NewGuid().ToString('N'))"
        @(Get-MissingCall $consumer 'consumer.ps1' $script:parsed $script:definitions) | Should -BeNullOrEmpty
    }
    It 'finds the file each dot-source names' {
        @(Get-DotSourced (ConvertTo-Ast ". (Join-Path `$PSScriptRoot '$($script:module)')")) | Should -Be @($script:module)
    }
}
