param([Parameter(Mandatory)][string]$Repo)
$ErrorActionPreference = 'Stop'
. (Join-Path $Repo 'GatePaths.ps1')
. (Join-Path $Repo 'GateFileIO.ps1')
. (Join-Path $Repo 'GatePester.ps1')
$suites = @(Find-GateFile -Root $Repo -Include '*.Tests.ps1')
if ($suites.Count -lt 10) { Write-Output "only $($suites.Count) Pester file(s) were read, so the table check judged almost nothing" }
$tables = @($suites |
        Where-Object { Test-PesterDataTable -Text (Read-GateFileText -Path $_) } |
        ForEach-Object { $_.Substring($Repo.TrimEnd('\', '/').Length + 1) })
$tables | ForEach-Object { Write-Output "a data-driven It a probe cannot name one row of, so write each row as its own It: $_" }
$failed = $tables.Count -or $suites.Count -lt 10
Write-Output ('PESTER DATA TABLES: ' + $(if ($failed) { 'FAILED' } else { 'PASSED' }))
exit $(if ($failed) { 1 } else { 0 })
