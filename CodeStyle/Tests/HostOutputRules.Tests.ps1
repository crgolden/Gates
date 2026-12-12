Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\HostOutputRules.ps1')
    function Get-Body([string]$Line) {
        $open = @"
It '$(Get-LowercaseToken)' {
"@
        @($open, $Line, '}')
    }
    function Get-Found([string]$Line, [bool]$IsTest = $true) { @(Get-HostOutputFinding -Lines (Get-Body -Line $Line) -IsTest $IsTest) }
    function Get-CommandName { "$(Get-UppercaseToken)-$(Get-UppercaseToken)" }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-Last([object[]]$Items) {
        $last = $null
        foreach ($item in $Items) { $last = $item }
        $last
    }
    function Get-LineNumber([string[]]$Lines, [string]$Line) {
        $through = foreach ($each in $Lines) {
            $each
            if ($each -ceq $Line) { break }
        }
        @($through).Count
    }
}

Describe 'Get-HostOutputFinding' {
    BeforeEach {
        $script:console, $script:fullConsole = (Get-First $script:consoleTypes), (Get-Last $script:consoleTypes)
        $script:writeLine = "$($script:writeMemberPrefix)$(Get-UppercaseToken)"
        $script:hostUi = "$($script:hostVariableName).$($script:hostInterfaceMember)"
    }
    It 'must-flag: Out-Host in production code' {
        $line = @"
`$$(Get-LowercaseToken) | $(Get-First $script:hostOutCommands)
"@
        $lines = Get-Body -Line $line
        $found = @(Get-HostOutputFinding -Lines $lines -IsTest $false)
        $found.Category | Should -Be @($script:unsilencedCategory)
        $found.Disposition | Should -Be @($script:unsilencedDisposition)
        $found.Line | Should -Be @(Get-LineNumber $lines $line)
    }
    It 'must-flag: the oh alias of Out-Host' {
        (Get-Found -Line @"
`$$(Get-LowercaseToken) | $(Get-Last $script:hostOutCommands)
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: Console WriteLine on the short type name' {
        (Get-Found -IsTest $false -Line @"
[$($script:console)]::$($script:writeLine)('$(Get-LowercaseToken)')
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: Console Write on the full type name' {
        (Get-Found -IsTest $false -Line @"
[$($script:fullConsole)]::$($script:writeMemberPrefix)('$(Get-LowercaseToken)')
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through the host interface' {
        (Get-Found -IsTest $false -Line @"
`$$($script:hostUi).$($script:writeLine)('$(Get-LowercaseToken)')
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through the host interface in other capitals' {
        (Get-Found -IsTest $false -Line @"
`$$($script:hostUi.ToLowerInvariant()).$($script:writeMemberPrefix.ToLowerInvariant())$(Get-UppercaseToken)('$(Get-LowercaseToken)')
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a WhatIf switch in a test' {
        $found = Get-Found -Line @"
$(Get-CommandName) -$($script:whatIfParameterName)
"@
        $found.Category | Should -Be @($script:whatIfCategory)
        $found.Disposition | Should -Be @($script:whatIfDisposition)
    }
    It 'must-flag: a WhatIf switch given a value in a test' {
        (Get-Found -Line @"
$(Get-CommandName) -$($script:whatIfParameterName):`$true
"@).Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: a WhatIf switch in other capitals in a test' {
        (Get-Found -Line @"
$(Get-CommandName) -$($script:whatIfParameterName.ToLowerInvariant())
"@).Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: the WhatIf preference set in a test' {
        (Get-Found -Line @"
`$$($script:whatIfPreferenceName) = `$true
"@).Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: the WhatIf preference set through a scope in a test' {
        (Get-Found -Line @"
`$script:$($script:whatIfPreferenceName.ToLowerInvariant()) = '$(Get-LowercaseToken)'
"@).Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: a write through the host interface named through a scope' {
        (Get-Found -IsTest $false -Line @"
`$global:$($script:hostUi).$($script:writeLine)('$(Get-LowercaseToken)')
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through the Console error stream' {
        (Get-Found -Line @"
[$($script:console)]::Error.$($script:writeLine)('$(Get-LowercaseToken)')
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: a write through a Console stream on the full type name' {
        (Get-Found -IsTest $false -Line @"
[$($script:fullConsole)]::Out.$($script:writeMemberPrefix)('$(Get-LowercaseToken)')
"@).Category | Should -Be @($script:unsilencedCategory)
    }
    It 'must-flag: WhatIf splatted from a hashtable in a test' {
        (Get-Found -Line @"
`$$(Get-LowercaseToken) = @{ $($script:whatIfParameterName) = `$true }
"@).Category | Should -Be @($script:whatIfCategory)
    }
    It 'must-flag: WhatIf splatted under a quoted key in other capitals in a test' {
        (Get-Found -Line @"
$(Get-CommandName) @{ '$($script:whatIfParameterName.ToLowerInvariant())' = `$true }
"@).Category | Should -Be @($script:whatIfCategory)
    }
    It 'control: a Console stream member that writes nothing' {
        (Get-Found -IsTest $false -Line @"
[$($script:console)]::Out.Flush()
"@) | Should -BeNullOrEmpty
    }
    It 'control: a write through another type''s stream' {
        (Get-Found -IsTest $false -Line @"
[$(Get-UppercaseToken)]::Out.$($script:writeLine)('$(Get-LowercaseToken)')
"@) | Should -BeNullOrEmpty
    }
    It 'control: a hashtable with no WhatIf key in a test' {
        (Get-Found -Line @"
`$$(Get-LowercaseToken) = @{ $($script:whatIfParameterName)$(Get-UppercaseToken) = `$true }
"@) | Should -BeNullOrEmpty
    }
    It 'control: a WhatIf splat in production code is a dry run, not a test' {
        (Get-Found -IsTest $false -Line @"
`$$(Get-LowercaseToken) = @{ $($script:whatIfParameterName) = `$true }
"@) | Should -BeNullOrEmpty
    }
    It 'control: loading the rule leaves the WhatIf preference off' {
        $WhatIfPreference | Should -BeFalse
    }
    It 'must-locate: each line once per category, in order' {
        $open = @"
It '$(Get-LowercaseToken)' {
"@
        $writes = @"
    [$($script:console)]::$($script:writeLine)($(Get-GeneratedNumber)); [$($script:console)]::$($script:writeMemberPrefix)($(Get-GeneratedNumber))
"@
        $whatIf = @"
    $(Get-CommandName) -$($script:whatIfParameterName)
"@
        $outHost = @"
    `$$(Get-LowercaseToken) | $(Get-First $script:hostOutCommands)
"@
        $lines = @($open, $writes, $whatIf, $outHost, '}')
        $found = @(Get-HostOutputFinding -Lines $lines -IsTest $true)
        @($found | Where-Object Category -EQ $script:unsilencedCategory).Line | Should -Be @((Get-LineNumber $lines $writes), (Get-LineNumber $lines $outHost))
        @($found | Where-Object Category -EQ $script:whatIfCategory).Line | Should -Be @(Get-LineNumber $lines $whatIf)
    }
    It 'control: a WhatIf switch in production code is a dry run, not a test' {
        (Get-Found -IsTest $false -Line @"
$(Get-CommandName) -$($script:whatIfParameterName)
"@) | Should -BeNullOrEmpty
    }
    It 'control: Write-Host, which a caller silences' {
        (Get-Found -IsTest $false -Line @"
Write-Host '$(Get-LowercaseToken)'
"@) | Should -BeNullOrEmpty
    }
    It 'control: Write-Information' {
        (Get-Found -IsTest $false -Line @"
Write-Information '$(Get-LowercaseToken)'
"@) | Should -BeNullOrEmpty
    }
    It 'control: a Console read' {
        (Get-Found -IsTest $false -Line @"
[$($script:console)]::ReadLine()
"@) | Should -BeNullOrEmpty
    }
    It 'control: a host member that writes nothing' {
        (Get-Found -IsTest $false -Line @"
`$$($script:hostUi).RawUI.WindowTitle
"@) | Should -BeNullOrEmpty
    }
    It 'control: a Write method on another type' {
        (Get-Found -IsTest $false -Line @"
[$(Get-UppercaseToken)]::$($script:writeLine)('$(Get-LowercaseToken)')
"@) | Should -BeNullOrEmpty
    }
    It 'control: a write method of another variable''s UI' {
        (Get-Found -IsTest $false -Line @"
`$$(Get-LowercaseToken).$($script:hostInterfaceMember).$($script:writeLine)('$(Get-LowercaseToken)')
"@) | Should -BeNullOrEmpty
    }
    It 'control: Out-Host named as a mock target' {
        (Get-Found -Line @"
Mock $(Get-First $script:hostOutCommands) { }
"@) | Should -BeNullOrEmpty
    }
    It 'control: Out-Host inside a string' {
        (Get-Found -IsTest $false -Line @"
`$$(Get-LowercaseToken) = '`$$(Get-LowercaseToken) | $(Get-First $script:hostOutCommands)'
"@) | Should -BeNullOrEmpty
    }
    It 'control: a WhatIf switch inside a string in a test' {
        (Get-Found -Line @"
`$$(Get-LowercaseToken) = '$(Get-CommandName) -$($script:whatIfParameterName)'
"@) | Should -BeNullOrEmpty
    }
    It 'control: an environment variable named like the WhatIf preference' {
        (Get-Found -Line @"
`$env:$($script:whatIfPreferenceName) = '$(Get-LowercaseToken)'
"@) | Should -BeNullOrEmpty
    }
    It 'control: the WhatIf preference read in a test' {
        (Get-Found -Line @"
`$$(Get-LowercaseToken) = `$$($script:whatIfPreferenceName)
"@) | Should -BeNullOrEmpty
    }
    It 'control: another parameter that starts like WhatIf' {
        (Get-Found -Line @"
$(Get-CommandName) -$($script:whatIfParameterName)$(Get-UppercaseToken)
"@) | Should -BeNullOrEmpty
    }
}
