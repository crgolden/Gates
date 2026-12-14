[CmdletBinding()]
param(
    [string]$WorkspaceRoot,
    [Parameter(Mandatory)][string]$OutputPath,
    [int[]]$Rule = @(1, 2, 3, 4, 5, 8, 9, 10, 11, 12, 13, 14, 17, 18, 19, 20, 21, 22, 23, 24, 25, 26, 27, 28, 29, 30, 31),
    [string]$Repo,
    [string]$RepoPath,
    [string]$Only,
    [string]$PathsFile,
    [string]$FleetManifest
)
Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')

function Show-CatalogFailure([System.Management.Automation.ErrorRecord]$ErrorRecord) {
    Show-GateConsoleLine -Text ("CODE-STYLE CATALOG: FAILED ({0})" -f $ErrorRecord.Exception.Message)
    Show-GateConsoleLine -Text $ErrorRecord.InvocationInfo.PositionMessage
    Show-GateConsoleLine -Text $ErrorRecord.ScriptStackTrace
}

function Show-OnlyRuleRefusal([int[]]$Rules, [string]$Only) {
    Show-GateConsoleLine -Text "CODE-STYLE CATALOG: FAILED (-Only names one rule this catalog checks, one of $($Rules -join ', '); got '$Only')"
}

function Show-ScanStart([string]$WorkspaceRoot, [int[]]$Rules) {
    Show-GateConsoleLine -Text "Scanning $WorkspaceRoot for CODE-STYLE.md rule violations (rules: $($Rules -join ', ')) ..."
}

function Show-ScanProgress([int]$Scanned, [int]$Total) {
    Show-GateConsoleLine -Text "  $Scanned / $Total files scanned..."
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
    foreach ($row in $Failing) { Show-GateConsoleLine -Text ("FAIL  {0}:{1} {2}/{3} {4}" -f $row.Path, $row.Line, $row.Category, $row.Disposition, ([string]$row.Snippet).Trim()) }
    Show-GateConsoleLine -Text '1 case(s)'
    Show-GateConsoleLine -Text "CODE-STYLE CATALOG: rule $Only, $($Failing.Count) failing row(s); the full CSV is $OutputPath"
}

function Show-CatalogSummary {
    param(
        [int]$Total,
        [object[]]$Rows,
        [string]$OutputPath,
        [int[]]$Rules
    )
    Show-GateConsoleLine
    Show-GateConsoleLine -Text "Scanned $Total files. Wrote $($Rows.Count) rows to $OutputPath"
    Show-GateConsoleLine
    Show-GateConsoleLine -Text "=== by rule and disposition ==="
    $Rows | Group-Object Rule, Disposition |
        Sort-Object { [int]($_.Name -split ',')[0].Trim() }, Name |
        Select-Object @{n = 'Rule/Disposition'; e = { $_.Name } }, Count |
        Format-Table -AutoSize
    Show-GateConsoleLine -Text "=== by repo ==="
    $Rows | Group-Object Repo | Sort-Object Count -Descending |
        Select-Object Name, Count | Format-Table -AutoSize
    foreach ($rule in $Rules) {
        $extensions = @(Get-RuleArmExtension -Rule $rule | Sort-Object -Unique)
        if ($extensions.Count) { Show-GateConsoleLine -Text ($script:ruleReadsFormat -f $rule, ($extensions -join $script:ruleReadsJoin)) }
    }
    foreach ($note in $script:ruleScopeNotes) {
        if ($Rules -contains $note.Rule) { Show-GateConsoleLine -Text "  Exception: $($note.Text)" }
    }
}

$script:ruleReadsFormat = '  Reads: rule {0} reads {1}.'
$script:ruleReadsJoin = ', '
$script:ruleScopeNotes = @(
    @{ Rule = 11; Text = "rule 11's copied-production-text check also reads Python (.py) test and production code." }
    @{ Rule = 20; Text = 'rule 20 reads every test file outside the e2e area, and judges an integration test that starts no process in Python and PowerShell.' }
    @{ Rule = 22; Text = 'rule 22 reads each repo-root gate.ps1 and gate.steps.psd1, every package.json and angular.json, any environment.ci.ts, and every playwright or vitest config, outside .github.' }
    @{ Rule = 23; Text = "rule 23 reads every non-test file of the shared extension map and every non-test .psd1, .md, .txt and .mmd file of a repo whose code-style.psd1 declares a OnePlace value, but that value's owners." }
    @{ Rule = 24; Text = 'rule 24 skips adapters (*_io.py, *.io.ts, *IO.ps1), entry bootstraps (launch_*.py), gate.ps1 and scripts\gate entries, reads C# only in a unit test project, and reads nothing in the e2e and integration areas.' }
    @{ Rule = 26; Text = 'rule 26 also reads every .psd1, .md, .txt, .mmd and .json file of a repo whose code-style.psd1 declares a Retired word, tests included.' }
    @{ Rule = 25; Text = "rule 25 reads every *.Tests.ps1 file a Pester step of its repo's gate.steps.psd1 runs." }
    @{ Rule = 27; Text = 'rule 27 reads only files outside the test areas.' }
    @{ Rule = 28; Text = 'rule 28 reads only files outside the test areas.' }
    @{ Rule = 29; Text = 'rule 29 reads every text file of a repo whose fleet manifest row is PUBLIC, tests and fixtures included.' }
    @{ Rule = 14; Text = 'rule 14 reads every .css file, and the <style> blocks and style attributes of .html, .cshtml, .razor and .astro files.' }
)

$ErrorActionPreference = 'Stop'
trap {
    Show-CatalogFailure -ErrorRecord $_
    break
}

. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
if ([string]::IsNullOrWhiteSpace($WorkspaceRoot)) { $WorkspaceRoot = Get-GateFolder }

if ($Only) {
    if ($Only -notmatch '^\d+$' -or [int]$Only -notin $Rule) {
        Show-OnlyRuleRefusal -Rules $Rule -Only $Only
        exit $script:commandFailed
    }
    $Rule = @([int]$Only)
}

. "$PSScriptRoot\..\Shared\ScanScopeHelper.ps1"
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
. "$PSScriptRoot\..\Shared\ScanListing.ps1"
. "$PSScriptRoot\..\Shared\PureCommands.ps1"
$sharedFolder = Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared'
$scanScopeHelper = Join-Path $sharedFolder 'ScanScopeHelper.ps1'
$pureCommandList = Join-Path $sharedFolder 'PureCommands.ps1'

if ($RepoPath) {
    $RepoPath = Get-GateItemPath -Path $RepoPath
    if (-not $Repo) { $Repo = Split-Path -Leaf $RepoPath }
    $WorkspaceRoot = Split-Path -Parent $RepoPath
}
if (-not (Test-GateDirectory -Path $WorkspaceRoot)) {
    throw "WorkspaceRoot '$WorkspaceRoot' does not exist. Pass -WorkspaceRoot or -RepoPath naming the folder to scan."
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
        if (Test-GatePath -Path (Join-Path $dir '.git')) { return $dir }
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
        $sources = @(Get-ScanItem -ScanRoot $repoRoot -Filter '*.cs' |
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
if (-not (Test-GateDirectory -Path $scanRoot)) { throw "Repo '$Repo' is not a directory under $WorkspaceRoot." }
$walked = @(Get-ScanItem -ScanRoot $scanRoot |
    Where-Object {
        (Test-CatalogScanFile -Path $_.FullName -Catalog 'Code-style catalog') -and -not (Test-Excluded -Path $_.FullName)
    })
$extMap = Get-ScanExtensionMap
$inScope = @($walked | Where-Object { $extMap.ContainsKey($_.Extension) })
$bindings = @(Get-RuleBinding -Lines @(Read-GateFileLine -Path (Join-Path (Split-Path -Parent $PSScriptRoot) $script:codeStyleDocument)))
$inTests = @($inScope | Where-Object { Test-TestFileName -Name $_.Name -Extension $_.Extension -Area (Get-Area -relPath $_.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')) })
$checkedRules = if ($Only -or $PSBoundParameters.ContainsKey('Rule')) { $Rule } else { @($bindings | ForEach-Object Rule) }
$armProblems = @(Get-RuleArmProblem -Bindings $bindings -Present @($inScope | ForEach-Object Extension) -PresentInTests @($inTests | ForEach-Object Extension) -Rules $checkedRules)
if ($armProblems.Count) { throw ($armProblems -join $script:armProblemJoin) }
$scanPaths = Add-RepoCSharpScanPath -PathSet (Get-ScanPathSet -Root $scanRoot -Paths $(if ($PathsFile) { @(Read-GateFileLine -Path $PathsFile) })) -Items $inScope
$files = @(Select-ScanPath -Items @($inScope | Where-Object { $script:lineScanExtensions -contains $_.Extension }) -PathSet $scanPaths)

if ($Rule -contains 11) {
    Invoke-TimedPhase -Phase 'copied production text' -Body {
        $copyFiles = @($inScope | Where-Object { $script:copyScanExtensions -contains $_.Extension } | ForEach-Object {
                ConvertTo-CopyScanFile -Path $_.FullName -Repo (Get-RepoName -fullPath $_.FullName -root $WorkspaceRoot) -Rel $_.FullName.Substring($WorkspaceRoot.Length).TrimStart('\') -Text (Read-GateFileText -Path $_.FullName -ErrorAction SilentlyContinue)
            })
        Invoke-CopiedProductionTextScan -Files $copyFiles | Add-Row
    }
}

if ($Rule -contains 11 -or $Rule -contains 12) {
    Invoke-TimedPhase -Phase 'Python test data and logic' -Body {
        foreach ($pyFile in @(Select-ScanPath -Items @($inScope | Where-Object { $_.Extension -eq '.py' }) -PathSet $scanPaths)) {
            $pyRel = $pyFile.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')
            $pyLines = (Read-GateFileText -Path $pyFile.FullName -ErrorAction SilentlyContinue) -split "`r?`n"
            Get-PythonCatalogRow -Repo (Get-RepoName -fullPath $pyFile.FullName -root $WorkspaceRoot) -Rel $pyRel -Lines $pyLines -Rules $Rule | Add-Row
        }
    }
}

. (Join-Path $PSScriptRoot 'CodeStyleRules\RowCache.ps1')
$rowCachePath = Join-Path (Split-Path -Parent ([IO.Path]::GetFullPath($OutputPath))) 'code-style-catalog-rows.json'
$codeDigest = Get-CatalogCodeDigest -Path (@($PSCommandPath, $scanScopeHelper, $pureCommandList) +
    @(Get-GateChildFile -Path (Join-Path $PSScriptRoot 'CodeStyleRules') -Filter '*.ps1'))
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
$keptRows = @{}

$script:catalogFileTotal = $files.Count
Invoke-TimedPhase -Phase 'line rules' -Body {
    $total = $script:catalogFileTotal
    $n = 0
    foreach ($f in $files) {
        $n++
        if ($n % 500 -eq 0) { Show-ScanProgress -Scanned $n -Total $total }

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
    Save-RowCache -Path $rowCachePath -Cache $keptRows
}

function Get-RuleScanFile([scriptblock]$Include, [switch]$DirectoriesOnly, [switch]$EveryFile, [switch]$WholeRepo) {
    $mode = if ($EveryFile) { 'Every' } elseif ($DirectoriesOnly) { 'Directories' } else { 'Default' }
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
    $path = $args[0].File.FullName
    if (-not $script:entryLines.ContainsKey($path)) { $script:entryLines[$path] = @(Read-GateFileLine -Path $path -ErrorAction SilentlyContinue) }
    $script:entryLines[$path]
}
$settingExists = { Test-GateFile -Path $args[0] }
$readSetting = { Read-GateDataFile -Path $args[0] }


if ($Rule -contains 14) {
    Invoke-TimedPhase -Phase ($script:catalogRulePhase -f 14) -Body {
        $styleEntries = @($walked | ForEach-Object { Get-RuleFileEntry -Path $_.FullName } | Where-Object { $_ })
        Get-StyleFileRow -Entries $styleEntries -ReadText { Read-GateFileText -Path $args[0].File.FullName -ErrorAction SilentlyContinue } | Add-Row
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
Invoke-TimedPhase -Phase 'rule entries' -Body {
    $script:defaultEntries = if (@(1, 7, 11, 13, 17, 22, 24, 25, 27, 28, 30, 31) | Where-Object { $Rule -contains $_ }) { Get-RuleEntry }
    $script:directoryEntries = if (@(19, 20, 21, 23, 26) | Where-Object { $Rule -contains $_ }) { Get-RuleEntry -DirectoriesOnly }
    $script:defaultLookup = if ($PathsFile -and $Rule -contains 24) { Get-RuleEntry -WholeRepo } else { $script:defaultEntries }
    $script:directoryLookup = if ($PathsFile -and $Rule -contains 20) { Get-RuleEntry -DirectoriesOnly -WholeRepo } else { $script:directoryEntries }
}

$entryRules = @(
    @{ Rule = $script:emptyStringRule; Body = { Get-EmptyStringRow -Entries $defaultEntries -ReadLines $readLines } }
    @{ Rule = $script:adHocLoggingRule; Body = { Get-LoggingRow -Entries $defaultEntries -ReadLines $readLines } }
    @{ Rule = $script:timeoutRule; Body = { Get-TimeoutFileRow -Entries $defaultEntries -ReadLines $readLines } }
    @{ Rule = 30; Body = { Get-HostOutputRow -Entries $defaultEntries -ReadLines $readLines } }
    @{ Rule = $script:constantAliasRule; Body = { Get-ConstantAliasRow -Entries $defaultEntries -ReadLines $readLines } }
    @{ Rule = 11; Body = { Get-PowerShellTestDataRow -Entries $defaultEntries -ReadLines $readLines } }
    @{ Rule = $script:repoClimbRule; Body = { Get-WhereItRunsRow -Entries $defaultEntries -Rules $Rule -ReadLines $readLines } }
    @{ Rule = 26; Body = { Get-RetiredWordRow -Entries $directoryEntries -Exists $settingExists -Read $readSetting -ReadLines $readLines } }
    @{ Rule = 25; Body = { Get-PesterParallelRow -Entries $defaultEntries -Exists $settingExists -Read $readSetting -ReadLines $readLines } }
    @{ Rule = 24; Body = { Get-UnitIsolationRow -Entries $defaultEntries -ReadLines $readLines -Lookup $defaultLookup } }
    @{ Rule = 23; Body = { Get-OnePlaceRow -Entries $directoryEntries -Exists $settingExists -Read $readSetting -ReadLines $readLines } }
    @{ Rule = 22; Body = { Get-LocalRunRow -Entries $defaultEntries -ReadLines $readLines } }
    @{ Rule = 21; Body = { Get-TestSkipRow -Entries $directoryEntries -ReadLines $readLines } }
    @{ Rule = 19; Body = { Get-TestLanguageRow -Entries $directoryEntries -ReadLines $readLines } }
    @{ Rule = 20; Body = { Get-TestTierRow -Entries $directoryEntries -ReadLines $readLines -Lookup $directoryLookup } }
)
foreach ($entryRule in $entryRules) {
    $runs = $Rule -contains $entryRule.Rule -or ($entryRule.Rule -eq $script:repoClimbRule -and $Rule -contains $script:machineBranchRule)
    if (-not $runs) { continue }
    $ruleBody = $entryRule.Body
    Invoke-TimedPhase -Phase ($script:catalogRulePhase -f $entryRule.Rule) -Body { & $ruleBody | Add-Row }
}

$outDir = Split-Path -Parent $OutputPath
New-GateDirectory -Path $outDir
Write-GateCsv -Path $OutputPath -Rows @($rows | Sort-Object Rule, Repo, Path, Line)

if ($Only) {
    $failing = $rows.ToArray()
    Show-OnlyRuleResult -Failing $failing -Only $Only -OutputPath $OutputPath
    exit $(if ($failing.Count) { $script:commandFailed } else { $script:commandSucceeded })
}

Show-CatalogSummary -Total $script:catalogFileTotal -Rows $rows.ToArray() -OutputPath $OutputPath -Rules $Rule
