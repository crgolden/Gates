Set-StrictMode -Version Latest
$script:probeHostEntryName = 'Invoke-RepoProbe.ps1'
$script:probeHostStoppedLine = 'PROBE: FAILED (the probe host stopped on an error: {0})'
$script:probeHostNoCode = 1
$script:probeHostTakeUpPhase = 'the probe host''s take-up of the probe, its environment and its folder'
$script:probeHostThreadsPerProbe = 2
$script:probeHostWarmTarget = 'warm runspaces'
$script:probeHostWarmAction = 'Fill to {0}'
$script:probeHostEnvironmentTarget = 'process environment'
$script:probeHostEnvironmentAction = 'Set the probe''s variables'

function Update-ProbeHostWarmRunspace {
    [CmdletBinding(SupportsShouldProcess)]
    param([object[]]$Modules, [int]$Count)
    if (-not $PSCmdlet.ShouldProcess($script:probeHostWarmTarget, ($script:probeHostWarmAction -f $Count))) { return }
    for ($held = Get-GateWarmRunspaceCount; $held -lt $Count; $held++) { Add-GateWarmRunspace -Modules $Modules }
}

function Get-ProbeHostBefore([object[]]$Phases, [TimeSpan]$TakeUp) {
    foreach ($phase in @($Phases)) { [pscustomobject]@{ Elapsed = [TimeSpan]::FromSeconds([double]$phase.Seconds); Name = [string]$phase.Name } }
    [pscustomobject]@{ Elapsed = $TakeUp; Name = $script:probeHostTakeUpPhase }
}

function ConvertTo-ProbeHostLine([string]$Text) {
    return ConvertTo-Json -Compress -InputObject $Text
}

function Get-ProbeHostVariableChange([Collections.IDictionary]$Current, [Collections.IDictionary]$Requested) {
    $wanted = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($name in $Requested.Keys) { $null = $wanted.Add([string]$name) }
    foreach ($name in $Current.Keys) {
        if (-not $wanted.Contains([string]$name)) { [pscustomobject]@{ Name = [string]$name; Value = $null } }
    }
    foreach ($name in $Requested.Keys) { [pscustomobject]@{ Name = [string]$name; Value = [string]$Requested[$name] } }
}

function Set-ProbeHostEnvironment {
    [CmdletBinding(SupportsShouldProcess)]
    param([Collections.IDictionary]$Requested)
    if (-not $PSCmdlet.ShouldProcess($script:probeHostEnvironmentTarget, $script:probeHostEnvironmentAction)) { return }
    foreach ($change in @(Get-ProbeHostVariableChange -Current (Get-GateVariableTable) -Requested $Requested)) {
        Set-GateVariable -Name $change.Name -Value $change.Value
    }
}

function Get-ProbeHostCode($Output) {
    $first, $rest = @($Output)
    if ($first -is [int] -and $null -eq $rest) { return [int]$first }
    return $script:probeHostNoCode
}

function Invoke-ProbeHostRequest($Stream, [string]$LibraryRoot) {
    $received = [Diagnostics.Stopwatch]::StartNew()
    $writer = New-GatePipeWriter -Stream $Stream
    try {
        $request = Read-GatePipeLine -Reader (New-GatePipeReader -Stream $Stream) | ConvertFrom-Json -AsHashtable
        Set-ProbeHostEnvironment -Requested $request.Environment
        Set-GateFolder -Path $request.Directory
        $before = @(Get-ProbeHostBefore -Phases $request.Phases -TakeUp $received.Elapsed)
        $output = Invoke-GateRunspaceRelay -Entry (Join-Path $LibraryRoot $script:probeHostEntryName) -Parameters @{ RepoPath = $request.RepoPath; Only = $request.Only; Before = $before } -Writer $writer
        $code = Get-ProbeHostCode -Output $output
    }
    catch {
        Write-GatePipeLine -Writer $writer -Text (ConvertTo-ProbeHostLine -Text ($script:probeHostStoppedLine -f $_.Exception.Message))
        $code = $script:probeHostNoCode
    }
    finally { Set-GateFolder -Path (Get-GateTempFolder) }
    Write-GatePipeLine -Writer $writer -Text "$code"
}

function Invoke-ProbeHostLoop([string]$PipeName, [string]$LibraryRoot) {
    $ownerProcessId = Get-GateOwnerProcessId
    $owner = if ($null -ne $ownerProcessId) { Get-GateProcess -Id $ownerProcessId }
    if ($null -eq $owner) { return }
    $ownerExit = Wait-GateProcessExit -Process $owner
    Set-GateFolder -Path (Get-GateTempFolder)
    $modules = Get-GateDependency
    $server = New-GatePipeServer -Name $PipeName
    Write-ProbeHostRecord -Path (Get-ProbeHostRecordPath -Owner (Get-GateOwner) -LibraryRoot $LibraryRoot) -PipeName $PipeName
    Update-ProbeHostWarmRunspace -Modules $modules -Count $script:probeHostThreadsPerProbe
    while (Wait-GatePipeClient -Wait (Start-GatePipeWait -Server $server) -Until $ownerExit) {
        $next = New-GatePipeServer -Name $PipeName
        try { Invoke-ProbeHostRequest -Stream $server -LibraryRoot $LibraryRoot }
        finally { Close-GatePipe -Stream $server }
        $server = $next
        Update-ProbeHostWarmRunspace -Modules $modules -Count $script:probeHostThreadsPerProbe
    }
    Close-GatePipe -Stream $server
}
