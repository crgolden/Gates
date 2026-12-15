Set-StrictMode -Version Latest
$script:shellHeredoc = [regex]'(?<![<\w$(])<<(?<strip>-)?\s*([''"]?)(?<tag>[A-Za-z_]\w*)\1'
$script:shellAssignment = [regex]'^(?<name>[A-Za-z_]\w*)\+?=(?<value>.*)$'
$script:shellSeparatorVariables = @('IFS')
$script:shellDelimiterOptions = @('-d')
$script:shellComparisons = @('=', '==', '!=')
$script:shellCasePatternEnd = ')'
$script:shellCasePatternStarts = @('in', ';', '|', '(')
$script:shellOptionAssignment = [regex]'^-{1,2}[\w-]+=(?<value>.*)$'
$script:shellOperatorCharacters = @([char]';', [char]'|', [char]'&', [char]'(', [char]')')
$script:shellEmptyWords = @('""', "''", '$''''', '$""')
$script:esDataAdjacentOffset = 1
$script:esDataPairWidth = 2
$script:esDataNotFound = -1
$script:esDataFirstIndex = 0
$script:esDataEmptyLength = 0
$script:esDataNameGroup = 'name'
$script:esDataValueGroup = 'value'
$script:esDataTagGroup = 'tag'
$script:esDataStripGroup = 'strip'
$script:esDataBodyGroup = 'body'
$script:esDataInnerGroup = 'inner'
$script:esDataCloseToken = ')'
$script:esDataCommentMark = [char]'#'
$script:esDataEmptyQuotedWidth = 2

function Get-ShellQuotedEnd([string]$Line, [int]$Start) {
    $last = $Line.Length - $script:esDataAdjacentOffset
    if ($Line[$Start] -eq [char]"'") {
        $end = $Line.IndexOf([char]"'", $Start + $script:esDataAdjacentOffset)
        if ($end -eq $script:esDataNotFound) { return $last }
        return $end
    }
    $j = $Start + $script:esDataAdjacentOffset
    while ($j -lt $Line.Length -and $Line[$j] -ne [char]'"') { if ($Line[$j] -eq [char]'\') { $j++ }; $j++ }
    [Math]::Min($j, $last)
}

function Add-ShellWord($Words, [Text.StringBuilder]$Word) {
    if ($Word.Length) { $Words.Add($Word.ToString()); [void]$Word.Clear() }
}

function Test-ShellWordBreak([char]$Character) {
    [char]::IsWhiteSpace($Character) -or $script:shellOperatorCharacters -contains $Character
}

function Get-ShellWord([string]$Line) {
    $words = [Collections.Generic.List[string]]::new()
    $word = [Text.StringBuilder]::new()
    $i = $script:esDataFirstIndex
    while ($i -lt $Line.Length) {
        $c = $Line[$i]
        if (Test-ShellWordBreak -Character $c) {
            Add-ShellWord -Words $words -Word $word
            if (-not [char]::IsWhiteSpace($c)) { $words.Add([string]$c) }
            $i++
            continue
        }
        if ($c -eq $script:esDataCommentMark -and -not $word.Length) { break }
        $end = if ($c -eq [char]"'" -or $c -eq [char]'"') { Get-ShellQuotedEnd -Line $Line -Start $i } else { $i }
        $after = $end + $script:esDataAdjacentOffset
        [void]$word.Append($Line.Substring($i, $after - $i))
        $i = $after
    }
    Add-ShellWord -Words $words -Word $word
    , $words
}

function Test-ShellEmptyWord([string]$Word) {
    [Array]::IndexOf($script:shellEmptyWords, $Word) -ne $script:esDataNotFound
}

function Get-ShellAssignmentCategory($Assignment) {
    if (-not (Test-ShellEmptyWord -Word $Assignment.Groups[$script:esDataValueGroup].Value)) { return $null }
    if ($script:shellSeparatorVariables -ccontains $Assignment.Groups[$script:esDataNameGroup].Value) { return $null }
    $script:assignedEmptyStringCategory
}

function Get-ShellOptionCategory($Option) {
    if (Test-ShellEmptyWord -Word $Option.Groups[$script:esDataValueGroup].Value) { return $script:emptyStringArgumentCategory }
    $null
}

function Test-ShellAllowedEmptyWord($Previous, $Next, [int]$Index) {
    if ($script:shellComparisons -contains $Previous -or $script:shellComparisons -contains $Next) { return $true }
    if ($Next -eq $script:shellCasePatternEnd -and ($Index -eq $script:esDataFirstIndex -or $script:shellCasePatternStarts -contains $Previous)) { return $true }
    $script:shellDelimiterOptions -ccontains $Previous
}

function Get-ListItemAt($Items, [int]$Index) {
    if ($Index -ge $script:esDataFirstIndex -and $Index -lt $Items.Count) { return $Items[$Index] }
    $null
}

function Get-ShellEmptyWordCategory($Words, [int]$Index) {
    $word = $Words[$Index]
    $previous = Get-ListItemAt -Items $Words -Index ($Index - $script:esDataAdjacentOffset)
    $next = Get-ListItemAt -Items $Words -Index ($Index + $script:esDataAdjacentOffset)
    $assignment = $script:shellAssignment.Match($word)
    if ($assignment.Success) { return Get-ShellAssignmentCategory -Assignment $assignment }
    $option = $script:shellOptionAssignment.Match($word)
    if ($option.Success) { return Get-ShellOptionCategory -Option $option }
    if (-not (Test-ShellEmptyWord -Word $word)) { return $null }
    if (Test-ShellAllowedEmptyWord -Previous $previous -Next $next -Index $Index) { return $null }
    if ($null -ne $previous -and $script:shellOperatorCharacters -notcontains [Linq.Enumerable]::First([char[]]$previous)) { return $script:emptyStringArgumentCategory }
    $script:emptyStringValueCategory
}

function Test-ShellHeredocEnd($Heredoc, [string]$Line) {
    $end = if ($Heredoc.Strip) { $Line.Trim() } else { $Line }
    $end -ceq $Heredoc.Tag
}

function Get-ShellHeredocOpen([string]$Line) {
    $opened = $script:shellHeredoc.Match($Line)
    if ($opened.Success) { [pscustomobject]@{ Tag = $opened.Groups[$script:esDataTagGroup].Value; Strip = $opened.Groups[$script:esDataStripGroup].Success } }
}

function Get-ShellLineEmptyFinding([string]$Line, [int]$Number) {
    $words = Get-ShellWord -Line $Line
    for ($w = $script:esDataFirstIndex; $w -lt $words.Count; $w++) {
        $category = Get-ShellEmptyWordCategory -Words $words -Index $w
        if ($category) { ConvertTo-EmptyStringFinding -Line $Number -Raw $Line -Category $category }
    }
}

function Get-ShellEmptyStringFinding([string[]]$Lines) {
    $heredoc = $null
    $number = $script:firstLineNumber
    foreach ($line in $Lines) {
        if ($heredoc) {
            if (Test-ShellHeredocEnd -Heredoc $heredoc -Line $line) { $heredoc = $null }
        }
        else {
            Get-ShellLineEmptyFinding -Line $line -Number $number
            $heredoc = Get-ShellHeredocOpen -Line $line
        }
        $number++
    }
}

$script:sqlSeparatorCallees = @('replace', 'translate', 'regexp_replace', 'concat_ws', 'string_agg', 'array_to_string', 'split_part', 'string_to_array', 'regexp_split_to_array', 'regexp_split_to_table', 'trim', 'btrim', 'ltrim', 'rtrim')
$script:sqlCoalesceCallees = @('coalesce', 'isnull', 'ifnull', 'nvl')
$script:sqlComparisons = @('=', '<>', '!=')
$script:sqlAssignmentClauses = @('set', 'declare')
$script:sqlComparisonClauses = @('where', 'on', 'and', 'or', 'when', 'having', 'if', 'case', 'not', 'select', 'check', 'while', 'then', 'else')
$script:sqlListKeyword = 'in'
$script:sqlDefaultKeyword = 'default'
$script:sqlOpenToken = '('
$script:sqlCommaToken = ','
$script:sqlStringKind = 'string'
$script:sqlNameKind = 'name'
$script:sqlDollarKind = 'dollar'
$script:sqlNewlineKind = 'newline'
$script:sqlCommentKind = 'comment'
$script:sqlTokenKinds = @($script:sqlNewlineKind, $script:sqlCommentKind, $script:sqlStringKind, 'quoted', $script:sqlDollarKind, $script:sqlNameKind, 'number', 'op')
$script:sqlTokenPattern = [regex]::new(
    '(?<newline>\n)' +
    '|(?<comment>--[^\n]*|/\*[\s\S]*?\*/)' +
    '|(?<string>(?<prefix>[NnEeBbXx]|[Uu]&)?''(?<body>(?:''''|[^''])*)'')' +
    '|(?<quoted>"(?:""|[^"])*"|\[[^\]\n]*\])' +
    '|(?<dollar>\$(?<tag>\w*)\$(?<inner>[\s\S]*?)\$\k<tag>\$)' +
    '|(?<name>[A-Za-z_@#][\w$#@]*)' +
    '|(?<number>\d[\w.]*)' +
    '|(?<op><>|!=|<=|>=|::|\|\||[^\s\w])',
    [Text.RegularExpressions.RegexOptions]::Compiled)

function Get-SqlToken([string]$Text, [int]$FirstLine = $script:firstLineNumber) {
    $tokens = [pscustomobject]@{
        Kind  = [Collections.Generic.List[string]]::new()
        Text  = [Collections.Generic.List[string]]::new()
        Line  = [Collections.Generic.List[int]]::new()
        Empty = [Collections.Generic.List[bool]]::new()
        Inner = [Collections.Generic.List[string]]::new()
    }
    $line = $FirstLine
    foreach ($match in $script:sqlTokenPattern.Matches($Text)) {
        $kind = $null
        foreach ($candidate in $script:sqlTokenKinds) { if ($match.Groups[$candidate].Success) { $kind = $candidate; break } }
        if ($kind -ne $script:sqlNewlineKind -and $kind -ne $script:sqlCommentKind) {
            $tokens.Kind.Add($kind)
            $tokens.Text.Add($match.Value)
            $tokens.Line.Add($line)
            $tokens.Empty.Add($kind -eq $script:sqlStringKind -and -not $match.Groups[$script:esDataBodyGroup].Length)
            $tokens.Inner.Add($(if ($kind -eq $script:sqlDollarKind) { $match.Groups[$script:esDataInnerGroup].Value } else { $null }))
        }
        $line += $match.Value.Split([char]$script:lineBreak).Count - $script:esDataAdjacentOffset
    }
    $tokens
}

function Get-SqlEnclosingOpen($Tokens, [int]$Index) {
    $depth = $script:balancedDepth
    for ($i = $Index - $script:esDataAdjacentOffset; $i -ge $script:esDataFirstIndex; $i--) {
        $text = $Tokens.Text[$i]
        if ($text -eq $script:esDataCloseToken) { $depth++; continue }
        if ($text -ne $script:sqlOpenToken) { continue }
        if ($depth -gt $script:balancedDepth) { $depth--; continue }
        return $i
    }
    $script:esDataNotFound
}

function Get-SqlClause($Tokens, [int]$Index) {
    $depth = $script:balancedDepth
    for ($i = $Index - $script:esDataAdjacentOffset; $i -ge $script:esDataFirstIndex; $i--) {
        $text = $Tokens.Text[$i]
        if ($text -eq $script:esDataCloseToken) { $depth++; continue }
        if ($text -eq $script:sqlOpenToken) { if ($depth -eq $script:balancedDepth) { return $null }; $depth--; continue }
        if ($depth -gt $script:balancedDepth -or $Tokens.Kind[$i] -ne $script:sqlNameKind) { continue }
        $word = $text.ToLowerInvariant()
        if ($script:sqlAssignmentClauses -contains $word -or $script:sqlComparisonClauses -contains $word) { return $word }
    }
    $null
}

function Get-SqlComparedCategory($Tokens, [int]$Index) {
    if ($script:sqlAssignmentClauses -contains (Get-SqlClause -Tokens $Tokens -Index $Index)) { return $script:assignedEmptyStringCategory }
    $null
}

function Get-SqlCalleeCategory([string]$Callee) {
    if ($Callee -eq $script:sqlListKeyword -or $script:sqlSeparatorCallees -contains $Callee) { return $null }
    if ($script:sqlCoalesceCallees -contains $Callee) { return $script:nullCoalesceToEmptyCategory }
    $script:emptyStringArgumentCategory
}

function Get-SqlEmptyStringCategory($Tokens, [int]$Index) {
    $previous = Get-ListItemAt -Items $Tokens.Text -Index ($Index - $script:esDataAdjacentOffset)
    $next = Get-ListItemAt -Items $Tokens.Text -Index ($Index + $script:esDataAdjacentOffset)
    if ($previous -and $previous.ToLowerInvariant() -eq $script:sqlDefaultKeyword) { return $script:assignedEmptyStringCategory }
    if ($script:sqlComparisons -contains $previous -or $script:sqlComparisons -contains $next) { return Get-SqlComparedCategory -Tokens $Tokens -Index $Index }
    $callee = (Get-SqlEnclosingOpen -Tokens $Tokens -Index $Index) - $script:esDataAdjacentOffset
    if ($callee -ge $script:esDataFirstIndex -and $Tokens.Kind[$callee] -eq $script:sqlNameKind) { return Get-SqlCalleeCategory -Callee ($Tokens.Text[$callee].ToLowerInvariant()) }
    $script:emptyStringValueCategory
}

function Get-SqlTokenEmptyFinding($Tokens, [string[]]$Lines) {
    for ($i = $script:esDataFirstIndex; $i -lt $Tokens.Text.Count; $i++) {
        if ($Tokens.Kind[$i] -eq $script:sqlDollarKind) {
            $bodyLine = $Tokens.Line[$i] + ($Tokens.Text[$i].Remove($Tokens.Text[$i].IndexOf($Tokens.Inner[$i])).Split([char]$script:lineBreak).Count - $script:esDataAdjacentOffset)
            Get-SqlTokenEmptyFinding -Tokens (Get-SqlToken -Text $Tokens.Inner[$i] -FirstLine $bodyLine) -Lines $Lines
            continue
        }
        if (-not $Tokens.Empty[$i]) { continue }
        $category = Get-SqlEmptyStringCategory -Tokens $Tokens -Index $i
        if ($category) { ConvertTo-EmptyStringFinding -Line $Tokens.Line[$i] -Raw $Lines[$Tokens.Line[$i] - $script:firstLineNumber] -Category $category }
    }
}

function Get-SqlEmptyStringFinding([string[]]$Lines) {
    Get-SqlTokenEmptyFinding -Tokens (Get-SqlToken -Text ($Lines -join $script:lineBreak)) -Lines $Lines
}

$script:yamlBlockScalar = [regex]'(?:^|[\s:-])[|>][+-]?\d*\s*(?:#.*)?$'
$script:yamlScalarStarts = @([char]':', [char]'-', [char]'[', [char]'{', [char]',', [char]'?')
$script:yamlKeyEnd = [char]':'
$script:yamlNoBlock = -1

function Get-YamlIndent([string]$Line) {
    $Line.Length - $Line.TrimStart().Length
}

function Get-YamlQuotedEnd([string]$Line, [int]$Start) {
    $quote = $Line[$Start]
    $j = $Start + $script:esDataAdjacentOffset
    while ($j -lt $Line.Length) {
        if ($quote -eq [char]'"' -and $Line[$j] -eq [char]'\') { $j += $script:esDataPairWidth; continue }
        if ($Line[$j] -eq $quote) {
            $next = $j + $script:esDataAdjacentOffset
            if ($quote -eq [char]"'" -and $next -lt $Line.Length -and $Line[$next] -eq $quote) { $j += $script:esDataPairWidth; continue }
            return $j
        }
        $j++
    }
    $script:esDataNotFound
}

function Test-YamlCommentStart([string]$Line, [int]$Index) {
    $Line[$Index] -eq $script:esDataCommentMark -and ($Index -eq $script:esDataFirstIndex -or [char]::IsWhiteSpace($Line[$Index - $script:esDataAdjacentOffset]))
}

function Test-YamlScalarStart([string]$Before) {
    -not $Before.Length -or $script:yamlScalarStarts -contains [Linq.Enumerable]::Last([char[]]$Before)
}

function Get-YamlEmptyScalarCategory([string]$Before) {
    if ($Before.Length -and [Linq.Enumerable]::Last([char[]]$Before) -eq $script:yamlKeyEnd) { return $script:assignedEmptyStringCategory }
    $script:emptyStringValueCategory
}

function Get-YamlLineEmptyCategory([string]$Line) {
    $i = $script:esDataFirstIndex
    while ($i -lt $Line.Length) {
        if (Test-YamlCommentStart -Line $Line -Index $i) { return }
        $c = $Line[$i]
        if ($c -ne [char]'"' -and $c -ne [char]"'") { $i++; continue }
        $before = $Line.Remove($i).TrimEnd()
        if (-not (Test-YamlScalarStart -Before $before)) { $i++; continue }
        $end = Get-YamlQuotedEnd -Line $Line -Start $i
        if ($end -eq $script:esDataNotFound) { return }
        $after = $i + $script:esDataAdjacentOffset
        if ($end -eq $after) { Get-YamlEmptyScalarCategory -Before $before }
        $i = $end + $script:esDataAdjacentOffset
    }
}

function Get-YamlEmptyStringFinding([string[]]$Lines) {
    $blockIndent = $script:yamlNoBlock
    $number = $script:firstLineNumber
    foreach ($line in $Lines) {
        $inBlock = $blockIndent -ne $script:yamlNoBlock -and ([string]::IsNullOrWhiteSpace($line) -or (Get-YamlIndent $line) -gt $blockIndent)
        if (-not $inBlock) {
            $blockIndent = $script:yamlNoBlock
            foreach ($category in @(Get-YamlLineEmptyCategory -Line $line)) { ConvertTo-EmptyStringFinding -Line $number -Raw $line -Category $category }
            if ($script:yamlBlockScalar.IsMatch($line)) { $blockIndent = Get-YamlIndent $line }
        }
        $number++
    }
}

$script:cssComment = [regex]'/\*[\s\S]*?\*/'
$script:cssString = [regex]'"(?:\\[\s\S]|[^"\\\n])*"|''(?:\\[\s\S]|[^''\\\n])*'''
$script:cssAttributeOperator = [regex]'\[[^\]]*[~|^$*]?=\s*$'

function Get-CssEmptyStringFinding([string[]]$Lines) {
    $text = $Lines -join $script:lineBreak
    $code = $script:cssComment.Replace($text, { param($found) [regex]::Replace($found.Value, '[^\n]', ' ') })
    foreach ($match in $script:cssString.Matches($code)) {
        if ($match.Length -ne $script:esDataEmptyQuotedWidth) { continue }
        $before = $code.Remove($match.Index)
        $lineStart = $before.LastIndexOf([char]$script:lineBreak) + $script:esDataAdjacentOffset
        if ($script:cssAttributeOperator.IsMatch($before.Substring($lineStart))) { continue }
        $line = $before.Split([char]$script:lineBreak).Count
        ConvertTo-EmptyStringFinding -Line $line -Raw $Lines[$line - $script:firstLineNumber] -Category $script:emptyStringValueCategory
    }
}
