BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestLanguageRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    function Get-LanguageRow([string]$Extension, [string[]]$Lines) { @(Get-TestLanguageRow -Extension $Extension -Lines $Lines) }
}

Describe 'Get-TestLanguageRow in Python' {
    It 'must-fire: an argv list starting pwsh launches another language' {
        $rows = Get-LanguageRow '.py' @('    subprocess.run(["pwsh", "-File", script])')
        $rows | Should -HaveCount 1
        $rows[0].Language | Should -Be 'python'
    }
    It 'must-fire: os.system running node launches another language' {
        Get-LanguageRow '.py' @('    os.system("node build.js")') | Should -HaveCount 1
    }
    It 'control: a Python subprocess launches no other language' {
        Get-LanguageRow '.py' @('    subprocess.run([sys.executable, HOOK])') | Should -HaveCount 0
    }
    It 'control: a comment naming pwsh launches nothing' {
        Get-LanguageRow '.py' @('    # subprocess.run(["pwsh", "-File", x])') | Should -HaveCount 0
    }
    It 'must-fire: a pwsh command list built in a variable' {
        Get-LanguageRow '.py' @('    argv = ["pwsh", "-File", SCRIPT, "-Case", case]') | Should -HaveCount 1
    }
    It 'control: a pwsh command string a hook test classifies as data' {
        Get-LanguageRow '.py' @('    GATE = ''pwsh -File "{0}" -Goal "x"''.format(gate_path)') | Should -HaveCount 0
    }
    It 'control: a launch quoted inside a string continuation' {
        Get-LanguageRow '.py' @('    snippet = ("import subprocess\n"', '               "    subprocess.run([''pwsh'', ''-NoProfile'', ''-Command'', ''Get-Date''])")') |
            Should -HaveCount 0
    }
}

Describe 'Get-TestLanguageRow in PowerShell' {
    It 'must-fire: python in command position launches another language' {
        $rows = Get-LanguageRow '.ps1' @('& python $script --check')
        $rows | Should -HaveCount 1
        $rows[0].Line | Should -Be 1
    }
    It 'must-fire: Start-Process node launches another language' {
        Get-LanguageRow '.ps1' @('Start-Process -FilePath node -ArgumentList $a') | Should -HaveCount 1
    }
    It 'control: python named inside a string launches nothing' {
        Get-LanguageRow '.ps1' @('$label = "run python later"') | Should -HaveCount 0
    }
    It 'control: python inside a here-string launches nothing' {
        Get-LanguageRow '.ps1' @('$text = @"', 'python script.py', '"@') | Should -HaveCount 0
    }
    It 'control: pwsh in a PowerShell test is its own language' {
        Get-LanguageRow '.ps1' @('& pwsh -File $runner') | Should -HaveCount 0
    }
    It 'must-fire: a PowerShell test assigning python output' {
        Get-LanguageRow '.ps1' @('$workspace = python (Join-Path $PSScriptRoot ''session_home.py'') workspace') | Should -HaveCount 1
    }
    It 'control: python inside a quoted assignment' {
        Get-LanguageRow '.ps1' @('$plant = { param($f) $f.Settings.PreToolUse[0].Args = ''python somewhere\else.py'' }') | Should -HaveCount 0
    }
    It 'control: python inside a quoted regex' {
        Get-LanguageRow '.ps1' @('$older = $text -replace "\(python \(Join-Path \`$root ''session_home\.py''\) workspace\)", ''(Split-Path -Parent $root)''') |
            Should -HaveCount 0
    }
    It 'control: python as quoted fixture data' {
        Get-LanguageRow '.ps1' @('$hook = @{ Command = ''python''; Args = ''launcher.py'' }') | Should -HaveCount 0
    }
    It 'control: a variable named python' {
        Get-LanguageRow '.ps1' @('foreach ($python in $pythonFiles) { $null = $python }') | Should -HaveCount 0
    }
}

Describe 'Get-TestLanguageRow in TypeScript and C#' {
    It 'must-fire: spawn of python in a TypeScript test' {
        Get-LanguageRow '.ts' @("const child = spawn('python', [script]);") | Should -HaveCount 1
    }
    It 'control: spawn of node in a TypeScript test is its own language' {
        Get-LanguageRow '.ts' @("const child = spawn('node', [script]);") | Should -HaveCount 0
    }
    It 'must-fire: execSync of python in a TypeScript spec' {
        Get-LanguageRow '.ts' @("const planned = execSync('python plan.py');") | Should -HaveCount 1
    }
    It 'control: execSync of git in a TypeScript spec' {
        Get-LanguageRow '.ts' @("const status = execSync('git status');") | Should -HaveCount 0
    }
    It 'control: a C# ProcessStartInfo initializer naming dotnet' {
        Get-LanguageRow '.cs' @('var build = new ProcessStartInfo { FileName = "dotnet" };') | Should -HaveCount 0
    }
    It 'must-fire: a C# ProcessStartInfo for pwsh' {
        Get-LanguageRow '.cs' @('var info = new ProcessStartInfo("pwsh");') | Should -HaveCount 1
    }
    It 'control: a C# ProcessStartInfo for dotnet is its own language' {
        Get-LanguageRow '.cs' @('var info = new ProcessStartInfo("dotnet");') | Should -HaveCount 0
    }
}

Describe 'Get-TestLanguageFileFinding' {
    It 'must-fire: a PowerShell unit test launching Python names the language to rewrite in' {
        $row = @(Get-TestLanguageFileFinding -Extension '.ps1' -Area 'test-unit' -Lines @('    python -m pytest'))
        $row.Category | Should -Be @('test-launches-another-language')
        $row.Disposition | Should -Be @('rewrite-in-pwsh')
    }
    It 'must-fire: a Python test launching PowerShell through subprocess' {
        @(Get-TestLanguageFileFinding -Extension '.py' -Area 'test-unit' -Lines @('    subprocess.run(["pwsh", "-File", path])')).Disposition | Should -Be @('rewrite-in-python')
    }
    It 'control: a Python test naming PowerShell where it starts no process' {
        Get-TestLanguageFileFinding -Extension '.py' -Area 'test-unit' -Lines @('    command = ["pwsh", "-File", path]') | Should -BeNullOrEmpty
    }
}

Describe 'Select-TestLanguageViolation' {
    BeforeAll {
        function Get-FixtureFinding([int]$Count) {
            @(1..$Count | ForEach-Object { [pscustomobject]@{ Line = $_; Raw = 'python x.py'; Language = 'pwsh' } })
        }
    }
    It 'control: the integration tier crosses once at its entry contract, one row of each sign' {
        @(Select-TestLanguageViolation -Area 'test-integration' -Findings (Get-FixtureFinding -Count 2)) | Should -HaveCount 0
    }
    It 'must-fire: an integration file that launches the other language per case' {
        @(Select-TestLanguageViolation -Area 'test-integration' -Findings (Get-FixtureFinding -Count 3)) | Should -HaveCount 3
    }
    It 'must-fire: a unit file that crosses even once' {
        @(Select-TestLanguageViolation -Area 'test-unit' -Findings (Get-FixtureFinding -Count 1)) | Should -HaveCount 1
    }
    It 'control: a Python file that starts no process holds its argv lists as data' {
        @(Select-TestLanguageViolation -Area 'test-unit' -Findings (Get-FixtureFinding -Count 1) -Extension '.py' -Launches 0) | Should -HaveCount 0
    }
    It 'must-fire: a Python file that starts a process launches the argv list' {
        @(Select-TestLanguageViolation -Area 'test-unit' -Findings (Get-FixtureFinding -Count 1) -Extension '.py' -Launches 1) | Should -HaveCount 1
    }
    It 'must-fire: a PowerShell file is judged by its own lines whatever its launch count' {
        @(Select-TestLanguageViolation -Area 'test-unit' -Findings (Get-FixtureFinding -Count 1) -Extension '.ps1' -Launches 0) | Should -HaveCount 1
    }
}

Describe 'Test-TestLanguageExtension' {
    It 'must-find: every language the rule reads' {
        @('.py', '.ps1', '.ts', '.tsx', '.js', '.mjs', '.cs' | Where-Object { Test-TestLanguageExtension -Extension $_ }) | Should -HaveCount 7
    }
    It 'control: a language the rule does not read' {
        Test-TestLanguageExtension -Extension '.go' | Should -BeFalse
    }
}
