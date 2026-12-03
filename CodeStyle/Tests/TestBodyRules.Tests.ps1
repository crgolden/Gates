BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestBodyRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    function Get-BodyRow([int[]]$Rules, [string]$Area, [string]$Extension, [string[]]$Lines) {
        @(Get-TestBodyFinding -Rules $Rules -Area $Area -Extension $Extension -Lines $Lines)
    }
    function Get-CsLogic([string[]]$Lines) { @(Search-TestLogic -area 'test-unit' -lines $Lines) }
    function Get-TsLogic([string[]]$Lines) { @(Search-TsTestLogic -area 'test-unit' -lines $Lines) }
    function Get-PyLogic([string[]]$Lines) { @(Search-PyTestLogic -lines $Lines) }
    function Get-Aaa([string[]]$Lines) { @(Search-TestAaa -area 'test-unit' -lines $Lines) }
    function ConvertTo-CsTestLine([string[]]$Body, [string]$Name = 'Case_Holds') {
        @('    [Fact]', "    public void $Name()", '    {') + $Body + @('    }')
    }
}

Describe 'Search-TestLogic: branching in a C# test body' {
    It 'must-fire: if inside a Fact test body' {
        $rows = Get-CsLogic (ConvertTo-CsTestLine @('        if (exists)', '        {', '        }'))
        $rows.Category | Should -Be 'if-in-Case_Holds'
        $rows.Line | Should -Be 4
    }
    It 'must-fire: if inside a Theory test body' {
        $lines = @('    [Theory]', '    [InlineData(1)]', '    public void Case_Holds(int value)', '    {', '        if (value > 0) { }', '    }')
        (Get-CsLogic $lines).Disposition | Should -Be 'restructure-split-test'
    }
    It 'must-fire: if inside a test whose signature wraps' {
        $lines = @('    [Fact]', '    public void Case_Holds(', '        int value)', '    {', '        if (branchFlag) { }', '    }')
        Get-CsLogic $lines | Should -HaveCount 1
    }
    It 'must-fire: a foreach loop asks for a theory' {
        (Get-CsLogic (ConvertTo-CsTestLine @('        foreach (var item in items) { }'))).Disposition | Should -Be 'restructure-use-theory'
    }
    It 'must-fire: try asks for Assert.Throws' {
        (Get-CsLogic (ConvertTo-CsTestLine @('        try { Run(); }'))).Disposition | Should -Be 'use-assert-throws'
    }
    It 'must-fire: a spaced ternary is reported for triage' {
        (Get-CsLogic (ConvertTo-CsTestLine @('        var label = picked ? left : right;'))).Disposition | Should -Be 'needs-triage'
    }
    It 'control: branching inside a named helper' {
        $lines = @('    private static bool Has(string key)', '    {', '        if (candidate == key.ToString()) { return true; }', '        return false;', '    }')
        Get-CsLogic $lines | Should -HaveCount 0
    }
    It 'control: a test body with no branch' {
        Get-CsLogic (ConvertTo-CsTestLine @('        var value = Run();', '        Assert.Equal(expected, value);')) | Should -HaveCount 0
    }
}

Describe 'Get-TestBodyFinding' {
    It 'must-fire: rule 12 in a C# unit test' {
        (Get-BodyRow -Rules 12 -Area 'test-unit' -Extension '.cs' -Lines (ConvertTo-CsTestLine @('        if (exists) { }'))).Rule | Should -Be @(12)
    }
    It 'control: rule 12 in a C# integration test' {
        Get-BodyRow -Rules 12 -Area 'test-integration' -Extension '.cs' -Lines (ConvertTo-CsTestLine @('        if (exists) { }')) | Should -BeNullOrEmpty
    }
    It 'must-fire: rule 12 reads a generated MemberData source in a C# unit test' {
        $lines = @('    [MemberData(nameof(DrawnRowsSource))]', '    public static TheoryData<string> DrawnRowsSource() => new() { Generated.NewText() };')
        (Get-BodyRow -Rules 12 -Area 'test-unit' -Extension '.cs' -Lines $lines).Category | Should -Be @('generated-theory-data-in-DrawnRowsSource')
    }
    It 'must-fire: rule 12 in a TypeScript unit spec' {
        $lines = @("it('holds', () => {", '  if (flag) { }', '});')
        (Get-BodyRow -Rules 12 -Area 'test-unit' -Extension '.mts' -Lines $lines).Rule | Should -Be @(12)
    }
    It 'must-fire: rule 12 in a Python unit test' {
        $lines = @('def test_holds():', '    if flag:', '        pass')
        (Get-BodyRow -Rules 12 -Area 'test-unit' -Extension '.py' -Lines $lines).Line | Should -Be @(2)
    }
    It 'control: rule 18 alone reads no branch' {
        Get-BodyRow -Rules 18 -Area 'test-unit' -Extension '.cs' -Lines (ConvertTo-CsTestLine @('        if (exists) { }')) | Where-Object Rule -EQ 12 | Should -BeNullOrEmpty
    }
    It 'control: rule 18 in a TypeScript unit spec' {
        Get-BodyRow -Rules 18 -Area 'test-unit' -Extension '.ts' -Lines @("it('holds', () => {", '});') | Should -BeNullOrEmpty
    }
    It 'control: a language neither rule reads' {
        Get-BodyRow -Rules 12, 18 -Area 'test-unit' -Extension '.ps1' -Lines @('if ($flag) { }') | Should -BeNullOrEmpty
    }
}

Describe 'Search-GeneratedTheoryData' {
    It 'must-fire: a block-bodied MemberData source drawing from a generator' {
        $lines = @('    [MemberData(nameof(BlockRowsSource))]', '    public static TheoryData<string> BlockRowsSource()', '    {',
            '        return new() { Generated.NewText() };', '    }')
        (@(Search-GeneratedTheoryData -area 'test-unit' -lines $lines)).Category | Should -Be 'generated-theory-data-in-BlockRowsSource'
    }
    It 'must-fire: a MemberData source drawing from a generator' {
        $lines = @('    [Theory]', '    [MemberData(nameof(MixedRowsSource))]', '    public void Case(string value) { }',
            '    public static TheoryData<string> MixedRowsSource() => new() { Generated.NewText(), "fixed" };')
        (@(Search-GeneratedTheoryData -area 'test-unit' -lines $lines)).Category | Should -Be 'generated-theory-data-in-MixedRowsSource'
    }
    It 'must-fire: a MemberData source reading a generated static field' {
        $lines = @('    private static readonly Guid SharedId = Guid.NewGuid();', '    [MemberData(nameof(GeneratedFieldRowsSource))]',
            '    public static TheoryData<Guid> GeneratedFieldRowsSource => new() { SharedId };')
        @(Search-GeneratedTheoryData -area 'test-unit' -lines $lines) | Should -HaveCount 1
    }
    It 'must-fire: a generated MemberData source asks to split into facts' {
        $lines = @('    [MemberData(nameof(DrawnSource))]', '    public static TheoryData<string> DrawnSource() => new() { Generated.NewText() };')
        (@(Search-GeneratedTheoryData -area 'test-unit' -lines $lines)).Disposition | Should -Be 'split-into-facts'
    }
    It 'control: a MemberData source of static rows only' {
        $lines = @('    [MemberData(nameof(StaticRowsSource))]', '    public static TheoryData<string> StaticRowsSource() => new() { "a", "b" };')
        @(Search-GeneratedTheoryData -area 'test-unit' -lines $lines) | Should -HaveCount 0
    }
    It 'control: a generator-backed method no MemberData names' {
        $lines = @('    public static TheoryData<string> UnnamedGeneratedHelper() => new() { Generated.NewText() };')
        @(Search-GeneratedTheoryData -area 'test-unit' -lines $lines) | Should -HaveCount 0
    }
}

Describe 'Search-TsTestLogic: branching in a TypeScript test' {
    It 'must-fire: if inside a test callback' {
        $rows = Get-TsLogic @("it('picks', () => {", '  if (picked === 5) {', '  }', '});')
        $rows.Category | Should -Be 'if-in-test-at-line-1'
    }
    It 'must-fire: an if in a test callback asks to split the test' {
        (Get-TsLogic @("it('picks', () => {", '  if (picked === 5) {', '  }', '});')).Disposition | Should -Be 'restructure-split-test'
    }
    It 'must-fire: a for loop asks for it.each' {
        (Get-TsLogic @("test('steps', () => {", '  for (const step of [6, 7]) {', '  }', '});')).Disposition | Should -Be 'restructure-use-each'
    }
    It 'must-fire: ?? inside a test' {
        (Get-TsLogic @("it('falls back', () => {", '  const value = picked ?? 8;', '});')).Category | Should -Be 'null-coalesce-in-test-at-line-1'
    }
    It 'must-fire: branching in the callback after a multi-line it.each row' {
        $lines = @('it.each([', '  { width: 11 },', "])('sizes', ({ width }) => {", '  if (width === 11) {', '  }', '});')
        Get-TsLogic $lines | Should -HaveCount 1
    }
    It 'control: branching inside a helper outside any test' {
        Get-TsLogic @('function pick(flag: boolean) {', '  if (flag) {', '    return 1;', '  }', '  return 2;', '}') | Should -HaveCount 0
    }
    It 'control: an it.each table row is no callback' {
        Get-TsLogic @('it.each([', '  { size: 3 },', "])('sizes', ({ size }) => {", '  expect(size).toBeGreaterThan(0);', '});') | Should -HaveCount 0
    }
    It 'control: .map inside a test, as the C# arm ignores LINQ' {
        Get-TsLogic @("it('maps', () => {", '  const values = items.map((value) => value);', '});') | Should -HaveCount 0
    }
    It 'control: a hook inside test.describe is no test' {
        Get-TsLogic @("test.describe('group', () => {", '  test.beforeEach(() => {', '    if (pickBranch(false) === 9) {', '    }', '  });', '});') |
            Should -HaveCount 0
    }
}

Describe 'Search-PyTestLogic: branching in a pytest test' {
    It 'must-fire: if inside a pytest function' {
        $rows = Get-PyLogic @('def test_picks():', '    if picked == 1:', '        pass')
        $rows.Category | Should -Be 'if-in-test_picks'
        $rows.Line | Should -Be 2
    }
    It 'must-fire: an if in a pytest function asks to split the test' {
        (Get-PyLogic @('def test_picks():', '    if picked == 1:', '        pass')).Disposition | Should -Be 'restructure-split-test'
    }
    It 'must-fire: elif and else each report' {
        Get-PyLogic @('def test_picks():', '    if picked == 1:', '        pass', '    elif picked == 3:', '        pass', '    else:', '        pass') |
            Should -HaveCount 3
    }
    It 'must-fire: a loop whose header spans lines' {
        (Get-PyLogic @('def test_spreads():', '    for spread in (', '        1, 2):', '        pass')).Disposition | Should -Be 'restructure-use-parametrize'
    }
    It 'must-fire: try asks for pytest.raises' {
        (Get-PyLogic @('def test_raises():', '    try:', '        run()', '    except ValueError:', '        pass'))[0].Disposition | Should -Be 'use-pytest-raises'
    }
    It 'must-fire: match inside a test' {
        (Get-PyLogic @('def test_matches():', '    match picked:', '        case 1:', '            pass')).Category | Should -Be 'match-in-test_matches'
    }
    It 'must-fire: a conditional expression is reported for triage' {
        (Get-PyLogic @('def test_labels():', '    label = 1 if picked else 2')).Disposition | Should -Be 'needs-triage'
    }
    It 'control: a comprehension' {
        Get-PyLogic @('def test_doubles():', '    doubled = [step * 2 for step in [1, 2]]') | Should -HaveCount 0
    }
    It 'control: the for and if clauses of a multi-line generator' {
        Get-PyLogic @('def test_any():', '    found = any(', '        step', '        for step in doubled', '        if step', '    )') | Should -HaveCount 0
    }
    It 'control: branching inside a helper' {
        Get-PyLogic @('def pick(flag):', '    if flag:', '        return 1') | Should -HaveCount 0
    }
    It 'control: pytest.raises' {
        Get-PyLogic @('def test_raises():', '    with pytest.raises(ValueError):', '        run()') | Should -HaveCount 0
    }
    It 'control: a docstring that mentions if and for' {
        Get-PyLogic @('def test_documented():', '    """', '    A docstring that mentions if and for.', '    """', '    run()') | Should -HaveCount 0
    }
}

Describe 'Search-TestAaa: Arrange, Act and Assert markers' {
    It 'control: a test carrying all three markers' {
        Get-Aaa (ConvertTo-CsTestLine @('        // Arrange', '        var value = 1;', '        // Act', '        var result = Run(value);', '        // Assert', '        Assert.Equal(1, result);')) |
            Should -HaveCount 0
    }
    It 'must-fire: a body with no Act marker' {
        (Get-Aaa (ConvertTo-CsTestLine @('        Assert.Equal(1, Run());'))).Disposition | Should -Be 'add-aaa-markers'
    }
    It 'must-fire: a combined Act & Assert marker' {
        (Get-Aaa (ConvertTo-CsTestLine @('        // Act & Assert', '        Assert.Equal(1, Run());'))).Disposition | Should -Be 'split-act-from-assert'
    }
    It 'must-fire: an expression-bodied test has no body to divide' {
        (Get-Aaa @('    [Fact]', '    public void ExpressionBodiedTest() => Assert.True(Run());')).Category | Should -Be 'aaa-missing-in-ExpressionBodiedTest'
    }
    It 'must-fire: an Arrange marker with nothing under it' {
        $rows = Get-Aaa (ConvertTo-CsTestLine @('        // Arrange', '        // Act', '        var result = Run();', '        // Assert', '        Assert.True(result);'))
        $rows.Disposition | Should -Be 'remove-empty-arrange'
    }
    It 'must-fire: a duplicated Assert marker' {
        $rows = Get-Aaa (ConvertTo-CsTestLine @('        // Act', '        var result = Run();', '        // Assert', '        Assert.True(result);', '        // Assert', '        Assert.NotNull(result);'))
        $rows.Disposition | Should -Be 'remove-duplicate-marker'
    }
    It 'must-fire: Assert placed before Act' {
        $rows = Get-Aaa (ConvertTo-CsTestLine @('        // Assert', '        Assert.True(Ready());', '        // Act', '        Run();'))
        $rows.Disposition | Should -Be 'reorder-aaa-markers'
    }
    It 'must-fire: a wrapped signature whose body has no markers is judged on its own body' {
        $rows = Get-Aaa @('    [Fact]', '    public void Wrapped_IsReported(', '        int value)', '    {', '        Assert.True(Run(value));', '    }')
        $rows.Category | Should -Be 'aaa-missing-in-Wrapped_IsReported'
    }
    It 'control: two sibling lambdas each carrying an Assert are counted apart' {
        $body = @('        // Act', '        var result = Run();', '        Check(() =>', '        {', '            // Assert', '            Assert.True(result);', '        });',
            '        Check(() =>', '        {', '            // Assert', '            Assert.NotNull(result);', '        });')
        @(Get-Aaa (ConvertTo-CsTestLine $body) | Where-Object Disposition -EQ 'remove-duplicate-marker') | Should -HaveCount 0
    }
    It 'control: markers inside a sample lambda beside an outer Arrange' {
        $body = @('        // Arrange', '        var gen = Gen.Int;', '        // Act', '        gen.Sample(value =>', '        {', '            // Arrange',
            '            var input = value;', '            // Act', '            var result = Run(input);', '            // Assert', '            Assert.True(result);', '        });')
        @(Get-Aaa (ConvertTo-CsTestLine $body) | Where-Object Disposition -In 'remove-duplicate-marker', 'reorder-aaa-markers') | Should -HaveCount 0
    }
}
