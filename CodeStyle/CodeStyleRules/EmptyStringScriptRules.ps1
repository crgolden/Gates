Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
$script:scriptNewlineKind = 'newline'
$script:scriptCommentKind = 'comment'
$script:scriptAdjacentOffset = 1
$script:scriptCallCloseOffset = 2
$script:scriptCallAfterOffset = 3
$script:scriptEmptyLiteralWidth = 2
$script:scriptFirstTokenIndex = 0
$script:scriptTemplateBodyStart = 1
$script:scriptTemplateCloseWidth = 1
$script:scriptEscapeWidth = 2
$script:scriptHoleCloseWidth = 1
$script:scriptBraceOpen = [char]'{'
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
$script:scriptTokenKinds = @($script:scriptNewlineKind, $script:scriptCommentKind, $script:scriptTemplateKind, $script:scriptStringKind, 'regex', $script:scriptNameKind, 'number', 'op')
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

function Get-ScriptToken([string]$Text, [int]$FirstLine = $script:firstLineNumber) {
    $tokens = [pscustomobject]@{
        Kind  = [Collections.Generic.List[string]]::new()
        Text  = [Collections.Generic.List[string]]::new()
        Line  = [Collections.Generic.List[int]]::new()
    }
    $line = $FirstLine
    foreach ($match in $script:scriptTokenPattern.Matches($Text)) {
        $kind = Get-ScriptMatchKind $match
        if ($kind -ne $script:scriptNewlineKind -and $kind -ne $script:scriptCommentKind) {
            $tokens.Kind.Add($kind)
            $tokens.Text.Add($match.Value)
            $tokens.Line.Add($line)
        }
        $line += $match.Value.Split([char]$script:lineBreak).Count - $script:firstLineNumber
    }
    $tokens
}

function Get-ScriptHoleEnd([string]$Literal, [int]$Start) {
    $depth = $script:balancedDepth
    for ($j = $Start; $j -lt $Literal.Length; $j++) {
        $c = $Literal[$j]
        if ($c -eq $script:scriptBraceOpen) { $depth++; continue }
        if ($c -ne $script:scriptHoleClose) { continue }
        if ($depth -eq $script:balancedDepth) { return $j }
        $depth--
    }
    $Literal.Length
}

function Get-ScriptTemplateHole([string]$Literal) {
    $i = $script:scriptTemplateBodyStart
    while ($i -lt $Literal.Length - $script:scriptTemplateCloseWidth) {
        if ($Literal[$i] -eq $script:scriptEscape) { $i += $script:scriptEscapeWidth; continue }
        if (-not $Literal.Substring($i).StartsWith($script:scriptHoleOpen, [StringComparison]::Ordinal)) { $i++; continue }
        $start = $i + $script:scriptHoleOpen.Length
        $end = Get-ScriptHoleEnd -Literal $Literal -Start $start
        [pscustomobject]@{ Text = $Literal.Substring($start, $end - $start); LineOffset = $Literal.Remove($start).Split([char]$script:lineBreak).Count - $script:firstLineNumber }
        $i = $end + $script:scriptHoleCloseWidth
    }
}

function Get-ScriptTokenText($Tokens, [int]$Index) {
    if ($Index -ge $script:scriptFirstTokenIndex -and $Index -lt $Tokens.Text.Count) { return $Tokens.Text[$Index] }
    $null
}

function Test-ScriptStringCall($Tokens, [int]$Index) {
    $Tokens.Kind[$Index] -eq $script:scriptNameKind -and $Tokens.Text[$Index] -ceq $script:scriptStringFunction -and
    (Get-ScriptTokenText -Tokens $Tokens -Index ($Index + $script:scriptAdjacentOffset)) -eq $script:scriptOpenToken -and
    (Get-ScriptTokenText -Tokens $Tokens -Index ($Index + $script:scriptCallCloseOffset)) -eq $script:scriptCloseToken -and
    (Get-ScriptTokenText -Tokens $Tokens -Index ($Index - $script:scriptAdjacentOffset)) -ne $script:scriptDotToken
}

function Test-ScriptEmptyToken($Tokens, [int]$Index) {
    $kind = $Tokens.Kind[$Index]
    if ($kind -eq $script:scriptStringKind -or $kind -eq $script:scriptTemplateKind) { return $Tokens.Text[$Index].Length -eq $script:scriptEmptyLiteralWidth }
    Test-ScriptStringCall -Tokens $Tokens -Index $Index
}

function Get-ScriptEmptyStart($Tokens, [int]$Index) {
    $before = $Index - $script:scriptAdjacentOffset
    if ((Test-ScriptStringCall -Tokens $Tokens -Index $Index) -and (Get-ScriptTokenText -Tokens $Tokens -Index $before) -ceq $script:scriptNewKeyword) { return $before }
    $Index
}

function Get-ScriptEmptyAfter($Tokens, [int]$Index) {
    if (Test-ScriptStringCall -Tokens $Tokens -Index $Index) { return $Index + $script:scriptCallAfterOffset }
    $Index + $script:scriptAdjacentOffset
}

function Get-ScriptEnclosingCallee($Tokens, [int]$Index) {
    $depth = $script:balancedDepth
    for ($i = $Index - $script:scriptAdjacentOffset; $i -ge $script:scriptFirstTokenIndex; $i--) {
        $text = $Tokens.Text[$i]
        if ($script:scriptClosers -contains $text) { $depth++; continue }
        if ($script:scriptOpeners -notcontains $text) { continue }
        if ($depth -gt $script:balancedDepth) { $depth--; continue }
        $callee = $i - $script:scriptAdjacentOffset
        if ($text -ne $script:scriptOpenToken -or $i -eq $script:scriptFirstTokenIndex -or $Tokens.Kind[$callee] -ne $script:scriptNameKind) { return $null }
        if ($script:scriptNonCallees -ccontains $Tokens.Text[$callee]) { return $null }
        return $Tokens.Text[$callee]
    }
    $null
}

function Get-ScriptEmptyStringCategory($Tokens, [int]$Index) {
    $start = Get-ScriptEmptyStart -Tokens $Tokens -Index $Index
    $previous = Get-ScriptTokenText -Tokens $Tokens -Index ($start - $script:scriptAdjacentOffset)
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
    for ($i = $script:scriptFirstTokenIndex; $i -lt $Tokens.Text.Count; $i++) {
        $line = $Tokens.Line[$i]
        if ($Tokens.Kind[$i] -eq $script:scriptTemplateKind) {
            foreach ($hole in @(Get-ScriptTemplateHole -Literal $Tokens.Text[$i])) {
                Get-ScriptTokenEmptyFinding -Tokens (Get-ScriptToken -Text $hole.Text -FirstLine ($line + $hole.LineOffset)) -Lines $Lines
            }
        }
        if (-not (Test-ScriptEmptyToken -Tokens $Tokens -Index $i)) { continue }
        $category = Get-ScriptEmptyStringCategory -Tokens $Tokens -Index $i
        if ($category) { ConvertTo-EmptyStringFinding -Line $line -Raw $Lines[$line - $script:firstLineNumber] -Category $category }
    }
}

function Get-ScriptEmptyStringFinding([string[]]$Lines) {
    Get-ScriptTokenEmptyFinding -Tokens (Get-ScriptToken -Text ($Lines -join $script:lineBreak)) -Lines $Lines
}
