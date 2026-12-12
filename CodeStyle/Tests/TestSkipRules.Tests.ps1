Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-SkipRaw([string]$Extension, [string]$Source) { @(Get-TestSkipLine -Extension $Extension -Lines ($Source -split '\r?\n') | ForEach-Object Raw) }
    $script:pythonSkipCall = @'
pytest.skip(reason)
'@
}

Describe 'Get-TestSkipLine in Python' {
    It 'must-fire: a pytest.skip call skips a test' {
        Get-SkipRaw $script:pythonModuleExtension ($source = @"
        pytest.skip("$(Get-LowercaseToken)")
"@) | Should -Be $source.Trim()
    }
    It 'must-fire: a skipped test asks to fix the cause' {
        $finding = @(Get-TestSkipLine -Extension $script:pythonModuleExtension -Lines @($script:pythonSkipCall))
        ($finding.Category, $finding.Disposition) | Should -Be @($script:testSkipCategory, $script:testSkipDisposition)
    }
    It 'must-fire: a skipif marker skips a test' {
        Get-SkipRaw $script:pythonModuleExtension ($source = @"
@pytest.mark.skipif(os.name != "$(Get-LowercaseToken)", reason="$(Get-LowercaseToken)")
"@) | Should -Be $source.Trim()
    }
    It 'must-fire: an xfail marker excuses a failing test' {
        Get-SkipRaw $script:pythonModuleExtension ($source = @"
@pytest.mark.xfail(reason="$(Get-LowercaseToken)")
"@) | Should -Be $source.Trim()
    }
    It 'control: a skip named inside a string skips nothing' {
        Get-SkipRaw $script:pythonModuleExtension @"
    $(Get-LowercaseToken) = "$script:pythonSkipCall"
"@ | Should -BeNullOrEmpty
    }
    It 'control: a skip named in a comment skips nothing' {
        Get-SkipRaw $script:pythonModuleExtension @"
    $script:hashCommentMark $script:pythonSkipCall $(Get-LowercaseToken)
"@ | Should -BeNullOrEmpty
    }
    It 'control: a skip inside a docstring skips nothing' {
        Get-SkipRaw $script:pythonModuleExtension @"
    """
    pytest.skip("$(Get-LowercaseToken)")
    """
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestSkipLine in PowerShell' {
    It 'must-fire: an It with -Skip skips a test' {
        Get-SkipRaw $script:powerShellScriptExtension ($source = @"
    It '$(Get-LowercaseToken)' -Skip:(-not `$$(Get-LowercaseToken)) {
"@) | Should -Be $source.Trim()
    }
    It 'must-fire: a skip in a module file' {
        Get-SkipRaw $script:powerShellModuleExtension ($source = @"
        Set-ItResult -Skipped -Because "$(Get-LowercaseToken)"
"@) | Should -Be $source.Trim()
    }
    It 'must-read: every script extension the spec arm reads' {
        @($script:scriptExtensions | Where-Object { Test-TestSkipExtension -Extension $_ }) | Should -HaveCount $script:scriptExtensions.Count
    }
    It 'must-fire: Set-ItResult -Skipped skips a test' {
        Get-SkipRaw $script:powerShellScriptExtension ($source = @"
        Set-ItResult -Skipped -Because "$(Get-LowercaseToken)"
"@) | Should -Be $source.Trim()
    }
    It 'control: Select-Object -Skip is no skipped test' {
        Get-SkipRaw $script:powerShellScriptExtension @"
    `$$(Get-LowercaseToken) = @(`$$(Get-LowercaseToken) | Select-Object -Skip $(Get-GeneratedNumber))
"@ | Should -BeNullOrEmpty
    }
    It 'control: a parameter named Skip on an ordinary call is no skipped test' {
        Get-SkipRaw $script:powerShellScriptExtension @"
        Invoke-$(Get-UppercaseToken) -$(Get-UppercaseToken) `$$(Get-LowercaseToken) -Skip `$false
"@ | Should -BeNullOrEmpty
    }
    It 'control: a skip inside a here-string skips nothing' {
        Get-SkipRaw $script:powerShellScriptExtension @"
    `$$(Get-LowercaseToken) = @'
    It '$(Get-LowercaseToken)' -Skip {
'@
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestSkipLine in C# and specs' {
    It 'must-fire: a Fact with Skip skips a test' {
        Get-SkipRaw $script:csharpSourceExtension ($source = @"
    [Fact(Skip = "$(Get-LowercaseToken)")]
"@) | Should -Be $source.Trim()
    }
    It 'must-fire: test.skip skips a spec' {
        Get-SkipRaw $script:typeScriptExtension ($source = @"
test.skip('$(Get-LowercaseToken)', async () => {
"@) | Should -Be $source.Trim()
    }
    It 'control: an ordinary Fact is no skip' {
        Get-SkipRaw $script:csharpSourceExtension @'
    [Fact]
'@ | Should -BeNullOrEmpty
    }
    It 'control: an ordinary test is no skip' {
        Get-SkipRaw $script:typeScriptExtension @"
test('$(Get-LowercaseToken)', async () => {
"@ | Should -BeNullOrEmpty
    }
}
