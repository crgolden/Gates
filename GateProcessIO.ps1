Set-StrictMode -Version Latest
$script:childPowerShell = 'pwsh'
$script:childPowerShellFileArguments = @('-NoProfile', '-File')
$script:gateRunKindVariable = 'GATE_RUN_KIND'
$script:gateTriageRunKind = 'triage'
$script:gateRunKindRefusal = "{0} '{1}' is neither unset nor {2}"
$script:commandSucceeded = 0
$script:commandFailed = 1
$script:pythonModuleOption = '-m'
$script:typeCheckModule = 'mypy'
$script:processSetAction = 'Set'
$script:commandLookupTarget = 'PostCommandLookupAction'
$script:processStartAction = 'Start a hidden process'
$script:processStopAction = 'Stop the process'
$script:lookupDispatchAction = 'Compile the command lookup dispatch'
$script:posixShell = '/bin/sh'
$script:posixShellCommandOption = '-c'
$script:posixDetachedFormat = '"{0}" {1} </dev/null >/dev/null 2>&1 & echo $!'

function Start-GateHiddenProcess {
    [OutputType([Diagnostics.Process])]
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$FilePath, [string]$Arguments, [string]$Folder)
    if (-not $PSCmdlet.ShouldProcess($FilePath, $script:processStartAction)) { return }
    $start = [Diagnostics.ProcessStartInfo]::new($FilePath, $Arguments)
    if (-not $IsWindows) {
        $start = [Diagnostics.ProcessStartInfo]::new($script:posixShell)
        $start.ArgumentList.Add($script:posixShellCommandOption)
        $start.ArgumentList.Add(($script:posixDetachedFormat -f $FilePath, $Arguments))
        $start.RedirectStandardOutput = $true
    }
    $start.WorkingDirectory = $Folder
    $start.UseShellExecute = $IsWindows
    $start.WindowStyle = [Diagnostics.ProcessWindowStyle]::Hidden
    $started = [Diagnostics.Process]::Start($start)
    if ($IsWindows) { return $started }
    $detached = $started.StandardOutput.ReadLine()
    $started.WaitForExit()
    [Diagnostics.Process]::GetProcessById([int]$detached)
}

function Get-GateProcess([int]$Id) {
    Get-Process -Id $Id -ErrorAction SilentlyContinue
}

function Wait-GateProcessExit {
    [OutputType([Threading.Tasks.Task])]
    param($Process)
    $Process.WaitForExitAsync()
}

function Stop-GateProcess {
    [CmdletBinding(SupportsShouldProcess)]
    param($Process)
    if ($PSCmdlet.ShouldProcess($Process.Id, $script:processStopAction)) { $Process.Kill() }
}

function Get-GateCimInstance([string]$ClassName) {
    Get-CimInstance $ClassName -ErrorAction Stop
}

function Get-GateProcessorCount {
    [Environment]::ProcessorCount
}

function Get-GateAvailableMemory {
    [GC]::GetGCMemoryInfo().TotalAvailableMemoryBytes
}

function Get-GateMachineName {
    [Environment]::MachineName
}

function Get-GateAccountName {
    [Environment]::UserName
}

function Get-GateCommandLookupAction {
    $ExecutionContext.InvokeCommand.PostCommandLookupAction
}

function Set-GateCommandLookupAction {
    [CmdletBinding(SupportsShouldProcess)]
    param([AllowNull()][EventHandler[Management.Automation.CommandLookupEventArgs]]$Action)
    if ($PSCmdlet.ShouldProcess($script:commandLookupTarget, $script:processSetAction)) { $ExecutionContext.InvokeCommand.PostCommandLookupAction = $Action }
}

$script:gateLookupDispatchType = 'GateLookupDispatch'
$script:gateLookupDispatchSource = @'
using System;
using System.Collections.Generic;
using System.Management.Automation;
public sealed class GateLookupDispatch {
    readonly Dictionary<object, bool> judged;
    readonly EventHandler<CommandLookupEventArgs> action;
    public GateLookupDispatch(Dictionary<object, bool> judged, EventHandler<CommandLookupEventArgs> action) {
        this.judged = judged;
        this.action = action;
    }
    public void OnLookup(object sender, CommandLookupEventArgs lookup) {
        CommandInfo command = lookup.Command;
        if (command == null) { return; }
        bool refusable;
        if (command.CommandType != CommandTypes.ExternalScript && judged.TryGetValue(command, out refusable) && !refusable) { return; }
        action(sender, lookup);
    }
}
'@

function New-GateCommandLookupDispatch {
    [OutputType([EventHandler[Management.Automation.CommandLookupEventArgs]])]
    [CmdletBinding(SupportsShouldProcess)]
    param([Collections.Generic.Dictionary[object, bool]]$Judged, [scriptblock]$Action)
    if (-not $PSCmdlet.ShouldProcess($script:commandLookupTarget, $script:lookupDispatchAction)) { return }
    if (-not ($script:gateLookupDispatchType -as [type])) { Add-Type -TypeDefinition $script:gateLookupDispatchSource }
    $dispatch = [GateLookupDispatch]::new($Judged, [EventHandler[Management.Automation.CommandLookupEventArgs]]$Action)
    [EventHandler[Management.Automation.CommandLookupEventArgs]]$dispatch.OnLookup
}

function Get-GateProcessAge {
    [DateTimeOffset]::UtcNow - [DateTimeOffset][Diagnostics.Process]::GetCurrentProcess().StartTime
}

function Invoke-GateNative([string]$Command, [string[]]$Arguments) {
    & $Command @Arguments
}

function Find-GateCommandPath([string]$Name) {
    $found, $null = @(Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue)
    if ($found) { $found.Source }
}

function Invoke-GateCommand([string]$Command, [string[]]$Arguments) {
    $global:LASTEXITCODE = $null
    $output = @(& $Command @Arguments 2>$null)
    [pscustomobject]@{ ExitCode = $global:LASTEXITCODE; Output = [string[]]$output }
}

function Invoke-GateCommandWithError([string]$Command, [string[]]$Arguments) {
    $global:LASTEXITCODE = $null
    $output = @(& $Command @Arguments 2>&1 | ForEach-Object { "$_" })
    [pscustomobject]@{ ExitCode = $global:LASTEXITCODE; Output = [string[]]$output }
}

function Invoke-GateEntry([string]$Path, [hashtable]$Parameters) {
    $global:LASTEXITCODE = $null
    & $Path @Parameters
}

function Invoke-GateScriptToLog([string]$Script, [string[]]$Arguments, [string]$LogPath) {
    $global:LASTEXITCODE = $null
    & pwsh -File $Script @Arguments *>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $LogPath | ForEach-Object { Write-Information -MessageData $_ }
    $global:LASTEXITCODE
}
