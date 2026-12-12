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
$script:csharpTokenKinds = @('space', 'comment', 'char', 'name', 'number', 'op')
$script:csharpKeptKinds = @('char', 'name', 'number', 'op')
$script:csharpTokenPattern = [regex]::new(
    '\G(?:(?<string>"|[$@]{1,2}"|\$+"""|@\$")' +
    '|(?<space>\s+)' +
    '|(?<comment>//[^\n]*|/\*[\s\S]*?(?:\*/|$))' +
    '|(?<char>''(?:\\.|[^''\\\n])*''?)' +
    '|(?<name>@?[A-Za-z_]\w*)' +
    '|(?<number>\d[\w.]*)' +
    '|(?<op>' + ((@($script:csharpOperators | ForEach-Object { [regex]::Escape($_) }) + @('[^\s\w]')) -join '|') + '))',
    [Text.RegularExpressions.RegexOptions]::Compiled)

function Get-CSharpStringPrefix([string]$Text, [int]$Start) {
    $i = $Start
    while ($i -lt $Text.Length -and ($Text[$i] -eq $script:csharpInterpolationMark -or $Text[$i] -eq $script:csharpVerbatimMark)) { $i++ }
    $marks = $Text.Substring($Start, $i - $Start)
    [pscustomobject]@{ Quote = $i; Interpolated = $marks.Contains($script:csharpInterpolationMark); Verbatim = $marks.Contains($script:csharpVerbatimMark) }
}

function Get-CSharpRawStringEnd([string]$Text, [int]$Start) {
    $count = 0
    while ($Start + $count -lt $Text.Length -and $Text[$Start + $count] -eq $script:csharpQuote) { $count++ }
    $close = $Text.IndexOf([string]::new($script:csharpQuote, $count), $Start + $count, [StringComparison]::Ordinal)
    if ($close -lt 0) { return $Text.Length - 1 }
    $close + $count - 1
}

function Test-CSharpNextCharacter([string]$Text, [int]$Index, [char]$Expected) {
    $Index + 1 -lt $Text.Length -and $Text[$Index + 1] -eq $Expected
}

function Get-CSharpStringStep([string]$Text, [int]$Index, $Prefix, $Holes) {
    $c = $Text[$Index]
    if (-not $Prefix.Verbatim -and $c -eq $script:csharpEscape) { return [pscustomobject]@{ Next = $Index + 2; End = $null } }
    if ($c -eq $script:csharpQuote) {
        if ($Prefix.Verbatim -and (Test-CSharpNextCharacter -Text $Text -Index $Index -Expected $script:csharpQuote)) { return [pscustomobject]@{ Next = $Index + 2; End = $null } }
        return [pscustomobject]@{ Next = $null; End = $Index }
    }
    if (-not $Prefix.Verbatim -and $c -eq [char]$script:lineBreak) { return [pscustomobject]@{ Next = $null; End = $Index - 1 } }
    if (-not $Prefix.Interpolated -or $c -ne $script:csharpHoleOpen) { return [pscustomobject]@{ Next = $Index + 1; End = $null } }
    if (Test-CSharpNextCharacter -Text $Text -Index $Index -Expected $script:csharpHoleOpen) { return [pscustomobject]@{ Next = $Index + 2; End = $null } }
    $holeEnd = Get-CSharpHoleEnd -Text $Text -Start ($Index + 1)
    $Holes.Add([pscustomobject]@{ Start = $Index + 1; Text = $Text.Substring($Index + 1, $holeEnd - $Index - 1) })
    [pscustomobject]@{ Next = $holeEnd + 1; End = $null }
}

function Get-CSharpStringEnd([string]$Text, [int]$Start) {
    $prefix = Get-CSharpStringPrefix -Text $Text -Start $Start
    $holes = [Collections.Generic.List[object]]::new()
    if ($Text.Substring($prefix.Quote).StartsWith($script:csharpRawQuotes, [StringComparison]::Ordinal)) {
        return [pscustomobject]@{ End = (Get-CSharpRawStringEnd -Text $Text -Start $prefix.Quote); Holes = $holes }
    }
    $i = $prefix.Quote + 1
    while ($i -lt $Text.Length) {
        $step = Get-CSharpStringStep -Text $Text -Index $i -Prefix $prefix -Holes $holes
        if ($null -ne $step.End) { return [pscustomobject]@{ End = $step.End; Holes = $holes } }
        $i = $step.Next
    }
    [pscustomobject]@{ End = $Text.Length - 1; Holes = $holes }
}

function Get-CSharpHoleEnd([string]$Text, [int]$Start) {
    $depth = 0
    $i = $Start
    while ($i -lt $Text.Length) {
        $c = $Text[$i]
        if ($c -eq $script:csharpQuote -or (($c -eq $script:csharpInterpolationMark -or $c -eq $script:csharpVerbatimMark) -and $i + 1 -lt $Text.Length -and ($Text[$i + 1] -eq $script:csharpQuote -or $Text[$i + 1] -eq $script:csharpInterpolationMark -or $Text[$i + 1] -eq $script:csharpVerbatimMark))) {
            $i = (Get-CSharpStringEnd -Text $Text -Start $i).End + 1
            continue
        }
        if ($c -eq $script:csharpHoleOpen) { $depth++ }
        elseif ($c -eq $script:csharpHoleClose) {
            if ($depth -eq 0) { return $i }
            $depth--
        }
        $i++
    }
    $Text.Length
}

function Get-CSharpToken([string]$Text, [int]$FirstLine = 1) {
    $tokens = [pscustomobject]@{
        Kind  = [Collections.Generic.List[string]]::new()
        Text  = [Collections.Generic.List[string]]::new()
        Line  = [Collections.Generic.List[int]]::new()
        Holes = [Collections.Generic.List[object]]::new()
    }
    $line = $FirstLine
    $i = 0
    while ($i -lt $Text.Length) {
        $match = $script:csharpTokenPattern.Match($Text, $i)
        if ($match.Groups['string'].Success) {
            $string = Get-CSharpStringEnd -Text $Text -Start $i
            $value = $Text.Substring($i, $string.End - $i + 1)
            $tokens.Kind.Add('string'); $tokens.Text.Add($value); $tokens.Line.Add($line)
            $tokens.Holes.Add(@($string.Holes | ForEach-Object { [pscustomobject]@{ Text = $_.Text; Line = $line + $Text.Substring($i, $_.Start - $i).Split([char]$script:lineBreak).Count - 1 } }))
            $line += $value.Split([char]$script:lineBreak).Count - 1
            $i = $string.End + 1
            continue
        }
        $kind = foreach ($candidate in $script:csharpTokenKinds) { if ($match.Groups[$candidate].Success) { $candidate; break } }
        if ($script:csharpKeptKinds -contains $kind) {
            $tokens.Kind.Add($kind); $tokens.Text.Add($match.Value); $tokens.Line.Add($line); $tokens.Holes.Add(@())
        }
        $line += $match.Value.Split([char]$script:lineBreak).Count - 1
        $i += [Math]::Max(1, $match.Length)
    }
    $tokens
}

function Test-CSharpEmptyToken($Tokens, [int]$Index) {
    $text = $Tokens.Text[$Index]
    if ($Tokens.Kind[$Index] -eq 'string') { return [Array]::IndexOf($script:csharpEmptyLiterals, $text) -ge 0 }
    if ($Tokens.Kind[$Index] -ne 'name' -or $text -cne $script:csharpEmptyMember) { return $false }
    $previous = if ($Index -gt 0) { $Tokens.Text[$Index - 1] } else { $null }
    $next = if ($Index + 1 -lt $Tokens.Text.Count) { $Tokens.Text[$Index + 1] } else { $null }
    if ($previous -eq $script:csharpDotToken) { return $Index -gt 1 -and $script:csharpStringTypes -ccontains $Tokens.Text[$Index - 2] }
    $next -ne '(' -and $next -ne '<'
}

function Get-CSharpEmptyStart($Tokens, [int]$Index) {
    if ($Tokens.Kind[$Index] -eq 'name' -and $Index -gt 1 -and $Tokens.Text[$Index - 1] -eq $script:csharpDotToken) { return $Index - 2 }
    $Index
}

function Get-CSharpEnclosingCall($Tokens, [int]$Index) {
    $depth = 0
    for ($i = $Index - 1; $i -ge 0; $i--) {
        $text = $Tokens.Text[$i]
        if ($Tokens.Kind[$i] -ne 'op') { continue }
        if ($script:scriptClosers -contains $text) { $depth++; continue }
        if ($script:scriptOpeners -notcontains $text) { continue }
        if ($depth -gt 0) { $depth--; continue }
        if ($text -ne $script:scriptOpenToken -or $i -eq 0 -or $Tokens.Kind[$i - 1] -ne 'name') { return $null }
        if ($script:csharpNonCallees -ccontains $Tokens.Text[$i - 1]) { return $null }
        return [pscustomobject]@{ Callee = $Tokens.Text[$i - 1]; Open = $i }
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
    $script:csharpEmptyKeyCallees -ccontains $Call.Callee -and $Previous -eq $script:scriptOpenToken -and $Start -eq $Call.Open + 1
}

function Test-CSharpArgumentPosition([string]$Previous) {
    $Previous -eq $script:scriptOpenToken -or $Previous -eq $script:scriptCommaToken -or $Previous -eq $script:csharpNamedArgument -or $script:csharpAssignments -contains $Previous
}

function Get-CSharpEmptyStringCategory($Tokens, [int]$Index) {
    $start = Get-CSharpEmptyStart -Tokens $Tokens -Index $Index
    $previous = if ($start -gt 0) { $Tokens.Text[$start - 1] } else { $null }
    $next = if ($Index + 1 -lt $Tokens.Text.Count) { $Tokens.Text[$Index + 1] } else { $null }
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
    for ($i = 0; $i -lt $Tokens.Text.Count; $i++) {
        foreach ($hole in @($Tokens.Holes[$i])) {
            if ($hole) { Get-CSharpTokenEmptyFinding -Tokens (Get-CSharpToken -Text $hole.Text -FirstLine $hole.Line) -Lines $Lines }
        }
        if (-not (Test-CSharpEmptyToken -Tokens $Tokens -Index $i)) { continue }
        $category = Get-CSharpEmptyStringCategory -Tokens $Tokens -Index $i
        $line = $Tokens.Line[$i]
        if ($category) { ConvertTo-EmptyStringFinding -Line $line -Raw $Lines[$line - 1] -Category $category }
    }
}

$script:csharpEmptyCandidate = [regex]::new('""|\bEmpty\b', [Text.RegularExpressions.RegexOptions]::Compiled)

function Get-CSharpEmptyStringFinding([string[]]$Lines) {
    $text = $Lines -join $script:lineBreak
    if (-not $script:csharpEmptyCandidate.IsMatch($text)) { return }
    Get-CSharpTokenEmptyFinding -Tokens (Get-CSharpToken -Text $text) -Lines $Lines
}
