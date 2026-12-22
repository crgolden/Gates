Set-StrictMode -Version Latest
$script:gateOwnerVariable = 'GATE_OWNER_VARIABLE'
$script:gateOwnerProcessVariable = 'GATE_OWNER_PROCESS_VARIABLE'
$script:gateUnparsedProcessId = 0

function ConvertTo-GateProcessId($Value) {
    $parsed = $script:gateUnparsedProcessId
    if ($null -eq $Value -or -not [int]::TryParse([string]$Value, [ref]$parsed) -or $parsed -le $script:gateUnparsedProcessId) { return $null }
    return $parsed
}

function Get-GateNamedValue([string]$Variable) {
    $name = Get-GateVariable -Name $Variable
    if ([string]::IsNullOrWhiteSpace($name)) { return $null }
    $value = Get-GateVariable -Name $name.Trim()
    if ([string]::IsNullOrWhiteSpace($value)) { return $null }
    return $value.Trim()
}

function Get-GateOwner {
    return Get-GateNamedValue -Variable $script:gateOwnerVariable
}

function Get-GateOwnerProcessId {
    return ConvertTo-GateProcessId -Value (Get-GateNamedValue -Variable $script:gateOwnerProcessVariable)
}

function Get-GateProcessStart([int]$ProcessId) {
    $process = Get-GateProcess -Id $ProcessId
    if (-not $process -or $null -eq $process.StartTime) { return $null }
    return $process.StartTime.ToUniversalTime().ToString($script:gateMomentFormat)
}

function Test-GateProcessLive($ProcessId, [string]$StartedAt) {
    $parsed = ConvertTo-GateProcessId -Value $ProcessId
    if ($null -eq $parsed) { return $false }
    $process = Get-GateProcess -Id $parsed
    if (-not $process) { return $false }
    if ($null -eq $process.StartTime) { return $true }
    return [string]::Equals($process.StartTime.ToUniversalTime().ToString($script:gateMomentFormat), $StartedAt, [StringComparison]::Ordinal)
}
