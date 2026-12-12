Set-StrictMode -Version Latest
$script:pesterSuiteSuffix = '.Tests.ps1'
$script:powerShellScriptSuffix = '.ps1'

function Get-GatePesterSuiteFile([string]$RepoPath, [string[]]$Paths, [string[]]$Files = (Get-GateRepoFile -RepoPath $RepoPath)) {
    $suites = @($Files | Where-Object { $_ -like "*$script:pesterSuiteSuffix" -and (Test-StepInputMatch -file $_ -patterns $Paths) } | Sort-Object -Unique)
    return [string[]]@($suites | ForEach-Object { Join-Path $RepoPath $_ } | Where-Object { Test-GatePath -Path $_ })
}

function Get-GatePesterCoverageFile([string]$RepoPath, [string[]]$Patterns, [string[]]$Files = (Get-GateRepoFile -RepoPath $RepoPath)) {
    $sources = @($Files | Where-Object { $_ -like "*$script:powerShellScriptSuffix" -and $_ -notlike "*$script:pesterSuiteSuffix" -and (Test-StepInputMatch -file $_ -patterns $Patterns) } | Sort-Object -Unique)
    return [string[]]@($sources | ForEach-Object { Join-Path $RepoPath $_ } | Where-Object { Test-GatePath -Path $_ })
}
