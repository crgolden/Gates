Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:files = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { $script:files[$Path] -split "`n" }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }
    $script:repo = Get-UppercaseToken
    $script:plainRel = Join-Path $script:repo "$(Get-UppercaseToken)$script:csharpSourceExtension"
    $script:katRel = Join-Path $script:repo "$(Get-First $script:knownAnswerFileWords)$(Get-UppercaseToken)$script:csharpSourceExtension"
    $script:unitRel = Join-Path -Path $script:repo -ChildPath "$script:repo$script:unitTestProjectMark" -AdditionalChildPath "$(Get-UppercaseToken)$script:csharpSourceExtension"
    $script:specRel = Join-Path -Path $script:repo -ChildPath (Get-LowercaseToken) -AdditionalChildPath "$(Get-LowercaseToken)$(Get-First $script:specMarks)$script:typeScriptExtension"

    function Get-Quoted([string]$Value) {
        '"{0}"' -f $Value
    }

    function Get-Disposition([string]$Literal, [bool]$IsNumeric = $false, [string]$RelPath = $script:plainRel) {
        Get-LiteralDisposition -literal $Literal -isNumeric $IsNumeric -relPath $RelPath
    }

    function Get-FileRow([string[]]$Lines, [string]$Extension = $script:csharpSourceExtension, [string]$Rel = $script:unitRel, [string]$Area = $script:scanUnitArea) {
        $text = $Lines -join "`n"
        $null = Initialize-TestDataFileState -FullName (Join-Path $TestDrive (Get-LowercaseToken)) -Extension $Extension -Rel $Rel -Area $Area -Text $text -Lines $Lines -SweepsTestData $true
        $through = [Collections.Generic.List[string]]::new()
        foreach ($raw in $Lines) {
            $through.Add($raw)
            if ($Extension -eq $script:csharpSourceExtension) {
                Search-TestLiteralLine -repo $script:repo -relPath $Rel -lineNum $through.Count -area $Area -Raw $raw
                Search-GeneratedValueLine -repo $script:repo -relPath $Rel -lineNum $through.Count -area $Area -Raw $raw
            }
            else {
                Search-TsTestLiteralLine -repo $script:repo -relPath $Rel -lineNum $through.Count -area $Area -Raw $raw
                Step-TsLineState -Raw $raw
            }
        }
    }

    function Get-Category([string]$Literal, [string]$RelPath = $script:plainRel) {
        $category, $null = Get-Disposition -Literal $Literal -RelPath $RelPath
        $category
    }

    function Get-DispositionOf([string]$Literal, [string]$RelPath = $script:plainRel) {
        $null, $disposition = Get-Disposition -Literal $Literal -RelPath $RelPath
        $disposition
    }
}

Describe 'Get-LiteralDisposition' {
    It 'must-fire: a magic number is generated' {
        Get-Disposition "$(Get-GeneratedNumber)" $true | Should -Be @($script:magicNumberCategory, $script:generateDisposition)
    }
    It 'must-fire: a magic string is generated' {
        Get-Disposition (Get-Quoted (Get-LowercaseToken)) | Should -Be @($script:magicStringCategory, $script:generateDisposition)
    }
    It 'must-fire: a protocol identifier production owns moves to a SUT constant (<_>)' -ForEach @($script:protocolIdentifiers) {
        Get-DispositionOf (Get-Quoted ($_)) | Should -Be $script:sutConstantDisposition
    }
    It 'must-fire: a URL moves to a SUT constant' {
        Get-DispositionOf (Get-Quoted ([UriBuilder]::new([Uri]::UriSchemeHttps, (Get-LowercaseToken)).Uri)) | Should -Be $script:sutConstantDisposition
    }
    It 'must-fire: a configuration key moves to a SUT constant (<_>)' -ForEach @($script:configKeySuffixes) {
        Get-DispositionOf (Get-Quoted "$(Get-LowercaseToken)$($_)") | Should -Be $script:sutConstantDisposition
    }
    It 'control: a lower-case word ending in a configuration suffix is no configuration key' {
        Get-Category (Get-Quoted "$(Get-LowercaseToken)$((Get-First $script:configKeySuffixes).ToLowerInvariant())") | Should -Be $script:magicStringCategory
    }
    It 'control: an OData system query option is spelled by the spec' {
        Get-DispositionOf (Get-Quoted "$script:odataOptionMark$(Get-First $script:odataSystemOptions)") | Should -Be $script:keepBoundaryDisposition
    }
    It 'must-fire: an invented dollar-prefixed option is still a magic string' {
        Get-Category (Get-Quoted "$script:odataOptionMark$(Get-LowercaseToken)") | Should -Be $script:magicStringCategory
    }
    It 'must-fire: a vector in a crypto test is a known-answer constant' {
        Get-DispositionOf (Get-Quoted (Get-HexToken)) -RelPath $script:katRel | Should -Be $script:keepKatDisposition
    }
    It 'must-fire: an ordinary literal in a crypto test goes to triage' {
        Get-DispositionOf (Get-Quoted (Get-LowercaseToken)) -RelPath $script:katRel | Should -Be $script:needsTriageDisposition
    }
    It 'must-fire: an empty string literal goes to triage' {
        Get-Category (Get-Quoted $null) | Should -Be $script:emptyStringCategory
    }
}

Describe 'Search-TestLiteralLine over C# test lines' {
    It 'must-fire: a magic number in a using declaration' {
        (Get-FileRow @((@'
        using var expiry = new CancellationTokenSource(TimeSpan.FromMilliseconds({0}));
'@ -f (Get-GeneratedNumber)))).Category | Should -Be $script:magicNumberCategory
    }
    It 'control: a framework attribute' {
        Get-FileRow @((@'
    [Trait("{0}", "{1}")]
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a using directive' {
        Get-FileRow @((@'
using {0}.{1};
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: an exception message' {
        Get-FileRow @((@'
        throw new InvalidOperationException("{0} {1} {2}");
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: the message argument of Assert.True' {
        Get-FileRow @((@'
        Assert.True(ready, "{0} {1} {2}");
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the bounds of a random primitive' {
        Get-FileRow @((@'
        var pick = Random.Shared.Next({0}, {1});
'@ -f (Get-GeneratedNumber), (Get-GeneratedNumber))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: a length handed to the shared generator' {
        Get-FileRow @((@'
        var token = Generated.LowercaseToken({0});
'@ -f (Get-GeneratedNumber))) | Should -Not -BeNullOrEmpty
    }
    It 'must-fire: an InlineData specimen is categorised as InlineData' {
        (Get-FileRow @((@'
    [InlineData("{0} {1} {2}")]
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))).Category | Should -Be ($script:inlineDataCategory -f $script:magicStringCategory)
    }
}

Describe 'Search-GeneratedValueLine' {
    It 'control: a well-named local bound to a generator' {
        Get-FileRow @((@'
        var {0}Id = {1};
'@ -f (Get-LowercaseToken), $script:guidGeneratorCall)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a placeholder local name (<_>)' -ForEach @($script:weakLocalNames) {
        $name = $_
        (Get-FileRow @((@'
        var {0} = {1};
'@ -f $name, $script:guidGeneratorCall))).Category | Should -Be ($script:undescriptiveLocalCategory -f $name)
    }
    It 'must-fire: a generator inlined into an argument' {
        (Get-FileRow @((@'
        var {0} = Lookup({1});
'@ -f (Get-LowercaseToken), $script:guidGeneratorCall))).Disposition | Should -Be $script:extractLocalDisposition
    }
    It 'control: a generator interpolated into a well-named local' {
        Get-FileRow @((@'
        var {0}Key = $"{1}{{{2}:{3}}}";
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), $script:guidGeneratorCall, (Get-UppercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'The shared TypeScript generator is the testing entry of a scope the nearest .npmrc routes' {
    BeforeAll {
        $script:routedScope = "@$(Get-LowercaseToken)"
        $script:publicScope = "@$(Get-LowercaseToken)"
        $script:npmWorkspace = Join-Path $TestDrive (Get-LowercaseToken)
        $client = Join-Path -Path $script:npmWorkspace -ChildPath $script:repo -AdditionalChildPath "$(Get-LowercaseToken).$(Get-LowercaseToken)"
        $routedUrl = [UriBuilder]::new([Uri]::UriSchemeHttps, (Get-LowercaseToken)).Uri
        $publicUrl = [UriBuilder]::new([Uri]::UriSchemeHttps, $script:publicNpmRegistry).Uri
        $script:files[(Join-Path $client $script:generatorNpmrcFile)] = @("$script:routedScope`:$script:generatorRegistryKey=$routedUrl", "$script:publicScope`:$script:generatorRegistryKey=$publicUrl") -join "`n"
        $script:specPath = Join-Path -Path $client -ChildPath (Get-LowercaseToken) -AdditionalChildPath "$(Get-LowercaseToken)$(Get-First $script:specMarks)$script:typeScriptExtension"
        $script:specRelative = [IO.Path]::GetRelativePath($script:npmWorkspace, $script:specPath)
    }
    It 'must-report: a .npmrc beside a nested client project routes its scope for a spec under it' {
        $npmrc = Get-NearestNpmrc -FullName $script:specPath -RepoRoot (Get-RepoRootFromRel -FullName $script:specPath -Rel $script:specRelative)
        @(Get-RoutedNpmScope -Npmrc $npmrc) | Should -Be @($script:routedScope)
    }
    It 'control: a scope the .npmrc sends to npmjs names no generator import' {
        $text = (@'
import {{ {0} }} from '{1}/{2}/{3}';
'@ -f (Get-LowercaseToken), $script:publicScope, (Get-LowercaseToken), $script:generatorEntry)
        $scopes = @(Get-RoutedNpmScope -Npmrc (Get-NearestNpmrc -FullName $script:specPath -RepoRoot (Get-RepoRootFromRel -FullName $script:specPath -Rel $script:specRelative)))
        (Get-TsGeneratorImportNameSet -text $text -Scopes $scopes) | Should -BeNullOrEmpty
    }
    It 'must-report: an import from the routed scope''s testing entry names its generators' {
        $first = Get-LowercaseToken
        $alias = Get-LowercaseToken
        $text = (@'
import {{ {0}, {1} as {2} }} from '{3}/{4}/{5}';
'@ -f $first, (Get-LowercaseToken), $alias, $script:routedScope, (Get-LowercaseToken), $script:generatorEntry)
        (Get-TsGeneratorImportNameSet -text $text -Scopes @($script:routedScope)).SetEquals([string[]]@($first, $alias)) | Should -BeTrue
    }
}

Describe 'Invoke-TestDataFileScan sweeps TypeScript in every area but configuration' {
    BeforeAll {
        function Get-AreaRow([string]$Area) {
            $lines = @((@'
  expect(value).toBe('{0}');
'@ -f (Get-LowercaseToken)))
            $rel = Join-Path -Path $script:repo -ChildPath $script:integrationFolder -AdditionalChildPath "$(Get-LowercaseToken)$(Get-Last $script:specMarks)$script:typeScriptExtension"
            $null = Initialize-TestDataFileState -FullName (Join-Path $TestDrive (Get-LowercaseToken)) -Extension $script:typeScriptExtension -Rel $rel -Area $Area -Text ($lines -join "`n") -Lines $lines -SweepsTestData ($Area -ne $script:scanProductionArea)
            Invoke-TestDataFileScan -Repo $script:repo -Rel $rel -Area $Area -Extension $script:typeScriptExtension -Lines $lines -RawMap $null -Contexts $null
        }
    }
    It 'must-fire: a magic string in a unit test' {
        (Get-AreaRow -Area $script:scanUnitArea).Category | Should -Be $script:magicStringCategory
    }
    It 'must-fire: a magic string in an e2e test' {
        (Get-AreaRow -Area $script:scanE2EArea).Category | Should -Be $script:magicStringCategory
    }
    It 'control: the same line in a test config is configuration, not test data' {
        Get-AreaRow -Area $script:scanConfigArea | Should -BeNullOrEmpty
    }
    It 'must-fire: the same line in an integration test' {
        (Get-AreaRow -Area $script:scanIntegrationArea).Category | Should -Be $script:magicStringCategory
    }
    It 'must-fire: the same line in a test helper outside the tiers' {
        (Get-AreaRow -Area $script:scanOtherTestArea).Category | Should -Be $script:magicStringCategory
    }
    It 'must-fire: the same TypeScript line in production code' {
        (Get-AreaRow -Area $script:scanProductionArea).Category | Should -Be $script:magicStringCategory
    }
}

Describe 'Invoke-TestDataFileScan sweeps Python tests' {
    BeforeAll {
        $script:pyModule = Get-LowercaseToken
        $script:pyCall = Get-LowercaseToken
        $script:pyValue = Get-LowercaseToken
        $script:pyConstant = Get-UppercaseToken
        $script:pyTest = (@'
def {0}{1}():
'@ -f $script:pythonTestPrefix, (Get-LowercaseToken))
        $script:pyAssert = (@'
    assert {0}.{1}() == '{2}'
'@ -f $script:pyModule, $script:pyCall, $script:pyValue)
        $script:pySourceOpen = (@'
    source = """
'@)
        $script:pySourceClose = (@'
"""
'@)
        $script:pyKatModule = "$(Get-First $script:knownAnswerFileWords)$(Get-LowercaseToken)"
        function Get-PyRow([string[]]$Lines, [string]$Area = $script:scanUnitArea, [string]$Module = $script:pyModule) {
            $repo = Get-LowercaseToken
            Invoke-TestDataFileScan -Repo $repo -Rel (Join-Path -Path $repo -ChildPath (Get-Last $script:pythonTestFolders) -AdditionalChildPath "$script:pythonTestPrefix$Module$script:pythonModuleExtension") -Area $Area -Extension $script:pythonModuleExtension -Lines $Lines -RawMap $null -Contexts $null
        }
        function Get-PyKatRow([string]$Value) {
            Get-PyRow -Module $script:pyKatModule -Lines @($script:pyTest, (@'
    assert {0}.{1}() == '{2}'
'@ -f $script:pyModule, $script:pyCall, $Value))
        }
        function Get-PyKatSourceRow([string]$Value) {
            Get-PyRow -Module $script:pyKatModule -Lines @($script:pyTest, $script:pySourceOpen, (@'
{0} = '{1}'
'@ -f $script:pyCall, $Value), $script:pySourceClose)
        }
    }
    It 'control: a vector in a Python crypto test is a known-answer constant' {
        Get-PyKatRow -Value (Get-HexToken) | Should -BeNullOrEmpty
    }
    It 'must-fire: an ordinary literal in a Python crypto test goes to triage' {
        (Get-PyKatRow -Value (Get-LowercaseToken)).Disposition | Should -Be $script:needsTriageDisposition
    }
    It 'control: a vector inside a fixture source block of a Python crypto test is a known-answer constant' {
        Get-PyKatSourceRow -Value (Get-HexToken) | Should -BeNullOrEmpty
    }
    It 'must-fire: an ordinary literal inside a fixture source block of a Python crypto test goes to triage' {
        (Get-PyKatSourceRow -Value (Get-LowercaseToken)).Disposition | Should -Be $script:needsTriageDisposition
    }
    It 'must-fire: a magic string in a Python unit test' {
        (Get-PyRow -Lines @($script:pyTest, $script:pyAssert)).Category | Should -Be $script:magicStringCategory
    }
    It 'must-fire: a magic string inside a fixture source line' {
        (Get-PyRow -Lines @($script:pyTest, (@'
    {0}({{'{1}{2}': "{0} = '{3}'\n"}})
'@ -f $script:pyCall, $script:pyModule, $script:pythonModuleExtension, $script:pyValue))).Category | Should -Contain $script:magicStringCategory
    }
    It 'must-fire: a literal inside a multi-line fixture source block' {
        $flagged = (@'
{0} = '{1}'
'@ -f $script:pyCall, $script:pyValue)
        $through = @($script:pyTest, $script:pySourceOpen, $flagged)
        $row = Get-PyRow -Lines ($through + $script:pySourceClose)
        @($row.Category, $row.Line) | Should -Be @($script:magicStringCategory, $through.Count)
    }
    It 'control: a multi-line fixture source block holding only syntax is no test data' {
        Get-PyRow -Lines @($script:pyTest, $script:pySourceOpen, (@'
{0} = {1}.{2}
'@ -f $script:pyCall, $script:pyModule, $script:pyConstant), $script:pySourceClose) | Should -BeNullOrEmpty
    }
    It 'must-fire: a number inside a multi-line fixture source block' {
        $flagged = (@'
{0} = {1}
'@ -f $script:pyCall, (Get-GeneratedNumber))
        $through = @($script:pyTest, $script:pySourceOpen, $flagged)
        $row = Get-PyRow -Lines ($through + $script:pySourceClose)
        @($row.Category, $row.Line) | Should -Be @($script:magicNumberCategory, $through.Count)
    }
    It 'control: a number inside a quoted value of a fixture source block is judged as the string alone' {
        $through = @($script:pyTest, $script:pySourceOpen, (@'
{0} = '{1}{2}'
'@ -f $script:pyCall, $script:pyValue, (Get-GeneratedNumber)))
        (Get-PyRow -Lines ($through + $script:pySourceClose)).Category | Should -Be @($script:magicStringCategory)
    }
    It 'must-fire: a magic number in a Python unit test' {
        (Get-PyRow -Lines @($script:pyTest, (@'
    assert {0}.{1}() == {2}
'@ -f $script:pyModule, $script:pyCall, (Get-GeneratedNumber)))).Category | Should -Be $script:magicNumberCategory
    }
    It 'must-fire: a magic string in a Python integration test' {
        (Get-PyRow -Lines @($script:pyTest, $script:pyAssert) -Area $script:scanIntegrationArea).Category | Should -Be $script:magicStringCategory
    }
    It 'control: a docstring is no test data' {
        Get-PyRow -Lines @($script:pyTest, (@'
    """{0} {1}."""
'@ -f $script:pyValue, $script:pyCall), (@'
    assert {0}.{1}() == {2}
'@ -f $script:pyModule, $script:pyCall, $script:pyConstant)) | Should -BeNullOrEmpty
    }
    It 'control: an assert message is no test data' {
        Get-PyRow -Lines @($script:pyTest, (@'
    assert {0}.{1}(), '{2} {1}'
'@ -f $script:pyModule, $script:pyCall, $script:pyValue)) | Should -BeNullOrEmpty
    }
    It 'control: an attribute name handed to monkeypatch is no test data' {
        Get-PyRow -Lines @((@'
def {0}{1}(monkeypatch):
'@ -f $script:pythonTestPrefix, $script:pyCall), (@'
    monkeypatch.setattr({0}, '{1}', {2})
'@ -f $script:pyModule, $script:pyConstant, $script:pyValue)) | Should -BeNullOrEmpty
    }
    It 'control: parametrize argument names given as a tuple on their own line are no test data' {
        Get-PyRow -Lines @((@'
@pytest.mark.parametrize(
'@), (@'
    ("{0}", "{1}"),
'@ -f $script:pyCall, $script:pyValue), (@'
    {0},
'@ -f $script:pyConstant), (@'
)
'@), $script:pyTest) | Should -BeNullOrEmpty
    }
    It 'must-fire: a parametrize value after argument names given as a tuple' {
        (Get-PyRow -Lines @((@'
@pytest.mark.parametrize(
'@), (@'
    ("{0}", "{1}"),
'@ -f $script:pyCall, $script:pyValue), (@'
    [("{0}", {1})],
'@ -f $script:pyValue, $script:pyConstant), (@'
)
'@), $script:pyTest)).Category | Should -Contain $script:magicStringCategory
    }
    It 'control: a literal pinning a production constant is no test data' {
        Get-PyRow -Lines @($script:pyTest, (@'
    assert {0}.{1} == '{2}'
'@ -f $script:pyModule, $script:pyConstant, $script:pyValue)) | Should -BeNullOrEmpty
    }
    It 'must-fire: the same Python line in production code' {
        (Get-PyRow -Lines @($script:pyTest, $script:pyAssert) -Area $script:scanProductionArea).Category | Should -Contain $script:magicStringCategory
    }
    It 'must-fire: a production number outside a constant definition' {
        (Get-PyRow -Lines @($script:pyTest, (@'
    return {0}
'@ -f (Get-GeneratedNumber))) -Area $script:scanProductionArea).Category | Should -Be @($script:magicNumberCategory)
    }
    It 'control: a production module constant defines its literal' {
        Get-PyRow -Lines ((@'
{0} = "{1}"
{0}_{0}: int = {2}
'@ -f $script:pyConstant, $script:pyValue, (Get-GeneratedNumber)) -split "`n") -Area $script:scanProductionArea | Should -BeNullOrEmpty
    }
    It 'control: an indented class constant defines its literal' {
        Get-PyRow -Lines ((@'
class {0}:
    {1} = "{2}"
'@ -f $script:pyCall, $script:pyConstant, $script:pyValue) -split "`n") -Area $script:scanProductionArea | Should -BeNullOrEmpty
    }
    It 'must-fire: a constant holding a lambda is a function, not a constant' {
        (Get-PyRow -Lines ((@'
{0} = lambda: "{1}"
'@ -f $script:pyConstant, $script:pyValue) -split "`n") -Area $script:scanProductionArea).Category | Should -Be @($script:magicStringCategory)
    }
    It 'control: a production constant spanning bracketed lines defines every literal in it' {
        Get-PyRow -Lines ((@'
{0} = (
    "{1}",
    {2},
)
'@ -f $script:pyConstant, $script:pyValue, (Get-GeneratedNumber)) -split "`n") -Area $script:scanProductionArea | Should -BeNullOrEmpty
    }
    It 'control: a production constant holding a triple-quoted block defines its body' {
        Get-PyRow -Lines ((@'
{0} = """
"{1}" {2}
"""
'@ -f $script:pyConstant, $script:pyValue, (Get-GeneratedNumber)) -split "`n") -Area $script:scanProductionArea | Should -BeNullOrEmpty
    }
    It 'control: a bracket inside a triple-quoted block of a production constant never closes the constant' {
        Get-PyRow -Lines ((@'
{0} = (
    r"""{1}('{1}')
{1}"""
    r"""'{1}.{1}')
{1}"""
    r"""{1}('{1}')"""
)
'@ -f $script:pyConstant, $script:pyValue) -split "`n") -Area $script:scanProductionArea | Should -BeNullOrEmpty
    }
    It 'must-fire: a production triple-quoted block outside a constant is one literal' {
        $lines = (@'
{0}("""
{1} {1}
""")
'@ -f $script:pyCall, $script:pyValue) -split "`n"
        (Get-PyRow -Lines $lines -Area $script:scanProductionArea).Line | Should -Be @($script:firstLineNumber)
    }
    It 'must-fire: the line after a production constant closes' {
        $lines = (@'
{0} = (
    "{1}",
)
{2}("{1}")
'@ -f $script:pyConstant, $script:pyValue, $script:pyCall) -split "`n"
        (Get-PyRow -Lines $lines -Area $script:scanProductionArea).Line | Should -Be @($lines.Count)
    }
    It 'control: a constant definition in a test file is still test data' {
        (Get-PyRow -Lines @((@'
{0} = "{1}"
'@ -f $script:pyConstant, $script:pyValue))).Category | Should -Contain $script:magicStringCategory
    }
}
