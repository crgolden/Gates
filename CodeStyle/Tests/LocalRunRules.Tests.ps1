BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LocalRunRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    $script:repo = Get-UppercaseToken
    function Get-Word { Get-LowercaseToken }
    function Get-RootRow([string]$Name, [string[]]$Lines) {
        @(Get-LocalRunFileFinding -RelPath "$script:repo\$Name" -Name $Name -Lines $Lines)
    }
    function Get-ScriptsBlock([string[]]$Scripts) {
        @('{', ('  "name": "{0}",' -f (Get-Word)), '  "scripts": {') + $Scripts + @('  }', '}')
    }
}

Describe 'Get-LocalRunFileFinding: a local gate script' {
    It 'must-fire: a local gate setting CI' {
        (Get-RootRow 'gate.ps1' @(("`$env:CI = '{0}'" -f (Get-Word)))).Disposition | Should -Be @('remove')
    }
    It 'control: a local gate pinning TZ' {
        Get-RootRow 'gate.ps1' @(("`$env:TZ = '{0}'" -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a local gate running under another environment' {
        (Get-RootRow 'gate.ps1' @(("`$env:ASPNETCORE_ENVIRONMENT = '{0}'" -f (Get-UppercaseToken)))).Disposition | Should -Be @('use-development')
    }
    It 'control: a local gate running under Development' {
        Get-RootRow 'gate.ps1' @("`$env:ASPNETCORE_ENVIRONMENT = 'Development'") | Should -BeNullOrEmpty
    }
    It 'control: a commented-out CI assignment' {
        Get-RootRow 'gate.ps1' @(("# `$env:CI = '{0}'" -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a gate script below the repo root' {
        $rel = "$script:repo\$(Get-Word)\gate.ps1"
        Get-LocalRunFileFinding -RelPath $rel -Name 'gate.ps1' -Lines @(("`$env:CI = '{0}'" -f (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'must-fire: the row names the line' {
        (Get-RootRow 'gate.ps1' @(("`$env:TZ = '{0}'" -f (Get-Word)), ("`$env:CI = '{0}'" -f (Get-Word)))).Line | Should -Be @(2)
    }
}

Describe 'Get-LocalRunFileFinding: a gate manifest' {
    It 'must-fire: a gate manifest step setting CI' {
        $finding = Get-RootRow 'gate.steps.psd1' @(("        @{{ Name = '{0}'; Environment = @{{ CI = '{1}' }} }}" -f (Get-Word), (Get-Word)))
        "$($finding.Category) $($finding.Disposition)" | Should -Be 'gate-sets-ci remove'
    }
    It 'must-fire: a gate manifest step running under another environment' {
        $finding = Get-RootRow 'gate.steps.psd1' @(("        @{{ Environment = @{{ ASPNETCORE_ENVIRONMENT = '{0}' }} }}" -f (Get-UppercaseToken)))
        "$($finding.Category) $($finding.Disposition)" | Should -Be 'gate-environment-not-development use-development'
    }
    It 'control: a gate manifest running under Development' {
        Get-RootRow 'gate.steps.psd1' @(("    Environment = @{{ ASPNETCORE_ENVIRONMENT = 'Development'; {0} = '{1}' }}" -f (Get-UppercaseToken), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a key ending in CI' {
        Get-RootRow 'gate.steps.psd1' @(("    Environment = @{{ {0}CI = '{1}' }}" -f (Get-UppercaseToken), (Get-Word))) | Should -BeNullOrEmpty
    }
    It 'control: a gate manifest below the repo root' {
        Get-LocalRunFileFinding -RelPath "$script:repo\$(Get-Word)\gate.steps.psd1" -Name 'gate.steps.psd1' -Lines @(("    Environment = @{{ CI = '{0}' }}" -f (Get-Word))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-LocalRunFileFinding: package scripts' {
    It 'must-fire: a script named for CI' {
        (Get-RootRow 'package.json' (Get-ScriptsBlock @(('    "{0}:ci": "{1}"' -f (Get-Word), (Get-Word))))).Disposition | Should -Be @('rename-to-e2e')
    }
    It 'must-fire: a script running the ci configuration' {
        (Get-RootRow 'package.json' (Get-ScriptsBlock @(('    "{0}": "ng serve --configuration ci"' -f (Get-Word))))).Disposition | Should -Be @('use-e2e-configuration')
    }
    It 'control: a script named for E2E running the e2e configuration' {
        Get-RootRow 'package.json' (Get-ScriptsBlock @(('    "{0}:e2e": "ng build --configuration=e2e"' -f (Get-Word)))) | Should -BeNullOrEmpty
    }
    It 'control: a script named e2e' {
        Get-RootRow 'package.json' (Get-ScriptsBlock @(('    "e2e": "{0} {1}"' -f (Get-Word), (Get-Word)))) | Should -BeNullOrEmpty
    }
    It 'control: a key outside the scripts block' {
        Get-RootRow 'package.json' @('{', ('  "{0}:ci": "{1}"' -f (Get-Word), (Get-Word)), '}') | Should -BeNullOrEmpty
    }
    It 'control: a configuration whose name only starts with ci' {
        Get-RootRow 'package.json' (Get-ScriptsBlock @(('    "{0}": "ng build --configuration=ci-{1}"' -f (Get-Word), (Get-Word)))) | Should -BeNullOrEmpty
    }
    It 'must-fire: a package below the repo root is still read' {
        $rows = Get-LocalRunFileFinding -RelPath "$script:repo\$(Get-Word)\package.json" -Name 'package.json' -Lines (Get-ScriptsBlock @(('    "{0}:ci": "{1}"' -f (Get-Word), (Get-Word))))
        @($rows).Count | Should -Be 1
    }
}

Describe 'Get-LocalRunFileFinding: Angular and environment files' {
    It 'must-fire: an Angular configuration named ci' {
        (Get-RootRow 'angular.json' @('{', '  "configurations": {', '    "ci": {', '    }', '  }', '}')).Line | Should -Be @(3)
    }
    It 'must-fire: the ci Angular configuration asks for the e2e configuration' {
        (Get-RootRow 'angular.json' @('{', '  "configurations": {', '    "ci": {', '    }', '  }', '}')).Disposition | Should -Be @('use-e2e-configuration')
    }
    It 'control: an Angular configuration named e2e' {
        Get-RootRow 'angular.json' @('{', '  "configurations": {', '    "e2e": {', '    }', '  }', '}') | Should -BeNullOrEmpty
    }
    It 'must-fire: an environment file named for CI' {
        $finding = Get-RootRow 'environment.ci.ts' @(('export const environment = {{ {0}: true }};' -f (Get-Word)))
        "$($finding.Category) $($finding.Disposition)" | Should -Be 'environment-file-named-ci use-e2e-environment'
    }
    It 'control: an environment file named for E2E' {
        Get-RootRow 'environment.e2e.ts' @(('export const environment = {{ {0}: true }};' -f (Get-Word))) | Should -BeNullOrEmpty
    }
}

Describe 'Get-LocalRunFileFinding: where CI is the runner itself' {
    It 'control: a local-run file under .github' {
        $rel = "$script:repo\.github\$(Get-Word)\package.json"
        Get-LocalRunFileFinding -RelPath $rel -Name 'package.json' -Lines (Get-ScriptsBlock @(('    "{0}:ci": "{1}"' -f (Get-Word), (Get-Word)))) | Should -BeNullOrEmpty
    }
}

Describe 'Test-LocalRunFile' {
    It 'must-select: a file named as a local-run file' {
        Test-LocalRunFile -File ([IO.FileInfo]"C:\$script:repo\$($script:localRunFileNames | Get-Random)") | Should -BeTrue
    }
    It 'control: any other file name' {
        Test-LocalRunFile -File ([IO.FileInfo]"C:\$script:repo\$(Get-Word).json") | Should -BeFalse
    }
}
