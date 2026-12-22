param(
    [Parameter(Mandatory)][string]$Path,
    [Parameter(Mandatory)][string]$Settings
)
Set-StrictMode -Version Latest

$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$script:analyzerPathAbsent = '-Path names no folder: {0}'
$script:analyzerSettingsAbsent = '-Settings names no file: {0}'
$script:analyzerPinFile = 'gate-dependencies.json'
$script:analyzerModuleName = 'PSScriptAnalyzer'
$script:analyzerKeyStart = 0
$script:analyzerKeyLength = 16
$script:analyzerCacheFormat = 'script-analyzer\{0}.json'
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileWriteIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
. (Join-Path $PSScriptRoot 'GateFolderIO.ps1')
. (Join-Path $PSScriptRoot 'GateRunspaceIO.ps1')
. (Join-Path $PSScriptRoot 'ScriptAnalyzerReport.ps1')
. (Join-Path $PSScriptRoot 'GateOwner.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
if (-not (Test-GateDirectory -Path $Path)) { throw ($script:analyzerPathAbsent -f $Path) }
if (-not (Test-GateFile -Path $Settings)) { throw ($script:analyzerSettingsAbsent -f $Settings) }
$pins = Read-GateFileText -Path (Join-Path $PSScriptRoot $script:analyzerPinFile) | ConvertFrom-Json
$pin, $null = @($pins.powershellModules | Where-Object name -EQ $script:analyzerModuleName)
$checkout = [IO.Path]::GetFullPath($Path).TrimEnd([IO.Path]::DirectorySeparatorChar).ToLowerInvariant()
$key = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($checkout))).Substring($script:analyzerKeyStart, $script:analyzerKeyLength)
$cachePath = Join-Path (Get-GateStateRoot) ($script:analyzerCacheFormat -f $key)
$report = Get-ScriptAnalyzerReport -Path $Path -Settings $Settings -Version $pin.version -CachePath $cachePath
$report.Lines
exit $report.ExitCode
