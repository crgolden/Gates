Set-StrictMode -Version Latest
$script:scriptSeparatorCallees = @('join', 'split', 'replace', 'replaceAll')
$script:scriptComparisons = @('===', '!==', '==', '!=')
$script:scriptCaseKeyword = 'case'
$script:scriptReturnKeywords = @('return', 'yield')
$script:scriptArrow = '=>'
$script:scriptCoalesceOperators = @('??', '||', '??=', '||=')
$script:scriptAssignments = @('=', '+=', ':')
$script:scriptNonCallees = @('if', 'while', 'for', 'switch', 'catch', 'function', 'return', 'typeof', 'await', 'yield', 'in', 'of', 'void', 'delete')
$script:scriptOpenToken = '('
$script:scriptCloseToken = ')'
$script:scriptDotToken = '.'
$script:scriptCommaToken = ','
$script:scriptStringFunction = 'String'
$script:scriptNewKeyword = 'new'
$script:scriptOpeners = @('(', '[', '{')
$script:scriptClosers = @(')', ']', '}')
$script:scriptTemplateQuote = '`'
$script:scriptHoleOpen = '${'
$script:scriptHoleClose = [char]'}'
$script:scriptEscape = [char]'\'
$script:scriptNameKind = 'name'
$script:scriptStringKind = 'string'
$script:scriptTemplateKind = 'template'
$script:scriptTokenKinds = @('newline', 'comment', $script:scriptTemplateKind, $script:scriptStringKind, 'regex', $script:scriptNameKind, 'number', 'op')
$script:scriptTokenPattern = [regex]::new(
    '(?<newline>\n)' +
    '|(?<comment>//[^\n]*|/\*[\s\S]*?\*/)' +
    '|(?<template>`(?:\\[\s\S]|[^`\\])*`)' +
    '|(?<string>''(?:\\[\s\S]|[^''\\\n])*''|"(?:\\[\s\S]|[^"\\\n])*")' +
    '|(?<regex>(?<=(?:^|[\n(,=:\[!&|?{};+\-*%<>~^]|\breturn|\btypeof|\bcase)[ \t]*)/(?![/*])(?:\\.|\[(?:\\.|[^\]\\\n])*\]|[^/\\\n\[])+/[a-z]*)' +
    '|(?<name>[A-Za-z_$][\w$]*)' +
    '|(?<number>\d[\w.]*)' +
    '|(?<op>===|!==|==|!=|=>|\?\?=|\|\|=|\?\?|\|\||&&|\?\.|\.\.\.|\+=|[^\s\w])',
    [Text.RegularExpressions.RegexOptions]::Compiled)

function Get-ScriptMatchKind($Match) {
    foreach ($kind in $script:scriptTokenKinds) {
        if ($Match.Groups[$kind].Success) { return $kind }
    }
}

function Get-ScriptToken([string]$Text, [int]$FirstLine = 1) {
    $tokens = [pscustomobject]@{
        Kind  = [Collections.Generic.List[string]]::new()
        Text  = [Collections.Generic.List[string]]::new()
        Line  = [Collections.Generic.List[int]]::new()
    }
    $line = $FirstLine
    foreach ($match in $script:scriptTokenPattern.Matches($Text)) {
        $kind = Get-ScriptMatchKind $match
        if ($kind -ne 'newline' -and $kind -ne 'comment') {
            $tokens.Kind.Add($kind)
            $tokens.Text.Add($match.Value)
            $tokens.Line.Add($line)
        }
        $line += $match.Value.Split([char]$script:lineBreak).Count - 1
    }
    $tokens
}

function Get-ScriptHoleEnd([string]$Literal, [int]$Start) {
    $depth = 0
    for ($j = $Start; $j -lt $Literal.Length; $j++) {
        $c = $Literal[$j]
        if ($c -eq [char]'{') { $depth++; continue }
        if ($c -ne $script:scriptHoleClose) { continue }
        if ($depth -eq 0) { return $j }
        $depth--
    }
    $Literal.Length
}

function Get-ScriptTemplateHole([string]$Literal) {
    $i = 1
    while ($i -lt $Literal.Length - 1) {
        if ($Literal[$i] -eq $script:scriptEscape) { $i += 2; continue }
        if (-not $Literal.Substring($i).StartsWith($script:scriptHoleOpen, [StringComparison]::Ordinal)) { $i++; continue }
        $start = $i + $script:scriptHoleOpen.Length
        $end = Get-ScriptHoleEnd -Literal $Literal -Start $start
        [pscustomobject]@{ Text = $Literal.Substring($start, $end - $start); LineOffset = $Literal.Substring(0, $start).Split([char]$script:lineBreak).Count - 1 }
        $i = $end + 1
    }
}

function Get-ScriptTokenText($Tokens, [int]$Index) {
    if ($Index -ge 0 -and $Index -lt $Tokens.Text.Count) { return $Tokens.Text[$Index] }
    $null
}

function Test-ScriptStringCall($Tokens, [int]$Index) {
    $Tokens.Kind[$Index] -eq $script:scriptNameKind -and $Tokens.Text[$Index] -ceq $script:scriptStringFunction -and
    (Get-ScriptTokenText -Tokens $Tokens -Index ($Index + 1)) -eq $script:scriptOpenToken -and
    (Get-ScriptTokenText -Tokens $Tokens -Index ($Index + 2)) -eq $script:scriptCloseToken -and
    (Get-ScriptTokenText -Tokens $Tokens -Index ($Index - 1)) -ne $script:scriptDotToken
}

function Test-ScriptEmptyToken($Tokens, [int]$Index) {
    $kind = $Tokens.Kind[$Index]
    if ($kind -eq $script:scriptStringKind -or $kind -eq $script:scriptTemplateKind) { return $Tokens.Text[$Index].Length -eq 2 }
    Test-ScriptStringCall -Tokens $Tokens -Index $Index
}

function Get-ScriptEmptyStart($Tokens, [int]$Index) {
    if ((Test-ScriptStringCall -Tokens $Tokens -Index $Index) -and (Get-ScriptTokenText -Tokens $Tokens -Index ($Index - 1)) -ceq $script:scriptNewKeyword) { return $Index - 1 }
    $Index
}

function Get-ScriptEmptyAfter($Tokens, [int]$Index) {
    if (Test-ScriptStringCall -Tokens $Tokens -Index $Index) { return $Index + 3 }
    $Index + 1
}

function Get-ScriptEnclosingCallee($Tokens, [int]$Index) {
    $depth = 0
    for ($i = $Index - 1; $i -ge 0; $i--) {
        $text = $Tokens.Text[$i]
        if ($script:scriptClosers -contains $text) { $depth++; continue }
        if ($script:scriptOpeners -notcontains $text) { continue }
        if ($depth -gt 0) { $depth--; continue }
        if ($text -ne $script:scriptOpenToken -or $i -eq 0 -or $Tokens.Kind[$i - 1] -ne $script:scriptNameKind) { return $null }
        if ($script:scriptNonCallees -ccontains $Tokens.Text[$i - 1]) { return $null }
        return $Tokens.Text[$i - 1]
    }
    $null
}

function Get-ScriptEmptyStringCategory($Tokens, [int]$Index) {
    $start = Get-ScriptEmptyStart -Tokens $Tokens -Index $Index
    $previous = Get-ScriptTokenText -Tokens $Tokens -Index ($start - 1)
    $next = Get-ScriptTokenText -Tokens $Tokens -Index (Get-ScriptEmptyAfter -Tokens $Tokens -Index $Index)
    if ($script:scriptComparisons -contains $previous -or $script:scriptComparisons -contains $next -or $previous -ceq $script:scriptCaseKeyword) { return $null }
    if ($script:scriptReturnKeywords -ccontains $previous -or $previous -eq $script:scriptArrow) { return $script:returnsEmptyStringCategory }
    if ($script:scriptCoalesceOperators -contains $previous) { return $script:nullCoalesceToEmptyCategory }
    if ($script:scriptAssignments -contains $previous) { return $script:assignedEmptyStringCategory }
    $callee = Get-ScriptEnclosingCallee -Tokens $Tokens -Index $start
    if ($callee -and ($previous -eq $script:scriptOpenToken -or $previous -eq $script:scriptCommaToken)) {
        if ($script:scriptSeparatorCallees -ccontains $callee) { return $null }
        return $script:emptyStringArgumentCategory
    }
    $script:emptyStringValueCategory
}

function Get-ScriptTokenEmptyFinding($Tokens, [string[]]$Lines) {
    for ($i = 0; $i -lt $Tokens.Text.Count; $i++) {
        $line = $Tokens.Line[$i]
        if ($Tokens.Kind[$i] -eq $script:scriptTemplateKind) {
            foreach ($hole in @(Get-ScriptTemplateHole -Literal $Tokens.Text[$i])) {
                Get-ScriptTokenEmptyFinding -Tokens (Get-ScriptToken -Text $hole.Text -FirstLine ($line + $hole.LineOffset)) -Lines $Lines
            }
        }
        if (-not (Test-ScriptEmptyToken -Tokens $Tokens -Index $i)) { continue }
        $category = Get-ScriptEmptyStringCategory -Tokens $Tokens -Index $i
        if ($category) { ConvertTo-EmptyStringFinding -Line $line -Raw $Lines[$line - 1] -Category $category }
    }
}

function Get-ScriptEmptyStringFinding([string[]]$Lines) {
    Get-ScriptTokenEmptyFinding -Tokens (Get-ScriptToken -Text ($Lines -join $script:lineBreak)) -Lines $Lines
}
