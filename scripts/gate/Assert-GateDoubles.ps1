param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'DoubleContract.ps1')
. (Join-Path $Repo 'GateSlot.ps1')
. (Join-Path $Repo 'GateFileIO.ps1')
. (Join-Path $Repo 'GateProcessIO.ps1')
. (Join-Path $Repo 'GateScratch.ps1')
$folders = @($Repo) + @('Tests', 'CodeStyle/Tests', 'CommentAudit/Tests', 'integration' | ForEach-Object { Join-Path $Repo $_ })
$scripts = @($folders | ForEach-Object { Get-ChildItem -LiteralPath $_ -Filter '*.ps1' -File } | ForEach-Object { $_.FullName })
$modules = Select-GateModule $scripts
$standIns = Select-GateStandIn $scripts
$report = Get-ContractReport $modules $standIns
$problems = [Collections.Generic.List[string]]::new()
foreach ($problem in $report.Problems) { $problems.Add("a stand-in's parameters differ from the real function's: $problem") }
if ($report.Checked -lt 1) { $problems.Add('no stand-in function was checked, so the contract judged nothing') }

Initialize-GateScratchRoot
$plantRoot = Get-GateScratchPath -Name "gate-doubles-lint-$PID"
try {
    New-Item -ItemType Directory -Force -Path $plantRoot | Out-Null
    $suite = [IO.File]::ReadAllText((Join-Path $Repo 'Tests/GateOrigin.Tests.ps1'))
    $renamed = $suite -replace 'function Write-Row\(\[string\]\$name,', 'function Write-Row([string]$planted,'
    $plant = Join-Path $plantRoot 'GateOrigin.Tests.ps1'
    [IO.File]::WriteAllText($plant, $renamed)
    $caught = $renamed -cne $suite -and @((Get-ContractReport $modules @($plant)).Problems | Where-Object { "$_" -like '*Write-Row*' }).Count -gt 0
    if (-not $caught) { $problems.Add('the contract no longer catches Tests/GateOrigin.Tests.ps1 with its Write-Row stub''s parameter renamed') }
} finally {
    Remove-GateFixtureTree -Path $plantRoot
}

$problems | ForEach-Object { Write-Output $_ }
Write-Output ('GATE DOUBLES: ' + $(if ($problems.Count) { 'FAILED' } else { 'PASSED' }))
exit $(if ($problems.Count) { 1 } else { 0 })
