Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:files = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { $script:files[$Path] -split "`n" }

    $script:repo = Get-UppercaseToken
    $script:testDataRules = $script:selectionRule, $script:testDataRule
    $script:specMark, $null = $script:specMarks
    $script:specSuffix = "$($script:specMark)$script:typeScriptExtension"
    $script:unitProject = "$script:repo$script:unitTestProjectMark"

    function Get-RowRel([string]$Folder, [string]$Suffix = $script:csharpSourceExtension) {
        Join-Path -Path $script:repo -ChildPath $Folder -AdditionalChildPath "$(Get-UppercaseToken)$Suffix"
    }

    function Get-SnippetRow([string[]]$Lines, [string]$Rel, [string]$Area, [int[]]$Rules = $script:testDataRules) {
        $text = $Lines -join "`n"
        $fullName = Join-Path $TestDrive $Rel
        $extension = [IO.Path]::GetExtension($Rel)
        $script:files[$fullName] = $text
        $rawMap = Initialize-TestDataFileState -FullName $fullName -Extension $extension -Rel $Rel -Area $Area -Text $text -Lines $Lines -SweepsTestData ($Area -ne $script:scanProductionArea)
        $contexts = if ($extension -eq $script:csharpSourceExtension) { Get-CSharpLineContextTable -Lines $Lines } else { $null }
        @(Get-TestDataFileFinding -Repo $script:repo -Rel $Rel -Area $Area -Extension $extension -Lines $Lines -RawMap $rawMap -Contexts $contexts -Rules $Rules)
    }

    function Get-TsRow([string[]]$Lines, [string]$Rel = (Get-RowRel $script:e2eFolder $script:specSuffix), [int]$Rule = $script:testDataRule) {
        @(Get-SnippetRow -Lines $Lines -Rel $Rel -Area (Get-ScanArea -RelativePath $Rel) -Rules $Rule | Where-Object Rule -EQ $Rule)
    }

    function Get-TsUnitRow([string[]]$Lines) {
        Get-TsRow -Lines $Lines -Rel (Get-RowRel (Get-LowercaseToken) $script:specSuffix)
    }

    function Get-E2ERow([string[]]$Lines) {
        @(Get-SnippetRow -Lines $Lines -Rel (Get-RowRel $script:e2eFolder) -Area $script:scanE2EArea -Rules $script:testDataRule | Where-Object Rule -EQ $script:testDataRule)
    }

    function Get-UnitRow([string[]]$Lines, [string]$Rel = (Get-RowRel $script:unitProject)) {
        @(Get-SnippetRow -Lines $Lines -Rel $Rel -Area $script:scanUnitArea -Rules $script:testDataRule | Where-Object Rule -EQ $script:testDataRule)
    }

    function Get-Word {
        Get-LowercaseToken
    }

    function Get-CapitalizedWord {
        [cultureinfo]::InvariantCulture.TextInfo.ToTitleCase((Get-Word))
    }

    function Get-Number {
        Get-GeneratedNumber
    }

    function Get-Phrase {
        '{0} {1} {2}' -f (Get-Word), (Get-Word), (Get-Word)
    }

    function Get-LineNumber([string[]]$Lines, [string]$Line) {
        $through = foreach ($each in $Lines) {
            $each
            if ($each -ceq $Line) { break }
        }
        @($through).Count
    }

    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }

    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }

    function ConvertTo-HeldCopyFile([string]$Rel, [string[]]$Lines, [string]$Repo = $script:repo) {
        $text = $Lines -join "`n"
        $fullName = Join-Path $TestDrive $Rel
        $script:files[$fullName] = $text
        ConvertTo-CopyScanFile -Path $fullName -Repo $Repo -Rel $Rel -Text $text
    }

    function Get-PythonTestRel([string]$Repo = $script:repo) {
        Join-Path -Path $Repo -ChildPath (Get-Last $script:pythonTestFolders) -AdditionalChildPath "$script:pythonTestPrefix$(Get-Word)$script:pythonModuleExtension"
    }

    function Get-CopyRow([string[]]$Production, [string[]]$Test, [string]$TestRepo = $script:repo, [string]$Extension = $script:copyExtension) {
        $rels = @{
            ($script:csharpSourceExtension) = @((Join-Path -Path $script:repo -ChildPath $script:repo -AdditionalChildPath "$(Get-UppercaseToken)$script:csharpSourceExtension"), (Join-Path -Path $TestRepo -ChildPath "$TestRepo$script:unitTestProjectMark" -AdditionalChildPath "$(Get-UppercaseToken)$script:csharpSourceExtension"))
            ($script:typeScriptExtension) = @((Join-Path -Path $script:repo -ChildPath (Get-Word) -AdditionalChildPath "$(Get-Word)$script:typeScriptExtension"), (Join-Path -Path $TestRepo -ChildPath (Get-Word) -AdditionalChildPath "$(Get-Word)$script:specSuffix"))
            ($script:pythonModuleExtension) = @((Join-Path -Path $script:repo -ChildPath (Get-Word) -AdditionalChildPath (Get-Word), "$(Get-Word)$script:pythonModuleExtension"), (Get-PythonTestRel $TestRepo))
        }[$Extension]
        $productionRel, $testRel = $rels
        $files = @((ConvertTo-HeldCopyFile -Rel $productionRel -Lines $Production), (ConvertTo-HeldCopyFile -Rel $testRel -Lines $Test -Repo $TestRepo))
        @(Invoke-CopiedProductionTextScan -Files $files | Where-Object Disposition -EQ $script:borrowDisposition)
    }
}

Describe 'Rule 11 over C# test text copied from production' {
    BeforeAll {
        $script:said = Get-Phrase
        $script:saying = @((@'
    public const string ReadyMessage = "{0}";
'@ -f $script:said))
        $script:copyExtension = $script:csharpSourceExtension
    }
    It 'must-fire: a test local restating a production literal' {
        Get-CopyRow $script:saying @((@'
        var restated = "{0}";
'@ -f $script:said)) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: a C# test rendering a production template' {
        $word = Get-Word
        Get-CopyRow @((@'
    public static InvalidOperationException Missing(string key) => new($"{0} '{{{1}}}'.");
'@ -f $word, (Get-LowercaseToken))) @((@'
        var rendered = "{0} '{1}'.";
'@ -f $word, (Get-UppercaseToken))) |
            Should -Not -BeNullOrEmpty
    }
    It 'must-fire: a C# test restating a production template as its own interpolation' {
        $word = Get-Word
        Get-CopyRow @((@'
    public static InvalidOperationException Missing(string key) => new($"{0} '{{{1}}}'.");
'@ -f $word, (Get-LowercaseToken))) @((@'
        var restated = $"{0} '{{{1}()}}'.";
'@ -f $word, (Get-LowercaseToken))) |
            Should -Not -BeNullOrEmpty
    }
    It 'control: a C# literal production never says' {
        Get-CopyRow $script:saying @((@'
        var unsaid = "{0}";
'@ -f (Get-Phrase))) | Should -BeNullOrEmpty
    }
    It 'control: a word under the length floor' {
        $floorWord = Get-LowercaseToken -Length $script:copyMinimumLength
        $short = $floorWord.Remove($floorWord.LastIndexOf((Get-Last $floorWord.ToCharArray())))
        Get-CopyRow @((@'
    public const string ShortWord = "{0}";
'@ -f $short)) @((@'
        var underTheFloor = "{0}";
'@ -f $short)) | Should -BeNullOrEmpty
    }
    It 'control: a C# pin against a production constant' {
        Get-CopyRow $script:saying @((@'
        Assert.Equal("{0}", CopySource.ReadyMessage);
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: the same words in another repo' {
        Get-CopyRow $script:saying @((@'
        var anotherReposText = "{0}";
'@ -f $script:said)) -TestRepo (Get-UppercaseToken) | Should -BeNullOrEmpty
    }
    It 'must-fire: a C# literal asserted against a lowercase receiver' {
        Get-CopyRow $script:saying @((@'
        Assert.Equal("{0}", ready.Text);
'@ -f $script:said)) | Should -Not -BeNullOrEmpty
    }
    It 'control: a pin against a production member read under Act' {
        Get-CopyRow $script:saying @((@'
        var readyMessage = CopySource.ReadyMessage;
'@), (@'
        Assert.Equal("{0}", readyMessage);
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: a collection pinned against a production member' {
        Get-CopyRow $script:saying @((@'
        Assert.Equal(["{0}", "{1}"], CopySource.AllMessages);
'@ -f $script:said, (Get-Phrase))) | Should -BeNullOrEmpty
    }
    It 'control: a framework attribute that repeats a production word' {
        $word = Get-Word
        Get-CopyRow @((@'
    public const string Grouping = "{0}";
'@ -f $word)) @((@'
[Trait("{0}", "{1}")]
'@ -f $word, (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'Rule 11 over TypeScript test text copied from production' {
    BeforeAll {
        $script:said = Get-Phrase
        $script:saying = @((@'
export const READY_LOG = '{0}';
'@ -f $script:said))
        $script:module = "./$(Get-Word)-$(Get-Word)"
        $script:copyExtension = $script:typeScriptExtension
    }
    It 'must-fire: a TypeScript literal asserted against a lowercase receiver' {
        Get-CopyRow $script:saying @((@'
  expect(ready).toBe('{0}');
'@ -f $script:said)) | Should -Not -BeNullOrEmpty
    }
    It 'control: a typeof comparison operand' {
        $stringFixture = Get-LowercaseToken
        Get-CopyRow @((@'
  return typeof value === '{0}';
'@ -f $stringFixture)) @((@'
  expect(typeof value === '{0}').toBe(true);
'@ -f $stringFixture)) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same type name as an ordinary value' {
        $stringFixture = Get-LowercaseToken
        Get-CopyRow @((@'
  return typeof value === '{0}';
'@ -f $stringFixture)) @((@'
  expect(kind).toBe('{0}');
'@ -f $stringFixture)) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: a TypeScript test restating a production literal' {
        Get-CopyRow $script:saying @((@'
  expect(log).toHaveBeenCalledWith('{0}');
'@ -f $script:said)) | Should -Not -BeNullOrEmpty
    }
    It 'control: a suite title that repeats production text' {
        Get-CopyRow $script:saying @((@'
describe('{0}', () => {{
'@ -f $script:said), '});') | Should -BeNullOrEmpty
    }
    It 'control: a test title that repeats production text' {
        Get-CopyRow $script:saying @((@'
  test('{0}', () => {{}});
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a TypeScript test rendering a production template' {
        $word = Get-Word
        Get-CopyRow @((@'
  return new Error(`{0} '${{{1}}}'.`);
'@ -f $word, (Get-LowercaseToken))) @((@'
  expect(() => run()).toThrow("{0} '{1}'.");
'@ -f $word, (Get-UppercaseToken))) | Should -Not -BeNullOrEmpty
    }
    It 'control: a TypeScript pin against a production constant' {
        Get-CopyRow $script:saying @((@'
  expect(READY_LOG).toBe('{0}');
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: a TypeScript literal production never says' {
        Get-CopyRow $script:saying @((@'
  expect(message).toBe('{0}');
'@ -f (Get-Phrase))) | Should -BeNullOrEmpty
    }
    It 'control: an import specifier' {
        Get-CopyRow @((@'
import {{ thing }} from '{0}';
'@ -f $script:module)) @((@'
import {{ thing }} from '{0}';
'@ -f $script:module)) | Should -BeNullOrEmpty
    }
    It 'control: a mocked module specifier' {
        Get-CopyRow @((@'
import {{ thing }} from '{0}';
'@ -f $script:module)) @((@'
vi.mock('{0}');
'@ -f $script:module)) | Should -BeNullOrEmpty
    }
}

Describe 'Rule 11 over Python test text copied from production' {
    BeforeAll {
        $script:said = Get-Phrase
        $script:saying = @((@'
READY_LOG = "{0}"
'@ -f $script:said))
        $script:sql = (@'
SELECT COUNT(*) FROM {0} WHERE {1}.name = %s
'@ -f (Get-Word), (Get-Word))
        $script:sqlSaying = @((@'
COUNT_SQL = "{0}"
'@ -f $script:sql))
        $script:first = Get-Word
        $script:second = Get-Word
        $script:statuses = @((@'
TERMINAL_STATUSES = ("{0}", "{1}")
'@ -f $script:first, $script:second))
        $script:field = Get-Word
        $script:fieldSaying = @((@'
PLATFORM_FIELD = "{0}"
'@ -f $script:field))
        $script:copyExtension = $script:pythonModuleExtension
    }
    It 'must-fire: a Python test restating a production literal' {
        Get-CopyRow $script:saying @((@'
    assert log == "{0}"
'@ -f $script:said)) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: a test rendering a production f-string' {
        $settingFixture = Get-LowercaseToken
        $word = Get-Word
        Get-CopyRow @((@'
    return ValueError(f"{0} {{{3}!{2}}} {1}.")
'@ -f $word, $settingFixture, (Get-LowercaseToken), (Get-LowercaseToken))) @((@'
    assert str(error) == "{0} '{1}' {2}."
'@ -f $word, (Get-UppercaseToken), $settingFixture)) | Should -Not -BeNullOrEmpty
    }
    It 'control: a Python pin against a production constant' {
        Get-CopyRow $script:saying @((@'
    assert READY_LOG == "{0}"
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: a Python literal production never says' {
        Get-CopyRow $script:saying @((@'
    assert message == "{0}"
'@ -f (Get-Phrase))) | Should -BeNullOrEmpty
    }
    It 'control: SQL asserted against a captured statement' {
        Get-CopyRow $script:sqlSaying @((@'
    assert "{0}" in count_sql
'@ -f $script:sql)) | Should -BeNullOrEmpty
    }
    It 'control: SQL handed to execute' {
        Get-CopyRow $script:sqlSaying @((@'
    cur.execute("{0}", (sub,))
'@ -f $script:sql)) | Should -BeNullOrEmpty
    }
    It 'control: SQL wrapped onto the line after execute' {
        Get-CopyRow $script:sqlSaying @((@'
    cur.execute(
'@), (@'
        "{0}",
'@ -f $script:sql), (@'
        (name,),
'@), '    )') | Should -BeNullOrEmpty
    }
    It 'control: SQL concatenated over several lines inside execute' {
        $filter = "$(Get-UppercaseToken) $(Get-Word) = '$(Get-Word)' "
        Get-CopyRow @((@'
SCHEMA_FILTER = "{0}"
'@ -f $filter)) @((@'
    cur.execute(
'@), (@'
        "{2} {0} {3} {1} "
'@ -f (Get-Word), (Get-Word), $script:sqlSelect, $script:sqlFrom), (@'
        "{0}"
'@ -f $filter), (@'
        "{2} {1} = %{0}",
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-UppercaseToken)), (@'
        (name,),
'@), '    )') |
            Should -BeNullOrEmpty
    }
    It 'control: a pin against a production tuple' {
        Get-CopyRow $script:statuses @((@'
    assert TERMINAL_STATUSES == ("{0}", "{1}")
'@ -f $script:first, $script:second)) | Should -BeNullOrEmpty
    }
    It 'control: a tuple pin spread over several lines' {
        Get-CopyRow $script:statuses @((@'
    assert (
'@), (@'
        copy_source.TERMINAL_STATUSES,
'@), (@'
    ) == ("{0}", "{1}")
'@ -f $script:first, $script:second)) | Should -BeNullOrEmpty
    }
    It 'control: a dict pin spread over several lines' {
        Get-CopyRow $script:saying @((@'
    assert copy_source.LEVEL_NAMES == {
'@), (@'
        "{0}": "{1}",
'@ -f (Get-UppercaseToken), $script:said), '    }') | Should -BeNullOrEmpty
    }
    It 'control: a pin against a private module constant' {
        $stream = '{0}-{1}' -f (Get-Word), (Get-Word)
        Get-CopyRow @((@'
_DATA_STREAM = "{0}"
'@ -f $stream)) @((@'
    assert copy_source._DATA_STREAM == "{0}"
'@ -f $stream)) | Should -BeNullOrEmpty
    }
    It 'control: a key read from a recorded call' {
        Get-CopyRow $script:fieldSaying @((@'
    recorded = call["{0}"]
'@ -f $script:field)) | Should -BeNullOrEmpty
    }
    It 'control: a dict key handed to a call' {
        Get-CopyRow $script:fieldSaying @((@'
    client.get(url, params={{"{0}": category}})
'@ -f $script:field)) | Should -BeNullOrEmpty
    }
    It 'must-fire: production text handed to an ordinary call' {
        Get-CopyRow $script:saying @((@'
    lookup = fetch("{0}")
'@ -f $script:said)) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: production text wrapped into an ordinary call' {
        Get-CopyRow $script:saying @((@'
    summary = fetch(
'@), (@'
        "{0}",
'@ -f $script:said), '    )') | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: production text concatenated inside an ordinary call' {
        Get-CopyRow $script:saying @((@'
    totals = summarize(
'@), (@'
        "{0}: "
'@ -f (Get-Word)), (@'
        "{0}",
'@ -f $script:said), '    )') | Should -Not -BeNullOrEmpty
    }
    It 'control: parametrize argnames' {
        Get-CopyRow $script:fieldSaying @((@'
@pytest.mark.parametrize("{0}", PLATFORMS)
'@ -f $script:field)) | Should -BeNullOrEmpty
    }
    It 'control: argnames wrapped onto their own line' {
        Get-CopyRow $script:fieldSaying @((@'
@pytest.mark.parametrize(
'@), (@'
    "{0}",
'@ -f $script:field), (@'
    PLATFORMS,
'@), ')') | Should -BeNullOrEmpty
    }
    It 'control: argnames given as a tuple' {
        Get-CopyRow $script:fieldSaying @((@'
@pytest.mark.parametrize(("{0}", "{1}"), PAIRS)
'@ -f (Get-Word), $script:field)) | Should -BeNullOrEmpty
    }
    It 'control: argnames given as a list on their own line' {
        Get-CopyRow $script:fieldSaying @((@'
@pytest.mark.parametrize(
'@), (@'
    ["{0}", "{1}"],
'@ -f (Get-Word), $script:field), (@'
    PAIRS,
'@), ')') | Should -BeNullOrEmpty
    }
    It 'must-fire: production text among parametrize values' {
        Get-CopyRow $script:fieldSaying @((@'
@pytest.mark.parametrize("{1}", ["{0}"])
'@ -f $script:field, (Get-LowercaseToken))) | Should -Not -BeNullOrEmpty
    }
    It 'control: a single-line docstring' {
        Get-CopyRow $script:saying @((@'
    """{0}"""
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: an ids value' {
        Get-CopyRow $script:saying @((@'
@pytest.mark.parametrize("{1}", VALUES, ids=["{0}"])
'@ -f $script:said, (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an assertion message' {
        Get-CopyRow $script:saying @((@'
    assert ready(), "{0}"
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'must-fire: production text inside an assertion condition' {
        Get-CopyRow $script:saying @((@'
    assert matches(value, "{0}")
'@ -f $script:said)) | Should -Not -BeNullOrEmpty
    }
    It 'control: a dict key' {
        Get-CopyRow $script:saying @((@'
    table = {{"{0}": value}}
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: a .get key' {
        Get-CopyRow $script:saying @((@'
    table.get("{0}")
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: an attribute name handed to getattr' {
        Get-CopyRow $script:saying @((@'
    getattr(module, "{0}")
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: an environment variable name handed to monkeypatch' {
        Get-CopyRow $script:saying @((@'
    monkeypatch.setenv("{0}", value)
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: a patch target' {
        Get-CopyRow $script:saying @((@'
    monkeypatch.setattr(module, "{0}", value)
'@ -f $script:said)) | Should -BeNullOrEmpty
    }
    It 'control: a match value' {
        Get-CopyRow $script:saying @((@'
    with pytest.raises(ValueError, match="{0}"):
'@ -f $script:said), (@'
        pass
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: production text as a dict value' {
        Get-CopyRow $script:saying @((@'
    values = {{"{1}": "{0}"}}
'@ -f $script:said, (Get-LowercaseToken))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: production text as the value setattr writes' {
        Get-CopyRow $script:saying @((@'
    setattr(module, "{1}", "{0}")
'@ -f $script:said, (Get-LowercaseToken))) | Should -Not -BeNullOrEmpty
    }
    It 'control: a production file that repeats its own text' {
        (Get-CopyRow ($script:saying + @((@'
    raise missing("{0}")
'@ -f $script:said))) @((@'
    lookup = fetch("{0}")
'@ -f $script:said))).Area | Should -Not -Contain $script:scanProductionArea
    }
}

Describe 'Rule 11 over a test-owned Python constants module' {
    BeforeAll {
        $script:said = Get-Phrase
        $script:production = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath (Get-Word) -AdditionalChildPath (Get-Word), "$(Get-Word)$script:pythonModuleExtension") -Lines @((@'
READY_LOG = "{0}"
'@ -f $script:said))
    }
    It 'control: an oracle in a test-owned constants module' {
        $oracle = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath (Get-Last $script:pythonTestFolders) -AdditionalChildPath "$(Get-Word)$script:pyConstantsSuffix$script:pythonModuleExtension") -Lines @((@'
LEVELS = (
'@), (@'
    "{0}",
'@ -f $script:said), ')')
        Invoke-CopiedProductionTextScan -Files @($script:production, $oracle) | Should -BeNullOrEmpty
    }
    It 'must-fire: a constants module that holds logic' {
        $lookalike = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath (Get-Last $script:pythonTestFolders) -AdditionalChildPath "$(Get-Word)$script:pyConstantsSuffix$script:pythonModuleExtension") -Lines @((@'
LEVELS = (
'@), (@'
    "{0}",
'@ -f $script:said), ')', (Get-BlankLine), (@'
def level(index):
'@), (@'
    return LEVELS[index]
'@))
        Invoke-CopiedProductionTextScan -Files @($script:production, $lookalike) | Should -Not -BeNullOrEmpty
    }
}

Describe 'Get-TestDataFileFinding' {
    BeforeAll {
        $script:selectorAndValue = @((@'
        await page.Locator(".{0}").ClickAsync();
'@ -f (Get-Word)), (@'
        var label = "{0} {1}";
'@ -f (Get-Word), (Get-Word)))
    }
    It 'must-fire: an E2E line is judged by rule 10' {
        @(Get-SnippetRow -Lines $script:selectorAndValue -Rel (Get-RowRel $script:e2eFolder) -Area $script:scanE2EArea | Where-Object Rule -EQ $script:selectionRule) | Should -Not -BeNullOrEmpty
    }
    It 'control: rule 10 absent judges no E2E line by it' {
        @(Get-SnippetRow -Lines $script:selectorAndValue -Rel (Get-RowRel $script:e2eFolder) -Area $script:scanE2EArea -Rules $script:testDataRule | Where-Object Rule -EQ $script:selectionRule) | Should -BeNullOrEmpty
    }
    It 'must-fire: an E2E line is swept by rule 11' {
        @(Get-SnippetRow -Lines $script:selectorAndValue -Rel (Get-RowRel $script:e2eFolder) -Area $script:scanE2EArea | Where-Object Rule -EQ $script:testDataRule) | Should -Not -BeNullOrEmpty
    }
    It 'control: rule 11 absent sweeps no literal' {
        @(Get-SnippetRow -Lines $script:selectorAndValue -Rel (Get-RowRel $script:e2eFolder) -Area $script:scanE2EArea -Rules $script:selectionRule | Where-Object Rule -EQ $script:testDataRule) | Should -BeNullOrEmpty
    }
    It 'control: a line outside the E2E area is judged by no rule 10 check' {
        @(Get-SnippetRow -Lines $script:selectorAndValue -Rel (Get-RowRel $script:unitProject) -Area $script:scanUnitArea | Where-Object Rule -EQ $script:selectionRule) | Should -BeNullOrEmpty
    }
}

Describe 'Rule 11 over production C# and TypeScript' {
    BeforeAll {
        function Get-ProductionRow([string[]]$Lines, [string]$Suffix) {
            @(Get-SnippetRow -Lines $Lines -Rel (Get-RowRel (Get-LowercaseToken) $Suffix) -Area $script:scanProductionArea -Rules $script:testDataRule | Where-Object Rule -EQ $script:testDataRule)
        }
        function Get-FixtureLine([string]$Source) { $Source -split "`n" }
        function Get-MarkedLine([string[]]$Lines, [string]$Marker) {
            $match, $null = @($Lines | Select-String -SimpleMatch $Marker)
            $match.LineNumber
        }
        $script:constantName = (Get-UppercaseToken) + '_' + (Get-UppercaseToken)
    }
    It 'must-fire: a C# method body returns a quoted value' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
    public string Read() {{
        return "{0} {1}";
    }}
'@ -f $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:csharpSourceExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'must-fire: a C# method body compares a number' {
        $number = Get-Number
        $lines = Get-FixtureLine (@'
    public bool Over(int value) {{
        return value > {0};
    }}
'@ -f $number)
        (Get-ProductionRow -Lines $lines -Suffix $script:csharpSourceExtension).Line | Should -Be @(Get-MarkedLine $lines "$number")
    }
    It 'control: a C# const field defines its literal' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
    private const string {0} = "{1} {2}";
'@ -f (Get-CapitalizedWord), (Get-Word), (Get-Word))) -Suffix $script:csharpSourceExtension | Should -BeNullOrEmpty
    }
    It 'control: a C# static readonly field spanning lines defines every literal in it' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
    private static readonly string[] {0} =
        ["{1} {2}", "{3} {4}"];
'@ -f (Get-CapitalizedWord), (Get-Word), (Get-Word), (Get-Word), (Get-Word))) -Suffix $script:csharpSourceExtension | Should -BeNullOrEmpty
    }
    It 'must-fire: a C# readonly instance field is no constant' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
    private readonly string {0} = "{1} {2}";
'@ -f (Get-CapitalizedWord), $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:csharpSourceExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'must-fire: a C# static readonly delegate is a function, not a constant' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
    private static readonly Func<string> {0} = () => "{1} {2}";
'@ -f (Get-CapitalizedWord), $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:csharpSourceExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'must-fire: a C# raw string block outside a constant is one literal' {
        $lines = Get-FixtureLine (@'
    public string Read() => """
        {0} {1}
        """;
'@ -f (Get-Word), (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:csharpSourceExtension).Category | Should -Contain $script:rawStringCategory
    }
    It 'control: a C# const raw string block defines its body' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
    private const string {0} = """
        {1} {2}
        """;
'@ -f (Get-CapitalizedWord), (Get-Word), (Get-Word))) -Suffix $script:csharpSourceExtension | Should -BeNullOrEmpty
    }
    It 'must-fire: a TypeScript function returns a quoted value' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
export function read(): string {{
  return "{0} {1}";
}}
'@ -f $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:typeScriptExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'control: a TypeScript module constant defines its literal' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
export const {0} = "{1} {2}";
'@ -f $script:constantName, (Get-Word), (Get-Word))) -Suffix $script:typeScriptExtension | Should -BeNullOrEmpty
    }
    It 'control: a TypeScript static readonly class constant defines its literal' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
export class {0} {{
  static readonly {1} = "{2} {3}";
}}
'@ -f (Get-CapitalizedWord), $script:constantName, (Get-Word), (Get-Word))) -Suffix $script:typeScriptExtension | Should -BeNullOrEmpty
    }
    It 'control: a TypeScript module constant spanning lines defines every literal in it' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
const {0} = [
  "{1} {2}",
];
'@ -f $script:constantName, (Get-Word), (Get-Word))) -Suffix $script:typeScriptExtension | Should -BeNullOrEmpty
    }
    It 'must-fire: the statement after a constant whose bracketed URL holds two slashes' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
const {0} = [
  ["{8}://{1}.{2}/{3}", "{4} {5}"],
];
export function read(): string {{ return "{6} {7}"; }}
'@ -f $script:constantName, (Get-Word), (Get-Word), (Get-Word), (Get-Word), (Get-Word), $marker, (Get-Word), (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:typeScriptExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'must-fire: a TypeScript lower-case const holding a function is no constant' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
export const {0} = () => {{
  return "{1} {2}";
}};
'@ -f (Get-Word), $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:typeScriptExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'control: the module name of a TypeScript module augmentation' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
declare module '{0}-{1}' {{
'@ -f (Get-Word), (Get-Word))) -Suffix $script:typeScriptExtension | Should -BeNullOrEmpty
    }
    It 'control: the class list of an Angular host block' {
        Get-ProductionRow -Lines (Get-FixtureLine (@'
  host: {{ class: '{0} {1}' }},
'@ -f (Get-Word), (Get-Word))) -Suffix $script:typeScriptExtension | Should -BeNullOrEmpty
    }
    It 'must-fire: any other property of an Angular host block' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
  host: {{ {0}: '{1} {2}' }},
'@ -f (Get-Word), $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:typeScriptExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'must-fire: a second host property after the class list' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
  host: {{ class: '{0}', {1}: '{2} {3}' }},
'@ -f (Get-Word), (Get-Word), $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:typeScriptExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'must-fire: a class property outside a host block' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
  {0}: {{ class: '{1} {2}' }},
'@ -f (Get-Word), $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:typeScriptExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
    It 'must-fire: an upper-case TypeScript const holding an arrow is a function, not a constant' {
        $marker = Get-Word
        $lines = Get-FixtureLine (@'
export const {0} = () => "{1} {2}";
'@ -f $script:constantName, $marker, (Get-Word))
        (Get-ProductionRow -Lines $lines -Suffix $script:typeScriptExtension).Line | Should -Be @(Get-MarkedLine $lines $marker)
    }
}

Describe 'ConvertTo-CopyScanFile' {
    It 'names a Python file under tests\ a unit test' {
        $rel = Get-PythonTestRel
        (ConvertTo-CopyScanFile -Path (Join-Path $TestDrive $rel) -Repo $script:repo -Rel $rel -Text (Get-Word)).Area | Should -Be $script:scanUnitArea
    }
    It 'control: names any other Python file production' {
        $rel = Join-Path -Path $script:repo -ChildPath (Get-Word) -AdditionalChildPath "$(Get-Word)$script:pythonModuleExtension"
        (ConvertTo-CopyScanFile -Path (Join-Path $TestDrive $rel) -Repo $script:repo -Rel $rel -Text (Get-Word)).Area | Should -Be $script:scanProductionArea
    }
}

Describe 'Rule 11 over the E2E positions that name something outside the test' {
    It 'control: a selector argument names the page, not data' {
        Get-E2ERow @((@'
        await page.ClickAsync("#{0}");
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the value beside a selector is generated' {
        (Get-E2ERow @((@'
        await page.FillAsync("#{0}", "{1}");
'@ -f (Get-Word), (Get-Number)))).Disposition | Should -Be $script:generateDisposition
    }
    It 'control: a navigation route' {
        Get-E2ERow @((@'
        await page.GotoAsync("/{0}/{1}");
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a route opening with a borrowed route constant' {
        Get-E2ERow @((@'
        await page.GotoAsync($"{{{5}.{4}}}/{0}/{1}?{3}={{{2}}}");
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-CapitalizedWord), (Get-CapitalizedWord))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a route opening with a local hole' {
        (Get-E2ERow @((@'
        await page.GotoAsync($"{{{2}}}/{0}/{1}");
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a borrowed constant that is not route-shaped' {
        (Get-E2ERow @((@'
        var borrowedKey = cache.GetAsync($"{{{2}.{1}}}:{0}");
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a glob route registration' {
        Get-E2ERow @((@'
        await page.RouteAsync("**/{0}/**", route => route.ContinueAsync());
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: an HttpClient route' {
        Get-E2ERow @((@'
        var response = await _client.PostAsJsonAsync("/{0}", body);
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a route-shaped literal on a non-route call' {
        (Get-E2ERow @((@'
        var routeShaped = Describe("/{0}");
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a route wrapped onto its own line' {
        Get-E2ERow @((@'
        var wrapped = await _client.PostAsJsonAsync(
'@), (@'
            "/{0}/{1}",
'@ -f (Get-Word), (Get-Word)), (@'
            body);
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a wrapped request body beside a wrapped route' {
        $lines = @((@'
        var wrapped = await _client.PostAsJsonAsync(
'@), (@'
            "/{0}",
'@ -f (Get-Word)), (@'
            new ChatRequest("{0} {1}"));
'@ -f (Get-Word), (Get-Word)))
        (Get-E2ERow $lines).Line | Should -Be @($lines.Count)
    }
    It 'control: a route in an HttpRequestMessage' {
        Get-E2ERow @((@'
        using var built = new HttpRequestMessage(HttpMethod.Post, "/{0}/{1}")
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the body beside a constructed request' {
        $lines = @((@'
        using var built = new HttpRequestMessage(HttpMethod.Post, "/{0}")
'@ -f (Get-Word)), '        {', ($flagged = (@'
            Content = new StringContent("{0} {1}"),
'@ -f (Get-Word), (Get-Word))), '        };')
        (Get-E2ERow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'control: a URL matcher' {
        Get-E2ERow @((@'
        await Assertions.Expect(page).ToHaveURLAsync(new Regex("/{0}/{1}"));
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a JSON property name' {
        Get-E2ERow @((@'
        Assert.Equal(expected, body.GetProperty("{0}").GetString());
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same word outside GetProperty' {
        (Get-E2ERow @((@'
        var lookedUp = Lookup("{0}");
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an xUnit skip reason' {
        Get-E2ERow @((@'
        Assert.SkipUnless(request is not null, "{0} {1} {2}.");
'@ -f (Get-Word), (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a punctuation separator argument' {
        Get-E2ERow @((@'
        var stripped = sharedKey.Replace(" ", string.Empty, StringComparison.Ordinal);
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a worded Replace argument' {
        (Get-E2ERow @((@'
        return stripped.Replace("{0}", city, StringComparison.Ordinal);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an HTTP header name' {
        Get-E2ERow @((@'
        request.Headers.Remove("{2}-{0}-{1}");
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the header value beside its name' {
        (Get-E2ERow @((@'
        request.Headers.Add("{2}-{0}", "{1}");
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a User-Agent value' {
        (Get-E2ERow @((@'
        request.Headers.TryAddWithoutValidation("{3}-{2}", "{0}/{1}");
'@ -f (Get-Word), (Get-Number), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a SQL parameter name' {
        Get-E2ERow @((@'
        cmd.Parameters.AddWithValue("@{0}", id);
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a SQL parameter value' {
        (Get-E2ERow @((@'
        cmd.Parameters.AddWithValue("@{0}", "{1}");
'@ -f (Get-UppercaseToken), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an environment variable name' {
        Get-E2ERow @((@'
        var runId = Environment.GetEnvironmentVariable("{0}_{1}");
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: an environment variable value' {
        (Get-E2ERow @((@'
        Environment.SetEnvironmentVariable("{0}", "{1}-{2}");
'@ -f (Get-UppercaseToken), (Get-Word), (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an attribute name ToHaveAttributeAsync reads' {
        Get-E2ERow @((@'
        await Assertions.Expect(page.Locator("#{0}")).ToHaveAttributeAsync("{2}-{1}", expectedCode);
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the attribute value beside its name' {
        (Get-E2ERow @((@'
        await Assertions.Expect(page.Locator("#{0}")).ToHaveAttributeAsync("{3}-{1}", "{2}");
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a variable name read through EnvironmentSetting.Count' {
        Get-E2ERow @((@'
        var steps = EnvironmentSetting.Count("{0}", DefaultSteps, MinSteps, MaxSteps);
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a variable name read through EnvironmentSetting.Percent' {
        Get-E2ERow @((@'
        var share = EnvironmentSetting.Percent("{0}", DefaultShare, MinShare, MaxShare);
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a variable name read through EnvironmentSetting.Text' {
        Get-E2ERow @((@'
        var label = EnvironmentSetting.Text("{0}", DefaultLabel);
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the default beside an EnvironmentSetting variable name' {
        (Get-E2ERow @((@'
        var tag = EnvironmentSetting.Text("{0}", "{1}");
'@ -f (Get-UppercaseToken), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a const the file hands EnvironmentSetting as a default' {
        $lines = @((@'
    private const int DefaultSteps = {0};
'@ -f (Get-Number)), (@'
        var steps = EnvironmentSetting.Count("{0}", DefaultSteps, MinSteps, MaxSteps);
'@ -f (Get-UppercaseToken)))
        Get-E2ERow $lines | Should -BeNullOrEmpty
    }
    It 'control: a const the file hands EnvironmentSetting as a bound' {
        $lines = @((@'
    private const int MaxSteps = {0};
'@ -f (Get-Number)), (@'
        var steps = EnvironmentSetting.Count("{0}", DefaultSteps, MinSteps, MaxSteps);
'@ -f (Get-UppercaseToken)))
        Get-E2ERow $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a const in that file that EnvironmentSetting never reads' {
        $lines = @((@'
    private const int UnrelatedBudget = {0};
'@ -f (Get-Number)), (@'
        var steps = EnvironmentSetting.Count("{0}", DefaultSteps, MinSteps, MaxSteps);
'@ -f (Get-UppercaseToken)))
        (Get-E2ERow $lines).Line | Should -Be @(Get-LineNumber $lines (Get-First $lines))
    }
    It 'control: a const the file hands GetEnvironmentVariable as the variable name' {
        $lines = @((@'
    private const string HeadedVariable = "{0}";
'@ -f (Get-UppercaseToken)), (@'
        var headed = string.Equals(Environment.GetEnvironmentVariable(HeadedVariable), HeadedEnabledValue, StringComparison.Ordinal);
'@))
        Get-E2ERow $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: the value const compared with that variable on the same line' {
        $lines = @((@'
    private const string HeadedEnabledValue = "{0}";
'@ -f (Get-Word)), (@'
        var headed = string.Equals(Environment.GetEnvironmentVariable(HeadedVariable), HeadedEnabledValue, StringComparison.Ordinal);
'@))
        (Get-E2ERow $lines).Line | Should -Be @(Get-LineNumber $lines (Get-First $lines))
    }
    It 'control: the arguments of a multi-line SuppressMessage' {
        Get-E2ERow @((@'
    [SuppressMessage(
'@), (@'
        "{0}",
'@ -f (Get-UppercaseToken)), (@'
        "{3}{0}:{1} {2}",
'@ -f (Get-Number), (Get-Word), (Get-Word), (Get-UppercaseToken)), (@'
        Justification = "{0} {1}.")]
'@ -f (Get-Word), (Get-Word))) |
            Should -BeNullOrEmpty
    }
    It 'must-fire: a literal on the signature once the attribute has closed' {
        $lines = @((@'
    [SuppressMessage(
'@), (@'
        "{0}",
'@ -f (Get-UppercaseToken)), (@'
        Justification = "{0} {1}.")]
'@ -f (Get-Word), (Get-Word)),
            (@'
    private static string AfterTheAttribute(string mode = "{0}") => mode;
'@ -f (Get-Word)))
        (Get-E2ERow $lines).Line | Should -Be @($lines.Count)
    }
    It 'control: an inline script handed to EvaluateAsync' {
        Get-E2ERow @((@'
        await page.EvaluateAsync<string>("() => {1}.{2}.{0}");
'@ -f (Get-Word), (Get-LowercaseToken), (Get-First $script:pageTextTargets))) | Should -BeNullOrEmpty
    }
    It 'control: a script wrapped onto the line after AddInitScriptAsync' {
        Get-E2ERow @((@'
        await page.AddInitScriptAsync(
'@), (@'
            "{2}.{0} = {1};");
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a const the file hands EvaluateAsync as its script' {
        Get-E2ERow @((@'
    private const string PageTitleScript = "() => {1}.{0}";
'@ -f (Get-Word), (Get-LowercaseToken)), (@'
        await page.EvaluateAsync<string>(PageTitleScript);
'@)) | Should -BeNullOrEmpty
    }
    It 'control: a wrapped const value the file hands WaitForFunctionAsync' {
        Get-E2ERow @((@'
    private const string WrappedHrefScript =
'@), (@'
        "() => {2}.{1}.{0}";
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)), (@'
        await page.WaitForFunctionAsync(WrappedHrefScript);
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: an argument handed to the script' {
        (Get-E2ERow @((@'
        await page.EvaluateAsync<string>("() => {2}.{1}", "{0}");
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a raw block opened as the script argument' {
        Get-E2ERow @((@'
        await page.EvaluateHandleAsync("""
'@), (@'
            () => document.querySelector('{0}')
'@ -f (Get-Word)), '            """);') | Should -BeNullOrEmpty
    }
    It 'control: a verbatim block opened on the line after the call' {
        Get-E2ERow @((@'
        await page.EvaluateAsync<int>(
'@), (@'
            @"() => document.{0}.length
'@ -f (Get-Word)), (@'
                + document.{0}.length");
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: an id selector, which rule 10 mandates' {
        Get-E2ERow @((@'
        var railId = "#{0}";
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: an id-prefix attribute selector' {
        Get-E2ERow @((@'
        var cards = "[id^='{0}-']";
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a plain literal beside an id selector on the same line' {
        (Get-E2ERow @((@'
        var rail = NavigateAction("{0}", CommonWeight, railId);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a class selector, which rule 10 rejects' {
        (Get-E2ERow @((@'
        var byClass = ".{0}";
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a const the language compels as a default parameter value' {
        Get-E2ERow @((@'
    private const string DefaultLinkPrefix = "{0}";
'@ -f (Get-Word)), (@'
    private static string ExtractLink(string body, string urlPrefix = DefaultLinkPrefix) => urlPrefix + body;
'@)) | Should -BeNullOrEmpty
    }
    It 'control: a case label' {
        Get-E2ERow @((@'
            case "{0}":
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a verb held in a local' {
        (Get-E2ERow @((@'
        var fallbackVerb = "{0}";
'@ -f (Get-UppercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a route asserted against page.Url' {
        Get-E2ERow @((@'
        Assert.DoesNotContain("/{0}/{1}", page.Url, StringComparison.Ordinal);
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same shape on a non-URL receiver' {
        (Get-E2ERow @((@'
        Assert.DoesNotContain("/{0}/{1}", bodyText, StringComparison.Ordinal);
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a Contains asked by a URL receiver' {
        Get-E2ERow @((@'
        var onCallback = page.Url.Contains("{0}:{1}", StringComparison.Ordinal);
'@ -f (Get-Word), (Get-Number))) | Should -BeNullOrEmpty
    }
    It 'control: a lowercase url receiver' {
        Get-E2ERow @((@'
        await page.WaitForURLAsync(url => url.Contains("/{0}/{1}", StringComparison.Ordinal));
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a path asserted against new Uri(...)' {
        Get-E2ERow @((@'
        Assert.Equal("/{0}/{1}", new Uri(page.Url).AbsolutePath);
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same path on a string receiver' {
        (Get-E2ERow @((@'
        Assert.Equal("/{0}/{1}", bodyText);
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a URL-valued datum on a *Url property moves to a SUT constant' {
        (Get-E2ERow @((@'
        Assert.Equal("{4}://{0}.{3}/{1}.{2}", user.AvatarUrl);
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:sutConstantDisposition
    }
    It 'must-fire: a cache key passed to GetAsync' {
        (Get-E2ERow @((@'
        var cached = cache.GetAsync("{0}-{1}");
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a property name passed to a JSON reader helper' {
        $lines = @((@'
        var readName = ReadString(root, "{0}");
'@ -f (Get-Word)), (@'
    private static string? ReadString(JsonElement root, string propertyName) =>
'@), (@'
        root.TryGetProperty(propertyName, out var value) ? value.GetString() : null;
'@))
        Get-E2ERow $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal passed to a helper that reads no property' {
        $lines = @((@'
        var describedName = Describe(root, "{0}");
'@ -f (Get-Word)), (@'
    private static string Describe(JsonElement root, string label) => label;
'@))
        (Get-E2ERow $lines).Line | Should -Be @(Get-LineNumber $lines (Get-First $lines))
    }
    It 'control: an OData system query option' {
        Get-E2ERow @((@'
        query.TryGetValue("$filter", out var filter);
'@)) | Should -BeNullOrEmpty
    }
    It 'control: an OData annotation name' {
        Get-E2ERow @((@'
        response["@odata.count"] = count;
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: an ordinary query key beside the OData names' {
        (Get-E2ERow @((@'
        query.TryGetValue("{0}", out var read);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: an invented dollar-prefixed option' {
        (Get-E2ERow @((@'
        query.TryGetValue("${0}", out var invented);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: seeded store data in E2E' {
        (Get-E2ERow @((@'
        _fixture.CatalogStore.Create("{0} {1}");
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: the line after a literal ending in an at-sign is still swept' {
        $lines = @((@'
        var atSign = "@";
'@), (@'
        var afterTheAtSign = "{0}";
'@ -f (Get-Word)))
        (Get-E2ERow $lines).Line | Should -Contain $lines.Count
    }
}

Describe 'Rule 11 over multi-line verbatim blocks' {
    BeforeAll {
        $script:verbatim = @((@'
        var script = @"
'@), (@'
            const button = document.querySelector('#{0}');
'@ -f (Get-Word)), (@'
            const attempts = {0};
'@ -f (Get-Number)), '        ";', (@'
        return script;
'@))
    }
    It 'must-fire: a multi-line verbatim block is reported once, at its opening, for triage' {
        (Get-E2ERow $script:verbatim).Disposition | Should -Be @($script:needsTriageDisposition)
    }
    It 'control: nothing inside the block is swept' {
        (Get-E2ERow $script:verbatim).Line | Should -Be @(Get-LineNumber $script:verbatim (Get-First $script:verbatim))
    }
    It 'must-fire: a verbatim string that closes on its own line is still swept' {
        (Get-E2ERow @((@'
    public string ClosedOnOneLine() => Describe(@"{0}");
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
}

Describe 'Rule 11 over generated test data and named locals' {
    It 'control: a Reqnroll step-binding pattern' {
        Get-UnitRow @((@'
    [Given("{2} {0} {3} {2} {1}")]
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a lookalike of a step attribute' {
        (Get-UnitRow @((@'
    [GivenData("{2} {0} {1}")]
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a raw-string block that is not a named SQL statement is reported once, for triage' {
        (Get-UnitRow @((@'
        const string payloadBody = """
'@), (@'
            {{"{0}": {1}}}
'@ -f (Get-Word), (Get-Number)), '            """;')).Disposition | Should -Be @($script:needsTriageDisposition)
    }
    It 'control: a raw-string constant named *Sql and the numbers inside it' {
        Get-UnitRow @((@'
        const string insertSql = """
'@), (@'
            INSERT INTO {0} (id, name)
'@ -f (Get-Word)), (@'
            VALUES (${0}, ${1})
'@ -f (Get-Number), (Get-Number)), '            """;') | Should -BeNullOrEmpty
    }
    It 'must-fire: a self-contained raw string is reported once, for triage' {
        (Get-UnitRow @((@'
        var seeded = Deserialize("""{{"id": {0}, "kind": "{1}"}}""");
'@ -f (Get-Number), (Get-Word)))).Disposition | Should -Be @($script:needsTriageDisposition)
    }
    It 'must-fire: a literal beside a self-contained raw string' {
        (Get-UnitRow @((@'
        var described = string.Concat(Deserialize("""{{"id": {0}}}"""), "{1}");
'@ -f (Get-Number), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a magic string bound to a local' {
        (Get-UnitRow @((@'
        var label = "{0}";
'@ -f (Get-Word)))).Disposition | Should -Be @($script:generateDisposition)
    }
    It 'control: a DataTable column label' {
        Get-UnitRow @((@'
        table.Columns.Add("{0}", typeof(string));
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an InlineData composite-format template' {
        Get-UnitRow @((@'
    [InlineData("({{{2}}}) {{{1}}}-{{{0}}}")]
'@ -f (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'control: an interpolation whose literal segments are punctuation' {
        Get-UnitRow @((@'
        var header = $"{{{1}}} {{{0}}}";
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: an interpolation carrying a word' {
        (Get-UnitRow @((@'
        var header = $"{0} {{{1}}}";
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a concatenated literal that is punctuation only' {
        Get-UnitRow @((@'
        Assert.Equal(keyword + "%", Capture().Parameters["@{0}"].Value);
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a concatenated literal carrying a word' {
        (Get-UnitRow @((@'
        Assert.Equal(keyword + " {0} ", Capture().Parameters["@{1}"].Value);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a SQL parameter name in a Parameters indexer' {
        Get-UnitRow @((@'
        var bound = insert.Parameters["@{0}"].Value;
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: SQL text asserted against the captured statement' {
        Get-UnitRow @((@'
        Assert.Contains("{1} {0}", sql, StringComparison.Ordinal);
'@ -f (Get-Word), $script:sqlInsertInto)) | Should -BeNullOrEmpty
    }
    It 'control: SQL Server text and the failure message on one line' {
        Get-UnitRow @((@'
        Assert.True(sql.Contains("[{4}].[{0}]", StringComparison.Ordinal), "{3} {1} {2}");
'@ -f (Get-UppercaseToken), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: SQL text asserted through an indexed receiver' {
        Get-UnitRow @((@'
        Assert.Contains("{1} {0}", executed[insertStatement].CommandText, StringComparison.Ordinal);
'@ -f (Get-Word), $script:sqlInsertInto)) | Should -BeNullOrEmpty
    }
    It 'control: interpolated SQL asserted against the statement' {
        Get-UnitRow @((@'
        var containsSql = Capture().CommandText;
'@), (@'
        Assert.Equal($"{5}({0}, '{{{4}}}*') {3} {2} = {1}", containsSql);
'@ -f (Get-Word), (Get-GeneratedNumber), (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: an interpolation asserted against a non-SQL receiver' {
        $lines = @((@'
        var label = Capture().Label;
'@), (@'
        Assert.Equal($"{0} {{{3}}} {2} {1}", label);
'@ -f (Get-Word), (Get-Word), (Get-UppercaseToken), (Get-LowercaseToken)))
        (Get-UnitRow $lines).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: a magic string through an indexer on a non-SQL receiver' {
        (Get-UnitRow @((@'
        Assert.Contains("{0}", executed[firstRow].Denomination, StringComparison.Ordinal);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a generator scaled by arithmetic into a named local' {
        Get-UnitRow @((@'
        var starRating = Random.Shared.Next(LowestStars, HighestStars) / HalfStarStep;
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a generator passed as an argument is extracted to a named local' {
        (Get-UnitRow @((@'
        var accepted = Sink.Accept(Guid.NewGuid());
'@))).Disposition | Should -Contain $script:extractLocalDisposition
    }
    It 'control: a wrapped exception message on its own line' {
        Get-UnitRow @((@'
        var failure = new InvalidOperationException(
'@), (@'
            "{7} {0} {1}, {6} {2} {5} {4} {3}");
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an interpolated exception message' {
        Get-UnitRow @((@'
        var failure = new InvalidOperationException($"{{{3}({2})}} {0} {1}");
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), $script:nameofKeyword)) | Should -BeNullOrEmpty
    }
    It 'control: a ToString format specifier' {
        Get-UnitRow @((@'
        var sessionKey = Guid.NewGuid().ToString("{0}");
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a suffixed magic number' {
        (Get-UnitRow @((@'
        Assert.Equal({0}m, total);
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a zero-fraction magic number' {
        (Get-UnitRow @((@'
        Assert.Equal({0}.0, average);
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
}

Describe 'Rule 11 over a literal pinned against a member' {
    It 'control: a literal pinned against a production constant' {
        Get-UnitRow @((@'
        Assert.Equal("{0}.{1}", Telemetry.Metrics.{2});
'@ -f (Get-Word), (Get-Word), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal compared to a result' {
        (Get-UnitRow @((@'
        Assert.Equal("{0}", church.Denomination);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: the root path is a boundary' {
        Get-UnitRow @((@'
        Assert.True(Seed().Contains("/"));
'@)) | Should -BeNullOrEmpty
    }
    It 'control: a literal pinned against a test-owned constant' {
        Get-UnitRow @((@'
        Assert.Equal("{0}", UnitCollection.Name);
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a collection expression pinned against a production member' {
        Get-UnitRow @((@'
        Assert.Equal(
'@), (@'
            ["{0}", "{1}"],
'@ -f (Get-Word), (Get-Word)), (@'
            Telemetry.Metrics.SystemQueryOptions);
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a collection expression compared to a local' {
        $lines = @((@'
        Assert.Equal(
'@), ($flagged = (@'
            ["{0}", "{1}"],
'@ -f (Get-Word), (Get-Word))), (@'
            actualOptions);
'@))
        (Get-UnitRow $lines).Line | Should -Contain (Get-LineNumber $lines $flagged)
    }
    It 'control: a literal pinned against a production constant read under Act' {
        $lines = @((@'
        // Act
'@), (@'
        var counterName = Telemetry.Metrics.{0};
'@ -f (Get-UppercaseToken)), (Get-BlankLine), (@'
        // Assert
'@), (@'
        Assert.Equal("{0}.{1}", counterName);
'@ -f (Get-Word), (Get-Word)))
        Get-UnitRow $lines | Should -BeNullOrEmpty
    }
    It 'control: a literal pair pinned against production members read under Act' {
        $lines = @((@'
        // Act
'@), (@'
        string[] claim = [Telemetry.Metrics.ModeratorClaimType, Telemetry.Metrics.ModeratorClaimValue];
'@), (Get-BlankLine), (@'
        // Assert
'@), (@'
        Assert.Equal(["{0}", "{1}"], claim);
'@ -f (Get-Word), (Get-Word)))
        Get-UnitRow $lines | Should -BeNullOrEmpty
    }
    It 'control: every line of a multi-line expected-literals local pinned against production members' {
        $lines = @((@'
        // Arrange
'@), (@'
        string[] expected =
'@), '        [', (@'
            "{0}",
'@ -f (Get-Word)), (@'
            "{0}",
'@ -f (Get-Word)), '        ];', (Get-BlankLine),
            (@'
        // Act
'@), (@'
        string[] actual =
'@), '        [', (@'
            Telemetry.Metrics.GrantsRevokedCounterName,
'@), (@'
            Telemetry.Metrics.ExceptionCounterName,
'@), '        ];', (Get-BlankLine),
            (@'
        // Assert
'@), (@'
        Assert.Equal(expected, actual);
'@))
        Get-UnitRow $lines | Should -BeNullOrEmpty
    }
    It 'control: numbers pinned against production members' {
        $lines = @((@'
        // Act
'@), (@'
        int[] budget = [Telemetry.Metrics.RequestsPerMinute, Telemetry.Metrics.TokensPerMinute];
'@), (Get-BlankLine), (@'
        // Assert
'@), (@'
        Assert.Equal([{0}, {1}], budget);
'@ -f (Get-Number), (Get-Number)))
        Get-UnitRow $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a number compared to a computed result' {
        $lines = @((@'
        // Act
'@), (@'
        var computedBudget = Seed().Count();
'@), (Get-BlankLine), (@'
        // Assert
'@), (@'
        Assert.Equal({0}, computedBudget);
'@ -f (Get-Number)))
        (Get-UnitRow $lines).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: a literal compared to a computed result read under Act' {
        $lines = @((@'
        // Act
'@), (@'
        var computedName = Telemetry.Metrics.Describe();
'@), (Get-BlankLine), (@'
        // Assert
'@), (@'
        Assert.Equal("{0}", computedName);
'@ -f (Get-Word)))
        (Get-UnitRow $lines).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: a literal compared to a local that reuses a name pinned in another test' {
        $lines = @((@'
    [Fact]
'@), (@'
    public void Pinned()
'@), '    {', (@'
        var counterName = Telemetry.Metrics.ConsentDeniedCounterName;
'@), (@'
        Assert.Equal("{0}", counterName);
'@ -f (Get-Word)), '    }',
            (@'
    [Fact]
'@), (@'
    public void Unpinned()
'@), '    {', (@'
        var counterName = Seed().First();
'@), ($flagged = (@'
        Assert.Equal("{0}", counterName);
'@ -f (Get-Word))), '    }')
        (Get-UnitRow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'must-fire: an expected-literals local compared to a computed collection' {
        $flagged = (@'
        string[] expected = ["{0}", "{1}"];
'@ -f (Get-Word), (Get-Word))
        $lines = @((@'
        // Arrange
'@), $flagged, (Get-BlankLine), (@'
        // Act
'@), (@'
        var actual = Seed().ToArray();
'@), (Get-BlankLine), (@'
        // Assert
'@), (@'
        Assert.Equal(expected, actual);
'@))
        (Get-UnitRow $lines).Line | Should -Contain (Get-LineNumber $lines $flagged)
    }
    It 'control: a generator assigned to an already-named local' {
        Get-UnitRow @((@'
        string traceIdentifier;
'@), (@'
        traceIdentifier = $"{0}-{{{2}:{1}}}";
'@ -f (Get-Word), (Get-UppercaseToken), $script:guidGeneratorCall)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a copied exception message' {
        (Get-UnitRow @((@'
        Assert.Equal($"{0} '{{{1}}}'.", failure.Message);
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a copied ParamName' {
        (Get-UnitRow @((@'
        Assert.Equal("{0}", ((ArgumentException)failure).ParamName);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a lower-case word ending in host is ordinary test data' {
        (Get-UnitRow @((@'
        var loopbackHost = "{0}{1}";
'@ -f (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a PascalCase config key is production-owned (<_>)' -ForEach @($script:configKeySuffixes) {
        (Get-UnitRow @((@'
        var configuredHost = "{0}{1}";
'@ -f (Get-CapitalizedWord), ($_)))).Disposition | Should -Contain $script:sutConstantDisposition
    }
    It 'control: a SQL parameter name asked through Parameters.Contains' {
        Get-UnitRow @((@'
        Assert.True(insert.Parameters.Contains("@{0}"));
'@ -f (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a magic string in a non-Parameters Contains' {
        (Get-UnitRow @((@'
        Assert.True(insert.Tags.Contains("{0}"));
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a magic string beside a Parameters indexer' {
        (Get-UnitRow @((@'
        Assert.Equal("{0}", insert.Parameters["@{1}"].Value);
'@ -f (Get-Word), (Get-UppercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: SQL-shaped text asserted against a non-SQL receiver' {
        (Get-UnitRow @((@'
        Assert.Contains("{1} {0}", commandLog, StringComparison.Ordinal);
'@ -f (Get-Word), $script:sqlInsertInto))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a magic string inside an assert condition, beside its ignored message' {
        (Get-UnitRow @((@'
        Assert.True(church.Contains("{0}", StringComparison.Ordinal), "{4} {1} {3} {2}");
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Be @($script:generateDisposition)
    }
    It 'control: a wrapped assert message on its own line' {
        Get-UnitRow @((@'
        Assert.False(
'@), (@'
            Seed().Any(),
'@), (@'
            "{10} {9} {0} {8} {7} {6} {5} {4}, {3} {2} {1}.");
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a regex pattern asserted as a property' {
        Get-UnitRow @((@'
        Assert.Matches("[{1}-{0}]", upperCaseProperty);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a negated regex pattern' {
        Get-UnitRow @((@'
        Assert.DoesNotMatch(@"^[{2}-{1}]+@[{2}-{1}]+\.{0}$", addressProperty);
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a pinned specimen on the actual side of a match' {
        (Get-UnitRow @((@'
        Assert.Matches(@"\{3}{{{2}}}", "{0}-{1}");
'@ -f (Get-Word), (Get-Word), (Get-GeneratedNumber), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: both lines of a concatenated wrapped assert message' {
        $aFixture = Get-LowercaseToken
        Get-UnitRow @((@'
        Assert.True(
'@), (@'
            reach > limit,
'@), (@'
            "{10} {0} {9} {8} {1}, {7} {6} {5} {4} {3} {2} "
'@ -f (Get-Word), (Get-Word), $aFixture, (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)), (@'
                + $"{0} {5} {6} {4} {3} {2} ({1} {{{1}}})");
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), $aFixture, (Get-LowercaseToken), (Get-LowercaseToken))) |
            Should -BeNullOrEmpty
    }
    It 'must-fire: a literal wrapped inside an assert condition' {
        $flagged = (@'
                "{0}-{1}"
'@ -f (Get-Word), (Get-Word))
        $lines = @((@'
        Assert.True(
'@), (@'
            Seed().Contains(
'@), $flagged, (@'
                    + "-{0}"),
'@ -f (Get-Word)), (@'
            "{2} {0} {4} {3} {2} {1}");
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))
        (Get-UnitRow $lines).Line | Should -Contain (Get-LineNumber $lines $flagged)
    }
    It 'control: a target-typed exception message' {
        Get-UnitRow @((@'
    private static InvalidOperationException NotCalled() => new("{5} {0} {4} {3} {2} {1}");
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an exception subclass base message' {
        Get-UnitRow @((@'
    public FixtureDbException(bool isTransient) : base("{0} {1} {2}") => IsTransient = isTransient;
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'Rule 11 over generator methods in a test file' {
    It 'must-fire: an expression-bodied generator moves to the shared generator' {
        (Get-UnitRow @((@'
    internal static Guid NewOwnerId() => Guid.NewGuid();
'@))).Disposition | Should -Contain $script:moveToGeneratedDisposition
    }
    It 'control: an expression-bodied generator is no inlined generator' {
        (Get-UnitRow @((@'
    internal static Guid NewOwnerId() => Guid.NewGuid();
'@))).Disposition | Should -Not -Contain $script:extractLocalDisposition
    }
    It 'must-fire: a block-bodied generator' {
        (Get-UnitRow @((@'
    private static int NewAttemptBudget()
'@), '    {', (@'
        return Random.Shared.Next(Lowest, {0});
'@ -f (Get-Number)), '    }')).Disposition | Should -Contain $script:moveToGeneratedDisposition
    }
    It 'must-fire: a RandomNumberGenerator generator' {
        (Get-UnitRow @((@'
    private static byte[] NewSigningKey()
'@), '    {', (@'
        var key = new byte[KeyLength];
'@), (@'
        RandomNumberGenerator.Fill(key);
'@), (@'
        return key;
'@), '    }')).Disposition | Should -Contain $script:moveToGeneratedDisposition
    }
    It 'must-fire: a pass-through to a Generated generator' {
        (Get-UnitRow @((@'
    private static string NewRegionName() => Generated.NewCity();
'@))).Disposition | Should -Contain $script:moveToGeneratedDisposition
    }
    It 'control: a builder that only consumes generators' {
        Get-UnitRow @((@'
    private static FixtureChurch NewChurchFixture(string city) => new(city, Generated.NewZip());
'@)) | Should -BeNullOrEmpty
    }
    It 'control: the body scan stops at the method end' {
        $lines = @((@'
    private static FixtureChurch NewDetailedChurchFixture(string city)
'@), '    {', (@'
        return new FixtureChurch(city, city);
'@), '    }', (Get-BlankLine), ($flagged = (@'
    private static int NewAttemptBudget()
'@)), '    {', (@'
        return Random.Shared.Next(Lowest, {0});
'@ -f (Get-Number)), '    }')
        (Get-UnitRow $lines | Where-Object Disposition -EQ $script:moveToGeneratedDisposition).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'control: a generator bound to a named static field' {
        Get-UnitRow @((@'
    private static readonly Guid SharedFixtureChatId = Guid.NewGuid();
'@)) | Should -BeNullOrEmpty
    }
}

Describe 'Rule 11 over constants and per-project generator classes' {
    It 'control: every member of a dedicated constants class' {
        $lines = @((@'
internal static class FixtureEventConstants
'@), '{', (@'
    internal const int DroppedEventId = {0};
'@ -f (Get-Number)), (@'
    internal const string LicenseExpiredEventName = "{0}";
'@ -f (Get-UppercaseToken)),
            (@'
    internal static readonly TimeSpan PingInterval = TimeSpan.FromMilliseconds({0});
'@ -f (Get-Number)), '}')
        Get-UnitRow $lines -Rel (Get-RowRel $script:unitProject "$script:csharpConstantsName$script:csharpSourceExtension") | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal in a file that only looks like a constants class' {
        $lines = @((@'
internal static class NotReallyConstants
'@), '{', (@'
    internal static string Describe(string denomination)
'@), '    {', ($flagged = (@'
        var label = "{0}";
'@ -f (Get-Word))), (@'
        return label + denomination;
'@), '    }', '}')
        (Get-UnitRow $lines -Rel (Get-RowRel $script:unitProject "$script:csharpConstantsName$script:csharpSourceExtension")).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'control: a const an attribute in the same file requires' {
        Get-UnitRow @((@'
[CollectionDefinition(AttributeCompelledName)]
'@), (@'
public sealed class FixtureAttributeHost
'@), '{', (@'
    public const string AttributeCompelledName = "{0}";
'@ -f (Get-UppercaseToken)), '}') | Should -BeNullOrEmpty
    }
    It 'must-fire: a const no attribute names' {
        $lines = @((@'
[CollectionDefinition(AttributeCompelledName)]
'@), (@'
public sealed class FixtureAttributeHost
'@), '{', ($flagged = (@'
    public const string NoAttributeNamesThisOne = "{0}";
'@ -f (Get-Word))), '}')
        (Get-UnitRow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'must-fire: a const in a per-project generator class' {
        (Get-UnitRow @((@'
    private const string LegacySuffix = "-{0}";
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: an alphabet in a per-project generator class' {
        (Get-UnitRow @((@'
    private const string Punctuation = "!@#$%^&*()";
'@))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a hardcoded constant in a per-project generator class' {
        (Get-UnitRow @((@'
    internal static string HardcodedDenomination() => "{0}";
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: an expression-bodied generator in a per-project generator class' {
        (Get-UnitRow @((@'
    internal static string NewZip() => Random.Shared.Next({0}, {1}).ToString(CultureInfo.InvariantCulture);
'@ -f (Get-Number), (Get-Number)))).Disposition | Should -Contain $script:moveToGeneratedDisposition
    }
    It 'must-fire: a block-bodied generator in a per-project generator class' {
        (Get-UnitRow @((@'
    internal static string NewBlankRun()
'@), '    {', (@'
        return new string(' ', Random.Shared.Next(Lowest, {0}));
'@ -f (Get-Number)), '    }')).Disposition | Should -Contain $script:moveToGeneratedDisposition
    }
}

Describe 'Rule 11 over SQL text and assertion messages' {
    It 'control: a wrapped SQL constant named *Sql' {
        Get-UnitRow @((@'
    private const string StatusSql =
'@), (@'
        "{5} {0} {6} {1} {4} {3} = ${2}";
'@ -f (Get-Word), (Get-Word), (Get-GeneratedNumber), (Get-LowercaseToken), (Get-UppercaseToken), $script:sqlSelect, $script:sqlFrom)) | Should -BeNullOrEmpty
    }
    It 'control: an interpolated SQL constant named *Sql' {
        Get-UnitRow @((@'
    private const string PullIdSql = $"{2} {0} {{{1}}}";
'@ -f (Get-Word), (Get-LowercaseToken), $script:sqlSelect)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a *Sql-named constant holding no SQL' {
        (Get-UnitRow @((@'
    private const string MislabelledSql = "{0} {1}";
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: SQL text in a constant not named *Sql' {
        (Get-UnitRow @((@'
    private const string PlainQueryText = "{2} {0} {3} {1}";
'@ -f (Get-Word), (Get-Word), $script:sqlSelect, $script:sqlFrom))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an interpolated SQL statement in a *Sql-named local' {
        Get-UnitRow @((@'
        var nestedSql = $"{5} {{{4}}} {6} {0} {3} {2} = ${1}";
'@ -f (Get-Word), (Get-GeneratedNumber), (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken), $script:sqlSelect, $script:sqlFrom)) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same SQL text in a local not named *Sql' {
        (Get-UnitRow @((@'
        var nestedRows = $"{5} {0} {6} {1} {4} {3} = ${2}";
'@ -f (Get-Word), (Get-Word), (Get-GeneratedNumber), (Get-LowercaseToken), (Get-UppercaseToken), $script:sqlSelect, $script:sqlFrom))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a *Sql-named local holding no SQL' {
        (Get-UnitRow @((@'
        var mislabelledLocalSql = $"{0} {{{2}}} {1}";
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: the fragments of a nested interpolated string' {
        Get-UnitRow @((@'
        var markup = $"{{{3}({2}.{4}, $"  {{innerValue}}  ")}}{{{3}({2}.{1}, {0})}}";
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: an ordinary literal beside a nested interpolation' {
        (Get-UnitRow @((@'
        var besideTheNesting = $"{{{4}({3}.{2}, $" {{innerValue}} ")}}{0} {1}";
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an exception message whose hole holds a literal' {
        Get-UnitRow @((@'
        var thrown = Record.Exception(() =>
'@), (@'
            throw new InvalidOperationException($"{8} {{{7}({6}).{5}}}, {4} {{{3}().{2}() ?? "{0}"}} {9}: {{{1}}}"));
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) |
            Should -BeNullOrEmpty
    }
    It 'must-fire: the same shape outside an exception' {
        (Get-UnitRow @((@'
        var described = $"{9} {{{8}({7}).{6}}}, {5} {{{4}().{3}() ?? "{0} {1}"}} {2}";
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: both lines of a reason constant passed as an assertion message' {
        Get-UnitRow @((@'
        const string reason =
'@), (@'
            "{0} {2} {1} "
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)), (@'
            + "{3} {0} {2} {1}.";
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)), (Get-BlankLine), (@'
        Assert.True(accepted, reason);
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a constant compared as a value' {
        $lines = @((@'
        const string expectedLabel = "{0} {1}";
'@ -f (Get-Word), (Get-Word)), (@'
        var actualLabel = Seed().First();
'@), (@'
        Assert.Equal(expectedLabel, actualLabel);
'@))
        (Get-UnitRow $lines).Line | Should -Be @(Get-LineNumber $lines (Get-First $lines))
    }
    It 'must-fire: a reason-named constant compared as a value' {
        $lines = @((@'
        const string reason = "{0} {1}";
'@ -f (Get-Word), (Get-Word)), (@'
        Assert.Equal(reason, Seed().First());
'@))
        (Get-UnitRow $lines).Line | Should -Be @(Get-LineNumber $lines (Get-First $lines))
    }
    It 'control: SQL text passed to a helper that matches it against ExecutedSql' {
        $lines = @((@'
        Assert.Contains(Commands(), Executed("{1} {0}"));
'@ -f (Get-Word), $script:sqlInsertInto), (@'
    private static Predicate<CommandStub> Executed(string sqlFragment) =>
'@), (@'
        command => command.ExecutedSql.Contains(sqlFragment, StringComparison.Ordinal);
'@))
        Get-UnitRow $lines | Should -BeNullOrEmpty
    }
    It 'control: SQL text passed to a helper that forwards it to such a helper' {
        $lines = @((@'
        Assert.Equal(Only(Commands(), "{2} {0} {1}").Name, Seed().First());
'@ -f (Get-Word), (Get-UppercaseToken), $script:sqlUpdate), (@'
    private static Predicate<CommandStub> Executed(string sqlFragment) =>
'@),
            (@'
        command => command.ExecutedSql.Contains(sqlFragment, StringComparison.Ordinal);
'@), (@'
    private static CommandStub Only(IReadOnlyList<CommandStub> commands, string sqlFragment) =>
'@), (@'
        Assert.Single(commands, Executed(sqlFragment));
'@))
        Get-UnitRow $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal passed to a helper matching a non-SQL receiver' {
        $lines = @((@'
        Assert.Contains(Commands(), Labelled("{0} {1}"));
'@ -f (Get-Word), (Get-Word)), (@'
    private static Predicate<CommandStub> Labelled(string label) =>
'@), (@'
        command => command.Name.Contains(label, StringComparison.Ordinal);
'@))
        (Get-UnitRow $lines).Line | Should -Be @(Get-LineNumber $lines (Get-First $lines))
    }
    It 'control: SQL text wrapped onto its own line before a CommandText receiver' {
        Get-UnitRow @((@'
        Assert.Contains(
'@), (@'
            "{0} = '{1}'",
'@ -f (Get-Word), (Get-Word)), (@'
            Commands()[First].CapturedCommandText,
'@), (@'
            StringComparison.Ordinal);
'@)) | Should -BeNullOrEmpty
    }
    It 'control: SQL text against a receiver reached through a call' {
        Get-UnitRow @((@'
        Assert.Contains("{2} {0} = {1}", Assert.Single(Commands()).ExecutedSql, StringComparison.Ordinal);
'@ -f (Get-Word), (Get-LowercaseToken), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: SQL text against a null-conditional CommandText' {
        Get-UnitRow @((@'
        Assert.True(Commands()[First].CapturedCommandText?.Contains("{1} {0}", StringComparison.Ordinal) == true);
'@ -f (Get-Word), $script:sqlFrom)) | Should -BeNullOrEmpty
    }
    It 'control: SQL text located with IndexOf on a sql receiver' {
        Get-UnitRow @((@'
        var sql = Commands()[First].ExecutedSql;
'@), (@'
        Assert.True(sql.IndexOf("{2} {0} {1}", StringComparison.Ordinal) >= Origin);
'@ -f (Get-Word), (Get-LowercaseToken), $script:sqlFrom)) | Should -BeNullOrEmpty
    }
    It 'control: SQL text on the line after its ExecutedSql receiver' {
        Get-UnitRow @((@'
        Assert.True(Commands()[First].ExecutedSql
'@), (@'
            .Contains("{1} {0}", StringComparison.Ordinal));
'@ -f (Get-Word), $script:sqlInsertInto)) | Should -BeNullOrEmpty
    }
    It 'control: an interpolated SQL fragment against CommandText' {
        Get-UnitRow @((@'
        Assert.Contains(Commands(), command => command.CommandText.Contains($"{1} {{{0}}}", StringComparison.Ordinal));
'@ -f (Get-LowercaseToken), $script:sqlInsertInto)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a wrapped literal against a non-SQL receiver' {
        $lines = @((@'
        Assert.Contains(
'@), ($flagged = (@'
            "{0} {1}",
'@ -f (Get-Word), (Get-Word))), (@'
            Commands()[First].Name,
'@), (@'
            StringComparison.Ordinal);
'@))
        (Get-UnitRow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'must-fire: IndexOf on a non-SQL receiver' {
        $lines = @((@'
        var name = Commands()[First].Name;
'@), (@'
        Assert.True(name.IndexOf("{0} {1}", StringComparison.Ordinal) >= Origin);
'@ -f (Get-Word), (Get-Word)))
        (Get-UnitRow $lines).Line | Should -Be @($lines.Count)
    }
}

Describe 'Rule 11 over TypeScript test data' {
    It 'must-fire: seeded fixture data' {
        (Get-TsRow @((@'
  const seeded = {{ city: '{0}', zip: '{1}' }};
'@ -f (Get-Word), (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a magic number' {
        (Get-TsRow @((@'
  const pageSize = {0};
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a value typed into a field' {
        (Get-TsRow @((@'
  await page.locator('#{0}').fill('{1}');
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a module specifier' {
        Get-TsRow @((@'
import {{ expect }} from '@{0}/{1}';
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a test title' {
        Get-TsRow @((@'
test('{0} {1} {2}', async ({{ page }}) => {{
'@ -f (Get-Word), (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a playwright-bdd step pattern' {
        Get-TsRow @((@'
Given('{2} {0} {3} {2} {1}', async ({{ page }}) => {{}});
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a lookalike of a step function' {
        (Get-TsRow @((@'
setGiven('{2} {0} {1}', async ({{ page }}) => {{}});
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a TypeScript navigation route' {
        Get-TsRow @((@'
  await page.goto('/{0}/{1}');
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a URL assertion' {
        Get-TsRow @((@'
  await expect(page).toHaveURL('/{0}/{1}');
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a selector, an expect message and an attribute name' {
        Get-TsRow @((@'
  await expect(page.locator('#{0}'), '{6} {1} {5} {2}').toHaveAttribute('{4}-{3}', String(pageSize));
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an array index' {
        Get-TsRow @((@'
  const picked = rows[{0}];
'@ -f (Get-Number))) | Should -BeNullOrEmpty
    }
    It 'control: a typeof operand and an error message' {
        Get-TsRow @((@'
  if (typeof value !== '{5}') {{ throw new Error('{4} {0} {3} {2} {1}'); }}
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the bounds of a random generator' {
        (Get-TsRow @((@'
  const bounded = randomInt(lowest, {0});
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: the title of a parameterized test' {
        Get-TsRow @((@'
  test.each(names)('{4} %{3} {2} {1} {0}', async ({{ page }}) => {{}});
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an id handed to a ById helper' {
        Get-TsRow @((@'
  await clickById(page, '{0}-{1}-button');
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a value handed to a ById helper after the id' {
        (Get-TsRow @((@'
  await clickById(page, '{0}-{2}', '{1}');
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a By.css selector' {
        Get-TsRow @((@'
  const cells = fixture.debugElement.queryAll(By.css('{0} {1}'));
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: the global name a test stubs' {
        Get-TsRow @((@'
  vi.stubGlobal('{0}', stub);
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the value a stubbed global is given' {
        (Get-TsRow @((@'
  vi.stubGlobal('{0}', '{1}-{2}');
'@ -f (Get-Word), (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a property key read by index' {
        Get-TsRow @((@'
  const read = graph['{0}'];
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal inside an array literal' {
        (Get-TsRow @((@'
  const tags = ['{0}'];
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: the URL an HTTP test controller expects' {
        Get-TsRow @((@'
  httpMock.expectOne('/{1}/{0}');
'@ -f (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a selector behind generic type arguments' {
        Get-TsRow @((@'
  const options = fixture.nativeElement.querySelectorAll<HTMLOptionElement>('#{0}-{1} {2}');
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an id selector handed to any helper' {
        Get-TsRow @((@'
  const box = await boxOf(page, '#{0}-{1}-{2}');
'@ -f (Get-Word), (Get-Word), (Get-GeneratedNumber))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a plain value handed to the same helper' {
        (Get-TsRow @((@'
  const labelledBox = await boxOf(page, '{0}');
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: an id selector with a descendant, as the C# arm does' {
        (Get-TsRow @((@'
  const descendantBox = await boxOf(page, '#{0} {1}');
'@ -f (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: the property name defineProperty sets' {
        Get-TsRow @((@'
  Object.defineProperty(navigator, '{0}', {{ value: stub }});
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a CSS custom property name' {
        Get-TsRow @((@'
  const shade = styleOf(page, '--{0}-{1}');
'@ -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a number inside a backtick template' {
        Get-TsRow @((@'
  await page.goto(`${{BASE_URL}}?q={0}&pageSize={1}`);
'@ -f (Get-Word), (Get-Number))) | Should -BeNullOrEmpty
    }
    It 'control: a quote inside a backtick template' {
        Get-TsRow @((@'
  const renderedPage = `page ${{index}} of "{0}"`;
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a number on the line after a template' {
        $lines = @((@'
  await page.goto(`${{BASE_URL}}?pageSize={0}`);
'@ -f (Get-Number)), (@'
  const templatePageSize = {0};
'@ -f (Get-Number)))
        (Get-TsRow $lines).Line | Should -Be @($lines.Count)
    }
    It 'control: the quantifiers of a regular-expression literal' {
        Get-TsRow @((@'
  assert.match(id, /^[\da-f]{{{0}}}-[\da-f]{{{1}}}$/);
'@ -f (Get-Number), (Get-Number))) | Should -BeNullOrEmpty
    }
    It 'must-fire: numbers divided outside a regular expression' {
        (Get-TsRow @((@'
  const pageRatio = {0} / {1};
'@ -f (Get-Number), (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a console status line' {
        Get-TsRow @((@'
  console.log('{0} {1}: {5} {2} {4} {3}');
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: the closing line of a multi-line import' {
        Get-TsRow @((@'
import {
'@), (@'
  {0},
'@ -f (Get-Word)), (@'
}} from './{0}-{1}';
'@ -f (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a property key inside a type argument' {
        Get-TsRow @((@'
  type Key = Pick<Schedule, '{0}'>;
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same key used as a value' {
        (Get-TsRow @((@'
  const record = {{ name: '{0}' }};
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an attribute name wrapped onto its own line' {
        Get-TsRow @((@'
  await expect(page.locator('#{0}')).toHaveAttribute(
'@ -f (Get-Word)), (@'
    '{1}-{0}',
'@ -f (Get-Word), (Get-LowercaseToken)), (@'
    expected,
'@), '  );') | Should -BeNullOrEmpty
    }
    It 'must-fire: a value wrapped onto its own line' {
        $lines = @((@'
  await page.locator('#{0}').fill(
'@ -f (Get-Word)), ($flagged = (@'
    '{0}',
'@ -f (Get-Word))), '  );')
        (Get-TsRow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'control: a Playwright page event name' {
        Get-TsRow @((@'
  page.on('{0}', message => messages.push(message));
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a Playwright load state' {
        Get-TsRow @((@'
  await page.waitForLoadState('{0}');
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a waitUntil load state' {
        Get-TsRow @((@'
  await page.goto(BASE_URL, {{ waitUntil: '{0}' }});
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a keyboard key name' {
        Get-TsRow @((@'
  await page.keyboard.press('{0}');
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a browser permission name' {
        Get-TsRow @((@'
  await context.grantPermissions(['{0}']);
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a console message type' {
        Get-TsRow @((@'
  const hasError = msg.type() === '{0}';
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a CSS property name read through a style helper' {
        Get-TsRow @((@'
  const display = await computedStyleOf(page, cardId, '{0}');
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a parseInt radix' {
        (Get-TsRow @((@'
  const radixed = parseInt(raw, {0});
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a number beside a radix-less parseInt' {
        (Get-TsRow @((@'
  const parsedTwice = parseInt(raw) * {0};
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a sibling file resolved against import.meta.url' {
        Get-TsRow @((@'
  const settingsUrl = new URL('./{0}-{2}.{1}', import.meta.url);
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a parent-relative path resolved against import.meta.url' {
        Get-TsRow @((@'
  const pagesUrl = new URL('../{1}/{0}', import.meta.url);
'@ -f (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a relative path resolved against another base' {
        (Get-TsRow @((@'
  const elsewhereUrl = new URL('./{0}-{2}.{1}', pageBase);
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a rooted path resolved against import.meta.url' {
        (Get-TsRow @((@'
  const rootedUrl = new URL('/{0}/{1}-{2}', import.meta.url);
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a relative path held as a bare string' {
        (Get-TsRow @((@'
  const barePath = './{0}-{2}.{1}';
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: an HTTP status routes to a vendor owner' {
        (Get-TsRow @((@'
  res.status({0}).json({{ detail: missingDetail }});
'@ -f (Get-GeneratedNumber -Minimum $script:httpStatusLowest -Maximum $script:httpStatusHighest)))).Disposition | Should -Contain $script:borrowDisposition
    }
    It 'must-fire: an asserted HTTP status routes to a vendor owner' {
        (Get-TsRow @((@'
  expect(response.status).toBe({0});
'@ -f (Get-GeneratedNumber -Minimum $script:httpStatusLowest -Maximum $script:httpStatusHighest)))).Disposition | Should -Contain $script:borrowDisposition
    }
    It 'control: the reason a test.skip gives' {
        Get-TsRow @((@'
  test.skip(!process.env.{0}, '{6} {5} {1} {2} {4} {3}');
'@ -f (Get-UppercaseToken), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal after the skip reason' {
        (Get-TsRow @((@'
  test.skip(isMobile, '{4} {3} {0} {1}', '{2}');
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Contain $script:generateDisposition
    }
}

Describe 'Rule 11 over TypeScript unit test data beside production text' {
    It 'control: a number pinned against a production constant' {
        Get-TsUnitRow @((@'
  expect(RETRY_LIMIT).toBe({0});
'@ -f (Get-Number))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a number compared to a local' {
        (Get-TsUnitRow @((@'
  expect(retries).toBe({0});
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an escape-only separator' {
        Get-TsUnitRow @((@'
  const joined = parts.join('\n');
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: an escape followed by words' {
        (Get-TsUnitRow @((@'
  const heading = '\n{0} {1}';
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a URL escape inside a template after a URL template' {
        Get-TsUnitRow @((@'
  const origin = `${scheme}://${host}`;
'@), (@'
  const encoded = `${before}%2F${after}`;
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a plain literal after a URL template' {
        $lines = @((@'
  const origin = `${scheme}://${host}`;
'@), (@'
  const later = '{0} {1}';
'@ -f (Get-Word), (Get-Word)))
        (Get-TsUnitRow $lines).Line | Should -Be @($lines.Count)
    }
    It 'control: a template nested in an interpolation that spans lines' {
        Get-TsUnitRow @((@'
  const cover = `${prefix}${encodeURIComponent(
'@), (@'
    `<svg xmlns="${{{2}}}" width="${{{1}}}">{0}</svg>`,
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)), '  )}`;') | Should -BeNullOrEmpty
    }
    It 'must-fire: a plain literal after the nested template closes' {
        $lines = @((@'
  const cover = `${prefix}${encodeURIComponent(
'@), (@'
    `<svg xmlns="${{{0}}}"></svg>`,
'@ -f (Get-LowercaseToken)), '  )}`;', (@'
  const afterNested = '{0} {1}';
'@ -f (Get-Word), (Get-Word)))
        (Get-TsUnitRow $lines).Line | Should -Be @($lines.Count)
    }
}

Describe 'Rule 11 over a synthetic walker''s actions' {
    BeforeAll {
        $script:label = (@'
    name: '{0} {2} {1}',
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken))
        $script:weight = (@'
    weight: {0},
'@ -f (Get-Number))
        $script:searchTerm = (@'
    run: async (page) => page.locator('#{0}').fill('{1}'),
'@ -f (Get-Word), (Get-Word))
        $script:actions = @((@'
export const ACTIONS = [
'@), '  {', $script:label, $script:weight, $script:searchTerm, '  },', '];')
        $script:actionLines = (Get-TsRow -Lines $script:actions -Rel (Join-Path -Path $script:repo -ChildPath $script:e2eFolder -AdditionalChildPath $script:syntheticFolder, "$(Get-Word)$script:typeScriptExtension")).Line
    }
    It 'control: an action label' {
        $script:actionLines | Should -Not -Contain (Get-LineNumber $script:actions $script:label)
    }
    It 'must-fire: a walker weight' {
        $script:actionLines | Should -Contain (Get-LineNumber $script:actions $script:weight)
    }
    It 'must-fire: a walker search term' {
        $script:actionLines | Should -Contain (Get-LineNumber $script:actions $script:searchTerm)
    }
}

Describe 'Rules 10 and 11 over the shared TypeScript generator' {
    BeforeAll {
        $script:scope = "@$(Get-Word)"
        $script:files[(Join-Path -Path $TestDrive -ChildPath $script:repo -AdditionalChildPath $script:generatorNpmrcFile)] = "$script:scope`:$script:generatorRegistryKey=$([UriBuilder]::new([Uri]::UriSchemeHttps, (Get-Word)).Uri)"
        $script:routed = (@'
import {{ lowercaseToken, newText }} from '{0}/{1}/{2}';
'@ -f $script:scope, (Get-Word), $script:generatorEntry)
        $script:unrouted = (@'
import {{ lowercaseToken }} from '@{0}/{1}/{2}';
'@ -f (Get-Word), (Get-Word), $script:generatorEntry)
    }
    It 'must-fire: a length handed to the shared generator' {
        $lines = @($script:routed, (@'
  const shortWord = lowercaseToken({0});
'@ -f (Get-Number)))
        (Get-TsRow $lines).Line | Should -Be @($lines.Count)
    }
    It 'control: a text assertion on a shared-generator local' {
        Get-TsRow -Rule $script:selectionRule -Lines @($script:routed, (@'
  const generatedName = newText();
'@), (@'
  await expect(page.locator('#{0}')).toHaveText(generatedName);
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a text assertion on a hardcoded local' {
        $lines = @($script:routed, (@'
  const typedName = '{0}';
'@ -f (Get-Word)), (@'
  await expect(page.locator('#{0}')).toHaveText(typedName);
'@ -f (Get-Word)))
        (Get-TsRow -Rule $script:selectionRule -Lines $lines).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: a text assertion on a local from a scope the repo does not route' {
        $lines = @($script:unrouted, (@'
  const publicWord = lowercaseToken({0});
'@ -f (Get-Number)), (@'
  await expect(page.locator('#{0}')).toHaveText(publicWord);
'@ -f (Get-Word)))
        (Get-TsRow -Rule $script:selectionRule -Lines $lines).Line | Should -Be @($lines.Count)
    }
}

Describe 'Rule 11 over API member names in TypeScript tests' {
    It 'control: the member name handed to vi.spyOn' {
        Get-TsRow @((@'
  const spy = vi.spyOn(service, '{0}');
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a value returned from a spied member' {
        (Get-TsRow @((@'
  const spied = vi.spyOn(service, '{0}').mockReturnValue('{1}');
'@ -f (Get-Word), (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: a spied member whose object is itself a call' {
        Get-TsRow @((@'
  const navigate = vi.spyOn(TestBed.inject(Router), '{0}');
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a DOM tag name compared with tagName' {
        Get-TsRow @((@'
  expect(next?.tagName, '{3} {0} {4} {3} {1}').toBe('{2}');
'@ -f (Get-Word), (Get-Word), (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the string form of a number' {
        (Get-TsRow @((@'
  expect(offset).toBe('{0}');
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an assertion message wrapped onto its own line' {
        Get-TsRow @((@'
  expect(
'@), (@'
    compiled.textContent,
'@), (@'
    '{2} {0} {4} {3} {2} {1}',
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)), (@'
  ).toContain(expected);
'@)) | Should -BeNullOrEmpty
    }
    It 'control: the continuation of a concatenated assertion message' {
        Get-TsRow @((@'
  expect(
'@), (@'
    other,
'@), (@'
    '{2} {0} {1} '
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)), (@'
      + '{2} {0} {1}',
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken)), (@'
  ).toBe(expected);
'@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal element of an asserted array' {
        $lines = @((@'
  expect(list).toEqual([
'@), (@'
    first,
'@), ($flagged = (@'
    '{0}',
'@ -f (Get-Word))), '  ]);')
        (Get-TsRow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'control: a status line written to process.stdout' {
        Get-TsRow @((@'
  process.stdout.write('{4} {0} {3} {2} {1}\n');
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: the message of a node:assert assert.ok' {
        Get-TsRow @((@'
  assert.ok(ready, '{4} {0} {3} {2} {1}');
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a value inside an assert.ok condition' {
        (Get-TsRow @((@'
  assert.ok(lookup('{0}'));
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: the id prefix handed to prefixLocator' {
        Get-TsRow @((@'
  const rows = prefixLocator(page, '{0}-{1}-');
'@ -f (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: the id prefix handed to pickFromPrefix' {
        Get-TsRow @((@'
  const pickedTile = await pickFromPrefix(page, '{0}-{1}-');
'@ -f (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a value in the page argument of prefixLocator' {
        (Get-TsRow @((@'
  const cityRows = prefixLocator(locatorFor('{0}'), prefix);
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: any other percentage' {
        (Get-TsRow @((@'
  expect(progress).toContain('{0}%');
'@ -f (Get-Number)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'control: an Angular component selector' {
        Get-TsRow @((@'
@Component({
'@), (@'
  selector: '{2}-{0}-{1}',
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken)), '})') | Should -BeNullOrEmpty
    }
    It 'control: a line inside a multi-line backtick template' {
        Get-TsRow @((@'
@Component({
'@), (@'
  template: `
'@), (@'
    <p>{0}</p>
'@ -f (Get-Word)), '  `,', '})') | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal after the multi-line template closes' {
        $lines = @((@'
@Component({
'@), (@'
  template: `
'@), (@'
    <p>{0}</p>
'@ -f (Get-Word)), '  `,', ($flagged = (@'
  providers: ['{0}'],
'@ -f (Get-Word))), '})')
        (Get-TsRow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
    It 'control: a component input name handed to setInput' {
        Get-TsRow @((@'
  fixture.componentRef.setInput('{0}', rows);
'@ -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a DOM tag name handed to createElement' {
        Get-TsRow @((@'
  const holder = document.createElement('{0}');
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a test title after a wrapped each table' {
        Get-TsRow @((@'
it.each([
'@), (@'
  [first, second],
'@), (@'
])('{4} {3} {0} {2} %{1}', (value) => {{
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)), '});') | Should -BeNullOrEmpty
    }
    It 'must-fire: a literal inside the wrapped each test' {
        $lines = @((@'
it.each([
'@), (@'
  [first, second],
'@), (@'
])('{4} {3} {0} {2} %{1}', (value) => {{
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)), ($flagged = (@'
  const city = '{0}';
'@ -f (Get-Word))), '});')
        (Get-TsRow $lines).Line | Should -Be @(Get-LineNumber $lines $flagged)
    }
}

Describe 'Rule 11 over TypeScript message shapes' {
    It 'control: an assertion message continued after a template line' {
        Get-TsRow @((@'
  expect(
'@), (@'
    measured,
'@), (@'
    `the {0} (${{measured}}px) must fit, or its ` +
'@ -f (Get-Word)), (@'
      '{0} {5} {4} {3} {1} {2}',
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)), (@'
  ).toBeLessThanOrEqual(limit);
'@)) |
            Should -BeNullOrEmpty
    }
    It 'control: an Error message continued after a template line' {
        Get-TsRow @((@'
    throw new Error(
'@), (@'
      `could not list: ${listed.status()}. ` +
'@), (@'
        '{11} {0} {10} {9} {8} {7} {6} {5} {4} {3} {2} {1}.',
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-UppercaseToken)), '    );') | Should -BeNullOrEmpty
    }
    It 'control: the message option of an expect.poll on its own line' {
        Get-TsRow @((@'
  await expect
'@), (@'
    .poll(() => count(), {
'@), (@'
      message: '{5} {0} {4} {3} {2} {1}',
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)), '    })', (@'
    .toBe(expected);
'@)) | Should -BeNullOrEmpty
    }
    It 'control: the message option of an inline expect.poll' {
        Get-TsRow @((@'
  await expect.poll(() => count(), {{ message: '{3} {0} {2} {1}' }}).toBe(expected);
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a message key in a data object' {
        (Get-TsRow @((@'
  const payload = {{ message: '{0}' }};
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
    It 'must-fire: a literal continuing a concatenation that is no message' {
        $lines = @((@'
  const label = prefix +
'@), (@'
    '{0}';
'@ -f (Get-Word)))
        (Get-TsRow $lines).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: a call named setup in a file with no test alias' {
        (Get-TsRow @((@'
  setup('{0}');
'@ -f (Get-Word)))).Disposition | Should -Contain $script:generateDisposition
    }
}

Describe 'Rule 11 under an imported test alias' {
    BeforeAll {
        $script:aliasTitle = (@'
setup('{4} {3} {2} {1} {0}', async ({{ page }}) => {{
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        $script:aliasData = (@'
  await page.locator('#{0}').fill('{1}');
'@ -f (Get-Word), (Get-Word))
        $script:aliasLines = @((@'
import {{ test as setup, expect }} from '@{1}/{0}';
'@ -f (Get-LowercaseToken), (Get-LowercaseToken)), (Get-BlankLine), $script:aliasTitle, $script:aliasData, '});')
        $script:aliasFound = (Get-TsRow -Lines $script:aliasLines -Rel (Join-Path -Path $script:repo -ChildPath $script:e2eFolder -AdditionalChildPath "$(Get-Word).$(Get-Word)$script:typeScriptExtension")).Line
    }
    It 'control: a test title under an imported test alias' {
        $script:aliasFound | Should -Not -Contain (Get-LineNumber $script:aliasLines $script:aliasTitle)
    }
    It 'must-fire: data inside the aliased test' {
        $script:aliasFound | Should -Contain (Get-LineNumber $script:aliasLines $script:aliasData)
    }
}

Describe 'Rule 11 over an ESLint RuleTester spec' {
    BeforeAll {
        $script:testerOptions = (@'
const ruleTester = new RuleTester({{ languageOptions: {{ ecmaVersion: {1}, sourceType: '{0}' }} }});
'@ -f (Get-LowercaseToken), (Get-Number))
        $script:testerHead = @((@'
import {{ RuleTester }} from '{0}';
'@ -f (Get-LowercaseToken)), (Get-BlankLine), $script:testerOptions)
        $script:testerCity = (@'
const unrelatedCity = '{0}';
'@ -f (Get-Word))
        $script:testerScaffold = (@'
const SCAFFOLD_HEADER = '{1} {0} {{\n';
'@ -f (Get-UppercaseToken), (Get-LowercaseToken))
        $script:testerRun = (@'
ruleTester.run('{2}-{0}-{1}', rule, {{
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken))
        $script:testerValid = (@'
  valid: [{{ name: '{5} {0} {4}', code: SCAFFOLD_HEADER + '{3} {2} = {1};' }}],
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        $script:testerInvalid = (@'
  invalid: [{{ code: '{0}.{1}({2});', options: [{{ navigationMethods: ['{1}'] }}], errors: expectedErrors }}],
'@ -f (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken))
        $script:testerLines = $script:testerHead + @($script:testerCity, $script:testerScaffold, (Get-BlankLine), $script:testerRun, $script:testerValid, $script:testerInvalid, '});')
        $script:testerFound = (Get-TsRow -Lines $script:testerLines).Line
    }
    It 'control: RuleTester languageOptions enums' {
        $script:testerFound | Should -Not -Contain (Get-LineNumber $script:testerLines $script:testerOptions)
    }
    It 'must-fire: a literal outside the RuleTester cases' {
        $script:testerFound | Should -Contain (Get-LineNumber $script:testerLines $script:testerCity)
    }
    It 'control: RuleTester scaffold concatenated into the cases' {
        $script:testerFound | Should -Not -Contain (Get-LineNumber $script:testerLines $script:testerScaffold)
    }
    It 'control: the rule name handed to RuleTester.run' {
        $script:testerFound | Should -Not -Contain (Get-LineNumber $script:testerLines $script:testerRun)
    }
    It 'control: a RuleTester case title and code' {
        $script:testerFound | Should -Not -Contain (Get-LineNumber $script:testerLines $script:testerValid)
    }
    It 'control: the source under lint in a RuleTester case' {
        $script:testerFound | Should -Not -Contain (Get-LineNumber $script:testerLines $script:testerInvalid)
    }
    It 'must-fire: a quoted value inside the source under lint' {
        $lines = $script:testerHead + (@'
ruleTester.run('{0}', rule, {{ valid: [{{ code: '<{3} {4}="/{1}">{2}</{3}>' }}] }});
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken), (Get-LowercaseToken))
        (Get-TsRow -Lines $lines).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: an escaped quoted value inside the source under lint' {
        $lines = $script:testerHead + (@'
ruleTester.run('{0}', rule, {{ valid: [{{ code: '<{4} [{1}]="[\'/{2}\']">{3}</{4}>' }}] }});
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-Word), (Get-LowercaseToken))
        (Get-TsRow -Lines $lines).Line | Should -Be @($lines.Count)
    }
    It 'must-fire: a quoted value inside source a helper wraps' {
        $lines = $script:testerHead + (@'
ruleTester.run('{0}', rule, {{ valid: [{{ code: {1}('{2}("/{3}");') }}] }});
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-Word))
        (Get-TsRow -Lines $lines).Line | Should -Be @($lines.Count)
    }
    It 'control: source under lint whose only quoted value holds no data' {
        $lines = $script:testerHead + (@'
ruleTester.run('{0}', rule, {{ valid: [{{ code: '{1}("");' }}] }});
'@ -f (Get-Word), (Get-Word))
        @(Get-TsRow -Lines $lines) | Should -BeNullOrEmpty
    }
    It 'control: a rule option after the source under lint' {
        $lines = $script:testerHead + (@'
ruleTester.run('{0}', rule, {{ valid: [{{ code: '{1}();', options: [{{ {2}: ['{3}'] }}] }}] }});
'@ -f (Get-Word), (Get-Word), (Get-Word), (Get-Word))
        @(Get-TsRow -Lines $lines) | Should -BeNullOrEmpty
    }
}

Describe 'Rule 10 over an assertion that pins copy' {
    BeforeAll {
        function Get-CSharpCopyAssertion([string[]]$Lines) {
            @(Get-SnippetRow -Lines $Lines -Rel (Get-RowRel $script:e2eFolder) -Area $script:scanE2EArea | Where-Object Rule -EQ $script:selectionRule)
        }
        $script:target = (@'
page.locator('#{0}')
'@ -f (Get-Word))
    }
    It 'must-fire: toContainText on copy' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toContainText('{1}');
'@ -f $script:target, (Get-Word))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: toHaveText on copy asks for an id or a URL' {
        (Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toHaveText('{1}');
'@ -f $script:target, (Get-Word)))).Disposition | Should -Be @($script:assertIdDisposition)
    }
    It 'control: a negative text assertion on a randomUUID() local' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  const savedKey = randomUUID();
'@), (@'
  await expect({0}).not.toContainText(savedKey);
'@ -f $script:target)) | Should -BeNullOrEmpty
    }
    It 'must-fire: toHaveTitle on copy' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect(page).toHaveTitle('{0}');
'@ -f (Get-Word))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: textContent compared with toBe' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  expect(await {0}.textContent()).toBe('{1}');
'@ -f $script:target, (Get-Word))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: a production text constant' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toContainText({1}_MESSAGE);
'@ -f $script:target, (Get-UppercaseToken))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: a qualified copy member' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toHaveText(PageTitles.{1});
'@ -f $script:target, (Get-Word))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: text asserted through a local, which a name cannot tell from copy' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toContainText(seeded{1});
'@ -f $script:target, (Get-UppercaseToken))) | Should -Not -BeNullOrEmpty
    }
    It 'control: a text assertion on a crypto.randomUUID() local' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  const generatedTitle = crypto.randomUUID();
'@), (@'
  await expect({0}).toContainText(generatedTitle);
'@ -f $script:target)) | Should -BeNullOrEmpty
    }
    It 'must-fire: text asserted through a context member assigned copy' {
        $lines = @((@'
  ctx.copiedBanner = '{0}';
'@ -f (Get-Word)), (@'
  await expect({0}).toContainText(ctx.copiedBanner);
'@ -f $script:target))
        (Get-TsRow -Rule $script:selectionRule -Lines $lines).Line | Should -Be @($lines.Count)
    }
    It 'control: a negative text assertion on a context member minted by a generator' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  ctx.mintedAccountId = randomUUID();
'@), (@'
  await expect({0}).not.toContainText(ctx.mintedAccountId);
'@ -f $script:target)) | Should -BeNullOrEmpty
    }
    It 'control: toHaveValue' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toHaveValue(expectedName);
'@ -f $script:target)) | Should -BeNullOrEmpty
    }
    It 'control: toHaveAttribute' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toHaveAttribute('{1}', expectedHref);
'@ -f $script:target, (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: toHaveURL' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect(page).toHaveURL(expectedUrl);
'@)) | Should -BeNullOrEmpty
    }
    It 'control: toHaveCount' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect({0}).toHaveCount(expectedRowCount);
'@ -f $script:target)) | Should -BeNullOrEmpty
    }
    It 'must-fire: reading the body inner text' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  const visibleText = await page.locator('{0}').innerText();
'@ -f (Get-First $script:pageTextTargets))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: reading the page markup' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  const markup = await page.content();
'@)) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: textContent of the body' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  expect(await page.textContent('{0}')).toContain(expectedName);
'@ -f (Get-First $script:pageTextTargets))) | Should -Not -BeNullOrEmpty
    }
    It 'control: an id that merely contains body' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  await expect(page.locator('#{0}-{1}')).toBeVisible();
'@ -f (Get-Word), (Get-First $script:pageTextTargets))) | Should -BeNullOrEmpty
    }
    It 'control: reading an attribute' {
        Get-TsRow -Rule $script:selectionRule -Lines @((@'
  const heading = await {0}.getAttribute('{2}-{1}');
'@ -f $script:target, (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a spec under tests\ is a Playwright suite' {
        Get-TsRow -Rule $script:selectionRule -Rel (Join-Path -Path $script:repo -ChildPath $script:playwrightTestFolder -AdditionalChildPath "$(Get-Word)$script:specSuffix") -Lines @((@'
  await expect({0}).toHaveText('{1}');
'@ -f $script:target, (Get-Word))) | Should -Not -BeNullOrEmpty
    }
    It 'control: a spec colocated with its source is in the unit area' {
        Get-TsRow -Rule $script:selectionRule -Rel (Join-Path -Path $script:repo -ChildPath (Get-Word) -AdditionalChildPath "$(Get-Word)$script:specSuffix") -Lines @((@'
  await expect({0}).toHaveText('{1}');
'@ -f $script:target, (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: ToHaveTextAsync on copy' {
        Get-CSharpCopyAssertion @((@'
        await Assertions.Expect(page.Locator("#{0}")).ToHaveTextAsync("{1}");
'@ -f (Get-Word), (Get-Word))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: Assert.Equal against TextContentAsync' {
        Get-CSharpCopyAssertion @((@'
        Assert.Equal("{0}", await page.Locator("#{1}").TextContentAsync());
'@ -f (Get-Word), (Get-Word))) | Should -Not -BeNullOrEmpty
    }
    It 'control: a C# text assertion on a Guid.NewGuid() local' {
        $lines = @((@'
        var generatedClientName = Guid.NewGuid().ToString();
'@), (@'
        await Assertions.Expect(page.Locator("#{0}")).ToHaveTextAsync(generatedClientName);
'@ -f (Get-Word)))
        Get-CSharpCopyAssertion $lines | Should -BeNullOrEmpty
    }
    It 'must-fire: TextContentAsync of the body' {
        Get-CSharpCopyAssertion @((@'
        var bodyText = await page.TextContentAsync("{0}");
'@ -f (Get-First $script:pageTextTargets))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: ContentAsync of the page' {
        Get-CSharpCopyAssertion @((@'
        var pageMarkup = await page.ContentAsync();
'@)) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: InnerTextAsync of the body locator' {
        Get-CSharpCopyAssertion @((@'
        var bodyInnerText = await page.Locator("{0}").InnerTextAsync();
'@ -f (Get-First $script:pageTextTargets))) | Should -Not -BeNullOrEmpty
    }
    It 'control: ToHaveAttributeAsync' {
        Get-CSharpCopyAssertion @((@'
        await Assertions.Expect(page.Locator("#{0}")).ToHaveAttributeAsync("{2}-{1}", expected);
'@ -f (Get-Word), (Get-Word), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'Rule 11 over test-owned TypeScript and C# constants' {
    BeforeAll {
        $script:said = '[{0}] {1} {2}' -f (Get-UppercaseToken), (Get-Word), (Get-Word)
        $script:production = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath (Get-Word) -AdditionalChildPath "$(Get-Word)$script:typeScriptExtension") -Lines @((@'
export const READY_EVENT = '{0}';
'@ -f $script:said))
        $script:vendor = @((@'
export const LibraryConstants = {
'@), (@'
  readyEvent: '{0}',
'@ -f $script:said), (@'
  levels: ['{0}'],
'@ -f $script:said), (@'
} as const;
'@))
    }
    It 'control: every literal in a genuine constants file' {
        Get-TsRow -Lines $script:vendor -Rel (Join-Path -Path $script:repo -ChildPath $script:e2eFolder -AdditionalChildPath "$(Get-Word)-$(Get-Word)-$script:tsConstantsName$script:typeScriptExtension") | Should -BeNullOrEmpty
    }
    It 'control: a value declared in a genuine constants file repeats production text' {
        $owned = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath $script:e2eFolder -AdditionalChildPath "$(Get-Word)-$(Get-Word)-$script:tsConstantsName$script:typeScriptExtension") -Lines $script:vendor
        Invoke-CopiedProductionTextScan -Files @($script:production, $owned) | Should -BeNullOrEmpty
    }
    It 'must-fire: a file that only looks like a constants file' {
        $lookalike = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath $script:e2eFolder -AdditionalChildPath "$(Get-Word)-$script:tsConstantsName$script:typeScriptExtension") -Lines @((@'
export const LookalikeConstants = {
'@), (@'
  readyEvent: '{0}',
'@ -f $script:said), (@'
} as const;
'@), (Get-BlankLine),
            (@'
export function readyEventFor(page: string): string {
'@), (@'
  return `${page} ${LookalikeConstants.readyEvent}`;
'@), '}')
        (Invoke-CopiedProductionTextScan -Files @($script:production, $lookalike)).Disposition | Should -Contain $script:borrowDisposition
    }
    It 'control: a value declared in a genuine C# constants class repeats production text' {
        $csharpSaid = Get-Phrase
        $production = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath $script:repo -AdditionalChildPath "$(Get-UppercaseToken)$script:csharpSourceExtension") -Lines @((@'
    public const string ReadyMessage = "{0}";
'@ -f $csharpSaid))
        $owned = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath $script:unitProject -AdditionalChildPath "$(Get-UppercaseToken)$(Get-UppercaseToken)$script:csharpConstantsName$script:csharpSourceExtension") -Lines @((@'
internal static class LibraryConstants
'@), '{',
            (@'
    internal const string ReadyEvent = "{0}";
'@ -f $csharpSaid), '}')
        Invoke-CopiedProductionTextScan -Files @($production, $owned) | Should -BeNullOrEmpty
    }
    It 'control: the __main__ entry-module name, which the interpreter owns' {
        $main = @((@'
if __name__ == "__{0}__":
'@ -f (Get-LowercaseToken)), (@'
    run()
'@))
        $production = ConvertTo-HeldCopyFile -Rel (Join-Path -Path $script:repo -ChildPath (Get-Word) -AdditionalChildPath (Get-Word), "$(Get-Word)$script:pythonModuleExtension") -Lines $main
        $test = ConvertTo-HeldCopyFile -Rel (Get-PythonTestRel) -Lines $main
        Invoke-CopiedProductionTextScan -Files @($production, $test) | Should -BeNullOrEmpty
    }
}
