BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestSkipRules.ps1')
    function Get-SkipRaw([string]$Extension, [string[]]$Lines) { @(Get-TestSkipLine -Extension $Extension -Lines $Lines | ForEach-Object Raw) }
}

Describe 'Get-TestSkipLine in Python' {
    It 'must-fire: a pytest.skip call skips a test' {
        Get-SkipRaw '.py' @('        pytest.skip("no workspace")') | Should -HaveCount 1
    }
    It 'must-fire: a skipped test asks to fix the cause' {
        $finding = @(Get-TestSkipLine -Extension '.py' -Lines @('        pytest.skip(reason)'))
        "$($finding.Category) $($finding.Disposition)" | Should -Be 'test-skips fix-the-cause'
    }
    It 'must-fire: a skipif marker skips a test' {
        Get-SkipRaw '.py' @('@pytest.mark.skipif(os.name != "nt", reason="windows")') | Should -HaveCount 1
    }
    It 'must-fire: an xfail marker excuses a failing test' {
        Get-SkipRaw '.py' @('@pytest.mark.xfail(reason="known")') | Should -HaveCount 1
    }
    It 'control: a skip named inside a string skips nothing' {
        Get-SkipRaw '.py' @('    text = "pytest.skip(reason)"') | Should -HaveCount 0
    }
    It 'control: a skip named in a comment skips nothing' {
        Get-SkipRaw '.py' @('    # pytest.skip is banned here') | Should -HaveCount 0
    }
    It 'control: a skip inside a docstring skips nothing' {
        Get-SkipRaw '.py' @('    """', '    pytest.skip("held in a docstring")', '    """') | Should -HaveCount 0
    }
}

Describe 'Get-TestSkipLine in PowerShell' {
    It 'must-fire: an It with -Skip skips a test' {
        Get-SkipRaw '.ps1' @("    It 'reads the doc' -Skip:(-not `$present) {") | Should -HaveCount 1
    }
    It 'must-fire: Set-ItResult -Skipped skips a test' {
        Get-SkipRaw '.ps1' @('        Set-ItResult -Skipped -Because "no share"') | Should -HaveCount 1
    }
    It 'control: Select-Object -Skip is no skipped test' {
        Get-SkipRaw '.ps1' @('    $rest = @($rows | Select-Object -Skip 1)') | Should -HaveCount 0
    }
    It 'control: a parameter named Skip on an ordinary call is no skipped test' {
        Get-SkipRaw '.ps1' @('        Invoke-GrafanaValidation -Validator $path -Skip $false') | Should -HaveCount 0
    }
    It 'control: a skip inside a here-string skips nothing' {
        Get-SkipRaw '.ps1' @("    `$fixture = @'", "    It 'x' -Skip {", "'@") | Should -HaveCount 0
    }
}

Describe 'Get-TestSkipLine in C# and specs' {
    It 'must-fire: a Fact with Skip skips a test' {
        Get-SkipRaw '.cs' @('    [Fact(Skip = "flaky")]') | Should -HaveCount 1
    }
    It 'must-fire: test.skip skips a spec' {
        Get-SkipRaw '.ts' @("test.skip('renders', async () => {") | Should -HaveCount 1
    }
    It 'control: an ordinary Fact is no skip' {
        Get-SkipRaw '.cs' @('    [Fact]') | Should -HaveCount 0
    }
    It 'control: an ordinary test is no skip' {
        Get-SkipRaw '.ts' @("test('renders', async () => {") | Should -HaveCount 0
    }
}
