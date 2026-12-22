Set-StrictMode -Version Latest
$script:isolationAliasType = 'Alias'
$script:isolationApplicationType = 'Application'
$script:isolationCmdletType = 'Cmdlet'
$script:isolationScriptType = 'ExternalScript'
$script:isolationFunctionTypes = @('Function', 'Filter')
$script:isolationCallerFrame = 1
$script:isolationRefusal = "unit isolation: the {0} '{1}' ran from {2}, which a unit test reaches only through a mocked adapter"
$script:isolationBroken = "unit isolation: the hook could not judge '{0}': {1}"
$script:isolationFailedLine = '{0} PESTER: FAILED ({1} call(s) the unit run refused)'

function Get-GateIsolationTarget($Command, $State) {
    if ([string]$Command.CommandType -eq $State.AliasType -and $null -ne $Command.ResolvedCommand) { return $Command.ResolvedCommand }
    return $Command
}

function Test-GateIsolationPath([string]$Path, $State) {
    -not [string]::IsNullOrWhiteSpace($Path) -and $Path.StartsWith($State.Root, [StringComparison]::OrdinalIgnoreCase)
}

function Test-GateIsolationCommand($Command, $State) {
    $target = & $State.Target -Command $Command -State $State
    $type = [string]$target.CommandType
    if ($type -eq $State.ApplicationType) { return $true }
    if ($type -eq $State.CmdletType) { return -not $State.PureCommands.Contains($target.Name) }
    if ($State.FunctionTypes -notcontains $type -or $null -eq $target.Module) { return $false }
    $target.Module.Name -ne $State.PesterModule -and -not (& $State.InRoot -Path $target.Module.ModuleBase -State $State)
}

function Get-GateIsolationState([string]$RepoRoot) {
    [pscustomobject]@{
        Root            = [IO.Path]::TrimEndingDirectorySeparator([IO.Path]::GetFullPath($RepoRoot)) + [IO.Path]::DirectorySeparatorChar
        PureCommands    = [Collections.Generic.HashSet[string]]::new([string[]]$script:powerShellPureCommands, [StringComparer]::OrdinalIgnoreCase)
        PesterModule    = $script:pesterModule
        AliasType       = $script:isolationAliasType
        ApplicationType = $script:isolationApplicationType
        CmdletType      = $script:isolationCmdletType
        ScriptType      = $script:isolationScriptType
        FunctionTypes   = $script:isolationFunctionTypes
        CallerFrame     = $script:isolationCallerFrame
        Refusal         = $script:isolationRefusal
        Broken          = $script:isolationBroken
        Target          = ${function:Get-GateIsolationTarget}
        InRoot          = ${function:Test-GateIsolationPath}
        Judge           = ${function:Test-GateIsolationCommand}
        Refuse          = ${function:Add-GateIsolationRefusal}
        Hold            = ${function:Use-GateIsolationHold}
        Busy            = $false
        Judged          = [Collections.Generic.Dictionary[object, bool]]::new([Collections.Generic.ReferenceEqualityComparer]::Instance)
        Held            = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::OrdinalIgnoreCase)
        Refusals        = [Collections.Generic.List[string]]::new()
    }
}

function Add-GateIsolationRefusal($Lookup, [string]$Caller, $State) {
    $target = & $State.Target -Command $Lookup.Command -State $State
    $message = $State.Refusal -f ([string]$target.CommandType).ToLowerInvariant(), $target.Name, $Caller
    $State.Refusals.Add($message)
    $Lookup.CommandScriptBlock = { throw [InvalidOperationException]::new($message) }.GetNewClosure()
}

function Use-GateIsolationHold($Lookup, $State) {
    $file = $Lookup.Command
    $contents = $file.ScriptContents
    $held = $null
    if (-not $State.Held.TryGetValue($file.Path, [ref]$held) -or $held.Contents -cne $contents) {
        $held = [pscustomobject]@{ Contents = $contents; Command = $file }
        $State.Held[$file.Path] = $held
    }
    $Lookup.Command = $held.Command
}

function Get-GateIsolationAction($State) {
    {
        [System.Diagnostics.DebuggerHidden()]
        param([string]$Name, $Lookup)
        if ($State.Busy -or $null -eq $Lookup.Command) { return }
        if ([string]$Lookup.Command.CommandType -eq $State.ScriptType) {
            $State.Busy = $true
            try { & $State.Hold -Lookup $Lookup -State $State }
            catch { $State.Refusals.Add(($State.Broken -f $Name, $_.Exception.Message)) }
            finally { $State.Busy = $false }
            return
        }
        $refusable = $false
        $State.Busy = $true
        try {
            if (-not $State.Judged.TryGetValue($Lookup.Command, [ref]$refusable)) {
                $refusable = & $State.Judge -Command $Lookup.Command -State $State
                $State.Judged[$Lookup.Command] = $refusable
            }
            if (-not $refusable) { return }
            $frames = @(Get-PSCallStack)
            if ($frames.Count -le $State.CallerFrame) { return }
            $caller = [string]$frames[$State.CallerFrame].ScriptName
            if ([string]::IsNullOrWhiteSpace($caller) -or -not $caller.StartsWith($State.Root, [StringComparison]::OrdinalIgnoreCase)) { return }
            & $State.Refuse -Lookup $Lookup -Caller $caller -State $State
        }
        catch { $State.Refusals.Add(($State.Broken -f $Name, $_.Exception.Message)) }
        finally { $State.Busy = $false }
    }.GetNewClosure()
}

function Invoke-GateIsolated([string]$RepoRoot, [scriptblock]$Body) {
    $state = Get-GateIsolationState -RepoRoot $RepoRoot
    $previous = Get-GateCommandLookupAction
    Set-GateCommandLookupAction -Action (New-GateCommandLookupDispatch -Judged $state.Judged -Action (Get-GateIsolationAction -State $state))
    try { $returned = & $Body }
    finally { Set-GateCommandLookupAction -Action $previous }
    [pscustomobject]@{ Value = $returned; Refusals = [string[]]@($state.Refusals | Sort-Object -Unique) }
}

function Add-GateIsolationVerdict($Result, [string[]]$Refusals, [string]$Label) {
    $refused = @($Refusals | Where-Object { $_ })
    if (-not $refused.Count) { return $Result }
    $lines = @($Result.Lines) + @($refused | ForEach-Object { $script:pesterFailMark + $_ }) + @($script:isolationFailedLine -f $Label, $refused.Count)
    return ConvertTo-GatePesterResult -ExitCode $script:commandFailed -Lines $lines
}
