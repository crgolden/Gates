#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePesterSuites.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }

    function Get-FixtureFile([string]$Folder, [string]$Suffix) { "$Folder/$(Get-LowercaseToken)$Suffix" }
}

Describe 'Get-GatePesterSuiteFile' {
    BeforeEach {
        $script:folder = Get-LowercaseToken
        $script:suite = Get-FixtureFile -Folder $script:folder -Suffix $script:pesterSuiteSuffix
        $script:source = Get-FixtureFile -Folder $script:folder -Suffix $script:powerShellScriptSuffix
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
        $script:folder = Get-LowercaseToken
        $script:suite = Get-FixtureFile -Folder $script:folder -Suffix $script:pesterSuiteSuffix
        $script:source = Get-FixtureFile -Folder $script:folder -Suffix $script:powerShellScriptSuffix
    }
    It 'must-measure: a script the patterns match is rooted at the repo' {
        Get-GatePesterCoverageFile -RepoPath $TestDrive -Patterns @("$script:folder/*") -Files @($script:suite, $script:source) |
            Should -Be @(Join-Path $TestDrive $script:source)
    }
    It 'control: a suite is never measured as a source' {
        Get-GatePesterCoverageFile -RepoPath $TestDrive -Patterns @('*') -Files @($script:suite) | Should -BeNullOrEmpty
    }
    It 'control: a file no pattern matches is not measured' {
        Get-GatePesterCoverageFile -RepoPath $TestDrive -Patterns @("$(Get-LowercaseToken)/*") -Files @($script:source) | Should -BeNullOrEmpty
    }
}
