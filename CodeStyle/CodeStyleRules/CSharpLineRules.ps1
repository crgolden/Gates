Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')
. (Join-Path $PSScriptRoot 'TypeScriptLineRules.ps1')

$script:dateTimeRule = 3
$script:nullableCollectionRule = 4
$script:isNullOrEmptyRule = 5
$script:stringComparisonRule = 8
$script:adHocLoggingRule = 13
$script:cSharpLineRules = @($script:dateTimeRule, $script:nullableCollectionRule, $script:isNullOrEmptyRule,
    $script:stringComparisonRule, $script:nullForgivingRule, $script:adHocLoggingRule)
$script:emptyStringArgumentCategory = 'empty-string-argument'
$script:useIsNullOrWhiteSpaceDisposition = 'use-isnullorwhitespace'
$script:dateTimeNowCategory = 'datetime-now'
$script:dateTimeDeclarationCategory = 'datetime-declaration'
$script:useDateTimeOffsetDisposition = 'use-datetimeoffset'
$script:nullableGenericCollectionCategory = 'nullable-generic-collection'
$script:nullableArrayCategory = 'nullable-array'
$script:useEmptyCollectionDisposition = 'use-empty-collection'
$script:useStringEqualsOrdinalDisposition = 'use-string-equals-ordinal'
$script:useOrdinalDisposition = 'use-ordinal'
$script:useStringCompareOrdinalDisposition = 'use-string-compare-ordinal'
$script:useOrdinalIgnoreCaseDisposition = 'use-ordinalignorecase'
$script:stateOrdinalDisposition = 'state-ordinal'
$script:consoleWriteCategory = 'console-write'
$script:removeConsoleWriteDisposition = 'remove-console-write'
$script:csharpConsoleType = 'Console'
$script:csharpConsoleMembers = @('Write\w*', 'Out', 'Error', 'OpenStandardOutput', 'OpenStandardError')
$script:csharpConsoleStreamPattern = '\b' + $script:csharpConsoleType + '\.(?:' + ($script:csharpConsoleMembers -join '|') + ')\b'
$script:iLoggerFactoryCategory = 'iloggerfactory'
$script:recordOnActivityDisposition = 'record-on-activity'
$script:removeAdHocLoggingDisposition = 'remove-ad-hoc-logging'
$script:csLineComparisonWords = 'StringComparison|StringComparer|EqualityComparer<|(?<!\w)Comparer<(?!\s*(?:System\.)?[Ss]tring\s*>)|CultureInfo|IFormatProvider'
$script:csLineCallOpen = [char]'('
$script:csLineCallClose = [char]')'
$script:csLineNotFound = -1
$script:csLineAdjacentOffset = 1
$script:csLineEfAsyncTerminals = '\.(?:First|FirstOrDefault|Single|SingleOrDefault|Any|All|Count|LongCount|ToList|' +
    'ToArray|ToDictionary|Sum|Max|Min|Average|ExecuteUpdate|ExecuteDelete|Load)Async\s*\('
$script:csLineEfContext = '(?<![\w.])_?(?:db|context)\w*\.'
$script:csLineIdentityStore = '(?<![\w.])_?\w*(?:User|Role)Manager\.(?:Users|Roles)\b'
$script:csLineInitializerPattern = '(?m)(?<=(?:^|\))\s*):\s*(?:base|[A-Z]\w*(?:\s*<[^>]*>)?)\s*\(([^()]*)\)'
$script:csLineFirstGroup = 1
$script:csLineLoggerParameter = '\bILogger(?:Factory)?(?:\s*<[^>]*>)?\s+(\w+)'
$script:csLinePassedFormat = '(?<![\w.]){0}(?![\w])'
$script:csLineAssignedFormat = '(?<![=!<>])=\s*{0}(?![\w])'
$script:csLineJoin = "`n"
$script:csLineIsNullOrEmptyCategory = 'isnullorempty'
$script:csLineStringIsNullOrEmpty = '\bstring\.IsNullOrEmpty\s*\('
$script:csLineBareIsNullOrEmpty = '(?<![.\w])IsNullOrEmpty\s*\('
$script:csLineDateTimeNow = '\bDateTime\.(Now|UtcNow|Today)\b'
$script:csLineDateTimeKind = '\bDateTimeKind\b'
$script:csLineDateTimeKindCategory = 'datetimekind'
$script:csLineTimeSpanZeroDisposition = 'use-timespan-zero'
$script:csLineGetDateTime = '\bGetDateTime\s*\('
$script:csLineGetDateTimeCategory = 'reader-getdatetime'
$script:csLineFieldValueDisposition = 'use-getfieldvalue-dto'
$script:csLineDateTimeDeclaration = '(?<!\w)DateTime\??\s+\w+\s*[{=;,)]'
$script:csLineDateTimeOffset = 'DateTimeOffset'
$script:csLineNullableGeneric = '\b(List|IList|ICollection|IEnumerable|IReadOnlyList|IReadOnlyCollection|HashSet|Dictionary|IDictionary|IReadOnlyDictionary|Collection)<[^>]*>\?\s+\w+'
$script:csLineNullableArray = '\w\[\]\?\s+\w+'
$script:csLineLiteralEqualityBefore = '[=!]=\s*"'
$script:csLineLiteralEqualityAfter = '"\s*[=!]='
$script:csLineLiteralEqualityCategory = 'string-literal-equality'
$script:csLineEmptyEqualityBefore = '[=!]=\s*string\.Empty'
$script:csLineEmptyEqualityAfter = 'string\.Empty\s*[=!]='
$script:csLineEmptyEqualityCategory = 'string-empty-equality'
$script:csLineUnstatedChecks = @(
    @{ Rx = '\.(StartsWith|EndsWith|IndexOf|LastIndexOf)\s*\(\s*""'; Cat = 'culture-default-{0}'; Disp = $script:useOrdinalDisposition }
    @{ Rx = '(?<![.\w])(string\.Compare)\s*\('; Cat = 'culture-default-compare'; Disp = $script:useOrdinalDisposition }
    @{ Rx = '\.(CompareTo)\s*\('; Cat = 'compareto-no-overload'; Disp = $script:useStringCompareOrdinalDisposition }
    @{ Rx = '\.(To(?:Lower|Upper))\s*\(\s*\)'; Cat = 'case-fold-to-compare'; Disp = $script:useOrdinalIgnoreCaseDisposition }
    @{ Rx = '(?<![.\w])(string\.Equals)\s*\('; Cat = 'equals-without-comparison'; Disp = $script:stateOrdinalDisposition }
    @{ Rx = '\.(Equals)\s*\(\s*""'; Cat = 'equals-without-comparison'; Disp = $script:stateOrdinalDisposition }
    @{ Rx = '(?<!\bAssert|[Pp]arameters)\.(Contains|Replace)\s*\(\s*""'; Cat = 'ordinal-default-{0}'; Disp = $script:stateOrdinalDisposition }
    @{ Rx = '\.(OrderBy|OrderByDescending|ThenBy|ThenByDescending|GroupBy|ToDictionary|Except|Intersect|Union)\s*\(\s*(?!\))'; Cat = 'no-comparer-{0}'; Disp = $script:needsTriageDisposition }
    @{ Rx = '\.(Distinct)\s*\(\s*\)'; Cat = 'no-comparer-{0}'; Disp = $script:needsTriageDisposition }
)
$script:csLineKeySelector = '^\s*\w+\s*=>\s*[\w.]*\.(\w+)\s*\)'
$script:csLineScalarKey = '(Date|Time|At|Count|Amount|Price|Total|Duration)$'
$script:csLineLogCall = '\.Log(Information|Warning|Error|Debug|Trace|Critical)\s*\('
$script:csLineExceptionName = '\b(ex|exception|error)\b'
$script:csLineLogExceptionFormat = 'log{0}-of-exception'
$script:csLineLogFormat = 'log{0}'
$script:csLineFactoryRemoval = '\b(?:RemoveAll|Remove|Replace)\s*<\s*ILoggerFactory\s*>'
$script:csLineLoggerFactory = '\bILoggerFactory\b'
$script:csLineLogger = '\bILogger\b'
$script:csLineLoggerCategory = 'ilogger-dependency'

function Test-CallStatesComparison([string]$code, [int]$nameIndex) {
    $open = $code.IndexOf($script:csLineCallOpen, $nameIndex)
    if ($open -eq $script:csLineNotFound) { return $false }
    $depth = $script:balancedDepth
    for ($i = $open; $i -lt $code.Length; $i++) {
        if ($code[$i] -eq $script:csLineCallOpen) { $depth++ }
        elseif ($code[$i] -eq $script:csLineCallClose) {
            $depth--
            if ($depth -eq $script:balancedDepth) {
                return $code.Substring($open, $i - $open + $script:csLineAdjacentOffset) -match $script:csLineComparisonWords
            }
        }
    }
    return $code.Substring($open) -match $script:csLineComparisonWords
}

function Get-EnclosingOpenParen([string]$text, [int]$index) {
    $depth = $script:balancedDepth
    for ($i = $index - $script:csLineAdjacentOffset; $i -gt $script:csLineNotFound; $i--) {
        if ($text[$i] -eq $script:csLineCallClose) { $depth++ }
        elseif ($text[$i] -eq $script:csLineCallOpen) {
            if ($depth -eq $script:balancedDepth) { return $i }
            $depth--
        }
    }
    return $script:csLineNotFound
}

function Test-EfQueryable([string]$code) {
    if ($code -match $script:csLineEfAsyncTerminals) { return $true }
    if ($code -match $script:csLineEfContext) { return $true }
    if ($code -match $script:csLineIdentityStore) { return $true }
    return $false
}

function Get-BasePassThroughLoggerParameterSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    if ($text -notmatch $script:csLineInitializerPattern) { return , $names }
    foreach ($initializer in [regex]::Matches($text, $script:csLineInitializerPattern)) {
        $baseArguments = $initializer.Groups[$script:csLineFirstGroup].Value
        $head = $text.Remove($initializer.Index)
        $close = $head.LastIndexOf($script:csLineCallClose)
        $open = if ($close -eq $script:csLineNotFound) { $script:csLineNotFound } else { Get-EnclosingOpenParen -text $head -Index $close }
        if ($open -eq $script:csLineNotFound) { continue }
        $parameterStart = $open + $script:csLineAdjacentOffset
        foreach ($name in @(Get-PassedThroughLoggerName -text $text -parameters $head.Substring($parameterStart, $close - $parameterStart) -baseArguments $baseArguments)) {
            [void]$names.Add($name)
        }
    }
    return , $names
}

function Get-PassedThroughLoggerName([string]$text, [string]$parameters, [string]$baseArguments) {
    foreach ($p in [regex]::Matches($parameters, $script:csLineLoggerParameter)) {
        $name = $p.Groups[$script:csLineFirstGroup].Value
        $bounded = [regex]::Escape($name)
        if ($baseArguments -notmatch ($script:csLinePassedFormat -f $bounded)) { continue }
        if ($text -notmatch ($script:csLineAssignedFormat -f $bounded)) { $name }
    }
}

function ConvertTo-CSharpLineFinding([int]$Rule, [string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Rule = $Rule; Category = $Category; Disposition = $Disposition }
}

function Get-CSharpLineFinding([string]$Raw, [string]$Area, [int[]]$Rules, [string]$Continuation,
                                $MandatedLoggerParameters = $null, [string]$StatementPrefix) {
    if ($null -eq $MandatedLoggerParameters) {
        $MandatedLoggerParameters = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    }
    $code = ConvertTo-CommentStrippedLine -line $Raw
    if ([string]::IsNullOrWhiteSpace($code)) { return }
    $noStr = ConvertTo-LiteralBlankedLine -line $code
    $noStrWithContinuation = if ([string]::IsNullOrEmpty($Continuation)) { $noStr } else { $noStr + $script:csLineJoin + $Continuation }

    if ($Rules -contains $script:dateTimeRule) { Get-DateTimeFinding -noStr $noStr }
    if ($Rules -contains $script:nullableCollectionRule) { Get-NullableCollectionFinding -noStr $noStr }

    if ($Rules -contains $script:isNullOrEmptyRule) { Get-IsNullOrEmptyFinding -noStr $noStr }

    if (($Rules -contains $script:stringComparisonRule) -and -not (Test-EfQueryable -code (($StatementPrefix, $noStr) -join $script:csLineJoin))) {
        Get-StringComparisonFinding -noStr $noStr -noStrWithContinuation $noStrWithContinuation
    }
    if ($Rules -contains $script:adHocLoggingRule) { Get-AdHocLoggingFinding -noStr $noStr -MandatedLoggerParameters $MandatedLoggerParameters }
    if ($Rules -contains $script:nullForgivingRule) { Get-NullForgivingFinding -noStr $noStr }
}

function Get-IsNullOrEmptyFinding([string]$noStr) {
    if ($noStr -match $script:csLineStringIsNullOrEmpty -or $noStr -match $script:csLineBareIsNullOrEmpty) {
        return ConvertTo-CSharpLineFinding -Rule $script:isNullOrEmptyRule -Category $script:csLineIsNullOrEmptyCategory -Disposition $script:useIsNullOrWhiteSpaceDisposition
    }
}

function Get-NullForgivingFinding([string]$noStr) {
    if ($noStr -match $script:NullForgivingPattern) { return ConvertTo-CSharpLineFinding -Rule $script:nullForgivingRule -Category $script:nullForgivingCategory -Disposition $script:narrowTheTypeDisposition }
}

function Get-DateTimeFinding([string]$noStr) {
    if ($noStr -match $script:csLineDateTimeNow) { return ConvertTo-CSharpLineFinding -Rule $script:dateTimeRule -Category $script:dateTimeNowCategory -Disposition $script:useDateTimeOffsetDisposition }
    if ($noStr -match $script:csLineDateTimeKind) { return ConvertTo-CSharpLineFinding -Rule $script:dateTimeRule -Category $script:csLineDateTimeKindCategory -Disposition $script:csLineTimeSpanZeroDisposition }
    if ($noStr -match $script:csLineGetDateTime) { return ConvertTo-CSharpLineFinding -Rule $script:dateTimeRule -Category $script:csLineGetDateTimeCategory -Disposition $script:csLineFieldValueDisposition }
    if ($noStr -match $script:csLineDateTimeDeclaration -and $noStr -notmatch $script:csLineDateTimeOffset) {
        return ConvertTo-CSharpLineFinding -Rule $script:dateTimeRule -Category $script:dateTimeDeclarationCategory -Disposition $script:useDateTimeOffsetDisposition
    }
}

function Get-NullableCollectionFinding([string]$noStr) {
    if ($noStr -match $script:csLineNullableGeneric) {
        return ConvertTo-CSharpLineFinding -Rule $script:nullableCollectionRule -Category $script:nullableGenericCollectionCategory -Disposition $script:useEmptyCollectionDisposition
    }
    if ($noStr -match $script:csLineNullableArray) { return ConvertTo-CSharpLineFinding -Rule $script:nullableCollectionRule -Category $script:nullableArrayCategory -Disposition $script:useEmptyCollectionDisposition }
}

function Get-StringComparisonFinding([string]$noStr, [string]$noStrWithContinuation) {
    if ($noStr -match $script:csLineLiteralEqualityBefore -or $noStr -match $script:csLineLiteralEqualityAfter) {
        return ConvertTo-CSharpLineFinding -Rule $script:stringComparisonRule -Category $script:csLineLiteralEqualityCategory -Disposition $script:useStringEqualsOrdinalDisposition
    }
    if ($noStr -match $script:csLineEmptyEqualityBefore -or $noStr -match $script:csLineEmptyEqualityAfter) {
        return ConvertTo-CSharpLineFinding -Rule $script:stringComparisonRule -Category $script:csLineEmptyEqualityCategory -Disposition $script:useIsNullOrWhiteSpaceDisposition
    }
    Get-UnstatedComparisonCallFinding -noStr $noStr -noStrWithContinuation $noStrWithContinuation
}

function Get-UnstatedComparisonCallFinding([string]$noStr, [string]$noStrWithContinuation) {
    foreach ($check in $script:csLineUnstatedChecks) {
        $name = Get-UncomparedCallName -noStr $noStr -noStrWithContinuation $noStrWithContinuation -Pattern $check.Rx
        if ($name) { return ConvertTo-CSharpLineFinding -Rule $script:stringComparisonRule -Category ([string]::Format($check.Cat, $name)) -Disposition $check.Disp }
    }
}

function Test-ScalarKeySelector([string]$AfterCall) {
    $selector = [regex]::Match($AfterCall, $script:csLineKeySelector, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    $selector.Success -and $selector.Groups[$script:csLineFirstGroup].Value -match $script:csLineScalarKey
}

function Get-UncomparedCallName([string]$noStr, [string]$noStrWithContinuation, [string]$pattern) {
    for ($m = [regex]::Match($noStr, $pattern); $m.Success; $m = $m.NextMatch()) {
        if (Test-ScalarKeySelector -AfterCall $noStr.Substring($m.Index + $m.Length)) { continue }
        if (-not (Test-CallStatesComparison -code $noStrWithContinuation -nameIndex $m.Index)) { return $m.Groups[$script:csLineFirstGroup].Value.ToLowerInvariant() }
    }
}

function Get-AdHocLoggingFinding([string]$noStr, $MandatedLoggerParameters) {
    if ($noStr -match $script:csharpConsoleStreamPattern) { return ConvertTo-CSharpLineFinding -Rule $script:adHocLoggingRule -Category $script:consoleWriteCategory -Disposition $script:removeConsoleWriteDisposition }
    $logCall = [regex]::Match($noStr, $script:csLineLogCall, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($logCall.Success) {
        $level = $logCall.Groups[$script:csLineFirstGroup].Value
        if ($noStr -match $script:csLineExceptionName) { return ConvertTo-CSharpLineFinding -Rule $script:adHocLoggingRule -Category ($script:csLineLogExceptionFormat -f $level) -Disposition $script:recordOnActivityDisposition }
        return ConvertTo-CSharpLineFinding -Rule $script:adHocLoggingRule -Category ($script:csLineLogFormat -f $level) -Disposition $script:removeAdHocLoggingDisposition
    }
    if ($noStr -match $script:csLineFactoryRemoval) { return }
    $loggerParameter = [regex]::Match($noStr, $script:csLineLoggerParameter, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($loggerParameter.Success -and $MandatedLoggerParameters.Contains($loggerParameter.Groups[$script:csLineFirstGroup].Value)) { return }
    if ($noStr -match $script:csLineLoggerFactory) { return ConvertTo-CSharpLineFinding -Rule $script:adHocLoggingRule -Category $script:iLoggerFactoryCategory -Disposition $script:removeAdHocLoggingDisposition }
    if ($noStr -match $script:csLineLogger) { return ConvertTo-CSharpLineFinding -Rule $script:adHocLoggingRule -Category $script:csLineLoggerCategory -Disposition $script:removeAdHocLoggingDisposition }
}
