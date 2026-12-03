$script:specSkip = '\b(?:it|test|describe)\.(?:skip|todo|fixme)\b|\bx(?:it|describe)\s*\('
$script:testSkip = @{
    '.py'  = '\bpytest\.(?:skip|xfail|importorskip)\b|\bmark\.(?:skip|skipif|xfail)\b|\bunittest\.skip|\.skipTest\s*\('
    '.ps1' = '^\s*(?:It|Describe|Context)\b.*\s-(?:Skip|Pending)\b|\bSet-ItResult\s+-(?:Skipped|Inconclusive|Pending)\b'
    '.cs'  = '\bSkip\s*=|\bAssert\.Skip|\[Ignore\b'
    '.ts'  = $script:specSkip
    '.tsx' = $script:specSkip
    '.js'  = $script:specSkip
    '.mjs' = $script:specSkip
}

function Test-TestSkipExtension([string]$Extension) {
    $script:testSkip.ContainsKey($Extension)
}

function ConvertTo-StringBlankedLine([string]$Line) {
    $Line -replace '"(?:[^"\\]|\\.)*"', '""' -replace "'(?:[^']|'')*'", "''"
}

function Get-TestSkipLine([string]$Extension, [string[]]$Lines) {
    $pattern = $script:testSkip[$Extension]
    if (-not $pattern) { return }
    $comment = if ($Extension -in '.py', '.ps1') { '^\s*#' } else { '^\s*//' }
    foreach ($index in @(Get-LaunchScanLineIndex -Extension $Extension -Lines $Lines)) {
        $line = $Lines[$index]
        if ($line -match $comment) { continue }
        if ((ConvertTo-StringBlankedLine -Line $line) -match $pattern) {
            [pscustomobject]@{ Line = $index + 1; Raw = $line.Trim(); Category = 'test-skips'; Disposition = 'fix-the-cause' }
        }
    }
}
