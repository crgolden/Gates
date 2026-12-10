$script:gateTrxModule = Split-Path -Leaf $PSCommandPath
$script:trxMissing = 'no TRX (exit {0})'
$script:trxDetail = 'executed {0} (floor {1}), failed {2}, not executed {3}, exit {4}'
$script:trxPassedOutcome = 'Passed'
$script:trxFailureLine = '    {0}: {1}'

function Test-Trx([string]$name, [string]$trx, [int]$exit, [int]$floor) {
    Use-GateModule $script:gateTrxModule
    if (-not (Test-GateFile -Path $trx)) { Stop-GateRun $name ($script:trxMissing -f $exit) }
    [xml]$doc = Read-GateFileText -Path $trx
    $c = $doc.TestRun.ResultSummary.Counters
    $detail = $script:trxDetail -f [int]$c.executed, $floor, [int]$c.failed, [int]$c.notExecuted, $exit
    if ($exit -ne $script:commandSucceeded -or [int]$c.failed -ne 0 -or [int]$c.notExecuted -ne 0 -or [int]$c.executed -lt $floor) {
        $doc.TestRun.Results.UnitTestResult | Where-Object { $_.outcome -ne $script:trxPassedOutcome } |
            ForEach-Object { Publish-GateLine -Text ($script:trxFailureLine -f $_.testName, $_.Output.ErrorInfo.Message) }
        Stop-GateRun $name $detail
    }
    Write-Row $name $script:gatePassVerdict $detail
}
