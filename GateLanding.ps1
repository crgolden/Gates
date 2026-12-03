function Test-GateRecordIsLanding {
    $script:gateLandingFile -and $script:gateRecordFile -and
        [string]::Equals([IO.Path]::GetFullPath($script:gateLandingFile), [IO.Path]::GetFullPath($script:gateRecordFile), [StringComparison]::OrdinalIgnoreCase)
}

function Get-GateSupersedingLanding {
    if (-not $script:gateLandingFile -or -not $script:gateStartedAtMs -or -not (Test-GateFile -Path $script:gateLandingFile)) { return $null }
    try {
        $record = Read-GateFileText -Path $script:gateLandingFile | ConvertFrom-Json -AsHashtable
    } catch {
        return $null
    }
    if (-not $record -or $record['verdict'] -cne 'LANDED' -or -not ($record['landedAtMs'] -is [long] -or $record['landedAtMs'] -is [int])) { return $null }
    if ([long]$record['landedAtMs'] -le [long]$script:gateStartedAtMs) { return $null }
    if (-not (Test-LandingHoldsCheckout -RepoPath $script:gateRepoPath -Head "$($record['head'])")) { return $null }
    $record
}

function Test-LandingHoldsCheckout([string]$RepoPath, [string]$Head) {
    if ([string]::IsNullOrWhiteSpace($RepoPath) -or [string]::IsNullOrWhiteSpace($Head)) { return $false }
    $leftover = if ($script:gateLeftoverPattern) { $script:gateLeftoverPattern } else { '(?!)' }
    $status = Invoke-GateGit -RepoPath $RepoPath -Arguments @('status', '--porcelain', '--untracked-files=all')
    if ($status.ExitCode -ne 0) { return $false }
    if (@($status.Output | Where-Object { $_.Substring(3).Trim('"') -notmatch $leftover }).Count -gt 0) { return $false }
    (Invoke-GateGit -RepoPath $RepoPath -Arguments @('merge-base', '--is-ancestor', 'HEAD', $Head)).ExitCode -eq 0
}

function Stop-SupersededGate {
    [CmdletBinding(SupportsShouldProcess)]
    param($landing)
    if ($PSCmdlet.ShouldProcess('gate', 'Stop')) {
        $head = "$($landing['head'])"
        $why = "superseded: $script:gateRepoName landed $($head.Substring(0, [Math]::Min(12, $head.Length))) on main after this gate started"
        foreach ($step in $script:gateDeclaredSteps) {
            if (-not ($script:gateReportedSteps | Where-Object { $_.StartsWith($step, [StringComparison]::Ordinal) })) {
                Add-GateRunRow $step 'NOT REACHED' $why
                Publish-GateRow -Name $step -Verdict 'NOT REACHED' -Detail $why
            }
        }
        if (-not (Test-GateRecordIsLanding)) { Save-GateRun 'SUPERSEDED' }
        Exit-GateSlot -Slot $script:gateSlot
        $script:gateSlot = $null
        Publish-GateLine -Text "GATE: SUPERSEDED ($why; pull and gate again only if a change is still uncommitted)"
        Exit-GateRun -Code 1
    }
}
