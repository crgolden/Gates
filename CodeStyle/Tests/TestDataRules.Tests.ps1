BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    $script:files = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateFileLine { $script:files[$Path] -split "`n" }
    function Get-FileRow([string[]]$Lines, [string]$Extension = '.cs', [string]$Rel = 'App\App.Tests.Unit\FixtureTests.cs', [string]$Area = 'test-unit') {
        $text = $Lines -join "`n"
        $null = Initialize-TestDataFileState -FullName 'C:\w\absent.file' -Extension $Extension -Rel $Rel -Area $Area -Text $text -Lines $Lines -SweepsTestData $true
        for ($i = 0; $i -lt $Lines.Count; $i++) {
            if ($Extension -eq '.cs') {
                Search-TestLiteralLine -repo 'App' -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $Lines[$i]
                Search-GeneratedValueLine -repo 'App' -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $Lines[$i]
            }
            else {
                Search-TsTestLiteralLine -repo 'App' -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $Lines[$i]
                Step-TsLineState -Raw $Lines[$i]
            }
        }
    }
}

Describe 'Get-LiteralDisposition' {
    It 'must-fire: a magic number is generated' {
        Get-LiteralDisposition -literal '42' -isNumeric $true -relPath 'App\FixtureTests.cs' | Should -Be @('magic-number', 'generate')
    }
    It 'control: 0, 1 and 1.0 are boundaries' {
        @('0', '1', '1.0', '1L' | ForEach-Object { (Get-LiteralDisposition -literal $_ -isNumeric $true -relPath 'App\FixtureTests.cs')[1] }) |
            Should -Be @('keep-boundary', 'keep-boundary', 'keep-boundary', 'keep-boundary')
    }
    It 'must-fire: 20.0 stays a magic number' {
        (Get-LiteralDisposition -literal '20.0' -isNumeric $true -relPath 'App\FixtureTests.cs')[0] | Should -Be 'magic-number'
    }
    It 'must-fire: a magic string is generated' {
        Get-LiteralDisposition -literal '"Phoenix"' -isNumeric $false -relPath 'App\FixtureTests.cs' | Should -Be @('magic-string', 'generate')
    }
    It 'must-fire: a protocol identifier production owns moves to a SUT constant' {
        (Get-LiteralDisposition -literal '"Bearer"' -isNumeric $false -relPath 'App\FixtureTests.cs')[1] | Should -Be 'move-to-sut-constant'
    }
    It 'must-fire: a URL moves to a SUT constant' {
        (Get-LiteralDisposition -literal '"https://example.test/a"' -isNumeric $false -relPath 'App\FixtureTests.cs')[1] | Should -Be 'move-to-sut-constant'
    }
    It 'control: a lower-case word ending in Host is no config key' {
        (Get-LiteralDisposition -literal '"localhost"' -isNumeric $false -relPath 'App\FixtureTests.cs')[0] | Should -Be 'magic-string'
    }
    It 'control: an OData system query option is spelled by the spec' {
        (Get-LiteralDisposition -literal '"$filter"' -isNumeric $false -relPath 'App\FixtureTests.cs')[1] | Should -Be 'keep-boundary'
    }
    It 'must-fire: an invented dollar-prefixed option is still a magic string' {
        (Get-LiteralDisposition -literal '"$notAnODataOption"' -isNumeric $false -relPath 'App\FixtureTests.cs')[0] | Should -Be 'magic-string'
    }
    It 'must-fire: a vector in a crypto test is a known-answer constant' {
        (Get-LiteralDisposition -literal '"0123456789abcdef0123"' -isNumeric $false -relPath 'App\TokenCryptoTests.cs')[1] | Should -Be 'keep-kat'
    }
    It 'must-fire: an ordinary literal in a crypto test goes to triage' {
        (Get-LiteralDisposition -literal '"title"' -isNumeric $false -relPath 'App\TokenCryptoTests.cs')[1] | Should -Be 'needs-triage'
    }
    It 'must-fire: an empty string literal goes to triage' {
        (Get-LiteralDisposition -literal '""' -isNumeric $false -relPath 'App\FixtureTests.cs')[0] | Should -Be 'empty-string-literal'
    }
}

Describe 'Search-TestLiteralLine over C# test lines' {
    It 'must-fire: a magic string in an assertion' {
        (Get-FileRow @('        Assert.Equal("Phoenix", city);')).Category | Should -Be 'magic-string'
    }
    It 'must-fire: a magic number in a using declaration' {
        (Get-FileRow @('        using var expiry = new CancellationTokenSource(TimeSpan.FromMilliseconds(300));')).Category | Should -Be 'magic-number'
    }
    It 'control: a framework attribute' {
        Get-FileRow @('    [Trait("Category", "Unit")]') | Should -HaveCount 0
    }
    It 'control: a using directive' {
        Get-FileRow @('using System.Net;') | Should -HaveCount 0
    }
    It 'control: an exception message' {
        Get-FileRow @('        throw new InvalidOperationException("the fixture broke");') | Should -HaveCount 0
    }
    It 'control: the message argument of Assert.True' {
        Get-FileRow @('        Assert.True(ready, "the queue should be ready");') | Should -HaveCount 0
    }
    It 'must-fire: a header value reports while its name does not' {
        $rows = Get-FileRow @('        request.Headers.Add("x-psn-locale", "en-US");')
        $rows | Should -HaveCount 1
    }
    It 'control: the bounds of a random primitive are its domain' {
        Get-FileRow @('        var pick = Random.Shared.Next(3, 9);') | Should -HaveCount 0
    }
    It 'control: the length handed to the shared generator is its domain' {
        Get-FileRow @('        var token = Generated.LowercaseToken(6);') | Should -HaveCount 0
    }
    It 'must-fire: an InlineData specimen is categorised as InlineData' {
        (Get-FileRow @('    [InlineData("a theory row specimen")]')).Category | Should -Be 'inlinedata-magic-string'
    }
    It 'control: a line inside a multi-line raw string is a payload' {
        $lines = @('        var body = """', '            {"id": 201930}', '            """;')
        @(Get-FileRow $lines | Where-Object Line -EQ 2) | Should -HaveCount 0
    }
}

Describe 'Search-GeneratedValueLine' {
    It 'control: a well-named local bound to a generator' {
        Get-FileRow @('        var ownerId = Guid.NewGuid();') | Should -HaveCount 0
    }
    It 'must-fire: a placeholder local name' {
        (Get-FileRow @('        var id = Guid.NewGuid();')).Category | Should -Be 'undescriptive-local-id'
    }
    It 'must-fire: a generator inlined into an argument' {
        (Get-FileRow @('        var result = Lookup(Guid.NewGuid());')).Disposition | Should -Be 'extract-to-named-local'
    }
    It 'control: a generator interpolated into a well-named local' {
        Get-FileRow @('        var configuredKey = $"value{Guid.NewGuid():N}";') | Should -HaveCount 0
    }
    It 'control: a generator method body names its value' {
        Get-FileRow @('    internal static Guid NewOwnerId() => Guid.NewGuid();') | Should -HaveCount 0
    }
}

Describe 'The shared TypeScript generator is the testing entry of a scope the nearest .npmrc routes' {
    BeforeAll {
        $script:npmWorkspace = "C:\w\npm-$([guid]::NewGuid().ToString('N'))"
        $client = Join-Path $script:npmWorkspace 'App\app.client'
        $script:files[(Join-Path $client '.npmrc')] = "@fleet:registry=https://npm.pkg.github.com`n@public:registry=https://registry.npmjs.org"
        $script:specPath = Join-Path $client 'src\widget.spec.ts'
        $script:specRel = 'App\app.client\src\widget.spec.ts'
    }
    It 'must-report: a .npmrc beside a nested client project routes its scope for a spec under it' {
        $npmrc = Get-NearestNpmrc -FullName $script:specPath -RepoRoot (Get-RepoRootFromRel -FullName $script:specPath -Rel $script:specRel)
        @(Get-RoutedNpmScope -Npmrc $npmrc) | Should -Be @('@fleet')
    }
    It 'control: a scope the .npmrc sends to npmjs names no generator import' {
        $text = "import { newText } from '@public/modules/testing';"
        $scopes = @(Get-RoutedNpmScope -Npmrc (Get-NearestNpmrc -FullName $script:specPath -RepoRoot (Get-RepoRootFromRel -FullName $script:specPath -Rel $script:specRel)))
        (Get-TsGeneratorImportNameSet -text $text -Scopes $scopes).Count | Should -Be 0
    }
    It 'must-report: an import from the routed scope''s testing entry names its generators' {
        $text = "import { lowercaseToken, newText as fresh } from '@fleet/modules/testing';"
        (Get-TsGeneratorImportNameSet -text $text -Scopes @('@fleet')).SetEquals([string[]] @('fresh', 'lowercaseToken')) | Should -BeTrue
    }
}

Describe 'Invoke-TestDataFileScan sweeps TypeScript in the unit and e2e areas only' {
    BeforeAll {
        function Get-AreaRow([string]$Area) {
            $lines = @("  expect(value).toBe('Phoenix');")
            $rel = 'App\integration\widget.test.ts'
            $null = Initialize-TestDataFileState -FullName 'C:\w\absent.file' -Extension '.ts' -Rel $rel -Area $Area -Text ($lines -join "`n") -Lines $lines -SweepsTestData ($Area -ne 'prod')
            Invoke-TestDataFileScan -Repo 'App' -Rel $rel -Area $Area -Extension '.ts' -Lines $lines -RawMap $null -Contexts $null
        }
    }
    It 'must-fire: a magic string in a unit test' {
        (Get-AreaRow -Area 'test-unit').Category | Should -Be 'magic-string'
    }
    It 'must-fire: a magic string in an e2e test' {
        (Get-AreaRow -Area 'test-e2e').Category | Should -Be 'magic-string'
    }
    It 'control: the same line in a test config is configuration, not test data' {
        Get-AreaRow -Area 'test-config' | Should -HaveCount 0
    }
    It 'control: the same line in an integration test is outside the TypeScript sweep' {
        Get-AreaRow -Area 'test-integration' | Should -HaveCount 0
    }
    It 'control: the same line in a test helper outside the tiers is outside the TypeScript sweep' {
        Get-AreaRow -Area 'test-other' | Should -HaveCount 0
    }
    It 'control: the same line in production code is no test data' {
        Get-AreaRow -Area 'prod' | Should -HaveCount 0
    }
}

Describe 'Invoke-TestDataFileScan sweeps Python tests' {
    BeforeAll {
        . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
        $script:pyModule = Get-LowercaseToken
        $script:pyCall = Get-LowercaseToken
        $script:pyValue = Get-LowercaseToken
        $script:pyConstant = Get-UppercaseToken
        $script:pyTest = "def test_$(Get-LowercaseToken)():"
        function Get-PyRow([string[]]$Lines, [string]$Area = 'test-unit') {
            $repo = Get-LowercaseToken
            Invoke-TestDataFileScan -Repo $repo -Rel "$repo\tests\test_$pyModule.py" -Area $Area -Extension '.py' -Lines $Lines -RawMap $null -Contexts $null
        }
    }
    It 'must-fire: a magic string in a Python unit test' {
        (Get-PyRow -Lines @($pyTest, "    assert $pyModule.$pyCall() == '$pyValue'")).Category | Should -Be 'magic-string'
    }
    It 'must-fire: a magic string inside a fixture source line' {
        (Get-PyRow -Lines @($pyTest, "    $pyCall({'$pyModule.py': ""$pyCall = '$pyValue'\n""})")).Category | Should -Contain 'magic-string'
    }
    It 'must-fire: a literal inside a multi-line fixture source block' {
        $row = Get-PyRow -Lines @($pyTest, '    source = """', "$pyCall = '$pyValue'", '"""')
        "$($row.Category) $($row.Line)" | Should -Be 'magic-string 3'
    }
    It 'control: a multi-line fixture source block holding only syntax is no test data' {
        Get-PyRow -Lines @($pyTest, '    source = """', "$pyCall = $pyModule.$pyConstant", '"""') | Should -HaveCount 0
    }
    It 'must-fire: a magic number in a Python unit test' {
        (Get-PyRow -Lines @($pyTest, "    assert $pyModule.$pyCall() == $(Get-GeneratedNumber)")).Category | Should -Be 'magic-number'
    }
    It 'must-fire: a magic string in a Python integration test' {
        (Get-PyRow -Lines @($pyTest, "    assert $pyModule.$pyCall() == '$pyValue'") -Area 'test-integration').Category | Should -Be 'magic-string'
    }
    It 'control: a docstring is no test data' {
        Get-PyRow -Lines @($pyTest, "    """"""$pyValue $pyCall.""""""", "    assert $pyModule.$pyCall() == $pyConstant") | Should -HaveCount 0
    }
    It 'control: an assert message is no test data' {
        Get-PyRow -Lines @($pyTest, "    assert $pyModule.$pyCall(), '$pyValue $pyCall'") | Should -HaveCount 0
    }
    It 'control: an attribute name handed to monkeypatch is no test data' {
        Get-PyRow -Lines @("def test_$pyCall(monkeypatch):", "    monkeypatch.setattr($pyModule, '$pyConstant', $pyValue)") | Should -HaveCount 0
    }
    It 'control: a literal pinning a production constant is no test data' {
        Get-PyRow -Lines @($pyTest, "    assert $pyModule.$pyConstant == '$pyValue'") | Should -HaveCount 0
    }
    It 'control: the same line in production code is no test data' {
        Get-PyRow -Lines @($pyTest, "    assert $pyModule.$pyCall() == '$pyValue'") -Area 'prod' | Should -HaveCount 0
    }
}

Describe 'Search-TsTestLiteralLine over TypeScript test lines' {
    It 'must-fire: a magic string in an expectation' {
        (Get-FileRow -Lines @("  expect(value).toBe('Phoenix');") -Extension '.ts' -Rel 'App\src\widget.spec.ts').Category | Should -Be 'magic-string'
    }
    It 'control: a test title names the case' {
        Get-FileRow -Lines @("it('renders the title', () => {", '});') -Extension '.ts' -Rel 'App\src\widget.spec.ts' | Should -HaveCount 0
    }
    It 'control: a module specifier names a file' {
        Get-FileRow -Lines @("import { load } from './settings';") -Extension '.ts' -Rel 'App\src\widget.spec.ts' | Should -HaveCount 0
    }
}
