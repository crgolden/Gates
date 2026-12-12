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

function Get-ShellQuotedEnd([string]$Line, [int]$Start) {
    if ($Line[$Start] -eq [char]"'") {
        $end = $Line.IndexOf([char]"'", $Start + 1)
        if ($end -lt 0) { return $Line.Length - 1 }
        return $end
    }
    $j = $Start + 1
    while ($j -lt $Line.Length -and $Line[$j] -ne [char]'"') { if ($Line[$j] -eq [char]'\') { $j++ }; $j++ }
    [Math]::Min($j, $Line.Length - 1)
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
    $i = 0
    while ($i -lt $Line.Length) {
        $c = $Line[$i]
        if (Test-ShellWordBreak -Character $c) {
            Add-ShellWord -Words $words -Word $word
            if (-not [char]::IsWhiteSpace($c)) { $words.Add([string]$c) }
            $i++
            continue
        }
        if ($c -eq [char]'#' -and $word.Length -eq 0) { break }
        $end = if ($c -eq [char]"'" -or $c -eq [char]'"') { Get-ShellQuotedEnd -Line $Line -Start $i } else { $i }
        [void]$word.Append($Line.Substring($i, $end - $i + 1))
        $i = $end + 1
    }
    Add-ShellWord -Words $words -Word $word
    , $words
}

function Get-ShellAssignmentCategory($Assignment) {
    if ([Array]::IndexOf($script:shellEmptyWords, $Assignment.Groups['value'].Value) -lt 0) { return $null }
    if ($script:shellSeparatorVariables -ccontains $Assignment.Groups['name'].Value) { return $null }
    $script:assignedEmptyStringCategory
}

function Get-ShellOptionCategory($Option) {
    if ([Array]::IndexOf($script:shellEmptyWords, $Option.Groups['value'].Value) -ge 0) { return $script:emptyStringArgumentCategory }
    $null
}

function Test-ShellAllowedEmptyWord($Previous, $Next, [int]$Index) {
    if ($script:shellComparisons -contains $Previous -or $script:shellComparisons -contains $Next) { return $true }
    if ($Next -eq $script:shellCasePatternEnd -and ($Index -eq 0 -or $script:shellCasePatternStarts -contains $Previous)) { return $true }
    $script:shellDelimiterOptions -ccontains $Previous
}

function Get-ShellEmptyWordCategory($Words, [int]$Index) {
    $word = $Words[$Index]
    $previous = if ($Index -gt 0) { $Words[$Index - 1] } else { $null }
    $next = if ($Index + 1 -lt $Words.Count) { $Words[$Index + 1] } else { $null }
    $assignment = $script:shellAssignment.Match($word)
    if ($assignment.Success) { return Get-ShellAssignmentCategory -Assignment $assignment }
    $option = $script:shellOptionAssignment.Match($word)
    if ($option.Success) { return Get-ShellOptionCategory -Option $option }
    if ([Array]::IndexOf($script:shellEmptyWords, $word) -lt 0) { return $null }
    if (Test-ShellAllowedEmptyWord -Previous $previous -Next $next -Index $Index) { return $null }
    if ($Index -gt 0 -and $script:shellOperatorCharacters -notcontains [char]$previous[0]) { return $script:emptyStringArgumentCategory }
    $script:emptyStringValueCategory
}

function Test-ShellHeredocEnd($Heredoc, [string]$Line) {
    $end = if ($Heredoc.Strip) { $Line.Trim() } else { $Line }
    $end -ceq $Heredoc.Tag
}

function Get-ShellHeredocOpen([string]$Line) {
    $opened = $script:shellHeredoc.Match($Line)
    if ($opened.Success) { [pscustomobject]@{ Tag = $opened.Groups['tag'].Value; Strip = $opened.Groups['strip'].Success } }
}

function Get-ShellLineEmptyFinding([string]$Line, [int]$Number) {
    $words = Get-ShellWord -Line $Line
    for ($w = 0; $w -lt $words.Count; $w++) {
        $category = Get-ShellEmptyWordCategory -Words $words -Index $w
        if ($category) { ConvertTo-EmptyStringFinding -Line $Number -Raw $Line -Category $category }
    }
}

function Get-ShellEmptyStringFinding([string[]]$Lines) {
    $heredoc = $null
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($heredoc) {
            if (Test-ShellHeredocEnd -Heredoc $heredoc -Line $Lines[$i]) { $heredoc = $null }
            continue
        }
        Get-ShellLineEmptyFinding -Line $Lines[$i] -Number ($i + 1)
        $heredoc = Get-ShellHeredocOpen -Line $Lines[$i]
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
$script:sqlTokenKinds = @('newline', 'comment', $script:sqlStringKind, 'quoted', $script:sqlDollarKind, $script:sqlNameKind, 'number', 'op')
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

function Get-SqlToken([string]$Text, [int]$FirstLine = 1) {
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
        if ($kind -ne 'newline' -and $kind -ne 'comment') {
            $tokens.Kind.Add($kind)
            $tokens.Text.Add($match.Value)
            $tokens.Line.Add($line)
            $tokens.Empty.Add($kind -eq $script:sqlStringKind -and $match.Groups['body'].Length -eq 0)
            $tokens.Inner.Add($(if ($kind -eq $script:sqlDollarKind) { $match.Groups['inner'].Value } else { $null }))
        }
        $line += $match.Value.Split([char]$script:lineBreak).Count - 1
    }
    $tokens
}

function Get-SqlEnclosingOpen($Tokens, [int]$Index) {
    $depth = 0
    for ($i = $Index - 1; $i -ge 0; $i--) {
        $text = $Tokens.Text[$i]
        if ($text -eq ')') { $depth++; continue }
        if ($text -ne $script:sqlOpenToken) { continue }
        if ($depth -gt 0) { $depth--; continue }
        return $i
    }
    -1
}

function Get-SqlClause($Tokens, [int]$Index) {
    $depth = 0
    for ($i = $Index - 1; $i -ge 0; $i--) {
        $text = $Tokens.Text[$i]
        if ($text -eq ')') { $depth++; continue }
        if ($text -eq $script:sqlOpenToken) { if ($depth -eq 0) { return $null }; $depth--; continue }
        if ($depth -gt 0 -or $Tokens.Kind[$i] -ne $script:sqlNameKind) { continue }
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
    $previous = if ($Index -gt 0) { $Tokens.Text[$Index - 1] } else { $null }
    $next = if ($Index + 1 -lt $Tokens.Text.Count) { $Tokens.Text[$Index + 1] } else { $null }
    if ($previous -and $previous.ToLowerInvariant() -eq $script:sqlDefaultKeyword) { return $script:assignedEmptyStringCategory }
    if ($script:sqlComparisons -contains $previous -or $script:sqlComparisons -contains $next) { return Get-SqlComparedCategory -Tokens $Tokens -Index $Index }
    $open = Get-SqlEnclosingOpen -Tokens $Tokens -Index $Index
    if ($open -gt 0 -and $Tokens.Kind[$open - 1] -eq $script:sqlNameKind) { return Get-SqlCalleeCategory -Callee ($Tokens.Text[$open - 1].ToLowerInvariant()) }
    $script:emptyStringValueCategory
}

function Get-SqlTokenEmptyFinding($Tokens, [string[]]$Lines) {
    for ($i = 0; $i -lt $Tokens.Text.Count; $i++) {
        if ($Tokens.Kind[$i] -eq $script:sqlDollarKind) {
            $bodyLine = $Tokens.Line[$i] + ($Tokens.Text[$i].Substring(0, $Tokens.Text[$i].IndexOf($Tokens.Inner[$i])).Split([char]$script:lineBreak).Count - 1)
            Get-SqlTokenEmptyFinding -Tokens (Get-SqlToken -Text $Tokens.Inner[$i] -FirstLine $bodyLine) -Lines $Lines
            continue
        }
        if (-not $Tokens.Empty[$i]) { continue }
        $category = Get-SqlEmptyStringCategory -Tokens $Tokens -Index $i
        if ($category) { ConvertTo-EmptyStringFinding -Line $Tokens.Line[$i] -Raw $Lines[$Tokens.Line[$i] - 1] -Category $category }
    }
}

function Get-SqlEmptyStringFinding([string[]]$Lines) {
    Get-SqlTokenEmptyFinding -Tokens (Get-SqlToken -Text ($Lines -join $script:lineBreak)) -Lines $Lines
}

$script:yamlBlockScalar = [regex]'(?:^|[\s:-])[|>][+-]?\d*\s*(?:#.*)?$'
$script:yamlScalarStarts = @([char]':', [char]'-', [char]'[', [char]'{', [char]',', [char]'?')
$script:yamlKeyEnd = [char]':'

function Get-YamlIndent([string]$Line) {
    $Line.Length - $Line.TrimStart().Length
}

function Get-YamlQuotedEnd([string]$Line, [int]$Start) {
    $quote = $Line[$Start]
    $j = $Start + 1
    while ($j -lt $Line.Length) {
        if ($quote -eq [char]'"' -and $Line[$j] -eq [char]'\') { $j += 2; continue }
        if ($Line[$j] -eq $quote) {
            if ($quote -eq [char]"'" -and $j + 1 -lt $Line.Length -and $Line[$j + 1] -eq $quote) { $j += 2; continue }
            return $j
        }
        $j++
    }
    -1
}

function Test-YamlCommentStart([string]$Line, [int]$Index) {
    $Line[$Index] -eq [char]'#' -and ($Index -eq 0 -or [char]::IsWhiteSpace($Line[$Index - 1]))
}

function Test-YamlScalarStart([string]$Before) {
    $Before.Length -eq 0 -or $script:yamlScalarStarts -contains $Before[$Before.Length - 1]
}

function Get-YamlEmptyScalarCategory([string]$Before) {
    if ($Before.Length -and $Before[$Before.Length - 1] -eq $script:yamlKeyEnd) { return $script:assignedEmptyStringCategory }
    $script:emptyStringValueCategory
}

function Get-YamlLineEmptyCategory([string]$Line) {
    $i = 0
    while ($i -lt $Line.Length) {
        if (Test-YamlCommentStart -Line $Line -Index $i) { return }
        $c = $Line[$i]
        if ($c -ne [char]'"' -and $c -ne [char]"'") { $i++; continue }
        $before = $Line.Substring(0, $i).TrimEnd()
        if (-not (Test-YamlScalarStart -Before $before)) { $i++; continue }
        $end = Get-YamlQuotedEnd -Line $Line -Start $i
        if ($end -lt 0) { return }
        if ($end -eq $i + 1) { Get-YamlEmptyScalarCategory -Before $before }
        $i = $end + 1
    }
}

function Get-YamlEmptyStringFinding([string[]]$Lines) {
    $blockIndent = -1
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($blockIndent -ge 0) {
            if ($line.Trim().Length -eq 0 -or (Get-YamlIndent $line) -gt $blockIndent) { continue }
            $blockIndent = -1
        }
        foreach ($category in @(Get-YamlLineEmptyCategory -Line $line)) { ConvertTo-EmptyStringFinding -Line ($i + 1) -Raw $line -Category $category }
        if ($script:yamlBlockScalar.IsMatch($line)) { $blockIndent = Get-YamlIndent $line }
    }
}

$script:cssComment = [regex]'/\*[\s\S]*?\*/'
$script:cssString = [regex]'"(?:\\[\s\S]|[^"\\\n])*"|''(?:\\[\s\S]|[^''\\\n])*'''
$script:cssAttributeOperator = [regex]'\[[^\]]*[~|^$*]?=\s*$'

function Get-CssEmptyStringFinding([string[]]$Lines) {
    $text = $Lines -join $script:lineBreak
    $code = $script:cssComment.Replace($text, { param($found) [regex]::Replace($found.Value, '[^\n]', ' ') })
    foreach ($match in $script:cssString.Matches($code)) {
        if ($match.Length -ne 2) { continue }
        $before = $code.Substring(0, $match.Index)
        $lineStart = $before.LastIndexOf([char]$script:lineBreak) + 1
        if ($script:cssAttributeOperator.IsMatch($before.Substring($lineStart))) { continue }
        $line = $before.Split([char]$script:lineBreak).Count
        ConvertTo-EmptyStringFinding -Line $line -Raw $Lines[$line - 1] -Category $script:emptyStringValueCategory
    }
}
