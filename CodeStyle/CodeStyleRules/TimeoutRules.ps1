. (Join-Path $PSScriptRoot 'LineText.ps1')
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:timeoutRule = 17
$script:raisedDefaultCategory = 'raised-default-timeout'
$script:wallClockSleepCategory = 'wall-clock-sleep'
$script:timeoutParameterCategory = 'timeout-parameter'
$script:perCallTimeoutCategory = 'per-call-timeout'
$script:removeTimeoutDisposition = 'remove-timeout'
$script:awaitConditionDisposition = 'await-the-condition'

$script:timeoutKey = 'timeout'
$script:expectKey = 'expect'
$script:callTimeoutKeys = @('actionTimeout', 'navigationTimeout', 'testTimeout', 'hookTimeout')
$script:teardownTimeoutKey = 'teardownTimeout'
$script:configTimeoutKeys = $script:callTimeoutKeys + $script:teardownTimeoutKey
$script:perCallTimeoutKeys = @($script:timeoutKey) + $script:callTimeoutKeys
$script:defaultTimeoutSetters = @('setDefaultTimeout', 'setDefaultNavigationTimeout')
$script:csharpSleepCalls = @('WaitForTimeoutAsync', 'Thread.Sleep')
$script:taskDelayCall = 'Task.Delay'
$script:timeProviderWord = 'timeProvider'
$script:timeSpanType = 'TimeSpan'
$script:cancellationSourceType = 'CancellationTokenSource'
$script:cancelAfterCall = 'CancelAfter'
$script:waitAsyncCall = 'WaitAsync'
$script:testFunctions = @('test', 'it', 'describe')
$script:testTimeoutSetters = @('setTimeout', 'slow')
$script:viSetConfigCall = 'vi.setConfig'
$script:waitForTimeoutCall = 'waitForTimeout'
$script:promiseType = 'Promise'
$script:setTimeoutCall = 'setTimeout'
$script:numberType = 'number'

function Join-TimeoutAlternative([string[]]$Words) {
    '(?:' + (@($Words | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')'
}

$script:timeoutWord = [regex]::Escape($script:timeoutKey)
$script:configKeyPattern = '\b' + (Join-TimeoutAlternative $script:configTimeoutKeys) + '\s*:'
$script:expectTimeoutPattern = '\b' + [regex]::Escape($script:expectKey) + '\s*:\s*\{[^}]*\b' + $script:timeoutWord + '\s*:'
$script:defaultSetterPattern = '\b' + (Join-TimeoutAlternative $script:defaultTimeoutSetters) + '\s*\('
$script:csharpSleepPattern = '\b' + (Join-TimeoutAlternative $script:csharpSleepCalls) + '\s*\('
$script:taskDelayPattern = '\b' + [regex]::Escape($script:taskDelayCall) + '\s*\('
$script:timeProviderPattern = [regex]::Escape($script:timeProviderWord)
$script:timeSpanParameterPattern = '\b' + [regex]::Escape($script:timeSpanType) + '\??\s+\w*' + $script:timeoutWord + '\w*\s*(?:=|,|\))'
$script:timeoutAssignmentPattern = '(?<!\w)' + $script:timeoutWord + '\s*=(?![=>])'
$script:csharpTimeoutKeyPattern = '(?<!\?\s*)(?<![\w.])' + $script:timeoutWord + '\s*:(?!:)'
$script:delayedSourcePattern = '\b' + [regex]::Escape($script:newKeyword) + '\s+' + [regex]::Escape($script:cancellationSourceType) + '\s*\(\s*[^)\s]'
$script:cancelAfterPattern = '\.' + [regex]::Escape($script:cancelAfterCall) + '\s*\('
$script:waitAsyncPattern = '\.' + [regex]::Escape($script:waitAsyncCall) + '\s*\(\s*(?:' + [regex]::Escape($script:timeSpanType) + '\b|[\w.]*' + $script:timeoutWord + ')'
$script:testTimeoutSetterPattern = '\b' + (Join-TimeoutAlternative $script:testFunctions) + '\.' + (Join-TimeoutAlternative $script:testTimeoutSetters) + '\s*\('
$script:viSetConfigPattern = '\b' + [regex]::Escape($script:viSetConfigCall) + '\s*\(.*' + $script:timeoutWord
$script:waitForTimeoutPattern = '\b' + [regex]::Escape($script:waitForTimeoutCall) + '\s*\('
$script:promiseSleepPattern = '\b' + [regex]::Escape($script:newKeyword) + '\s+' + [regex]::Escape($script:promiseType) + '\b.*\b' + [regex]::Escape($script:setTimeoutCall) + '\s*\('
$script:numberParameterPattern = '\b\w*' + $script:timeoutWord + '\w*\s*\??\s*:\s*' + [regex]::Escape($script:numberType) + '\b'
$script:perCallKeyPattern = '(?<![\w.])' + (Join-TimeoutAlternative $script:perCallTimeoutKeys) + '\s*:(?!:)'

function ConvertTo-TimeoutFinding([string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Category = $Category; Disposition = $Disposition }
}

function Get-TimeoutFinding([string]$Area, [string]$Raw, [string]$Extension) {
    if ($Area -eq $script:scanProductionArea) { return }
    $isCSharp = $Extension -eq $script:csharpSourceExtension
    $code = if ($isCSharp) { ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Raw) }
            else { ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Raw) }
    if ([string]::IsNullOrWhiteSpace($code)) { return }
    if ($Area -eq $script:scanConfigArea) { return Get-ConfigTimeoutFinding -code $code }
    if ($isCSharp) { return Get-CSharpTimeoutFinding -code $code }
    Get-TypeScriptTimeoutFinding -code $code
}

function Get-ConfigTimeoutFinding([string]$code) {
    if ($code -match $script:configKeyPattern -or $code -match $script:expectTimeoutPattern) {
        ConvertTo-TimeoutFinding -Category $script:raisedDefaultCategory -Disposition $script:removeTimeoutDisposition
    }
}

function Get-CSharpTimeoutFinding([string]$code) {
    if ($code -match $script:defaultSetterPattern) { return ConvertTo-TimeoutFinding -Category $script:raisedDefaultCategory -Disposition $script:removeTimeoutDisposition }
    if ($code -match $script:csharpSleepPattern -or ($code -match $script:taskDelayPattern -and $code -notmatch $script:timeProviderPattern)) {
        return ConvertTo-TimeoutFinding -Category $script:wallClockSleepCategory -Disposition $script:awaitConditionDisposition
    }
    if ($code -match $script:timeSpanParameterPattern) { return ConvertTo-TimeoutFinding -Category $script:timeoutParameterCategory -Disposition $script:removeTimeoutDisposition }
    if ($code -match $script:timeoutAssignmentPattern -or
        $code -match $script:csharpTimeoutKeyPattern -or
        $code -match $script:delayedSourcePattern -or
        $code -match $script:cancelAfterPattern -or
        $code -match $script:waitAsyncPattern) {
        return ConvertTo-TimeoutFinding -Category $script:perCallTimeoutCategory -Disposition $script:removeTimeoutDisposition
    }
}

function Get-TypeScriptTimeoutFinding([string]$code) {
    if ($code -match $script:defaultSetterPattern -or
        $code -match $script:testTimeoutSetterPattern -or
        $code -match $script:viSetConfigPattern) {
        return ConvertTo-TimeoutFinding -Category $script:raisedDefaultCategory -Disposition $script:removeTimeoutDisposition
    }
    if ($code -match $script:waitForTimeoutPattern -or $code -match $script:promiseSleepPattern) {
        return ConvertTo-TimeoutFinding -Category $script:wallClockSleepCategory -Disposition $script:awaitConditionDisposition
    }
    if ($code -match $script:numberParameterPattern) { return ConvertTo-TimeoutFinding -Category $script:timeoutParameterCategory -Disposition $script:removeTimeoutDisposition }
    if ($code -match $script:perCallKeyPattern) {
        return ConvertTo-TimeoutFinding -Category $script:perCallTimeoutCategory -Disposition $script:removeTimeoutDisposition
    }
}
