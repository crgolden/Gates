. (Join-Path $PSScriptRoot 'LineText.ps1')

function ConvertTo-SelectorFinding([string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Category = $Category; Disposition = $Disposition }
}

function Test-PositionalSelector([string]$code, [string]$ext) {
    $blanked = [regex]::Replace($code, '"(?:\\.|[^"\\])*"', '""')
    $blanked = [regex]::Replace($blanked, "'(?:\\.|[^'\\])*'", "''")
    $positional = if ($ext -eq '.cs') { '^\.(?:First|Last)\b(?!\s*\()|^\.Nth\s*\(' }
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

    if ($code -match 'leaflet-|mapboxgl-|ol-viewport|\.ng-|cdk-overlay|mat-') {
        return ConvertTo-SelectorFinding -Category 'third-party-generated-dom' -Disposition 'third-party-dom'
    }
    if ($code -match 'nth-child|first-child|last-child|nth-of-type') {
        return ConvertTo-SelectorFinding -Category 'positional-selector' -Disposition 'use-id'
    }
    if ($code -match 'xpath=|XPathSelector') {
        return ConvertTo-SelectorFinding -Category 'xpath-selector' -Disposition 'use-id'
    }
    if ($code -match 'has-text\(|:text\(') {
        return ConvertTo-SelectorFinding -Category 'text-selector' -Disposition 'use-id'
    }
    if ($code -match '(?i)\bhas(Not)?Text(Regex)?\s*[:=]') {
        return ConvertTo-SelectorFinding -Category 'text-selector' -Disposition 'use-id'
    }
    if ($code -match '(?i)\bgetbyrole\s*\(' -and $code -match '(?i)\bname\s*[:=]') {
        return ConvertTo-SelectorFinding -Category 'copy-selector' -Disposition 'use-id'
    }
    if ($code -match '(?i)\bgetby(text|label|placeholder|title|alttext)\s*\(') {
        return ConvertTo-SelectorFinding -Category 'copy-selector' -Disposition 'use-id'
    }
    if ($code -match "href\*=|href\^=") {
        return ConvertTo-SelectorFinding -Category 'href-selector' -Disposition 'use-id'
    }
    if ($code -match '(?i)\b(locator|waitforselector|queryselector(all)?)\s*\(\s*[$@]?["'']\s*[a-z0-9\-\[\]= ]*\.[a-z]') {
        return ConvertTo-SelectorFinding -Category 'class-selector' -Disposition 'use-id'
    }
    if ($code -match '(?i)\b(locator|waitforselector|queryselector(all)?)\s*\(\s*[$@]?["''](a|button|div|form|h[1-6]|input|li|ol|p|span|table|tbody|td|th|tr|ul)["'']') {
        return ConvertTo-SelectorFinding -Category 'tag-selector' -Disposition 'use-id'
    }
    if (Test-PositionalSelector -code $code -ext $Extension) {
        ConvertTo-SelectorFinding -Category 'positional-selector' -Disposition 'use-id'
    }
}
