#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    $library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $library 'GateFileIO.ps1')
    . (Join-Path $library 'GateScratch.ps1')
    . (Join-Path $library 'GateGitIO.ps1')
    . (Join-Path $library 'GateProcessIO.ps1')
    . (Join-Path $library 'GateCommand.ps1')
    $script:repo = Join-Path $TestDrive "repo-$(New-Guid)"
    New-Item -ItemType Directory -Force -Path $script:repo | Out-Null
    git -C $script:repo init --quiet
    git -C $script:repo config core.fsmonitor false
    $script:tracked = "tracked-$(New-Guid).txt"
    $script:untracked = "untracked-$(New-Guid).txt"
    Set-Content -LiteralPath (Join-Path $script:repo $script:tracked) -Value (New-Guid).Guid
    git -C $script:repo add -- $script:tracked
    Set-Content -LiteralPath (Join-Path $script:repo $script:untracked) -Value (New-Guid).Guid
    Set-Content -LiteralPath (Join-Path $script:repo '.gitignore') -Value 'ignored.txt'
    Set-Content -LiteralPath (Join-Path $script:repo 'ignored.txt') -Value (New-Guid).Guid
}

AfterAll {
    Remove-GateFixtureTree -Path $script:repo
}

Describe 'Get-GateRepoFile' {
    It 'lists tracked and untracked files and leaves out an ignored one' {
        $files = Get-GateRepoFile -RepoPath $script:repo
        $files | Should -Contain $script:tracked
        $files | Should -Contain $script:untracked
        $files | Should -Not -Contain 'ignored.txt'
    }
}

Describe 'Invoke-GateGit' {
    It 'returns the command''s output and its exit code' {
        $result = Invoke-GateGit -RepoPath $script:repo -Arguments @('ls-files', '--', $script:tracked)
        $result.ExitCode | Should -Be 0
        $result.Output | Should -Be @($script:tracked)
    }
    It 'control: a failing command returns its exit code and leaves its error out of the output' {
        $result = Invoke-GateGit -RepoPath $script:repo -Arguments @('rev-parse', '--verify', '--quiet', "refs/heads/missing-$(New-Guid)")
        $result.ExitCode | Should -Not -Be 0
        $result.Output.Count | Should -Be 0
    }
    It 'must-pass: git reads the index file the variables it runs under name' {
        $index = Join-Path $TestDrive "index-$(New-Guid)"
        $result = Use-GateVariable -Environment @{ GIT_INDEX_FILE = $index } -Body { Invoke-GateGit -RepoPath $script:repo -Arguments @('ls-files') }
        @($result.Output.Count, [Environment]::GetEnvironmentVariable('GIT_INDEX_FILE')) | Should -Be @(0, $null)
    }
}

Describe 'Invoke-GateGitWithError' {
    It 'must-keep: a failing command''s error words are in the output' {
        $result = Invoke-GateGitWithError -RepoPath $script:repo -Arguments @('rev-parse', '--verify', "refs/heads/missing-$(New-Guid)")
        $result.ExitCode | Should -Not -Be 0
        ($result.Output -join ' ') | Should -Match 'fatal'
    }
}
