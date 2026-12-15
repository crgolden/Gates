param(
    [Parameter(Mandatory)][string]$RepoPath,
    [Parameter(Mandatory)][string]$Paths,
    [string]$Coverage,
    [string]$Report,
    [string]$Only,
    [string]$OnlyFile,
    [int]$Throttle,
    [switch]$Sequential,
    [switch]$Isolated
)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$script:pesterProbeLabel = 'PROBE'
$script:pesterUnitsLabel = 'UNITS'
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateGitIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GateSteps.ps1')
. (Join-Path $PSScriptRoot 'GateCoverage.ps1')
. (Join-Path $PSScriptRoot 'Shared\PureCommands.ps1')
. (Join-Path $PSScriptRoot 'GateIsolation.ps1')
. (Join-Path $PSScriptRoot 'GatePester.ps1')
. (Join-Path $PSScriptRoot 'GatePesterSuites.ps1')
$suites = if ($OnlyFile) { @(Join-Path $RepoPath $OnlyFile) } else { @(Get-GatePesterSuiteFile -RepoPath $RepoPath -Paths ($Paths -split ',')) }
$sources = if ($Only -or -not $Coverage) { @() } else { @(Get-GatePesterCoverageFile -RepoPath $RepoPath -Patterns ($Coverage -split ',')) }
$result = Invoke-GatePesterSuite -Suites $suites -Label $(if ($Only) { $script:pesterProbeLabel } else { $script:pesterUnitsLabel }) -Only $Only -CoveragePaths $sources -CoverageReport $Report -Throttle $Throttle -RepoRoot $RepoPath -Sequential:$Sequential -Isolated:$Isolated
Show-GatePesterResult -Result $result
exit $result.ExitCode
