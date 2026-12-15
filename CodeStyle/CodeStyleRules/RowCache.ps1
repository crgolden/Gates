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
