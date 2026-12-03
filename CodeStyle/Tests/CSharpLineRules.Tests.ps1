BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CSharpLineRules.ps1')
    $script:allRules = @(1, 3, 4, 5, 8, 9, 13)
    function Get-CsRule([string]$Raw, [int]$Rule, [string]$Area = 'prod') {
        @(Get-CSharpLineFinding -Raw $Raw -Area $Area -Rules $script:allRules | Where-Object Rule -EQ $Rule)
    }
}

Describe 'Get-CSharpLineFinding: rule 1, an empty string produced' {
    It 'must-fire: ?? string.Empty' {
        (Get-CsRule '    public string Coalesced(string? input) => input ?? string.Empty;' 1).Category | Should -Be 'null-coalesce-to-empty'
    }
    It 'must-fire: an empty string passed as a value to a factory' {
        (Get-CsRule '    public NeedStub DefaultNeed() => NeedStub.EveryProvider(string.Empty);' 1).Category | Should -Be 'empty-string-argument'
    }
    It 'must-fire: an empty string assigned in a one-line object initializer in a test' {
        (Get-CsRule '    private static Holder BlankInOneLineInitializer() => new Holder { Label = string.Empty };' 1 -Area 'test-unit').Disposition | Should -Be 'use-null'
    }
    It 'must-fire: an empty string added to a list' {
        Get-CsRule '    public void AddPlaceholderRole(List<string> roleRows) => roleRows.Add(string.Empty);' 1 | Should -HaveCount 1
    }
    It 'control: an empty string as the Replace separator' {
        Get-CsRule '    public string WithoutSpaces(string spaced) => spaced.Replace(" ", string.Empty, StringComparison.Ordinal);' 1 | Should -HaveCount 0
    }
    It 'control: an empty string as the Join separator' {
        Get-CsRule '    public string GluedParts(string[] partsToGlue) => string.Join(string.Empty, partsToGlue);' 1 | Should -HaveCount 0
    }
    It 'control: the empty model-level key of AddModelError' {
        Get-CsRule '        modelState.AddModelError(string.Empty, failureText);' 1 | Should -HaveCount 0
    }
    It 'must-fire: an empty message passed to AddModelError' {
        Get-CsRule '        modelState.AddModelError(propertyName, string.Empty);' 1 | Should -HaveCount 1
    }
    It 'control: a parenthesis inside a non-empty literal' {
        Get-CsRule '    public string Bracketed(string bracketValue) => Wrap("(x)", bracketValue);' 1 | Should -HaveCount 0
    }
    It 'control: an empty string argument outside production code' {
        Get-CsRule -Raw '        Verifier.Verify(string.Empty);' -Rule 1 -Area 'test-unit' | Should -HaveCount 0
    }
    It 'must-fire: return string.Empty;' {
        (Get-CsRule '        return string.Empty;' 1).Category | Should -Be 'returns-empty-string'
    }
    It 'must-fire: an expression-bodied => string.Empty' {
        (Get-CsRule '    public string Blank() => string.Empty;' 1).Category | Should -Be 'returns-empty-string'
    }
    It 'must-fire: return "";' {
        Get-CsRule '        return "";' 1 | Should -HaveCount 1
    }
    It 'must-fire: a bare Empty assignment via using static' {
        (Get-CsRule '    public string BareEmptyAssigned { get; set; } = Empty;' 1).Category | Should -Be 'assigned-empty-string'
    }
    It 'must-fire: a bare Empty return' {
        Get-CsRule '        return Empty;' 1 | Should -HaveCount 1
    }
    It 'must-fire: a bare Empty coalesce' {
        Get-CsRule '    public string BareEmptyCoalesced(string? input) => input ?? Empty;' 1 | Should -HaveCount 1
    }
    It 'control: an empty string array from Array.Empty' {
        Get-CsRule '    public string[] NotAnEmptyString() => Array.Empty<string>();' 1 | Should -HaveCount 0
    }
    It 'control: the empty ImmutableArray of int' {
        Get-CsRule '    public ImmutableArray<int> AlsoNotAnEmptyString() => ImmutableArray<int>.Empty;' 1 | Should -HaveCount 0
    }
    It 'control: a member merely starting with Empty' {
        Get-CsRule '    public string EmptyLabelIsNotTheKeyword() => EmptyLabel;' 1 | Should -HaveCount 0
    }
}

Describe 'Get-CSharpLineFinding: rules 3, 4 and 5' {
    It 'must-fire: a DateTime property' {
        (Get-CsRule '    public DateTime CreatedAt { get; set; }' 3).Category | Should -Be 'datetime-declaration'
    }
    It 'must-fire: DateTime.UtcNow' {
        (Get-CsRule '    public void Stamp() => Console.WriteLine(DateTime.UtcNow);' 3).Category | Should -Be 'datetime-now'
    }
    It 'control: a DateTimeOffset declaration' {
        Get-CsRule '    public DateTimeOffset Released { get; init; }' 3 | Should -HaveCount 0
    }
    It 'must-fire: a nullable List of string' {
        (Get-CsRule '    public List<string>? Tags { get; set; }' 4).Category | Should -Be 'nullable-generic-collection'
    }
    It 'must-fire: a nullable array' {
        (Get-CsRule '    public string[]? Aliases { get; set; }' 4).Category | Should -Be 'nullable-array'
    }
    It 'must-fire: a nullable byte array' {
        Get-CsRule '    public byte[]? EncryptedKey { get; set; }' 4 | Should -HaveCount 1
    }
    It 'must-fire: string.IsNullOrEmpty' {
        (Get-CsRule '    public bool WeakCheck(string? value) => string.IsNullOrEmpty(value);' 5).Disposition | Should -Be 'use-isnullorwhitespace'
    }
    It 'control: the RedisValue.IsNullOrEmpty property' {
        Get-CsRule '    public bool RedisStyleCheck(RedisValueStub cached) => cached.IsNullOrEmpty;' 5 | Should -HaveCount 0
    }
    It 'must-fire: the line past a // inside a string literal is still read' {
        Get-CsRule '    public bool CommentStripperRegression(string url) => url.StartsWith("http://", StringComparison.Ordinal) && string.IsNullOrEmpty(url);' 5 |
            Should -HaveCount 1
    }
}

Describe 'Get-CSharpLineFinding: rule 8, string comparisons' {
    It 'must-fire: == against a literal' {
        (Get-CsRule '    public bool LiteralEquality(string kind) => kind == "denomination";' 8).Disposition | Should -Be 'use-string-equals-ordinal'
    }
    It 'control: == inside an interpolated string' {
        Get-CsRule '    public string Banner(string name) => $"=== {name} ===";' 8 | Should -HaveCount 0
    }
    It 'control: a base64 literal ending in ==' {
        Get-CsRule '    public const string Base64Vector = "QUJDRA==";' 8 | Should -HaveCount 0
    }
    It 'must-fire: StartsWith(string) with no comparison' {
        (Get-CsRule '    public bool BearerPrefix(string header) => header.StartsWith("Bearer ");' 8).Disposition | Should -Be 'use-ordinal'
    }
    It 'must-fire: CompareTo, which has no overload to add' {
        (Get-CsRule '    public int Ranked(string a, string b) => a.CompareTo(b);' 8).Disposition | Should -Be 'use-string-compare-ordinal'
    }
    It 'must-fire: ToLower() case-folding' {
        (Get-CsRule '    public string Folded(string value) => value.ToLower();' 8).Disposition | Should -Be 'use-ordinalignorecase'
    }
    It 'must-fire: two-arg string.Equals' {
        (Get-CsRule '    public bool SameClaim(string a, string b) => string.Equals(a, b);' 8).Disposition | Should -Be 'state-ordinal'
    }
    It 'must-fire: string.Contains(string) with no comparison' {
        (Get-CsRule '    public bool HasScheme(string url) => url.Contains("://");' 8).Disposition | Should -Be 'state-ordinal'
    }
    It 'control: DbParameterCollection.Contains' {
        Get-CsRule '    public bool ParameterBound(DbParameterCollection parameters) => parameters.Contains("@Slug");' 8 | Should -HaveCount 0
    }
    It 'control: Assert.Contains membership' {
        Get-CsRule '    public void CollectionMembership(IEnumerable<string> names) => Assert.Contains("openid", names);' 8 | Should -HaveCount 0
    }
    It 'must-fire: ordering without a comparer is reported for triage' {
        (Get-CsRule '    public IEnumerable<string> SortedLoosely(IEnumerable<string> names) => names.OrderBy(n => n);' 8).Disposition | Should -Be 'needs-triage'
    }
    It 'must-fire: a bare call beside a compliant one' {
        (Get-CsRule '    public bool MixedCompliance(string header, string a, string b) => header.StartsWith("Bearer ") && string.Equals(a, b, StringComparison.Ordinal);' 8).Disposition |
            Should -Be 'use-ordinal'
    }
    It 'control: the char overload StartsWith(char)' {
        Get-CsRule "    public bool BracePrefix(string body) => body.StartsWith('{');" 8 | Should -HaveCount 0
    }
    It 'control: a call that states StringComparison' {
        Get-CsRule '    public bool SchemeCheck(string url) => url.StartsWith("http://", StringComparison.OrdinalIgnoreCase);' 8 | Should -HaveCount 0
    }
    It 'control: string.Equals with StringComparison' {
        Get-CsRule '    public bool ExplicitEquals(string a, string b) => string.Equals(a, b, StringComparison.Ordinal);' 8 | Should -HaveCount 0
    }
    It 'control: OrderBy with a StringComparer' {
        Get-CsRule '    public IEnumerable<string> SortedExplicitly(IEnumerable<string> names) => names.OrderBy(n => n, StringComparer.Ordinal);' 8 | Should -HaveCount 0
    }
    It 'must-fire: a wrapped string.Equals read with its continuation stating no comparison' {
        Get-CSharpLineFinding -Raw '    public bool WrappedWithoutComparison(string a, string b) => string.Equals(' -Area 'prod' -Rules @(8) -Continuation "        a,`n        b);" |
            Should -HaveCount 1
    }
    It 'control: a wrapped string.Equals whose continuation states the comparison' {
        @(Get-CSharpLineFinding -Raw '    public bool WrappedOrdinal(string a, string b) => string.Equals(' -Area 'prod' -Rules @(8) -Continuation "        a,`n        b,`n        StringComparison.Ordinal);") |
            Should -HaveCount 0
    }
    It 'must-fire: a wrapped ToDictionary whose continuation supplies no comparer' {
        $raw = '    public Dictionary<string, int> KeyedWithoutComparer(IEnumerable<string> names) => names.ToDictionary('
        @(Get-CSharpLineFinding -Raw $raw -Area 'prod' -Rules @(8) -Continuation "        name => name,`n        name => name.Length);").Disposition | Should -Be @('needs-triage')
    }
    It 'control: a wrapped ToDictionary whose continuation supplies an EqualityComparer' {
        $raw = '    public Dictionary<string, int> KeyedWithEqualityComparer(IEnumerable<string> names) => names.ToDictionary('
        @(Get-CSharpLineFinding -Raw $raw -Area 'prod' -Rules @(8) -Continuation "        name => name,`n        name => name.Length,`n        EqualityComparer<string>.Default);") |
            Should -HaveCount 0
    }
    It 'control: an OrderBy supplying the int Comparer' {
        Get-CsRule '    public IEnumerable<RuleStub> RankedWithIntComparer(IEnumerable<RuleStub> rules) => rules.OrderBy(rule => rule.Rank, Comparer<int>.Default);' 8 |
            Should -HaveCount 0
    }
    It 'must-fire: an OrderBy supplying the string Comparer' {
        Get-CsRule '    public IEnumerable<RuleStub> RankedWithStringComparer(IEnumerable<RuleStub> rules) => rules.OrderBy(rule => rule.Label, Comparer<string>.Default);' 8 |
            Should -HaveCount 1
    }
    It 'must-fire: an OrderBy supplying the System.String Comparer' {
        Get-CsRule '    public IEnumerable<RuleStub> RankedWithQualifiedStringComparer(IEnumerable<RuleStub> rules) => rules.OrderBy(rule => rule.Label, Comparer<System.String>.Default);' 8 |
            Should -HaveCount 1
    }
    It 'control: a literal comparison inside an EF predicate' {
        Get-CsRule '        await db.Resources.AnyAsync(r => r.Name == "openid");' 8 | Should -HaveCount 0
    }
    It 'control: ordering over a DbContext queryable' {
        Get-CsRule '        await _context.Clients.OrderBy(c => c.ClientId).ToListAsync();' 8 | Should -HaveCount 0
    }
    It 'control: ordering on a continuation line read with its DbContext statement' {
        @(Get-CSharpLineFinding -Raw '            .OrderByDescending(c => c.Created)' -Area 'prod' -Rules @(8) -Continuation '' -MandatedLoggerParameters $null -StatementPrefix '        await _context.Clients') | Should -HaveCount 0
    }
    It 'control: ordering over an Identity manager queryable' {
        Get-CsRule '        _userManager.Users.OrderBy(u => u.UserName);' 8 | Should -HaveCount 0
    }
    It 'control: ordering over a key named for a non-string type' {
        Get-CsRule '        clients.OrderByDescending(c => c.CreatedAt).ThenBy(c => c.MsrpPrice);' 8 | Should -HaveCount 0
    }
    It 'control: a no-argument OrderBy on a fluent options builder' {
        Get-CsRule '        oDataOptions.Select().Filter().OrderBy();' 8 | Should -HaveCount 0
    }
    It 'must-fire: a bare Distinct is reported for triage' {
        Get-CsRule -Raw '        var unique = Seed().Distinct();' -Rule 8 -Area 'test-unit' | Should -HaveCount 1
    }
    It 'control: Distinct with a comparer argument' {
        Get-CsRule -Raw '        var unique = Seed().Distinct(EqualityComparer<string>.Default);' -Rule 8 -Area 'test-unit' | Should -HaveCount 0
    }
}

Describe 'Get-CSharpLineFinding: rule 9, the null-forgiving bang' {
    It 'must-fire: maybe!.Trim()' {
        (Get-CsRule '    public string NullForgiving(string? maybe) => maybe!.Trim();' 9).Disposition | Should -Be 'narrow-the-type'
    }
    It 'control: a != b' {
        Get-CsRule '    public bool NotEqualIsNotNullForgiving(int a, int b) => a != b;' 9 | Should -HaveCount 0
    }
    It 'must-fire: a bang on a call result' {
        Get-CsRule '    public string CallResultNullForgiving(IDictionary<string, string> map) => map.GetValueOrDefault("key")!.Trim();' 9 | Should -HaveCount 1
    }
    It 'must-fire: a bang on an index result' {
        Get-CsRule '    public string IndexResultNullForgiving(string?[] items) => items[0]!.Trim();' 9 | Should -HaveCount 1
    }
    It 'control: != between two call results' {
        Get-CsRule '    public bool NotEqualOnCallResult(string a, string b) => a.GetHashCode() != b.GetHashCode();' 9 | Should -HaveCount 0
    }
}

Describe 'Get-CSharpLineFinding: rule 13, ad-hoc logging' {
    It 'must-fire: Console.WriteLine' {
        (Get-CsRule '    public void Narrate() => Console.WriteLine("starting up");' 13).Disposition | Should -Be 'remove-console-write'
    }
    It 'must-fire: an ordinary ILoggerFactory dependency' {
        (Get-CsRule '    public void OrdinaryLoggerFactoryDependency(ILoggerFactory loggerFactory)' 13).Category | Should -Be 'iloggerfactory'
    }
    It 'control: RemoveAll of ILoggerFactory' {
        Get-CsRule '        services.RemoveAll<ILoggerFactory>();' 13 | Should -HaveCount 0
    }
    It 'control: a logger parameter the base constructor demands' {
        $mandated = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
        [void]$mandated.Add('logger')
        @(Get-CSharpLineFinding -Raw '        ILoggerFactory logger,' -Area 'prod' -Rules @(13) -Continuation '' -MandatedLoggerParameters $mandated) | Should -HaveCount 0
    }
    It 'must-fire: a log call naming an exception goes to the span' {
        (Get-CsRule '        _logger.LogError(ex, "failed");' 13).Disposition | Should -Be 'record-on-activity'
    }
}

Describe 'Get-BasePassThroughLoggerParameterSet' {
    It 'control: a generic logger parameter the base constructor demands' {
        $mandated = New-Object 'System.Collections.Generic.HashSet[string]' ([StringComparer]::Ordinal)
        [void]$mandated.Add('logger')
        @(Get-CSharpLineFinding -Raw '        ILogger<Processor> logger,' -Area 'prod' -Rules @(13) -Continuation '' -MandatedLoggerParameters $mandated) | Should -HaveCount 0
    }
    It 'must-find: a logger handed straight to base(...)' {
        $text = "public Handler(ILoggerFactory logger, UrlEncoder encoder)`n    : base(options, logger, encoder)`n{`n}"
        [string[]](Get-BasePassThroughLoggerParameterSet -text $text) | Should -Be @('logger')
    }
    It 'must-find: a logger handed to a primary constructor base initializer' {
        $text = 'public sealed class Handler(ILoggerFactory logger) : AuthenticationHandler<Options>(logger)'
        [string[]](Get-BasePassThroughLoggerParameterSet -text $text) | Should -Be @('logger')
    }
    It 'control: a one-name set matches the name, never a substring of it' {
        $text = 'public sealed class Handler(ILoggerFactory logger) : AuthenticationHandler<Options>(logger)'
        (Get-BasePassThroughLoggerParameterSet -text $text).Contains('log') | Should -BeFalse
    }
    It 'control: a base-constructor logger the class keeps' {
        $text = "public Handler(ILoggerFactory logger)`n    : base(logger)`n{`n    _factory = logger;`n}"
        (Get-BasePassThroughLoggerParameterSet -text $text).Count | Should -Be 0
    }
    It 'control: a logger the base never receives' {
        $text = "public Handler(ILoggerFactory logger, UrlEncoder encoder)`n    : base(encoder)`n{`n}"
        (Get-BasePassThroughLoggerParameterSet -text $text).Count | Should -Be 0
    }
}
