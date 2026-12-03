#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateEnvironment.ps1')
    function Get-RandomWord { [guid]::NewGuid().ToString('N') }
    $script:files = @{}
    $script:variables = @{}
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { $script:variables["$Scope/$Name"] }
    Mock Set-GateVariable { $script:variables["$Name"] = $Value }
}

Describe 'Set-GateMachineEnvironment' {
    BeforeEach {
        Mock Publish-GateLine { }
        $script:repo = Get-RandomWord
        $script:plainName = "GATEENV_$(Get-RandomWord)"
        $script:plainValue = Get-RandomWord
        $script:secretName = "GATEENV_$(Get-RandomWord)"
        $script:secretValue = Get-RandomWord
        $script:vault = Get-RandomWord
        $script:keyVaultSecret = Get-RandomWord
        $script:sharedName = "GATEENV_$(Get-RandomWord)"
        $script:sharedValue = Get-RandomWord
        $script:otherName = "GATEENV_$(Get-RandomWord)"
        $script:path = "C:\w\environment\$(Get-RandomWord).environment.json"
        $document = [ordered]@{
            keyVault = $script:vault
            repos    = [ordered]@{
                '*'            = [ordered]@{ $script:sharedName = $script:sharedValue }
                $script:repo   = [ordered]@{ $script:plainName = $script:plainValue; $script:secretName = [ordered]@{ KeyVault = $script:keyVaultSecret } }
                (Get-RandomWord)     = [ordered]@{ $script:otherName = (Get-RandomWord) }
            }
        }
        $script:files = @{ $script:path = $document | ConvertTo-Json -Depth 5 }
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
        $script:variables['GATE_RUN_KIND'] = Get-RandomWord

        Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $script:reader

        $script:variables.ContainsKey("$($script:plainName)") | Should -BeFalse
        $script:reads.Count | Should -Be 0
    }
    It 'must-skip: a triage gate never looks for the machine environment file it does not apply' {
        $script:variables['GATE_RUN_KIND'] = Get-RandomWord
        Mock Get-GateMachineEnvironmentPath { $script:path }

        Set-GateMachineEnvironment -Repo $script:repo -ReadSecret $script:reader

        Should -Invoke Get-GateMachineEnvironmentPath -Times 0 -Exactly
    }
    It 'control: an operator gate given no path looks the machine environment file up' {
        Mock Get-GateMachineEnvironmentPath { $script:path }

        Set-GateMachineEnvironment -Repo $script:repo -ReadSecret $script:reader

        Should -Invoke Get-GateMachineEnvironmentPath -Times 1 -Exactly
        $script:variables["$($script:plainName)"] | Should -BeExactly $script:plainValue
    }
    It 'control: a machine with no environment file changes nothing' {
        Set-GateMachineEnvironment -Repo $script:repo -Path $null -ReadSecret $script:reader

        Should -Invoke Set-GateVariable -Times 0 -Exactly
    }
    It 'must-fail: a secret the vault cannot return stops the gate instead of falling back to a local default' {
        $failing = { param($Vault, $Name) throw "no secret $Vault/$Name" }

        { Set-GateMachineEnvironment -Repo $script:repo -Path $script:path -ReadSecret $failing } | Should -Throw "*$($script:keyVaultSecret)*"
    }
}

Describe 'Resolve-GateEnvironmentValue' {
    BeforeEach {
        $script:base = "C:\w\$(Get-RandomWord)"
        $script:folder = Get-RandomWord
        $script:fileName = "$(Get-RandomWord).json"
        $script:key = Get-RandomWord
        $script:value = Get-RandomWord
        $script:files = @{ (Join-Path (Join-Path $script:base $script:folder) $script:fileName) = @{ $script:key = $script:value } | ConvertTo-Json }
        $script:environmentDirectory = Join-Path $script:base (Get-RandomWord)
        $script:relative = "..\$($script:folder)\$($script:fileName)"
    }
    It 'must-resolve: a File entry takes its key from the file named relative to the environment file''s folder' {
        Resolve-GateEnvironmentValue -Value ([pscustomobject]@{ File = $script:relative; Key = $script:key }) -BaseDirectory $script:environmentDirectory |
            Should -BeExactly $script:value
    }
    It 'must-fail: a File entry naming a key the file lacks stops the gate' {
        $missing = Get-RandomWord
        { Resolve-GateEnvironmentValue -Value ([pscustomobject]@{ File = $script:relative; Key = $missing }) -BaseDirectory $script:environmentDirectory } |
            Should -Throw "*names $missing in*"
    }
    It 'must-fail: a File entry naming an absent file stops the gate' {
        { Resolve-GateEnvironmentValue -Value ([pscustomobject]@{ File = "$(Get-RandomWord).json"; Key = $script:key }) -BaseDirectory $script:environmentDirectory } |
            Should -Throw '*which is absent*'
    }
    It 'control: an entry that is neither a string nor a reference is refused' {
        { Resolve-GateEnvironmentValue -Value ([pscustomobject]@{ Other = Get-RandomWord }) -BaseDirectory $script:environmentDirectory } |
            Should -Throw '*neither a string*'
    }
}

Describe 'Read-GateKeyVaultSecret' {
    It 'returns the secret az prints for the vault and name it is given' {
        $vault = Get-RandomWord
        $name = Get-RandomWord
        $secret = Get-RandomWord
        Mock Invoke-GateCommand { [pscustomobject]@{ ExitCode = 0; Output = [string[]]@($secret) } } -ParameterFilter {
            $Command -eq 'az' -and ($Arguments -join ' ') -eq "keyvault secret show --vault-name $vault --name $name --query value --output tsv" }
        Mock Invoke-GateCommand { throw 'unexpected az call' }
        Read-GateKeyVaultSecret -Vault $vault -Name $name | Should -BeExactly $secret
    }
    It 'must-fail: an az exit that is not zero stops the gate, naming the exit' {
        Mock Invoke-GateCommand { [pscustomobject]@{ ExitCode = 3; Output = [string[]]@() } }
        { Read-GateKeyVaultSecret -Vault (Get-RandomWord) -Name (Get-RandomWord) } | Should -Throw '*(az exit 3)*'
    }
    It 'must-fail: a secret that comes back empty stops the gate' {
        Mock Invoke-GateCommand { [pscustomobject]@{ ExitCode = 0; Output = [string[]]@(' ') } }
        { Read-GateKeyVaultSecret -Vault (Get-RandomWord) -Name (Get-RandomWord) } | Should -Throw '*holds no readable secret*'
    }
}

Describe 'Resolve-GatePlaceholder' {
    BeforeEach {
        $script:variables = @{}
        $script:name = "GATEENV_$(Get-RandomWord)"
        $script:value = Get-RandomWord
    }
    It 'must-expand: a placeholder takes the named variable''s value' {
        $script:variables["$($script:name)"] = $script:value
        Resolve-GatePlaceholder "{{$($script:name)}}" | Should -BeExactly $script:value
    }
    It 'must-expand: a placeholder unset in the process takes the Machine scope''s value' {
        $script:variables["Machine/$($script:name)"] = $script:value
        Resolve-GatePlaceholder "{{$($script:name)}}" | Should -BeExactly $script:value
    }
    It 'must-fail: a placeholder naming an unset variable stops the gate' {
        { Resolve-GatePlaceholder "{{$($script:name)}}" } | Should -Throw "*$($script:name)*"
    }
}

Describe 'Get-GateMachineEnvironmentPath' {
    It 'must-find: the file named for the machine in the environment directory' {
        $machine = Get-RandomWord
        $expected = "C:\w\environment\$machine.environment.json"
        $script:files = @{ $expected = '{}' }

        Get-GateMachineEnvironmentPath -Directory 'C:\w\environment' -Machine $machine | Should -Be $expected
    }
    It 'control: a machine with no file gets no path' {
        $script:files = @{}
        Get-GateMachineEnvironmentPath -Directory 'C:\w\environment' -Machine (Get-RandomWord) | Should -BeNullOrEmpty
    }
    It 'must-default: the machine is the one COMPUTERNAME holds' {
        $machine = Get-RandomWord
        $script:variables = @{ COMPUTERNAME = $machine }
        $expected = "C:\w\environment\$machine.environment.json"
        $script:files = @{ $expected = '{}' }
        Get-GateMachineEnvironmentPath -Directory 'C:\w\environment' | Should -Be $expected
    }
}

Describe 'Get-GateEnvironmentDirectory' {
    BeforeEach {
        $script:variables = @{}
        $script:directory = "C:\w\$(Get-RandomWord)"
    }
    It 'must-read: the directory comes from GATE_ENVIRONMENT_DIRECTORY in the process' {
        $script:variables['GATE_ENVIRONMENT_DIRECTORY'] = $script:directory
        $script:variables['User/GATE_ENVIRONMENT_DIRECTORY'] = "C:\w\$(Get-RandomWord)"
        Get-GateEnvironmentDirectory | Should -BeExactly $script:directory
    }
    It 'must-read: a process with none takes the User scope''s directory' {
        $script:variables['User/GATE_ENVIRONMENT_DIRECTORY'] = $script:directory
        Get-GateEnvironmentDirectory | Should -BeExactly $script:directory
    }
}
