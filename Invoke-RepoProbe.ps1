param([Parameter(Mandatory)][string]$RepoPath, [Parameter(Mandatory)][string]$Only, [object[]]$Before)
Set-StrictMode -Version Latest

$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$InformationPreference = [Management.Automation.ActionPreference]::Continue
$libraryLoad = [Diagnostics.Stopwatch]::StartNew()
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateOutput.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileWriteIO.ps1')
. (Join-Path $PSScriptRoot 'GateSettings.ps1')
. (Join-Path $PSScriptRoot 'GateOwner.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
. (Join-Path $PSScriptRoot 'GateScratch.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
. (Join-Path $PSScriptRoot 'GateFolderIO.ps1')
. (Join-Path $PSScriptRoot 'GateRunspaceIO.ps1')
. (Join-Path $PSScriptRoot 'GateCommand.ps1')
. (Join-Path $PSScriptRoot 'GateSteps.ps1')
. (Join-Path $PSScriptRoot 'GateDependencies.ps1')
. (Join-Path $PSScriptRoot 'GateManifest.ps1')
$libraryLoaded = $libraryLoad.Elapsed
$ErrorActionPreference = [Management.Automation.ActionPreference]::Continue
exit (Invoke-ManifestProbeEntry -RepoPath $RepoPath -Only $Only -Clock $libraryLoad -Library $libraryLoaded -Before (Get-ProbeBefore -Handed $Before -Loaded $libraryLoad.Elapsed))
