Set-StrictMode -Version Latest
$script:csharpSeparatorCallees = @('Replace', 'Join', 'Split', 'Trim', 'TrimStart', 'TrimEnd', 'AppendJoin')
$script:csharpEmptyKeyCallees = @('AddModelError')
$script:csharpComparisons = @('==', '!=')
$script:csharpPatternKeywords = @('case', 'is')
$script:csharpReturnKeywords = @('return')
$script:csharpArrow = '=>'
$script:csharpCoalesceOperators = @('??', '??=')
$script:csharpAssignments = @('=', '+=')
$script:csharpNamedArgument = ':'
$script:csharpNonCallees = @('if', 'while', 'for', 'foreach', 'switch', 'catch', 'using', 'lock', 'return', 'nameof', 'typeof', 'sizeof', 'when', 'await', 'in', 'is')
$script:csharpStringTypes = @('string', 'String')
$script:csharpEmptyMember = 'Empty'
$script:csharpDotToken = '.'
$script:csharpEmptyLiterals = @('""', '@""', '$""', '$@""', '@$""')
$script:csharpOperators = @('==', '!=', '=>', '??=', '??', '||', '&&', '?.', '+=')
$script:csharpQuote = [char]'"'
$script:csharpApostrophe = [char]"'"
$script:csharpEscape = [char]'\'
$script:csharpVerbatimMark = [char]'@'
$script:csharpInterpolationMark = [char]'$'
$script:csharpHoleOpen = [char]'{'
$script:csharpHoleClose = [char]'}'
$script:csharpRawQuotes = '"""'
$script:csharpStringKind = 'string'
$script:csharpNameKind = 'name'
$script:csharpOperatorKind = 'op'
$script:csharpTokenKinds = @('space', 'comment', 'char', $script:csharpNameKind, 'number', $script:csharpOperatorKind)
$script:csharpKeptKinds = @('char', $script:csharpNameKind, 'number', $script:csharpOperatorKind)
$script:csharpTokenPattern = [regex]::new(
    '\G(?:(?<string>"|[$@]{1,2}"|\$+"""|@\$")' +
    '|(?<space>\s+)' +
    '|(?<comment>//[^\n]*|/\*[\s\S]*?(?:\*/|$))' +
    '|(?<char>''(?:\\.|[^''\\\n])*''?)' +
    '|(?<name>@?[A-Za-z_]\w*)' +
    '|(?<number>\d[\w.]*)' +
    '|(?<op>' + ((@($script:csharpOperators | ForEach-Object { [regex]::Escape($_) }) + @('[^\s\w]')) -join '|') + '))',
    [Text.RegularExpressions.RegexOptions]::Compiled)
$script:csEmptyAdjacentOffset = 1
$script:csEmptyPairWidth = 2
$script:csEmptyNotFound = -1
$script:csEmptyNoQuotes = 0
$script:csEmptyFirstToken = 0
$script:csEmptyLeastAdvance = 1
$script:csEmptyCallOpen = '('
$script:csEmptyGenericOpen = '<'

function Get-CSharpStringPrefix([string]$Text, [int]$Start) {
    $i = $Start
    while ($i -lt $Text.Length -and ($Text[$i] -eq $script:csharpInterpolationMark -or $Text[$i] -eq $script:csharpVerbatimMark)) { $i++ }
    $marks = $Text.Substring($Start, $i - $Start)
    [pscustomobject]@{ Quote = $i; Interpolated = $marks.Contains($script:csharpInterpolationMark); Verbatim = $marks.Contains($script:csharpVerbatimMark) }
}

function Get-CSharpRawStringEnd([string]$Text, [int]$Start) {
    $count = $script:csEmptyNoQuotes
    while ($Start + $count -lt $Text.Length -and $Text[$Start + $count] -eq $script:csharpQuote) { $count++ }
    $close = $Text.IndexOf([string]::new($script:csharpQuote, $count), $Start + $count, [StringComparison]::Ordinal)
    if ($close -eq $script:csEmptyNotFound) { return $Text.Length - $script:csEmptyAdjacentOffset }
    $close + $count - $script:csEmptyAdjacentOffset
}

function Test-CSharpNextCharacter([string]$Text, [int]$Index, [char]$Expected) {
    $next = $Index + $script:csEmptyAdjacentOffset
    $next -lt $Text.Length -and $Text[$next] -eq $Expected
}

function Get-CSharpStringStep([string]$Text, [int]$Index, $Prefix, $Holes) {
    $c = $Text[$Index]
    $pairEnd = $Index + $script:csEmptyPairWidth
    if (-not $Prefix.Verbatim -and $c -eq $script:csharpEscape) { return [pscustomobject]@{ Next = $pairEnd; End = $null } }
    if ($c -eq $script:csharpQuote) {
        if ($Prefix.Verbatim -and (Test-CSharpNextCharacter -Text $Text -Index $Index -Expected $script:csharpQuote)) { return [pscustomobject]@{ Next = $pairEnd; End = $null } }
        return [pscustomobject]@{ Next = $null; End = $Index }
    }
    if (-not $Prefix.Verbatim -and $c -eq [char]$script:lineBreak) { return [pscustomobject]@{ Next = $null; End = $Index - $script:csEmptyAdjacentOffset } }
    $after = $Index + $script:csEmptyAdjacentOffset
    if (-not $Prefix.Interpolated -or $c -ne $script:csharpHoleOpen) { return [pscustomobject]@{ Next = $after; End = $null } }
    if (Test-CSharpNextCharacter -Text $Text -Index $Index -Expected $script:csharpHoleOpen) { return [pscustomobject]@{ Next = $pairEnd; End = $null } }
    $holeEnd = Get-CSharpHoleEnd -Text $Text -Start $after
    $Holes.Add([pscustomobject]@{ Start = $after; Text = $Text.Substring($after, $holeEnd - $after) })
    [pscustomobject]@{ Next = $holeEnd + $script:csEmptyAdjacentOffset; End = $null }
}

function Get-CSharpStringEnd([string]$Text, [int]$Start) {
    $prefix = Get-CSharpStringPrefix -Text $Text -Start $Start
    $holes = [Collections.Generic.List[object]]::new()
    if ($Text.Substring($prefix.Quote).StartsWith($script:csharpRawQuotes, [StringComparison]::Ordinal)) {
        return [pscustomobject]@{ End = (Get-CSharpRawStringEnd -Text $Text -Start $prefix.Quote); Holes = $holes }
    }
    $i = $prefix.Quote + $script:csEmptyAdjacentOffset
    while ($i -lt $Text.Length) {
        $step = Get-CSharpStringStep -Text $Text -Index $i -Prefix $prefix -Holes $holes
        if ($null -ne $step.End) { return [pscustomobject]@{ End = $step.End; Holes = $holes } }
        $i = $step.Next
    }
    [pscustomobject]@{ End = $Text.Length - $script:csEmptyAdjacentOffset; Holes = $holes }
}

function Test-CSharpStringOpening([string]$Text, [int]$Index) {
    $c = $Text[$Index]
    if ($c -eq $script:csharpQuote) { return $true }
    if ($c -ne $script:csharpInterpolationMark -and $c -ne $script:csharpVerbatimMark) { return $false }
    $next = $Index + $script:csEmptyAdjacentOffset
    $next -lt $Text.Length -and ($Text[$next] -eq $script:csharpQuote -or $Text[$next] -eq $script:csharpInterpolationMark -or $Text[$next] -eq $script:csharpVerbatimMark)
}

function Get-CSharpHoleEnd([string]$Text, [int]$Start) {
    $depth = $script:balancedDepth
    $i = $Start
    while ($i -lt $Text.Length) {
        $c = $Text[$i]
        if (Test-CSharpStringOpening -Text $Text -Index $i) {
            $i = (Get-CSharpStringEnd -Text $Text -Start $i).End + $script:csEmptyAdjacentOffset
            continue
        }
        if ($c -eq $script:csharpHoleOpen) { $depth++ }
        elseif ($c -eq $script:csharpHoleClose) {
            if ($depth -eq $script:balancedDepth) { return $i }
            $depth--
        }
        $i++
    }
    $Text.Length
}

function Get-CSharpToken([string]$Text, [int]$FirstLine = $script:firstLineNumber) {
    $tokens = [pscustomobject]@{
        Kind  = [Collections.Generic.List[string]]::new()
        Text  = [Collections.Generic.List[string]]::new()
        Line  = [Collections.Generic.List[int]]::new()
        Holes = [Collections.Generic.List[object]]::new()
    }
    $line = $FirstLine
    $i = $script:csEmptyFirstToken
    while ($i -lt $Text.Length) {
        $match = $script:csharpTokenPattern.Match($Text, $i)
        if ($match.Groups[$script:csharpStringKind].Success) {
            $string = Get-CSharpStringEnd -Text $Text -Start $i
            $value = $Text.Substring($i, $string.End - $i + $script:csEmptyAdjacentOffset)
            $tokens.Kind.Add($script:csharpStringKind); $tokens.Text.Add($value); $tokens.Line.Add($line)
            $tokens.Holes.Add(@($string.Holes | ForEach-Object { [pscustomobject]@{ Text = $_.Text; Line = $line + $Text.Substring($i, $_.Start - $i).Split([char]$script:lineBreak).Count - $script:csEmptyAdjacentOffset } }))
            $line += $value.Split([char]$script:lineBreak).Count - $script:csEmptyAdjacentOffset
            $i = $string.End + $script:csEmptyAdjacentOffset
            continue
        }
        $kind = foreach ($candidate in $script:csharpTokenKinds) { if ($match.Groups[$candidate].Success) { $candidate; break } }
        if ($script:csharpKeptKinds -contains $kind) {
            $tokens.Kind.Add($kind); $tokens.Text.Add($match.Value); $tokens.Line.Add($line); $tokens.Holes.Add(@())
        }
        $line += $match.Value.Split([char]$script:lineBreak).Count - $script:csEmptyAdjacentOffset
        $i += [Math]::Max($script:csEmptyLeastAdvance, $match.Length)
    }
    $tokens
}

function Get-CSharpTokenAt($Tokens, [int]$Index) {
    if ($Index -ge $script:csEmptyFirstToken -and $Index -lt $Tokens.Text.Count) { return $Tokens.Text[$Index] }
    $null
}

function Test-CSharpEmptyToken($Tokens, [int]$Index) {
    $text = $Tokens.Text[$Index]
    if ($Tokens.Kind[$Index] -eq $script:csharpStringKind) { return [Array]::IndexOf($script:csharpEmptyLiterals, $text) -ne $script:csEmptyNotFound }
    if ($Tokens.Kind[$Index] -ne $script:csharpNameKind -or $text -cne $script:csharpEmptyMember) { return $false }
    $previous = Get-CSharpTokenAt -Tokens $Tokens -Index ($Index - $script:csEmptyAdjacentOffset)
    $next = Get-CSharpTokenAt -Tokens $Tokens -Index ($Index + $script:csEmptyAdjacentOffset)
    if ($previous -eq $script:csharpDotToken) { return $script:csharpStringTypes -ccontains (Get-CSharpTokenAt -Tokens $Tokens -Index ($Index - $script:csEmptyPairWidth)) }
    $next -ne $script:csEmptyCallOpen -and $next -ne $script:csEmptyGenericOpen
}

function Get-CSharpEmptyStart($Tokens, [int]$Index) {
    $owner = $Index - $script:csEmptyPairWidth
    if ($Tokens.Kind[$Index] -eq $script:csharpNameKind -and $owner -ge $script:csEmptyFirstToken -and $Tokens.Text[$Index - $script:csEmptyAdjacentOffset] -eq $script:csharpDotToken) { return $owner }
    $Index
}

function Get-CSharpEnclosingCall($Tokens, [int]$Index) {
    $depth = $script:balancedDepth
    for ($i = $Index - $script:csEmptyAdjacentOffset; $i -ge $script:csEmptyFirstToken; $i--) {
        $text = $Tokens.Text[$i]
        if ($Tokens.Kind[$i] -ne $script:csharpOperatorKind) { continue }
        if ($script:scriptClosers -contains $text) { $depth++; continue }
        if ($script:scriptOpeners -notcontains $text) { continue }
        if ($depth -gt $script:balancedDepth) { $depth--; continue }
        $callee = $i - $script:csEmptyAdjacentOffset
        if ($text -ne $script:scriptOpenToken -or $i -eq $script:csEmptyFirstToken -or $Tokens.Kind[$callee] -ne $script:csharpNameKind) { return $null }
        if ($script:csharpNonCallees -ccontains $Tokens.Text[$callee]) { return $null }
        return [pscustomobject]@{ Callee = $Tokens.Text[$callee]; Open = $i }
    }
    $null
}

function Test-CSharpComparedEmpty([string]$Previous, [string]$Next) {
    $script:csharpComparisons -contains $Previous -or $script:csharpComparisons -contains $Next -or $script:csharpPatternKeywords -ccontains $Previous
}

function Get-CSharpOperatorEmptyCategory([string]$Previous) {
    if ($script:csharpReturnKeywords -ccontains $Previous -or $Previous -eq $script:csharpArrow) { return $script:returnsEmptyStringCategory }
    if ($script:csharpCoalesceOperators -contains $Previous) { return $script:nullCoalesceToEmptyCategory }
    $null
}

function Get-CSharpPlainEmptyCategory([string]$Previous) {
    if ($script:csharpAssignments -contains $Previous -or $Previous -eq $script:csharpNamedArgument) { return $script:assignedEmptyStringCategory }
    $script:emptyStringValueCategory
}

function Test-CSharpSeparatorArgument($Call, [string]$Previous, [int]$Start) {
    if ($script:csharpSeparatorCallees -ccontains $Call.Callee) { return $true }
    $script:csharpEmptyKeyCallees -ccontains $Call.Callee -and $Previous -eq $script:scriptOpenToken -and $Start -eq $Call.Open + $script:csEmptyAdjacentOffset
}

function Test-CSharpArgumentPosition([string]$Previous) {
    $Previous -eq $script:scriptOpenToken -or $Previous -eq $script:scriptCommaToken -or $Previous -eq $script:csharpNamedArgument -or $script:csharpAssignments -contains $Previous
}

function Get-CSharpEmptyStringCategory($Tokens, [int]$Index) {
    $start = Get-CSharpEmptyStart -Tokens $Tokens -Index $Index
    $previous = Get-CSharpTokenAt -Tokens $Tokens -Index ($start - $script:csEmptyAdjacentOffset)
    $next = Get-CSharpTokenAt -Tokens $Tokens -Index ($Index + $script:csEmptyAdjacentOffset)
    if (Test-CSharpComparedEmpty -Previous $previous -Next $next) { return $null }
    $operator = Get-CSharpOperatorEmptyCategory -Previous $previous
    if ($operator) { return $operator }
    $call = Get-CSharpEnclosingCall -Tokens $Tokens -Index $start
    if (-not $call) { return Get-CSharpPlainEmptyCategory -Previous $previous }
    if (Test-CSharpSeparatorArgument -Call $call -Previous $previous -Start $start) { return $null }
    if (Test-CSharpArgumentPosition -Previous $previous) { return $script:emptyStringArgumentCategory }
    Get-CSharpPlainEmptyCategory -Previous $previous
}

function Get-CSharpTokenEmptyFinding($Tokens, [string[]]$Lines) {
    for ($i = $script:csEmptyFirstToken; $i -lt $Tokens.Text.Count; $i++) {
        foreach ($hole in @($Tokens.Holes[$i])) {
            if ($hole) { Get-CSharpTokenEmptyFinding -Tokens (Get-CSharpToken -Text $hole.Text -FirstLine $hole.Line) -Lines $Lines }
        }
        if (-not (Test-CSharpEmptyToken -Tokens $Tokens -Index $i)) { continue }
        $category = Get-CSharpEmptyStringCategory -Tokens $Tokens -Index $i
        $line = $Tokens.Line[$i]
        if ($category) { ConvertTo-EmptyStringFinding -Line $line -Raw $Lines[$line - $script:firstLineNumber] -Category $category }
    }
}

$script:csharpEmptyCandidate = [regex]::new('""|\bEmpty\b', [Text.RegularExpressions.RegexOptions]::Compiled)

function Get-CSharpEmptyStringFinding([string[]]$Lines) {
    $text = $Lines -join $script:lineBreak
    if (-not $script:csharpEmptyCandidate.IsMatch($text)) { return }
    Get-CSharpTokenEmptyFinding -Tokens (Get-CSharpToken -Text $text) -Lines $Lines
}
