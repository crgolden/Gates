. (Join-Path $PSScriptRoot 'LineText.ps1')

function ConvertTo-TimeoutFinding([string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Category = $Category; Disposition = $Disposition }
}

function Get-TimeoutFinding([string]$Area, [string]$Raw, [string]$Extension) {
    if ($Area -eq 'prod') { return }
    $isCSharp = $Extension -eq '.cs'
    $code = if ($isCSharp) { ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Raw) }
            else { ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Raw) }
    if ($code.Trim() -eq '') { return }
    if ($Area -eq 'test-config') { return Get-ConfigTimeoutFinding -code $code }
    if ($isCSharp) { return Get-CSharpTimeoutFinding -code $code }
    Get-TypeScriptTimeoutFinding -code $code
}

function Get-ConfigTimeoutFinding([string]$code) {
    if ($code -match '\b(actionTimeout|navigationTimeout|testTimeout|hookTimeout|teardownTimeout)\s*:' -or
        $code -match '\bexpect\s*:\s*\{[^}]*\btimeout\s*:') {
        ConvertTo-TimeoutFinding -Category 'raised-default-timeout' -Disposition 'remove-timeout'
    }
}

function Get-CSharpTimeoutFinding([string]$code) {
    if ($code -match '\bSetDefault(Navigation)?Timeout\s*\(') { return ConvertTo-TimeoutFinding -Category 'raised-default-timeout' -Disposition 'remove-timeout' }
    if ($code -match '\b(WaitForTimeoutAsync|Thread\.Sleep)\s*\(' -or
        ($code -match '\bTask\.Delay\s*\(' -and $code -notmatch 'timeProvider')) {
        return ConvertTo-TimeoutFinding -Category 'wall-clock-sleep' -Disposition 'await-the-condition'
    }
    if ($code -match '\bTimeSpan\??\s+\w*timeout\w*\s*(=|,|\))') { return ConvertTo-TimeoutFinding -Category 'timeout-parameter' -Disposition 'remove-timeout' }
    if ($code -match '(?<!\w)Timeout\s*=(?![=>])' -or
        $code -match '(?<!\?\s*)(?<![\w.])timeout\s*:(?!:)' -or
        $code -match '\bnew\s+CancellationTokenSource\s*\(\s*[^)\s]' -or
        $code -match '\.CancelAfter\s*\(' -or
        $code -match '\.WaitAsync\s*\(\s*(TimeSpan\b|[\w.]*timeout)') {
        return ConvertTo-TimeoutFinding -Category 'per-call-timeout' -Disposition 'remove-timeout'
    }
}

function Get-TypeScriptTimeoutFinding([string]$code) {
    if ($code -match '\bsetDefault(Navigation)?Timeout\s*\(' -or
        $code -match '\b(test|it|describe)\.(setTimeout|slow)\s*\(' -or
        $code -match '\bvi\.setConfig\s*\(.*timeout') {
        return ConvertTo-TimeoutFinding -Category 'raised-default-timeout' -Disposition 'remove-timeout'
    }
    if ($code -match '\bwaitForTimeout\s*\(' -or $code -match '\bnew\s+Promise\b.*\bsetTimeout\s*\(') {
        return ConvertTo-TimeoutFinding -Category 'wall-clock-sleep' -Disposition 'await-the-condition'
    }
    if ($code -match '\b\w*timeout\w*\s*\??\s*:\s*number\b') { return ConvertTo-TimeoutFinding -Category 'timeout-parameter' -Disposition 'remove-timeout' }
    if ($code -match '(?<![\w.])(timeout|actionTimeout|navigationTimeout|testTimeout|hookTimeout)\s*:(?!:)') {
        return ConvertTo-TimeoutFinding -Category 'per-call-timeout' -Disposition 'remove-timeout'
    }
}
