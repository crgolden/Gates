#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    Mock Get-GateChildName { throw 'Get-GateChildName is an adapter, which a unit test replaces' }
    Mock Open-GateLockFile { throw 'Open-GateLockFile is an adapter, which a unit test replaces' }
    Mock Write-GateFileInPlace { throw 'Write-GateFileInPlace is an adapter, which a unit test replaces' }
    $script:gateLeftoverPattern = '(^|/)(StrykerOutput|\.sonarqube)/'
    if (-not (Get-Command Test-GateRecordIsLanding -ErrorAction SilentlyContinue)) {
        function Test-GateRecordIsLanding { throw 'mocked in every test' }
    }
    if (-not (Get-Command Get-GateSupersedingLanding -ErrorAction SilentlyContinue)) {
        function Get-GateSupersedingLanding { throw 'mocked in every test' }
    }
    if (-not (Get-Command Get-GateSettingsPath -ErrorAction SilentlyContinue)) {
        function Get-GateSettingsPath { 'gate-settings.json' }
    }
    if (-not (Get-Command Exit-GateFailure -ErrorAction SilentlyContinue)) {
        function Exit-GateFailure([string]$Text) { throw $Text }
    }
    function Get-GitResult([int]$ExitCode = 0, [string[]]$Output = @()) { [pscustomobject]@{ ExitCode = $ExitCode; Output = [string[]]$Output } }
    $script:files = @{}
    Mock Invoke-GateGit { throw "unexpected git $($Arguments -join ' ')" }
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Test-GatePath { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    $script:runKind = $null
    Mock Get-GateVariable { $null }
    Mock Get-GateVariable { $script:runKind } -ParameterFilter { $Name -eq 'GATE_RUN_KIND' }
    Mock Get-GateScopedVariable { $null }
    Mock Set-GateVariable { throw 'Set-GateVariable is an adapter, which a unit test replaces' }
    Mock Enter-GateFolder { throw 'Enter-GateFolder is an adapter, which a unit test replaces' }
    Mock Exit-GateFolder { throw 'Exit-GateFolder is an adapter, which a unit test replaces' }
    Mock Invoke-GateNative { throw 'Invoke-GateNative is an adapter, which a unit test replaces' }
    Mock Invoke-GateCommandWithError { throw 'Invoke-GateCommandWithError is an adapter, which a unit test replaces' }
}

Describe 'Get-GateTreeId' {
    BeforeEach {
        $script:tree = (New-Guid).Guid
        $script:index = "C:\w\App\.git\index-$(New-Guid)"
        $script:settings = [pscustomobject]@{ treeExcludedPathspecs = @(":(glob)$((New-Guid).Guid)/**") }
        $script:addExit = 0
        $script:indexSeen = $null
        $script:indexes = [Collections.Generic.List[string]]::new()
        $script:variables = @{}
        Mock Get-GateVariable { $script:variables[$Name] } -ParameterFilter { $Name -eq 'GIT_INDEX_FILE' }
        Mock Set-GateVariable { if ($null -eq $Value) { $script:variables.Remove($Name) } else { $script:variables[$Name] = $Value } }
        Mock Get-GateStateRoot { 'C:\w\state' }
        Mock New-GateDirectory { }
        Mock Copy-GateFile { }
        Mock Remove-GateTree { @() }
        Mock Invoke-GateGit { Get-GitResult -Output @($script:index) } -ParameterFilter { $Arguments[0] -eq 'rev-parse' -and $Arguments[1] -eq '--git-path' }
        Mock Invoke-GateGit { $script:indexSeen = $script:variables['GIT_INDEX_FILE']; $script:indexes.Add($script:indexSeen); Get-GitResult -ExitCode $script:addExit } -ParameterFilter { $Arguments[0] -eq 'add' }
        Mock Invoke-GateGit { $script:indexes.Add($script:variables['GIT_INDEX_FILE']); Get-GitResult } -ParameterFilter { $Arguments[0] -eq 'rm' }
        Mock Invoke-GateGit { $script:indexes.Add($script:variables['GIT_INDEX_FILE']); Get-GitResult -Output @($script:tree) } -ParameterFilter { $Arguments[0] -eq 'write-tree' }
    }
    It 'must-leave: no scratch index behind under the state root once the tree id is taken' {
        $null = Get-GateTreeId -RepoPath 'C:\w\App' -Settings $script:settings
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -like 'C:\w\state\s\gate-tree-*' }
        Should -Invoke Remove-GateTree -Times 1 -Exactly -ParameterFilter { $Path -like 'C:\w\state\s\gate-tree-*' }
    }
    It 'must-refuse: settings naming no excluded pathspec' {
        { Get-GateTreeId -RepoPath 'C:\w\App' -Settings ([pscustomobject]@{}) } | Should -Throw '*treeExcludedPathspecs*'
    }
    It 'must-return: the tree write-tree prints' {
        Get-GateTreeId -RepoPath 'C:\w\App' -Settings $script:settings | Should -Be $script:tree
    }
    It 'must-scope: every git call that reads the index runs against the copy' {
        $null = Get-GateTreeId -RepoPath 'C:\w\App' -Settings $script:settings
        @($script:indexes | Where-Object { $_ -like 'C:\w\state\s\gate-tree-*\index' }).Count | Should -Be 3
    }
    It 'control: once the tree id is taken, the index variable reads as before' {
        $null = Get-GateTreeId -RepoPath 'C:\w\App' -Settings $script:settings
        $script:variables['GIT_INDEX_FILE'] | Should -BeNullOrEmpty
    }
    It 'must-copy: git adds into a copy of the checkout''s own index, never the index itself' {
        $script:files = @{ $script:index = 'index' }
        $null = Get-GateTreeId -RepoPath 'C:\w\App' -Settings $script:settings
        Should -Invoke Copy-GateFile -Times 1 -Exactly -ParameterFilter { $Path -eq $script:index -and $Destination -like 'C:\w\state\s\gate-tree-*\index' }
        $script:indexSeen | Should -BeLike 'C:\w\state\s\gate-tree-*\index'
    }
    It 'must-throw: a failed git add, with the scratch index removed' {
        $script:addExit = 128
        { Get-GateTreeId -RepoPath 'C:\w\App' -Settings $script:settings } | Should -Throw '*git add -A failed*'
        Should -Invoke Remove-GateTree -Times 1 -Exactly -ParameterFilter { $Path -like 'C:\w\state\s\gate-tree-*' }
    }
}

Describe 'Save-GateRun' {
    BeforeEach {
        Mock Test-GateRecordIsLanding { $false }
        Mock Write-GateStateFile { }
        $script:gateRecordFile = "C:\w\records\$([guid]::NewGuid().ToString('N')).last.json"
    }

    It 'must-write: every gate writes its record' {
        Save-GateRun 'RUNNING'
        Should -Invoke Write-GateStateFile -Times 1 -Exactly
    }
    It 'control: a gate with no record file writes none' {
        $script:gateRecordFile = $null
        Save-GateRun 'RUNNING'
        Should -Invoke Write-GateStateFile -Times 0 -Exactly
    }
    It 'must-report: a running record names the step in flight and when it started' {
        $script:gateCurrentStep = (New-Guid).Guid
        $script:gateCurrentStepStartedAt = (New-Guid).Guid
        Mock Write-GateStateFile { $script:written = $json | ConvertFrom-Json -AsHashtable }
        Save-GateRun 'RUNNING'
        "$($script:written.currentStep)|$($script:written.currentStepStartedAt)" | Should -Be "$script:gateCurrentStep|$script:gateCurrentStepStartedAt"
    }
    It 'control: a completed record carries no step in flight' {
        $script:gateCurrentStep = (New-Guid).Guid
        $script:gateCurrentStepStartedAt = [DateTimeOffset]::UtcNow.ToString('o')
        Mock Write-GateStateFile { $script:written = $json | ConvertFrom-Json -AsHashtable }
        Save-GateRun 'PASSED'
        "$($null -eq $script:written.currentStep)|$($null -eq $script:written.currentStepStartedAt)|$([bool]$script:written.completedAt)" | Should -Be 'True|True|True'
    }
    It 'must-name: the record names the machine COMPUTERNAME holds' {
        $machine = (New-Guid).ToString('N')
        Mock Get-GateVariable { $machine } -ParameterFilter { $Name -eq 'COMPUTERNAME' }
        Mock Write-GateStateFile { $script:written = $json | ConvertFrom-Json -AsHashtable }
        Save-GateRun 'RUNNING'
        $script:written.machine | Should -Be $machine
    }
    It 'must-keep: a gate whose record a landing since its start now holds writes nothing over it' {
        Mock Test-GateRecordIsLanding { $true }
        Mock Get-GateSupersedingLanding { @{ verdict = 'LANDED' } }
        Save-GateRun 'PASSED'
        Should -Invoke Write-GateStateFile -Times 0 -Exactly
    }
    It 'control: a record that is the landing file but holds no newer landing is written' {
        Mock Test-GateRecordIsLanding { $true }
        Mock Get-GateSupersedingLanding { $null }
        Save-GateRun 'PASSED'
        Should -Invoke Write-GateStateFile -Times 1 -Exactly
    }
}

Describe 'Assert-GateCanStart' {
    BeforeEach {
        $script:files = @{ 'C:\w\App\.git' = 'repo' }
        Mock Get-CleanRepoRefusal { $null }
    }
    It 'must-fail: a path that is no repository root, before any other check' {
        { Assert-GateCanStart -label 'PROBE' -repoPath 'C:\w\Folder' -directory 'C:\w\state' } | Should -Throw 'PROBE: FAILED (C:\w\Folder is not a repository root)'
        Should -Invoke Get-CleanRepoRefusal -Times 0
    }
    It 'must-refuse: a checkout with nothing to gate is NOT RUN, naming why' {
        $reason = (New-Guid).Guid
        Mock Get-CleanRepoRefusal { $reason }
        { Assert-GateCanStart -label 'GATE' -repoPath 'C:\w\App' -directory 'C:\w\state' } | Should -Throw "GATE: NOT RUN ($reason)"
    }
    It 'control: a repository with a change to gate starts' {
        { Assert-GateCanStart -label 'GATE' -repoPath 'C:\w\App' -directory 'C:\w\state' } | Should -Not -Throw
    }
}

Describe 'Get-GateLandingFile' {
    BeforeEach {
        $script:runKind = $null
        Mock Get-MainWorktreeStatePath { "$directory\$leaf from main" }
    }
    It 'must-read: an operator gate watches its main checkout''s record for a landing' {
        Get-GateLandingFile -repoPath 'C:\w\App' -directory 'C:\w\state' -leaf 'App.PC.last.json' | Should -Be 'C:\w\state\App.PC.last.json from main'
    }
    It 'must-skip: a triage gate never reads the operator''s landing' {
        $script:runKind = 'triage'
        Get-GateLandingFile -repoPath 'C:\w\App' -directory 'C:\w\state' -leaf 'App.PC.last.json' | Should -BeNullOrEmpty
        Should -Invoke Get-MainWorktreeStatePath -Times 0
    }
}

Describe 'Get-CleanRepoRefusal' {
    BeforeEach {
        $script:status = Get-GitResult
        $script:head = [guid]::NewGuid().ToString('N')
        $script:originHead = [guid]::NewGuid().ToString('N')
        Mock Invoke-GateGit { $script:status } -ParameterFilter { $Arguments[0] -eq 'status' }
        Mock Invoke-GateGit { Get-GitResult -Output @($script:head) } -ParameterFilter { $Arguments[0] -eq 'rev-parse' -and $Arguments[1] -eq 'HEAD' }
        Mock Invoke-GateGit { Get-GitResult -Output @($script:originHead) } -ParameterFilter { $Arguments[0] -eq 'rev-parse' -and $Arguments[1] -eq 'origin/HEAD' }
    }
    It 'refuses a repo with no uncommitted change' {
        Get-CleanRepoRefusal 'C:\w\App' | Should -Match 'no uncommitted changes'
    }
    It 'refuses a repo whose only changes are tool leftovers' {
        $script:status = Get-GitResult -Output @('?? StrykerOutput/report.html')
        Get-CleanRepoRefusal 'C:\w\App' | Should -Match 'no uncommitted changes'
    }
    It 'lets a clean repo at origin''s HEAD gate, since it reads CURRENT-IMPLICIT' {
        $script:originHead = $script:head
        Get-CleanRepoRefusal 'C:\w\App' | Should -BeNullOrEmpty
    }
    It 'refuses a clean repo whose HEAD is not origin''s HEAD' {
        Get-CleanRepoRefusal 'C:\w\App' | Should -Match 'not at origin''s HEAD'
    }
    It 'lets a repo with a real change gate' {
        $script:status = Get-GitResult -Output @(' M src/App.cs')
        Get-CleanRepoRefusal 'C:\w\App' | Should -BeNullOrEmpty
    }
    It 'names a failed git status rather than calling the repo clean' {
        $script:status = Get-GitResult -ExitCode 128
        Get-CleanRepoRefusal 'C:\w\App' | Should -Match 'git status failed'
    }
}

Describe 'Get-DefaultGateStateDirectory' {
    BeforeEach {
        $script:runKind = $null
        Mock Get-GateRecordsDirectory { 'Z:\state\records\app' }
    }

    It 'uses the account records directory for a session gate' {
        Get-DefaultGateStateDirectory 'C:\w\App' | Should -Be 'Z:\state\records\app'
    }
    It 'uses the gates folder beside the checkout for a runner gate' {
        $script:runKind = 'triage'
        Get-DefaultGateStateDirectory 'C:\triage\agent\App' | Should -Be 'C:\triage\agent\gates'
    }
}

Describe 'Get-MainWorktreeStatePath' {
    BeforeEach {
        Mock Get-GateRecordsDirectory { "Z:\records\$(Split-Path -Leaf (Split-Path -Parent $Checkout))-$(Split-Path -Leaf $Checkout)" }
        $script:worktrees = Get-GitResult
        Mock Invoke-GateGit { $script:worktrees } -ParameterFilter { ($Arguments -join ' ') -eq 'worktree list --porcelain' }
    }

    It 'is the checkout''s own file in the main checkout' {
        $script:worktrees = Get-GitResult -Output @('worktree C:/w/App', 'HEAD abc')
        Get-MainWorktreeStatePath -repoPath 'C:\w\App' -directory 'Z:\records\w-App' -leaf 'App.PC.json' | Should -Be 'Z:\records\w-App\App.PC.json'
    }
    It 'maps a worktree''s records directory to the main checkout''s' {
        $script:worktrees = Get-GitResult -Output @('worktree C:/w/App', 'HEAD abc', '', 'worktree C:/wt/s1/App')
        Get-MainWorktreeStatePath -repoPath 'C:\wt\s1\App' -directory 'Z:\records\s1-App' -leaf 'App.PC.json' | Should -Be 'Z:\records\w-App\App.PC.json'
    }
    It 'cannot tell when git lists no worktree' {
        $script:worktrees = Get-GitResult -ExitCode 128
        Get-MainWorktreeStatePath -repoPath 'C:\w\App' -directory 'Z:\records\w-App' -leaf 'App.PC.json' | Should -BeNullOrEmpty
    }
}

Describe 'Import-GateVerdictState' {
    BeforeEach {
        $script:runKind = $null
        $script:own = 'C:\w\records\this-checkout'
        $script:gateVerdicts = @{}
        $script:gateVerdictsFile = Join-Path $script:own 'repo.json'
        $script:files = @{}
        $script:inheritedStep = (New-Guid).Guid
        Mock Get-MainWorktreeVerdictTable { @{ $script:inheritedStep = @{ verdict = 'PASS' }; 'Own step' = @{ verdict = 'FAIL' } } }
    }
    It 'must-merge: the own verdicts first, then the main worktree''s for steps the checkout has none of' {
        $script:files = @{ $script:gateVerdictsFile = @{ 'Own step' = @{ verdict = 'PASS' } } | ConvertTo-Json }
        Import-GateVerdictState -repo 'repo' -repoPath 'C:\w\App' -directory $script:own
        $script:gateVerdicts['Own step'].verdict | Should -BeExactly 'PASS'
        $script:gateVerdicts[$script:inheritedStep].verdict | Should -BeExactly 'PASS'
    }
    It 'control: a triage run inherits nothing from the main worktree' {
        $script:runKind = 'triage'
        Import-GateVerdictState -repo 'repo' -repoPath 'C:\w\App' -directory $script:own
        $script:gateVerdicts.ContainsKey($script:inheritedStep) | Should -BeFalse
    }
}

Describe 'Get-ValidProbeStepList' {
    BeforeEach {
        Mock Publish-GateLine { }
        $script:gateDeclaredSteps = @('First step', 'Second step')
    }
    It 'must-return: the one step a probe names, when this gate declares it' {
        Get-ValidProbeStepList -ProbeStep ' First step ' -Only 'suite.py::test_row' | Should -Be @('First step')
    }
    It 'must-refuse: a probed step this gate does not have, naming it and the steps it has' {
        { Get-ValidProbeStepList -ProbeStep 'Third step' -Only 'suite.py::test_row' } | Should -Throw "*'Third step'*'First step', 'Second step'*"
    }
    It 'must-refuse: a probe of two steps, since one test lives in one step' {
        { Get-ValidProbeStepList -ProbeStep 'First step,Second step' -Only 'suite.py::test_row' } | Should -Throw '*exactly one test*'
    }
    It 'must-refuse: a probe naming no test, which would run a whole step' {
        { Get-ValidProbeStepList -ProbeStep 'First step' -Only ' ' } | Should -Throw '*exactly one test*'
    }
}

Describe 'Initialize-ProbeState' {
    BeforeAll {
        function Invoke-OriginFastForward([string]$RepoPath) { }
        function Get-GateManifest([string]$repoPath) { }
        function Get-GateToolManifest { }
    }
    BeforeEach {
        $script:gateRecordFile = $null
        $script:gateVerdictsFile = $null
        $script:gateSlot = 'held before'
        $script:gateProbeSteps = @('First step')
        Mock Enter-SessionProbeLock { 'probe lock' }
        Mock Enter-GateSlotForGate { 'gate slot' }
        Mock Invoke-OriginFastForward { }
        Mock Get-GateManifest { [ordered]@{} }
        Mock Get-GateToolManifest { [ordered]@{} }
        Mock New-GateDirectory { }
        Mock Publish-GateLine { }
    }
    It 'must-write-nothing: a probe names no record or verdicts file, so nothing it saves reaches either' {
        Initialize-ProbeState -repo 'App' -repoPath 'C:\w\App' -directory 'C:\w\state' -Only 'suite.py::test_row'
        "$($null -eq $script:gateRecordFile)|$($null -eq $script:gateVerdictsFile)" | Should -Be 'True|True'
    }
    It 'must-hold: a probe takes the session''s probe lock and never the gate slot' {
        Initialize-ProbeState -repo 'App' -repoPath 'C:\w\App' -directory 'C:\w\state' -Only 'suite.py::test_row'
        "$($script:gateProbeLock)|$($null -eq $script:gateSlot)" | Should -Be 'probe lock|True'
        Should -Invoke Enter-GateSlotForGate -Times 0 -Exactly
    }
}

Describe 'Read-PreviousGateRun' {
    BeforeEach {
        $script:gatePreviousManifest = $null
        $script:gatePreviousToolHashes = $null
        $script:gateRecordFile = "C:\w\records\record-$((New-Guid).Guid).json"
        $script:files = @{}
    }
    It 'must-read: the previous run''s manifest and tool hashes' {
        $file, $tool = (New-Guid).Guid, (New-Guid).Guid
        $script:files = @{ $script:gateRecordFile = @{ manifest = @{ $file = 'A' }; tools = @{ $tool = 'B' } } | ConvertTo-Json }
        Read-PreviousGateRun
        $script:gatePreviousManifest[$file] | Should -BeExactly 'A'
        $script:gatePreviousToolHashes[$tool] | Should -BeExactly 'B'
    }
    It 'control: an unreadable record leaves no previous run' {
        $script:files = @{ $script:gateRecordFile = '{not json' }
        Read-PreviousGateRun
        $script:gatePreviousManifest | Should -BeNullOrEmpty
        $script:gatePreviousToolHashes | Should -BeNullOrEmpty
    }
    It 'control: no record leaves no previous run' {
        Read-PreviousGateRun
        $script:gatePreviousManifest | Should -BeNullOrEmpty
    }
}

Describe 'Write-GateStateFile' {
    BeforeEach {
        $script:path = 'C:\w\records\App.PC.last.json'
        $script:failedMoves = 0
        $script:movesToFail = 0
        $script:gateStateWriteRetryMilliseconds = 0
        Mock Write-GateFileText { }
        Mock Remove-GateFile { }
        Mock Move-GateFile {
            if ($script:failedMoves -lt $script:movesToFail) { $script:failedMoves++; throw [IO.IOException]::new('in use') }
        }
    }
    It 'writes the record to a staging file, then moves it over the record' {
        Write-GateStateFile $script:path '{"verdict":"PASSED"}'
        Should -Invoke Write-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq "$($script:path).$PID.tmp" -and $Text -eq '{"verdict":"PASSED"}' }
        Should -Invoke Move-GateFile -Times 1 -Exactly -ParameterFilter { $Path -eq "$($script:path).$PID.tmp" -and $Destination -eq $script:path }
    }
    It 'must-retry: a move the record''s reader holds up is tried again until it lands' {
        $script:movesToFail = 2
        Write-GateStateFile $script:path '{"verdict":"FAILED"}'
        Should -Invoke Move-GateFile -Times 3 -Exactly
        Should -Invoke Remove-GateFile -Times 0
    }
    It 'must-fail: a move that never lands removes the staging file and stops the gate, naming the record' {
        $script:movesToFail = $script:gateStateWriteAttempts
        { Write-GateStateFile $script:path '{"verdict":"FAILED"}' } | Should -Throw "GATE: FAILED (could not write $($script:path) after $($script:gateStateWriteAttempts) attempts: in use)"
        Should -Invoke Remove-GateFile -Times 1 -Exactly -ParameterFilter { $Path -eq "$($script:path).$PID.tmp" }
    }
}

Describe 'Get-StepDuration' {
    AfterEach { $script:gateCurrentStepStartedAt = $null }
    It 'must-return: the running step''s elapsed time as a TimeSpan, so no caller reads a bare number in the wrong unit' {
        $startedMinutesAgo = Get-Random -Minimum 2 -Maximum 50
        $script:gateCurrentStepStartedAt = [DateTimeOffset]::UtcNow.AddMinutes(-$startedMinutesAgo).ToString('o')
        $elapsed = Get-StepDuration
        (($elapsed -is [TimeSpan]), [Math]::Floor($elapsed.TotalMinutes)) | Should -Be @($true, $startedMinutesAgo)
    }
    It 'control: with no step running there is no duration' {
        $script:gateCurrentStepStartedAt = $null
        Get-StepDuration | Should -BeNullOrEmpty
    }
}

Describe 'Add-GateRunRow' {
    It 'records a row in order with its seconds' {
        $script:gateRunRows = [Collections.Generic.List[object]]::new()
        Add-GateRunRow 'Build' 'PASS' 'ok' 1.5
        Add-GateRunRow 'Tests' 'FAIL' 'two failed'
        $script:gateRunRows.name | Should -Be @('Build', 'Tests')
        $script:gateRunRows[0].seconds | Should -Be 1.5
        $script:gateRunRows[1].seconds | Should -BeNullOrEmpty
    }
}
