BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestLanguageRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    function Get-LanguageRow([string]$Extension, [string[]]$Lines) { @(Get-TestLanguageRow -Extension $Extension -Lines $Lines) }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-PowerShell { Get-Random -InputObject $script:launchedPowerShells }
    function Get-Python { Get-Random -InputObject $script:launchedPythons }
    function Get-NodeExtension { Get-Random -InputObject $script:nodeTestExtensions }
}

Describe 'Get-TestLanguageRow in Python' {
    It 'must-fire: an argv list starting pwsh launches another language' {
        $rows = Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    subprocess.run(["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Word)])
"@
        $rows | Should -HaveCount 1
        $rows[0].Language | Should -Be $script:pythonLanguage
    }
    It 'must-fire: os.system running node launches another language' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    $($script:osSystemCall)("$($script:nodeProgram) $(Get-Word)")
"@ | Should -HaveCount 1
    }
    It 'control: a Python subprocess launches no other language' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    subprocess.run([sys.executable, $(Get-Name)])
"@ | Should -HaveCount 0
    }
    It 'control: a comment naming pwsh launches nothing' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    $($script:hashCommentMark) subprocess.run(["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Word)])
"@ | Should -HaveCount 0
    }
    It 'must-fire: a pwsh command list built in a variable' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    $(Get-Word) = ["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Name), "-$(Get-Name)", $(Get-Word)]
"@ | Should -HaveCount 1
    }
    It 'control: a pwsh command string a hook test classifies as data' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    $(Get-Name) = '$(Get-PowerShell) -$(Get-Name) "{}" -$(Get-Name) "$(Get-Word)"'.format($(Get-Word))
"@ | Should -HaveCount 0
    }
    It 'control: a launch quoted inside a string continuation' {
        $lines = @(@"
    $(Get-Word) = ("$(Get-Word)"
"@, @"
               "    $(Get-Word).$(Get-Word)(['$(Get-PowerShell)', '-$(Get-Name)', '-$(Get-Name)', '$(Get-Name)-$(Get-Name)'])")
"@)
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines $lines | Should -HaveCount 0
    }
}

Describe 'Get-TestLanguageRow in PowerShell' {
    It 'must-fire: python in command position launches another language' {
        $line = @"
& $(Get-Python) `$$(Get-Word) --$(Get-Word)
"@
        $rows = Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines $line
        $rows | Should -HaveCount 1
        $rows[0].Line | Should -Be @($line).Count
    }
    It 'must-fire: Start-Process node launches another language' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
$($script:startProcessCommand) $($script:filePathParameter) $($script:nodeProgram) -ArgumentList `$$(Get-Word)
"@ | Should -HaveCount 1
    }
    It 'control: python named inside a string launches nothing' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = "$(Get-Word) $(Get-Python) $(Get-Word)"
"@ | Should -HaveCount 0
    }
    It 'control: python inside a here-string launches nothing' {
        $lines = @("`$$(Get-Word) = @`"", "$(Get-Python) $(Get-Word)$($script:pythonModuleExtension)", "`"@")
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines $lines | Should -HaveCount 0
    }
    It 'control: pwsh in a PowerShell test is its own language' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
& $(Get-PowerShell) -$(Get-Name) `$$(Get-Word)
"@ | Should -HaveCount 0
    }
    It 'must-fire: a PowerShell test assigning python output' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = $(Get-Python) (Join-Path `$PSScriptRoot '$(Get-Word)$($script:pythonModuleExtension)') $(Get-Word)
"@ | Should -HaveCount 1
    }
    It 'control: python inside a quoted assignment' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = { param(`$$(Get-Word)) `$$(Get-Word).$(Get-Name)[0].$(Get-Name) = '$(Get-Python) $(Get-Word)\$(Get-Word)$($script:pythonModuleExtension)' }
"@ | Should -HaveCount 0
    }
    It 'control: python inside a quoted regex' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = `$$(Get-Word) -replace "\($(Get-Python) \($(Get-Name) '$(Get-Word)'\)", '($(Get-Name) `$$(Get-Word))'
"@ | Should -HaveCount 0
    }
    It 'control: python as quoted fixture data' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = @{ $(Get-Name) = '$(Get-Python)'; $(Get-Name) = '$(Get-Word)$($script:pythonModuleExtension)' }
"@ | Should -HaveCount 0
    }
    It 'control: a variable named python' {
        $python = Get-Python
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
foreach (`$$python in `$$python$(Get-Name)) { `$null = `$$python }
"@ | Should -HaveCount 0
    }
}

Describe 'Get-TestLanguageRow in TypeScript and C#' {
    It 'must-fire: a node launch of python in a TypeScript test' {
        Get-LanguageRow -Extension (Get-NodeExtension) -Lines @"
const $(Get-Word) = $(Get-Random -InputObject $script:nodeLaunchFunctions)('$(Get-Python)', [$(Get-Word)]);
"@ | Should -HaveCount 1
    }
    It 'control: spawn of node in a TypeScript test is its own language' {
        Get-LanguageRow -Extension (Get-NodeExtension) -Lines @"
const $(Get-Word) = $(Get-Random -InputObject $script:nodeLaunchFunctions)('$($script:nodeProgram)', [$(Get-Word)]);
"@ | Should -HaveCount 0
    }
    It 'control: a node launch of another program' {
        Get-LanguageRow -Extension (Get-NodeExtension) -Lines @"
const $(Get-Word) = $(Get-Random -InputObject $script:nodeLaunchFunctions)('$(Get-Word) $(Get-Word)');
"@ | Should -HaveCount 0
    }
    It 'control: a C# ProcessStartInfo initializer naming dotnet' {
        Get-LanguageRow -Extension $script:csharpSourceExtension -Lines @"
var $(Get-Word) = $($script:newKeyword) $($script:processStartInfoType) { $($script:fileNameProperty) = "$($script:dotnetProgram)" };
"@ | Should -HaveCount 0
    }
    It 'must-fire: a C# ProcessStartInfo for pwsh' {
        Get-LanguageRow -Extension $script:csharpSourceExtension -Lines @"
var $(Get-Word) = $($script:newKeyword) $($script:processStartInfoType)("$(Get-PowerShell)");
"@ | Should -HaveCount 1
    }
    It 'control: a C# ProcessStartInfo for dotnet is its own language' {
        Get-LanguageRow -Extension $script:csharpSourceExtension -Lines @"
var $(Get-Word) = $($script:newKeyword) $($script:processStartInfoType)("$($script:dotnetProgram)");
"@ | Should -HaveCount 0
    }
}

Describe 'Get-TestLanguageFileFinding' {
    It 'must-fire: a PowerShell unit test launching Python names the language to rewrite in' {
        $row = @(Get-TestLanguageFileFinding -Extension $script:powerShellScriptExtension -Area $script:scanUnitArea -Lines @"
    $(Get-Python) -$(Get-Word) $($script:pytestProgram)
"@)
        $row.Category | Should -Be @($script:testLanguageCategory)
        $row.Disposition | Should -Be @($script:rewriteDispositionFormat -f $script:powerShellLanguage)
    }
    It 'must-fire: a Python test launching PowerShell through subprocess' {
        @(Get-TestLanguageFileFinding -Extension $script:pythonModuleExtension -Area $script:scanUnitArea -Lines @"
    subprocess.run(["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Word)])
"@).Disposition | Should -Be @($script:rewriteDispositionFormat -f $script:pythonLanguage)
    }
    It 'control: a Python test naming PowerShell where it starts no process' {
        Get-TestLanguageFileFinding -Extension $script:pythonModuleExtension -Area $script:scanUnitArea -Lines @"
    $(Get-Word) = ["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Word)]
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Select-TestLanguageViolation' {
    BeforeAll {
        function Get-FixtureFinding([int]$Count) {
            @(1..$Count | ForEach-Object { [pscustomobject]@{ Line = $_; Raw = "$(Get-Python) $(Get-Word)$($script:pythonModuleExtension)"; Language = $script:powerShellLanguage } })
        }
    }
    It 'control: the integration tier crosses once at its entry contract, one row of each sign' {
        @(Select-TestLanguageViolation -Area $script:scanIntegrationArea -Findings (Get-FixtureFinding -Count $script:integrationEntryCrossings)) | Should -HaveCount 0
    }
    It 'must-fire: an integration file that launches the other language per case' {
        $count = $script:integrationEntryCrossings + 1
        @(Select-TestLanguageViolation -Area $script:scanIntegrationArea -Findings (Get-FixtureFinding -Count $count)) | Should -HaveCount $count
    }
    It 'must-fire: a unit file that crosses even once' {
        @(Select-TestLanguageViolation -Area $script:scanUnitArea -Findings (Get-FixtureFinding -Count 1)) | Should -HaveCount 1
    }
    It 'control: a Python file that starts no process holds its argv lists as data' {
        @(Select-TestLanguageViolation -Area $script:scanUnitArea -Findings (Get-FixtureFinding -Count 1) -Extension $script:pythonModuleExtension -Launches 0) | Should -HaveCount 0
    }
    It 'must-fire: a Python file that starts a process launches the argv list' {
        @(Select-TestLanguageViolation -Area $script:scanUnitArea -Findings (Get-FixtureFinding -Count 1) -Extension $script:pythonModuleExtension -Launches 1) | Should -HaveCount 1
    }
    It 'must-fire: a PowerShell file is judged by its own lines whatever its launch count' {
        @(Select-TestLanguageViolation -Area $script:scanUnitArea -Findings (Get-FixtureFinding -Count 1) -Extension $script:powerShellScriptExtension -Launches 0) | Should -HaveCount 1
    }
}

Describe 'Test-TestLanguageExtension' {
    It 'must-find: every language the rule reads' {
        $read = @($script:pythonModuleExtension, $script:powerShellScriptExtension, $script:csharpSourceExtension) + $script:nodeTestExtensions
        @($read | Where-Object { Test-TestLanguageExtension -Extension $_ }) | Should -HaveCount $read.Count
    }
    It 'control: a language the rule does not read' {
        Test-TestLanguageExtension -Extension ".$(Get-Word)" | Should -BeFalse
    }
}
