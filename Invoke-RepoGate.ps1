param([Parameter(Mandatory)][string]$RepoPath, [string]$Only)
Set-StrictMode -Version Latest
$script:repoProbeEntryName = 'Invoke-RepoProbe.ps1'
$script:repoProbeClientName = 'Invoke-ProbeClient.ps1'
$script:repoProbeNoCode = 1
if ($Only) {
    . (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
    . (Join-Path $PSScriptRoot 'GateOwner.ps1')
    . (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
    $entry = if ($null -ne (Get-GateOwner) -and $null -ne (Get-GateOwnerProcessId)) { $script:repoProbeClientName } else { $script:repoProbeEntryName }
    Invoke-GateEntry -Path (Join-Path $PSScriptRoot $entry) -Parameters @{ RepoPath = $RepoPath; Only = $Only }
    if ($global:LASTEXITCODE -isnot [int]) { exit $script:repoProbeNoCode }
    exit $global:LASTEXITCODE
}

$ErrorActionPreference = [Management.Automation.ActionPreference]::Continue
$InformationPreference = [Management.Automation.ActionPreference]::Continue
. (Join-Path $PSScriptRoot 'GateCommon.ps1')
. (Join-Path $PSScriptRoot 'GateManifest.ps1')
. (Join-Path $PSScriptRoot 'GateManifestRun.ps1')
$script:gateManifestStrykerUploader = Join-Path $PSScriptRoot 'upload-stryker-report.mjs'

$manifest = Read-GateManifest -RepoPath $RepoPath
$run = Initialize-ManifestRun -Manifest $manifest -RepoPath $RepoPath
if ($run.Failure) {
    Publish-GateLine -Text $run.Failure
    exit $script:commandFailed
}
exit (Invoke-ManifestGate -Manifest $manifest -RepoPath $RepoPath)
