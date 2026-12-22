#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
}

Describe 'Get-GateFolder and Set-GateFolder' {
    BeforeEach { $script:before = Get-GateFolder }
    AfterEach { Set-GateFolder -Path $script:before }
    It 'must-move: the folder set is the folder read back' {
        $folder = Join-Path $TestDrive (Get-LowercaseToken)
        New-Item -ItemType Directory -Path $folder | Out-Null
        Set-GateFolder -Path $folder
        Get-GateFolder | Should -Be $folder
    }
    It 'must-move: the process''s own folder moves with it, so a relative .NET path resolves where a child started in that folder would resolve it' {
        $folder = Join-Path $TestDrive (Get-LowercaseToken)
        New-Item -ItemType Directory -Path $folder | Out-Null
        Set-GateFolder -Path $folder
        [Environment]::CurrentDirectory | Should -Be $folder
    }
}

Describe 'Get-GateTempFolder' {
    It 'must-name: a folder that exists on this machine' {
        Test-Path -LiteralPath (Get-GateTempFolder) -PathType Container | Should -BeTrue
    }
}
