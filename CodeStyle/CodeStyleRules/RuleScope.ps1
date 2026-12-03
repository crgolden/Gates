$script:testOnlyRules = @(19, 21)
$script:productionOnlyRules = @(27, 28)

function Test-RuleJudgesFile([int]$Rule, [string]$Area, [bool]$IsTest) {
    if ($script:testOnlyRules -contains $Rule) { return $IsTest }
    if ($Rule -eq 20) { return $IsTest -and $Area -ne 'test-e2e' }
    if ($Rule -eq 23) { return -not $IsTest }
    if ($script:productionOnlyRules -contains $Rule) { return $Area -eq 'prod' -and -not $IsTest }
    $true
}

function Get-ScanRepoName([string]$FullPath, [string]$Root, [string]$RepoPath, [string]$Repo) {
    if ($RepoPath -and $FullPath.StartsWith($RepoPath + '\', [StringComparison]::OrdinalIgnoreCase)) { return $Repo }
    $FullPath.Substring($Root.Length).TrimStart('\').Split('\')[0]
}

function Test-RuleScanItem([string]$FullName, [ValidateSet('Every', 'Directories', 'Default')][string]$Mode, [string]$CatalogPath) {
    switch ($Mode) {
        'Every' { -not (Test-ExcludedFolderPath -Path $FullName) }
        'Directories' { $FullName -ne $CatalogPath -and -not (Test-ExcludedFolderPath -Path $FullName) }
        default { -not (Test-ExcludedScanPath -Path $FullName) }
    }
}

function ConvertTo-RuleFileEntry([System.IO.FileInfo]$File, [string]$WorkspaceRoot, [string]$RepoPath, [string]$Repo) {
    $name = Get-ScanRepoName -FullPath $File.FullName -Root $WorkspaceRoot -RepoPath $RepoPath -Repo $Repo
    if ($name.StartsWith('.')) { return }
    $rel = $File.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')
    $area = Get-ScanArea -RelativePath $rel
    [pscustomobject]@{
        File     = $File
        Repo     = $name
        Rel      = $rel
        Area     = $area
        RepoRoot = if ($RepoPath) { $RepoPath } else { Join-Path $WorkspaceRoot $name }
        IsTest   = Test-TestFileName -Name $File.Name -Extension $File.Extension -Area $area
    }
}

function Get-RepoSettingsData([hashtable]$Cache, $Entry, [string]$FileName, [scriptblock]$Convert, [scriptblock]$Exists, [scriptblock]$Read) {
    if (-not $Cache.ContainsKey($Entry.Repo)) {
        $settingsPath = Join-Path $Entry.RepoRoot $FileName
        $Cache[$Entry.Repo] = if (& $Exists $settingsPath) { @(& $Convert (& $Read $settingsPath)) } else { @() }
    }
    @($Cache[$Entry.Repo])
}

function Select-RepoFileByName([object[]]$Entries, [string]$Name, [string]$Repo) {
    @($Entries | Where-Object { $_.File.Name -eq $Name -and $_.Repo -eq $Repo })[0]
}
