BeforeAll {
    $rules = Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules'
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    foreach ($name in 'RuleScope', 'TestDataRules', 'TestBodyRules', 'CSharpLineRules', 'StringTypeRules', 'TypeScriptLineRules', 'TimeoutRules', 'CssRules',
        'FleetLiteralRules', 'WhereItRunsRules', 'RetiredWordRules', 'PesterParallelRules', 'UnitIsolationRules', 'OnePlaceRules', 'LocalRunRules',
        'TestSkipRules', 'TestLanguageRules', 'TestTierRules', 'RuleDispatch') {
        . (Join-Path $rules "$name.ps1")
    }
    Mock Test-GateFile { throw 'a dispatch row reads no file' }
    Mock Read-GateFileText { throw 'a dispatch row reads no file' }
    Mock Read-GateFileLine { throw 'a dispatch row reads no file' }

    $script:root = 'C:\{0}' -f (Get-LowercaseToken)
    $script:repo = Get-UppercaseToken

    function Get-Entry([string]$Rel, [string]$Repo = $script:repo) {
        ConvertTo-RuleFileEntry -File ([IO.FileInfo]('{0}\{1}\{2}' -f $script:root, $Repo, $Rel)) -WorkspaceRoot $script:root -RepoPath $null -Repo $null
    }

    function Get-ProductionEntry([string]$Extension = '.ps1') {
        Get-Entry -Rel ('src\{0}{1}' -f (Get-LowercaseToken), $Extension)
    }

    function Get-TestEntry([string]$Extension = '.py') {
        Get-Entry -Rel ('tests\test_{0}{1}' -f (Get-LowercaseToken), $Extension)
    }

    function Get-Finding {
        [pscustomobject]@{ Line = Get-GeneratedNumber; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken; Raw = Get-LowercaseToken }
    }

    $script:lines = @((Get-LowercaseToken), (Get-LowercaseToken))
    $script:readLines = { $script:lines }
}

Describe 'ConvertTo-RuleFindingRow' {
    It 'must-row: a finding under the entry, its rule and its line' {
        $entry = Get-ProductionEntry
        $finding = Get-Finding
        $row = ConvertTo-RuleFindingRow -Entry $entry -RuleNumber 28 -Finding $finding
        '{0}|{1}|{2}|{3}|{4}|{5}|{6}' -f $row.Repo, $row.Path, $row.Line, $row.Rule, $row.Category, $row.Disposition, $row.Snippet |
            Should -Be ('{0}|{1}|{2}|28|{3}|{4}|{5}' -f $entry.Repo, $entry.Rel, $finding.Line, $finding.Category, $finding.Disposition, $finding.Raw)
    }
}

Describe 'Get-CatalogFileRow' {
    BeforeAll {
        $script:csharp = [pscustomobject]@{ Rule = 1; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:typescript = [pscustomobject]@{ Rule = 1; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:inline = [pscustomobject]@{ Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:timeout = [pscustomobject]@{ Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:body = [pscustomobject]@{ Line = Get-GeneratedNumber; Area = Get-LowercaseToken; Rule = 12; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken; Raw = Get-LowercaseToken }
        $script:data = [pscustomobject]@{ Repo = $script:repo; Path = Get-LowercaseToken; Line = Get-GeneratedNumber; Rule = 11 }
        Mock Get-TestBodyFinding { }
        Mock Initialize-TestDataFileState { }
        Mock Get-CSharpLineContextTable { [pscustomobject]@{ Continuation = @{}; PrefixBefore = @{} } }
        Mock Get-BasePassThroughLoggerParameterSet { }
        Mock Get-ParsedStringLocalTable { }
        Mock Get-CSharpCatalogLineFinding { $script:csharp } -ParameterFilter { $Raw -eq $script:lines[1] }
        Mock Get-CSharpCatalogLineFinding { }
        Mock Get-TypeScriptLineFinding { $script:typescript }
        Mock Get-ComponentInlineStyleFinding { $script:inline }
        Mock Get-TimeoutFinding { $script:timeout }
        Mock Get-TestDataFileFinding { }

        function Get-FileRow([string]$Extension, [int[]]$Rules, [string]$Area = 'prod', [string[]]$Lines = $script:lines, [scriptblock]$StringFacts = { }) {
            $rel = '{0}\src\{1}{2}' -f $script:repo, (Get-LowercaseToken), $Extension
            @(Get-CatalogFileRow -Repo $script:repo -Rel $rel -Area $Area -FullName "$script:root\$rel" -Extension $Extension -Text ($Lines -join "`n") -Rules $Rules -StringFacts $StringFacts)
        }
    }

    It 'must-row: a C# line finding lands on its own line' {
        $row = Get-FileRow -Extension '.cs' -Rules 1
        '{0}|{1}|{2}' -f $row.Line, $row.Category, $row.Snippet | Should -Be ('2|{0}|{1}' -f $script:csharp.Category, $script:lines[1])
    }
    It 'must-ask: a C# file under rule 2 reads its repo string facts' {
        $script:asked = 0
        $null = Get-FileRow -Extension '.cs' -Rules 2 -StringFacts { $script:asked++ }
        $script:asked | Should -Be 1
    }
    It 'control: a C# file without rule 2 reads no string facts' {
        $script:asked = 0
        $null = Get-FileRow -Extension '.cs' -Rules 1 -StringFacts { $script:asked++ }
        $script:asked | Should -Be 0
    }
    It 'control: a TypeScript file under rule 2 reads no string facts' {
        $script:asked = 0
        $null = Get-FileRow -Extension '.ts' -Rules 2 -StringFacts { $script:asked++ }
        $script:asked | Should -Be 0
    }
    It 'must-row: a TypeScript line finding under its own rule' {
        @(Get-FileRow -Extension '.ts' -Rules 1).Category | Should -Be @($script:typescript.Category, $script:typescript.Category)
    }
    It 'must-row: an inline styles finding under rule 14' {
        @(Get-FileRow -Extension '.ts' -Rules 14 | Where-Object Rule -EQ 14).Category | Should -Be @($script:inline.Category, $script:inline.Category)
    }
    It 'control: no inline styles finding without rule 14' {
        @(Get-FileRow -Extension '.ts' -Rules 1 | Where-Object Rule -EQ 14) | Should -BeNullOrEmpty
    }
    It 'control: no inline styles finding for a C# file' {
        @(Get-FileRow -Extension '.cs' -Rules 14 | Where-Object Rule -EQ 14) | Should -BeNullOrEmpty
    }
    It 'must-row: a timeout finding under rule 17 in a file of any language' {
        @(Get-FileRow -Extension '.py' -Rules 17).Category | Should -Be @($script:timeout.Category, $script:timeout.Category)
    }
    It 'control: no timeout finding without rule 17' {
        @(Get-FileRow -Extension '.py' -Rules 1) | Should -BeNullOrEmpty
    }
    It 'control: a blank line is judged by no line rule' {
        $null = Get-FileRow -Extension '.cs' -Rules 1 -Lines @($script:lines[0], ' ')
        Should -Invoke Get-CSharpCatalogLineFinding -Times 1 -Exactly
    }
    It 'must-pass: a test body finding keeps its own line and area' {
        Mock Get-TestBodyFinding { $script:body }
        $row = Get-FileRow -Extension '.py' -Rules 12
        '{0}|{1}|{2}' -f $row.Line, $row.Area, $row.Rule | Should -Be ('{0}|{1}|12' -f $script:body.Line, $script:body.Area)
    }
    It 'must-pass: the test-data findings of the file' {
        Mock Get-TestDataFileFinding { $script:data }
        (Get-FileRow -Extension '.py' -Rules 11).Path | Should -Be $script:data.Path
    }
    It 'must-sweep: a file in a test area sweeps its test data' {
        $null = Get-FileRow -Extension '.cs' -Rules 11 -Area 'test-unit'
        Should -Invoke Initialize-TestDataFileState -ParameterFilter { $SweepsTestData } -Times 1 -Exactly
    }
    It 'control: a production file sweeps no test data' {
        $null = Get-FileRow -Extension '.cs' -Rules 11
        Should -Invoke Initialize-TestDataFileState -ParameterFilter { -not $SweepsTestData } -Times 1 -Exactly
    }
}

Describe 'Get-PythonCatalogRow' {
    BeforeAll {
        $script:body = [pscustomobject]@{ Line = Get-GeneratedNumber; Area = Get-LowercaseToken; Rule = 12; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken; Raw = Get-LowercaseToken }
        $script:data = [pscustomobject]@{ Path = Get-LowercaseToken; Rule = 11 }
        Mock Get-TestBodyFinding { $script:body }
        Mock Get-TestDataFileFinding { $script:data }
        $script:pyRel = '{0}\tests\test_{1}.py' -f $script:repo, (Get-LowercaseToken)
    }

    It 'must-row: a Python test body finding' {
        (Get-PythonCatalogRow -Repo $script:repo -Rel $script:pyRel -Lines $script:lines -Rules 12).Category | Should -Be $script:body.Category
    }
    It 'must-row: the rule 11 findings of a Python file under rule 11' {
        @(Get-PythonCatalogRow -Repo $script:repo -Rel $script:pyRel -Lines $script:lines -Rules 11 | Where-Object Rule -EQ 11).Path | Should -Be $script:data.Path
    }
    It 'control: no rule 11 scan of a Python file without rule 11' {
        $null = Get-PythonCatalogRow -Repo $script:repo -Rel $script:pyRel -Lines $script:lines -Rules 12
        Should -Invoke Get-TestDataFileFinding -Times 0 -Exactly
    }
}

Describe 'Get-StyleFileRow' {
    BeforeAll {
        $script:style = Get-Finding
        Mock Get-StyleFileFinding { $script:style }
        $script:readText = { $script:lines -join "`n" }
    }

    It 'must-row: a stylesheet under rule 14' {
        (Get-StyleFileRow -Entries @(Get-ProductionEntry -Extension '.css') -ReadText $script:readText).Rule | Should -Be 14
    }
    It 'control: a stylesheet under wwwroot\lib is vendored' {
        Get-StyleFileRow -Entries @(Get-Entry -Rel ('wwwroot\lib\{0}.css' -f (Get-LowercaseToken))) -ReadText $script:readText | Should -BeNullOrEmpty
    }
    It 'control: a script is no markup file' {
        Get-StyleFileRow -Entries @(Get-ProductionEntry) -ReadText $script:readText | Should -BeNullOrEmpty
    }
}

Describe 'Get-FleetLiteralRow' {
    BeforeAll {
        $script:fleet = Get-Finding
        $script:private = Get-UppercaseToken
        Mock Test-FleetPublicRepo { $Repo -eq $script:repo }
        Mock Get-FleetFileFinding { $script:fleet }
        Mock Get-FleetRepoPath { $Paths -join '|' }
    }

    It 'must-row: a file of a public repo under rule 29' {
        (Get-FleetLiteralRow -Entries @(Get-ProductionEntry) -RepoEntries @() -Terms $null -ReadLines $script:readLines).Rule | Should -Be 29
    }
    It 'control: a file of a private repo' {
        $entry = Get-Entry -Rel ('src\{0}.ps1' -f (Get-LowercaseToken)) -Repo $script:private
        Get-FleetLiteralRow -Entries @($entry) -RepoEntries @() -Terms $null -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-hand: the paths of its own repo, relative to its root' {
        $entry = Get-ProductionEntry
        $other = Get-Entry -Rel ('src\{0}.ps1' -f (Get-LowercaseToken)) -Repo $script:private
        $null = Get-FleetLiteralRow -Entries @($entry) -RepoEntries @($entry, $other) -Terms $null -ReadLines $script:readLines
        Should -Invoke Get-FleetFileFinding -ParameterFilter { $RepoPaths -eq $entry.Rel.Substring($script:repo.Length + 1) -and $RelativeFolder -eq 'src' } -Times 1 -Exactly
    }
}

Describe 'Get-WhereItRunsRow' {
    BeforeAll {
        Mock Get-RepoClimbFinding { Get-Finding }
        Mock Get-MachineBranchFinding { Get-Finding }
    }

    It 'must-row: rules 27 and 28 over a production script' {
        @(Get-WhereItRunsRow -Entries @(Get-ProductionEntry) -Rules 27, 28 -ReadLines $script:readLines).Rule | Should -Be @(27, 28)
    }
    It 'control: rule 28 alone asks no climb' {
        $null = Get-WhereItRunsRow -Entries @(Get-ProductionEntry) -Rules 28 -ReadLines $script:readLines
        Should -Invoke Get-RepoClimbFinding -Times 0 -Exactly
    }
    It 'must-hand: the depth of the file under its repo root' {
        $null = Get-WhereItRunsRow -Entries @(Get-Entry -Rel ('src\{0}\{1}.ps1' -f (Get-LowercaseToken), (Get-LowercaseToken))) -Rules 27 -ReadLines $script:readLines
        Should -Invoke Get-RepoClimbFinding -ParameterFilter { $Depth -eq 2 } -Times 1 -Exactly
    }
    It 'control: a test file of a production folder' {
        Get-WhereItRunsRow -Entries @(Get-TestEntry) -Rules 27, 28 -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a markdown file holds no code' {
        Get-WhereItRunsRow -Entries @(Get-ProductionEntry -Extension '.md') -Rules 27, 28 -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-RetiredWordRow' {
    BeforeAll {
        $script:word = Get-LowercaseToken
        Mock ConvertTo-RetiredWord { $script:word }
        Mock Get-RetiredWordLine { Get-Finding } -ParameterFilter { $Word -eq $script:word }
    }

    It 'must-row: a retired word in a repo that retires it' {
        (Get-RetiredWordRow -Entries @(Get-ProductionEntry) -Exists { $true } -Read { } -ReadLines $script:readLines).Rule | Should -Be 26
    }
    It 'must-read: the settings file at the repo root' {
        $script:asked = $null
        $null = Get-RetiredWordRow -Entries @(Get-ProductionEntry) -Exists { $script:asked = $args[0]; $true } -Read { } -ReadLines $script:readLines
        $script:asked | Should -Be ('{0}\{1}\{2}' -f $script:root, $script:repo, $script:retiredWordSettingsFile)
    }
    It 'control: a repo with no settings file' {
        Get-RetiredWordRow -Entries @(Get-ProductionEntry) -Exists { $false } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a file the rule does not read' {
        Get-RetiredWordRow -Entries @(Get-ProductionEntry -Extension '.cs') -Exists { $true } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-PesterParallelRow' {
    BeforeAll {
        $script:step = Get-LowercaseToken
        Mock Get-PesterParallelStep { $script:step }
        Mock Get-PesterParallelFinding { Get-Finding }
        $script:suiteName = '{0}.Tests.ps1' -f (Get-UppercaseToken)
    }

    It 'must-row: a Pester suite of a repo with a Pester step' {
        (Get-PesterParallelRow -Entries @(Get-Entry -Rel "Tests\$script:suiteName") -Exists { $true } -Read { } -ReadLines $script:readLines).Rule | Should -Be 25
    }
    It 'must-hand: the suite path from the repo root with forward slashes' {
        $null = Get-PesterParallelRow -Entries @(Get-Entry -Rel "Tests\$script:suiteName") -Exists { $true } -Read { } -ReadLines $script:readLines
        Should -Invoke Get-PesterParallelFinding -ParameterFilter { $Suite -eq "Tests/$script:suiteName" } -Times 1 -Exactly
    }
    It 'control: a script that is no Pester suite' {
        Get-PesterParallelRow -Entries @(Get-ProductionEntry) -Exists { $true } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a repo with no gate manifest' {
        Get-PesterParallelRow -Entries @(Get-Entry -Rel "Tests\$script:suiteName") -Exists { $false } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-UnitIsolationRow' {
    BeforeAll {
        $script:source = '{0}.ps1' -f (Get-UppercaseToken)
        $script:sourceLines = @((Get-LowercaseToken), (Get-LowercaseToken))
        Mock Get-UnitIsolationKind { 'powershell-unit-test' }
        Mock Get-UnitIsolationLine { Get-Finding }
        Mock Get-PowerShellDotSource { [pscustomobject]@{ Name = $script:source; Line = 1 } }
        Mock Get-PowerShellAdapterReachFinding { }
        $script:readByName = { if ($args[0].File.Name -eq $script:source) { $script:sourceLines } else { $script:lines } }
    }

    It 'must-row: a file of a kind rule 24 judges' {
        (Get-UnitIsolationRow -Entries @(Get-ProductionEntry) -ReadLines $script:readLines).Rule | Should -Be 24
    }
    It 'control: a file of no kind' {
        Mock Get-UnitIsolationKind { }
        Get-UnitIsolationRow -Entries @(Get-ProductionEntry) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a markdown file is no code' {
        Get-UnitIsolationRow -Entries @(Get-ProductionEntry -Extension '.md') -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-hand: the lines of a dot-sourced file in the same repo' {
        Mock Get-UnitIsolationKind { }
        Mock Get-UnitIsolationKind { 'powershell-unit-test' } -ParameterFilter { $Name -like 'test_*' }
        $null = Get-UnitIsolationRow -Entries @((Get-TestEntry -Extension '.ps1'), (Get-Entry -Rel "src\$script:source")) -ReadLines $script:readByName
        Should -Invoke Get-PowerShellAdapterReachFinding -ParameterFilter { ($Sources[$script:source] -join '|') -eq ($script:sourceLines -join '|') } -Scope It
    }
    It 'control: a file of that name in another repo is not handed' {
        Mock Get-UnitIsolationKind { }
        Mock Get-UnitIsolationKind { 'powershell-unit-test' } -ParameterFilter { $Name -like 'test_*' }
        $null = Get-UnitIsolationRow -Entries @((Get-TestEntry -Extension '.ps1'), (Get-Entry -Rel "src\$script:source" -Repo (Get-UppercaseToken))) -ReadLines $script:readByName
        Should -Invoke Get-PowerShellAdapterReachFinding -ParameterFilter { $Sources.ContainsKey($script:source) } -Times 0 -Exactly -Scope It
    }
}

Describe 'Get-OnePlaceRow' {
    BeforeAll {
        $script:value = Get-LowercaseToken
        Mock ConvertTo-OnePlaceValue { $script:value }
        Mock Test-OnePlaceFile { $true }
        Mock Get-OnePlaceSpellingLine { Get-Finding }
    }

    It 'must-row: a production file of a repo declaring a value' {
        (Get-OnePlaceRow -Entries @(Get-ProductionEntry) -Exists { $true } -Read { } -ReadLines $script:readLines).Rule | Should -Be 23
    }
    It 'control: a test file' {
        Get-OnePlaceRow -Entries @(Get-TestEntry) -Exists { $true } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a value that does not judge the file' {
        Mock Test-OnePlaceFile { $false }
        Get-OnePlaceRow -Entries @(Get-ProductionEntry) -Exists { $true } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-LocalRunRow' {
    BeforeAll {
        Mock Get-LocalRunFileFinding { Get-Finding }
    }

    It 'must-row: a file rule 22 reads' {
        Mock Test-LocalRunFile { $true }
        (Get-LocalRunRow -Entries @(Get-ProductionEntry) -ReadLines $script:readLines).Rule | Should -Be 22
    }
    It 'control: a file rule 22 does not read' {
        Mock Test-LocalRunFile { $false }
        Get-LocalRunRow -Entries @(Get-ProductionEntry) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestSkipRow' {
    BeforeAll {
        Mock Get-TestSkipLine { Get-Finding }
    }

    It 'must-row: a test file under rule 21' {
        (Get-TestSkipRow -Entries @(Get-TestEntry) -ReadLines $script:readLines).Rule | Should -Be 21
    }
    It 'control: a production file is no test to skip' {
        Get-TestSkipRow -Entries @(Get-ProductionEntry -Extension '.py') -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestLanguageRow' {
    BeforeAll {
        Mock Get-TestLanguageFileFinding { Get-Finding }
    }

    It 'must-row: a test file under rule 19' {
        (Get-TestLanguageRow -Entries @(Get-TestEntry) -ReadLines $script:readLines).Rule | Should -Be 19
    }
    It 'control: a production file holds no test language' {
        Get-TestLanguageRow -Entries @(Get-ProductionEntry -Extension '.py') -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestTierRow' {
    BeforeAll {
        Mock Get-TestTierFinding { Get-Finding }
    }

    It 'must-row: a test file under rule 20' {
        (Get-TestTierRow -Entries @(Get-TestEntry) -ReadLines $script:readLines).Rule | Should -Be 20
    }
    It 'control: an end-to-end test is in no unit tier' {
        Get-TestTierRow -Entries @(Get-Entry -Rel ('e2e\{0}.spec.ts' -f (Get-LowercaseToken))) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}
