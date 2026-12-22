Set-StrictMode -Version Latest
$script:probeHostScript = 'Invoke-ProbeHost.ps1'
$script:probeHostArgumentsFormat = '{0} "{1}" -PipeName {2}'
$script:probeHostArgumentJoin = ' '
$script:probeHostRequestDepth = 3
$script:probeHostUnreachedLine = 'PROBE: FAILED (the probe host started on pipe {0} exited before it answered)'
$script:probeHostClosedLine = 'PROBE: FAILED (the probe host closed its pipe before the probe''s exit code)'
$script:probeClientStartPhase = 'the probe''s pwsh start and its entry''s owner check, before the probe client''s load'
$script:probeClientLoadPhase = 'the probe client''s load'
$script:probeHostAttachPhase = 'the probe host''s key and the attach to the running host'
$script:probeHostStartedPhase = 'the probe host''s key, the start of a new host and the attach to it'
$script:probeClientFailed = 1

function Get-ProbeClientPhase([TimeSpan]$Elapsed, [string]$Name) {
    return [ordered]@{ Name = $Name; Seconds = $Elapsed.TotalSeconds }
}

function Get-ProbeHostRequest([string]$RepoPath, [string]$Only, [object[]]$Phases) {
    return [ordered]@{
        RepoPath    = $RepoPath
        Only        = $Only
        Directory   = Get-GateFolder
        Environment = Get-GateVariableTable
        Phases      = $Phases
    } | ConvertTo-Json -Compress -Depth $script:probeHostRequestDepth
}

function Connect-ProbeHost([string]$PipeName, [string]$LibraryRoot) {
    $running = Get-ProbeHostRunning -Path (Get-ProbeHostRecordPath -Owner (Get-GateOwner) -LibraryRoot $LibraryRoot)
    if ($running -and [string]::Equals($running.Pipe, $PipeName, [StringComparison]::Ordinal)) {
        $stream = Connect-GatePipe -Name $PipeName -Until (Wait-GateProcessExit -Process $running.Process)
        if ($stream) { return [pscustomobject]@{ Stream = $stream; Phase = $script:probeHostAttachPhase } }
    }
    elseif ($running) { Stop-GateProcess -Process $running.Process }
    $started = Start-GateHiddenProcess -FilePath $script:childPowerShell -Folder (Get-GateTempFolder) -Arguments ($script:probeHostArgumentsFormat -f ($script:childPowerShellFileArguments -join $script:probeHostArgumentJoin), (Join-Path $LibraryRoot $script:probeHostScript), $PipeName)
    $stream = Connect-GatePipe -Name $PipeName -Until (Wait-GateProcessExit -Process $started)
    if ($stream) { return [pscustomobject]@{ Stream = $stream; Phase = $script:probeHostStartedPhase } }
    Show-GateConsoleLine -Text ($script:probeHostUnreachedLine -f $PipeName)
    return $null
}

function Receive-ProbeHostResult($Stream) {
    $reader = New-GatePipeReader -Stream $Stream
    while ($null -ne ($line = Read-GatePipeLine -Reader $reader)) {
        $value = ConvertFrom-Json -InputObject $line
        if ($value -is [string]) { Show-GateConsoleLine -Text $value }
        else { return [int]$value }
    }
    Show-GateConsoleLine -Text $script:probeHostClosedLine
    return $script:probeClientFailed
}

function Invoke-ProbeHostClient([string]$RepoPath, [string]$Only, [string]$LibraryRoot, [TimeSpan]$Loaded) {
    $started = (Get-GateProcessAge) - $Loaded
    $attach = [Diagnostics.Stopwatch]::StartNew()
    $connection = Connect-ProbeHost -PipeName (Get-ProbeHostPipeName -Owner (Get-GateOwner) -LibraryRoot $LibraryRoot) -LibraryRoot $LibraryRoot
    if (-not $connection) { return $script:probeClientFailed }
    $phases = @(
        (Get-ProbeClientPhase -Elapsed $started -Name $script:probeClientStartPhase)
        (Get-ProbeClientPhase -Elapsed $Loaded -Name $script:probeClientLoadPhase)
        (Get-ProbeClientPhase -Elapsed $attach.Elapsed -Name $connection.Phase)
    )
    try {
        Write-GatePipeLine -Writer (New-GatePipeWriter -Stream $connection.Stream) -Text (Get-ProbeHostRequest -RepoPath $RepoPath -Only $Only -Phases $phases)
        return Receive-ProbeHostResult -Stream $connection.Stream
    }
    finally { Close-GatePipe -Stream $connection.Stream }
}
