BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\HostOutputRules.ps1')
    function Get-Body([string]$Line) { @("It '$(Get-LowercaseToken)' {", "    $Line", '}') }
    function Get-Found([string]$Line, [bool]$IsTest = $true) { @(Get-HostOutputFinding -Lines (Get-Body -Line $Line) -IsTest $IsTest) }
}

Describe 'Get-HostOutputFinding' {
    It 'must-flag: Out-Host in production code' {
        $found = Get-Found -Line "`$$(Get-LowercaseToken) | Out-Host" -IsTest $false
        $found.Category | Should -Be @($script:unsilencedCategory)
        $found.Disposition | Should -Be @($script:unsilencedDisposition)
        $found.Line | Should -Be @(2)
    }
    It 'must-flag: the oh alias of Out-Host' {
        (Get-Found -Line "`$$(Get-LowercaseToken) | oh").Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: Console WriteLine on the short type name' {
        (Get-Found -Line "[Console]::WriteLine('$(Get-LowercaseToken)')" -IsTest $false).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: Console Write on the full type name' {
        (Get-Found -Line "[System.Console]::Write('$(Get-LowercaseToken)')" -IsTest $false).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through the host interface' {
        (Get-Found -Line "`$Host.UI.WriteLine('$(Get-LowercaseToken)')" -IsTest $false).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through the host interface in other capitals' {
        (Get-Found -Line "`$host.ui.writeErrorLine('$(Get-LowercaseToken)')" -IsTest $false).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a WhatIf switch in a test' {
        $found = Get-Found -Line "Set-$(Get-UppercaseToken) -WhatIf"
        $found.Category | Should -Be @($script:whatIfCategory)
        $found.Disposition | Should -Be @($script:whatIfDisposition)
    }
    It 'must-flag: a WhatIf switch given a value in a test' {
        (Get-Found -Line "Set-$(Get-UppercaseToken) -WhatIf:`$true").Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: a WhatIf switch in other capitals in a test' {
        (Get-Found -Line "Set-$(Get-UppercaseToken) -whatif").Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: the WhatIf preference set in a test' {
        (Get-Found -Line '$WhatIfPreference = $true').Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: the WhatIf preference set through a scope in a test' {
        (Get-Found -Line "`$script:whatIfPreference = '$(Get-LowercaseToken)'").Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: a write through the host interface named through a scope' {
        (Get-Found -Line "`$global:Host.UI.WriteLine('$(Get-LowercaseToken)')" -IsTest $false).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through the Console error stream' {
        (Get-Found -Line "[Console]::Error.WriteLine('$(Get-LowercaseToken)')").Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through a Console stream on the full type name' {
        (Get-Found -Line "[System.Console]::Out.Write('$(Get-LowercaseToken)')" -IsTest $false).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: WhatIf splatted from a hashtable in a test' {
        (Get-Found -Line "`$$(Get-LowercaseToken) = @{ WhatIf = `$true }").Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: WhatIf splatted under a quoted key in other capitals in a test' {
        (Get-Found -Line "Set-$(Get-UppercaseToken) @{ 'whatif' = `$true }").Category | Should -Be @($script:whatIfCategory)
    }
    It 'control: a Console stream member that writes nothing' {
        (Get-Found -Line '[Console]::Out.Flush()' -IsTest $false).Count | Should -Be 0
    }
    It 'control: a write through another type''s stream' {
        (Get-Found -Line "[$(Get-UppercaseToken)]::Out.WriteLine('$(Get-LowercaseToken)')" -IsTest $false).Count | Should -Be 0
    }
    It 'control: a hashtable with no WhatIf key in a test' {
        (Get-Found -Line "`$$(Get-LowercaseToken) = @{ WhatIfLog = `$true }").Count | Should -Be 0
    }
    It 'control: a WhatIf splat in production code is a dry run, not a test' {
        (Get-Found -Line "`$$(Get-LowercaseToken) = @{ WhatIf = `$true }" -IsTest $false).Count | Should -Be 0
    }
    It 'control: loading the rule leaves the WhatIf preference off' {
        $WhatIfPreference | Should -BeFalse
    }
    It 'must-locate: each line once per category, in order' {
        $lines = @("It '$(Get-LowercaseToken)' {", '    [Console]::WriteLine(1); [Console]::Write(2)', "    Set-$(Get-UppercaseToken) -WhatIf", '    $x | Out-Host', '}')
        $found = @(Get-HostOutputFinding -Lines $lines -IsTest $true)
        @($found | Where-Object Category -EQ $script:unsilencedCategory).Line | Should -Be @(2, 4)
        @($found | Where-Object Category -EQ $script:whatIfCategory).Line | Should -Be @(3)
    }
    It 'control: a WhatIf switch in production code is a dry run, not a test' {
        (Get-Found -Line "Set-$(Get-UppercaseToken) -WhatIf" -IsTest $false).Count | Should -Be 0
    }
    It 'control: Write-Host, which a caller silences' {
        (Get-Found -Line "Write-Host '$(Get-LowercaseToken)'" -IsTest $false).Count | Should -Be 0
    }
    It 'control: Write-Information' {
        (Get-Found -Line "Write-Information '$(Get-LowercaseToken)'" -IsTest $false).Count | Should -Be 0
    }
    It 'control: a Console read' {
        (Get-Found -Line '[Console]::ReadLine()' -IsTest $false).Count | Should -Be 0
    }
    It 'control: a host member that writes nothing' {
        (Get-Found -Line '$Host.UI.RawUI.WindowTitle' -IsTest $false).Count | Should -Be 0
    }
    It 'control: a Write method on another type' {
        (Get-Found -Line "[$(Get-UppercaseToken)]::WriteLine('$(Get-LowercaseToken)')" -IsTest $false).Count | Should -Be 0
    }
    It 'control: a write method of another variable''s UI' {
        (Get-Found -Line "`$$(Get-LowercaseToken).UI.WriteLine('$(Get-LowercaseToken)')" -IsTest $false).Count | Should -Be 0
    }
    It 'control: Out-Host named as a mock target' {
        (Get-Found -Line 'Mock Out-Host { }').Count | Should -Be 0
    }
    It 'control: Out-Host inside a string' {
        (Get-Found -Line '$text = ''$x | Out-Host''' -IsTest $false).Count | Should -Be 0
    }
    It 'control: a WhatIf switch inside a string in a test' {
        (Get-Found -Line "`$text = 'Set-$(Get-UppercaseToken) -WhatIf'").Count | Should -Be 0
    }
    It 'control: an environment variable named like the WhatIf preference' {
        (Get-Found -Line "`$env:WhatIfPreference = '$(Get-LowercaseToken)'").Count | Should -Be 0
    }
    It 'control: the WhatIf preference read in a test' {
        (Get-Found -Line '$dry = $WhatIfPreference').Count | Should -Be 0
    }
    It 'control: another parameter that starts like WhatIf' {
        (Get-Found -Line "Set-$(Get-UppercaseToken) -WhatIfLog").Count | Should -Be 0
    }
}
