. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:testSkipCategory = 'test-skips'
$script:testSkipDisposition = 'fix-the-cause'
$script:specSkip = '\b(?:it|test|describe)\.(?:skip|todo|fixme)\b|\bx(?:it|describe)\s*\('
$script:testSkip = @{
    ($script:pythonModuleExtension)     = '\bpytest\.(?:skip|xfail|importorskip)\b|\bmark\.(?:skip|skipif|xfail)\b|\bunittest\.skip|\.skipTest\s*\('
    ($script:powerShellScriptExtension) = '^\s*(?:It|Describe|Context)\b.*\s-(?:Skip|Pending)\b|\bSet-ItResult\s+-(?:Skipped|Inconclusive|Pending)\b'
    ($script:csharpSourceExtension)     = '\bSkip\s*=|\bAssert\.Skip|\[Ignore\b'
    ($script:typeScriptExtension) = $script:specSkip
    '.tsx'                        = $script:specSkip
    '.js'                         = $script:specSkip
    '.mjs'                        = $script:specSkip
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
    $mark = if ($Extension -in $script:pythonModuleExtension, $script:powerShellScriptExtension) { $script:hashCommentMark } else { $script:slashCommentMark }
    $comment = '^\s*' + [regex]::Escape($mark)
    foreach ($index in @(Get-LaunchScanLineIndex -Extension $Extension -Lines $Lines)) {
        $line = $Lines[$index]
        if ($line -match $comment) { continue }
        if ((ConvertTo-StringBlankedLine -Line $line) -match $pattern) {
            [pscustomobject]@{ Line = $index + 1; Raw = $line.Trim(); Category = $script:testSkipCategory; Disposition = $script:testSkipDisposition }
        }
    }
}
