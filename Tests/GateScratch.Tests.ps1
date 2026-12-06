#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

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
        Mock New-GateDirectory { }
        $script:scratchRoot = Join-Path $script:stateRoot $script:gateScratchFolder
    }
    It 'must-not: Get-GateScratchPath names the path under the state root''s scratch folder and creates nothing' {
        $name = Get-LowercaseToken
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
        $tree = Join-Path $TestDrive (Get-LowercaseToken)
        { Remove-GateFixtureTree -Path $tree } | Should -Not -Throw
        Should -Invoke Remove-GateTree -Times 1 -Exactly -ParameterFilter { $Path -eq $tree }
    }
    It 'must-throw: a tree the removal leaves paths in fails the teardown, naming the first' {
        $tree = Join-Path $TestDrive (Get-LowercaseToken)
        $script:remaining = @((Join-Path $tree (Get-LowercaseToken)), $tree)
        Mock Remove-GateTree { $script:remaining }
        { Remove-GateFixtureTree -Path $tree } | Should -Throw ($script:fixtureTeardownLeft -f $script:remaining.Count, $tree, $script:remaining[0])
    }
}
