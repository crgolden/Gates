#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRecord.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifest.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateLanding.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing/Generated.ps1')
    function Get-GateRecordsDirectory([string]$Checkout) { throw [InvalidOperationException]::new() }
    function Get-GateOwner { throw [InvalidOperationException]::new() }
    Mock Get-GateTreeId { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Expand-GateVariableText { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Invoke-GateGit { throw [InvalidOperationException]::new() }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Read-GateSharedText { throw [InvalidOperationException]::new() }
    Mock Read-GateDataFile { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    Mock Move-GateFile { throw [InvalidOperationException]::new() }
    Mock Move-GateFileOver { throw [InvalidOperationException]::new() }
    Mock Remove-GateFile { throw [InvalidOperationException]::new() }
    Mock Test-GatePath { throw [InvalidOperationException]::new() }
    Mock Copy-GateFile { throw [InvalidOperationException]::new() }
    Mock Remove-GateTree { throw [InvalidOperationException]::new() }
    Mock Remove-GatePath { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock Find-GateCommandPath { throw [InvalidOperationException]::new() }
    Mock Get-GateProcessAge { throw [InvalidOperationException]::new() }
    Mock Set-GateFolder { throw [InvalidOperationException]::new() }
    Mock Get-GateFolder { throw [InvalidOperationException]::new() }
    Mock Start-GateScriptJob { throw [InvalidOperationException]::new() }
    Mock Receive-GateJob { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Get-Head { (Get-Word) + (Get-Word) }
    function Get-Escaped([string]$Text) { [WildcardPattern]::Escape($Text) }
    function Get-GitResult([int]$ExitCode, [string[]]$Output = @()) { [pscustomobject]@{ ExitCode = $ExitCode; Output = [string[]]$Output } }
    function Initialize-LandingFixture {
        $script:repo = Get-Name
        $script:checkout = Get-Folder
        $script:head = Get-Head
        $script:machine = Get-Name
        $script:owner = Get-Word
        $script:landedAt = [DateTimeOffset]::FromUnixTimeMilliseconds([DateTimeOffset]::UtcNow.AddMinutes(-(Get-GeneratedNumber)).ToUnixTimeMilliseconds())
        $script:proof = [ordered]@{ completedAt = Get-Word; session = Get-Word; repoPath = Get-Folder; volatile = @() }
    }
    function Get-FixtureRecord($Replaced = $null, $Proof = $script:proof) {
        ConvertTo-GateLandingRecord -Repo $script:repo -RepoPath $script:checkout -Head $script:head -Proof $Proof -Uncommitted @() -Replaced $Replaced -Now $script:landedAt -Machine $script:machine -Owner $script:owner
    }
    function Initialize-LandingText([string]$Verdict = $script:gateLandingVerdict, $LandedAtMs = $script:gateStartedAtMs + (Get-GeneratedNumber)) {
        $script:landingText = ConvertTo-FixtureJson @{ verdict = $Verdict; landedAtMs = $LandedAtMs; head = $script:landedHead }
    }
}

Describe 'Get-GateSupersedingLanding' {
    BeforeAll {
        Mock Test-LandingHoldsCheckout { $true }
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq $script:gateLandingFile }
        Mock Test-GateFile { $false }
        Mock Read-GateSharedText { $script:landingText } -ParameterFilter { $Path -eq $script:gateLandingFile }
    }
    BeforeEach {
        $script:gateStartedAtMs = Get-GeneratedNumber
        $script:gateLandingFile = Get-Folder
        $script:landedHead = Get-Head
    }
    It 'must-supersede: a landing written after this gate started' {
        Initialize-LandingText
        (Get-GateSupersedingLanding).head | Should -Be $script:landedHead
    }
    It 'must-not-supersede: a landing that does not hold the tree this gate checks' {
        Mock Test-LandingHoldsCheckout { $false }
        Initialize-LandingText
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'control: a landing at the moment this gate started' {
        Initialize-LandingText -LandedAtMs $script:gateStartedAtMs
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'control: a record that is not a landing' {
        Initialize-LandingText -Verdict (Get-Name)
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'control: a landing with no numeric time' {
        Initialize-LandingText -LandedAtMs (Get-Word)
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'control: a file that is not JSON' {
        $script:landingText = Get-Word
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
    It 'control: nothing is read before the gate has a start time' {
        Initialize-LandingText
        $script:gateStartedAtMs = $null
        Get-GateSupersedingLanding | Should -BeNullOrEmpty
    }
}

Describe 'Test-LandingHoldsCheckout' {
    BeforeAll {
        Mock Invoke-GateGit { $script:status } -ParameterFilter { "$Arguments" -eq "$script:gitStatusArguments" }
        Mock Invoke-GateGit { $script:ancestor } -ParameterFilter { "$Arguments" -eq "$script:ancestorCall" }
    }
    BeforeEach {
        $script:checkout = Get-Folder
        $script:landedHead = Get-Head
        $script:ancestorCall = $script:gitAncestorArguments + $script:landedHead
        $script:status = Get-GitResult
        $script:ancestor = Get-GitResult
    }
    It 'must-not-supersede: a worktree holding its own uncommitted change whose HEAD the landing contains' {
        $line = @"
 M $(Get-Word)/$(Get-Word)
"@
        $script:status = Get-GitResult -Output @($line)
        Test-LandingHoldsCheckout -RepoPath $script:checkout -Head $script:landedHead | Should -BeFalse
    }
    It 'control: a clean checkout whose HEAD the landing contains is held by it' {
        Test-LandingHoldsCheckout -RepoPath $script:checkout -Head $script:landedHead | Should -BeTrue
    }
    It 'must-not-supersede: a clean checkout whose HEAD the landing does not contain' {
        $script:ancestor = Get-GitResult -ExitCode (Get-GeneratedNumber)
        Test-LandingHoldsCheckout -RepoPath $script:checkout -Head $script:landedHead | Should -BeFalse
    }
    It 'must-not-supersede: git status failing' {
        $script:status = Get-GitResult -ExitCode (Get-GeneratedNumber)
        Test-LandingHoldsCheckout -RepoPath $script:checkout -Head $script:landedHead | Should -BeFalse
    }
    It 'must-not-supersede: no checkout path' {
        Test-LandingHoldsCheckout -RepoPath $null -Head $script:landedHead | Should -BeFalse
    }
    It 'must-not-supersede: no landed head' {
        Test-LandingHoldsCheckout -RepoPath $script:checkout -Head $null | Should -BeFalse
    }
}

Describe 'Stop-SupersededGate' {
    BeforeAll {
        function Exit-GateSlot($Slot) { throw [InvalidOperationException]::new() }
        function Exit-GateRun([int]$Code) { throw [InvalidOperationException]::new() }
        Mock Add-GateRunRow { $script:rows.Add("$name $verdict $detail") }
        Mock Publish-GateRow { }
        Mock Publish-GateLine { $script:published.Add($Text) }
        Mock Save-GateRun { $script:saved.Add($verdict) }
        Mock Exit-GateSlot { $script:released.Add($Slot) }
        Mock Exit-GateRun { $script:exits.Add($Code) }
    }
    BeforeEach {
        $script:gateRepoName = Get-Name
        $script:first, $script:second, $script:third = (Get-Word), (Get-Word), (Get-Word)
        $script:gateDeclaredSteps = @($script:first, $script:second, $script:third)
        $script:gateReportedSteps = @($script:first)
        $script:slot = Get-Word
        $script:gateSlot = $script:slot
        $script:gateLandingFile = Get-Folder
        $script:gateRecordFile = Get-Folder
        $script:landedHead = Get-Head
        $script:why = $script:gateSupersededWhy -f $script:gateRepoName, $script:landedHead.Remove($script:gateShortHeadLength)
        $script:rows = [Collections.Generic.List[string]]::new()
        $script:published = [Collections.Generic.List[string]]::new()
        $script:saved = [Collections.Generic.List[string]]::new()
        $script:released = [Collections.Generic.List[string]]::new()
        $script:exits = [Collections.Generic.List[object]]::new()
    }
    It 'must-release: each unreported step NOT REACHED with why, SUPERSEDED saved, the slot freed and exit 1' {
        Stop-SupersededGate @{ head = $script:landedHead }
        Should -Not -Invoke Add-GateRunRow -ParameterFilter { $name -eq $script:first }
        $script:rows | Should -Be @("$($script:second) $($script:gateNotReachedVerdict) $($script:why)", "$($script:third) $($script:gateNotReachedVerdict) $($script:why)")
        $script:saved | Should -Be $script:gateSupersededVerdict
        $script:released | Should -Be $script:slot
        $script:exits | Should -Be $script:commandFailed
        $script:gateSlot | Should -BeNullOrEmpty
    }
    It 'must-say: the SUPERSEDED line names why' {
        Stop-SupersededGate @{ head = $script:landedHead }
        $line = $script:gateSupersededLine -f $script:gateLabel, $script:gateSupersededVerdict, $script:why
        $script:published | Where-Object { $_ -eq $line } | Should -Be $line
    }
    It 'must-keep: a superseded gate whose record is the landing saves nothing over it' {
        $script:gateRecordFile = $script:gateLandingFile
        Stop-SupersededGate @{ head = $script:landedHead }
        Should -Not -Invoke Save-GateRun
    }
}

Describe 'Test-GateRecordIsLanding' {
    It 'must-match: the record and the landing file are one path, case aside' {
        $script:gateLandingFile = Get-Folder
        $script:gateRecordFile = $script:gateLandingFile.ToUpperInvariant()
        Test-GateRecordIsLanding | Should -BeTrue
    }
    It 'control: two different files' {
        $script:gateLandingFile = Get-Folder
        $script:gateRecordFile = Get-Folder
        Test-GateRecordIsLanding | Should -BeFalse
    }
    It 'control: no landing file' {
        $script:gateLandingFile = $null
        $script:gateRecordFile = Get-Folder
        Test-GateRecordIsLanding | Should -BeFalse
    }
}

Describe 'ConvertTo-GateLandingRecord' {
    BeforeEach { Initialize-LandingFixture }

    It 'round-trips: a written landing is the record a gate started before it reads as superseding' {
        $json = ConvertTo-GateLandingJson -Record (Get-FixtureRecord)
        $script:gateLandingFile = Get-Folder
        $script:gateStartedAtMs = $script:landedAt.ToUnixTimeMilliseconds() - (Get-GeneratedNumber)
        Mock Test-LandingHoldsCheckout { $true }
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq $script:gateLandingFile }
        Mock Read-GateSharedText { $json } -ParameterFilter { $Path -eq $script:gateLandingFile }
        (Get-GateSupersedingLanding).head | Should -Be $script:head
    }
    It 'must-write: every field a reader of the record takes, the proof nested and the steps an empty list' {
        $read = ConvertTo-GateLandingJson -Record (Get-FixtureRecord) | ConvertFrom-Json -AsHashtable
        $read.verdict | Should -BeExactly $script:gateLandingVerdict
        $read.repo | Should -Be $script:repo
        $read.repoPath | Should -Be $script:checkout
        $read.machine | Should -Be $script:machine
        $read.session | Should -Be $script:owner
        $read.landedAtMs | Should -Be $script:landedAt.ToUnixTimeMilliseconds()
        $read.startedAt | Should -Be $read.landedAt
        $read.completedAt | Should -Be $read.landedAt
        $read.gatedGreen.repoPath | Should -Be $script:proof.repoPath
        , $read.steps | Should -BeOfType ([object[]])
        @($read.steps) | Should -BeNullOrEmpty
    }
    It 'must-keep: only the replaced record''s verdict, times, session and process' {
        $replaced = @{ verdict = Get-Name; startedAt = Get-Word; completedAt = Get-Word; session = Get-Word; pid = Get-GeneratedNumber; steps = @(Get-Word) }
        $kept = (Get-FixtureRecord -Replaced $replaced).replaced
        @($kept.Keys) | Should -Be $script:gateLandingReplacedKeys
        $kept.pid | Should -Be $replaced.pid
    }
    It 'must-stamp: the landing in UTC with the zulu suffix every gate record carries, never an offset' {
        $record = Get-FixtureRecord
        $record.landedAt | Should -BeExactly $script:landedAt.UtcDateTime.ToString($script:gateMomentFormat)
        $record.landedAt | Should -Not -Be $script:landedAt.ToString($script:gateMomentFormat)
    }
    It 'must-list: one uncommitted path as a list of one' {
        $path = Get-Word
        $record = ConvertTo-GateLandingRecord -Repo $script:repo -RepoPath $script:checkout -Head $script:head -Proof $null -Uncommitted @($path) -Replaced $null -Now $script:landedAt -Machine $script:machine -Owner $script:owner
        $read = ConvertTo-GateLandingJson -Record $record | ConvertFrom-Json -AsHashtable
        , $read.uncommitted | Should -BeOfType ([object[]])
        $read.uncommitted | Should -Be @($path)
    }
    It 'control: nothing replaced when no record was there' {
        (Get-FixtureRecord).replaced | Should -BeNullOrEmpty
    }
    It 'control: no proof when no gate proved the head' {
        (Get-FixtureRecord -Proof $null).gatedGreen | Should -BeNullOrEmpty
    }
}

Describe 'Format-GateLandingLine' {
    BeforeEach {
        Initialize-LandingFixture
        $script:shortHead = $script:head.Remove($script:gateShortHeadLength)
    }
    It 'must-say: LANDED, the short head, the checkout whose green gate proves it and what it replaced' {
        $replaced = Get-Name
        $record = Get-FixtureRecord -Replaced @{ verdict = $replaced }
        $expected = $script:gateLandingLine -f $script:gateLandingVerdict, $script:repo, $script:shortHead, $record.landedAt, ($script:gateLandingProven -f $script:proof.repoPath), $replaced
        Format-GateLandingLine -Record $record | Should -BeExactly $expected
    }
    It 'must-say: when no green gate proves the head and nothing was replaced' {
        $record = Get-FixtureRecord -Proof $null
        $expected = $script:gateLandingLine -f $script:gateLandingVerdict, $script:repo, $script:shortHead, $record.landedAt, $script:gateLandingUnproven, $script:gateLandingNoPrevious
        Format-GateLandingLine -Record $record | Should -BeExactly $expected
    }
}

Describe 'Test-GateRecordProvesHead' {
    BeforeEach {
        Initialize-LandingFixture
        $script:tree = Get-Word
        $script:passed = @{ verdict = $script:gatePassedVerdict; tree = $script:tree }
    }
    It 'must-prove: a passing record of exactly the clean checkout at the landed head' {
        Test-GateRecordProvesHead -Record $script:passed -Tree $script:tree -CheckoutHead $script:head -Uncommitted @() -Head $script:head | Should -BeTrue
    }
    It 'must-not-prove: a passing record of another tree' {
        Test-GateRecordProvesHead -Record $script:passed -Tree (Get-Word) -CheckoutHead $script:head -Uncommitted @() -Head $script:head | Should -BeFalse
    }
    It 'must-not-prove: a checkout at another head' {
        Test-GateRecordProvesHead -Record $script:passed -Tree $script:tree -CheckoutHead (Get-Head) -Uncommitted @() -Head $script:head | Should -BeFalse
    }
    It 'must-not-prove: a checkout holding an uncommitted file' {
        Test-GateRecordProvesHead -Record $script:passed -Tree $script:tree -CheckoutHead $script:head -Uncommitted @(Get-Word) -Head $script:head | Should -BeFalse
    }
    It 'must-not-prove: a checkout whose status could not be read' {
        Test-GateRecordProvesHead -Record $script:passed -Tree $script:tree -CheckoutHead $script:head -Uncommitted $null -Head $script:head | Should -BeFalse
    }
    It 'must-not-prove: a record that did not pass' {
        Test-GateRecordProvesHead -Record @{ verdict = Get-Name; tree = $script:tree } -Tree $script:tree -CheckoutHead $script:head -Uncommitted @() -Head $script:head | Should -BeFalse
    }
    It 'must-not-prove: a passing record with no tree' {
        Test-GateRecordProvesHead -Record @{ verdict = $script:gatePassedVerdict } -Tree $null -CheckoutHead $script:head -Uncommitted @() -Head $script:head | Should -BeFalse
    }
    It 'must-not-prove: no landed head' {
        Test-GateRecordProvesHead -Record $script:passed -Tree $script:tree -CheckoutHead $null -Uncommitted @() -Head $null | Should -BeFalse
    }
}

Describe 'Read-GateRecordAt' {
    BeforeAll {
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq $script:recordPath }
        Mock Read-GateSharedText { ConvertTo-FixtureJson @{ verdict = $script:gatePassedVerdict; completedAt = $script:stamp } } -ParameterFilter { $Path -eq $script:recordPath }
    }
    BeforeEach {
        $script:recordPath = Get-Folder
        $script:stamp = [DateTime]::UtcNow.AddMinutes(-(Get-GeneratedNumber)).ToString($script:gateMomentFormat)
    }
    It 'must-keep: a recorded time as the exact text the record holds' {
        (Read-GateRecordAt -Path $script:recordPath).completedAt | Should -BeExactly $script:stamp
    }
    It 'control: a missing record reads as none' {
        Mock Test-GateFile { $false } -ParameterFilter { $Path -eq $script:recordPath }
        Read-GateRecordAt -Path $script:recordPath | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateLandingProof' {
    BeforeAll {
        Mock Get-GateWorktreeList { @($script:main, $script:worktree) }
        Mock Get-GateRecordsDirectory { $Checkout }
        Mock Read-GateRecordAt { $script:records[(Split-Path -Parent $Path)] }
        Mock Get-GateGitValue { $script:head }
        Mock Get-GateUncommittedList { , @() }
        Mock Get-GateTreeId { $script:tree }
    }
    BeforeEach {
        Initialize-LandingFixture
        $script:main = Get-Folder
        $script:worktree = Get-Folder
        $script:tree = Get-Word
        $script:volatile = @(Get-Word)
        $script:records = @{
            $script:main     = @{ verdict = Get-Name; tree = $script:tree }
            $script:worktree = @{ verdict = $script:gatePassedVerdict; tree = $script:tree; completedAt = Get-Word; session = Get-Word; volatile = $script:volatile }
        }
    }
    It 'must-prove: the head from a worktree''s passing gate, naming that worktree' {
        (Get-GateLandingProof -Repo $script:repo -RepoPath $script:main -Head $script:head -Machine $script:machine).repoPath | Should -Be $script:worktree
    }
    It 'must-read: each checkout''s record under its own records folder, named for the repo and machine' {
        $null = Get-GateLandingProof -Repo $script:repo -RepoPath $script:main -Head $script:head -Machine $script:machine
        Should -Invoke Read-GateRecordAt -ParameterFilter { $Path -eq (Join-Path $script:worktree ($script:gateRecordLeaf -f $script:repo, $script:machine)) }
    }
    It 'must-carry: the proving gate''s volatile steps, so a reader can judge their age' {
        (Get-GateLandingProof -Repo $script:repo -RepoPath $script:main -Head $script:head -Machine $script:machine).volatile | Should -Be $script:volatile
    }
    It 'must-skip: a checkout whose tree id cannot be taken' {
        Mock Get-GateTreeId { throw [InvalidOperationException]::new() }
        Get-GateLandingProof -Repo $script:repo -RepoPath $script:main -Head $script:head -Machine $script:machine | Should -BeNullOrEmpty
    }
    It 'control: nothing proved when no checkout passed on the landed tree' {
        Mock Get-GateTreeId { Get-Word }
        Get-GateLandingProof -Repo $script:repo -RepoPath $script:main -Head $script:head -Machine $script:machine | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateLandingRefusal' {
    BeforeEach {
        Initialize-LandingFixture
        $script:manifest = @{ Repo = $script:repo }
    }
    It 'control: a checkout at origin''s head with a manifest is recorded' {
        Get-GateLandingRefusal -RepoPath $script:checkout -Head $script:head -OriginHead $script:head -Manifest $script:manifest -Machine $script:machine | Should -BeNullOrEmpty
    }
    It 'must-refuse: a checkout not at origin''s head' {
        Get-GateLandingRefusal -RepoPath $script:checkout -Head $script:head -OriginHead (Get-Head) -Manifest $script:manifest -Machine $script:machine | Should -Be ($script:gateLandingNotAtOrigin -f $script:checkout)
    }
    It 'must-refuse: a checkout whose head cannot be read' {
        Get-GateLandingRefusal -RepoPath $script:checkout -Head $null -OriginHead $null -Manifest $script:manifest -Machine $script:machine | Should -Be ($script:gateLandingNotAtOrigin -f $script:checkout)
    }
    It 'must-refuse: a checkout with no manifest naming its repo' {
        Get-GateLandingRefusal -RepoPath $script:checkout -Head $script:head -OriginHead $script:head -Manifest $null -Machine $script:machine | Should -Be ($script:gateLandingNoManifest -f $script:checkout, $script:gateManifestFile)
    }
    It 'must-refuse: no machine name' {
        Get-GateLandingRefusal -RepoPath $script:checkout -Head $script:head -OriginHead $script:head -Manifest $script:manifest -Machine $null | Should -Be $script:gateLandingNoMachine
    }
}

Describe 'Invoke-GateLanding' {
    BeforeAll {
        Mock Get-GateMachineName { $script:machine }
        Mock Read-GateManifest { @{ Repo = $script:repo } }
        Mock Get-GateGitValue { $script:head } -ParameterFilter { "$Arguments" -eq "$script:gitHeadArguments" }
        Mock Get-GateGitValue { $script:originHead } -ParameterFilter { "$Arguments" -eq "$script:gitOriginHeadArguments" }
        Mock Get-GateRecordsDirectory { $script:records }
        Mock Get-GateLandingProof { $script:proof }
        Mock Get-GateUncommittedList { , @() }
        Mock Read-GateRecordAt { $null }
        Mock Get-GateOwner { $script:owner }
        Mock Write-GateLandingRecord { $script:landings.Add($Path) }
    }
    BeforeEach {
        Initialize-LandingFixture
        $script:records = Get-Folder
        $script:originHead = $script:head
        $script:landings = [Collections.Generic.List[string]]::new()
    }
    It 'must-write: the landing over the main checkout''s own record, named for the manifest''s repo and this machine' {
        $null = Invoke-GateLanding -RepoPath $script:checkout -Now $script:landedAt
        $script:landings | Should -Be (Join-Path $script:records ($script:gateRecordLeaf -f $script:repo, $script:machine))
        Should -Invoke Get-GateRecordsDirectory -ParameterFilter { $Checkout -eq $script:checkout }
    }
    It 'must-record: the head, the proof and the owner it was handed' {
        $record = (Invoke-GateLanding -RepoPath $script:checkout -Now $script:landedAt).Record
        $record.head | Should -Be $script:head
        $record.gatedGreen | Should -Be $script:proof
        $record.session | Should -Be $script:owner
    }
    It 'must-record: the uncommitted paths as unknown, never as clean, when the status cannot be read' {
        Mock Get-GateUncommittedList { $null }
        $record = (Invoke-GateLanding -RepoPath $script:checkout -Now $script:landedAt).Record
        $null -eq $record.uncommitted | Should -BeTrue
    }
    It 'must-refuse: writes nothing for a checkout not at origin''s head' {
        $script:originHead = Get-Head
        (Invoke-GateLanding -RepoPath $script:checkout -Now $script:landedAt).Refusal | Should -Be ($script:gateLandingNotAtOrigin -f $script:checkout)
        Should -Not -Invoke Write-GateLandingRecord
    }
}

Describe 'Write-GateLandingRecord' {
    BeforeAll {
        Mock New-GateDirectory { $script:made.Add($Path) }
        Mock Write-GateStagedFile { $script:staged.Add("$Path $Text") }
    }
    BeforeEach {
        $script:path = Join-Path (Get-Folder) (Get-Word)
        $script:json = Get-Word
        $script:made = [Collections.Generic.List[string]]::new()
        $script:staged = [Collections.Generic.List[string]]::new()
    }
    It 'must-write: the record through a staged file, in a folder made for it' {
        Write-GateLandingRecord -Path $script:path -Json $script:json
        $script:made | Should -Be (Split-Path -Parent $script:path)
        $script:staged | Should -Be "$($script:path) $($script:json)"
    }
}
