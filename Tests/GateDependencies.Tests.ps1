#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateDependencies.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-GeneratedVersion { [version]::new((Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)) }
    $script:module = Get-LowercaseToken
    $script:version = Get-GeneratedVersion
    $script:pin = @([pscustomobject]@{ name = $script:module; version = [string]$script:version })
    Import-Module PowerShellGet -ErrorAction Stop
}

Describe 'Install-GateDependency' {
    It 'leaves a module present at the pinned version alone' {
        Mock Get-Module { [pscustomobject]@{ Name = $script:module; Version = $script:version } }
        Mock Install-Module { }
        $result = @($script:pin | Install-GateDependency)
        $result[0].State | Should -Be $script:dependencyPresent
        Should -Invoke Install-Module -Times 0
    }
    It 'installs a module present only at another version, for the current user at the pinned version' {
        Mock Get-Module { [pscustomobject]@{ Name = $script:module; Version = [version]::new($script:version.Major + 1, $script:version.Minor) } }
        Mock Install-Module { }
        $result = @($script:pin | Install-GateDependency)
        $result[0].State | Should -Be $script:dependencyInstalled
        Should -Invoke Install-Module -Times 1 -ParameterFilter {
            $Name -eq $script:module -and $RequiredVersion -eq [string]$script:version -and $Scope -eq $script:dependencyScope -and $Repository -eq $script:dependencyRepository }
    }
    It 'reports a failed install with its reason and does not throw' {
        $script:reason = Get-LowercaseToken
        Mock Get-Module { }
        Mock Install-Module { throw $script:reason }
        $result = @($script:pin | Install-GateDependency)
        $result[0].State | Should -Be $script:dependencyFailed
        $result[0].Detail | Should -Be $script:reason
    }
    It 'reads the module pins from the dependencies file it is given' {
        $name = Get-LowercaseToken
        $path = Get-LowercaseToken
        $version = [string](Get-GeneratedVersion)
        $json = @{ powershellModules = @(@{ name = $name; version = $version }) } | ConvertTo-Json
        Mock Read-GateFileText { $json }
        $pins = @(Get-GateDependency -Path $path)
        $pins.name | Should -Be @($name)
        $pins[0].version | Should -Be $version
        Should -Invoke Read-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $path }
    }
}

Describe 'Test-ManifestUsesPowerShellModule' {
    BeforeEach {
        $script:step = @{ Name = Get-LowercaseToken; Run = @(Get-LowercaseToken) }
    }
    It 'must-find: a manifest with a Pester step uses the pinned modules' {
        Test-ManifestUsesPowerShellModule -Manifest @{ Steps = @(@{ Name = Get-LowercaseToken; Pester = @{ Paths = @(Get-LowercaseToken) } }) } | Should -BeTrue
    }
    It 'must-find: a manifest whose probe runs a folder with Pester uses the pinned modules' {
        $manifest = @{ Steps = @($script:step); Probe = @{ Kind = Get-LowercaseToken; Roots = @{ (Get-LowercaseToken) = $script:pesterProbeKind } } }
        Test-ManifestUsesPowerShellModule -Manifest $manifest | Should -BeTrue
    }
    It 'control: a manifest with neither uses none' {
        $manifest = @{ Steps = @($script:step); Probe = @{ Kind = Get-LowercaseToken; Roots = @{ (Get-LowercaseToken) = Get-LowercaseToken } } }
        Test-ManifestUsesPowerShellModule -Manifest $manifest | Should -BeFalse
    }
}
