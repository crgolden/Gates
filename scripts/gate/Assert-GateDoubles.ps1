param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$script:doubleSuiteFolders = @('Tests', 'CodeStyle/Tests', 'CommentAudit/Tests', 'integration')
$script:doubleScriptFilter = '*.ps1'
$script:doubleProblemFormat = "a stand-in's parameters differ from the real function's: {0}"
$script:doubleNoneChecked = 'no stand-in function was checked, so the contract judged nothing'
$script:doubleFewestChecked = 1
$script:doublePlantSuite = 'Tests/GateOrigin.Tests.ps1'
$script:doublePlantPattern = 'function Write-Row\(\[string\]\$name,'
$script:doublePlantReplacement = 'function Write-Row([string]$planted,'
$script:doublePlantMark = '*Write-Row*'
$script:doublePlantMissed = 'the contract no longer catches Tests/GateOrigin.Tests.ps1 with its Write-Row stub''s parameter renamed'
$script:doubleFailedLine = 'GATE DOUBLES: FAILED'
$script:doublePassedLine = 'GATE DOUBLES: PASSED'
$script:doubleFailedExitCode = 1
$script:doublePassedExitCode = 0
. (Join-Path $PSScriptRoot 'DoubleContract.ps1')
$folders = @($Repo) + @($script:doubleSuiteFolders | ForEach-Object { Join-Path $Repo $_ })
$scripts = @($folders | ForEach-Object { Get-ChildItem -LiteralPath $_ -Filter $script:doubleScriptFilter -File } | ForEach-Object { $_.FullName })
$modules = [ordered]@{}
foreach ($path in Select-GateModule $scripts) { $modules[$path] = [IO.File]::ReadAllText($path) }
$standIns = [ordered]@{}
foreach ($path in Select-GateStandIn $scripts) { $standIns[$path] = [IO.File]::ReadAllText($path) }
$report = Get-ContractReport $modules $standIns
$problems = [Collections.Generic.List[string]]::new()
foreach ($problem in $report.Problems) { $problems.Add(($script:doubleProblemFormat -f $problem)) }
if ($report.Checked -lt $script:doubleFewestChecked) { $problems.Add($script:doubleNoneChecked) }

$plant = Join-Path $Repo $script:doublePlantSuite
$suite = [IO.File]::ReadAllText($plant)
$renamed = $suite -replace $script:doublePlantPattern, $script:doublePlantReplacement
$caught = $renamed -cne $suite -and [bool]@((Get-ContractReport $modules @{ $plant = $renamed }).Problems | Where-Object { "$_" -like $script:doublePlantMark }).Count
if (-not $caught) { $problems.Add($script:doublePlantMissed) }

$problems | ForEach-Object { Write-Output $_ }
Write-Output $(if ($problems.Count) { $script:doubleFailedLine } else { $script:doublePassedLine })
exit $(if ($problems.Count) { $script:doubleFailedExitCode } else { $script:doublePassedExitCode })
