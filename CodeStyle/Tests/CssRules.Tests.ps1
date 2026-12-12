Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\CssRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-Css([string]$Css) { @(Get-CssRuleFourteenRow -css $Css -firstLine $script:cssFirstLine) }
    function Get-Word { Get-LowercaseToken }
    function Get-Number { Get-GeneratedNumber }
    function Get-StyleRow([string]$Extension, [string]$Text) { @(Get-StyleFileFinding -Extension $Extension -Text $Text) }
    function Get-MarkupExtension { Get-First @(Get-MarkupScanExtension | Where-Object { $_ -ne $script:cssExtension }) }
    function Get-Property { "$($script:customPropertyMark)$(Get-Word)" }
    function Get-Declaration { "$(Get-Word): $(Get-Word);" }
    function Get-LineNumber([string]$Text, [string]$Line) {
        $through = foreach ($each in @($Text -split "`r?`n")) {
            $each
            if ($each -ceq $Line) { break }
        }
        @($through).Count
    }
    function Get-SchemeBlock([string]$Declaration) {
        @"
$($script:mediaRule) ($($script:colorSchemeFeature): $(Get-First $script:colorSchemes)) {
  $($script:rootSelector) {
    $Declaration
  }
}
"@
    }
    function Get-BaseLayer([string]$Selector, [string]$Declaration = (Get-Declaration)) {
        @"
$($script:baseLayerBlock) {
  $Selector {
    $Declaration
  }
}
"@
    }
    $script:canvas = Get-Property
    $script:rebound = Get-Property
    $script:theme = @"
$($script:themeRule) {
  $($script:canvas): $(Get-Word)($(Get-Number) $(Get-Number));
  $($script:rebound): $(Get-Word)($(Get-Number) $(Get-Number));
}

"@
}

Describe 'Get-CssRuleFourteenRow: the framework configuration it exempts' {
    It 'control: a top-level @import' {
        Get-Css @"
@$(Get-Word) '$(Get-Word)';
"@ | Should -BeNullOrEmpty
    }
    It 'control: a daisyUI theme plugin token' {
        Get-Css @"
$($script:pluginRule) "$(Get-Word)/$(Get-Word)" {
  $(Get-Property): $(Get-Number);
}
"@ | Should -BeNullOrEmpty
    }
    It 'control: an @theme token' {
        Get-Css $script:theme | Should -BeNullOrEmpty
    }
    It 'control: an @font-face descriptor' {
        Get-Css @"
$($script:fontFaceRule) {
  $(Get-Word): '$(Get-Word) $(Get-Word)';
}
"@ | Should -BeNullOrEmpty
    }
    It 'control: a colour scheme re-binding an @theme name' {
        Get-Css ($script:theme + (Get-SchemeBlock -Declaration "$($script:canvas): $(Get-Word)($(Get-Number));")) | Should -BeNullOrEmpty
    }
}

Describe 'Get-CssRuleFourteenRow: custom properties' {
    It 'must-fire: a colour scheme minting a name @theme never defines' {
        $minted = "$(Get-Property): $(Get-Word)($(Get-Number));"
        $text = $script:theme + (Get-SchemeBlock -Declaration $minted)
        $rows = Get-Css $text
        $rows.Disposition | Should -Be $script:moveToThemeDisposition
        $rows.Line | Should -Be (Get-LineNumber -Text $text -Line "    $minted")
    }
    It 'must-fire: a colour scheme aliasing an @theme name through var()' {
        (Get-Css ($script:theme + (Get-SchemeBlock -Declaration "$($script:rebound): $($script:varFunction)$($script:canvas));"))).Category |
            Should -Be $script:customPropertyCategory
    }
    It 'must-fire: a custom property on :root outside a colour scheme' {
        (Get-Css @"
$($script:rootSelector) {
  $(Get-Property): $(Get-Number)$(Get-Word);
}
"@).Disposition | Should -Be $script:moveToThemeDisposition
    }
}

Describe 'Get-CssRuleFourteenRow: @layer base allows type selectors only' {
    It 'control: a type selector' {
        Get-Css (Get-BaseLayer -Selector (Get-Word) -Declaration "$(Get-Word): $($script:varFunction)$(Get-Property));") | Should -BeNullOrEmpty
    }
    It 'control: a type selector with an attribute and a pseudo-class' {
        Get-Css (Get-BaseLayer -Selector "$(Get-Word)[$(Get-Word)='$(Get-Word)']:$(Get-Word)") | Should -BeNullOrEmpty
    }
    It 'must-fire: a selector naming a class inside :not()' {
        $selector = @"
$(Get-Word):not(.$(Get-Word))
"@
        (Get-Css (Get-BaseLayer -Selector $selector)).Category | Should -Be @($script:authoredDeclarationCategory)
    }
    It 'must-fire: a universal selector' {
        (Get-Css (Get-BaseLayer -Selector "*::$(Get-Word)")).Category | Should -Be @($script:authoredDeclarationCategory)
    }
    It 'must-fire: a descendant combinator' {
        (Get-Css (Get-BaseLayer -Selector "$(Get-Word) $(Get-Word)")).Category | Should -Be @($script:authoredDeclarationCategory)
    }
    It 'must-fire: a class selector' {
        (Get-Css (Get-BaseLayer -Selector ".$(Get-Word)")).Category | Should -Be $script:authoredDeclarationCategory
    }
}

Describe 'Get-CssRuleFourteenRow: authored styling and the parse' {
    It 'must-fire: an @layer components primitive' {
        (Get-Css @"
$($script:layerRule) $(Get-Word) {
  .$(Get-Word) {
    $(Get-Declaration)
  }
}
"@).Disposition | Should -Be $script:useUtilitiesDisposition
    }
    It 'must-fire: an authored @utility' {
        (Get-Css @"
$($script:utilityRule) $(Get-Word) {
  $(Get-Word): $(Get-Number);
}
"@).Category | Should -Be $script:authoredUtilityCategory
    }
    It 'must-fire: authored @keyframes' {
        (Get-Css @"
$($script:keyframesRule) $(Get-Word) {
  $(Get-Word) {
    $(Get-Word): $(Get-Word)($(Get-Number)$(Get-Word));
  }
}
"@).Category | Should -Be $script:authoredKeyframesCategory
    }
    It 'control: a closing brace inside a quoted value ends no block' {
        $rows = Get-Css (Get-BaseLayer -Selector "$(Get-Word)::$(Get-Word)" -Declaration @"
$(Get-Word): '}';
    $(Get-Word): $($script:varFunction)$(Get-Property));
"@)
        $rows | Should -BeNullOrEmpty
    }
    It 'control: a rule inside a comment' {
        Get-Css @"
/* $(Get-Word) { $(Get-Declaration) }
   $(Get-Word) */
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: the declaration after a comment, on its own line' {
        $text = @"
/* $(Get-Word) { $(Get-Declaration) }
   $(Get-Word) */
.$(Get-Word) { $(Get-Word): $(Get-Number); }
"@
        (Get-Css $text).Line | Should -Be @(@($text -split "`r?`n").Count)
    }
    It 'must-fire: a top-level statement outside any block' {
        (Get-Css (Get-Declaration)).Category | Should -Be $script:authoredStatementCategory
    }
}

Describe 'Test-StyleAttribute' {
    It 'must-fire: a static style attribute' {
        $tag = Get-Word
        Test-StyleAttribute -Line @"
<$tag $(Get-Word)="$(Get-Word)" $($script:styleAttributeName)="$(Get-Word): $(Get-Number)$(Get-Word);"></$tag>
"@ | Should -BeTrue
    }
    It 'control: an Angular style.x property binding' {
        Test-StyleAttribute -Line @"
<$(Get-Word) [$($script:styleAttributeName).$(Get-Word).$(Get-Word)]="$(Get-Word)" $(Get-Word)="$(Get-Word)">
"@ | Should -BeFalse
    }
    It 'control: an Angular attr.style attribute binding' {
        $tag = Get-Word
        Test-StyleAttribute -Line @"
<$tag [$(Get-Word).$($script:styleAttributeName)]="$(Get-Word)">$(Get-Word)</$tag>
"@ | Should -BeFalse
    }
    It 'control: an empty style attribute' {
        $tag = Get-Word
        Test-StyleAttribute -Line @"
<$tag $($script:styleAttributeName)="">$(Get-Word)</$tag>
"@ | Should -BeFalse
    }
    It 'control: an attribute whose name only ends in style' {
        $tag = Get-Word
        Test-StyleAttribute -Line @"
<$tag $(Get-Word)-$($script:styleAttributeName)="$(Get-Word)">$(Get-Word)</$tag>
"@ | Should -BeFalse
    }
    It 'control: an Astro style expression' {
        $tag = Get-Word
        Test-StyleAttribute -Line @"
<$tag $($script:styleAttributeName)={{ $(Get-Word): $(Get-Word) }}></$tag>
"@ | Should -BeFalse
    }
}

Describe 'Get-StyleFileFinding' {
    It 'must-fire: a declaration in a component stylesheet' {
        (Get-StyleRow -Extension $script:cssExtension -Text @"
.$(Get-Word) {
  $(Get-Declaration)
}
"@).Disposition | Should -Be @($script:useUtilitiesDisposition)
    }
    It 'must-fire: a stylesheet finding keeps the parser category' {
        (Get-StyleRow -Extension $script:cssExtension -Text @"
$($script:utilityRule) $(Get-Word) {
  $(Get-Declaration)
}
"@).Category | Should -Be @($script:authoredUtilityCategory)
    }
    It 'must-fire: a declaration inside a style block, on its own line of the page' {
        $rule = "  .$(Get-Word) { $(Get-Declaration) }"
        $text = @"
<p>$(Get-Word)</p>
<$($script:styleAttributeName)>
$rule
</$($script:styleAttributeName)>
"@
        (Get-StyleRow -Extension (Get-MarkupExtension) -Text $text).Line | Should -Be @(Get-LineNumber -Text $text -Line $rule)
    }
    It 'must-fire: a style block finding names the block in its category' {
        $finding = Get-StyleRow -Extension (Get-MarkupExtension) -Text @"
<$($script:styleAttributeName)>
  .$(Get-Word) { $(Get-Declaration) }
</$($script:styleAttributeName)>
"@
        $finding.Category | Should -Be @($script:styleBlockCategoryFormat -f $script:authoredDeclarationCategory)
        $finding.Disposition | Should -Be @($script:useUtilitiesDisposition)
    }
    It 'must-fire: the row carries its line' {
        $tag = Get-Word
        $line = @"
<$tag $($script:styleAttributeName)="$(Get-Declaration)"></$tag>
"@
        (Get-StyleRow -Extension (Get-MarkupExtension) -Text (@("<$tag>$(Get-Word)</$tag>", $line) -join "`n")).Raw | Should -Be @($line)
    }
    It 'must-fire: a static style attribute in markup' {
        $tag = Get-Word
        $finding = Get-StyleRow -Extension (Get-MarkupExtension) -Text @"
<$tag $($script:styleAttributeName)="$(Get-Declaration)"></$tag>
"@
        $finding.Category | Should -Be @($script:styleAttributeCategory)
        $finding.Disposition | Should -Be @($script:useUtilitiesDisposition)
    }
    It 'control: markup with no style block or attribute' {
        $tag = Get-Word
        Get-StyleRow -Extension (Get-MarkupExtension) -Text @"
<$tag $(Get-Word)="$(Get-Word)">$(Get-Word)</$tag>
"@ | Should -BeNullOrEmpty
    }
    It 'control: a stylesheet is never read for markup attributes' {
        Get-StyleRow -Extension $script:cssExtension -Text @"
/* $($script:styleAttributeName)="$(Get-Declaration)" */
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Test-VendoredStylePath' {
    BeforeAll {
        $script:webRoot = Join-Path (Join-Path $TestDrive (Get-Word)) $script:webRootFolder
    }
    It 'must-skip: a stylesheet under wwwroot\lib' {
        $package = Get-Word
        Test-VendoredStylePath -Path (Join-Path (Join-Path (Join-Path $script:webRoot $script:libraryFolder) $package) "$package$($script:cssExtension)") | Should -BeTrue
    }
    It 'control: a stylesheet under wwwroot outside lib' {
        Test-VendoredStylePath -Path (Join-Path $script:webRoot "$(Get-Word)$($script:cssExtension)") | Should -BeFalse
    }
}

Describe 'Get-ComponentInlineStyleFinding' {
    BeforeAll {
        $script:inlineStyles = @"
  $($script:inlineStylesKey): ['.$(Get-Word) { $(Get-Declaration) }'],
"@
    }
    It 'must-fire: an Angular component inline styles array' {
        $finding = Get-ComponentInlineStyleFinding -Raw $script:inlineStyles -Area $script:scanProductionArea
        $finding.Category | Should -Be $script:componentInlineStylesCategory
        $finding.Disposition | Should -Be $script:useUtilitiesDisposition
    }
    It 'control: an Angular styleUrl' {
        Get-ComponentInlineStyleFinding -Area $script:scanProductionArea -Raw @"
  $($script:styleAttributeName)$(Get-UppercaseToken): './$(Get-Word)$($script:cssExtension)',
"@ | Should -BeNullOrEmpty
    }
    It 'control: inline styles in a test file' {
        Get-ComponentInlineStyleFinding -Raw $script:inlineStyles -Area $script:scanUnitArea | Should -BeNullOrEmpty
    }
}
