BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CssRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Css([string]$Css) { @(Get-CssRuleFourteenRow -css $Css -firstLine 1) }
    function Get-Word { Get-LowercaseToken }
    function Get-StyleRow([string]$Extension, [string[]]$Lines) { @(Get-StyleFileFinding -Extension $Extension -Text ($Lines -join "`n")) }
    $script:theme = "@theme {`n  --color-canvas: oklch(0.18 0.012 265);`n  --color-rebound: oklch(0.5 0 0);`n}`n"
}

Describe 'Get-CssRuleFourteenRow: the framework configuration it exempts' {
    It 'control: a top-level @import' {
        Get-Css "@import 'tailwindcss';" | Should -HaveCount 0
    }
    It 'control: a daisyUI theme plugin token' {
        Get-Css "@plugin ""daisyui/theme"" {`n  --color-plugin-token: #111111;`n}" | Should -HaveCount 0
    }
    It 'control: an @theme token' {
        Get-Css $script:theme | Should -HaveCount 0
    }
    It 'control: an @font-face descriptor' {
        Get-Css "@font-face {`n  font-family: 'Fixture Sans';`n}" | Should -HaveCount 0
    }
    It 'control: a colour scheme re-binding an @theme name' {
        Get-Css ($script:theme + "@media (prefers-color-scheme: light) {`n  :root {`n    --color-canvas: oklch(0.97 0.004 265);`n  }`n}") | Should -HaveCount 0
    }
}

Describe 'Get-CssRuleFourteenRow: custom properties' {
    It 'must-fire: a colour scheme minting a name @theme never defines' {
        $rows = Get-Css ($script:theme + "@media (prefers-color-scheme: light) {`n  :root {`n    --color-minted-here: oklch(0.9 0 0);`n  }`n}")
        $rows.Disposition | Should -Be 'move-to-theme'
        $rows.Line | Should -Be 7
    }
    It 'must-fire: a colour scheme aliasing an @theme name through var()' {
        (Get-Css ($script:theme + "@media (prefers-color-scheme: light) {`n  :root {`n    --color-rebound: var(--color-canvas);`n  }`n}")).Category |
            Should -Be 'custom-property'
    }
    It 'must-fire: a custom property on :root outside a colour scheme' {
        (Get-Css ":root {`n  --space-fixture: 0.25rem;`n}").Disposition | Should -Be 'move-to-theme'
    }
}

Describe 'Get-CssRuleFourteenRow: @layer base allows type selectors only' {
    It 'control: a type selector' {
        Get-Css "@layer base {`n  h2 {`n    font-family: var(--font-heading-fixture);`n  }`n}" | Should -HaveCount 0
    }
    It 'control: a type selector with an attribute and a pseudo-class' {
        Get-Css "@layer base {`n  input[type='search']:focus {`n    border-color: var(--color-canvas);`n  }`n}" | Should -HaveCount 0
    }
    It 'must-fire: a selector naming a class inside :not()' {
        Get-Css "@layer base {`n  a:not(.plain-link) {`n    color: var(--color-link-fixture);`n  }`n}" | Should -HaveCount 1
    }
    It 'must-fire: a universal selector' {
        Get-Css "@layer base {`n  *::before {`n    box-sizing: border-box;`n  }`n}" | Should -HaveCount 1
    }
    It 'must-fire: a descendant combinator' {
        Get-Css "@layer base {`n  nav a {`n    color: var(--color-nav-fixture);`n  }`n}" | Should -HaveCount 1
    }
    It 'must-fire: a class selector' {
        (Get-Css "@layer base {`n  .base-class-fixture {`n    margin: 0;`n  }`n}").Category | Should -Be 'authored-declaration'
    }
}

Describe 'Get-CssRuleFourteenRow: authored styling and the parse' {
    It 'must-fire: an @layer components primitive' {
        (Get-Css "@layer components {`n  .btn-fixture {`n    display: inline-flex;`n  }`n}").Disposition | Should -Be 'use-utilities'
    }
    It 'must-fire: an authored @utility' {
        (Get-Css "@utility z-fixture {`n  z-index: 10;`n}").Category | Should -Be 'authored-utility'
    }
    It 'must-fire: authored @keyframes' {
        (Get-Css "@keyframes fixture-spin {`n  to {`n    transform: rotate(360deg);`n  }`n}").Category | Should -Be 'authored-keyframes'
    }
    It 'control: a closing brace inside a quoted value ends no block' {
        $rows = Get-Css "@layer base {`n  q::after {`n    content: '}';`n    color: var(--quoted-fixture-color);`n  }`n}"
        $rows | Should -HaveCount 0
    }
    It 'control: a rule inside a comment' {
        Get-Css "/* a { color: red; }`n   commented-out-fixture */" | Should -HaveCount 0
    }
    It 'must-fire: the declaration after a comment, on its own line' {
        $rows = Get-Css "/* a { color: red; }`n   commented-out-fixture */`n.after-comment-fixture { opacity: 0.5; }"
        $rows | Should -HaveCount 1
        $rows[0].Line | Should -Be 3
    }
    It 'must-fire: a top-level statement outside any block' {
        (Get-Css 'color: red;').Category | Should -Be 'authored-statement'
    }
}

Describe 'Test-StyleAttribute' {
    It 'must-fire: a static style attribute' {
        Test-StyleAttribute -Line '<div class="card" style="max-height: 320px;"></div>' | Should -BeTrue
    }
    It 'control: an Angular style.x property binding' {
        Test-StyleAttribute -Line '<img [style.width.px]="size" alt="bound">' | Should -BeFalse
    }
    It 'control: an Angular attr.style attribute binding' {
        Test-StyleAttribute -Line '<span [attr.style]="dynamicStyle">bound attr</span>' | Should -BeFalse
    }
    It 'control: an empty style attribute' {
        Test-StyleAttribute -Line '<p style="">empty style fixture</p>' | Should -BeFalse
    }
    It 'control: an attribute whose name only ends in style' {
        Test-StyleAttribute -Line '<div data-style="compact">data attribute fixture</div>' | Should -BeFalse
    }
    It 'control: an Astro style expression' {
        Test-StyleAttribute -Line ('<div style={{{{ {0}: {1} }}}}></div>' -f (Get-Word), (Get-Word)) | Should -BeFalse
    }
}

Describe 'Get-StyleFileFinding' {
    It 'must-fire: a declaration in a component stylesheet' {
        (Get-StyleRow '.css' @(('.{0} {{' -f (Get-Word)), ('  {0}: {1};' -f (Get-Word), (Get-Word)), '}')).Disposition | Should -Be @('use-utilities')
    }
    It 'must-fire: a stylesheet finding keeps the parser category' {
        (Get-StyleRow '.css' @(('@utility {0} {{' -f (Get-Word)), ('  {0}: {1};' -f (Get-Word), (Get-Word)), '}')).Category | Should -Be @('authored-utility')
    }
    It 'must-fire: a declaration inside a style block, on its own line of the page' {
        $lines = @(('<p>{0}</p>' -f (Get-Word)), '<style>', ('  .{0} {{ {1}: {2}; }}' -f (Get-Word), (Get-Word), (Get-Word)), '</style>')
        (Get-StyleRow '.html' $lines).Line | Should -Be @(3)
    }
    It 'must-fire: a style block finding names the block in its category' {
        $lines = @('<style>', ('  .{0} {{ {1}: {2}; }}' -f (Get-Word), (Get-Word), (Get-Word)), '</style>')
        $finding = Get-StyleRow '.astro' $lines
        $finding.Category | Should -BeLike 'style-block-*'
        $finding.Disposition | Should -Be @('use-utilities')
    }
    It 'must-fire: the row carries its line' {
        $line = ('<div style="{0}: {1};"></div>' -f (Get-Word), (Get-Word))
        (Get-StyleRow '.cshtml' @(('<p>{0}</p>' -f (Get-Word)), $line)).Raw | Should -Be @($line)
    }
    It 'must-fire: a static style attribute in markup' {
        $finding = Get-StyleRow '.html' @(('<div style="{0}: {1};"></div>' -f (Get-Word), (Get-Word)))
        "$($finding.Category) $($finding.Disposition)" | Should -Be 'style-attribute use-utilities'
    }
    It 'control: markup with no style block or attribute' {
        Get-StyleRow '.html' @(('<div class="{0}">{1}</div>' -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a stylesheet is never read for markup attributes' {
        Get-StyleRow '.css' @(('/* style="{0}: {1};" */' -f (Get-Word), (Get-Word))) | Should -BeNullOrEmpty
    }
}

Describe 'Test-VendoredStylePath' {
    It 'must-skip: a stylesheet under wwwroot\lib' {
        Test-VendoredStylePath -Path ('C:\{0}\wwwroot\lib\{1}\{1}.css' -f (Get-Word), (Get-Word)) | Should -BeTrue
    }
    It 'control: a stylesheet under wwwroot outside lib' {
        Test-VendoredStylePath -Path ('C:\{0}\wwwroot\{1}.css' -f (Get-Word), (Get-Word)) | Should -BeFalse
    }
}

Describe 'Get-ComponentInlineStyleFinding' {
    It 'must-fire: an Angular component inline styles array' {
        $finding = Get-ComponentInlineStyleFinding -Raw ("  styles: ['.{0} {{ {1}: {2}; }}']," -f (Get-Word), (Get-Word), (Get-Word)) -Area 'prod'
        "$($finding.Category) $($finding.Disposition)" | Should -Be 'component-inline-styles use-utilities'
    }
    It 'control: an Angular styleUrl' {
        Get-ComponentInlineStyleFinding -Raw ("  styleUrl: './{0}.component.css'," -f (Get-Word)) -Area 'prod' | Should -BeNullOrEmpty
    }
    It 'control: inline styles in a test file' {
        Get-ComponentInlineStyleFinding -Raw ("  styles: ['.{0} {{ {1}: {2}; }}']," -f (Get-Word), (Get-Word), (Get-Word)) -Area 'test-unit' | Should -BeNullOrEmpty
    }
}
