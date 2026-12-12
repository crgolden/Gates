param([Parameter(Mandatory)][string]$RepoPath, [string]$Only)
Set-StrictMode -Version Latest

$ErrorActionPreference = 'Continue'
$InformationPreference = 'Continue'
. (Join-Path $PSScriptRoot 'GateCommon.ps1')
. (Join-Path $PSScriptRoot 'GateManifest.ps1')
$script:gateManifestStrykerUploader = Join-Path $PSScriptRoot 'upload-stryker-report.mjs'

$manifest = Read-GateManifest -RepoPath $RepoPath
$problems = @(Get-GateManifestProblem -Manifest $manifest)
if (-not $problems.Count) { $problems = @(Get-ManifestWorkflowGap -Manifest $manifest -RepoPath $RepoPath | ForEach-Object { "$_ is no step of the manifest (a delivery step is listed with Delivery)" }) }
if ($problems.Count) {
    Publish-GateLine -Text "GATE: FAILED (gate.steps.psd1: $($problems -join '; '))"
    exit 1
}
if (Test-ManifestUsesPowerShellModule -Manifest $manifest) {
    $unmet = @(Get-GateDependency | Install-GateDependency | Where-Object State -EQ 'failed')
    if ($unmet.Count) {
        Publish-GateLine -Text "GATE: FAILED (the pinned PowerShell modules did not install: $(@($unmet | ForEach-Object { "$($_.Name) $($_.Version): $($_.Detail)" }) -join '; '))"
        exit 1
    }
}
$env:TZ = 'UTC'
foreach ($name in @($manifest.Environment.Keys | Where-Object { $_ })) {
    if ([string]::IsNullOrWhiteSpace([Environment]::GetEnvironmentVariable($name))) { [Environment]::SetEnvironmentVariable($name, [string]$manifest.Environment[$name]) }
}
Set-Location -LiteralPath $RepoPath
if ($Only) { exit (Invoke-ManifestProbe -Manifest $manifest -RepoPath $RepoPath -Only $Only) }
exit (Invoke-ManifestGate -Manifest $manifest -RepoPath $RepoPath)
