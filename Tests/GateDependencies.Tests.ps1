#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateDependencies.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-GeneratedVersion { [version]::new((Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)) }
    $script:module = Get-LowercaseToken
    $script:version = Get-GeneratedVersion
    $script:pin = @([pscustomobject]@{ name = $script:module; version = [string]$script:version })
    function Get-PinnedManifest([string]$Root, [string]$Version) {
        Join-Path (Join-Path (Join-Path $Root $script:module) $Version) ($script:moduleManifestFormat -f $script:module)
    }
}

Describe 'Install-GateDependency' {
    BeforeAll {
        Mock Get-GateVariable { @($script:firstRoot, $script:secondRoot) -join [IO.Path]::PathSeparator } -ParameterFilter { $Name -eq $script:modulePathVariable }
        Mock Test-GateFile { $false }
    }
    BeforeEach {
        $script:firstRoot, $script:secondRoot = (Join-Path $TestDrive (Get-LowercaseToken)), (Join-Path $TestDrive (Get-LowercaseToken))
    }
    It 'leaves a module present at the pinned version under any module path root alone' {
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq (Get-PinnedManifest -Root $script:secondRoot -Version $script:version) }
        Mock Install-GateModule { }
        $result = @($script:pin | Install-GateDependency)
        $result.State | Should -Be @($script:dependencyPresent)
        Should -Not -Invoke Install-GateModule
    }
    It 'installs a module present only at another version, for the current user at the pinned version' {
        $script:otherManifest = Get-PinnedManifest -Root $script:firstRoot -Version (Get-GeneratedVersion)
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq $script:otherManifest }
        $script:installs = [Collections.Generic.List[string]]::new()
        Mock Install-GateModule { $script:installs.Add("$Name $RequiredVersion $Scope $Repository") }
        $result = @($script:pin | Install-GateDependency)
        $result.State | Should -Be @($script:dependencyInstalled)
        $script:installs | Should -Be "$($script:module) $($script:version) $($script:dependencyScope) $($script:dependencyRepository)"
    }
    It 'reports a failed install with its reason and does not throw' {
        $script:reason = Get-LowercaseToken
        Mock Install-GateModule { throw $script:reason }
        $result = @($script:pin | Install-GateDependency)
        $result.State | Should -Be @($script:dependencyFailed)
        $result.Detail | Should -Be @($script:reason)
    }
    It 'reads the module pins from the dependencies file it is given' {
        $name = Get-LowercaseToken
        $path = Get-LowercaseToken
        $version = [string](Get-GeneratedVersion)
        $json = @{ powershellModules = @(@{ name = $name; version = $version }) } | ConvertTo-Json
        $script:reads = [Collections.Generic.List[string]]::new()
        Mock Read-GateFileText { $script:reads.Add($Path); $json }
        $pins = @(Get-GateDependency -Path $path)
        $pins.name | Should -Be @($name)
        $pins.version | Should -Be @($version)
        $script:reads | Should -Be $path
    }
}
