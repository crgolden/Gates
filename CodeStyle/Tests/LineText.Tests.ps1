BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LineText.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
}

Describe 'ConvertTo-CommentStrippedLine' {
    BeforeEach {
        $script:name = Get-LowercaseToken
    }
    It 'must-cut: a // comment outside any literal' {
        $code = '{0} = {1}; ' -f $script:name, (Get-GeneratedNumber)
        ConvertTo-CommentStrippedLine -line ('{0}// {1}' -f $code, (Get-LowercaseToken)) | Should -Be $code
    }
    It 'control: // inside a string literal is no comment' {
        $line = '{0}("{1}://{2}", {3})' -f $script:name, (Get-LowercaseToken), (Get-LowercaseToken), (Get-UppercaseToken)
        ConvertTo-CommentStrippedLine -line $line | Should -Be $line
    }
    It 'control: // inside a verbatim string with a doubled quote is no comment' {
        $line = '{0} = @"{1} ""//"" {2}";' -f $script:name, (Get-LowercaseToken), (Get-LowercaseToken)
        ConvertTo-CommentStrippedLine -line $line | Should -Be $line
    }
    It 'control: // inside a template literal is no comment' {
        $line = '{0} = `{1}://${{{2}}}`;' -f $script:name, (Get-LowercaseToken), (Get-LowercaseToken)
        ConvertTo-CommentStrippedLine -line $line | Should -Be $line
    }
}

Describe 'ConvertTo-LiteralBlankedLine' {
    BeforeEach {
        $script:name = Get-LowercaseToken
    }
    It 'must-blank: a C# string body, keeping its quotes' {
        ConvertTo-LiteralBlankedLine -line ('{0}("{1} = {2}")' -f $script:name, (Get-UppercaseToken), (Get-GeneratedNumber)) | Should -Be ('{0}("")' -f $script:name)
    }
    It 'must-blank: a verbatim string body' {
        $line = '{0} = @"{1} ""{2}""";' -f $script:name, (Get-LowercaseToken), (Get-LowercaseToken)
        ConvertTo-LiteralBlankedLine -line $line | Should -Be ('{0} = @"";' -f $script:name)
    }
    It 'must-blank: a char literal body' {
        ConvertTo-LiteralBlankedLine -line ("{0} = '{1}';" -f $script:name, (Get-LowercaseToken -Length 1)) | Should -Be ("{0} = '';" -f $script:name)
    }
}

Describe 'ConvertTo-TsLiteralBlankedLine' {
    BeforeEach {
        $script:name = Get-LowercaseToken
    }
    It 'must-collapse: every non-empty string to a sentinel' {
        $line = '{0}(''{1}'', "{2}", `{3}`)' -f $script:name, (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        ConvertTo-TsLiteralBlankedLine -line $line | Should -Be ('{0}(''{1}'', "{1}", `{1}`)' -f $script:name, $script:tsBlankedLiteral)
    }
    It 'control: an empty string is left as it is' {
        $line = "{0} = '';" -f $script:name
        ConvertTo-TsLiteralBlankedLine -line $line | Should -Be $line
    }
}

Describe 'Get-AstroPartLine' {
    BeforeAll {
        function Get-Code([string[]]$Lines) { , (Get-AstroPartLine -Lines $Lines -Kind $script:astroCodeKind) }
        function Get-Style([string[]]$Lines) { , (Get-AstroPartLine -Lines $Lines -Kind $script:astroStyleKind) }
        function Get-Statement {
            @'
const {0} = {1};
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber)
        }
        function Get-StyleRule {
            @'
.{0} {{ {1}: {2}; }}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        }
        $script:fixture = @'
<script>
</script>
<style>
</style>
<p>{
}</p>
'@ -split "`n"
        $script:scriptOpen, $script:scriptClose, $script:styleOpen, $script:styleClose, $script:expressionOpen, $script:expressionClose = $script:fixture
    }
    It 'must-keep: a frontmatter line as code, the fences blanked' {
        $statement = Get-Statement
        (Get-Code @($script:astroFence, $statement, $script:astroFence)) | Should -Be @($script:blankedLine, $statement, $script:blankedLine)
    }
    It 'must-keep: a script block line as code' {
        $statement = Get-Statement
        (Get-Code @($script:scriptOpen, $statement, $script:scriptClose))[1] | Should -Be $statement
    }
    It 'must-keep: a template expression and blank the markup around it' {
        $expression = @'
{{{0}}}
'@ -f (Get-LowercaseToken)
        $markup = @'
<p>{0}</p>
'@ -f $expression
        (Get-Code @($markup))[0].Trim() | Should -Be $expression
    }
    It 'must-keep: an expression open across lines' {
        $inner = Get-Statement
        (Get-Code @($script:expressionOpen, $inner, $script:expressionClose))[1] | Should -Be $inner
    }
    It 'must-keep: a style block line as style' {
        $rule = Get-StyleRule
        (Get-Style @($script:styleOpen, $rule, $script:styleClose))[1] | Should -Be $rule
    }
    It 'control: a style line is never code' {
        (Get-Code @($script:styleOpen, (Get-StyleRule), $script:styleClose))[1] | Should -Be $script:blankedLine
    }
    It 'control: a frontmatter line is never style' {
        (Get-Style @($script:astroFence, (Get-Statement), $script:astroFence))[1] | Should -Be $script:blankedLine
    }
    It 'control: markup outside any expression keeps no text' {
        $markup = @'
<a href="{0}">
'@ -f (Get-LowercaseToken)
        (Get-Code @($markup))[0].Trim() | Should -BeNullOrEmpty
    }
    It 'must-keep: one output line per input line' {
        $lines = @($script:astroFence, (Get-Statement), $script:astroFence, $script:styleOpen, $script:styleClose)
        (Get-Code $lines).Count | Should -Be $lines.Count
    }
}

Describe 'Get-LaunchScanLineIndex' {
    It 'control: a PowerShell here-string body is skipped' {
        $open = @"
`$$(Get-LowercaseToken) = @'
"@
        $lines = @($open, (Get-LowercaseToken), "'@", (Get-LowercaseToken))
        @(Get-LaunchScanLineIndex -Extension $script:powerShellScriptExtension -Lines $lines) | Should -Be @($lines.Count - 1)
    }
    It 'control: a Python triple-quoted body is skipped' {
        $lines = @('"""', (Get-LowercaseToken), '"""', (Get-LowercaseToken))
        @(Get-LaunchScanLineIndex -Extension $script:pythonModuleExtension -Lines $lines) | Should -Be @($lines.Count - 1)
    }
    It 'must-read: every line of another language' {
        @(Get-LaunchScanLineIndex -Extension $script:shellExtension -Lines @((Get-LowercaseToken), (Get-LowercaseToken))) | Should -Be @(0, 1)
    }
}
