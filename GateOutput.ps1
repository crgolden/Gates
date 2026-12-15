Set-StrictMode -Version Latest
$script:gatePassVerdict = 'PASS'
$script:gateFailVerdict = 'FAIL'
$script:gateMomentFormat = 'o'
$script:gateRunningVerdict = 'RUNNING'
$script:gatePassedVerdict = 'PASSED'
$script:gateFailedVerdict = 'FAILED'
$script:gateSupersededVerdict = 'SUPERSEDED'
$script:gateNotReachedVerdict = 'NOT REACHED'
$script:gateNotRunVerdict = 'NOT RUN'
$script:gateCarriedVerdict = 'CARRIED'
$script:gateSkippedVerdict = 'SKIPPED'
$script:gateOwedVerdict = 'OWED'
$script:gateDriftedVerdict = 'DRIFTED'
$script:gateFailureId = 'GateFailure'
$script:gateLabel = 'GATE'
$script:probeLabel = 'PROBE'
$script:gateRowTag = 'GateRow'
$script:gateLineTag = 'GateLine'
$script:gateRowFormat = '{0,-60} {1,-8} {2}{3}'
$script:gateRowTimingFormat = ' ({0}s)'

class GateRow {
    [string]$Name
    [string]$Verdict
    [string]$Detail
    $Seconds

    GateRow([string]$name, [string]$verdict, [string]$detail, $seconds) {
        $this.Name = $name
        $this.Verdict = $verdict
        $this.Detail = $detail
        $this.Seconds = $seconds
    }

    [string] ToString() {
        $timing = if ($null -ne $this.Seconds) { $script:gateRowTimingFormat -f $this.Seconds }
        return ($script:gateRowFormat -f $this.Name, $this.Verdict, $this.Detail, $timing)
    }
}

function Exit-GateFailure([string]$Text) {
    Publish-GateLine -Text $Text
    $failure = [Exception]::new($Text)
    throw [Management.Automation.ErrorRecord]::new($failure, $script:gateFailureId, [Management.Automation.ErrorCategory]::OperationStopped, $null)
}
