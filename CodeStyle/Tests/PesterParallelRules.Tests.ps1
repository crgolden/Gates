BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\PesterParallelRules.ps1')
    function Get-WriteCount([string[]]$Lines) { @(Get-PesterStateWriteLine -Lines $Lines).Count }
    function Get-PesterStepFixture([string[]]$Paths = @('*'), [bool]$Parallel = $true) {
        [pscustomobject]@{ Name = "Step $(New-Guid)"; Paths = $Paths; Parallel = $Parallel }
    }
    $script:writing = @('Describe ''widget'' {', '    BeforeAll { $env:WIDGET_ROOT = $TestDrive }', '}')
}

Describe 'Get-PesterStateWriteLine' {
    It 'must-flag: an environment variable assigned directly' {
        $Line = '$env:WIDGET = ''on'''
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: an environment variable assigned through a cast' {
        $Line = '[string]$env:WIDGET = ''on'''
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: SetEnvironmentVariable on the short type name' {
        $Line = '[Environment]::SetEnvironmentVariable(''WIDGET'', $null)'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: SetEnvironmentVariable on the full type name' {
        $Line = '[System.Environment]::SetEnvironmentVariable(''WIDGET'', ''on'', ''Process'')'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: the current directory set through Directory' {
        $Line = '[IO.Directory]::SetCurrentDirectory($TestDrive)'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: Set-Location' {
        $Line = 'Set-Location -LiteralPath $TestDrive'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: Push-Location' {
        $Line = 'Push-Location $TestDrive'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: the cd alias' {
        $Line = 'cd $TestDrive'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: Remove-Item on the env drive in title case' {
        $Line = 'Remove-Item Env:WIDGET -ErrorAction SilentlyContinue'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: Remove-Item on the env drive in lower case' {
        $Line = 'Remove-Item -Path env:WIDGET'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'must-flag: Set-Item on the env drive' {
        $Line = 'Set-Item -Path Env:WIDGET -Value on'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 1
    }
    It 'control: an environment variable read' {
        $Line = '$root = $env:WIDGET_ROOT'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 0
    }
    It 'control: GetEnvironmentVariable' {
        $Line = '[Environment]::GetEnvironmentVariable(''WIDGET'')'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 0
    }
    It 'control: a script-scoped variable assigned' {
        $Line = '$script:widget = ''on'''
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 0
    }
    It 'control: Remove-Item on a file' {
        $Line = 'Remove-Item -LiteralPath (Join-Path $TestDrive ''env.txt'')'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 0
    }
    It 'control: an env assignment inside a string' {
        $Line = '$text = ''$env:WIDGET = 1'''
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 0
    }
    It 'control: an env assignment in a comment' {
        $Line = '<# $env:WIDGET = 1 #>'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 0
    }
    It 'control: Get-Location' {
        $Line = '$here = Get-Location'
        Get-WriteCount -Lines @('It ''works'' {', "    $Line", '}') | Should -Be 0
    }
    It 'must-locate: a write is reported at its own line, once per line' {
        $found = @(Get-PesterStateWriteLine -Lines @('Describe ''w'' {', '    $env:A = 1; $env:B = 2', '    Set-Location $TestDrive', '}'))
        $found.Line | Should -Be @(2, 3)
    }
}

Describe 'Get-PesterParallelStep' {
    It 'must-read: a Pester step with its paths, run in parallel when it names no Parallel, and no other step' {
        $steps = @(Get-PesterParallelStep @{ Steps = @(
                    @{ Name = 'Build'; Run = @('dotnet', 'build') }
                    @{ Name = 'Pester unit tests'; Pester = @{ Paths = @('Tests/*') } }
                ) })
        $steps.Count | Should -Be 1
        $steps[0].Paths | Should -Be @('Tests/*')
        $steps[0].Parallel | Should -BeTrue
    }
    It 'must-read: a Pester step whose Parallel is false runs its files one at a time' {
        @(Get-PesterParallelStep @{ Steps = @(@{ Name = 'Pester integration tests'; Pester = @{ Paths = @('integration/*'); Parallel = $false } }) })[0].Parallel | Should -BeFalse
    }
    It 'control: a manifest with no Pester step names none' {
        @(Get-PesterParallelStep @{ Steps = @(@{ Name = 'Build'; Run = @('dotnet', 'build') }) }).Count | Should -Be 0
    }
}

Describe 'Get-PesterParallelFinding' {
    It 'must-flag: a suite writing the environment that its step runs in parallel' {
        $found = @(Get-PesterParallelFinding -Suite 'Tests/Widget.Tests.ps1' -Lines $script:writing -Steps @(Get-PesterStepFixture))
        $found.Category | Should -Be @('writes-process-state-in-parallel')
        $found.Disposition | Should -Be @('take-the-state-as-data')
        $found.Line | Should -Be @(2)
    }
    It 'control: the same suite run by a step whose files run one at a time' {
        @(Get-PesterParallelFinding -Suite 'Tests/Widget.Tests.ps1' -Lines $script:writing -Steps @(Get-PesterStepFixture -Parallel $false)).Count | Should -Be 0
    }
    It 'control: a suite no Pester step runs' {
        @(Get-PesterParallelFinding -Suite 'Other/Widget.Tests.ps1' -Lines $script:writing -Steps @(Get-PesterStepFixture -Paths @('Tests/*'))).Count | Should -Be 0
    }
    It 'control: a suite a ! pattern takes out of its parallel step' {
        @(Get-PesterParallelFinding -Suite 'Tests/Widget.Tests.ps1' -Lines $script:writing -Steps @(Get-PesterStepFixture -Paths @('Tests/*', '!Tests/Widget.Tests.ps1'))).Count | Should -Be 0
    }
    It 'must-flag: a suite one parallel step runs, though a sequential step runs it too' {
        @(Get-PesterParallelFinding -Suite 'Tests/Widget.Tests.ps1' -Lines $script:writing -Steps @((Get-PesterStepFixture -Parallel $false), (Get-PesterStepFixture))).Count | Should -Be 1
    }
    It 'control: a suite that writes no process state' {
        @(Get-PesterParallelFinding -Suite 'Tests/Widget.Tests.ps1' -Lines @('It ''works'' { 1 | Should -Be 1 }') -Steps @(Get-PesterStepFixture)).Count | Should -Be 0
    }
}
