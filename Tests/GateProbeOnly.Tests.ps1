#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    $gates = Split-Path -Parent $PSScriptRoot
    . (Join-Path $gates 'GateOutput.ps1')
    . (Join-Path $gates 'GateGitIO.ps1')
    . (Join-Path $gates 'GateCarry.ps1')
    . (Join-Path $gates 'GateFileIO.ps1')
    . (Join-Path $gates 'GateProcessIO.ps1')
    . (Join-Path $gates 'GateSettings.ps1')
    . (Join-Path $gates 'GateRun.ps1')
    Mock Get-GateChildFile { throw 'Get-GateChildFile is an adapter, which a unit test replaces' }
    Mock Get-GateFileHash { throw 'Get-GateFileHash is an adapter, which a unit test replaces' }
    Mock Get-GateVariable { throw 'Get-GateVariable is an adapter, which a unit test replaces' }
    Mock Get-GateRepoFile { throw 'Get-GateRepoFile is an adapter, which a unit test replaces' }
    Mock New-GateDirectory { throw 'New-GateDirectory is an adapter, which a unit test replaces' }
    Mock Read-GateFileText { throw 'Read-GateFileText is an adapter, which a unit test replaces' }
    Mock Test-GateFile { throw 'Test-GateFile is an adapter, which a unit test replaces' }
    function Write-GateStateFile([string]$path, [string]$json) { }
    function New-Script {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$body)
        if ($PSCmdlet.ShouldProcess($name, 'Create script')) {
            $path = Join-Path $TestDrive $name
            Set-Content -LiteralPath $path -Value $body
            $path
        }
    }
}

Describe 'Get-ProbeLintFailure' {
    It 'must-fail: a probed Python file ruff reports fails the probe, naming the finding' {
        $finding = "E501 Line too long $([guid]::NewGuid().ToString('N'))"
        Mock Invoke-GateCommandWithError { throw "unexpected command $Command $($Arguments -join ' ')" }
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = 1; Output = [string[]]@($finding) } } -ParameterFilter {
            $Command -eq 'python' -and ($Arguments -join ' ') -in @('-m ruff check Hooks/test_widget.py', '-m ruff format --check Hooks/test_widget.py') }
        Get-ProbeLintFailure -file 'Hooks/test_widget.py' | Should -BeLike "PROBE: FAILED*ruff check: $finding*ruff format --check: $finding*"
    }
    It 'control: a probed Python file ruff passes leaves the probe to run' {
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = 0; Output = [string[]]@() } }
        Get-ProbeLintFailure -file 'Hooks/test_widget.py' | Should -BeNullOrEmpty
        Should -Invoke Invoke-GateCommandWithError -Times 2 -Exactly
    }
    It 'must-fail: a probed PowerShell file PSScriptAnalyzer reports fails the probe, naming the finding' {
        $finding = "PSAvoidUsingWriteHost $([guid]::NewGuid().ToString('N'))"
        $pinned = "$(Get-Random -Minimum 1 -Maximum 9).$(Get-Random -Minimum 0 -Maximum 99).0"
        Mock Get-ProbeScriptAnalyzerFinding { throw 'the pinned version was not passed' }
        Mock Get-ProbeScriptAnalyzerFinding { $finding } -ParameterFilter { $version -eq $pinned }
        Mock Invoke-GateCommandWithError { throw 'must not run' }
        Get-ProbeLintFailure -file 'Library/Tests/Widget.Tests.ps1' -analyzerVersion $pinned | Should -BeLike "PROBE: FAILED*PSScriptAnalyzer*$finding*"
    }
    It 'must-lint: a probed PowerShell file is judged by the settings file the caller names' {
        $finding = "PSUseDeclaredVarsMoreThanAssignments $([guid]::NewGuid().ToString('N'))"
        $named = Join-Path $TestDrive "$([guid]::NewGuid().ToString('N')).psd1"
        Mock Get-ProbeScriptAnalyzerFinding { throw 'the named settings were not passed' }
        Mock Get-ProbeScriptAnalyzerFinding { $finding } -ParameterFilter { $settings -eq $named }
        Mock Invoke-GateCommandWithError { throw 'must not run' }
        Get-ProbeLintFailure -file 'Library/Tests/Widget.Tests.ps1' -analyzerSettings $named | Should -BeLike "PROBE: FAILED*$finding*"
    }
    It 'control: a probed PowerShell file PSScriptAnalyzer passes leaves the probe to run' {
        Mock Get-ProbeScriptAnalyzerFinding { }
        Mock Invoke-GateCommandWithError { throw 'must not run' }
        Get-ProbeLintFailure -file 'Library/Tests/Widget.Tests.ps1' | Should -BeNullOrEmpty
    }
    It 'control: a probed file that is neither Python nor PowerShell runs no linter' {
        Mock Get-ProbeScriptAnalyzerFinding { throw 'must not run' }
        Mock Invoke-GateCommandWithError { throw 'must not run' }
        Get-ProbeLintFailure -file 'docs/widget/README.md' | Should -BeNullOrEmpty
    }
}
