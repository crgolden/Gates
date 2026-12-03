#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePesterSuites.ps1')
    Mock Get-GateRepoFile { throw 'Get-GateRepoFile is an adapter, which a unit test replaces' }
}

Describe 'Get-GatePesterSuiteFile' {
    BeforeEach {
        $script:folder = [guid]::NewGuid().ToString('N')
        $script:suite = "$script:folder/Tests/$([guid]::NewGuid().ToString('N')).Tests.ps1"
        $script:source = "$script:folder/$([guid]::NewGuid().ToString('N')).ps1"
    }
    It 'must-find: a suite file the patterns match is rooted at the repo' {
        Get-GatePesterSuiteFile -RepoPath $TestDrive -Paths @("$script:folder/*") -Files @($script:suite, $script:source) |
            Should -Be @(Join-Path $TestDrive $script:suite)
    }
    It 'must-skip: a suite a negated pattern removes' {
        Get-GatePesterSuiteFile -RepoPath $TestDrive -Paths @('*', "!$script:folder/*") -Files @($script:suite) | Should -BeNullOrEmpty
    }
    It 'control: a script the patterns match that is no suite is not run' {
        Get-GatePesterSuiteFile -RepoPath $TestDrive -Paths @('*') -Files @($script:source) | Should -BeNullOrEmpty
    }
}

Describe 'Get-GatePesterCoverageFile' {
    BeforeEach {
        $script:folder = [guid]::NewGuid().ToString('N')
        $script:suite = "$script:folder/Tests/$([guid]::NewGuid().ToString('N')).Tests.ps1"
        $script:source = "$script:folder/$([guid]::NewGuid().ToString('N')).ps1"
    }
    It 'must-measure: a script the patterns match is rooted at the repo' {
        Get-GatePesterCoverageFile -RepoPath $TestDrive -Patterns @("$script:folder/*") -Files @($script:suite, $script:source) |
            Should -Be @(Join-Path $TestDrive $script:source)
    }
    It 'control: a suite is never measured as a source' {
        Get-GatePesterCoverageFile -RepoPath $TestDrive -Patterns @('*') -Files @($script:suite) | Should -BeNullOrEmpty
    }
    It 'control: a file no pattern matches is not measured' {
        Get-GatePesterCoverageFile -RepoPath $TestDrive -Patterns @("$([guid]::NewGuid().ToString('N'))/*") -Files @($script:source) | Should -BeNullOrEmpty
    }
}
