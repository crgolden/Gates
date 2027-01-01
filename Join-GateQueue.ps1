#Requires -Version 7
[CmdletBinding()]
param(
    [string] $Repo,
    [string] $SessionId,
    [int] $OwnerProcessId,
    [switch] $Show,
    [switch] $Leave
)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$InformationPreference = [Management.Automation.ActionPreference]::Continue
$script:queueLeftLine = 'GATE QUEUE: owner {0} left the queue'
$script:queueRepoUnnamed = 'name the repo this session will gate: -Repo <Repo>'
$script:queuePlaceLine = 'GATE QUEUE: owner {0} is number {1} for {2}'
$script:queueRefusedExitCode = 1
$script:queueUnnamedProcessId = 0
. (Join-Path $PSScriptRoot 'GateOutput.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileWriteIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
. (Join-Path $PSScriptRoot 'GateFolderIO.ps1')
. (Join-Path $PSScriptRoot 'GateRunspaceIO.ps1')
. (Join-Path $PSScriptRoot 'GateSettings.ps1')
. (Join-Path $PSScriptRoot 'GateOwner.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
if ([string]::IsNullOrWhiteSpace($SessionId)) { $SessionId = Get-GateOwner }
if ($OwnerProcessId -le $script:queueUnnamedProcessId) { $OwnerProcessId = [int](Get-GateOwnerProcessId) }

Update-GateQueue
if ($Leave) {
    $head, $null = @(Get-GateQueue)
    $wasHead = $null -ne $head -and [string]::Equals([string]$head.sessionId, $SessionId, [StringComparison]::OrdinalIgnoreCase)
    Remove-FromGateQueue -SessionId $SessionId
    Write-Output ($script:queueLeftLine -f $SessionId)
    if ($wasHead -and -not (Get-GateSlotHolder)) { Write-GateQueueNext -From $SessionId }
} elseif (-not $Show) {
    if ([string]::IsNullOrWhiteSpace($Repo)) { throw $script:queueRepoUnnamed }
    $resolved = @(Resolve-GateQueueHead -Queue @(Get-GateQueue) -Now ([DateTimeOffset]::UtcNow) -Expiry (Get-GateQueueHeadExpiry))
    $refusal = Get-GateQueueJoinRefusal -Holder (Get-GateSlotHolder) -Queue $resolved -SessionId $SessionId
    if ($refusal) {
        Write-Output $refusal
        exit $script:queueRefusedExitCode
    }
    $place = Join-GateQueue -SessionId $SessionId -Repo $Repo -ProcessId $OwnerProcessId
    Write-Output ($script:queuePlaceLine -f $SessionId, $place, $Repo)
}
Write-Output (Format-GateSlotLine -Holder (Get-GateSlotHolder))
Write-Output (Format-GateQueue -Entries @(Get-GateQueue))
