Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\ConstantAliasRules.ps1')
    function Get-Found([string[]]$Lines, [string]$Extension) { @(Get-ConstantAliasFinding -Lines $Lines -Extension $Extension) }
    function Get-PowerShellFound([string[]]$Lines) { Get-Found -Lines $Lines -Extension $script:powerShellScriptExtension }
    function Get-PythonFound([string[]]$Lines) { Get-Found -Lines $Lines -Extension $script:pythonModuleExtension }
    function Get-CSharpFound([string[]]$Lines) { Get-Found -Lines $Lines -Extension $script:csharpSourceExtension }
    function Get-ScriptFound([string[]]$Lines) { Get-Found -Lines $Lines -Extension $script:typeScriptExtension }
    function Get-Upper { Get-UppercaseToken }
    function Get-Lower { Get-LowercaseToken }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }
}

Describe 'Get-ConstantAliasFinding: PowerShell' {
    It 'must-flag: a script-scope constant naming another script-scope name, with its line, category and disposition' {
        $alias = @"
`$script:$(Get-Lower) = `$script:$(Get-Lower)
"@
        $lines = @((Get-Lower), $alias)
        $found = Get-PowerShellFound -Lines $lines
        $found.Line | Should -Be $lines.Count
        $found.Category | Should -Be @($script:constantAliasCategory)
        $found.Disposition | Should -Be @($script:constantAliasDisposition)
    }
    It 'must-flag: a script-scope constant naming a member of a script-scope name' {
        (Get-PowerShellFound -Lines ($source = @"
`$script:$(Get-Lower) = `$script:$(Get-Lower).$(Get-Upper)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a script-scope constant naming a static member of a type' {
        (Get-PowerShellFound -Lines ($source = @"
`$script:$(Get-Lower) = [$(Get-Upper)]::$(Get-Upper)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'control: a script-scope constant holding a variable outside the script scope' {
        (Get-PowerShellFound -Lines @(@"
`$script:$(Get-Lower) = `$$(Get-Lower)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: an unscoped variable naming a script-scope name' {
        (Get-PowerShellFound -Lines @(@"
`$$(Get-Lower) = `$script:$(Get-Lower)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a script-scope constant built from two names' {
        (Get-PowerShellFound -Lines @(@"
`$script:$(Get-Lower) = `$script:$(Get-Lower) + `$script:$(Get-Lower)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a script-scope constant holding a method call' {
        (Get-PowerShellFound -Lines @(@"
`$script:$(Get-Lower) = `$script:$(Get-Lower).$(Get-Upper)()
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a script-scope assignment inside a function body' {
        (Get-PowerShellFound -Lines @(@"
function $(Get-Upper) { `$script:$(Get-Lower) = `$script:$(Get-Lower) }
"@)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ConstantAliasFinding: Python' {
    It 'must-flag: a module constant naming another module''s constant' {
        (Get-PythonFound -Lines ($source = @"
$(Get-Upper) = $(Get-Lower).$(Get-Upper)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a module constant naming a bare name' {
        (Get-PythonFound -Lines ($source = @"
$(Get-Upper) = $(Get-Lower)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: an annotated module constant naming a name' {
        (Get-PythonFound -Lines ($source = @"
$(Get-Upper): $(Get-Lower) = $(Get-Lower).$(Get-Upper)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a chain of constants ending in a name' {
        (Get-PythonFound -Lines ($source = @"
$(Get-Upper) = $(Get-Upper) = $(Get-Lower).$(Get-Upper)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: two constants unpacked from two names' {
        (Get-PythonFound -Lines ($source = @"
$(Get-Upper), $(Get-Upper) = $(Get-Lower).$(Get-Upper), $(Get-Lower).$(Get-Upper)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a class-body constant naming a name' {
        $alias = @"
    $(Get-Upper) = $(Get-Lower).$(Get-Upper)
"@
        $lines = @("$($script:pythonClassKeyword) $(Get-Upper):", $alias)
        (Get-PythonFound -Lines $lines).Line | Should -Be $lines.Count
    }
    It 'must-flag: a constant after a triple-quoted string opened inside brackets' {
        $quote = Get-First $script:pythonTripleQuotes
        $alias = @"
$(Get-Upper) = $(Get-Lower).$(Get-Upper)
"@
        $opening = @"
$(Get-Upper) = (
    $quote$(Get-Lower) ( $(Get-Lower)
$quote
)
"@ -split "`n"
        $lines = $opening + $alias
        (Get-PythonFound -Lines $lines).Line | Should -Be $lines.Count
    }
    It 'control: one constant holding a tuple of names' {
        (Get-PythonFound -Lines @(@"
$(Get-Upper) = $(Get-Lower).$(Get-Upper), $(Get-Lower).$(Get-Upper)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a parenthesized tuple of names' {
        (Get-PythonFound -Lines @(@"
$(Get-Upper) = ($(Get-Lower).$(Get-Upper),)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: an assignment inside a function body' {
        $lines = @"
def $(Get-Lower)():
    $(Get-Upper) = $(Get-Lower).$(Get-Upper)
"@ -split "`n"
        (Get-PythonFound -Lines $lines) | Should -BeNullOrEmpty
    }
    It 'must-flag: a module binding of a lowercase name naming another' {
        (Get-PythonFound -Lines ($source = @"
$(Get-Lower) = $(Get-Lower).$(Get-Upper)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'control: a lowercase class attribute naming another, as a field default' {
        $lines = @("$($script:pythonClassKeyword) $(Get-Upper):", "    $(Get-Lower) = $(Get-Lower).$(Get-Upper)")
        (Get-PythonFound -Lines $lines) | Should -BeNullOrEmpty
    }
    It 'must-flag: a name imported from a module under its own name' {
        $name = Get-Lower
        (Get-PythonFound -Lines ($source = @"
$($script:pythonFromKeyword) $(Get-Lower) $($script:pythonImportKeyword) $(Get-Lower), $name as $name
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a module imported under its own name' {
        $name = Get-Lower
        (Get-PythonFound -Lines ($source = @"
$($script:pythonImportKeyword) $name as $name
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a parenthesized import over several lines holding a name under its own name, at its first line' {
        $name = Get-Lower
        $opening = "$($script:pythonFromKeyword) $(Get-Lower) $($script:pythonImportKeyword) $(Get-First $script:pythonImportBrackets)"
        $lines = @"
$(Get-Lower) = $(Get-Lower)$(-join $script:pythonImportBrackets)
$opening
    $(Get-Lower),
    $name as $name,  $($script:hashCommentMark) $(Get-Lower)
$(Get-Last $script:pythonImportBrackets)
"@ -split "`n"
        (Get-PythonFound -Lines $lines).Line | Should -Be ([Array]::IndexOf($lines, $opening) + $script:firstLineNumber)
    }
    It 'control: a name imported under another name' {
        (Get-PythonFound -Lines @(@"
$($script:pythonFromKeyword) $(Get-Lower) $($script:pythonImportKeyword) $(Get-Lower) as $(Get-Lower)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a dotted module imported as its last part' {
        $name = Get-Lower
        (Get-PythonFound -Lines @(@"
$($script:pythonImportKeyword) $(Get-Lower).$name as $name
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a same-name import inside a function body' {
        $name = Get-Lower
        $lines = @"
def $(Get-Lower)():
    $($script:pythonImportKeyword) $name as $name
"@ -split "`n"
        (Get-PythonFound -Lines $lines) | Should -BeNullOrEmpty
    }
    It 'control: a constant holding a language literal' {
        (Get-PythonFound -Lines @(@"
$(Get-Upper) = $(Get-First $script:pythonLiteralNames)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a constant holding a call' {
        (Get-PythonFound -Lines @(@"
$(Get-Upper) = $(Get-Lower).$(Get-Lower)()
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a comparison of two constants' {
        (Get-PythonFound -Lines @(@"
$(Get-Upper) == $(Get-Upper)
"@)) | Should -BeNullOrEmpty
    }
    It 'control: an assignment shape inside a triple-quoted string' {
        $quote = Get-Last $script:pythonTripleQuotes
        $lines = @"
$(Get-Upper) = $quote
$(Get-Upper) = $(Get-Lower)
$quote
"@ -split "`n"
        (Get-PythonFound -Lines $lines) | Should -BeNullOrEmpty
    }
    It 'control: a keyword argument on the continuation line of a call' {
        $lines = @"
$(Get-Lower)(
$(Get-Upper)=$(Get-Lower),
)
"@ -split "`n"
        (Get-PythonFound -Lines $lines) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ConstantAliasFinding: C#' {
    It 'must-flag: a const naming another type''s const' {
        (Get-CSharpFound -Lines ($source = @"
    public const string $(Get-Upper) = $(Get-Upper).$(Get-Upper);
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a static readonly field naming a name' {
        (Get-CSharpFound -Lines ($source = @"
    private static readonly $(Get-Upper) $(Get-Upper) = $(Get-Upper);
"@)).Raw | Should -Be $source.Trim()
    }
    It 'control: a const holding a language literal' {
        (Get-CSharpFound -Lines @(@"
    private const string $(Get-Upper) = $(Get-First $script:csharpLiteralNames);
"@)) | Should -BeNullOrEmpty
    }
    It 'control: an instance readonly field naming a name' {
        (Get-CSharpFound -Lines @(@"
    private readonly $(Get-Upper) $(Get-Lower) = $(Get-Lower);
"@)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ConstantAliasFinding: TypeScript and JavaScript' {
    It 'must-flag: an exported module const naming a member' {
        (Get-ScriptFound -Lines ($source = @"
export const $(Get-Upper) = $(Get-Lower).$(Get-Upper);
"@)).Raw | Should -Be $source.Trim()
    }
    It 'must-flag: a module const naming a name in a JavaScript module' {
        (Get-Found -Extension $script:javaScriptModuleExtension -Lines ($source = @"
const $(Get-Lower) = $(Get-Lower)
"@)).Raw | Should -Be $source.Trim()
    }
    It 'control: an indented const inside a function' {
        (Get-ScriptFound -Lines @(@"
    const $(Get-Lower) = $(Get-Lower);
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a module const holding a language literal' {
        (Get-ScriptFound -Lines @(@"
const $(Get-Lower) = $(Get-First $script:typeScriptLiteralNames);
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a module const holding a call' {
        (Get-ScriptFound -Lines @(@"
const $(Get-Lower) = $(Get-Lower).$(Get-Lower)();
"@)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ConstantAliasFinding: Shell' {
    BeforeAll {
        function Get-ShellFound([string]$Line) { Get-Found -Lines @($Line) -Extension $script:shellExtension }
    }
    It 'must-flag: a readonly naming another variable' {
        (Get-ShellFound (@'
readonly {0}=${1}
'@ -f (Get-Upper), (Get-Upper))).Category | Should -Be $script:constantAliasCategory
    }
    It 'must-flag: a declare -r naming a quoted, braced variable' {
        (Get-ShellFound ($source = (@'
  declare -r {0}="${{{1}}}"
'@ -f (Get-Upper), (Get-Upper)))).Raw | Should -Be $source.Trim()
    }
    It 'control: a readonly holding a literal' {
        Get-ShellFound (@'
readonly {0}={1}
'@ -f (Get-Upper), (Get-Lower)) | Should -BeNullOrEmpty
    }
    It 'control: a readonly built from a variable and text' {
        Get-ShellFound (@'
readonly {0}="${1}/{2}"
'@ -f (Get-Upper), (Get-Upper), (Get-Lower)) | Should -BeNullOrEmpty
    }
    It 'control: a plain assignment naming a variable' {
        Get-ShellFound (@'
{0}=${1}
'@ -f (Get-Upper), (Get-Upper)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-ConstantAliasFinding: dispatch' {
    It 'control: an extension no arm reads reports nothing' {
        (Get-Found -Extension ".$(Get-Lower)" -Lines @(@"
$(Get-Upper) = $(Get-Lower)
"@)) | Should -BeNullOrEmpty
    }
}

Describe 'the Python line checks' {
    It 'must-hold: a line holding either triple quote' {
        @($script:pythonTripleQuotes | Where-Object { -not (Test-PythonTripleHeld "$(Get-Lower)$_$(Get-Lower)") }) | Should -BeNullOrEmpty
    }
    It 'control: a line holding no triple quote' {
        Test-PythonTripleHeld (Get-Lower) | Should -BeFalse
    }
    It 'control: a line holding no bracket changes no depth, its literals unread' {
        Mock Get-BracketBalance { throw [InvalidOperationException]::new() }
        Get-PythonBracketChange (Get-Lower) | Should -Be $script:noBracketChange
    }
    It 'must-count: a line opening brackets' {
        $openers = @([string[]]::new((Get-GeneratedCount)) | ForEach-Object { Get-First $script:pythonOpeners })
        Get-PythonBracketChange "$(Get-Lower)$(-join $openers)" | Should -Be $openers.Count
    }
    It 'must-hold: an assignment to an upper-case name is a candidate' {
        Test-PythonAliasCandidate "$(Get-Upper) $($script:pythonAssignmentMark) $(Get-Lower)" | Should -BeTrue
    }
    It 'must-hold: an assignment to a name opening with the underscore is a candidate' {
        Test-PythonAliasCandidate "$($script:pythonConstantStart)$(Get-Upper) $($script:pythonAssignmentMark) $(Get-Lower)" | Should -BeTrue
    }
    It 'control: a line with no assignment is no candidate' {
        Test-PythonAliasCandidate "$(Get-Upper) $(Get-Lower)" | Should -BeFalse
    }
    It 'must-hold: at module scope an assignment to a lower-case name is a candidate' {
        Test-PythonAliasCandidate "$(Get-Lower) $($script:pythonAssignmentMark) $(Get-Upper)" -AtModule | Should -BeTrue
    }
    It 'control: inside a class an assignment to a lower-case name is no candidate' {
        Test-PythonAliasCandidate "$(Get-Lower) $($script:pythonAssignmentMark) $(Get-Upper)" | Should -BeFalse
    }
    It 'must-hold: a function block among class blocks' {
        Test-InsideNonClassBlock @([pscustomobject]@{ Kind = $script:pythonClassKeyword }, [pscustomobject]@{ Kind = (Get-Last $script:pythonBlockKeywords) }) | Should -BeTrue
    }
    It 'control: only class blocks' {
        Test-InsideNonClassBlock @([pscustomobject]@{ Kind = $script:pythonClassKeyword }) | Should -BeFalse
    }
    It 'control: no block' {
        Test-InsideNonClassBlock @() | Should -BeFalse
    }
}
