Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'CSharpLineRules.ps1')

$script:emptyStringFileExtensions = @($script:csharpSourceExtension, $script:pythonModuleExtension, $script:astroExtension, $script:shellExtension, $script:sqlExtension, $script:yamlExtension, $script:yamlLongExtension, $script:cssExtension) + $script:powerShellExtensions + $script:scriptExtensions
$script:emptyStringValueCategory = 'empty-string-value'
$script:pythonJoinCallee = 'join'
$script:pythonSeparatorCallees = @($script:pythonJoinCallee, 'split', 'rsplit', 'replace', 'strip', 'lstrip', 'rstrip', 'sub', 'subn', 'maketrans')
$script:pythonPrintCallee = 'print'
$script:pythonSeparatorKeywords = @('sep')
$script:pythonReturnKeywords = @('return', 'yield')
$script:pythonCoalesceKeywords = @('or', 'else')
$script:pythonComparisons = @('==', '!=')
$script:pythonStrFunction = 'str'
$script:pythonLambdaKeyword = 'lambda'
$script:pythonDefKeyword = 'def'
$script:pythonDotToken = '.'
$script:pythonAssignToken = '='
$script:pythonColonToken = ':'
$script:pythonOpenToken = '('
$script:pythonCloseToken = ')'
$script:pythonCommaToken = ','
$script:pythonBytesPrefix = 'b'
$script:pythonAugmentedAssignments = @('**=', '//=', '>>=', '<<=', ':=', '+=', '-=', '*=', '/=', '%=', '&=', '|=', '^=', '@=')
$script:pythonOperatorTokens = $script:pythonAugmentedAssignments + @('==', '!=', '<=', '>=', '->', '**', '//', '<<', '>>')
$script:pythonNonCalleeKeywords = @('if', 'elif', 'while', 'for', 'in', 'not', 'and', 'or', 'return', 'yield', 'assert', 'lambda', 'else', 'is', 'await', 'with', 'except', 'del', 'raise', 'import', 'from', 'as', 'global', 'nonlocal', 'pass', 'case', 'match')
$script:pythonStringKind = 'string'
$script:pythonBytesKind = 'bytes'
$script:pythonNameKind = 'name'
$script:pythonNumberKind = 'number'
$script:pythonOperatorKind = 'op'
$script:pythonNewlineKind = 'newline'
$script:pythonCommentKind = 'comment'
$script:lineBreak = "`n"
$script:pythonTokenPattern = [regex]::new(
    '(?<newline>\n)' +
    '|(?<comment>#[^\n]*)' +
    '|(?<![\w])(?<string>(?<prefix>[rRuUfFbB]{0,2})(?:(?<tq>''''''|""")(?:\\[\s\S]|(?!\k<tq>)[\s\S])*\k<tq>|(?<sq>[''"])(?:\\[^\n]|(?!\k<sq>)[^\\\n])*\k<sq>))' +
    '|(?<name>[A-Za-z_]\w*)' +
    '|(?<number>\d[\w.]*)' +
    '|(?<op>' + ((@($script:pythonOperatorTokens | ForEach-Object { [regex]::Escape($_) }) + @('[^\s\w]')) -join '|') + ')',
    [Text.RegularExpressions.RegexOptions]::Compiled)
$script:powerShellSeparatorMembers = @('Replace', 'Join', 'Split', 'Trim', 'TrimStart', 'TrimEnd', 'AppendJoin')
$script:powerShellSeparatorOperators = @('Join', 'Ireplace', 'Creplace', 'Replace', 'Isplit', 'Csplit', 'Split')
$script:powerShellComparisonOperators = @('Ieq', 'Ine', 'Ceq', 'Cne', 'Equals')
$script:powerShellSeparatorParameters = @('Separator', 'Delimiter')
$script:powerShellStringTypes = @('string', 'System.String')
$script:powerShellEmptyMember = 'Empty'
$script:pythonTripleGroup = 'tq'
$script:pythonSingleGroup = 'sq'
$script:pythonPrefixGroup = 'prefix'
$script:pyEmptyQuotePair = 2
$script:pyEmptyAdjacentOffset = 1
$script:pyEmptyCallClose = 2
$script:pyEmptyCallAfter = 3
$script:pyEmptyKeywordGap = 2
$script:pyEmptyLambdaGap = 2
$script:pyEmptyFirstToken = 0
$script:pyEmptyBraceEscape = 2
$script:pyEmptyNoOffset = 0
$script:pyEmptyPrefixPattern = '^[rRuUfFbB]{0,2}'

function ConvertTo-EmptyStringFinding([int]$Line, [string]$Raw, [string]$Category) {
    [pscustomobject]@{ Line = $Line; Raw = $Raw.Trim(); Category = $Category; Disposition = $script:useNullDisposition }
}

function Test-PythonEmptyLiteral($Match) {
    $triple = $Match.Groups[$script:pythonTripleGroup]
    $quote = if ($triple.Success) { $triple.Value } else { $Match.Groups[$script:pythonSingleGroup].Value }
    $Match.Groups[$script:pythonStringKind].Length -eq $Match.Groups[$script:pythonPrefixGroup].Length + $script:pyEmptyQuotePair * $quote.Length
}

function Get-PythonToken([string]$Text) {
    $tokens = [pscustomobject]@{
        Kind       = [Collections.Generic.List[string]]::new()
        Text       = [Collections.Generic.List[string]]::new()
        Line       = [Collections.Generic.List[int]]::new()
        Empty      = [Collections.Generic.List[bool]]::new()
        Candidates = [Collections.Generic.List[int]]::new()
    }
    $line = $script:firstLineNumber
    $depth = $script:balancedDepth
    foreach ($match in $script:pythonTokenPattern.Matches($Text)) {
        $groups = $match.Groups
        $value = $match.Value
        if ($groups[$script:pythonNewlineKind].Success) {
            $line++
            if ($depth -gt $script:balancedDepth) { continue }
            $kind = $script:pythonNewlineKind
        }
        elseif ($groups[$script:pythonCommentKind].Success) { continue }
        elseif ($groups[$script:pythonStringKind].Success) { $kind = $script:pythonStringKind }
        elseif ($groups[$script:pythonNameKind].Success) { $kind = $script:pythonNameKind }
        elseif ($groups[$script:pythonNumberKind].Success) { $kind = $script:pythonNumberKind }
        else { $kind = $script:pythonOperatorKind }
        $empty = $false
        $candidate = $false
        if ($kind -eq $script:pythonStringKind) {
            $prefix = $groups[$script:pythonPrefixGroup].Value.ToLowerInvariant()
            if ($prefix.Contains($script:pythonBytesPrefix)) { $kind = $script:pythonBytesKind }
            else {
                $empty = Test-PythonEmptyLiteral $match
                $candidate = $empty -or $prefix.Contains($script:pythonFormatPrefix)
            }
        }
        elseif ($kind -eq $script:pythonOperatorKind) {
            if ($script:pythonOpeners -contains $value) { $depth++ }
            elseif ($script:pythonClosers -contains $value) { $depth = [Math]::Max($script:balancedDepth, $depth - $script:pyEmptyAdjacentOffset) }
        }
        elseif ($kind -eq $script:pythonNameKind) { $candidate = $value -ceq $script:pythonStrFunction }
        if ($candidate) { $tokens.Candidates.Add($tokens.Text.Count) }
        $tokens.Kind.Add($kind)
        $tokens.Text.Add($value)
        $tokens.Line.Add($(if ($kind -eq $script:pythonNewlineKind) { $line - $script:pyEmptyAdjacentOffset } else { $line }))
        $tokens.Empty.Add($empty)
        if ($kind -eq $script:pythonStringKind -or $kind -eq $script:pythonBytesKind) { $line += ($value.Split([char]$script:lineBreak).Count - $script:pyEmptyAdjacentOffset) }
    }
    $tokens
}

function Get-PythonTokenText($Tokens, [int]$Index) {
    if ($Index -ge $script:pyEmptyFirstToken -and $Index -lt $Tokens.Text.Count) { return $Tokens.Text[$Index] }
    $null
}

function Test-PythonEmptyToken($Tokens, [int]$Index) {
    if ($Tokens.Kind[$Index] -eq $script:pythonStringKind) { return $Tokens.Empty[$Index] }
    $Tokens.Kind[$Index] -eq $script:pythonNameKind -and $Tokens.Text[$Index] -ceq $script:pythonStrFunction -and
    (Get-PythonTokenText -Tokens $Tokens -Index ($Index + $script:pyEmptyAdjacentOffset)) -eq $script:pythonOpenToken -and
    (Get-PythonTokenText -Tokens $Tokens -Index ($Index + $script:pyEmptyCallClose)) -eq $script:pythonCloseToken -and
    (Get-PythonTokenText -Tokens $Tokens -Index ($Index - $script:pyEmptyAdjacentOffset)) -ne $script:pythonDotToken
}

function Get-PythonEnclosingCall($Tokens, [int]$Index) {
    $depth = $script:balancedDepth
    for ($i = $Index - $script:pyEmptyAdjacentOffset; $i -ge $script:pyEmptyFirstToken; $i--) {
        $kind = $Tokens.Kind[$i]
        if ($kind -eq $script:pythonNewlineKind) { return $null }
        if ($kind -ne $script:pythonOperatorKind) { continue }
        $text = $Tokens.Text[$i]
        if ($script:pythonClosers -contains $text) { $depth++; continue }
        if ($script:pythonOpeners -notcontains $text) { continue }
        if ($depth -gt $script:balancedDepth) { $depth--; continue }
        $callee = $i - $script:pyEmptyAdjacentOffset
        $named = $text -eq $script:pythonOpenToken -and $i -gt $script:pyEmptyFirstToken -and $Tokens.Kind[$callee] -eq $script:pythonNameKind -and
        $script:pythonNonCalleeKeywords -cnotcontains $Tokens.Text[$callee]
        if (-not $named) { return [pscustomobject]@{ Callee = $null; IsDef = $false } }
        return [pscustomobject]@{ Callee = $Tokens.Text[$callee]; IsDef = $callee -gt $script:pyEmptyFirstToken -and $Tokens.Text[$callee - $script:pyEmptyAdjacentOffset] -ceq $script:pythonDefKeyword }
    }
    $null
}

function Test-PythonLambdaBody($Tokens, [int]$Index) {
    for ($i = $Index - $script:pyEmptyLambdaGap; $i -ge $script:pyEmptyFirstToken; $i--) {
        if ($Tokens.Kind[$i] -eq $script:pythonNewlineKind -or $Tokens.Text[$i] -eq $script:pythonColonToken) { return $false }
        if ($Tokens.Text[$i] -ceq $script:pythonLambdaKeyword) { return $true }
    }
    $false
}

function Get-PythonEmptyStringCategory($Tokens, [int]$Index) {
    $after = if ($Tokens.Kind[$Index] -eq $script:pythonStringKind) { $Index + $script:pyEmptyAdjacentOffset } else { $Index + $script:pyEmptyCallAfter }
    $next = Get-PythonTokenText -Tokens $Tokens -Index $after
    $previous = Get-PythonTokenText -Tokens $Tokens -Index ($Index - $script:pyEmptyAdjacentOffset)
    if ($next -eq $script:pythonDotToken -and (Get-PythonTokenText -Tokens $Tokens -Index ($after + $script:pyEmptyAdjacentOffset)) -ceq $script:pythonJoinCallee) { return $null }
    if ($script:pythonComparisons -contains $previous -or $script:pythonComparisons -contains $next) { return $null }
    if ($script:pythonReturnKeywords -ccontains $previous) { return $script:returnsEmptyStringCategory }
    if ($script:pythonCoalesceKeywords -ccontains $previous) { return $script:nullCoalesceToEmptyCategory }
    if ($previous -eq $script:pythonColonToken -and (Test-PythonLambdaBody -Tokens $Tokens -Index $Index)) { return $script:returnsEmptyStringCategory }
    if ($script:pythonAugmentedAssignments -contains $previous) { return $script:assignedEmptyStringCategory }
    $call = Get-PythonEnclosingCall -Tokens $Tokens -Index $Index
    $called = $call -and $call.Callee
    if ($previous -eq $script:pythonAssignToken) {
        if (-not $called -or $call.IsDef) { return $script:assignedEmptyStringCategory }
        $keyword = Get-PythonTokenText -Tokens $Tokens -Index ($Index - $script:pyEmptyKeywordGap)
        if ($call.Callee -ceq $script:pythonPrintCallee -and $script:pythonSeparatorKeywords -ccontains $keyword) { return $null }
        return $script:emptyStringArgumentCategory
    }
    if ($called -and ($previous -eq $script:pythonOpenToken -or $previous -eq $script:pythonCommaToken)) {
        if ($script:pythonSeparatorCallees -ccontains $call.Callee) { return $null }
        return $script:emptyStringArgumentCategory
    }
    $script:emptyStringValueCategory
}

$script:pythonFormatPrefix = 'f'
$script:pythonFieldOpen = [char]'{'
$script:pythonFieldClose = [char]'}'
$script:pythonFieldEnds = @([char]'!', [char]':')
$script:pythonQuotes = @([char]'"', [char]"'")
$script:pythonFieldNesting = @{ ([char]'(') = 1; ([char]'[') = 1; ([char]'{') = 1; ([char]')') = -1; ([char]']') = -1; ([char]'}') = -1 }

function Get-PythonFormatField([string]$Literal, [string]$Prefix) {
    $quote = $Literal[$Prefix.Length]
    $start = $Prefix.Length
    while ($start -lt $Literal.Length -and $Literal[$start] -eq $quote) { $start++ }
    $i = $start
    while ($i -lt $Literal.Length) {
        if ($Literal[$i] -ne $script:pythonFieldOpen) { $i++; continue }
        $field = $i + $script:pyEmptyAdjacentOffset
        if ($field -lt $Literal.Length -and $Literal[$field] -eq $script:pythonFieldOpen) { $i += $script:pyEmptyBraceEscape; continue }
        $depth = $script:balancedDepth
        $inQuote = $null
        $end = $null
        for ($j = $field; $j -lt $Literal.Length; $j++) {
            $c = $Literal[$j]
            if ($inQuote) { if ($c -eq $inQuote) { $inQuote = $null }; continue }
            if ($script:pythonQuotes -contains $c) { $inQuote = $c; continue }
            if ($depth -eq $script:balancedDepth -and ($c -eq $script:pythonFieldClose -or ($script:pythonFieldEnds -contains $c -and $Literal[$j + $script:pyEmptyAdjacentOffset] -ne [char]$script:pythonAssignToken))) {
                if ($null -eq $end) { $end = $j }
                if ($c -eq $script:pythonFieldClose) { break }
                continue
            }
            if ($script:pythonFieldNesting.ContainsKey($c)) { $depth += $script:pythonFieldNesting[$c] }
        }
        if ($null -ne $end) {
            [pscustomobject]@{ Text = $Literal.Substring($field, $end - $field); LineOffset = ($Literal.Remove($field).Split([char]$script:lineBreak).Count - $script:pyEmptyAdjacentOffset) }
        }
        $i = [Math]::Max($j, $field) + $script:pyEmptyAdjacentOffset
    }
}

function Get-PythonFormatPrefix([string]$Literal) {
    $match = [regex]::Match($Literal, $script:pyEmptyPrefixPattern)
    $match.Value
}

function Get-PythonTokenEmptyFinding($Tokens, [string[]]$Lines, [int]$LineOffset) {
    foreach ($i in $Tokens.Candidates) {
        $line = $Tokens.Line[$i] + $LineOffset
        if ($Tokens.Kind[$i] -eq $script:pythonStringKind) {
            $prefix = Get-PythonFormatPrefix $Tokens.Text[$i]
            if ($prefix.ToLowerInvariant().Contains($script:pythonFormatPrefix)) {
                foreach ($field in @(Get-PythonFormatField -Literal $Tokens.Text[$i] -Prefix $prefix)) {
                    Get-PythonTokenEmptyFinding -Tokens (Get-PythonToken -Text $field.Text) -Lines $Lines -LineOffset ($line - $script:firstLineNumber + $field.LineOffset)
                }
            }
        }
        if (-not (Test-PythonEmptyToken -Tokens $Tokens -Index $i)) { continue }
        $category = Get-PythonEmptyStringCategory -Tokens $Tokens -Index $i
        if ($category) { ConvertTo-EmptyStringFinding -Line $line -Raw $Lines[$line - $script:firstLineNumber] -Category $category }
    }
}

$script:pythonEmptyCandidate = [regex]::new('''''|""|\bstr\s*\((?:\s|\\|#[^\n]*)*\)')

function Get-PythonEmptyStringFinding([string[]]$Lines) {
    $text = $Lines -join $script:lineBreak
    if (-not $script:pythonEmptyCandidate.IsMatch($text)) { return }
    Get-PythonTokenEmptyFinding -Tokens (Get-PythonToken -Text $text) -Lines $Lines -LineOffset $script:pyEmptyNoOffset
}

function Test-PowerShellEmptyNode($Node) {
    if ($Node -is [Management.Automation.Language.StringConstantExpressionAst]) {
        return -not $Node.Value.Length -and $Node.StringConstantType -ne [Management.Automation.Language.StringConstantType]::BareWord
    }
    if ($Node -is [Management.Automation.Language.ExpandableStringExpressionAst]) { return -not $Node.Value.Length }
    if ($Node -is [Management.Automation.Language.MemberExpressionAst] -and $Node.Static -and $Node.Expression -is [Management.Automation.Language.TypeExpressionAst]) {
        return $script:powerShellStringTypes -contains $Node.Expression.TypeName.FullName -and $Node.Member.Value -eq $script:powerShellEmptyMember
    }
    $false
}

function Get-PowerShellParameterBefore($Command, $Node) {
    $elements = @($Command.CommandElements)
    $before = [Array]::IndexOf($elements, $Node) - $script:pyEmptyAdjacentOffset
    if ($before -ge $script:pyEmptyFirstToken -and $elements[$before] -is [Management.Automation.Language.CommandParameterAst]) { return $elements[$before].ParameterName }
    $null
}

function Get-PowerShellBinaryCategory($Binary) {
    $operator = $Binary.Operator.ToString()
    if ($script:powerShellSeparatorOperators -contains $operator -or $script:powerShellComparisonOperators -contains $operator) { return $null }
    if ($Binary.Operator -eq [Management.Automation.Language.TokenKind]::QuestionQuestion) { return $script:nullCoalesceToEmptyCategory }
    $script:emptyStringValueCategory
}

function Get-PowerShellHeldCategory($Holder) {
    if ($Holder -is [Management.Automation.Language.AssignmentStatementAst] -or $Holder -is [Management.Automation.Language.HashtableAst]) { return $script:assignedEmptyStringCategory }
    if ($Holder -is [Management.Automation.Language.PipelineAst]) {
        if ($Holder.Parent -is [Management.Automation.Language.AssignmentStatementAst]) { return $script:assignedEmptyStringCategory }
        return $script:returnsEmptyStringCategory
    }
    $script:emptyStringValueCategory
}

function Get-PowerShellEmptyStringCategory($Node) {
    $parent = $Node.Parent
    if ($parent -is [Management.Automation.Language.ArrayLiteralAst]) { $parent = $parent.Parent }
    if ($parent -is [Management.Automation.Language.BinaryExpressionAst]) { return Get-PowerShellBinaryCategory -Binary $parent }
    if ($parent -is [Management.Automation.Language.InvokeMemberExpressionAst]) {
        if ($script:powerShellSeparatorMembers -contains $parent.Member.Value) { return $null }
        return $script:emptyStringArgumentCategory
    }
    if ($parent -is [Management.Automation.Language.CommandParameterAst]) {
        if ($script:powerShellSeparatorParameters -contains $parent.ParameterName) { return $null }
        return $script:emptyStringArgumentCategory
    }
    if ($parent -is [Management.Automation.Language.CommandAst]) {
        if ($script:powerShellSeparatorParameters -contains (Get-PowerShellParameterBefore -Command $parent -Node $Node)) { return $null }
        return $script:emptyStringArgumentCategory
    }
    if ($parent -is [Management.Automation.Language.ParameterAst] -or $parent -is [Management.Automation.Language.HashtableAst]) { return $script:assignedEmptyStringCategory }
    if ($parent -is [Management.Automation.Language.TernaryExpressionAst]) { return $script:nullCoalesceToEmptyCategory }
    if ($parent -is [Management.Automation.Language.CommandExpressionAst]) { return Get-PowerShellHeldCategory -Holder $parent.Parent }
    $script:emptyStringValueCategory
}

function Get-PowerShellEmptyStringFinding([string[]]$Lines) {
    $tree = [Management.Automation.Language.Parser]::ParseInput(($Lines -join $script:lineBreak), [ref]$null, [ref]$null)
    foreach ($node in @($tree.FindAll({ param($found) Test-PowerShellEmptyNode $found }, $true))) {
        $category = Get-PowerShellEmptyStringCategory -Node $node
        if ($category) { ConvertTo-EmptyStringFinding -Line $node.Extent.StartLineNumber -Raw $Lines[$node.Extent.StartLineNumber - $script:firstLineNumber] -Category $category }
    }
}

. (Join-Path $PSScriptRoot 'EmptyStringScriptRules.ps1')
. (Join-Path $PSScriptRoot 'EmptyStringDataRules.ps1')
. (Join-Path $PSScriptRoot 'EmptyStringCSharpRules.ps1')

function Get-EmptyStringFileFinding([string[]]$Lines, [string]$Extension) {
    if ($Extension -eq $script:pythonModuleExtension) { return Get-PythonEmptyStringFinding -Lines $Lines }
    if ($script:powerShellExtensions -contains $Extension) { return Get-PowerShellEmptyStringFinding -Lines $Lines }
    if ($script:scriptExtensions -contains $Extension) { return Get-ScriptEmptyStringFinding -Lines $Lines }
    if ($Extension -eq $script:csharpSourceExtension) { return Get-CSharpEmptyStringFinding -Lines $Lines }
    if ($Extension -eq $script:astroExtension) {
        Get-ScriptEmptyStringFinding -Lines (Get-AstroScriptLine -Lines $Lines)
        Get-CssEmptyStringFinding -Lines (Get-AstroStyleLine -Lines $Lines)
        return
    }
    if ($Extension -eq $script:shellExtension) { return Get-ShellEmptyStringFinding -Lines $Lines }
    if ($Extension -eq $script:sqlExtension) { return Get-SqlEmptyStringFinding -Lines $Lines }
    if ($Extension -eq $script:yamlExtension -or $Extension -eq $script:yamlLongExtension) { return Get-YamlEmptyStringFinding -Lines $Lines }
    if ($Extension -eq $script:cssExtension) { return Get-CssEmptyStringFinding -Lines $Lines }
}
