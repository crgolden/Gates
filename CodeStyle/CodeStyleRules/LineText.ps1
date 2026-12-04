. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
$script:hashCommentMark = '#'
$script:slashCommentMark = '//'
$script:newKeyword = 'new'
$script:needsTriageDisposition = 'needs-triage'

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
    $statementPrefix = ''
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $continuations[$i] = ''
        $prefixes[$i] = ''
        $raw = $Lines[$i]
        if ($raw.Trim() -eq '') { continue }
        if ($i + 1 -lt $Lines.Count) {
            $window = $Lines[($i + 1)..([Math]::Min($i + 4, $Lines.Count - 1))]
            $continuations[$i] = ($window | ForEach-Object { ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $_) }) -join "`n"
        }
        $prefixes[$i] = $statementPrefix
        $blanked = ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $raw)
        if ($blanked -match '[;{}]\s*$') {
            $statementPrefix = ''
        }
        else {
            $prefixLines = @(($statementPrefix -split "`n") | Where-Object { $_ -ne '' }) + @($blanked)
            if ($prefixLines.Count -gt 8) { $prefixLines = $prefixLines[-8..-1] }
            $statementPrefix = $prefixLines -join "`n"
        }
    }
    return [pscustomobject]@{ Continuation = $continuations; PrefixBefore = $prefixes }
}
