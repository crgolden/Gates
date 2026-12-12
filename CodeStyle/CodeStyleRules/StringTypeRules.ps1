Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'CSharpLineRules.ps1')
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:stringTypeRule = 2
$script:stringConversionTypeNames = @('Guid', 'DateTimeOffset', 'DateTime', 'DateOnly', 'TimeOnly', 'TimeSpan', 'int', 'long', 'short', 'decimal', 'double', 'float', 'bool', 'Int32', 'Int64', 'Decimal', 'Double', 'Boolean')
$script:stringConvertTypeNames = @('Int32', 'Int64', 'Decimal', 'Double', 'DateTime', 'Boolean')
$script:uriType = 'Uri'
$script:urlSuffixes = @('Url', $script:uriType)
$script:parseMember = 'Parse'
$script:exactSuffix = 'Exact'
$script:enumType = 'Enum'
$script:convertType = 'Convert'
$script:convertPrefix = 'To'
$script:ignoreCall = 'Ignore'
$script:odataMark = 'OData'
$script:stringKeyword = 'string'
$script:accessModifiers = @('public', 'internal', 'protected')
$script:requiredModifier = 'required'
$script:getAccessor = 'get'
$script:propertyKind = 'property'
$script:parameterKind = 'parameter'
$script:namedCategoryFormat = 'string-property-named-{0}'
$script:parsedAsCategoryFormat = 'string-{0}-parsed-as-{1}'
$script:useDispositionFormat = 'use-{0}'
$script:useUriDisposition = $script:useDispositionFormat -f $script:uriType.ToLowerInvariant()
$script:uriPropertyCategory = 'uri-property-check-the-declared-schema'

function Join-StringTypeAlternative([string[]]$Words) {
    '(?:' + (@($Words | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')'
}

$script:commentLinePattern = '(?m)^\s*' + [regex]::Escape($script:slashCommentMark) + '.*$'
$script:parsedMemberArgument = '(?:[\w\]\[)(]+[?!]?\.)+(?<name>[A-Z]\w*)\b(?!\s*[(<])'
$script:parsedLocalArgument = '(?<name>[a-z_]\w*)\b(?!\s*[.(\[?!])'
$script:edmIgnorePattern = '\.' + [regex]::Escape($script:ignoreCall) + '<\s*(?<type>\w+)\s*>\s*\('
$script:declarationLead = '\b' + (Join-StringTypeAlternative $script:accessModifiers) + '\s+(?:' + [regex]::Escape($script:requiredModifier) + '\s+)?'
$script:stringWord = [regex]::Escape($script:stringKeyword)
$script:urlPropertyPattern = $script:declarationLead + $script:stringWord + '\??\s+(?<name>\w*' + (Join-StringTypeAlternative $script:urlSuffixes) + ')\b\s*[{=]'
$script:stringPropertyPattern = $script:declarationLead + $script:stringWord + '\??\s+(?<name>\w+)\b\s*[{=]'
$script:uriPropertyPattern = $script:declarationLead + [regex]::Escape($script:uriType) + '\??\s+\w+\s*\{\s*' + [regex]::Escape($script:getAccessor)
$script:stringLocalPattern = '\b' + $script:stringWord + '\??\s+(?<name>[a-z_]\w*)\s*(?=[,);]|=(?!>))'

function Get-StringConversionPattern([string]$Argument) {
    $parse = '\.' + [regex]::Escape($script:parseMember)
    '\b(?<type>' + (Join-StringTypeAlternative $script:stringConversionTypeNames) + ')' + $parse + '(?:' + [regex]::Escape($script:exactSuffix) + ')?\s*\(\s*' + $Argument
    '\b' + [regex]::Escape($script:newKeyword) + '\s+(?<type>' + [regex]::Escape($script:uriType) + ')\s*\(\s*' + $Argument
    '\b' + [regex]::Escape($script:enumType) + $parse + '\s*<\s*(?<type>\w+)\s*>\s*\(\s*' + $Argument
    '\b' + [regex]::Escape($script:convertType) + '\.' + [regex]::Escape($script:convertPrefix) + '(?<type>' + (Join-StringTypeAlternative $script:stringConvertTypeNames) + ')\s*\(\s*' + $Argument
}

$script:parsedMemberPatterns = @(Get-StringConversionPattern -Argument $script:parsedMemberArgument)
$script:parsedLocalPatterns = @(Get-StringConversionPattern -Argument $script:parsedLocalArgument)

function ConvertTo-CommentLineStrippedText([string]$Text) {
    [regex]::Replace($Text, $script:commentLinePattern, [string]::Empty)
}

function Get-ParsedStringMemberTable([string[]]$Codes) {
    $parsed = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    foreach ($code in $Codes) {
        foreach ($pattern in $script:parsedMemberPatterns) {
            foreach ($m in [regex]::Matches($code, $pattern)) {
                $name = $m.Groups['name'].Value
                if (-not $parsed.ContainsKey($name)) { $parsed[$name] = $m.Groups['type'].Value }
            }
        }
    }
    return , $parsed
}

function Test-LambdaBoundAt([string]$Code, [int]$Index, [string]$Name) {
    $start = $Code.LastIndexOfAny([char[]]@(';', '{', '}'), [Math]::Max(0, $Index - 1)) + 1
    $statement = $Code.Substring($start, $Index - $start)
    $bound = [regex]::Escape($Name)
    return ($statement -match "(?<![\w.])$bound\s*=>") -or
        ($statement -match "(?<![\w>\]])\(\s*(?:[^()]*,\s*)?(?:[\w.<>\[\]?]+\s+)?$bound\s*(?:,[^()]*)?\)\s*=>")
}

function Get-ParsedStringLocalTable([string]$Text) {
    $parsed = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    $code = ConvertTo-CommentLineStrippedText -Text $Text
    foreach ($pattern in $script:parsedLocalPatterns) {
        foreach ($m in [regex]::Matches($code, $pattern)) {
            $name = $m.Groups['name'].Value
            if (Test-LambdaBoundAt -Code $code -Index $m.Index -Name $name) { continue }
            if (-not $parsed.ContainsKey($name)) { $parsed[$name] = $m.Groups['type'].Value }
        }
    }
    return , $parsed
}

function Get-EdmIgnoredTypeSet([string[]]$Texts) {
    $ignored = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($text in $Texts) {
        foreach ($m in [regex]::Matches($text, $script:edmIgnorePattern)) { [void]$ignored.Add($m.Groups['type'].Value) }
    }
    return , $ignored
}

function Get-StringTypeRepoFact([string[]]$ProjectTexts, [object[]]$CSharpFiles) {
    $production = @($CSharpFiles | Where-Object { (Get-ScanArea -RelativePath $_.Rel) -eq $script:scanProductionArea } | ForEach-Object { ConvertTo-CommentLineStrippedText -Text $_.Text })
    [pscustomobject]@{
        UsesOData     = [bool]@($ProjectTexts | Where-Object { $_ -match [regex]::Escape($script:odataMark) }).Count
        IgnoredTypes  = Get-EdmIgnoredTypeSet -Texts @($CSharpFiles | ForEach-Object Text)
        ParsedMembers = Get-ParsedStringMemberTable -Codes $production
    }
}

function Get-CSharpCatalogLineFinding([string]$Raw, [string]$Area, [int[]]$Rules, [string]$Continuation, $MandatedLoggerParameters = $null,
    [string]$StatementPrefix, [string]$TypeName, $Facts, $ParsedLocals) {
    Get-CSharpLineFinding -Raw $Raw -Area $Area -Rules $Rules -Continuation $Continuation -MandatedLoggerParameters $MandatedLoggerParameters -StatementPrefix $StatementPrefix
    if ($Rules -notcontains $script:stringTypeRule) { return }
    $code = ConvertTo-CommentStrippedLine -line $Raw
    if ([string]::IsNullOrWhiteSpace($code)) { return }
    Get-StringTypeFinding -NoStr (ConvertTo-LiteralBlankedLine -line $code) -Area $Area -TypeName $TypeName -Facts $Facts -ParsedLocals $ParsedLocals
}

function ConvertTo-ParsedAsFinding([string]$Kind, [string]$ParsedAs) {
    [pscustomobject]@{ Rule = $script:stringTypeRule; Category = ($script:parsedAsCategoryFormat -f $Kind, $ParsedAs); Disposition = ($script:useDispositionFormat -f $ParsedAs.ToLowerInvariant()) }
}

function Test-EdmDeclaredType($Facts, [string]$TypeName) {
    $Facts.UsesOData -and -not $Facts.IgnoredTypes.Contains($TypeName)
}

function Get-StringTypeFinding([string]$NoStr, [string]$Area, [string]$TypeName, $Facts, $ParsedLocals) {
    if ($NoStr -match $script:urlPropertyPattern) {
        if (Test-EdmDeclaredType -Facts $Facts -TypeName $TypeName) { return }
        return [pscustomobject]@{ Rule = $script:stringTypeRule; Category = ($script:namedCategoryFormat -f $Matches['name']); Disposition = $script:useUriDisposition }
    }
    if ($NoStr -match $script:stringPropertyPattern) {
        if ($Facts.ParsedMembers.ContainsKey($Matches['name'])) { return ConvertTo-ParsedAsFinding -Kind $script:propertyKind -ParsedAs $Facts.ParsedMembers[$Matches['name']] }
        return
    }
    if ($NoStr -match $script:uriPropertyPattern -and $Facts.UsesOData) {
        if ($Facts.IgnoredTypes.Contains($TypeName)) { return }
        return [pscustomobject]@{ Rule = $script:stringTypeRule; Category = $script:uriPropertyCategory; Disposition = $script:needsTriageDisposition }
    }
    if ($Area -ne $script:scanProductionArea -or -not $ParsedLocals) { return }
    $localName = @([regex]::Matches($NoStr, $script:stringLocalPattern) | ForEach-Object { $_.Groups['name'].Value } |
            Where-Object { $ParsedLocals.ContainsKey($_) }) | Select-Object -First 1
    if ($localName) { ConvertTo-ParsedAsFinding -Kind $script:parameterKind -ParsedAs $ParsedLocals[$localName] }
}
