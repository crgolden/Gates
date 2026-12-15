Set-StrictMode -Version Latest
$script:gateVerdictsFile = $null
$script:gateRecordFile = $null
$script:gateRepoPath = $null
$script:gateRepoName = $null
$script:gateStartedAt = $null
$script:gateStartedAtMs = $null
$script:gateProcessStartedAt = $null
$script:gateRunRows = [Collections.Generic.List[object]]::new()
$script:gateCurrentStep = $null
$script:gateCurrentStepStartedAt = $null
$script:gateSlotReleased = $false
$script:gateLandingFile = $null
$script:gateTree = $null
$script:gateVerdictsLeaf = '{0}.{1}.json'
$script:gateRecordLeaf = '{0}.{1}.last.json'
$script:gateStagingFormat = '{0}.{1}.tmp'
$script:gateWriteFailed = 'GATE: FAILED (could not write {0}: {1}; a process that opens a record without delete sharing makes its replace fail, so that reader breaks the record contract in SCHEMA.md)'
$script:gateTreeScratchPrefix = 'gate-tree-'
$script:gitIndexName = 'index'
$script:gitIndexPathArguments = @('rev-parse', '--git-path', $script:gitIndexName)
$script:gitAddAllArguments = @('add', '-A', '--', '.')
$script:gitForceOption = '-f'
$script:gitUncacheArguments = @('rm', '--cached', '-r', '-q', $script:gitForceOption, '--ignore-unmatch', '--')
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
$script:recordJsonDepth = 5
$script:gitArgumentJoin = ' '
$script:scratchGuidFormat = 'N'
$script:excludePathspecPrefix = ':(exclude,'
$script:magicPathspecWidth = 2
$script:statusCodeWidth = 3
$script:statusPathQuote = '"'
$script:mainWorktreeIndex = 0
$script:parentFolderName = '..'
$script:parentFolderPrefix = '..\'
$script:noMachineLine = 'GATE: FAILED ({0} is unset, so no gate record can be named for this machine)'
$script:noTreeLine = 'GATE: FAILED (the tree id could not be taken: {0})'
$script:fingerprintLine = 'inputs fingerprint {0}'
$script:fingerprintShownStart = 0
$script:fingerprintShownLength = 12
$script:probeStepSeparator = ','
$script:soleProbeStep = 1
$script:stepListItemFormat = "'{0}'"
$script:stepListJoin = ', '
$script:previousManifestKey = 'manifest'
$script:previousToolsKey = 'tools'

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
        processStartedAt = $script:gateProcessStartedAt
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
    Write-GateStateFile $script:gateRecordFile ($record | ConvertTo-Json -Depth $script:recordJsonDepth)
}

function Get-GateTreeId([string]$RepoPath, [Collections.IDictionary]$Settings = (Get-GateSetting)) {
    $specs = @($Settings[$script:settingExcludedPathspecsKey] | Where-Object { $_ })
    if (-not $specs.Count) { throw ($script:gateNoPathspecs -f (Get-GateSettingsPath)) }
    $found = Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitIndexPathArguments
    $index = $found.Output -join [string]::Empty
    if ($found.ExitCode -ne $script:commandSucceeded -or -not $index) { throw ($script:gateGitFailed -f ($script:gitIndexPathArguments -join $script:gitArgumentJoin), $RepoPath, $found.ExitCode) }
    if (-not [IO.Path]::IsPathRooted($index)) { $index = Join-Path $RepoPath $index }
    $scratch = Get-GateScratchPath -Name ($script:gateTreeScratchPrefix + [guid]::NewGuid().ToString($script:scratchGuidFormat))
    New-GateDirectory -Path $scratch
    $copy = Join-Path $scratch $script:gitIndexName
    $copyIndex = @{ ($script:gitIndexVariable) = $copy }
    try {
        if (Test-GateFile -Path $index) { Copy-GateFile -Path $index -Destination $copy }
        $excluded = @($specs | ForEach-Object { $script:excludePathspecPrefix + $_.Substring($script:magicPathspecWidth) })
        $added = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments ($script:gitAddAllArguments + $excluded) }
        if ($added.ExitCode -ne $script:commandSucceeded) { throw ($script:gateGitFailed -f ($script:gitAddAllArguments -join $script:gitArgumentJoin), $RepoPath, $added.ExitCode) }
        $removed = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments ($script:gitUncacheArguments + $specs) }
        if ($removed.ExitCode -ne $script:commandSucceeded) { throw ($script:gateGitFailed -f ($script:gitUncacheArguments -join $script:gitArgumentJoin), $RepoPath, $removed.ExitCode) }
        $written = Use-GateVariable -Environment $copyIndex -Body { Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitWriteTreeArguments }
        $tree = $written.Output -join [string]::Empty
        if ($written.ExitCode -ne $script:commandSucceeded -or -not $tree) { throw ($script:gateGitFailed -f ($script:gitWriteTreeArguments -join $script:gitArgumentJoin), $RepoPath, $written.ExitCode) }
        return $tree
    } finally {
        $null = Remove-GateTree -Path $scratch
    }
}

$script:gateWorktreeLine = 'worktree '

function Get-GateWorktreeList([string]$RepoPath) {
    $listing = Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitWorktreeListArguments
    if ($listing.ExitCode -ne $script:commandSucceeded) { return @() }
    @($listing.Output | Where-Object { "$_".StartsWith($script:gateWorktreeLine, [StringComparison]::Ordinal) } | ForEach-Object { "$_".Substring($script:gateWorktreeLine.Length) })
}

function Get-GateUncommittedList([string]$RepoPath) {
    $status = Invoke-GateGit -RepoPath $RepoPath -Arguments $script:gitStatusArguments
    if ($status.ExitCode -ne $script:commandSucceeded) { return $null }
    , @($status.Output | Where-Object { $_ } | ForEach-Object { $_.Substring($script:statusCodeWidth).Trim($script:statusPathQuote) } | Where-Object { $_ -notmatch $script:gateLeftoverPattern })
}

function Get-GateGitValue([string]$RepoPath, [string[]]$Arguments) {
    $found = Invoke-GateGit -RepoPath $RepoPath -Arguments $Arguments
    if ($found.ExitCode -ne $script:commandSucceeded) { return $null }
    $value = ($found.Output -join [string]::Empty).Trim()
    if ($value) { return $value }
    return $null
}

function Get-MainWorktreeStatePath([string]$repoPath, [string]$directory, [string]$leaf) {
    $listing = @(Get-GateWorktreeList -RepoPath $repoPath)
    if (-not $listing.Count) { return $null }
    $main = [IO.Path]::GetFullPath($listing[$script:mainWorktreeIndex]).TrimEnd('\')
    $here = [IO.Path]::GetFullPath($repoPath).TrimEnd('\')
    if ($main -eq $here) { return [IO.Path]::Combine($directory, $leaf) }
    if ([string]::Equals([IO.Path]::GetFullPath($directory).TrimEnd('\'), (Get-GateRecordsDirectory $here).TrimEnd('\'), [StringComparison]::OrdinalIgnoreCase)) {
        return [IO.Path]::Combine((Get-GateRecordsDirectory $main), $leaf)
    }
    $relative = [IO.Path]::GetRelativePath((Split-Path -Parent $here), [IO.Path]::GetFullPath($directory))
    if ([IO.Path]::IsPathRooted($relative) -or $relative -eq $script:parentFolderName -or $relative.StartsWith($script:parentFolderPrefix, [StringComparison]::Ordinal)) { return $null }
    [IO.Path]::Combine((Split-Path -Parent $main), $relative, $leaf)
}

function Get-MainWorktreeVerdictTable([string]$repo, [string]$repoPath, [string]$directory) {
    $leaf = $script:gateVerdictsLeaf -f $repo, (Get-GateVariable -Name $script:machineNameVariable)
    $file = Get-MainWorktreeStatePath -repoPath $repoPath -directory $directory -leaf $leaf
    if (-not $file -or [string]::Equals([IO.Path]::GetFullPath($file), [IO.Path]::GetFullPath((Join-Path $directory $leaf)), [StringComparison]::OrdinalIgnoreCase)) { return @{} }
    if (-not (Test-GateFile -Path $file)) { return @{} }
    ConvertTo-StepVerdictTable -Parsed (Read-GateSharedText -Path $file | ConvertFrom-Json -AsHashtable)
}

function Write-GateStagedFile([string]$Path, [string]$Text) {
    $staging = $script:gateStagingFormat -f $Path, $PID
    Write-GateFileText -Path $staging -Text $Text
    try {
        if (Test-GateFile -Path $Path) { Move-GateFileOver -Path $staging -Destination $Path }
        else { Move-GateFile -Path $staging -Destination $Path }
    }
    catch {
        Remove-GateFile -Path $staging -ErrorAction SilentlyContinue
        throw
    }
}

function Write-GateStateFile([string]$path, [string]$json) {
    try { Write-GateStagedFile -Path $path -Text $json }
    catch [IO.IOException], [UnauthorizedAccessException] {
        Exit-GateFailure -Text ($script:gateWriteFailed -f $path, $_.Exception.Message)
    }
}

function Get-CleanRepoRefusal([string]$repoPath) {
    $pending = Get-GateUncommittedList -RepoPath $repoPath
    if ($null -eq $pending) { return $script:gateStatusFailed -f $repoPath }
    if (@($pending).Count) { return $null }
    $head = (Invoke-GateGit -RepoPath $repoPath -Arguments $script:gitHeadArguments).Output -join [string]::Empty
    $originHead = (Invoke-GateGit -RepoPath $repoPath -Arguments $script:gitOriginHeadArguments).Output -join [string]::Empty
    if ($head -and [string]::Equals($head, $originHead, [StringComparison]::Ordinal)) { return $null }
    $script:gateCleanRefusal -f $repoPath
}

function Get-DefaultGateStateDirectory([string]$repoPath) {
    Get-GateRecordsDirectory $repoPath
}

function Initialize-GateState([string]$repo, [string]$repoPath, [string]$directory, [string]$ProbeStep, [string]$Only) {
    if (-not [string]::IsNullOrWhiteSpace($ProbeStep)) { $script:gateProbeSteps = Get-ValidProbeStepList -ProbeStep $ProbeStep -Only $Only }
    $label = if ($null -ne $script:gateProbeSteps) { $script:probeLabel } else { $script:gateLabel }
    if ([string]::IsNullOrWhiteSpace($directory)) { $directory = Get-DefaultGateStateDirectory $repoPath }
    Assert-GateCanStart -label $label -repoPath $repoPath -directory $directory
    if ($null -ne $script:gateProbeSteps) {
        Initialize-ProbeState -repo $repo -repoPath $repoPath -directory $directory -Only $Only
        return
    }
    $script:gateSlot = Enter-GateSlotForGate $repo
    Set-GateMachineEnvironment -Repo $repo
    New-GateDirectory -Path $directory
    $machine = Get-GateVariable -Name $script:machineNameVariable
    if ([string]::IsNullOrWhiteSpace($machine)) {
        Exit-GateFailure -Text ($script:noMachineLine -f $script:machineNameVariable)
    }
    $recordLeaf = $script:gateRecordLeaf -f $repo, $machine
    $script:gateVerdictsFile = Join-Path $directory ($script:gateVerdictsLeaf -f $repo, $machine)
    $script:gateRecordFile = Join-Path $directory $recordLeaf
    $script:gateRepoName = $repo
    $script:gateRepoPath = $repoPath
    $script:gateStartedAt = (Get-Date).ToUniversalTime().ToString($script:gateMomentFormat)
    $script:gateStartedAtMs = [DateTimeOffset]::UtcNow.ToUnixTimeMilliseconds()
    $script:gateProcessStartedAt = Get-GateProcessStart -ProcessId $PID
    $script:gateLandingFile = Get-GateLandingFile -repoPath $repoPath -directory $directory -leaf $recordLeaf
    Read-PreviousGateRun
    Invoke-OriginFastForward $repoPath
    try { $script:gateTree = Get-GateTreeId -RepoPath $repoPath } catch { Exit-GateFailure -Text ($script:noTreeLine -f $_.Exception.Message) }
    $script:gateManifest = Get-GateManifest $repoPath
    $script:gateToolHashes = Get-GateToolManifest
    $script:gateFingerprint = Get-GateFingerprint -repoPath $repoPath -manifest $script:gateManifest -tools $script:gateToolHashes
    Import-GateVerdictState -repo $repo -repoPath $repoPath -directory $directory
    Save-GateRun $script:gateRunningVerdict
    Publish-GateLine -Text ($script:fingerprintLine -f $script:gateFingerprint.Substring($script:fingerprintShownStart, $script:fingerprintShownLength))
    Assert-StepInputsDeclared
}

function Get-GateLandingFile([string]$repoPath, [string]$directory, [string]$leaf) {
    if (-not [string]::IsNullOrWhiteSpace((Get-GateVariable $script:gateRunKindVariable))) { return $null }
    return Get-MainWorktreeStatePath -repoPath $repoPath -directory $directory -leaf $leaf
}

function Get-ValidProbeStepList([string]$ProbeStep, [string]$Only) {
    $requested = @($ProbeStep -split $script:probeStepSeparator | ForEach-Object { $_.Trim() } | Where-Object { $_ })
    $known = @($script:gateDeclaredSteps)
    $unknown = @($requested | Where-Object { $_ -cnotin $known })
    if (-not $requested.Count -or $unknown.Count) {
        Exit-GateFailure -Text ($script:probeUnknownStep -f (Format-GateStepList $unknown), (Format-GateStepList $known))
    }
    if ($requested.Count -ne $script:soleProbeStep -or [string]::IsNullOrWhiteSpace($Only)) {
        Exit-GateFailure -Text $script:probeOneTest
    }
    return , $requested
}

function Format-GateStepList([string[]]$Steps) {
    ($Steps | ForEach-Object { $script:stepListItemFormat -f $_ }) -join $script:stepListJoin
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
    $script:gateToolHashes = Get-GateToolManifest
    New-GateDirectory -Path $directory
    $probeStep, $null = $script:gateProbeSteps
    Publish-GateLine -Text ($script:probeRunning -f $Only.Trim(), $probeStep)
}

function Read-PreviousGateRun {
    if (-not (Test-GateFile -Path $script:gateRecordFile)) { return }
    try {
        $previous = Read-GateSharedText -Path $script:gateRecordFile | ConvertFrom-Json -AsHashtable
        $script:gatePreviousManifest = $previous[$script:previousManifestKey]
        $script:gatePreviousToolHashes = $previous[$script:previousToolsKey]
    } catch { $script:gatePreviousManifest = $null; $script:gatePreviousToolHashes = $null }
}

function Import-GateVerdictState([string]$repo, [string]$repoPath, [string]$directory) {
    if (Test-GatePath -Path $script:gateVerdictsFile) {
        $script:gateVerdicts = ConvertTo-StepVerdictTable -Parsed (Read-GateSharedText -Path $script:gateVerdictsFile | ConvertFrom-Json -AsHashtable)
    }
    $operator = [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable))
    $inherited = if ($operator) { Get-MainWorktreeVerdictTable -repo $repo -repoPath $repoPath -directory $directory } else { @{} }
    foreach ($step in @($inherited.Keys)) {
        if (-not $script:gateVerdicts.ContainsKey($step)) { $script:gateVerdicts[$step] = $inherited[$step] }
    }
}
