Set-StrictMode -Version Latest
$script:gateTrxModule = Split-Path -Leaf $PSCommandPath
$script:trxMissing = 'no TRX (exit {0})'
$script:trxDetail = 'executed {0} (floor {1}), failed {2}, not executed {3}, exit {4}'
$script:trxPassedOutcome = 'Passed'
$script:trxFailureLine = '    {0}: {1}'
$script:trxCountersElement = 'Counters'
$script:trxResultElement = 'UnitTestResult'
$script:trxExecutedAttribute = 'executed'
$script:trxFailedAttribute = 'failed'
$script:trxNotExecutedAttribute = 'notExecuted'
$script:trxOutcomeAttribute = 'outcome'
$script:trxTestNameAttribute = 'testName'
$script:trxMessagePath = "*[local-name()='Output']/*[local-name()='ErrorInfo']/*[local-name()='Message']"

function Format-TrxFailure([Xml.XmlElement]$Result) {
    $message = $Result.SelectSingleNode($script:trxMessagePath)
    $script:trxFailureLine -f $Result.GetAttribute($script:trxTestNameAttribute), $(if ($null -ne $message) { $message.InnerText })
}

function Test-Trx([string]$name, [string]$trx, [int]$exit, [int]$floor) {
    Use-GateModule $script:gateTrxModule
    if (-not (Test-GateFile -Path $trx)) { Stop-GateRun $name ($script:trxMissing -f $exit) }
    [xml]$doc = Read-GateFileText -Path $trx
    $c = @($doc.GetElementsByTagName($script:trxCountersElement)) | Select-Object -First 1
    $executed, $failed, $notExecuted = @($script:trxExecutedAttribute, $script:trxFailedAttribute, $script:trxNotExecutedAttribute | ForEach-Object { [int]$(if ($null -ne $c) { $c.GetAttribute($_) }) })
    $detail = $script:trxDetail -f $executed, $floor, $failed, $notExecuted, $exit
    if ($exit -ne $script:commandSucceeded -or $failed -ne 0 -or $notExecuted -ne 0 -or $executed -lt $floor) {
        @($doc.GetElementsByTagName($script:trxResultElement)) | Where-Object { $_.GetAttribute($script:trxOutcomeAttribute) -ne $script:trxPassedOutcome } |
            ForEach-Object { Publish-GateLine -Text (Format-TrxFailure -Result $_) }
        Stop-GateRun $name $detail
    }
    Write-Row $name $script:gatePassVerdict $detail
}
