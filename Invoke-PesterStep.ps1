param(
    [Parameter(Mandatory)][string]$RepoPath,
    [Parameter(Mandatory)][string]$Paths,
    [string]$Coverage,
    [string]$Report,
    [int]$Throttle,
    [switch]$Sequential,
    [switch]$Isolated
)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$load = [Diagnostics.Stopwatch]::StartNew()
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileWriteIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
. (Join-Path $PSScriptRoot 'GateFolderIO.ps1')
. (Join-Path $PSScriptRoot 'GateRunspaceIO.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'Shared\PureCommands.ps1')
. (Join-Path $PSScriptRoot 'GateIsolation.ps1')
. (Join-Path $PSScriptRoot 'GatePester.ps1')
. (Join-Path $PSScriptRoot 'GateGitIO.ps1')
. (Join-Path $PSScriptRoot 'GateSteps.ps1')
. (Join-Path $PSScriptRoot 'GateCoverage.ps1')
. (Join-Path $PSScriptRoot 'GatePesterSuites.ps1')
$modules = $load.Elapsed
Import-GatePester
$loaded = $load.Elapsed
$label = $script:pesterUnitsLabel
Show-GateConsoleLine -Text (Get-GatePesterLoadLine -Label $label -Startup ((Get-GateProcessAge) - $loaded) -Modules $modules -Import ($loaded - $modules))
$suites = @(Get-GatePesterSuiteFile -RepoPath $RepoPath -Paths ($Paths -split ','))
$sources = if ($Coverage) { @(Get-GatePesterCoverageFile -RepoPath $RepoPath -Patterns ($Coverage -split ',')) } else { @() }
$result = Invoke-GatePesterSuite -Suites $suites -Label $label -CoveragePaths $sources -CoverageReport $Report -Throttle $Throttle -RepoRoot $RepoPath -Sequential:$Sequential -Isolated:$Isolated
Show-GateConsoleLine -Text (Get-GatePesterSuiteLine -Label $label -Suite ($load.Elapsed - $loaded))
Show-GatePesterResult -Result $result
exit $result.ExitCode
