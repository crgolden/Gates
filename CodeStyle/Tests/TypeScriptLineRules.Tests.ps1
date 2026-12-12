Set-StrictMode -Version Latest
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
        (Get-TsRule $raw $script:nullForgivingRule).Rule | Should -Be @($script:nullForgivingRule)
    }
    It 'must-fire: a bang on an at() result' {
        $raw = @"
export const $($script:name) = ($($script:first): string[]): string => $($script:first).at(-$(Get-GeneratedNumber))!;
"@
        (Get-TsRule $raw $script:nullForgivingRule).Rule | Should -Be @($script:nullForgivingRule)
    }
    It 'control: a leading negation' {
        $raw = @"
export const $($script:name) = ($($script:first): string | null): boolean => !$($script:first);
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -BeNullOrEmpty
    }
    It 'control: !==' {
        $raw = @"
export const $($script:name) = ($($script:first): number, $($script:second): number): boolean => $($script:first) !== $($script:second);
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -BeNullOrEmpty
    }
    It 'control: a negation inside a ternary' {
        $raw = @"
export const $($script:name) = ($($script:first): string | null): string => (!$($script:first) ? '$($script:second)' : $($script:first));
"@
        Get-TsRule $raw $script:nullForgivingRule | Should -BeNullOrEmpty
    }
}

Describe 'Get-TypeScriptLineFinding: the rules asked for' {
    It 'control: rule 9 alone reports no empty string' {
        @(Get-TypeScriptLineFinding -Raw (Get-EmptyReturn) -Rules @($script:nullForgivingRule)) | Should -BeNullOrEmpty
    }
    It 'control: rule 1 alone reports no bang' {
        $raw = @"
const $(Get-LowercaseToken) = $(Get-LowercaseToken).at(-$(Get-GeneratedNumber))!;
"@
        @(Get-TypeScriptLineFinding -Raw $raw -Rules @($script:emptyStringRule)) | Should -BeNullOrEmpty
    }
}
