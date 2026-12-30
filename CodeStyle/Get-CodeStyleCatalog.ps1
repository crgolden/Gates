[CmdletBinding()]
param(
    [string]$WorkspaceRoot,
    [Parameter(Mandatory)][string]$OutputPath,
    [int[]]$Rule,
    [string]$Repo,
    [string]$RepoPath,
    [string]$Only,
    [string]$PathsFile,
    [string]$FleetManifest
)
Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
$script:styleCatalogFailedLine = 'CODE-STYLE CATALOG: FAILED ({0})'
$script:styleCatalogOnlyRefusal = "CODE-STYLE CATALOG: FAILED (-Only names one rule this catalog checks, one of {0}; got '{1}')"
$script:styleCatalogScanStart = 'Scanning {0} for CODE-STYLE.md rule violations (rules: {1}) ...'
$script:styleCatalogProgressLine = '  {0} / {1} files scanned...'
$script:styleCatalogRuleJoin = ', '
$script:styleCatalogFailLine = 'FAIL  {0}:{1} {2}/{3} {4}'
$script:styleCatalogCaseCount = '1 case(s)'
$script:styleCatalogOnlyResult = 'CODE-STYLE CATALOG: rule {0}, {1} failing row(s); the full CSV is {2}'
$script:styleCatalogByRuleHeading = '=== by rule and disposition ==='
$script:styleCatalogByRepoHeading = '=== by repo ==='
$script:styleCatalogGroupSeparator = ','
$script:styleCatalogRuleColumn = 'Rule/Disposition'
$script:styleCatalogExceptionLine = '  Exception: {0}'
$script:styleCatalogRuleParameter = 'Rule'
$script:styleCatalogOnlyPattern = '^\d+$'
$script:styleCatalogSharedFolder = 'Shared'
$script:styleCatalogScopeHelperFile = 'ScanScopeHelper.ps1'
$script:styleCatalogPureCommandFile = 'PureCommands.ps1'
$script:styleCatalogMissingRoot = "WorkspaceRoot '{0}' does not exist. Pass -WorkspaceRoot or -RepoPath naming the folder to scan."
$script:styleCatalogGitFolder = '.git'
$script:styleCatalogCSharpFilter = '*.cs'
$script:styleCatalogMissingRepo = "Repo '{0}' is not a directory under {1}."
$script:styleCatalogName = 'Code-style catalog'
$script:styleCatalogFirstArgument = 0
$script:styleCatalogDefaultRules = @(1, 2, 3, 4, 5, 8, 9, 10, 11, 12, 13, 14, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31)
$script:styleCatalogCopyPhase = 'copied production text'
$script:styleCatalogPythonPhase = 'Python test data and logic'
$script:styleCatalogRowCacheFile = 'code-style-catalog-rows.json'
$script:styleCatalogRulesFolder = 'CodeStyleRules'
$script:styleCatalogRuleFilter = '*.ps1'
$script:styleCatalogLinePhase = 'line rules'
$script:styleCatalogProgressEvery = 500
$script:styleCatalogNoneScanned = 0
$script:styleCatalogProgressRemainder = 0
$script:styleCatalogEveryMode = 'Every'
$script:styleCatalogDirectoriesMode = 'Directories'
$script:styleCatalogDefaultMode = 'Default'
$script:styleCatalogEntryPhase = 'rule entries'
$script:styleCatalogEntryKeyFormat = 'entry {0}|{1}|{2}|{3}'
$script:styleCatalogKeyLineJoin = "`n"
$script:styleCatalogJudgeKey = 'Judge'
$script:styleCatalogDirectoriesKey = 'Directories'
$script:styleCatalogKeepKey = 'Keep'
if (-not $PSBoundParameters.ContainsKey($script:styleCatalogRuleParameter)) { $Rule = $script:styleCatalogDefaultRules }

function Show-CatalogFailure([System.Management.Automation.ErrorRecord]$ErrorRecord) {
    Show-GateConsoleLine -Text ($script:styleCatalogFailedLine -f $ErrorRecord.Exception.Message)
    Show-GateConsoleLine -Text $ErrorRecord.InvocationInfo.PositionMessage
    Show-GateConsoleLine -Text $ErrorRecord.ScriptStackTrace
}

function Show-OnlyRuleRefusal([int[]]$Rules, [string]$Only) {
    Show-GateConsoleLine -Text ($script:styleCatalogOnlyRefusal -f ($Rules -join $script:styleCatalogRuleJoin), $Only)
}

function Show-ScanStart([string]$WorkspaceRoot, [int[]]$Rules) {
    Show-GateConsoleLine -Text ($script:styleCatalogScanStart -f $WorkspaceRoot, ($Rules -join $script:styleCatalogRuleJoin))
}

function Show-ScanProgress([int]$Scanned, [int]$Total) {
    Show-GateConsoleLine -Text ($script:styleCatalogProgressLine -f $Scanned, $Total)
}

$script:phaseTimingLine = '  {0}: {1:N1}s, {2} row(s)'

function Show-PhaseTiming([string]$Phase, [TimeSpan]$Elapsed, [int]$Rows) {
    Show-GateConsoleLine -Text ($script:phaseTimingLine -f $Phase, $Elapsed.TotalSeconds, $Rows)
}

$script:phaseCrashLine = '  {0}: CRASHED ({1})'

function Invoke-TimedPhase([string]$Phase, [scriptblock]$Body) {
    $before = $rows.Count
    $clock = [Diagnostics.Stopwatch]::StartNew()
    Invoke-CatalogPhase -Body $Body -OnCrash {
        param($Crash)
        Show-GateConsoleLine -Text ($script:phaseCrashLine -f $Phase, $Crash.Exception.Message)
        ConvertTo-CatalogCrashRow -Repo $script:catalogRepo -Phase $Phase -Message $Crash.Exception.Message -Trace ([string]$Crash.ScriptStackTrace) | Add-Row
    }
    $clock.Stop()
    Show-PhaseTiming -Phase $Phase -Elapsed $clock.Elapsed -Rows ($rows.Count - $before)
}

function Show-OnlyRuleResult([object[]]$Failing, [string]$Only, [string]$OutputPath) {
    foreach ($row in $Failing) { Show-GateConsoleLine -Text ($script:styleCatalogFailLine -f $row.Path, $row.Line, $row.Category, $row.Disposition, ([string]$row.Snippet).Trim()) }
    Show-GateConsoleLine -Text $script:styleCatalogCaseCount
    Show-GateConsoleLine -Text ($script:styleCatalogOnlyResult -f $Only, $Failing.Count, $OutputPath)
}

function Show-CatalogSummary {
    param(
        [int]$Total,
        [object[]]$Rows,
        [string]$OutputPath,
        [int[]]$Rules
    )
    Show-GateConsoleLine
    Show-GateConsoleLine -Text ($script:styleCatalogScannedLine -f $Total, $Rows.Count, $OutputPath)
    Show-GateConsoleLine
    Show-GateConsoleLine -Text $script:styleCatalogByRuleHeading
    $Rows | Group-Object Rule, Disposition |
        Sort-Object { $ruleText, $null = $_.Name -split $script:styleCatalogGroupSeparator; [int]$ruleText.Trim() }, Name |
        Select-Object @{n = $script:styleCatalogRuleColumn; e = { $_.Name } }, Count |
        Format-Table -AutoSize
    Show-GateConsoleLine -Text $script:styleCatalogByRepoHeading
    $Rows | Group-Object Repo | Sort-Object Count -Descending |
        Select-Object Name, Count | Format-Table -AutoSize
    foreach ($rule in $Rules) {
        $extensions = @(Get-RuleArmExtension -Rule $rule | Sort-Object -Unique)
        if ($extensions.Count) { Show-GateConsoleLine -Text ($script:ruleReadsFormat -f $rule, ($extensions -join $script:ruleReadsJoin)) }
    }
    foreach ($note in $script:ruleScopeNotes) {
        if ($Rules -contains $note.Rule) { Show-GateConsoleLine -Text ($script:styleCatalogExceptionLine -f $note.Text) }
    }
}

$script:ruleReadsFormat = '  Reads: rule {0} reads {1}.'
$script:ruleReadsJoin = ', '
$script:ruleScopeNotes = @(
    @{ Rule = 11; Text = "rule 11's copied-production-text check also reads Python (.py) test and production code." }
    @{ Rule = 13; Text = 'rule 13 skips the logger calls of a file its repo''s code-style.psd1 lists under RecordedLogging, while the doc that entry names still names the file.' }
    @{ Rule = 20; Text = 'rule 20 reads every test file outside the e2e area, and judges an integration test that starts no process in Python and PowerShell.' }
    @{ Rule = 22; Text = 'rule 22 reads only the repo-root gate files, the package and Angular manifests, the CI environment file and the test-runner configs, outside .github.' }
    @{ Rule = 23; Text = "rule 23 reads only non-test files of a repo whose code-style.psd1 declares a OnePlace value, and skips that value's owners." }
    @{ Rule = 24; Text = 'rule 24 skips adapters, entry bootstraps and gate entries, reads C# only in a unit test project, and reads nothing in the e2e and integration areas.' }
    @{ Rule = 26; Text = 'rule 26 reads only a repo whose code-style.psd1 declares a Retired word, tests included.' }
    @{ Rule = 25; Text = "rule 25 reads every *.Tests.ps1 file a Pester step of its repo's gate.steps.psd1 runs." }
    @{ Rule = 27; Text = 'rule 27 reads only files outside the test areas.' }
    @{ Rule = 28; Text = 'rule 28 reads only files outside the test areas.' }
    @{ Rule = 29; Text = 'rule 29 reads every text file of a repo whose fleet manifest row is PUBLIC, tests and fixtures included.' }
    @{ Rule = 14; Text = 'rule 14 reads whole stylesheets, and only the <style> blocks and style attributes of markup files.' }
)

$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
trap {
    Show-CatalogFailure -ErrorRecord $_
    break
}

. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
if ([string]::IsNullOrWhiteSpace($WorkspaceRoot)) { $WorkspaceRoot = Get-GateFolder }

if ($Only) {
    if ($Only -notmatch $script:styleCatalogOnlyPattern -or [int]$Only -notin $Rule) {
        Show-OnlyRuleRefusal -Rules $Rule -Only $Only
        exit $script:commandFailed
    }
    $Rule = @([int]$Only)
}

. "$PSScriptRoot\..\Shared\ScanScopeHelper.ps1"
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
. "$PSScriptRoot\..\Shared\ScanListing.ps1"
. "$PSScriptRoot\..\Shared\PureCommands.ps1"
$sharedFolder = Join-Path (Split-Path -Parent $PSScriptRoot) $script:styleCatalogSharedFolder
$scanScopeHelper = Join-Path $sharedFolder $script:styleCatalogScopeHelperFile
$pureCommandList = Join-Path $sharedFolder $script:styleCatalogPureCommandFile

if ($RepoPath) {
    $RepoPath = Get-GateItemPath -Path $RepoPath
    if (-not $Repo) { $Repo = Split-Path -Leaf $RepoPath }
    $WorkspaceRoot = Split-Path -Parent $RepoPath
}
if (-not (Test-GateDirectory -Path $WorkspaceRoot)) {
    throw ($script:styleCatalogMissingRoot -f $WorkspaceRoot)
}
$WorkspaceRoot = Get-GateItemPath -Path $WorkspaceRoot
$script:catalogRepo = if ($Repo) { $Repo } else { Split-Path -Leaf $WorkspaceRoot }

. (Join-Path $PSScriptRoot 'CodeStyleRules\ScanExclusionRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\RuleScope.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\TestDataRules.ps1')

$rows = New-Object System.Collections.Generic.List[object]

function Test-Excluded([string]$Path) {
    Test-ExcludedScanPath -Path $Path
}

function Get-RepoRootForFile([string]$repo, [string]$relPath) {
    $dir = Split-Path -Parent (Join-Path $WorkspaceRoot $relPath)
    while ($dir.StartsWith($WorkspaceRoot, [StringComparison]::OrdinalIgnoreCase)) {
        if (Test-GatePath -Path (Join-Path $dir $script:styleCatalogGitFolder)) { return $dir }
        $parent = Split-Path -Parent $dir
        if ($parent -eq $dir) { break }
        $dir = $parent
    }
    return (Join-Path $WorkspaceRoot $repo)
}

$script:StringTypeFactCache = @{}

function Get-RepoStringTypeFact([string]$repo, [string]$relPath) {
    $repoRoot = Get-RepoRootForFile -repo $repo -relPath $relPath
    if (-not $script:StringTypeFactCache.ContainsKey($repoRoot)) {
        $projects = @(Get-ScanItem -ScanRoot $repoRoot -Filter (Get-ProjectFileFilter) |
                Where-Object { -not (Test-Excluded -Path $_.FullName) } | ForEach-Object { Read-GateFileText -Path $_.FullName -ErrorAction SilentlyContinue })
        $sources = @(Get-ScanItem -ScanRoot $repoRoot -Filter $script:styleCatalogCSharpFilter |
                Where-Object { -not (Test-Excluded -Path $_.FullName) } | ForEach-Object {
                [pscustomobject]@{ Rel = $_.FullName.Substring($WorkspaceRoot.Length).TrimStart('\'); Text = Read-GateFileText -Path $_.FullName -ErrorAction SilentlyContinue }
            } | Where-Object Text)
        $script:StringTypeFactCache[$repoRoot] = Get-StringTypeRepoFact -ProjectTexts $projects -CSharpFiles $sources
    }
    return $script:StringTypeFactCache[$repoRoot]
}

function Get-RepoName([string]$fullPath, [string]$root) {
    Get-ScanRepoName -FullPath $fullPath -Root $root -RepoPath $RepoPath -Repo $Repo
}

function Get-Area([string]$relPath) {
    return Get-ScanArea -RelativePath $relPath
}

function Add-Row {
    param(
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Repo,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Path,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][int]$Line,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Area,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][Alias('Rule')][int]$RuleNumber,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Category,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Disposition,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][AllowEmptyString()][string]$Snippet
    )
    process {
        $rows.Add([pscustomobject]@{ Repo = $Repo; Path = $Path; Line = $Line; Area = $Area; Rule = $RuleNumber; Category = $Category; Disposition = $Disposition; Snippet = $Snippet })
    }
}

. (Join-Path $PSScriptRoot 'CodeStyleRules\LineText.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\TimeoutRules.ps1')

. (Join-Path $PSScriptRoot 'CodeStyleRules\SelectorRules.ps1')

. (Join-Path $PSScriptRoot 'CodeStyleRules\TypeScriptLineRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\CSharpLineRules.ps1')

. (Join-Path $PSScriptRoot 'CodeStyleRules\StringTypeRules.ps1')

. (Join-Path $PSScriptRoot 'CodeStyleRules\TestBodyRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\CssRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\RuleDispatch.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\TestLanguageRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\TestTierRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\TestSkipRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\LocalRunRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\OnePlaceRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\UnitIsolationRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\PesterParallelRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\RetiredWordRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\WhereItRunsRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\FleetLiteralRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\HostOutputRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\ConstantAliasRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\PowerShellTestDataRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\EmptyStringRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\LoggingRules.ps1')
. (Join-Path $PSScriptRoot 'CodeStyleRules\RuleArms.ps1')

Show-ScanStart -WorkspaceRoot $WorkspaceRoot -Rules $Rule

$scanRoot = if ($RepoPath) { $RepoPath } elseif ($Repo) { Join-Path $WorkspaceRoot $Repo } else { $WorkspaceRoot }
if (-not (Test-GateDirectory -Path $scanRoot)) { throw ($script:styleCatalogMissingRepo -f $Repo, $WorkspaceRoot) }
$walked = @(Get-ScanItem -ScanRoot $scanRoot |
    Where-Object {
        (Test-CatalogScanFile -Path $_.FullName -Catalog $script:styleCatalogName) -and -not (Test-Excluded -Path $_.FullName)
    })
$extMap = Get-ScanExtensionMap
$inScope = @($walked | Where-Object { $extMap.ContainsKey($_.Extension) })
$bindings = @(Get-RuleBinding)
$inTests = @($inScope | Where-Object { Test-TestFileName -Name $_.Name -Extension $_.Extension -Area (Get-Area -relPath $_.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')) })
$checkedRules = if ($Only -or $PSBoundParameters.ContainsKey($script:styleCatalogRuleParameter)) { $Rule } else { @($bindings | ForEach-Object Rule) }
$armProblems = @(Get-RuleArmProblem -Bindings $bindings -Present @($inScope | ForEach-Object Extension) -PresentInTests @($inTests | ForEach-Object Extension) -Rules $checkedRules)
if ($armProblems.Count) { throw ($armProblems -join $script:armProblemJoin) }
$scanPaths = Add-RepoCSharpScanPath -PathSet (Get-ScanPathSet -Root $scanRoot -Paths $(if ($PathsFile) { @(Read-GateFileLine -Path $PathsFile) })) -Items $inScope
$files = @(Select-ScanPath -Items @($inScope | Where-Object { $script:lineScanExtensions -contains $_.Extension }) -PathSet $scanPaths)

if ($Rule -contains $script:testDataRule) {
    Invoke-TimedPhase -Phase $script:styleCatalogCopyPhase -Body {
        $copyFiles = @($inScope | Where-Object { $script:copyScanExtensions -contains $_.Extension } | ForEach-Object {
                ConvertTo-CopyScanFile -Path $_.FullName -Repo (Get-RepoName -fullPath $_.FullName -root $WorkspaceRoot) -Rel $_.FullName.Substring($WorkspaceRoot.Length).TrimStart('\') -Text (Read-GateFileText -Path $_.FullName -ErrorAction SilentlyContinue)
            })
        Invoke-CopiedProductionTextScan -Files $copyFiles | Add-Row
    }
}

if ($Rule -contains $script:testDataRule -or $Rule -contains $script:testLogicRule) {
    Invoke-TimedPhase -Phase $script:styleCatalogPythonPhase -Body {
        foreach ($pyFile in @(Select-ScanPath -Items @($inScope | Where-Object { $_.Extension -eq $script:pythonModuleExtension }) -PathSet $scanPaths)) {
            $pyRel = $pyFile.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')
            $pyLines = (Read-GateFileText -Path $pyFile.FullName -ErrorAction SilentlyContinue) -split "`r?`n"
            Get-PythonCatalogRow -Repo (Get-RepoName -fullPath $pyFile.FullName -root $WorkspaceRoot) -Rel $pyRel -Lines $pyLines -Rules $Rule | Add-Row
        }
    }
}

. (Join-Path $PSScriptRoot 'CodeStyleRules\RowCache.ps1')
$rowCachePath = Join-Path (Split-Path -Parent ([IO.Path]::GetFullPath($OutputPath))) $script:styleCatalogRowCacheFile
$codeDigest = Get-CatalogCodeDigest -Path (@($PSCommandPath, $scanScopeHelper, $pureCommandList) +
    @(Get-GateChildFile -Path (Join-Path $PSScriptRoot $script:styleCatalogRulesFolder) -Filter $script:styleCatalogRuleFilter))
$texts = @{}
foreach ($f in $files) { $texts[$f.FullName] = Read-GateFileText -Path $f.FullName -ErrorAction SilentlyContinue }
$repoStamps = @{}
$projectFiles = @(Get-ScanItem -ScanRoot $scanRoot -Filter (Get-ProjectFileFilter))
foreach ($f in @(@($walked) + $projectFiles | Where-Object { Test-RepoDigestInput -Extension $_.Extension })) {
    $repo = Get-RepoName -fullPath $f.FullName -root $WorkspaceRoot
    if (-not $repoStamps.ContainsKey($repo)) { $repoStamps[$repo] = @{} }
    $repoStamps[$repo][$f.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')] = Get-GateFileStamp -Item $f
}
$repoDigests = @{}
foreach ($repo in $repoStamps.Keys) { $repoDigests[$repo] = Get-RepoScanDigest -Entries $repoStamps[$repo] }
$cachedRows = Read-RowCache -Path $rowCachePath
$keptRows = if ($PathsFile) { @{} + $cachedRows } else { @{} }

$script:catalogFileTotal = $files.Count
Invoke-TimedPhase -Phase $script:styleCatalogLinePhase -Body {
    $total = $script:catalogFileTotal
    $n = $script:styleCatalogNoneScanned
    foreach ($f in $files) {
        $n++
        if ($n % $script:styleCatalogProgressEvery -eq $script:styleCatalogProgressRemainder) { Show-ScanProgress -Scanned $n -Total $total }

        $repo = Get-RepoName -fullPath $f.FullName -root $WorkspaceRoot
        $rel = $f.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')
        $area = Get-Area -relPath $rel

        $text = $texts[$f.FullName]
        if (-not $text) { continue }
        $cacheKey = Get-RowCacheKey -CodeDigest $codeDigest -Rule $Rule -Area $area -RelPath "$repo|$rel" -TextDigest (Get-TextDigest -Text $text) -RepoDigest (Get-FileRepoDigest -Extension $f.Extension -RepoDigest $repoDigests[$repo])
        if ($cachedRows.ContainsKey($cacheKey)) {
            $keptRows[$cacheKey] = $cachedRows[$cacheKey]
            $cachedRows[$cacheKey] | Add-Row
            continue
        }
        $fileRows = @(Invoke-CatalogPhase -Body {
                Get-CatalogFileRow -Repo $repo -Rel $rel -Area $area -FullName $f.FullName -Extension $f.Extension -Text $text -Rules $Rule -StringFacts { Get-RepoStringTypeFact -repo $repo -relPath $rel }
            } -OnCrash {
                param($Crash)
                ConvertTo-CatalogCrashRow -Repo $repo -Phase ($script:catalogFilePhase -f $rel) -Message $Crash.Exception.Message -Trace ([string]$Crash.ScriptStackTrace)
            })
        $fileRows | Add-Row
        if (Test-CatalogRowCrashFree -Rows $fileRows) { $keptRows[$cacheKey] = $fileRows }
    }
}

function Get-RuleScanFile([scriptblock]$Include, [switch]$DirectoriesOnly, [switch]$EveryFile, [switch]$WholeRepo) {
    $mode = if ($EveryFile) { $script:styleCatalogEveryMode } elseif ($DirectoriesOnly) { $script:styleCatalogDirectoriesMode } else { $script:styleCatalogDefaultMode }
    $items = @(Get-ScanItem -ScanRoot $scanRoot |
            Where-Object { (Test-RuleScanItem -FullName $_.FullName -Mode $mode -CatalogPath $PSCommandPath) -and (& $Include $_) })
    if ($WholeRepo) { return $items }
    return @(Select-ScanPath -Items $items -PathSet $scanPaths)
}

function Get-RuleFileEntry([string]$Path) {
    ConvertTo-RuleFileEntry -Path $Path -WorkspaceRoot $WorkspaceRoot -RepoPath $RepoPath -Repo $Repo
}

function Get-RuleEntry([switch]$DirectoriesOnly, [switch]$EveryFile, [switch]$WholeRepo) {
    @(Get-RuleScanFile -DirectoriesOnly:$DirectoriesOnly -EveryFile:$EveryFile -WholeRepo:$WholeRepo -Include { $true } | ForEach-Object { Get-RuleFileEntry -Path $_.FullName } | Where-Object { $_ })
}

$script:entryLines = @{}
$readLines = {
    $path = $args[$script:styleCatalogFirstArgument].File.FullName
    if (-not $script:entryLines.ContainsKey($path)) { $script:entryLines[$path] = @(Read-GateFileLine -Path $path -ErrorAction SilentlyContinue) }
    $script:entryLines[$path]
}
$settingExists = { Test-GateFile -Path $args[$script:styleCatalogFirstArgument] }
$readSetting = { Read-GateDataFile -Path $args[$script:styleCatalogFirstArgument] }
$readDoc = { Read-GateFileText -Path $args[$script:styleCatalogFirstArgument] }


if ($Rule -contains $script:styleRule) {
    Invoke-TimedPhase -Phase ($script:catalogRulePhase -f $script:styleRule) -Body {
        $styleEntries = @($walked | ForEach-Object { Get-RuleFileEntry -Path $_.FullName } | Where-Object { $_ })
        Get-StyleFileRow -Entries $styleEntries -ReadText { Read-GateFileText -Path $args[$script:styleCatalogFirstArgument].File.FullName -ErrorAction SilentlyContinue } | Add-Row
    }
}

if ($Rule -contains $script:fleetLiteralRule) {
    if (-not $FleetManifest) { $FleetManifest = Get-FleetManifestPath }
    Invoke-TimedPhase -Phase ($script:catalogRulePhase -f $script:fleetLiteralRule) -Body {
        Get-FleetManifestRow -Manifest $FleetManifest -Entries { Get-RuleEntry -EveryFile } -RepoEntries { Get-RuleEntry -EveryFile -WholeRepo } -ReadLines $readLines | Add-Row
    }
}

$script:defaultEntries = @()
$script:directoryEntries = @()
$script:defaultLookup = @()
$script:directoryLookup = @()
$script:styleCatalogFileEntryRules = @($script:emptyStringRule, $script:testDataRule, $script:adHocLoggingRule, $script:timeoutRule,
    $script:localRunRule, $script:unitIsolationRule, $script:pesterParallelRule, $script:repoClimbRule, $script:machineBranchRule,
    $script:hostOutputRule, $script:constantAliasRule)
$script:styleCatalogDirectoryEntryRules = @($script:testLanguageRule, $script:testTierRule, $script:testSkipRule, $script:onePlaceRule, $script:retiredWordRule)
Invoke-TimedPhase -Phase $script:styleCatalogEntryPhase -Body {
    $script:defaultEntries = @(if ($script:styleCatalogFileEntryRules | Where-Object { $Rule -contains $_ }) { Get-RuleEntry })
    $script:directoryEntries = @(if ($script:styleCatalogDirectoryEntryRules | Where-Object { $Rule -contains $_ }) { Get-RuleEntry -DirectoriesOnly })
    $script:defaultLookup = @(if ($PathsFile -and $Rule -contains $script:unitIsolationRule) { Get-RuleEntry -WholeRepo } else { $script:defaultEntries })
    $script:directoryLookup = @(if ($PathsFile -and $Rule -contains $script:testTierRule) { Get-RuleEntry -DirectoriesOnly -WholeRepo } else { $script:directoryEntries })
}

$entryRules = @(
    @{ Rule = $script:emptyStringRule; Judge = { param($Judged) Get-EmptyStringRow -Entries $Judged -ReadLines $readLines } }
    @{ Rule = $script:adHocLoggingRule; Judge = { param($Judged) Get-LoggingRow -Entries $Judged -ReadLines $readLines }
        Keep = { param($Found) Select-UnrecordedLoggingRow -Rows $Found -Entries $defaultEntries -Exists $settingExists -Read $readSetting -ReadText $readDoc }
    }
    @{ Rule = $script:timeoutRule; Judge = { param($Judged) Get-TimeoutFileRow -Entries $Judged -ReadLines $readLines } }
    @{ Rule = $script:hostOutputRule; Judge = { param($Judged) Get-HostOutputRow -Entries $Judged -ReadLines $readLines } }
    @{ Rule = $script:constantAliasRule; Judge = { param($Judged) Get-ConstantAliasRow -Entries $Judged -ReadLines $readLines } }
    @{ Rule = $script:testDataRule; Judge = { param($Judged) Get-PowerShellTestDataRow -Entries $Judged -ReadLines $readLines } }
    @{ Rule = $script:repoClimbRule; Judge = { param($Judged) Get-WhereItRunsRow -Entries $Judged -Rules $Rule -ReadLines $readLines } }
    @{ Rule = $script:retiredWordRule; Body = { Get-RetiredWordRow -Entries $directoryEntries -Exists $settingExists -Read $readSetting -ReadLines $readLines } }
    @{ Rule = $script:pesterParallelRule; Body = { Get-PesterParallelRow -Entries $defaultEntries -Exists $settingExists -Read $readSetting -ReadLines $readLines } }
    @{ Rule = $script:unitIsolationRule; Body = { Get-UnitIsolationRow -Entries $defaultEntries -ReadLines $readLines -Lookup $defaultLookup } }
    @{ Rule = $script:onePlaceRule; Body = { Get-OnePlaceRow -Entries $directoryEntries -Exists $settingExists -Read $readSetting -ReadLines $readLines } }
    @{ Rule = $script:localRunRule; Judge = { param($Judged) Get-LocalRunRow -Entries $Judged -ReadLines $readLines } }
    @{ Rule = $script:testSkipRule; Directories = $true; Judge = { param($Judged) Get-TestSkipRow -Entries $Judged -ReadLines $readLines } }
    @{ Rule = $script:testLanguageRule; Body = { Get-TestLanguageRow -Entries $directoryEntries -ReadLines $readLines } }
    @{ Rule = $script:testTierRule; Body = { Get-TestTierRow -Entries $directoryEntries -ReadLines $readLines -Lookup $directoryLookup } }
)
$entryStamps = @{}
foreach ($item in $walked) { $entryStamps[$item.FullName] = Get-GateFileStamp -Item $item }
function Get-EntryRuleCacheKey($Entry, [int]$RuleNumber) {
    $path = $Entry.File.FullName
    if (-not $entryStamps.ContainsKey($path)) { $entryStamps[$path] = Get-TextDigest -Text ((& $readLines $Entry) -join $script:styleCatalogKeyLineJoin) }
    Get-RowCacheKey -CodeDigest $codeDigest -Rule $Rule -Area $Entry.Area -RelPath ($script:styleCatalogEntryKeyFormat -f $RuleNumber, $Entry.Repo, $Entry.Rel, $Entry.RepoRoot) -TextDigest $entryStamps[$path] -RepoDigest $null
}
foreach ($entryRule in $entryRules) {
    $runs = $Rule -contains $entryRule.Rule -or ($entryRule.Rule -eq $script:repoClimbRule -and $Rule -contains $script:machineBranchRule)
    if (-not $runs) { continue }
    if (-not $entryRule.Contains($script:styleCatalogJudgeKey)) { $ruleBody = $entryRule.Body }
    else {
        $ruleNumber = $entryRule.Rule
        $ruleJudge = $entryRule.Judge
        $ruleEntries = if ($entryRule.Contains($script:styleCatalogDirectoriesKey)) { $directoryEntries } else { $defaultEntries }
        $ruleKeep = $entryRule[$script:styleCatalogKeepKey]
        $ruleBody = {
            $found = @(Invoke-CachedEntryRule -Entries $ruleEntries -Judge $ruleJudge -KeyOf { param($Entry) Get-EntryRuleCacheKey -Entry $Entry -RuleNumber $ruleNumber } -Cached $cachedRows -Kept $keptRows)
            if ($ruleKeep) { & $ruleKeep $found } else { $found }
        }
    }
    Invoke-TimedPhase -Phase ($script:catalogRulePhase -f $entryRule.Rule) -Body { & $ruleBody | Add-Row }
}
Save-RowCache -Path $rowCachePath -Cache $keptRows
$judgedFiles = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
foreach ($file in $files) { [void]$judgedFiles.Add($file.FullName) }
foreach ($entry in @(@($script:defaultEntries) + @($script:directoryEntries) | Where-Object { $_ })) { [void]$judgedFiles.Add($entry.File.FullName) }
$script:catalogFileTotal = $judgedFiles.Count

$outDir = Split-Path -Parent $OutputPath
New-GateDirectory -Path $outDir
Write-GateCsv -Path $OutputPath -Rows @($rows | Sort-Object Rule, Repo, Path, Line)

if ($Only) {
    $failing = $rows.ToArray()
    Show-OnlyRuleResult -Failing $failing -Only $Only -OutputPath $OutputPath
    exit $(if ($failing.Count) { $script:commandFailed } else { $script:commandSucceeded })
}

Show-CatalogSummary -Total $script:catalogFileTotal -Rows $rows.ToArray() -OutputPath $OutputPath -Rules $Rule
