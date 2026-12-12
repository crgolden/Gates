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
$ErrorActionPreference = 'Stop'
$InformationPreference = 'Continue'
. (Join-Path $PSScriptRoot 'GateOutput.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateSettings.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
if ([string]::IsNullOrWhiteSpace($SessionId)) { $SessionId = Get-GateOwner }
if ($OwnerProcessId -le 0) { $OwnerProcessId = [int](Get-GateOwnerProcessId) }

if ($Leave) {
    $queue = @(Get-GateQueue)
    $wasHead = $queue.Count -and [string]::Equals([string]$queue[0].sessionId, $SessionId, [StringComparison]::OrdinalIgnoreCase)
    Remove-FromGateQueue -SessionId $SessionId
    Write-Output "GATE QUEUE: owner $SessionId left the queue"
    if ($wasHead -and -not (Get-GateSlotHolder)) { Write-GateQueueNext -From $SessionId }
} elseif (-not $Show) {
    if ([string]::IsNullOrWhiteSpace($Repo)) { throw 'name the repo this session will gate: -Repo <Repo>' }
    $resolved = @(Resolve-GateQueueHead -Queue @(Get-GateQueue) -Now ([DateTimeOffset]::UtcNow) -Expiry (Get-GateQueueHeadExpiry))
    $refusal = Get-GateQueueJoinRefusal -Holder (Get-GateSlotHolder) -Queue $resolved -SessionId $SessionId
    if ($refusal) {
        Write-Output $refusal
        exit 1
    }
    $place = Join-GateQueue -SessionId $SessionId -Repo $Repo -ProcessId $OwnerProcessId
    Write-Output "GATE QUEUE: owner $SessionId is number $place for $Repo"
}
Write-Output (Format-GateSlotLine -Holder (Get-GateSlotHolder))
Write-Output (Format-GateQueue -Entries @(Get-GateQueue))
