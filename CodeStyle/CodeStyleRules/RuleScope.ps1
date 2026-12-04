. (Join-Path $PSScriptRoot 'ScanExclusionRules.ps1')
. (Join-Path $PSScriptRoot 'WhereItRunsRules.ps1')
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:testLanguageRule = 19
$script:testTierRule = 20
$script:testSkipRule = 21
$script:onePlaceRule = 23
$script:testOnlyRules = @($script:testLanguageRule, $script:testSkipRule)
$script:productionOnlyRules = @($script:repoClimbRule, $script:machineBranchRule)
$script:scopedRules = $script:testOnlyRules + $script:testTierRule + $script:onePlaceRule + $script:productionOnlyRules
$script:everyScanMode = 'Every'
$script:directoriesScanMode = 'Directories'
$script:defaultScanMode = 'Default'
$script:hiddenFolderMark = '.'

function Test-RuleJudgesFile([int]$Rule, [string]$Area, [bool]$IsTest) {
    if ($script:testOnlyRules -contains $Rule) { return $IsTest }
    if ($Rule -eq $script:testTierRule) { return $IsTest -and $Area -ne $script:scanE2EArea }
    if ($Rule -eq $script:onePlaceRule) { return -not $IsTest }
    if ($script:productionOnlyRules -contains $Rule) { return $Area -eq $script:scanProductionArea -and -not $IsTest }
    $true
}

function Get-ScanRepoName([string]$FullPath, [string]$Root, [string]$RepoPath, [string]$Repo) {
    if ($RepoPath -and $FullPath.StartsWith($RepoPath + '\', [StringComparison]::OrdinalIgnoreCase)) { return $Repo }
    $FullPath.Substring($Root.Length).TrimStart('\').Split('\')[0]
}

function Test-RuleScanItem([string]$FullName, [ValidateSet('Every', 'Directories', 'Default')][string]$Mode, [string]$CatalogPath) {
    switch ($Mode) {
        $script:everyScanMode { -not (Test-ExcludedFolderPath -Path $FullName) }
        $script:directoriesScanMode { $FullName -ne $CatalogPath -and -not (Test-ExcludedFolderPath -Path $FullName) }
        default { -not (Test-ExcludedScanPath -Path $FullName) }
    }
}

function ConvertTo-RuleFileEntry([System.IO.FileInfo]$File, [string]$WorkspaceRoot, [string]$RepoPath, [string]$Repo) {
    $name = Get-ScanRepoName -FullPath $File.FullName -Root $WorkspaceRoot -RepoPath $RepoPath -Repo $Repo
    if ($name.StartsWith($script:hiddenFolderMark)) { return }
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
