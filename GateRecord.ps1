$script:gateVerdictsFile = $null
$script:gateRecordFile = $null
$script:gateRepoPath = $null
$script:gateRepoName = $null
$script:gateStartedAt = $null
$script:gateStartedAtMs = $null
$script:gateRunRows = [Collections.Generic.List[object]]::new()
$script:gateCurrentStep = $null
$script:gateCurrentStepStartedAt = $null
$script:gateSlotReleased = $false
$script:gateStateWriteAttempts = 20
$script:gateStateWriteRetryMilliseconds = 100
$script:gateLandingFile = $null
$script:gateTree = $null
$script:gateVerdictsLeaf = '{0}.{1}.json'
$script:gateRecordLeaf = '{0}.{1}.last.json'
$script:gateStagingFormat = '{0}.{1}.tmp'
$script:gateWriteFailed = 'GATE: FAILED (could not write {0} after {1} attempts: {2})'
$script:gateTriageStateFolder = 'gates'
$script:gateTreeScratchPrefix = 'gate-tree-'
$script:gitIndexName = 'index'
$script:gitIndexPathArguments = @('rev-parse', '--git-path', $script:gitIndexName)
$script:gitAddAllArguments = @('add', '-A', '--', '.')
$script:gitUncacheArguments = @('rm', '--cached', '-r', '-q', '--ignore-unmatch', '--')
$script:gitWriteTreeArguments = @('write-tree')
$script:gitWorktreeListArguments = @('worktree', 'list', '--porcelain')
$script:gitStatusArguments = @('status', '--porcelain', '--untracked-files=all')
$script:gitHeadArguments = @('rev-parse', 'HEAD')
$script:gitOriginHeadArguments = @('rev-parse', 'origin/HEAD')
$script:gateNoPathspecs = '{0} holds no treeExcludedPathspecs'
$script:gateGitFailed = 'git {0} failed in {1} (exit {2})'
$script:gateStatusFailed = 'git status failed in {0}, so its uncommitted changes cannot be shown'
$script:gateCleanRefusal = "{0} has no uncommitted changes and is not at origin's HEAD, and a gate runs on a clean repo only when it is checked in and pushed"
$script:gateNotRepoRoot = '{0}: FAILED ({1} is not a repository root)'
$script:gateNotRun = '{0}: NOT RUN ({1})'
$script:probeUnknownStep = 'PROBE: FAILED (the step that runs the probed test is none this gate has: {0}; its steps: {1})'
$script:probeOneTest = 'PROBE: FAILED (a probe runs exactly one test and holds no gate slot: -Only names one test by the file it lives in, and gate.ps1 passes the one step that runs that file to Initialize-GateState; more than one test is the full gate''s work)'
$script:probeRunning = "PROBE: running one test, '{0}' of {1}; no gate record or verdict is written"

function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) {
    $script:gateRunRows.Add([ordered]@{ name = $name; verdict = $verdict; detail = $detail; seconds = $seconds })
}

function Get-StepDuration {
    if (-not $script:gateCurrentStepStartedAt) { return $null }
    [DateTimeOffset]::UtcNow - [DateTimeOffset]::Parse($script:gateCurrentStepStartedAt, [Globalization.CultureInfo]::InvariantCulture)
}

function Save-GateRun([string]$verdict) {
    if (-not $script:gateRecordFile) { return }
    if ((Test-GateRecordIsLanding) -and (Get-GateSupersedingLanding)) { return }
    $running = $verdict -eq $script:gateRunningVerdict
    $record = [ordered]@{
        repo        = $script:gateRepoName
        verdict     = $verdict
        startedAt   = $script:gateStartedAt
        completedAt = if ($running) { $null } else { (Get-Date).ToUniversalTime().ToString($script:gateMomentFormat) }
        pid         = $PID
        currentStep = if ($running) { $script:gateCurrentStep } else { $null }
        currentStepStartedAt = if ($running) { $script:gateCurrentStepStartedAt } else { $null }
        slotReleased = $running -and $script:gateSlotReleased
        machine     = Get-GateVariable -Name $script:machineNameVariable
        session     = (Get-GateOwner)
        fingerprint = $script:gateFingerprint
        tree        = $script:gateTree
        tools       = $script:gateToolHashes
        libraryRoot = $script:gateLibraryRoot
        repoPath    = $script:gateRepoPath
        steps       = @($script:gateRunRows)
        volatile    = @($script:gateVolatileSteps)
        carry       = $script:gateCarryDecisions
        manifest    = $script:gateManifest
    }
    Write-GateStateFile $script:gateRecordFile ($record | ConvertTo-Json -Depth 5)
}

function Get-GateTreeId([string]$RepoPath, $Settings = (Get-GateSetting)) {
    $specs = @($Settings.treeExcludedPathspecs | Where-Object { $_ })
    if (-not $specs.Count) { throw ($script:gateNoPathspecs -f (Get-GateSettingsPath)) }
    $found = Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitIndexPathArguments
    $index = $found.Output -join ''
    if ($found.ExitCode -ne 0 -or -not $index) { throw ($script:gateGitFailed -f ($script:gitIndexPathArguments -join ' '), $RepoPath, $found.ExitCode) }
    if (-not [IO.Path]::IsPathRooted($index)) { $index = Join-Path $RepoPath $index }
    $scratch = Get-GateScratchPath -Name ($script:gateTreeScratchPrefix + [guid]::NewGuid().ToString('N'))
    New-GateDirectory -Path $scratch
    $copy = Join-Path $scratch $script:gitIndexName
    $copyIndex = @{ ($script:gitIndexVariable) = $copy }
    try {
        if (Test-GateFile -Path $index) { Copy-GateFile -Path $index -Destination $copy }
        $excluded = @($specs | ForEach-Object { ':(exclude,' + $_.Substring(2) })
        $added = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments ($script:gitAddAllArguments + $excluded) }
        if ($added.ExitCode -ne 0) { throw ($script:gateGitFailed -f ($script:gitAddAllArguments -join ' '), $RepoPath, $added.ExitCode) }
        $removed = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments ($script:gitUncacheArguments + $specs) }
        if ($removed.ExitCode -ne 0) { throw ($script:gateGitFailed -f ($script:gitUncacheArguments -join ' '), $RepoPath, $removed.ExitCode) }
        $written = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitWriteTreeArguments }
        $tree = $written.Output -join ''
        if ($written.ExitCode -ne 0 -or -not $tree) { throw ($script:gateGitFailed -f ($script:gitWriteTreeArguments -join ' '), $RepoPath, $written.ExitCode) }
        return $tree
    } finally {
        $null = Remove-GateTree -Path $scratch
    }
}

$script:gateWorktreeLine = 'worktree '

function Get-GateWorktreeList([string]$RepoPath) {
    $listing = Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitWorktreeListArguments
    if ($listing.ExitCode -ne 0) { return @() }
    @($listing.Output | Where-Object { "$_".StartsWith($script:gateWorktreeLine, [StringComparison]::Ordinal) } | ForEach-Object { "$_".Substring($script:gateWorktreeLine.Length) })
}

function Get-GateUncommittedList([string]$RepoPath) {
    $status = Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitStatusArguments
    if ($status.ExitCode -ne 0) { return $null }
    $leftover = if ($script:gateLeftoverPattern) { $script:gateLeftoverPattern } else { '(?!)' }
    , @($status.Output | Where-Object { $_ } | ForEach-Object { $_.Substring(3).Trim('"') } | Where-Object { $_ -notmatch $leftover })
}

function Get-GateGitValue([string]$RepoPath, [string[]]$Arguments) {
    $found = Invoke-GateGit -RepoPath $RepoPath -Arguments $Arguments
    if ($found.ExitCode -ne 0) { return $null }
    $value = ($found.Output -join '').Trim()
    if ($value) { return $value }
    return $null
}

function Get-MainWorktreeStatePath([string]$repoPath, [string]$directory, [string]$leaf) {
    $listing = @(Get-GateWorktreeList -RepoPath $repoPath)
    if ($listing.Count -eq 0) { return $null }
    $main = [IO.Path]::GetFullPath($listing[0]).TrimEnd('\')
    $here = [IO.Path]::GetFullPath($repoPath).TrimEnd('\')
    if ($main -eq $here) { return [IO.Path]::Combine($directory, $leaf) }
    if ([string]::Equals([IO.Path]::GetFullPath($directory).TrimEnd('\'), (Get-GateRecordsDirectory $here).TrimEnd('\'), [StringComparison]::OrdinalIgnoreCase)) {
        return [IO.Path]::Combine((Get-GateRecordsDirectory $main), $leaf)
    }
    $relative = [IO.Path]::GetRelativePath((Split-Path -Parent $here), [IO.Path]::GetFullPath($directory))
    if ([IO.Path]::IsPathRooted($relative) -or $relative -eq '..' -or $relative.StartsWith('..\', [StringComparison]::Ordinal)) { return $null }
    [IO.Path]::Combine((Split-Path -Parent $main), $relative, $leaf)
}

function Get-MainWorktreeVerdictTable([string]$repo, [string]$repoPath, [string]$directory) {
    $leaf = $script:gateVerdictsLeaf -f $repo, (Get-GateVariable -Name $script:machineNameVariable)
    $file = Get-MainWorktreeStatePath -repoPath $repoPath -directory $directory -leaf $leaf
    if (-not $file -or [string]::Equals([IO.Path]::GetFullPath($file), [IO.Path]::GetFullPath((Join-Path $directory $leaf)), [StringComparison]::OrdinalIgnoreCase)) { return @{} }
    if (-not (Test-GateFile -Path $file)) { return @{} }
    $loaded = Read-GateFileText -Path $file | ConvertFrom-Json -AsHashtable
    if ($loaded) { return $loaded }
    return @{}
}

function Write-GateStateFile([string]$path, [string]$json) {
    $staging = $script:gateStagingFormat -f $path, $PID
    Write-GateFileText -Path $staging -Text $json
    for ($attempt = 1; ; $attempt++) {
        try {
            Move-GateFile -Path $staging -Destination $path
            return
        } catch [IO.IOException], [UnauthorizedAccessException] {
            if ($attempt -ge $script:gateStateWriteAttempts) {
                Remove-GateFile -Path $staging -ErrorAction SilentlyContinue
                Exit-GateFailure -Text ($script:gateWriteFailed -f $path, $attempt, $_.Exception.Message)
            }
            [Threading.Thread]::Sleep($script:gateStateWriteRetryMilliseconds)
        }
    }
}

function Get-CleanRepoRefusal([string]$repoPath) {
    $pending = Get-GateUncommittedList -RepoPath $repoPath
    if ($null -eq $pending) { return $script:gateStatusFailed -f $repoPath }
    if (@($pending).Count -gt 0) { return $null }
    $head = (Invoke-GateGit -RepoPath $repoPath -Arguments $script:gitHeadArguments).Output -join ''
    $originHead = (Invoke-GateGit -RepoPath $repoPath -Arguments $script:gitOriginHeadArguments).Output -join ''
    if ($head -and [string]::Equals($head, $originHead, [StringComparison]::Ordinal)) { return $null }
    $script:gateCleanRefusal -f $repoPath
}

function Get-DefaultGateStateDirectory([string]$repoPath) {
    if ([string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable))) { return Get-GateRecordsDirectory $repoPath }
    return Join-Path (Split-Path -Parent $repoPath) $script:gateTriageStateFolder
}

function Write-GatePhaseDuration([string]$phase) {
    if (Get-Command Write-StartupDuration -CommandType Function -ErrorAction SilentlyContinue) { Write-StartupDuration -phase $phase }
}

function Initialize-GateState([string]$repo, [string]$repoPath, [string]$directory, [string]$ProbeStep, [string]$Only) {
    if (-not [string]::IsNullOrWhiteSpace($ProbeStep)) { $script:gateProbeSteps = Get-ValidProbeStepList -ProbeStep $ProbeStep -Only $Only }
    $label = if ($null -ne $script:gateProbeSteps) { $script:probeLabel } else { $script:gateLabel }
    if ([string]::IsNullOrWhiteSpace($directory)) { $directory = Get-DefaultGateStateDirectory $repoPath }
    Assert-GateCanStart -label $label -repoPath $repoPath -directory $directory
    Write-GatePhaseDuration -phase 'clean-repo check'
    if ($null -ne $script:gateProbeSteps) {
        Initialize-ProbeState -repo $repo -repoPath $repoPath -directory $directory -Only $Only
        return
    }
    $script:gateSlot = Enter-GateSlotForGate $repo
    Set-GateMachineEnvironment -Repo $repo
    New-GateDirectory -Path $directory
    $machine = Get-GateVariable -Name $script:machineNameVariable
    if ([string]::IsNullOrWhiteSpace($machine)) {
        Exit-GateFailure -Text "GATE: FAILED ($($script:machineNameVariable) is unset, so no gate record can be named for this machine)"
    }
    $recordLeaf = $script:gateRecordLeaf -f $repo, $machine
    $script:gateVerdictsFile = Join-Path $directory ($script:gateVerdictsLeaf -f $repo, $machine)
    $script:gateRecordFile = Join-Path $directory $recordLeaf
    $script:gateRepoName = $repo
    $script:gateRepoPath = $repoPath
    $script:gateStartedAt = (Get-Date).ToUniversalTime().ToString($script:gateMomentFormat)
    $script:gateStartedAtMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $script:gateLandingFile = Get-GateLandingFile -repoPath $repoPath -directory $directory -leaf $recordLeaf
    Read-PreviousGateRun
    Invoke-OriginFastForward $repoPath
    Write-GatePhaseDuration -phase 'origin fast-forward'
    try { $script:gateTree = Get-GateTreeId -RepoPath $repoPath } catch { Exit-GateFailure -Text "GATE: FAILED (the tree id could not be taken: $($_.Exception.Message))" }
    Write-GatePhaseDuration -phase 'tree id'
    $script:gateManifest = Get-GateManifest $repoPath
    Write-GatePhaseDuration -phase 'manifest'
    $script:gateToolHashes = Get-GateToolManifest
    Write-GatePhaseDuration -phase 'tool hashes'
    $script:gateFingerprint = Get-GateFingerprint -repoPath $repoPath -manifest $script:gateManifest -tools $script:gateToolHashes
    Import-GateVerdictState -repo $repo -repoPath $repoPath -directory $directory
    Save-GateRun $script:gateRunningVerdict
    Publish-GateLine -Text ("inputs fingerprint {0}" -f $script:gateFingerprint.Substring(0, 12))
    Assert-StepInputsDeclared
    Write-GatePhaseDuration -phase 'step inputs declared'
}

function Get-GateLandingFile([string]$repoPath, [string]$directory, [string]$leaf) {
    if (-not [string]::IsNullOrWhiteSpace((Get-GateVariable $script:gateRunKindVariable))) { return $null }
    return Get-MainWorktreeStatePath -repoPath $repoPath -directory $directory -leaf $leaf
}

function Get-ValidProbeStepList([string]$ProbeStep, [string]$Only) {
    $requested = @($ProbeStep -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $known = @($script:gateDeclaredSteps)
    $unknown = @($requested | Where-Object { $_ -cnotin $known })
    if (-not $requested.Count -or $unknown.Count) {
        Exit-GateFailure -Text ($script:probeUnknownStep -f (Format-GateStepList $unknown), (Format-GateStepList $known))
    }
    if ($requested.Count -ne 1 -or [string]::IsNullOrWhiteSpace($Only)) {
        Exit-GateFailure -Text $script:probeOneTest
    }
    return , $requested
}

function Format-GateStepList([string[]]$Steps) {
    ($Steps | ForEach-Object { "'$_'" }) -join ', '
}

function Assert-GateCanStart([string]$label, [string]$repoPath, [string]$directory) {
    if (-not (Test-GatePath -Path (Join-Path $repoPath $script:gitFolder))) {
        Exit-GateFailure -Text ($script:gateNotRepoRoot -f $label, $repoPath)
    }
    $refusal = Get-CleanRepoRefusal $repoPath
    if ($refusal) {
        Exit-GateFailure -Text ($script:gateNotRun -f $label, $refusal)
    }
}

function Initialize-ProbeState([string]$repo, [string]$repoPath, [string]$directory, [string]$Only) {
    $script:gateSlot = $null
    $script:gateProbeLock = Enter-SessionProbeLock
    $script:gateRepoName = $repo
    $script:gateRepoPath = $repoPath
    Invoke-OriginFastForward $repoPath
    $script:gateManifest = Get-GateManifest $repoPath
    Write-GatePhaseDuration -phase 'manifest'
    $script:gateToolHashes = Get-GateToolManifest
    Write-GatePhaseDuration -phase 'tool hashes'
    New-GateDirectory -Path $directory
    Publish-GateLine -Text ($script:probeRunning -f $Only.Trim(), $script:gateProbeSteps[0])
}

function Read-PreviousGateRun {
    if (-not (Test-GateFile -Path $script:gateRecordFile)) { return }
    try {
        $previous = Read-GateFileText -Path $script:gateRecordFile | ConvertFrom-Json -AsHashtable
        $script:gatePreviousManifest = $previous['manifest']
        $script:gatePreviousToolHashes = $previous['tools']
    } catch { $script:gatePreviousManifest = $null; $script:gatePreviousToolHashes = $null }
}

function Import-GateVerdictState([string]$repo, [string]$repoPath, [string]$directory) {
    if (Test-GatePath -Path $script:gateVerdictsFile) {
        $loaded = Read-GateFileText -Path $script:gateVerdictsFile | ConvertFrom-Json -AsHashtable
        if ($loaded) { $script:gateVerdicts = $loaded }
    }
    $operator = [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable))
    $inherited = if ($operator) { Get-MainWorktreeVerdictTable -repo $repo -repoPath $repoPath -directory $directory } else { @{} }
    foreach ($step in @($inherited.Keys)) {
        if (-not $script:gateVerdicts.ContainsKey($step)) { $script:gateVerdicts[$step] = $inherited[$step] }
    }
}
