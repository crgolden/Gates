Set-StrictMode -Version Latest
$script:processVariableTarget = 'env:{0}'
$script:variableSetAction = 'Set'

function Get-GateVariable([string]$Name) {
    [Environment]::GetEnvironmentVariable($Name)
}

function Get-GateScopedVariable([string]$Name, [EnvironmentVariableTarget]$Scope) {
    [Environment]::GetEnvironmentVariable($Name, $Scope)
}

function Set-GateVariable {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [AllowNull()][object]$Value)
    if ($PSCmdlet.ShouldProcess(($script:processVariableTarget -f $Name), $script:variableSetAction)) { [Environment]::SetEnvironmentVariable($Name, $(if ($null -eq $Value) { [NullString]::Value } else { [string]$Value })) }
}

function Get-GateVariableTable {
    [Environment]::GetEnvironmentVariables()
}
