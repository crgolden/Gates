Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\EmptyStringRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Found([string]$Source) {
        @(Get-ScriptEmptyStringFinding -Lines ($Source -split "`n"))
    }
    function Get-Local { Get-LowercaseToken }
}

Describe 'Get-ScriptEmptyStringFinding: an empty string produced' {
    It 'must-fire: an empty-string return' {
        (Get-Found (@'
    return '';
'@)).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: ?? empty string' {
        (Get-Found (@'
export const {0} = ({1}: string | null): string => {1} ?? '';
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: || empty string' {
        (Get-Found (@'
const {0} = {1} || "";
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: a default parameter bound to an empty string' {
        (Get-Found (@'
export const {0} = ({1}: string, {2} = ''): string => {1} + {2};
'@ -f (Get-Local), (Get-Local), (Get-Local))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: an arrow returning an empty template' {
        (Get-Found (@'
const {0} = () => ``;
'@ -f (Get-Local))).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: an empty template seed handed to reduce' {
        (Get-Found (@'
export const {0} = ({1}: string[]): string => {1}.reduce(({2}, {0}) => {2} + {0}, ``);
'@ -f (Get-Local), (Get-Local), (Get-Local))).Category | Should -Be $script:emptyStringArgumentCategory
    }
    It 'must-fire: an object property holding an empty string' {
        (Get-Found (@'
const {0} = {{ {1}: '' }};
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: an array element' {
        (Get-Found (@'
const {0} = ['{1}', ''];
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:emptyStringValueCategory
    }
    It 'must-fire: an empty string inside a template hole' {
        (Get-Found (@'
const {0} = `{1}${{{2} ?? ''}}`;
'@ -f (Get-Local), (Get-Local), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: the line of a literal after a regex literal opening a line' {
        $literal = @'
const {0} = '';
'@ -f (Get-Local)
        $regex = @'
/''/.test({0});
'@ -f (Get-Local)
        $first = @'
const {0} = {1};
'@ -f (Get-Local), (Get-Local)
        $lines = @($first, $regex, $literal)
        (Get-Found ($lines -join "`n")).Line | Should -Be $lines.Count
    }
    It 'must-fire: a String call with no argument assigned' {
        (Get-Found (@'
const {0} = String();
'@ -f (Get-Local))).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'must-fire: a String construction with no argument returned' {
        (Get-Found (@'
    return new String();
'@)).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: ?? a String call with no argument' {
        (Get-Found (@'
const {0} = {1} ?? String();
'@ -f (Get-Local), (Get-Local))).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: a String call with no argument handed to a call' {
        (Get-Found (@'
{0}(String());
'@ -f (Get-Local))).Category | Should -Be $script:emptyStringArgumentCategory
    }
}

Describe 'Get-ScriptEmptyStringFinding: the allowed positions and lookalikes' {
    It 'control: parts.join() takes an empty separator' {
        Get-Found (@'
export const {0} = ({1}: string[]): string => {1}.join('');
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: word.split() takes an empty separator' {
        Get-Found (@'
export const {0} = ({1}: string): string[] => {1}.split('');
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: replace(x, empty) removes text' {
        Get-Found (@'
export const {0} = ({1}: string): string => {1}.replace(/\/$/, '');
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: === against an empty string is a comparison' {
        Get-Found (@'
export const {0} = ({1}: string): boolean => {1} === '';
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a case label of an empty string' {
        Get-Found (@'
    case '':
'@) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled inside a string literal' {
        Get-Found (@'
export const {0} = (): string => {1}("{2} ?? '' {0}");
'@ -f (Get-Local), (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: an empty string spelled in a comment' {
        Get-Found (@'
// const {0} = '';
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a String call converting a value' {
        Get-Found (@'
const {0} = String({1});
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a member named String called with no argument' {
        Get-Found (@'
const {0} = {1}.String();
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a String call with no argument compared' {
        Get-Found (@'
export const {0} = ({1}: string): boolean => {1} === String();
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a String call with no argument handed to replace' {
        Get-Found (@'
export const {0} = ({1}: string): string => {1}.replace(/\/$/, String());
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a String call with no argument spelled in a comment' {
        Get-Found (@'
// const {0} = String();
'@ -f (Get-Local)) | Should -BeNullOrEmpty
    }
    It 'control: a non-empty template returned' {
        Get-Found (@'
  return `{0}-${{{1}}}`;
'@ -f (Get-Local), (Get-Local)) | Should -BeNullOrEmpty
    }
}
