Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\UnitIsolationRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\UnitIsolationRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Split-Fixture([string]$Text) { $Text -split '\r?\n' }
    function Get-FindingFound([string]$Kind, [string[]]$Lines, [string[]]$RepoNames = @()) { @(Get-UnitIsolationLine -Kind $Kind -Lines $Lines -RepoNames $RepoNames | ForEach-Object Raw) }
    function Get-FunctionName { "$(Get-UppercaseToken)-$(Get-UppercaseToken)" }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-LineNumber([string[]]$Lines, [string]$Line) {
        $through = foreach ($each in $Lines) {
            $each
            if ($each -ceq $Line) { break }
        }
        @($through).Count
    }
    function Get-IoCommand { "$(Get-UppercaseToken)-$(Get-UppercaseToken)" }
    function Get-TypeName { "$(Get-UppercaseToken).$(Get-UppercaseToken)" }
    function Split-Member([string]$Entry) { $Entry -split [regex]::Escape($script:powerShellMemberSeparator) }
    function Get-IoModule { Get-First $script:typeScriptIoModules }
    function Get-TemporaryFixture { Get-First $script:pythonTemporaryFixtures }
    function Get-FixtureByName { Get-First $script:pythonFixtureByNameCalls }
}

Describe 'Get-UnitIsolationLine' {
    It 'control: a Python unit test holding no check''s keyword is never read line by line' {
        Mock Get-UnitIsolationCodeLineIndex { throw [InvalidOperationException]::new() }
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines @((Get-LowercaseToken), (Get-LowercaseToken)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a C# unit test starting a process' {
        $lines = Split-Fixture (@'
        {0}.Start({1});
'@ -f $script:csharpProcessType, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a Python module imported by its name at run time' {
        $lines = Split-Fixture (@'
    return {0}({1})
'@ -f $script:pythonImportHatch, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a member of an escape-hatch module reached by its name (<_>)' -ForEach @($script:pythonHatchModules) {
        $lines = Split-Fixture (@'
{0} = {1}({2}, "{3}")
'@ -f (Get-LowercaseToken), $script:pythonAttributeHatch, ($_), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a C# unit test calling a file or folder type (<_>)' -ForEach @($script:csharpIoTypes) {
        $lines = Split-Fixture (@'
        var {0} = {1}.{2}({3});
'@ -f (Get-LowercaseToken), ($_), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a C# unit test calling a file type by its namespace (<_>)' -ForEach @($script:csharpIoTypes) {
        $lines = Split-Fixture (@'
        var {0} = System.IO.{1}.{2}({3});
'@ -f (Get-LowercaseToken), ($_), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a C# unit test starting a process' {
        $lines = Split-Fixture (@'
        using var {0} = Process.Start({1});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a C# unit test building an HttpClient' {
        $lines = Split-Fixture (@'
        var {0} = new HttpClient();
'@ -f (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a C# unit test building an HttpClient over a real network handler (<_>)' -ForEach @($script:csharpNetworkHandlers) {
        $lines = Split-Fixture (@'
        var {0} = new HttpClient(new {1}());
'@ -f (Get-LowercaseToken), ($_))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a C# unit test building an HttpClient over its own fake handler' {
        $lines = Split-Fixture (@'
        var {0} = new HttpClient({1});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a C# lambda parameter whose name spells a file type in lower case (<_>)' -ForEach @($script:csharpIoTypes) {
        $parameter = $_.ToLowerInvariant()
        $lines = Split-Fixture (@'
        {0}.Setup({1} => {1}.{2}({3}));
'@ -f (Get-LowercaseToken), $parameter, (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a TypeScript module importing named members of a node module' {
        $lines = Split-Fixture (@'
import {{ {0} }} from '{1}{2}';
'@ -f (Get-LowercaseToken), $script:nodeModulePrefix, (Get-IoModule))
        Get-FindingFound -Kind $script:typeScriptLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a TypeScript module requiring a node module' {
        $lines = Split-Fixture (@'
const {0} = require('{1}');
'@ -f (Get-LowercaseToken), (Get-IoModule))
        Get-FindingFound -Kind $script:typeScriptLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a TypeScript module importing a node module at run time' {
        $lines = Split-Fixture (@'
const {0} = await import('{1}');
'@ -f (Get-LowercaseToken), (Get-IoModule))
        Get-FindingFound -Kind $script:typeScriptLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a unit spec importing a node module' {
        $lines = Split-Fixture (@'
import * as {0} from '{1}';
'@ -f (Get-LowercaseToken), (Get-IoModule))
        Get-FindingFound -Kind $script:typeScriptUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a getattr of an object other than an escape-hatch module' {
        $lines = Split-Fixture (@'
{0} = {1}({2}, "{3}", {4})
'@ -f (Get-LowercaseToken), $script:pythonAttributeHatch, (Get-LowercaseToken), (Get-UppercaseToken), (Get-GeneratedNumber))
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a method named like the escape hatch' {
        $lines = Split-Fixture (@'
{0}.{1}({2})
'@ -f (Get-LowercaseToken), $script:pythonImportHatch, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: the escape hatch named in a string' {
        $word = Get-LowercaseToken
        $lines = Split-Fixture (@'
{0} = "{1}"
'@ -f (Get-LowercaseToken), "$word $script:pythonImportHatch($word)")
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: the escape hatch named in a comment' {
        $lines = Split-Fixture (@'
# {0}({1}) {2}
'@ -f $script:pythonImportHatch, (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: the escape hatch named in a docstring' {
        $lines = Split-Fixture (@'
def {0}():
    """{1}.{2}(...), {3} {1}
    {4}("{1}")."""
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), $script:pythonImportHatch)
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a C# path built without reading it' {
        $lines = Split-Fixture (@'
        var {0} = Path.Combine({1}, {2});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a C# member whose name ends in a file type' {
        $lines = Split-Fixture (@'
        var {0} = {1}.{2}{3}.{4}();
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-UppercaseToken), (Get-First $script:csharpIoTypes), (Get-UppercaseToken))
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a C# file call named in a string' {
        $word = Get-LowercaseToken
        $lines = Split-Fixture (@'
        var {0} = "{1}";
'@ -f (Get-LowercaseToken), "$(Get-First $script:csharpIoTypes).$(Get-UppercaseToken)($word)")
        Get-FindingFound -Kind $script:csharpUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a TypeScript import of a local module named like a node module' {
        $lines = Split-Fixture (@'
import {{ {0} }} from './{1}-{2}';
'@ -f (Get-LowercaseToken), (Get-IoModule), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:typeScriptLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a commented-out TypeScript import' {
        $lines = Split-Fixture (@'
// import {{ {0} }} from '{1}';
'@ -f (Get-LowercaseToken), (Get-IoModule))
        Get-FindingFound -Kind $script:typeScriptLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a PowerShell script running a command no allow-list names and the repo does not define' {
        $lines = Split-Fixture (@'
${0} = {1} ${2}
'@ -f (Get-LowercaseToken), (Get-IoCommand), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell script starting a native command' {
        $lines = Split-Fixture (@'
${0} = {1} -{2} ${3} {4}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell script invoking a script by path' {
        $lines = Split-Fixture (@'
& "{0}" -{1} {2}
'@ -f (Join-Path $TestDrive "$(Get-UppercaseToken)$script:powerShellScriptExtension"), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell script calling a member of a type no allow-list names' {
        $lines = Split-Fixture (@'
[{0}]::{1}(${2}, ${3})
'@ -f (Get-TypeName), (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell script constructing a type no allow-list names' {
        $lines = Split-Fixture (@'
${0} = [{1}]::new(${2})
'@ -f (Get-LowercaseToken), (Get-TypeName), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell script casting to a type no allow-list names' {
        $lines = Split-Fixture (@'
${0} = [{1}]${2}
'@ -f (Get-LowercaseToken), (Get-TypeName), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell script reaching a static member through a type it holds in a variable' {
        $lines = Split-Fixture (@'
${0}::{1}(${2})
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a member of a type only some of whose members are pure, when that member is not one of them (<_>)' -ForEach @($script:powerShellMixedTypes) {
        $lines = Split-Fixture (@'
${0} = [{1}]::{2}(${3})
'@ -f (Get-LowercaseToken), ($_), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a member of a pure type (<_>)' -ForEach @($script:powerShellPureTypes) {
        $lines = Split-Fixture (@'
${0} = [{1}]::{2}
'@ -f (Get-LowercaseToken), ($_), (Get-UppercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a cast to a pure type (<_>)' -ForEach @($script:powerShellPureTypes) {
        $lines = Split-Fixture (@'
${0} = [{1}]${2}
'@ -f (Get-LowercaseToken), ($_), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a pure member of a type only some of whose members are pure (<_>)' -ForEach @($script:powerShellPureMembers) {
        $type, $member = Split-Member $_
        $lines = Split-Fixture (@'
${0} = [{1}]::{2}
'@ -f (Get-LowercaseToken), $type, $member)
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: the argument-free constructor of a type whose other constructors read the machine (<_>)' -ForEach @($script:powerShellPureConstructors) {
        $lines = Split-Fixture (@'
${0} = [{1}]::{2}()
'@ -f (Get-LowercaseToken), ($_), $script:powerShellConstructorMember)
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a constructor given arguments, of a type only whose argument-free constructor is pure (<_>)' -ForEach @($script:powerShellPureConstructors) {
        $lines = Split-Fixture (@'
${0} = [{1}]::{2}(${3})
'@ -f (Get-LowercaseToken), ($_), $script:powerShellConstructorMember, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: New-Object with no arguments, of a type only whose argument-free constructor is pure (<_>)' -ForEach @($script:powerShellPureConstructors) {
        $lines = Split-Fixture (@'
${0} = {1} -{2} '{3}'
'@ -f (Get-LowercaseToken), $script:powerShellNewObjectCommand, $script:powerShellNewObjectTypeParameter, ($_))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: New-Object with arguments, of a type only whose argument-free constructor is pure (<_>)' -ForEach @($script:powerShellPureConstructors) {
        $lines = Split-Fixture (@'
${0} = {1} -{2} '{3}' -{4} ${5}
'@ -f (Get-LowercaseToken), $script:powerShellNewObjectCommand, $script:powerShellNewObjectTypeParameter, ($_), $script:powerShellNewObjectArgumentParameter, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a class the repo defines, constructed and cast to' {
        $class = Get-UppercaseToken
        $lines = Split-Fixture (@'
${0} = [{1}][{1}]::new(${2})
'@ -f (Get-LowercaseToken), $class, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines -RepoNames @($class) | Should -BeNullOrEmpty
    }
    It 'must-fire: New-Object of a type no allow-list names' {
        $lines = Split-Fixture (@'
${0} = {1} {2}
'@ -f (Get-LowercaseToken), $script:powerShellNewObjectCommand, (Get-TypeName))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: New-Object of a type named by a variable' {
        $lines = Split-Fixture (@'
${0} = {1} -{2} ${3}
'@ -f (Get-LowercaseToken), $script:powerShellNewObjectCommand, $script:powerShellNewObjectTypeParameter, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: New-Object of a COM object' {
        $lines = Split-Fixture (@'
${0} = {1} -ComObject {2}
'@ -f (Get-LowercaseToken), $script:powerShellNewObjectCommand, (Get-TypeName))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: New-Object of a pure type (<_>)' -ForEach @($script:powerShellPureTypes) {
        $lines = Split-Fixture (@'
${0} = {1} -{2} '{3}'
'@ -f (Get-LowercaseToken), $script:powerShellNewObjectCommand, $script:powerShellNewObjectTypeParameter, ($_))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a pure command given a parameter that leaves the process (<_>)' -ForEach @($script:powerShellIoParameterCommands) {
        $lines = Split-Fixture (@'
${0} = {1} ${2} -{3}
'@ -f (Get-LowercaseToken), ($_), (Get-LowercaseToken), (Get-First $script:powerShellPureCommandIoParameters[$_]))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a pure command given a parameter that leaves the process, with its value (<_>)' -ForEach @($script:powerShellIoParameterCommands) {
        $lines = Split-Fixture (@'
${0} = {1} ${2} -{3} ${4}
'@ -f (Get-LowercaseToken), ($_), (Get-LowercaseToken), (Get-First $script:powerShellPureCommandIoParameters[$_]), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a pure command that can leave the process, given only a parameter no I/O parameter of it begins with' {
        $lines = Split-Fixture (@'
${0} = {1} ${2} -{3} ${4}
'@ -f (Get-LowercaseToken), (Get-First $script:powerShellIoParameterCommands), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a pure command with I/O parameters, splatted (<_>)' -ForEach @($script:powerShellIoParameterCommands) {
        $lines = Split-Fixture (@'
${0} = {1} @{2}
'@ -f (Get-LowercaseToken), ($_), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a pure command (<_>)' -ForEach @($script:powerShellPlainPureCommands) {
        $lines = Split-Fixture (@'
${0} = {1}
'@ -f (Get-LowercaseToken), ($_))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell path joined without reading it' {
        $lines = Split-Fixture (@'
${0} = Join-Path ${1} '{2}'
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell file read named in a string' {
        $lines = Split-Fixture (@'
${0} = '{1} ${2}'
'@ -f (Get-LowercaseToken), (Get-IoCommand), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell file read named in a comment' {
        $lines = Split-Fixture (@'
# {0} ${1}
'@ -f (Get-IoCommand), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell script block invoked' {
        $lines = Split-Fixture (@'
& {{ param(${0}) ${0} }} {1}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell script block a handed-in object holds, invoked' {
        $lines = Split-Fixture (@'
& ${0}.{1} {2}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell script block a handed-in object holds two members down, invoked' {
        $lines = Split-Fixture (@'
& ${0}.{1}.{2} {3}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a PowerShell call operator on a static member' {
        $lines = Split-Fixture (@'
& [{0}]::{1} {2}
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell call operator on a member of a command''s result' {
        $lines = Split-Fixture (@'
& (Get-Command {0}).{1} {2}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a PowerShell pipeline of pure aliases' {
        $lines = Split-Fixture (@'
${0} = ${1} | {2} {{ $_.{3} }}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-First $script:powerShellPureAliases), (Get-UppercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell dot-source of a sibling' {
        $lines = Split-Fixture (@'
. (Join-Path $PSScriptRoot '{0}')
'@ -f "$(Get-UppercaseToken)$script:powerShellScriptExtension")
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell call of a function defined in the file' {
        $lines = Split-Fixture (@'
function {0}([string]${1}) {{ ${1} }}; {0} {2}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a command given a drive-qualified path, since no lookup at run time sees its argument' {
        $lines = Split-Fixture (@'
{0} '{1}:{2}'
'@ -f (Get-IoCommand), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a drive-qualified variable read, which runs no command' {
        $lines = Split-Fixture (@'
${0} = ${{{1}:{2}}}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell dispatch table entry invoked' {
        $lines = Split-Fixture (@'
& ${0}[${1}] ${2}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a PowerShell unit test mocking an I/O command' {
        $lines = Split-Fixture (@'
Mock {0} {{ '{1}' }}
'@ -f (Get-IoCommand), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell unit test mocking a native command' {
        $lines = Split-Fixture (@'
Mock {0} {{ $global:LASTEXITCODE = {2} }} -ParameterFilter {{ $args -contains '{1}' }}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a PowerShell unit test mocking a pipeline alias' {
        $lines = Split-Fixture (@'
Mock {0} {{ $true }}
'@ -f (Get-First $script:powerShellPureAliases))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell unit test mocking an adapter function the repo defines' {
        $function = Get-FunctionName
        $lines = Split-Fixture (@'
Mock {0} {{ '{1}' }}
'@ -f $function, (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines -RepoNames @($function) | Should -BeNullOrEmpty
    }
    It 'must-fire: a PowerShell unit test running a command itself' {
        $lines = Split-Fixture (@'
${0} = {1} ${2}
'@ -f (Get-LowercaseToken), (Get-IoCommand), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a PowerShell unit test constructing a type no allow-list names' {
        $lines = Split-Fixture (@'
${0} = [{1}]::new(${2})
'@ -f (Get-LowercaseToken), (Get-TypeName), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: a PowerShell unit test calling a stub it defines in place of a command' {
        $function = Get-FunctionName
        $lines = Split-Fixture (@'
function {0} {{ '{1}' }}
${2} = {0}
'@ -f $function, (Get-LowercaseToken), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a support script mocking an adapter function the repo defines, since Mock is Pester''s and no native command' {
        $function = Get-FunctionName
        $lines = Split-Fixture (@'
Mock {0} {{ ${1}.{2}[${3}] }}
'@ -f $function, (Get-LowercaseToken), (Get-UppercaseToken), (Get-UppercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines -RepoNames @($function) | Should -BeNullOrEmpty
    }
    It 'control: a Pester command in a unit test (<_>)' -ForEach @($script:pesterCommands) {
        $lines = Split-Fixture (@'
${0} = {1}
'@ -f (Get-LowercaseToken), ($_))
        Get-FindingFound -Kind $script:powerShellUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a support script mocking an I/O command, once on its line' {
        $command = Get-IoCommand
        $lines = Split-Fixture (@'
Mock {0} {{ {0} ${1} }}
'@ -f $command, (Get-LowercaseToken))
        @(Get-UnitIsolationLine -Kind $script:powerShellLogicKind -Lines $lines).Category | Should -Be @($script:mockIoCheck.Category)
    }
    It 'control: a PowerShell I/O command inside a here-string' {
        $lines = Split-Fixture (@"
`${0} = @'
{1} `${2}
'@
"@ -f (Get-LowercaseToken), (Get-IoCommand), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:powerShellLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: the finding is on the escape hatch''s own line (<_>)' -ForEach @($script:pythonHatchModules) {
        $lines = Split-Fixture (@'
import {0}
{1} = {2}({0}, "{3}")
'@ -f ($_), (Get-LowercaseToken), $script:pythonAttributeHatch, (Get-LowercaseToken))
        $first, $null = @(Get-UnitIsolationLine -Kind $script:pythonLogicKind -Lines $lines)
        $first.Line | Should -Be $lines.Count
    }
    It 'must-fire: a Python unit test taking a temporary-folder fixture, on each line naming it' {
        $lines = Split-Fixture (@'
def {0}{1}({2}):
    assert {2}
'@ -f $script:pythonTestPrefix, (Get-LowercaseToken), (Get-TemporaryFixture))
        $found = @(Get-UnitIsolationLine -Kind $script:pythonUnitTestKind -Lines $lines)
        $found.Line | Should -Be @($lines | ForEach-Object { Get-LineNumber $lines $_ })
        @($found.Category) + @($found.Disposition) | Should -Be @($script:unitTestIoCheck.Category, $script:unitTestIoCheck.Category, $script:unitTestIoCheck.Disposition, $script:unitTestIoCheck.Disposition)
    }
    It 'must-fire: a Python fixture asking for a temporary-folder fixture' {
        $lines = Split-Fixture (@'
def {0}({1}):
'@ -f (Get-LowercaseToken), (Get-TemporaryFixture))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a Python unit test importing the temporary-file module' {
        $lines = Split-Fixture (@'
import {0}
'@ -f $script:pythonTemporaryModule)
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a Python unit test asking for a temporary-folder fixture by its name in double quotes' {
        $lines = Split-Fixture (@'
    {0} = {1}.{2}("{3}")
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-FixtureByName), (Get-TemporaryFixture))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a Python unit test asking for a temporary-folder fixture by its name in single quotes' {
        $lines = Split-Fixture (@'
@{0}.{1}('{2}')
'@ -f (Get-LowercaseToken), (Get-FixtureByName), (Get-TemporaryFixture))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'must-fire: a Python unit test reaching an escape-hatch module by name (<_>)' -ForEach @($script:pythonHatchModules) {
        $lines = Split-Fixture (@'
{0} = {1}({2}, "{3}")
'@ -f (Get-LowercaseToken), $script:pythonAttributeHatch, ($_), (Get-LowercaseToken))
        @(Get-UnitIsolationLine -Kind $script:pythonUnitTestKind -Lines $lines).Category | Should -Be @($script:escapeHatchCheck.Category)
    }
    It 'control: a Python name that holds the fixture''s name inside it' {
        $lines = Split-Fixture (@'
{0}_{1} = {0}
{1}{2} = [{0}]
'@ -f (Get-LowercaseToken), (Get-TemporaryFixture), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a keyword argument named like the fixture' {
        $lines = Split-Fixture (@'
{0} = {1}.{2}({3}={4})
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken), (Get-TemporaryFixture), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: the fixture compared for equality' {
        $lines = Split-Fixture (@'
    assert {0} == {1}
'@ -f (Get-TemporaryFixture), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -Be $lines.Trim()
    }
    It 'control: the fixture''s name in a Python string' {
        $lines = Split-Fixture (@'
{0} = "{1} {2}"
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-TemporaryFixture))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: the fixture''s name in a whole-line Python comment' {
        $lines = Split-Fixture (@'
# {0} {1}
'@ -f (Get-TemporaryFixture), (Get-LowercaseToken))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: the fixture''s name in a Python comment after code' {
        $lines = Split-Fixture (@'
{0} = {1}()  # {2}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-TemporaryFixture))
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: the fixture''s name in Python source a test quotes' {
        $lines = Split-Fixture (@'
{0} = """
def {1}{2}({3}):
    import {4}
"""
'@ -f (Get-UppercaseToken), $script:pythonTestPrefix, (Get-LowercaseToken), (Get-TemporaryFixture), $script:pythonTemporaryModule)
        Get-FindingFound -Kind $script:pythonUnitTestKind -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a Python logic module is not judged as a unit test' {
        $lines = Split-Fixture (@'
import {0}
def {1}({2}):
'@ -f $script:pythonTemporaryModule, (Get-LowercaseToken), (Get-TemporaryFixture))
        Get-FindingFound -Kind $script:pythonLogicKind -Lines $lines | Should -BeNullOrEmpty
    }
}

Describe 'Get-PowerShellAdapterReachFinding' {
    BeforeAll {
        $script:adapterName = "$(Get-UppercaseToken)$script:powerShellAdapterSuffix$script:powerShellScriptExtension"
        $script:logicName = "$(Get-UppercaseToken)$(Get-LowercaseToken)$script:powerShellScriptExtension"
        $script:readFunction = Get-FunctionName
        $script:removeFunction = Get-FunctionName
        $script:sources = @{
            $script:adapterName = Split-Fixture (@'
function {0}([string]$Path) {{ Get-Content -LiteralPath $Path }}
function {1}([string]$Path) {{ Remove-Item $Path }}
'@ -f $script:readFunction, $script:removeFunction)
            $script:logicName   = Split-Fixture (@'
function {0}([string]$Path) {{ {1} -Path $Path }}
'@ -f (Get-FunctionName), $script:readFunction)
        }
        $script:adapterLoad = @'
    . (Join-Path $PSScriptRoot '{0}')
'@ -f $script:adapterName
        $script:logicLoad = @'
    . (Join-Path $PSScriptRoot '{0}')
'@ -f $script:logicName
        $script:loads = @(Split-Fixture @'
BeforeAll {
'@) + $script:adapterLoad + $script:logicLoad
        $script:closing = Split-Fixture @'
}
'@
        $script:adapterLine = Get-LineNumber $script:loads $script:adapterLoad
    }
    It 'must-fire: an adapter function the code under test calls and the test leaves real' {
        $finding = @(Get-PowerShellAdapterReachFinding -Lines ($script:loads + $script:closing) -Sources $script:sources)
        @($finding.Line, $finding.Raw, $finding.Category) | Should -Be @($script:adapterLine, ($script:adapterReachFormat -f $script:readFunction, $script:adapterName), $script:adapterReachCheck.Category)
    }
    It 'must-fire: an adapter function the test calls itself' {
        $lines = $script:loads + (Split-Fixture (@'
    Mock {0} {{ }}
}}
It '{1}' {{ {2} -Path $TestDrive }}
'@ -f $script:readFunction, (Get-LowercaseToken), $script:removeFunction))
        @(Get-PowerShellAdapterReachFinding -Lines $lines -Sources $script:sources).Raw | Should -Be @($script:adapterReachFormat -f $script:removeFunction, $script:adapterName)
    }
    It 'control: an adapter function the test mocks' {
        $lines = $script:loads + (Split-Fixture (@'
    Mock {0} {{ }}
}}
'@ -f $script:readFunction))
        @(Get-PowerShellAdapterReachFinding -Lines $lines -Sources $script:sources) | Should -BeNullOrEmpty
    }
    It 'control: an adapter function the test defines in its place' {
        $lines = $script:loads + (Split-Fixture (@'
    function {0}([string]$Path) {{ }}
}}
'@ -f $script:readFunction))
        @(Get-PowerShellAdapterReachFinding -Lines $lines -Sources $script:sources) | Should -BeNullOrEmpty
    }
    It 'control: a dot-sourced file the repo does not hold' {
        $held = @{ $script:logicName = $script:sources[$script:logicName] }
        @(Get-PowerShellAdapterReachFinding -Lines ($script:loads + $script:closing) -Sources $held) | Should -BeNullOrEmpty
    }
    Context 'through the files a dot-sourced file loads' {
        BeforeAll {
            $script:outerName = "$(Get-UppercaseToken)$(Get-LowercaseToken)$script:powerShellScriptExtension"
            $script:innerName = "$(Get-UppercaseToken)$(Get-LowercaseToken)$script:powerShellScriptExtension"
            $script:innerFunction = Get-FunctionName
            function Get-SourceLoad([string]$Name) {
                @'
. (Join-Path $PSScriptRoot {0})
'@ -f "'$Name'"
            }
            $script:chain = @{
                $script:adapterName = $script:sources[$script:adapterName]
                $script:outerName   = Split-Fixture (@'
{0}
function {1}([string]$Path) {{ {2} -Path $Path }}
'@ -f (Get-SourceLoad $script:innerName), (Get-FunctionName), $script:innerFunction)
                $script:innerName   = Split-Fixture (@'
{0}
function {1}([string]$Path) {{ {2} -Path $Path }}
'@ -f (Get-SourceLoad $script:adapterName), $script:innerFunction, $script:readFunction)
            }
            $script:outerLoad = "    $(Get-SourceLoad $script:outerName)"
            $script:chainLines = @(Split-Fixture @'
BeforeAll {
'@) + $script:outerLoad + $script:closing
            $script:outerLine = Get-LineNumber $script:chainLines $script:outerLoad
            $script:mockedChain = @(Split-Fixture @'
BeforeAll {
'@) + $script:outerLoad + (Split-Fixture (@'
    Mock {0} {{ }}
}}
'@ -f $script:readFunction))
            $script:cycle = @{
                $script:outerName = Split-Fixture (Get-SourceLoad $script:innerName)
                $script:innerName = Split-Fixture (Get-SourceLoad $script:outerName)
            }
        }
        It 'must-fire: an adapter two loads down, reported at the test''s own load' {
            $finding = @(Get-PowerShellAdapterReachFinding -Lines $script:chainLines -Sources $script:chain)
            @($finding.Line, $finding.Raw) | Should -Be @($script:outerLine, ($script:adapterReachFormat -f $script:readFunction, $script:adapterName))
        }
        It 'control: an adapter two loads down that the test mocks' {
            @(Get-PowerShellAdapterReachFinding -Lines $script:mockedChain -Sources $script:chain) | Should -BeNullOrEmpty
        }
        It 'control: two files that load each other end the walk' {
            @(Get-PowerShellAdapterReachFinding -Lines $script:chainLines -Sources $script:cycle) | Should -BeNullOrEmpty
        }
    }
}

Describe 'Get-UnitIsolationKind' {
    It 'must-scan: a Python logic module' {
        Get-UnitIsolationKind -Extension $script:pythonModuleExtension -Name "$(Get-LowercaseToken)$script:pythonModuleExtension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -Be $script:pythonLogicKind
    }
    It 'must-scan: a C# unit test' {
        Get-UnitIsolationKind -Extension $script:csharpSourceExtension -Name "$(Get-UppercaseToken)$script:csharpSourceExtension" -Area $script:scanUnitArea -IsTest $true -RelPath $null |
            Should -Be $script:csharpUnitTestKind
    }
    It 'must-scan: a TypeScript module (<_>)' -ForEach @($script:typeScriptExtensions) {
        $extension = $_
        Get-UnitIsolationKind -Extension $extension -Name "$(Get-LowercaseToken)$extension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -Be $script:typeScriptLogicKind
    }
    It 'must-scan: a TypeScript unit spec' {
        Get-UnitIsolationKind -Extension $script:typeScriptExtension -Name "$(Get-LowercaseToken)$(Get-First $script:specMarks)$script:typeScriptExtension" -Area $script:scanUnitArea -IsTest $true -RelPath $null |
            Should -Be $script:typeScriptUnitTestKind
    }
    It 'must-scan: a PowerShell script or module (<_>)' -ForEach @($script:powerShellExtensions) {
        $extension = $_
        Get-UnitIsolationKind -Extension $extension -Name "$(Get-UppercaseToken)$extension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -Be $script:powerShellLogicKind
    }
    It 'must-scan: a script outside the gate run folder' {
        $name = "$(Get-UppercaseToken)$(Get-LowercaseToken)$script:powerShellScriptExtension"
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name $name -Area $script:scanProductionArea -IsTest $false -RelPath (Join-Path -Path (Get-UppercaseToken) -ChildPath (Get-LowercaseToken) -AdditionalChildPath $name) |
            Should -Be $script:powerShellLogicKind
    }
    It 'must-scan: a PowerShell unit test' {
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name "$(Get-UppercaseToken)$script:pesterSuiteMark$script:powerShellScriptExtension" -Area $script:scanUnitArea -IsTest $true -RelPath $null |
            Should -Be $script:powerShellUnitTestKind
    }
    It 'must-scan: a Pester file in a Tests folder, whose path the scan area reads as production' {
        $name = "$(Get-UppercaseToken)$script:pesterSuiteMark$script:powerShellScriptExtension"
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name $name -Area $script:scanProductionArea -IsTest $true -RelPath (Join-Path -Path (Get-UppercaseToken) -ChildPath $script:pesterTestFolder -AdditionalChildPath $name) |
            Should -Be $script:powerShellUnitTestKind
    }
    It 'must-scan: a support script beside the unit tests, which no real dependency excuses' {
        $name = "$(Get-UppercaseToken)$(Get-LowercaseToken)$script:powerShellScriptExtension"
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name $name -Area $script:scanOtherTestArea -IsTest $false -RelPath (Join-Path -Path (Get-UppercaseToken) -ChildPath $script:pesterTestFolder -AdditionalChildPath $name) |
            Should -Be $script:powerShellLogicKind
    }
    It 'control: a Python adapter' {
        Get-UnitIsolationKind -Extension $script:pythonModuleExtension -Name "$(Get-LowercaseToken)$script:pythonAdapterSuffix$script:pythonModuleExtension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: a Python entry bootstrap' {
        Get-UnitIsolationKind -Extension $script:pythonModuleExtension -Name "$script:pythonLauncherPrefix$(Get-LowercaseToken)$script:pythonModuleExtension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'must-scan: a Python unit test file' {
        Get-UnitIsolationKind -Extension $script:pythonModuleExtension -Name "$script:pythonTestPrefix$(Get-LowercaseToken)$script:pythonModuleExtension" -Area $script:scanUnitArea -IsTest $true -RelPath $null |
            Should -Be $script:pythonUnitTestKind
    }
    It 'must-scan: a Python test named like an adapter, which only its tier excuses' {
        Get-UnitIsolationKind -Extension $script:pythonModuleExtension -Name "$script:pythonTestPrefix$(Get-LowercaseToken)$script:pythonAdapterSuffix$script:pythonModuleExtension" -Area $script:scanUnitArea -IsTest $true -RelPath $null |
            Should -Be $script:pythonUnitTestKind
    }
    It 'must-scan: a Python support module beside the unit tests' {
        Get-UnitIsolationKind -Extension $script:pythonModuleExtension -Name "$(Get-LowercaseToken)$script:pythonModuleExtension" -Area $script:scanUnitArea -IsTest $false -RelPath $null |
            Should -Be $script:pythonUnitTestKind
    }
    It 'control: a Python integration test' {
        Get-UnitIsolationKind -Extension $script:pythonModuleExtension -Name "$script:pythonTestPrefix$(Get-LowercaseToken)$script:pythonModuleExtension" -Area $script:scanIntegrationArea -IsTest $true -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: C# production code' {
        Get-UnitIsolationKind -Extension $script:csharpSourceExtension -Name "$(Get-UppercaseToken)$script:csharpSourceExtension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: a C# integration test' {
        Get-UnitIsolationKind -Extension $script:csharpSourceExtension -Name "$(Get-UppercaseToken)$script:csharpSourceExtension" -Area $script:scanIntegrationArea -IsTest $true -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: a TypeScript adapter' {
        $extension = Get-First $script:typeScriptExtensions
        Get-UnitIsolationKind -Extension $extension -Name "$(Get-LowercaseToken)$script:typeScriptAdapterMark$extension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: a Playwright spec' {
        Get-UnitIsolationKind -Extension $script:typeScriptExtension -Name "$(Get-LowercaseToken)$(Get-First $script:specMarks)$script:typeScriptExtension" -Area $script:scanE2EArea -IsTest $true -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: a PowerShell adapter' {
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name "$(Get-UppercaseToken)$script:powerShellAdapterSuffix$script:powerShellScriptExtension" -Area $script:scanProductionArea -IsTest $false -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: a PowerShell integration test' {
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name "$(Get-UppercaseToken)$script:pesterSuiteMark$script:powerShellScriptExtension" -Area $script:scanIntegrationArea -IsTest $true -RelPath $null |
            Should -BeNullOrEmpty
    }
    It 'control: a repo''s gate script' {
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name $script:gateScriptName -Area $script:scanProductionArea -IsTest $false -RelPath (Join-Path (Get-UppercaseToken) $script:gateScriptName) |
            Should -BeNullOrEmpty
    }
    It 'control: a repo''s gate run script' {
        $name = "$(Get-UppercaseToken)$script:powerShellScriptExtension"
        Get-UnitIsolationKind -Extension $script:powerShellScriptExtension -Name $name -Area $script:scanProductionArea -IsTest $false -RelPath ([IO.Path]::Combine([string[]](@(Get-UppercaseToken) + $script:gateRunFolders + $name))) |
            Should -BeNullOrEmpty
    }
}
