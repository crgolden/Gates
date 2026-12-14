Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleScope.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\RuleScope.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    $script:root = Join-Path $TestDrive (Get-LowercaseToken)
    $script:repo = Get-UppercaseToken
    function Get-ScriptName { "$(Get-LowercaseToken)$($script:powerShellScriptExtension)" }
    function Get-RepoPath([string]$Repo) { Join-Path $script:root $Repo }
    function Get-SourcePath([string]$Repo, [string]$Name) { Join-Path (Join-Path (Get-RepoPath -Repo $Repo) (Get-LowercaseToken)) $Name }
    function Get-Entry([string]$Repo, [string]$Name) {
        ConvertTo-RuleFileEntry -Path (Get-SourcePath -Repo $Repo -Name $Name) -WorkspaceRoot $script:root -RepoPath $null -Repo $null
    }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-ExcludedName { "$(Get-LowercaseToken)$(Get-First $script:excludedFileSuffixes)" }
}

Describe 'Invoke-CatalogPhase' {
    It 'must-continue: a body that throws hands its error to the crash handler and returns, so the next phase still runs' {
        $message = Get-LowercaseToken
        $script:crashes = [Collections.Generic.List[string]]::new()
        Invoke-CatalogPhase -Body { throw $message } -OnCrash { param($Crash) $script:crashes.Add($Crash.Exception.Message) }
        $next = Get-LowercaseToken
        Invoke-CatalogPhase -Body { $next } -OnCrash { param($Crash) $script:crashes.Add($Crash.Exception.Message) } | Should -Be $next
        $script:crashes | Should -Be $message
    }
    It 'control: a body that completes hands its output on and never calls the crash handler' {
        $output = Get-LowercaseToken
        $script:crashes = [Collections.Generic.List[string]]::new()
        Invoke-CatalogPhase -Body { $output } -OnCrash { param($Crash) $script:crashes.Add($Crash.Exception.Message) } | Should -Be $output
        $script:crashes | Should -BeNullOrEmpty
    }
    It 'must-return: a body that throws returns what the crash handler wrote, so one file that throws still has its row' {
        $crashRow = Get-LowercaseToken
        Invoke-CatalogPhase -Body { throw (Get-LowercaseToken) } -OnCrash { $crashRow } | Should -Be $crashRow
    }
}

Describe 'Test-CatalogRowCrashFree' {
    It 'must-refuse: rows holding a crash row, so a file that threw is never cached' {
        $crash = ConvertTo-CatalogCrashRow -Repo $script:repo -Phase ($script:catalogFilePhase -f (Get-ScriptName)) -Message (Get-LowercaseToken) -Trace (Get-LowercaseToken)
        Test-CatalogRowCrashFree -Rows @([pscustomobject]@{ Category = Get-LowercaseToken }, $crash) | Should -BeFalse
    }
    It 'control: rows with no crash row' {
        Test-CatalogRowCrashFree -Rows @([pscustomobject]@{ Category = Get-LowercaseToken }) | Should -BeTrue
    }
    It 'control: a file with no rows' {
        Test-CatalogRowCrashFree -Rows @() | Should -BeTrue
    }
}

Describe 'ConvertTo-CatalogCrashRow' {
    BeforeAll {
        $script:throwFile = Join-Path $TestDrive "$(Get-LowercaseToken)$($script:powerShellScriptExtension)"
        $script:throwLine = Get-GeneratedNumber
        $script:callerLine = Get-GeneratedNumber
        $script:trace = @"
at $(Get-UppercaseToken), $($script:throwFile): line $($script:throwLine)
at $(Get-UppercaseToken), $(Join-Path $TestDrive (Get-LowercaseToken)): line $($script:callerLine)
"@
    }
    It 'must-name: the throw site from the innermost frame and the rule its phase names' {
        $rule = Get-GeneratedNumber
        $message = Get-LowercaseToken
        $phase = $script:catalogRulePhase -f $rule
        $row = ConvertTo-CatalogCrashRow -Repo $script:repo -Phase $phase -Message $message -Trace $script:trace
        ($row.Path, $row.Line, $row.Rule, $row.Category, $row.Disposition, $row.Snippet) |
            Should -Be @($script:throwFile, $script:throwLine, $rule, $script:catalogCrashCategory, $script:catalogCrashDisposition, ($script:catalogCrashSnippetFormat -f $phase, $message))
    }
    It 'control: a phase naming no rule and a trace with no frame name the phase itself' {
        $phase = Get-LowercaseToken
        $row = ConvertTo-CatalogCrashRow -Repo $script:repo -Phase $phase -Message (Get-LowercaseToken) -Trace (Get-LowercaseToken)
        ($row.Path, $row.Line, $row.Rule) | Should -Be @($phase, $script:catalogNoLine, $script:catalogNoRule)
    }
}

Describe 'Test-RuleScanItem' {
    It 'control: every mode keeps a file whose name ends in an excluded suffix' {
        Test-RuleScanItem -FullName (Get-SourcePath -Repo $script:repo -Name (Get-ExcludedName)) -Mode $script:everyScanMode -CatalogPath $null | Should -BeTrue
    }
    It 'must-skip: every mode drops a file under an excluded folder (<_>)' -ForEach @($script:excludedFolderNames) {
        $path = Join-Path (Join-Path (Get-RepoPath -Repo $script:repo) ($_)) (Get-ScriptName)
        Test-RuleScanItem -FullName $path -Mode $script:everyScanMode -CatalogPath $null | Should -BeFalse
    }
    It 'must-skip: directories mode drops the catalog script itself' {
        $catalog = Get-SourcePath -Repo $script:repo -Name (Get-ScriptName)
        Test-RuleScanItem -FullName $catalog -Mode $script:directoriesScanMode -CatalogPath $catalog | Should -BeFalse
    }
    It 'control: directories mode keeps another script beside the catalog' {
        Test-RuleScanItem -FullName (Get-SourcePath -Repo $script:repo -Name (Get-ScriptName)) -Mode $script:directoriesScanMode -CatalogPath (Get-SourcePath -Repo $script:repo -Name (Get-ScriptName)) | Should -BeTrue
    }
    It 'must-skip: the default mode drops a file whose name ends in an excluded suffix' {
        Test-RuleScanItem -FullName (Get-SourcePath -Repo $script:repo -Name (Get-ExcludedName)) -Mode $script:defaultScanMode -CatalogPath $null | Should -BeFalse
    }
}

Describe 'ConvertTo-RuleFileEntry' {
    It 'must-skip: a file under a folder whose name opens with a dot' {
        Get-Entry -Repo "$($script:hiddenFolderMark)$(Get-LowercaseToken)" -Name (Get-ScriptName) | Should -BeNullOrEmpty
    }
    It 'must-name: the repo root under the workspace' {
        (Get-Entry -Repo $script:repo -Name (Get-ScriptName)).RepoRoot | Should -Be (Get-RepoPath -Repo $script:repo)
    }
    It 'must-name: the scanned checkout as the repo root' {
        $repoPath = Get-RepoPath -Repo (Get-LowercaseToken)
        $file = Join-Path $repoPath (Get-ScriptName)
        (ConvertTo-RuleFileEntry -Path $file -WorkspaceRoot $script:root -RepoPath $repoPath -Repo $script:repo).RepoRoot | Should -Be $repoPath
    }
    It 'must-name: a Pester suite as a test' {
        (Get-Entry -Repo $script:repo -Name "$(Get-LowercaseToken)$($script:pesterSuiteMark)$($script:powerShellScriptExtension)").IsTest | Should -BeTrue
    }
    It 'control: a library script is no test' {
        (Get-Entry -Repo $script:repo -Name (Get-ScriptName)).IsTest | Should -BeFalse
    }
}

Describe 'Get-RepoSettingsData' {
    BeforeAll {
        $script:settings = @{ $script:repo = (Get-LowercaseToken) }
        $script:settingsFile = Get-LowercaseToken
        function Read-Setting([hashtable]$Cache, $Entry, [scriptblock]$Exists) {
            Get-RepoSettingsData -Cache $Cache -Entry $Entry -FileName $script:settingsFile -Convert { param($Text) @($Text, $Text) } -Exists $Exists -Read {
                $script:reads.Add($script:repo)
                $script:settings[$script:repo]
            }
        }
    }
    BeforeEach { $script:reads = [Collections.Generic.List[string]]::new() }
    It 'must-read: a settings file converted' {
        $value = $script:settings[$script:repo]
        Read-Setting -Cache @{} -Entry (Get-Entry -Repo $script:repo -Name (Get-ScriptName)) -Exists { $true } | Should -Be @($value, $value)
    }
    It 'control: a repo with no settings file reads nothing' {
        Read-Setting -Cache @{} -Entry (Get-Entry -Repo $script:repo -Name (Get-ScriptName)) -Exists { $false } | Should -BeNullOrEmpty
        $script:reads | Should -BeNullOrEmpty
    }
    It 'must-cache: two files of one repo read its settings once' {
        $cache = @{}
        $null = Read-Setting -Cache $cache -Entry (Get-Entry -Repo $script:repo -Name (Get-ScriptName)) -Exists { $true }
        $null = Read-Setting -Cache $cache -Entry (Get-Entry -Repo $script:repo -Name (Get-ScriptName)) -Exists { $true }
        $script:reads | Should -Be $script:repo
    }
    It 'control: another repo reads its own settings' {
        $cache = @{}
        $entries = @((Get-Entry -Repo $script:repo -Name (Get-ScriptName)), (Get-Entry -Repo (Get-UppercaseToken) -Name (Get-ScriptName)))
        $entries | ForEach-Object { $null = Read-Setting -Cache $cache -Entry $_ -Exists { $true } }
        $script:reads.Count | Should -Be $entries.Count
    }
}

Describe 'Select-RepoFileByName' {
    It 'must-find: the file of that name in the same repo' {
        $name = Get-ScriptName
        $other = Get-Entry -Repo (Get-UppercaseToken) -Name $name
        $own = Get-Entry -Repo $script:repo -Name $name
        (Select-RepoFileByName -Entries @($other, $own) -Name $name -Repo $script:repo).File.FullName | Should -Be $own.File.FullName
    }
    It 'control: a file of that name only in another repo' {
        $name = Get-ScriptName
        Select-RepoFileByName -Entries @(Get-Entry -Repo (Get-UppercaseToken) -Name $name) -Name $name -Repo $script:repo | Should -BeNullOrEmpty
    }
}

Describe 'Test-RuleJudgesFile' {
    It 'must-judge: a test-only rule reads a test file (<_>)' -ForEach @($script:testOnlyRules) {
        Test-RuleJudgesFile -Rule ($_) -Area $script:scanUnitArea -IsTest $true | Should -BeTrue
    }
    It 'control: a test-only rule skips a file that is no test' {
        Test-RuleJudgesFile -Rule (Get-First $script:testOnlyRules) -Area $script:scanProductionArea -IsTest $false | Should -BeFalse
    }
    It 'must-judge: rule 20 reads an integration test' {
        Test-RuleJudgesFile -Rule $script:testTierRule -Area $script:scanIntegrationArea -IsTest $true | Should -BeTrue
    }
    It 'control: rule 20 skips an E2E test' {
        Test-RuleJudgesFile -Rule $script:testTierRule -Area $script:scanE2EArea -IsTest $true | Should -BeFalse
    }
    It 'control: rule 20 skips a file that is no test' {
        Test-RuleJudgesFile -Rule $script:testTierRule -Area $script:scanUnitArea -IsTest $false | Should -BeFalse
    }
    It 'must-judge: rule 23 reads a file that is no test' {
        Test-RuleJudgesFile -Rule $script:onePlaceRule -Area $script:scanProductionArea -IsTest $false | Should -BeTrue
    }
    It 'control: rule 23 skips a test file' {
        Test-RuleJudgesFile -Rule $script:onePlaceRule -Area $script:scanProductionArea -IsTest $true | Should -BeFalse
    }
    It 'must-judge: a production-only rule reads production code (<_>)' -ForEach @($script:productionOnlyRules) {
        Test-RuleJudgesFile -Rule ($_) -Area $script:scanProductionArea -IsTest $false | Should -BeTrue
    }
    It 'control: a production-only rule skips a test named so in a production folder' {
        Test-RuleJudgesFile -Rule (Get-First $script:productionOnlyRules) -Area $script:scanProductionArea -IsTest $true | Should -BeFalse
    }
    It 'control: a production-only rule skips a file in a test area' {
        Test-RuleJudgesFile -Rule (Get-First $script:productionOnlyRules) -Area $script:scanConfigArea -IsTest $false | Should -BeFalse
    }
    It 'must-judge: a rule with no scope reads every file' {
        $unscoped = ($script:scopedRules | Measure-Object -Maximum).Maximum + (Get-GeneratedNumber)
        Test-RuleJudgesFile -Rule $unscoped -Area $script:scanE2EArea -IsTest $true | Should -BeTrue
    }
}

Describe 'Get-ScanRepoName' {
    It 'must-name: a file under the scanned repo takes its name' {
        $repoPath = Get-RepoPath -Repo (Get-LowercaseToken)
        Get-ScanRepoName -FullPath (Join-Path $repoPath (Get-ScriptName)) -Root $script:root -RepoPath $repoPath -Repo $script:repo | Should -Be $script:repo
    }
    It 'control: a sibling whose name extends the scanned repo takes its own folder' {
        $repoPath = Get-RepoPath -Repo $script:repo
        $sibling = "$($script:repo)$(Get-UppercaseToken)"
        Get-ScanRepoName -FullPath (Join-Path (Get-RepoPath -Repo $sibling) (Get-ScriptName)) -Root $script:root -RepoPath $repoPath -Repo $script:repo | Should -Be $sibling
    }
    It 'must-name: with no scanned repo a file takes its first folder' {
        $folder = Get-UppercaseToken
        Get-ScanRepoName -FullPath (Get-SourcePath -Repo $folder -Name (Get-ScriptName)) -Root $script:root -RepoPath $null -Repo $null | Should -Be $folder
    }
}
