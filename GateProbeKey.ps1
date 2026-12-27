Set-StrictMode -Version Latest
$script:probeHostKeyStart = 0
$script:probeHostKeyJoin = "`n"
$script:probeHostRecordSuffix = '.host.json'
$script:probeHostRecordPartSuffix = '.part'
$script:probeHostRecordPid = 'pid'
$script:probeHostRecordStarted = 'processStartedAt'
$script:probeHostRecordPipe = 'pipe'

function Get-ProbeHostKeyName($Settings, [string[]]$Parts) {
    $digest = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes(($Parts -join $script:probeHostKeyJoin))))
    return [string]$Settings[$script:settingProbeHostPipePrefixKey] + $digest.Substring($script:probeHostKeyStart, [int]$Settings[$script:settingProbeHostKeyLengthKey]).ToLowerInvariant()
}

function Get-ProbeHostPipeName([string]$Owner, [string]$LibraryRoot) {
    $settings = Get-GateSetting
    $hashes = @($settings[$script:settingProbeHostKeyFilesKey] | ForEach-Object { Get-GateFileHash -Path (Join-Path $LibraryRoot $_) })
    return Get-ProbeHostKeyName -Settings $settings -Parts (@($Owner, $LibraryRoot) + $hashes)
}

function Get-ProbeHostRecordPath([string]$Owner, [string]$LibraryRoot) {
    return Join-Path (Get-GateStateRoot) ((Get-ProbeHostKeyName -Settings (Get-GateSetting) -Parts @($Owner, $LibraryRoot)) + $script:probeHostRecordSuffix)
}

function Write-ProbeHostRecord([string]$Path, [string]$PipeName) {
    $part = $Path + $script:probeHostRecordPartSuffix
    $record = [ordered]@{ $script:probeHostRecordPid = $PID; $script:probeHostRecordStarted = Get-GateProcessStart -ProcessId $PID; $script:probeHostRecordPipe = $PipeName }
    New-GateDirectory -Path (Split-Path -Parent $Path)
    Write-GateFileText -Path $part -Text (ConvertTo-Json -Compress -InputObject $record)
    Move-GateFile -Path $part -Destination $Path
}

function Get-ProbeHostRunning([string]$Path) {
    if (-not (Test-GateFile -Path $Path)) { return $null }
    $record = Read-GateFileText -Path $Path | ConvertFrom-Json -AsHashtable -DateKind String
    if (-not (Test-GateProcessLive -ProcessId $record[$script:probeHostRecordPid] -StartedAt ([string]$record[$script:probeHostRecordStarted]))) { return $null }
    return [pscustomobject]@{ Process = Get-GateProcess -Id (ConvertTo-GateProcessId -Value $record[$script:probeHostRecordPid]); Pipe = [string]$record[$script:probeHostRecordPipe] }
}
