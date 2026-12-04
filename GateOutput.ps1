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

class GateRow {
    static [string] $RowFormat = '{0,-60} {1,-8} {2}{3}'
    static [string] $TimingFormat = ' ({0}s)'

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
        $timing = if ($null -ne $this.Seconds) { [GateRow]::TimingFormat -f $this.Seconds } else { '' }
        return ([GateRow]::RowFormat -f $this.Name, $this.Verdict, $this.Detail, $timing)
    }
}

function Publish-GateRow([string]$Name, [string]$Verdict, [string]$Detail, $Seconds = $null) {
    Write-Information -MessageData ([GateRow]::new($Name, $Verdict, $Detail, $Seconds)) -Tags $script:gateRowTag
}

function Publish-GateLine([AllowEmptyString()][string]$Text) {
    Write-Information -MessageData $Text -Tags $script:gateLineTag
}

function Exit-GateFailure([string]$Text) {
    Publish-GateLine -Text $Text
    $failure = [Exception]::new($Text)
    throw [Management.Automation.ErrorRecord]::new($failure, $script:gateFailureId, [Management.Automation.ErrorCategory]::OperationStopped, $null)
}
