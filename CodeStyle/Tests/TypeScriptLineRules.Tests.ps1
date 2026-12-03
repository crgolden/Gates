BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TypeScriptLineRules.ps1')
    function Get-TsRule([string]$Raw, [int]$Rule) { @(Get-TypeScriptLineFinding -Raw $Raw -Rules @(1, 9) | Where-Object Rule -EQ $Rule) }
}

Describe 'Get-TypeScriptLineFinding: rule 1, an empty string produced' {
    It 'must-fire: an empty-string return' {
        (Get-TsRule "    return '';" 1).Category | Should -Be 'returns-empty-string'
    }
    It 'must-fire: returning an empty string asks for null' {
        (Get-TsRule "    return '';" 1).Disposition | Should -Be 'use-null'
    }
    It 'must-fire: ?? empty string' {
        (Get-TsRule "export const coalesced = (value: string | null): string => value ?? '';" 1).Category | Should -Be 'null-coalesce-to-empty'
    }
    It 'must-fire: a default parameter bound to an empty string' {
        (Get-TsRule "export const labelled = (name: string, suffix = ''): string => name + suffix;" 1).Category | Should -Be 'assigned-empty-string'
    }
    It 'control: parts.join() takes an empty separator' {
        Get-TsRule "export const joined = (parts: string[]): string => parts.join('');" 1 | Should -HaveCount 0
    }
    It 'control: word.split() takes an empty separator' {
        Get-TsRule "export const letters = (word: string): string[] => word.split('');" 1 | Should -HaveCount 0
    }
    It 'control: replace(x, empty) removes text' {
        Get-TsRule "export const trimmedSlash = (base: string): string => base.replace(/\/$/, '');" 1 | Should -HaveCount 0
    }
    It 'control: an empty template literal seed argument' {
        Get-TsRule 'export const seeded = (parts: string[]): string => parts.reduce((all, part) => all + part, ``);' 1 | Should -HaveCount 0
    }
    It 'control: === against an empty string is a comparison' {
        Get-TsRule "export const unchanged = (value: string): boolean => value === '';" 1 | Should -HaveCount 0
    }
    It 'control: an empty string spelled inside a string literal' {
        Get-TsRule "export const quotedLiteral = (): string => describe(""a value ?? '' inside a string"");" 1 | Should -HaveCount 0
    }
    It 'control: a non-empty string assigned' {
        Get-TsRule "export const nonEmptyAssigned = 'Top level';" 1 | Should -HaveCount 0
    }
    It 'control: a non-empty template returned' {
        Get-TsRule '  return `node-${nodeId}`;' 1 | Should -HaveCount 0
    }
}

Describe 'Get-TypeScriptLineFinding: rule 9, the null-forgiving bang' {
    It 'must-fire: a bang on a call result' {
        (Get-TsRule "export const routeId = (params: Map<string, string>): string => params.get('id')!;" 9).Disposition | Should -Be 'narrow-the-type'
    }
    It 'must-fire: a bang on a property' {
        Get-TsRule 'export const bodyReader = (response: Response) => response.body!.getReader();' 9 | Should -HaveCount 1
    }
    It 'must-fire: a bang on an at() result' {
        Get-TsRule 'export const lastEntry = (items: string[]): string => items.at(-1)!;' 9 | Should -HaveCount 1
    }
    It 'control: a leading negation' {
        Get-TsRule 'export const negated = (value: string | null): boolean => !value;' 9 | Should -HaveCount 0
    }
    It 'control: !==' {
        Get-TsRule 'export const strictlyUnequal = (a: number, b: number): boolean => a !== b;' 9 | Should -HaveCount 0
    }
    It 'control: a negation inside a ternary' {
        Get-TsRule "export const guarded = (value: string | null): string => (!value ? 'none' : value);" 9 | Should -HaveCount 0
    }
}

Describe 'Get-TypeScriptLineFinding: the rules asked for' {
    It 'control: rule 9 alone reports no empty string' {
        @(Get-TypeScriptLineFinding -Raw "    return '';" -Rules @(9)) | Should -HaveCount 0
    }
    It 'control: rule 1 alone reports no bang' {
        @(Get-TypeScriptLineFinding -Raw 'const x = items.at(-1)!;' -Rules @(1)) | Should -HaveCount 0
    }
}
