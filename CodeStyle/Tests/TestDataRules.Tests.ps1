BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:files = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { $script:files[$Path] -split "`n" }
    $script:repo = Get-UppercaseToken
    $script:plainRel = Join-Path $script:repo "$(Get-UppercaseToken)$script:csharpSourceExtension"
    $script:katRel = Join-Path $script:repo "$(Get-Random -InputObject $script:knownAnswerFileWords)$(Get-UppercaseToken)$script:csharpSourceExtension"
    $script:unitRel = Join-Path -Path $script:repo -ChildPath "$script:repo$script:unitTestProjectMark" -AdditionalChildPath "$(Get-UppercaseToken)$script:csharpSourceExtension"
    $script:specRel = Join-Path -Path $script:repo -ChildPath (Get-LowercaseToken) -AdditionalChildPath "$(Get-LowercaseToken)$($script:specMarks[0])$script:typeScriptExtension"

    function Get-Quoted([string]$Value) {
        '"{0}"' -f $Value
    }

    function Get-Disposition([string]$Literal, [bool]$IsNumeric = $false, [string]$RelPath = $script:plainRel) {
        Get-LiteralDisposition -literal $Literal -isNumeric $IsNumeric -relPath $RelPath
    }

    function Get-FileRow([string[]]$Lines, [string]$Extension = $script:csharpSourceExtension, [string]$Rel = $script:unitRel, [string]$Area = $script:scanUnitArea) {
        $text = $Lines -join "`n"
        $null = Initialize-TestDataFileState -FullName (Join-Path $TestDrive (Get-LowercaseToken)) -Extension $Extension -Rel $Rel -Area $Area -Text $text -Lines $Lines -SweepsTestData $true
        for ($i = 0; $i -lt $Lines.Count; $i++) {
            if ($Extension -eq $script:csharpSourceExtension) {
                Search-TestLiteralLine -repo $script:repo -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $Lines[$i]
                Search-GeneratedValueLine -repo $script:repo -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $Lines[$i]
            }
            else {
                Search-TsTestLiteralLine -repo $script:repo -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $Lines[$i]
                Step-TsLineState -Raw $Lines[$i]
            }
        }
    }
}

Describe 'Get-LiteralDisposition' {
    It 'must-fire: a magic number is generated' {
        Get-Disposition "$(Get-GeneratedNumber)" $true | Should -Be @($script:magicNumberCategory, $script:generateDisposition)
    }
    It 'control: every boundary integer is kept' {
        @($script:numericBoundaries | ForEach-Object { (Get-Disposition $_ $true)[1] }) | Should -Be @($script:numericBoundaries | ForEach-Object { $script:keepBoundaryDisposition })
    }
    It 'control: a boundary with a zero fraction is kept' {
        (Get-Disposition ('{0}.{1}' -f (Get-Random -InputObject $script:numericBoundaries), $script:numericBoundaries[0]) $true)[1] | Should -Be $script:keepBoundaryDisposition
    }
    It 'control: a boundary with a type suffix is kept' {
        (Get-Disposition "$(Get-Random -InputObject $script:numericBoundaries)$(Get-Random -InputObject $script:numericSuffixes.ToCharArray())" $true)[1] | Should -Be $script:keepBoundaryDisposition
    }
    It 'must-fire: a whole number with a zero fraction stays a magic number' {
        (Get-Disposition ('{0}.{1}' -f (Get-GeneratedNumber), $script:numericBoundaries[0]) $true)[0] | Should -Be $script:magicNumberCategory
    }
    It 'must-fire: a magic string is generated' {
        Get-Disposition (Get-Quoted (Get-LowercaseToken)) | Should -Be @($script:magicStringCategory, $script:generateDisposition)
    }
    It 'must-fire: a protocol identifier production owns moves to a SUT constant' {
        (Get-Disposition (Get-Quoted (Get-Random -InputObject $script:protocolIdentifiers)))[1] | Should -Be $script:sutConstantDisposition
    }
    It 'must-fire: a URL moves to a SUT constant' {
        (Get-Disposition (Get-Quoted ([UriBuilder]::new([Uri]::UriSchemeHttps, (Get-LowercaseToken)).Uri)))[1] | Should -Be $script:sutConstantDisposition
    }
    It 'must-fire: a configuration key moves to a SUT constant' {
        (Get-Disposition (Get-Quoted "$(Get-LowercaseToken)$(Get-Random -InputObject $script:configKeySuffixes)"))[1] | Should -Be $script:sutConstantDisposition
    }
    It 'control: a lower-case word ending in a configuration suffix is no configuration key' {
        (Get-Disposition (Get-Quoted "$(Get-LowercaseToken)$((Get-Random -InputObject $script:configKeySuffixes).ToLowerInvariant())"))[0] | Should -Be $script:magicStringCategory
    }
    It 'control: an OData system query option is spelled by the spec' {
        (Get-Disposition (Get-Quoted "$script:odataOptionMark$(Get-Random -InputObject $script:odataSystemOptions)"))[1] | Should -Be $script:keepBoundaryDisposition
    }
    It 'must-fire: an invented dollar-prefixed option is still a magic string' {
        (Get-Disposition (Get-Quoted "$script:odataOptionMark$(Get-LowercaseToken)"))[0] | Should -Be $script:magicStringCategory
    }
    It 'must-fire: a vector in a crypto test is a known-answer constant' {
        (Get-Disposition (Get-Quoted (Get-HexToken)) -RelPath $script:katRel)[1] | Should -Be $script:keepKatDisposition
    }
    It 'must-fire: an ordinary literal in a crypto test goes to triage' {
        (Get-Disposition (Get-Quoted (Get-LowercaseToken)) -RelPath $script:katRel)[1] | Should -Be $script:needsTriageDisposition
    }
    It 'must-fire: an empty string literal goes to triage' {
        (Get-Disposition (Get-Quoted $null))[0] | Should -Be $script:emptyStringCategory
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
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))) | Should -HaveCount 0
    }
    It 'control: a using directive' {
        Get-FileRow @((@'
using {0}.{1};
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))) | Should -HaveCount 0
    }
    It 'control: an exception message' {
        Get-FileRow @((@'
        throw new InvalidOperationException("{0} {1} {2}");
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: the message argument of Assert.True' {
        Get-FileRow @((@'
        Assert.True(ready, "{0} {1} {2}");
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: the bounds of a random primitive are its domain' {
        Get-FileRow @((@'
        var pick = Random.Shared.Next({0}, {1});
'@ -f (Get-GeneratedNumber), (Get-GeneratedNumber))) | Should -HaveCount 0
    }
    It 'control: the length handed to the shared generator is its domain' {
        Get-FileRow @((@'
        var token = Generated.LowercaseToken({0});
'@ -f (Get-GeneratedNumber))) | Should -HaveCount 0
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
'@ -f (Get-LowercaseToken), $script:guidGeneratorCall)) | Should -HaveCount 0
    }
    It 'must-fire: a placeholder local name' {
        $name = Get-Random -InputObject $script:weakLocalNames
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
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), $script:guidGeneratorCall, (Get-UppercaseToken))) | Should -HaveCount 0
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
        $script:files[(Join-Path $client $script:npmrcFile)] = @("$script:routedScope`:$script:npmRegistryKey=$routedUrl", "$script:publicScope`:$script:npmRegistryKey=$publicUrl") -join "`n"
        $script:specPath = Join-Path -Path $client -ChildPath (Get-LowercaseToken) -AdditionalChildPath "$(Get-LowercaseToken)$($script:specMarks[0])$script:typeScriptExtension"
        $script:specRelative = $script:specPath.Substring($script:npmWorkspace.Length + 1)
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
        (Get-TsGeneratorImportNameSet -text $text -Scopes $scopes).Count | Should -Be 0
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

Describe 'Invoke-TestDataFileScan sweeps TypeScript in the unit and e2e areas only' {
    BeforeAll {
        function Get-AreaRow([string]$Area) {
            $lines = @((@'
  expect(value).toBe('{0}');
'@ -f (Get-LowercaseToken)))
            $rel = Join-Path -Path $script:repo -ChildPath $script:integrationFolder -AdditionalChildPath "$(Get-LowercaseToken)$($script:specMarks[-1])$script:typeScriptExtension"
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
        Get-AreaRow -Area $script:scanConfigArea | Should -HaveCount 0
    }
    It 'control: the same line in an integration test is outside the TypeScript sweep' {
        Get-AreaRow -Area $script:scanIntegrationArea | Should -HaveCount 0
    }
    It 'control: the same line in a test helper outside the tiers is outside the TypeScript sweep' {
        Get-AreaRow -Area $script:scanOtherTestArea | Should -HaveCount 0
    }
    It 'control: the same TypeScript line in production code is no test data' {
        Get-AreaRow -Area $script:scanProductionArea | Should -HaveCount 0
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
        function Get-PyRow([string[]]$Lines, [string]$Area = $script:scanUnitArea) {
            $repo = Get-LowercaseToken
            Invoke-TestDataFileScan -Repo $repo -Rel (Join-Path -Path $repo -ChildPath $script:pythonTestFolders[-1] -AdditionalChildPath "$script:pythonTestPrefix$script:pyModule$script:pythonModuleExtension") -Area $Area -Extension $script:pythonModuleExtension -Lines $Lines -RawMap $null -Contexts $null
        }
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
        $lines = @($script:pyTest, $script:pySourceOpen, $flagged, $script:pySourceClose)
        $row = Get-PyRow -Lines $lines
        @($row.Category, $row.Line) | Should -Be @($script:magicStringCategory, ([array]::IndexOf($lines, $flagged) + 1))
    }
    It 'control: a multi-line fixture source block holding only syntax is no test data' {
        Get-PyRow -Lines @($script:pyTest, $script:pySourceOpen, (@'
{0} = {1}.{2}
'@ -f $script:pyCall, $script:pyModule, $script:pyConstant), $script:pySourceClose) | Should -HaveCount 0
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
'@ -f $script:pyModule, $script:pyCall, $script:pyConstant)) | Should -HaveCount 0
    }
    It 'control: an assert message is no test data' {
        Get-PyRow -Lines @($script:pyTest, (@'
    assert {0}.{1}(), '{2} {1}'
'@ -f $script:pyModule, $script:pyCall, $script:pyValue)) | Should -HaveCount 0
    }
    It 'control: an attribute name handed to monkeypatch is no test data' {
        Get-PyRow -Lines @((@'
def {0}{1}(monkeypatch):
'@ -f $script:pythonTestPrefix, $script:pyCall), (@'
    monkeypatch.setattr({0}, '{1}', {2})
'@ -f $script:pyModule, $script:pyConstant, $script:pyValue)) | Should -HaveCount 0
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
'@), $script:pyTest) | Should -HaveCount 0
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
'@ -f $script:pyModule, $script:pyConstant, $script:pyValue)) | Should -HaveCount 0
    }
    It 'control: the same Python line in production code is no test data' {
        Get-PyRow -Lines @($script:pyTest, $script:pyAssert) -Area $script:scanProductionArea | Should -HaveCount 0
    }
}
