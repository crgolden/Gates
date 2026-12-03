#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
    Mock Get-GateChildName { throw 'Get-GateChildName is an adapter, which a unit test replaces' }
    Mock Open-GateLockFile { throw 'Open-GateLockFile is an adapter, which a unit test replaces' }
    Mock Read-GateFileText { throw 'Read-GateFileText is an adapter, which a unit test replaces' }
    Mock Test-GateFile { throw 'Test-GateFile is an adapter, which a unit test replaces' }
    Mock Test-GatePath { throw 'Test-GatePath is an adapter, which a unit test replaces' }
    Mock Write-GateFileInPlace { throw 'Write-GateFileInPlace is an adapter, which a unit test replaces' }
    Mock Write-GateFileText { throw 'Write-GateFileText is an adapter, which a unit test replaces' }
    function Get-ScratchWord { [guid]::NewGuid().ToString('N').Substring(0, 8) }
}

Describe 'Get-GateScratchPath and Initialize-GateScratchRoot' {
    BeforeEach {
        $script:stateRoot = "C:\w\state-$(Get-ScratchWord)"
        Mock Get-GateStateRoot { $script:stateRoot }
        Mock New-GateDirectory { }
        $script:scratchRoot = Join-Path $script:stateRoot 's'
    }
    It 'must-not: Get-GateScratchPath names the path under the state root''s scratch folder and creates nothing' {
        $name = "leaf-$(Get-ScratchWord)"
        Get-GateScratchPath -Name $name | Should -BeExactly (Join-Path $script:scratchRoot $name)
        Should -Invoke New-GateDirectory -Times 0
    }
    It 'must-create: Initialize-GateScratchRoot creates the scratch folder' {
        Initialize-GateScratchRoot
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq $script:scratchRoot }
    }
}

Describe 'Remove-GateFixtureTree' {
    It 'control: a tree the removal clears leaves nothing and does not throw' {
        Mock Remove-GateTree { @() }
        $tree = "C:\w\tree-$(Get-ScratchWord)"
        { Remove-GateFixtureTree -Path $tree } | Should -Not -Throw
        Should -Invoke Remove-GateTree -Times 1 -Exactly -ParameterFilter { $Path -eq $tree }
    }
    It 'must-throw: a tree the removal leaves paths in fails the teardown, naming the first' {
        $left = "C:\w\tree\objects\$(Get-ScratchWord)"
        Mock Remove-GateTree { @($left, 'C:\w\tree') }
        { Remove-GateFixtureTree -Path 'C:\w\tree' } | Should -Throw "fixture teardown left 2 path(s) under C:\w\tree: $left"
    }
}
