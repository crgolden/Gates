Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LocalRunRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LocalRunRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    $script:repo = Get-UppercaseToken
    function Get-Word { Get-LowercaseToken }
    function Get-RootRow([string]$Name, [string[]]$Lines) {
        @(Get-LocalRunFileFinding -RelPath (Join-Path $script:repo $Name) -Name $Name -Lines $Lines)
    }
    function Get-NestedPath([string]$Name) { Join-Path (Join-Path $script:repo (Get-Word)) $Name }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-MatchLineNumber([string[]]$Lines, [string]$Pattern) {
        $through = foreach ($each in $Lines) {
            $each
            if ($each -match $Pattern) { break }
        }
        @($through).Count
    }
    function Get-ScriptsBlock([string[]]$Scripts) {
        $open = @"
{
  "$(Get-Word)": "$(Get-Word)",
  "$($script:scriptsKey)": {
"@
        $close = @"
  }
}
"@
        @($open -split "`r?`n") + $Scripts + @($close -split "`r?`n")
    }
    function Get-CiScript {
        @"
    "$(Get-Word)$($script:ciScriptSuffix)": "$(Get-Word)"
"@
    }
    function Get-AngularConfiguration([string]$Name) {
        $text = @"
{
  "$(Get-Word)": {
    "$Name": {
    }
  }
}
"@
        @($text -split "`r?`n")
    }
}

Describe 'Get-LocalRunFileFinding: a local gate script' {
    It 'must-fire: a local gate setting CI' {
        (Get-RootRow $script:gateScriptName @"
`$env:$($script:ciVariable) = '$(Get-Word)'
"@).Disposition | Should -Be @($script:removeDisposition)
    }
    It 'control: a local gate setting another variable' {
        Get-RootRow $script:gateScriptName @"
`$env:$(Get-UppercaseToken) = '$(Get-Word)'
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: a local gate running under another environment' {
        (Get-RootRow $script:gateScriptName @"
`$env:$($script:hostEnvironmentVariable) = '$(Get-UppercaseToken)'
"@).Disposition | Should -Be @($script:useDevelopmentDisposition)
    }
    It 'control: a local gate running under Development' {
        Get-RootRow $script:gateScriptName @"
`$env:$($script:hostEnvironmentVariable) = '$($script:developmentEnvironment)'
"@ | Should -BeNullOrEmpty
    }
    It 'control: a commented-out CI assignment' {
        Get-RootRow $script:gateScriptName @"
$($script:hashCommentMark) `$env:$($script:ciVariable) = '$(Get-Word)'
"@ | Should -BeNullOrEmpty
    }
    It 'control: a gate script below the repo root' {
        Get-LocalRunFileFinding -RelPath (Get-NestedPath $script:gateScriptName) -Name $script:gateScriptName -Lines @"
`$env:$($script:ciVariable) = '$(Get-Word)'
"@ | Should -BeNullOrEmpty
    }
    It 'must-fire: the row names the line' {
        $lines = @(@"
`$env:$(Get-UppercaseToken) = '$(Get-Word)'
"@, @"
`$env:$($script:ciVariable) = '$(Get-Word)'
"@)
        (Get-RootRow $script:gateScriptName $lines).Line | Should -Be @($lines.Count)
    }
}

Describe 'Get-LocalRunFileFinding: a gate manifest' {
    It 'must-fire: a gate manifest step setting CI' {
        $finding = Get-RootRow $script:gateManifestName @"
        @{ Name = '$(Get-Word)'; Environment = @{ $($script:ciVariable) = '$(Get-Word)' } }
"@
        $finding.Category | Should -Be $script:gateSetsCiCategory
        $finding.Disposition | Should -Be $script:removeDisposition
    }
    It 'must-fire: a gate manifest step running under another environment' {
        $finding = Get-RootRow $script:gateManifestName @"
        @{ Environment = @{ $($script:hostEnvironmentVariable) = '$(Get-UppercaseToken)' } }
"@
        $finding.Category | Should -Be $script:gateEnvironmentCategory
        $finding.Disposition | Should -Be $script:useDevelopmentDisposition
    }
    It 'control: a gate manifest running under Development' {
        Get-RootRow $script:gateManifestName @"
    Environment = @{ $($script:hostEnvironmentVariable) = '$($script:developmentEnvironment)'; $(Get-UppercaseToken) = '$(Get-Word)' }
"@ | Should -BeNullOrEmpty
    }
    It 'control: a key ending in CI' {
        Get-RootRow $script:gateManifestName @"
    Environment = @{ $(Get-UppercaseToken)$($script:ciVariable) = '$(Get-Word)' }
"@ | Should -BeNullOrEmpty
    }
    It 'control: a gate manifest below the repo root' {
        Get-LocalRunFileFinding -RelPath (Get-NestedPath $script:gateManifestName) -Name $script:gateManifestName -Lines @"
    Environment = @{ $($script:ciVariable) = '$(Get-Word)' }
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-LocalRunFileFinding: package scripts' {
    It 'must-fire: a script named for CI' {
        (Get-RootRow $script:packageManifestName (Get-ScriptsBlock @(Get-CiScript))).Disposition | Should -Be @($script:renameToE2eDisposition)
    }
    It 'must-fire: a script running the ci configuration' {
        (Get-RootRow $script:packageManifestName (Get-ScriptsBlock @(@"
    "$(Get-Word)": "$(Get-Word) $(Get-Word) $($script:configurationOption) $($script:ciConfiguration)"
"@))).Disposition | Should -Be @($script:useE2eConfigurationDisposition)
    }
    It 'control: a script neither named for CI nor running its configuration' {
        Get-RootRow $script:packageManifestName (Get-ScriptsBlock @(@"
    "$(Get-Word)": "$(Get-Word) $(Get-Word) $($script:configurationOption)=$(Get-Word)"
"@)) | Should -BeNullOrEmpty
    }
    It 'control: a key outside the scripts block' {
        Get-RootRow $script:packageManifestName @('{', (Get-CiScript), '}') | Should -BeNullOrEmpty
    }
    It 'control: a configuration whose name only starts with ci' {
        Get-RootRow $script:packageManifestName (Get-ScriptsBlock @(@"
    "$(Get-Word)": "$(Get-Word) $(Get-Word) $($script:configurationOption)=$($script:ciConfiguration)-$(Get-Word)"
"@)) | Should -BeNullOrEmpty
    }
    It 'must-fire: a package below the repo root is still read' {
        $rows = Get-LocalRunFileFinding -RelPath (Get-NestedPath $script:packageManifestName) -Name $script:packageManifestName -Lines (Get-ScriptsBlock @(Get-CiScript))
        @($rows).Disposition | Should -Be @($script:renameToE2eDisposition)
    }
}

Describe 'Get-LocalRunFileFinding: Angular and environment files' {
    It 'must-fire: an Angular configuration named ci' {
        $lines = Get-AngularConfiguration -Name $script:ciConfiguration
        $expected = Get-MatchLineNumber $lines $script:angularCiPattern
        (Get-RootRow $script:angularManifestName $lines).Line | Should -Be @($expected)
    }
    It 'must-fire: the ci Angular configuration asks for the e2e configuration' {
        (Get-RootRow $script:angularManifestName (Get-AngularConfiguration -Name $script:ciConfiguration)).Disposition | Should -Be @($script:useE2eConfigurationDisposition)
    }
    It 'control: an Angular configuration named otherwise' {
        Get-RootRow $script:angularManifestName (Get-AngularConfiguration -Name (Get-Word)) | Should -BeNullOrEmpty
    }
    It 'must-fire: an environment file named for CI' {
        $finding = Get-RootRow $script:ciEnvironmentFileName @"
export const $(Get-Word) = { $(Get-Word): true };
"@
        $finding.Category | Should -Be $script:environmentFileCiCategory
        $finding.Disposition | Should -Be $script:useE2eEnvironmentDisposition
    }
    It 'control: an environment file named otherwise' {
        Get-RootRow (Get-Word) @"
export const $(Get-Word) = { $(Get-Word): true };
"@ | Should -BeNullOrEmpty
    }
}

Describe 'Get-LocalRunFileFinding: where CI is the runner itself' {
    It 'control: a local-run file under .github' {
        $rel = Join-Path (Join-Path (Join-Path $script:repo $script:workflowFolder) (Get-Word)) $script:packageManifestName
        Get-LocalRunFileFinding -RelPath $rel -Name $script:packageManifestName -Lines (Get-ScriptsBlock @(Get-CiScript)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-LocalRunFileFinding: a test runner config' {
    BeforeAll {
        function Get-RunnerConfigName { "$(Get-First $script:testRunnerConfigs)$($script:testRunnerConfigMark)$(Get-First $script:scriptExtensions)" }
        function Get-StrictnessLine([string]$Read) {
            @'
    {0}: {1},
'@ -f (Get-First $script:runnerStrictnessKeys), $Read
        }
        function Get-EnvRead([string]$Name) {
            @'
!process.env.{0}
'@ -f $Name
        }
    }
    It 'must-fire: a strictness key read from process.env.CI' {
        (Get-RootRow -Name (Get-RunnerConfigName) -Lines @(Get-StrictnessLine (Get-EnvRead $script:ciVariable))).Category | Should -Be $script:runnerKeyedOnCiCategory
    }
    It 'must-fire: a strictness key read through a bracket' {
        $read = @'
!!process.env['{0}']
'@ -f $script:ciVariable
        (Get-RootRow -Name (Get-RunnerConfigName) -Lines @(Get-StrictnessLine $read)).Category | Should -Be @($script:runnerKeyedOnCiCategory)
    }
    It 'control: a strictness key held as a constant' {
        Get-RootRow -Name (Get-RunnerConfigName) -Lines @(Get-StrictnessLine ([string]$true).ToLowerInvariant()) | Should -BeNullOrEmpty
    }
    It 'control: another key read from process.env.CI' {
        $line = @'
    {0}: {1},
'@ -f (Get-Word), (Get-EnvRead $script:ciVariable)
        Get-RootRow -Name (Get-RunnerConfigName) -Lines @($line) | Should -BeNullOrEmpty
    }
    It 'control: a variable whose name only starts with CI' {
        Get-RootRow -Name (Get-RunnerConfigName) -Lines @(Get-StrictnessLine (Get-EnvRead "$($script:ciVariable)$(Get-UppercaseToken)")) | Should -BeNullOrEmpty
    }
    It 'must-select: a runner config by name' {
        Test-LocalRunFile -File ([IO.FileInfo](Join-Path $TestDrive (Get-RunnerConfigName))) | Should -BeTrue
    }
}

Describe 'Test-LocalRunFile' {
    It 'must-select: the local-run file <_>' -ForEach @($script:localRunFileNames) {
        Test-LocalRunFile -File ([IO.FileInfo](Join-Path $TestDrive $_)) | Should -BeTrue
    }
    It 'control: any other file name' {
        Test-LocalRunFile -File ([IO.FileInfo](Join-Path $TestDrive (Get-Word))) | Should -BeFalse
    }
}
