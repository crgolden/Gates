Set-StrictMode -Version Latest
$script:scriptRootVariable = '$PSScriptRoot'
$script:joinPathCommand = 'Join-Path'
$script:RE_SCRIPT_ROOT_PATH = [regex]::new([regex]::Escape($script:scriptRootVariable) + '[\\/](?<path>[^"''\s)]+)|' + [regex]::Escape($script:joinPathCommand) + '\s+' + [regex]::Escape($script:scriptRootVariable) + '\s+''(?<path>[^'']+)''')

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

$script:gateCatalogRuleCode = @{
    'Code-style catalog' = @('CodeStyle/Get-CodeStyleCatalog.ps1', 'CodeStyle/CodeStyleRules/*', 'Shared/ScanScopeHelper.ps1', 'Shared/ScanListing.ps1')
}
$script:catalogCsvSuffix = '.csv'
$script:catalogPathsSuffix = '.paths.txt'
$script:catalogLogSuffix = '.log'
$script:catalogPathsParameter = '-PathsFile'
$script:catalogNoRows = '0 rows'
$script:catalogRemovedOnly = '0 rows (no file changed since its PASS but removed ones)'
$script:catalogChangedRowsFormat = '0 rows in the {0} file(s) changed since its PASS'
$script:catalogIncompleteFormat = 'the catalog did not complete (exit {0})'
$script:catalogRowLineFormat = '    {0}:{1} {2}/{3} {4}'
$script:catalogRowsFailureFormat = '{0} row(s), all listed above; the full CSV is {1}'

function Test-CatalogRuleCode([string]$Step, [string]$File) {
    $patterns = $script:gateCatalogRuleCode[$Step]
    if (-not $patterns) { return $true }
    return [bool]@($patterns | Where-Object { $File -like $_ }).Count
}

$script:catalogScanWhole = 'whole'
$script:catalogScanSkip = 'skip'

function Get-CatalogEntryScope([string]$Step, [string]$Entry, [string[]]$Tools) {
    $kinds = @($script:gateInputChanged, $script:gateInputAdded, $script:gateInputRemoved) -join '|'
    $match = [regex]::Match($Entry, '^(?<path>.+) \((?<kind>' + $kinds + ')\)$')
    if (-not $match.Success) { return $script:catalogScanWhole }
    $path = $match.Groups['path'].Value
    $toolFile = if ($path.StartsWith($script:gateLibraryPrefix, [StringComparison]::Ordinal)) { $path.Substring($script:gateLibraryPrefix.Length) } elseif ($Tools -contains $path) { $path } else { $null }
    if ($toolFile) {
        if (Test-CatalogRuleCode -Step $Step -File $toolFile) { return $script:catalogScanWhole }
        return $script:catalogScanSkip
    }
    if ($match.Groups['kind'].Value -ceq $script:gateInputRemoved) { return $script:catalogScanSkip }
    return $path
}

function Get-CatalogScanScope([string]$step) {
    $whole = [pscustomobject]@{ Full = $true; Paths = @() }
    if ($null -eq $script:gateCarryDecisions) { return $whole }
    $decision = $script:gateCarryDecisions[$step]
    if ($decision -and [string]::Equals([string]$decision.decision, $script:gateCarriedDecision, [StringComparison]::Ordinal)) { return [pscustomobject]@{ Full = $false; Paths = @() } }
    if (-not $decision -or -not ([string]$decision.reason).StartsWith($script:gateInputsChangedReason, [StringComparison]::Ordinal)) { return $whole }
    $changed = @($decision[$script:decisionChangedInputsKey] | Where-Object { $_ })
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
    $stem = Join-Path $output ($step -replace '\W+', '-')
    $csv = $stem + $script:catalogCsvSuffix
    if (Test-GateFile -Path $csv) { Remove-GateFile -Path $csv }
    $scope = Get-CatalogScanScope $step
    $scoped = @()
    if (-not $scope.Full) {
        if (-not $scope.Paths.Count) { Write-Row $step $script:gatePassVerdict $script:catalogRemovedOnly; return }
        $pathsFile = $stem + $script:catalogPathsSuffix
        Write-GateFileLine -Path $pathsFile -Lines $scope.Paths
        $scoped = @($script:catalogPathsParameter, $pathsFile)
    }
    $arguments = @('-RepoPath', $script:gateRepoPath, '-Repo', $script:gateRepoName, '-OutputPath', $csv) + $scoped
    $exitCode = Invoke-GateScriptToLog -Script $catalogScript -Arguments $arguments -LogPath ($stem + $script:catalogLogSuffix)
    $failure = Get-CatalogFailure -csv $csv -exitCode $exitCode
    if (-not $failure) {
        Write-Row $step $script:gatePassVerdict $(if ($scope.Full) { $script:catalogNoRows } else { $script:catalogChangedRowsFormat -f $scope.Paths.Count })
        return
    }
    Write-Row $step $script:gateFailVerdict $failure
    $script:failures++
}

function Get-CatalogFailure([string]$csv, [AllowNull()][object]$exitCode) {
    if ($exitCode -ne $script:commandSucceeded -or -not (Test-GateFile -Path $csv)) { return $script:catalogIncompleteFormat -f $exitCode }
    $rows = @(Read-GateCsv -Path $csv)
    foreach ($row in $rows) {
        Publish-GateLine -Text ($script:catalogRowLineFormat -f $row.Path, $row.Line, $row.Category, $row.Disposition, ([string]$row.Snippet).Trim())
    }
    if ($rows.Count -eq 0) { return $null }
    return $script:catalogRowsFailureFormat -f $rows.Count, $csv
}
