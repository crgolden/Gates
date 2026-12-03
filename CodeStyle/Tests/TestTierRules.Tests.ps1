BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-LaunchRaw([string]$Extension, [string[]]$Lines) { @(Get-ProcessLaunchLine -Extension $Extension -Lines $Lines | ForEach-Object Raw) }
    function Get-TierRow([string]$Extension, [string]$Area, [string[]]$Lines) {
        @(Get-TestTierFinding -Extension $Extension -Name ('{0}{1}' -f (Get-LowercaseToken), $Extension) -Area $Area -Lines $Lines)
    }
}

Describe 'Get-TestTierFinding' {
    It 'must-fire: a unit test that starts a process' {
        $row = Get-TierRow -Extension '.ps1' -Area 'test-unit' -Lines @(('    git {0}' -f (Get-LowercaseToken)))
        $row.Category | Should -Be @('unit-test-starts-a-process')
        $row.Disposition | Should -Be @('move-to-integration')
    }
    It 'control: a unit test that starts nothing' {
        Get-TierRow -Extension '.ps1' -Area 'test-unit' -Lines @(('    ${0} = {1}' -f (Get-LowercaseToken), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a PowerShell integration suite that starts no process' {
        $row = Get-TierRow -Extension '.ps1' -Area 'test-integration' -Lines @(('${0} = {1}' -f (Get-LowercaseToken), (Get-GeneratedNumber)))
        $row.Disposition | Should -Be @('move-to-unit')
        $row.Line | Should -Be @(1)
    }
    It 'control: an integration test that starts a process' {
        Get-TierRow -Extension '.ps1' -Area 'test-integration' -Lines @(('    git {0}' -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an integration test in a language whose tier is judged elsewhere' {
        Get-TierRow -Extension '.cs' -Area 'test-integration' -Lines @(('        var {0} = {1};' -f (Get-LowercaseToken), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a Python integration test function that starts no process' {
        $lines = @('import subprocess', ('def test_{0}():' -f (Get-LowercaseToken)), '    assert True')
        (Get-TierRow -Extension '.py' -Area 'test-integration' -Lines $lines).Line | Should -Be @(2)
    }
    It 'control: a Python integration test function that starts a process' {
        $lines = @('import subprocess', ('def test_{0}():' -f (Get-LowercaseToken)), '    subprocess.run([])')
        Get-TierRow -Extension '.py' -Area 'test-integration' -Lines $lines | Should -BeNullOrEmpty
    }
}

Describe 'Get-ProcessLaunchLine in Python' {
    It 'must-fire: subprocess.run starts a process' {
        Get-LaunchRaw '.py' @('    result = subprocess.run([sys.executable, HOOK], capture_output=True)') | Should -HaveCount 1
    }
    It 'must-fire: os.system starts a process' {
        Get-LaunchRaw '.py' @('    os.system(command)') | Should -HaveCount 1
    }
    It 'must-fire: a launching name imported from subprocess starts a process' {
        Get-LaunchRaw '.py' @('from subprocess import PIPE, run') | Should -HaveCount 1
    }
    It 'control: a type imported from subprocess starts nothing' {
        Get-LaunchRaw '.py' @('from subprocess import CompletedProcess') | Should -HaveCount 0
    }
    It 'control: a launch held as a string starts nothing' {
        Get-LaunchRaw '.py' @('    command = "subprocess.run([sys.executable])"') | Should -HaveCount 0
    }
    It 'control: a launch named in a comment starts nothing' {
        Get-LaunchRaw '.py' @('    # subprocess.Popen in a comment starts nothing') | Should -HaveCount 0
    }
    It 'control: a launch inside a docstring starts nothing' {
        Get-LaunchRaw '.py' @('    """', '    os.system("held in a docstring")', '    """') | Should -HaveCount 0
    }
    It 'control: an in-process call starts nothing' {
        Get-LaunchRaw '.py' @('    decision = evaluate(path)') | Should -HaveCount 0
    }
}

Describe 'Get-ProcessLaunchLine in PowerShell' {
    It 'must-fire: git in command position' {
        Get-LaunchRaw '.ps1' @('& git -C $repo status --porcelain') | Should -HaveCount 1
    }
    It 'control: a usage line inside a block comment starts nothing' {
        Get-LaunchRaw '.ps1' @('<#', '    pwsh -File scripts/Test-Widget.ps1 [-Only <name>]', '#>') | Should -HaveCount 0
    }
    It 'must-fire: a launch after a closed block comment still counts' {
        Get-LaunchRaw '.ps1' @('<#', '    pwsh -File x.ps1', '#>', '& pwsh -File $runner') | Should -HaveCount 1
    }
    It 'control: a Pester assertion that a mock was invoked starts nothing' {
        Get-LaunchRaw '.ps1' @('        Should -Invoke Start-Process -Times 1 -Exactly') | Should -HaveCount 0
    }
    It 'control: a hashtable key named like a command starts nothing' {
        Get-LaunchRaw '.ps1' @('        [pscustomobject]@{ Git = $git; Calls = $calls }') | Should -HaveCount 0
    }
    It 'control: a key named like a command, padded to align its = with the keys above, starts nothing' {
        Get-LaunchRaw '.ps1' @("            Git         = @{ Branch = 'main'; Head = 'abc1234' }") | Should -HaveCount 0
    }
    It 'must-fire: Start-Process' {
        Get-LaunchRaw '.ps1' @('Start-Process -FilePath $installer -Wait') | Should -HaveCount 1
    }
    It 'must-fire: a quoted .exe called with &' {
        Get-LaunchRaw '.ps1' @("& 'C:\tools\thing.exe' /quiet") | Should -HaveCount 1
    }
    It 'control: a PowerShell script called in-process starts nothing' {
        Get-LaunchRaw '.ps1' @('& $scriptUnderTest -Path $fixture') | Should -HaveCount 0
    }
    It 'control: git held as a string starts nothing' {
        Get-LaunchRaw '.ps1' @("`$label = 'git status'") | Should -HaveCount 0
    }
    It 'control: a Pester Mock of Start-Process starts nothing' {
        Get-LaunchRaw '.ps1' @('        Mock Start-Process { $script:hung }') | Should -HaveCount 0
    }
    It 'control: a launch inside a here-string starts nothing' {
        Get-LaunchRaw '.ps1' @('$fixture = @"', '& git status', '"@') | Should -HaveCount 0
    }
    It 'must-fire: a real TcpListener opens a real endpoint' {
        Get-LaunchRaw '.ps1' @('$serving = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)') | Should -HaveCount 1
    }
    It 'control: a TcpListener named in a string opens nothing' {
        Get-LaunchRaw '.ps1' @("`$label = '[Net.Sockets.TcpListener]::new'") | Should -HaveCount 0
    }
}

Describe 'Test-DeclaredProcess' {
    It 'must-find: a declared program the file calls through a variable' {
        Test-DeclaredProcess -Lines @('# GATE-PROCESS: windowsPowerShell | powershell.exe through a variable', '& $windowsPowerShell -NoProfile') |
            Should -BeTrue
    }
    It 'control: a declaration naming nothing the file uses declares nothing' {
        Test-DeclaredProcess -Lines @('# GATE-PROCESS: windowsPowerShell', '& $other -NoProfile') | Should -BeFalse
    }
    It 'control: a file with no declaration declares nothing' {
        Test-DeclaredProcess -Lines @('& $windowsPowerShell -NoProfile') | Should -BeFalse
    }
}

Describe 'Get-ProcessLaunchLine in TypeScript and C#' {
    It 'must-fire: an import of child_process' {
        Get-LaunchRaw '.ts' @("import { spawn } from 'node:child_process';") | Should -HaveCount 1
    }
    It 'must-fire: spawn starts a process' {
        Get-LaunchRaw '.ts' @("const child = spawn('node', ['server.js']);") | Should -HaveCount 1
    }
    It 'control: RegExp exec starts nothing' {
        Get-LaunchRaw '.ts' @('const match = pattern.exec(text);') | Should -HaveCount 0
    }
    It 'must-fire: Process.Start in C#' {
        Get-LaunchRaw '.cs' @('using var build = Process.Start("dotnet", "build");') | Should -HaveCount 1
    }
    It 'control: an extension with no launch pattern reports nothing' {
        Get-LaunchRaw '.md' @('subprocess.run(x)') | Should -HaveCount 0
    }
}

Describe 'Get-PythonTestsStartingNoProcess' {
    BeforeAll {
        $script:integration = @(
            'def run_hook(payload):',
            '    return subprocess.run([sys.executable, HOOK], input=payload)',
            '',
            '',
            'def hook_decision(payload):',
            '    return run_hook(payload).stdout',
            '',
            '',
            'def test_denies_through_the_process():',
            '    assert hook_decision("x") == "deny"',
            '',
            '',
            'def test_evaluates_in_process():',
            '    assert evaluate("x") == "deny"')
        $launches = @(Get-ProcessLaunchLine -Extension '.py' -Lines $script:integration | ForEach-Object Line)
        $script:found = @(Get-PythonTestsStartingNoProcess -Lines $script:integration -LaunchLines $launches | ForEach-Object Raw)
    }
    It 'must-fire: an integration test that starts no process is named' {
        $script:found | Should -Contain 'def test_evaluates_in_process():'
    }
    It 'control: a test reaching the process through a chain of helpers is not named' {
        $script:found | Should -Not -Contain 'def test_denies_through_the_process():'
    }
    It 'control: a helper that is not a test is never named' {
        $script:found | Should -Not -Contain 'def run_hook(payload):'
    }
}

Describe 'Get-PythonTestsStartingNoProcess in an adapter''s own integration file' {
    BeforeAll {
        function Get-UnreachedAdapter([string]$FileName, [string[]]$Lines) {
            $adapter = Get-TestedAdapterName -FileName $FileName -Lines $Lines
            @(Get-PythonTestsStartingNoProcess -Lines $Lines -LaunchLines @() -Adapter $adapter | ForEach-Object Raw)
        }
        $script:fixture = @('@pytest.fixture', 'def directory():', '    return file_io.make_temp_dir("x", "y")', '')
    }
    It 'control: a test calling the adapter its file is named for is not named' {
        Get-UnreachedAdapter 'test_file_io.py' @('import file_io', 'def test_reads(directory):', '    assert file_io.read_text(directory)') |
            Should -HaveCount 0
    }
    It 'must-fire: a test of the adapter''s file that reaches it only through a fixture is named' {
        Get-UnreachedAdapter 'test_file_io.py' (@('import file_io') + $script:fixture + @('def test_pure(directory):', '    assert render(directory)')) |
            Should -Be @('def test_pure(directory):')
    }
    It 'must-fire: a file calling an adapter it is not named for is named' {
        Get-UnreachedAdapter 'test_store.py' @('import file_io', 'def test_reads(directory):', '    assert file_io.read_text(directory)') |
            Should -Be @('def test_reads(directory):')
    }
    It 'must-fire: an adapter''s file that never imports the adapter is named' {
        Get-UnreachedAdapter 'test_file_io.py' @('import other', 'def test_reads(directory):', '    assert file_io.read_text(directory)') |
            Should -Be @('def test_reads(directory):')
    }
}

Describe 'Test-PowerShellAdapterSuite' {
    BeforeEach {
        $script:adapter = "Store$([guid]::NewGuid().ToString('N'))IO"
        $script:load = ". (Join-Path (Split-Path -Parent `$PSScriptRoot) '$($script:adapter).ps1')"
    }
    It 'control: an adapter''s own suite that loads the adapter it is named for is an adapter suite' {
        Test-PowerShellAdapterSuite -FileName "$($script:adapter).Tests.ps1" -Lines @('BeforeAll {', "    $($script:load)", '}') | Should -BeTrue
    }
    It 'must-fire: a suite named for an adapter that loads another file is no adapter suite' {
        Test-PowerShellAdapterSuite -FileName "$($script:adapter).Tests.ps1" -Lines @(". (Join-Path `$PSScriptRoot 'Other$([guid]::NewGuid().ToString('N')).ps1')") | Should -BeFalse
    }
    It 'must-fire: a suite loading an adapter it is not named for is no adapter suite' {
        Test-PowerShellAdapterSuite -FileName "Logic$([guid]::NewGuid().ToString('N')).Tests.ps1" -Lines @($script:load) | Should -BeFalse
    }
    It 'must-fire: a suite that only names its adapter in a string loads nothing' {
        Test-PowerShellAdapterSuite -FileName "$($script:adapter).Tests.ps1" -Lines @("`$name = '$($script:adapter).ps1'") | Should -BeFalse
    }
}

Describe 'Get-PythonTestsStartingNoProcess through a reference or a declaration' {
    BeforeAll {
        function Get-Unlaunched([string[]]$Lines) {
            $launches = @(Get-ProcessLaunchLine -Extension '.py' -Lines $Lines | ForEach-Object Line)
            @(Get-PythonTestsStartingNoProcess -Lines $Lines -LaunchLines $launches | ForEach-Object Raw)
        }
        $script:helper = @('def make_repo(path):', '    subprocess.run(["git", "init", path])', '', '')
    }
    It 'control: a test whose wrapped signature closes at the def indent still reaches the helper in its body' {
        Get-Unlaunched ($script:helper + @('def test_wrapped(', '    run, name', '):', '    make_repo(name)')) |
            Should -HaveCount 0
    }
    It 'must-fire: a test whose wrapped signature closes at the def indent and whose body starts no process is named' {
        Get-Unlaunched ($script:helper + @('def test_wrapped(', '    run, name', '):', '    assert name')) |
            Should -Be @('def test_wrapped(')
    }
    It 'control: a test handing a launching helper by reference is not named' {
        Get-Unlaunched ($script:helper + @('def test_hands_it_over(run):', '    run.isolated(prepare=make_repo)')) |
            Should -HaveCount 0
    }
    It 'control: a test taking a launching fixture in its signature is not named' {
        Get-Unlaunched ($script:helper + @('def test_takes_the_fixture(make_repo):', '    assert make_repo')) |
            Should -HaveCount 0
    }
    It 'control: a test calling a callable the file declares starts a process is not named' {
        Get-Unlaunched @('# GATE-PROCESS: fan_out | the shards are processes', 'def test_fans_out(script):', '    assert fan_out(script) == 0') |
            Should -HaveCount 0
    }
    It 'must-fire: the same test with no declaration is named' {
        Get-Unlaunched @('def test_fans_out(script):', '    assert fan_out(script) == 0') | Should -Be @('def test_fans_out(script):')
    }
    It 'must-fire: a declaration naming another callable leaves the test named' {
        Get-Unlaunched @('# GATE-PROCESS: spawn_all', 'def test_fans_out(script):', '    assert fan_out(script) == 0') |
            Should -Be @('def test_fans_out(script):')
    }
}
