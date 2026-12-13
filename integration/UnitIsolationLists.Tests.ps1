#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\UnitIsolationRules.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\TestSkipRules.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyle\CodeStyleRules\UnitIsolationRules.ps1')
    function Get-EngineFact {
        $commands = @($script:powerShellPureCommands) + @($script:powerShellIoParameterCommands) + @($script:powerShellNewObjectCommand) | Select-Object -Unique
        & pwsh -NoProfile -NonInteractive -Command {
            param([string[]]$Commands, [string[]]$Aliases, [string[]]$Pester, [string[]]$Types, [string[]]$Members, [string[]]$Constructors, [string]$Separator)
            Import-Module Pester
            $cmdlets = @{}
            foreach ($name in $Commands) {
                $found = Get-Command -Name $name -CommandType Cmdlet -ErrorAction SilentlyContinue
                $cmdlets[$name] = [pscustomobject]@{ Module = $found.ModuleName; Parameters = @($found.Parameters.Keys) }
            }
            $aliasDefinitions = @{}
            foreach ($name in $Aliases) { $aliasDefinitions[$name] = (Get-Alias -Name ([WildcardPattern]::Escape($name)) -ErrorAction SilentlyContinue).Definition }
            $pesterModules = @{}
            foreach ($name in $Pester) { $pesterModules[$name] = (Get-Command -Name $name -ErrorAction SilentlyContinue).ModuleName }
            $typeNames = @{}
            foreach ($name in $Types) { $typeNames[$name] = ($name -as [type]).FullName }
            $staticMembers = @{}
            foreach ($entry in $Members) {
                $type, $member = $entry -split [regex]::Escape($Separator)
                $staticMembers[$entry] = [bool]@(($type -as [type]).GetMember($member, [Reflection.BindingFlags]::Public -bor [Reflection.BindingFlags]::Static)).Count
            }
            $argumentFree = @{}
            foreach ($name in $Constructors) { $argumentFree[$name] = $null -ne ($name -as [type]).GetConstructor([Type]::EmptyTypes) }
            [pscustomobject]@{ Cmdlets = $cmdlets; Aliases = $aliasDefinitions; Pester = $pesterModules; Types = $typeNames; Members = $staticMembers; Constructors = $argumentFree }
        } -args $commands, @($script:powerShellPureAliases), @($script:pesterCommands), @($script:powerShellPureTypes), @($script:powerShellPureMembers), @($script:powerShellPureConstructors), $script:powerShellMemberSeparator
    }
    $script:engine = Get-EngineFact
}

Describe 'The pure command list, resolved by a fresh PowerShell' {
    It 'must-ship: every pure command is a cmdlet of the PowerShell core modules (<_>)' -ForEach @($script:powerShellPureCommands) {
        $script:powerShellPureCommandModules | Should -Contain $script:engine.Cmdlets[$_].Module
    }
    It 'must-resolve: every pure alias stands for a pure command (<_>)' -ForEach @($script:powerShellPureAliases) {
        $script:powerShellPureCommands | Should -Contain $script:engine.Aliases[$_]
    }
    It 'must-ship: every Pester command a unit test may run is Pester''s (<_>)' -ForEach @($script:pesterCommands) {
        $script:engine.Pester[$_] | Should -Be $script:pesterModule
    }
    It 'must-name: every parameter that leaves the process is a parameter of its pure command (<_>)' -ForEach @($script:powerShellIoParameterCommands) {
        $parameters = @($script:engine.Cmdlets[$_].Parameters)
        @($script:powerShellPureCommandIoParameters[$_] | Where-Object { $parameters -notcontains $_ }) | Should -BeNullOrEmpty
    }
}

Describe 'The pure type lists, resolved by a fresh PowerShell' {
    It 'must-resolve: every pure type is a type (<_>)' -ForEach @($script:powerShellPureTypes) {
        $script:engine.Types[$_] | Should -Be $_
    }
    It 'must-resolve: every pure member is a static member of its type (<_>)' -ForEach @($script:powerShellPureMembers) {
        $script:engine.Members[$_] | Should -BeTrue
    }
    It 'must-resolve: every type allowed only its argument-free constructor has one (<_>)' -ForEach @($script:powerShellPureConstructors) {
        $script:engine.Constructors[$_] | Should -BeTrue
    }
    It 'must-name: New-Object takes the type and argument parameters the rule binds' {
        $parameters = @($script:engine.Cmdlets[$script:powerShellNewObjectCommand].Parameters)
        @($script:powerShellNewObjectTypeParameter, $script:powerShellNewObjectArgumentParameter | Where-Object { $parameters -notcontains $_ }) | Should -BeNullOrEmpty
    }
}
