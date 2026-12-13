Set-StrictMode -Version Latest
$script:vendorSuppressionIds = @()
function Show-OnlyCategoryRefusal([string[]]$Categories, [string]$Only) {
    Show-GateConsoleLine -Text "COMMENT CATALOG: FAILED (-Only names one category this catalog reports, one of $($Categories -join ', '); got '$Only')"
}

function Show-ScanStart([string]$WorkspaceRoot) {
    Show-GateConsoleLine -Text "Scanning $WorkspaceRoot ..."
}

function Show-ScanProgress([int]$Scanned, [int]$Total) {
    Show-GateConsoleLine -Text "  $Scanned / $Total files scanned..."
}

function Show-OnlyCategoryResult([object[]]$Failing, [string]$Only, [string]$OutputPath) {
    foreach ($row in $Failing) { Show-GateConsoleLine -Text ("FAIL  {0}:{1} {2}/{3} {4}" -f $row.Path, $row.Line, $row.Category, $row.Disposition, ([string]$row.Snippet).Trim()) }
    Show-GateConsoleLine -Text '1 case(s)'
    Show-GateConsoleLine -Text "COMMENT CATALOG: category $Only, $($Failing.Count) failing row(s); the full CSV is $OutputPath"
}

function Show-CatalogSummary([int]$Total, [Collections.Generic.List[object]]$Rows, [string]$OutputPath) {
    Show-GateConsoleLine -Text "Scanned $Total files. Wrote $($Rows.Count) rows to $OutputPath"
    Show-GateConsoleLine -Text ($Rows | Group-Object Repo, Category | Sort-Object Name | Select-Object Name, Count | Format-Table -AutoSize | Out-String)
}

. "$PSScriptRoot\..\Shared\ScanScopeHelper.ps1"

$script:aaaOutsideCSharpCategory = 'aaa-marker-outside-csharp'
$script:aaaOutsideUnitTestsCategory = 'aaa-marker-outside-unit-tests'
$script:aaaWithNarrativeCategory = 'aaa-marker-with-narrative'
$script:blockCommentCategory = 'block-comment'
$script:commentBasedHelpCategory = 'comment-based-help'
$script:docstringCategory = 'docstring'
$script:jsdocBlockCategory = 'jsdoc-block'
$script:narrativeCategory = 'narrative-or-restate'
$script:sectionBannerCategory = 'section-banner'
$script:suppressionCategory = 'suppression-directive'
$script:trailingCommentCategory = 'trailing-comment'
$script:xmlDocCategory = 'xml-doc'
$script:scanCrashedCategory = 'scan-crashed'
$script:commentCatalogCategories = @($script:aaaOutsideCSharpCategory, $script:aaaOutsideUnitTestsCategory, $script:aaaWithNarrativeCategory,
    $script:blockCommentCategory, $script:commentBasedHelpCategory, $script:docstringCategory, $script:jsdocBlockCategory,
    $script:narrativeCategory, $script:sectionBannerCategory, $script:suppressionCategory, $script:trailingCommentCategory, $script:xmlDocCategory,
    $script:scanCrashedCategory)
$script:fixTheScanDisposition = 'fix-the-scan'
$script:scanCrashLine = '  {0}: CRASHED ({1})'
$script:scanCrashFramePattern = [regex]::new('(?m)^at [^,\r\n]*, (?<file>[^\r\n]+?): line (?<line>\d+)\r?$')
$script:scanCrashSiteFormat = '{0} at {1}:{2}'
$script:scanCrashNoLine = 0

function ConvertTo-ScanCrashRow([string]$Repo, [string]$Rel, [string]$Lang, [string]$Message, [string]$Trace) {
    $frame = $script:scanCrashFramePattern.Match($Trace)
    [pscustomobject]@{
        Repo        = $Repo
        Path        = $Rel
        Line        = $script:scanCrashNoLine
        Language    = $Lang
        Category    = $script:scanCrashedCategory
        Disposition = $script:fixTheScanDisposition
        Snippet     = $(if ($frame.Success) { $script:scanCrashSiteFormat -f $Message, $frame.Groups['file'].Value, $frame.Groups['line'].Value } else { $Message })
    }
}
$script:needsTriageDisposition = 'needs-triage'
$script:deleteDisposition = 'delete'
$script:fixTheCauseDisposition = 'fix-the-cause'
$script:migrateAndDeleteDisposition = 'migrate-and-delete'
$script:deleteOrMigrateDisposition = 'delete-or-migrate'
$script:trimToMarkerDisposition = 'trim-to-marker'
$script:aaaMarkers = @('Arrange', 'Act', 'Assert', 'Given', 'When', 'Then')
$script:aaaMarkerAlternation = '(' + ($script:aaaMarkers -join '|') + ')'
$script:noqaDirective = 'noqa'
$script:messageSuppressionAttribute = 'SuppressMessage'
$script:actionShaDigits = 40
$script:minifiedStyleSuffix = '.min.css'
$script:numberedMigrationFolder = 'migrations'
$script:migrationNumberDigits = 4
$script:numberedMigrationPattern = '[\\/]' + [regex]::Escape($script:numberedMigrationFolder) + '[\\/]\d{' + $script:migrationNumberDigits + '}_'

$excludeDirNames = @(
    'bin', 'obj', 'node_modules', 'dist', 'dist-test', 'dist-integration', '.angular', 'venv', '.venv', '__pycache__',
    '.git', '.vs', '.idea', 'lib', 'coverage', '.astro', 'playwright-report', 'cucumber-report', '.features-gen', 'test-results', 'StrykerOutput'
)

$csharpOnlyExcludeDirNames = @('Migrations')

$excludePathFragments = @('\build\lib\')

function Test-Excluded([string]$Path) {
    $parts = $Path.Split([System.IO.Path]::DirectorySeparatorChar)
    foreach ($p in $parts) {
        if ($excludeDirNames -contains $p) { return $true }
        if ([IO.Path]::GetExtension($Path) -eq '.cs' -and $csharpOnlyExcludeDirNames -contains $p) { return $true }
        if ($p -match '^\.?venv') { return $true }
    }
    if ([IO.Path]::GetFileName($Path).EndsWith($script:minifiedStyleSuffix, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    foreach ($frag in $excludePathFragments) {
        if ($Path -like "*$frag*") { return $true }
    }
    return $false
}

function Get-RepoName([string]$fullPath, [string]$root) {
    if ($RepoPath -and $fullPath.StartsWith($RepoPath + '\', [StringComparison]::OrdinalIgnoreCase)) { return $Repo }
    $rel = $fullPath.Substring($root.Length).TrimStart('\')
    return $rel.Split('\')[0]
}

$suppressionPattern = '(#pragma\s+warning\s+(disable|restore)|(eslint|stylelint)-disable|' + $script:messageSuppressionAttribute + '|(#|--)\s*' + $script:noqaDirective + '\b|#\s*type:\s*ignore|#\s*pylint:\s*disable|#\s*pyright:\s*ignore|PSScriptAnalyzer\s+disable|ReSharper\s+disable|NOSONAR|@ts-(nocheck|ignore|expect-error)\b|\b(istanbul|c8)\s+ignore\b|Stryker\s+disable)'
$aaaBarePattern = '^\s*(//|#)\s*' + $script:aaaMarkerAlternation + '\s*$'
$aaaNarrativePattern = '^\s*(//|#)\s*' + $script:aaaMarkerAlternation + '\b\s*[:—-]'
$bannerPattern = '^\s*(//|#)\s*[\u2500\u2550\u2014\-=]{3,}'
$pinnedActionVersionPattern = '^\s*-?\s*uses:\s*\S+@[0-9a-f]{' + $script:actionShaDigits + '}\s+#\s*v?[\w.\-]+\s*$'
$toolingDirectivePattern = '^\s*(//\s*@ts-check|#Requires\s+-\w+(\s+(@\{[^}]*\}|\S+))?)\s*$'

function ConvertTo-CommentRow($repo, $relPath, $lineNum, $lang, $category, $disposition, $snippet) {
    [pscustomobject]@{
        Repo        = $repo
        Path        = $relPath
        Line        = $lineNum
        Language    = $lang
        Category    = $category
        Disposition = $disposition
        Snippet     = ($snippet.Trim() -replace '\s+', ' ')
    }
}

function Add-Row {
    param(
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Repo,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Path,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][int]$Line,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Language,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Category,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][string]$Disposition,
        [Parameter(Mandatory, ValueFromPipelineByPropertyName)][AllowEmptyString()][string]$Snippet
    )
    process {
        $rows.Add([pscustomobject]@{ Repo = $Repo; Path = $Path; Line = $Line; Language = $Language; Category = $Category; Disposition = $Disposition; Snippet = $Snippet })
    }
}

$stringLiteralPattern = '"(?:[^"\\]|\\.)*"|''(?:[^''\\]|\\.)*''|`(?:[^`\\]|\\.)*`'

function ConvertTo-StringLiteralStrippedLine([string]$line) {
    return [regex]::Replace($line, $stringLiteralPattern, '')
}

$vendorPragmaPattern = '^\s*#pragma\s+warning\s+(disable|restore)\s+(?<ids>\w+(\s*,\s*\w+)*)\s*$'

function Test-VendorSuppression([string]$code) {
    if ($code -notmatch $vendorPragmaPattern) { return $false }
    return -not @($Matches.ids -split '\s*,\s*' | Where-Object { $_ -cnotin $script:vendorSuppressionIds }).Count
}

function Test-SuppressionDirective([string]$line) {
    $code = ConvertTo-StringLiteralStrippedLine -line $line
    return $code -match $suppressionPattern -and -not (Test-VendorSuppression -code $code)
}

function Search-CStyle($file, $repo, $relPath, $lang) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $lines = $text -split "`r?`n"
    $block = @{ Inside = $false; IsDoc = $false }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $finding = Get-CStyleLineFinding -line $lines[$i] -block $block -relPath $relPath -lang $lang
        if ($finding) { ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($i + 1) -lang $lang -category $finding.Category -disposition $finding.Disposition -snippet $lines[$i] }
    }
}

function ConvertTo-CommentFinding([string]$Category, [string]$Disposition) {
    @{ Category = $Category; Disposition = $Disposition }
}

function Get-CStyleLineFinding([string]$line, $block, [string]$relPath, [string]$lang) {
    if ($block.Inside) { return Step-CStyleBlockLine -line $line -block $block }
    $code = ConvertTo-StringLiteralStrippedLine -line $line
    if ($code -match '/\*') { return Open-CStyleBlock -code $code -block $block }
    return Get-CStyleLineCommentFinding -line $line -relPath $relPath -lang $lang
}

function Step-CStyleBlockLine([string]$line, $block) {
    if ($line -match '\*/') { $block.Inside = $false }
    if (-not $block.IsDoc -and $line.Trim() -ne '' -and $line -notmatch '^\s*\*') { return ConvertTo-CommentFinding -Category $script:blockCommentCategory -Disposition $script:needsTriageDisposition }
}

function Open-CStyleBlock([string]$code, $block) {
    $block.IsDoc = $code -match '/\*\*'
    $block.Inside = $code -notmatch '\*/'
    if ($code -match $suppressionPattern) { return ConvertTo-CommentFinding -Category $script:suppressionCategory -Disposition $script:fixTheCauseDisposition }
    $category = if ($block.IsDoc) { $script:jsdocBlockCategory } else { $script:blockCommentCategory }
    return ConvertTo-CommentFinding -Category $category -Disposition $script:needsTriageDisposition
}

function Get-CStyleLineCommentFinding([string]$line, [string]$relPath, [string]$lang) {
    if ($line -match '^\s*///') { return ConvertTo-CommentFinding -Category $script:xmlDocCategory -Disposition $script:deleteOrMigrateDisposition }
    if ($line -match $toolingDirectivePattern) { return }
    if ($line -match $aaaBarePattern) { return Get-BareMarkerFinding -relPath $relPath -markersAllowed ($lang -eq 'CSharp') }
    if ($line -match $aaaNarrativePattern) { return ConvertTo-CommentFinding -Category $script:aaaWithNarrativeCategory -Disposition $script:trimToMarkerDisposition }
    if (Test-SuppressionDirective -line $line) { return ConvertTo-CommentFinding -Category $script:suppressionCategory -Disposition $script:fixTheCauseDisposition }
    if ($line -match $bannerPattern) { return ConvertTo-CommentFinding -Category $script:sectionBannerCategory -Disposition $script:deleteDisposition }
    if ($line -match '^\s*//(?!/)\S?') { return ConvertTo-CommentFinding -Category $script:narrativeCategory -Disposition $script:needsTriageDisposition }
    if ($line -match ';\s*//(?!/)' -or $line -match '\}\s*//(?!/)') { return ConvertTo-CommentFinding -Category $script:trailingCommentCategory -Disposition $script:needsTriageDisposition }
}

function Get-BareMarkerFinding([string]$relPath, [bool]$markersAllowed) {
    if (-not $markersAllowed) { return ConvertTo-CommentFinding -Category $script:aaaOutsideCSharpCategory -Disposition $script:deleteDisposition }
    if ((Get-ScanArea -RelativePath $relPath) -eq $script:scanUnitArea) { return $null }
    return ConvertTo-CommentFinding -Category $script:aaaOutsideUnitTestsCategory -Disposition $script:deleteDisposition
}

function Search-HashComment($file, $repo, $relPath, $lang, [switch]$StripPythonDocstrings, [string]$CommentToken = '#', [switch]$IsNumberedMigration) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $token = [regex]::Escape($CommentToken)
    $leadingPattern = if ($CommentToken -eq '#') { '^\s*#(?!\!)' } else { "^\s*$token" }
    $trailingPattern = "\S.*\s$token\s\S"
    $tokenBanner = "^\s*$token\s*[─═—\-=]{3,}"
    $tokenAaaBare = "^\s*$token\s*$script:aaaMarkerAlternation\s*$"
    $tokenAaaNarrative = "^\s*$token\s*$script:aaaMarkerAlternation\b\s*[:—-]"
    if ($StripPythonDocstrings) {
        $text = [regex]::Replace($text, '"""[\s\S]*?"""', { param($m) $m.Value -replace '[^\n]' })
        $text = [regex]::Replace($text, "'''[\s\S]*?'''", { param($m) $m.Value -replace '[^\n]' })
    }
    $lines = $text -split "`r?`n"
    $patterns = @{ Leading = $leadingPattern; Trailing = $trailingPattern; Banner = $tokenBanner; AaaBare = $tokenAaaBare; AaaNarrative = $tokenAaaNarrative }
    $inMigrationHeader = $IsNumberedMigration
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($inMigrationHeader -and $line -match $leadingPattern) { continue }
        $inMigrationHeader = $inMigrationHeader -and $line.Trim() -eq ''
        $finding = Get-HashLineFinding -line $line -patterns $patterns -lang $lang -IsNumberedMigration $IsNumberedMigration
        if ($finding) { ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($i + 1) -lang $lang -category $finding.Category -disposition $finding.Disposition -snippet $line }
    }
}

function Get-HashLineFinding([string]$line, $patterns, [string]$lang, [bool]$IsNumberedMigration) {
    if ($line -match $patterns.AaaBare) { return ConvertTo-CommentFinding -Category $script:aaaOutsideCSharpCategory -Disposition $script:deleteDisposition }
    if ($line -match $patterns.AaaNarrative) { return ConvertTo-CommentFinding -Category $script:aaaWithNarrativeCategory -Disposition $script:trimToMarkerDisposition }
    if (Test-SuppressionDirective -line $line) { return ConvertTo-CommentFinding -Category $script:suppressionCategory -Disposition $script:fixTheCauseDisposition }
    if ($line -match $patterns.Banner) {
        $bannerDisposition = if ($IsNumberedMigration) { $script:needsTriageDisposition } else { $script:deleteDisposition }
        return ConvertTo-CommentFinding -Category $script:sectionBannerCategory -Disposition $bannerDisposition
    }
    if ($line -match $patterns.Leading) { return ConvertTo-CommentFinding -Category $script:narrativeCategory -Disposition $script:needsTriageDisposition }
    if ($lang -eq 'Yaml' -and $line -match $pinnedActionVersionPattern) { return }
    if ((ConvertTo-StringLiteralStrippedLine -line $line) -match $patterns.Trailing) { return ConvertTo-CommentFinding -Category $script:trailingCommentCategory -Disposition $script:needsTriageDisposition }
}

$pythonDocstringStart = '^[rRuU]?["'']'
$pythonWholeString = '^[rRuU]?(?:"""[\s\S]*?"""|''''''[\s\S]*?''''''|"(?:[^"\\]|\\.)*"|''(?:[^''\\]|\\.)*'')\s*(?:#.*)?$'
$pythonDefinitionStart = '^(?:async\s+)?(?:def|class)\s'
$pythonHeaderEnd = ':\s*(?:#.*)?$'

$pythonLineCode = 'code'
$pythonLineSkipped = 'skipped'
$pythonLineDocstring = 'docstring'

function Get-PythonQuoteClose([string]$Code, [int]$Start) {
    $quote = $Code[$Start]
    $j = $Start + 1
    while ($j -lt $Code.Length -and $Code[$j] -ne $quote) {
        if ($Code[$j] -eq '\') { $j++ }
        $j++
    }
    return $j
}

function Get-PythonStringEnd([string]$Code, [int]$Start) {
    $triple = ([string]$Code[$Start]) * 3
    if ($Start + 3 -le $Code.Length -and $Code.Substring($Start, 3) -eq $triple) {
        $close = $Code.IndexOf($triple, $Start + 3)
        if ($close -lt 0) { return @{ Open = $triple; Next = $Code.Length } }
        return @{ Open = $null; Next = $close + 3 }
    }
    return @{ Open = $null; Next = (Get-PythonQuoteClose -Code $Code -Start $Start) + 1 }
}

function Get-PythonOpenTriple([string]$Code, [string]$Open) {
    $i = 0
    if ($Open) {
        $close = $Code.IndexOf($Open)
        if ($close -lt 0) { return $Open }
        $i = $close + 3
    }
    while ($i -lt $Code.Length) {
        $c = $Code[$i]
        if ($c -eq '#') { return $null }
        if ($c -ne '"' -and $c -ne "'") {
            $i++
            continue
        }
        $end = Get-PythonStringEnd -Code $Code -Start $i
        if ($end.Open) { return $end.Open }
        $i = $end.Next
    }
    return $null
}

function Get-PythonLineKind($State, [string]$Trimmed) {
    if (-not $State.Expecting) { return $pythonLineCode }
    if ($Trimmed -eq '' -or $Trimmed.StartsWith('#')) { return $pythonLineSkipped }
    $State.Expecting = $false
    if ($Trimmed -match $pythonDocstringStart -and ($State.Open -or $Trimmed -match $pythonWholeString)) { return $pythonLineDocstring }
    return $pythonLineCode
}

function Step-PythonHeader($State, [string]$Trimmed) {
    if ($Trimmed -match $pythonDefinitionStart) { $State.InHeader = $true }
    if ($State.InHeader -and $Trimmed -match $pythonHeaderEnd) {
        $State.InHeader = $false
        $State.Expecting = $true
    }
}

function Get-PythonDocstringLine([string[]]$Lines) {
    $state = @{ Open = $null; Expecting = $true; InHeader = $false }
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $wasOpen = $state.Open
        $state.Open = Get-PythonOpenTriple -Code $Lines[$i] -Open $wasOpen
        if ($wasOpen) { continue }
        $trimmed = $Lines[$i].Trim()
        $kind = Get-PythonLineKind -State $state -Trimmed $trimmed
        if ($kind -eq $pythonLineDocstring) { $i }
        if ($kind -ne $pythonLineCode) { continue }
        Step-PythonHeader -State $state -Trimmed $trimmed
    }
}

function Search-Python($file, $repo, $relPath) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $lines = $text -split "`r?`n"
    foreach ($index in @(Get-PythonDocstringLine -Lines $lines)) {
        ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($index + 1) -lang 'Python' -category $script:docstringCategory -disposition $script:migrateAndDeleteDisposition -snippet $lines[$index]
    }
    Search-HashComment -file $file -repo $repo -relPath $relPath -lang 'Python' -StripPythonDocstrings
}

function Search-PowerShell($file, $repo, $relPath) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $lines = $text -split "`r?`n"
    $state = @{ Inside = $false; IsHelp = $false; HereStringEnd = $null }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $line = Get-PowerShellJudgedText -State $state -Line $lines[$i]
        if ($null -eq $line) { continue }
        $finding = Get-PowerShellCommentFinding -State $state -Lines $lines -Index $i -Line $line -RelPath $relPath
        if ($finding) { ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($i + 1) -lang 'PowerShell' -category $finding.Category -disposition $finding.Disposition -snippet $line }
    }
}

function Get-PowerShellJudgedText($State, [string]$Line) {
    if ($State.HereStringEnd) {
        if (-not $Line.StartsWith($State.HereStringEnd)) { return $null }
        $Line = $Line.Substring($State.HereStringEnd.Length)
        $State.HereStringEnd = $null
    }
    if (-not $State.Inside -and (ConvertTo-StringLiteralStrippedLine -line $Line) -match '@([''"])\s*$') {
        $State.HereStringEnd = $Matches[1] + '@'
        return $Line.Substring(0, $Line.LastIndexOf('@'))
    }
    return $Line
}

function Get-PowerShellBlockLineFinding($State, [string]$Line) {
    if ($Line -match '#>') { $State.Inside = $false }
    if (-not $State.IsHelp -and $Line.Trim() -ne '') { return ConvertTo-CommentFinding -Category $script:blockCommentCategory -Disposition $script:needsTriageDisposition }
}

function Get-PowerShellBlockOpenFinding($State, [string[]]$Lines, [int]$Index, [string]$Code) {
    $State.Inside = $Code -notmatch '#>'
    $State.IsHelp = ($Lines[$Index..([Math]::Min($Index + 15, $Lines.Count - 1))] -join "`n") -match '\.SYNOPSIS|\.DESCRIPTION|\.EXAMPLE'
    if ($State.IsHelp) { return ConvertTo-CommentFinding -Category $script:commentBasedHelpCategory -Disposition $script:migrateAndDeleteDisposition }
    if (-not $State.Inside) { return ConvertTo-CommentFinding -Category $script:blockCommentCategory -Disposition $script:needsTriageDisposition }
}

function Get-PowerShellCommentFinding($State, [string[]]$Lines, [int]$Index, [string]$Line, [string]$RelPath) {
    if ($State.Inside) { return Get-PowerShellBlockLineFinding -State $State -Line $Line }
    $code = ConvertTo-StringLiteralStrippedLine -line $Line
    if ($code -match '<#') { return Get-PowerShellBlockOpenFinding -State $State -Lines $Lines -Index $Index -Code $code }
    return Get-PowerShellLineFinding -line $Line -relPath $RelPath
}

function Get-PowerShellLineFinding([string]$line, [string]$relPath) {
    if ($line -match $toolingDirectivePattern) { return }
    if ($line -match $aaaBarePattern) { return Get-BareMarkerFinding -relPath $relPath -markersAllowed $false }
    if ($line -match $aaaNarrativePattern) { return ConvertTo-CommentFinding -Category $script:aaaWithNarrativeCategory -Disposition $script:trimToMarkerDisposition }
    if (Test-SuppressionDirective -line $line) { return ConvertTo-CommentFinding -Category $script:suppressionCategory -Disposition $script:fixTheCauseDisposition }
    if ($line -match $bannerPattern) { return ConvertTo-CommentFinding -Category $script:sectionBannerCategory -Disposition $script:deleteDisposition }
    if ($line -match '^\s*#(?!#)') { return ConvertTo-CommentFinding -Category $script:narrativeCategory -Disposition $script:needsTriageDisposition }
}

function Get-CommentScanRoot([string]$WorkspaceRoot, [string]$Repo, [string]$RepoPath) {
    $scanRoot = if ($RepoPath) { $RepoPath } elseif ($Repo) { Join-Path $WorkspaceRoot $Repo } else { $WorkspaceRoot }
    if (-not (Test-GateDirectory -Path $scanRoot)) { throw "Repo '$Repo' is not a directory under $WorkspaceRoot." }
    return $scanRoot
}

function Get-CommentScanFile([string]$ScanRoot, [string]$PathsFile) {
    $paths = if ($PathsFile) { @(Read-GateFileLine -Path $PathsFile) }
    $items = @(Get-ScanItem -ScanRoot $ScanRoot | Where-Object { (Test-CatalogScanFile -Path $_.FullName -Catalog 'Comment catalog') -and -not (Test-Excluded -Path $_.FullName) })
    Select-ScanPath -PathSet (Get-ScanPathSet -Root $ScanRoot -Paths $paths) -Items $items
}

function Search-CommentFile($File, [string]$Repo, [string]$Rel, [string]$Lang) {
    switch ($Lang) {
        'Python' { Search-Python -file $File -repo $Repo -relPath $Rel }
        'PowerShell' { Search-PowerShell -file $File -repo $Repo -relPath $Rel }
        'Shell' { Search-HashComment -file $File -repo $Repo -relPath $Rel -lang 'Shell' }
        $script:sqlLanguage { Search-HashComment -file $File -repo $Repo -relPath $Rel -lang $script:sqlLanguage -CommentToken '--' -IsNumberedMigration:($Rel -match $script:numberedMigrationPattern) }
        'Yaml' { Search-HashComment -file $File -repo $Repo -relPath $Rel -lang 'Yaml' }
        default { Search-CStyle -file $File -repo $Repo -relPath $Rel -lang $Lang }
    }
}

function Invoke-CommentCatalog {
    param(
        [Parameter(Mandatory)][string]$WorkspaceRoot,
        [Parameter(Mandatory)][AllowEmptyCollection()][string[]]$VendorSuppressionIds,
        [Parameter(Mandatory)][string]$OutputPath,
        [string]$Repo,
        [string]$RepoPath,
        [string]$Only,
        [string]$PathsFile
    )
    $script:vendorSuppressionIds = $VendorSuppressionIds
    if ($RepoPath) {
        $RepoPath = Get-GateItemPath -Path $RepoPath
        if (-not $Repo) { $Repo = Split-Path -Leaf $RepoPath }
        $WorkspaceRoot = Split-Path -Parent $RepoPath
    }
    if (-not (Test-GateDirectory -Path $WorkspaceRoot)) {
        throw "WorkspaceRoot '$WorkspaceRoot' does not exist. Pass -WorkspaceRoot or -RepoPath naming the folder to scan."
    }
    $WorkspaceRoot = Get-GateItemPath -Path $WorkspaceRoot
    $rows = New-Object System.Collections.Generic.List[object]

    Show-ScanStart -WorkspaceRoot $WorkspaceRoot

    $extMap = Get-ScanExtensionMap

    $scanRoot = Get-CommentScanRoot -WorkspaceRoot $WorkspaceRoot -Repo $Repo -RepoPath $RepoPath
    $files = @(Get-CommentScanFile -ScanRoot $scanRoot -PathsFile $PathsFile)

    $total = $files.Count
    $n = 0
    foreach ($f in $files) {
        $n++
        if ($n % 200 -eq 0) { Show-ScanProgress -Scanned $n -Total $total }
        $repo = Get-RepoName -fullPath $f.FullName -root $WorkspaceRoot
        $rel = $f.FullName.Substring($WorkspaceRoot.Length).TrimStart('\')
        try { @(Search-CommentFile -File $f -Repo $repo -Rel $rel -Lang $extMap[$f.Extension]) | Add-Row }
        catch {
            Show-GateConsoleLine -Text ($script:scanCrashLine -f $rel, $_.Exception.Message)
            ConvertTo-ScanCrashRow -Repo $repo -Rel $rel -Lang $extMap[$f.Extension] -Message $_.Exception.Message -Trace ([string]$_.ScriptStackTrace) | Add-Row
        }
    }

    $outDir = Split-Path -Parent $OutputPath
    New-GateDirectory -Path $outDir
    Write-GateCsv -Path $OutputPath -Rows @($rows | Sort-Object Repo, Path, Line)

    if ($Only) {
        $failing = @($rows | Where-Object { $_.Category -ceq $Only })
        Show-OnlyCategoryResult -Failing $failing -Only $Only -OutputPath $OutputPath
        return $(if ($failing.Count) { $script:commandFailed } else { $script:commandSucceeded })
    }

    Show-CatalogSummary -Total $total -Rows $rows -OutputPath $OutputPath
    return $script:commandSucceeded
}
