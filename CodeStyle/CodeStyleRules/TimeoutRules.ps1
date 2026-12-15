Set-StrictMode -Version Latest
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
$script:configTimeoutKeyPattern = '\b' + (Join-TimeoutAlternative $script:configTimeoutKeys) + '\s*:'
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

$script:pythonSleepCalls = @('time.sleep', 'asyncio.sleep', 'trio.sleep')
$script:pythonTimeoutMarker = 'pytest.mark.timeout'
$script:powerShellSleepCommand = 'Start-Sleep'
$script:powerShellSleepAlias = 'sleep'
$script:powerShellSleepCommands = @($script:powerShellSleepCommand, $script:powerShellSleepAlias)
$script:powerShellThreadSleep = 'Threading.Thread]::Sleep'
$script:powerShellTimeoutParameters = @('Timeout', 'TimeoutSec', 'TimeoutSeconds', 'OperationTimeoutSec')
$script:waitForExitCall = 'WaitForExit'
$script:shellSleepCommand = 'sleep'
$script:shellTimeoutCommand = 'timeout'
$script:shellTimeoutOptions = @('--max-time', '--connect-timeout', '--timeout')
$script:shellCommandStarts = @('then', 'do', 'else')
$script:shellReadCommand = 'read'
$script:shellReadTimeoutOption = '-t'
$script:yamlRunKey = 'run:'
$script:sqlSleepCalls = @('pg_sleep', 'pg_sleep_for', 'pg_sleep_until')
$script:sqlWaitWords = @('WAITFOR', 'DELAY')
$script:sqlSetWord = 'SET'
$script:sqlLocalWord = 'LOCAL'
$script:sqlLineCommentMark = '--'
$script:sqlTimeoutSettings = @('statement_timeout', 'lock_timeout', 'idle_in_transaction_session_timeout')
$script:timeoutFileExtensions = @($script:pythonModuleExtension, $script:shellExtension, $script:sqlExtension, $script:yamlExtension, $script:yamlLongExtension) + $script:powerShellExtensions

$script:commandStartPattern = '(?:^\s*|[;&|]\s*|\b' + (Join-TimeoutAlternative $script:shellCommandStarts) + '\s+)'
$script:shellSleepCall = [regex]::Escape($script:shellSleepCommand) + '\s+[\d$"'']'
$script:powerShellSleepCall = (Join-TimeoutAlternative $script:powerShellSleepCommands) + '\b(?!-|\s*=)'
$script:pythonSleepPattern = '\b' + (Join-TimeoutAlternative $script:pythonSleepCalls) + '\b'
$script:pythonTimeoutPattern = '\b' + [regex]::Escape($script:pythonTimeoutMarker) + '\b'
$script:pythonTimeoutArgumentPattern = '(?<![\w.])' + $script:timeoutWord + '\s*=(?!=)'
$script:powerShellSleepPattern = '(?:^\s*|[;{(|=]\s*)' + $script:powerShellSleepCall + '|' + [regex]::Escape($script:powerShellThreadSleep) + '\s*\('
$script:powerShellTimeoutPattern = '\s-' + (Join-TimeoutAlternative $script:powerShellTimeoutParameters) + '\b|\.' + [regex]::Escape($script:waitForExitCall) + '\s*\(\s*[^)\s]'
$script:shellSleepPattern = $script:commandStartPattern + $script:shellSleepCall
$script:shellTimeoutPattern = $script:commandStartPattern + [regex]::Escape($script:shellTimeoutCommand) + '\s+\d|\s' + (Join-TimeoutAlternative $script:shellTimeoutOptions) + '\b|' + $script:commandStartPattern + [regex]::Escape($script:shellReadCommand) + '\b.*\s' + [regex]::Escape($script:shellReadTimeoutOption) + '\s'
$script:yamlSleepPattern = '(?:^\s*(?:-\s+)?(?:' + [regex]::Escape($script:yamlRunKey) + '\s*)?|[;&|]\s*|\b' + (Join-TimeoutAlternative $script:shellCommandStarts) + '\s+)' + '(?:' + $script:shellSleepCall + '|(?i:' + $script:powerShellSleepCall + '))'
$script:sqlSleepPattern = '\b' + (Join-TimeoutAlternative $script:sqlSleepCalls) + '\s*\(|\b' + ((@($script:sqlWaitWords | ForEach-Object { [regex]::Escape($_) })) -join '\s+') + '\b'
$script:sqlTimeoutPattern = '\b' + [regex]::Escape($script:sqlSetWord) + '\s+(?:' + [regex]::Escape($script:sqlLocalWord) + '\s+)?' + (Join-TimeoutAlternative $script:sqlTimeoutSettings) + '\b'

function ConvertTo-TimeoutFinding([string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Category = $Category; Disposition = $Disposition }
}

function Get-SleepFinding {
    ConvertTo-TimeoutFinding -Category $script:wallClockSleepCategory -Disposition $script:awaitConditionDisposition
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
    if ($code -match $script:configTimeoutKeyPattern -or $code -match $script:expectTimeoutPattern) {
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

function Get-TimeoutCodeLine([string]$Line, [string]$Extension) {
    $mark = if ($Extension -eq $script:sqlExtension) { $script:sqlLineCommentMark } else { $script:hashCommentMark }
    ConvertTo-QuoteBlankedCodeLine -Line $Line -CommentMark $mark
}

$script:sleepWord = 'sleep'
$script:pythonTimeoutKeywords = @($script:sleepWord, $script:timeoutKey)
$script:powerShellTimeoutKeywords = @($script:sleepWord, $script:timeoutKey, $script:waitForExitCall)
$script:shellTimeoutKeywords = @($script:sleepWord, $script:shellTimeoutCommand, $script:shellReadCommand) + $script:shellTimeoutOptions
$script:sqlTimeoutKeywords = @($script:sleepWord, $script:timeoutKey) + $script:sqlWaitWords
$script:yamlTimeoutKeywords = @($script:sleepWord)

function ConvertTo-TimeoutFilePattern([string]$Sleep, [string]$Timeout, [Text.RegularExpressions.RegexOptions]$Options, [string]$Argument, [string[]]$Keywords) {
    [pscustomobject]@{ Sleep = $Sleep; Timeout = $Timeout; Options = $Options; Argument = $Argument; Keywords = $Keywords }
}

function Get-TimeoutFilePattern([string]$Extension) {
    $exact, $caseless = [Text.RegularExpressions.RegexOptions]::None, [Text.RegularExpressions.RegexOptions]::IgnoreCase
    if ($Extension -eq $script:pythonModuleExtension) { return ConvertTo-TimeoutFilePattern -Sleep $script:pythonSleepPattern -Timeout $script:pythonTimeoutPattern -Options $exact -Argument $script:pythonTimeoutArgumentPattern -Keywords $script:pythonTimeoutKeywords }
    if ($script:powerShellExtensions -contains $Extension) { return ConvertTo-TimeoutFilePattern -Sleep $script:powerShellSleepPattern -Timeout $script:powerShellTimeoutPattern -Options $caseless -Keywords $script:powerShellTimeoutKeywords }
    if ($Extension -eq $script:shellExtension) { return ConvertTo-TimeoutFilePattern -Sleep $script:shellSleepPattern -Timeout $script:shellTimeoutPattern -Options $exact -Keywords $script:shellTimeoutKeywords }
    if ($Extension -eq $script:sqlExtension) { return ConvertTo-TimeoutFilePattern -Sleep $script:sqlSleepPattern -Timeout $script:sqlTimeoutPattern -Options $caseless -Keywords $script:sqlTimeoutKeywords }
    if ($Extension -eq $script:yamlExtension -or $Extension -eq $script:yamlLongExtension) { return ConvertTo-TimeoutFilePattern -Sleep $script:yamlSleepPattern -Timeout $null -Options $exact -Keywords $script:yamlTimeoutKeywords }
}

function Test-BracketedMatch([string]$Code, [string]$Pattern, [int]$Depth) {
    foreach ($match in [regex]::Matches($Code, $Pattern)) {
        if ($Depth + (Get-BracketBalance -Code $Code.Remove($match.Index)) -gt $script:balancedDepth) { return $true }
    }
    $false
}

function Test-PerCallTimeout($Patterns, [string]$Code, [int]$Depth) {
    if ($Patterns.Timeout -and [regex]::IsMatch($Code, $Patterns.Timeout, $Patterns.Options)) { return $true }
    [bool]$Patterns.Argument -and (Test-BracketedMatch -Code $Code -Pattern $Patterns.Argument -Depth $Depth)
}

function Get-TimeoutLineFinding($Patterns, [string]$Code, [int]$Depth) {
    if ([regex]::IsMatch($Code, $Patterns.Sleep, $Patterns.Options)) { return Get-SleepFinding }
    if (Test-PerCallTimeout -Patterns $Patterns -Code $Code -Depth $Depth) {
        ConvertTo-TimeoutFinding -Category $script:perCallTimeoutCategory -Disposition $script:removeTimeoutDisposition
    }
}

function Get-TimeoutFileFinding([string[]]$Lines, [string]$Extension, [string]$Area) {
    if ($Area -eq $script:scanProductionArea) { return }
    $patterns = Get-TimeoutFilePattern -Extension $Extension
    if (-not $patterns) { return }
    if (-not (Test-TextHoldsKeyword -Lines $Lines -Keywords $patterns.Keywords)) { return }
    $depth = $script:balancedDepth
    foreach ($i in @(Get-LaunchScanLineIndex -Extension $Extension -Lines $Lines)) {
        $code = Get-TimeoutCodeLine -Line $Lines[$i] -Extension $Extension
        $finding = Get-TimeoutLineFinding -Patterns $patterns -Code $code -Depth $depth
        $depth = [Math]::Max($script:balancedDepth, $depth + (Get-BracketBalance -Code $code))
        if ($finding) { [pscustomobject]@{ Line = $i + $script:firstLineNumber; Raw = $Lines[$i].Trim(); Category = $finding.Category; Disposition = $finding.Disposition } }
    }
}
