function New-InspectCodeCache {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$gateOutput)
    if ($PSCmdlet.ShouldProcess($gateOutput, 'Create inspectcode caches')) {
        $caches = Join-Path $gateOutput 'jb-caches'
        Clear-GateDirectory -Path $caches
        return $caches
    }
}

function Test-Sarif([string]$name, [string]$sarif) {
    Use-GateModule 'GateSarif.ps1'
    if (-not (Test-GateFile -Path $sarif)) { Stop-GateRun $name 'no SARIF report written' }
    try {
        $report = Read-GateFileText -Path $sarif | ConvertFrom-Json
        $results = @($report.runs | ForEach-Object { $_.results })
    }
    catch { Stop-GateRun $name "unparsable SARIF: $_" }
    if ($results.Count -eq 0) { Write-Row $name 'PASS' '0 results'; return }
    $results | ForEach-Object {
        $loc = $_.locations[0].physicalLocation
        Publish-GateLine -Text ("    {0} {1}:{2} {3}" -f $_.ruleId, $loc.artifactLocation.uri, $loc.region.startLine, $_.message.text)
    }
    Stop-GateRun $name "$($results.Count) results (listed above)"
}
