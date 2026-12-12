Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\SelectorRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\SelectorRules.ps1')
    function Get-Selector([string]$Raw, [string]$Extension = $script:typeScriptExtension) { @(Get-SelectorFinding -Raw $Raw -Extension $Extension) }
    function Get-CSharpSelector([string]$Raw) { Get-Selector -Raw $Raw -Extension $script:csharpSourceExtension }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
}

Describe 'Get-SelectorFinding in a TypeScript spec' {
    BeforeEach {
        $script:a, $script:b, $script:c = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $script:constant = Get-UppercaseToken
        $script:count = Get-GeneratedNumber
    }
    It 'must-fire: third-party DOM is its own disposition (<_>)' -ForEach @($script:thirdPartyDomMarks) {
        $finding = Get-Selector @"
  await expect(page.locator('.$($_)$($script:a)')).toBeVisible();
"@
        $finding.Category | Should -Be $script:thirdPartyDomCategory
        $finding.Disposition | Should -Be $script:thirdPartyDomDisposition
    }
    It 'control: a module specifier naming a third-party library' {
        Get-Selector @"
import { $($script:constant) } from './$(Get-First $script:thirdPartyDomMarks)$($script:a)';
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a positional CSS selector (<_>)' -ForEach @($script:positionalPseudoClasses) {
        $finding = Get-Selector @"
  await expect(page.locator('.$($script:a) $($script:b):$($_)')).toBeVisible();
"@
        $finding.Category | Should -Be $script:positionalSelectorCategory
        $finding.Disposition | Should -Be $script:useIdDisposition
    }
    It 'control: a model-bound input selected by its name attribute is the documented exception' {
        Get-Selector @"
  await page.locator("$($script:a)[$($script:b)='$($script:c).$($script:constant)']").fill('$($script:a)');
"@ | Should -BeNullOrEmpty
    }
    It 'control: an id selector' {
        Get-Selector @"
  await expect(page.locator('#$($script:a)-$($script:count)')).toBeVisible();
"@ | Should -BeNullOrEmpty
    }
    It 'control: a doc-approved prefix set' {
        Get-Selector @"
  await expect(page.locator('[$($script:a)^="$($script:b)-"]')).toBeAttached();
"@ | Should -BeNullOrEmpty
    }
    It 'control: a prefix set held in a constant' {
        Get-Selector @"
const $($script:constant) = '[$($script:a)^="$($script:b)-"]';
"@ | Should -BeNullOrEmpty
    }
    It 'control: a count over a prefix-matched set' {
        Get-Selector @"
  await expect(page.locator($($script:constant))).toHaveCount($($script:count));
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: .first() on a locator' {
        (Get-Selector @"
  await expect(page.locator($($script:constant)).first()).toBeVisible();
"@).Category | Should -Be $script:positionalSelectorCategory
    }
    It 'must-fire: .nth() on a locator' {
        (Get-Selector @"
  await expect(page.locator($($script:constant)).nth($($script:count))).toBeVisible();
"@).Category | Should -Be $script:positionalSelectorCategory
    }
    It 'must-fire: hasText binds a locator to copy' {
        (Get-Selector @"
  await page.locator('#$($script:a)').filter({ hasText: '$($script:b) $($script:c)' }).click();
"@).Category | Should -Be $script:textSelectorCategory
    }
    It 'must-fire: a text pseudo-class binds a locator to copy (<_>)' -ForEach @($script:textPseudoClasses) {
        (Get-Selector @"
  await page.locator('$($script:a)$($_)$($script:b))').click();
"@).Category | Should -Be $script:textSelectorCategory
    }
    It 'must-fire: an XPath selector (<_>)' -ForEach @($script:xpathMarks) {
        (Get-Selector @"
  await page.locator('$($_)$($script:a)').click();
"@).Category | Should -Be $script:xpathSelectorCategory
    }
    It 'must-fire: an href match (<_>)' -ForEach @($script:hrefMatches) {
        (Get-Selector @"
  await page.locator('$($script:a)[$($_)"$($script:b)"]').click();
"@).Category | Should -Be $script:hrefSelectorCategory
    }
    It 'must-fire: a class selector' {
        (Get-Selector @"
  await page.locator('.$($script:a)').click();
"@).Category | Should -Be $script:classSelectorCategory
    }
}

Describe 'Get-SelectorFinding for the getBy* family' {
    BeforeEach {
        $script:a, $script:b, $script:c = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
    }
    It 'must-fire: getByRole with a name' {
        (Get-Selector @"
  await page.getByRole('$($script:a)', { name: '$($script:b) $($script:c)' }).click();
"@).Category | Should -Be $script:copySelectorCategory
    }
    It 'must-fire: a getBy* call that reads copy (<_>)' -ForEach @($script:copyGetters) {
        (Get-Selector @"
  await expect(page.getBy$($_)('$($script:a) $($script:b)')).toBeVisible();
"@).Category | Should -Be $script:copySelectorCategory
    }
    It 'must-fire: .first() chained onto a getBy* locator' {
        (Get-Selector @"
  await expect(page.getByRole('$($script:a)', { name: '$($script:b)' }).first()).toBeVisible();
"@).Category | Should -Be @($script:copySelectorCategory)
    }
    It 'control: a bare getByRole with no name' {
        Get-Selector @"
  await expect(page.getByRole('$($script:a)')).toBeVisible();
"@ | Should -BeNullOrEmpty
    }
    It 'control: getByTestId' {
        Get-Selector @"
  await page.getByTestId('$($script:a)-$($script:b)').click();
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-SelectorFinding in the .NET Playwright dialect' {
    BeforeEach {
        $script:a, $script:b, $script:c, $script:d = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $script:tag = Get-First $script:tagSelectors
        $script:count = Get-GeneratedNumber
    }
    It 'must-fire: PageLocatorOptions { HasText = }' {
        (Get-CSharpSelector @"
        var $($script:a) = page.Locator("$($script:tag)", new PageLocatorOptions { HasText = $($script:b) });
"@).Category | Should -Be $script:textSelectorCategory
    }
    It 'must-fire: a tag-only locator' {
        (Get-CSharpSelector @"
        var $($script:a) = page.Locator("$($script:tag)");
"@).Category | Should -Be $script:tagSelectorCategory
    }
    It 'must-fire: .First disambiguation' {
        (Get-CSharpSelector @"
        var $($script:a) = page.Locator("#$($script:b)-$($script:count)").First;
"@).Category | Should -Be $script:positionalSelectorCategory
    }
    It 'must-fire: a prefix match narrowed by position' {
        (Get-CSharpSelector @"
        var $($script:a) = page.Locator("[$($script:b)^='$($script:c)-']").First;
"@).Category | Should -Be $script:positionalSelectorCategory
    }
    It 'control: a bare prefix match' {
        Get-CSharpSelector @"
        var $($script:a) = page.Locator("[$($script:b)^='$($script:c)-']");
"@ | Should -BeNullOrEmpty
    }
    It 'control: LINQ First() beside a locator' {
        Get-CSharpSelector @"
        var $($script:a) = page.Locator("#$($script:b)-$($script:count)").GetAttribute("$($script:c)").First();
"@ | Should -BeNullOrEmpty
    }
    It 'control: a .First on an argument beside a locator' {
        Get-CSharpSelector @"
        var $($script:a) = Assertions.Expect(page.Locator("#$($script:b)")).Not.ToHaveAttributeAsync("$($script:c)", $($script:d).First);
"@ | Should -BeNullOrEmpty
    }
    It 'control: model-bound input name= in C#' {
        Get-CSharpSelector @"
        await page.Locator("$($script:a)[$($script:b)='$($script:c).$($script:d)']").FillAsync("$($script:a)");
"@ | Should -BeNullOrEmpty
    }
    It 'control: a plain id locator' {
        Get-CSharpSelector @"
        await page.Locator("#$($script:b)-$($script:count)").ClickAsync();
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Test-PositionalSelector' {
    BeforeEach {
        $script:constant = Get-UppercaseToken
        $script:a, $script:b, $script:c = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
    }
    It 'must-fire: a TypeScript .first() on the locator itself' {
        Test-PositionalSelector -ext $script:typeScriptExtension -code @"
page.locator($($script:constant)).first()
"@ | Should -BeTrue
    }
    It 'control: the C# property form read as TypeScript' {
        Test-PositionalSelector -ext $script:typeScriptExtension -code @"
page.locator($($script:constant)).First
"@ | Should -BeFalse
    }
    It 'control: a parenthesis inside a selector string moves no depth' {
        Test-PositionalSelector -ext $script:typeScriptExtension -code @"
page.locator("$($script:a):$($script:b)($($script:c)))").click()
"@ | Should -BeFalse
    }
}
