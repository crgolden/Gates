#Requires -Version 7
[CmdletBinding()]
param([Parameter(Mandatory)][string]$RepoPath)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$InformationPreference = 'Continue'
. (Join-Path $PSScriptRoot 'GateOutput.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateGitIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateCommand.ps1')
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
    Write-Output "NOT RECORDED: $($landed.Refusal)"
    exit 1
}
Write-Output (Format-GateLandingLine -Record $landed.Record)
