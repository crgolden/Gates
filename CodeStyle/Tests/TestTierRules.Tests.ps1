Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-LaunchRaw([string]$Extension, [string[]]$Lines) { @(Get-ProcessLaunchLine -Extension $Extension -Lines $Lines | ForEach-Object Raw) }
    function Get-TierRow([string]$Extension, [string]$Area, [string[]]$Lines) {
        @(Get-TestTierFinding -Extension $Extension -Name "$(Get-LowercaseToken)$Extension" -Area $Area -Lines $Lines)
    }

    function Split-Fixture([string]$Text) { $Text -split '\r?\n' }
    function Get-PythonTestName { "$script:pythonTestPrefix$(Get-LowercaseToken)" }
    function Get-ModuleName([int]$Parts = (Get-GeneratedNumber -Maximum $script:generatedTokenLength)) { @([string[]]::new($Parts) | ForEach-Object { Get-LowercaseToken }) -join $script:pythonModuleSeparator }
    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }
}

Describe 'Get-TestTierFinding' {
    It 'must-fire: a unit test that starts a process' {
        $row = Get-TierRow -Extension $script:powerShellScriptExtension -Area $script:scanUnitArea -Lines @((@'
    git {0}
'@ -f (Get-LowercaseToken)))
        $row.Category | Should -Be @($script:unitTestStartsProcessCategory)
        $row.Disposition | Should -Be @($script:moveToIntegrationDisposition)
    }
    It 'control: a unit test that starts nothing' {
        Get-TierRow -Extension $script:powerShellScriptExtension -Area $script:scanUnitArea -Lines @((@'
    ${0} = {1}
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a PowerShell integration suite that starts no process' {
        $row = Get-TierRow -Extension $script:powerShellScriptExtension -Area $script:scanIntegrationArea -Lines @((@'
${0} = {1}
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber)))
        $row.Disposition | Should -Be @($script:moveToUnitDisposition)
        $row.Line | Should -Be @($script:fileFindingLine)
    }
    It 'control: an integration test that starts a process' {
        Get-TierRow -Extension $script:powerShellScriptExtension -Area $script:scanIntegrationArea -Lines @((@'
    git {0}
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an integration test in a language whose tier is judged elsewhere' {
        Get-TierRow -Extension $script:csharpSourceExtension -Area $script:scanIntegrationArea -Lines @((@'
        var {0} = {1};
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a Python integration test function that starts no process' {
        $test = (@'
def {0}():
'@ -f (Get-PythonTestName))
        $through = @((@'
import subprocess
'@), $test)
        $lines = $through + @((@'
    assert True
'@))
        (Get-TierRow -Extension $script:pythonModuleExtension -Area $script:scanIntegrationArea -Lines $lines).Line | Should -Be @($through.Count)
    }
    It 'control: a Python integration test function that starts a process' {
        $lines = Split-Fixture (@'
import subprocess
def {0}():
    subprocess.run([])
'@ -f (Get-PythonTestName))
        Get-TierRow -Extension $script:pythonModuleExtension -Area $script:scanIntegrationArea -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: a Python integration file holding no test function is judged by no row' {
        Get-TierRow -Extension $script:pythonModuleExtension -Area $script:scanIntegrationArea -Lines @((@'
{0} = {1}
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'control: a Python integration test calling a name imported from a repo module that starts a process' {
        $module = Get-ModuleName
        $function = Get-LowercaseToken
        $source = Split-Fixture (@'
import subprocess
def {0}({1}):
    subprocess.run({1})
'@ -f $function, (Get-LowercaseToken))
        $lines = Split-Fixture (@'
from {0} import {1}
def {2}():
    {1}([])
'@ -f $module, $function, (Get-PythonTestName))
        Get-TestTierFinding -Extension $script:pythonModuleExtension -Name "$(Get-PythonTestName)$script:pythonModuleExtension" -Area $script:scanIntegrationArea -Lines $lines -Modules @{ $module = $module } -ReadLines { $source }.GetNewClosure() | Should -BeNullOrEmpty
    }
}

Describe 'Get-ProcessLaunchLine through a variable holding an executable' {
    BeforeAll {
        $script:program = Get-LowercaseToken
        $script:assignment = (@'
${0} = Join-Path ${1} '{2}{3}'
'@ -f $script:program, (Get-LowercaseToken), (Get-LowercaseToken), $script:windowsExecutableExtension)
    }
    It 'must-fire: the variable called with &' {
        $call = (@'
& ${0} -{1}
'@ -f $script:program, (Get-UppercaseToken))
        Get-LaunchRaw $script:powerShellScriptExtension @($script:assignment, $call) | Should -Be @($call)
    }
    It 'control: another variable called with & starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @($script:assignment, (@'
& ${0} -{1}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a variable holding a script, called with &, starts nothing' {
        $script = Get-LowercaseToken
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
${0} = Join-Path ${1} '{2}{3}'
'@ -f $script, (Get-LowercaseToken), (Get-LowercaseToken), $script:powerShellScriptExtension), (@'
& ${0}
'@ -f $script)) | Should -BeNullOrEmpty
    }
    It 'control: a variable holding an executable in a Python file starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension @($script:assignment, (@'
& ${0}
'@ -f $script:program)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-PythonImportBinding' {
    It 'must-bind: an imported module to its own dotted name' {
        $module = Get-ModuleName
        $binding = @(Get-PythonImportBinding -Lines @("$script:pythonImportKeyword $module"))
        @($binding.Local, $binding.Module) | Should -Be @($module, $module)
        $binding.Member | Should -BeNullOrEmpty
    }
    It 'must-bind: an imported module to its alias' {
        $module = Get-ModuleName
        $alias = Get-LowercaseToken
        @(Get-PythonImportBinding -Lines @("$script:pythonImportKeyword $module $script:pythonAliasKeyword $alias")).Local | Should -Be @($alias)
    }
    It 'must-bind: each name a from-import names, with its module' {
        $module = Get-ModuleName
        $names = @((Get-LowercaseToken), (Get-LowercaseToken))
        $binding = @(Get-PythonImportBinding -Lines @("$script:pythonFromKeyword $module $script:pythonImportKeyword $($names -join "$script:pythonImportJoin ")"))
        $binding.Member | Should -Be $names
        $binding.Module | Should -Be @($module, $module)
    }
    It 'must-bind: a parenthesized from-import spanning lines' {
        $module = Get-ModuleName
        $firstName, $secondName = (Get-LowercaseToken), (Get-LowercaseToken)
        $names = @($firstName, $secondName)
        $lines = Split-Fixture (@'
{0} {1} {2} (
    {3}{5}
    {4}{5}
)
'@ -f $script:pythonFromKeyword, $module, $script:pythonImportKeyword, $firstName, $secondName, $script:pythonImportJoin)
        @(Get-PythonImportBinding -Lines $lines).Member | Should -Be $names
    }
    It 'control: a relative import binds nothing' {
        Get-PythonImportBinding -Lines @("$script:pythonFromKeyword $script:pythonModuleSeparator $script:pythonImportKeyword $(Get-LowercaseToken)") | Should -BeNullOrEmpty
    }
    It 'control: an import held in a string binds nothing' {
        Get-PythonImportBinding -Lines @((@'
{0} = "{1} {2}"
'@ -f (Get-LowercaseToken), $script:pythonImportKeyword, (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'ConvertTo-PythonModuleName and ConvertTo-PythonModuleIndex' {
    It 'must-name: a module by its folders and file' {
        $parts = @((Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        ConvertTo-PythonModuleName -RelativePath "\$($parts -join '\')$script:pythonModuleExtension" | Should -Be ($parts -join $script:pythonModuleSeparator)
    }
    It 'must-name: a package by its folders alone' {
        $parts = @((Get-LowercaseToken), (Get-LowercaseToken))
        ConvertTo-PythonModuleName -RelativePath "$($parts -join '/')/$script:pythonPackageModule$script:pythonModuleExtension" | Should -Be ($parts -join $script:pythonModuleSeparator)
    }
    It 'must-index: a module under each of its dotted tails' {
        $root, $middle, $leaf = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $handle = Get-LowercaseToken
        $index = ConvertTo-PythonModuleIndex -Modules @([pscustomobject]@{ Name = @($root, $middle, $leaf) -join $script:pythonModuleSeparator; Handle = $handle })
        @($index["$middle$($script:pythonModuleSeparator)$leaf"], $index[$leaf]) | Should -Be @($handle, $handle)
    }
    It 'control: a module''s whole name wins over another module''s tail' {
        $leaf = Get-LowercaseToken
        $whole = Get-LowercaseToken
        $index = ConvertTo-PythonModuleIndex -Modules @([pscustomobject]@{ Name = "$(Get-LowercaseToken)$script:pythonModuleSeparator$leaf"; Handle = Get-LowercaseToken }, [pscustomobject]@{ Name = $leaf; Handle = $whole })
        $index[$leaf] | Should -Be $whole
    }
}

Describe 'Get-PythonReachedName' {
    BeforeAll {
        function Get-Reached([string[]]$Lines, [hashtable]$Sources) {
            $modules = @{}
            foreach ($name in $Sources.Keys) { $modules[$name] = $name }
            @(Get-PythonReachedName -Lines $Lines -Modules $modules -ReadLines { param($module) $Sources[$module] }.GetNewClosure() -Memo @{})
        }
        $script:launcher = Get-LowercaseToken
        $script:quiet = Get-LowercaseToken
        $script:source = Split-Fixture (@'
import subprocess
def {0}({2}):
    subprocess.run({2})
def {1}({2}):
    return {2}
'@ -f $script:launcher, $script:quiet, (Get-LowercaseToken))
    }
    It 'must-reach: a launching function imported by name' {
        $module = Get-ModuleName
        Get-Reached @("$script:pythonFromKeyword $module $script:pythonImportKeyword $script:launcher") @{ $module = $script:source } | Should -Be @($script:launcher)
    }
    It 'control: a function that starts no process, imported by name, reaches nothing' {
        $module = Get-ModuleName
        Get-Reached @("$script:pythonFromKeyword $module $script:pythonImportKeyword $script:quiet") @{ $module = $script:source } | Should -BeNullOrEmpty
    }
    It 'must-reach: a launching function through the module imported from its package' {
        $package = Get-ModuleName
        $leaf = Get-LowercaseToken
        Get-Reached @("$script:pythonFromKeyword $package $script:pythonImportKeyword $leaf") @{ "$package$script:pythonModuleSeparator$leaf" = $script:source } |
            Should -Be @("$leaf$script:pythonModuleSeparator$script:launcher")
    }
    It 'must-reach: a launching function through a module''s alias' {
        $module = Get-ModuleName
        $alias = Get-LowercaseToken
        Get-Reached @("$script:pythonImportKeyword $module $script:pythonAliasKeyword $alias") @{ $module = $script:source } | Should -Be @("$alias$script:pythonModuleSeparator$script:launcher")
    }
    It 'must-reach: a function that calls a launching function another module holds' {
        $inner = Get-ModuleName
        $outer = Get-ModuleName
        $relay = Get-LowercaseToken
        $relaySource = Split-Fixture (@'
{0} {1} {2} {3}
def {4}():
    {3}([])
'@ -f $script:pythonFromKeyword, $inner, $script:pythonImportKeyword, $script:launcher, $relay)
        Get-Reached @("$script:pythonFromKeyword $outer $script:pythonImportKeyword $relay") @{ $inner = $script:source; $outer = $relaySource } | Should -Be @($relay)
    }
    It 'control: two modules importing each other, neither starting a process, reach nothing' {
        $first = Get-ModuleName
        $second = Get-ModuleName
        $name = Get-LowercaseToken
        function Get-Cycle([string]$Imported) {
            Split-Fixture (@'
{0} {1}
def {2}():
    {1}.{2}()
'@ -f $script:pythonImportKeyword, $Imported, $name)
        }
        $sources = @{ $first = Get-Cycle $second; $second = Get-Cycle $first }
        Get-Reached @("$script:pythonFromKeyword $first $script:pythonImportKeyword $name") $sources | Should -BeNullOrEmpty
    }
    It 'control: a module the repo does not hold reaches nothing' {
        Get-Reached @("$script:pythonFromKeyword $(Get-ModuleName) $script:pythonImportKeyword $script:launcher") @{} | Should -BeNullOrEmpty
    }
}

Describe 'Get-ProcessLaunchLine in Python' {
    It 'must-fire: subprocess.run starts a process' {
        Get-LaunchRaw $script:pythonModuleExtension @(($source = (@'
    {0} = subprocess.run([sys.executable, {1}], capture_output=True)
'@ -f (Get-LowercaseToken), (Get-UppercaseToken)))) | Should -Be $source
    }
    It 'must-fire: os.system starts a process' {
        Get-LaunchRaw $script:pythonModuleExtension @(($source = (@'
    os.system({0})
'@ -f (Get-LowercaseToken)))) | Should -Be $source
    }
    It 'must-fire: a launching name imported from subprocess starts a process' {
        Get-LaunchRaw $script:pythonModuleExtension @(($source = (@'
from subprocess import PIPE, run
'@))) | Should -Be $source
    }
    It 'control: a type imported from subprocess starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
from subprocess import CompletedProcess
'@)) | Should -BeNullOrEmpty
    }
    It 'control: a launch held as a string starts nothing' {
        $launch = (@'
subprocess.run([sys.executable])
'@)
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    {0} = "{1}"
'@ -f (Get-LowercaseToken), $launch)) | Should -BeNullOrEmpty
    }
    It 'control: a launch named in a comment starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    # subprocess.Popen {0}
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a launch inside a docstring starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension (Split-Fixture (@'
    """
    os.system("{0}")
    """
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an in-process call starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    {0} = {1}({2})
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ProcessLaunchLine in PowerShell' {
    It 'must-fire: git in command position in a module file' {
        Get-LaunchRaw $script:powerShellModuleExtension @(($source = (@'
    git {0}
'@ -f (Get-LowercaseToken)))) | Should -Be $source
    }
    It 'must-read: every script extension the node arm reads' {
        @($script:scriptExtensions | Where-Object { Test-ProcessLaunchExtension -Extension $_ }) | Should -HaveCount $script:scriptExtensions.Count
    }
    It 'must-fire: git in command position' {
        Get-LaunchRaw $script:powerShellScriptExtension @(($source = (@'
& git -C ${0} status --porcelain
'@ -f (Get-LowercaseToken)))) | Should -Be $source
    }
    It 'control: a usage line inside a block comment starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension (Split-Fixture (@'
<#
    pwsh -File {0}/{1}{2} [-Only <{3}>]
#>
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), $script:powerShellScriptExtension, (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a launch after a closed block comment still counts' {
        $lines = Split-Fixture (@'
<#
    pwsh -File {0}{1}
#>
& pwsh -File ${2}
'@ -f (Get-LowercaseToken), $script:powerShellScriptExtension, (Get-LowercaseToken))
        Get-LaunchRaw $script:powerShellScriptExtension $lines | Should -Be (Get-Last $lines)
    }
    It 'control: a Pester assertion that a mock was invoked starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
        Should -Invoke Start-Process -Times {0} -Exactly
'@ -f (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'control: a hashtable key named like a command starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
        [pscustomobject]@{{ Git = ${0}; {1} = ${2} }}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a key named like a command, padded to align its = with the keys above, starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
            Git         = @{{ {0} = '{1}'; {2} = '{3}' }}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: Start-Process' {
        Get-LaunchRaw $script:powerShellScriptExtension @(($source = (@'
Start-Process -FilePath ${0} -Wait
'@ -f (Get-LowercaseToken)))) | Should -Be $source
    }
    It 'must-fire: a quoted .exe called with &' {
        Get-LaunchRaw $script:powerShellScriptExtension @(($source = (@'
& '{0}' /quiet
'@ -f (Join-Path $TestDrive "$(Get-LowercaseToken)$script:windowsExecutableExtension")))) | Should -Be $source
    }
    It 'control: a PowerShell script called in-process starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
& ${0} -Path ${1}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: git held as a string starts nothing' {
        $held = (@'
git status
'@)
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
${0} = '{1}'
'@ -f (Get-LowercaseToken), $held)) | Should -BeNullOrEmpty
    }
    It 'control: a Pester Mock of Start-Process starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
        Mock Start-Process {{ $script:{0} }}
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a launch inside a here-string starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension (Split-Fixture (@'
${0} = @"
& git status
"@
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a real TcpListener opens a real endpoint' {
        Get-LaunchRaw $script:powerShellScriptExtension @(($source = (@'
${0} = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, {1})
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber)))) | Should -Be $source
    }
    It 'control: a TcpListener named in a string opens nothing' {
        $held = (@'
[Net.Sockets.TcpListener]::new
'@)
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
${0} = '{1}'
'@ -f (Get-LowercaseToken), $held)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ProcessLaunchLine in TypeScript and C#' {
    It 'must-fire: an import of child_process' {
        $module = (@'
node:child_process
'@)
        Get-LaunchRaw $script:typeScriptExtension @(($source = (@'
import {{ spawn }} from '{0}';
'@ -f $module))) | Should -Be $source
    }
    It 'must-fire: spawn starts a process' {
        Get-LaunchRaw $script:typeScriptExtension @(($source = (@'
const {0} = spawn('{1}', ['{2}']);
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))) | Should -Be $source
    }
    It 'control: RegExp exec starts nothing' {
        Get-LaunchRaw $script:typeScriptExtension @((@'
const {0} = {1}.exec({2});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: Process.Start in C#' {
        Get-LaunchRaw $script:csharpSourceExtension @(($source = (@'
using var {0} = Process.Start("{1}", "{2}");
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))) | Should -Be $source
    }
    It 'control: an extension with no launch pattern reports nothing' {
        Get-LaunchRaw ".$(Get-LowercaseToken)" @((@'
subprocess.run({0})
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-PythonTestsStartingNoProcess' {
    BeforeAll {
        $runner = Get-LowercaseToken
        $payload = Get-LowercaseToken
        $decision = Get-LowercaseToken
        $script:runnerDef = (@'
def {0}({1}):
'@ -f $runner, $payload)
        $script:throughDef = (@'
def {0}():
'@ -f (Get-PythonTestName))
        $script:inProcessDef = (@'
def {0}():
'@ -f (Get-PythonTestName))
        $script:integration = @($script:runnerDef, (@'
    return subprocess.run([sys.executable, {0}], input={1})
'@ -f (Get-UppercaseToken), $payload), (Get-BlankLine), (Get-BlankLine), (@'
def {0}({1}):
'@ -f $decision, $payload), (@'
    return {0}({1}).stdout
'@ -f $runner, $payload), (Get-BlankLine), (Get-BlankLine), $script:throughDef, (@'
    assert {0}("{1}") == "{2}"
'@ -f $decision, (Get-LowercaseToken), (Get-LowercaseToken)), (Get-BlankLine), (Get-BlankLine), $script:inProcessDef, (@'
    assert {0}("{1}") == "{2}"
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))
        $launches = @(Get-ProcessLaunchLine -Extension $script:pythonModuleExtension -Lines $script:integration | ForEach-Object Line)
        $script:found = @(Get-PythonTestsStartingNoProcess -Lines $script:integration -LaunchLines $launches | ForEach-Object Raw)
    }
    It 'must-fire: an integration test that starts no process is named' {
        $script:found | Should -Contain $script:inProcessDef
    }
    It 'control: a test reaching the process through a chain of helpers is not named' {
        $script:found | Should -Not -Contain $script:throughDef
    }
    It 'control: a helper that is not a test is never named' {
        $script:found | Should -Not -Contain $script:runnerDef
    }
}

Describe 'Get-PythonTestsStartingNoProcess in an adapter''s own integration file' {
    BeforeAll {
        function Get-UnreachedAdapter([string]$FileName, [string[]]$Lines) {
            $adapter = Get-TestedAdapterName -FileName $FileName -Lines $Lines
            @(Get-PythonTestsStartingNoProcess -Lines $Lines -LaunchLines @() -Adapter $adapter | ForEach-Object Raw)
        }
        $script:adapterModule = "$(Get-LowercaseToken)$script:pythonAdapterSuffix"
        $script:adapterFile = "$script:pythonTestPrefix$script:adapterModule$script:pythonModuleExtension"
        $script:directory = Get-LowercaseToken
        $script:importAdapter = (@'
import {0}
'@ -f $script:adapterModule)
        $script:adapterCall = (@'
    assert {0}.{1}({2})
'@ -f $script:adapterModule, (Get-LowercaseToken), $script:directory)
        $script:fixture = Split-Fixture (@'
@pytest.fixture
def {0}():
    return {1}.{2}("{3}", "{4}")

'@ -f $script:directory, $script:adapterModule, (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
    }
    It 'control: a test calling the adapter its file is named for is not named' {
        Get-UnreachedAdapter $script:adapterFile @($script:importAdapter, (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:directory), $script:adapterCall) | Should -BeNullOrEmpty
    }
    It 'must-fire: a test of the adapter''s file that reaches it only through a fixture is named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:directory)
        Get-UnreachedAdapter $script:adapterFile (@($script:importAdapter) + $script:fixture + @($test, (@'
    assert {0}({1})
'@ -f (Get-LowercaseToken), $script:directory))) | Should -Be @($test)
    }
    It 'must-fire: a file calling an adapter it is not named for is named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:directory)
        Get-UnreachedAdapter "$(Get-PythonTestName)$script:pythonModuleExtension" @($script:importAdapter, $test, $script:adapterCall) | Should -Be @($test)
    }
    It 'control: a test calling the adapter its file imports from a package is not named' {
        Get-UnreachedAdapter $script:adapterFile @("$script:pythonFromKeyword $(Get-ModuleName) $script:pythonImportKeyword $script:adapterModule", (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:directory), $script:adapterCall) | Should -BeNullOrEmpty
    }
    It 'control: a test calling the adapter its file imports by its dotted name is not named' {
        $whole = "$(Get-ModuleName)$script:pythonModuleSeparator$script:adapterModule"
        Get-UnreachedAdapter $script:adapterFile @("$script:pythonImportKeyword $whole", (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:directory), (@'
    assert {0}.{1}({2})
'@ -f $whole, (Get-LowercaseToken), $script:directory)) | Should -BeNullOrEmpty
    }
    It 'control: a test handing the adapter to a helper as the port it checks is not named' {
        Get-UnreachedAdapter $script:adapterFile @($script:importAdapter, (@'
def {0}():
    {1}.{2}({3}, {4})
'@ -f (Get-PythonTestName), (Get-LowercaseToken), (Get-LowercaseToken), $script:adapterModule, (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a test naming only a longer word that starts with the adapter''s name is named' {
        $test = (@'
def {0}():
'@ -f (Get-PythonTestName))
        Get-UnreachedAdapter $script:adapterFile @($script:importAdapter, $test, (@'
    assert {0}{1}
'@ -f $script:adapterModule, (Get-LowercaseToken))) | Should -Be @($test)
    }
    It 'must-fire: a test naming the adapter only inside a string is named' {
        $test = (@'
def {0}():
'@ -f (Get-PythonTestName))
        Get-UnreachedAdapter $script:adapterFile @($script:importAdapter, $test, (@'
    assert {0}("{1}")
'@ -f (Get-LowercaseToken), $script:adapterModule)) | Should -Be @($test)
    }
    It 'must-fire: a test naming the adapter only in a trailing comment is named' {
        $test = (@'
def {0}():
'@ -f (Get-PythonTestName))
        Get-UnreachedAdapter $script:adapterFile @($script:importAdapter, $test, (@'
    assert {0}  # {1}
'@ -f (Get-LowercaseToken), $script:adapterModule)) | Should -Be @($test)
    }
    It 'must-fire: a test naming the adapter''s name only as another object''s attribute is named' {
        $test = (@'
def {0}():
'@ -f (Get-PythonTestName))
        Get-UnreachedAdapter $script:adapterFile @($script:importAdapter, $test, (@'
    assert {0}.{1}
'@ -f (Get-LowercaseToken), $script:adapterModule)) | Should -Be @($test)
    }
    It 'must-fire: an adapter''s file that never imports the adapter is named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:directory)
        Get-UnreachedAdapter $script:adapterFile @((@'
import {0}
'@ -f (Get-LowercaseToken)), $test, $script:adapterCall) | Should -Be @($test)
    }
}

Describe 'Test-PowerShellAdapterSuite' {
    BeforeEach {
        $script:adapter = "$(Get-UppercaseToken)$script:powerShellAdapterSuffix"
        $script:suite = "$script:adapter$script:pesterSuiteMark$script:powerShellScriptExtension"
        $script:load = (@'
. (Join-Path (Split-Path -Parent $PSScriptRoot) '{0}{1}')
'@ -f $script:adapter, $script:powerShellScriptExtension)
    }
    It 'control: an adapter''s own suite that loads the adapter it is named for is an adapter suite' {
        Test-PowerShellAdapterSuite -FileName $script:suite -Lines (Split-Fixture (@'
BeforeAll {{
    {0}
}}
'@ -f $script:load)) | Should -BeTrue
    }
    It 'must-fire: a suite named for an adapter that loads another file is no adapter suite' {
        Test-PowerShellAdapterSuite -FileName $script:suite -Lines @((@'
. (Join-Path $PSScriptRoot '{0}{1}')
'@ -f (Get-UppercaseToken), $script:powerShellScriptExtension)) | Should -BeFalse
    }
    It 'must-fire: a suite loading an adapter it is not named for is no adapter suite' {
        Test-PowerShellAdapterSuite -FileName "$(Get-UppercaseToken)$script:pesterSuiteMark$script:powerShellScriptExtension" -Lines @($script:load) | Should -BeFalse
    }
    It 'must-fire: a suite that only names its adapter in a string loads nothing' {
        Test-PowerShellAdapterSuite -FileName $script:suite -Lines @((@'
${0} = '{1}{2}'
'@ -f (Get-LowercaseToken), $script:adapter, $script:powerShellScriptExtension)) | Should -BeFalse
    }
}

Describe 'Get-PythonTestsStartingNoProcess through a reference or a reached name' {
    BeforeAll {
        function Get-Unlaunched([string[]]$Lines) {
            $launches = @(Get-ProcessLaunchLine -Extension $script:pythonModuleExtension -Lines $Lines | ForEach-Object Line)
            @(Get-PythonTestsStartingNoProcess -Lines $Lines -LaunchLines $launches | ForEach-Object Raw)
        }
        $script:helperName = Get-LowercaseToken
        $script:helper = Split-Fixture (@'
def {0}({1}):
    subprocess.run(["{2}", "{3}", {1}])


'@ -f $script:helperName, (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        $script:called = Get-LowercaseToken
        $script:script = Get-LowercaseToken
    }
    It 'control: a test whose wrapped signature closes at the def indent still reaches the helper in its body' {
        $name = Get-LowercaseToken
        Get-Unlaunched ($script:helper + (Split-Fixture (@'
def {0}(
    {1}, {2}
):
    {3}({2})
'@ -f (Get-PythonTestName), (Get-LowercaseToken), $name, $script:helperName))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a test whose wrapped signature closes at the def indent and whose body starts no process is named' {
        $name = Get-LowercaseToken
        $opening = (@'
def {0}(
'@ -f (Get-PythonTestName))
        Get-Unlaunched ($script:helper + @($opening) + (Split-Fixture (@'
    {0}, {1}
):
    assert {1}
'@ -f (Get-LowercaseToken), $name))) | Should -Be @($opening)
    }
    It 'control: a test handing a launching helper by reference is not named' {
        $runner = Get-LowercaseToken
        Get-Unlaunched ($script:helper + (Split-Fixture (@'
def {0}({1}):
    {1}.{2}({3}={4})
'@ -f (Get-PythonTestName), $runner, (Get-LowercaseToken), (Get-LowercaseToken), $script:helperName))) | Should -BeNullOrEmpty
    }
    It 'control: a test taking a launching fixture in its signature is not named' {
        Get-Unlaunched ($script:helper + (Split-Fixture (@'
def {0}({1}):
    assert {1}
'@ -f (Get-PythonTestName), $script:helperName))) | Should -BeNullOrEmpty
    }
    It 'control: a test calling a name another module starts a process through is not named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:script)
        @(Get-PythonTestsStartingNoProcess -Lines @($test, (@'
    assert {0}({1}) == {2}
'@ -f $script:called, $script:script, (Get-GeneratedNumber))) -LaunchLines @() -Reached @($script:called)) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same test reaching no launching name is named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:script)
        Get-Unlaunched @($test, (@'
    assert {0}({1}) == {2}
'@ -f $script:called, $script:script, (Get-GeneratedNumber))) | Should -Be @($test)
    }
    It 'must-fire: a test reaching only another launching name is named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:script)
        @(Get-PythonTestsStartingNoProcess -Lines @($test, (@'
    assert {0}({1}) == {2}
'@ -f $script:called, $script:script, (Get-GeneratedNumber))) -LaunchLines @() -Reached @(Get-LowercaseToken) | ForEach-Object Raw) | Should -Be @($test)
    }
}
