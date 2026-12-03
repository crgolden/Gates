#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateDependencies.ps1')
    $script:pin = @([pscustomobject]@{ name = 'Pester'; version = '5.7.1' })
    Import-Module PowerShellGet -ErrorAction Stop
}

Describe 'Install-GateDependency' {
    It 'leaves a module present at the pinned version alone' {
        Mock Get-Module { [pscustomobject]@{ Name = 'Pester'; Version = [version]'5.7.1' } }
        Mock Install-Module { }
        $result = @($script:pin | Install-GateDependency)
        $result[0].State | Should -Be 'present'
        Should -Invoke Install-Module -Times 0
    }
    It 'installs a module present only at another version, for the current user at the pinned version' {
        Mock Get-Module { [pscustomobject]@{ Name = 'Pester'; Version = [version]'3.4.0' } }
        Mock Install-Module { }
        $result = @($script:pin | Install-GateDependency)
        $result[0].State | Should -Be 'installed'
        Should -Invoke Install-Module -Times 1 -ParameterFilter {
            $Name -eq 'Pester' -and $RequiredVersion -eq '5.7.1' -and $Scope -eq 'CurrentUser' -and $Repository -eq 'PSGallery' }
    }
    It 'reports a failed install with its reason and does not throw' {
        Mock Get-Module { }
        Mock Install-Module { throw 'PSGallery is unreachable' }
        $result = @($script:pin | Install-GateDependency)
        $result[0].State | Should -Be 'failed'
        $result[0].Detail | Should -Match 'unreachable'
    }
    It 'reads the module pins from the dependencies file it is given' {
        $name = [guid]::NewGuid().ToString('N')
        $path = "modules-$name.json"
        $json = @{ powershellModules = @(@{ name = $name; version = '1.2.3' }) } | ConvertTo-Json -Depth 4
        Mock Read-GateFileText { $json }
        $pins = @(Get-GateDependency -Path $path)
        $pins.name | Should -Be @($name)
        $pins[0].version | Should -Be '1.2.3'
        Should -Invoke Read-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $path }
    }
}

Describe 'Test-ManifestUsesPowerShellModule' {
    It 'must-find: a manifest with a Pester step uses the pinned modules' {
        Test-ManifestUsesPowerShellModule -Manifest @{ Steps = @(@{ Name = "$(New-Guid)"; Pester = @{ Paths = @('*') } }) } | Should -BeTrue
    }
    It 'must-find: a manifest whose probe runs a folder with Pester uses the pinned modules' {
        $manifest = @{ Steps = @(@{ Name = "$(New-Guid)"; Run = @('x') }); Probe = @{ Kind = 'node'; Roots = @{ "$(New-Guid)" = 'pester' } } }
        Test-ManifestUsesPowerShellModule -Manifest $manifest | Should -BeTrue
    }
    It 'control: a manifest with neither uses none' {
        $manifest = @{ Steps = @(@{ Name = "$(New-Guid)"; Run = @('x') }); Probe = @{ Kind = 'node'; Roots = @{ "$(New-Guid)" = 'vitest' } } }
        Test-ManifestUsesPowerShellModule -Manifest $manifest | Should -BeFalse
    }
}
