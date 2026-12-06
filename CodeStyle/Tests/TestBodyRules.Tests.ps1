BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestBodyRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-BodyRow([int[]]$Rules, [string]$Area, [string]$Extension, [string[]]$Lines) {
        @(Get-TestBodyFinding -Rules $Rules -Area $Area -Extension $Extension -Lines $Lines)
    }
    function Get-CsLogic([string[]]$Lines) { @(Search-TestLogic -area $script:scanUnitArea -lines $Lines) }
    function Get-TsLogic([string[]]$Lines) { @(Search-TsTestLogic -area $script:scanUnitArea -lines $Lines) }
    function Get-PyLogic([string[]]$Lines) { @(Search-PyTestLogic -lines $Lines) }
    function Get-Aaa([string[]]$Lines) { @(Search-TestAaa -area $script:scanUnitArea -lines $Lines) }
    function Get-GeneratedTheoryRow([string[]]$Lines) { @(Search-GeneratedTheoryData -area $script:scanUnitArea -lines $Lines) }
    function Split-Fixture([string]$Text) { $Text -split '\r?\n' }
    function Get-PythonTestName { "$script:pythonTestPrefix$(Get-LowercaseToken)" }
    function ConvertTo-CsTestLine([string[]]$Body, [string]$Name = (Get-UppercaseToken)) {
        @((@'
    [Fact]
'@), (@'
    public void {0}()
'@ -f $Name), '    {') + $Body + @('    }')
    }
    function Get-BranchBody {
        Split-Fixture (@'
        if ({0}) {{ }}
'@ -f (Get-LowercaseToken))
    }
}

Describe 'Search-TestLogic: branching in a C# test body' {
    It 'must-fire: if inside a Fact test body' {
        $name = Get-UppercaseToken
        $branch = (@'
        if ({0})
'@ -f (Get-LowercaseToken))
        $lines = ConvertTo-CsTestLine @($branch, '        {', '        }') $name
        $rows = Get-CsLogic $lines
        $rows.Category | Should -Be ($script:logicCategoryFormat -f $script:ifKind, $name)
        $rows.Line | Should -Be ([array]::IndexOf($lines, $branch) + 1)
    }
    It 'must-fire: if inside a Theory test body' {
        $lines = Split-Fixture (@'
    [Theory]
    [InlineData({0})]
    public void {1}(int {2})
    {{
        if ({2} > 0) {{ }}
    }}
'@ -f (Get-GeneratedNumber), (Get-UppercaseToken), (Get-LowercaseToken))
        (Get-CsLogic $lines).Disposition | Should -Be $script:splitTestDisposition
    }
    It 'must-fire: if inside a test whose signature wraps' {
        $lines = Split-Fixture (@'
    [Fact]
    public void {0}(
        int {1})
    {{
        if ({2}) {{ }}
    }}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-CsLogic $lines | Should -HaveCount 1
    }
    It 'must-fire: a foreach loop asks for a theory' {
        (Get-CsLogic (ConvertTo-CsTestLine (Split-Fixture (@'
        foreach (var {0} in {1}) {{ }}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))))).Disposition | Should -Be $script:useTheoryDisposition
    }
    It 'must-fire: try asks for Assert.Throws' {
        (Get-CsLogic (ConvertTo-CsTestLine (Split-Fixture (@'
        try {{ {0}(); }}
'@ -f (Get-UppercaseToken))))).Disposition | Should -Be $script:useAssertThrowsDisposition
    }
    It 'must-fire: a spaced ternary is reported for triage' {
        (Get-CsLogic (ConvertTo-CsTestLine (Split-Fixture (@'
        var {0} = {1} ? {2} : {3};
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))))).Disposition | Should -Be $script:needsTriageDisposition
    }
    It 'control: branching inside a named helper' {
        $lines = Split-Fixture (@'
    private static bool {0}(string {1})
    {{
        if ({2} == {1}.ToString()) {{ return true; }}
        return false;
    }}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-CsLogic $lines | Should -HaveCount 0
    }
    It 'control: a test body with no branch' {
        Get-CsLogic (ConvertTo-CsTestLine (Split-Fixture (@'
        var {0} = {1}();
        Assert.Equal({2}, {0});
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken)))) | Should -HaveCount 0
    }
}

Describe 'Get-TestBodyFinding' {
    It 'must-fire: rule 12 in a C# unit test' {
        (Get-BodyRow -Rules $script:testLogicRule -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Lines (ConvertTo-CsTestLine (Get-BranchBody))).Rule |
            Should -Be @($script:testLogicRule)
    }
    It 'control: rule 12 in a C# integration test' {
        Get-BodyRow -Rules $script:testLogicRule -Area $script:scanIntegrationArea -Extension $script:csharpSourceExtension -Lines (ConvertTo-CsTestLine (Get-BranchBody)) |
            Should -BeNullOrEmpty
    }
    It 'must-fire: rule 12 reads a generated MemberData source in a C# unit test' {
        $source = Get-UppercaseToken
        $lines = Split-Fixture (@'
    [MemberData(nameof({0}))]
    public static TheoryData<string> {0}() => new() {{ Generated.NewText() }};
'@ -f $source)
        (Get-BodyRow -Rules $script:testLogicRule -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Lines $lines).Category |
            Should -Be @($script:generatedTheoryDataFormat -f $source)
    }
    It 'must-fire: rule 12 in a TypeScript unit spec' {
        $lines = Split-Fixture (@'
it('{0}', () => {{
  if ({1}) {{ }}
}});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken))
        (Get-BodyRow -Rules $script:testLogicRule -Area $script:scanUnitArea -Extension (Get-Random -InputObject $script:typeScriptExtensions) -Lines $lines).Rule |
            Should -Be @($script:testLogicRule)
    }
    It 'must-fire: rule 12 in a Python unit test' {
        $branch = (@'
    if {0}:
'@ -f (Get-LowercaseToken))
        $lines = @((@'
def {0}():
'@ -f (Get-PythonTestName)), $branch, (@'
        pass
'@))
        (Get-BodyRow -Rules $script:testLogicRule -Area $script:scanUnitArea -Extension $script:pythonModuleExtension -Lines $lines).Line |
            Should -Be @([array]::IndexOf($lines, $branch) + 1)
    }
    It 'control: rule 18 alone reads no branch' {
        Get-BodyRow -Rules $script:aaaRule -Area $script:scanUnitArea -Extension $script:csharpSourceExtension -Lines (ConvertTo-CsTestLine (Get-BranchBody)) |
            Where-Object Rule -EQ $script:testLogicRule | Should -BeNullOrEmpty
    }
    It 'control: rule 18 in a TypeScript unit spec' {
        Get-BodyRow -Rules $script:aaaRule -Area $script:scanUnitArea -Extension $script:typeScriptExtension -Lines (Split-Fixture (@'
it('{0}', () => {{
}});
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
    It 'control: a language neither rule reads' {
        Get-BodyRow -Rules $script:testLogicRule, $script:aaaRule -Area $script:scanUnitArea -Extension $script:powerShellScriptExtension -Lines @((@'
if (${0}) {{ }}
'@ -f (Get-LowercaseToken))) | Should -BeNullOrEmpty
    }
}

Describe 'Search-GeneratedTheoryData' {
    It 'must-fire: a block-bodied MemberData source drawing from a generator' {
        $source = Get-UppercaseToken
        $lines = Split-Fixture (@'
    [MemberData(nameof({0}))]
    public static TheoryData<string> {0}()
    {{
        return new() {{ Generated.NewText() }};
    }}
'@ -f $source)
        (Get-GeneratedTheoryRow $lines).Category | Should -Be ($script:generatedTheoryDataFormat -f $source)
    }
    It 'must-fire: a MemberData source drawing from a generator' {
        $source = Get-UppercaseToken
        $lines = Split-Fixture (@'
    [Theory]
    [MemberData(nameof({0}))]
    public void {1}(string {2}) {{ }}
    public static TheoryData<string> {0}() => new() {{ Generated.NewText(), "{3}" }};
'@ -f $source, (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        (Get-GeneratedTheoryRow $lines).Category | Should -Be ($script:generatedTheoryDataFormat -f $source)
    }
    It 'must-fire: a MemberData source reading a generated static field' {
        $lines = Split-Fixture (@'
    private static readonly Guid {0} = Guid.NewGuid();
    [MemberData(nameof({1}))]
    public static TheoryData<Guid> {1} => new() {{ {0} }};
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))
        Get-GeneratedTheoryRow $lines | Should -HaveCount 1
    }
    It 'must-fire: a generated MemberData source asks to split into facts' {
        $lines = Split-Fixture (@'
    [MemberData(nameof({0}))]
    public static TheoryData<string> {0}() => new() {{ Generated.NewText() }};
'@ -f (Get-UppercaseToken))
        (Get-GeneratedTheoryRow $lines).Disposition | Should -Be $script:splitIntoFactsDisposition
    }
    It 'control: a MemberData source of static rows only' {
        $lines = Split-Fixture (@'
    [MemberData(nameof({0}))]
    public static TheoryData<string> {0}() => new() {{ "{1}", "{2}" }};
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))
        Get-GeneratedTheoryRow $lines | Should -HaveCount 0
    }
    It 'control: a generator-backed method no MemberData names' {
        Get-GeneratedTheoryRow @((@'
    public static TheoryData<string> {0}() => new() {{ Generated.NewText() }};
'@ -f (Get-UppercaseToken))) | Should -HaveCount 0
    }
}

Describe 'Search-TsTestLogic: branching in a TypeScript test' {
    BeforeAll {
        function Get-TsBranchSpec {
            Split-Fixture (@'
it('{0}', () => {{
  if ({1} === {2}) {{
  }}
}});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber))
        }
    }
    It 'must-fire: if inside a test callback' {
        (Get-TsLogic (Get-TsBranchSpec)).Category | Should -Be ($script:logicCategoryFormat -f $script:ifKind, ($script:testAtLineFormat -f 1))
    }
    It 'must-fire: an if in a test callback asks to split the test' {
        (Get-TsLogic (Get-TsBranchSpec)).Disposition | Should -Be $script:splitTestDisposition
    }
    It 'must-fire: a for loop asks for it.each' {
        (Get-TsLogic (Split-Fixture (@'
test('{0}', () => {{
  for (const {1} of [{2}, {3}]) {{
  }}
}});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber), (Get-GeneratedNumber)))).Disposition | Should -Be $script:useEachDisposition
    }
    It 'must-fire: ?? inside a test' {
        (Get-TsLogic (Split-Fixture (@'
it('{0}', () => {{
  const {1} = {2} ?? {3};
}});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)))).Category |
            Should -Be ($script:logicCategoryFormat -f $script:nullCoalesceKind, ($script:testAtLineFormat -f 1))
    }
    It 'must-fire: branching in the callback after a multi-line it.each row' {
        $lines = Split-Fixture (@'
it.each([
  {{ {0}: {1} }},
])('{2}', ({{ {0} }}) => {{
  if ({0} === {1}) {{
  }}
}});
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber), (Get-LowercaseToken))
        Get-TsLogic $lines | Should -HaveCount 1
    }
    It 'control: branching inside a helper outside any test' {
        Get-TsLogic (Split-Fixture (@'
function {0}({1}: boolean) {{
  if ({1}) {{
    return {2};
  }}
  return {3};
}}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber), (Get-GeneratedNumber))) | Should -HaveCount 0
    }
    It 'control: an it.each table row is no callback' {
        Get-TsLogic (Split-Fixture (@'
it.each([
  {{ {0}: {1} }},
])('{2}', ({{ {0} }}) => {{
  expect({0}).toBeGreaterThan(0);
}});
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: .map inside a test, as the C# arm ignores LINQ' {
        Get-TsLogic (Split-Fixture (@'
it('{0}', () => {{
  const {1} = {2}.map(({3}) => {3});
}});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: a hook inside test.describe is no test' {
        Get-TsLogic (Split-Fixture (@'
test.describe('{0}', () => {{
  test.beforeEach(() => {{
    if ({1}(false) === {2}) {{
    }}
  }});
}});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber))) | Should -HaveCount 0
    }
}

Describe 'Search-PyTestLogic: branching in a pytest test' {
    BeforeAll {
        function Get-PyBranch([string]$Name) {
            Split-Fixture (@'
def {0}():
    if {1} == {2}:
        pass
'@ -f $Name, (Get-LowercaseToken), (Get-GeneratedNumber))
        }
    }
    It 'must-fire: if inside a pytest function' {
        $name = Get-PythonTestName
        $branch = (@'
    if {0} == {1}:
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber))
        $lines = @((@'
def {0}():
'@ -f $name), $branch, (@'
        pass
'@))
        $rows = Get-PyLogic $lines
        $rows.Category | Should -Be ($script:logicCategoryFormat -f $script:ifKind, $name)
        $rows.Line | Should -Be ([array]::IndexOf($lines, $branch) + 1)
    }
    It 'must-fire: an if in a pytest function asks to split the test' {
        (Get-PyLogic (Get-PyBranch (Get-PythonTestName))).Disposition | Should -Be $script:splitTestDisposition
    }
    It 'must-fire: elif and else each report' {
        $picked = Get-LowercaseToken
        $pass = (@'
        pass
'@)
        $ifLine = (@'
    if {0} == {1}:
'@ -f $picked, (Get-GeneratedNumber))
        $elifLine = (@'
    elif {0} == {1}:
'@ -f $picked, (Get-GeneratedNumber))
        $elseLine = (@'
    else:
'@)
        $lines = @((@'
def {0}():
'@ -f (Get-PythonTestName)), $ifLine, $pass, $elifLine, $pass, $elseLine, $pass)
        (Get-PyLogic $lines).Line | Should -Be @($ifLine, $elifLine, $elseLine | ForEach-Object { [array]::IndexOf($lines, $_) + 1 })
    }
    It 'must-fire: a loop whose header spans lines' {
        (Get-PyLogic (Split-Fixture (@'
def {0}():
    for {1} in (
        {2}, {3}):
        pass
'@ -f (Get-PythonTestName), (Get-LowercaseToken), (Get-GeneratedNumber), (Get-GeneratedNumber)))).Disposition | Should -Be $script:useParametrizeDisposition
    }
    It 'must-fire: try asks for pytest.raises' {
        (Get-PyLogic (Split-Fixture (@'
def {0}():
    try:
        {1}()
    except ValueError:
        pass
'@ -f (Get-PythonTestName), (Get-LowercaseToken))))[0].Disposition | Should -Be $script:usePytestRaisesDisposition
    }
    It 'must-fire: match inside a test' {
        $name = Get-PythonTestName
        (Get-PyLogic (Split-Fixture (@'
def {0}():
    match {1}:
        case {2}:
            pass
'@ -f $name, (Get-LowercaseToken), (Get-GeneratedNumber)))).Category | Should -Be ($script:logicCategoryFormat -f $script:matchKind, $name)
    }
    It 'must-fire: a conditional expression is reported for triage' {
        (Get-PyLogic (Split-Fixture (@'
def {0}():
    {1} = {2} if {3} else {4}
'@ -f (Get-PythonTestName), (Get-LowercaseToken), (Get-GeneratedNumber), (Get-LowercaseToken), (Get-GeneratedNumber)))).Disposition |
            Should -Be $script:needsTriageDisposition
    }
    It 'control: a comprehension' {
        Get-PyLogic (Split-Fixture (@'
def {0}():
    {1} = [{2} * {3} for {2} in [{4}, {5}]]
'@ -f (Get-PythonTestName), (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber))) |
            Should -HaveCount 0
    }
    It 'control: the for and if clauses of a multi-line generator' {
        Get-PyLogic (Split-Fixture (@'
def {0}():
    {1} = any(
        {2}
        for {2} in {3}
        if {2}
    )
'@ -f (Get-PythonTestName), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: branching inside a helper' {
        Get-PyLogic (Get-PyBranch (Get-LowercaseToken)) | Should -HaveCount 0
    }
    It 'control: pytest.raises' {
        Get-PyLogic (Split-Fixture (@'
def {0}():
    with pytest.raises(ValueError):
        {1}()
'@ -f (Get-PythonTestName), (Get-LowercaseToken))) | Should -HaveCount 0
    }
    It 'control: a docstring that mentions if and for' {
        Get-PyLogic (Split-Fixture (@'
def {0}():
    """
    {1} if {2} for {3}.
    """
    {4}()
'@ -f (Get-PythonTestName), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 0
    }
}

Describe 'Search-PesterTestLogic: branching in a Pester test' {
    BeforeAll {
        function Get-PesterLogic([string]$Source) { @(Search-PesterTestLogic -area $script:scanUnitArea -lines (Split-Fixture $Source)) }
        function Get-ItOpen {
            @'
    {0} '{1}' {{
'@ -f $script:pesterTestCommand, (Get-LowercaseToken)
        }
        function Get-PesterTest([string]$Body) { (@((Get-ItOpen), $Body, '    }') -join "`n") }
    }
    It 'must-fire: an if in an It body names the test by its line' {
        $branch = @'
        if (${0}) {{ ${1} = {2} }}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)
        $open = Get-ItOpen
        $lines = @((Get-LowercaseToken), $open, $branch, '    }')
        $rows = @(Search-PesterTestLogic -area $script:scanUnitArea -lines $lines)
        $rows.Category | Should -Be ($script:logicCategoryFormat -f $script:ifKind, ($script:testAtLineFormat -f ($lines.IndexOf($open) + 1)))
        $rows.Line | Should -Be ($lines.IndexOf($branch) + 1)
    }
    It 'must-fire: a foreach loop splits into its' {
        (Get-PesterLogic (Get-PesterTest (@'
        foreach (${0} in ${1}) {{ ${0} | Should -Be ${2} }}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)))).Disposition | Should -Be $script:splitIntoItsDisposition
    }
    It 'must-fire: a switch' {
        (Get-PesterLogic (Get-PesterTest (@'
        switch (${0}) {{ {1} {{ ${2} }} }}
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber), (Get-LowercaseToken)))).Category | Should -BeLike "$($script:switchKind)-*"
    }
    It 'must-fire: a try block asks for Should -Throw' {
        (Get-PesterLogic (Get-PesterTest (@'
        try {{ {0} }} catch {{ ${1} }}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)))).Disposition | Should -Be $script:useShouldThrowDisposition
    }
    It 'must-fire: a ternary' {
        (Get-PesterLogic (Get-PesterTest (@'
        ${0} = ${1} ? {2} : {3}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber), (Get-GeneratedNumber)))).Category | Should -BeLike "$($script:ternaryKind)-*"
    }
    It 'must-fire: a null coalesce' {
        (Get-PesterLogic (Get-PesterTest (@'
        ${0} = ${1} ?? {2}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)))).Category | Should -BeLike "$($script:nullCoalesceKind)-*"
    }
    It 'must-fire: a null-coalescing assignment' {
        (Get-PesterLogic (Get-PesterTest (@'
        ${0} ??= {1}
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber)))).Category | Should -BeLike "$($script:nullCoalesceKind)-*"
    }
    It 'must-fire: an if in a Mock body inside an It' {
        Get-PesterLogic (Get-PesterTest (@'
        Mock {0} {{ if (${1}) {{ ${2} }} }}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken))) | Should -HaveCount 1
    }
    It 'must-fire: the It named by parameter' {
        Get-PesterLogic (@'
    {0} -Name '{1}' -Test {{
        if (${2}) {{ }}
    }}
'@ -f $script:pesterTestCommand, (Get-LowercaseToken), (Get-LowercaseToken)) | Should -HaveCount 1
    }
    It 'control: an if in BeforeAll is setup, not a test' {
        Get-PesterLogic (@'
    BeforeAll {{
        if (${0}) {{ ${1} = {2} }}
    }}
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)) | Should -HaveCount 0
    }
    It 'control: a helper outside the It may branch' {
        Get-PesterLogic (@'
    function {0}(${1}) {{ if (${1}) {{ {2} }} }}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)) | Should -HaveCount 0
    }
    It 'control: pipeline iteration is expression-level' {
        Get-PesterLogic (Get-PesterTest (@'
        ${0} | ForEach-Object {{ $_.{1} }} | Where-Object {{ $_ -eq {2} }} | Should -HaveCount {3}
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-GeneratedNumber), (Get-GeneratedNumber))) | Should -HaveCount 0
    }
    It 'control: the word if inside a string' {
        Get-PesterLogic (Get-PesterTest (@'
        ${0} | Should -Be '{2} (${1}) {{ }}'
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), $script:ifKind)) | Should -HaveCount 0
    }
    It 'must-read: Get-TestBodyFinding reaches the Pester arm for a module file' {
        Get-BodyRow -Rules $script:testLogicRule -Area $script:scanUnitArea -Extension $script:powerShellModuleExtension -Lines (Split-Fixture (Get-PesterTest (Get-BranchBody))) | Should -HaveCount 1
    }
    It 'control: a Pester file outside the unit area' {
        Get-BodyRow -Rules $script:testLogicRule -Area $script:scanIntegrationArea -Extension $script:powerShellScriptExtension -Lines (Split-Fixture (Get-PesterTest (Get-BranchBody))) | Should -HaveCount 0
    }
}

Describe 'Search-TestAaa: Arrange, Act and Assert markers' {
    It 'control: a test carrying all three markers' {
        Get-Aaa (ConvertTo-CsTestLine (Split-Fixture (@'
        // Arrange
        var {0} = {1};
        // Act
        var {2} = {3}({0});
        // Assert
        Assert.Equal({1}, {2});
'@ -f (Get-LowercaseToken), (Get-GeneratedNumber), (Get-LowercaseToken), (Get-UppercaseToken)))) | Should -HaveCount 0
    }
    It 'must-fire: a body with no Act marker' {
        (Get-Aaa (ConvertTo-CsTestLine (Split-Fixture (@'
        Assert.Equal({0}, {1}());
'@ -f (Get-GeneratedNumber), (Get-UppercaseToken))))).Disposition | Should -Be $script:addAaaMarkersDisposition
    }
    It 'must-fire: a combined Act & Assert marker' {
        (Get-Aaa (ConvertTo-CsTestLine (Split-Fixture (@'
        // Act & Assert
        Assert.Equal({0}, {1}());
'@ -f (Get-GeneratedNumber), (Get-UppercaseToken))))).Disposition | Should -Be $script:splitActFromAssertDisposition
    }
    It 'must-fire: an expression-bodied test has no body to divide' {
        $name = Get-UppercaseToken
        (Get-Aaa (Split-Fixture (@'
    [Fact]
    public void {0}() => Assert.True({1}());
'@ -f $name, (Get-UppercaseToken)))).Category | Should -Be ($script:aaaMissingFormat -f $name)
    }
    It 'must-fire: an Arrange marker with nothing under it' {
        $rows = Get-Aaa (ConvertTo-CsTestLine (Split-Fixture (@'
        // Arrange
        // Act
        var {0} = {1}();
        // Assert
        Assert.True({0});
'@ -f (Get-LowercaseToken), (Get-UppercaseToken))))
        $rows.Disposition | Should -Be $script:removeEmptyArrangeDisposition
    }
    It 'must-fire: a duplicated Assert marker' {
        $rows = Get-Aaa (ConvertTo-CsTestLine (Split-Fixture (@'
        // Act
        var {0} = {1}();
        // Assert
        Assert.True({0});
        // Assert
        Assert.NotNull({0});
'@ -f (Get-LowercaseToken), (Get-UppercaseToken))))
        $rows.Disposition | Should -Be $script:removeDuplicateMarkerDisposition
    }
    It 'must-fire: Assert placed before Act' {
        $rows = Get-Aaa (ConvertTo-CsTestLine (Split-Fixture (@'
        // Assert
        Assert.True({0}());
        // Act
        {1}();
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))))
        $rows.Disposition | Should -Be $script:reorderAaaMarkersDisposition
    }
    It 'must-fire: a wrapped signature whose body has no markers is judged on its own body' {
        $name = Get-UppercaseToken
        $rows = Get-Aaa (Split-Fixture (@'
    [Fact]
    public void {0}(
        int {1})
    {{
        Assert.True({2}({1}));
    }}
'@ -f $name, (Get-LowercaseToken), (Get-UppercaseToken)))
        $rows.Category | Should -Be ($script:aaaMissingFormat -f $name)
    }
    It 'control: two sibling lambdas each carrying an Assert are counted apart' {
        $body = Split-Fixture (@'
        // Act
        var {0} = {1}();
        {2}(() =>
        {{
            // Assert
            Assert.True({0});
        }});
        {2}(() =>
        {{
            // Assert
            Assert.NotNull({0});
        }});
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-UppercaseToken))
        @(Get-Aaa (ConvertTo-CsTestLine $body) | Where-Object Disposition -EQ $script:removeDuplicateMarkerDisposition) | Should -HaveCount 0
    }
    It 'control: markers inside a sample lambda beside an outer Arrange' {
        $body = Split-Fixture (@'
        // Arrange
        var {0} = {1}.{2};
        // Act
        {0}.Sample({3} =>
        {{
            // Arrange
            var {4} = {3};
            // Act
            var {5} = {6}({4});
            // Assert
            Assert.True({5});
        }});
'@ -f (Get-LowercaseToken), (Get-UppercaseToken), (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-UppercaseToken))
        @(Get-Aaa (ConvertTo-CsTestLine $body) | Where-Object Disposition -In $script:removeDuplicateMarkerDisposition, $script:reorderAaaMarkersDisposition) |
            Should -HaveCount 0
    }
}
