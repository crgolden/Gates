Set-StrictMode -Version Latest
$script:gateOriginModule = Split-Path -Leaf $PSCommandPath
$script:originRemote = 'origin'
$script:originRemotePrefix = "$($script:originRemote)/"
$script:originQuietEnvironment = @{ GIT_TERMINAL_PROMPT = '0'; GCM_INTERACTIVE = 'never' }
$script:originFetchArguments = @('fetch', '--quiet', $script:originRemote)
$script:originDefaultArguments = @('symbolic-ref', '--quiet', '--short', "refs/remotes/$($script:originRemote)/HEAD")
$script:originBranchArguments = @('symbolic-ref', '--quiet', '--short', 'HEAD')
$script:originStagedArguments = @('diff', '--cached', '--quiet')
$script:originMergeArguments = @('merge', '--ff-only', '--quiet')
$script:originCountArguments = @('rev-list', '--count')
$script:originBehindRange = 'HEAD..{0}'
$script:originAheadRange = '{0}..HEAD'
$script:originLevelRange = "HEAD..refs/remotes/$($script:originRemote)/HEAD"
$script:originGateFailed = 'GATE: FAILED (Current with origin: {0})'
$script:originNoDefault = "$($script:originRemote)/HEAD is not set, so the default branch is unknown: run git -C `"{0}`" remote set-head $($script:originRemote) --auto"
$script:originNoCompare = 'could not compare HEAD with {0}'
$script:originMergeRemedy = 'git -C "{0}" merge --ff-only {1}'
$script:originDivergedRemedy = 'HEAD also holds {0} commit(s) {1} lacks, so merge or rebase onto {1}'
$script:originBehind = '{0} commit(s) behind {1}: set uncommitted edits aside, {2}, reapply them, then gate'
$script:originFetchFailed = "git fetch $($script:originRemote) failed (exit {0}), so this checkout cannot be shown current: {1}"
$script:originFastForwarded = 'fast-forwarded {0} commit(s) to {1}'
$script:originMergeFailed = 'git merge --ff-only {0} failed (exit {1}): {2}'
$script:originOutputJoin = ' '
$script:originFetchedNow = 'fetched now'
$script:originTriageRefs = 'against the refs the triage runner fetched for this job'
$script:originPassDetail = 'HEAD contains {0} ({1})'
$script:originLevel = 0
$script:originSourceJoin = '; '

function Get-OriginCount([string]$RepoPath, [string]$Range) {
    Get-GateGitValue -RepoPath $RepoPath -Arguments ($script:originCountArguments + $Range)
}

function Invoke-OriginFetch([string]$repoPath) {
    $fetched = Use-GateVariable -Environment $script:originQuietEnvironment -Body { Invoke-GateGitWithError -RepoPath $repoPath -Arguments $script:originFetchArguments }
    [pscustomobject]@{ ExitCode = $fetched.ExitCode; Output = ($fetched.Output -join $script:originOutputJoin).Trim() }
}

$script:gateOriginChecked = $false
$script:gateOriginFastForward = $null
$script:gateOriginCatchUpFailed = $false
$script:gateOriginFoundLevel = $false

function Test-OriginLevel([string]$repoPath) {
    $behind = Get-OriginCount -RepoPath $repoPath -Range $script:originLevelRange
    return $null -ne $behind -and [int]$behind -eq $script:originLevel
}

function Assert-OriginCatchUp([string]$repoPath) {
    if (Test-OriginLevel $repoPath) {
        $script:gateOriginChecked = $true
        $script:gateOriginFoundLevel = $true
        return $null
    }
    Invoke-OriginFastForward $repoPath -Local
    $script:gateOriginChecked = $true
    if ($script:gateOriginCatchUpFailed) { return $script:originGateFailed -f $script:gateOriginFastForward }
    if ($script:gateOriginFoundLevel) { return $null }
    $problem = (Get-OriginCurrency $repoPath).Problem
    if ($problem) { return $script:originGateFailed -f $problem }
    return $null
}

function Get-OriginCurrency([string]$repoPath) {
    $default = Get-GateGitValue -RepoPath $repoPath -Arguments $script:originDefaultArguments
    if ($null -eq $default) {
        return [pscustomobject]@{ Default = $null; Problem = $script:originNoDefault -f $repoPath }
    }
    $behind = Get-OriginCount -RepoPath $repoPath -Range ($script:originBehindRange -f $default)
    if ($null -eq $behind) { return [pscustomobject]@{ Default = $default; Problem = $script:originNoCompare -f $default } }
    if ([int]$behind -eq $script:originLevel) { return [pscustomobject]@{ Default = $default; Problem = $null } }
    if ($script:gateOriginCatchUpFailed) { return [pscustomobject]@{ Default = $default; Problem = $script:gateOriginFastForward } }
    $ahead = Get-OriginCount -RepoPath $repoPath -Range ($script:originAheadRange -f $default)
    $remedy = if ([int]$ahead -eq $script:originLevel) { $script:originMergeRemedy -f $repoPath, $default }
        else { $script:originDivergedRemedy -f $ahead, $default }
    [pscustomobject]@{ Default = $default; Problem = $script:originBehind -f $behind, $default, $remedy }
}

function Invoke-OriginFastForward([string]$repoPath, [switch]$Local) {
    if ($script:gateOriginChecked) { return }
    $script:gateOriginFastForward = $null
    $script:gateOriginCatchUpFailed = $false
    $script:gateOriginFoundLevel = $false
    if (-not [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable))) { return }
    if (-not $Local -and (Invoke-OriginFetch -repoPath $repoPath).ExitCode -ne $script:commandSucceeded) { return }
    $default = Get-GateGitValue -RepoPath $repoPath -Arguments $script:originDefaultArguments
    if ($null -eq $default) { return }
    $branch = Get-GateGitValue -RepoPath $repoPath -Arguments $script:originBranchArguments
    if ($null -eq $branch) { return }
    $onDefault = [string]::Equals($script:originRemotePrefix + $branch, $default, [StringComparison]::Ordinal)
    $owner = Get-GateOwner
    $onSession = -not [string]::IsNullOrWhiteSpace($owner) -and
        [string]::Equals($branch, $owner, [StringComparison]::Ordinal)
    if (-not $onDefault -and -not $onSession) { return }
    $behind = Get-OriginCount -RepoPath $repoPath -Range ($script:originBehindRange -f $default)
    if ($null -eq $behind) { return }
    if ([int]$behind -eq $script:originLevel) { $script:gateOriginFoundLevel = $true; return }
    $ahead = Get-OriginCount -RepoPath $repoPath -Range ($script:originAheadRange -f $default)
    if ($null -eq $ahead) { return }
    if ((Invoke-GateGit -RepoPath $repoPath -Arguments $script:originStagedArguments).ExitCode -ne $script:commandSucceeded) { return }
    if ([int]$ahead -ne $script:originLevel) { return }
    $merged = Invoke-GateGitWithError -RepoPath $repoPath -Arguments ($script:originMergeArguments + $default)
    if ($merged.ExitCode -eq $script:commandSucceeded) {
        $script:gateOriginFastForward = $script:originFastForwarded -f $behind, $default
        $script:gateOriginFoundLevel = $true
        return
    }
    $script:gateOriginCatchUpFailed = $true
    $script:gateOriginFastForward = $script:originMergeFailed -f $default, $merged.ExitCode, ($merged.Output -join $script:originOutputJoin).Trim()
}

function Get-OriginRefsSource([string]$step, [string]$repoPath) {
    $kind = Get-GateVariable $script:gateRunKindVariable
    if ([string]::IsNullOrWhiteSpace($kind)) {
        $fetch = Invoke-OriginFetch -repoPath $repoPath
        if ($fetch.ExitCode -ne $script:commandSucceeded) {
            Stop-GateRun $step ($script:originFetchFailed -f $fetch.ExitCode, $fetch.Output)
        }
        return $script:originFetchedNow
    }
    if ([string]::Equals($kind, $script:gateTriageRunKind, [StringComparison]::Ordinal)) {
        return $script:originTriageRefs
    }
    Stop-GateRun $step ($script:gateRunKindRefusal -f $script:gateRunKindVariable, $kind, $script:gateTriageRunKind)
}

function Invoke-OriginCurrencyStep {
    Use-GateModule $script:gateOriginModule
    $step = $script:gateOriginStep
    $repoPath = $script:gateRepoPath
    $source = Get-OriginRefsSource -step $step -repoPath $repoPath
    $currency = Get-OriginCurrency $repoPath
    if ($currency.Problem) { Stop-GateRun $step $currency.Problem }
    $sources = @($source, $script:gateOriginFastForward) | Where-Object { $_ }
    Write-Row $step $script:gatePassVerdict ($script:originPassDetail -f $currency.Default, ($sources -join $script:originSourceJoin))
}
