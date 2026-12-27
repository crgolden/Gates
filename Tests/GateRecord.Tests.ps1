#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Test-GateRecordIsLanding { throw [InvalidOperationException]::new() }
    function Get-GateSupersedingLanding { throw [InvalidOperationException]::new() }
    function Get-GateSettingsPath { $script:settingsPath }
    function Invoke-OriginFastForward([string]$RepoPath, [switch]$Local) { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Escaped([string]$Text) { [WildcardPattern]::Escape($Text) }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-GitResult([int]$ExitCode, [string[]]$Output = @()) { [pscustomobject]@{ ExitCode = $ExitCode; Output = [string[]]$Output } }
    $script:variables = @{}
    $script:files = @{}
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Expand-GateVariableText { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
    Mock Get-GateChildName { throw [InvalidOperationException]::new() }
    Mock Open-GateLockFile { throw [InvalidOperationException]::new() }
    Mock Lock-GateFile { throw [InvalidOperationException]::new() }
    Mock Wait-GateFileLock { throw [InvalidOperationException]::new() }
    Mock Write-GateFileInPlace { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Copy-GateFile { throw [InvalidOperationException]::new() }
    Mock Remove-GateTree { throw [InvalidOperationException]::new() }
    Mock Get-GateProcess { throw [InvalidOperationException]::new() }
    Mock Get-GateTempFolder { throw [InvalidOperationException]::new() }
    $script:machineName = Get-UppercaseToken
    Mock Get-GateMachineName { $script:machineName }
    Mock Get-GateAccountName { $null }
    Mock Get-GateAvailableMemory { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Test-GatePath { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Read-GateSharedText { $script:files[$Path] }
}

Describe 'Get-GateTreeId' {
    BeforeAll {
        Mock Set-GateVariable { if ($null -eq $Value) { $script:variables.Remove($Name) } else { $script:variables[$Name] = $Value } }
        Mock Get-GateScratchPath { $script:scratchName = $Name; $script:scratch = Join-Path $script:root $Name; $script:scratch }
        Mock New-GateDirectory { $script:made.Add($Path) }
        Mock Copy-GateFile { $script:copied.Add("$Path $Destination") }
        Mock Remove-GateTree { $script:removed.Add($Path); @() }
        Mock Invoke-GateGit { Get-GitResult -Output @($script:index) } -ParameterFilter { "$Arguments" -eq "$script:gitIndexPathArguments" }
        Mock Invoke-GateGit { Get-GitResult -ExitCode $script:objectsExit -Output @($script:objects) } -ParameterFilter { "$Arguments" -eq "$script:gitObjectsPathArguments" }
        Mock Invoke-GateGit { $script:indexes.Add($script:variables[$script:gitIndexVariable]); $script:addStore = $script:variables[$script:gitObjectsVariable]; $script:alternate = $script:variables[$script:gitAlternatesVariable]; Get-GitResult -ExitCode $script:addExit } -ParameterFilter { (Get-First $Arguments) -eq (Get-First $script:gitAddAllArguments) }
        Mock Invoke-GateGit { $script:indexes.Add($script:variables[$script:gitIndexVariable]); $script:uncached = $Arguments; Get-GitResult } -ParameterFilter { (Get-First $Arguments) -eq (Get-First $script:gitUncacheArguments) }
        Mock Invoke-GateGit { $script:indexes.Add($script:variables[$script:gitIndexVariable]); $script:treeStore = $script:variables[$script:gitObjectsVariable]; Get-GitResult -Output @($script:tree) } -ParameterFilter { (Get-First $Arguments) -eq (Get-First $script:gitWriteTreeArguments) }
    }
    BeforeEach {
        $script:variables = @{}
        $script:files = @{}
        $script:repo = Get-Folder
        $script:root = Get-Folder
        $script:tree = Get-Word
        $script:index = Join-Path $script:root (Get-Word)
        $script:spec = @"
:(glob)$(Get-Word)/**
"@
        $script:settings = Complete-GateSetting -Parsed @{ $script:settingExcludedPathspecsKey = @($script:spec) }
        $script:addExit = $script:commandSucceeded
        $script:objects = Get-Folder
        $script:objectsExit = $script:commandSucceeded
        $script:indexes = [Collections.Generic.List[string]]::new()
        $script:made = [Collections.Generic.List[string]]::new()
        $script:removed = [Collections.Generic.List[string]]::new()
        $script:copied = [Collections.Generic.List[string]]::new()
    }
    It 'must-leave: the scratch folder it makes for the index copy is removed once the tree id is taken' {
        $null = Get-GateTreeId -RepoPath $script:repo -Settings $script:settings
        $script:scratchName.StartsWith($script:gateTreeScratchPrefix, [StringComparison]::Ordinal) | Should -BeTrue
        $script:made | Should -Be $script:scratch
        $script:removed | Should -Be $script:scratch
    }
    It 'must-refuse: settings naming no excluded pathspec, naming the settings file' {
        $script:settingsPath = Get-Folder
        $expected = $script:gateNoPathspecs -f $script:settingsPath
        { Get-GateTreeId -RepoPath $script:repo -Settings (Complete-GateSetting -Parsed @{}) } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
    }
    It 'must-force: the excluded paths leave the index copy even where its staged content differs from both the file and HEAD' {
        $null = Get-GateTreeId -RepoPath $script:repo -Settings $script:settings
        $script:uncached | Should -Contain $script:gitForceOption
        $script:uncached | Should -Contain $script:spec
    }
    It 'must-return: the tree write-tree prints' {
        Get-GateTreeId -RepoPath $script:repo -Settings $script:settings | Should -Be $script:tree
    }
    It 'must-scope: every git call that reads the index runs against the copy' {
        $null = Get-GateTreeId -RepoPath $script:repo -Settings $script:settings
        @($script:indexes | Select-Object -Unique) | Should -Be @(Join-Path $script:scratch $script:gitIndexName)
    }
    It 'must-copy: git adds into a copy of the checkout''s own index, never the index itself' {
        $script:files = @{ $script:index = Get-Word }
        $null = Get-GateTreeId -RepoPath $script:repo -Settings $script:settings
        $script:copied | Should -Be "$($script:index) $(Join-Path $script:scratch $script:gitIndexName)"
    }
    It 'must-throw: a failed git add, naming the call, the checkout and its exit, with the scratch folder removed' {
        $script:addExit = Get-GeneratedNumber
        { Get-GateTreeId -RepoPath $script:repo -Settings $script:settings } | Should -Throw -ExpectedMessage (Get-Escaped ($script:gateGitFailed -f "$script:gitAddAllArguments", $script:repo, $script:addExit))
        $script:removed | Should -Be $script:scratch
    }
    It 'must-spare: a triage run writes its objects under its scratch folder and only reads the repository''s own' {
        $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
        Get-GateTreeId -RepoPath $script:repo -Settings $script:settings | Should -Be $script:tree
        $store = Join-Path $script:scratch $script:gitObjectsName
        $script:made | Should -Be @($script:scratch, $store)
        $script:addStore | Should -Be $store
        $script:treeStore | Should -Be $store
        $script:alternate | Should -Be $script:objects
    }
    It 'control: a run of no kind writes its objects to the repository, where a reader compares two trees' {
        $null = Get-GateTreeId -RepoPath $script:repo -Settings $script:settings
        $script:addStore | Should -BeNullOrEmpty
        $script:treeStore | Should -BeNullOrEmpty
        $script:alternate | Should -BeNullOrEmpty
    }
    It 'must-throw: a triage run whose object store git cannot name, with the scratch folder removed' {
        $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
        $script:objectsExit = Get-GeneratedNumber
        { Get-GateTreeId -RepoPath $script:repo -Settings $script:settings } | Should -Throw -ExpectedMessage (Get-Escaped ($script:gateGitFailed -f "$script:gitObjectsPathArguments", $script:repo, $script:objectsExit))
        $script:removed | Should -Be $script:scratch
    }
}

Describe 'Save-GateRun' {
    BeforeAll {
        Mock Test-GateRecordIsLanding { $false }
        Mock Write-GateStateFile { $script:writes.Add($path); $script:written = $json | ConvertFrom-Json -AsHashtable }
    }
    BeforeEach {
        $script:variables = @{}
        $script:written = $null
        $script:gateCurrentStep = $null
        $script:gateCurrentStepStartedAt = $null
        $script:gateProcessStartedAt = $null
        $script:writes = [Collections.Generic.List[string]]::new()
        $script:gateRecordFile = Get-Folder
    }
    It 'must-write: every gate writes its record' {
        Save-GateRun $script:gateRunningVerdict
        $script:writes | Should -Be $script:gateRecordFile
    }
    It 'control: a gate with no record file writes none' {
        $script:gateRecordFile = $null
        Save-GateRun $script:gateRunningVerdict
        Should -Not -Invoke Write-GateStateFile
    }
    It 'must-report: a running record names the step in flight and when it started' {
        $script:gateCurrentStep = Get-Word
        $script:gateCurrentStepStartedAt = Get-Word
        Save-GateRun $script:gateRunningVerdict
        $script:written.currentStep | Should -Be $script:gateCurrentStep
        $script:written.currentStepStartedAt | Should -Be $script:gateCurrentStepStartedAt
    }
    It 'control: a completed record carries no step in flight, and says when it completed' {
        $script:gateCurrentStep = Get-Word
        $script:gateCurrentStepStartedAt = [DateTimeOffset]::UtcNow.ToString($script:gateMomentFormat)
        Save-GateRun (Get-Name)
        $script:written.currentStep | Should -BeNullOrEmpty
        $script:written.currentStepStartedAt | Should -BeNullOrEmpty
        $script:written.completedAt | Should -Not -BeNullOrEmpty
    }
    It 'must-record: the record carries the start time of the process running it, beside its pid' {
        $script:gateProcessStartedAt = Get-Word
        Save-GateRun $script:gateRunningVerdict
        $script:written.processStartedAt | Should -Be $script:gateProcessStartedAt
        $script:written.pid | Should -Be $PID
    }
    It 'control: saving a record reads no process, since the start time is taken once when the run starts' {
        $script:gateProcessStartedAt = Get-Word
        Save-GateRun (Get-Name)
        Should -Not -Invoke Get-GateProcess
    }
    It 'must-name: the record names the machine the operating system names' {
        $machine = Get-Name
        Mock Get-GateMachineName { $machine }
        Save-GateRun $script:gateRunningVerdict
        $script:written.machine | Should -Be $machine
    }
    It 'must-keep: a gate whose record a landing since its start now holds writes nothing over it' {
        Mock Test-GateRecordIsLanding { $true }
        Mock Get-GateSupersedingLanding { @{ verdict = Get-Name } }
        Save-GateRun (Get-Name)
        Should -Not -Invoke Write-GateStateFile
    }
    It 'control: a record that is the landing file but holds no newer landing is written' {
        Mock Test-GateRecordIsLanding { $true }
        Mock Get-GateSupersedingLanding { $null }
        Save-GateRun (Get-Name)
        $script:writes | Should -Be $script:gateRecordFile
    }
}

Describe 'Assert-GateCanStart' {
    BeforeAll {
        Mock Publish-GateLine { }
        Mock Get-CleanRepoRefusal { $null }
    }
    BeforeEach {
        $script:repo = Get-Folder
        $script:files = @{ (Join-Path $script:repo $script:gitFolder) = Get-Word }
    }
    It 'must-fail: a path that is no repository root, before any other check' {
        $folder = Get-Folder
        $expected = $script:gateNotRepoRoot -f $script:gateLabel, $folder
        { Assert-GateCanStart -label $script:gateLabel -repoPath $folder -directory (Get-Folder) } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
        Should -Not -Invoke Get-CleanRepoRefusal
    }
    It 'must-refuse: a checkout with nothing to gate is NOT RUN, naming why' {
        $reason = Get-Word
        Mock Get-CleanRepoRefusal { $reason }
        $expected = $script:gateNotRun -f $script:gateLabel, $reason
        { Assert-GateCanStart -label $script:gateLabel -repoPath $script:repo -directory (Get-Folder) } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
    }
    It 'control: a repository with a change to gate starts' {
        { Assert-GateCanStart -label $script:gateLabel -repoPath $script:repo -directory (Get-Folder) } | Should -Not -Throw
    }
}

Describe 'Get-GateLandingFile' {
    BeforeAll {
        Mock Get-MainWorktreeStatePath { $script:asked.Add("$repoPath $directory $leaf"); $script:main }
    }
    BeforeEach {
        $script:variables = @{}
        $script:repo = Get-Folder
        $script:directory = Get-Folder
        $script:leaf = Get-Word
        $script:main = Get-Folder
        $script:asked = [Collections.Generic.List[string]]::new()
    }
    It 'must-read: an operator gate watches its main checkout''s record for a landing' {
        Get-GateLandingFile -repoPath $script:repo -directory $script:directory -leaf $script:leaf | Should -Be $script:main
        $script:asked | Should -Be "$($script:repo) $($script:directory) $($script:leaf)"
    }
    It 'must-skip: a triage gate never reads the operator''s landing' {
        $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
        Get-GateLandingFile -repoPath $script:repo -directory $script:directory -leaf $script:leaf | Should -BeNullOrEmpty
        Should -Not -Invoke Get-MainWorktreeStatePath
    }
}

Describe 'Get-CleanRepoRefusal' {
    BeforeAll {
        Mock Invoke-GateGit { $script:status } -ParameterFilter { "$Arguments" -eq "$script:gitStatusArguments" }
        Mock Invoke-GateGit { Get-GitResult -Output @($script:head) } -ParameterFilter { "$Arguments" -eq "$script:gitHeadArguments" }
        Mock Invoke-GateGit { Get-GitResult -Output @($script:originHead) } -ParameterFilter { "$Arguments" -eq "$script:gitOriginHeadArguments" }
    }
    BeforeEach {
        $script:repo = Get-Folder
        $script:status = Get-GitResult
        $script:head = Get-Word
        $script:originHead = Get-Word
    }
    It 'must-refuse: a clean repo whose HEAD is not origin''s HEAD' {
        Get-CleanRepoRefusal $script:repo | Should -Be ($script:gateCleanRefusal -f $script:repo)
    }
    It 'must-refuse: a repo whose only changes are a gate tool''s leftovers (<_>)' -ForEach @($script:gateLeftoverFolders) {
        $script:status = Get-GitResult -Output @("?? $($_)/$(Get-Word)")
        Get-CleanRepoRefusal $script:repo | Should -Be ($script:gateCleanRefusal -f $script:repo)
    }
    It 'control: a clean repo at origin''s HEAD gates, since it reads CURRENT-IMPLICIT' {
        $script:originHead = $script:head
        Get-CleanRepoRefusal $script:repo | Should -BeNullOrEmpty
    }
    It 'control: a repo with a real change gates' {
        $line = @"
 M $(Get-Word)/$(Get-Word)
"@
        $script:status = Get-GitResult -Output @($line)
        Get-CleanRepoRefusal $script:repo | Should -BeNullOrEmpty
    }
    It 'must-name: a failed git status, rather than calling the repo clean' {
        $script:status = Get-GitResult -ExitCode (Get-GeneratedNumber)
        Get-CleanRepoRefusal $script:repo | Should -Be ($script:gateStatusFailed -f $script:repo)
    }
}

Describe 'Get-GateUncommittedList' {
    BeforeAll {
        Mock Invoke-GateGit { $script:status } -ParameterFilter { "$Arguments" -eq "$script:gitStatusArguments" }
    }
    BeforeEach {
        $script:repo = Get-Folder
        $script:changed = Get-Word
        $line = @"
 M $($script:changed)
"@
        $script:status = Get-GitResult -Output @("?? $(Get-First $script:gateLeftoverFolders)/$(Get-Word)", $line)
    }
    It 'must-list: every changed path but the gate''s own leftovers' {
        Get-GateUncommittedList -RepoPath $script:repo | Should -Be @($script:changed)
    }
    It 'must-read-nothing: a failed git status is no list, never a clean one' {
        $script:status = Get-GitResult -ExitCode (Get-GeneratedNumber)
        $null -eq (Get-GateUncommittedList -RepoPath $script:repo) | Should -BeTrue
    }
}

Describe 'Get-GateWorktreeList' {
    BeforeAll {
        Mock Invoke-GateGit { $script:worktrees } -ParameterFilter { "$Arguments" -eq "$script:gitWorktreeListArguments" }
    }
    BeforeEach {
        $script:main = Get-Folder
        $script:other = Get-Folder
    }
    It 'must-name: every worktree git lists, the main checkout first' {
        $script:worktrees = Get-GitResult -Output @("$($script:gateWorktreeLine)$($script:main)", (Get-Word), "$($script:gateWorktreeLine)$($script:other)")
        Get-GateWorktreeList -RepoPath $script:main | Should -Be @($script:main, $script:other)
    }
    It 'control: none, when git cannot list them' {
        $script:worktrees = Get-GitResult -ExitCode (Get-GeneratedNumber)
        @(Get-GateWorktreeList -RepoPath $script:main) | Should -BeNullOrEmpty
    }
}

Describe 'Get-DefaultGateStateDirectory' {
    BeforeAll {
        Mock Get-GateRecordsDirectory { $script:records }
    }
    BeforeEach {
        $script:variables = @{}
        $script:records = Get-Folder
    }
    It 'must-use: the account records directory for a session gate' {
        Get-DefaultGateStateDirectory (Get-Folder) | Should -Be $script:records
    }
    It 'must-use: the account records directory for a runner gate too, never a folder beside the checkout' {
        $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
        Get-DefaultGateStateDirectory (Join-Path (Get-Folder) (Get-Word)) | Should -Be $script:records
    }
}

Describe 'Get-MainWorktreeStatePath' {
    BeforeAll {
        Mock Get-GateRecordsDirectory { $script:records[$Checkout] }
        Mock Invoke-GateGit { $script:worktrees } -ParameterFilter { "$Arguments" -eq "$script:gitWorktreeListArguments" }
    }
    BeforeEach {
        $script:main = Get-Folder
        $script:worktree = Get-Folder
        $script:leaf = Get-Word
        $script:records = @{ $script:main = Get-Folder; $script:worktree = Get-Folder }
        $script:worktrees = Get-GitResult
    }
    It 'must-return: the checkout''s own file in the main checkout' {
        $directory = Get-Folder
        $script:worktrees = Get-GitResult -Output @("$($script:gateWorktreeLine)$($script:main.Replace('\', '/'))", (Get-Word))
        Get-MainWorktreeStatePath -repoPath $script:main -directory $directory -leaf $script:leaf | Should -Be (Join-Path $directory $script:leaf)
    }
    It 'must-map: a worktree''s records directory to the main checkout''s' {
        $script:worktrees = Get-GitResult -Output @("$($script:gateWorktreeLine)$($script:main)", (Get-Word), "$($script:gateWorktreeLine)$($script:worktree)")
        Get-MainWorktreeStatePath -repoPath $script:worktree -directory $script:records[$script:worktree] -leaf $script:leaf | Should -Be (Join-Path $script:records[$script:main] $script:leaf)
    }
    It 'control: nothing, when git lists no worktree' {
        $script:worktrees = Get-GitResult -ExitCode (Get-GeneratedNumber)
        Get-MainWorktreeStatePath -repoPath $script:main -directory (Get-Folder) -leaf $script:leaf | Should -BeNullOrEmpty
    }
}

Describe 'Import-GateVerdictState' {
    BeforeAll {
        Mock Get-MainWorktreeVerdictTable { ConvertTo-StepVerdictTable -Parsed @{ $script:inheritedStep = @{ verdict = $script:inheritedVerdict }; $script:ownStep = @{ verdict = Get-Name } } }
    }
    BeforeEach {
        $script:variables = @{}
        $script:gateVerdicts = @{}
        $script:gateVerdictsFile = Get-Folder
        $script:ownStep = Get-Word
        $script:ownVerdict = Get-Name
        $script:inheritedStep = Get-Word
        $script:inheritedVerdict = Get-Name
        $script:files = @{ $script:gateVerdictsFile = ConvertTo-FixtureJson @{ $script:ownStep = @{ verdict = $script:ownVerdict } } }
    }
    It 'must-merge: the own verdicts first, then the main worktree''s for steps the checkout has none of' {
        Import-GateVerdictState -repo (Get-Word) -repoPath (Get-Folder) -directory (Get-Folder)
        $script:gateVerdicts[$script:ownStep].verdict | Should -BeExactly $script:ownVerdict
        $script:gateVerdicts[$script:inheritedStep].verdict | Should -BeExactly $script:inheritedVerdict
    }
    It 'control: a triage run inherits nothing from the main worktree' {
        $script:variables[$script:gateRunKindVariable] = $script:gateTriageRunKind
        Import-GateVerdictState -repo (Get-Word) -repoPath (Get-Folder) -directory (Get-Folder)
        $script:gateVerdicts.ContainsKey($script:inheritedStep) | Should -BeFalse
    }
}

Describe 'Read-PreviousGateRun' {
    BeforeEach {
        $script:gatePreviousManifest = $null
        $script:gatePreviousToolHashes = $null
        $script:gateRecordFile = Get-Folder
        $script:files = @{}
    }
    It 'must-read: the previous run''s manifest and tool hashes' {
        $file, $tool, $fileHash, $toolHash = (Get-Word), (Get-Word), (Get-Word), (Get-Word)
        $script:files = @{ $script:gateRecordFile = ConvertTo-FixtureJson @{ manifest = @{ $file = $fileHash }; tools = @{ $tool = $toolHash } } }
        Read-PreviousGateRun
        $script:gatePreviousManifest[$file] | Should -BeExactly $fileHash
        $script:gatePreviousToolHashes[$tool] | Should -BeExactly $toolHash
    }
    It 'control: an unreadable record leaves no previous run' {
        $script:files = @{ $script:gateRecordFile = Get-Word }
        Read-PreviousGateRun
        $script:gatePreviousManifest | Should -BeNullOrEmpty
        $script:gatePreviousToolHashes | Should -BeNullOrEmpty
    }
    It 'control: no record leaves no previous run' {
        Read-PreviousGateRun
        $script:gatePreviousManifest | Should -BeNullOrEmpty
    }
}

Describe 'Write-GateStagedFile' {
    BeforeAll {
        Mock Write-GateFileText { $script:staged.Add("$Path $Text") }
        Mock Remove-GateFile { $script:removedFiles.Add($Path) }
        Mock Move-GateFile { $script:moved.Add("$Path $Destination") }
        Mock Move-GateFileOver { $script:replaced.Add("$Path $Destination") }
    }
    BeforeEach {
        $script:files = @{}
        $script:path = Get-Folder
        $script:staging = $script:gateStagingFormat -f $script:path, $PID
        $script:text = Get-Word
        $script:staged = [Collections.Generic.List[string]]::new()
        $script:moved = [Collections.Generic.List[string]]::new()
        $script:replaced = [Collections.Generic.List[string]]::new()
        $script:removedFiles = [Collections.Generic.List[string]]::new()
    }
    It 'must-stage: a new record goes to a staging file, then moves to its name' {
        Write-GateStagedFile -Path $script:path -Text $script:text
        $script:staged | Should -Be "$($script:staging) $($script:text)"
        $script:moved | Should -Be "$($script:staging) $($script:path)"
        Should -Not -Invoke Move-GateFileOver
    }
    It 'must-replace: a staging file replaces a record that exists, so a reader sharing it never blocks the write' {
        $script:files[$script:path] = Get-Word
        Write-GateStagedFile -Path $script:path -Text $script:text
        $script:replaced | Should -Be "$($script:staging) $($script:path)"
        Should -Not -Invoke Move-GateFile
    }
    It 'must-remove: the staging file when the record cannot be replaced, and still fail' {
        $script:files[$script:path] = Get-Word
        $message = Get-Word
        Mock Move-GateFileOver { throw [IO.IOException]::new($message) }
        { Write-GateStagedFile -Path $script:path -Text $script:text } | Should -Throw -ExpectedMessage (Get-Escaped $message)
        $script:removedFiles | Should -Be $script:staging
    }
}

Describe 'Write-GateStateFile' {
    It 'must-fail: a record that cannot be written stops the gate at once, naming it, with no second try' {
        $path = Get-Folder
        $message = Get-Word
        $script:stagedPaths = [Collections.Generic.List[string]]::new()
        Mock Write-GateStagedFile { $script:stagedPaths.Add($Path); throw [IO.IOException]::new($message) }
        Mock Publish-GateLine { }
        { Write-GateStateFile $path (Get-Word) } | Should -Throw -ExpectedMessage (Get-Escaped ($script:gateWriteFailed -f $path, $message))
        $script:stagedPaths | Should -Be $path
    }
}

Describe 'Get-StepDuration' {
    AfterEach { $script:gateCurrentStepStartedAt = $null }
    It 'must-return: the running step''s elapsed time as a TimeSpan, so no caller reads a bare number in the wrong unit' {
        $minutes = Get-GeneratedNumber
        $script:gateCurrentStepStartedAt = [DateTimeOffset]::UtcNow.AddMinutes(-$minutes).ToString($script:gateMomentFormat)
        $elapsed = Get-StepDuration
        $elapsed | Should -BeOfType ([TimeSpan])
        [Math]::Floor($elapsed.TotalMinutes) | Should -Be $minutes
    }
    It 'control: with no step running there is no duration' {
        $script:gateCurrentStepStartedAt = $null
        Get-StepDuration | Should -BeNullOrEmpty
    }
}

Describe 'Add-GateRunRow' {
    It 'must-record: each row in order, with its seconds when given' {
        $script:gateRunRows = [Collections.Generic.List[object]]::new()
        $first, $second = (Get-Word), (Get-Word)
        $seconds = Get-GeneratedNumber
        Add-GateRunRow $first (Get-Name) (Get-Word) $seconds
        Add-GateRunRow $second (Get-Name) (Get-Word)
        $script:gateRunRows.name | Should -Be @($first, $second)
        $firstRow, $secondRow = $script:gateRunRows
        $firstRow.seconds | Should -Be $seconds
        $secondRow.seconds | Should -BeNullOrEmpty
    }
}
