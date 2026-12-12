param(
    [Parameter(Mandatory)][string]$Path,
    [Parameter(Mandatory)][string]$Settings
)
Set-StrictMode -Version Latest

$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'ScriptAnalyzerReport.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
if (-not (Test-GateDirectory -Path $Path)) { throw "-Path names no folder: $Path" }
if (-not (Test-GateFile -Path $Settings)) { throw "-Settings names no file: $Settings" }
$pins = Read-GateFileText -Path (Join-Path $PSScriptRoot 'gate-dependencies.json') | ConvertFrom-Json
$pin = $pins.powershellModules | Where-Object name -EQ 'PSScriptAnalyzer' | Select-Object -First 1
$checkout = [IO.Path]::GetFullPath($Path).TrimEnd('\').ToLowerInvariant()
$key = [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([Text.Encoding]::UTF8.GetBytes($checkout))).Substring(0, 16)
$cachePath = Join-Path (Get-GateStateRoot) "script-analyzer\$key.json"
$report = Get-ScriptAnalyzerReport -Path $Path -Settings $Settings -Version $pin.version -CachePath $cachePath
$report.Lines
exit $report.ExitCode
