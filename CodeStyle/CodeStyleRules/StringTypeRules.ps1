$script:stringConversionTypes = 'Guid|DateTimeOffset|DateTime|DateOnly|TimeOnly|TimeSpan|int|long|short|decimal|double|float|bool|Int32|Int64|Decimal|Double|Boolean'
$script:stringConvertTypes = 'Int32|Int64|Decimal|Double|DateTime|Boolean'

function ConvertTo-CommentLineStrippedText([string]$Text) {
    [regex]::Replace($Text, '(?m)^\s*//.*$', '')
}

function Get-ParsedStringMemberTable([string[]]$Codes) {
    $parsed = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::Ordinal)
    $member = '(?:[\w\]\[)(]+[?!]?\.)+(?<name>[A-Z]\w*)\b(?!\s*[(<])'
    $conversions = @(
        "\b(?<type>$script:stringConversionTypes)\.Parse(?:Exact)?\s*\(\s*$member"
        "\bnew\s+(?<type>Uri)\s*\(\s*$member"
        "\bEnum\.Parse\s*<\s*(?<type>\w+)\s*>\s*\(\s*$member"
        "\bConvert\.To(?<type>$script:stringConvertTypes)\s*\(\s*$member"
    )
    foreach ($code in $Codes) {
        foreach ($pattern in $conversions) {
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
    $bare = '(?<name>[a-z_]\w*)\b(?!\s*[.(\[?!])'
    $conversions = @(
        "\b(?<type>$script:stringConversionTypes)\.Parse(?:Exact)?\s*\(\s*$bare"
        "\bnew\s+(?<type>Uri)\s*\(\s*$bare"
        "\bEnum\.Parse\s*<\s*(?<type>\w+)\s*>\s*\(\s*$bare"
        "\bConvert\.To(?<type>$script:stringConvertTypes)\s*\(\s*$bare"
    )
    $code = ConvertTo-CommentLineStrippedText -Text $Text
    foreach ($pattern in $conversions) {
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
        foreach ($m in [regex]::Matches($text, '\.Ignore<\s*(\w+)\s*>\s*\(')) { [void]$ignored.Add($m.Groups[1].Value) }
    }
    return , $ignored
}

function Get-StringTypeRepoFact([string[]]$ProjectTexts, [object[]]$CSharpFiles) {
    $production = @($CSharpFiles | Where-Object { (Get-ScanArea -RelativePath $_.Rel) -eq 'prod' } | ForEach-Object { ConvertTo-CommentLineStrippedText -Text $_.Text })
    [pscustomobject]@{
        UsesOData     = [bool]@($ProjectTexts | Where-Object { $_ -match 'OData' }).Count
        IgnoredTypes  = Get-EdmIgnoredTypeSet -Texts @($CSharpFiles | ForEach-Object Text)
        ParsedMembers = Get-ParsedStringMemberTable -Codes $production
    }
}

function Get-CSharpCatalogLineFinding([string]$Raw, [string]$Area, [int[]]$Rules, [string]$Continuation = '', $MandatedLoggerParameters = $null,
    [string]$StatementPrefix = '', [string]$TypeName, $Facts, $ParsedLocals) {
    Get-CSharpLineFinding -Raw $Raw -Area $Area -Rules $Rules -Continuation $Continuation -MandatedLoggerParameters $MandatedLoggerParameters -StatementPrefix $StatementPrefix
    if ($Rules -notcontains 2) { return }
    $code = ConvertTo-CommentStrippedLine -line $Raw
    if ($code.Trim() -eq '') { return }
    Get-StringTypeFinding -NoStr (ConvertTo-LiteralBlankedLine -line $code) -Area $Area -TypeName $TypeName -Facts $Facts -ParsedLocals $ParsedLocals
}

function ConvertTo-ParsedAsFinding([string]$Kind, [string]$ParsedAs) {
    [pscustomobject]@{ Rule = 2; Category = "string-$Kind-parsed-as-$ParsedAs"; Disposition = "use-$($ParsedAs.ToLowerInvariant())" }
}

function Test-EdmDeclaredType($Facts, [string]$TypeName) {
    $Facts.UsesOData -and -not $Facts.IgnoredTypes.Contains($TypeName)
}

function Get-StringTypeFinding([string]$NoStr, [string]$Area, [string]$TypeName, $Facts, $ParsedLocals) {
    if ($NoStr -match '\b(public|internal|protected)\s+(required\s+)?string\??\s+(\w*(?:Url|Uri))\b\s*[{=]') {
        if (Test-EdmDeclaredType -Facts $Facts -TypeName $TypeName) { return }
        return [pscustomobject]@{ Rule = 2; Category = "string-property-named-$($Matches[3])"; Disposition = 'use-uri' }
    }
    if ($NoStr -match '\b(public|internal|protected)\s+(required\s+)?string\??\s+(\w+)\b\s*[{=]') {
        if ($Facts.ParsedMembers.ContainsKey($Matches[3])) { return ConvertTo-ParsedAsFinding -Kind 'property' -ParsedAs $Facts.ParsedMembers[$Matches[3]] }
        return
    }
    if ($NoStr -match '\b(public|internal|protected)\s+(required\s+)?Uri\??\s+\w+\s*\{\s*get' -and $Facts.UsesOData) {
        if ($Facts.IgnoredTypes.Contains($TypeName)) { return }
        return [pscustomobject]@{ Rule = 2; Category = 'uri-property-check-the-declared-schema'; Disposition = 'needs-triage' }
    }
    if ($Area -ne 'prod' -or -not $ParsedLocals) { return }
    $localName = @([regex]::Matches($NoStr, '\bstring\??\s+([a-z_]\w*)\s*(?=[,);]|=(?!>))') | ForEach-Object { $_.Groups[1].Value } |
            Where-Object { $ParsedLocals.ContainsKey($_) }) | Select-Object -First 1
    if ($localName) { ConvertTo-ParsedAsFinding -Kind 'parameter' -ParsedAs $ParsedLocals[$localName] }
}
