Set-StrictMode -Version Latest
$script:gateLandingVerdict = 'LANDED'
$script:gateLandingReplacedKeys = @('verdict', 'startedAt', 'completedAt', 'session', 'pid')
$script:gitAncestorArguments = @('merge-base', '--is-ancestor', 'HEAD')
$script:gateShortHeadLength = 12
$script:gateLandingNoMachine = '{0} is unset, so no record can be named for this machine'
$script:gateLandingNoManifest = '{0} holds no {1} naming its Repo'
$script:gateLandingNotAtOrigin = "{0} is not at origin's HEAD: pull it first, so the record describes what landed"
$script:gateLandingNoPrevious = 'no record'
$script:gateLandingProven = 'gated green in {0}'
$script:gateLandingUnproven = 'with no green gate of that head'
$script:gateLandingLine = '{0}: {1} at {2} recorded {3}, {4}, replacing {5}'
$script:gateSupersededWhy = 'superseded: {0} landed {1} on main after this gate started'
$script:gateSupersededLine = '{0}: {1} ({2}; pull and gate again only if a change is still uncommitted)'
$script:recordVerdictKey = 'verdict'
$script:recordTreeKey = 'tree'
$script:recordCompletedAtKey = 'completedAt'
$script:recordSessionKey = 'session'
$script:recordVolatileKey = 'volatile'
$script:recordReplacedKey = 'replaced'
$script:recordGatedGreenKey = 'gatedGreen'
$script:recordRepoPathKey = 'repoPath'
$script:recordRepoKey = 'repo'
$script:recordHeadKey = 'head'
$script:recordLandedAtKey = 'landedAt'
$script:recordLandedAtMsKey = 'landedAtMs'
$script:landingJsonDepth = 5
$script:shortHeadStart = 0
$script:supersededTarget = 'gate'
$script:supersededAction = 'Stop'

function Get-GateShortHead([string]$Head) {
    $Head.Substring($script:shortHeadStart, [Math]::Min($script:gateShortHeadLength, $Head.Length))
}
function Read-GateRecordAt([string]$Path) {
    if (-not (Test-GateFile -Path $Path)) { return $null }
    try { $record = Read-GateSharedText -Path $Path | ConvertFrom-Json -AsHashtable -DateKind String } catch { return $null }
    if ($record -is [Collections.IDictionary]) { return $record }
    return $null
}

function Test-GateRecordProvesHead($Record, [string]$Tree, [string]$CheckoutHead, $Uncommitted, [string]$Head) {
    $null -ne $Record -and $Record[$script:recordVerdictKey] -ceq $script:gatePassedVerdict -and
        -not [string]::IsNullOrWhiteSpace([string]$Record[$script:recordTreeKey]) -and [string]::Equals([string]$Record[$script:recordTreeKey], $Tree, [StringComparison]::Ordinal) -and
        -not [string]::IsNullOrWhiteSpace($Head) -and [string]::Equals($CheckoutHead, $Head, [StringComparison]::Ordinal) -and
        $null -ne $Uncommitted -and -not @($Uncommitted).Count
}

function Get-GateLandingProof([string]$Repo, [string]$RepoPath, [string]$Head, [string]$Machine) {
    foreach ($checkout in Get-GateWorktreeList -RepoPath $RepoPath) {
        $record = Read-GateRecordAt -Path (Join-Path (Get-GateRecordsDirectory -Checkout $checkout) ($script:gateRecordLeaf -f $Repo, $Machine))
        if ($null -eq $record -or $record[$script:recordVerdictKey] -cne $script:gatePassedVerdict) { continue }
        $checkoutHead = Get-GateGitValue -RepoPath $checkout -Arguments $script:gitHeadArguments
        $uncommitted = Get-GateUncommittedList -RepoPath $checkout
        try { $tree = Get-GateTreeId -RepoPath $checkout } catch { continue }
        if (Test-GateRecordProvesHead -Record $record -Tree $tree -CheckoutHead $checkoutHead -Uncommitted $uncommitted -Head $Head) {
            return [ordered]@{ completedAt = $record[$script:recordCompletedAtKey]; session = $record[$script:recordSessionKey]; repoPath = $checkout; volatile = @($record[$script:recordVolatileKey] | Where-Object { $_ }) }
        }
    }
    return $null
}

function ConvertTo-GateLandingRecord([string]$Repo, [string]$RepoPath, [string]$Head, $Proof, [string[]]$Uncommitted, $Replaced, [DateTimeOffset]$Now, [string]$Machine, [string]$Owner) {
    $stamp = $Now.UtcDateTime.ToString($script:gateMomentFormat)
    $paths = $null
    if ($null -ne $Uncommitted) { $paths = [object[]]@($Uncommitted) }
    $previous = $null
    if ($Replaced -is [Collections.IDictionary]) {
        $previous = [ordered]@{}
        foreach ($key in $script:gateLandingReplacedKeys) { $previous[$key] = $Replaced[$key] }
    }
    [ordered]@{
        repo        = $Repo
        verdict     = $script:gateLandingVerdict
        startedAt   = $stamp
        completedAt = $stamp
        landedAt    = $stamp
        landedAtMs  = $Now.ToUnixTimeMilliseconds()
        head        = $Head
        gatedGreen  = $Proof
        uncommitted = $paths
        machine     = $Machine
        session     = $Owner
        repoPath    = $RepoPath
        replaced    = $previous
        steps       = @()
    }
}

function ConvertTo-GateLandingJson($Record) {
    $Record | ConvertTo-Json -Depth $script:landingJsonDepth
}

function Get-GateLandingRefusal([string]$RepoPath, [string]$Head, [string]$OriginHead, $Manifest, [string]$Machine) {
    if ([string]::IsNullOrWhiteSpace($Machine)) { return $script:gateLandingNoMachine -f $script:machineNameVariable }
    if ($null -eq $Manifest -or [string]::IsNullOrWhiteSpace([string]$Manifest.Repo)) { return $script:gateLandingNoManifest -f $RepoPath, $script:gateManifestFile }
    if (-not $Head -or -not [string]::Equals($Head, $OriginHead, [StringComparison]::Ordinal)) { return $script:gateLandingNotAtOrigin -f $RepoPath }
    return $null
}

function Write-GateLandingRecord([string]$Path, [string]$Json) {
    New-GateDirectory -Path (Split-Path -Parent $Path)
    Write-GateStagedFile -Path $Path -Text $Json
}

function Invoke-GateLanding([string]$RepoPath, [DateTimeOffset]$Now) {
    $machine = Get-GateVariable -Name $script:machineNameVariable
    $manifest = Read-GateManifest -RepoPath $RepoPath
    $head = Get-GateGitValue -RepoPath $RepoPath -Arguments $script:gitHeadArguments
    $originHead = Get-GateGitValue -RepoPath $RepoPath -Arguments $script:gitOriginHeadArguments
    $refusal = Get-GateLandingRefusal -RepoPath $RepoPath -Head $head -OriginHead $originHead -Manifest $manifest -Machine $machine
    if ($refusal) { return [pscustomobject]@{ Refusal = $refusal; Record = $null } }
    $repo = [string]$manifest.Repo
    $path = Join-Path (Get-GateRecordsDirectory -Checkout $RepoPath) ($script:gateRecordLeaf -f $repo, $machine)
    $proof = Get-GateLandingProof -Repo $repo -RepoPath $RepoPath -Head $head -Machine $machine
    $record = ConvertTo-GateLandingRecord -Repo $repo -RepoPath $RepoPath -Head $head -Proof $proof -Uncommitted (Get-GateUncommittedList -RepoPath $RepoPath) -Replaced (Read-GateRecordAt -Path $path) -Now $Now -Machine $machine -Owner (Get-GateOwner)
    Write-GateLandingRecord -Path $path -Json (ConvertTo-GateLandingJson -Record $record)
    [pscustomobject]@{ Refusal = $null; Record = $record }
}

function Format-GateLandingLine($Record) {
    $previous = if ($Record[$script:recordReplacedKey]) { [string]$Record[$script:recordReplacedKey][$script:recordVerdictKey] } else { $null }
    if ([string]::IsNullOrWhiteSpace($previous)) { $previous = $script:gateLandingNoPrevious }
    $proof = if ($Record[$script:recordGatedGreenKey]) { $script:gateLandingProven -f $Record[$script:recordGatedGreenKey][$script:recordRepoPathKey] } else { $script:gateLandingUnproven }
    $script:gateLandingLine -f $script:gateLandingVerdict, $Record[$script:recordRepoKey], (Get-GateShortHead "$($Record[$script:recordHeadKey])"), $Record[$script:recordLandedAtKey], $proof, $previous
}

function Test-GateRecordIsLanding {
    $script:gateLandingFile -and $script:gateRecordFile -and
        [string]::Equals([IO.Path]::GetFullPath($script:gateLandingFile), [IO.Path]::GetFullPath($script:gateRecordFile), [StringComparison]::OrdinalIgnoreCase)
}

function Get-GateSupersedingLanding {
    if (-not $script:gateLandingFile -or -not $script:gateStartedAtMs -or -not (Test-GateFile -Path $script:gateLandingFile)) { return $null }
    try {
        $record = Read-GateSharedText -Path $script:gateLandingFile | ConvertFrom-Json -AsHashtable
    } catch {
        return $null
    }
    if (-not $record -or $record[$script:recordVerdictKey] -cne $script:gateLandingVerdict) { return $null }
    $landedAtMs = $record[$script:recordLandedAtMsKey]
    if (-not ($landedAtMs -is [long] -or $landedAtMs -is [int])) { return $null }
    if ([long]$landedAtMs -le [long]$script:gateStartedAtMs) { return $null }
    if (-not (Test-LandingHoldsCheckout -RepoPath $script:gateRepoPath -Head "$($record[$script:recordHeadKey])")) { return $null }
    $record
}

function Test-LandingHoldsCheckout([string]$RepoPath, [string]$Head) {
    if ([string]::IsNullOrWhiteSpace($RepoPath) -or [string]::IsNullOrWhiteSpace($Head)) { return $false }
    $uncommitted = Get-GateUncommittedList -RepoPath $RepoPath
    if ($null -eq $uncommitted -or @($uncommitted).Count) { return $false }
    (Invoke-GateGit -RepoPath $RepoPath -Arguments ($script:gitAncestorArguments + $Head)).ExitCode -eq $script:commandSucceeded
}

function Stop-SupersededGate {
    [CmdletBinding(SupportsShouldProcess)]
    param($landing)
    if ($PSCmdlet.ShouldProcess($script:supersededTarget, $script:supersededAction)) {
        $why = $script:gateSupersededWhy -f $script:gateRepoName, (Get-GateShortHead "$($landing[$script:recordHeadKey])")
        foreach ($step in $script:gateDeclaredSteps) {
            if (-not ($script:gateReportedSteps | Where-Object { $_.StartsWith($step, [StringComparison]::Ordinal) })) {
                Add-GateRunRow $step $script:gateNotReachedVerdict $why
                Publish-GateRow -Name $step -Verdict $script:gateNotReachedVerdict -Detail $why
            }
        }
        if (-not (Test-GateRecordIsLanding)) { Save-GateRun $script:gateSupersededVerdict }
        Exit-GateSlot -Slot $script:gateSlot
        $script:gateSlot = $null
        Publish-GateLine -Text ($script:gateSupersededLine -f $script:gateLabel, $script:gateSupersededVerdict, $why)
        Exit-GateRun -Code $script:commandFailed
    }
}
