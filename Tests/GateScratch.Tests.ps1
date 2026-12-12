#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Get-GateChildName { throw [InvalidOperationException]::new() }
    Mock Open-GateLockFile { throw [InvalidOperationException]::new() }
    Mock Lock-GateFile { throw [InvalidOperationException]::new() }
    Mock Wait-GateFileLock { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Test-GatePath { throw [InvalidOperationException]::new() }
    Mock Write-GateFileInPlace { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
}

Describe 'Get-GateScratchPath and Initialize-GateScratchRoot' {
    BeforeEach {
        $script:stateRoot = Join-Path $TestDrive (Get-LowercaseToken)
        Mock Get-GateStateRoot { $script:stateRoot }
        $script:made = [Collections.Generic.List[string]]::new()
        Mock New-GateDirectory { $script:made.Add($Path) }
        $script:scratchRoot = Join-Path $script:stateRoot $script:gateScratchFolder
    }
    It 'must-not: Get-GateScratchPath names the path under the state root''s scratch folder and creates nothing' {
        $name = Get-LowercaseToken
        Get-GateScratchPath -Name $name | Should -BeExactly (Join-Path $script:scratchRoot $name)
        Should -Not -Invoke New-GateDirectory
    }
    It 'must-create: Initialize-GateScratchRoot creates the scratch folder' {
        Initialize-GateScratchRoot
        $script:made | Should -Be $script:scratchRoot
    }
}

Describe 'Remove-GateFixtureTree' {
    It 'control: a tree the removal clears leaves nothing and does not throw' {
        $script:removed = [Collections.Generic.List[string]]::new()
        Mock Remove-GateTree { $script:removed.Add($Path); @() }
        $tree = Join-Path $TestDrive (Get-LowercaseToken)
        { Remove-GateFixtureTree -Path $tree } | Should -Not -Throw
        $script:removed | Should -Be $tree
    }
    It 'must-throw: a tree the removal leaves paths in fails the teardown, naming the first' {
        $tree = Join-Path $TestDrive (Get-LowercaseToken)
        $left = Join-Path $tree (Get-LowercaseToken)
        $script:remaining = @($left, $tree)
        Mock Remove-GateTree { $script:remaining }
        { Remove-GateFixtureTree -Path $tree } | Should -Throw ($script:fixtureTeardownLeft -f $script:remaining.Count, $tree, $left)
    }
}
