Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RowCache.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Entry { [pscustomobject]@{ Repo = Get-UppercaseToken; Rel = Get-LowercaseToken } }
    function Get-EntryRow($Entry) { [pscustomobject]@{ Repo = $Entry.Repo; Path = $Entry.Rel; Snippet = Get-LowercaseToken } }
    function Get-EntryKey($Entry) { Get-RowCacheEntryIdentity -Repo $Entry.Repo -Path $Entry.Rel }
    function Invoke-Cached([object[]]$Entries, [scriptblock]$Judge, [hashtable]$Cached, [hashtable]$Kept) {
        @(Invoke-CachedEntryRule -Entries $Entries -Judge $Judge -KeyOf { param($Entry) Get-EntryKey $Entry } -Cached $Cached -Kept $Kept)
    }
}

Describe 'Invoke-CachedEntryRule' {
    BeforeEach {
        $script:judgedEntries = [Collections.Generic.List[object]]::new()
        $script:calls = [Collections.Generic.List[object]]::new()
        $script:judge = {
            param($Judged)
            $script:calls.Add([object[]]$Judged)
            foreach ($entry in $Judged) {
                $script:judgedEntries.Add($entry)
                Get-EntryRow $entry
            }
        }
        $script:kept = @{}
    }
    It 'must-reuse: an entry whose key is cached yields its cached rows' {
        $entry = Get-Entry
        $row = Get-EntryRow $entry
        Invoke-Cached -Entries @($entry) -Judge $script:judge -Cached @{ (Get-EntryKey $entry) = @($row) } -Kept $script:kept | Should -Be @($row)
    }
    It 'must-skip: an entry whose key is cached is not judged' {
        $entry = Get-Entry
        Invoke-Cached -Entries @($entry) -Judge $script:judge -Cached @{ (Get-EntryKey $entry) = @(Get-EntryRow $entry) } -Kept $script:kept
        $script:judgedEntries | Should -BeNullOrEmpty
    }
    It 'must-keep: a cached entry''s rows stay in the cache that is saved' {
        $entry = Get-Entry
        $row = Get-EntryRow $entry
        Invoke-Cached -Entries @($entry) -Judge $script:judge -Cached @{ (Get-EntryKey $entry) = @($row) } -Kept $script:kept
        $script:kept[(Get-EntryKey $entry)] | Should -Be @($row)
    }
    It 'must-judge: an entry with no cached key is judged' {
        $entry = Get-Entry
        Invoke-Cached -Entries @($entry) -Judge $script:judge -Cached @{} -Kept $script:kept
        $script:judgedEntries | Should -Be @($entry)
    }
    It 'must-yield: a judged entry''s rows are reported' {
        $entry = Get-Entry
        (Invoke-Cached -Entries @($entry) -Judge $script:judge -Cached @{} -Kept $script:kept).Path | Should -Be @($entry.Rel)
    }
    It 'must-cache: a judged entry''s rows are kept under its key' {
        $entry = Get-Entry
        $found = Invoke-Cached -Entries @($entry) -Judge $script:judge -Cached @{} -Kept $script:kept
        $script:kept[(Get-EntryKey $entry)] | Should -Be $found
    }
    It 'must-cache: a judged entry with no rows is kept as an empty list, so it is not judged again' {
        $entry = Get-Entry
        Invoke-Cached -Entries @($entry) -Judge { } -Cached @{} -Kept $script:kept
        $script:kept.ContainsKey((Get-EntryKey $entry)) | Should -BeTrue
        $script:kept[(Get-EntryKey $entry)] | Should -BeNullOrEmpty
    }
    It 'must-judge-once: every uncached entry goes to one call of the rule' {
        $first, $second = (Get-Entry), (Get-Entry)
        Invoke-Cached -Entries @($first, $second) -Judge $script:judge -Cached @{} -Kept $script:kept
        [Linq.Enumerable]::Single([object[]]$script:calls) | Should -Be @($first, $second)
    }
    It 'control: a row naming no judged entry keeps none of the call''s rows, so a crash row is never cached' {
        $entry = Get-Entry
        $stray = Get-EntryRow (Get-Entry)
        Invoke-Cached -Entries @($entry) -Judge { $stray } -Cached @{} -Kept $script:kept
        $script:kept.Keys | Should -BeNullOrEmpty
    }
    It 'control: a row naming no judged entry is still reported' {
        $entry = Get-Entry
        $stray = Get-EntryRow (Get-Entry)
        Invoke-Cached -Entries @($entry) -Judge { $stray } -Cached @{} -Kept $script:kept | Should -Be @($stray)
    }
}
