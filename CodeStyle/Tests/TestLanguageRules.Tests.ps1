Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestLanguageRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestLanguageRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    function Get-LanguageRow([string]$Extension, [string[]]$Lines) { @(Get-TestLanguageLaunchLine -Extension $Extension -Lines $Lines) }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-PowerShell { Get-First $script:launchedPowerShells }
    function Get-Python { Get-First $script:launchedPythons }
    function Get-NodeExtension { Get-First $script:scriptExtensions }
    function Get-NodeLaunch { Get-First $script:nodeLaunchFunctions }
}

Describe 'Get-TestLanguageLaunchLine in Python' {
    It 'must-fire: an argv list starting pwsh launches another language' {
        $rows = Get-LanguageRow -Extension $script:pythonModuleExtension -Lines ($source = @"
    subprocess.run(["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Word)])
"@)
        $rows.Raw | Should -Be $source
        $rows.Language | Should -Be $script:pythonLanguage
    }
    It 'must-fire: os.system running node launches another language' {
        (Get-LanguageRow -Extension $script:pythonModuleExtension -Lines ($source = @"
    $($script:osSystemCall)("$($script:nodeProgram) $(Get-Word)")
"@)).Raw | Should -Be $source
    }
    It 'control: a Python subprocess launches no other language' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    subprocess.run([sys.executable, $(Get-Name)])
"@ | Should -BeNullOrEmpty
    }
    It 'control: a comment naming pwsh launches nothing' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    $($script:hashCommentMark) subprocess.run(["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Word)])
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a pwsh command list built in a variable' {
        (Get-LanguageRow -Extension $script:pythonModuleExtension -Lines ($source = @"
    $(Get-Word) = ["$(Get-PowerShell)", "-$(Get-Name)", $(Get-Name), "-$(Get-Name)", $(Get-Word)]
"@)).Raw | Should -Be $source
    }
    It 'control: a pwsh command string a hook test classifies as data' {
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines @"
    $(Get-Name) = '$(Get-PowerShell) -$(Get-Name) "{}" -$(Get-Name) "$(Get-Word)"'.format($(Get-Word))
"@ | Should -BeNullOrEmpty
    }
    It 'control: a launch quoted inside a string continuation' {
        $lines = @(@"
    $(Get-Word) = ("$(Get-Word)"
"@, @"
               "    $(Get-Word).$(Get-Word)(['$(Get-PowerShell)', '-$(Get-Name)', '-$(Get-Name)', '$(Get-Name)-$(Get-Name)'])")
"@)
        Get-LanguageRow -Extension $script:pythonModuleExtension -Lines $lines | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestLanguageLaunchLine in PowerShell' {
    It 'must-fire: python in command position launches another language' {
        $through = @("`$$(Get-Word) = `$$(Get-Word)", (@"
& $(Get-Python) `$$(Get-Word) --$(Get-Word)
"@))
        (Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines $through).Line | Should -Be $through.Count
    }
    It 'must-fire: Start-Process node launches another language' {
        (Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines ($source = @"
$($script:startProcessCommand) $($script:filePathParameter) $($script:nodeProgram) -ArgumentList `$$(Get-Word)
"@)).Raw | Should -Be $source
    }
    It 'control: python named inside a string launches nothing' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = "$(Get-Word) $(Get-Python) $(Get-Word)"
"@ | Should -BeNullOrEmpty
    }
    It 'control: python inside a here-string launches nothing' {
        $lines = @("`$$(Get-Word) = @`"", "$(Get-Python) $(Get-Word)$($script:pythonModuleExtension)", "`"@")
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines $lines | Should -BeNullOrEmpty
    }
    It 'control: pwsh in a PowerShell test is its own language' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
& $(Get-PowerShell) -$(Get-Name) `$$(Get-Word)
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a PowerShell test assigning python output' {
        (Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines ($source = @"
`$$(Get-Word) = $(Get-Python) (Join-Path `$PSScriptRoot '$(Get-Word)$($script:pythonModuleExtension)') $(Get-Word)
"@)).Raw | Should -Be $source
    }
    It 'control: python inside a quoted assignment' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = { param(`$$(Get-Word)) `$$(Get-Word).$(Get-Name)[$(Get-GeneratedNumber)].$(Get-Name) = '$(Get-Python) $(Get-Word)\$(Get-Word)$($script:pythonModuleExtension)' }
"@ | Should -BeNullOrEmpty
    }
    It 'control: python inside a quoted regex' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = `$$(Get-Word) -replace "\($(Get-Python) \($(Get-Name) '$(Get-Word)'\)", '($(Get-Name) `$$(Get-Word))'
"@ | Should -BeNullOrEmpty
    }
    It 'control: python as quoted fixture data' {
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
`$$(Get-Word) = @{ $(Get-Name) = '$(Get-Python)'; $(Get-Name) = '$(Get-Word)$($script:pythonModuleExtension)' }
"@ | Should -BeNullOrEmpty
    }
    It 'control: a variable named python' {
        $python = Get-Python
        Get-LanguageRow -Extension $script:powerShellScriptExtension -Lines @"
foreach (`$$python in `$$python$(Get-Name)) { `$null = `$$python }
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestLanguageLaunchLine in TypeScript and C#' {
    It 'must-fire: a node launch of python in a TypeScript test (<_>)' -ForEach @($script:nodeLaunchFunctions) {
        (Get-LanguageRow -Extension (Get-NodeExtension) -Lines ($source = @"
const $(Get-Word) = $($_)('$(Get-Python)', [$(Get-Word)]);
"@)).Raw | Should -Be $source
    }
    It 'control: spawn of node in a TypeScript test is its own language' {
        Get-LanguageRow -Extension (Get-NodeExtension) -Lines @"
const $(Get-Word) = $(Get-NodeLaunch)('$($script:nodeProgram)', [$(Get-Word)]);
"@ | Should -BeNullOrEmpty
    }
    It 'control: a node launch of another program' {
        Get-LanguageRow -Extension (Get-NodeExtension) -Lines @"
const $(Get-Word) = $(Get-NodeLaunch)('$(Get-Word) $(Get-Word)');
"@ | Should -BeNullOrEmpty
    }
    It 'control: a C# ProcessStartInfo initializer naming dotnet' {
        Get-LanguageRow -Extension $script:csharpSourceExtension -Lines @"
var $(Get-Word) = $($script:newKeyword) $($script:processStartInfoType) { $($script:fileNameProperty) = "$($script:dotnetProgram)" };
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a C# ProcessStartInfo for pwsh' {
        (Get-LanguageRow -Extension $script:csharpSourceExtension -Lines ($source = @"
var $(Get-Word) = $($script:newKeyword) $($script:processStartInfoType)("$(Get-PowerShell)");
"@)).Raw | Should -Be $source
    }
    It 'control: a C# ProcessStartInfo for dotnet is its own language' {
        Get-LanguageRow -Extension $script:csharpSourceExtension -Lines @"
var $(Get-Word) = $($script:newKeyword) $($script:processStartInfoType)("$($script:dotnetProgram)");
"@ | Should -BeNullOrEmpty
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
            @([string[]]::new($Count) | ForEach-Object { [pscustomobject]@{ Line = (Get-GeneratedNumber); Raw = "$(Get-Python) $(Get-Word)$($script:pythonModuleExtension)"; Language = $script:powerShellLanguage } })
        }
        $script:noLaunches = @()
    }
    It 'control: the integration tier crosses once at its entry contract, one row of each sign' {
        @(Select-TestLanguageViolation -Area $script:scanIntegrationArea -Findings (Get-FixtureFinding -Count $script:integrationEntryCrossings)) | Should -BeNullOrEmpty
    }
    It 'must-fire: an integration file that launches the other language per case' {
        $findings = Get-FixtureFinding -Count ($script:integrationEntryCrossings + (Get-GeneratedNumber))
        (Select-TestLanguageViolation -Area $script:scanIntegrationArea -Findings $findings).Raw | Should -Be $findings.Raw
    }
    It 'must-fire: a unit file that crosses even once' {
        $finding = [pscustomobject]@{ Line = (Get-GeneratedNumber); Raw = (Get-Word); Language = $script:powerShellLanguage }
        (Select-TestLanguageViolation -Area $script:scanUnitArea -Findings $finding).Raw | Should -Be $finding.Raw
    }
    It 'control: a Python file that starts no process holds its argv lists as data' {
        $finding = [pscustomobject]@{ Line = (Get-GeneratedNumber); Raw = (Get-Word); Language = $script:powerShellLanguage }
        Select-TestLanguageViolation -Area $script:scanUnitArea -Findings $finding -Extension $script:pythonModuleExtension -Launches $script:noLaunches.Count | Should -BeNullOrEmpty
    }
    It 'must-fire: a Python file that starts a process launches the argv list' {
        $finding = [pscustomobject]@{ Line = (Get-GeneratedNumber); Raw = (Get-Word); Language = $script:powerShellLanguage }
        (Select-TestLanguageViolation -Area $script:scanUnitArea -Findings $finding -Extension $script:pythonModuleExtension -Launches (Get-GeneratedNumber)).Raw | Should -Be $finding.Raw
    }
    It 'must-fire: a PowerShell file is judged by its own lines whatever its launch count' {
        $finding = [pscustomobject]@{ Line = (Get-GeneratedNumber); Raw = (Get-Word); Language = $script:powerShellLanguage }
        (Select-TestLanguageViolation -Area $script:scanUnitArea -Findings $finding -Extension $script:powerShellScriptExtension -Launches $script:noLaunches.Count).Raw | Should -Be $finding.Raw
    }
}

Describe 'Test-TestLanguageExtension' {
    It 'must-find: every language the rule reads' {
        $read = @($script:pythonModuleExtension, $script:csharpSourceExtension) + $script:powerShellExtensions + $script:scriptExtensions
        @($read | Where-Object { Test-TestLanguageExtension -Extension $_ }) | Should -HaveCount $read.Count
    }
    It 'control: a language the rule does not read' {
        Test-TestLanguageExtension -Extension ".$(Get-Word)" | Should -BeFalse
    }
}
