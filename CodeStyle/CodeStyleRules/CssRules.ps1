$script:cssTypeSelector = '^[a-z][a-z0-9-]*(?:\[[^\]]*\]|::?[a-z-]+(?:\([^().#*\[\]]*(?:\([^().#*\[\]]*\))?[^().#*\[\]]*\))?)*$'
$script:schemeMedia = '^@media\s*\(\s*prefers-color-scheme\s*:\s*(?:light|dark)\s*\)$'
$script:styleAttribute = '(?<![\w\[\].:@-])style\s*=\s*("[^"]*\S[^"]*"|''[^'']*\S[^'']*'')'

function Test-StyleAttribute([string]$Line) {
    $Line -match $script:styleAttribute
}

function Test-VendoredStylePath([string]$Path) {
    $Path -like '*\wwwroot\lib\*'
}

function Get-ComponentInlineStyleFinding([string]$Raw, [string]$Area) {
    if ($Area -eq 'prod' -and $Raw -match '^\s*styles\s*:\s*[\[`''"]') {
        [pscustomobject]@{ Category = 'component-inline-styles'; Disposition = 'use-utilities' }
    }
}

function Get-MarkupStyleBlock([string]$Text) {
    foreach ($match in [regex]::Matches($Text, '(?is)<style\b[^>]*>(.*?)</style>')) {
        [pscustomobject]@{ Css = $match.Groups[1].Value; FirstLine = 1 + ([regex]::Matches($Text.Substring(0, $match.Groups[1].Index), "`n")).Count }
    }
}

function Get-StyleFileFinding([string]$Extension, [string]$Text) {
    $lines = $Text -split "`r?`n"
    $css = $Extension -eq '.css'
    $blocks = if ($css) { @([pscustomobject]@{ Css = $Text; FirstLine = 1 }) } else { @(Get-MarkupStyleBlock -Text $Text) }
    foreach ($block in $blocks) {
        foreach ($finding in @(Get-CssRuleFourteenRow -css $block.Css -firstLine $block.FirstLine)) {
            $category = if ($css) { $finding.Category } else { "style-block-$($finding.Category)" }
            [pscustomobject]@{ Line = $finding.Line; Category = $category; Disposition = $finding.Disposition; Raw = $lines[$finding.Line - 1] }
        }
    }
    if ($css) { return }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if (Test-StyleAttribute -Line $lines[$i]) { [pscustomobject]@{ Line = $i + 1; Category = 'style-attribute'; Disposition = 'use-utilities'; Raw = $lines[$i] } }
    }
}

function Split-CssSelectorList([string]$selector) {
    $parts = [Collections.Generic.List[string]]::new()
    $depth = 0
    $current = [Text.StringBuilder]::new()
    foreach ($character in $selector.ToCharArray()) {
        if ($character -eq '(' -or $character -eq '[') { $depth++ }
        elseif ($character -eq ')' -or $character -eq ']') { $depth-- }
        if ($character -eq ',' -and $depth -eq 0) {
            $parts.Add($current.ToString().Trim())
            [void]$current.Clear()
            continue
        }
        [void]$current.Append($character)
    }
    $parts.Add($current.ToString().Trim())
    return $parts
}

function Test-CssTypeSelectorList([string]$selector) {
    foreach ($part in (Split-CssSelectorList -selector $selector)) {
        if ($part -notmatch $script:cssTypeSelector) { return $false }
    }
    return $true
}

function Get-CssThemeNameSet([string]$css) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($block in [regex]::Matches($css, '@theme\b[^{]*\{([^{}]*)\}')) {
        foreach ($name in [regex]::Matches($block.Groups[1].Value, '(--[\w-]+)\s*:')) { [void]$names.Add($name.Groups[1].Value) }
    }
    return , $names
}

function Get-CssRuleFourteenRow([string]$css, [int]$firstLine) {
    $found = [Collections.Generic.List[object]]::new()
    $themeNames = Get-CssThemeNameSet -css $css
    $stack = [Collections.Generic.List[string]]::new()
    $buffer = [Text.StringBuilder]::new()
    $line = $firstLine
    $statementLine = $firstLine
    $quote = [char]0
    for ($k = 0; $k -lt $css.Length; $k++) {
        $character = $css[$k]
        if ($character -eq "`n") { $line++ }
        if ($quote -ne [char]0) {
            $quote = Step-CssQuoted -character $character -quote $quote -buffer $buffer
            continue
        }
        if (Test-CssCommentOpen -css $css -k $k) {
            $skip = Skip-CssComment -css $css -k $k
            $line += $skip.Lines
            $k = $skip.Last
            continue
        }
        if ($character -eq '"' -or $character -eq "'") { $quote = $character }
        if ($buffer.ToString().Trim() -eq '' -and $character -notmatch '\s') { $statementLine = $line }
        foreach ($finding in @(Step-CssStructure -character $character -buffer $buffer -stack $stack -themeNames $themeNames -statementLine $statementLine)) { $found.Add($finding) }
    }
    return $found
}

function Step-CssQuoted([char]$character, [char]$quote, [Text.StringBuilder]$buffer) {
    [void]$buffer.Append($character)
    if ($character -eq $quote) { return [char]0 }
    return $quote
}

function Test-CssCommentOpen([string]$css, [int]$k) {
    return $css[$k] -eq '/' -and $k + 1 -lt $css.Length -and $css[$k + 1] -eq '*'
}

function Skip-CssComment([string]$css, [int]$k) {
    $close = $css.IndexOf('*/', $k + 2)
    if ($close -lt 0) { $close = $css.Length - 2 }
    return @{ Last = $close + 1; Lines = ([regex]::Matches($css.Substring($k, $close + 2 - $k), "`n")).Count }
}

function Step-CssStructure([char]$character, [Text.StringBuilder]$buffer, [Collections.Generic.List[string]]$stack, $themeNames, [int]$statementLine) {
    if ($character -eq '{') {
        $stack.Add(($buffer.ToString().Trim() -replace '\s+', ' '))
        [void]$buffer.Clear()
        return
    }
    if ($character -ne ';' -and $character -ne '}') {
        [void]$buffer.Append($character)
        return
    }
    Get-CssStatementFinding -statement $buffer.ToString().Trim() -at $statementLine -stack $stack -themeNames $themeNames
    [void]$buffer.Clear()
    if ($character -eq '}' -and $stack.Count -gt 0) { $stack.RemoveAt($stack.Count - 1) }
}

function Get-CssStatementFinding([string]$statement, [int]$at, [Collections.Generic.List[string]]$stack, $themeNames) {
    if ($statement -eq '') { return }
    if ($stack.Count -eq 0) {
        if (-not $statement.StartsWith('@')) { [pscustomobject]@{ Line = $at; Category = 'authored-statement'; Disposition = 'use-utilities' } }
        return
    }
    if ($stack | Where-Object { $_ -match '^@(?:theme|plugin|font-face)\b' }) { return }
    $selector = $stack[$stack.Count - 1]
    if ($statement.StartsWith('--')) {
        if (-not (Test-SchemeRebinding -statement $statement -selector $selector -stack $stack -themeNames $themeNames)) {
            [pscustomobject]@{ Line = $at; Category = 'custom-property'; Disposition = 'move-to-theme' }
        }
        return
    }
    if (($stack -contains '@layer base') -and -not $selector.StartsWith('@') -and (Test-CssTypeSelectorList -selector $selector)) { return }
    $category = if ($stack | Where-Object { $_ -match '^@keyframes\b' }) { 'authored-keyframes' }
    elseif ($stack | Where-Object { $_ -match '^@utility\b' }) { 'authored-utility' }
    else { 'authored-declaration' }
    [pscustomobject]@{ Line = $at; Category = $category; Disposition = 'use-utilities' }
}

function Test-SchemeRebinding([string]$statement, [string]$selector, [Collections.Generic.List[string]]$stack, $themeNames) {
    $name = ($statement -split ':', 2)[0].Trim()
    $value = if ($statement.Contains(':')) { ($statement -split ':', 2)[1].Trim() } else { '' }
    $inScheme = $stack | Where-Object { $_ -match $script:schemeMedia }
    return [bool]($selector -eq ':root' -and $inScheme -and $themeNames.Contains($name) -and -not $value.StartsWith('var('))
}
