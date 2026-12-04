BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TypeScriptLineRules.ps1')
    function Get-TsRule([string]$Raw, [int]$Rule) {
        @(Get-TypeScriptLineFinding -Raw $Raw -Rules @($script:emptyStringRule, $script:nullForgivingRule) | Where-Object Rule -EQ $Rule)
    }
    function Get-EmptyReturn {
@"
    return '';
"@
    }
}

Describe 'Get-TypeScriptLineFinding: rule 1, an empty string produced' {
    BeforeEach {
        $script:name, $script:first, $script:second = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
    }
    It 'must-fire: an empty-string return' {
        (Get-TsRule (Get-EmptyReturn) $script:emptyStringRule).Category | Should -Be $script:returnsEmptyStringCategory
    }
    It 'must-fire: returning an empty string asks for null' {
        (Get-TsRule (Get-EmptyReturn) $script:emptyStringRule).Disposition | Should -Be $script:useNullDisposition
    }
    It 'must-fire: ?? empty string' {
        $raw = @"
export const $($script:name) = ($($script:first): string | null): string => $($script:first) ?? '';
"@
        (Get-TsRule $raw $script:emptyStringRule).Category | Should -Be $script:nullCoalesceToEmptyCategory
    }
    It 'must-fire: a default parameter bound to an empty string' {
        $raw = @"
export const $($script:name) = ($($script:first): string, $($script:second) = ''): string => $($script:first) + $($script:second);
"@
        (Get-TsRule $raw $script:emptyStringRule).Category | Should -Be $script:assignedEmptyStringCategory
    }
    It 'control: parts.join() takes an empty separator' {
        $raw = @"
export const $($script:name) = ($($script:first): string[]): string => $($script:first).join('');
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: word.split() takes an empty separator' {
        $raw = @"
export const $($script:name) = ($($script:first): string): string[] => $($script:first).split('');
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: replace(x, empty) removes text' {
        $raw = @"
export const $($script:name) = ($($script:first): string): string => $($script:first).replace(/\/`$/, '');
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: an empty template literal seed argument' {
        $raw = @"
export const $($script:name) = ($($script:first): string[]): string => $($script:first).reduce(($($script:second), $($script:name)) => $($script:second) + $($script:name), ````);
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: === against an empty string is a comparison' {
        $raw = @"
export const $($script:name) = ($($script:first): string): boolean => $($script:first) === '';
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: an empty string spelled inside a string literal' {
        $raw = @"
export const $($script:name) = (): string => $($script:first)("$($script:second) ?? '' $($script:name)");
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: a non-empty string assigned' {
        $raw = @"
export const $($script:name) = '$($script:first)';
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
    It 'control: a non-empty template returned' {
        $raw = @"
  return ``$($script:first)-`${$($script:second)}``;
"@
        Get-TsRule $raw $script:emptyStringRule | Should -HaveCount 0
    }
}

Describe 'Get-TypeScriptLineFinding: rule 9, the null-forgiving bang' {
    BeforeEach {
        $script:name, $script:first, $script:second = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
    }
    It 'must-fire: a bang on a call result' {
        $raw = @"
export const $($script:name) = ($($script:first): Map<string, string>): string => $($script:first).get('$($script:second)')!;
"@
        (Get-TsRule $raw $script:nullForgivingRule).Disposition | Should -Be $script:narrowTheTypeDisposition
    }
    It 'must-fire: a bang on a property' {
        $raw = @"
export const $($script:name) = ($($script:first): Response) => $($script:first).$($script:second)!.$($script:name)();
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -HaveCount 1
    }
    It 'must-fire: a bang on an at() result' {
        $raw = @"
export const $($script:name) = ($($script:first): string[]): string => $($script:first).at(-1)!;
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -HaveCount 1
    }
    It 'control: a leading negation' {
        $raw = @"
export const $($script:name) = ($($script:first): string | null): boolean => !$($script:first);
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -HaveCount 0
    }
    It 'control: !==' {
        $raw = @"
export const $($script:name) = ($($script:first): number, $($script:second): number): boolean => $($script:first) !== $($script:second);
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -HaveCount 0
    }
    It 'control: a negation inside a ternary' {
        $raw = @"
export const $($script:name) = ($($script:first): string | null): string => (!$($script:first) ? '$($script:second)' : $($script:first));
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -HaveCount 0
    }
}

Describe 'Get-TypeScriptLineFinding: the rules asked for' {
    It 'control: rule 9 alone reports no empty string' {
        @(Get-TypeScriptLineFinding -Raw (Get-EmptyReturn) -Rules @($script:nullForgivingRule)) | Should -HaveCount 0
    }
    It 'control: rule 1 alone reports no bang' {
        $raw = @"
const $(Get-LowercaseToken) = $(Get-LowercaseToken).at(-1)!;
"@
        @(Get-TypeScriptLineFinding -Raw $raw -Rules @($script:emptyStringRule)) | Should -HaveCount 0
    }
}
