Set-StrictMode -Version Latest
$script:scriptBlockSessionState = [scriptblock].GetProperty('SessionStateInternal', [Reflection.BindingFlags]'Instance, NonPublic')
$script:gateWarmRunspaceSlot = 'gate-warm-runspaces'
$script:scriptJobScript = 'param([string]$folder, [string[]]$loader, [string]$command, [hashtable]$parameters) Set-Location -LiteralPath $folder; foreach ($file in $loader) { . $file }; & $command @parameters'
$script:jobRelaySliceMilliseconds = 100
$script:runspaceContainerTarget = 'Pester container'
$script:runspaceContainerAction = 'Bind the script block to this scope'
$script:runspaceJobAction = 'Start on its own runspace'
$script:jobWarningOriginLine = '{0} (from {1}:{2})'
$script:warmImportScript = 'param([object[]]$modules) foreach ($module in $modules) { Import-Module $module.name -RequiredVersion $module.version }'
$script:runspaceRelayScript = 'param([string]$entry, [hashtable]$parameters, $writer) $global:LASTEXITCODE = $null; & $entry @parameters *>&1 | ForEach-Object { $writer.WriteLine((ConvertTo-Json -Compress -InputObject "$_")) }; $global:LASTEXITCODE'

function Invoke-GateRunspaceRelay([string]$Entry, [hashtable]$Parameters, $Writer) {
    $runspace = [runspacefactory]::CreateRunspace($Host)
    $shell = [powershell]::Create()
    try {
        $runspace.Open()
        $shell.Runspace = $runspace
        $shell.AddScript($script:runspaceRelayScript).AddArgument($Entry).AddArgument($Parameters).AddArgument($Writer).Invoke()
    }
    finally {
        $shell.Dispose()
        $runspace.Dispose()
    }
}

function Get-GateImportedModule([string]$Name) {
    Get-Module -Name $Name
}

function Import-GateModule([string]$Name, [string]$RequiredVersion, [switch]$Force) {
    Import-Module $Name -RequiredVersion $RequiredVersion -Force:$Force
}

function Install-GateModule([string]$Name, [string]$RequiredVersion, [string]$Scope, [string]$Repository) {
    Install-Module -Name $Name -RequiredVersion $RequiredVersion -Scope $Scope -Repository $Repository -Force -SkipPublisherCheck -AllowClobber -ErrorAction Stop
}

function Invoke-GatePester([hashtable]$Configuration) {
    Invoke-Pester -Configuration (New-PesterConfiguration -Hashtable $Configuration)
}

function New-GatePesterContainer {
    [CmdletBinding(SupportsShouldProcess)]
    param([scriptblock]$ScriptBlock)
    if (-not $PSCmdlet.ShouldProcess($script:runspaceContainerTarget, $script:runspaceContainerAction)) { return }
    $script:scriptBlockSessionState.SetValue($ScriptBlock, $script:scriptBlockSessionState.GetValue({ }))
    New-PesterContainer -ScriptBlock $ScriptBlock
}

function Invoke-GateAnalyzer([string]$Path, [hashtable]$Options = @{}) {
    Invoke-ScriptAnalyzer -Path $Path @Options
}

function Get-GateWarmRunspaceQueue {
    $queue = [AppDomain]::CurrentDomain.GetData($script:gateWarmRunspaceSlot)
    if ($null -eq $queue) {
        $queue = [Collections.Concurrent.ConcurrentQueue[object]]::new()
        [AppDomain]::CurrentDomain.SetData($script:gateWarmRunspaceSlot, $queue)
    }
    , $queue
}

function Add-GateWarmRunspace([object[]]$Modules) {
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.Open()
    $shell = [powershell]::Create()
    $shell.Runspace = $runspace
    $null = $shell.AddScript($script:warmImportScript).AddArgument($Modules)
    (Get-GateWarmRunspaceQueue).Enqueue([pscustomobject]@{ Shell = $shell; Handle = $shell.BeginInvoke() })
}

function Get-GateWarmRunspaceCount {
    (Get-GateWarmRunspaceQueue).Count
}

function Receive-GateRunspace {
    $warm = $null
    if ((Get-GateWarmRunspaceQueue).TryDequeue([ref]$warm)) {
        $runspace = $warm.Shell.Runspace
        try { $null = $warm.Shell.EndInvoke($warm.Handle) }
        catch {
            $runspace.Dispose()
            throw
        }
        finally { $warm.Shell.Dispose() }
        return $runspace
    }
    $runspace = [runspacefactory]::CreateRunspace()
    $runspace.Open()
    $runspace
}

function Start-GateScriptJob {
    [OutputType([pscustomobject])]
    [CmdletBinding(SupportsShouldProcess)]
    param([string[]]$Loader, [string]$Command, [hashtable]$Parameters)
    if (-not $PSCmdlet.ShouldProcess($Command, $script:runspaceJobAction)) { return }
    $shell = [powershell]::Create()
    $shell.Runspace = Receive-GateRunspace
    $null = $shell.AddScript($script:scriptJobScript).AddArgument((Get-Location).ProviderPath).AddArgument($Loader).AddArgument($Command).AddArgument($Parameters)
    [pscustomobject]@{ Shell = $shell; Handle = $shell.BeginInvoke() }
}

function Get-GateWarningText($Record) {
    $origin = $Record.InvocationInfo
    if ($null -eq $origin -or [string]::IsNullOrWhiteSpace($origin.ScriptName)) { return $Record.Message }
    $script:jobWarningOriginLine -f $Record.Message, $origin.ScriptName, $origin.ScriptLineNumber
}

function Receive-GateJob {
    [CmdletBinding()]
    param($Job)
    $runspace = $Job.Shell.Runspace
    $streams = $Job.Shell.Streams
    try {
        $done = $false
        while (-not $done) {
            $done = $Job.Handle.AsyncWaitHandle.WaitOne($script:jobRelaySliceMilliseconds)
            foreach ($record in $streams.Information.ReadAll()) { $PSCmdlet.WriteInformation($record) }
            foreach ($record in $streams.Warning.ReadAll()) { $PSCmdlet.WriteWarning((Get-GateWarningText -Record $record)) }
        }
        try { $output = $Job.Shell.EndInvoke($Job.Handle) }
        catch [Management.Automation.MethodInvocationException] { throw $_.Exception.InnerException }
        foreach ($record in $streams.Error) { throw $record }
        $output
    }
    finally {
        $Job.Shell.Dispose()
        $runspace.Dispose()
    }
}
