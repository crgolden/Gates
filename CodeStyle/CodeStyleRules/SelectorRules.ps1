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

function ConvertTo-SelectorFinding([string]$Category, [string]$Disposition = $script:useIdDisposition) {
    [pscustomobject]@{ Category = $Category; Disposition = $Disposition }
}

function Test-PositionalSelector([string]$code, [string]$ext) {
    $blanked = [regex]::Replace($code, '"(?:\\.|[^"\\])*"', '""')
    $blanked = [regex]::Replace($blanked, "'(?:\\.|[^'\\])*'", "''")
    $positional = if ($ext -eq $script:csharpSourceExtension) { '^\.(?:First|Last)\b(?!\s*\()|^\.Nth\s*\(' }
                  else { '^\.(?:first|last)\s*\(\s*\)|^\.nth\s*\(' }

    foreach ($m in [regex]::Matches($blanked, '(?i)\b(?:locator|getby[a-z]+)\s*\(')) {
        if (Test-PositionalMemberChain -text $blanked -i (Find-ArgumentListEnd -text $blanked -start ($m.Index + $m.Length)) -positional $positional) { return $true }
    }
    return $false
}

function Find-ArgumentListEnd([string]$text, [int]$start) {
    $depth = 1
    $i = $start
    while ($i -lt $text.Length -and $depth -gt 0) {
        if ($text[$i] -eq '(') { $depth++ }
        elseif ($text[$i] -eq ')') { $depth-- }
        $i++
    }
    return $i
}

function Test-PositionalMemberChain([string]$text, [int]$i, [string]$positional) {
    while ($i -lt $text.Length -and $text[$i] -eq '.') {
        $rest = $text.Substring($i)
        if ($rest -match $positional) { return $true }
        if ($rest -notmatch '^\.(\w+)') { return $false }
        $i += 1 + $Matches[1].Length
        if ($i -lt $text.Length -and $text[$i] -eq '(') { $i = Find-ArgumentListEnd -text $text -start ($i + 1) }
    }
    return $false
}

function Get-SelectorFinding([string]$Raw, [string]$Extension) {
    $code = ConvertTo-CommentStrippedLine -line $Raw
    if ($code.Trim() -eq '') { return }
    if ($code -match '^\s*(?:import|export)\b.*\bfrom\s*[''"]' -or $code -match '^\s*\}\s*from\s*[''"]') { return }

    if ($code -match $script:thirdPartyDomPattern) {
        return ConvertTo-SelectorFinding -Category $script:thirdPartyDomCategory -Disposition $script:thirdPartyDomDisposition
    }
    if ($code -match $script:positionalPseudoPattern) { return ConvertTo-SelectorFinding -Category $script:positionalSelectorCategory }
    if ($code -match $script:xpathPattern) { return ConvertTo-SelectorFinding -Category $script:xpathSelectorCategory }
    if ($code -match $script:textPseudoPattern) { return ConvertTo-SelectorFinding -Category $script:textSelectorCategory }
    if ($code -match '(?i)\bhas(Not)?Text(Regex)?\s*[:=]') { return ConvertTo-SelectorFinding -Category $script:textSelectorCategory }
    if ($code -match '(?i)\bgetbyrole\s*\(' -and $code -match '(?i)\bname\s*[:=]') { return ConvertTo-SelectorFinding -Category $script:copySelectorCategory }
    if ($code -match $script:copyGetterPattern) { return ConvertTo-SelectorFinding -Category $script:copySelectorCategory }
    if ($code -match $script:hrefPattern) { return ConvertTo-SelectorFinding -Category $script:hrefSelectorCategory }
    if ($code -match '(?i)\b(locator|waitforselector|queryselector(all)?)\s*\(\s*[$@]?["'']\s*[a-z0-9\-\[\]= ]*\.[a-z]') {
        return ConvertTo-SelectorFinding -Category $script:classSelectorCategory
    }
    if ($code -match $script:tagSelectorPattern) { return ConvertTo-SelectorFinding -Category $script:tagSelectorCategory }
    if (Test-PositionalSelector -code $code -ext $Extension) { ConvertTo-SelectorFinding -Category $script:positionalSelectorCategory }
}
