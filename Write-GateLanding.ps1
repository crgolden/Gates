#Requires -Version 7
[CmdletBinding()]
param([Parameter(Mandatory)][string]$RepoPath)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$InformationPreference = [Management.Automation.ActionPreference]::Continue
$script:landingRefusedLine = 'NOT RECORDED: {0}'
$script:landingRefusedExitCode = 1
. (Join-Path $PSScriptRoot 'GateOutput.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileWriteIO.ps1')
. (Join-Path $PSScriptRoot 'GateGitIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
. (Join-Path $PSScriptRoot 'GateFolderIO.ps1')
. (Join-Path $PSScriptRoot 'GateRunspaceIO.ps1')
. (Join-Path $PSScriptRoot 'GateCommand.ps1')
. (Join-Path $PSScriptRoot 'GateOwner.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
. (Join-Path $PSScriptRoot 'GateScratch.ps1')
. (Join-Path $PSScriptRoot 'GateSettings.ps1')
. (Join-Path $PSScriptRoot 'GateSteps.ps1')
. (Join-Path $PSScriptRoot 'GateCarry.ps1')
. (Join-Path $PSScriptRoot 'GateRecord.ps1')
. (Join-Path $PSScriptRoot 'GateManifest.ps1')
. (Join-Path $PSScriptRoot 'GateLanding.ps1')

$landed = Invoke-GateLanding -RepoPath ([IO.Path]::GetFullPath($RepoPath)) -Now ([DateTimeOffset]::UtcNow)
if ($landed.Refusal) {
    Write-Output ($script:landingRefusedLine -f $landed.Refusal)
    exit $script:landingRefusedExitCode
}
Write-Output (Format-GateLandingLine -Record $landed.Record)
