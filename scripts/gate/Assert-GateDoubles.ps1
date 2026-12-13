param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DoubleContract.ps1')
$folders = @($Repo) + @('Tests', 'CodeStyle/Tests', 'CommentAudit/Tests', 'integration' | ForEach-Object { Join-Path $Repo $_ })
$scripts = @($folders | ForEach-Object { Get-ChildItem -LiteralPath $_ -Filter '*.ps1' -File } | ForEach-Object { $_.FullName })
$modules = [ordered]@{}
foreach ($path in Select-GateModule $scripts) { $modules[$path] = [IO.File]::ReadAllText($path) }
$standIns = [ordered]@{}
foreach ($path in Select-GateStandIn $scripts) { $standIns[$path] = [IO.File]::ReadAllText($path) }
$report = Get-ContractReport $modules $standIns
$problems = [Collections.Generic.List[string]]::new()
foreach ($problem in $report.Problems) { $problems.Add("a stand-in's parameters differ from the real function's: $problem") }
if ($report.Checked -lt 1) { $problems.Add('no stand-in function was checked, so the contract judged nothing') }

$plant = Join-Path $Repo 'Tests/GateOrigin.Tests.ps1'
$suite = [IO.File]::ReadAllText($plant)
$renamed = $suite -replace 'function Write-Row\(\[string\]\$name,', 'function Write-Row([string]$planted,'
$caught = $renamed -cne $suite -and @((Get-ContractReport $modules @{ $plant = $renamed }).Problems | Where-Object { "$_" -like '*Write-Row*' }).Count -gt 0
if (-not $caught) { $problems.Add('the contract no longer catches Tests/GateOrigin.Tests.ps1 with its Write-Row stub''s parameter renamed') }

$problems | ForEach-Object { Write-Output $_ }
Write-Output ('GATE DOUBLES: ' + $(if ($problems.Count) { 'FAILED' } else { 'PASSED' }))
exit $(if ($problems.Count) { 1 } else { 0 })
