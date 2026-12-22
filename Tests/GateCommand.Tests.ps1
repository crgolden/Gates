#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    function Write-FakeVariable([string]$Name, [AllowNull()][object]$Value) {
        if ($null -eq $Value) { $script:variables.Remove($Name) } else { $script:variables[$Name] = [string]$Value }
    }
    function Get-RunLine([string]$Command, [string[]]$Arguments, [string]$Value) {
        "$Command $($Arguments -join ' ') $Value"
    }
}

Describe 'Use-GateVariable' {
    BeforeAll {
        Mock Get-GateVariable { $script:variables[$Name] }
        Mock Set-GateVariable { Write-FakeVariable -Name $Name -Value $Value; $script:events.Add($Name) }
    }
    BeforeEach {
        $script:variables = @{}
        $script:events = [Collections.Generic.List[string]]::new()
        $script:set, $script:unset = (Get-UppercaseToken), (Get-UppercaseToken)
        $script:earlier, $script:value, $script:other = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $script:variables[$script:set] = $script:earlier
    }
    It 'must-scope: the body sees each value it is handed' {
        $seen = Use-GateVariable -Environment @{ $script:set = $script:value; $script:unset = $script:other } -Body { $script:variables[$script:set]; $script:variables[$script:unset] }
        $seen | Should -Be @($script:value, $script:other)
    }
    It 'must-restore: every variable reads as before once the body ends, an unset one unset again' {
        $null = Use-GateVariable -Environment @{ $script:set = $script:value; $script:unset = $script:other } -Body { }
        @($script:variables[$script:set], $script:variables.ContainsKey($script:unset)) | Should -Be @($script:earlier, $false)
    }
    It 'must-remove: a null value hides the variable from the body only' {
        $seen = Use-GateVariable -Environment @{ $script:set = $null } -Body { $script:variables.ContainsKey($script:set) }
        @($seen, $script:variables[$script:set]) | Should -Be @($false, $script:earlier)
    }
    It 'must-restore: a body that throws still leaves the variable as before, and the throw reaches the caller' {
        $message = Get-LowercaseToken
        { Use-GateVariable -Environment @{ $script:set = $script:value } -Body { throw [InvalidOperationException]::new($message) } } | Should -Throw -ExpectedMessage $message
        $script:variables[$script:set] | Should -Be $script:earlier
    }
    It 'must-return: the body''s output is the call''s output' {
        Use-GateVariable -Environment @{ $script:set = $script:value } -Body { $script:other } | Should -Be $script:other
    }
    It 'control: an environment with no names sets nothing and still runs the body' {
        Use-GateVariable -Environment @{} -Body { $script:value } | Should -Be $script:value
        $script:events | Should -BeNullOrEmpty
    }
    It 'control: a null environment sets nothing and still runs the body' {
        Use-GateVariable -Environment $null -Body { $script:value } | Should -Be $script:value
        $script:events | Should -BeNullOrEmpty
    }
}

Describe 'Use-GateFolder' {
    BeforeAll {
        Mock Enter-GateFolder { $script:events.Add($Path) }
        Mock Exit-GateFolder { $script:events.Add($script:left) }
    }
    BeforeEach {
        $script:events = [Collections.Generic.List[string]]::new()
        $script:folder = Join-Path $TestDrive (Get-LowercaseToken)
        $script:left, $script:ran = (Get-LowercaseToken), (Get-LowercaseToken)
    }
    It 'must-order: enters the folder, runs the body, then leaves it' {
        $null = Use-GateFolder -Path $script:folder -Body { $script:events.Add($script:ran) }
        $script:events | Should -Be @($script:folder, $script:ran, $script:left)
    }
    It 'must-leave: a body that throws still leaves the folder' {
        $message = Get-LowercaseToken
        { Use-GateFolder -Path $script:folder -Body { throw [InvalidOperationException]::new($message) } } | Should -Throw -ExpectedMessage $message
        $script:events | Should -Be @($script:folder, $script:left)
    }
    It 'must-return: what the body run in the folder writes is the call''s output' {
        $value = Get-LowercaseToken
        Use-GateFolder -Path $script:folder -Body { $value } | Should -Be $value
    }
}

Describe 'Invoke-GateCommandInFolder' {
    BeforeAll {
        Mock Get-GateVariable { $script:variables[$Name] }
        Mock Set-GateVariable { Write-FakeVariable -Name $Name -Value $Value }
        Mock Enter-GateFolder { $script:events.Add($Path) }
        Mock Exit-GateFolder { $script:events.Add($script:left) }
    }
    BeforeEach {
        $script:variables = @{}
        $script:events = [Collections.Generic.List[string]]::new()
        $script:left = Get-LowercaseToken
        $script:command, $script:argument, $script:line = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $script:folder = Join-Path $TestDrive (Get-LowercaseToken)
        $script:name, $script:value = (Get-UppercaseToken), (Get-LowercaseToken)
    }
    It 'must-run: the command and its arguments in the folder, with the variables it is handed, returning its lines' {
        Mock Invoke-GateCommandWithError { $script:events.Add((Get-RunLine -Command $Command -Arguments $Arguments -Value $script:variables[$script:name])); [pscustomobject]@{ ExitCode = $script:commandFailed; Output = [string[]]@($script:line) } }
        $output = Invoke-GateCommandInFolder -Command $script:command -Arguments @($script:argument) -WorkingDirectory $script:folder -Environment @{ $script:name = $script:value }
        $output | Should -Be @($script:line)
        $script:events | Should -Be @($script:folder, (Get-RunLine -Command $script:command -Arguments @($script:argument) -Value $script:value), $script:left)
    }
    It 'must-restore: the variable reads as before once the command ends' {
        Mock Invoke-GateCommandWithError { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
        $null = Invoke-GateCommandInFolder -Command $script:command -Arguments @() -WorkingDirectory $script:folder -Environment @{ $script:name = $script:value }
        $script:variables[$script:name] | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateGitValue' {
    BeforeEach {
        $script:repo = Join-Path $TestDrive (Get-LowercaseToken)
        $script:arguments = @((Get-LowercaseToken), (Get-LowercaseToken))
        $script:value = Get-LowercaseToken
    }
    It 'must-trim: a git command that succeeds gives its output as one trimmed value' {
        Mock Invoke-GateGit { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@(" $script:value ") } } -ParameterFilter { $RepoPath -eq $script:repo -and "$Arguments" -eq "$script:arguments" }
        Get-GateGitValue -RepoPath $script:repo -Arguments $script:arguments | Should -BeExactly $script:value
    }
    It 'must-fail: a git command that fails gives no value, whatever it printed' {
        Mock Invoke-GateGit { [pscustomobject]@{ ExitCode = $script:commandFailed; Output = [string[]]@($script:value) } }
        Get-GateGitValue -RepoPath $script:repo -Arguments $script:arguments | Should -BeNullOrEmpty
    }
    It 'control: a git command that succeeds with no output gives no value' {
        Mock Invoke-GateGit { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@() } }
        Get-GateGitValue -RepoPath $script:repo -Arguments $script:arguments | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-GateStreamedCommand' {
    BeforeAll {
        Mock Get-GateVariable { $script:variables[$Name] }
        Mock Set-GateVariable { Write-FakeVariable -Name $Name -Value $Value }
        Mock Enter-GateFolder { $script:events.Add($Path) }
        Mock Exit-GateFolder { $script:events.Add($script:left) }
    }
    BeforeEach {
        $script:variables = @{}
        $script:events = [Collections.Generic.List[string]]::new()
        $script:left = Get-LowercaseToken
        $script:command, $script:argument, $script:line = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $script:folder = Join-Path $TestDrive (Get-LowercaseToken)
        $script:name, $script:value = (Get-UppercaseToken), (Get-LowercaseToken)
    }
    It 'must-run: the command streams its output from the folder, with the variables it is handed' {
        Mock Invoke-GateNative { $script:events.Add((Get-RunLine -Command $Command -Arguments $Arguments -Value $script:variables[$script:name])); $script:line }
        $output = Invoke-GateStreamedCommand -Command $script:command -Arguments @($script:argument) -WorkingDirectory $script:folder -Environment @{ $script:name = $script:value }
        $output | Should -Be $script:line
        $script:events | Should -Be @($script:folder, (Get-RunLine -Command $script:command -Arguments @($script:argument) -Value $script:value), $script:left)
    }
    It 'must-clear: an exit code an earlier command left is gone before the command runs' {
        $global:LASTEXITCODE = Get-GeneratedNumber
        Mock Invoke-GateNative { $script:seenCode = $global:LASTEXITCODE }
        $null = Invoke-GateStreamedCommand -Command $script:command -Arguments @() -WorkingDirectory $script:folder
        $script:seenCode | Should -BeNullOrEmpty
    }
}
