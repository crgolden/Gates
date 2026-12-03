#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RowCache.ps1')
    $script:files = @{}
    Mock Read-GateFileText {
        if (-not $script:files.ContainsKey($Path)) { throw [IO.FileNotFoundException]::new("Could not find file '$Path'.") }
        $script:files[$Path]
    }
    Mock Write-GateFileText { $script:files[$Path] = $Text }
    Mock New-GateDirectory { }
    function Get-RandomWord { [guid]::NewGuid().ToString('N') }
    function Get-ChangedCacheKey([hashtable]$Change = @{}) {
        $parts = @{ CodeDigest = 'code'; Rule = @(2, 1); Area = 'prod'; RelPath = 'Repo\a.cs'; TextDigest = 'text'; RepoDigest = 'repo' }
        foreach ($name in $Change.Keys) { $parts[$name] = $Change[$name] }
        Get-RowCacheKey @parts
    }
}

Describe 'the code-style catalog row cache' {
    It 'must-hit: a cache saved then read gives back each key''s rows' {
        $path = "C:\w\$(Get-RandomWord).json"
        $row = [pscustomobject]@{ Repo = 'Repo'; Path = 'Repo\a.cs'; Line = 3; Area = 'prod'; Rule = 2; Category = Get-RandomWord; Disposition = 'fix'; Snippet = '' }
        Save-RowCache -Path $path -Cache @{ key = @($row) }
        $read = Read-RowCache -Path $path
        ($read['key'][0].Category, $read['key'][0].Line) | Should -Be @($row.Category, 3)
    }
    It 'control: a missing cache reads as empty, so every file is scanned' {
        (Read-RowCache -Path "C:\w\$(Get-RandomWord).json").Count | Should -Be 0
    }
    It 'control: an unreadable cache reads as empty' {
        $path = "C:\w\$(Get-RandomWord).json"
        $script:files[$path] = Get-RandomWord
        (Read-RowCache -Path $path).Count | Should -Be 0
    }
    It 'control: a cache that cannot be written is left unwritten, and the scan goes on' {
        Mock Write-GateFileText { throw [UnauthorizedAccessException]::new('denied') }
        { Save-RowCache -Path "C:\w\$(Get-RandomWord).json" -Cache @{ key = @() } } | Should -Not -Throw
    }
    It 'must-miss: a change to the catalog code gives another key' {
        $Change = @{ CodeDigest = 'other' }
        Get-ChangedCacheKey -Change $Change | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the rule set gives another key' {
        $Change = @{ Rule = @(1) }
        Get-ChangedCacheKey -Change $Change | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the area gives another key' {
        $Change = @{ Area = 'test-unit' }
        Get-ChangedCacheKey -Change $Change | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the path gives another key' {
        $Change = @{ RelPath = 'Repo\b.cs' }
        Get-ChangedCacheKey -Change $Change | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the file''s text gives another key' {
        $Change = @{ TextDigest = 'other' }
        Get-ChangedCacheKey -Change $Change | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to any file of the repo gives another key' {
        $Change = @{ RepoDigest = 'other' }
        Get-ChangedCacheKey -Change $Change | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'control: the same rules in another order give the same key' {
        Get-ChangedCacheKey -Change @{ Rule = @(1, 2) } | Should -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: an edit to any file of the repo changes its digest' {
        Get-RepoScanDigest -Entries @{ 'Repo\a.cs' = '10:1' } | Should -Not -Be (Get-RepoScanDigest -Entries @{ 'Repo\a.cs' = '10:2' })
    }
    It 'must-miss: an edit to any catalog code file changes the code digest' {
        $script:files['C:\w\a.ps1'] = Get-RandomWord
        $before = Get-CatalogCodeDigest -Path @('C:\w\a.ps1')
        $script:files['C:\w\a.ps1'] = Get-RandomWord
        Get-CatalogCodeDigest -Path @('C:\w\a.ps1') | Should -Not -Be $before
    }
}
