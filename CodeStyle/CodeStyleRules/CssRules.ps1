Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:styleRule = 14
$script:cssFirstLine = 1
$script:themeRule = '@theme'
$script:pluginRule = '@plugin'
$script:fontFaceRule = '@font-face'
$script:keyframesRule = '@keyframes'
$script:utilityRule = '@utility'
$script:layerRule = '@layer'
$script:baseLayer = 'base'
$script:baseLayerBlock = "$script:layerRule $script:baseLayer"
$script:mediaRule = '@media'
$script:atRuleMark = '@'
$script:colorSchemeFeature = 'prefers-color-scheme'
$script:colorSchemes = @('light', 'dark')
$script:rootSelector = ':root'
$script:customPropertyMark = '--'
$script:varFunction = 'var('
$script:styleAttributeName = 'style'
$script:inlineStylesKey = 'styles'
$script:webRootFolder = 'wwwroot'
$script:libraryFolder = 'lib'
$script:authoredStatementCategory = 'authored-statement'
$script:customPropertyCategory = 'custom-property'
$script:authoredKeyframesCategory = 'authored-keyframes'
$script:authoredUtilityCategory = 'authored-utility'
$script:authoredDeclarationCategory = 'authored-declaration'
$script:styleAttributeCategory = 'style-attribute'
$script:componentInlineStylesCategory = 'component-inline-styles'
$script:styleBlockCategoryFormat = 'style-block-{0}'
$script:useUtilitiesDisposition = 'use-utilities'
$script:moveToThemeDisposition = 'move-to-theme'
$script:cssBlockGroup = 1
$script:cssNameGroup = 1
$script:cssLineSplit = "`r?`n"
$script:cssLineBreak = "`n"
$script:cssTextStart = 0
$script:cssNoQuote = [char]0
$script:cssCommentClose = '*/'
$script:cssCommentMarkWidth = 2
$script:cssCommentLastOffset = 1
$script:cssDeclarationSeparator = ':'
$script:cssDeclarationParts = 2
$script:cssWhitespaceRun = '\s+'
$script:cssSelectorSpacing = ' '
$script:cssLastOffset = 1
$script:cssNextCharacter = 1
$script:cssNameIndex = 0
$script:cssValueIndex = 1

function Join-CssAlternative([string[]]$Words) {
    '(?:' + (@($Words | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')'
}

$script:cssTypeSelector = '^[a-z][a-z0-9-]*(?:\[[^\]]*\]|::?[a-z-]+(?:\([^().#*\[\]]*(?:\([^().#*\[\]]*\))?[^().#*\[\]]*\))?)*$'
$script:schemeMedia = '^' + [regex]::Escape($script:mediaRule) + '\s*\(\s*' + [regex]::Escape($script:colorSchemeFeature) + '\s*:\s*' + (Join-CssAlternative $script:colorSchemes) + '\s*\)$'
$script:styleAttribute = '(?<![\w\[\].:@-])' + [regex]::Escape($script:styleAttributeName) + '\s*=\s*("[^"]*\S[^"]*"|''[^'']*\S[^'']*'')'
$script:inlineStylesPattern = '^\s*' + [regex]::Escape($script:inlineStylesKey) + '\s*:\s*[\[`''"]'
$script:styleBlockPattern = '(?is)<' + [regex]::Escape($script:styleAttributeName) + '\b[^>]*>(.*?)</' + [regex]::Escape($script:styleAttributeName) + '>'
$script:themeBlockPattern = [regex]::Escape($script:themeRule) + '\b[^{]*\{([^{}]*)\}'
$script:themeNamePattern = '(' + [regex]::Escape($script:customPropertyMark) + '[\w-]+)\s*:'
$script:configurationBlockPattern = '^' + (Join-CssAlternative @($script:themeRule, $script:pluginRule, $script:fontFaceRule)) + '\b'
$script:keyframesBlockPattern = '^' + [regex]::Escape($script:keyframesRule) + '\b'
$script:utilityBlockPattern = '^' + [regex]::Escape($script:utilityRule) + '\b'
$script:vendoredStylePath = "*\$script:webRootFolder\$script:libraryFolder\*"

function Test-StyleAttribute([string]$Line) {
    $Line -match $script:styleAttribute
}

function Test-VendoredStylePath([string]$Path) {
    $Path -like $script:vendoredStylePath
}

function Get-ComponentInlineStyleFinding([string]$Raw, [string]$Area) {
    if ($Area -eq $script:scanProductionArea -and $Raw -match $script:inlineStylesPattern) {
        [pscustomobject]@{ Category = $script:componentInlineStylesCategory; Disposition = $script:useUtilitiesDisposition }
    }
}

function Get-MarkupStyleBlock([string]$Text) {
    foreach ($match in [regex]::Matches($Text, $script:styleBlockPattern)) {
        $body = $match.Groups[$script:cssBlockGroup]
        [pscustomobject]@{ Css = $body.Value; FirstLine = $script:cssFirstLine + ([regex]::Matches($Text.Substring($script:cssTextStart, $body.Index), $script:cssLineBreak)).Count }
    }
}

function Get-StyleFileFinding([string]$Extension, [string]$Text) {
    $lines = $Text -split $script:cssLineSplit
    $css = $Extension -eq $script:cssExtension
    $blocks = if ($css) { @([pscustomobject]@{ Css = $Text; FirstLine = $script:cssFirstLine }) } else { @(Get-MarkupStyleBlock -Text $Text) }
    foreach ($block in $blocks) {
        foreach ($finding in @(Get-CssRuleFourteenRow -css $block.Css -firstLine $block.FirstLine)) {
            $category = if ($css) { $finding.Category } else { $script:styleBlockCategoryFormat -f $finding.Category }
            [pscustomobject]@{ Line = $finding.Line; Category = $category; Disposition = $finding.Disposition; Raw = $lines[$finding.Line - $script:firstLineNumber] }
        }
    }
    if ($css) { return }
    for ($i = $script:firstLineIndex; $i -lt $lines.Count; $i++) {
        if (Test-StyleAttribute -Line $lines[$i]) { [pscustomobject]@{ Line = $i + $script:firstLineNumber; Category = $script:styleAttributeCategory; Disposition = $script:useUtilitiesDisposition; Raw = $lines[$i] } }
    }
}

function Split-CssSelectorList([string]$selector) {
    $parts = [Collections.Generic.List[string]]::new()
    $depth = $script:balancedDepth
    $current = [Text.StringBuilder]::new()
    foreach ($character in $selector.ToCharArray()) {
        if ($character -eq '(' -or $character -eq '[') { $depth++ }
        elseif ($character -eq ')' -or $character -eq ']') { $depth-- }
        if ($character -eq ',' -and $depth -eq $script:balancedDepth) {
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
    foreach ($block in [regex]::Matches($css, $script:themeBlockPattern)) {
        foreach ($name in [regex]::Matches($block.Groups[$script:cssBlockGroup].Value, $script:themeNamePattern)) { [void]$names.Add($name.Groups[$script:cssNameGroup].Value) }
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
    $quote = $script:cssNoQuote
    for ($k = $script:cssTextStart; $k -lt $css.Length; $k++) {
        $character = $css[$k]
        if ($character -eq $script:cssLineBreak) { $line++ }
        if ($quote -ne $script:cssNoQuote) {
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
        if ([string]::IsNullOrWhiteSpace($buffer.ToString()) -and $character -notmatch $script:cssWhitespaceRun) { $statementLine = $line }
        foreach ($finding in @(Step-CssStructure -character $character -buffer $buffer -stack $stack -themeNames $themeNames -statementLine $statementLine)) { $found.Add($finding) }
    }
    return $found
}

function Step-CssQuoted([char]$character, [char]$quote, [Text.StringBuilder]$buffer) {
    [void]$buffer.Append($character)
    if ($character -eq $quote) { return $script:cssNoQuote }
    return $quote
}

function Test-CssCommentOpen([string]$css, [int]$k) {
    $next = $k + $script:cssNextCharacter
    return $css[$k] -eq '/' -and $next -lt $css.Length -and $css[$next] -eq '*'
}

function Skip-CssComment([string]$css, [int]$k) {
    $close = $css.IndexOf($script:cssCommentClose, $k + $script:cssCommentMarkWidth)
    if ($close -lt $script:cssTextStart) { $close = $css.Length - $script:cssCommentMarkWidth }
    $end = $close + $script:cssCommentMarkWidth
    return @{ Last = $close + $script:cssCommentLastOffset; Lines = ([regex]::Matches($css.Substring($k, $end - $k), $script:cssLineBreak)).Count }
}

function Step-CssStructure([char]$character, [Text.StringBuilder]$buffer, [Collections.Generic.List[string]]$stack, $themeNames, [int]$statementLine) {
    if ($character -eq '{') {
        $stack.Add(($buffer.ToString().Trim() -replace $script:cssWhitespaceRun, $script:cssSelectorSpacing))
        [void]$buffer.Clear()
        return
    }
    if ($character -ne ';' -and $character -ne '}') {
        [void]$buffer.Append($character)
        return
    }
    Get-CssStatementFinding -statement $buffer.ToString().Trim() -at $statementLine -stack $stack -themeNames $themeNames
    [void]$buffer.Clear()
    if ($character -eq '}' -and $stack.Count) { $stack.RemoveAt($stack.Count - $script:cssLastOffset) }
}

function Get-CssStatementFinding([string]$statement, [int]$at, [Collections.Generic.List[string]]$stack, $themeNames) {
    if ([string]::IsNullOrWhiteSpace($statement)) { return }
    if (-not $stack.Count) {
        if (-not $statement.StartsWith($script:atRuleMark)) { [pscustomobject]@{ Line = $at; Category = $script:authoredStatementCategory; Disposition = $script:useUtilitiesDisposition } }
        return
    }
    if ($stack | Where-Object { $_ -match $script:configurationBlockPattern }) { return }
    $selector = $stack[$stack.Count - $script:cssLastOffset]
    if ($statement.StartsWith($script:customPropertyMark)) {
        if (-not (Test-SchemeRebinding -statement $statement -selector $selector -stack $stack -themeNames $themeNames)) {
            [pscustomobject]@{ Line = $at; Category = $script:customPropertyCategory; Disposition = $script:moveToThemeDisposition }
        }
        return
    }
    if (($stack -contains $script:baseLayerBlock) -and -not $selector.StartsWith($script:atRuleMark) -and (Test-CssTypeSelectorList -selector $selector)) { return }
    $category = if ($stack | Where-Object { $_ -match $script:keyframesBlockPattern }) { $script:authoredKeyframesCategory }
    elseif ($stack | Where-Object { $_ -match $script:utilityBlockPattern }) { $script:authoredUtilityCategory }
    else { $script:authoredDeclarationCategory }
    [pscustomobject]@{ Line = $at; Category = $category; Disposition = $script:useUtilitiesDisposition }
}

function Test-SchemeRebinding([string]$statement, [string]$selector, [Collections.Generic.List[string]]$stack, $themeNames) {
    $parts = $statement -split $script:cssDeclarationSeparator, $script:cssDeclarationParts
    $name = $parts[$script:cssNameIndex].Trim()
    $value = if ($statement.Contains($script:cssDeclarationSeparator)) { $parts[$script:cssValueIndex].Trim() }
    $inScheme = $stack | Where-Object { $_ -match $script:schemeMedia }
    return [bool]($selector -eq $script:rootSelector -and $inScheme -and $themeNames.Contains($name) -and -not ($value -and $value.StartsWith($script:varFunction)))
}
