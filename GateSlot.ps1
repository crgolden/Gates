Set-StrictMode -Version Latest
$script:gateStateVariable = 'GATE_STATE_ROOT'
$script:gateStateFolder = 'gate-state'
$script:errorSharingViolation = 32
$script:errorLockViolation = 33
$script:win32ErrorMask = 0xFFFF
$script:gateOwnerVariable = 'GATE_OWNER_VARIABLE'
$script:gateOwnerProcessVariable = 'GATE_OWNER_PROCESS_VARIABLE'
$script:gateSlotOwnerFormat = 'gate {0} ({1}, owner {2})'
$script:gateSlotHolderFormat = '{0}, pid {1}, since {2}'
$script:gateSlotHeldRefusal = "this account's gate slot is held by {0}; one gate at a time per account"
$script:localAppDataVariable = 'LOCALAPPDATA'
$script:accountTempFolder = 'Temp'
$script:gateRecordsFolder = 'records'
$script:accountVariable = 'USERNAME'
$script:gateSlotTokenVariable = 'GATE_SLOT_TOKEN'
$script:probeLockHeldVariable = 'GATE_PROBE_LOCK_HELD'
$script:probeLockHeldValue = '1'
$script:gateSlotName = 'gate-slot'
$script:mutationSlotName = 'mutation-slot'
$script:slotRecordSuffix = '.json'
$script:slotLockSuffix = '.lock'
$script:gateQueueFile = 'gate-queue.json'
$script:gateSlotHolderKeys = @('owner', 'token', 'pid', 'processStartedAt', 'acquiredAt')
$script:gateQueueEntryKeys = @('sessionId', 'repo', 'joinedAt', 'pid', 'processStartedAt', 'headSince')
$script:gateHandoverFile = 'gate-handover.json'
$script:gateHandoverKeys = @('from', 'to', 'since', 'delivered')
$script:gateSlot = $null
$script:probeLockPrefix = 'probe-'
$script:gateUnnamedOwnerFormat = 'gate ({0}, owner {1})'
$script:mutationOwnerFormat = 'mutation step of {0}'
$script:slotUnwaitable = "this account's {0} is held by {1}, which opened its lock with no sharing, so it cannot be waited on"
$script:probeOwnerFormat = 'probe of session {0}'
$script:probeWaitLine = "PROBE: waiting for this session's earlier probe to end"
$script:queueNoOwner = 'a gate queue entry needs its owner: pass -SessionId, or set {0}'
$script:queueNoProcess = "a gate queue entry needs its owner's running process: pass -OwnerProcessId, or set {0}; '{1}' names none"
$script:queueOwnerFirst = 'this owner is first in the queue'
$script:queueNobodyFirst = 'nobody whose turn comes first is queued'
$script:queueJoinRefusal = 'GATE QUEUE: the gate slot is free and {0}, so there is no turn to wait for: launch your gate now; no queue entry was written'
$script:queueBehindRefusal = "owner {0} is first in this account's gate queue (joined {1}, first since {2}) and a gate starts only when the queue is empty or its owner is first: join with Join-GateQueue.ps1 -Repo <Repo> and wait for that owner's turn to pass"
$script:queueNextLine = 'GATE QUEUE NEXT: owner {0} is first in the queue and the slot is free; {1} records the handover until it takes the slot'
$script:slotHeldLine = 'slot: held by {0}, pid {1}, since {2}'
$script:slotFreeLine = 'slot: free'
$script:queueEntryLine = '  {0}. session {1} for {2}, joined {3}'
$script:queueFirstPlace = 1
$script:queueEmptyLine = '  (queue empty)'
$script:launchingHolderNote = 'gate slot held by the launching process: {0}'
$script:queueAheadRefusal = 'the slot is free, but {0}'
$script:slotUnopenable = "could not open this account's gate slot in {0}: {1}"
$script:noHolderRecord = 'a process that left no holder record'
$script:slotUnparsedProcessId = 0
$script:slotKeyUnsafe = '[^a-z0-9]'
$script:slotKeyFill = '-'
$script:slotTokenFormat = 'N'
$script:slotProbeUnsafe = '[^A-Za-z0-9-]'
$script:slotQueueTarget = 'gate queue'
$script:slotHandoverTarget = 'gate handover'
$script:slotSetAction = 'Set'
$script:slotRemoveAction = 'Remove from gate queue'
$script:slotCompleteAction = 'Complete'
$script:slotJsonDepth = 3
$script:slotNotQueued = 0
$script:slotFirstIndex = 0
$script:slotGateFailedVerdict = 'GATE: FAILED'
$script:slotRefusalFormat = '{0} ({1})'

function Get-GateNamedValue([string]$Variable) {
    $name = Get-GateVariable -Name $Variable
    if ([string]::IsNullOrWhiteSpace($name)) { return $null }
    $value = Get-GateVariable -Name $name.Trim()
    if ([string]::IsNullOrWhiteSpace($value)) { return $null }
    return $value.Trim()
}

function Get-GateOwner {
    return Get-GateNamedValue -Variable $script:gateOwnerVariable
}

function Get-GateOwnerProcessId {
    $value = Get-GateNamedValue -Variable $script:gateOwnerProcessVariable
    $parsed = $script:slotUnparsedProcessId
    if ($null -eq $value -or -not [int]::TryParse($value, [ref]$parsed) -or $parsed -le $script:slotUnparsedProcessId) { return $null }
    return $parsed
}

function Get-GateProcessStart([int]$ProcessId) {
    $process = Get-GateProcess -Id $ProcessId
    if (-not $process -or $null -eq $process.StartTime) { return $null }
    return $process.StartTime.ToUniversalTime().ToString($script:gateMomentFormat)
}

function Test-GateProcessLive($ProcessId, [string]$StartedAt) {
    $parsed = $script:slotUnparsedProcessId
    if ($null -eq $ProcessId -or -not [int]::TryParse([string]$ProcessId, [ref]$parsed) -or $parsed -le $script:slotUnparsedProcessId) { return $false }
    $process = Get-GateProcess -Id $parsed
    if (-not $process) { return $false }
    if ($null -eq $process.StartTime) { return $true }
    return [string]::Equals($process.StartTime.ToUniversalTime().ToString($script:gateMomentFormat), $StartedAt, [StringComparison]::Ordinal)
}

function ConvertTo-GateLongPath([string]$Path) {
    $full = [IO.Path]::GetFullPath($Path)
    if ($full -notmatch '~') { return $full }
    $root = [IO.Path]::GetPathRoot($full)
    $current = $root
    foreach ($segment in $full.Substring($root.Length).Split([IO.Path]::DirectorySeparatorChar, [StringSplitOptions]::RemoveEmptyEntries)) {
        $name = $segment
        if ($segment -match '~' -and (Test-GatePath -Path $current)) {
            $match = Get-GateChildName -Path $current -Filter $segment
            if ($match) { $name = $match }
        }
        $current = Join-Path $current $name
    }
    return $current
}

function Get-GateStateRoot {
    $named = Get-GateVariable -Name $script:gateStateVariable
    if ([string]::IsNullOrWhiteSpace($named)) { $named = Get-GateScopedVariable -Name $script:gateStateVariable -Scope User }
    if (-not [string]::IsNullOrWhiteSpace($named)) { return ConvertTo-GateLongPath -Path $named }
    $base = $(Get-GateVariable $script:localAppDataVariable)
    if ([string]::IsNullOrWhiteSpace($base)) { return Join-Path (ConvertTo-GateLongPath -Path (Get-GateTempFolder)) $script:gateStateFolder }
    return Join-Path (ConvertTo-GateLongPath -Path (Join-Path $base $script:accountTempFolder)) $script:gateStateFolder
}

function Get-GateCheckoutKey([string]$Checkout) {
    $full = (ConvertTo-GateLongPath -Path $Checkout).TrimEnd('\', '/').ToLowerInvariant()
    return [regex]::Replace($full, $script:slotKeyUnsafe, $script:slotKeyFill)
}

function Get-GateRecordsDirectory([string]$Checkout) {
    return Join-Path (Join-Path (Get-GateStateRoot) $script:gateRecordsFolder) (Get-GateCheckoutKey -Checkout $Checkout)
}

function Get-GateSlotDirectory {
    return Get-GateStateRoot
}

function Write-GateSlotRecord([string]$json, [string]$Name = $script:gateSlotName) {
    $bytes = [byte[]]@()
    if ($json) { $bytes = [Text.Encoding]::UTF8.GetBytes($json) }
    Write-GateFileInPlace -Path (Join-Path (Get-GateSlotDirectory) ($Name + $script:slotRecordSuffix)) -Bytes $bytes
}

function ConvertTo-GateRecordShape([Collections.IDictionary]$Record, [string[]]$Keys) {
    if ($null -eq $Record) { return $null }
    $shaped = [ordered]@{}
    foreach ($key in $Keys) { $shaped[$key] = $Record[$key] }
    return [pscustomobject]$shaped
}

function Read-GateSlotJson([string]$Path) {
    return Read-GateFileText -Path $Path | ConvertFrom-Json -AsHashtable -DateKind String
}

function Get-GateSlotHolder([string]$Name = $script:gateSlotName) {
    $sidecar = Join-Path (Get-GateSlotDirectory) ($Name + $script:slotRecordSuffix)
    if (-not (Test-GatePath -Path $sidecar)) { return $null }
    try { $holder = ConvertTo-GateRecordShape -Record (Read-GateSlotJson -Path $sidecar) -Keys $script:gateSlotHolderKeys }
    catch { return $null }
    if ($null -eq $holder -or -not (Test-GateProcessLive -ProcessId $holder.pid -StartedAt ([string]$holder.processStartedAt))) { return $null }
    return $holder
}

function Get-GateWin32Error($Exception) {
    return $Exception.GetBaseException().HResult -band $script:win32ErrorMask
}

function Get-GateSlotHolderText([string]$Name = $script:gateSlotName) {
    $current = Get-GateSlotHolder -Name $Name
    if ($current) { return $script:gateSlotHolderFormat -f $current.owner, $current.pid, $current.acquiredAt }
    return $script:noHolderRecord
}

function Enter-GateSlot([string]$Owner, [string]$Name = $script:gateSlotName, [switch]$Wait) {
    $directory = Get-GateSlotDirectory
    New-GateDirectory -Path $directory
    $lock = Join-Path $directory ($Name + $script:slotLockSuffix)
    try { $stream = Open-GateLockFile -Path $lock }
    catch [IO.IOException] {
        if ((Get-GateWin32Error $_.Exception) -eq $script:errorSharingViolation) { return $null }
        throw
    }
    try {
        if ($Wait) { Wait-GateFileLock -Stream $stream }
        else { Lock-GateFile -Stream $stream }
    }
    catch {
        $stream.Dispose()
        if (-not $Wait -and (Get-GateWin32Error $_.Exception) -eq $script:errorLockViolation) { return $null }
        throw
    }
    $slot = [pscustomobject]@{
        owner            = $Owner
        token            = [Guid]::NewGuid().ToString($script:slotTokenFormat)
        pid              = $PID
        processStartedAt = (Get-GateProcess -Id $PID).StartTime.ToUniversalTime().ToString($script:gateMomentFormat)
        acquiredAt       = [DateTimeOffset]::UtcNow.ToString($script:gateMomentFormat)
    }
    try { Write-GateSlotRecord -json ($slot | ConvertTo-Json) -Name $Name }
    catch {
        $stream.Dispose()
        throw
    }
    $slot | Add-Member -NotePropertyName Stream -NotePropertyValue $stream
    $slot | Add-Member -NotePropertyName Name -NotePropertyValue $Name
    return $slot
}

function Invoke-SlotFreeStep([scriptblock]$Step) {
    $held = $script:gateSlot
    $owner = if ($held) { [string]$held.owner } else { $script:gateUnnamedOwnerFormat -f (Get-GateVariable -Name $script:accountVariable), (Get-GateOwner) }
    if ($held) {
        Exit-GateSlot -Slot $held
        $script:gateSlot = $null
        $script:gateSlotReleased = $true
        Save-GateRun $script:gateRunningVerdict
    }
    try {
        $mutation = Enter-GateSlot -Owner ($script:mutationOwnerFormat -f $owner) -Name $script:mutationSlotName -Wait
        if ($null -eq $mutation) { throw ($script:slotUnwaitable -f $script:mutationSlotName, (Get-GateSlotHolderText -Name $script:mutationSlotName)) }
        try { & $Step }
        finally { Exit-GateSlot -Slot $mutation }
    }
    finally {
        if ($held) {
            $script:gateSlot = Enter-GateSlot -Owner $owner -Wait
            if ($null -eq $script:gateSlot) { throw ($script:slotUnwaitable -f $script:gateSlotName, (Get-GateSlotHolderText)) }
            $script:gateSlotReleased = $false
            Save-GateRun $script:gateRunningVerdict
        }
    }
}

function Get-SessionProbeLockName([string]$SessionId) {
    if ([string]::IsNullOrWhiteSpace($SessionId)) { return $null }
    return $script:probeLockPrefix + ($SessionId -replace $script:slotProbeUnsafe, [string]::Empty)
}

function Enter-SessionProbeLock([string]$SessionId = (Get-GateOwner)) {
    $name = Get-SessionProbeLockName -SessionId $SessionId
    if (-not $name -or $(Get-GateVariable $script:probeLockHeldVariable)) { return $null }
    if (Get-GateSlotHolder -Name $name) { Publish-GateLine -Text $script:probeWaitLine }
    $lock = Enter-GateSlot -Owner ($script:probeOwnerFormat -f $SessionId) -Name $name -Wait
    if ($null -eq $lock) { throw ($script:slotUnwaitable -f $name, (Get-GateSlotHolderText -Name $name)) }
    Set-GateVariable -Name $script:probeLockHeldVariable -Value $script:probeLockHeldValue
    return $lock
}

function Exit-GateSlot($Slot) {
    if ($null -eq $Slot) { return }
    $name = if ($Slot.Name) { [string]$Slot.Name } else { $script:gateSlotName }
    $holder = Get-GateSlotHolder -Name $name
    if ($holder -and [string]::Equals($holder.token, $Slot.token, [StringComparison]::Ordinal)) {
        Write-GateSlotRecord -json $null -Name $name
    }
    $Slot.Stream.Dispose()
    if ($name -eq $script:gateSlotName) { Write-GateQueueNext }
}

function Get-GateQueuePath {
    return Join-Path (Get-GateSlotDirectory) $script:gateQueueFile
}

function Test-GateQueueEntryLive($Entry) {
    if ($null -eq $Entry -or [string]::IsNullOrWhiteSpace([string]$Entry.sessionId)) { return $false }
    if ($null -eq $Entry.pid) { return $true }
    return Test-GateProcessLive -ProcessId $Entry.pid -StartedAt ([string]$Entry.processStartedAt)
}

function Copy-GateQueueEntry($Entry, [string]$HeadSince) {
    return [pscustomobject]@{ sessionId = $Entry.sessionId; repo = $Entry.repo; joinedAt = $Entry.joinedAt
        pid = $Entry.pid; processStartedAt = $Entry.processStartedAt; headSince = $HeadSince }
}

function Get-GateQueue([scriptblock]$IsLive = { param($entry) Test-GateQueueEntryLive -Entry $entry }) {
    $path = Get-GateQueuePath
    if (-not (Test-GateFile -Path $path)) { return @() }
    try { $entries = @(Read-GateSlotJson -Path $path) } catch { return @() }
    return @($entries | Where-Object { $_ -is [Collections.IDictionary] } | ForEach-Object { ConvertTo-GateRecordShape -Record $_ -Keys $script:gateQueueEntryKeys } | Where-Object { $_.sessionId -and (& $IsLive $_) })
}

function Set-GateQueue {
    [CmdletBinding(SupportsShouldProcess)]
    param([object[]]$Entries)
    if ($PSCmdlet.ShouldProcess($script:slotQueueTarget, $script:slotSetAction)) {
        New-GateDirectory -Path (Get-GateSlotDirectory)
        Write-GateFileText -Path (Get-GateQueuePath) -Text (ConvertTo-Json -InputObject @($Entries) -Depth $script:slotJsonDepth)
    }
}

function Join-GateQueue([string]$SessionId, [string]$Repo, $ProcessId,
        [scriptblock]$IsLive = { param($entry) Test-GateQueueEntryLive -Entry $entry }) {
    if ([string]::IsNullOrWhiteSpace($SessionId)) { throw ($script:queueNoOwner -f $script:gateOwnerVariable) }
    $parsed = $script:slotUnparsedProcessId
    $started = if ($null -ne $ProcessId -and [int]::TryParse([string]$ProcessId, [ref]$parsed) -and $parsed -gt $script:slotUnparsedProcessId) { Get-GateProcessStart -ProcessId $parsed } else { $null }
    if ($null -eq $started) {
        throw ($script:queueNoProcess -f $script:gateOwnerProcessVariable, $ProcessId)
    }
    $queue = [Collections.Generic.List[object]]::new()
    foreach ($entry in (Get-GateQueue -IsLive $IsLive)) { $queue.Add($entry) }
    $at = $script:slotNotQueued
    for ($i = $script:slotFirstIndex; $i -lt $queue.Count; $i++) {
        if ([string]::Equals([string]$queue[$i].sessionId, $SessionId, [StringComparison]::OrdinalIgnoreCase)) { $at = $i + $script:queueFirstPlace }
    }
    if (-not $at) {
        $queue.Add([pscustomobject]@{ sessionId = $SessionId; repo = $Repo; joinedAt = [DateTimeOffset]::UtcNow.ToString($script:gateMomentFormat); pid = $parsed; processStartedAt = $started })
        $at = $queue.Count
    }
    Set-GateQueue -Entries $queue.ToArray()
    return $at
}

function Get-GateQueueJoinRefusal($Holder, [object[]]$Queue, [string]$SessionId) {
    if ($Holder) { return $null }
    $first, $null = @($Queue)
    if ($null -ne $first -and -not [string]::Equals([string]$first.sessionId, $SessionId, [StringComparison]::OrdinalIgnoreCase)) { return $null }
    $state = if ($null -ne $first) { $script:queueOwnerFirst } else { $script:queueNobodyFirst }
    return $script:queueJoinRefusal -f $state
}

function Get-GateQueueHeadExpiry([string]$Path = (Get-GateSettingsPath)) {
    return [TimeSpan]::FromSeconds([int](Get-GateSetting -Path $Path)[$script:settingQueueHeadExpiryKey])
}

function Get-GateHandover {
    $path = Get-GateHandoverPath
    if (-not (Test-GateFile -Path $path)) { return $null }
    try { return ConvertTo-GateRecordShape -Record (Read-GateSlotJson -Path $path) -Keys $script:gateHandoverKeys }
    catch { return $null }
}

function Test-HandoverOwedTo($Handover, [string]$SessionId) {
    return $null -ne $Handover -and -not $Handover.delivered -and
        [string]::Equals([string]$Handover.to, $SessionId, [StringComparison]::OrdinalIgnoreCase)
}

function Resolve-GateQueueHead([object[]]$Queue, [DateTimeOffset]$Now, [TimeSpan]$Expiry) {
    $entries = [Collections.Generic.List[object]]::new()
    foreach ($entry in @($Queue)) { $entries.Add((Copy-GateQueueEntry -Entry $entry -HeadSince $entry.headSince)) }
    while ($entries.Count) {
        $since = [DateTimeOffset]::MinValue
        $head = $entries[$script:slotFirstIndex]
        if ([string]::IsNullOrWhiteSpace([string]$head.headSince) -or
            -not [DateTimeOffset]::TryParse([string]$head.headSince, [Globalization.CultureInfo]::InvariantCulture, [Globalization.DateTimeStyles]::AssumeUniversal, [ref]$since)) {
            $head.headSince = $Now.ToString($script:gateMomentFormat)
            break
        }
        if (($Now - $since) -le $Expiry) { break }
        $entries.RemoveAt($script:slotFirstIndex)
    }
    return $entries.ToArray()
}

function Get-GateQueueRefusal([string]$SessionId, [scriptblock]$IsLive = { param($entry) Test-GateQueueEntryLive -Entry $entry },
        [DateTimeOffset]$Now = [DateTimeOffset]::UtcNow, [TimeSpan]$Expiry = (Get-GateQueueHeadExpiry)) {
    if ([string]::IsNullOrWhiteSpace($SessionId)) { return $null }
    $queue = @(Get-GateQueue -IsLive $IsLive)
    if (-not $queue.Count) { return $null }
    $resolved = @(Resolve-GateQueueHead -Queue $queue -Now $Now -Expiry $Expiry)
    $head, $null = $resolved
    $queueHead, $null = $queue
    if ($resolved.Count -ne $queue.Count -or [string]$head.headSince -ne [string]$queueHead.headSince) { Set-GateQueue -Entries $resolved }
    if (-not $resolved.Count) { return $null }
    if ([string]::Equals([string]$head.sessionId, $SessionId, [StringComparison]::OrdinalIgnoreCase)) { return $null }
    return $script:queueBehindRefusal -f $head.sessionId, $head.joinedAt, $head.headSince
}

function Remove-FromGateQueue {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$SessionId, [scriptblock]$IsLive = { param($entry) Test-GateQueueEntryLive -Entry $entry })
    if ([string]::IsNullOrWhiteSpace($SessionId)) { return }
    $path = Get-GateQueuePath
    if (-not (Test-GateFile -Path $path)) { return }
    if ($PSCmdlet.ShouldProcess($SessionId, $script:slotRemoveAction)) {
        Set-GateQueue -Entries @(Get-GateQueue -IsLive $IsLive | Where-Object { -not [string]::Equals([string]$_.sessionId, $SessionId, [StringComparison]::OrdinalIgnoreCase) })
    }
}

function Get-GateHandoverPath {
    return Join-Path (Get-GateSlotDirectory) $script:gateHandoverFile
}

function Set-GateHandover {
    [CmdletBinding(SupportsShouldProcess)]
    param([object]$Record)
    if ($PSCmdlet.ShouldProcess($script:slotHandoverTarget, $script:slotSetAction)) {
        New-GateDirectory -Path (Get-GateSlotDirectory)
        Write-GateFileText -Path (Get-GateHandoverPath) -Text (ConvertTo-Json -InputObject $Record -Depth $script:slotJsonDepth)
    }
}

function Write-GateQueueNext([scriptblock]$IsLive = { param($entry) Test-GateQueueEntryLive -Entry $entry },
        [DateTimeOffset]$Now = [DateTimeOffset]::UtcNow, [string]$From = (Get-GateOwner)) {
    $queue = @(Get-GateQueue -IsLive $IsLive)
    if (-not $queue.Count) { return }
    $next = Copy-GateQueueEntry -Entry $queue[$script:slotFirstIndex] -HeadSince $Now.ToString($script:gateMomentFormat)
    $queue[$script:slotFirstIndex] = $next
    Set-GateQueue -Entries $queue
    Set-GateHandover -Record ([ordered]@{ from = $From; to = [string]$next.sessionId; since = $Now.ToString($script:gateMomentFormat); delivered = $false })
    Publish-GateLine -Text ($script:queueNextLine -f $next.sessionId, (Get-GateHandoverPath))
}

function Format-GateSlotLine($Holder) {
    if ($Holder) { return $script:slotHeldLine -f $Holder.owner, $Holder.pid, $Holder.acquiredAt }
    $script:slotFreeLine
}

function Format-GateQueue([object[]]$Entries) {
    $place = $script:queueFirstPlace
    foreach ($entry in $Entries) {
        $script:queueEntryLine -f $place, $entry.sessionId, $entry.repo, $entry.joinedAt
        $place++
    }
    if ($place -eq $script:queueFirstPlace) { $script:queueEmptyLine }
}

function Resolve-GateSlotForGate([string]$Repo) {
    $holder = Get-GateSlotHolder
    $token = Get-GateVariable $script:gateSlotTokenVariable
    if ($holder -and -not [string]::IsNullOrWhiteSpace($token) -and
        [string]::Equals($holder.token, $token, [StringComparison]::Ordinal)) {
        return [pscustomobject]@{ Slot = $null; Note = ($script:launchingHolderNote -f $holder.owner); Refusal = $null }
    }
    $behind = if ($holder) { $null } else { Get-GateQueueRefusal -SessionId (Get-GateOwner) }
    if ($behind) { return [pscustomobject]@{ Slot = $null; Note = $null; Refusal = ($script:queueAheadRefusal -f $behind) } }
    try { $slot = Enter-GateSlot -Owner ($script:gateSlotOwnerFormat -f $Repo, (Get-GateVariable -Name $script:accountVariable), (Get-GateOwner)) }
    catch {
        return [pscustomobject]@{ Slot = $null; Note = $null
            Refusal = ($script:slotUnopenable -f (Get-GateSlotDirectory), $_.Exception.Message) }
    }
    if ($null -eq $slot) {
        return [pscustomobject]@{ Slot = $null; Note = $null
            Refusal = $script:gateSlotHeldRefusal -f (Get-GateSlotHolderText) }
    }
    Remove-FromGateQueue -SessionId (Get-GateOwner)
    return [pscustomobject]@{ Slot = $slot; Note = $null; Refusal = $null }
}

function Enter-GateSlotForGate([string]$Repo, [string]$Verdict = $script:slotGateFailedVerdict) {
    $resolved = Resolve-GateSlotForGate -Repo $Repo
    if ($resolved.Refusal) {
        Exit-GateFailure -Text ($script:slotRefusalFormat -f $Verdict, $resolved.Refusal)
    }
    if ($resolved.Note) { Publish-GateLine -Text $resolved.Note }
    Complete-GateHandover -SessionId (Get-GateOwner)
    return $resolved.Slot
}

function Complete-GateHandover {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$SessionId, $Handover = (Get-GateHandover))
    if ([string]::IsNullOrWhiteSpace($SessionId) -or -not (Test-HandoverOwedTo $Handover $SessionId)) { return }
    if ($PSCmdlet.ShouldProcess($script:slotHandoverTarget, $script:slotCompleteAction)) {
        Set-GateHandover -Record ([ordered]@{ from = $Handover.from; to = $Handover.to; since = $Handover.since; delivered = $true })
    }
}
