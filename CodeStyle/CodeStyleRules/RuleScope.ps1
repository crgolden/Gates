Set-StrictMode -Version Latest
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
$script:styleCatalogScannedLine = 'Scanned {0} files. Wrote {1} rows to {2}'
$script:hiddenFolderMark = '.'
$script:catalogCrashCategory = 'rule-crashed'
$script:catalogCrashDisposition = 'fix-the-rule'
$script:catalogCrashArea = 'catalog'
$script:catalogCrashSnippetFormat = '{0}: {1}'
$script:catalogNoRule = 0
$script:catalogNoLine = 0
$script:catalogRulePhase = 'rule {0}'
$script:catalogFilePhase = 'line rules {0}'
$script:catalogPhaseRulePattern = [regex]::new('^' + ([regex]::Escape($script:catalogRulePhase) -replace '\\\{0}', '(?<rule>\d+)') + '$')
$script:catalogCrashFramePattern = [regex]::new('(?m)^at [^,\r\n]*, (?<file>[^\r\n]+?): line (?<line>\d+)\r?$')
$script:catalogFrameFileGroup = 'file'
$script:catalogFrameLineGroup = 'line'
$script:catalogPhaseRuleGroup = 'rule'
$script:workspacePathSeparator = [char]'\'

function Invoke-CatalogPhase([scriptblock]$Body, [scriptblock]$OnCrash) {
    try { & $Body }
    catch { & $OnCrash $_ }
}

function ConvertTo-CatalogCrashRow([string]$Repo, [string]$Phase, [string]$Message, [string]$Trace) {
    $phaseRule = $script:catalogPhaseRulePattern.Match($Phase)
    $frame = $script:catalogCrashFramePattern.Match($Trace)
    [pscustomobject]@{
        Repo        = $Repo
        Path        = $(if ($frame.Success) { $frame.Groups[$script:catalogFrameFileGroup].Value } else { $Phase })
        Line        = $(if ($frame.Success) { [int]$frame.Groups[$script:catalogFrameLineGroup].Value } else { $script:catalogNoLine })
        Area        = $script:catalogCrashArea
        Rule        = $(if ($phaseRule.Success) { [int]$phaseRule.Groups[$script:catalogPhaseRuleGroup].Value } else { $script:catalogNoRule })
        Category    = $script:catalogCrashCategory
        Disposition = $script:catalogCrashDisposition
        Snippet     = $script:catalogCrashSnippetFormat -f $Phase, $Message
    }
}

function Test-CatalogRowCrashFree([object[]]$Rows) {
    -not @($Rows | Where-Object { $_.Category -eq $script:catalogCrashCategory }).Count
}

function Test-RuleJudgesFile([int]$Rule, [string]$Area, [bool]$IsTest) {
    if ($script:testOnlyRules -contains $Rule) { return $IsTest }
    if ($Rule -eq $script:testTierRule) { return $IsTest -and $Area -ne $script:scanE2EArea }
    if ($Rule -eq $script:onePlaceRule) { return -not $IsTest }
    if ($script:productionOnlyRules -contains $Rule) { return $Area -eq $script:scanProductionArea -and -not $IsTest }
    $true
}

function Get-ScanRepoName([string]$FullPath, [string]$Root, [string]$RepoPath, [string]$Repo) {
    if ($RepoPath -and $FullPath.StartsWith($RepoPath + '\', [StringComparison]::OrdinalIgnoreCase)) { return $Repo }
    $repoName, $null = $FullPath.Substring($Root.Length).TrimStart($script:workspacePathSeparator).Split($script:workspacePathSeparator)
    $repoName
}

function Test-RuleScanItem([string]$FullName, [ValidateSet('Every', 'Directories', 'Default')][string]$Mode, [string]$CatalogPath) {
    switch ($Mode) {
        $script:everyScanMode { -not (Test-ExcludedFolderPath -Path $FullName) }
        $script:directoriesScanMode { $FullName -ne $CatalogPath -and -not (Test-ExcludedFolderPath -Path $FullName) }
        default { -not (Test-ExcludedScanPath -Path $FullName) }
    }
}

function ConvertTo-RuleFileEntry([string]$Path, [string]$WorkspaceRoot, [string]$RepoPath, [string]$Repo) {
    $file = ConvertTo-ScanFile -Path $Path
    $name = Get-ScanRepoName -FullPath $Path -Root $WorkspaceRoot -RepoPath $RepoPath -Repo $Repo
    if ($name.StartsWith($script:hiddenFolderMark)) { return }
    $rel = $Path.Substring($WorkspaceRoot.Length).TrimStart('\')
    $area = Get-ScanArea -RelativePath $rel
    [pscustomobject]@{
        File     = $file
        Repo     = $name
        Rel      = $rel
        Area     = $area
        RepoRoot = if ($RepoPath) { $RepoPath } else { Join-Path $WorkspaceRoot $name }
        IsTest   = Test-TestFileName -Name $file.Name -Extension $file.Extension -Area $area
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
    $first, $null = @($Entries | Where-Object { $_.File.Name -eq $Name -and $_.Repo -eq $Repo })
    $first
}
