. (Join-Path $PSScriptRoot 'LineText.ps1')
. (Join-Path $PSScriptRoot 'TypeScriptLineRules.ps1')

function Test-CallStatesComparison([string]$code, [int]$nameIndex) {
    $comparisonWords = 'StringComparison|StringComparer|EqualityComparer<|(?<!\w)Comparer<(?!\s*(?:System\.)?[Ss]tring\s*>)|CultureInfo|IFormatProvider'
    $open = $code.IndexOf('(', $nameIndex)
    if ($open -lt 0) { return $false }
    $depth = 0
    for ($i = $open; $i -lt $code.Length; $i++) {
        if ($code[$i] -eq '(') { $depth++ }
        elseif ($code[$i] -eq ')') {
            $depth--
            if ($depth -eq 0) {
                return $code.Substring($open, $i - $open + 1) -match $comparisonWords
            }
        }
    }
    return $code.Substring($open) -match $comparisonWords
}

$script:emptySeparatorCallees = '^(?:Replace|Join|Split|Concat|Trim|TrimStart|TrimEnd|Insert|Append|AppendJoin)$'

$script:frameworkEmptyKeyCallees = '^AddModelError$'

function Test-EmptyStringValueArgument([string]$code, [string]$bareEmptyPattern) {
    $shaped = [regex]::Replace($code, '"(?:\\.|[^"\\])+"', '"x"')
    foreach ($m in [regex]::Matches($shaped, "(?<=[(,]\s*)(?:string\.Empty|`"`"|$bareEmptyPattern)(?=\s*[,)])")) {
        $open = Get-EnclosingOpenParen -text $shaped -Index $m.Index
        if ($open -lt 0 -or $shaped.Substring(0, $open) -notmatch '(\w+)\s*(?:<[^<>]*>)?\s*$') { continue }
        $callee = $Matches[1]
        $isFirstArgument = $shaped.Substring($open + 1, $m.Index - $open - 1).Trim() -eq ''
        if ($callee -match $script:frameworkEmptyKeyCallees -and $isFirstArgument) { continue }
        if ($callee -ne 'nameof' -and $callee -notmatch $script:emptySeparatorCallees) { return $true }
    }
    return $false
}

function Get-EnclosingOpenParen([string]$text, [int]$index) {
    $depth = 0
    for ($i = $index - 1; $i -ge 0; $i--) {
        if ($text[$i] -eq ')') { $depth++ }
        elseif ($text[$i] -eq '(') {
            if ($depth -eq 0) { return $i }
            $depth--
        }
    }
    return -1
}

function Test-EfQueryable([string]$code) {
    $efAsyncTerminals = '\.(?:First|FirstOrDefault|Single|SingleOrDefault|Any|All|Count|LongCount|ToList|' +
                        'ToArray|ToDictionary|Sum|Max|Min|Average|ExecuteUpdate|ExecuteDelete|Load)Async\s*\('
    if ($code -match $efAsyncTerminals) { return $true }
    if ($code -match '(?<![\w.])_?(?:db|context)\w*\.') { return $true }
    if ($code -match '(?<![\w.])_?\w*(?:User|Role)Manager\.(?:Users|Roles)\b') { return $true }
    return $false
}

function Get-BasePassThroughLoggerParameterSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $initializerPattern = '(?m)(?<=(?:^|\))\s*):\s*(?:base|[A-Z]\w*(?:\s*<[^>]*>)?)\s*\(([^()]*)\)'
    if ($text -notmatch $initializerPattern) { return , $names }
    foreach ($initializer in [regex]::Matches($text, $initializerPattern)) {
        $baseArguments = $initializer.Groups[1].Value
        $head = $text.Substring(0, $initializer.Index)
        $close = $head.LastIndexOf(')')
        $open = if ($close -lt 0) { -1 } else { Get-EnclosingOpenParen -text $head -Index $close }
        if ($open -lt 0) { continue }
        foreach ($name in @(Get-PassedThroughLoggerName -text $text -parameters $head.Substring($open + 1, $close - $open - 1) -baseArguments $baseArguments)) {
            [void]$names.Add($name)
        }
    }
    return , $names
}

function Get-PassedThroughLoggerName([string]$text, [string]$parameters, [string]$baseArguments) {
    foreach ($p in [regex]::Matches($parameters, '\bILogger(?:Factory)?(?:\s*<[^>]*>)?\s+(\w+)')) {
        $name = $p.Groups[1].Value
        $bounded = [regex]::Escape($name)
        if ($baseArguments -notmatch "(?<![\w.])$bounded(?![\w])") { continue }
        if ($text -notmatch "(?<![=!<>])=\s*$bounded(?![\w])") { $name }
    }
}

function ConvertTo-CSharpLineFinding([int]$Rule, [string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Rule = $Rule; Category = $Category; Disposition = $Disposition }
}

function Get-CSharpLineFinding([string]$Raw, [string]$Area, [int[]]$Rules, [string]$Continuation = '',
                                $MandatedLoggerParameters = $null, [string]$StatementPrefix = '') {
    if ($null -eq $MandatedLoggerParameters) {
        $MandatedLoggerParameters = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    }
    $code = ConvertTo-CommentStrippedLine -line $Raw
    if ($code.Trim() -eq '') { return }
    $noStr = ConvertTo-LiteralBlankedLine -line $code
    $noStrWithContinuation = if ($Continuation -eq '') { $noStr } else { $noStr + "`n" + $Continuation }

    $bareEmpty = '(?<![.\w])Empty(?![\w<(])'
    if ($Rules -contains 1) { Get-EmptyStringFinding -code $code -Area $Area -bareEmpty $bareEmpty }
    if ($Rules -contains 3) { Get-DateTimeFinding -noStr $noStr }
    if ($Rules -contains 4) { Get-NullableCollectionFinding -noStr $noStr }

    if ($Rules -contains 5) { Get-IsNullOrEmptyFinding -noStr $noStr }

    if (($Rules -contains 8) -and -not (Test-EfQueryable -code (($StatementPrefix, $noStr) -join "`n"))) {
        Get-StringComparisonFinding -noStr $noStr -noStrWithContinuation $noStrWithContinuation
    }
    if ($Rules -contains 13) { Get-AdHocLoggingFinding -noStr $noStr -MandatedLoggerParameters $MandatedLoggerParameters }
    if ($Rules -contains 9) { Get-NullForgivingFinding -noStr $noStr }
}

function Get-IsNullOrEmptyFinding([string]$noStr) {
    if ($noStr -match '\bstring\.IsNullOrEmpty\s*\(' -or $noStr -match '(?<![.\w])IsNullOrEmpty\s*\(') {
        return ConvertTo-CSharpLineFinding -Rule 5 -Category 'isnullorempty' -Disposition 'use-isnullorwhitespace'
    }
}

function Get-NullForgivingFinding([string]$noStr) {
    if ($noStr -match $script:NullForgivingPattern) { return ConvertTo-CSharpLineFinding -Rule 9 -Category 'null-forgiving' -Disposition 'narrow-the-type' }
}

function Get-EmptyStringFinding([string]$code, [string]$Area, [string]$bareEmpty) {
    if ($code -match "\?\?\s*(string\.Empty|`"`"|$bareEmpty)") { return ConvertTo-CSharpLineFinding -Rule 1 -Category 'null-coalesce-to-empty' -Disposition 'use-null' }
    if ($code -match "\breturn\s+(string\.Empty|`"`"|$bareEmpty)\s*;") { return ConvertTo-CSharpLineFinding -Rule 1 -Category 'returns-empty-string' -Disposition 'use-null' }
    if ($code -match "=>\s*(string\.Empty|`"`"|$bareEmpty)\s*[;,)]") { return ConvertTo-CSharpLineFinding -Rule 1 -Category 'returns-empty-string' -Disposition 'use-null' }
    if ($code -match "=\s*(string\.Empty|`"`"|$bareEmpty)\s*[;,)}]") { return ConvertTo-CSharpLineFinding -Rule 1 -Category 'assigned-empty-string' -Disposition 'use-null' }
    if ($Area -eq 'prod' -and (Test-EmptyStringValueArgument -code $code -bareEmptyPattern $bareEmpty)) { return ConvertTo-CSharpLineFinding -Rule 1 -Category 'empty-string-argument' -Disposition 'use-null' }
}

function Get-DateTimeFinding([string]$noStr) {
    if ($noStr -match '\bDateTime\.(Now|UtcNow|Today)\b') { return ConvertTo-CSharpLineFinding -Rule 3 -Category 'datetime-now' -Disposition 'use-datetimeoffset' }
    if ($noStr -match '\bDateTimeKind\b') { return ConvertTo-CSharpLineFinding -Rule 3 -Category 'datetimekind' -Disposition 'use-timespan-zero' }
    if ($noStr -match '\bGetDateTime\s*\(') { return ConvertTo-CSharpLineFinding -Rule 3 -Category 'reader-getdatetime' -Disposition 'use-getfieldvalue-dto' }
    if ($noStr -match '(?<!\w)DateTime\??\s+\w+\s*[{=;,)]' -and $noStr -notmatch 'DateTimeOffset') {
        return ConvertTo-CSharpLineFinding -Rule 3 -Category 'datetime-declaration' -Disposition 'use-datetimeoffset'
    }
}

function Get-NullableCollectionFinding([string]$noStr) {
    if ($noStr -match '\b(List|IList|ICollection|IEnumerable|IReadOnlyList|IReadOnlyCollection|HashSet|Dictionary|IDictionary|IReadOnlyDictionary|Collection)<[^>]*>\?\s+\w+') {
        return ConvertTo-CSharpLineFinding -Rule 4 -Category 'nullable-generic-collection' -Disposition 'use-empty-collection'
    }
    if ($noStr -match '\w\[\]\?\s+\w+') { return ConvertTo-CSharpLineFinding -Rule 4 -Category 'nullable-array' -Disposition 'use-empty-collection' }
}

function Get-StringComparisonFinding([string]$noStr, [string]$noStrWithContinuation) {
    if ($noStr -match '[=!]=\s*"' -or $noStr -match '"\s*[=!]=' ) {
        return ConvertTo-CSharpLineFinding -Rule 8 -Category 'string-literal-equality' -Disposition 'use-string-equals-ordinal'
    }
    if ($noStr -match '[=!]=\s*string\.Empty' -or $noStr -match 'string\.Empty\s*[=!]=') {
        return ConvertTo-CSharpLineFinding -Rule 8 -Category 'string-empty-equality' -Disposition 'use-isnullorwhitespace'
    }
    Get-UnstatedComparisonCallFinding -noStr $noStr -noStrWithContinuation $noStrWithContinuation
}

function Get-UnstatedComparisonCallFinding([string]$noStr, [string]$noStrWithContinuation) {
    $ruleEightChecks = @(
        @{ Rx = '\.(StartsWith|EndsWith|IndexOf|LastIndexOf)\s*\(\s*""'; Cat = 'culture-default-{0}'; Disp = 'use-ordinal' }
        @{ Rx = '(?<![.\w])(string\.Compare)\s*\('; Cat = 'culture-default-compare'; Disp = 'use-ordinal' }
        @{ Rx = '\.(CompareTo)\s*\('; Cat = 'compareto-no-overload'; Disp = 'use-string-compare-ordinal' }
        @{ Rx = '\.(To(?:Lower|Upper))\s*\(\s*\)'; Cat = 'case-fold-to-compare'; Disp = 'use-ordinalignorecase' }
        @{ Rx = '(?<![.\w])(string\.Equals)\s*\('; Cat = 'equals-without-comparison'; Disp = 'state-ordinal' }
        @{ Rx = '\.(Equals)\s*\(\s*""'; Cat = 'equals-without-comparison'; Disp = 'state-ordinal' }
        @{ Rx = '(?<!\bAssert|[Pp]arameters)\.(Contains|Replace)\s*\(\s*""'; Cat = 'ordinal-default-{0}'; Disp = 'state-ordinal' }
        @{ Rx = '\.(OrderBy|OrderByDescending|ThenBy|ThenByDescending|GroupBy|ToDictionary|Except|Intersect|Union)\s*\(\s*(?!\))'; Cat = 'no-comparer-{0}'; Disp = 'needs-triage' }
        @{ Rx = '\.(Distinct)\s*\(\s*\)'; Cat = 'no-comparer-{0}'; Disp = 'needs-triage' }
    )

    foreach ($check in $ruleEightChecks) {
        $name = Get-UncomparedCallName -noStr $noStr -noStrWithContinuation $noStrWithContinuation -Pattern $check.Rx
        if ($name) { return ConvertTo-CSharpLineFinding -Rule 8 -Category ([string]::Format($check.Cat, $name)) -Disposition $check.Disp }
    }
}

function Get-UncomparedCallName([string]$noStr, [string]$noStrWithContinuation, [string]$pattern) {
    for ($m = [regex]::Match($noStr, $pattern); $m.Success; $m = $m.NextMatch()) {
        $afterCall = $noStr.Substring($m.Index + $m.Length)
        if ($afterCall -match '^\s*\w+\s*=>\s*[\w.]*\.(\w+)\s*\)' -and
            $Matches[1] -match '(Date|Time|At|Count|Amount|Price|Total|Duration)$') {
            continue
        }
        if (-not (Test-CallStatesComparison -code $noStrWithContinuation -nameIndex $m.Index)) { return $m.Groups[1].Value.ToLowerInvariant() }
    }
}

function Get-AdHocLoggingFinding([string]$noStr, $MandatedLoggerParameters) {
    if ($noStr -match '\bConsole\.(WriteLine|Write|Error)\b') { return ConvertTo-CSharpLineFinding -Rule 13 -Category 'console-write' -Disposition 'remove-console-write' }
    if ($noStr -match '\.Log(Information|Warning|Error|Debug|Trace|Critical)\s*\(') {
        $level = $Matches[1]
        if ($noStr -match '\b(ex|exception|error)\b') { return ConvertTo-CSharpLineFinding -Rule 13 -Category "log$level-of-exception" -Disposition 'record-on-activity' }
        return ConvertTo-CSharpLineFinding -Rule 13 -Category "log$level" -Disposition 'remove-ad-hoc-logging'
    }
    if ($noStr -match '\b(?:RemoveAll|Remove|Replace)\s*<\s*ILoggerFactory\s*>') { return }
    if ($noStr -match '\bILogger(?:Factory)?(?:\s*<[^>]*>)?\s+(\w+)' -and $MandatedLoggerParameters.Contains($Matches[1])) { return }
    if ($noStr -match '\bILoggerFactory\b') { return ConvertTo-CSharpLineFinding -Rule 13 -Category 'iloggerfactory' -Disposition 'remove-ad-hoc-logging' }
    if ($noStr -match '\bILogger\b') { return ConvertTo-CSharpLineFinding -Rule 13 -Category 'ilogger-dependency' -Disposition 'remove-ad-hoc-logging' }
}
