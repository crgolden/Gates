Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:testSkipCategory = 'test-skips'
$script:testSkipDisposition = 'fix-the-cause'
$script:lineStartIndent = '^\s*'
$script:specSkip = '\b(?:it|test|describe)\.(?:skip|todo|fixme)\b|\bx(?:it|describe)\s*\('
$script:testSkip = @{
    ($script:pythonModuleExtension)     = '\bpytest\.(?:skip|xfail|importorskip)\b|\bmark\.(?:skip|skipif|xfail)\b|\bunittest\.skip|\.skipTest\s*\('
    ($script:powerShellScriptExtension) = '^\s*(?:It|Describe|Context)\b.*\s-(?:Skip|Pending)\b|\bSet-ItResult\s+-(?:Skipped|Inconclusive|Pending)\b'
    ($script:csharpSourceExtension)     = '\bSkip\s*=|\bAssert\.Skip|\[Ignore\b'
}
foreach ($extension in $script:scriptExtensions) { $script:testSkip[$extension] = $script:specSkip }
$script:testSkip[$script:powerShellModuleExtension] = $script:testSkip[$script:powerShellScriptExtension]

function Test-TestSkipExtension([string]$Extension) {
    $script:testSkip.ContainsKey($Extension)
}

function ConvertTo-StringBlankedLine([string]$Line) {
    $Line -replace '"(?:[^"\\]|\\.)*"', '""' -replace "'(?:[^']|'')*'", "''"
}

function Get-TestSkipLine([string]$Extension, [string[]]$Lines) {
    $pattern = $script:testSkip[$Extension]
    if (-not $pattern) { return }
    $mark = if ($script:hashCommentExtensions -contains $Extension) { $script:hashCommentMark } else { $script:slashCommentMark }
    $comment = $script:lineStartIndent + [regex]::Escape($mark)
    foreach ($index in @(Get-LaunchScanLineIndex -Extension $Extension -Lines $Lines)) {
        $line = $Lines[$index]
        if ($line -match $comment) { continue }
        if ((ConvertTo-StringBlankedLine -Line $line) -match $pattern) {
            [pscustomobject]@{ Line = $index + $script:firstLineNumber; Raw = $line.Trim(); Category = $script:testSkipCategory; Disposition = $script:testSkipDisposition }
        }
    }
}
