BeforeAll {
    $rules = Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules'
    . (Join-Path $rules 'TestTierRules.ps1')
    . (Join-Path $rules 'TestSkipRules.ps1')
    . (Join-Path $rules 'UnitIsolationRules.ps1')
    function Get-FindingCount([string]$Kind, [string[]]$Lines) { @(Get-UnitIsolationLine -Kind $Kind -Lines $Lines).Count }
}

Describe 'Get-UnitIsolationLine' {
    It 'must-fire: a Python module imported by its name at run time' {
        $Line = '    return __import__(name)'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: an os member reached by its name' {
        $Line = 'remove = getattr(os, "remove")'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: an os.path member reached by its name' {
        $Line = 'probe = getattr(os.path, "exists")'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a builtin reached by its name' {
        $Line = 'opener = getattr(builtins, "open")'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a C# unit test reading a file' {
        $Line = '        var text = File.ReadAllText(path);'
        $Kind = 'csharp-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a C# unit test listing a folder' {
        $Line = '        var names = System.IO.Directory.GetFiles(root);'
        $Kind = 'csharp-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a C# unit test starting a process' {
        $Line = '        using var run = Process.Start(info);'
        $Kind = 'csharp-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a C# unit test building an HttpClient' {
        $Line = '        var client = new HttpClient();'
        $Kind = 'csharp-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a TypeScript module importing named members of fs' {
        $Line = "import { readFileSync } from 'node:fs';"
        $Kind = 'typescript-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a TypeScript module requiring child_process' {
        $Line = "const child = require('child_process');"
        $Kind = 'typescript-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a TypeScript module importing fs at run time' {
        $Line = "const fs = await import('fs/promises');"
        $Kind = 'typescript-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a unit spec importing fs' {
        $Line = "import * as fs from 'fs';"
        $Kind = 'typescript-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 1
    }
    It 'control: a getattr of an object other than os' {
        $Line = 'flag = getattr(subprocess, "CREATE_NO_WINDOW", 0)'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: a method named like the escape hatch' {
        $Line = 'loader.__import__(name)'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: the escape hatch named in a string' {
        $Line = 'message = "never call __import__(name)"'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: the escape hatch named in a comment' {
        $Line = '# __import__(name) hides the import'
        $Kind = 'python-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: a C# path built without reading it' {
        $Line = '        var path = Path.Combine(root, name);'
        $Kind = 'csharp-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: a C# form file read' {
        $Line = '        var stream = upload.FormFile.OpenReadStream();'
        $Kind = 'csharp-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: a C# file name in a string' {
        $Line = '        var hint = "File.ReadAllText(path)";'
        $Kind = 'csharp-unit-test'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: a TypeScript import of a module named like fs' {
        $Line = "import { stat } from './fs-stats';"
        $Kind = 'typescript-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: a commented-out TypeScript import' {
        $Line = "// import { readFileSync } from 'fs';"
        $Kind = 'typescript-logic'
        Get-FindingCount -Kind $Kind -Lines @($Line) | Should -Be 0
    }
    It 'control: the escape hatch named in a docstring' {
        Get-FindingCount -Kind 'python-logic' -Lines @('def f():', '    """pytest.main(...), whether pytest is a name or', '    __import__("pytest")."""') | Should -Be 0
    }
    It 'must-fire: a PowerShell script reading a file by its cmdlet' {
        $Line = '$text = Get-Content -LiteralPath $path -Raw'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a PowerShell script reading a file by alias' {
        $Line = '$text = gc $path'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a PowerShell script probing a path' {
        $Line = 'if (Test-Path $path) { $true }'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a PowerShell script starting a native command' {
        $Line = '$head = git -C $repo rev-parse HEAD'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a PowerShell script invoking a script by path' {
        $Line = '& "$PSScriptRoot\Other.ps1" -Name x'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a PowerShell script calling the File type' {
        $Line = '[System.IO.File]::WriteAllText($path, $text)'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a PowerShell script calling the web' {
        $Line = '$body = Invoke-RestMethod -Uri $uri'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'must-fire: a PowerShell script parsing a file from disk' {
        $Line = '$ast = [Management.Automation.Language.Parser]::ParseFile($path, [ref]$null, [ref]$null)'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 1
    }
    It 'control: a PowerShell path joined without reading it' {
        $Line = '$path = Join-Path $root ''state.json'''
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell file read named in a string' {
        $Line = '$hint = ''Get-Content $path'''
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell file read named in a comment' {
        $Line = '# Get-Content $path'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell script block invoked' {
        $Line = '& { param($x) $x } 1'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell pipeline of pure aliases' {
        $Line = '$names = $rows | where { $_.On } | select -ExpandProperty Name'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell dot-source of a sibling' {
        $Line = '. (Join-Path $PSScriptRoot ''Helper.ps1'')'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell call of a function defined in the file' {
        $Line = 'function parse([string]$t) { $t }; parse x'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell path type member' {
        $Line = '$name = [System.IO.Path]::GetFileName($path)'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell environment variable removed' {
        $Line = 'Remove-Item -Path "env:$_" -ErrorAction SilentlyContinue'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell dispatch table entry invoked' {
        $Line = '& $Handlers[$kind] $request'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'control: a PowerShell script parsing text it was given' {
        $Line = '$ast = [System.Management.Automation.Language.Parser]::ParseInput($text, [ref]$null, [ref]$null)'
        Get-FindingCount -Kind 'powershell-logic' -Lines @($Line) | Should -Be 0
    }
    It 'must-fire: a PowerShell unit test mocking a file read' {
        Get-FindingCount -Kind 'powershell-unit-test' -Lines @('Mock Get-Content { ''x'' }') | Should -Be 1
    }
    It 'must-fire: a PowerShell unit test mocking a native command' {
        Get-FindingCount -Kind 'powershell-unit-test' -Lines @('Mock git { $global:LASTEXITCODE = 0 } -ParameterFilter { $args -contains ''status'' }') | Should -Be 1
    }
    It 'control: a PowerShell unit test mocking a pipeline alias' {
        Get-FindingCount -Kind 'powershell-unit-test' -Lines @('Mock where { $true }') | Should -Be 0
    }
    It 'control: a PowerShell unit test mocking an adapter function' {
        Get-FindingCount -Kind 'powershell-unit-test' -Lines @('Mock Read-StateFile { ''x'' }', '$text = Get-Content $TestDrive\a') | Should -Be 0
    }
    It 'control: a support script mocking an adapter function, since Mock is Pester''s and no native command' {
        Get-FindingCount -Kind 'powershell-logic' -Lines @('Mock Read-StateFile { $fixture.Files[$Path] }') | Should -Be 0
    }
    It 'must-fire: a support script mocking a file read, once on its line' {
        @(Get-UnitIsolationLine -Kind 'powershell-logic' -Lines @('Mock Get-Content { Get-Content $other }')).Category | Should -Be @('unit-test-mocks-io')
    }
    It 'control: a PowerShell file read inside a here-string' {
        Get-FindingCount -Kind 'powershell-logic' -Lines @('$doc = @''', 'Get-Content $path', '''@') | Should -Be 0
    }
    It 'must-fire: the finding is on the escape hatch''s own line' {
        @(Get-UnitIsolationLine -Kind 'python-logic' -Lines @('import os', 'remove = getattr(os, "remove")'))[0].Line | Should -Be 2
    }
}

Describe 'Get-PowerShellAdapterReachFinding' {
    BeforeAll {
        $script:sources = @{
            'StateIO.ps1' = @('function Read-StateFile([string]$Path) { Get-Content -LiteralPath $Path }', 'function Remove-StateFile([string]$Path) { Remove-Item $Path }')
            'State.ps1'   = @('function Get-State([string]$Path) { Read-StateFile -Path $Path }')
        }
        $script:loads = @('BeforeAll {', '    . (Join-Path $PSScriptRoot ''StateIO.ps1'')', '    . (Join-Path $PSScriptRoot ''State.ps1'')')
    }
    It 'must-fire: an adapter function the code under test calls and the test leaves real' {
        $finding = @(Get-PowerShellAdapterReachFinding -Lines ($script:loads + '}') -Sources $script:sources)
        $finding | ForEach-Object { "$($_.Line) $($_.Raw) $($_.Category)" } | Should -Be @('2 Read-StateFile (StateIO.ps1) unit-test-reaches-adapter')
    }
    It 'must-fire: an adapter function the test calls itself' {
        $lines = $script:loads + @('    Mock Read-StateFile { }', '}', 'It ''x'' { Remove-StateFile -Path $TestDrive }')
        @(Get-PowerShellAdapterReachFinding -Lines $lines -Sources $script:sources).Raw | Should -Be @('Remove-StateFile (StateIO.ps1)')
    }
    It 'control: an adapter function the test mocks' {
        @(Get-PowerShellAdapterReachFinding -Lines ($script:loads + @('    Mock Read-StateFile { }', '}')) -Sources $script:sources).Count | Should -Be 0
    }
    It 'control: an adapter function the test defines in its place' {
        @(Get-PowerShellAdapterReachFinding -Lines ($script:loads + @('    function Read-StateFile([string]$Path) { }', '}')) -Sources $script:sources).Count | Should -Be 0
    }
    It 'control: a dot-sourced file the repo does not hold' {
        $missing = @('BeforeAll {', '    . (Join-Path $PSScriptRoot ''StateIO.ps1'')', '    . (Join-Path $PSScriptRoot ''State.ps1'')', '}')
        @(Get-PowerShellAdapterReachFinding -Lines $missing -Sources @{ 'State.ps1' = $script:sources['State.ps1'] }).Count | Should -Be 0
    }
}

Describe 'Get-UnitIsolationKind' {
    It 'must-scan: a Python logic module' {
        $Kind = 'python-logic'
        $Extension = '.py'
        $File = 'declaration.py'
        $Area = 'prod'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a C# unit test' {
        $Kind = 'csharp-unit-test'
        $Extension = '.cs'
        $File = 'WidgetTests.cs'
        $Area = 'test-unit'
        $IsTest = $true
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a TypeScript module' {
        $Kind = 'typescript-logic'
        $Extension = '.ts'
        $File = 'proxy.ts'
        $Area = 'prod'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a TypeScript unit spec' {
        $Kind = 'typescript-unit-test'
        $Extension = '.ts'
        $File = 'proxy.spec.ts'
        $Area = 'test-unit'
        $IsTest = $true
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a PowerShell script' {
        $Kind = 'powershell-logic'
        $Extension = '.ps1'
        $File = 'Invoke-Poll.ps1'
        $Area = 'prod'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a script named like a gate run script outside scripts\gate' {
        $Kind = 'powershell-logic'
        $Extension = '.ps1'
        $File = 'Use-TestDatabase.ps1'
        $Area = 'prod'
        $IsTest = $false
        $Path = 'Api\tools\Use-TestDatabase.ps1'
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a PowerShell module' {
        $Kind = 'powershell-logic'
        $Extension = '.psm1'
        $File = 'Fleet.psm1'
        $Area = 'prod'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a PowerShell unit test' {
        $Kind = 'powershell-unit-test'
        $Extension = '.ps1'
        $File = 'Poll.Tests.ps1'
        $Area = 'test-unit'
        $IsTest = $true
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a Pester file in a Tests folder, whose path the scan area reads as production' {
        $Kind = 'powershell-unit-test'
        $Extension = '.ps1'
        $File = 'GateSlot.Tests.ps1'
        $Area = 'prod'
        $IsTest = $true
        $Path = 'Library\Tests\GateSlot.Tests.ps1'
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'must-scan: a support script beside the unit tests, which no real dependency excuses' {
        $Kind = 'powershell-logic'
        $Extension = '.ps1'
        $File = 'FixtureWorkspace.ps1'
        $Area = 'test-other'
        $IsTest = $false
        $Path = 'Library\Tests\FixtureWorkspace.ps1'
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -Be $Kind
    }
    It 'control: a Python adapter' {
        $File = 'file_io.py'
        $Area = 'prod'
        $Extension = '.py'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a Python entry bootstrap' {
        $File = 'launch_stop.py'
        $Area = 'prod'
        $Extension = '.py'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a Python test' {
        $File = 'test_declaration.py'
        $Area = 'test-unit'
        $Extension = '.py'
        $IsTest = $true
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: C# production code' {
        $File = 'Program.cs'
        $Area = 'prod'
        $Extension = '.cs'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a C# integration test' {
        $File = 'ApiTests.cs'
        $Area = 'test-integration'
        $Extension = '.cs'
        $IsTest = $true
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a TypeScript adapter' {
        $File = 'session.io.ts'
        $Area = 'prod'
        $Extension = '.ts'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a Playwright spec' {
        $File = 'home.spec.ts'
        $Area = 'test-e2e'
        $Extension = '.ts'
        $IsTest = $true
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell adapter' {
        $File = 'StateFileIO.ps1'
        $Area = 'prod'
        $Extension = '.ps1'
        $IsTest = $false
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a PowerShell integration test' {
        $File = 'StateFileIO.Tests.ps1'
        $Area = 'test-integration'
        $Extension = '.ps1'
        $IsTest = $true
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a case runner an integration harness loads' {
        $Extension = '.ps1'
        $File = 'GateCases.ps1'
        $Area = 'test-integration'
        $IsTest = $false
        $Path = 'Library\integration\GateCases.ps1'
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a Python helper an integration test imports' {
        $Extension = '.py'
        $File = 'hook_process.py'
        $Area = 'test-integration'
        $IsTest = $false
        $Path = 'Scripts\integration\Hooks\hook_process.py'
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a repo''s gate script' {
        $Extension = '.ps1'
        $File = 'gate.ps1'
        $Area = 'prod'
        $IsTest = $false
        $Path = 'Settings\gate.ps1'
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
    It 'control: a repo''s gate run script' {
        $Extension = '.ps1'
        $File = 'Use-TestDatabase.ps1'
        $Area = 'prod'
        $IsTest = $false
        $Path = 'Api\scripts\gate\Use-TestDatabase.ps1'
        Get-UnitIsolationKind -Extension $Extension -Name $File -Area $Area -IsTest $IsTest -RelPath $Path | Should -BeNullOrEmpty
    }
}
