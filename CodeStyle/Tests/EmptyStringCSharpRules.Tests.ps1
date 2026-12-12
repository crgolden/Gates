Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Found([string]$Source) {
        @(Get-CSharpEmptyStringFinding -Lines ($Source -split "`n"))
    }
    function Get-Name { Get-UppercaseToken }
    function Get-Local { Get-LowercaseToken }
}

Describe 'Get-CSharpEmptyStringFinding: an empty string produced' {
    It 'must-fire: ?? string.Empty' {
        (Get-Found (@'
    public string {0}(string? {1}) => {1} ?? string.Empty;
'@ -f (Get-Name), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: an empty string passed as a value to a factory' {
        (Get-Found (@'
    public {0} {1}() => {0}.{2}(string.Empty);
'@ -f (Get-Name), (Get-Name), (Get-Name))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an empty string assigned in a one-line object initializer' {
        (Get-Found (@'
    private static {0} {1}() => new {0} {{ {2} = string.Empty }};
'@ -f (Get-Name), (Get-Name), (Get-Name))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: an empty string added to a list' {
        (Get-Found ($source = (@'
    public void {0}(List<string> {1}) => {1}.Add(string.Empty);
'@ -f (Get-Name), (Get-Local)))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: an empty message passed to AddModelError' {
        (Get-Found ($source = (@'
        {0}.AddModelError({1}, string.Empty);
'@ -f (Get-Local), (Get-Local)))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: return string.Empty;' {
        (Get-Found (@'
        return string.Empty;
'@)).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: an expression-bodied => string.Empty' {
        (Get-Found (@'
    public string {0}() => string.Empty;
'@ -f (Get-Name))).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: return "";' {
        (Get-Found ($source = (@'
        return "";
'@))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: a bare Empty assignment via using static' {
        (Get-Found (@'
    public string {0} {{ get; set; }} = Empty;
'@ -f (Get-Name))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: a bare Empty return' {
        (Get-Found ($source = (@'
        return Empty;
'@))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: a bare Empty coalesce' {
        (Get-Found ($source = (@'
    public string {0}(string? {1}) => {1} ?? Empty;
'@ -f (Get-Name), (Get-Local)))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: the alternative of a ternary' {
        (Get-Found ($source = (@'
        var {0} = {1} ? {2}({1}) : string.Empty;
'@ -f (Get-Local), (Get-Local), (Get-Name)))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: a named argument' {
        (Get-Found (@'
        {0}({1}: "");
'@ -f (Get-Name), (Get-Local))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an element of a collection expression' {
        (Get-Found (@'
        string[] {0} = ["{1}", ""];
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:emptyStringValueCategory
    }
    It 'must-fire: an empty string inside an interpolation hole' {
        (Get-Found (@'
        var {0} = $"{1}{{{2} ?? ""}}";
'@ -f (Get-Local), (Get-Local), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: an empty verbatim string assigned' {
        (Get-Found ($source = (@'
        var {0} = @"";
'@ -f (Get-Local)))).Raw | Should -Be @($source.Trim())
    }
    It 'must-fire: an empty string fed to a test through an attribute' {
        (Get-Found (@'
    [InlineData("")]
'@)).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: the line of a literal in a later line of the file' {
        $literal = @'
        public string {0} {{ get; init; }} = "";
'@ -f (Get-Name)
        $header = @'
    public sealed class {0}
'@ -f (Get-Name)
        $through = @($header, '    {', $literal)
        (Get-Found (($through + '    }') -join "`n")).Line | Should -Be $through.Count
    }
}

Describe 'Get-CSharpEmptyStringFinding: the allowed positions and lookalikes' {
    It 'control: an empty string as the Replace separator' {
        Get-Found (@'
    public string {0}(string {1}) => {1}.Replace(" ", string.Empty, StringComparison.Ordinal);
'@ -f (Get-Name), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an empty string as the Join separator' {
        Get-Found (@'
    public string {0}(string[] {1}) => string.Join(string.Empty, {1});
'@ -f (Get-Name), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: the empty model-level key of AddModelError' {
        Get-Found (@'
        {0}.AddModelError(string.Empty, {1});
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an equality comparison against an empty string' {
        Get-Found (@'
        if ({0} == "") {{ }}
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an is pattern against an empty string' {
        Get-Found (@'
        if ({0} is "") {{ }}
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a case label of an empty string' {
        Get-Found (@'
            case "":
'@) | Should -BeNullOrEmpty
    }
    It 'control: a parenthesis inside a non-empty literal' {
        Get-Found (@'
    public string {0}(string {1}) => {2}("({3})", {1});
'@ -f (Get-Name), (Get-Local), (Get-Name), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an empty string array from Array.Empty' {
        Get-Found (@'
    public string[] {0}() => Array.Empty<string>();
'@ -f (Get-Name)) | Should -BeNullOrEmpty
    }
    It 'control: the empty ImmutableArray of int' {
        Get-Found (@'
    public ImmutableArray<int> {0}() => ImmutableArray<int>.Empty;
'@ -f (Get-Name)) | Should -BeNullOrEmpty
    }
    It 'control: a member merely starting with Empty' {
        Get-Found (@'
    public string {0}() => Empty{1};
'@ -f (Get-Name), (Get-Name)) | Should -BeNullOrEmpty
    }
    It 'control: a literal holding one invisible character' {
        Get-Found (@'
    internal const string {0} = "{1}";
'@ -f (Get-Name), [Text.Encoding]::Unicode.GetString([Text.Encoding]::Unicode.GetPreamble())) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a comment' {
        Get-Found (@'
        // {0} = "";
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a doubled quote inside a verbatim string' {
        Get-Found (@'
        var {0} = @"{1}""{2}";
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
}
