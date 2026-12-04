BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RetiredWordRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-CapitalizedWord { "$(Get-UppercaseToken -Length 1)$(Get-LowercaseToken)" }
    $script:name = Get-LowercaseToken
    $script:retired = Get-CapitalizedWord
    $script:use = "$script:retired$(Get-CapitalizedWord)"
    $script:widget = [pscustomobject]@{ Name = $script:name; Spellings = @("\b$script:retired\b(?!$script:use)"); Use = $script:use }
    function Get-RetiredCount([string[]]$Lines) { @(Get-RetiredWordLine -Lines $Lines -Word $script:widget).Count }
    function ConvertTo-FixtureFile([string]$Name) { [IO.FileInfo]::new((Join-Path $TestDrive $Name)) }
}

Describe 'ConvertTo-RetiredWord' {
    It 'must-read: an entry naming its spellings and the word to use' {
        $word = @(ConvertTo-RetiredWord @{ Retired = @(@{ Name = $script:name; Spellings = @($script:retired); Use = $script:use }) })
        $word.Name | Should -Be @($script:name)
        $word.Use | Should -Be @($script:use)
    }
    It 'control: settings with no Retired entry retire nothing' {
        @(ConvertTo-RetiredWord @{}).Count | Should -Be 0
    }
    It 'must-refuse: an entry that names no word to use' {
        { ConvertTo-RetiredWord @{ Retired = @(@{ Name = $script:name; Spellings = @($script:retired) }) } } | Should -Throw $script:retiredWordRefusal
    }
}

Describe 'Get-RetiredWordLine' {
    It 'must-flag: a call of the retired name' {
        $found = @(Get-RetiredWordLine -Lines @("$(Get-LowercaseToken) $script:retired $(Get-LowercaseToken)") -Word $script:widget)
        $found.Category | Should -Be @($script:retiredWordCategory -f $script:name)
        $found.Disposition | Should -Be @($script:retiredWordDisposition -f $script:use)
        $found.Line | Should -Be @(1)
    }
    It 'must-flag: the retired name in prose, since a doc carries the vocabulary too' {
        Get-RetiredCount -Lines @("$(Get-LowercaseToken) ``$script:retired``.") | Should -Be 1
    }
    It 'control: the name that replaces it' {
        Get-RetiredCount -Lines @("$script:use $(Get-LowercaseToken)") | Should -Be 0
    }
    It 'control: a longer name the retired one is only a prefix of' {
        Get-RetiredCount -Lines @("$script:retired$(Get-CapitalizedWord) $(Get-LowercaseToken)") | Should -Be 0
    }
    It 'control: a spelling matched with its case, so a lowercase word of prose is not the name' {
        Get-RetiredCount -Lines @("$(Get-LowercaseToken) $($script:retired.ToLowerInvariant()) $(Get-LowercaseToken)") | Should -Be 0
    }
}

Describe 'Test-RetiredWordFile' {
    It 'must-read: a file of any extension the rule reads' {
        Test-RetiredWordFile -File (ConvertTo-FixtureFile "$(Get-LowercaseToken)$(Get-Random -InputObject $script:retiredWordExtensions)") | Should -BeTrue
    }
    It 'control: the repo''s own code-style.psd1, which spells every retired word to declare it' {
        Test-RetiredWordFile -File (ConvertTo-FixtureFile $script:retiredWordSettingsFile) | Should -BeFalse
    }
}
