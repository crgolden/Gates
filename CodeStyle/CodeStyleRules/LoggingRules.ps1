Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'CSharpLineRules.ps1')
. (Join-Path $PSScriptRoot 'UnitIsolationRules.ps1')

$script:loggingCallCategory = 'logging-call'
$script:consoleCallCategory = 'console-call'
$script:consoleAdapterDisposition = 'write-through-the-console-adapter'
$script:consoleObject = 'console'
$script:consoleMethods = @('log', 'info', 'debug', 'warn', 'error', 'trace', 'dir', 'table', 'group', 'groupCollapsed', 'groupEnd', 'time', 'timeEnd', 'timeLog', 'count', 'assert')
$script:pythonLoggingModule = 'logging'
$script:pythonLoggerMethods = @('debug', 'info', 'warning', 'warn', 'error', 'exception', 'critical', 'log')
$script:pythonLoggerFactory = 'getLogger'
$script:loggerWord = 'logger'
$script:powerShellLoggingCommands = @('Write-Verbose', 'Write-Debug')
$script:shellLoggingCommand = 'logger'
$script:shellCommandLeads = @('then', 'do', 'else')
$script:pythonPrintCall = 'print'
$script:pythonSystemModule = 'sys'
$script:standardStreams = @('stdout', 'stderr')
$script:pythonOriginalStreamMark = '__'
$script:nodeProcessObject = 'process'
$script:powerShellConsoleCommands = @('Write-Host', 'Write-Information')
$script:loggingFileExtensions = @($script:pythonModuleExtension, $script:astroExtension, $script:shellExtension) + $script:powerShellExtensions + $script:scriptExtensions

$script:consoleCallPattern = '(?<![\w$.])' + [regex]::Escape($script:consoleObject) + '\.' + (Join-ScanAlternative $script:consoleMethods) + '\s*\('
$script:pythonLoggingPattern = '^\s*(?:import\s+' + $script:pythonLoggingModule + '\b|from\s+' + $script:pythonLoggingModule + '\s+import\b)|(?<![\w.])' + $script:pythonLoggingModule + '\.\w+\s*\(|\b\w*' + $script:loggerWord + '\.' + (Join-ScanAlternative $script:pythonLoggerMethods) + '\s*\(|\b' + $script:pythonLoggerFactory + '\s*\('
$script:powerShellLoggingPattern = '(?<![\w-])' + (Join-ScanAlternative $script:powerShellLoggingCommands) + '\b'
$script:shellLoggingPattern = '(?:^|[;&|(]|\b' + (Join-ScanAlternative $script:shellCommandLeads) + '\s)\s*' + [regex]::Escape($script:shellLoggingCommand) + '\b'
$script:streamNamePattern = (Join-ScanAlternative $script:standardStreams) + '\b'
$script:pythonStreamPattern = '(?:' + $script:pythonOriginalStreamMark + ')?' + (Join-ScanAlternative $script:standardStreams) + '(?:' + $script:pythonOriginalStreamMark + ')?\b'
$script:pythonConsoleWritePattern = '(?<![\w.])' + $script:pythonPrintCall + '\s*\(|(?<![\w.])' + $script:pythonSystemModule + '\.' + $script:pythonStreamPattern +
    '|^\s*from\s+' + $script:pythonSystemModule + '\s+import\b.*\b' + $script:pythonStreamPattern
$script:scriptConsoleWritePattern = '(?<![\w$.])' + $script:nodeProcessObject + '\.' + $script:streamNamePattern
$script:powerShellConsoleWritePattern = '(?<![\w-])' + (Join-ScanAlternative $script:powerShellConsoleCommands) + '\b'

$script:recordedLoggingKey = 'RecordedLogging'
$script:recordedLoggingDocKey = 'Doc'
$script:recordedLoggingFilesKey = 'Files'
$script:recordedLoggingRefusal = 'Every RecordedLogging entry of {0} names its Doc and its Files.'
$script:recordedLoggingMention = '`{0}`'

function ConvertTo-RecordedLogging([Collections.IDictionary]$Settings) {
    foreach ($record in @($Settings[$script:recordedLoggingKey] | Where-Object { $null -ne $_ })) {
        if ($record -isnot [Collections.IDictionary] -or -not $record[$script:recordedLoggingDocKey] -or -not $record[$script:recordedLoggingFilesKey]) {
            throw ($script:recordedLoggingRefusal -f $script:codeStyleSettingsFile)
        }
        [pscustomobject]@{
            Doc   = [string]$record[$script:recordedLoggingDocKey]
            Files = [string[]]@($record[$script:recordedLoggingFilesKey])
        }
    }
}

function Test-RecordedInDoc([string]$Text, [string]$File) {
    $Text.Contains(($script:recordedLoggingMention -f $File), [StringComparison]::Ordinal)
}

function ConvertTo-LoggingFinding([int]$Line, [string]$Raw, [string]$Category, [string]$Disposition = $script:removeAdHocLoggingDisposition) {
    [pscustomobject]@{ Line = $Line; Raw = $Raw.Trim(); Category = $Category; Disposition = $Disposition }
}

function Test-ConsoleAdapterFile([string]$Extension, [string]$Name, [string]$RelPath) {
    if ($Extension -eq $script:shellExtension) { return $true }
    if ($Extension -eq $script:pythonModuleExtension) { return Test-PythonAdapterFile -Name $Name }
    if ($script:powerShellExtensions -contains $Extension) { return Test-PowerShellAdapterFile -Name $Name -RelPath $RelPath }
    if ($script:scriptExtensions -contains $Extension) { return Test-TypeScriptAdapterFile -Name $Name }
    $false
}

function Get-ConsoleWritePattern([string]$Extension) {
    if ($Extension -eq $script:pythonModuleExtension) { return $script:pythonConsoleWritePattern }
    if ($script:powerShellExtensions -contains $Extension) { return $script:powerShellConsoleWritePattern }
    if ($script:scriptExtensions -contains $Extension) { return $script:scriptConsoleWritePattern }
}

function Get-LoggingPattern([string]$Extension) {
    if ($Extension -eq $script:pythonModuleExtension) { return $script:pythonLoggingPattern }
    if ($script:powerShellExtensions -contains $Extension) { return $script:powerShellLoggingPattern }
    if ($Extension -eq $script:shellExtension) { return $script:shellLoggingPattern }
}

function Test-LoggingMatch([string]$Code, [string]$Pattern, [bool]$Caseless) {
    if (-not $Pattern) { return $false }
    if ($Caseless) { return $Code -match $Pattern }
    $Code -cmatch $Pattern
}

function Get-ScriptLoggingFinding([string[]]$Lines, [string]$Writes) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $code = ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $Lines[$i])
        if ($code -cmatch $script:consoleCallPattern) { ConvertTo-LoggingFinding -Line ($i + $script:firstLineNumber) -Raw $Lines[$i] -Category $script:consoleCallCategory; continue }
        if (Test-LoggingMatch -Code $code -Pattern $Writes -Caseless $false) { ConvertTo-LoggingFinding -Line ($i + $script:firstLineNumber) -Raw $Lines[$i] -Category $script:consoleWriteCategory -Disposition $script:consoleAdapterDisposition }
    }
}

function Get-HashLoggingFinding([string[]]$Lines, [string]$Extension, [string]$Logging, [string]$Writes) {
    $caseless = $script:powerShellExtensions -contains $Extension
    foreach ($i in @(Get-LaunchScanLineIndex -Extension $Extension -Lines $Lines)) {
        $code = ConvertTo-QuoteBlankedCodeLine -Line $Lines[$i] -CommentMark $script:hashCommentMark
        if (Test-LoggingMatch -Code $code -Pattern $Logging -Caseless $caseless) { ConvertTo-LoggingFinding -Line ($i + $script:firstLineNumber) -Raw $Lines[$i] -Category $script:loggingCallCategory; continue }
        if (Test-LoggingMatch -Code $code -Pattern $Writes -Caseless $caseless) { ConvertTo-LoggingFinding -Line ($i + $script:firstLineNumber) -Raw $Lines[$i] -Category $script:consoleWriteCategory -Disposition $script:consoleAdapterDisposition }
    }
}

function Get-LoggingKeyword([string]$Extension) {
    if ($Extension -eq $script:pythonModuleExtension) { return @($script:pythonLoggingModule, $script:pythonLoggerFactory, $script:loggerWord, $script:pythonPrintCall, $script:pythonSystemModule) }
    if ($script:powerShellExtensions -contains $Extension) { return $script:powerShellLoggingCommands + $script:powerShellConsoleCommands }
    if ($Extension -eq $script:shellExtension) { return @($script:shellLoggingCommand) }
    if ($script:scriptExtensions -contains $Extension) { return @($script:consoleObject, $script:nodeProcessObject) }
}

function Test-LoggingKeyword([string[]]$Lines, [string]$Extension) {
    $keywords = @(Get-LoggingKeyword -Extension $Extension)
    if (-not $keywords.Count) { return $true }
    Test-TextHoldsKeyword -Lines $Lines -Keywords $keywords
}

function Get-LoggingFinding([string[]]$Lines, [string]$Extension, [bool]$Adapter = $false) {
    if (-not (Test-LoggingKeyword -Lines $Lines -Extension $Extension)) { return }
    $writes = if ($Adapter) { $null } else { Get-ConsoleWritePattern -Extension $Extension }
    if ($script:scriptExtensions -contains $Extension) { return Get-ScriptLoggingFinding -Lines $Lines -Writes $writes }
    $logging = Get-LoggingPattern -Extension $Extension
    if (-not $logging) { return }
    Get-HashLoggingFinding -Lines $Lines -Extension $Extension -Logging $logging -Writes $writes
}
