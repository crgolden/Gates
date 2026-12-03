. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:NullForgivingPattern = '[\w)\]]!(?!=)\s*[.,;)\]]'

$script:tsEmptyString = '(?:''''|""|``)'

function ConvertTo-TypeScriptLineFinding([int]$Rule, [string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Rule = $Rule; Category = $Category; Disposition = $Disposition }
}

function Get-TypeScriptLineFinding([string]$Raw, [int[]]$Rules) {
    if (($Rules -notcontains 1) -and ($Rules -notcontains 9)) { return }
    $code = ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Raw)
    if ($code.Trim() -eq '') { return }

    if ($Rules -contains 9) {
        if ($code -match $script:NullForgivingPattern) {
            ConvertTo-TypeScriptLineFinding -Rule 9 -Category 'null-forgiving' -Disposition 'narrow-the-type'
        }
    }

    if ($Rules -notcontains 1) { return }

    $empty = $script:tsEmptyString
    if ($code -match "\?\?\s*$empty") {
        ConvertTo-TypeScriptLineFinding -Rule 1 -Category 'null-coalesce-to-empty' -Disposition 'use-null'
    }
    elseif ($code -match "\breturn\s+$empty\s*;?") {
        ConvertTo-TypeScriptLineFinding -Rule 1 -Category 'returns-empty-string' -Disposition 'use-null'
    }
    elseif ($code -match "=>\s*$empty\s*[;,)]?") {
        ConvertTo-TypeScriptLineFinding -Rule 1 -Category 'returns-empty-string' -Disposition 'use-null'
    }
    elseif ($code -match "(?<![=!<>])=\s*$empty\s*[;,)]") {
        ConvertTo-TypeScriptLineFinding -Rule 1 -Category 'assigned-empty-string' -Disposition 'use-null'
    }
}
