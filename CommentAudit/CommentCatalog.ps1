Set-StrictMode -Version Latest
$script:vendorSuppressionIds = @()
$script:commentOnlyRefusal = "COMMENT CATALOG: FAILED (-Only names one category this catalog reports, one of {0}; got '{1}')"
$script:commentCategoryJoin = ', '
$script:commentScanStart = 'Scanning {0} ...'
$script:commentProgressLine = '  {0} / {1} files scanned...'
$script:commentFailLine = 'FAIL  {0}:{1} {2}/{3} {4}'
$script:commentCaseCount = '1 case(s)'
$script:commentOnlyResult = 'COMMENT CATALOG: category {0}, {1} failing row(s); the full CSV is {2}'
$script:commentScannedLine = 'Scanned {0} files. Wrote {1} rows to {2}'

function Show-OnlyCategoryRefusal([string[]]$Categories, [string]$Only) {
    Show-GateConsoleLine -Text ($script:commentOnlyRefusal -f ($Categories -join $script:commentCategoryJoin), $Only)
}

function Show-ScanStart([string]$WorkspaceRoot) {
    Show-GateConsoleLine -Text ($script:commentScanStart -f $WorkspaceRoot)
}

function Show-ScanProgress([int]$Scanned, [int]$Total) {
    Show-GateConsoleLine -Text ($script:commentProgressLine -f $Scanned, $Total)
}

function Show-OnlyCategoryResult([object[]]$Failing, [string]$Only, [string]$OutputPath) {
    foreach ($row in $Failing) { Show-GateConsoleLine -Text ($script:commentFailLine -f $row.Path, $row.Line, $row.Category, $row.Disposition, ([string]$row.Snippet).Trim()) }
    Show-GateConsoleLine -Text $script:commentCaseCount
    Show-GateConsoleLine -Text ($script:commentOnlyResult -f $Only, $Failing.Count, $OutputPath)
}

function Show-CatalogSummary([int]$Total, [Collections.Generic.List[object]]$Rows, [string]$OutputPath) {
    Show-GateConsoleLine -Text ($script:commentScannedLine -f $Total, $Rows.Count, $OutputPath)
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
$script:scanCrashFileGroup = 'file'
$script:scanCrashLineGroup = 'line'

function ConvertTo-ScanCrashRow([string]$Repo, [string]$Rel, [string]$Lang, [string]$Message, [string]$Trace) {
    $frame = $script:scanCrashFramePattern.Match($Trace)
    [pscustomobject]@{
        Repo        = $Repo
        Path        = $Rel
        Line        = $script:scanCrashNoLine
        Language    = $Lang
        Category    = $script:scanCrashedCategory
        Disposition = $script:fixTheScanDisposition
        Snippet     = $(if ($frame.Success) { $script:scanCrashSiteFormat -f $Message, $frame.Groups[$script:scanCrashFileGroup].Value, $frame.Groups[$script:scanCrashLineGroup].Value } else { $Message })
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

$script:excludeDirNames = @(
    'bin', 'obj', 'node_modules', 'dist', 'dist-test', 'dist-integration', '.angular', 'venv', '.venv', '__pycache__',
    '.git', '.vs', '.idea', 'lib', 'coverage', '.astro', 'playwright-report', 'cucumber-report', '.features-gen', 'test-results', 'StrykerOutput'
)

$script:csharpOnlyExcludeDirNames = @('Migrations')

$script:excludePathFragments = @('\build\lib\')
$script:commentCSharpExtension = '.cs'
$script:commentVenvFolder = '^\.?venv'
$script:commentLikeFormat = '*{0}*'
$script:commentPathSeparator = '\'

function Test-Excluded([string]$Path) {
    $parts = $Path.Split([System.IO.Path]::DirectorySeparatorChar)
    foreach ($p in $parts) {
        if ($script:excludeDirNames -contains $p) { return $true }
        if ([IO.Path]::GetExtension($Path) -eq $script:commentCSharpExtension -and $script:csharpOnlyExcludeDirNames -contains $p) { return $true }
        if ($p -match $script:commentVenvFolder) { return $true }
    }
    if ([IO.Path]::GetFileName($Path).EndsWith($script:minifiedStyleSuffix, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    foreach ($frag in $script:excludePathFragments) {
        if ($Path -like ($script:commentLikeFormat -f $frag)) { return $true }
    }
    return $false
}

function Get-RepoName([string]$fullPath, [string]$root) {
    if ($RepoPath -and $fullPath.StartsWith($RepoPath + $script:commentPathSeparator, [StringComparison]::OrdinalIgnoreCase)) { return $Repo }
    $rel = $fullPath.Substring($root.Length).TrimStart($script:commentPathSeparator)
    $repoName, $null = $rel.Split($script:commentPathSeparator)
    return $repoName
}

$script:suppressionPattern = '(#pragma\s+warning\s+(disable|restore)|(eslint|stylelint)-disable|' + $script:messageSuppressionAttribute + '|(#|--)\s*' + $script:noqaDirective + '\b|#\s*type:\s*ignore|#\s*pylint:\s*disable|#\s*pyright:\s*ignore|PSScriptAnalyzer\s+disable|ReSharper\s+disable|NOSONAR|@ts-(nocheck|ignore|expect-error)\b|\b(istanbul|c8)\s+ignore\b|Stryker\s+disable)'
$script:aaaBarePattern = '^\s*(//|#)\s*' + $script:aaaMarkerAlternation + '\s*$'
$script:aaaNarrativePattern = '^\s*(//|#)\s*' + $script:aaaMarkerAlternation + '\b\s*[:—-]'
$script:bannerPattern = '^\s*(//|#)\s*[─═—\-=]{3,}'
$script:pinnedActionVersionPattern = '^\s*-?\s*uses:\s*\S+@[0-9a-f]{' + $script:actionShaDigits + '}\s+#\s*v?[\w.\-]+\s*$'
$script:toolingDirectivePattern = '^\s*(//\s*@ts-check|#Requires\s+-\w+(\s+(@\{[^}]*\}|\S+))?)\s*$'
$script:commentWhitespaceRun = '\s+'
$script:commentSnippetSpacing = ' '

function ConvertTo-CommentRow($repo, $relPath, $lineNum, $lang, $category, $disposition, $snippet) {
    [pscustomobject]@{
        Repo        = $repo
        Path        = $relPath
        Line        = $lineNum
        Language    = $lang
        Category    = $category
        Disposition = $disposition
        Snippet     = ($snippet.Trim() -replace $script:commentWhitespaceRun, $script:commentSnippetSpacing)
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

$script:stringLiteralPattern = '"(?:[^"\\]|\\.)*"|''(?:[^''\\]|\\.)*''|`(?:[^`\\]|\\.)*`'

function ConvertTo-StringLiteralStrippedLine([string]$line) {
    return [regex]::Replace($line, $script:stringLiteralPattern, [string]::Empty)
}

$script:vendorPragmaPattern = '^\s*#pragma\s+warning\s+(disable|restore)\s+(?<ids>\w+(\s*,\s*\w+)*)\s*$'
$script:vendorIdsGroup = 'ids'
$script:vendorIdSeparator = '\s*,\s*'

function Test-VendorSuppression([string]$code) {
    $pragma = [regex]::Match($code, $script:vendorPragmaPattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $pragma.Success) { return $false }
    return -not @($pragma.Groups[$script:vendorIdsGroup].Value -split $script:vendorIdSeparator | Where-Object { $_ -cnotin $script:vendorSuppressionIds }).Count
}

function Test-SuppressionDirective([string]$line) {
    $code = ConvertTo-StringLiteralStrippedLine -line $line
    return $code -match $script:suppressionPattern -and -not (Test-VendorSuppression -code $code)
}

$script:commentLineSplit = "`r?`n"

function Search-CStyle($file, $repo, $relPath, $lang) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $lines = $text -split $script:commentLineSplit
    $block = @{ Inside = $false; IsDoc = $false }
    for ($i = $script:firstLineIndex; $i -lt $lines.Count; $i++) {
        $finding = Get-CStyleLineFinding -line $lines[$i] -block $block -relPath $relPath -lang $lang
        if ($finding) { ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($i + $script:firstLineNumber) -lang $lang -category $finding.Category -disposition $finding.Disposition -snippet $lines[$i] }
    }
}

function ConvertTo-CommentFinding([string]$Category, [string]$Disposition) {
    @{ Category = $Category; Disposition = $Disposition }
}

$script:cStyleBlockOpen = '/\*'
$script:cStyleBlockClose = '\*/'
$script:cStyleDocOpen = '/\*\*'
$script:cStyleBlockContinuation = '^\s*\*'
$script:cStyleXmlDoc = '^\s*///'
$script:cStyleLineComment = '^\s*//(?!/)\S?'
$script:cStyleTrailingAfterStatement = ';\s*//(?!/)'
$script:cStyleTrailingAfterBrace = '\}\s*//(?!/)'

function Get-CStyleLineFinding([string]$line, $block, [string]$relPath, [string]$lang) {
    if ($block.Inside) { return Step-CStyleBlockLine -line $line -block $block }
    $code = ConvertTo-StringLiteralStrippedLine -line $line
    if ($code -match $script:cStyleBlockOpen) { return Open-CStyleBlock -code $code -block $block }
    return Get-CStyleLineCommentFinding -line $line -relPath $relPath -lang $lang
}

function Step-CStyleBlockLine([string]$line, $block) {
    if ($line -match $script:cStyleBlockClose) { $block.Inside = $false }
    if (-not $block.IsDoc -and -not [string]::IsNullOrWhiteSpace($line) -and $line -notmatch $script:cStyleBlockContinuation) { return ConvertTo-CommentFinding -Category $script:blockCommentCategory -Disposition $script:needsTriageDisposition }
}

function Open-CStyleBlock([string]$code, $block) {
    $block.IsDoc = $code -match $script:cStyleDocOpen
    $block.Inside = $code -notmatch $script:cStyleBlockClose
    if ($code -match $script:suppressionPattern) { return ConvertTo-CommentFinding -Category $script:suppressionCategory -Disposition $script:fixTheCauseDisposition }
    $category = if ($block.IsDoc) { $script:jsdocBlockCategory } else { $script:blockCommentCategory }
    return ConvertTo-CommentFinding -Category $category -Disposition $script:needsTriageDisposition
}

function Get-CStyleLineCommentFinding([string]$line, [string]$relPath, [string]$lang) {
    if ($line -match $script:cStyleXmlDoc) { return ConvertTo-CommentFinding -Category $script:xmlDocCategory -Disposition $script:deleteOrMigrateDisposition }
    if ($line -match $script:toolingDirectivePattern) { return }
    if ($line -match $script:aaaBarePattern) { return Get-BareMarkerFinding -relPath $relPath -markersAllowed ($lang -eq $script:scanCSharpLanguage) }
    if ($line -match $script:aaaNarrativePattern) { return ConvertTo-CommentFinding -Category $script:aaaWithNarrativeCategory -Disposition $script:trimToMarkerDisposition }
    if (Test-SuppressionDirective -line $line) { return ConvertTo-CommentFinding -Category $script:suppressionCategory -Disposition $script:fixTheCauseDisposition }
    if ($line -match $script:bannerPattern) { return ConvertTo-CommentFinding -Category $script:sectionBannerCategory -Disposition $script:deleteDisposition }
    if ($line -match $script:cStyleLineComment) { return ConvertTo-CommentFinding -Category $script:narrativeCategory -Disposition $script:needsTriageDisposition }
    if ($line -match $script:cStyleTrailingAfterStatement -or $line -match $script:cStyleTrailingAfterBrace) { return ConvertTo-CommentFinding -Category $script:trailingCommentCategory -Disposition $script:needsTriageDisposition }
}

function Get-BareMarkerFinding([string]$relPath, [bool]$markersAllowed) {
    if (-not $markersAllowed) { return ConvertTo-CommentFinding -Category $script:aaaOutsideCSharpCategory -Disposition $script:deleteDisposition }
    if ((Get-ScanArea -RelativePath $relPath) -eq $script:scanUnitArea) { return $null }
    return ConvertTo-CommentFinding -Category $script:aaaOutsideUnitTestsCategory -Disposition $script:deleteDisposition
}

$script:hashCommentToken = '#'
$script:sqlCommentToken = '--'
$script:hashLeadingPattern = '^\s*#(?!\!)'
$script:tokenLeadingFormat = '^\s*{0}'
$script:tokenTrailingFormat = '\S.*\s{0}\s\S'
$script:tokenBannerFormat = '^\s*{0}\s*[─═—\-=]{{3,}}'
$script:tokenAaaBareFormat = '^\s*{0}\s*{1}\s*$'
$script:tokenAaaNarrativeFormat = '^\s*{0}\s*{1}\b\s*[:—-]'
$script:pythonDoubleDocstring = '"""[\s\S]*?"""'
$script:pythonSingleDocstring = "'''[\s\S]*?'''"
$script:docstringBlankedCharacter = '[^\n]'

function Search-HashComment($file, $repo, $relPath, $lang, [switch]$StripPythonDocstrings, [string]$CommentToken = $script:hashCommentToken, [switch]$IsNumberedMigration) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $token = [regex]::Escape($CommentToken)
    $leadingPattern = if ($CommentToken -eq $script:hashCommentToken) { $script:hashLeadingPattern } else { $script:tokenLeadingFormat -f $token }
    $trailingPattern = $script:tokenTrailingFormat -f $token
    $tokenBanner = $script:tokenBannerFormat -f $token
    $tokenAaaBare = $script:tokenAaaBareFormat -f $token, $script:aaaMarkerAlternation
    $tokenAaaNarrative = $script:tokenAaaNarrativeFormat -f $token, $script:aaaMarkerAlternation
    if ($StripPythonDocstrings) {
        $text = [regex]::Replace($text, $script:pythonDoubleDocstring, { param($m) $m.Value -replace $script:docstringBlankedCharacter })
        $text = [regex]::Replace($text, $script:pythonSingleDocstring, { param($m) $m.Value -replace $script:docstringBlankedCharacter })
    }
    $lines = $text -split $script:commentLineSplit
    $patterns = @{ Leading = $leadingPattern; Trailing = $trailingPattern; Banner = $tokenBanner; AaaBare = $tokenAaaBare; AaaNarrative = $tokenAaaNarrative }
    $inMigrationHeader = $IsNumberedMigration
    for ($i = $script:firstLineIndex; $i -lt $lines.Count; $i++) {
        $line = $lines[$i]
        if ($inMigrationHeader -and $line -match $leadingPattern) { continue }
        $inMigrationHeader = $inMigrationHeader -and [string]::IsNullOrWhiteSpace($line)
        $finding = Get-HashLineFinding -line $line -patterns $patterns -lang $lang -IsNumberedMigration $IsNumberedMigration
        if ($finding) { ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($i + $script:firstLineNumber) -lang $lang -category $finding.Category -disposition $finding.Disposition -snippet $line }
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
    if ($lang -eq $script:scanYamlLanguage -and $line -match $script:pinnedActionVersionPattern) { return }
    if ((ConvertTo-StringLiteralStrippedLine -line $line) -match $patterns.Trailing) { return ConvertTo-CommentFinding -Category $script:trailingCommentCategory -Disposition $script:needsTriageDisposition }
}

$script:pythonDocstringStart = '^[rRuU]?["'']'
$script:pythonWholeString = '^[rRuU]?(?:"""[\s\S]*?"""|''''''[\s\S]*?''''''|"(?:[^"\\]|\\.)*"|''(?:[^''\\]|\\.)*'')\s*(?:#.*)?$'
$script:pythonDefinitionStart = '^(?:async\s+)?(?:def|class)\s'
$script:pythonHeaderEnd = ':\s*(?:#.*)?$'
$script:pythonRouteDecorator = '^@[\w.]+\.(?:get|post|put|patch|delete|head|options|trace|api_route)\('

$script:pythonLineCode = 'code'
$script:pythonLineSkipped = 'skipped'
$script:pythonLineDocstring = 'docstring'
$script:pythonLinePublished = 'published'
$script:pythonTripleWidth = 3
$script:pythonQuoteWidth = 1
$script:pythonEscape = [char]'\'
$script:pythonCommentMark = [char]'#'

function Get-PythonQuoteClose([string]$Code, [int]$Start) {
    $quote = $Code[$Start]
    $j = $Start + $script:pythonQuoteWidth
    while ($j -lt $Code.Length -and $Code[$j] -ne $quote) {
        if ($Code[$j] -eq $script:pythonEscape) { $j++ }
        $j++
    }
    return $j
}

function Get-PythonStringEnd([string]$Code, [int]$Start) {
    $triple = ([string]$Code[$Start]) * $script:pythonTripleWidth
    $afterTriple = $Start + $script:pythonTripleWidth
    if ($afterTriple -le $Code.Length -and $Code.Substring($Start, $script:pythonTripleWidth) -eq $triple) {
        $close = $Code.IndexOf($triple, $afterTriple)
        if ($close -eq $script:notFoundIndex) { return @{ Open = $triple; Next = $Code.Length } }
        return @{ Open = $null; Next = $close + $script:pythonTripleWidth }
    }
    return @{ Open = $null; Next = (Get-PythonQuoteClose -Code $Code -Start $Start) + $script:pythonQuoteWidth }
}

function Get-PythonOpenTriple([string]$Code, [string]$Open) {
    $i = $script:firstCharacterIndex
    if ($Open) {
        $close = $Code.IndexOf($Open)
        if ($close -eq $script:notFoundIndex) { return $Open }
        $i = $close + $script:pythonTripleWidth
    }
    while ($i -lt $Code.Length) {
        $c = $Code[$i]
        if ($c -eq $script:pythonCommentMark) { return $null }
        if ($c -ne [char]'"' -and $c -ne [char]"'") {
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
    if (-not $State.Expecting) { return $script:pythonLineCode }
    if (-not $Trimmed.Length -or $Trimmed.StartsWith($script:hashCommentToken)) { return $script:pythonLineSkipped }
    $State.Expecting = $false
    if (-not ($Trimmed -match $script:pythonDocstringStart -and ($State.Open -or $Trimmed -match $script:pythonWholeString))) { return $script:pythonLineCode }
    if ($State.RouteHeader) { return $script:pythonLinePublished }
    return $script:pythonLineDocstring
}

function Step-PythonHeader($State, [string]$Trimmed) {
    if ($Trimmed -match $script:pythonRouteDecorator) { $State.Routed = $true }
    if ($Trimmed -match $script:pythonDefinitionStart) {
        $State.InHeader = $true
        $State.RouteHeader = $State.Routed
        $State.Routed = $false
    }
    if ($State.InHeader -and $Trimmed -match $script:pythonHeaderEnd) {
        $State.InHeader = $false
        $State.Expecting = $true
    }
}

function Get-PythonDocstringLine([string[]]$Lines) {
    $state = @{ Open = $null; Expecting = $true; InHeader = $false; Routed = $false; RouteHeader = $false }
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $wasOpen = $state.Open
        $state.Open = Get-PythonOpenTriple -Code $Lines[$i] -Open $wasOpen
        if ($wasOpen) { continue }
        $trimmed = $Lines[$i].Trim()
        $kind = Get-PythonLineKind -State $state -Trimmed $trimmed
        if ($kind -eq $script:pythonLineDocstring) { $i }
        if ($kind -ne $script:pythonLineCode) { continue }
        Step-PythonHeader -State $state -Trimmed $trimmed
    }
}

function Search-Python($file, $repo, $relPath) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $lines = $text -split $script:commentLineSplit
    foreach ($index in @(Get-PythonDocstringLine -Lines $lines)) {
        ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($index + $script:firstLineNumber) -lang $script:scanPythonLanguage -category $script:docstringCategory -disposition $script:migrateAndDeleteDisposition -snippet $lines[$index]
    }
    Search-HashComment -file $file -repo $repo -relPath $relPath -lang $script:scanPythonLanguage -StripPythonDocstrings
}

function Search-PowerShell($file, $repo, $relPath) {
    $text = Read-GateFileText -Path $file.FullName -ErrorAction SilentlyContinue
    if (-not $text) { return }
    $lines = $text -split $script:commentLineSplit
    $state = @{ Inside = $false; IsHelp = $false; HereStringEnd = $null }
    for ($i = $script:firstLineIndex; $i -lt $lines.Count; $i++) {
        $line = Get-PowerShellJudgedText -State $state -Line $lines[$i]
        if ($null -eq $line) { continue }
        $finding = Get-PowerShellCommentFinding -State $state -Lines $lines -Index $i -Line $line -RelPath $relPath
        if ($finding) { ConvertTo-CommentRow -repo $repo -relPath $relPath -lineNum ($i + $script:firstLineNumber) -lang $script:scanPowerShellLanguage -category $finding.Category -disposition $finding.Disposition -snippet $line }
    }
}

$script:hereStringOpenPattern = '@([''"])\s*$'
$script:hereStringQuoteGroup = 1
$script:hereStringMark = '@'
$script:powerShellBlockClose = '#>'
$script:powerShellBlockOpen = '<#'
$script:helpWindowLines = 16
$script:helpKeywordPattern = '\.SYNOPSIS|\.DESCRIPTION|\.EXAMPLE'
$script:helpLineJoin = "`n"
$script:powerShellLineComment = '^\s*#(?!#)'

function Get-PowerShellJudgedText($State, [string]$Line) {
    if ($State.HereStringEnd) {
        if (-not $Line.StartsWith($State.HereStringEnd)) { return $null }
        $Line = $Line.Substring($State.HereStringEnd.Length)
        $State.HereStringEnd = $null
    }
    $open = [regex]::Match((ConvertTo-StringLiteralStrippedLine -line $Line), $script:hereStringOpenPattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $State.Inside -and $open.Success) {
        $State.HereStringEnd = $open.Groups[$script:hereStringQuoteGroup].Value + $script:hereStringMark
        return $Line.Remove($Line.LastIndexOf($script:hereStringMark))
    }
    return $Line
}

function Get-PowerShellBlockLineFinding($State, [string]$Line) {
    if ($Line -match $script:powerShellBlockClose) { $State.Inside = $false }
    if (-not $State.IsHelp -and -not [string]::IsNullOrWhiteSpace($Line)) { return ConvertTo-CommentFinding -Category $script:blockCommentCategory -Disposition $script:needsTriageDisposition }
}

function Get-PowerShellBlockOpenFinding($State, [string[]]$Lines, [int]$Index, [string]$Code) {
    $State.Inside = $Code -notmatch $script:powerShellBlockClose
    $State.IsHelp = (@($Lines | Select-Object -Skip $Index -First $script:helpWindowLines) -join $script:helpLineJoin) -match $script:helpKeywordPattern
    if ($State.IsHelp) { return ConvertTo-CommentFinding -Category $script:commentBasedHelpCategory -Disposition $script:migrateAndDeleteDisposition }
    if (-not $State.Inside) { return ConvertTo-CommentFinding -Category $script:blockCommentCategory -Disposition $script:needsTriageDisposition }
}

function Get-PowerShellCommentFinding($State, [string[]]$Lines, [int]$Index, [string]$Line, [string]$RelPath) {
    if ($State.Inside) { return Get-PowerShellBlockLineFinding -State $State -Line $Line }
    $code = ConvertTo-StringLiteralStrippedLine -line $Line
    if ($code -match $script:powerShellBlockOpen) { return Get-PowerShellBlockOpenFinding -State $State -Lines $Lines -Index $Index -Code $code }
    return Get-PowerShellLineFinding -line $Line -relPath $RelPath
}

function Get-PowerShellLineFinding([string]$line, [string]$relPath) {
    if ($line -match $script:toolingDirectivePattern) { return }
    if ($line -match $script:aaaBarePattern) { return Get-BareMarkerFinding -relPath $relPath -markersAllowed $false }
    if ($line -match $script:aaaNarrativePattern) { return ConvertTo-CommentFinding -Category $script:aaaWithNarrativeCategory -Disposition $script:trimToMarkerDisposition }
    if (Test-SuppressionDirective -line $line) { return ConvertTo-CommentFinding -Category $script:suppressionCategory -Disposition $script:fixTheCauseDisposition }
    if ($line -match $script:bannerPattern) { return ConvertTo-CommentFinding -Category $script:sectionBannerCategory -Disposition $script:deleteDisposition }
    if ($line -match $script:powerShellLineComment) { return ConvertTo-CommentFinding -Category $script:narrativeCategory -Disposition $script:needsTriageDisposition }
}

$script:commentMissingRepo = "Repo '{0}' is not a directory under {1}."
$script:commentScanCatalogName = 'Comment catalog'
$script:commentMissingRoot = "WorkspaceRoot '{0}' does not exist. Pass -WorkspaceRoot or -RepoPath naming the folder to scan."
$script:commentProgressEvery = 200
$script:commentNoneScanned = 0
$script:commentProgressRemainder = 0

function Get-CommentScanRoot([string]$WorkspaceRoot, [string]$Repo, [string]$RepoPath) {
    $scanRoot = if ($RepoPath) { $RepoPath } elseif ($Repo) { Join-Path $WorkspaceRoot $Repo } else { $WorkspaceRoot }
    if (-not (Test-GateDirectory -Path $scanRoot)) { throw ($script:commentMissingRepo -f $Repo, $WorkspaceRoot) }
    return $scanRoot
}

function Get-CommentScanFile([string]$ScanRoot, [string]$PathsFile) {
    $paths = if ($PathsFile) { @(Read-GateFileLine -Path $PathsFile) }
    $items = @(Get-ScanItem -ScanRoot $ScanRoot | Where-Object { (Test-CatalogScanFile -Path $_.FullName -Catalog $script:commentScanCatalogName) -and -not (Test-Excluded -Path $_.FullName) })
    Select-ScanPath -PathSet (Get-ScanPathSet -Root $ScanRoot -Paths $paths) -Items $items
}

function Search-CommentFile($File, [string]$Repo, [string]$Rel, [string]$Lang) {
    if ($Lang -eq $script:scanPythonLanguage) { return Search-Python -file $File -repo $Repo -relPath $Rel }
    if ($Lang -eq $script:scanPowerShellLanguage) { return Search-PowerShell -file $File -repo $Repo -relPath $Rel }
    if ($Lang -eq $script:scanShellLanguage -or $Lang -eq $script:scanYamlLanguage) { return Search-HashComment -file $File -repo $Repo -relPath $Rel -lang $Lang }
    if ($Lang -eq $script:sqlLanguage) { return Search-HashComment -file $File -repo $Repo -relPath $Rel -lang $script:sqlLanguage -CommentToken $script:sqlCommentToken -IsNumberedMigration:($Rel -match $script:numberedMigrationPattern) }
    Search-CStyle -file $File -repo $Repo -relPath $Rel -lang $Lang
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
        throw ($script:commentMissingRoot -f $WorkspaceRoot)
    }
    $WorkspaceRoot = Get-GateItemPath -Path $WorkspaceRoot
    $rows = New-Object System.Collections.Generic.List[object]

    Show-ScanStart -WorkspaceRoot $WorkspaceRoot

    $extMap = Get-ScanExtensionMap

    $scanRoot = Get-CommentScanRoot -WorkspaceRoot $WorkspaceRoot -Repo $Repo -RepoPath $RepoPath
    $files = @(Get-CommentScanFile -ScanRoot $scanRoot -PathsFile $PathsFile)

    $total = $files.Count
    $n = $script:commentNoneScanned
    foreach ($f in $files) {
        $n++
        if ($n % $script:commentProgressEvery -eq $script:commentProgressRemainder) { Show-ScanProgress -Scanned $n -Total $total }
        $repo = Get-RepoName -fullPath $f.FullName -root $WorkspaceRoot
        $rel = $f.FullName.Substring($WorkspaceRoot.Length).TrimStart($script:commentPathSeparator)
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
