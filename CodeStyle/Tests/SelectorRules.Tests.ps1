BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\SelectorRules.ps1')
    function Get-Selector([string]$Raw, [string]$Extension = '.ts') { @(Get-SelectorFinding -Raw $Raw -Extension $Extension) }
}

Describe 'Get-SelectorFinding in a TypeScript spec' {
    It 'must-fire: third-party DOM is its own disposition' {
        (Get-Selector "  await expect(page.locator('.leaflet-marker-icon')).toBeVisible();").Disposition | Should -Be 'third-party-dom'
    }
    It 'control: a module specifier naming a third-party library' {
        Get-Selector "import { LeafletClasses } from './leaflet-constants.js';" | Should -HaveCount 0
    }
    It 'must-fire: a positional CSS selector' {
        $finding = Get-Selector "  await expect(page.locator('.library-table tbody tr td:first-child')).toBeVisible();"
        "$($finding.Category) $($finding.Disposition)" | Should -Be 'positional-selector use-id'
    }
    It 'control: a model-bound input selected by its name attribute is the documented exception' {
        Get-Selector "  await page.locator(""input[name='Input.Email']"").fill('x');" | Should -HaveCount 0
    }
    It 'control: an id selector' {
        Get-Selector "  await expect(page.locator('#church-title-0')).toBeVisible();" | Should -HaveCount 0
    }
    It 'control: a doc-approved prefix set' {
        Get-Selector "  await expect(page.locator('[id^=""church-title-""]')).toBeAttached();" | Should -HaveCount 0
    }
    It 'control: a prefix set held in a constant' {
        Get-Selector "const CHURCH_ROWS = '[id^=""church-row-""]';" | Should -HaveCount 0
    }
    It 'control: a count over a prefix-matched set' {
        Get-Selector '  await expect(page.locator(CHURCH_ROWS)).toHaveCount(2);' | Should -HaveCount 0
    }
    It 'must-fire: .first() on a locator' {
        (Get-Selector '  await expect(page.locator(CHURCH_ROWS).first()).toBeVisible();').Category | Should -Be 'positional-selector'
    }
    It 'must-fire: .nth() on a locator' {
        (Get-Selector '  await expect(page.locator(CHURCH_ROWS).nth(1)).toBeVisible();').Category | Should -Be 'positional-selector'
    }
    It 'must-fire: hasText binds a locator to copy' {
        (Get-Selector "  await page.locator('#rows').filter({ hasText: 'Elden Ring' }).click();").Category | Should -Be 'text-selector'
    }
}

Describe 'Get-SelectorFinding for the getBy* family' {
    It 'must-fire: getByRole with a name' {
        (Get-Selector "  await page.getByRole('button', { name: 'Save changes' }).click();").Category | Should -Be 'copy-selector'
    }
    It 'must-fire: getByText' {
        (Get-Selector "  await expect(page.getByText('No results found.')).toBeVisible();").Category | Should -Be 'copy-selector'
    }
    It 'must-fire: getByLabel' {
        (Get-Selector "  await page.getByLabel('Email address').fill('x');").Category | Should -Be 'copy-selector'
    }
    It 'must-fire: getByPlaceholder' {
        (Get-Selector "  await page.getByPlaceholder('Search titles...').fill('x');").Category | Should -Be 'copy-selector'
    }
    It 'must-fire: .first() chained onto a getBy* locator' {
        Get-Selector "  await expect(page.getByRole('link', { name: 'Details' }).first()).toBeVisible();" | Should -HaveCount 1
    }
    It 'control: a bare getByRole with no name' {
        Get-Selector "  await expect(page.getByRole('main')).toBeVisible();" | Should -HaveCount 0
    }
    It 'control: getByTestId' {
        Get-Selector "  await page.getByTestId('save-button').click();" | Should -HaveCount 0
    }
}

Describe 'Get-SelectorFinding in the .NET Playwright dialect' {
    It 'must-fire: PageLocatorOptions { HasText = }' {
        (Get-Selector '        var row = page.Locator("tr", new PageLocatorOptions { HasText = email });' '.cs').Category | Should -Be 'text-selector'
    }
    It 'must-fire: a tag-only locator' {
        (Get-Selector '        var everything = page.Locator("table");' '.cs').Category | Should -Be 'tag-selector'
    }
    It 'must-fire: .First disambiguation' {
        (Get-Selector '        var disambiguated = page.Locator("#details-0").First;' '.cs').Category | Should -Be 'positional-selector'
    }
    It 'must-fire: a prefix match narrowed by position' {
        (Get-Selector '        var prefixThenPosition = page.Locator("[id^=''details-'']").First;' '.cs').Category | Should -Be 'positional-selector'
    }
    It 'control: a bare prefix match' {
        Get-Selector '        var wholeSet = page.Locator("[id^=''details-'']");' '.cs' | Should -HaveCount 0
    }
    It 'control: LINQ First() beside a locator' {
        Get-Selector '        var linqIsNotPosition = page.Locator("#details-0").GetAttribute("id").First();' '.cs' | Should -HaveCount 0
    }
    It 'control: a .First on an argument beside a locator' {
        Get-Selector '        var namesOnAnArgument = Assertions.Expect(page.Locator("#details-table")).Not.ToHaveAttributeAsync("data-name", names.First);' '.cs' |
            Should -HaveCount 0
    }
    It 'control: model-bound input name= in C#' {
        Get-Selector '        await page.Locator("input[name=''Input.Email'']").FillAsync("x");' '.cs' | Should -HaveCount 0
    }
    It 'control: a plain id locator' {
        Get-Selector '        await page.Locator("#details-0").ClickAsync();' '.cs' | Should -HaveCount 0
    }
}

Describe 'Test-PositionalSelector' {
    It 'must-fire: a TypeScript .first() on the locator itself' {
        Test-PositionalSelector -code 'page.locator(NAV_LABELS).first()' -ext '.ts' | Should -BeTrue
    }
    It 'control: the C# property form read as TypeScript' {
        Test-PositionalSelector -code 'page.locator(NAV_LABELS).First' -ext '.ts' | Should -BeFalse
    }
    It 'control: a parenthesis inside a selector string moves no depth' {
        Test-PositionalSelector -code 'page.locator("a:has(b))").click()' -ext '.ts' | Should -BeFalse
    }
}
