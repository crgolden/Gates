Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:thirdPartyDomMarks = @('leaflet-', 'mapboxgl-', 'ol-viewport', '.ng-', 'cdk-overlay', 'mat-')
$script:positionalPseudoClasses = @('nth-child', 'first-child', 'last-child', 'nth-of-type')
$script:xpathMarks = @('xpath=', 'XPathSelector')
$script:textPseudoClasses = @('has-text(', ':text(')
$script:hrefMatches = @('href*=', 'href^=')
$script:copyGetters = @('Text', 'Label', 'Placeholder', 'Title', 'AltText')
$script:tagSelectors = @('a', 'button', 'div', 'form', 'h1', 'h2', 'h3', 'h4', 'h5', 'h6', 'input', 'li', 'ol', 'p', 'span', 'table', 'tbody', 'td', 'th', 'tr', 'ul')
$script:thirdPartyDomCategory = 'third-party-generated-dom'
$script:thirdPartyDomDisposition = 'third-party-dom'
$script:positionalSelectorCategory = 'positional-selector'
$script:xpathSelectorCategory = 'xpath-selector'
$script:textSelectorCategory = 'text-selector'
$script:copySelectorCategory = 'copy-selector'
$script:hrefSelectorCategory = 'href-selector'
$script:classSelectorCategory = 'class-selector'
$script:tagSelectorCategory = 'tag-selector'
$script:useIdDisposition = 'use-id'

function Join-SelectorAlternative([string[]]$Words) {
    ($Words | ForEach-Object { [regex]::Escape($_) }) -join '|'
}

$script:thirdPartyDomPattern = Join-SelectorAlternative $script:thirdPartyDomMarks
$script:positionalPseudoPattern = Join-SelectorAlternative $script:positionalPseudoClasses
$script:xpathPattern = Join-SelectorAlternative $script:xpathMarks
$script:textPseudoPattern = Join-SelectorAlternative $script:textPseudoClasses
$script:hrefPattern = Join-SelectorAlternative $script:hrefMatches
$script:copyGetterPattern = "(?i)\bgetby(?:$(Join-SelectorAlternative $script:copyGetters))\s*\("
$script:tagSelectorPattern = '(?i)\b(locator|waitforselector|queryselector(all)?)\s*\(\s*[$@]?["''](?:' + (Join-SelectorAlternative $script:tagSelectors) + ')["'']'
$script:selectorDoubleQuoted = '"(?:\\.|[^"\\])*"'
$script:selectorDoubleBlank = '""'
$script:selectorSingleQuoted = "'(?:\\.|[^'\\])*'"
$script:selectorSingleBlank = "''"
$script:csharpPositionalMember = '^\.(?:First|Last)\b(?!\s*\()|^\.Nth\s*\('
$script:scriptPositionalMember = '^\.(?:first|last)\s*\(\s*\)|^\.nth\s*\('
$script:locatorCall = '(?i)\b(?:locator|getby[a-z]+)\s*\('
$script:argumentListOpen = [char]'('
$script:argumentListClose = [char]')'
$script:memberAccessMark = [char]'.'
$script:memberAccessPattern = [regex]::new('^\.(\w+)', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
$script:memberNameGroup = 1
$script:memberAccessWidth = 1
$script:argumentListOpenWidth = 1
$script:openArgumentDepth = 1
$script:importLine = '^\s*(?:import|export)\b.*\bfrom\s*[''"]'
$script:importContinuationLine = '^\s*\}\s*from\s*[''"]'
$script:textOptionPattern = '(?i)\bhas(Not)?Text(Regex)?\s*[:=]'
$script:roleGetterPattern = '(?i)\bgetbyrole\s*\('
$script:nameOptionPattern = '(?i)\bname\s*[:=]'
$script:classSelectorPattern = '(?i)\b(locator|waitforselector|queryselector(all)?)\s*\(\s*[$@]?["'']\s*[a-z0-9\-\[\]= ]*\.[a-z]'

function ConvertTo-SelectorFinding([string]$Category, [string]$Disposition = $script:useIdDisposition) {
    [pscustomobject]@{ Category = $Category; Disposition = $Disposition }
}

function Test-PositionalSelector([string]$code, [string]$ext) {
    $blanked = [regex]::Replace($code, $script:selectorDoubleQuoted, $script:selectorDoubleBlank)
    $blanked = [regex]::Replace($blanked, $script:selectorSingleQuoted, $script:selectorSingleBlank)
    $positional = if ($ext -eq $script:csharpSourceExtension) { $script:csharpPositionalMember } else { $script:scriptPositionalMember }

    foreach ($m in [regex]::Matches($blanked, $script:locatorCall)) {
        if (Test-PositionalMemberChain -text $blanked -i (Find-ArgumentListEnd -text $blanked -start ($m.Index + $m.Length)) -positional $positional) { return $true }
    }
    return $false
}

function Find-ArgumentListEnd([string]$text, [int]$start) {
    $depth = $script:openArgumentDepth
    $i = $start
    while ($i -lt $text.Length -and $depth -gt $script:balancedDepth) {
        if ($text[$i] -eq $script:argumentListOpen) { $depth++ }
        elseif ($text[$i] -eq $script:argumentListClose) { $depth-- }
        $i++
    }
    return $i
}

function Test-PositionalMemberChain([string]$text, [int]$i, [string]$positional) {
    while ($i -lt $text.Length -and $text[$i] -eq $script:memberAccessMark) {
        $rest = $text.Substring($i)
        if ($rest -match $positional) { return $true }
        $member = $script:memberAccessPattern.Match($rest)
        if (-not $member.Success) { return $false }
        $i += $script:memberAccessWidth + $member.Groups[$script:memberNameGroup].Length
        if ($i -lt $text.Length -and $text[$i] -eq $script:argumentListOpen) { $i = Find-ArgumentListEnd -text $text -start ($i + $script:argumentListOpenWidth) }
    }
    return $false
}

function Get-SelectorFinding([string]$Raw, [string]$Extension) {
    $code = ConvertTo-CommentStrippedLine -line $Raw
    if ([string]::IsNullOrWhiteSpace($code)) { return }
    if ($code -match $script:importLine -or $code -match $script:importContinuationLine) { return }

    if ($code -match $script:thirdPartyDomPattern) {
        return ConvertTo-SelectorFinding -Category $script:thirdPartyDomCategory -Disposition $script:thirdPartyDomDisposition
    }
    if ($code -match $script:positionalPseudoPattern) { return ConvertTo-SelectorFinding -Category $script:positionalSelectorCategory }
    if ($code -match $script:xpathPattern) { return ConvertTo-SelectorFinding -Category $script:xpathSelectorCategory }
    if ($code -match $script:textPseudoPattern) { return ConvertTo-SelectorFinding -Category $script:textSelectorCategory }
    if ($code -match $script:textOptionPattern) { return ConvertTo-SelectorFinding -Category $script:textSelectorCategory }
    if ($code -match $script:roleGetterPattern -and $code -match $script:nameOptionPattern) { return ConvertTo-SelectorFinding -Category $script:copySelectorCategory }
    if ($code -match $script:copyGetterPattern) { return ConvertTo-SelectorFinding -Category $script:copySelectorCategory }
    if ($code -match $script:hrefPattern) { return ConvertTo-SelectorFinding -Category $script:hrefSelectorCategory }
    if ($code -match $script:classSelectorPattern) {
        return ConvertTo-SelectorFinding -Category $script:classSelectorCategory
    }
    if ($code -match $script:tagSelectorPattern) { return ConvertTo-SelectorFinding -Category $script:tagSelectorCategory }
    if (Test-PositionalSelector -code $code -ext $Extension) { ConvertTo-SelectorFinding -Category $script:positionalSelectorCategory }
}
