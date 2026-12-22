#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    $library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $library 'GateFileIO.ps1')
    . (Join-Path $library 'GateFileWriteIO.ps1')
    . (Join-Path $library 'GateScratch.ps1')
    . (Join-Path $library 'GateGitIO.ps1')
    . (Join-Path $library 'GateProcessIO.ps1')
    . (Join-Path $library 'GateVariableIO.ps1')
    . (Join-Path $library 'GateFolderIO.ps1')
    . (Join-Path $library 'GateRunspaceIO.ps1')
    . (Join-Path $library 'GateCommand.ps1')
    . (Join-Path $library 'Testing\Generated.ps1')
    $script:repo = Join-Path $TestDrive (Get-LowercaseToken)
    New-Item -ItemType Directory -Force -Path $script:repo | Out-Null
    git -C $script:repo init --quiet
    git -C $script:repo config core.fsmonitor false
    $script:tracked = Get-LowercaseToken
    $script:untracked = Get-LowercaseToken
    $script:ignored = Get-LowercaseToken
    $excludes = Join-Path $TestDrive (Get-LowercaseToken)
    Set-Content -LiteralPath $excludes -Value $script:ignored
    git -C $script:repo config core.excludesFile $excludes
    Set-Content -LiteralPath (Join-Path $script:repo $script:tracked) -Value (Get-LowercaseToken)
    git -C $script:repo add -- $script:tracked
    Set-Content -LiteralPath (Join-Path $script:repo $script:untracked) -Value (Get-LowercaseToken)
    Set-Content -LiteralPath (Join-Path $script:repo $script:ignored) -Value (Get-LowercaseToken)
}

AfterAll {
    Remove-GateFixtureTree -Path $script:repo
}

Describe 'Get-GateRepoFile' {
    It 'lists tracked and untracked files and leaves out an ignored one' {
        $files = Get-GateRepoFile -RepoPath $script:repo
        $files | Should -Contain $script:tracked
        $files | Should -Contain $script:untracked
        $files | Should -Not -Contain $script:ignored
    }
}

Describe 'Invoke-GateGit' {
    It 'returns the command''s output and its exit code' {
        $result = Invoke-GateGit -RepoPath $script:repo -Arguments $script:gitRepoFileArguments
        $result.ExitCode | Should -Be $script:commandSucceeded
        $result.Output | Should -Contain $script:tracked
    }
    It 'control: a failing command returns its exit code and leaves its error out of the output' {
        $result = Invoke-GateGit -RepoPath $script:repo -Arguments @(Get-LowercaseToken)
        $result.ExitCode | Should -Not -Be $script:commandSucceeded
        $result.Output | Should -BeNullOrEmpty
    }
    It 'must-pass: git reads the index file the variables it runs under name' {
        $index = Join-Path $TestDrive (Get-LowercaseToken)
        $listFiles, $null = $script:gitRepoFileArguments
        $listCached = @($listFiles)
        (Invoke-GateGit -RepoPath $script:repo -Arguments $listCached).Output | Should -Contain $script:tracked
        $result = Use-GateVariable -Environment @{ ($script:gitIndexVariable) = $index } -Body { Invoke-GateGit -RepoPath $script:repo -Arguments $listCached }
        $result.Output | Should -BeNullOrEmpty
        [Environment]::GetEnvironmentVariable($script:gitIndexVariable) | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-GateGitWithError' {
    It 'must-keep: a failing command''s error words are in the output' {
        $command = Get-LowercaseToken
        $result = Invoke-GateGitWithError -RepoPath $script:repo -Arguments @($command)
        $result.ExitCode | Should -Not -Be $script:commandSucceeded
        ($result.Output -join ' ') | Should -Match ([regex]::Escape($command))
    }
}
