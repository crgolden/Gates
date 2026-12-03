BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\OnePlaceRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:folder = Get-LowercaseToken
    $script:pythonOwner = '{0}.py' -f (Get-LowercaseToken)
    $script:powerShellOwner = '{0}.ps1' -f (Get-UppercaseToken)
    $script:value = [pscustomobject]@{
        Name      = Get-LowercaseToken
        Owners    = @($script:pythonOwner, $script:powerShellOwner)
        Spellings = @(('(?i)LOCALAPPDATA%?[\s''"\\/,()\[\]]*Temp[\s''"\\/,()\[\]]+{0}\b' -f $script:folder), ('(?i)(?<!~[\\/])AppData[\\/]+Local[\\/]+Temp[\\/]+{0}\b' -f $script:folder))
    }
    function Get-SpellingCount([string[]]$Lines) { @(Get-OnePlaceSpellingLine -Lines $Lines -Value $script:value).Count }
    function Test-ValueFile([string]$Name) { Test-OnePlaceFile -File ([IO.FileInfo]::new(('C:\{0}\{1}' -f (Get-LowercaseToken), $Name))) -Value $script:value }
}

Describe 'ConvertTo-OnePlaceValue' {
    It 'must-read: an entry naming its owners and spellings' {
        $name = Get-LowercaseToken
        @(ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Name = $name; Owners = @($script:pythonOwner); Spellings = @($script:folder) }) }).Name | Should -Be @($name)
    }
    It 'must-read: settings with no OnePlace entry declare no value' {
        @(ConvertTo-OnePlaceValue @{}).Count | Should -Be 0
    }
    It 'must-refuse: an entry with no owners' {
        { ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Name = (Get-LowercaseToken); Spellings = @($script:folder) }) } } | Should -Throw '*names its Name, its Owners and its Spellings*'
    }
    It 'must-refuse: an entry with no spellings' {
        { ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Name = (Get-LowercaseToken); Owners = @($script:pythonOwner) }) } } | Should -Throw '*names its Name, its Owners and its Spellings*'
    }
    It 'must-refuse: an entry with no name' {
        { ConvertTo-OnePlaceValue @{ OnePlace = @(@{ Owners = @($script:pythonOwner); Spellings = @($script:folder) }) } } | Should -Throw '*names its Name, its Owners and its Spellings*'
    }
}

Describe 'Get-OnePlaceSpellingLine' {
    It 'must-fire: the environment variable and Temp in a doc' {
        Get-SpellingCount @(('facts go to `%LOCALAPPDATA%\Temp\{0}\{1}`' -f $script:folder, (Get-LowercaseToken))) | Should -Be 1
    }
    It 'must-fire: a PowerShell Join-Path of the variable and Temp' {
        Get-SpellingCount @(('$root = Join-Path $env:LOCALAPPDATA ''Temp\{0}\{1}''' -f $script:folder, (Get-LowercaseToken))) | Should -Be 1
    }
    It 'must-fire: a Python join of the variable and Temp' {
        Get-SpellingCount @(('root = os.path.join(os.environ["LOCALAPPDATA"], "Temp", "{0}")' -f $script:folder)) | Should -Be 1
    }
    It 'must-fire: a profile path spelled out to the folder' {
        Get-SpellingCount @(('C:\Users\%USERNAME%\AppData\Local\Temp\{0}\{1}' -f $script:folder, (Get-LowercaseToken))) | Should -Be 1
    }
    It 'control: an allow rule names the folder by its settings text' {
        Get-SpellingCount @(('the `Read(~/AppData/Local/Temp/{0}/**)` rule covers it' -f $script:folder)) | Should -Be 0
    }
    It 'control: the value named by its owner function' {
        Get-SpellingCount @(('$root = Join-Path (Get-{0}) ''{1}''' -f (Get-UppercaseToken), (Get-LowercaseToken))) | Should -Be 0
    }
    It 'control: another folder beside it under the variable''s Temp' {
        Get-SpellingCount @(('$root = Join-Path $env:LOCALAPPDATA ''Temp\{0}{1}''' -f (Get-LowercaseToken), $script:folder)) | Should -Be 0
    }
    It 'must-fire: the row names the line, the value''s category and the owner to call' {
        $finding = @(Get-OnePlaceSpellingLine -Lines @((Get-LowercaseToken), ('%LOCALAPPDATA%\Temp\{0}' -f $script:folder)) -Value $script:value)[0]
        "$($finding.Line) $($finding.Category) $($finding.Disposition)" | Should -Be ('2 {0}-spelled-out call-the-owner' -f $script:value.Name)
    }
}

Describe 'Test-OnePlaceFile' {
    It 'must-scan: a Python module' {
        Test-ValueFile ('{0}.py' -f (Get-LowercaseToken)) | Should -BeTrue
    }
    It 'must-scan: a PowerShell script' {
        Test-ValueFile ('{0}.ps1' -f (Get-UppercaseToken)) | Should -BeTrue
    }
    It 'must-scan: a doc' {
        Test-ValueFile ('{0}.md' -f (Get-UppercaseToken)) | Should -BeTrue
    }
    It 'must-scan: a Mermaid diagram' {
        Test-ValueFile ('{0}.mmd' -f (Get-LowercaseToken)) | Should -BeTrue
    }
    It 'control: the Python owner of the value' {
        Test-ValueFile $script:pythonOwner | Should -BeFalse
    }
    It 'control: the PowerShell owner of the value' {
        Test-ValueFile $script:powerShellOwner | Should -BeFalse
    }
    It 'control: the settings file declaring the spellings' {
        Test-ValueFile $script:onePlaceSettingsFile | Should -BeFalse
    }
    It 'control: a data file' {
        Test-ValueFile ('{0}.json' -f (Get-LowercaseToken)) | Should -BeFalse
    }
}
