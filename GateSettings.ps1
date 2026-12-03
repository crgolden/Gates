function Get-GateSetting([string]$Path = (Get-GateSettingsPath)) {
    return Read-GateFileText -Path $Path | ConvertFrom-Json
}
