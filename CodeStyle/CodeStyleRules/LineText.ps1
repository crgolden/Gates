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

function Get-BracketBalance([string]$Code) {
    ([regex]::Matches($Code, $script:pythonOpenerPattern)).Count - ([regex]::Matches($Code, $script:pythonCloserPattern)).Count
}

function Test-TextHoldsKeyword([string[]]$Lines, [string[]]$Keywords) {
    $text = [string]::Join("`n", $Lines)
    foreach ($keyword in $Keywords) {
        if ($text.IndexOf($keyword, [StringComparison]::OrdinalIgnoreCase) -ge 0) { return $true }
    }
    $false
}

function ConvertTo-QuoteBlankedCodeLine([string]$Line, [string]$CommentMark) {
    $blanked = $Line -replace '"(?:[^"\\]|\\.)*"', '""' -replace "'(?:[^'\\]|\\.)*'", "''"
    $at = $blanked.IndexOf($CommentMark, [StringComparison]::Ordinal)
    if ($at -ge 0) { return $blanked.Substring(0, $at) }
    $blanked
}

function Get-LaunchScanLineIndex([string]$Extension, [string[]]$Lines) {
    if ($script:powerShellExtensions -contains $Extension) { return Get-PowerShellCodeLineIndex -Lines $Lines }
    if ($Extension -eq $script:pythonModuleExtension) { return Get-PythonCodeLineIndex -Lines $Lines }
    for ($i = 0; $i -lt $Lines.Count; $i++) { $i }
}

function Get-PowerShellCodeLineIndex([string[]]$Lines) {
    $inBlock = $false
    $inHelp = $false
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($inBlock) { $inBlock = $line -notmatch '^[''"]@'; continue }
        if ($line -match '@[''"]\s*$') { $inBlock = $true; continue }
        if ($inHelp) { $inHelp = $line -notmatch '#>'; continue }
        if ($line -match '<#' -and $line -notmatch '#>') { $inHelp = $true; continue }
        $i
    }
}

function Get-PythonCodeLineIndex([string[]]$Lines) {
    $inBlock = $false
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $toggles = [regex]::Matches($Lines[$i], $script:tripleQuote).Count % 2 -eq 1
        if ($inBlock) { $inBlock = -not $toggles; continue }
        if ($toggles) { $inBlock = $true; continue }
        $i
    }
}

function Get-AstroTemplateExpression([string]$Line, [int]$Depth) {
    $kept = [Text.StringBuilder]::new()
    foreach ($c in $Line.ToCharArray()) {
        if ($c -eq $script:astroExpressionOpen) { $Depth++ }
        [void]$kept.Append($(if ($Depth -gt 0) { $c } else { $script:blankedLine }))
        if ($c -eq $script:astroExpressionClose -and $Depth -gt 0) { $Depth-- }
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
    $first = 0
    if ($Lines.Count -gt 0 -and $script:astroFrontmatterPart.Close.IsMatch($Lines[0])) {
        $part = $script:astroFrontmatterPart
        $kept[0] = $script:blankedLine
        $first = 1
    }
    $depth = 0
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
    $i = 0
    while ($i -lt $code.Length) {
        if ($code[$i] -ne '"') { $i++; continue }

        $start = $i
        $j = Find-LiteralEnd -code $code -start $start
        if ($j -lt 0) { break }
        [pscustomobject]@{
            Index = $start
            Length = $j - $start + 1
            Value = $code.Substring($start, $j - $start + 1)
        }
        $i = $j + 1
    }
}

function Find-LiteralEnd([string]$code, [int]$start) {
    $isVerbatim = Test-VerbatimLiteralStart -code $code -start $start
    $hole = 0
    $j = $start + 1
    while ($j -lt $code.Length) {
        $c = $code[$j]
        if (-not $isVerbatim -and $c -eq '\') { $j += 2; continue }
        if ($c -eq '{') { $hole++ }
        elseif ($c -eq '}') { $hole = [Math]::Max(0, $hole - 1) }
        elseif ($c -eq '"') {
            $next = Get-AfterLiteralQuote -code $code -j $j -isVerbatim $isVerbatim -hole $hole
            if ($next -lt 0) { return $j }
            $j = $next
            continue
        }
        $j++
    }
    return -1
}

function Test-VerbatimLiteralStart([string]$code, [int]$start) {
    if ($start -gt 0 -and $code[$start - 1] -eq '@') { return $true }
    return $start -gt 1 -and $code[$start - 1] -eq '$' -and $code[$start - 2] -eq '@'
}

function Get-AfterLiteralQuote([string]$code, [int]$j, [bool]$isVerbatim, [int]$hole) {
    if ($isVerbatim -and $j + 1 -lt $code.Length -and $code[$j + 1] -eq '"') { return $j + 2 }
    if ($hole -eq 0) { return -1 }
    return (Find-HoleLiteralEnd -code $code -k ($j + 1)) + 1
}

function Find-HoleLiteralEnd([string]$code, [int]$k) {
    while ($k -lt $code.Length -and $code[$k] -ne '"') {
        if ($code[$k] -eq '\') { $k++ }
        $k++
    }
    return $k
}

function ConvertTo-LiteralBlankedLine([string]$line) {
    $out = [regex]::Replace($line, '@"(?:[^"]|"")*"', '@""')
    $out = [regex]::Replace($out, '"(?:\\.|[^"\\])*"', '""')
    $out = [regex]::Replace($out, "'(?:\\.|[^'\\])'", "''")
    return $out
}

$script:literalOrComment = [regex]::new('@"(?:[^"]|"")*"?|"(?:\\.|[^"\\])*"?|''(?:\\.|[^''\\])*''?|`(?:\\.|[^`\\])*`?|(?<comment>//)', 'Compiled')

function ConvertTo-CommentStrippedLine([string]$line) {
    foreach ($m in $script:literalOrComment.Matches($line)) {
        if ($m.Groups['comment'].Success) { return $line.Substring(0, $m.Index) }
    }
    return $line
}

$script:tsBlankedLiteral = '~'

function ConvertTo-TsLiteralBlankedLine([string]$line) {
    $out = [regex]::Replace($line, '`(?:\\.|[^`\\])+`', "``$script:tsBlankedLiteral``")
    $out = [regex]::Replace($out, '"(?:\\.|[^"\\])+"', """$script:tsBlankedLiteral""")
    $out = [regex]::Replace($out, "'(?:\\.|[^'\\])+'", "'$script:tsBlankedLiteral'")
    return $out
}

function Get-CSharpLineContextTable([string[]]$Lines) {
    $continuations = [string[]]::new($Lines.Count)
    $prefixes = [string[]]::new($Lines.Count)
    $statementPrefix = $null
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        if ($raw.Trim() -eq '') { continue }
        if ($i + 1 -lt $Lines.Count) {
            $window = $Lines[($i + 1)..([Math]::Min($i + 4, $Lines.Count - 1))]
            $continuations[$i] = ($window | ForEach-Object { ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $_) }) -join "`n"
        }
        $prefixes[$i] = $statementPrefix
        $blanked = ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $raw)
        if ($blanked -match '[;{}]\s*$') {
            $statementPrefix = $null
        }
        else {
            $prefixLines = @(($statementPrefix -split "`n") | Where-Object { $_ -ne '' }) + @($blanked)
            if ($prefixLines.Count -gt 8) { $prefixLines = $prefixLines[-8..-1] }
            $statementPrefix = $prefixLines -join "`n"
        }
    }
    return [pscustomobject]@{ Continuation = $continuations; PrefixBefore = $prefixes }
}
