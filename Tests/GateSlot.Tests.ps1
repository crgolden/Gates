#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    $script:variables = @{}
    $script:userVariables = @{}
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { if ($Scope -eq [EnvironmentVariableTarget]::User) { $script:userVariables[$Name] } }
    Mock Set-GateVariable { $script:variables[$Name] = $Value }
    $script:files = @{}
    $script:locks = @{}
    Mock Test-GatePath { $script:files.ContainsKey($Path) }
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Write-GateFileText { $script:files[$Path] = $Text }
    Mock Write-GateFileInPlace { $script:files[$Path] = $(if ($Bytes.Length) { [Text.Encoding]::UTF8.GetString($Bytes) } else { $null }) }
    Mock New-GateDirectory { }
    Mock Get-GateChildName { throw [InvalidOperationException]::new() }
    $script:streamPaths = @{}
    function Use-FakeLock($Stream) {
        $path = $script:streamPaths[$Stream]
        $held = $script:locks[$path]
        if ($held -and $held.CanRead) { throw [IO.IOException]::new($path, $script:errorLockViolation) }
        $script:locks[$path] = $Stream
    }
    Mock Open-GateLockFile {
        $script:lastOpened = [IO.MemoryStream]::new()
        $script:streamPaths[$script:lastOpened] = $Path
        $script:lastOpened
    }
    Mock Lock-GateFile { Use-FakeLock -Stream $Stream }
    Mock Wait-GateFileLock { Use-FakeLock -Stream $Stream }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    $script:now = [DateTimeOffset]::UtcNow
    $script:ownStart = Get-GateProcessStart -ProcessId $PID
    $script:expirySeconds = Get-GeneratedNumber
    $script:expiry = [TimeSpan]::FromSeconds($script:expirySeconds)
    function ConvertTo-Entry([string]$Id, [string]$HeadSince) {
        [pscustomobject]@{ sessionId = $Id; repo = Get-Name; joinedAt = Get-Word; pid = $PID; processStartedAt = $script:ownStart; headSince = $HeadSince }
    }
    function Get-Ago([int]$Seconds) { $script:now.AddSeconds(-$Seconds).ToString($script:gateMomentFormat) }
    function Get-Moment { $script:now.ToString($script:gateMomentFormat) }
}

Describe 'Get-GateOwner' {
    BeforeEach { $script:ownerVariable = Get-Name }
    It 'must-read: the owner is the value of the variable GATE_OWNER_VARIABLE names' {
        $owner = Get-Word
        $script:variables = @{ $script:gateOwnerVariable = $script:ownerVariable; $script:ownerVariable = $owner }
        Get-GateOwner | Should -BeExactly $owner
    }
    It 'control: with GATE_OWNER_VARIABLE unset there is no owner, whatever else is set' {
        $script:variables = @{ $script:ownerVariable = Get-Word }
        Get-GateOwner | Should -BeNullOrEmpty
    }
    It 'control: a named variable that is unset gives no owner' {
        $script:variables = @{ $script:gateOwnerVariable = $script:ownerVariable }
        Get-GateOwner | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateCheckoutKey' {
    It 'must-match: a checkout is keyed by its lowercased path, every other character a hyphen' {
        Mock ConvertTo-GateLongPath { $Path }
        $first, $second = (Get-Word), (Get-Word)
        $separator = [IO.Path]::DirectorySeparatorChar
        Get-GateCheckoutKey -Checkout "$($first.ToUpperInvariant())$separator$second$separator" | Should -BeExactly "$first-$second"
    }
}

Describe 'Get-GateRecordsDirectory' {
    BeforeEach { $script:variables = @{ $script:gateStateVariable = Get-Folder } }
    It 'must-name: a checkout''s records sit in its own folder under the state root''s records' {
        $checkout = Get-Folder
        $records = Join-Path $script:variables[$script:gateStateVariable] $script:gateRecordsFolder
        Get-GateRecordsDirectory -Checkout $checkout | Should -Be (Join-Path $records (Get-GateCheckoutKey -Checkout $checkout))
    }
}

Describe 'Complete-GateHandover' {
    BeforeEach {
        $script:written = $null
        Mock Set-GateHandover { $script:written = $Record }
        $script:head = Get-Word
        $script:handover = [pscustomobject]@{ from = Get-Word; to = $script:head; since = Get-Word; delivered = $false }
    }
    It 'must-settle: the head that takes the slot marks its own undelivered handover delivered' {
        Complete-GateHandover -SessionId $script:head -Handover $script:handover
        $script:written.delivered | Should -BeTrue
    }
    It 'control: a session taking the slot leaves a handover owed to another session untouched' {
        Complete-GateHandover -SessionId (Get-Word) -Handover $script:handover
        $script:written | Should -BeNullOrEmpty
    }
}

Describe 'Resolve-GateQueueHead' {
    BeforeEach { $script:first, $script:second, $script:third = (Get-Word), (Get-Word), (Get-Word) }
    It 'must-keep: a head keeps its process while it is first, so its liveness is still read' {
        $resolved = @(Resolve-GateQueueHead -Queue @(ConvertTo-Entry $script:first (Get-Ago 0)) -Now $script:now -Expiry $script:expiry)
        $resolved[0].pid | Should -Be $PID
        $resolved[0].processStartedAt | Should -BeExactly $script:ownStart
    }
    It 'must-stamp: a head that has no headSince with now, leaving the rest unstamped' {
        $resolved = @(Resolve-GateQueueHead -Queue @((ConvertTo-Entry $script:first $null), (ConvertTo-Entry $script:second $null)) -Now $script:now -Expiry $script:expiry)
        $resolved.sessionId | Should -Be @($script:first, $script:second)
        $resolved[0].headSince | Should -Be (Get-Moment)
        $resolved[1].headSince | Should -BeNullOrEmpty
    }
    It 'control: a head first for exactly the expiry is kept' {
        $resolved = @(Resolve-GateQueueHead -Queue @((ConvertTo-Entry $script:first (Get-Ago $script:expirySeconds)), (ConvertTo-Entry $script:second $null)) -Now $script:now -Expiry $script:expiry)
        $resolved.sessionId | Should -Be @($script:first, $script:second)
    }
    It 'must-drop: a head past the expiry, stamping the next one' {
        $resolved = @(Resolve-GateQueueHead -Queue @((ConvertTo-Entry $script:first (Get-Ago ($script:expirySeconds + 1))), (ConvertTo-Entry $script:second $null)) -Now $script:now -Expiry $script:expiry)
        $resolved.sessionId | Should -Be @($script:second)
        $resolved[0].headSince | Should -Be (Get-Moment)
    }
    It 'must-drop: every expired head in turn' {
        $queue = @((ConvertTo-Entry $script:first (Get-Ago ($script:expirySeconds + $script:expirySeconds))), (ConvertTo-Entry $script:second (Get-Ago ($script:expirySeconds + 1))), (ConvertTo-Entry $script:third (Get-Ago 0)))
        @(Resolve-GateQueueHead -Queue $queue -Now $script:now -Expiry $script:expiry).sessionId | Should -Be @($script:third)
    }
    It 'must-stamp: an unparseable headSince reads as none, so the head is stamped rather than dropped' {
        $resolved = @(Resolve-GateQueueHead -Queue @(ConvertTo-Entry $script:first (Get-Word)) -Now $script:now -Expiry $script:expiry)
        $resolved[0].sessionId | Should -Be $script:first
        $resolved[0].headSince | Should -Be (Get-Moment)
    }
    It 'control: an empty queue comes back empty' {
        @(Resolve-GateQueueHead -Queue @() -Now $script:now -Expiry $script:expiry).Count | Should -Be 0
    }
}

Describe 'Get-GateQueueRefusal' {
    BeforeEach {
        Mock Set-GateQueue { }
        $script:me, $script:other = (Get-Word), (Get-Word)
    }
    It 'control: the head takes the slot' {
        Mock Get-GateQueue { @((ConvertTo-Entry $script:me (Get-Ago 0)), (ConvertTo-Entry $script:other $null)) }
        Get-GateQueueRefusal -SessionId $script:me -Now $script:now -Expiry $script:expiry | Should -BeNullOrEmpty
    }
    It 'must-refuse: a session behind a live head that was woken but has not taken the slot, naming the head' {
        $script:head = ConvertTo-Entry $script:other (Get-Ago 0)
        Mock Get-GateQueue { @($script:head, (ConvertTo-Entry $script:me $null)) }
        Get-GateQueueRefusal -SessionId $script:me -Now $script:now -Expiry $script:expiry | Should -Be ($script:queueBehindRefusal -f $script:head.sessionId, $script:head.joinedAt, $script:head.headSince)
        Should -Invoke Set-GateQueue -Times 0
    }
    It 'must-refuse: a session that never joined, while another is queued' {
        $script:head = ConvertTo-Entry $script:other (Get-Ago 0)
        Mock Get-GateQueue { @($script:head) }
        Get-GateQueueRefusal -SessionId $script:me -Now $script:now -Expiry $script:expiry | Should -Be ($script:queueBehindRefusal -f $script:head.sessionId, $script:head.joinedAt, $script:head.headSince)
    }
    It 'must-drop: a head that never took the slot, so the next session takes it, and the queue is saved' {
        Mock Get-GateQueue { @((ConvertTo-Entry $script:other (Get-Ago ($script:expirySeconds + 1))), (ConvertTo-Entry $script:me $null)) }
        Get-GateQueueRefusal -SessionId $script:me -Now $script:now -Expiry $script:expiry | Should -BeNullOrEmpty
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { "$(@($Entries).sessionId)" -eq $script:me }
    }
    It 'must-save: a head seen first with the slot free is stamped' {
        Mock Get-GateQueue { @((ConvertTo-Entry $script:me $null), (ConvertTo-Entry $script:other $null)) }
        Get-GateQueueRefusal -SessionId $script:me -Now $script:now -Expiry $script:expiry | Should -BeNullOrEmpty
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { $Entries[0].headSince -eq (Get-Moment) }
    }
    It 'control: a gate with no session id is never held' {
        Mock Get-GateQueue { @(ConvertTo-Entry $script:other (Get-Ago 0)) }
        Get-GateQueueRefusal -SessionId $null -Now $script:now -Expiry $script:expiry | Should -BeNullOrEmpty
        Should -Invoke Get-GateQueue -Times 0
    }
    It 'control: anyone takes the slot when the queue is empty' {
        Mock Get-GateQueue { @() }
        Get-GateQueueRefusal -SessionId $script:me -Now $script:now -Expiry $script:expiry | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateQueueJoinRefusal' {
    BeforeEach { $script:me = Get-Word }
    It 'must-refuse: a join while the slot is free and nobody is queued, telling the session to launch' {
        Get-GateQueueJoinRefusal -Holder $null -Queue @() -SessionId $script:me | Should -Be ($script:queueJoinRefusal -f $script:queueNobodyFirst)
    }
    It 'must-refuse: a join while the slot is free and this session is already first, telling it to launch' {
        Get-GateQueueJoinRefusal -Holder $null -Queue @((ConvertTo-Entry $script:me $null), (ConvertTo-Entry (Get-Word) $null)) -SessionId $script:me.ToUpperInvariant() |
            Should -Be ($script:queueJoinRefusal -f $script:queueOwnerFirst)
    }
    It 'control: a join while a gate holds the slot is allowed' {
        Get-GateQueueJoinRefusal -Holder ([pscustomobject]@{ owner = Get-Word; pid = $PID }) -Queue @() -SessionId $script:me | Should -BeNullOrEmpty
    }
    It 'control: a join behind a queued session while the slot is free is allowed, since that session''s turn comes first' {
        Get-GateQueueJoinRefusal -Holder $null -Queue @(ConvertTo-Entry (Get-Word) $null) -SessionId $script:me | Should -BeNullOrEmpty
    }
}

Describe 'Join-GateQueue and Remove-FromGateQueue' {
    BeforeEach {
        Mock Set-GateQueue { }
        $script:first, $script:second, $script:third = (Get-Word), (Get-Word), (Get-Word)
        $script:queued = @((ConvertTo-Entry $script:first $null), (ConvertTo-Entry $script:second $null))
        Mock Get-GateQueue { $script:queued }
    }
    It 'must-append: a new session goes at the back and is told its place' {
        Join-GateQueue -SessionId $script:third -Repo (Get-Name) -ProcessId $PID | Should -Be ($script:queued.Count + 1)
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { "$(@($Entries).sessionId)" -eq "$(@($script:first, $script:second, $script:third))" }
    }
    It 'must-record: a new entry carries the owner process and the time that process started' {
        $script:queued = @()
        Join-GateQueue -SessionId $script:third -Repo (Get-Name) -ProcessId $PID | Should -Be 1
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { $Entries[0].pid -eq $PID -and $Entries[0].processStartedAt -eq $script:ownStart }
    }
    It 'must-refuse: a join naming no owner process' {
        { Join-GateQueue -SessionId $script:third -Repo (Get-Name) } |
            Should -Throw -ExpectedMessage ([WildcardPattern]::Escape(($script:queueNoProcess -f $script:gateOwnerProcessVariable, $null)))
        Should -Invoke Set-GateQueue -Times 0
    }
    It 'must-refuse: a join naming a process that is not running' {
        { Join-GateQueue -SessionId $script:third -Repo (Get-Name) -ProcessId ([int]::MaxValue) } |
            Should -Throw -ExpectedMessage ([WildcardPattern]::Escape(($script:queueNoProcess -f $script:gateOwnerProcessVariable, [int]::MaxValue)))
        Should -Invoke Set-GateQueue -Times 0
    }
    It 'control: a queued session keeps its place, whatever its case' {
        Join-GateQueue -SessionId $script:first.ToUpperInvariant() -Repo (Get-Name) -ProcessId $PID | Should -Be 1
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { @($Entries).Count -eq $script:queued.Count }
    }
    It 'must-refuse: an entry with no session id' {
        { Join-GateQueue -SessionId $null -Repo (Get-Name) -ProcessId $PID } |
            Should -Throw -ExpectedMessage ([WildcardPattern]::Escape(($script:queueNoOwner -f $script:gateOwnerVariable)))
    }
    It 'must-remove: a leaving session, keeping the rest in order' {
        $script:queuePath = Get-Folder
        Mock Get-GateQueuePath { $script:queuePath }
        Mock Test-GateFile { $true }
        $script:queued = @((ConvertTo-Entry $script:first $null), (ConvertTo-Entry $script:second $null), (ConvertTo-Entry $script:third $null))
        Remove-FromGateQueue -SessionId $script:second.ToUpperInvariant()
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { "$(@($Entries).sessionId)" -eq "$(@($script:first, $script:third))" }
    }
}

Describe 'Write-GateQueueNext' {
    BeforeEach {
        Mock Set-GateQueue { }
        Mock Set-GateHandover { }
        Mock Publish-GateLine { }
        $script:handoverPath = Get-Folder
        Mock Get-GateHandoverPath { $script:handoverPath }
        $script:head, $script:from = (Get-Word), (Get-Word)
    }
    It 'must-name: the head, restarting its time as head' {
        Mock Get-GateQueue { @((ConvertTo-Entry $script:head (Get-Ago ($script:expirySeconds + $script:expirySeconds))), (ConvertTo-Entry (Get-Word) $null)) }
        Write-GateQueueNext -Now $script:now -From $script:from
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq ($script:queueNextLine -f $script:head, $script:handoverPath) }
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { $Entries[0].headSince -eq (Get-Moment) }
    }
    It 'must-record: the handover to the head is written owed, from the releasing owner' {
        Mock Get-GateQueue { @(ConvertTo-Entry $script:head $null) }
        Write-GateQueueNext -Now $script:now -From $script:from
        Should -Invoke Set-GateHandover -Times 1 -Exactly -ParameterFilter {
            $Record.to -eq $script:head -and $Record.from -eq $script:from -and -not $Record.delivered -and $Record.since -eq (Get-Moment)
        }
    }
    It 'must-keep: the handed head keeps its process, so its liveness is still read' {
        Mock Get-GateQueue { @(ConvertTo-Entry $script:head $null) }
        Write-GateQueueNext -Now $script:now -From $script:from
        Should -Invoke Set-GateQueue -Times 1 -Exactly -ParameterFilter { $Entries[0].pid -eq $PID -and $Entries[0].processStartedAt -eq $script:ownStart }
    }
    It 'control: with nobody queued no handover is recorded' {
        Mock Get-GateQueue { @() }
        Write-GateQueueNext -Now $script:now -From $script:from
        Should -Invoke Set-GateHandover -Times 0
        Should -Invoke Publish-GateLine -Times 0
        Should -Invoke Set-GateQueue -Times 0
    }
}

Describe 'Exit-GateSlot hands the slot over' {
    BeforeEach {
        Mock Write-GateQueueNext { }
        Mock Get-GateSlotHolder { $null }
        $script:slotDirectory = Get-Folder
        Mock Get-GateSlotDirectory { $script:slotDirectory }
    }
    It 'must-hand-over: releasing the gate slot hands it to the queue' {
        Exit-GateSlot -Slot ([pscustomobject]@{ Name = $script:gateSlotName; token = Get-Word; Stream = [IO.MemoryStream]::new() })
        Should -Invoke Write-GateQueueNext -Times 1 -Exactly
    }
    It 'control: releasing a session''s probe lock hands nothing over' {
        $lock = Enter-GateSlot -Owner (Get-Word) -Name (Get-SessionProbeLockName -SessionId (Get-Word))
        Exit-GateSlot -Slot $lock
        Should -Invoke Write-GateQueueNext -Times 0
    }
}

Describe 'Get-GateQueue' {
    BeforeEach {
        $script:queueFile = Get-Folder
        Mock Get-GateQueuePath { $script:queueFile }
    }
    It 'must-drop: a session no longer alive, so one that ended never holds the line' {
        $dead, $live = (Get-Word), (Get-Word)
        $script:files[$script:queueFile] = ConvertTo-FixtureJson -InputObject @((ConvertTo-Entry $dead $null), (ConvertTo-Entry $live $null))
        @(Get-GateQueue -IsLive { param($entry) $entry.sessionId -eq $live }).sessionId | Should -Be @($live)
    }
    It 'control: a missing queue reads as empty, never asking who is alive' {
        @(Get-GateQueue -IsLive { throw [InvalidOperationException]::new() }).Count | Should -Be 0
    }
}

Describe 'Test-GateQueueEntryLive' {
    BeforeEach { $script:entry = ConvertTo-Entry (Get-Word) $null }
    It 'must-keep: an entry whose process runs and started when the entry says' {
        Test-GateQueueEntryLive -Entry $script:entry | Should -BeTrue
    }
    It 'must-drop: an entry whose pid now names a process started at another time' {
        $script:entry.processStartedAt = [DateTimeOffset]::MinValue.ToString($script:gateMomentFormat)
        Test-GateQueueEntryLive -Entry $script:entry | Should -BeFalse
    }
    It 'must-keep: an entry naming no process is judged by its session alone, so a writer that records none never loses its place' {
        $script:entry.pid = $null
        $script:entry.processStartedAt = $null
        Test-GateQueueEntryLive -Entry $script:entry | Should -BeTrue
    }
    It 'must-drop: an entry naming no session' {
        $script:entry.sessionId = $null
        Test-GateQueueEntryLive -Entry $script:entry | Should -BeFalse
    }
}

Describe 'Get-GateSlotDirectory' {
    BeforeEach {
        $script:localAppData = Get-Folder
        $script:variables = @{ $script:localAppDataVariable = $script:localAppData }
        $script:userVariables = @{}
    }
    It 'must-derive: the account''s own LOCALAPPDATA temp folder when no state root is named' {
        Get-GateSlotDirectory | Should -Be (Join-Path (Join-Path $script:localAppData $script:accountTempFolder) $script:gateStateFolder)
    }
    It 'must-read: GATE_STATE_ROOT from the User environment when the process does not set it' {
        $script:userVariables[$script:gateStateVariable] = Get-Folder
        Get-GateSlotDirectory | Should -Be $script:userVariables[$script:gateStateVariable]
    }
    It 'control: the process value of GATE_STATE_ROOT outranks the User value' {
        $script:variables[$script:gateStateVariable] = Get-Folder
        $script:userVariables[$script:gateStateVariable] = Get-Folder
        Get-GateSlotDirectory | Should -Be $script:variables[$script:gateStateVariable]
    }
}

Describe 'Taking the slot' {
    BeforeEach {
        $script:slotDirectory = Get-Folder
        Mock Get-GateSlotDirectory { $script:slotDirectory }
        Mock Get-GateQueueRefusal { $null }
        Mock Remove-FromGateQueue { }
        Mock Write-GateQueueNext { }
        $script:variables = @{}
        $script:owner, $script:repo = (Get-Word), (Get-Name)
        $script:resolved = $null
    }
    AfterEach { Exit-GateSlot -Slot $script:resolved.Slot }
    It 'must-name: its holder while held, and is free again once released' {
        $first = Enter-GateSlot -Owner $script:owner
        (Get-GateSlotHolder).owner | Should -Be $script:owner
        Exit-GateSlot -Slot $first
        Get-GateSlotHolder | Should -BeNullOrEmpty
        $second = Enter-GateSlot -Owner $script:repo
        (Get-GateSlotHolder).owner | Should -Be $script:repo
        Exit-GateSlot -Slot $second
    }
    It 'must-release: under ErrorActionPreference Stop' {
        $ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
        $held = Enter-GateSlot -Owner $script:owner
        { Exit-GateSlot -Slot $held } | Should -Not -Throw
        Get-GateSlotHolder | Should -BeNullOrEmpty
    }
    It 'must-name: a gate takes the free slot as its repo, its account and its owner' {
        $account, $owner, $ownerVariable = (Get-Word), (Get-Word), (Get-Name)
        $script:variables = @{ $script:accountVariable = $account; $script:gateOwnerVariable = $ownerVariable; $ownerVariable = $owner }
        $script:resolved = Resolve-GateSlotForGate -Repo $script:repo
        (Get-GateSlotHolder).owner | Should -Be ($script:gateSlotOwnerFormat -f $script:repo, $account, $owner)
    }
    It 'must-take: without waiting, so a gate never blocks on a held slot' {
        $script:resolved = Resolve-GateSlotForGate -Repo $script:repo
        Should -Invoke Lock-GateFile -Times 1 -Exactly
        Should -Invoke Wait-GateFileLock -Times 0
    }
    It 'must-take: over from a holder record whose process is gone' {
        $gone = [DateTimeOffset]::MinValue.ToString($script:gateMomentFormat)
        $script:files[(Join-Path $script:slotDirectory ($script:gateSlotName + $script:slotRecordSuffix))] = ConvertTo-FixtureJson @{ owner = Get-Word; token = Get-Word; pid = $PID; processStartedAt = $gone; acquiredAt = $gone }
        Get-GateSlotHolder | Should -BeNullOrEmpty
        $script:resolved = Resolve-GateSlotForGate -Repo $script:repo
        (Get-GateSlotHolder).owner | Should -Be ($script:gateSlotOwnerFormat -f $script:repo, $null, $null)
    }
    It 'must-refuse: a gate when the lock cannot be opened, naming the folder' {
        $script:failure = [UnauthorizedAccessException]::new((Get-Word))
        Mock Open-GateLockFile { throw $script:failure }
        (Resolve-GateSlotForGate -Repo $script:repo).Refusal | Should -Be ($script:slotUnopenable -f $script:slotDirectory, $script:failure.Message)
    }
    It 'must-refuse: a gate while a holder opened the lock with no sharing, as held' {
        Mock Open-GateLockFile { throw [IO.IOException]::new($Path, $script:errorSharingViolation) }
        (Resolve-GateSlotForGate -Repo $script:repo).Refusal | Should -Be ($script:gateSlotHeldRefusal -f $script:noHolderRecord)
    }
    It 'must-refuse: a free slot to a session behind the queue''s head, with the queue''s reason' {
        $script:reason = Get-Word
        Mock Get-GateQueueRefusal { $script:reason }
        $script:resolved = Resolve-GateSlotForGate -Repo $script:repo
        $script:resolved.Slot | Should -BeNullOrEmpty
        $script:resolved.Refusal | Should -Be ($script:queueAheadRefusal -f $script:reason)
        Should -Invoke Open-GateLockFile -Times 0
    }
    It 'control: the queue''s head takes a free slot and leaves the queue' {
        $script:resolved = Resolve-GateSlotForGate -Repo $script:repo
        $script:resolved.Slot | Should -Not -BeNullOrEmpty
        Should -Invoke Remove-FromGateQueue -Times 1 -Exactly
    }
    Context 'while one holds the slot' {
        BeforeEach { $script:held = Enter-GateSlot -Owner $script:owner }
        AfterEach { Exit-GateSlot -Slot $script:held }
        It 'must-refuse: a second holder' {
            Enter-GateSlot -Owner (Get-Word) | Should -BeNullOrEmpty
        }
        It 'must-close: the lock file a refused take opened' {
            $null = Enter-GateSlot -Owner (Get-Word)
            $script:lastOpened.CanRead | Should -BeFalse
        }
        It 'must-refuse: a gate, naming the holder' {
            $script:resolved = Resolve-GateSlotForGate -Repo $script:repo
            $script:resolved.Slot | Should -BeNullOrEmpty
            $script:resolved.Refusal | Should -Be ($script:gateSlotHeldRefusal -f ($script:gateSlotHolderFormat -f $script:owner, $PID, $script:held.acquiredAt))
        }
        It 'must-run: the launching process''s own child gate under its token' {
            $script:variables[$script:gateSlotTokenVariable] = $script:held.token
            $script:resolved = Resolve-GateSlotForGate -Repo $script:repo
            $script:resolved.Refusal | Should -BeNullOrEmpty
            $script:resolved.Note | Should -Be ($script:launchingHolderNote -f $script:owner)
        }
        It 'must-refuse: a gate carrying another token' {
            $script:variables[$script:gateSlotTokenVariable] = Get-Word
            (Resolve-GateSlotForGate -Repo $script:repo).Refusal | Should -Be ($script:gateSlotHeldRefusal -f ($script:gateSlotHolderFormat -f $script:owner, $PID, $script:held.acquiredAt))
        }
    }
}

Describe 'Invoke-SlotFreeStep' {
    BeforeEach {
        $script:slotDirectory = Get-Folder
        Mock Get-GateSlotDirectory { $script:slotDirectory }
        function Save-GateRun([string]$verdict) { throw [InvalidOperationException]::new() }
        Mock Save-GateRun { }
        Mock Write-GateQueueNext { }
        $script:gateSlotReleased = $false
        $script:owner = Get-Word
        $script:gateSlot = Enter-GateSlot -Owner $script:owner
    }
    AfterEach {
        Exit-GateSlot -Slot $script:gateSlot
        $script:gateSlot = $null
    }
    It 'must-free: the gate slot for the step, holding the mutation slot, and takes the gate slot back' {
        $script:seen = $null
        Invoke-SlotFreeStep -Step {
            $script:seen = [pscustomobject]@{
                Gate     = Get-GateSlotHolder
                Mutation = Get-GateSlotHolder -Name $script:mutationSlotName
                Released = $script:gateSlotReleased
            }
        }
        $script:seen.Gate | Should -BeNullOrEmpty
        $script:seen.Mutation.owner | Should -Be ($script:mutationOwnerFormat -f $script:owner)
        $script:seen.Released | Should -BeTrue
        (Get-GateSlotHolder).owner | Should -Be $script:owner
        Get-GateSlotHolder -Name $script:mutationSlotName | Should -BeNullOrEmpty
        $script:gateSlotReleased | Should -BeFalse
        Should -Invoke Write-GateQueueNext -Times 1 -Exactly
    }
    It 'must-take: the gate slot back when the step throws' {
        { Invoke-SlotFreeStep -Step { throw [OperationCanceledException]::new() } } | Should -Throw -ExceptionType ([OperationCanceledException])
        (Get-GateSlotHolder).owner | Should -Be $script:owner
        Get-GateSlotHolder -Name $script:mutationSlotName | Should -BeNullOrEmpty
    }
    It 'must-wait: for the mutation slot and for the gate slot''s return with a blocking take each' {
        Invoke-SlotFreeStep -Step { }
        Should -Invoke Wait-GateFileLock -Times @($script:mutationSlotName, $script:gateSlotName).Count -Exactly
    }
    It 'must-refuse: to run the step while a holder that cannot be waited on holds the mutation slot, naming it' {
        Mock Open-GateLockFile { throw [IO.IOException]::new($Path, $script:errorSharingViolation) } -ParameterFilter { $Path -eq (Join-Path $script:slotDirectory ($script:mutationSlotName + $script:slotLockSuffix)) }
        $script:ran = $false
        { Invoke-SlotFreeStep -Step { $script:ran = $true } } | Should -Throw -ExpectedMessage ([WildcardPattern]::Escape(($script:slotUnwaitable -f $script:mutationSlotName, $script:noHolderRecord)))
        $script:ran | Should -BeFalse
        (Get-GateSlotHolder).owner | Should -Be $script:owner
    }
}

Describe 'Enter-SessionProbeLock' {
    BeforeEach {
        $script:variables = @{}
        $script:session = Get-Word
        $script:lock = [pscustomobject]@{ token = Get-Word }
        Mock Publish-GateLine { }
    }
    It 'must-wait: for an earlier probe of the same session with one blocking take, then holds the lock named for the session' {
        Mock Get-GateSlotHolder { [pscustomobject]@{ owner = Get-Word } }
        Mock Enter-GateSlot { $script:lock }
        Enter-SessionProbeLock $script:session | Should -Be $script:lock
        Should -Invoke Enter-GateSlot -Times 1 -Exactly -ParameterFilter { $Name -eq ($script:probeLockPrefix + $script:session) -and $Wait }
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq $script:probeWaitLine }
        $script:variables[$script:probeLockHeldVariable] | Should -Be $script:probeLockHeldValue
    }
    It 'must-refuse: a probe lock a holder that cannot be waited on holds, naming it' {
        Mock Get-GateSlotHolder { $null }
        Mock Enter-GateSlot { $null }
        { Enter-SessionProbeLock $script:session } | Should -Throw -ExpectedMessage ([WildcardPattern]::Escape(($script:slotUnwaitable -f ($script:probeLockPrefix + $script:session), $script:noHolderRecord)))
    }
    It 'control: a free lock is taken at once, saying nothing' {
        Mock Get-GateSlotHolder { $null }
        Mock Enter-GateSlot { $script:lock }
        Enter-SessionProbeLock $script:session | Should -Be $script:lock
        Should -Invoke Publish-GateLine -Times 0
    }
    It 'control: no lock is taken outside a session' {
        Mock Enter-GateSlot { $script:lock }
        Enter-SessionProbeLock $null | Should -BeNullOrEmpty
        Should -Invoke Enter-GateSlot -Times 0
    }
    It 'control: no lock is taken inside a probe that already holds it, so its own tests never wait on it' {
        $script:variables[$script:probeLockHeldVariable] = $script:probeLockHeldValue
        Mock Enter-GateSlot { $script:lock }
        Enter-SessionProbeLock $script:session | Should -BeNullOrEmpty
        Should -Invoke Enter-GateSlot -Times 0
    }
}

Describe 'Format-GateSlotLine' {
    It 'must-name: the holder, its process and since when' {
        $holder = [pscustomobject]@{ owner = Get-Word; pid = Get-GeneratedNumber; acquiredAt = Get-Moment }
        Format-GateSlotLine -Holder $holder | Should -BeExactly ($script:slotHeldLine -f $holder.owner, $holder.pid, $holder.acquiredAt)
    }
    It 'control: free when nothing holds the slot' {
        Format-GateSlotLine -Holder $null | Should -BeExactly $script:slotFreeLine
    }
}

Describe 'Format-GateQueue' {
    It 'must-number: each entry in queue order' {
        $entries = @((ConvertTo-Entry (Get-Word) $null), (ConvertTo-Entry (Get-Word) $null))
        Format-GateQueue -Entries $entries | Should -BeExactly @(
            ($script:queueEntryLine -f 1, $entries[0].sessionId, $entries[0].repo, $entries[0].joinedAt)
            ($script:queueEntryLine -f $entries.Count, $entries[-1].sessionId, $entries[-1].repo, $entries[-1].joinedAt)
        )
    }
    It 'control: empty when no session is queued' {
        Format-GateQueue -Entries @() | Should -BeExactly $script:queueEmptyLine
    }
}

Describe 'Get-GateQueueHeadExpiry and Set-GateQueue' {
    It 'must-read: the queue head''s expiry from the settings file' {
        $seconds = Get-GeneratedNumber
        $settings = Get-Folder
        $script:files[$settings] = ConvertTo-FixtureJson @{ queueHeadExpirySeconds = $seconds }
        Get-GateQueueHeadExpiry -Path $settings | Should -Be ([TimeSpan]::FromSeconds($seconds))
    }
    It 'must-write: the queue''s entries in order, to the account''s queue file' {
        $script:queueFolder = Get-Folder
        Mock Get-GateSlotDirectory { $script:queueFolder }
        $first, $second = (Get-Word), (Get-Word)
        Set-GateQueue -Entries @((ConvertTo-Entry $first $null), (ConvertTo-Entry $second $null))
        @($script:files[(Join-Path $script:queueFolder $script:gateQueueFile)] | ConvertFrom-Json).sessionId | Should -Be @($first, $second)
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq $script:queueFolder }
    }
}
