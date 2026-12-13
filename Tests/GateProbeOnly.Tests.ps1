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
    . (Join-Path $gates 'GateProcessIO.ps1')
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
    Mock Import-GateModule { throw [InvalidOperationException]::new() }
    Mock Invoke-GateAnalyzer { throw [InvalidOperationException]::new() }
    function Get-ProbedPath([string]$Suffix) { "$(Get-LowercaseToken)/$(Get-LowercaseToken)$Suffix" }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-RuffCall([string[]]$Arguments, [string]$File) { (@($script:ruffModule) + $Arguments + @($File)) -join ' ' }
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
    It 'must-fail: a type error in a probed Python file fails the probe, naming it, with the checker run in the folder named' {
        $folder = Join-Path $TestDrive (Get-LowercaseToken)
        $script:events = [Collections.Generic.List[string]]::new()
        Mock Enter-GateFolder { $script:events.Add($Path) }
        $left = Get-LowercaseToken
        Mock Exit-GateFolder { $script:events.Add($left) }
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
        Mock Invoke-GateCommandWithError { $script:events.Add($script:python); [pscustomobject]@{ ExitCode = $script:commandFailed; Output = [string[]]@($script:finding) } } -ParameterFilter {
            $Command -eq $script:pythonCommand -and ($Arguments -join ' ') -eq (@($script:pythonModuleOption, $script:typeCheckModule, $script:python) -join ' ') }
        Get-ProbeLintFailure -file $script:python -typeCheckFolder $folder | Should -BeExactly ($script:typeCheckProbeFailure -f $script:finding)
        $script:events | Should -Be @($folder, $script:python, $left)
    }
    It 'must-join: a ruff finding and a type error in the same probe are both named' {
        $typeError = Get-LowercaseToken
        Mock Enter-GateFolder { }
        Mock Exit-GateFolder { }
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandFailed; Output = [string[]]@($script:finding) } }
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandFailed; Output = [string[]]@($typeError) } } -ParameterFilter {
            ($Arguments -join ' ') -eq (@($script:pythonModuleOption, $script:typeCheckModule, $script:python) -join ' ') }
        $ruff = $script:ruffRuns | ForEach-Object { $script:ruffFindingLine -f ($_ -join ' '), $script:finding }
        $expected = @(($script:ruffProbeFailure -f (@($ruff) -join $script:lintFindingJoin)), ($script:typeCheckProbeFailure -f $typeError)) -join $script:lintFindingJoin
        Get-ProbeLintFailure -file $script:python -typeCheckFolder (Get-LowercaseToken) | Should -BeExactly $expected
    }
    It 'control: a probed Python file the type checker passes leaves the probe to run' {
        Mock Enter-GateFolder { }
        Mock Exit-GateFolder { }
        $calls = [Collections.Generic.List[string]]::new()
        Mock Invoke-GateCommandWithError { $calls.Add(($Arguments -join ' ')); [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
        Get-ProbeLintFailure -file $script:python -typeCheckFolder (Get-LowercaseToken) | Should -BeNullOrEmpty
        $ruff = $script:ruffRuns | ForEach-Object { Get-RuffCall -Arguments $_ -File $script:python }
        $calls | Should -Be (@($ruff) + @((@($script:pythonModuleOption, $script:typeCheckModule, $script:python) -join ' ')))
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
