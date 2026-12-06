BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-LaunchRaw([string]$Extension, [string[]]$Lines) { @(Get-ProcessLaunchLine -Extension $Extension -Lines $Lines | ForEach-Object Raw) }
    function Get-TierRow([string]$Extension, [string]$Area, [string[]]$Lines) {
        @(Get-TestTierFinding -Extension $Extension -Name "$(Get-LowercaseToken)$Extension" -Area $Area -Lines $Lines)
    }

    function Split-Fixture([string]$Text) { $Text -split '\r?\n' }
    function Get-PythonTestName { "$script:pythonTestPrefix$(Get-LowercaseToken)" }
    function Get-Declaration([string]$Name) { "$script:gateProcessMark $Name $script:gateProcessSeparator $(Get-LowercaseToken)" }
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
        $row.Line | Should -Be @(1)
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
        $lines = @((@'
import subprocess
'@), $test, (@'
    assert True
'@))
        (Get-TierRow -Extension $script:pythonModuleExtension -Area $script:scanIntegrationArea -Lines $lines).Line | Should -Be @([array]::IndexOf($lines, $test) + 1)
    }
    It 'control: a Python integration test function that starts a process' {
        $lines = Split-Fixture (@'
import subprocess
def {0}():
    subprocess.run([])
'@ -f (Get-PythonTestName))
        Get-TierRow -Extension $script:pythonModuleExtension -Area $script:scanIntegrationArea -Lines $lines | Should -BeNullOrEmpty
    }
}

Describe 'Get-ProcessLaunchLine in Python' {
    It 'must-fire: subprocess.run starts a process' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    {0} = subprocess.run([sys.executable, {1}], capture_output=True)
'@ -f (Get-LowercaseToken), (Get-UppercaseToken))) | Should -HaveCount 1
    }
    It 'must-fire: os.system starts a process' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    os.system({0})
'@ -f (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'must-fire: a launching name imported from subprocess starts a process' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
from subprocess import PIPE, run
'@)) | Should -HaveCount 1
    }
    It 'control: a type imported from subprocess starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
from subprocess import CompletedProcess
'@)) | Should -HaveCount 0
    }
    It 'control: a launch held as a string starts nothing' {
        $launch = (@'
subprocess.run([sys.executable])
'@)
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    {0} = "{1}"
'@ -f (Get-LowercaseToken), $launch)) | Should -HaveCount 0
    }
    It 'control: a launch named in a comment starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    # subprocess.Popen {0}
'@ -f (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: a launch inside a docstring starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension (Split-Fixture (@'
    """
    os.system("{0}")
    """
'@ -f (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: an in-process call starts nothing' {
        Get-LaunchRaw $script:pythonModuleExtension @((@'
    {0} = {1}({2})
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
}

Describe 'Get-ProcessLaunchLine in PowerShell' {
    It 'must-fire: git in command position in a module file' {
        Get-LaunchRaw $script:powerShellModuleExtension @((@'
    git {0}
'@ -f (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'must-read: every script extension the node arm reads' {
        @($script:scriptExtensions | Where-Object { Test-ProcessLaunchExtension -Extension $_ }) | Should -HaveCount $script:scriptExtensions.Count
    }
    It 'must-fire: git in command position' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
& git -C ${0} status --porcelain
'@ -f (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'control: a usage line inside a block comment starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension (Split-Fixture (@'
<#
    pwsh -File {0}/{1}{2} [-Only <{3}>]
#>
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), $script:powerShellScriptExtension, (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'must-fire: a launch after a closed block comment still counts' {
        Get-LaunchRaw $script:powerShellScriptExtension (Split-Fixture (@'
<#
    pwsh -File {0}{1}
#>
& pwsh -File ${2}
'@ -f (Get-LowercaseToken), $script:powerShellScriptExtension, (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'control: a Pester assertion that a mock was invoked starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
        Should -Invoke Start-Process -Times 1 -Exactly
'@)) | Should -HaveCount 0
    }
    It 'control: a hashtable key named like a command starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
        [pscustomobject]@{{ Git = ${0}; {1} = ${2} }}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: a key named like a command, padded to align its = with the keys above, starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
            Git         = @{{ {0} = '{1}'; {2} = '{3}' }}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'must-fire: Start-Process' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
Start-Process -FilePath ${0} -Wait
'@ -f (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'must-fire: a quoted .exe called with &' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
& '{0}' /quiet
'@ -f (Join-Path $TestDrive "$(Get-LowercaseToken)$script:windowsExecutableExtension"))) | Should -HaveCount 1
    }
    It 'control: a PowerShell script called in-process starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
& ${0} -Path ${1}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: git held as a string starts nothing' {
        $held = (@'
git status
'@)
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
${0} = '{1}'
'@ -f (Get-LowercaseToken), $held)) | Should -HaveCount 0
    }
    It 'control: a Pester Mock of Start-Process starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
        Mock Start-Process {{ $script:{0} }}
'@ -f (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: a launch inside a here-string starts nothing' {
        Get-LaunchRaw $script:powerShellScriptExtension (Split-Fixture (@'
${0} = @"
& git status
"@
'@ -f (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'must-fire: a real TcpListener opens a real endpoint' {
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
${0} = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
'@ -f (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'control: a TcpListener named in a string opens nothing' {
        $held = (@'
[Net.Sockets.TcpListener]::new
'@)
        Get-LaunchRaw $script:powerShellScriptExtension @((@'
${0} = '{1}'
'@ -f (Get-LowercaseToken), $held)) | Should -HaveCount 0
    }
}

Describe 'Test-DeclaredProcess' {
    It 'must-find: a declared program the file calls through a variable' {
        $program = Get-LowercaseToken
        Test-DeclaredProcess -Lines @((Get-Declaration $program), (@'
& ${0} -NoProfile
'@ -f $program)) | Should -BeTrue
    }
    It 'control: a declaration naming nothing the file uses declares nothing' {
        Test-DeclaredProcess -Lines @("$script:gateProcessMark $(Get-LowercaseToken)", (@'
& ${0} -NoProfile
'@ -f (Get-LowercaseToken))) | Should -BeFalse
    }
    It 'control: a file with no declaration declares nothing' {
        Test-DeclaredProcess -Lines @((@'
& ${0} -NoProfile
'@ -f (Get-LowercaseToken))) | Should -BeFalse
    }
}

Describe 'Get-ProcessLaunchLine in TypeScript and C#' {
    It 'must-fire: an import of child_process' {
        $module = (@'
node:child_process
'@)
        Get-LaunchRaw $script:typeScriptExtension @((@'
import {{ spawn }} from '{0}';
'@ -f $module)) | Should -HaveCount 1
    }
    It 'must-fire: spawn starts a process' {
        Get-LaunchRaw $script:typeScriptExtension @((@'
const {0} = spawn('{1}', ['{2}']);
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'control: RegExp exec starts nothing' {
        Get-LaunchRaw $script:typeScriptExtension @((@'
const {0} = {1}.exec({2});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'must-fire: Process.Start in C#' {
        Get-LaunchRaw $script:csharpSourceExtension @((@'
using var {0} = Process.Start("{1}", "{2}");
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'control: an extension with no launch pattern reports nothing' {
        Get-LaunchRaw ".$(Get-LowercaseToken)" @((@'
subprocess.run({0})
'@ -f (Get-LowercaseToken))) | Should -HaveCount 0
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
'@ -f (Get-PythonTestName), $script:directory), $script:adapterCall) | Should -HaveCount 0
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

Describe 'Get-PythonTestsStartingNoProcess through a reference or a declaration' {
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
'@ -f (Get-PythonTestName), (Get-LowercaseToken), $name, $script:helperName))) | Should -HaveCount 0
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
'@ -f (Get-PythonTestName), $runner, (Get-LowercaseToken), (Get-LowercaseToken), $script:helperName))) | Should -HaveCount 0
    }
    It 'control: a test taking a launching fixture in its signature is not named' {
        Get-Unlaunched ($script:helper + (Split-Fixture (@'
def {0}({1}):
    assert {1}
'@ -f (Get-PythonTestName), $script:helperName))) | Should -HaveCount 0
    }
    It 'control: a test calling a callable the file declares starts a process is not named' {
        Get-Unlaunched (@(Get-Declaration $script:called) + (Split-Fixture (@'
def {0}({1}):
    assert {2}({1}) == 0
'@ -f (Get-PythonTestName), $script:script, $script:called))) | Should -HaveCount 0
    }
    It 'must-fire: the same test with no declaration is named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:script)
        Get-Unlaunched @($test, (@'
    assert {0}({1}) == 0
'@ -f $script:called, $script:script)) | Should -Be @($test)
    }
    It 'must-fire: a declaration naming another callable leaves the test named' {
        $test = (@'
def {0}({1}):
'@ -f (Get-PythonTestName), $script:script)
        Get-Unlaunched @("$script:gateProcessMark $(Get-LowercaseToken)", $test, (@'
    assert {0}({1}) == 0
'@ -f $script:called, $script:script)) | Should -Be @($test)
    }
}
