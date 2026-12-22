Set-StrictMode -Version Latest
$script:rowCacheJsonDepth = 4

function Get-TextDigest([string]$Text) {
    return [Convert]::ToHexString([System.Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($Text)))
}

function Get-CatalogCodeDigest([string[]]$Path) {
    $parts = foreach ($file in @($Path | Sort-Object)) { Get-TextDigest -Text (Read-GateFileText -Path $file) }
    return Get-TextDigest -Text ($parts -join "`n")
}

function Get-RepoScanDigest([hashtable]$Entries) {
    $parts = foreach ($relPath in @($Entries.Keys | Sort-Object)) { "$relPath=$($Entries[$relPath])" }
    return Get-TextDigest -Text ($parts -join "`n")
}

function Test-RepoDigestInput([string]$Extension) {
    $script:repoCSharpInputExtensions -contains $Extension.ToLowerInvariant()
}

function Get-FileRepoDigest([string]$Extension, [AllowNull()][string]$RepoDigest) {
    if ($Extension -eq $script:csharpSourceExtension) { return $RepoDigest }
    return $null
}

function Get-RowCacheKey {
    param([string]$CodeDigest, [int[]]$Rule, [string]$Area, [string]$RelPath, [string]$TextDigest, [string]$RepoDigest)
    return @($CodeDigest, (@($Rule | Sort-Object) -join ','), $Area, $RelPath, $TextDigest, $RepoDigest) -join '|'
}

$script:rowCacheEntryIdentityFormat = '{0}|{1}'

function Get-RowCacheEntryIdentity([string]$Repo, [string]$Path) {
    $script:rowCacheEntryIdentityFormat -f $Repo, $Path
}

function Invoke-CachedEntryRule {
    param([object[]]$Entries, [scriptblock]$Judge, [scriptblock]$KeyOf, [hashtable]$Cached, [hashtable]$Kept)
    $missed = [Collections.Generic.List[object]]::new()
    $keys = @{}
    foreach ($entry in @($Entries | Where-Object { $_ })) {
        $key = & $KeyOf $entry
        if ($Cached.ContainsKey($key)) {
            $Kept[$key] = $Cached[$key]
            $Cached[$key]
            continue
        }
        $keys[(Get-RowCacheEntryIdentity -Repo $entry.Repo -Path $entry.Rel)] = $key
        $missed.Add($entry)
    }
    if (-not $missed.Count) { return }
    $judged = @(& $Judge $missed.ToArray())
    $judged
    $byEntry = @{}
    foreach ($identity in $keys.Keys) { $byEntry[$identity] = [Collections.Generic.List[object]]::new() }
    foreach ($row in $judged) {
        $identity = Get-RowCacheEntryIdentity -Repo $row.Repo -Path $row.Path
        if (-not $byEntry.ContainsKey($identity)) { return }
        $byEntry[$identity].Add($row)
    }
    foreach ($identity in $byEntry.Keys) { $Kept[$keys[$identity]] = $byEntry[$identity].ToArray() }
}

function Read-RowCache([string]$Path) {
    $cache = @{}
    try { $stored = Read-GateFileText -Path $Path -ErrorAction Stop | ConvertFrom-Json -AsHashtable }
    catch { return $cache }
    if ($stored -isnot [hashtable]) { return $cache }
    foreach ($key in $stored.Keys) { $cache[$key] = @($stored[$key] | ForEach-Object { [pscustomobject]$_ }) }
    return $cache
}

function Save-RowCache([string]$Path, [hashtable]$Cache) {
    try {
        New-GateDirectory -Path (Split-Path -Parent $Path) -ErrorAction Stop
        Write-GateFileText -Path $Path -Text (ConvertTo-Json -InputObject $Cache -Depth $script:rowCacheJsonDepth -Compress) -ErrorAction Stop
    }
    catch { return }
}
