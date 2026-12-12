Set-StrictMode -Version Latest
$script:settingQueueHeadExpiryKey = 'queueHeadExpirySeconds'
$script:settingReservedCoresKey = 'stepConcurrencyReservedCores'
$script:settingGbPerWorkerKey = 'stepConcurrencyGbPerWorker'
$script:settingExcludedPathspecsKey = 'treeExcludedPathspecs'
$script:gateSettingKeys = @($script:settingQueueHeadExpiryKey, $script:settingReservedCoresKey, $script:settingGbPerWorkerKey, $script:settingExcludedPathspecsKey)

function Complete-GateSetting($Parsed) {
    $settings = @{}
    foreach ($key in $script:gateSettingKeys) { $settings[$key] = $null }
    if ($Parsed -isnot [Collections.IDictionary]) { return $settings }
    foreach ($key in $script:gateSettingKeys) { $settings[$key] = $Parsed[$key] }
    $settings
}

function Get-GateSetting([string]$Path = (Get-GateSettingsPath)) {
    return Complete-GateSetting -Parsed (Read-GateFileText -Path $Path | ConvertFrom-Json -AsHashtable)
}
