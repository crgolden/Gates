Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LoggingRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LoggingRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Local { Get-LowercaseToken }
    function Get-Found([string]$Source, [string]$Extension, [bool]$Adapter = $false) {
        @(Get-LoggingFinding -Lines ($Source -split "`n") -Extension $Extension -Adapter $Adapter)
    }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-Script { Get-First $script:scriptExtensions }
    function Get-RecordedFile { "$(Get-Local)/$(Get-Local)$script:pythonModuleExtension" }
    function Get-PowerShell { Get-First $script:powerShellExtensions }
    function Get-StreamWrite([string]$Object, [string]$Stream = (Get-First $script:standardStreams)) {
        @'
{0}.{1}.{2}({3});
'@ -f $Object, $Stream, (Get-Local), (Get-Local)
    }
    function Get-StreamBinding([string]$Object, [string]$Stream = (Get-First $script:standardStreams)) {
        @'
{0} = {1}.{2}
'@ -f (Get-Local), $Object, $Stream
    }
}

Describe 'Get-LoggingFinding: TypeScript and JavaScript' {
    It 'must-fire: a console <_> call in app code' -ForEach @($script:consoleMethods) {
        (Get-Found -Extension (Get-Script) -Source (@'
  {0}.{1}({2});
'@ -f $script:consoleObject, $_, (Get-Local))).Category | Should -Be $script:consoleCallCategory
    }
    It 'must-fire: a console call in a <_> file' -ForEach @($script:scriptExtensions) {
        (Get-Found -Extension $_ -Source ($source = (@'
{0}.{1}({2});
'@ -f $script:consoleObject, (Get-First $script:consoleMethods), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: the row asks for the logging to go' {
        (Get-Found -Extension (Get-Script) -Source (@'
{0}.{1}({2});
'@ -f $script:consoleObject, (Get-First $script:consoleMethods), (Get-Local))).Disposition | Should -Be $script:removeAdHocLoggingDisposition
    }
    It 'must-fire: a console call in an adapter too' {
        (Get-Found -Adapter $true -Extension (Get-Script) -Source ($source = (@'
{0}.{1}({2});
'@ -f $script:consoleObject, (Get-First $script:consoleMethods), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: a write to the <_> stream outside an adapter' -ForEach @($script:standardStreams) {
        (Get-Found -Extension (Get-Script) -Source (Get-StreamWrite $script:nodeProcessObject $_)).Category | Should -Be $script:consoleWriteCategory
    }
    It 'must-fire: the write asks for the console adapter' {
        (Get-Found -Extension (Get-Script) -Source (Get-StreamWrite $script:nodeProcessObject)).Disposition | Should -Be $script:consoleAdapterDisposition
    }
    It 'must-fire: the <_> stream bound to a name outside an adapter' -ForEach @($script:standardStreams) {
        (Get-Found -Extension (Get-Script) -Source ($source = (Get-StreamBinding $script:nodeProcessObject $_))).Raw | Should -Be $source.Trim()
    }
    It 'control: a write to an output stream in an adapter' {
        Get-Found -Adapter $true -Extension (Get-Script) -Source (Get-StreamWrite $script:nodeProcessObject) | Should -BeNullOrEmpty
    }
    It 'control: a process member that only starts with a stream name' {
        Get-Found -Extension (Get-Script) -Source (@'
{0} = {1}.{2}{3};
'@ -f (Get-Local), $script:nodeProcessObject, (Get-First $script:standardStreams), (Get-UppercaseToken)) | Should -BeNullOrEmpty
    }
    It 'control: a stream write on another object' {
        Get-Found -Extension (Get-Script) -Source (Get-StreamWrite (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a member named console on another object' {
        Get-Found -Extension (Get-Script) -Source (@'
{0}.{1}.{2}({3});
'@ -f (Get-Local), $script:consoleObject, (Get-First $script:consoleMethods), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a console call in a comment' {
        Get-Found -Extension (Get-Script) -Source (@'
// {0}.{1}({2});
'@ -f $script:consoleObject, (Get-First $script:consoleMethods), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a console call spelled in a string' {
        Get-Found -Extension (Get-Script) -Source (@'
const {0} = '{1}.{2}({3})';
'@ -f (Get-Local), $script:consoleObject, (Get-First $script:consoleMethods), (Get-Local)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-LoggingFinding: Python' {
    It 'must-fire: an import of the logging module' {
        (Get-Found -Extension $script:pythonModuleExtension -Source (@'
import {0}
'@ -f $script:pythonLoggingModule)).Category | Should -Be $script:loggingCallCategory
    }
    It 'must-fire: a logger <_> call' -ForEach @($script:pythonLoggerMethods) {
        (Get-Found -Extension $script:pythonModuleExtension -Source ($source = (@'
    self.{0}logger.{1}("{2}")
'@ -f (Get-Local), $_, (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: a logger factory call' {
        (Get-Found -Extension $script:pythonModuleExtension -Source ($source = (@'
{0} = {1}.{2}(__name__)
'@ -f (Get-Local), $script:pythonLoggingModule, $script:pythonLoggerFactory))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: a print outside an adapter' {
        (Get-Found -Extension $script:pythonModuleExtension -Source (@'
    {0}({1})
'@ -f $script:pythonPrintCall, (Get-Local))).Category | Should -Be $script:consoleWriteCategory
    }
    It 'must-fire: a write to a standard stream outside an adapter' {
        (Get-Found -Extension $script:pythonModuleExtension -Source ($source = (Get-StreamWrite $script:pythonSystemModule))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: a standard stream bound to a name outside an adapter' {
        (Get-Found -Extension $script:pythonModuleExtension -Source ($source = (Get-StreamBinding $script:pythonSystemModule))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: the original <_> stream outside an adapter' -ForEach @($script:standardStreams) {
        (Get-Found -Extension $script:pythonModuleExtension -Source ($source = (@'
{0}.{1}{2}{1}.{3}({4})
'@ -f $script:pythonSystemModule, $script:pythonOriginalStreamMark, $_, (Get-Local), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: the <_> stream imported by name outside an adapter' -ForEach @($script:standardStreams) {
        (Get-Found -Extension $script:pythonModuleExtension -Source ($source = (@'
from {0} import {1}, {2}
'@ -f $script:pythonSystemModule, (Get-Local), $_))).Raw | Should -Be $source.Trim()
    }
    It 'control: a system attribute that only starts with a stream name' {
        Get-Found -Extension $script:pythonModuleExtension -Source (@'
{0} = {1}.{2}_{3}
'@ -f (Get-Local), $script:pythonSystemModule, (Get-First $script:standardStreams), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: another name imported from the system module' {
        Get-Found -Extension $script:pythonModuleExtension -Source (@'
from {0} import {1}
'@ -f $script:pythonSystemModule, (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a standard stream in a raw triple-quoted string' {
        $write = Get-StreamWrite $script:pythonSystemModule
        $open = @'
{0} = r"""{1}
'@ -f (Get-Local), $write.Trim()
        Get-Found -Extension $script:pythonModuleExtension -Source (@($open, '"""') -join "`n") | Should -BeNullOrEmpty
    }
    It 'control: a print in an adapter' {
        Get-Found -Adapter $true -Extension $script:pythonModuleExtension -Source (@'
{0}({1})
'@ -f $script:pythonPrintCall, (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a name that only ends in print' {
        Get-Found -Extension $script:pythonModuleExtension -Source (@'
{0}{1}({2})
'@ -f (Get-Local), $script:pythonPrintCall, (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a print spelled in a string' {
        Get-Found -Extension $script:pythonModuleExtension -Source (@'
{0} = "{1}({2})"
'@ -f (Get-Local), $script:pythonPrintCall, (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a logging call in a comment' {
        Get-Found -Extension $script:pythonModuleExtension -Source (@'
# {0}.{1}("{2}")
'@ -f $script:pythonLoggingModule, (Get-First $script:pythonLoggerMethods), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a logging call in a triple-quoted string' {
        $call = @'
{0}.{1}("{2}")
'@ -f $script:pythonLoggingModule, (Get-First $script:pythonLoggerMethods), (Get-Local)
        Get-Found -Extension $script:pythonModuleExtension -Source (@('"""', $call, '"""') -join "`n") | Should -BeNullOrEmpty
    }
}

Describe 'Get-LoggingFinding: PowerShell' {
    It 'must-fire: the logging command <_>' -ForEach @($script:powerShellLoggingCommands) {
        (Get-Found -Extension (Get-PowerShell) -Source (@'
    {0} "{1}"
'@ -f $_, (Get-Local))).Category | Should -Be $script:loggingCallCategory
    }
    It 'must-fire: a logging command in a <_> file' -ForEach @($script:powerShellExtensions) {
        (Get-Found -Extension $_ -Source ($source = (@'
    {0} "{1}"
'@ -f (Get-First $script:powerShellLoggingCommands), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'must-fire: the console write <_> outside an adapter' -ForEach @($script:powerShellConsoleCommands) {
        (Get-Found -Extension (Get-PowerShell) -Source (@'
    {0} "{1}"
'@ -f $_, (Get-Local))).Category | Should -Be $script:consoleWriteCategory
    }
    It 'must-fire: a console write in other capitals' {
        (Get-Found -Extension (Get-PowerShell) -Source ($source = (@'
    {0} "{1}"
'@ -f (Get-First $script:powerShellConsoleCommands).ToLowerInvariant(), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'control: a console write in an adapter' {
        Get-Found -Adapter $true -Extension (Get-PowerShell) -Source (@'
    {0} "{1}"
'@ -f (Get-First $script:powerShellConsoleCommands), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: Write-Output, the return channel' {
        Get-Found -Extension $script:powerShellScriptExtension -Source (@'
    Write-Output ${0}
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a command whose name only ends in a logging command' {
        Get-Found -Extension $script:powerShellScriptExtension -Source (@'
    {0}-{1}
'@ -f (Get-UppercaseToken), (Get-First $script:powerShellLoggingCommands)) | Should -BeNullOrEmpty
    }
    It 'control: a logging command in a here-string' {
        $call = @'
{0} "{1}"
'@ -f (Get-First $script:powerShellLoggingCommands), (Get-Local)
        $open = @"
`$$(Get-Local) = @'
"@
        Get-Found -Extension $script:powerShellScriptExtension -Source (@($open, $call, "'@") -join "`n") | Should -BeNullOrEmpty
    }
}

Describe 'Get-LoggingFinding: Shell' {
    It 'must-fire: a logger call' {
        (Get-Found -Adapter $true -Extension $script:shellExtension -Source (@'
{0} "{1}"
'@ -f $script:shellLoggingCommand, (Get-Local))).Category | Should -Be $script:loggingCallCategory
    }
    It 'must-fire: a logger call after the branch keyword <_>' -ForEach @($script:shellCommandLeads) {
        (Get-Found -Adapter $true -Extension $script:shellExtension -Source ($source = (@'
if {0}; {1} {2} "{3}"; fi
'@ -f (Get-Local), $_, $script:shellLoggingCommand, (Get-Local)))).Raw | Should -Be $source.Trim()
    }
    It 'control: an echo in a script, which is the shell itself' {
        Get-Found -Adapter $true -Extension $script:shellExtension -Source (@'
echo "{0}"
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a word that only ends in logger' {
        Get-Found -Adapter $true -Extension $script:shellExtension -Source (@'
{0}{1} "{2}"
'@ -f (Get-Local), $script:shellLoggingCommand, (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a logger call in a comment' {
        Get-Found -Adapter $true -Extension $script:shellExtension -Source (@'
# {0} "{1}"
'@ -f $script:shellLoggingCommand, (Get-Local)) | Should -BeNullOrEmpty
    }
}

Describe 'Test-ConsoleAdapterFile' {
    It 'must-hold: every Shell script' {
        Test-ConsoleAdapterFile -Extension $script:shellExtension -Name "$(Get-Local)$script:shellExtension" | Should -BeTrue
    }
    It 'must-hold: a Python adapter' {
        Test-ConsoleAdapterFile -Extension $script:pythonModuleExtension -Name "$(Get-Local)$script:pythonAdapterSuffix$script:pythonModuleExtension" | Should -BeTrue
    }
    It 'must-hold: a Python bootstrap' {
        Test-ConsoleAdapterFile -Extension $script:pythonModuleExtension -Name "$script:pythonLauncherPrefix$(Get-Local)$script:pythonModuleExtension" | Should -BeTrue
    }
    It 'control: a Python module' {
        Test-ConsoleAdapterFile -Extension $script:pythonModuleExtension -Name "$(Get-Local)$script:pythonModuleExtension" | Should -BeFalse
    }
    It 'must-hold: a PowerShell adapter' {
        Test-ConsoleAdapterFile -Extension $script:powerShellScriptExtension -Name "$(Get-UppercaseToken)$script:powerShellAdapterSuffix$script:powerShellScriptExtension" | Should -BeTrue
    }
    It 'must-hold: a repo gate script' {
        Test-ConsoleAdapterFile -Extension $script:powerShellScriptExtension -Name $script:gateScriptName | Should -BeTrue
    }
    It 'control: a PowerShell module' {
        Test-ConsoleAdapterFile -Extension $script:powerShellScriptExtension -Name "$(Get-UppercaseToken)$(Get-LowercaseToken)$script:powerShellScriptExtension" | Should -BeFalse
    }
    It 'must-hold: a script adapter' {
        $extension = Get-Script
        Test-ConsoleAdapterFile -Extension $extension -Name "$(Get-Local)$script:typeScriptAdapterMark$extension" | Should -BeTrue
    }
    It 'control: an Astro file' {
        Test-ConsoleAdapterFile -Extension $script:astroExtension -Name "$(Get-Local)$script:typeScriptAdapterMark$script:astroExtension" | Should -BeFalse
    }
}

Describe 'Get-LoggingFinding: dispatch' {
    It 'control: an extension the arm does not read' {
        Get-Found -Extension $script:csharpSourceExtension -Source (@'
{0}.{1}({2});
'@ -f $script:consoleObject, (Get-First $script:consoleMethods), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'must-read: the line of a call after earlier lines' {
        $call = @'
{0} "{1}"
'@ -f (Get-First $script:powerShellLoggingCommands), (Get-Local)
        $lines = @((Get-Local), $call)
        (Get-LoggingFinding -Lines $lines -Extension $script:powerShellScriptExtension).Line | Should -Be $lines.Count
    }
    It 'control: a Python file holding no logging or console keyword is never read line by line' {
        Mock Get-LaunchScanLineIndex { throw [InvalidOperationException]::new() }
        Get-Found -Extension $script:pythonModuleExtension -Source (Get-Local) | Should -BeNullOrEmpty
    }
    It 'control: a script file holding no console keyword is never read line by line' {
        Mock ConvertTo-CommentStrippedLine { throw [InvalidOperationException]::new() }
        Get-Found -Extension (Get-Script) -Source (Get-Local) | Should -BeNullOrEmpty
    }
    It 'must-read: a file of an extension with no keyword list is still read' {
        Mock Get-LoggingKeyword { }
        (Get-Found -Extension (Get-PowerShell) -Source ($source = (@'
{0} "{1}"
'@ -f (Get-First $script:powerShellLoggingCommands), (Get-Local)))).Raw | Should -Be $source.Trim()
    }
}

Describe 'ConvertTo-RecordedLogging' {
    It 'must-read: an entry naming its doc and its files' {
        $doc = Get-Local
        $file = Get-RecordedFile
        $record = ConvertTo-RecordedLogging @{ RecordedLogging = @(@{ Doc = $doc; Files = @($file) }) }
        @($record.Doc, $record.Files) | Should -Be @($doc, $file)
    }
    It 'control: settings with no such entry record nothing' {
        ConvertTo-RecordedLogging @{} | Should -BeNullOrEmpty
    }
    It 'must-refuse: an entry with no doc' {
        { ConvertTo-RecordedLogging @{ RecordedLogging = @(@{ Files = @(Get-RecordedFile) }) } } | Should -Throw ($script:recordedLoggingRefusal -f $script:codeStyleSettingsFile)
    }
    It 'must-refuse: an entry with no files' {
        { ConvertTo-RecordedLogging @{ RecordedLogging = @(@{ Doc = (Get-Local) }) } } | Should -Throw ($script:recordedLoggingRefusal -f $script:codeStyleSettingsFile)
    }
    It 'must-refuse: an entry that is no table' {
        { ConvertTo-RecordedLogging @{ RecordedLogging = @(Get-Local) } } | Should -Throw ($script:recordedLoggingRefusal -f $script:codeStyleSettingsFile)
    }
}

Describe 'Test-RecordedInDoc' {
    It 'must-find: a file the doc names in backticks' {
        $file = Get-RecordedFile
        Test-RecordedInDoc -Text "$(Get-Local) $($script:recordedLoggingMention -f $file) $(Get-Local)" -File $file | Should -BeTrue
    }
    It 'control: a doc naming only a longer path that ends in the file' {
        $file = Get-RecordedFile
        Test-RecordedInDoc -Text ($script:recordedLoggingMention -f "$(Get-Local)/$file") -File $file | Should -BeFalse
    }
}
