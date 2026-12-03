function Test-Trx([string]$name, [string]$trx, [int]$exit, [int]$floor) {
    Use-GateModule 'GateTrx.ps1'
    if (-not (Test-GateFile -Path $trx)) { Stop-GateRun $name "no TRX (exit $exit)" }
    [xml]$doc = Read-GateFileText -Path $trx
    $c = $doc.TestRun.ResultSummary.Counters
    $detail = "executed $([int]$c.executed) (floor $floor), failed $([int]$c.failed), not executed $([int]$c.notExecuted), exit $exit"
    if ($exit -ne 0 -or [int]$c.failed -ne 0 -or [int]$c.notExecuted -ne 0 -or [int]$c.executed -lt $floor) {
        $doc.TestRun.Results.UnitTestResult | Where-Object { $_.outcome -ne 'Passed' } |
            ForEach-Object { Publish-GateLine -Text ("    {0}: {1}" -f $_.testName, $_.Output.ErrorInfo.Message) }
        Stop-GateRun $name $detail
    }
    Write-Row $name 'PASS' $detail
}
