#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
    $script:variables = @{}
    $script:userVariables = @{}
    Mock Get-GateVariable { $script:variables[$Name] }
    Mock Get-GateScopedVariable { if ($Scope -eq 'User') { $script:userVariables[$Name] } }
    Mock Set-GateVariable { $script:variables[$Name] = $Value }
    $script:files = @{}
    $script:locks = @{}
    Mock Test-GatePath { $script:files.ContainsKey($Path) }
    Mock Test-GateFile { $script:files.ContainsKey($Path) }
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Write-GateFileText { $script:files[$Path] = $Text }
    Mock Write-GateFileInPlace { $script:files[$Path] = $(if ($Bytes.Length) { [Text.Encoding]::UTF8.GetString($Bytes) } else { $null }) }
    Mock New-GateDirectory { }
    Mock Get-GateChildName { }
    Mock Open-GateLockFile {
        $held = $script:locks[$Path]
        if ($held -and $held.CanRead) { throw [IO.IOException]::new("The process cannot access the file '$Path' because it is being used by another process.", -2147024864) }
        $script:locks[$Path] = [IO.MemoryStream]::new()
        $script:locks[$Path]
    }
    $script:now = [DateTimeOffset]::Parse('2026-10-28T12:00:00Z')
    $script:ownStart = (Get-Process -Id $PID).StartTime.ToUniversalTime().ToString('o')
    function ConvertTo-Entry {
        param([string]$Id, [string]$HeadSince)
        [pscustomobject]@{ sessionId = $Id; repo = 'Tools'; joinedAt = '2026-10-28T11:00:00Z'; pid = $PID; processStartedAt = $script:ownStart; headSince = $HeadSince }
    }
    function Get-Ago([int]$Seconds) { $script:now.AddSeconds(-$Seconds).ToString('o') }
    function Get-StateWord { [guid]::NewGuid().ToString('N').Substring(0, 8) }
}

Describe 'Get-GateOwner' {
    BeforeEach {
        $script:variables = @{}
        $script:ownerVariable = "GATE_OWNER_$(Get-StateWord)"
    }
    It 'must-read: the owner is the value of the variable GATE_OWNER_VARIABLE names' {
        $owner = Get-StateWord
        $script:variables = @{ GATE_OWNER_VARIABLE = $script:ownerVariable; $script:ownerVariable = $owner }
        Get-GateOwner | Should -BeExactly $owner
    }
    It 'control: with GATE_OWNER_VARIABLE unset there is no owner, whatever else is set' {
        $script:variables = @{ $script:ownerVariable = Get-StateWord }
        Get-GateOwner | Should -BeNullOrEmpty
    }
    It 'control: a named variable that is unset gives no owner' {
        $script:variables = @{ GATE_OWNER_VARIABLE = $script:ownerVariable }
        Get-GateOwner | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateCheckoutKey' {
    It 'must-match: a checkout is keyed by its lowercased path, every other character a hyphen' {
        Get-GateCheckoutKey -Checkout 'D:\Source-Trees\workspace\Widgets' | Should -Be 'd--source-trees-workspace-widgets'
    }
}

Describe 'Get-GateRecordsDirectory' {
    BeforeEach { $script:variables = @{ GATE_STATE_ROOT = Join-Path $TestDrive (Get-StateWord) } }
    It 'must-name: a checkout''s records sit in its own folder under the state root''s records' {
        $checkout = Join-Path $TestDrive (Get-StateWord)
        Get-GateRecordsDirectory -Checkout $checkout | Should -Be (Join-Path $script:variables['GATE_STATE_ROOT'] "records\$(Get-GateCheckoutKey -Checkout $checkout)")
    }
}

Describe 'Complete-GateHandover' {
    BeforeEach { Mock Set-GateHandover { $script:written = $Record } }
    It 'must-settle: the head that takes the slot marks its own undelivered handover delivered' {
        $script:written = $null
        Complete-GateHandover -SessionId 'head' -Handover ([pscustomobject]@{ from = 'a'; to = 'head'; since = 's'; delivered = $false })
        $script:written.delivered | Should -BeTrue
    }
    It 'control: a session taking the slot leaves a handover owed to another session untouched' {
        $script:written = $null
        Complete-GateHandover -SessionId 'other' -Handover ([pscustomobject]@{ from = 'a'; to = 'head'; since = 's'; delivered = $false })
        $script:written | Should -BeNullOrEmpty
    }
}

Describe 'Resolve-GateQueueHead' {
    It 'must-keep: a head keeps its process while it is first, so its liveness is still read' {
        $resolved = @(Resolve-GateQueueHead -Queue @(ConvertTo-Entry 'a' (Get-Ago 10)) -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)))
        $resolved[0].pid | Should -Be $PID
        $resolved[0].processStartedAt | Should -BeExactly $script:ownStart
    }
    It 'stamps a head that has no headSince with now' {
        $resolved = @(Resolve-GateQueueHead -Queue @((ConvertTo-Entry 'a' $null), (ConvertTo-Entry 'b' $null)) -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)))
        $resolved.sessionId | Should -Be @('a', 'b')
        $resolved[0].headSince | Should -Be $script:now.ToString('o')
        $resolved[1].headSince | Should -BeNullOrEmpty
    }
    It 'keeps a head that has been first for no longer than the expiry' {
        $resolved = @(Resolve-GateQueueHead -Queue @((ConvertTo-Entry 'a' (Get-Ago 900)), (ConvertTo-Entry 'b' $null)) -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)))
        $resolved.sessionId | Should -Be @('a', 'b')
    }
    It 'drops a head past the expiry and stamps the next one' {
        $resolved = @(Resolve-GateQueueHead -Queue @((ConvertTo-Entry 'a' (Get-Ago 901)), (ConvertTo-Entry 'b' $null)) -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)))
        $resolved.sessionId | Should -Be @('b')
        $resolved[0].headSince | Should -Be $script:now.ToString('o')
    }
    It 'drops every expired head in turn' {
        $queue = @((ConvertTo-Entry 'a' (Get-Ago 5000)), (ConvertTo-Entry 'b' (Get-Ago 2000)), (ConvertTo-Entry 'c' (Get-Ago 10)))
        @(Resolve-GateQueueHead -Queue $queue -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900))).sessionId | Should -Be @('c')
    }
    It 'reads an unparseable headSince as none, so the head is stamped rather than dropped' {
        $resolved = @(Resolve-GateQueueHead -Queue @(ConvertTo-Entry 'a' 'not a time') -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)))
        $resolved[0].sessionId | Should -Be 'a'
        $resolved[0].headSince | Should -Be $script:now.ToString('o')
    }
    It 'returns an empty queue unchanged' {
        @(Resolve-GateQueueHead -Queue @() -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900))).Count | Should -Be 0
    }
}

Describe 'Get-GateQueueRefusal' {
    BeforeEach { Mock Set-GateQueue { } }
    It 'lets the head take the slot' {
        Mock Get-GateQueue { @((ConvertTo-Entry 'me' (Get-Ago 10)), (ConvertTo-Entry 'other' $null)) }
        Get-GateQueueRefusal -SessionId 'me' -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)) | Should -BeNullOrEmpty
    }
    It 'must-refuse: a session behind a live head that was woken but has not taken the slot, naming the head' {
        Mock Get-GateQueue { @((ConvertTo-Entry 'head' (Get-Ago 10)), (ConvertTo-Entry 'me' $null)) }
        Get-GateQueueRefusal -SessionId 'me' -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)) | Should -Match 'owner head is first'
        Should -Invoke Set-GateQueue -Times 0
    }
    It 'must-refuse: a session that never joined, while another is queued' {
        Mock Get-GateQueue { @(ConvertTo-Entry 'head' (Get-Ago 10)) }
        Get-GateQueueRefusal -SessionId 'me' -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)) | Should -Match 'Join-GateQueue.ps1'
    }
    It 'drops a head that never took the slot, so the next session takes it, and saves the queue' {
        Mock Get-GateQueue { @((ConvertTo-Entry 'head' (Get-Ago 901)), (ConvertTo-Entry 'me' $null)) }
        Get-GateQueueRefusal -SessionId 'me' -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)) | Should -BeNullOrEmpty
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { @($Entries).sessionId -join ',' -eq 'me' }
    }
    It 'stamps a head seen first with the slot free and saves it' {
        Mock Get-GateQueue { @((ConvertTo-Entry 'me' $null), (ConvertTo-Entry 'other' $null)) }
        Get-GateQueueRefusal -SessionId 'me' -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)) | Should -BeNullOrEmpty
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { $Entries[0].headSince -eq $script:now.ToString('o') }
    }
    It 'never holds a gate with no session id' {
        Mock Get-GateQueue { @(ConvertTo-Entry 'head' (Get-Ago 10)) }
        Get-GateQueueRefusal -SessionId '' -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)) | Should -BeNullOrEmpty
        Should -Invoke Get-GateQueue -Times 0
    }
    It 'lets anyone take a slot when the queue is empty' {
        Mock Get-GateQueue { @() }
        Get-GateQueueRefusal -SessionId 'me' -Now $script:now -Expiry ([TimeSpan]::FromSeconds(900)) | Should -BeNullOrEmpty
    }
}

Describe 'Get-GateQueueJoinRefusal' {
    It 'must-refuse: a join while the slot is free and nobody is queued, telling the session to launch' {
        Get-GateQueueJoinRefusal -Holder $null -Queue @() -SessionId 'me' | Should -BeLike '*launch your gate now*'
    }
    It 'must-refuse: a join while the slot is free and this session is already first, telling it to launch' {
        Get-GateQueueJoinRefusal -Holder $null -Queue @((ConvertTo-Entry 'me' $null), (ConvertTo-Entry 'a' $null)) -SessionId 'ME' | Should -BeLike '*is first in the queue*launch your gate now*'
    }
    It 'control: a join while a gate holds the slot is allowed' {
        Get-GateQueueJoinRefusal -Holder ([pscustomobject]@{ owner = 'gate Tools'; pid = 1 }) -Queue @() -SessionId 'me' | Should -BeNullOrEmpty
    }
    It 'control: a join behind a queued session while the slot is free is allowed, since that session''s turn comes first' {
        Get-GateQueueJoinRefusal -Holder $null -Queue @(ConvertTo-Entry 'a' $null) -SessionId 'me' | Should -BeNullOrEmpty
    }
}

Describe 'Join-GateQueue and Remove-FromGateQueue' {
    BeforeEach { Mock Set-GateQueue { } }
    It 'puts a new session at the back and returns its place' {
        Mock Get-GateQueue { @((ConvertTo-Entry 'a' $null), (ConvertTo-Entry 'b' $null)) }
        Join-GateQueue -SessionId 'c' -Repo 'Tools' -ProcessId $PID | Should -Be 3
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { @($Entries).sessionId -join ',' -eq 'a,b,c' }
    }
    It 'must-record: a new entry carries the owner process and the time that process started' {
        Mock Get-GateQueue { @() }
        Join-GateQueue -SessionId 'c' -Repo 'Tools' -ProcessId $PID | Should -Be 1
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { $Entries[0].pid -eq $PID -and $Entries[0].processStartedAt -eq $script:ownStart }
    }
    It 'must-refuse: a join naming no owner process' {
        Mock Get-GateQueue { @() }
        { Join-GateQueue -SessionId 'c' -Repo 'Tools' } | Should -Throw '*GATE_OWNER_PROCESS_VARIABLE*'
        Should -Invoke Set-GateQueue -Times 0
    }
    It 'must-refuse: a join naming a process that is not running' {
        Mock Get-GateQueue { @() }
        { Join-GateQueue -SessionId 'c' -Repo 'Tools' -ProcessId 2147483646 } | Should -Throw '*names none*'
        Should -Invoke Set-GateQueue -Times 0
    }
    It 'keeps a queued session in its place' {
        Mock Get-GateQueue { @((ConvertTo-Entry 'a' $null), (ConvertTo-Entry 'b' $null)) }
        Join-GateQueue -SessionId 'A' -Repo 'Tools' -ProcessId $PID | Should -Be 1
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { @($Entries).Count -eq 2 }
    }
    It 'refuses an entry with no session id' {
        { Join-GateQueue -SessionId '' -Repo 'Tools' -ProcessId $PID } | Should -Throw '*needs its owner*'
    }
    It 'removes a leaving session and keeps the rest in order' {
        Mock Get-GateQueuePath { 'queue.json' }
        Mock Test-GateFile { $true }
        Mock Get-GateQueue { @((ConvertTo-Entry 'a' $null), (ConvertTo-Entry 'me' $null), (ConvertTo-Entry 'c' $null)) }
        Remove-FromGateQueue -SessionId 'ME'
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { @($Entries).sessionId -join ',' -eq 'a,c' }
    }
}

Describe 'Write-GateQueueNext' {
    BeforeEach {
        Mock Set-GateQueue { }
        Mock Set-GateHandover { }
        Mock Publish-GateLine { }
    }
    It 'names the head and restarts its time as head' {
        Mock Get-GateQueue { @((ConvertTo-Entry 'head' (Get-Ago 5000)), (ConvertTo-Entry 'b' $null)) }
        Write-GateQueueNext -Now $script:now -From 'me'
        Should -Invoke Publish-GateLine -Times 1 -ParameterFilter { $Text -like 'GATE QUEUE NEXT: owner head is first in the queue*' }
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { $Entries[0].headSince -eq $script:now.ToString('o') }
    }
    It 'must-record: the handover to the head is written owed, from the releasing owner' {
        Mock Get-GateQueue { @(ConvertTo-Entry 'head' $null) }
        Write-GateQueueNext -Now $script:now -From 'me'
        Should -Invoke Set-GateHandover -Times 1 -Exactly -ParameterFilter {
            $Record.to -eq 'head' -and $Record.from -eq 'me' -and -not $Record.delivered -and $Record.since -eq $script:now.ToString('o')
        }
    }
    It 'must-keep: the handed head keeps its process, so its liveness is still read' {
        Mock Get-GateQueue { @(ConvertTo-Entry 'head' $null) }
        Write-GateQueueNext -Now $script:now -From 'me'
        Should -Invoke Set-GateQueue -Times 1 -ParameterFilter { $Entries[0].pid -eq $PID -and $Entries[0].processStartedAt -eq $script:ownStart }
    }
    It 'control: with nobody queued no handover is recorded' {
        Mock Get-GateQueue { @() }
        Write-GateQueueNext -Now $script:now -From 'me'
        Should -Invoke Set-GateHandover -Times 0
        Should -Invoke Publish-GateLine -Times 0
        Should -Invoke Set-GateQueue -Times 0
    }
}

Describe 'Exit-GateSlot hands the slot over' {
    BeforeEach {
        Mock Write-GateQueueNext { }
        Mock Get-GateSlotHolder { $null }
        $script:stream = [IO.MemoryStream]::new()
    }
    It 'must-hand-over: releasing the gate slot hands it to the queue' {
        Exit-GateSlot -Slot ([pscustomobject]@{ Name = 'gate-slot'; token = 't'; Stream = $script:stream })
        Should -Invoke Write-GateQueueNext -Times 1 -Exactly
    }
    It 'control: releasing a session''s probe lock hands nothing over' {
        $script:slotDirectory = "C:\w\$([Guid]::NewGuid().ToString('N'))"
        Mock Get-GateSlotDirectory { $script:slotDirectory }
        $lock = Enter-GateSlot -Owner 'probe' -TimeoutMinutes 0 -Name (Get-SessionProbeLockName -SessionId ([Guid]::NewGuid().ToString()))
        Exit-GateSlot -Slot $lock
        Should -Invoke Write-GateQueueNext -Times 0
    }
}

Describe 'Get-GateQueue' {
    BeforeEach {
        $script:queueFile = "C:\w\$(Get-StateWord)\gate-queue.json"
        Mock Get-GateQueuePath { $script:queueFile }
    }
    It 'keeps only the sessions still alive, so one that ended never holds the line' {
        $script:files[$script:queueFile] = ConvertTo-Json -InputObject @((ConvertTo-Entry 'dead' $null), (ConvertTo-Entry 'live' $null))
        @(Get-GateQueue -IsLive { param($entry) $entry.sessionId -eq 'live' }).sessionId | Should -Be @('live')
    }
    It 'reads a missing queue as empty' {
        @(Get-GateQueue -IsLive { throw 'IsLive consulted for a missing queue' }).Count | Should -Be 0
    }
}

Describe 'Test-GateQueueEntryLive' {
    It 'must-keep: an entry whose process runs and started when the entry says' {
        Test-GateQueueEntryLive -Entry (ConvertTo-Entry 'a' $null) | Should -BeTrue
    }
    It 'must-drop: an entry whose pid now names a process started at another time' {
        $entry = ConvertTo-Entry 'a' $null
        $entry.processStartedAt = '2000-01-01T00:00:00.0000000Z'
        Test-GateQueueEntryLive -Entry $entry | Should -BeFalse
    }
    It 'must-drop: an entry naming no process' {
        $entry = ConvertTo-Entry 'a' $null
        $entry.pid = $null
        Test-GateQueueEntryLive -Entry $entry | Should -BeFalse
    }
}

Describe 'Get-GateSlotDirectory' {
    BeforeEach {
        $script:localAppData = "C:\w\profile-$(Get-StateWord)"
        $script:variables = @{ LOCALAPPDATA = $script:localAppData }
        $script:userVariables = @{}
        $script:accountSlot = Join-Path $script:localAppData 'Temp\crgolden-gates'
    }
    It 'lives in the account''s own temp folder, never a machine-wide one' {
        $script:variables['TEMP'] = Join-Path $script:localAppData 'Temp'
        Get-GateSlotDirectory | Should -Be $script:accountSlot
    }
    It 'is the same folder from a Remote Desktop session, whose TEMP is a numbered subfolder' {
        $script:variables['TEMP'] = Join-Path $script:localAppData 'Temp\2'
        Get-GateSlotDirectory | Should -Be $script:accountSlot
    }
    It 'follows GATE_STATE_ROOT when it is set' {
        $script:variables['GATE_STATE_ROOT'] = "C:\w\named-$(Get-StateWord)"
        Get-GateSlotDirectory | Should -Be $script:variables['GATE_STATE_ROOT']
    }
    It 'must-read: GATE_STATE_ROOT from the User environment when the process does not set it' {
        $script:userVariables['GATE_STATE_ROOT'] = "C:\w\user-$(Get-StateWord)"
        Get-GateSlotDirectory | Should -Be $script:userVariables['GATE_STATE_ROOT']
    }
    It 'control: the process value of GATE_STATE_ROOT outranks the User value' {
        $script:variables['GATE_STATE_ROOT'] = "C:\w\process-$(Get-StateWord)"
        $script:userVariables['GATE_STATE_ROOT'] = "C:\w\user-$(Get-StateWord)"
        Get-GateSlotDirectory | Should -Be $script:variables['GATE_STATE_ROOT']
    }
}

Describe 'Taking the slot' {
    BeforeEach {
        Mock Start-Sleep { }
        $script:slotDirectory = "C:\w\$([Guid]::NewGuid().ToString('N'))"
        Mock Get-GateSlotDirectory { $script:slotDirectory }
        Mock Get-GateQueueRefusal { $null }
        Mock Remove-FromGateQueue { }
        Mock Write-GateQueueNext { }
        $script:variables = @{}
    }
    It 'names its holder while held, and is free again once released' {
        $first = Enter-GateSlot -Owner 'first' -TimeoutMinutes 0
        (Get-GateSlotHolder).owner | Should -Be 'first'
        Exit-GateSlot -Slot $first
        Get-GateSlotHolder | Should -BeNullOrEmpty
        $second = Enter-GateSlot -Owner 'second' -TimeoutMinutes 0
        (Get-GateSlotHolder).owner | Should -Be 'second'
        Exit-GateSlot -Slot $second
    }
    It 'releases under ErrorActionPreference Stop' {
        $ErrorActionPreference = 'Stop'
        $held = Enter-GateSlot -Owner 'strict' -TimeoutMinutes 0
        { Exit-GateSlot -Slot $held } | Should -Not -Throw
        Get-GateSlotHolder | Should -BeNullOrEmpty
    }
    It 'refuses a second holder while the first holds it' {
        $held = Enter-GateSlot -Owner 'holder' -TimeoutMinutes 0
        try { Enter-GateSlot -Owner 'contender' -TimeoutMinutes 0 | Should -BeNullOrEmpty }
        finally { Exit-GateSlot -Slot $held }
    }
    It 'refuses a gate while another holds it, naming the holder' {
        $held = Enter-GateSlot -Owner 'holder' -TimeoutMinutes 0
        try {
            $resolved = Resolve-GateSlotForGate -Repo 'probe'
            $resolved.Slot | Should -BeNullOrEmpty
            $resolved.Refusal | Should -Match "gate slot is held by holder, pid $PID"
        }
        finally { Exit-GateSlot -Slot $held }
    }
    It 'must-name: a gate takes the free slot as its repo, its account and its owner' {
        $repo, $account, $owner, $ownerVariable = @(1..4 | ForEach-Object { (New-Guid).ToString('N') })
        $script:variables['USERNAME'] = $account
        $script:variables['GATE_OWNER_VARIABLE'] = $ownerVariable
        $script:variables[$ownerVariable] = $owner
        $resolved = Resolve-GateSlotForGate -Repo $repo
        try { (Get-GateSlotHolder).owner | Should -Be "gate $repo ($account, owner $owner)" }
        finally { Exit-GateSlot -Slot $resolved.Slot }
    }
    It 'lets the launching process''s own child gate run under its token' {
        $held = Enter-GateSlot -Owner 'launcher' -TimeoutMinutes 0
        $script:variables['CRGOLDEN_GATE_SLOT_TOKEN'] = $held.token
        try {
            $resolved = Resolve-GateSlotForGate -Repo 'probe'
            $resolved.Refusal | Should -BeNullOrEmpty
            $resolved.Note | Should -Be 'gate slot held by the launching process: launcher'
        }
        finally { Exit-GateSlot -Slot $held }
    }
    It 'refuses a gate carrying another token' {
        $held = Enter-GateSlot -Owner 'launcher' -TimeoutMinutes 0
        $script:variables['CRGOLDEN_GATE_SLOT_TOKEN'] = [Guid]::NewGuid().ToString('N')
        try { (Resolve-GateSlotForGate -Repo 'probe').Refusal | Should -Match 'gate slot is held by launcher' }
        finally { Exit-GateSlot -Slot $held }
    }
    It 'takes over from a holder record whose process is gone' {
        $script:files[(Join-Path $script:slotDirectory 'gate-slot.json')] = @{ owner = 'dead holder'; token = 'stale'; pid = $PID; processStartedAt = '2000-01-01T00:00:00.0000000Z'; acquiredAt = '2000-01-01T00:00:00.0000000Z' } | ConvertTo-Json
        Get-GateSlotHolder | Should -BeNullOrEmpty
        $resolved = Resolve-GateSlotForGate -Repo 'probe'
        try { (Get-GateSlotHolder).owner | Should -BeLike 'gate probe *' }
        finally { Exit-GateSlot -Slot $resolved.Slot }
    }
    It 'refuses a gate when the lock cannot be opened, naming the folder' {
        Mock Open-GateLockFile { throw [UnauthorizedAccessException]::new("Access to the path '$Path' is denied.") }
        (Resolve-GateSlotForGate -Repo 'probe').Refusal | Should -BeLike "could not open this account's gate slot in $($script:slotDirectory)*"
    }
    It 'refuses a free slot to a session behind the queue''s head, with the queue''s reason' {
        Mock Get-GateQueueRefusal { 'session head is first in this account''s gate queue' }
        $resolved = Resolve-GateSlotForGate -Repo 'probe'
        $resolved.Slot | Should -BeNullOrEmpty
        $resolved.Refusal | Should -Be 'the slot is free, but session head is first in this account''s gate queue'
        Should -Invoke Open-GateLockFile -Times 0
    }
    It 'lets the queue''s head take a free slot and leave the queue' {
        $resolved = Resolve-GateSlotForGate -Repo 'probe'
        try {
            $resolved.Slot | Should -Not -BeNullOrEmpty
            Should -Invoke Remove-FromGateQueue -Times 1
        }
        finally { Exit-GateSlot -Slot $resolved.Slot }
    }
}

Describe 'Invoke-SlotFreeStep' {
    BeforeEach {
        Mock Start-Sleep { }
        $script:slotDirectory = "C:\w\$([Guid]::NewGuid().ToString('N'))"
        Mock Get-GateSlotDirectory { $script:slotDirectory }
        function Save-GateRun([string]$verdict) { }
        Mock Save-GateRun { }
        Mock Write-GateQueueNext { }
        $script:gateSlotReleased = $false
    }
    AfterEach {
        Exit-GateSlot -Slot $script:gateSlot
        $script:gateSlot = $null
    }
    It 'frees the gate slot for the step, holds the mutation slot, and takes the gate slot back' {
        $script:gateSlot = Enter-GateSlot -Owner 'gate Fixture' -TimeoutMinutes 0
        $script:seen = $null
        Invoke-SlotFreeStep -Step {
            $script:seen = [pscustomobject]@{
                Gate     = Get-GateSlotHolder
                Mutation = Get-GateSlotHolder -Name 'mutation-slot'
                Released = $script:gateSlotReleased
            }
        }
        $script:seen.Gate | Should -BeNullOrEmpty
        $script:seen.Mutation.owner | Should -Be 'mutation step of gate Fixture'
        $script:seen.Released | Should -BeTrue
        (Get-GateSlotHolder).owner | Should -Be 'gate Fixture'
        Get-GateSlotHolder -Name 'mutation-slot' | Should -BeNullOrEmpty
        $script:gateSlotReleased | Should -BeFalse
        Should -Invoke Write-GateQueueNext -Times 1 -Exactly
    }
    It 'takes the gate slot back when the step throws' {
        $script:gateSlot = Enter-GateSlot -Owner 'gate Fixture' -TimeoutMinutes 0
        { Invoke-SlotFreeStep -Step { throw 'step failed' } } | Should -Throw 'step failed'
        (Get-GateSlotHolder).owner | Should -Be 'gate Fixture'
        Get-GateSlotHolder -Name 'mutation-slot' | Should -BeNullOrEmpty
    }
    It 'refuses to run the step while another holds the mutation slot' {
        $script:gateSlot = Enter-GateSlot -Owner 'gate Fixture' -TimeoutMinutes 0
        $other = Enter-GateSlot -Owner 'other mutation' -TimeoutMinutes 0 -Name 'mutation-slot'
        try {
            $script:ran = $false
            { Invoke-SlotFreeStep -TimeoutMinutes 0 -Step { $script:ran = $true } } | Should -Throw "*mutation slot stayed held*"
            $script:ran | Should -BeFalse
            (Get-GateSlotHolder).owner | Should -Be 'gate Fixture'
        }
        finally { Exit-GateSlot -Slot $other }
    }
}

Describe 'Enter-SessionProbeLock' {
    BeforeEach {
        $script:variables = @{}
        $script:session = "$(New-Guid)"
        $script:lock = [pscustomobject]@{ token = "$(New-Guid)" }
        Mock Publish-GateLine { }
    }
    It 'waits for an earlier probe of the same session, then holds the lock named for the session' {
        $script:attempts = 0
        Mock Get-GateSlotHolder { [pscustomobject]@{ owner = 'earlier probe' } }
        Mock Enter-GateSlot { $script:attempts++; if ($script:attempts -ge 3) { $script:lock } }
        Enter-SessionProbeLock $script:session | Should -Be $script:lock
        $script:attempts | Should -Be 3
        Should -Invoke Enter-GateSlot -Times 3 -ParameterFilter { $Name -eq "probe-$($script:session)" }
        Should -Invoke Publish-GateLine -Times 1 -ParameterFilter { $Text -like "*waiting for this session's earlier probe*" }
        $script:variables['CRGOLDEN_PROBE_LOCK_HELD'] | Should -Be '1'
    }
    It 'takes a free lock at once and says nothing' {
        Mock Get-GateSlotHolder { $null }
        Mock Enter-GateSlot { $script:lock }
        Enter-SessionProbeLock $script:session | Should -Be $script:lock
        Should -Invoke Publish-GateLine -Times 0
    }
    It 'takes no lock outside a session' {
        Mock Enter-GateSlot { $script:lock }
        Enter-SessionProbeLock '' | Should -BeNullOrEmpty
        Should -Invoke Enter-GateSlot -Times 0
    }
    It 'takes no lock inside a probe that already holds it, so its own tests never wait on it' {
        $script:variables['CRGOLDEN_PROBE_LOCK_HELD'] = '1'
        Mock Enter-GateSlot { $script:lock }
        Enter-SessionProbeLock $script:session | Should -BeNullOrEmpty
        Should -Invoke Enter-GateSlot -Times 0
    }
}

Describe 'Format-GateSlotLine' {
    It 'names the holder, its process and since when' {
        $holder = [pscustomobject]@{ owner = "session-$(New-Guid)"; pid = (Get-Random -Minimum 1000 -Maximum 99999); acquiredAt = [DateTimeOffset]::UtcNow.ToString('o') }
        Format-GateSlotLine -Holder $holder | Should -BeExactly "slot: held by $($holder.owner), pid $($holder.pid), since $($holder.acquiredAt)"
    }
    It 'says free when nothing holds the slot' {
        Format-GateSlotLine -Holder $null | Should -BeExactly 'slot: free'
    }
}

Describe 'Format-GateQueue' {
    It 'numbers each entry in queue order' {
        $first = [pscustomobject]@{ sessionId = "$(New-Guid)"; repo = "repo-$(New-Guid)"; joinedAt = [DateTimeOffset]::UtcNow.ToString('o') }
        $second = [pscustomobject]@{ sessionId = "$(New-Guid)"; repo = "repo-$(New-Guid)"; joinedAt = [DateTimeOffset]::UtcNow.ToString('o') }
        Format-GateQueue -Entries @($first, $second) | Should -BeExactly @(
            "  1. session $($first.sessionId) for $($first.repo), joined $($first.joinedAt)"
            "  2. session $($second.sessionId) for $($second.repo), joined $($second.joinedAt)"
        )
    }
    It 'says empty when no session is queued' {
        Format-GateQueue -Entries @() | Should -BeExactly '  (queue empty)'
    }
}

Describe 'Get-GateQueueHeadExpiry and Set-GateQueue' {
    It 'must-read: the queue head''s expiry from the settings file' {
        $seconds = Get-Random -Minimum 60 -Maximum 3600
        $settings = "C:\w\settings-$((New-Guid).Guid).json"
        $script:files[$settings] = @{ queueHeadExpirySeconds = $seconds } | ConvertTo-Json
        Get-GateQueueHeadExpiry -Path $settings | Should -Be ([TimeSpan]::FromSeconds($seconds))
    }
    It 'must-write: the queue''s entries in order, to the account''s queue file' {
        $script:queueFolder = "C:\w\slot-$((New-Guid).Guid)"
        Mock Get-GateSlotDirectory { $script:queueFolder }
        Mock Get-GateQueuePath { Join-Path $script:queueFolder 'gate-queue.json' }
        $first, $second = (New-Guid).Guid, (New-Guid).Guid
        Set-GateQueue -Entries @((ConvertTo-Entry $first $null), (ConvertTo-Entry $second $null))
        @($script:files[(Join-Path $script:queueFolder 'gate-queue.json')] | ConvertFrom-Json).sessionId | Should -Be @($first, $second)
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq $script:queueFolder }
    }
}
