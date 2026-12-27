Set-StrictMode -Version Latest
$script:processVariableTarget = 'env:{0}'
$script:variableSetAction = 'Set'
$script:gateStateVariable = 'GATE_STATE_ROOT'
$script:gateEnvironmentVariable = 'GATE_ENVIRONMENT_DIRECTORY'
$script:fleetManifestVariable = 'GATE_FLEET_MANIFEST'
$script:gatePathVariables = @($script:gateStateVariable, $script:gateEnvironmentVariable, $script:fleetManifestVariable)

function Get-GateVariable([string]$Name) {
    [Environment]::GetEnvironmentVariable($Name)
}

function Get-GateScopedVariable([string]$Name, [EnvironmentVariableTarget]$Scope) {
    [Environment]::GetEnvironmentVariable($Name, $Scope)
}

function Expand-GateVariableText([string]$Text) {
    [Environment]::ExpandEnvironmentVariables($Text)
}

function Set-GateVariable {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [AllowNull()][object]$Value)
    if ($PSCmdlet.ShouldProcess(($script:processVariableTarget -f $Name), $script:variableSetAction)) { [Environment]::SetEnvironmentVariable($Name, $(if ($null -eq $Value) { [NullString]::Value } else { [string]$Value })) }
}

function Get-GateVariableTable {
    [Environment]::GetEnvironmentVariables()
}
