Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:NullForgivingPattern = '[\w)\]]!(?!=)\s*[.,;)\]]'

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
    if ($Rules -notcontains $script:nullForgivingRule) { return }
    $code = ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Raw)
    if ($code -match $script:NullForgivingPattern) {
        ConvertTo-TypeScriptLineFinding -Rule $script:nullForgivingRule -Category $script:nullForgivingCategory -Disposition $script:narrowTheTypeDisposition
    }
}
