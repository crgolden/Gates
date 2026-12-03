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
        $timing = if ($null -ne $this.Seconds) { " ({0}s)" -f $this.Seconds } else { '' }
        return ("{0,-60} {1,-8} {2}{3}" -f $this.Name, $this.Verdict, $this.Detail, $timing)
    }
}

function Publish-GateRow([string]$Name, [string]$Verdict, [string]$Detail, $Seconds = $null) {
    Write-Information -MessageData ([GateRow]::new($Name, $Verdict, $Detail, $Seconds)) -Tags 'GateRow'
}

function Publish-GateLine([AllowEmptyString()][string]$Text) {
    Write-Information -MessageData $Text -Tags 'GateLine'
}

function Exit-GateFailure([string]$Text) {
    Publish-GateLine -Text $Text
    $failure = [Exception]::new($Text)
    throw [Management.Automation.ErrorRecord]::new($failure, 'GateFailure', [Management.Automation.ErrorCategory]::OperationStopped, $null)
}
