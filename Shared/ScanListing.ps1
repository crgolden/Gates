Set-StrictMode -Version Latest
$script:scanItemListings = @{}

function Get-ScanRepoRoot([string]$ScanRoot) {
    if (Test-GatePath -Path (Join-Path $ScanRoot $script:gitFolder)) { return , @($ScanRoot) }
    return , @(Get-GateChildDirectory -Path $ScanRoot | Where-Object { Test-GatePath -Path (Join-Path $_ $script:gitFolder) })
}

function Get-ScanRepoListing([string]$ScanRoot) {
    if (-not $script:scanItemListings.ContainsKey($ScanRoot)) {
        $script:scanItemListings[$ScanRoot] = @(foreach ($root in (Get-ScanRepoRoot -ScanRoot $ScanRoot)) {
                $listed = [string[]]@(Get-GateRepoFile -RepoPath $root)
                if ($listed.Count) { ConvertTo-RepoListing -Root $root -Listed $listed }
            })
    }
    , @($script:scanItemListings[$ScanRoot])
}

function Get-ScanItem([string]$ScanRoot, [string]$Filter = '*') {
    $listings = Get-ScanRepoListing -ScanRoot $ScanRoot
    $paths = [string[]]@($listings | ForEach-Object { $_.Paths })
    $listed = @(if ($paths.Count) { Get-GateFileItem -Path $paths | Where-Object { $_ -is [IO.FileInfo] -and $_.Name -like $Filter } })
    $loose = @(if (-not (Test-UnderListedRoot -Path (Join-Path $ScanRoot $script:gitFolder) -Listings $listings)) {
            Find-GateFileItem -Root $ScanRoot -Filter $Filter | Where-Object { -not (Test-UnderListedRoot -Path $_.FullName -Listings $listings) }
        })
    @($listed) + @($loose)
}
