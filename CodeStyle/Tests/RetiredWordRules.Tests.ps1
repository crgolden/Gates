Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RetiredWordRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RetiredWordRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-CapitalizedWord { [cultureinfo]::InvariantCulture.TextInfo.ToTitleCase((Get-LowercaseToken)) }
    $script:name = Get-LowercaseToken
    $script:retired = Get-CapitalizedWord
    $script:use = "$script:retired$(Get-CapitalizedWord)"
    $script:widget = [pscustomobject]@{ Name = $script:name; Spellings = @("\b$script:retired\b(?!$script:use)"); Use = $script:use }
    function Get-RetiredFound([string[]]$Lines) { @(Get-RetiredWordLine -Lines $Lines -Word $script:widget | ForEach-Object Raw) }
    function ConvertTo-FixtureFile([string]$Name) { [IO.FileInfo]::new((Join-Path $TestDrive $Name)) }
}

Describe 'ConvertTo-RetiredWord' {
    It 'must-read: an entry naming its spellings and the word to use' {
        $word = @(ConvertTo-RetiredWord @{ Retired = @(@{ Name = $script:name; Spellings = @($script:retired); Use = $script:use }) })
        $word.Name | Should -Be @($script:name)
        $word.Use | Should -Be @($script:use)
    }
    It 'control: settings with no Retired entry retire nothing' {
        @(ConvertTo-RetiredWord @{}) | Should -BeNullOrEmpty
    }
    It 'must-refuse: an entry that names no word to use' {
        { ConvertTo-RetiredWord @{ Retired = @(@{ Name = $script:name; Spellings = @($script:retired) }) } } | Should -Throw $script:retiredWordRefusal
    }
}

Describe 'Get-RetiredWordLine' {
    It 'must-flag: a call of the retired name' {
        $lines = @("$(Get-LowercaseToken) $script:retired $(Get-LowercaseToken)")
        $found = @(Get-RetiredWordLine -Lines $lines -Word $script:widget)
        $found.Category | Should -Be @($script:retiredWordCategory -f $script:name)
        $found.Disposition | Should -Be @($script:retiredWordDisposition -f $script:use)
        $found.Line | Should -Be @($lines.Count)
    }
    It 'must-flag: the retired name in prose, since a doc carries the vocabulary too' {
        Get-RetiredFound -Lines ($fixture = @("$(Get-LowercaseToken) ``$script:retired``.")) | Should -Be $fixture.Trim()
    }
    It 'control: the name that replaces it' {
        Get-RetiredFound -Lines @("$script:use $(Get-LowercaseToken)") | Should -BeNullOrEmpty
    }
    It 'control: a longer name the retired one is only a prefix of' {
        Get-RetiredFound -Lines @("$script:retired$(Get-CapitalizedWord) $(Get-LowercaseToken)") | Should -BeNullOrEmpty
    }
    It 'control: a spelling matched with its case, so a lowercase word of prose is not the name' {
        Get-RetiredFound -Lines @("$(Get-LowercaseToken) $($script:retired.ToLowerInvariant()) $(Get-LowercaseToken)") | Should -BeNullOrEmpty
    }
}

Describe 'Test-RetiredWordFile' {
    It 'must-read: a file of any extension the rule reads (<_>)' -ForEach @($script:retiredWordExtensions) {
        Test-RetiredWordFile -File (ConvertTo-FixtureFile "$(Get-LowercaseToken)$($_)") | Should -BeTrue
    }
    It 'control: the repo''s own code-style.psd1, which spells every retired word to declare it' {
        Test-RetiredWordFile -File (ConvertTo-FixtureFile $script:retiredWordSettingsFile) | Should -BeFalse
    }
}
