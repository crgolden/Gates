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
    It 'control: an empty string survives, so rule 1 still sees it' {
        $line = "{0} = '';" -f $script:name
        ConvertTo-TsLiteralBlankedLine -line $line | Should -Be $line
    }
}
