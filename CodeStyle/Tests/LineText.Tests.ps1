BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LineText.ps1')
}

Describe 'ConvertTo-CommentStrippedLine' {
    It 'must-cut: a // comment outside any literal' {
        ConvertTo-CommentStrippedLine -line 'var x = 1; // note' | Should -Be 'var x = 1; '
    }
    It 'control: // inside a string literal is no comment' {
        ConvertTo-CommentStrippedLine -line 'url.StartsWith("http://", StringComparison.OrdinalIgnoreCase)' |
            Should -Be 'url.StartsWith("http://", StringComparison.OrdinalIgnoreCase)'
    }
    It 'control: // inside a verbatim string with a doubled quote is no comment' {
        ConvertTo-CommentStrippedLine -line 'var p = @"a ""//"" b";' | Should -Be 'var p = @"a ""//"" b";'
    }
    It 'control: // inside a template literal is no comment' {
        ConvertTo-CommentStrippedLine -line 'const u = `http://${host}`;' | Should -Be 'const u = `http://${host}`;'
    }
}

Describe 'ConvertTo-LiteralBlankedLine' {
    It 'must-blank: a C# string body, keeping its quotes' {
        ConvertTo-LiteralBlankedLine -line 'Call("Timeout = 5")' | Should -Be 'Call("")'
    }
    It 'must-blank: a verbatim string body' {
        ConvertTo-LiteralBlankedLine -line 'var p = @"C:\x ""y""";' | Should -Be 'var p = @"";'
    }
    It 'must-blank: a char literal body' {
        ConvertTo-LiteralBlankedLine -line "var c = 'x';" | Should -Be "var c = '';"
    }
}

Describe 'ConvertTo-TsLiteralBlankedLine' {
    It 'must-collapse: every non-empty string to a sentinel' {
        ConvertTo-TsLiteralBlankedLine -line "f('a', ""b"", ``c``)" | Should -Be "f('~', ""~"", ``~``)"
    }
    It 'control: an empty string survives, so rule 1 still sees it' {
        ConvertTo-TsLiteralBlankedLine -line "x = '';" | Should -Be "x = '';"
    }
}
