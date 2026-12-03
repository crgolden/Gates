$script:RE_SCRIPT_ROOT_PATH = [regex]'\$PSScriptRoot[\\/](?<path>[^"''\s)]+)|Join-Path\s+\$PSScriptRoot\s+''(?<path>[^'']+)'''

function Get-ScriptLibraryFile([string]$script, [string]$libraryRoot) {
    $found = [Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $pending = [Collections.Generic.Queue[string]]::new()
    $pending.Enqueue([IO.Path]::GetFullPath($script))
    while ($pending.Count -gt 0) {
        $current = $pending.Dequeue()
        $relative = [IO.Path]::GetRelativePath($libraryRoot, $current).Replace('\', '/')
        if (-not $found.Add($relative)) { continue }
        if (-not $current.EndsWith('.ps1', [StringComparison]::OrdinalIgnoreCase)) { continue }
        foreach ($match in $script:RE_SCRIPT_ROOT_PATH.Matches((Read-GateFileText -Path $current))) {
            $target = [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $current) $match.Groups['path'].Value))
            if ((Test-GateFile -Path $target) -and $target.StartsWith($libraryRoot, [StringComparison]::OrdinalIgnoreCase)) { $pending.Enqueue($target) }
        }
    }
    return [string[]]@($found)
}

$script:gateCatalogToolFiles = [ordered]@{}
& {
    if (Get-Command Get-GateCatalogScriptMap -ErrorAction Ignore) {
        $catalogScripts = Get-GateCatalogScriptMap
        $catalogLibraryRoot = [IO.Path]::GetFullPath($PSScriptRoot)
        foreach ($catalogStep in $catalogScripts.Keys) {
            $script:gateCatalogToolFiles[$catalogStep] = Get-ScriptLibraryFile -script $catalogScripts[$catalogStep] -libraryRoot $catalogLibraryRoot
        }
    }
}

$script:gateCatalogIncrementalReason = 'its inputs changed since its PASS'
$script:gateCatalogRuleCode = @{
    'Code-style catalog' = @('CodeStyle/Get-CodeStyleCatalog.ps1', 'CodeStyle/CodeStyleRules/*', 'Shared/ScanScopeHelper.ps1')
}

function Test-CatalogRuleCode([string]$Step, [string]$File) {
    $patterns = $script:gateCatalogRuleCode[$Step]
    if (-not $patterns) { return $true }
    return [bool]@($patterns | Where-Object { $File -like $_ }).Count
}

$script:catalogScanWhole = 'whole'
$script:catalogScanSkip = 'skip'

function Get-CatalogEntryScope([string]$Step, [string]$Entry, [string[]]$Tools) {
    $match = [regex]::Match($Entry, '^(?<path>.+) \((?<kind>changed|added|removed)\)$')
    if (-not $match.Success) { return $script:catalogScanWhole }
    $path = $match.Groups['path'].Value
    $toolFile = if ($path.StartsWith($script:gateLibraryPrefix, [StringComparison]::Ordinal)) { $path.Substring($script:gateLibraryPrefix.Length) } elseif ($Tools -contains $path) { $path } else { $null }
    if ($toolFile) {
        if (Test-CatalogRuleCode -Step $Step -File $toolFile) { return $script:catalogScanWhole }
        return $script:catalogScanSkip
    }
    if ($match.Groups['kind'].Value -ceq 'removed') { return $script:catalogScanSkip }
    return $path
}

function Get-CatalogScanScope([string]$step) {
    $whole = [pscustomobject]@{ Full = $true; Paths = @() }
    if ($null -eq $script:gateCarryDecisions) { return $whole }
    $decision = $script:gateCarryDecisions[$step]
    if ($decision -and [string]::Equals([string]$decision.decision, 'carried', [StringComparison]::Ordinal)) { return [pscustomobject]@{ Full = $false; Paths = @() } }
    if (-not $decision -or -not ([string]$decision.reason).StartsWith($script:gateCatalogIncrementalReason, [StringComparison]::Ordinal)) { return $whole }
    $changed = @($decision['changedInputs'] | Where-Object { $_ })
    if (-not $changed.Count) { return $whole }
    $tools = [string[]]@($script:gateCatalogToolFiles[$step])
    $paths = [Collections.Generic.List[string]]::new()
    foreach ($entry in $changed) {
        $scope = Get-CatalogEntryScope -Step $step -Entry ([string]$entry) -Tools $tools
        if ($scope -ceq $script:catalogScanWhole) { return $whole }
        if ($scope -cne $script:catalogScanSkip) { $paths.Add($scope) }
    }
    return [pscustomobject]@{ Full = $false; Paths = @($paths) }
}

function Invoke-GateLibraryStep {
    $catalogs = Get-GateCatalogScriptMap
    $script:gateDeclaredSteps = @($script:gateOriginStep, $script:gateDependencyOrderStep) + @($catalogs.Keys) + $script:gateDeclaredSteps
    Invoke-OriginCurrencyStep
    if ($null -eq $script:gateProbeSteps -or (Test-ProbedStep $script:gateDependencyOrderStep)) { Invoke-DependencyOrderStep }
}

function Invoke-GateCatalogStep {
    $catalogs = Get-GateCatalogScriptMap
    $output = Get-GateOutputDirectory $script:gateRepoName
    foreach ($step in $catalogs.Keys) {
        if ($null -ne $script:gateProbeSteps -and (Test-ProbeStepSkipped -Name $step)) { continue }
        $script:gateCarryDecisions[$step] = Get-StepCarryDecision $step
        Enter-AlwaysStep $step
        Invoke-CatalogStep -step $step -catalogScript $catalogs[$step] -output $output
    }
}

function Invoke-CatalogStep([string]$step, [string]$catalogScript, [string]$output) {
    $csv = Join-Path $output (($step -replace '\W+', '-') + '.csv')
    if (Test-GateFile -Path $csv) { Remove-GateFile -Path $csv }
    $scope = Get-CatalogScanScope $step
    $scoped = @()
    if (-not $scope.Full) {
        if (-not $scope.Paths.Count) { Write-Row $step 'PASS' '0 rows (no file changed since its PASS but removed ones)'; return }
        $pathsFile = $csv -replace '\.csv$', '.paths.txt'
        Write-GateFileLine -Path $pathsFile -Lines $scope.Paths
        $scoped = @('-PathsFile', $pathsFile)
    }
    $arguments = @('-RepoPath', $script:gateRepoPath, '-Repo', $script:gateRepoName, '-OutputPath', $csv) + $scoped
    $exitCode = Invoke-GateScriptToLog -Script $catalogScript -Arguments $arguments -LogPath ($csv -replace '\.csv$', '.log')
    $failure = Get-CatalogFailure -csv $csv -exitCode $exitCode
    if (-not $failure) {
        Write-Row $step 'PASS' $(if ($scope.Full) { '0 rows' } else { "0 rows in the $($scope.Paths.Count) file(s) changed since its PASS" })
        return
    }
    Write-Row $step 'FAIL' $failure
    $script:failures++
}

function Get-CatalogFailure([string]$csv, [AllowNull()][object]$exitCode) {
    if ($exitCode -ne 0 -or -not (Test-GateFile -Path $csv)) { return "the catalog did not complete (exit $exitCode)" }
    $rows = @(Read-GateCsv -Path $csv)
    foreach ($row in $rows) {
        Publish-GateLine -Text ("    {0}:{1} {2}/{3} {4}" -f $row.Path, $row.Line, $row.Category, $row.Disposition, ([string]$row.Snippet).Trim())
    }
    if ($rows.Count -eq 0) { return $null }
    return "$($rows.Count) row(s), all listed above; the full CSV is $csv"
}
