#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RowCache.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:files = @{}
    Mock Read-GateFileText {
        if (-not $script:files.ContainsKey($Path)) { throw [IO.FileNotFoundException]::new() }
        $script:files[$Path]
    }
    Mock Write-GateFileText { $script:files[$Path] = $Text }
    Mock New-GateDirectory { }
    function Get-CachePath { Join-Path $TestDrive (Get-LowercaseToken) }
    function Get-ChangedCacheKey([hashtable]$Change = @{}) {
        $parts = $script:parts.Clone()
        foreach ($name in $Change.Keys) { $parts[$name] = $Change[$name] }
        Get-RowCacheKey @parts
    }
}

Describe 'the code-style catalog row cache' {
    BeforeEach {
        $script:firstRule, $script:secondRule = (Get-GeneratedNumber), (Get-GeneratedNumber)
        $script:parts = @{
            CodeDigest = Get-LowercaseToken
            Rule       = @($script:firstRule, $script:secondRule)
            Area       = Get-LowercaseToken
            RelPath    = Get-LowercaseToken
            TextDigest = Get-LowercaseToken
            RepoDigest = Get-LowercaseToken
        }
    }
    It 'must-hit: a cache saved then read gives back each key''s rows' {
        $path = Get-CachePath
        $key = Get-LowercaseToken
        $row = [pscustomobject]@{ Repo = Get-UppercaseToken; Path = Get-LowercaseToken; Line = Get-GeneratedNumber; Area = Get-LowercaseToken
            Rule = Get-GeneratedNumber; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken; Snippet = Get-LowercaseToken }
        Save-RowCache -Path $path -Cache @{ $key = @($row) }
        $read = Read-RowCache -Path $path
        ($read[$key].Category, $read[$key].Line) | Should -Be @($row.Category, $row.Line)
    }
    It 'control: a missing cache reads as empty, so every file is scanned' {
        (Read-RowCache -Path (Get-CachePath)) | Should -BeNullOrEmpty
    }
    It 'control: an unreadable cache reads as empty' {
        $path = Get-CachePath
        $script:files[$path] = Get-LowercaseToken
        (Read-RowCache -Path $path) | Should -BeNullOrEmpty
    }
    It 'control: a cache that cannot be written is left unwritten, and the scan goes on' {
        Mock Write-GateFileText { throw [UnauthorizedAccessException]::new() }
        { Save-RowCache -Path (Get-CachePath) -Cache @{ (Get-LowercaseToken) = @() } } | Should -Not -Throw
    }
    It 'must-miss: a change to the catalog code gives another key' {
        Get-ChangedCacheKey -Change @{ CodeDigest = Get-LowercaseToken } | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the rule set gives another key' {
        Get-ChangedCacheKey -Change @{ Rule = @($script:firstRule) } | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the area gives another key' {
        Get-ChangedCacheKey -Change @{ Area = Get-LowercaseToken } | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the path gives another key' {
        Get-ChangedCacheKey -Change @{ RelPath = Get-LowercaseToken } | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the file''s text gives another key' {
        Get-ChangedCacheKey -Change @{ TextDigest = Get-LowercaseToken } | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: a change to the repo digest gives another key' {
        Get-ChangedCacheKey -Change @{ RepoDigest = Get-LowercaseToken } | Should -Not -Be (Get-ChangedCacheKey)
    }
    It 'control: the same rules in another order give the same key' {
        Get-ChangedCacheKey -Change @{ Rule = @($script:secondRule, $script:firstRule) } | Should -Be (Get-ChangedCacheKey)
    }
    It 'must-miss: an edit to any file of the repo changes its digest' {
        $relPath = Get-LowercaseToken
        Get-RepoScanDigest -Entries @{ $relPath = Get-LowercaseToken } | Should -Not -Be (Get-RepoScanDigest -Entries @{ $relPath = Get-LowercaseToken })
    }
    It 'must-miss: a C# file''s key carries the repo digest, since its rows read the repo''s C# facts' {
        $digest = Get-LowercaseToken
        Get-FileRepoDigest -Extension $script:csharpSourceExtension -RepoDigest $digest | Should -Be $digest
    }
    It 'must-hit: a file of any other language keeps its key when another file of the repo changes' {
        Get-FileRepoDigest -Extension $script:pythonModuleExtension -RepoDigest (Get-LowercaseToken) | Should -BeNullOrEmpty
    }
    It 'must-count: every C# input of a repo counts toward its digest, in any case' {
        @($script:repoCSharpInputExtensions | ForEach-Object { Test-RepoDigestInput -Extension $_.ToUpperInvariant() }) | Should -Not -Contain $false
    }
    It 'control: a file of another language is no C# input' {
        Test-RepoDigestInput -Extension $script:powerShellScriptExtension | Should -BeFalse
    }
    It 'must-miss: an edit to any catalog code file changes the code digest' {
        $path = Get-CachePath
        $script:files[$path] = Get-LowercaseToken
        $before = Get-CatalogCodeDigest -Path @($path)
        $script:files[$path] = Get-LowercaseToken
        Get-CatalogCodeDigest -Path @($path) | Should -Not -Be $before
    }
}
