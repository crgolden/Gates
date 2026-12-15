#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\gate\MarkdownReadContract.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'scripts\gate\MarkdownReadContract.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function ConvertTo-Ast([string]$Text) { [Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null) }
    function Get-ModuleName { "$(Get-LowercaseToken)$script:dotSourcedSuffix" }
    function Get-DotSourceText([string]$Module) {
        @"
. (Join-Path `$PSScriptRoot '$Module')
"@
    }
    function Get-HolderText([string]$Name, [string]$Document) {
        @"
`$script:$Name = '$Document'
"@
    }
    function Get-CommandReadText([string]$Command, [string]$Argument) {
        @"
$Command -Path (Join-Path `$PSScriptRoot $Argument)
"@
    }
    function Get-MethodReadText([string]$Method, [string]$Argument) {
        @"
[IO.File]::$Method((Join-Path `$PSScriptRoot $Argument))
"@
    }
    function Get-ScriptVariableText([string]$Name) {
        @"
`$script:$Name
"@
    }
    function Get-LocalVariableText([string]$Name) {
        @"
`$$Name
"@
    }
    function Get-HopText([string]$Hop, [string]$Name) {
        @"
`$$Hop = `$script:$Name
"@
    }
    function Get-SuffixTestText([string]$Target, [string]$Document, [string]$Name) {
        @"
`$$Target = '$Document'.EndsWith(`$script:$Name)
"@
    }
    function Join-SourceLine([string[]]$Line) { $Line -join [Environment]::NewLine }
    $script:reader = [Linq.Enumerable]::First([string[]]@($script:markdownReaderCommands))
}

Describe 'Get-MarkdownRead' {
    BeforeEach {
        $script:name = Get-LowercaseToken
        $script:document = "$(Get-LowercaseToken)$script:markdownSuffix"
        $script:data = "$(Get-LowercaseToken).$(Get-LowercaseToken)"
        $script:holder = Get-ModuleName
        $script:consumer = Get-ModuleName
    }
    It 'must-block: a read whose markdown path a constant in a dot-sourced file holds' {
        $parsed = [ordered]@{
            $script:holder   = ConvertTo-Ast (Get-HolderText $script:name $script:document)
            $script:consumer = ConvertTo-Ast (Join-SourceLine (Get-DotSourceText $script:holder), (Get-CommandReadText $script:reader (Get-ScriptVariableText $script:name)))
        }
        @(Get-MarkdownRead -Parsed $parsed) | Should -BeLike "$($script:consumer):*"
    }
    It 'must-block: a read naming a markdown file in place' {
        $parsed = [ordered]@{ $script:consumer = ConvertTo-Ast (Get-CommandReadText $script:reader "'$script:document'") }
        @(Get-MarkdownRead -Parsed $parsed) | Should -BeLike "$($script:consumer):*"
    }
    It 'must-block: a markdown path carried through a local variable' {
        $hop = Get-LowercaseToken
        $text = Join-SourceLine (Get-HolderText $script:name $script:document), (Get-HopText $hop $script:name), (Get-CommandReadText $script:reader (Get-LocalVariableText $hop))
        @(Get-MarkdownRead -Parsed ([ordered]@{ $script:consumer = ConvertTo-Ast $text })) | Should -BeLike "$($script:consumer):*"
    }
    It 'must-block: <_> reading a markdown path' -ForEach @($script:markdownReaderCommands) {
        $parsed = [ordered]@{ $script:consumer = ConvertTo-Ast (Get-CommandReadText $_ "'$script:document'") }
        @(Get-MarkdownRead -Parsed $parsed) | Should -BeLike "$($script:consumer):*"
    }
    It 'must-block: [IO.File]::<_> reading a markdown path' -ForEach @($script:markdownReaderMethods) {
        $parsed = [ordered]@{ $script:consumer = ConvertTo-Ast (Get-MethodReadText $_ "'$script:document'") }
        @(Get-MarkdownRead -Parsed $parsed) | Should -BeLike "$($script:consumer):*"
    }
    It 'control: a data file held the same way is never reported' {
        $parsed = [ordered]@{
            $script:holder   = ConvertTo-Ast (Get-HolderText $script:name $script:data)
            $script:consumer = ConvertTo-Ast (Join-SourceLine (Get-DotSourceText $script:holder), (Get-CommandReadText $script:reader (Get-ScriptVariableText $script:name)))
        }
        @(Get-MarkdownRead -Parsed $parsed) | Should -BeNullOrEmpty
    }
    It 'control: a markdown constant in a file the reader never loads' {
        $parsed = [ordered]@{
            $script:holder   = ConvertTo-Ast (Get-HolderText $script:name $script:document)
            $script:consumer = ConvertTo-Ast (Get-CommandReadText $script:reader (Get-ScriptVariableText $script:name))
        }
        @(Get-MarkdownRead -Parsed $parsed) | Should -BeNullOrEmpty
    }
    It 'control: a test of the markdown suffix with no read' {
        $text = Join-SourceLine (Get-HolderText $script:name $script:markdownSuffix), (Get-SuffixTestText -Target (Get-LowercaseToken) -Document $script:document -Name $script:name)
        @(Get-MarkdownRead -Parsed ([ordered]@{ $script:consumer = ConvertTo-Ast $text })) | Should -BeNullOrEmpty
    }
}
