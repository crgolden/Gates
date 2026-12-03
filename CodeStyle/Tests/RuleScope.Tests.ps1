BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleScope.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\ScanExclusionRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:root = 'C:\{0}' -f (Get-LowercaseToken)
    $script:repo = Get-UppercaseToken
    function Get-SourcePath([string]$Repo, [string]$Name) { '{0}\{1}\{2}\{3}' -f $script:root, $Repo, (Get-LowercaseToken), $Name }
    function Get-Entry([string]$Repo, [string]$Name) {
        ConvertTo-RuleFileEntry -File ([IO.FileInfo](Get-SourcePath -Repo $Repo -Name $Name)) -WorkspaceRoot $script:root -RepoPath $null -Repo $null
    }
}

Describe 'Test-RuleScanItem' {
    It 'control: every mode keeps a file whose name ends in an excluded suffix' {
        Test-RuleScanItem -FullName (Get-SourcePath -Repo $script:repo -Name ('{0}{1}' -f (Get-LowercaseToken), $script:excludedFileSuffixes[0])) -Mode 'Every' -CatalogPath $null | Should -BeTrue
    }
    It 'must-skip: every mode drops a file under an excluded folder' {
        Test-RuleScanItem -FullName ('{0}\{1}\{2}\{3}.ps1' -f $script:root, $script:repo, $script:excludedFolderNames[0], (Get-LowercaseToken)) -Mode 'Every' -CatalogPath $null | Should -BeFalse
    }
    It 'must-skip: directories mode drops the catalog script itself' {
        $catalog = Get-SourcePath -Repo $script:repo -Name 'Get-CodeStyleCatalog.ps1'
        Test-RuleScanItem -FullName $catalog -Mode 'Directories' -CatalogPath $catalog | Should -BeFalse
    }
    It 'control: directories mode keeps another script beside the catalog' {
        Test-RuleScanItem -FullName (Get-SourcePath -Repo $script:repo -Name ('{0}.ps1' -f (Get-LowercaseToken))) -Mode 'Directories' -CatalogPath (Get-SourcePath -Repo $script:repo -Name 'Get-CodeStyleCatalog.ps1') | Should -BeTrue
    }
    It 'must-skip: the default mode drops a file whose name ends in an excluded suffix' {
        Test-RuleScanItem -FullName (Get-SourcePath -Repo $script:repo -Name ('{0}{1}' -f (Get-LowercaseToken), $script:excludedFileSuffixes[0])) -Mode 'Default' -CatalogPath $null | Should -BeFalse
    }
}

Describe 'ConvertTo-RuleFileEntry' {
    It 'must-skip: a file under a folder whose name opens with a dot' {
        Get-Entry -Repo ('.{0}' -f (Get-LowercaseToken)) -Name ('{0}.ps1' -f (Get-LowercaseToken)) | Should -BeNullOrEmpty
    }
    It 'must-name: the repo root under the workspace' {
        (Get-Entry -Repo $script:repo -Name ('{0}.ps1' -f (Get-LowercaseToken))).RepoRoot | Should -Be ('{0}\{1}' -f $script:root, $script:repo)
    }
    It 'must-name: the scanned checkout as the repo root' {
        $repoPath = '{0}\{1}' -f $script:root, (Get-LowercaseToken)
        $file = [IO.FileInfo]('{0}\{1}.ps1' -f $repoPath, (Get-LowercaseToken))
        (ConvertTo-RuleFileEntry -File $file -WorkspaceRoot $script:root -RepoPath $repoPath -Repo $script:repo).RepoRoot | Should -Be $repoPath
    }
    It 'must-name: a Pester suite as a test' {
        (Get-Entry -Repo $script:repo -Name ('{0}.Tests.ps1' -f (Get-LowercaseToken))).IsTest | Should -BeTrue
    }
    It 'control: a library script is no test' {
        (Get-Entry -Repo $script:repo -Name ('{0}.ps1' -f (Get-LowercaseToken))).IsTest | Should -BeFalse
    }
}

Describe 'Get-RepoSettingsData' {
    BeforeAll {
        $script:settings = @{ $script:repo = (Get-LowercaseToken) }
        function Read-Setting([hashtable]$Cache, $Entry, [scriptblock]$Exists) {
            Get-RepoSettingsData -Cache $Cache -Entry $Entry -FileName 'code-style.psd1' -Convert { @($args[0], $args[0]) } -Exists $Exists -Read {
                $script:reads++
                $script:settings[$script:repo]
            }
        }
    }
    BeforeEach { $script:reads = 0 }
    It 'must-read: a settings file converted' {
        $value = $script:settings[$script:repo]
        Read-Setting -Cache @{} -Entry (Get-Entry -Repo $script:repo -Name 'a.ps1') -Exists { $true } | Should -Be @($value, $value)
    }
    It 'control: a repo with no settings file reads nothing' {
        Read-Setting -Cache @{} -Entry (Get-Entry -Repo $script:repo -Name 'a.ps1') -Exists { $false } | Should -BeNullOrEmpty
        $script:reads | Should -Be 0
    }
    It 'must-cache: two files of one repo read its settings once' {
        $cache = @{}
        $null = Read-Setting -Cache $cache -Entry (Get-Entry -Repo $script:repo -Name 'a.ps1') -Exists { $true }
        $null = Read-Setting -Cache $cache -Entry (Get-Entry -Repo $script:repo -Name 'b.ps1') -Exists { $true }
        $script:reads | Should -Be 1
    }
    It 'control: another repo reads its own settings' {
        $cache = @{}
        $null = Read-Setting -Cache $cache -Entry (Get-Entry -Repo $script:repo -Name 'a.ps1') -Exists { $true }
        $null = Read-Setting -Cache $cache -Entry (Get-Entry -Repo (Get-UppercaseToken) -Name 'a.ps1') -Exists { $true }
        $script:reads | Should -Be 2
    }
}

Describe 'Select-RepoFileByName' {
    It 'must-find: the file of that name in the same repo' {
        $name = '{0}.ps1' -f (Get-LowercaseToken)
        $other = Get-Entry -Repo (Get-UppercaseToken) -Name $name
        $own = Get-Entry -Repo $script:repo -Name $name
        (Select-RepoFileByName -Entries @($other, $own) -Name $name -Repo $script:repo).File.FullName | Should -Be $own.File.FullName
    }
    It 'control: a file of that name only in another repo' {
        $name = '{0}.ps1' -f (Get-LowercaseToken)
        Select-RepoFileByName -Entries @(Get-Entry -Repo (Get-UppercaseToken) -Name $name) -Name $name -Repo $script:repo | Should -BeNullOrEmpty
    }
}

Describe 'Test-RuleJudgesFile' {
    It 'must-judge: rule 19 reads a test file' {
        Test-RuleJudgesFile -Rule 19 -Area 'test-unit' -IsTest $true | Should -BeTrue
    }
    It 'control: rule 19 skips a file that is no test' {
        Test-RuleJudgesFile -Rule 19 -Area 'test-unit' -IsTest $false | Should -BeFalse
    }
    It 'must-judge: rule 21 reads a test file' {
        Test-RuleJudgesFile -Rule 21 -Area 'test-integration' -IsTest $true | Should -BeTrue
    }
    It 'control: rule 21 skips a file that is no test' {
        Test-RuleJudgesFile -Rule 21 -Area 'prod' -IsTest $false | Should -BeFalse
    }
    It 'must-judge: rule 20 reads an integration test' {
        Test-RuleJudgesFile -Rule 20 -Area 'test-integration' -IsTest $true | Should -BeTrue
    }
    It 'control: rule 20 skips an E2E test' {
        Test-RuleJudgesFile -Rule 20 -Area 'test-e2e' -IsTest $true | Should -BeFalse
    }
    It 'control: rule 20 skips a file that is no test' {
        Test-RuleJudgesFile -Rule 20 -Area 'test-unit' -IsTest $false | Should -BeFalse
    }
    It 'must-judge: rule 23 reads a file that is no test' {
        Test-RuleJudgesFile -Rule 23 -Area 'prod' -IsTest $false | Should -BeTrue
    }
    It 'control: rule 23 skips a test file' {
        Test-RuleJudgesFile -Rule 23 -Area 'prod' -IsTest $true | Should -BeFalse
    }
    It 'must-judge: rule 27 reads production code' {
        Test-RuleJudgesFile -Rule 27 -Area 'prod' -IsTest $false | Should -BeTrue
    }
    It 'control: rule 27 skips a test named so in a production folder' {
        Test-RuleJudgesFile -Rule 27 -Area 'prod' -IsTest $true | Should -BeFalse
    }
    It 'control: rule 28 skips a file in a test area' {
        Test-RuleJudgesFile -Rule 28 -Area 'test-config' -IsTest $false | Should -BeFalse
    }
    It 'must-judge: a rule with no scope reads every file' {
        Test-RuleJudgesFile -Rule 24 -Area 'test-e2e' -IsTest $true | Should -BeTrue
    }
}

Describe 'Get-ScanRepoName' {
    It 'must-name: a file under the scanned repo takes its name' {
        $repoPath = '{0}\{1}' -f $script:root, (Get-LowercaseToken)
        Get-ScanRepoName -FullPath ('{0}\{1}.ps1' -f $repoPath, (Get-LowercaseToken)) -Root $script:root -RepoPath $repoPath -Repo $script:repo | Should -Be $script:repo
    }
    It 'control: a sibling whose name extends the scanned repo takes its own folder' {
        $repoPath = '{0}\{1}' -f $script:root, $script:repo
        $sibling = '{0}{1}' -f $script:repo, (Get-UppercaseToken)
        Get-ScanRepoName -FullPath ('{0}\{1}\{2}.ps1' -f $script:root, $sibling, (Get-LowercaseToken)) -Root $script:root -RepoPath $repoPath -Repo $script:repo | Should -Be $sibling
    }
    It 'must-name: with no scanned repo a file takes its first folder' {
        $folder = Get-UppercaseToken
        Get-ScanRepoName -FullPath ('{0}\{1}\{2}\{3}.ps1' -f $script:root, $folder, (Get-LowercaseToken), (Get-LowercaseToken)) -Root $script:root -RepoPath $null -Repo $null | Should -Be $folder
    }
}
