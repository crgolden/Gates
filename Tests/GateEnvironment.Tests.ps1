#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateEnvironment.ps1')
    $script:files = @{}
    $script:variables = @{}
    $script:folders = @()
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Test-GateDirectory { $script:folders -contains $Path }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { $script:variables["$Scope/$Name"] }
    Mock Set-GateVariable { $script:variables["$Name"] = $Value }
    function Get-MachineFile([string]$Directory, [string]$Machine) { Join-Path $Directory ($Machine + $script:machineEnvironmentSuffix) }
}

Describe 'Set-GateMachineEnvironment' {
    BeforeAll {
        Mock Publish-GateLine { $script:published.Add($Text) }
    }
    BeforeEach {
        $script:published = [Collections.Generic.List[string]]::new()
        $script:repo = Get-LowercaseToken
        $script:plainName, $script:plainValue = (Get-UppercaseToken), (Get-LowercaseToken)
        $script:secretName, $script:secretValue = (Get-UppercaseToken), (Get-LowercaseToken)
        $script:vault, $script:keyVaultSecret = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:sharedName, $script:sharedValue = (Get-UppercaseToken), (Get-LowercaseToken)
        $script:otherName = Get-UppercaseToken
        $script:path = Get-MachineFile -Directory $TestDrive -Machine (Get-LowercaseToken)
        $document = [ordered]@{
            keyVault = $script:vault
            repos    = [ordered]@{
                ($script:everyRepoScope) = [ordered]@{ $script:sharedName = $script:sharedValue }
                $script:repo             = [ordered]@{ $script:plainName = $script:plainValue; $script:secretName = [ordered]@{ KeyVault = $script:keyVaultSecret } }
                (Get-LowercaseToken)     = [ordered]@{ $script:otherName = (Get-LowercaseToken) }
            }
        }
        $script:files = @{ $script:path = ConvertTo-FixtureJson $document }
        $script:reads = [Collections.Generic.List[string]]::new()
        $script:reader = { param($Vault, $Name) $script:reads.Add("$Vault/$Name"); $script:secretValue }
        $script:variables = @{}
    }

    It 'must-set: the repo''s own entries and the shared ones reach the gate process' {
        Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $script:reader

        $script:variables["$($script:plainName)"] | Should -BeExactly $script:plainValue
        $script:variables["$($script:sharedName)"] | Should -BeExactly $script:sharedValue
    }
    It 'must-resolve: a Key Vault entry is read from the vault the file declares' {
        Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $script:reader

        $script:variables["$($script:secretName)"] | Should -BeExactly $script:secretValue
        @($script:reads) | Should -Be @("$($script:vault)/$($script:keyVaultSecret)")
    }
    It 'control: another repo''s entries are left out' {
        Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $script:reader

        $script:variables.ContainsKey("$($script:otherName)") | Should -BeFalse
    }
    It 'control: a triage gate keeps the environment its runner set' {
        $script:variables[$script:gateRunKindVariable] = Get-LowercaseToken

        Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $script:reader

        $script:variables.ContainsKey("$($script:plainName)") | Should -BeFalse
        $script:reads | Should -BeNullOrEmpty
    }
    It 'must-skip: a triage gate never looks for the machine environment file it does not apply' {
        $script:variables[$script:gateRunKindVariable] = Get-LowercaseToken
        Mock Get-GateMachineEnvironmentPath { $script:path }

        Set-GateMachineEnvironment -Repo $script:repo -ReadSecret $script:reader

        Should -Not -Invoke Get-GateMachineEnvironmentPath
    }
    It 'control: an operator gate given no path looks the machine environment file up' {
        $script:lookups = [Collections.Generic.List[string]]::new()
        Mock Get-GateMachineEnvironmentPath { $script:lookups.Add($script:path); $script:path }

        Set-GateMachineEnvironment -Repo $script:repo -ReadSecret $script:reader

        $script:lookups | Should -Be $script:path
        $script:variables["$($script:plainName)"] | Should -BeExactly $script:plainValue
    }
    It 'control: an environment file holding no repos and no vault sets nothing and still reports its line' {
        $script:files[$script:path] = ConvertTo-FixtureJson ([ordered]@{})

        Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $script:reader

        Should -Not -Invoke Set-GateVariable
        $script:published | Should -Be ($script:machineEnvironmentLine -f $script:variables.Count, $script:repo, $script:path)
    }
    It 'control: a machine with no environment file changes nothing' {
        Set-GateMachineEnvironment -Repo $script:repo -Path $null -ReadSecret $script:reader

        Should -Not -Invoke Set-GateVariable
    }
    It 'must-fail: a secret the vault cannot return stops the gate instead of falling back to a local default' {
        $failing = { param($Vault, $Name) throw [InvalidOperationException]::new("$Vault/$Name") }

        { Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $failing } | Should -Throw -ExpectedMessage "$($script:vault)/$($script:keyVaultSecret)"
    }
    It 'must-report: the line names the count of settings, the repo and the file' {
        Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $script:reader

        $count = @($script:sharedName, $script:plainName, $script:secretName).Count
        $line = $script:machineEnvironmentLine -f $count, $script:repo, $script:path
        $script:published | Where-Object { $_ -eq $line } | Should -Be $line
    }
}

Describe 'Resolve-GateEnvironmentValue' {
    BeforeEach {
        $script:base = Join-Path $TestDrive (Get-LowercaseToken)
        $script:folder, $script:fileName = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:key, $script:value = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:filePath = Join-Path (Join-Path $script:base $script:folder) $script:fileName
        $script:files = @{ $script:filePath = @{ $script:key = $script:value } | ConvertTo-Json }
        $script:environmentDirectory = Join-Path $script:base (Get-LowercaseToken)
        $script:relative = Join-Path (Join-Path ([IO.Path]::GetRelativePath($script:environmentDirectory, $script:base)) $script:folder) $script:fileName
    }
    It 'must-resolve: a File entry takes its key from the file named relative to the environment file''s folder' {
        Resolve-GateEnvironmentValue -Value (@{ File = $script:relative; Key = $script:key }) -BaseDirectory $script:environmentDirectory |
            Should -BeExactly $script:value
    }
    It 'must-fail: a File entry naming a key the file lacks stops the gate' {
        $missing = Get-LowercaseToken
        { Resolve-GateEnvironmentValue -Value (@{ File = $script:relative; Key = $missing }) -BaseDirectory $script:environmentDirectory } |
            Should -Throw -ExpectedMessage ($script:environmentKeyAbsent -f $missing, $script:filePath)
    }
    It 'must-fail: a File entry naming an absent file stops the gate' {
        $absent = Get-LowercaseToken
        { Resolve-GateEnvironmentValue -Value (@{ File = $absent; Key = $script:key }) -BaseDirectory $script:environmentDirectory } |
            Should -Throw -ExpectedMessage ($script:environmentFileAbsent -f (Join-Path $script:environmentDirectory $absent))
    }
    It 'control: an entry that is neither a string nor a reference is refused' {
        { Resolve-GateEnvironmentValue -Value (@{ Other = Get-LowercaseToken }) -BaseDirectory $script:environmentDirectory } |
            Should -Throw -ExpectedMessage $script:environmentEntryShape
    }
    It 'must-fail: a Key Vault entry in a file that declares no vault stops the gate' {
        $secret = Get-LowercaseToken
        { Resolve-GateEnvironmentValue -Value (@{ KeyVault = $secret }) -Vault $null -BaseDirectory $script:environmentDirectory } |
            Should -Throw -ExpectedMessage ($script:keyVaultUndeclared -f $secret)
    }
}

Describe 'Read-GateKeyVaultSecret' {
    BeforeEach {
        $script:vault, $script:name = (Get-LowercaseToken), (Get-LowercaseToken)
    }
    It 'returns the secret az prints for the vault and name it is given' {
        $secret = Get-LowercaseToken
        $expected = Get-KeyVaultSecretArgument -Vault $script:vault -Name $script:name
        Mock Invoke-GateCommand { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@($secret) } } -ParameterFilter {
            $Command -eq $script:azCommand -and "$Arguments" -ceq "$expected" }
        Mock Invoke-GateCommand { throw [InvalidOperationException]::new() }
        Read-GateKeyVaultSecret -Vault $script:vault -Name $script:name | Should -BeExactly $secret
    }
    It 'must-ask: az shows the secret and prints its value alone' {
        $arguments = Get-KeyVaultSecretArgument -Vault $script:vault -Name $script:name
        $arguments | Should -Be (@($script:keyVaultShowArguments) + @($script:vaultNameOption, $script:vault, $script:secretNameOption, $script:name) + @($script:secretValueArguments))
    }
    It 'must-fail: an az exit that is not zero stops the gate, naming the exit' {
        $code = Get-GeneratedNumber
        Mock Invoke-GateCommand { [pscustomobject]@{ ExitCode = $code; Output = [string[]]@(Get-LowercaseToken) } }
        { Read-GateKeyVaultSecret -Vault $script:vault -Name $script:name } | Should -Throw -ExpectedMessage ($script:keyVaultUnreadable -f $script:vault, $script:name, $code)
    }
    It 'must-fail: a secret that comes back empty stops the gate' {
        Mock Invoke-GateCommand { [pscustomobject]@{ ExitCode = $script:commandSucceeded; Output = [string[]]@(' ') } }
        { Read-GateKeyVaultSecret -Vault $script:vault -Name $script:name } | Should -Throw -ExpectedMessage ($script:keyVaultUnreadable -f $script:vault, $script:name, $script:commandSucceeded)
    }
}

Describe 'Resolve-GatePlaceholder' {
    BeforeEach {
        $script:variables = @{}
        $script:name, $script:value = (Get-UppercaseToken), (Get-LowercaseToken)
    }
    It 'must-expand: a placeholder takes the named variable''s value' {
        $script:variables["$($script:name)"] = $script:value
        Resolve-GatePlaceholder "{{$($script:name)}}" | Should -BeExactly $script:value
    }
    It 'must-expand: a placeholder unset in the process takes the Machine scope''s value' {
        $script:variables["$([EnvironmentVariableTarget]::Machine)/$($script:name)"] = $script:value
        Resolve-GatePlaceholder "{{$($script:name)}}" | Should -BeExactly $script:value
    }
    It 'must-fail: a placeholder naming an unset variable stops the gate' {
        { Resolve-GatePlaceholder "{{$($script:name)}}" } | Should -Throw -ExpectedMessage "*$($script:placeholderUnset -f $script:name)*"
    }
}

Describe 'Get-GateMachineEnvironmentPath' {
    BeforeEach {
        $script:directory = Join-Path $TestDrive (Get-LowercaseToken)
        $script:machine = Get-LowercaseToken
        $script:folders = @($script:directory)
        $script:expected = Get-MachineFile -Directory $script:directory -Machine $script:machine
    }
    It 'must-find: the file named for the machine in the environment directory' {
        $script:files = @{ $script:expected = $null }
        Get-GateMachineEnvironmentPath -Directory $script:directory -Machine $script:machine | Should -Be $script:expected
    }
    It 'must-fail: a named directory that is absent stops the gate, naming the variable and the directory' {
        $script:folders = @()
        { Get-GateMachineEnvironmentPath -Directory $script:directory -Machine $script:machine } |
            Should -Throw -ExpectedMessage ($script:environmentDirectoryAbsent -f $script:gateEnvironmentVariable, $script:directory)
    }
    It 'control: a run naming no directory gets no path' {
        Get-GateMachineEnvironmentPath -Directory $null -Machine $script:machine | Should -BeNullOrEmpty
    }
    It 'control: a machine with no file gets no path' {
        $script:files = @{}
        Get-GateMachineEnvironmentPath -Directory $script:directory -Machine $script:machine | Should -BeNullOrEmpty
    }
    It 'must-default: the machine is the one the operating system names' {
        Mock Get-GateMachineName { $script:machine }
        $script:files = @{ $script:expected = $null }
        Get-GateMachineEnvironmentPath -Directory $script:directory | Should -Be $script:expected
    }
}

Describe 'Get-GateEnvironmentDirectory' {
    BeforeEach {
        $script:variables = @{}
        $script:directory = Join-Path $TestDrive (Get-LowercaseToken)
    }
    It 'must-read: the directory comes from GATE_ENVIRONMENT_DIRECTORY in the process' {
        $script:variables[$script:gateEnvironmentVariable] = $script:directory
        $script:variables["$([EnvironmentVariableTarget]::User)/$($script:gateEnvironmentVariable)"] = Join-Path $TestDrive (Get-LowercaseToken)
        Get-GateEnvironmentDirectory | Should -BeExactly $script:directory
    }
    It 'must-read: a process with none takes the User scope''s directory' {
        $script:variables["$([EnvironmentVariableTarget]::User)/$($script:gateEnvironmentVariable)"] = $script:directory
        Get-GateEnvironmentDirectory | Should -BeExactly $script:directory
    }
}
