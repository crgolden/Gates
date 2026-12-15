Set-StrictMode -Version Latest
$script:gateSarifModule = Split-Path -Leaf $PSCommandPath
$script:inspectCodeCacheFolder = 'jb-caches'
$script:sarifMissing = 'no SARIF report written'
$script:sarifUnparsable = 'unparsable SARIF: {0}'
$script:sarifClean = '0 results'
$script:sarifFailed = '{0} results (listed above)'
$script:sarifResultLine = '    {0} {1}:{2} {3}'
$script:inspectCodeCacheAction = 'Create inspectcode caches'

function New-InspectCodeCache {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$gateOutput)
    if ($PSCmdlet.ShouldProcess($gateOutput, $script:inspectCodeCacheAction)) {
        $caches = Join-Path $gateOutput $script:inspectCodeCacheFolder
        Clear-GateDirectory -Path $caches
        return $caches
    }
}

function Get-SarifResult($Report) {
    @($Report.runs | ForEach-Object { $_.results })
}

function Format-SarifResult($Result) {
    $firstLocation, $null = @($Result.locations)
    $location = $firstLocation.physicalLocation
    $script:sarifResultLine -f $Result.ruleId, $location.artifactLocation.uri, $location.region.startLine, $Result.message.text
}

function Test-Sarif([string]$name, [string]$sarif) {
    Use-GateModule $script:gateSarifModule
    if (-not (Test-GateFile -Path $sarif)) { Stop-GateRun $name $script:sarifMissing }
    try { $results = @(Get-SarifResult (Read-GateFileText -Path $sarif | ConvertFrom-Json)) }
    catch { Stop-GateRun $name ($script:sarifUnparsable -f $_) }
    if (-not $results.Count) { Write-Row $name $script:gatePassVerdict $script:sarifClean; return }
    $results | ForEach-Object { Publish-GateLine -Text (Format-SarifResult $_) }
    Stop-GateRun $name ($script:sarifFailed -f $results.Count)
}
