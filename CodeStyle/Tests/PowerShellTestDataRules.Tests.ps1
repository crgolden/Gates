Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\TestDataRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PowerShellTestDataRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:rel = Get-UppercaseToken

    function Get-SourceLine([string]$Source) { $Source -split '\r?\n' }
    function Get-Found([string]$Source, [switch]$Production) { @(Get-PowerShellTestDataFinding -Lines (Get-SourceLine $Source) -RelPath $script:rel -Production:$Production) }
    function Get-LineOf([string]$Source, [string]$Word) {
        $match, $null = @(Get-SourceLine $Source | Select-String -SimpleMatch $Word)
        $match.LineNumber
    }
    function Get-StringCategory([string]$Word) {
        $category, $null = Get-LiteralDisposition -literal ('"{0}"' -f $Word) -isNumeric $false -relPath $script:rel
        $category
    }
    function Get-NumberCategory([string]$Number) {
        $category, $null = Get-LiteralDisposition -literal $Number -isNumeric $true -relPath $script:rel
        $category
    }
}

Describe 'Get-PowerShellTestDataFinding -Production' {
    It 'must-fire: a quoted value a production function returns' {
        $word = Get-LowercaseToken
        $source = @"
function Get-$(Get-UppercaseToken) {
    '$word'
}
"@
        (Get-Found $source -Production).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'must-fire: a number a production function compares' {
        $number = Get-GeneratedNumber
        $source = @"
function Test-$(Get-UppercaseToken)(`$value) {
    `$value -gt $number
}
"@
        (Get-Found $source -Production).Line | Should -Be @(Get-LineOf $source "$number")
    }
    It 'must-fire: a script-scope assignment made inside a function defines no constant' {
        $word = Get-LowercaseToken
        $source = @"
function Get-$(Get-UppercaseToken) {
    `$script:held = '$word'
}
"@
        (Get-Found $source -Production).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: a script-scope constant definition holds its literals' {
        $word, $number = (Get-LowercaseToken), (Get-GeneratedNumber)
        $source = @"
`$script:$(Get-LowercaseToken) = '$word'
`$script:$(Get-LowercaseToken) = @($number, '$word')
"@
        Get-Found $source -Production | Should -BeNullOrEmpty
    }
    It 'must-fire: a script-scope scriptblock is a function, not a constant' {
        $word = Get-LowercaseToken
        $source = @"
`$script:$(Get-LowercaseToken) = {
    '$word'
}
"@
        (Get-Found $source -Production).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'must-fire: a production here-string outside a constant is one literal' {
        $word = Get-LowercaseToken
        $hereStringOpen, $hereStringClose = "@'", "'@"
        $source = @"
function Get-$(Get-UppercaseToken) {
    $hereStringOpen
$word $(Get-LowercaseToken)
$hereStringClose
}
"@
        (Get-Found $source -Production).Line | Should -Be @(Get-LineOf $source $hereStringOpen)
    }
    It 'control: a top-level assignment to a variable outside script scope defines no constant' {
        $word = Get-LowercaseToken
        $source = @"
`$$(Get-LowercaseToken) = '$word'
"@
        (Get-Found $source -Production).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: a script-scope assignment in a test file is still test data' {
        $word = Get-LowercaseToken
        $source = @"
`$script:$(Get-LowercaseToken) = '$word'
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
}

Describe 'Get-PowerShellTestDataFinding' {
    It 'must-fire: a quoted value a test body assigns' {
        $word = Get-LowercaseToken
        $source = @"
It '$(Get-LowercaseToken)' {
    `$value = '$word'
}
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'must-fire: the quoted value is reported in the category its disposition names' {
        $word = Get-LowercaseToken
        $source = @"
`$value = '$word'
"@
        (Get-Found $source).Category | Should -Be @(Get-StringCategory $word)
    }
    It 'must-fire: a number a test compares' {
        $number = Get-GeneratedNumber
        $source = @"
`$_ -eq $number
"@
        (Get-Found $source).Category | Should -Be @(Get-NumberCategory "$number")
    }
    It 'must-fire: a number that indexes an array' {
        $number = Get-GeneratedNumber
        $source = @"
`$_[$number]
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source "$number")
    }
    It 'must-fire: an expandable string with a word left beside its hole' {
        $word = Get-LowercaseToken
        $source = @"
`$value = "$word-`$_"
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: an expandable string of holes and punctuation' {
        $source = @'
$value = "$_-$_"
'@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: a format template with a word left beside its holes' {
        $word = Get-LowercaseToken
        $source = @'
$value = '{0}-{{0}}' -f $_
'@ -f $word
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: a format template of holes and punctuation' {
        $first, $second = (Get-GeneratedNumber), (Get-GeneratedNumber)
        $source = @"
`$value = '{$first}-{$second}' -f `$_, `$_
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: a single-line string holding source' {
        $word = Get-LowercaseToken
        $source = @"
`$lines = @('$word $(Get-LowercaseToken)($(Get-LowercaseToken)):')
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'must-fire: a quoted value inside a here-string fixture' {
        $word = Get-LowercaseToken
        $source = @"
`$text = @'
`$value = '$word'
'@
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: a here-string fixture whose quoted values are holes' {
        $source = @'
$text = @"
'$_'
"@
'@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'control: a here-string fixture holding no quoted value' {
        $source = @"
`$text = @'
$(Get-LowercaseToken) $(Get-LowercaseToken)
'@
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: a number inside a here-string fixture' {
        $number = Get-GeneratedNumber
        $source = @"
`$text = @'
$(Get-LowercaseToken)($number)
'@
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source "$number")
    }
    It 'must-fire: a number inside a here-string fixture is reported as a number' {
        $number = Get-GeneratedNumber
        $source = @"
`$text = @'
$(Get-LowercaseToken)($number)
'@
"@
        (Get-Found $source).Category | Should -Be @(Get-NumberCategory "$number")
    }
    It 'control: the holes of a here-string format template are no numbers' {
        $source = @"
`$text = @'
$(Get-LowercaseToken)({$(Get-GeneratedNumber)})
'@ -f `$_
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: a Join-Path part outside a dot-source' {
        $word = Get-LowercaseToken
        $source = @"
`$path = Join-Path `$_ '$word.$(Get-LowercaseToken)'
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: a Join-Path part that is a dot-source operand' {
        $source = @"
. (Join-Path `$_ '$(Get-LowercaseToken).$(Get-LowercaseToken)')
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'control: a path that is a dot-source operand on its own' {
        $source = @"
. '$(Get-LowercaseToken).$(Get-LowercaseToken)'
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: a bound handed to a generator' {
        $bound = Get-GeneratedNumber
        $source = @"
`$value = Get-GeneratedNumber -Maximum $bound
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $bound)
    }
    It 'must-fire: a quoted value inside a script block handed to a generator' {
        $word = Get-LowercaseToken
        $source = @"
Get-LowercaseToken -Length { '$word' }
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: the titles of a Describe, a Context and an It' {
        $source = @"
Describe '$(Get-LowercaseToken) $(Get-LowercaseToken)' {
    Context '$(Get-LowercaseToken) $(Get-LowercaseToken)' {
        It '$(Get-LowercaseToken) $(Get-LowercaseToken)' { }
    }
}
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'control: a Should -Because message' {
        $source = @"
`$_ | Should -BeTrue -Because '$(Get-LowercaseToken) $(Get-LowercaseToken)'
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'control: the command a Mock replaces, by position or by name' {
        $source = @"
Mock '$(Get-LowercaseToken)' { }
Mock -CommandName '$(Get-LowercaseToken)' { }
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: a quoted value inside a Mock''s parameter filter' {
        $word = Get-LowercaseToken
        $source = @"
Mock $(Get-UppercaseToken) { } -ParameterFilter { `$_ -eq '$word' }
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: the pattern a here-string fixture is split by' {
        $source = @"
`$_ -split '\r?\n'
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'control: a bareword argument is a name' {
        $source = @"
$(Get-UppercaseToken) -$(Get-UppercaseToken) $(Get-LowercaseToken)
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: a quoted hashtable key' {
        $word = Get-LowercaseToken
        $source = @"
@{ '$word' = `$_ }
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $word)
    }
    It 'control: the arguments of an attribute' {
        $source = @"
param([ValidateSet('$(Get-LowercaseToken)')][string]`$_)
"@
        Get-Found $source | Should -BeNullOrEmpty
    }
    It 'must-fire: two values on one line are one row' {
        $source = @"
`$value = '$(Get-LowercaseToken)' + '$(Get-LowercaseToken)'
"@
        (Get-Found $source).Line | Should -Be @(Get-LineOf $source $source.Trim())
    }
}
