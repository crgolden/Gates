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
    $running = $verdict -eq 'RUNNING'
    $record = [ordered]@{
        repo        = $script:gateRepoName
        verdict     = $verdict
        startedAt   = $script:gateStartedAt
        completedAt = if ($running) { $null } else { (Get-Date).ToUniversalTime().ToString('o') }
        pid         = $PID
        currentStep = if ($running) { $script:gateCurrentStep } else { $null }
        currentStepStartedAt = if ($running) { $script:gateCurrentStepStartedAt } else { $null }
        slotReleased = $running -and $script:gateSlotReleased
        machine     = Get-GateVariable -Name 'COMPUTERNAME'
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
    if (-not $specs.Count) { throw "$(Get-GateSettingsPath) holds no treeExcludedPathspecs" }
    $found = Invoke-GateGit -RepoPath $RepoPath -Arguments @('rev-parse', '--git-path', 'index')
    $index = $found.Output -join ''
    if ($found.ExitCode -ne 0 -or -not $index) { throw "git rev-parse --git-path index failed in $RepoPath" }
    if (-not [IO.Path]::IsPathRooted($index)) { $index = Join-Path $RepoPath $index }
    $scratch = Get-GateScratchPath -Name ('gate-tree-' + [guid]::NewGuid().ToString('N'))
    New-GateDirectory -Path $scratch
    $copy = Join-Path $scratch 'index'
    $copyIndex = @{ GIT_INDEX_FILE = $copy }
    try {
        if (Test-GateFile -Path $index) { Copy-GateFile -Path $index -Destination $copy }
        $excluded = @($specs | ForEach-Object { ':(exclude,' + $_.Substring(2) })
        $added = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments (@('add', '-A', '--', '.') + $excluded) }
        if ($added.ExitCode -ne 0) { throw "git add -A failed in $RepoPath (exit $($added.ExitCode))" }
        $removed = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments (@('rm', '--cached', '-r', '-q', '--ignore-unmatch', '--') + $specs) }
        if ($removed.ExitCode -ne 0) { throw "git rm --cached failed in $RepoPath (exit $($removed.ExitCode))" }
        $written = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments @('write-tree') }
        $tree = $written.Output -join ''
        if ($written.ExitCode -ne 0 -or -not $tree) { throw "git write-tree failed in $RepoPath (exit $($written.ExitCode))" }
        return $tree
    } finally {
        $null = Remove-GateTree -Path $scratch
    }
}

function Get-MainWorktreeStatePath([string]$repoPath, [string]$directory, [string]$leaf) {
    $worktrees = Invoke-GateGit -RepoPath $repoPath -Arguments @('worktree', 'list', '--porcelain')
    $listing = @($worktrees.Output)
    if ($worktrees.ExitCode -ne 0 -or $listing.Count -eq 0 -or -not $listing[0].StartsWith('worktree ', [StringComparison]::Ordinal)) { return $null }
    $main = [IO.Path]::GetFullPath($listing[0].Substring('worktree '.Length)).TrimEnd('\')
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
    $leaf = "$repo.$(Get-GateVariable -Name 'COMPUTERNAME').json"
    $file = Get-MainWorktreeStatePath -repoPath $repoPath -directory $directory -leaf $leaf
    if (-not $file -or [string]::Equals([IO.Path]::GetFullPath($file), [IO.Path]::GetFullPath((Join-Path $directory $leaf)), [StringComparison]::OrdinalIgnoreCase)) { return @{} }
    if (-not (Test-GateFile -Path $file)) { return @{} }
    $loaded = Read-GateFileText -Path $file | ConvertFrom-Json -AsHashtable
    if ($loaded) { return $loaded }
    return @{}
}

function Write-GateStateFile([string]$path, [string]$json) {
    $staging = "$path.$PID.tmp"
    Write-GateFileText -Path $staging -Text $json
    for ($attempt = 1; ; $attempt++) {
        try {
            Move-GateFile -Path $staging -Destination $path
            return
        } catch [IO.IOException], [UnauthorizedAccessException] {
            if ($attempt -ge $script:gateStateWriteAttempts) {
                Remove-GateFile -Path $staging -ErrorAction SilentlyContinue
                Exit-GateFailure -Text "GATE: FAILED (could not write $path after $attempt attempts: $($_.Exception.Message))"
            }
            [Threading.Thread]::Sleep($script:gateStateWriteRetryMilliseconds)
        }
    }
}

function Get-CleanRepoRefusal([string]$repoPath) {
    $status = Invoke-GateGit -RepoPath $repoPath -Arguments @('status', '--porcelain', '--untracked-files=all')
    if ($status.ExitCode -ne 0) { return "git status failed in $repoPath (exit $($status.ExitCode)), so its uncommitted changes cannot be shown" }
    $pending = @($status.Output | Where-Object { $_.Substring(3).Trim('"') -notmatch $script:gateLeftoverPattern })
    if ($pending.Count -gt 0) { return $null }
    $head = (Invoke-GateGit -RepoPath $repoPath -Arguments @('rev-parse', 'HEAD')).Output -join ''
    $originHead = (Invoke-GateGit -RepoPath $repoPath -Arguments @('rev-parse', 'origin/HEAD')).Output -join ''
    if ($head -and [string]::Equals($head, $originHead, [StringComparison]::Ordinal)) { return $null }
    "$repoPath has no uncommitted changes and is not at origin's HEAD, and a gate runs on a clean repo only when it is checked in and pushed"
}

function Get-DefaultGateStateDirectory([string]$repoPath) {
    if ([string]::IsNullOrWhiteSpace($(Get-GateVariable 'GATE_RUN_KIND'))) { return Get-GateRecordsDirectory $repoPath }
    return Join-Path (Split-Path -Parent $repoPath) 'gates'
}

function Write-GatePhaseDuration([string]$phase) {
    if (Get-Command Write-StartupDuration -CommandType Function -ErrorAction SilentlyContinue) { Write-StartupDuration -phase $phase }
}

function Initialize-GateState([string]$repo, [string]$repoPath, [string]$directory, [string]$ProbeStep, [string]$Only) {
    if (-not [string]::IsNullOrWhiteSpace($ProbeStep)) { $script:gateProbeSteps = Get-ValidProbeStepList -ProbeStep $ProbeStep -Only $Only }
    $label = if ($null -ne $script:gateProbeSteps) { 'PROBE' } else { 'GATE' }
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
    $machine = Get-GateVariable -Name 'COMPUTERNAME'
    if ([string]::IsNullOrWhiteSpace($machine)) {
        Exit-GateFailure -Text 'GATE: FAILED (COMPUTERNAME is unset, so no gate record can be named for this machine)'
    }
    $script:gateVerdictsFile = Join-Path $directory "$repo.$machine.json"
    $script:gateRecordFile = Join-Path $directory "$repo.$machine.last.json"
    $script:gateRepoName = $repo
    $script:gateRepoPath = $repoPath
    $script:gateStartedAt = (Get-Date).ToUniversalTime().ToString('o')
    $script:gateStartedAtMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $script:gateLandingFile = Get-GateLandingFile -repoPath $repoPath -directory $directory -leaf "$repo.$machine.last.json"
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
    Save-GateRun 'RUNNING'
    Publish-GateLine -Text ("inputs fingerprint {0}" -f $script:gateFingerprint.Substring(0, 12))
    Assert-StepInputsDeclared
    Write-GatePhaseDuration -phase 'step inputs declared'
}

function Get-GateLandingFile([string]$repoPath, [string]$directory, [string]$leaf) {
    if (-not [string]::IsNullOrWhiteSpace((Get-GateVariable 'GATE_RUN_KIND'))) { return $null }
    return Get-MainWorktreeStatePath -repoPath $repoPath -directory $directory -leaf $leaf
}

function Get-ValidProbeStepList([string]$ProbeStep, [string]$Only) {
    $requested = @($ProbeStep -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $known = @($script:gateDeclaredSteps)
    $unknown = @($requested | Where-Object { $_ -cnotin $known })
    if (-not $requested.Count -or $unknown.Count) {
        Exit-GateFailure -Text "PROBE: FAILED (the step that runs the probed test is none this gate has: $(($unknown | ForEach-Object { "'$_'" }) -join ', '); its steps: $(($known | ForEach-Object { "'$_'" }) -join ', '))"
    }
    if ($requested.Count -ne 1 -or [string]::IsNullOrWhiteSpace($Only)) {
        Exit-GateFailure -Text "PROBE: FAILED (a probe runs exactly one test and holds no gate slot: -Only names one test by the file it lives in, and gate.ps1 passes the one step that runs that file to Initialize-GateState; more than one test is the full gate's work)"
    }
    return , $requested
}

function Assert-GateCanStart([string]$label, [string]$repoPath, [string]$directory) {
    if (-not (Test-GatePath -Path (Join-Path $repoPath '.git'))) {
        Exit-GateFailure -Text "${label}: FAILED ($repoPath is not a repository root)"
    }
    $refusal = Get-CleanRepoRefusal $repoPath
    if ($refusal) {
        Exit-GateFailure -Text "${label}: NOT RUN ($refusal)"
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
    Publish-GateLine -Text "PROBE: running one test, '$($Only.Trim())' of $($script:gateProbeSteps[0]); no gate record or verdict is written"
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
    $operator = [string]::IsNullOrWhiteSpace($(Get-GateVariable 'GATE_RUN_KIND'))
    $inherited = if ($operator) { Get-MainWorktreeVerdictTable -repo $repo -repoPath $repoPath -directory $directory } else { @{} }
    foreach ($step in @($inherited.Keys)) {
        if (-not $script:gateVerdicts.ContainsKey($step)) { $script:gateVerdicts[$step] = $inherited[$step] }
    }
}
