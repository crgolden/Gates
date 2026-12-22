#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    $gates = Split-Path -Parent $PSScriptRoot
    . (Join-Path $gates 'Testing\Generated.ps1')
    . (Join-Path $gates 'GateOutput.ps1')
    . (Join-Path $gates 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path $gates 'GateGitIO.ps1')
    . (Join-Path $gates 'GateCarry.ps1')
    . (Join-Path $gates 'GateFileIO.ps1')
    . (Join-Path $gates 'GateFileWriteIO.ps1')
    . (Join-Path $gates 'GateProcessIO.ps1')
    . (Join-Path $gates 'GateVariableIO.ps1')
    . (Join-Path $gates 'GateFolderIO.ps1')
    . (Join-Path $gates 'GateRunspaceIO.ps1')
    . (Join-Path $gates 'GateCommand.ps1')
    . (Join-Path $gates 'GateSettings.ps1')
    . (Join-Path $gates 'GateRun.ps1')
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Get-GateCimInstance { throw [InvalidOperationException]::new() }
    Mock Get-GateProcessorCount { throw [InvalidOperationException]::new() }
    Mock Get-GateAvailableMemory { throw [InvalidOperationException]::new() }
    Mock Get-GateMachineName { throw [InvalidOperationException]::new() }
    Mock Get-GateAccountName { throw [InvalidOperationException]::new() }
    Mock Import-GateModule { throw [InvalidOperationException]::new() }
    Mock Invoke-GateAnalyzer { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    function Get-ProbedPath([string]$Suffix) { "$(Get-LowercaseToken)/$(Get-LowercaseToken)$Suffix" }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-RuffCall([string[]]$Arguments, [string]$File) { (@($script:ruffModule) + $Arguments + @($File)) -join ' ' }
    function Get-TypeCheckLine([string]$File, [string]$Mark) { "$File$($script:typeCheckPathEnd)$(Get-GeneratedNumber)$Mark $(Get-LowercaseToken)" }
}

Describe 'Get-ProbeLintFailure' {
    BeforeEach {
        $script:finding = Get-LowercaseToken
        $script:python = Get-ProbedPath -Suffix $script:pythonSuffix
        $script:powerShell = Get-ProbedPath -Suffix (Get-First $script:powerShellLintSuffixes)
    }
    It 'must-fail: a probed Python file ruff reports fails the probe, naming the finding' {
        Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandFailed; Output = [string[]]@($script:finding) } } -ParameterFilter {
            $Command -eq $script:pythonCommand -and ($Arguments -join ' ') -in @(
                (Get-RuffCall -Arguments $script:ruffCheckArguments -File $script:python),
                (Get-RuffCall -Arguments $script:ruffFormatArguments -File $script:python)) }
        $lines = @(
            ($script:ruffFindingLine -f ($script:ruffCheckArguments -join ' '), $script:finding),
            ($script:ruffFindingLine -f ($script:ruffFormatArguments -join ' '), $script:finding))
        Get-ProbeLintFailure -file $script:python | Should -BeExactly ($script:ruffProbeFailure -f ($lines -join $script:lintFindingJoin))
    }
    It 'must-lint: a Python suffix in capitals is still linted' {
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
        Get-ProbeLintFailure -file ($script:python.ToUpperInvariant()) | Should -BeNullOrEmpty
        Should -Invoke Invoke-GateCommandWithError -Times $script:ruffRuns.Count -Exactly
    }
    It 'control: a probed Python file ruff passes leaves the probe to run' {
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
        Get-ProbeLintFailure -file $script:python | Should -BeNullOrEmpty
        Should -Invoke Invoke-GateCommandWithError -Times $script:ruffRuns.Count -Exactly
    }
    Context 'the type check' {
        BeforeAll {
            Mock Enter-GateFolder { }
            Mock Exit-GateFolder { }
            Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
        }
        BeforeEach {
            $script:folder = Join-Path $TestDrive (Get-LowercaseToken)
            $script:probed = Join-Path $script:folder $script:python
            $script:typeRun = @((Get-LowercaseToken), $script:pythonModuleOption, $script:typeCheckModule, (Get-LowercaseToken))
            $script:typeCommand, $script:typeArguments = $script:typeRun
        }
        It 'must-fail: an error mypy names in the probed file fails the probe, naming that line, with the manifest''s command run in the folder named' {
            $script:events = [Collections.Generic.List[string]]::new()
            Mock Enter-GateFolder { $script:events.Add($Path) }
            $left = Get-LowercaseToken
            Mock Exit-GateFolder { $script:events.Add($left) }
            $typeError = Get-TypeCheckLine -File $script:python -Mark $script:typeCheckErrorMark
            Mock Invoke-GateCommandWithError { $script:events.Add($Command); [pscustomobject]@{ ExitCode = $script:typeCheckFoundErrors; Output = [string[]]@($typeError, (Get-TypeCheckLine -File (Get-ProbedPath -Suffix $script:pythonSuffix) -Mark $script:typeCheckErrorMark)) } } -ParameterFilter {
                $Command -eq $script:typeCommand -and "$Arguments" -eq "$script:typeArguments" }
            Get-ProbeLintFailure -file $script:probed -typeCheckFolder $script:folder -typeCheckRun $script:typeRun | Should -BeExactly ($script:typeCheckProbeFailure -f $typeError)
            $script:events | Should -Be @($script:folder, $script:typeCommand, $left)
        }
        It 'must-match: a line naming the probed file with the other separator and in another case still fails it' {
            $typeError = Get-TypeCheckLine -File $script:python.Replace([IO.Path]::AltDirectorySeparatorChar, [IO.Path]::DirectorySeparatorChar).ToUpperInvariant() -Mark $script:typeCheckErrorMark
            Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:typeCheckFoundErrors; Output = [string[]]@($typeError) } } -ParameterFilter { $Command -eq $script:typeCommand }
            Get-ProbeLintFailure -file $script:probed -typeCheckFolder $script:folder -typeCheckRun $script:typeRun | Should -BeExactly ($script:typeCheckProbeFailure -f $typeError)
        }
        It 'control: errors only in other files leave the probe to run' {
            $other = Get-TypeCheckLine -File (Get-ProbedPath -Suffix $script:pythonSuffix) -Mark $script:typeCheckErrorMark
            Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:typeCheckFoundErrors; Output = [string[]]@($other) } } -ParameterFilter { $Command -eq $script:typeCommand }
            Get-ProbeLintFailure -file $script:probed -typeCheckFolder $script:folder -typeCheckRun $script:typeRun | Should -BeNullOrEmpty
        }
        It 'control: a line naming the probed file that is no error leaves the probe to run' {
            $note = Get-TypeCheckLine -File $script:python -Mark (Get-LowercaseToken)
            Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:typeCheckFoundErrors; Output = [string[]]@($note) } } -ParameterFilter { $Command -eq $script:typeCommand }
            Get-ProbeLintFailure -file $script:probed -typeCheckFolder $script:folder -typeCheckRun $script:typeRun | Should -BeNullOrEmpty
        }
        It 'must-fail: mypy ending with any exit but 0 or 1 fails the probe, naming the exit and what it printed' {
            $code = $script:typeCheckFoundErrors + (Get-GeneratedNumber)
            Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $code; Output = [string[]]@($script:finding) } } -ParameterFilter { $Command -eq $script:typeCommand }
            Get-ProbeLintFailure -file $script:probed -typeCheckFolder $script:folder -typeCheckRun $script:typeRun | Should -BeExactly ($script:typeCheckNotRunFailure -f $code, $script:finding)
        }
        It 'must-join: a ruff finding and a type error in the same probe are both named' {
            $typeError = Get-TypeCheckLine -File $script:python -Mark $script:typeCheckErrorMark
            Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandFailed; Output = [string[]]@($script:finding) } }
            Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:typeCheckFoundErrors; Output = [string[]]@($typeError) } } -ParameterFilter { $Command -eq $script:typeCommand }
            $ruff = $script:ruffRuns | ForEach-Object { $script:ruffFindingLine -f ($_ -join ' '), $script:finding }
            $expected = @(($script:ruffProbeFailure -f (@($ruff) -join $script:lintFindingJoin)), ($script:typeCheckProbeFailure -f $typeError)) -join $script:lintFindingJoin
            Get-ProbeLintFailure -file $script:probed -typeCheckFolder $script:folder -typeCheckRun $script:typeRun | Should -BeExactly $expected
        }
        It 'control: a probed Python file the type checker passes leaves the probe to run' {
            $calls = [Collections.Generic.List[string]]::new()
            Mock Invoke-GateCommandWithError { $calls.Add("$Command $Arguments"); [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
            Get-ProbeLintFailure -file $script:probed -typeCheckFolder $script:folder -typeCheckRun $script:typeRun | Should -BeNullOrEmpty
            $ruff = $script:ruffRuns | ForEach-Object { "$script:pythonCommand $(Get-RuffCall -Arguments $_ -File $script:probed)" }
            $calls | Should -Be (@($ruff) + @("$script:typeRun"))
        }
    }
    It 'must-fail: a probed PowerShell file PSScriptAnalyzer reports fails the probe, naming the finding' {
        $pinned = "$(Get-GeneratedNumber).$(Get-GeneratedNumber).$(Get-GeneratedNumber)"
        Mock Get-ProbeScriptAnalyzerFinding { throw [InvalidOperationException]::new() }
        Mock Get-ProbeScriptAnalyzerFinding { $script:finding } -ParameterFilter { $version -eq $pinned -and $file -eq $script:powerShell }
        Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
        Get-ProbeLintFailure -file $script:powerShell -analyzerVersion $pinned | Should -BeExactly ($script:analyzerProbeFailure -f $script:finding)
    }
    It 'must-lint: a probed PowerShell file is judged by the settings file the caller names' {
        $named = Join-Path $TestDrive (Get-LowercaseToken)
        Mock Get-ProbeScriptAnalyzerFinding { throw [InvalidOperationException]::new() }
        Mock Get-ProbeScriptAnalyzerFinding { $script:finding } -ParameterFilter { $settings -eq $named }
        Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
        Get-ProbeLintFailure -file $script:powerShell -analyzerSettings $named | Should -BeExactly ($script:analyzerProbeFailure -f $script:finding)
    }
    It 'must-join: every PSScriptAnalyzer finding is named' {
        $second = Get-LowercaseToken
        Mock Get-ProbeScriptAnalyzerFinding { $script:finding; $second }
        Get-ProbeLintFailure -file $script:powerShell | Should -BeExactly ($script:analyzerProbeFailure -f (@($script:finding, $second) -join $script:lintFindingJoin))
    }
    It 'control: a probed PowerShell file PSScriptAnalyzer passes leaves the probe to run' {
        Mock Get-ProbeScriptAnalyzerFinding { }
        Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
        Get-ProbeLintFailure -file $script:powerShell | Should -BeNullOrEmpty
    }
    It 'control: a probed file that is neither Python nor PowerShell runs no linter' {
        Mock Get-ProbeScriptAnalyzerFinding { throw [InvalidOperationException]::new() }
        Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
        Get-ProbeLintFailure -file (Get-ProbedPath) | Should -BeNullOrEmpty
    }
}
