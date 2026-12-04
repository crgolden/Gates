. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:NullForgivingPattern = '[\w)\]]!(?!=)\s*[.,;)\]]'

$script:tsEmptyString = '(?:''''|""|``)'
$script:emptyStringRule = 1
$script:nullForgivingRule = 9
$script:nullForgivingCategory = 'null-forgiving'
$script:narrowTheTypeDisposition = 'narrow-the-type'
$script:nullCoalesceToEmptyCategory = 'null-coalesce-to-empty'
$script:returnsEmptyStringCategory = 'returns-empty-string'
$script:assignedEmptyStringCategory = 'assigned-empty-string'
$script:useNullDisposition = 'use-null'

function ConvertTo-TypeScriptLineFinding([int]$Rule, [string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Rule = $Rule; Category = $Category; Disposition = $Disposition }
}

function Get-TypeScriptLineFinding([string]$Raw, [int[]]$Rules) {
    if (($Rules -notcontains $script:emptyStringRule) -and ($Rules -notcontains $script:nullForgivingRule)) { return }
    $code = ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Raw)
    if ($code.Trim() -eq '') { return }

    if ($Rules -contains $script:nullForgivingRule) {
        if ($code -match $script:NullForgivingPattern) {
            ConvertTo-TypeScriptLineFinding -Rule $script:nullForgivingRule -Category $script:nullForgivingCategory -Disposition $script:narrowTheTypeDisposition
        }
    }

    if ($Rules -notcontains $script:emptyStringRule) { return }

    $empty = $script:tsEmptyString
    if ($code -match "\?\?\s*$empty") {
        ConvertTo-TypeScriptLineFinding -Rule $script:emptyStringRule -Category $script:nullCoalesceToEmptyCategory -Disposition $script:useNullDisposition
    }
    elseif ($code -match "\breturn\s+$empty\s*;?") {
        ConvertTo-TypeScriptLineFinding -Rule $script:emptyStringRule -Category $script:returnsEmptyStringCategory -Disposition $script:useNullDisposition
    }
    elseif ($code -match "=>\s*$empty\s*[;,)]?") {
        ConvertTo-TypeScriptLineFinding -Rule $script:emptyStringRule -Category $script:returnsEmptyStringCategory -Disposition $script:useNullDisposition
    }
    elseif ($code -match "(?<![=!<>])=\s*$empty\s*[;,)]") {
        ConvertTo-TypeScriptLineFinding -Rule $script:emptyStringRule -Category $script:assignedEmptyStringCategory -Disposition $script:useNullDisposition
    }
}
