BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CSharpLineRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-CsRule([string]$Raw, [int]$Rule, [string]$Area = $script:scanProductionArea) {
        @(Get-CSharpLineFinding -Raw $Raw -Area $Area -Rules $script:cSharpLineRules | Where-Object Rule -EQ $Rule)
    }

    function Get-UnsuffixedMember {
        "$(Get-UppercaseToken)$(Get-GeneratedNumber)"
    }

    function Get-MandatedLogger([string]$Name) {
        $mandated = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
        [void]$mandated.Add($Name)
        , $mandated
    }
}

Describe 'Get-CSharpLineFinding: rule 1, an empty string produced' {
    It 'must-fire: ?? string.Empty' {
        (Get-CsRule (@'
    public string {0}(string? {1}) => {1} ?? string.Empty;
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:emptyStringRule).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: an empty string passed as a value to a factory' {
        (Get-CsRule (@'
    public {0} {1}() => {0}.{2}(string.Empty);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-UppercaseToken)) $script:emptyStringRule).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an empty string assigned in a one-line object initializer in a test' {
        (Get-CsRule (@'
    private static {0} {1}() => new {0} {{ {2} = string.Empty }};
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-UppercaseToken)) $script:emptyStringRule -Area $script:scanUnitArea).Disposition | Should -Be $script:useNullDisposition
    }
    It 'must-fire: an empty string added to a list' {
        Get-CsRule (@'
    public void {0}(List<string> {1}) => {1}.Add(string.Empty);
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:emptyStringRule | Should -HaveCount 1
    }
    It 'control: an empty string as the Replace separator' {
        Get-CsRule (@'
    public string {0}(string {1}) => {1}.Replace(" ", string.Empty, StringComparison.Ordinal);
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: an empty string as the Join separator' {
        Get-CsRule (@'
    public string {0}(string[] {1}) => string.Join(string.Empty, {1});
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: the empty model-level key of AddModelError' {
        Get-CsRule (@'
        {0}.AddModelError(string.Empty, {1});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken)) $script:emptyStringRule | Should -HaveCount 0
    }
    It 'must-fire: an empty message passed to AddModelError' {
        Get-CsRule (@'
        {0}.AddModelError({1}, string.Empty);
'@ -f (Get-LowercaseToken), (Get-LowercaseToken)) $script:emptyStringRule | Should -HaveCount 1
    }
    It 'control: a parenthesis inside a non-empty literal' {
        Get-CsRule (@'
    public string {0}(string {1}) => {2}("({3})", {1});
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken)) $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: an empty string argument outside production code' {
        Get-CsRule -Raw (@'
        {0}.{1}(string.Empty);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken)) -Rule $script:emptyStringRule -Area $script:scanUnitArea | Should -HaveCount 0
    }
    It 'must-fire: return string.Empty;' {
        (Get-CsRule (@'
        return string.Empty;
'@) $script:emptyStringRule).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: an expression-bodied => string.Empty' {
        (Get-CsRule (@'
    public string {0}() => string.Empty;
'@ -f (Get-UppercaseToken)) $script:emptyStringRule).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: return "";' {
        Get-CsRule (@'
        return "";
'@) $script:emptyStringRule | Should -HaveCount 1
    }
    It 'must-fire: a bare Empty assignment via using static' {
        (Get-CsRule (@'
    public string {0} {{ get; set; }} = Empty;
'@ -f (Get-UppercaseToken)) $script:emptyStringRule).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: a bare Empty return' {
        Get-CsRule (@'
        return Empty;
'@) $script:emptyStringRule | Should -HaveCount 1
    }
    It 'must-fire: a bare Empty coalesce' {
        Get-CsRule (@'
    public string {0}(string? {1}) => {1} ?? Empty;
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:emptyStringRule | Should -HaveCount 1
    }
    It 'control: an empty string array from Array.Empty' {
        Get-CsRule (@'
    public string[] {0}() => Array.Empty<string>();
'@ -f (Get-UppercaseToken)) $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: the empty ImmutableArray of int' {
        Get-CsRule (@'
    public ImmutableArray<int> {0}() => ImmutableArray<int>.Empty;
'@ -f (Get-UppercaseToken)) $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: a member merely starting with Empty' {
        Get-CsRule (@'
    public string {0}() => Empty{1};
'@ -f (Get-UppercaseToken), (Get-UppercaseToken)) $script:emptyStringRule | Should -HaveCount 0
    }
}

Describe 'Get-CSharpLineFinding: rules 3, 4 and 5' {
    It 'must-fire: a DateTime property' {
        (Get-CsRule (@'
    public DateTime {0} {{ get; set; }}
'@ -f (Get-UppercaseToken)) $script:dateTimeRule).Category | Should -Be $script:dateTimeDeclarationCategory
    }
    It 'must-fire: DateTime.UtcNow' {
        (Get-CsRule (@'
    public void {0}() => Console.WriteLine(DateTime.UtcNow);
'@ -f (Get-UppercaseToken)) $script:dateTimeRule).Category | Should -Be $script:dateTimeNowCategory
    }
    It 'control: a DateTimeOffset declaration' {
        Get-CsRule (@'
    public DateTimeOffset {0} {{ get; init; }}
'@ -f (Get-UppercaseToken)) $script:dateTimeRule | Should -HaveCount 0
    }
    It 'must-fire: a nullable List of string' {
        (Get-CsRule (@'
    public List<string>? {0} {{ get; set; }}
'@ -f (Get-UppercaseToken)) $script:nullableCollectionRule).Category | Should -Be $script:nullableGenericCollectionCategory
    }
    It 'must-fire: a nullable array' {
        (Get-CsRule (@'
    public string[]? {0} {{ get; set; }}
'@ -f (Get-UppercaseToken)) $script:nullableCollectionRule).Category | Should -Be $script:nullableArrayCategory
    }
    It 'must-fire: a nullable byte array' {
        Get-CsRule (@'
    public byte[]? {0} {{ get; set; }}
'@ -f (Get-UppercaseToken)) $script:nullableCollectionRule | Should -HaveCount 1
    }
    It 'must-fire: string.IsNullOrEmpty' {
        (Get-CsRule (@'
    public bool {0}(string? {1}) => string.IsNullOrEmpty({1});
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:isNullOrEmptyRule).Disposition | Should -Be $script:useIsNullOrWhiteSpaceDisposition
    }
    It 'control: the RedisValue.IsNullOrEmpty property' {
        Get-CsRule (@'
    public bool {0}({1} {2}) => {2}.IsNullOrEmpty;
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-LowercaseToken)) $script:isNullOrEmptyRule | Should -HaveCount 0
    }
    It 'must-fire: the line past a // inside a string literal is still read' {
        Get-CsRule (@'
    public bool {0}(string {1}) => {1}.StartsWith("{2}", StringComparison.Ordinal) && string.IsNullOrEmpty({1});
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), "$([Uri]::UriSchemeHttp)$([Uri]::SchemeDelimiter)") $script:isNullOrEmptyRule |
            Should -HaveCount 1
    }
}

Describe 'Get-CSharpLineFinding: rule 8, string comparisons' {
    It 'must-fire: == against a literal' {
        (Get-CsRule (@'
    public bool {0}(string {1}) => {1} == "{2}";
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule).Disposition | Should -Be $script:useStringEqualsOrdinalDisposition
    }
    It 'control: == inside an interpolated string' {
        Get-CsRule (@'
    public string {0}(string {1}) => $"=== {{{1}}} ===";
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: a base64 literal ending in ==' {
        Get-CsRule (@'
    public const string {0} = "{1}";
'@ -f (Get-UppercaseToken), [Convert]::ToBase64String([Text.Encoding]::ASCII.GetBytes((Get-LowercaseToken -Length 1)))) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'must-fire: StartsWith(string) with no comparison' {
        (Get-CsRule (@'
    public bool {0}() => {1}().StartsWith("{2} ");
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-UppercaseToken)) $script:stringComparisonRule).Disposition | Should -Be $script:useOrdinalDisposition
    }
    It 'must-fire: CompareTo, which has no overload to add' {
        (Get-CsRule (@'
    public int {0}(string {1}) => {2}().CompareTo({1});
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-UppercaseToken)) $script:stringComparisonRule).Disposition | Should -Be $script:useStringCompareOrdinalDisposition
    }
    It 'must-fire: ToLower() case-folding' {
        (Get-CsRule (@'
    public string {0}() => {1}().ToLower();
'@ -f (Get-UppercaseToken), (Get-UppercaseToken)) $script:stringComparisonRule).Disposition | Should -Be $script:useOrdinalIgnoreCaseDisposition
    }
    It 'must-fire: two-arg string.Equals' {
        (Get-CsRule (@'
    public bool {0}(string {1}, string {2}) => string.Equals({1}, {2});
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule).Disposition | Should -Be $script:stateOrdinalDisposition
    }
    It 'must-fire: string.Contains(string) with no comparison' {
        (Get-CsRule (@'
    public bool {0}() => {1}().Contains("{2}");
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), [Uri]::SchemeDelimiter) $script:stringComparisonRule).Disposition | Should -Be $script:stateOrdinalDisposition
    }
    It 'control: DbParameterCollection.Contains' {
        Get-CsRule (@'
    public bool {0}(DbParameterCollection parameters) => parameters.Contains("@{1}");
'@ -f (Get-UppercaseToken), (Get-UppercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: Assert.Contains membership' {
        Get-CsRule (@'
    public void {0}(IEnumerable<string> {1}) => Assert.Contains("{2}", {1});
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'must-fire: ordering without a comparer is reported for triage' {
        (Get-CsRule (@'
    public IEnumerable<string> {0}() => {1}().OrderBy({2} => {2});
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule).Disposition | Should -Be $script:needsTriageDisposition
    }
    It 'must-fire: a bare call beside a compliant one' {
        (Get-CsRule (@'
    public bool {0}(string {1}, string {2}) => {3}().StartsWith("{4} ") && string.Equals({1}, {2}, StringComparison.Ordinal);
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-UppercaseToken), (Get-UppercaseToken)) $script:stringComparisonRule).Disposition |
            Should -Be $script:useOrdinalDisposition
    }
    It 'control: the char overload StartsWith(char)' {
        Get-CsRule (@'
    public bool {0}(string {1}) => {1}.StartsWith('{{');
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: a call that states StringComparison' {
        Get-CsRule (@'
    public bool {0}(string {1}) => {1}.StartsWith("{2}", StringComparison.OrdinalIgnoreCase);
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), "$([Uri]::UriSchemeHttp)$([Uri]::SchemeDelimiter)") $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: string.Equals with StringComparison' {
        Get-CsRule (@'
    public bool {0}(string {1}, string {2}) => string.Equals({1}, {2}, StringComparison.Ordinal);
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: OrderBy with a StringComparer' {
        Get-CsRule (@'
    public IEnumerable<string> {0}(IEnumerable<string> {1}) => {1}.OrderBy({2} => {2}, StringComparer.Ordinal);
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'must-fire: a wrapped string.Equals read with its continuation stating no comparison' {
        $first = Get-LowercaseToken
        $second = Get-LowercaseToken
        $raw = (@'
    public bool {0}(string {1}, string {2}) => string.Equals(
'@ -f (Get-UppercaseToken), $first, $second)
        $continuation = (@'
        {0},
        {1});
'@ -f $first, $second)
        Get-CSharpLineFinding -Raw $raw -Area $script:scanProductionArea -Rules @($script:stringComparisonRule) -Continuation $continuation | Should -HaveCount 1
    }
    It 'control: a wrapped string.Equals whose continuation states the comparison' {
        $first = Get-LowercaseToken
        $second = Get-LowercaseToken
        $raw = (@'
    public bool {0}(string {1}, string {2}) => string.Equals(
'@ -f (Get-UppercaseToken), $first, $second)
        $continuation = (@'
        {0},
        {1},
        StringComparison.Ordinal);
'@ -f $first, $second)
        @(Get-CSharpLineFinding -Raw $raw -Area $script:scanProductionArea -Rules @($script:stringComparisonRule) -Continuation $continuation) | Should -HaveCount 0
    }
    It 'must-fire: a wrapped ToDictionary whose continuation supplies no comparer' {
        $raw = (@'
    public Dictionary<string, int> {0}() => {1}().ToDictionary(
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))
        $continuation = (@'
        {0} => {0},
        {0} => {0}.Length);
'@ -f (Get-LowercaseToken))
        @(Get-CSharpLineFinding -Raw $raw -Area $script:scanProductionArea -Rules @($script:stringComparisonRule) -Continuation $continuation).Disposition | Should -Be @($script:needsTriageDisposition)
    }
    It 'control: a wrapped ToDictionary whose continuation supplies an EqualityComparer' {
        $raw = (@'
    public Dictionary<string, int> {0}() => {1}().ToDictionary(
'@ -f (Get-UppercaseToken), (Get-UppercaseToken))
        $continuation = (@'
        {0} => {0},
        {0} => {0}.Length,
        EqualityComparer<string>.Default);
'@ -f (Get-LowercaseToken))
        @(Get-CSharpLineFinding -Raw $raw -Area $script:scanProductionArea -Rules @($script:stringComparisonRule) -Continuation $continuation) | Should -HaveCount 0
    }
    It 'control: an OrderBy supplying the int Comparer' {
        Get-CsRule (@'
    public IEnumerable<{0}> {1}() => {2}().OrderBy(_ => _.{3}, Comparer<int>.Default);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-UppercaseToken), (Get-UnsuffixedMember)) $script:stringComparisonRule |
            Should -HaveCount 0
    }
    It 'must-fire: an OrderBy supplying the string Comparer' {
        Get-CsRule (@'
    public IEnumerable<{0}> {1}() => {2}().OrderBy(_ => _.{3}, Comparer<string>.Default);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-UppercaseToken), (Get-UnsuffixedMember)) $script:stringComparisonRule |
            Should -HaveCount 1
    }
    It 'must-fire: an OrderBy supplying the System.String Comparer' {
        Get-CsRule (@'
    public IEnumerable<{0}> {1}() => {2}().OrderBy(_ => _.{3}, Comparer<System.String>.Default);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-UppercaseToken), (Get-UnsuffixedMember)) $script:stringComparisonRule |
            Should -HaveCount 1
    }
    It 'control: a literal comparison inside an EF predicate' {
        Get-CsRule (@'
        await db.{0}.AnyAsync({1} => {1}.{2} == "{3}");
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-UppercaseToken), (Get-LowercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: ordering over a DbContext queryable' {
        Get-CsRule (@'
        await _context.{0}.OrderBy({1} => {1}.{2}).ToListAsync();
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-UnsuffixedMember)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: ordering on a continuation line read with its DbContext statement' {
        $raw = (@'
            .OrderByDescending({0} => {0}.{1})
'@ -f (Get-LowercaseToken), (Get-UnsuffixedMember))
        $prefix = (@'
        await _context.{0}
'@ -f (Get-UppercaseToken))
        @(Get-CSharpLineFinding -Raw $raw -Area $script:scanProductionArea -Rules @($script:stringComparisonRule) -StatementPrefix $prefix) | Should -HaveCount 0
    }
    It 'control: ordering over an Identity manager queryable' {
        Get-CsRule (@'
        _{0}UserManager.Users.OrderBy({1} => {1}.{2});
'@ -f (Get-LowercaseToken), (Get-LowercaseToken), (Get-UnsuffixedMember)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: ordering over a key named for a non-string type' {
        Get-CsRule (@'
        {0}().OrderByDescending(_ => _.{1}At).ThenBy(_ => _.{2}Price);
'@ -f (Get-UppercaseToken), (Get-UppercaseToken), (Get-UppercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'control: a no-argument OrderBy on a fluent options builder' {
        Get-CsRule (@'
        {0}.Select().Filter().OrderBy();
'@ -f (Get-LowercaseToken)) $script:stringComparisonRule | Should -HaveCount 0
    }
    It 'must-fire: a bare Distinct is reported for triage' {
        Get-CsRule -Raw (@'
        var {0} = {1}().Distinct();
'@ -f (Get-LowercaseToken), (Get-UppercaseToken)) -Rule $script:stringComparisonRule -Area $script:scanUnitArea | Should -HaveCount 1
    }
    It 'control: Distinct with a comparer argument' {
        Get-CsRule -Raw (@'
        var {0} = {1}().Distinct(EqualityComparer<string>.Default);
'@ -f (Get-LowercaseToken), (Get-UppercaseToken)) -Rule $script:stringComparisonRule -Area $script:scanUnitArea | Should -HaveCount 0
    }
}

Describe 'Get-CSharpLineFinding: rule 9, the null-forgiving bang' {
    It 'must-fire: maybe!.Trim()' {
        (Get-CsRule (@'
    public string {0}(string? {1}) => {1}!.Trim();
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:nullForgivingRule).Disposition | Should -Be $script:narrowTheTypeDisposition
    }
    It 'control: a != b' {
        Get-CsRule (@'
    public bool {0}(int {1}, int {2}) => {1} != {2};
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:nullForgivingRule | Should -HaveCount 0
    }
    It 'must-fire: a bang on a call result' {
        Get-CsRule (@'
    public string {0}(IDictionary<string, string> {1}) => {1}.GetValueOrDefault("{2}")!.Trim();
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:nullForgivingRule | Should -HaveCount 1
    }
    It 'must-fire: a bang on an index result' {
        Get-CsRule (@'
    public string {0}(string?[] {1}) => {1}[{2}]!.Trim();
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-GeneratedNumber)) $script:nullForgivingRule | Should -HaveCount 1
    }
    It 'control: != between two call results' {
        Get-CsRule (@'
    public bool {0}(string {1}, string {2}) => {1}.GetHashCode() != {2}.GetHashCode();
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:nullForgivingRule | Should -HaveCount 0
    }
}

Describe 'Get-CSharpLineFinding: rule 13, ad-hoc logging' {
    It 'must-fire: Console.WriteLine' {
        (Get-CsRule (@'
    public void {0}() => Console.WriteLine("{1} {2}");
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)) $script:adHocLoggingRule).Disposition | Should -Be $script:removeConsoleWriteDisposition
    }
    It 'must-fire: an ordinary ILoggerFactory dependency' {
        (Get-CsRule (@'
    public void {0}(ILoggerFactory {1})
'@ -f (Get-UppercaseToken), (Get-LowercaseToken)) $script:adHocLoggingRule).Category | Should -Be $script:iLoggerFactoryCategory
    }
    It 'control: RemoveAll of ILoggerFactory' {
        Get-CsRule (@'
        {0}.RemoveAll<ILoggerFactory>();
'@ -f (Get-LowercaseToken)) $script:adHocLoggingRule | Should -HaveCount 0
    }
    It 'control: a logger parameter the base constructor demands' {
        $logger = Get-LowercaseToken
        $raw = (@'
        ILoggerFactory {0},
'@ -f $logger)
        @(Get-CSharpLineFinding -Raw $raw -Area $script:scanProductionArea -Rules @($script:adHocLoggingRule) -MandatedLoggerParameters (Get-MandatedLogger $logger)) | Should -HaveCount 0
    }
    It 'must-fire: a log call naming an exception goes to the span' {
        (Get-CsRule (@'
        _{0}.LogError(ex, "{1}");
'@ -f (Get-LowercaseToken), (Get-LowercaseToken)) $script:adHocLoggingRule).Disposition | Should -Be $script:recordOnActivityDisposition
    }
}

Describe 'Get-BasePassThroughLoggerParameterSet' {
    It 'control: a generic logger parameter the base constructor demands' {
        $logger = Get-LowercaseToken
        $raw = (@'
        ILogger<{0}> {1},
'@ -f (Get-UppercaseToken), $logger)
        @(Get-CSharpLineFinding -Raw $raw -Area $script:scanProductionArea -Rules @($script:adHocLoggingRule) -MandatedLoggerParameters (Get-MandatedLogger $logger)) | Should -HaveCount 0
    }
    It 'must-find: a logger handed straight to base(...)' {
        $logger = Get-LowercaseToken
        $text = (@'
public {0}(ILoggerFactory {1}, UrlEncoder {2})
    : base({3}, {1}, {2})
{{
}}
'@ -f (Get-UppercaseToken), $logger, (Get-LowercaseToken), (Get-LowercaseToken))
        [string[]](Get-BasePassThroughLoggerParameterSet -text $text) | Should -Be @($logger)
    }
    It 'must-find: a logger handed to a primary constructor base initializer' {
        $logger = Get-LowercaseToken
        $text = (@'
public sealed class {0}(ILoggerFactory {1}) : {2}<{3}>({1})
'@ -f (Get-UppercaseToken), $logger, (Get-UppercaseToken), (Get-UppercaseToken))
        [string[]](Get-BasePassThroughLoggerParameterSet -text $text) | Should -Be @($logger)
    }
    It 'control: a one-name set matches the name, never a substring of it' {
        $logger = Get-LowercaseToken
        $text = (@'
public sealed class {0}(ILoggerFactory {1}) : {2}<{3}>({1})
'@ -f (Get-UppercaseToken), $logger, (Get-UppercaseToken), (Get-UppercaseToken))
        (Get-BasePassThroughLoggerParameterSet -text $text).Contains($logger.Remove($logger.Length - 1)) | Should -BeFalse
    }
    It 'control: a base-constructor logger the class keeps' {
        $logger = Get-LowercaseToken
        $text = (@'
public {0}(ILoggerFactory {1})
    : base({1})
{{
    _{2} = {1};
}}
'@ -f (Get-UppercaseToken), $logger, (Get-LowercaseToken))
        (Get-BasePassThroughLoggerParameterSet -text $text).Count | Should -Be 0
    }
    It 'control: a logger the base never receives' {
        $encoder = Get-LowercaseToken
        $text = (@'
public {0}(ILoggerFactory {1}, UrlEncoder {2})
    : base({2})
{{
}}
'@ -f (Get-UppercaseToken), (Get-LowercaseToken), $encoder)
        (Get-BasePassThroughLoggerParameterSet -text $text).Count | Should -Be 0
    }
}
