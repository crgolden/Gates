param([Parameter(Mandatory)][string]$RepoPath, [Parameter(Mandatory)][string]$Only)
Set-StrictMode -Version Latest

$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$clientLoad = [Diagnostics.Stopwatch]::StartNew()
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateOutput.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateSettings.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
. (Join-Path $PSScriptRoot 'GateFolderIO.ps1')
. (Join-Path $PSScriptRoot 'GateOwner.ps1')
. (Join-Path $PSScriptRoot 'GatePipeIO.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
. (Join-Path $PSScriptRoot 'GateProbeKey.ps1')
. (Join-Path $PSScriptRoot 'GateProbeClient.ps1')
$clientLoaded = $clientLoad.Elapsed
$ErrorActionPreference = [Management.Automation.ActionPreference]::Continue
exit (Invoke-ProbeHostClient -RepoPath $RepoPath -Only $Only -LibraryRoot $PSScriptRoot -Loaded $clientLoaded)
