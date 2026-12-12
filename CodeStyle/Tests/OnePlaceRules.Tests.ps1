Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\OnePlaceRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-ScannedName { (Get-LowercaseToken) + (Get-First $script:onePlaceExtensions) }
    $script:firstSpelling = Get-LowercaseToken
    $script:secondSpelling = Get-UppercaseToken
    $script:pythonOwner = Get-ScannedName
    $script:powerShellOwner = Get-ScannedName
    $script:value = [pscustomobject]@{
        Name      = Get-LowercaseToken
        Owners    = @($script:pythonOwner, $script:powerShellOwner)
        Spellings = @([regex]::Escape($script:firstSpelling), [regex]::Escape($script:secondSpelling))
    }
    function Get-SpellingFound([string[]]$Lines) { @(Get-OnePlaceSpellingLine -Lines $Lines -Value $script:value | ForEach-Object Raw) }
    function Test-ValueFile([string]$Name) { Test-OnePlaceFile -File ([IO.FileInfo]::new((Join-Path (Get-LowercaseToken) $Name))) -Value $script:value }
}

Describe 'ConvertTo-OnePlaceValue' {
    It 'must-read: an entry naming its owners and spellings' {
        $name = Get-LowercaseToken
        @(ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Name = $name; Owners = @($script:pythonOwner); Spellings = @($script:firstSpelling) }) }).Name | Should -Be @($name)
    }
    It 'must-read: settings with no OnePlace entry declare no value' {
        @(ConvertTo-OnePlaceValue @{}) | Should -BeNullOrEmpty
    }
    It 'must-refuse: an entry with no owners' {
        { ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Name = (Get-LowercaseToken); Spellings = @($script:firstSpelling) }) } } | Should -Throw ($script:onePlaceRefusal -f $script:onePlaceSettingsFile)
    }
    It 'must-refuse: an entry with no spellings' {
        { ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Name = (Get-LowercaseToken); Owners = @($script:pythonOwner) }) } } | Should -Throw ($script:onePlaceRefusal -f $script:onePlaceSettingsFile)
    }
    It 'must-refuse: an entry with no name' {
        { ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Owners = @($script:pythonOwner); Spellings = @($script:firstSpelling) }) } } | Should -Throw ($script:onePlaceRefusal -f $script:onePlaceSettingsFile)
    }
}

Describe 'Get-OnePlaceSpellingLine' {
    It 'must-fire: a line holding the first spelling' {
        Get-SpellingFound ($fixture = @("$(Get-LowercaseToken) $script:firstSpelling $(Get-LowercaseToken)")) | Should -Be $fixture.Trim()
    }
    It 'must-fire: a line holding only another of the value''s spellings' {
        Get-SpellingFound ($fixture = @("$(Get-LowercaseToken) $script:secondSpelling")) | Should -Be $fixture.Trim()
    }
    It 'control: a line holding none of the spellings' {
        Get-SpellingFound @("$(Get-LowercaseToken) $(Get-UppercaseToken)") | Should -BeNullOrEmpty
    }
    It 'must-fire: the row names the line, the value''s category and the owner to call' {
        $lines = @((Get-LowercaseToken), $script:firstSpelling)
        $finding = Get-First @(Get-OnePlaceSpellingLine -Lines $lines -Value $script:value)
        ($finding.Line, $finding.Category, $finding.Disposition) | Should -Be @($lines.Count, ($script:onePlaceCategory -f $script:value.Name), $script:onePlaceDisposition)
    }
}

Describe 'Test-OnePlaceFile' {
    It 'must-scan: a file of a scanned kind' {
        Test-ValueFile (Get-ScannedName) | Should -BeTrue
    }
    It 'control: the first owner of the value' {
        Test-ValueFile $script:pythonOwner | Should -BeFalse
    }
    It 'control: another owner of the value' {
        Test-ValueFile $script:powerShellOwner | Should -BeFalse
    }
    It 'control: the settings file declaring the spellings' {
        Test-ValueFile $script:onePlaceSettingsFile | Should -BeFalse
    }
    It 'control: a file of no scanned kind' {
        Test-ValueFile "$(Get-LowercaseToken).$(Get-LowercaseToken)" | Should -BeFalse
    }
}
