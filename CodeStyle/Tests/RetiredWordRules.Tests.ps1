BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RetiredWordRules.ps1')
    $script:widget = [pscustomobject]@{ Name = 'old-widget'; Spellings = @('\bOld-Widget\b(?!Run)'); Use = 'Old-WidgetRun' }
    function Get-RetiredCount([string[]]$Lines) { @(Get-RetiredWordLine -Lines $Lines -Word $script:widget).Count }
    function ConvertTo-FixtureFile([string]$Name) { [IO.FileInfo]::new((Join-Path $TestDrive $Name)) }
}

Describe 'ConvertTo-RetiredWord' {
    It 'must-read: an entry naming its spellings and the word to use' {
        $word = @(ConvertTo-RetiredWord @{ Retired = @(@{ Name = 'old-widget'; Spellings = @('Old-Widget'); Use = 'Old-WidgetRun' }) })
        $word.Name | Should -Be @('old-widget')
        $word.Use | Should -Be @('Old-WidgetRun')
    }
    It 'control: settings with no Retired entry retire nothing' {
        @(ConvertTo-RetiredWord @{}).Count | Should -Be 0
    }
    It 'must-refuse: an entry that names no word to use' {
        { ConvertTo-RetiredWord @{ Retired = @(@{ Name = 'old-widget'; Spellings = @('Old-Widget') }) } } | Should -Throw '*Use*'
    }
}

Describe 'Get-RetiredWordLine' {
    It 'must-flag: a call of the retired name' {
        $found = @(Get-RetiredWordLine -Lines @('if ($bad) { Old-Widget $name ''broke'' }') -Word $script:widget)
        $found.Category | Should -Be @('old-widget-retired')
        $found.Disposition | Should -Be @('use-Old-WidgetRun')
        $found.Line | Should -Be @(1)
    }
    It 'must-flag: the retired name in prose, since a doc carries the vocabulary too' {
        Get-RetiredCount -Lines @('A failing step calls `Old-Widget`.') | Should -Be 1
    }
    It 'control: the name that replaces it' {
        Get-RetiredCount -Lines @('Old-WidgetRun $name ''broke''') | Should -Be 0
    }
    It 'control: a longer name the retired one is only a prefix of' {
        Get-RetiredCount -Lines @('Old-WidgetPart $name') | Should -Be 0
    }
    It 'control: a spelling matched with its case, so a lowercase word of prose is not the name' {
        Get-RetiredCount -Lines @('the old-widget folder') | Should -Be 0
    }
}

Describe 'Test-RetiredWordFile' {
    It 'must-read: a script, a manifest and a doc' {
        @('a.ps1', 'gate.steps.psd1', 'README.md' | Where-Object { Test-RetiredWordFile -File (ConvertTo-FixtureFile $_) }).Count | Should -Be 3
    }
    It 'control: the repo''s own code-style.psd1, which spells every retired word to declare it' {
        Test-RetiredWordFile -File (ConvertTo-FixtureFile 'code-style.psd1') | Should -BeFalse
    }
}
