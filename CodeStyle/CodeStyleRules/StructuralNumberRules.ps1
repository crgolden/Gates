Set-StrictMode -Version Latest
$script:structuralZero = '0'
$script:structuralOne = '1'
$script:structuralMinusOne = '-1'
$script:structuralValues = @($script:structuralZero, $script:structuralOne, $script:structuralMinusOne)
$script:numberJudged = 'judged'
$script:numberStructural = 'structural'
$script:numberGeneratorArgument = 'generator-argument'
$script:generatorArgumentCategory = 'generator-shape-argument'
$script:roleNamedGeneratorDisposition = 'use-role-named-generator'
$script:numberDigitSeparator = '_'
$script:numberTypeSuffix = '[dmfLun]$'
$script:numberZeroFraction = '\.0+$'
$script:numberNameGroup = 'name'
$script:numberNameWord = '[A-Z]?[a-z]+|[A-Z]+(?![a-z])|\d+'
$script:numberValueWords = @('zero', 'one', 'two', 'minus', 'negative', 'value', 'number', 'num', 'n', 'digit', 'digits', 'int')
$script:policyNumberBefore = '(?i)(?:\bTimeSpan\.From\w+\(|\.Add(?:Milliseconds|Seconds|Minutes|Hours|Days|Ticks)\(|\bDelay\(|\.Wait\(|\bSleep\(|\bStart-Sleep\b[^|;]*|\bsetTimeout\([^,]*,|\w*(?:Timeout|Retries|Retry|Interval|Seconds|Milliseconds|Minutes|Delay|Attempts)\w*\s*(?:[=:]|-(?!(?:c|i)?(?:eq|ne|gt|ge|lt|le)\b)\w+)?)\s*$'
$script:generatorArgumentBefore = '(?i)\bGenerated\.\w+\(\s*(?:[^(),]+,\s*)*$'
$script:indexerBefore = '[\w)\]]\s*\[\s*\^?\s*$'
$script:rangeBefore = '\.\.\s*\^?\s*$'
$script:rangeAfter = '^\s*\.\.'
$script:offsetBefore = '(?:[\w)\]]\s*[-+]|[-+]=)\s*$'
$script:comparisonBefore = '(?:(?<![=\-])[<>]=?|[!=]==?|-(?:eq|ne|gt|ge|lt|le))\s*$'
$script:emptyCountBefore = '(?i)-?(?:to)?Have(?:Count|Length)\s*\(?\s*$'
$script:exitCodeBefore = '(?i)\b(?:exit|sys\.exit\()\s*$'
$script:loopStartBefore = '(?i)(?:\bfor\s*\(\s*(?:var|int|let)?\s*\w+\s*=|\brange\()\s*$'
$script:unsavedIdBefore = '(?i)\bId\s*[=:]\s*$'
$script:constantNameBefore = @(
    '\bconst\s+(?:[\w.<>?\[\]]+\s+)?(?<name>\w+)\s*(?::[^=]+)?=\s*$',
    '\bstatic\s+readonly\s+[\w.<>?\[\]]+\s+(?<name>\w+)\s*=\s*$',
    '^\s*\$script:(?<name>\w+)\s*=\s*$',
    '^\s*(?<name>_?[A-Z][A-Z0-9_]*)\s*(?::[^=]+)?=\s*$')

function ConvertTo-PlainNumber([string]$Value) {
    $plain = $Value.Replace($script:numberDigitSeparator, [string]::Empty) -replace $script:numberTypeSuffix
    return $plain -replace $script:numberZeroFraction
}

function Test-RoleNamedConstant([string]$Name) {
    $words = @([regex]::Matches($Name, $script:numberNameWord) | ForEach-Object { $_.Value.ToLowerInvariant() })
    return [bool]@($words | Where-Object { $script:numberValueWords -notcontains $_ }).Count
}

function Test-ConstantNamedForRole([string]$Before) {
    foreach ($pattern in $script:constantNameBefore) {
        $declaration = [regex]::Match($Before, $pattern)
        if ($declaration.Success) { return Test-RoleNamedConstant -Name $declaration.Groups[$script:numberNameGroup].Value }
    }
    return $false
}

function Test-StructuralTestPosition([string]$Plain, [string]$Before, [string]$After) {
    if ($Before -match $script:indexerBefore -or $Before -match $script:rangeBefore -or $After -match $script:rangeAfter) { return $true }
    if (Test-ConstantNamedForRole -Before $Before) { return $true }
    if ($Plain -ceq $script:structuralOne -and $Before -match $script:offsetBefore) { return $true }
    if ($Plain -cne $script:structuralMinusOne -and ($Before -match $script:exitCodeBefore -or $Before -match $script:loopStartBefore)) { return $true }
    if ($Plain -cne $script:structuralZero) { return $false }
    return [bool]($Before -match $script:comparisonBefore -or $Before -match $script:emptyCountBefore -or $Before -match $script:unsavedIdBefore)
}

function Get-NumberJudgement([string]$Value, [string]$Before, [string]$After, [bool]$Production) {
    if (-not $Production -and $Before -match $script:generatorArgumentBefore) { return $script:numberGeneratorArgument }
    $plain = ConvertTo-PlainNumber -Value $Value
    if ($script:structuralValues -cnotcontains $plain -or $Before -match $script:policyNumberBefore) { return $script:numberJudged }
    if ($Production -or (Test-StructuralTestPosition -Plain $plain -Before $Before -After $After)) { return $script:numberStructural }
    return $script:numberJudged
}

function Get-NumberJudgementRow([string]$Value, [string]$Before, [string]$After, [bool]$Production, [string]$RelPath) {
    $judgement = Get-NumberJudgement -Value $Value -Before $Before -After $After -Production $Production
    if ($judgement -ceq $script:numberStructural) { return $null }
    if ($judgement -ceq $script:numberGeneratorArgument) { return , @($script:generatorArgumentCategory, $script:roleNamedGeneratorDisposition) }
    return , @(Get-LiteralDisposition -literal $Value -isNumeric $true -relPath $RelPath)
}
