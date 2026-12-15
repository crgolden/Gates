param([Parameter(Mandatory)][string]$RepoPath, [string]$Only)
Set-StrictMode -Version Latest

$ErrorActionPreference = [Management.Automation.ActionPreference]::Continue
$InformationPreference = [Management.Automation.ActionPreference]::Continue
. (Join-Path $PSScriptRoot 'GateCommon.ps1')
. (Join-Path $PSScriptRoot 'GateManifest.ps1')
$script:gateManifestStrykerUploader = Join-Path $PSScriptRoot 'upload-stryker-report.mjs'
$script:manifestWorkflowGapFormat = '{0} is no step of the manifest (a delivery step is listed with Delivery)'
$script:manifestProblemFormat = 'GATE: FAILED (gate.steps.psd1: {0})'
$script:manifestProblemSeparator = '; '
$script:dependencyFailedState = 'failed'
$script:dependencyUnmetFormat = 'GATE: FAILED (the pinned PowerShell modules did not install: {0})'
$script:dependencyUnmetEntryFormat = '{0} {1}: {2}'
$script:gateTimeZoneVariable = 'TZ'
$script:gateTimeZone = 'UTC'

$manifest = Read-GateManifest -RepoPath $RepoPath
$problems = @(Get-GateManifestProblem -Manifest $manifest)
if (-not $problems.Count) { $problems = @(Get-ManifestWorkflowGap -Manifest $manifest -RepoPath $RepoPath | ForEach-Object { $script:manifestWorkflowGapFormat -f $_ }) }
if ($problems.Count) {
    Publish-GateLine -Text ($script:manifestProblemFormat -f ($problems -join $script:manifestProblemSeparator))
    exit $script:commandFailed
}
if (Test-ManifestUsesPowerShellModule -Manifest $manifest) {
    $unmet = @(Get-GateDependency | Install-GateDependency | Where-Object State -EQ $script:dependencyFailedState)
    if ($unmet.Count) {
        $unmetEntries = @($unmet | ForEach-Object { $script:dependencyUnmetEntryFormat -f $_.Name, $_.Version, $_.Detail })
        Publish-GateLine -Text ($script:dependencyUnmetFormat -f ($unmetEntries -join $script:manifestProblemSeparator))
        exit $script:commandFailed
    }
}
Set-GateVariable -Name $script:gateTimeZoneVariable -Value $script:gateTimeZone
foreach ($name in @($manifest.Environment.Keys | Where-Object { $_ })) {
    if ([string]::IsNullOrWhiteSpace((Get-GateVariable -Name $name))) { Set-GateVariable -Name $name -Value $manifest.Environment[$name] }
}
Set-GateFolder -Path $RepoPath
if ($Only) { exit (Invoke-ManifestProbe -Manifest $manifest -RepoPath $RepoPath -Only $Only) }
exit (Invoke-ManifestGate -Manifest $manifest -RepoPath $RepoPath)
