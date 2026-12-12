Set-StrictMode -Version Latest
$script:childPowerShell = 'pwsh'
$script:childPowerShellFileArguments = @('-NoProfile', '-File')
$script:gateRunKindVariable = 'GATE_RUN_KIND'
$script:gateTriageRunKind = 'triage'
$script:gateRunKindRefusal = "{0} '{1}' is neither unset nor {2}"
$script:machineNameVariable = 'COMPUTERNAME'
$script:commandSucceeded = 0
$script:commandFailed = 1
$script:pythonModuleOption = '-m'
$script:typeCheckModule = 'mypy'

function Get-GateVariable([string]$Name) {
    [Environment]::GetEnvironmentVariable($Name)
}

function Get-GateScopedVariable([string]$Name, [EnvironmentVariableTarget]$Scope) {
    [Environment]::GetEnvironmentVariable($Name, $Scope)
}

function Set-GateVariable {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [AllowNull()][object]$Value)
    if ($PSCmdlet.ShouldProcess("env:$Name", 'Set')) { [Environment]::SetEnvironmentVariable($Name, $(if ($null -eq $Value) { [NullString]::Value } else { [string]$Value })) }
}

function Enter-GateFolder([string]$Path) {
    Push-Location -LiteralPath $Path
}

function Exit-GateFolder {
    Pop-Location
}

function Invoke-GateNative([string]$Command, [string[]]$Arguments) {
    & $Command @Arguments
}

function Find-GateCommandPath([string]$Name) {
    Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue | Select-Object -First 1 -ExpandProperty Source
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

function Invoke-GateScriptToLog([string]$Script, [string[]]$Arguments, [string]$LogPath) {
    $global:LASTEXITCODE = $null
    & pwsh -File $Script @Arguments *> $LogPath
    $global:LASTEXITCODE
}
