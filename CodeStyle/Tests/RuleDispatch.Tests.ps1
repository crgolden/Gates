Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleScope.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestBodyRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CSharpLineRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\StringTypeRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TypeScriptLineRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TimeoutRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CssRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\FleetLiteralRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\WhereItRunsRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RetiredWordRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PesterParallelRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\UnitIsolationRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\OnePlaceRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LocalRunRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestLanguageRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PowerShellTestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LoggingRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleDispatch.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleScope.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestBodyRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CSharpLineRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\StringTypeRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TypeScriptLineRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TimeoutRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CssRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\FleetLiteralRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\WhereItRunsRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RetiredWordRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PesterParallelRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\UnitIsolationRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\OnePlaceRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LocalRunRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestLanguageRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestTierRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PowerShellTestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LoggingRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleDispatch.ps1')
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Read-GateFileLine { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }

    $script:root =Join-Path $TestDrive (Get-LowercaseToken)
    $script:repo = Get-UppercaseToken

    function Get-Entry([string]$Rel, [string]$Repo = $script:repo) {
        ConvertTo-RuleFileEntry -Path (Join-Path -Path $script:root -ChildPath $Repo -AdditionalChildPath $Rel) -WorkspaceRoot $script:root -RepoPath $null -Repo $null
    }

    function Get-ProductionEntry([string]$Extension = $script:powerShellScriptExtension, [string]$Folder = (Get-LowercaseToken)) {
        Get-Entry -Rel (Join-Path $Folder "$(Get-LowercaseToken)$Extension")
    }

    function Get-LastWord([object[]]$Words) {
        $last = $null
        foreach ($word in $Words) { $last = $word }
        $last
    }

    function Get-TestEntry([string]$Extension = $script:pythonModuleExtension) {
        Get-Entry -Rel (Join-Path (Get-LastWord $script:pythonTestFolders) "$script:pythonTestPrefix$(Get-LowercaseToken)$Extension")
    }

    function Get-Finding {
        [pscustomobject]@{ Line = Get-GeneratedNumber; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken; Raw = Get-LowercaseToken }
    }

    $script:lines = @((Get-LowercaseToken), (Get-LowercaseToken))
    $script:readLines = { $script:lines }
    $script:unreadExtension = ".$(Get-LowercaseToken)"
    $script:mark = Get-LowercaseToken
}

Describe 'ConvertTo-RuleFindingRow' {
    It 'must-row: a finding under the entry, its rule and its line' {
        $entry = Get-ProductionEntry
        $finding = Get-Finding
        $row = ConvertTo-RuleFindingRow -Entry $entry -RuleNumber $script:machineBranchRule -Finding $finding
        @($row.Repo, $row.Path, $row.Line, $row.Rule, $row.Category, $row.Disposition, $row.Snippet) |
            Should -Be @($entry.Repo, $entry.Rel, $finding.Line, $script:machineBranchRule, $finding.Category, $finding.Disposition, $finding.Raw)
    }
}

Describe 'Get-CatalogFileRow' {
    BeforeAll {
        $script:csharp = [pscustomobject]@{ Rule = $script:emptyStringRule; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:typescript = [pscustomobject]@{ Rule = $script:emptyStringRule; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:inline = [pscustomobject]@{ Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:timeout = [pscustomobject]@{ Category = Get-LowercaseToken; Disposition = Get-LowercaseToken }
        $script:body = [pscustomobject]@{ Line = Get-GeneratedNumber; Area = Get-LowercaseToken; Rule = $script:testLogicRule; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken; Raw = Get-LowercaseToken }
        $script:data = [pscustomobject]@{ Repo = $script:repo; Path = Get-LowercaseToken; Line = Get-GeneratedNumber; Rule = $script:testDataRule }
        $null, $script:flaggedLine = $script:lines
        Mock Get-TestBodyFinding { }
        Mock Initialize-TestDataFileState { }
        Mock Get-CSharpLineContextTable { [pscustomobject]@{ Continuation = @{}; PrefixBefore = @{} } }
        Mock Get-BasePassThroughLoggerParameterSet { }
        Mock Get-ParsedStringLocalTable { }
        Mock Get-CSharpCatalogLineFinding { $script:csharp } -ParameterFilter { $Raw -eq $script:flaggedLine }
        Mock Get-CSharpCatalogLineFinding { }
        Mock Get-TypeScriptLineFinding { $script:typescript }
        Mock Get-ComponentInlineStyleFinding { $script:inline }
        Mock Get-TimeoutFinding { $script:timeout }
        Mock Get-TestDataFileFinding { }

        function Get-FileRow([string]$Extension, [int[]]$Rules, [string]$Area = $script:scanProductionArea, [string[]]$Lines = $script:lines, [scriptblock]$StringFacts = { }) {
            $rel = Join-Path -Path $script:repo -ChildPath (Get-LowercaseToken) -AdditionalChildPath "$(Get-LowercaseToken)$Extension"
            @(Get-CatalogFileRow -Repo $script:repo -Rel $rel -Area $Area -FullName (Join-Path $script:root $rel) -Extension $Extension -Text ($Lines -join "`n") -Rules $Rules -StringFacts $StringFacts)
        }
    }

    It 'must-row: a C# line finding lands on its own line' {
        $row = Get-FileRow -Extension $script:csharpSourceExtension -Rules $script:emptyStringRule
        @($row.Line, $row.Category, $row.Snippet) | Should -Be @($script:lines.Count, $script:csharp.Category, $script:flaggedLine)
    }
    It 'must-ask: a C# file under rule 2 reads its repo string facts' {
        $script:asked = [Collections.Generic.List[string]]::new()
        $null = Get-FileRow -Extension $script:csharpSourceExtension -Rules $script:stringTypeRule -StringFacts { $script:asked.Add($script:mark) }
        $script:asked | Should -Be $script:mark
    }
    It 'control: a C# file without rule 2 reads no string facts' {
        $script:asked = [Collections.Generic.List[string]]::new()
        $null = Get-FileRow -Extension $script:csharpSourceExtension -Rules $script:emptyStringRule -StringFacts { $script:asked.Add($script:mark) }
        $script:asked | Should -BeNullOrEmpty
    }
    It 'control: a TypeScript file under rule 2 reads no string facts' {
        $script:asked = [Collections.Generic.List[string]]::new()
        $null = Get-FileRow -Extension $script:typeScriptExtension -Rules $script:stringTypeRule -StringFacts { $script:asked.Add($script:mark) }
        $script:asked | Should -BeNullOrEmpty
    }
    It 'must-row: a TypeScript line finding under its own rule' {
        @(Get-FileRow -Extension $script:typeScriptExtension -Rules $script:emptyStringRule).Category | Should -Be @($script:typescript.Category, $script:typescript.Category)
    }
    It 'must-row: an inline styles finding under rule 14' {
        @(Get-FileRow -Extension $script:typeScriptExtension -Rules $script:styleRule | Where-Object Rule -EQ $script:styleRule).Category |
            Should -Be @($script:inline.Category, $script:inline.Category)
    }
    It 'control: no inline styles finding without rule 14' {
        @(Get-FileRow -Extension $script:typeScriptExtension -Rules $script:emptyStringRule | Where-Object Rule -EQ $script:styleRule) | Should -BeNullOrEmpty
    }
    It 'control: no inline styles finding for a C# file' {
        @(Get-FileRow -Extension $script:csharpSourceExtension -Rules $script:styleRule | Where-Object Rule -EQ $script:styleRule) | Should -BeNullOrEmpty
    }
    It 'must-row: a timeout finding under rule 17 in a file of any language' {
        @(Get-FileRow -Extension $script:pythonModuleExtension -Rules $script:timeoutRule).Category | Should -Be @($script:timeout.Category, $script:timeout.Category)
    }
    It 'control: no timeout finding without rule 17' {
        @(Get-FileRow -Extension $script:pythonModuleExtension -Rules $script:emptyStringRule) | Should -BeNullOrEmpty
    }
    It 'control: a blank line is judged by no line rule' {
        $first, $null = $script:lines
        $script:judged = [Collections.Generic.List[string]]::new()
        Mock Get-CSharpCatalogLineFinding { $script:judged.Add($Raw) }
        $null = Get-FileRow -Extension $script:csharpSourceExtension -Rules $script:emptyStringRule -Lines @($first, ' ')
        $script:judged | Should -Be $first
    }
    It 'must-pass: a test body finding keeps its own line and area' {
        Mock Get-TestBodyFinding { $script:body }
        $row = Get-FileRow -Extension $script:pythonModuleExtension -Rules $script:testLogicRule
        @($row.Line, $row.Area, $row.Rule) | Should -Be @($script:body.Line, $script:body.Area, $script:testLogicRule)
    }
    It 'must-pass: the test-data findings of the file' {
        Mock Get-TestDataFileFinding { $script:data }
        (Get-FileRow -Extension $script:pythonModuleExtension -Rules $script:testDataRule).Path | Should -Be $script:data.Path
    }
    It 'must-sweep: a file in a test area sweeps its test data' {
        $script:sweeps = [Collections.Generic.List[bool]]::new()
        Mock Initialize-TestDataFileState { $script:sweeps.Add([bool]$SweepsTestData) }
        $null = Get-FileRow -Extension $script:csharpSourceExtension -Rules $script:testDataRule -Area $script:scanUnitArea
        $script:sweeps | Should -Be $true
    }
    It 'control: a production file sweeps no test data' {
        $script:sweeps = [Collections.Generic.List[bool]]::new()
        Mock Initialize-TestDataFileState { $script:sweeps.Add([bool]$SweepsTestData) }
        $null = Get-FileRow -Extension $script:csharpSourceExtension -Rules $script:testDataRule
        $script:sweeps | Should -Be $false
    }
}

Describe 'Get-PythonCatalogRow' {
    BeforeAll {
        $script:body = [pscustomobject]@{ Line = Get-GeneratedNumber; Area = Get-LowercaseToken; Rule = $script:testLogicRule; Category = Get-LowercaseToken; Disposition = Get-LowercaseToken; Raw = Get-LowercaseToken }
        $script:data = [pscustomobject]@{ Path = Get-LowercaseToken; Rule = $script:testDataRule }
        Mock Get-TestBodyFinding { $script:body }
        Mock Get-TestDataFileFinding { $script:data }
        $script:pyRel = Join-Path -Path $script:repo -ChildPath (Get-LastWord $script:pythonTestFolders) -AdditionalChildPath "$script:pythonTestPrefix$(Get-LowercaseToken)$script:pythonModuleExtension"
    }

    It 'must-row: a Python test body finding' {
        (Get-PythonCatalogRow -Repo $script:repo -Rel $script:pyRel -Lines $script:lines -Rules $script:testLogicRule).Category | Should -Be $script:body.Category
    }
    It 'must-row: the rule 11 findings of a Python file under rule 11' {
        @(Get-PythonCatalogRow -Repo $script:repo -Rel $script:pyRel -Lines $script:lines -Rules $script:testDataRule | Where-Object Rule -EQ $script:testDataRule).Path | Should -Be $script:data.Path
    }
    It 'control: no rule 11 scan of a Python file without rule 11' {
        $null = Get-PythonCatalogRow -Repo $script:repo -Rel $script:pyRel -Lines $script:lines -Rules $script:testLogicRule
        Should -Not -Invoke Get-TestDataFileFinding
    }
}

Describe 'Get-StyleFileRow' {
    BeforeAll {
        $script:style = Get-Finding
        Mock Get-StyleFileFinding { $script:style }
        $script:readText = { $script:lines -join "`n" }
    }

    It 'must-row: a stylesheet under rule 14' {
        (Get-StyleFileRow -Entries @(Get-ProductionEntry -Extension $script:cssExtension) -ReadText $script:readText).Rule | Should -Be $script:styleRule
    }
    It 'control: a stylesheet under wwwroot\lib is vendored' {
        Get-StyleFileRow -Entries @(Get-Entry -Rel (Join-Path -Path $script:webRootFolder -ChildPath $script:libraryFolder -AdditionalChildPath "$(Get-LowercaseToken)$script:cssExtension")) -ReadText $script:readText |
            Should -BeNullOrEmpty
    }
    It 'control: a script is no markup file' {
        Get-StyleFileRow -Entries @(Get-ProductionEntry) -ReadText $script:readText | Should -BeNullOrEmpty
    }
}

Describe 'Get-FleetManifestRow' {
    BeforeAll {
        function Show-GateConsoleLine([string]$Text) { }
        Mock Show-GateConsoleLine { }
        Mock ConvertTo-FleetTerm { $script:terms }
        Mock Get-FleetLiteralRow { Get-Finding }
        $script:terms = Get-LowercaseToken
        $script:fleetEntries = { throw [InvalidOperationException]::new() }
    }

    It 'must-say: an unnamed manifest is named on the console' {
        $script:shown = [Collections.Generic.List[string]]::new()
        Mock Show-GateConsoleLine { $script:shown.Add($Text) }
        $null = Get-FleetManifestRow -Manifest $null -Entries $script:fleetEntries -RepoEntries $script:fleetEntries -ReadLines $script:readLines
        $script:shown | Should -Be ($script:fleetManifestUnnamed -f $script:fleetManifestVariable)
    }
    It 'control: an unnamed manifest judges no file' {
        Get-FleetManifestRow -Manifest $null -Entries $script:fleetEntries -RepoEntries $script:fleetEntries -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-throw: a named manifest that is absent' {
        $absent = Get-LowercaseToken
        Mock Test-GateFile { $false }
        { Get-FleetManifestRow -Manifest $absent -Entries $script:fleetEntries -RepoEntries $script:fleetEntries -ReadLines $script:readLines } |
            Should -Throw -ExpectedMessage ($script:fleetManifestAbsent -f $absent)
    }
    It 'must-hand: a named manifest''s terms to the rule' {
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { ConvertTo-Json @{ (Get-LowercaseToken) = (Get-LowercaseToken) } }
        $script:handedTerms = [Collections.Generic.List[object]]::new()
        Mock Get-FleetLiteralRow { $script:handedTerms.Add($Terms) }
        $null = Get-FleetManifestRow -Manifest (Get-LowercaseToken) -Entries { } -RepoEntries { } -ReadLines $script:readLines
        $script:handedTerms | Should -Be $script:terms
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
        (Get-FleetLiteralRow -Entries @(Get-ProductionEntry) -RepoEntries @() -Terms $null -ReadLines $script:readLines).Rule | Should -Be $script:fleetLiteralRule
    }
    It 'control: a file of a private repo' {
        $entry = Get-Entry -Rel (Join-Path (Get-LowercaseToken) "$(Get-LowercaseToken)$script:powerShellScriptExtension") -Repo $script:private
        Get-FleetLiteralRow -Entries @($entry) -RepoEntries @() -Terms $null -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-hand: the paths of its own repo, relative to its root' {
        $folder = Get-LowercaseToken
        $entry = Get-ProductionEntry -Folder $folder
        $other = Get-Entry -Rel (Join-Path (Get-LowercaseToken) "$(Get-LowercaseToken)$script:powerShellScriptExtension") -Repo $script:private
        $script:handed = [Collections.Generic.List[string]]::new()
        Mock Get-FleetFileFinding { $script:handed.Add("$RepoPaths $RelativeFolder") }
        $null = Get-FleetLiteralRow -Entries @($entry) -RepoEntries @($entry, $other) -Terms $null -ReadLines $script:readLines
        $script:handed | Should -Be "$([IO.Path]::GetRelativePath($script:repo, $entry.Rel)) $folder"
    }
}

Describe 'Get-WhereItRunsRow' {
    BeforeAll {
        Mock Get-RepoClimbFinding { Get-Finding }
        Mock Get-MachineBranchFinding { Get-Finding }
    }

    It 'must-row: rules 27 and 28 over a production script' {
        @(Get-WhereItRunsRow -Entries @(Get-ProductionEntry) -Rules $script:repoClimbRule, $script:machineBranchRule -ReadLines $script:readLines).Rule |
            Should -Be @($script:repoClimbRule, $script:machineBranchRule)
    }
    It 'control: rule 28 alone asks no climb' {
        $null = Get-WhereItRunsRow -Entries @(Get-ProductionEntry) -Rules $script:machineBranchRule -ReadLines $script:readLines
        Should -Not -Invoke Get-RepoClimbFinding
    }
    It 'must-hand: the depth of the file under its repo root' {
        $folders = @((Get-LowercaseToken), (Get-LowercaseToken))
        $top, $inner = $folders
        $rel = Join-Path -Path $top -ChildPath $inner -AdditionalChildPath "$(Get-LowercaseToken)$script:powerShellScriptExtension"
        $script:depths = [Collections.Generic.List[int]]::new()
        Mock Get-RepoClimbFinding { $script:depths.Add($Depth) }
        $null = Get-WhereItRunsRow -Entries @(Get-Entry -Rel $rel) -Rules $script:repoClimbRule -ReadLines $script:readLines
        $script:depths | Should -Be $folders.Count
    }
    It 'control: a test file of a production folder' {
        Get-WhereItRunsRow -Entries @(Get-TestEntry) -Rules $script:repoClimbRule, $script:machineBranchRule -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a file of an extension that holds no code, for where it runs' {
        Get-WhereItRunsRow -Entries @(Get-ProductionEntry -Extension $script:unreadExtension) -Rules $script:repoClimbRule, $script:machineBranchRule -ReadLines $script:readLines |
            Should -BeNullOrEmpty
    }
}

Describe 'Get-RetiredWordRow' {
    BeforeAll {
        $script:word = Get-LowercaseToken
        Mock ConvertTo-RetiredWord { $script:word }
        Mock Get-RetiredWordLine { Get-Finding } -ParameterFilter { $Word -eq $script:word }
    }

    It 'must-row: a retired word in a repo that retires it' {
        (Get-RetiredWordRow -Entries @(Get-ProductionEntry) -Exists { $true } -Read { } -ReadLines $script:readLines).Rule | Should -Be $script:retiredWordRule
    }
    It 'must-read: the settings file at the repo root' {
        $script:asked = $null
        $null = Get-RetiredWordRow -Entries @(Get-ProductionEntry) -Exists { param($path) $script:asked = $path; $true } -Read { } -ReadLines $script:readLines
        $script:asked | Should -Be (Join-Path -Path $script:root -ChildPath $script:repo -AdditionalChildPath $script:codeStyleSettingsFile)
    }
    It 'control: a repo with no settings file' {
        Get-RetiredWordRow -Entries @(Get-ProductionEntry) -Exists { $false } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a file the rule does not read' {
        Get-RetiredWordRow -Entries @(Get-ProductionEntry -Extension ".$(Get-LowercaseToken)") -Exists { $true } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-PesterParallelRow' {
    BeforeAll {
        $script:step = Get-LowercaseToken
        Mock Get-PesterParallelStep { $script:step }
        Mock Get-PesterParallelFinding { Get-Finding }
        $script:suiteName = "$(Get-UppercaseToken)$script:pesterSuiteMark$script:powerShellScriptExtension"
        $script:suiteRel = Join-Path $script:pesterTestFolder $script:suiteName
    }

    It 'must-row: a Pester suite of a repo with a Pester step' {
        (Get-PesterParallelRow -Entries @(Get-Entry -Rel $script:suiteRel) -Exists { $true } -Read { } -ReadLines $script:readLines).Rule | Should -Be $script:pesterParallelRule
    }
    It 'must-hand: the suite path from the repo root with forward slashes' {
        $script:suites = [Collections.Generic.List[string]]::new()
        Mock Get-PesterParallelFinding { $script:suites.Add($Suite) }
        $null = Get-PesterParallelRow -Entries @(Get-Entry -Rel $script:suiteRel) -Exists { $true } -Read { } -ReadLines $script:readLines
        $script:suites | Should -Be "$script:pesterTestFolder/$script:suiteName"
    }
    It 'control: a script that is no Pester suite' {
        Get-PesterParallelRow -Entries @(Get-ProductionEntry) -Exists { $true } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a repo with no gate manifest' {
        Get-PesterParallelRow -Entries @(Get-Entry -Rel $script:suiteRel) -Exists { $false } -Read { } -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-PowerShellTestDataRow' {
    BeforeAll {
        Mock Get-PowerShellTestDataFinding { Get-Finding }
        $script:extension = ".$(Get-LowercaseToken)"
    }

    It 'must-row: a file the filter names, in a test area' {
        Mock Test-ProductionDataArea { $false }
        (Get-PowerShellTestDataRow -Entries @(Get-ProductionEntry -Extension $script:extension) -ReadLines $script:readLines -Extensions @($script:extension)).Rule |
            Should -Be $script:testDataRule
    }
    It 'must-row: a file the filter names, in the production area' {
        Mock Test-ProductionDataArea { $true }
        (Get-PowerShellTestDataRow -Entries @(Get-ProductionEntry -Extension $script:extension) -ReadLines $script:readLines -Extensions @($script:extension)).Rule |
            Should -Be $script:testDataRule
    }
    It 'must-hand: a production file to the finding as production' {
        Mock Test-ProductionDataArea { $true }
        $script:production = [Collections.Generic.List[bool]]::new()
        Mock Get-PowerShellTestDataFinding { $script:production.Add([bool]$Production) }
        $null = Get-PowerShellTestDataRow -Entries @(Get-ProductionEntry -Extension $script:extension) -ReadLines $script:readLines -Extensions @($script:extension)
        $script:production | Should -Be @($true)
    }
    It 'control: a test-area file reaches the finding as no production' {
        Mock Test-ProductionDataArea { $false }
        $script:production = [Collections.Generic.List[bool]]::new()
        Mock Get-PowerShellTestDataFinding { $script:production.Add([bool]$Production) }
        $null = Get-PowerShellTestDataRow -Entries @(Get-ProductionEntry -Extension $script:extension) -ReadLines $script:readLines -Extensions @($script:extension)
        $script:production | Should -Be @($false)
    }
    It 'control: a file the filter does not name' {
        Mock Test-ProductionDataArea { $false }
        Get-PowerShellTestDataRow -Entries @(Get-ProductionEntry -Extension $script:extension) -ReadLines $script:readLines -Extensions @() | Should -BeNullOrEmpty
    }
    It 'must-hand: the file''s path to the finding' {
        Mock Test-ProductionDataArea { $false }
        $entry = Get-ProductionEntry -Extension $script:extension
        $script:paths = [Collections.Generic.List[string]]::new()
        Mock Get-PowerShellTestDataFinding { $script:paths.Add($RelPath) }
        $null = Get-PowerShellTestDataRow -Entries @($entry) -ReadLines $script:readLines -Extensions @($script:extension)
        $script:paths | Should -Be $entry.Rel
    }
}

Describe 'Get-EmptyStringRow' {
    BeforeAll {
        Mock Get-EmptyStringFileFinding { Get-Finding }
    }
    It 'must-row: a file of an extension rule 1 reads (<_>)' -ForEach @($script:emptyStringFileExtensions) {
        (Get-EmptyStringRow -Entries @(Get-ProductionEntry -Extension ($_)) -ReadLines $script:readLines).Rule | Should -Be $script:emptyStringRule
    }
    It 'must-row: a stylesheet of the app''s own under wwwroot' {
        (Get-EmptyStringRow -Entries @(Get-Entry -Rel (Join-Path -Path $script:webRootFolder -ChildPath "$(Get-LowercaseToken)$script:cssExtension")) -ReadLines $script:readLines).Rule |
            Should -Be $script:emptyStringRule
    }
    It 'control: a stylesheet under wwwroot\lib is vendored' {
        Get-EmptyStringRow -Entries @(Get-Entry -Rel (Join-Path -Path $script:webRootFolder -ChildPath $script:libraryFolder -AdditionalChildPath "$(Get-LowercaseToken)$script:cssExtension")) -ReadLines $script:readLines |
            Should -BeNullOrEmpty
    }
    It 'control: a file of an extension rule 1 does not read' {
        Get-EmptyStringRow -Entries @(Get-ProductionEntry -Extension $script:unreadExtension) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-hand: the file''s own extension to the dispatcher (<_>)' -ForEach @($script:emptyStringFileExtensions) {
        $extension = $_
        $script:extensions = [Collections.Generic.List[string]]::new()
        Mock Get-EmptyStringFileFinding { $script:extensions.Add($Extension) }
        $null = Get-EmptyStringRow -Entries @(Get-ProductionEntry -Extension $extension) -ReadLines $script:readLines
        $script:extensions | Should -Be $extension
    }
}

Describe 'Get-LoggingRow' {
    BeforeAll {
        Mock Get-LoggingFinding { Get-Finding }
    }
    It 'must-row: a file of an extension the logging arm reads (<_>)' -ForEach @($script:loggingFileExtensions) {
        (Get-LoggingRow -Entries @(Get-ProductionEntry -Extension ($_)) -ReadLines $script:readLines).Rule | Should -Be $script:adHocLoggingRule
    }
    It 'control: a file the C# line arm reads' {
        Get-LoggingRow -Entries @(Get-ProductionEntry -Extension $script:csharpSourceExtension) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-hand: an Astro file to the arm as script code' {
        $script:handed = [Collections.Generic.List[string]]::new()
        Mock Get-LoggingFinding { $script:handed.Add($Extension) }
        $null = Get-LoggingRow -Entries @(Get-ProductionEntry -Extension $script:astroExtension) -ReadLines $script:readLines
        $script:handed | Should -Be $script:typeScriptExtension
    }
    It 'must-hand: an adapter file to the arm as an adapter' {
        $entry = Get-Entry -Rel "$(Get-LowercaseToken)$script:pythonAdapterSuffix$script:pythonModuleExtension"
        $script:adapters = [Collections.Generic.List[bool]]::new()
        Mock Get-LoggingFinding { $script:adapters.Add([bool]$Adapter) }
        $null = Get-LoggingRow -Entries @($entry) -ReadLines $script:readLines
        $script:adapters | Should -Be $true
    }
    It 'control: a logic file goes to the arm as no adapter' {
        $script:adapters = [Collections.Generic.List[bool]]::new()
        Mock Get-LoggingFinding { $script:adapters.Add([bool]$Adapter) }
        $null = Get-LoggingRow -Entries @(Get-ProductionEntry -Extension $script:pythonModuleExtension) -ReadLines $script:readLines
        $script:adapters | Should -Be $false
    }
}

Describe 'Select-UnrecordedLoggingRow' {
    BeforeAll {
        function Get-RepoPath($Entry) { [IO.Path]::GetRelativePath($Entry.RepoRoot, $Entry.File.FullName).Replace('\', '/') }
        function Get-LoggedRow($Entry, [string]$Category = $script:loggingCallCategory) {
            [pscustomobject]@{ Repo = $Entry.Repo; Path = $Entry.Rel; Category = $Category }
        }
        function Select-Unrecorded($Row, [scriptblock]$Exists = { $true }) {
            Select-UnrecordedLoggingRow -Rows @($Row) -Entries @($script:logged) -Exists $Exists -Read { $script:recordedSettings } -ReadText { $script:recordedText }
        }
    }
    BeforeEach {
        $script:logged = Get-ProductionEntry -Extension $script:pythonModuleExtension
        $script:recordedDoc = Get-LowercaseToken
        $script:recordedSettings = @{ RecordedLogging = @(@{ Doc = $script:recordedDoc; Files = @(Get-RepoPath $script:logged) }) }
        $script:recordedText = $script:recordedLoggingMention -f (Get-RepoPath $script:logged)
    }

    It 'must-skip: a logger call in a file the settings list and the doc names' {
        Select-Unrecorded -Row (Get-LoggedRow $script:logged) | Should -BeNullOrEmpty
    }
    It 'must-read: the settings and then the doc at the repo root' {
        $script:asked = [Collections.Generic.List[string]]::new()
        $null = Select-Unrecorded -Row (Get-LoggedRow $script:logged) -Exists { param($path) $script:asked.Add($path); $true }
        $script:asked | Should -Be @((Join-Path $script:logged.RepoRoot $script:codeStyleSettingsFile), (Join-Path $script:logged.RepoRoot $script:recordedDoc))
    }
    It 'must-row: a listed file the doc does not name' {
        $script:recordedText = Get-LowercaseToken
        $row = Get-LoggedRow $script:logged
        Select-Unrecorded -Row $row | Should -Be $row
    }
    It 'must-row: a listed file whose doc is gone' {
        $row = Get-LoggedRow $script:logged
        Select-Unrecorded -Row $row -Exists { param($path) [IO.Path]::GetFileName($path) -eq $script:codeStyleSettingsFile } | Should -Be $row
    }
    It 'must-row: a file the doc names and the settings do not list' {
        $script:recordedSettings = @{}
        $row = Get-LoggedRow $script:logged
        Select-Unrecorded -Row $row | Should -Be $row
    }
    It 'must-row: a repo with no settings file' {
        $row = Get-LoggedRow $script:logged
        Select-Unrecorded -Row $row -Exists { $false } | Should -Be $row
    }
    It 'must-row: a console write in a recorded file' {
        $row = Get-LoggedRow $script:logged -Category $script:consoleWriteCategory
        Select-Unrecorded -Row $row | Should -Be $row
    }
}

Describe 'Get-TimeoutFileRow' {
    BeforeAll {
        Mock Get-TimeoutFileFinding { Get-Finding }
    }
    It 'must-row: a file of an extension the file arm reads (<_>)' -ForEach @($script:timeoutFileExtensions) {
        (Get-TimeoutFileRow -Entries @(Get-TestEntry -Extension ($_)) -ReadLines $script:readLines).Rule | Should -Be $script:timeoutRule
    }
    It 'control: a file the line arms read' {
        Get-TimeoutFileRow -Entries @(Get-ProductionEntry -Extension $script:csharpSourceExtension) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-hand: the entry''s area to the finding' {
        $entry = Get-TestEntry
        $script:areas = [Collections.Generic.List[string]]::new()
        Mock Get-TimeoutFileFinding { $script:areas.Add($Area) }
        $null = Get-TimeoutFileRow -Entries @($entry) -ReadLines $script:readLines
        $script:areas | Should -Be $entry.Area
    }
}

Describe 'Get-UnitIsolationRow' {
    BeforeAll {
        $script:source = "$(Get-UppercaseToken)$script:powerShellScriptExtension"
        $script:sourceLines = @((Get-LowercaseToken), (Get-LowercaseToken))
        Mock Get-UnitIsolationKind { $script:powerShellUnitTestKind }
        Mock Get-UnitIsolationLine { Get-Finding }
        Mock Get-PowerShellDotSource { [pscustomobject]@{ Name = $script:source; Line = Get-GeneratedNumber } }
        Mock Get-PowerShellAdapterReachFinding { }
        $script:readByName = { param($entry) if ($entry.File.Name -eq $script:source) { $script:sourceLines } else { $script:lines } }
        $script:sourceRel = Join-Path (Get-LowercaseToken) $script:source
        $script:inner = "$(Get-UppercaseToken)$script:powerShellScriptExtension"
        $script:innerLines = @((Get-LowercaseToken), (Get-LowercaseToken))
        $script:innerRel = Join-Path (Get-LowercaseToken) $script:inner
        $script:readNested = {
            param($entry)
            if ($entry.File.Name -eq $script:inner) { $script:innerLines }
            elseif ($entry.File.Name -eq $script:source) { $script:sourceLines }
            else { $script:lines }
        }
        $script:function = "$(Get-UppercaseToken)-$(Get-UppercaseToken)"
        $script:defining = @(@'
function {0} {{ }}
'@ -f $script:function)
        $script:readDefining = { $script:defining }
        $script:readSupport = { param($entry) if ($entry.File.Name -eq $script:source) { $script:defining } else { $script:lines } }
        $script:supportRel = Join-Path (Get-LastWord $script:pythonTestFolders) $script:source
    }

    It 'must-row: a file of a kind rule 24 judges' {
        (Get-UnitIsolationRow -Entries @(Get-ProductionEntry) -ReadLines $script:readLines).Rule | Should -Be $script:unitIsolationRule
    }
    It 'control: a file of no kind' {
        Mock Get-UnitIsolationKind { }
        Get-UnitIsolationRow -Entries @(Get-ProductionEntry) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'control: a file of an extension that holds no code, for unit isolation' {
        Get-UnitIsolationRow -Entries @(Get-ProductionEntry -Extension $script:unreadExtension) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
    It 'must-hand: the lines of a dot-sourced file in the same repo' {
        Mock Get-UnitIsolationKind { }
        Mock Get-UnitIsolationKind { $script:powerShellUnitTestKind } -ParameterFilter { $Name.StartsWith($script:pythonTestPrefix) }
        $null = Get-UnitIsolationRow -Entries @((Get-TestEntry -Extension $script:powerShellScriptExtension), (Get-Entry -Rel $script:sourceRel)) -ReadLines $script:readByName
        Should -Invoke Get-PowerShellAdapterReachFinding -ParameterFilter { ($Sources[$script:source] -join '|') -eq ($script:sourceLines -join '|') } -Scope It
    }
    It 'must-hand: the lines of a file a dot-sourced file loads' {
        Mock Get-UnitIsolationKind { }
        Mock Get-UnitIsolationKind { $script:powerShellUnitTestKind } -ParameterFilter { $Name.StartsWith($script:pythonTestPrefix) }
        Mock Get-PowerShellDotSource { [pscustomobject]@{ Name = $script:inner; Line = Get-GeneratedNumber } } -ParameterFilter { ($Lines -join '|') -eq ($script:sourceLines -join '|') }
        $null = Get-UnitIsolationRow -Entries @((Get-TestEntry -Extension $script:powerShellScriptExtension), (Get-Entry -Rel $script:sourceRel), (Get-Entry -Rel $script:innerRel)) -ReadLines $script:readNested
        Should -Invoke Get-PowerShellAdapterReachFinding -ParameterFilter { ($Sources[$script:inner] -join '|') -eq ($script:innerLines -join '|') } -Scope It
    }
    It 'control: a file of that name in another repo is not handed' {
        Mock Get-UnitIsolationKind { }
        Mock Get-UnitIsolationKind { $script:powerShellUnitTestKind } -ParameterFilter { $Name.StartsWith($script:pythonTestPrefix) }
        $null = Get-UnitIsolationRow -Entries @((Get-TestEntry -Extension $script:powerShellScriptExtension), (Get-Entry -Rel $script:sourceRel -Repo (Get-UppercaseToken))) -ReadLines $script:readByName
        Should -Not -Invoke Get-PowerShellAdapterReachFinding -ParameterFilter { $Sources.ContainsKey($script:source) } -Scope It
    }
    It 'must-hand: a dot-sourced file only the lookup holds, when the judged files are narrowed' {
        Mock Get-UnitIsolationKind { }
        Mock Get-UnitIsolationKind { $script:powerShellUnitTestKind } -ParameterFilter { $Name.StartsWith($script:pythonTestPrefix) }
        $test = Get-TestEntry -Extension $script:powerShellScriptExtension
        $null = Get-UnitIsolationRow -Entries @($test) -Lookup @($test, (Get-Entry -Rel $script:sourceRel)) -ReadLines $script:readByName
        Should -Invoke Get-PowerShellAdapterReachFinding -ParameterFilter { ($Sources[$script:source] -join '|') -eq ($script:sourceLines -join '|') } -Scope It
    }
    It 'control: a file only the lookup holds is not judged' {
        $judged = Get-ProductionEntry
        $script:isolated = [Collections.Generic.List[string]]::new()
        Mock Get-UnitIsolationLine { $script:isolated.Add($script:mark) }
        $null = Get-UnitIsolationRow -Entries @($judged) -Lookup @($judged, (Get-ProductionEntry)) -ReadLines $script:readLines
        $script:isolated | Should -Be $script:mark
    }
    It 'must-hand: the names the repo''s production files define, to the line judge' {
        Mock Get-UnitIsolationKind { $script:powerShellLogicKind }
        $null = Get-UnitIsolationRow -Entries @(Get-ProductionEntry) -ReadLines $script:readDefining
        Should -Invoke Get-UnitIsolationLine -ParameterFilter { $RepoNames -contains $script:function } -Scope It
    }
    It 'control: names another repo''s production files define are not handed' {
        Mock Get-UnitIsolationKind { $script:powerShellLogicKind }
        $judged = Get-ProductionEntry
        $null = Get-UnitIsolationRow -Entries @($judged) -Lookup @($judged, (Get-Entry -Rel $script:sourceRel -Repo (Get-UppercaseToken))) -ReadLines $script:readSupport
        Should -Not -Invoke Get-UnitIsolationLine -ParameterFilter { $RepoNames -contains $script:function } -Scope It
    }
    It 'must-hand: the names a support file a unit test dot-sources defines, though it is no production file' {
        Mock Get-UnitIsolationKind { }
        Mock Get-UnitIsolationKind { $script:powerShellUnitTestKind } -ParameterFilter { $Name.StartsWith($script:pythonTestPrefix) }
        $null = Get-UnitIsolationRow -Entries @((Get-TestEntry -Extension $script:powerShellScriptExtension), (Get-Entry -Rel $script:supportRel)) -ReadLines $script:readSupport
        Should -Invoke Get-UnitIsolationLine -ParameterFilter { $RepoNames -contains $script:function } -Scope It
    }
    It 'control: a support file no unit test dot-sources hands no names to a logic file' {
        Mock Get-UnitIsolationKind { $script:powerShellLogicKind }
        $judged = Get-ProductionEntry
        $null = Get-UnitIsolationRow -Entries @($judged) -Lookup @($judged, (Get-Entry -Rel $script:supportRel)) -ReadLines $script:readSupport
        Should -Not -Invoke Get-UnitIsolationLine -ParameterFilter { $RepoNames -contains $script:function } -Scope It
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
        (Get-OnePlaceRow -Entries @(Get-ProductionEntry) -Exists { $true } -Read { } -ReadLines $script:readLines).Rule | Should -Be $script:onePlaceRule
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
        (Get-LocalRunRow -Entries @(Get-ProductionEntry) -ReadLines $script:readLines).Rule | Should -Be $script:localRunRule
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
        (Get-TestSkipRow -Entries @(Get-TestEntry) -ReadLines $script:readLines).Rule | Should -Be $script:testSkipRule
    }
    It 'control: a production file is no test to skip' {
        Get-TestSkipRow -Entries @(Get-ProductionEntry -Extension $script:pythonModuleExtension) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestLanguageRow' {
    BeforeAll {
        Mock Get-TestLanguageFileFinding { Get-Finding }
    }

    It 'must-row: a test file under rule 19' {
        (Get-TestLanguageRow -Entries @(Get-TestEntry) -ReadLines $script:readLines).Rule | Should -Be $script:testLanguageRule
    }
    It 'control: a production file holds no test language' {
        Get-TestLanguageRow -Entries @(Get-ProductionEntry -Extension $script:pythonModuleExtension) -ReadLines $script:readLines | Should -BeNullOrEmpty
    }
}

Describe 'Get-TestTierRow' {
    BeforeAll {
        Mock Get-TestTierFinding { Get-Finding }
    }

    It 'must-row: a test file under rule 20' {
        (Get-TestTierRow -Entries @(Get-TestEntry) -ReadLines $script:readLines).Rule | Should -Be $script:testTierRule
    }
    It 'control: an end-to-end test is in no unit tier' {
        $specMark, $null = $script:specMarks
        Get-TestTierRow -Entries @(Get-Entry -Rel (Join-Path $script:e2eFolder "$(Get-LowercaseToken)$specMark$script:typeScriptExtension")) -ReadLines $script:readLines |
            Should -BeNullOrEmpty
    }
    It 'must-hand: a Python module of the same repo under its dotted name' {
        $folder = Get-LowercaseToken
        $leaf = Get-LowercaseToken
        $null = Get-TestTierRow -Entries @((Get-TestEntry), (Get-Entry -Rel (Join-Path $folder "$leaf$script:pythonModuleExtension"))) -ReadLines $script:readLines
        Should -Invoke Get-TestTierFinding -ParameterFilter { $Modules.ContainsKey("$folder$script:pythonModuleSeparator$leaf") } -Scope It
    }
    It 'control: a Python module of another repo is not handed' {
        $folder = Get-LowercaseToken
        $leaf = Get-LowercaseToken
        $null = Get-TestTierRow -Entries @((Get-TestEntry), (Get-Entry -Rel (Join-Path $folder "$leaf$script:pythonModuleExtension") -Repo (Get-UppercaseToken))) -ReadLines $script:readLines
        Should -Not -Invoke Get-TestTierFinding -ParameterFilter { $Modules.ContainsKey("$folder$script:pythonModuleSeparator$leaf") } -Scope It
    }
    It 'must-hand: a Python module only the lookup holds, when the judged files are narrowed' {
        $folder = Get-LowercaseToken
        $leaf = Get-LowercaseToken
        $test = Get-TestEntry
        $null = Get-TestTierRow -Entries @($test) -Lookup @($test, (Get-Entry -Rel (Join-Path $folder "$leaf$script:pythonModuleExtension"))) -ReadLines $script:readLines
        Should -Invoke Get-TestTierFinding -ParameterFilter { $Modules.ContainsKey("$folder$script:pythonModuleSeparator$leaf") } -Scope It
    }
    It 'control: a test only the lookup holds is not judged' {
        $test = Get-TestEntry
        $script:tiered = [Collections.Generic.List[string]]::new()
        Mock Get-TestTierFinding { $script:tiered.Add($script:mark) }
        $null = Get-TestTierRow -Entries @($test) -Lookup @($test, (Get-TestEntry)) -ReadLines $script:readLines
        $script:tiered | Should -Be $script:mark
    }
}
