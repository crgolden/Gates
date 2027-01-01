Set-StrictMode -Version Latest
$script:stateRootUnnamed = '{0} names no folder in the process or User environment, so there is nowhere to keep the gate slot, queue and records: set it to a folder in this account''s temp tree'
$script:gateSlotOwnerFormat = 'gate {0} ({1}, owner {2})'
$script:gateSlotHolderFormat = '{0}, pid {1}, since {2}'
$script:gateSlotHeldRefusal = "this account's gate slot is held by {0}; one gate at a time per account"
$script:gateRecordsFolder = 'records'
$script:gateSlotTokenVariable = 'GATE_SLOT_TOKEN'
$script:probeLockHeldVariable = 'GATE_PROBE_LOCK_HELD'
$script:probeLockHeldValue = '1'
$script:gateSlotName = 'gate-slot'
$script:slotRecordSuffix = '.json'
$script:slotLockSuffix = '.lock'
$script:gateQueueFile = 'gate-queue.json'
$script:gateSlotHolderKeys = @('owner', 'token', 'pid', 'processStartedAt', 'acquiredAt')
$script:gateQueueEntryKeys = @('sessionId', 'repo', 'joinedAt', 'pid', 'processStartedAt', 'headSince')
$script:gateHandoverFile = 'gate-handover.json'
$script:gateHandoverKeys = @('from', 'to', 'since', 'delivered')
$script:gateSlot = $null
$script:probeLockPrefix = 'probe-'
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
$script:gateQueueCommandVariable = 'GATE_QUEUE_COMMAND'
$script:queueCommandUnnamed = '{0} names no program: set it to a JSON array holding a program and its arguments'
$script:queueCommandUnanswered = "GATE QUEUE: the queue command gave no order for '{0}' ({1}), so this account's own queue file decides"
$script:queueActionList = 'list'
$script:queueActionJoin = 'join'
$script:queueActionLeave = 'leave'
$script:queueActionExpire = 'expire'
$script:queueActionStart = 'start'
$script:queueActionHandOver = 'hand-over'
$script:queueOptionSession = '--session'
$script:queueOptionRepository = '--repository'
$script:queueOptionHeadSince = '--head-since'
$script:queueCommandSucceeded = 0
$script:queueAnswerQueueKey = 'queue'
$script:queueAnswerActiveKey = 'active'
$script:queueAnswerWaitingKey = 'waiting'
$script:queueRunSessionKey = 'sessionId'
$script:queueRunRepositoryKey = 'repository'
$script:queueRunJoinedKey = 'joinedAt'
$script:queueRunHeadKey = 'headSince'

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
    if ([string]::IsNullOrWhiteSpace($named)) { throw ($script:stateRootUnnamed -f $script:gateStateVariable) }
    return ConvertTo-GateLongPath -Path (Expand-GateVariableText -Text $named)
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

function Get-GateSlotHolderText([string]$Name = $script:gateSlotName) {
    $current = Get-GateSlotHolder -Name $Name
    if ($current) { return $script:gateSlotHolderFormat -f $current.owner, $current.pid, $current.acquiredAt }
    return $script:noHolderRecord
}

function Enter-GateSlot([string]$Owner, [string]$Name = $script:gateSlotName, [switch]$Wait) {
    $directory = Get-GateSlotDirectory
    New-GateDirectory -Path $directory
    $lock = Join-Path $directory ($Name + $script:slotLockSuffix)
    $stream = Open-GateLockFile -Path $lock
    if ($null -eq $stream) { return $null }
    try { $taken = Lock-GateFile -Stream $stream }
    catch {
        $stream.Dispose()
        throw
    }
    if (-not $taken) {
        if (-not $Wait) {
            $stream.Dispose()
            return $null
        }
        try { Wait-GateFileLock -Stream $stream }
        catch {
            $stream.Dispose()
            throw
        }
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

function Get-GateQueueCommand {
    $named = Get-GateVariable -Name $script:gateQueueCommandVariable
    if ([string]::IsNullOrWhiteSpace($named)) { return }
    $parts = @($named | ConvertFrom-Json | Where-Object { -not [string]::IsNullOrWhiteSpace([string]$_) } | ForEach-Object { Expand-GateVariableText -Text ([string]$_) })
    if (-not $parts.Count) { throw ($script:queueCommandUnnamed -f $script:gateQueueCommandVariable) }
    return $parts
}

function ConvertFrom-GateQueueAnswer([string[]]$Output) {
    $answer = $Output -join [Environment]::NewLine | ConvertFrom-Json -AsHashtable -DateKind String
    if ($answer -isnot [Collections.IDictionary] -or $answer[$script:queueAnswerQueueKey] -isnot [Collections.IDictionary]) { return $null }
    return $answer[$script:queueAnswerQueueKey]
}

function Save-GateQueueAnswer([Collections.IDictionary]$Order) {
    $known = @{}
    foreach ($entry in (Get-GateQueue -IsLive { $true })) { $known[[string]$entry.sessionId] = $entry }
    $entries = @(foreach ($run in @($Order[$script:queueAnswerWaitingKey] | Where-Object { $_ })) {
        $held = $known[[string]$run[$script:queueRunSessionKey]]
        [pscustomobject]@{ sessionId = $run[$script:queueRunSessionKey]; repo = $run[$script:queueRunRepositoryKey]; joinedAt = $run[$script:queueRunJoinedKey]
            pid = $(if ($held) { $held.pid }); processStartedAt = $(if ($held) { $held.processStartedAt }); headSince = $run[$script:queueRunHeadKey] }
    })
    Set-GateQueue -Entries $entries
}

function Send-GateQueueAction([string]$Action, [string[]]$Arguments = @()) {
    $command = @(Get-GateQueueCommand)
    if (-not $command.Count) { return $null }
    $program, $given = $command
    $order = $null
    try {
        $ran = Invoke-GateCommand -Command $program -Arguments @(@($given | Where-Object { $_ }) + $Action + $Arguments)
        $reason = $ran.Output -join [Environment]::NewLine
        if ($ran.ExitCode -eq $script:queueCommandSucceeded) { $order = ConvertFrom-GateQueueAnswer -Output $ran.Output }
    }
    catch { $reason = $_.Exception.Message }
    if ($null -eq $order) {
        Publish-GateLine -Text ($script:queueCommandUnanswered -f $Action, $reason)
        return $null
    }
    Save-GateQueueAnswer -Order $order
    return $order
}

function Update-GateQueue {
    [CmdletBinding(SupportsShouldProcess)]
    param([scriptblock]$IsLive = { param($entry) Test-GateQueueEntryLive -Entry $entry })
    if (-not @(Get-GateQueueCommand).Count) { return }
    if (-not $PSCmdlet.ShouldProcess($script:slotQueueTarget, $script:slotSetAction)) { return }
    foreach ($ended in @(Get-GateQueue -IsLive { $true } | Where-Object { -not (& $IsLive $_) })) {
        $null = Send-GateQueueAction -Action $script:queueActionLeave -Arguments @($script:queueOptionSession, $ended.sessionId)
    }
    $order = Send-GateQueueAction -Action $script:queueActionList
    if ($null -ne $order -and $order[$script:queueAnswerActiveKey] -and -not (Get-GateSlotHolder)) { $null = Send-GateQueueAction -Action $script:queueActionHandOver }
}

function Get-GateQueuePlace([object[]]$Queue, [string]$SessionId) {
    $place = $script:slotNotQueued
    foreach ($entry in @($Queue)) {
        $place++
        if ([string]::Equals([string]$entry.sessionId, $SessionId, [StringComparison]::OrdinalIgnoreCase)) { return $place }
    }
    return $script:slotNotQueued
}

function Join-GateQueue([string]$SessionId, [string]$Repo, $ProcessId,
        [scriptblock]$IsLive = { param($entry) Test-GateQueueEntryLive -Entry $entry }) {
    if ([string]::IsNullOrWhiteSpace($SessionId)) { throw ($script:queueNoOwner -f $script:gateOwnerVariable) }
    $parsed = ConvertTo-GateProcessId -Value $ProcessId
    $started = if ($null -ne $parsed) { Get-GateProcessStart -ProcessId $parsed } else { $null }
    if ($null -eq $started) {
        throw ($script:queueNoProcess -f $script:gateOwnerProcessVariable, $ProcessId)
    }
    $queue = [Collections.Generic.List[object]]::new()
    foreach ($entry in (Get-GateQueue -IsLive $IsLive)) { $queue.Add($entry) }
    $at = Get-GateQueuePlace -Queue $queue.ToArray() -SessionId $SessionId
    if (-not $at) {
        $queue.Add([pscustomobject]@{ sessionId = $SessionId; repo = $Repo; joinedAt = [DateTimeOffset]::UtcNow.ToString($script:gateMomentFormat); pid = $parsed; processStartedAt = $started })
        $at = $queue.Count
    }
    Set-GateQueue -Entries $queue.ToArray()
    $order = Send-GateQueueAction -Action $script:queueActionJoin -Arguments @($script:queueOptionSession, $SessionId, $script:queueOptionRepository, $Repo)
    if ($null -eq $order) { return $at }
    return Get-GateQueuePlace -Queue @(Get-GateQueue -IsLive $IsLive) -SessionId $SessionId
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
    Update-GateQueue -IsLive $IsLive
    $queue = @(Get-GateQueue -IsLive $IsLive)
    if (-not $queue.Count) { return $null }
    $resolved = @(Resolve-GateQueueHead -Queue $queue -Now $Now -Expiry $Expiry)
    $head, $null = $resolved
    $queueHead, $null = $queue
    if ($resolved.Count -ne $queue.Count -or [string]$head.headSince -ne [string]$queueHead.headSince) { Set-GateQueue -Entries $resolved }
    foreach ($passed in ($queue | Select-Object -First ($queue.Count - $resolved.Count))) {
        $order = Send-GateQueueAction -Action $script:queueActionExpire -Arguments @($script:queueOptionSession, $passed.sessionId, $script:queueOptionHeadSince, $passed.headSince)
        if ($null -ne $order) { $resolved = @(Get-GateQueue -IsLive $IsLive) }
    }
    $head, $null = $resolved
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
        $null = Send-GateQueueAction -Action $script:queueActionLeave -Arguments @($script:queueOptionSession, $SessionId)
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
    $order = Send-GateQueueAction -Action $script:queueActionHandOver
    $queue = @(Get-GateQueue -IsLive $IsLive)
    if (-not $queue.Count) { return }
    $head = $queue[$script:slotFirstIndex]
    $since = if ($null -ne $order -and $head.headSince) { $head.headSince } else { $Now.ToString($script:gateMomentFormat) }
    $next = Copy-GateQueueEntry -Entry $head -HeadSince $since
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
    try { $slot = Enter-GateSlot -Owner ($script:gateSlotOwnerFormat -f $Repo, (Get-GateAccountName), (Get-GateOwner)) }
    catch {
        return [pscustomobject]@{ Slot = $null; Note = $null
            Refusal = ($script:slotUnopenable -f (Get-GateSlotDirectory), $_.Exception.Message) }
    }
    if ($null -eq $slot) {
        return [pscustomobject]@{ Slot = $null; Note = $null
            Refusal = $script:gateSlotHeldRefusal -f (Get-GateSlotHolderText) }
    }
    $started = @($script:queueOptionRepository, $Repo)
    if (Get-GateOwner) { $started += @($script:queueOptionSession, (Get-GateOwner)) }
    if ($null -eq (Send-GateQueueAction -Action $script:queueActionStart -Arguments $started)) { Remove-FromGateQueue -SessionId (Get-GateOwner) }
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
