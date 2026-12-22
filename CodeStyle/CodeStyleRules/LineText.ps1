Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
$script:hashCommentMark = '#'
$script:hashCommentExtensions = @($script:pythonModuleExtension, $script:shellExtension) + $script:powerShellExtensions
$script:slashCommentMark = '//'
$script:newKeyword = 'new'
$script:needsTriageDisposition = 'needs-triage'

$script:astroFence = '---'
$script:astroExpressionOpen = [char]'{'
$script:astroExpressionClose = [char]'}'
$script:astroCodeKind = 'code'
$script:astroStyleKind = 'style'
$script:astroFrontmatterPart = [pscustomobject]@{ Close = [regex]('^\s*' + [regex]::Escape($script:astroFence) + '\s*$'); Kind = $script:astroCodeKind }
$script:astroBlockParts = @(
    [pscustomobject]@{ Open = [regex]'^\s*<script\b'; Close = [regex]'</script\s*>'; Kind = $script:astroCodeKind }
    [pscustomobject]@{ Open = [regex]'^\s*<style\b'; Close = [regex]'</style\s*>'; Kind = $script:astroStyleKind }
)

$script:blankedLine = ' '
$script:tripleQuote = '"""|' + "'''"
$script:pythonOpeners = @('(', '[', '{')
$script:pythonClosers = @(')', ']', '}')
$script:pythonOpenerPattern = '[' + -join @($script:pythonOpeners | ForEach-Object { '\' + $_ }) + ']'
$script:pythonCloserPattern = '[' + -join @($script:pythonClosers | ForEach-Object { '\' + $_ }) + ']'
$script:pythonImportKeyword = 'import'
$script:pythonFromKeyword = 'from'

$script:lineTextJoin = "`n"
$script:lineTextNotFound = -1
$script:lineTextStart = 0
$script:lineTextNext = 1
$script:lineTextPreviousOffset = 1
$script:lineTextPrefixPairOffset = 2
$script:lineTextClosingQuoteWidth = 1
$script:lineTextEscapeWidth = 2
$script:lineTextDoubledQuoteWidth = 2
$script:lineTextNoHole = 0
$script:lineTextDelimiterPairing = 2
$script:lineTextUnpairedRemainder = 1
$script:lineTextWindowSpan = 4
$script:lineTextPrefixDepth = 8
$script:lineTextQuote = [char]'"'
$script:lineTextEscape = [char]'\'
$script:lineTextHoleOpen = [char]'{'
$script:lineTextHoleClose = [char]'}'
$script:lineTextVerbatimMark = [char]'@'
$script:lineTextInterpolationMark = [char]'$'
$script:lineTextDoubleQuoted = '"(?:[^"\\]|\\.)*"'
$script:lineTextDoubleBlank = '""'
$script:lineTextSingleQuoted = "'(?:[^'\\]|\\.)*'"
$script:lineTextSingleBlank = "''"
$script:lineTextHereEnd = '^[''"]@'
$script:lineTextHereStart = '@[''"]\s*$'
$script:lineTextHelpEnd = '#>'
$script:lineTextHelpStart = '<#'
$script:lineTextVerbatimLiteral = '@"(?:[^"]|"")*"'
$script:lineTextVerbatimBlank = '@""'
$script:lineTextCSharpString = '"(?:\\.|[^"\\])*"'
$script:lineTextCharLiteral = "'(?:\\.|[^'\\])'"
$script:lineTextCommentGroup = 'comment'
$script:lineTextStatementEnd = '[;{}]\s*$'

function Get-BracketBalance([string]$Code) {
    ([regex]::Matches($Code, $script:pythonOpenerPattern)).Count - ([regex]::Matches($Code, $script:pythonCloserPattern)).Count
}

function Test-TextHoldsKeyword([string[]]$Lines, [string[]]$Keywords) {
    $text = [string]::Join($script:lineTextJoin, $Lines)
    foreach ($keyword in $Keywords) {
        if ($text.IndexOf($keyword, [StringComparison]::OrdinalIgnoreCase) -ne $script:lineTextNotFound) { return $true }
    }
    $false
}

function ConvertTo-QuoteBlankedCodeLine([string]$Line, [string]$CommentMark) {
    $blanked = $Line -replace $script:lineTextDoubleQuoted, $script:lineTextDoubleBlank -replace $script:lineTextSingleQuoted, $script:lineTextSingleBlank
    $at = $blanked.IndexOf($CommentMark, [StringComparison]::Ordinal)
    if ($at -ne $script:lineTextNotFound) { return $blanked.Remove($at) }
    $blanked
}

function Get-LaunchScanLineIndex([string]$Extension, [string[]]$Lines) {
    if ($script:powerShellExtensions -contains $Extension) { return Get-PowerShellCodeLineIndex -Lines $Lines }
    if ($Extension -eq $script:pythonModuleExtension) { return Get-PythonCodeLineIndex -Lines $Lines }
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) { $i }
}

function Get-PowerShellCodeLineIndex([string[]]$Lines) {
    $inBlock = $false
    $inHelp = $false
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($inBlock) { $inBlock = $line -notmatch $script:lineTextHereEnd; continue }
        if ($line -match $script:lineTextHereStart) { $inBlock = $true; continue }
        if ($inHelp) { $inHelp = $line -notmatch $script:lineTextHelpEnd; continue }
        if ($line -match $script:lineTextHelpStart -and $line -notmatch $script:lineTextHelpEnd) { $inHelp = $true; continue }
        $i
    }
}

function Get-PythonCodeLineIndex([string[]]$Lines) {
    $inBlock = $false
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $toggles = [regex]::Matches($Lines[$i], $script:tripleQuote).Count % $script:lineTextDelimiterPairing -eq $script:lineTextUnpairedRemainder
        if ($inBlock) { $inBlock = -not $toggles; continue }
        if ($toggles) { $inBlock = $true; continue }
        $i
    }
}

function Get-AstroTemplateExpression([string]$Line, [int]$Depth) {
    $kept = [Text.StringBuilder]::new()
    foreach ($c in $Line.ToCharArray()) {
        if ($c -eq $script:astroExpressionOpen) { $Depth++ }
        [void]$kept.Append($(if ($Depth -gt $script:balancedDepth) { $c } else { $script:blankedLine }))
        if ($c -eq $script:astroExpressionClose -and $Depth -gt $script:balancedDepth) { $Depth-- }
    }
    [pscustomobject]@{ Text = $kept.ToString(); Depth = $Depth }
}

function Get-AstroBlockOpen([string]$Line) {
    foreach ($part in $script:astroBlockParts) {
        if (-not $part.Open.IsMatch($Line)) { continue }
        $still = if ($part.Close.IsMatch($Line)) { $null } else { $part }
        return [pscustomobject]@{ Part = $still }
    }
}

function Get-AstroPartLine([string[]]$Lines, [string]$Kind) {
    $kept = [string[]]::new($Lines.Count)
    $part = $null
    $first = $script:firstLineIndex
    if ($Lines.Count -and $script:astroFrontmatterPart.Close.IsMatch($Lines[$script:firstLineIndex])) {
        $part = $script:astroFrontmatterPart
        $kept[$script:firstLineIndex] = $script:blankedLine
        $first = $script:firstLineIndex + $script:lineTextNext
    }
    $depth = $script:balancedDepth
    for ($i = $first; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        $kept[$i] = $script:blankedLine
        if ($part) {
            if ($part.Close.IsMatch($line)) { $part = $null } elseif ($part.Kind -eq $Kind) { $kept[$i] = $line }
            continue
        }
        $opened = Get-AstroBlockOpen -Line $line
        if ($opened) { $part = $opened.Part; continue }
        $expression = Get-AstroTemplateExpression -Line $line -Depth $depth
        $depth = $expression.Depth
        if ($Kind -eq $script:astroCodeKind) { $kept[$i] = $expression.Text }
    }
    , $kept
}

function Get-AstroScriptLine([string[]]$Lines) {
    , (Get-AstroPartLine -Lines $Lines -Kind $script:astroCodeKind)
}

function Get-AstroStyleLine([string[]]$Lines) {
    , (Get-AstroPartLine -Lines $Lines -Kind $script:astroStyleKind)
}

function Get-CodeLiteral([string]$code) {
    $i = $script:lineTextStart
    while ($i -lt $code.Length) {
        if ($code[$i] -ne $script:lineTextQuote) { $i++; continue }

        $start = $i
        $j = Find-LiteralEnd -code $code -start $start
        if ($j -eq $script:lineTextNotFound) { break }
        $length = $j - $start + $script:lineTextClosingQuoteWidth
        [pscustomobject]@{
            Index = $start
            Length = $length
            Value = $code.Substring($start, $length)
        }
        $i = $j + $script:lineTextNext
    }
}

function Find-LiteralEnd([string]$code, [int]$start) {
    $isVerbatim = Test-VerbatimLiteralStart -code $code -start $start
    $hole = $script:lineTextNoHole
    $j = $start + $script:lineTextNext
    while ($j -lt $code.Length) {
        $c = $code[$j]
        if (-not $isVerbatim -and $c -eq $script:lineTextEscape) { $j += $script:lineTextEscapeWidth; continue }
        if ($c -eq $script:lineTextHoleOpen) { $hole++ }
        elseif ($c -eq $script:lineTextHoleClose) { if ($hole -gt $script:lineTextNoHole) { $hole-- } }
        elseif ($c -eq $script:lineTextQuote) {
            $next = Get-AfterLiteralQuote -code $code -j $j -isVerbatim $isVerbatim -hole $hole
            if ($next -eq $script:lineTextNotFound) { return $j }
            $j = $next
            continue
        }
        $j++
    }
    return $script:lineTextNotFound
}

function Test-VerbatimLiteralStart([string]$code, [int]$start) {
    $before = $start - $script:lineTextPreviousOffset
    if ($start -gt $script:lineTextStart -and $code[$before] -eq $script:lineTextVerbatimMark) { return $true }
    return $start -ge $script:lineTextPrefixPairOffset -and $code[$before] -eq $script:lineTextInterpolationMark -and $code[$start - $script:lineTextPrefixPairOffset] -eq $script:lineTextVerbatimMark
}

function Get-AfterLiteralQuote([string]$code, [int]$j, [bool]$isVerbatim, [int]$hole) {
    $after = $j + $script:lineTextNext
    if ($isVerbatim -and $after -lt $code.Length -and $code[$after] -eq $script:lineTextQuote) { return $j + $script:lineTextDoubledQuoteWidth }
    if ($hole -eq $script:lineTextNoHole) { return $script:lineTextNotFound }
    return (Find-HoleLiteralEnd -code $code -k $after) + $script:lineTextNext
}

function Find-HoleLiteralEnd([string]$code, [int]$k) {
    while ($k -lt $code.Length -and $code[$k] -ne $script:lineTextQuote) {
        if ($code[$k] -eq $script:lineTextEscape) { $k++ }
        $k++
    }
    return $k
}

function ConvertTo-LiteralBlankedLine([string]$line) {
    $out = [regex]::Replace($line, $script:lineTextVerbatimLiteral, $script:lineTextVerbatimBlank)
    $out = [regex]::Replace($out, $script:lineTextCSharpString, $script:lineTextDoubleBlank)
    $out = [regex]::Replace($out, $script:lineTextCharLiteral, $script:lineTextSingleBlank)
    return $out
}

$script:literalOrComment = [regex]::new('@"(?:[^"]|"")*"?|"(?:\\.|[^"\\])*"?|''(?:\\.|[^''\\])*''?|`(?:\\.|[^`\\])*`?|(?<comment>//)', 'Compiled')

function ConvertTo-CommentStrippedLine([string]$line) {
    foreach ($m in $script:literalOrComment.Matches($line)) {
        if ($m.Groups[$script:lineTextCommentGroup].Success) { return $line.Remove($m.Index) }
    }
    return $line
}

$script:tsBlankedLiteral = '~'
$script:tsTemplateLiteral = '`(?:\\.|[^`\\])+`'
$script:tsTemplateBlank = '`' + $script:tsBlankedLiteral + '`'
$script:tsDoubleLiteral = '"(?:\\.|[^"\\])+"'
$script:tsDoubleBlank = '"' + $script:tsBlankedLiteral + '"'
$script:tsSingleLiteral = "'(?:\\.|[^'\\])+'"
$script:tsSingleBlank = "'" + $script:tsBlankedLiteral + "'"

function ConvertTo-TsLiteralBlankedLine([string]$line) {
    $out = [regex]::Replace($line, $script:tsTemplateLiteral, $script:tsTemplateBlank)
    $out = [regex]::Replace($out, $script:tsDoubleLiteral, $script:tsDoubleBlank)
    $out = [regex]::Replace($out, $script:tsSingleLiteral, $script:tsSingleBlank)
    return $out
}

function Get-CSharpLineContextTable([string[]]$Lines) {
    $continuations = [string[]]::new($Lines.Count)
    $prefixes = [string[]]::new($Lines.Count)
    $statementPrefix = $null
    $lastLine = $Lines.Count - $script:lineTextPreviousOffset
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        $after = $i + $script:lineTextNext
        if ($after -lt $Lines.Count) {
            $window = $Lines[$after..([Math]::Min($i + $script:lineTextWindowSpan, $lastLine))]
            $continuations[$i] = ($window | ForEach-Object { ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $_) }) -join $script:lineTextJoin
        }
        $prefixes[$i] = $statementPrefix
        $blanked = ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $raw)
        if ($blanked -match $script:lineTextStatementEnd) {
            $statementPrefix = $null
        }
        else {
            $prefixLines = @(@(($statementPrefix -split $script:lineTextJoin) | Where-Object { $_ }) + @($blanked) | Select-Object -Last $script:lineTextPrefixDepth)
            $statementPrefix = $prefixLines -join $script:lineTextJoin
        }
    }
    return [pscustomobject]@{ Continuation = $continuations; PrefixBefore = $prefixes }
}
