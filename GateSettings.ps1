Set-StrictMode -Version Latest
$script:settingQueueHeadExpiryKey = 'queueHeadExpirySeconds'
$script:settingReservedCoresKey = 'stepConcurrencyReservedCores'
$script:settingGbPerWorkerKey = 'stepConcurrencyGbPerWorker'
$script:settingExcludedPathspecsKey = 'treeExcludedPathspecs'
$script:settingProbeHostAttachKey = 'probeHostAttachMilliseconds'
$script:settingProbeHostStartKey = 'probeHostStartSeconds'
$script:settingProbeHostPipePrefixKey = 'probeHostPipePrefix'
$script:settingProbeHostKeyLengthKey = 'probeHostKeyLength'
$script:settingProbeHostKeyFilesKey = 'probeHostKeyFiles'
$script:gateSettingKeys = @($script:settingQueueHeadExpiryKey, $script:settingReservedCoresKey, $script:settingGbPerWorkerKey, $script:settingExcludedPathspecsKey, $script:settingProbeHostAttachKey, $script:settingProbeHostStartKey, $script:settingProbeHostPipePrefixKey, $script:settingProbeHostKeyLengthKey, $script:settingProbeHostKeyFilesKey)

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
