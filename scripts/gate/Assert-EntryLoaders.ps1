param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
. (Join-Path $PSScriptRoot 'LoadContract.ps1')
$script:entryScriptFilter = '*.ps1'
$script:entryTestFilter = '*.Tests.ps1'
$script:entryTestFolderPattern = '(^|/)Tests/'
$script:entryListArguments = @('ls-files', '--cached', '--others', '--exclude-standard', $script:entryScriptFilter)
$script:entryFewestScripts = 50
$script:entryTooFewLine = 'only {0} script(s) were read, so the loader check judged almost nothing'
$script:entryGapLine = '{0} does not load the library file that defines a function its loaded files call: {1}'
$script:entryControlScript = 'Invoke-PesterStep.ps1'
$script:entryAdapterLoadPattern = "(?m)^.*'GateGitIO\.ps1'.*\r?\n"
$script:entryControlGap = 'GatePesterSuites.ps1: Get-GateRepoFile'
$script:entryControlMissed = 'the loader check no longer catches {0} with its GateGitIO.ps1 load removed'
$script:entryFileLoad = ". (Join-Path `$PSScriptRoot 'GateFileIO.ps1')"
$script:entryFolderLoad = ". (Join-Path `$PSScriptRoot 'GateFolderIO.ps1')"
$script:entryVariableLoad = ". (Join-Path `$PSScriptRoot 'GateVariableIO.ps1')"
$script:entrySlotLoad = ". (Join-Path `$PSScriptRoot 'GateSlot.ps1')"
$script:entryStateRootCall = 'Get-GateStateRoot'
$script:entryLineBreak = "`n"
$script:entryRootOnlyName = 'root-only-entry.ps1'
$script:entryRootOnlyFalse = 'the loader check reports an entry that loads GateFileIO.ps1, GateFolderIO.ps1, GateVariableIO.ps1 and GateSlot.ps1 and calls only Get-GateStateRoot: {0}'
$script:entryGapSeparator = '; '
$script:entryVariableGap = 'GateSlot.ps1: Get-GateVariable'
$script:entryVariableMissed = 'the loader check no longer catches an entry that loads GateSlot.ps1 without GateVariableIO.ps1 and calls Get-GateStateRoot'
$script:entrySubfolderLoad = ". (Join-Path `$PSScriptRoot 'Shared\ScanScopeHelper.ps1')"
$script:entrySubfolderCall = 'Test-CatalogScanFile'
$script:entrySubfolderGap = "$($script:entryRootOnlyName): $($script:entrySubfolderCall)"
$script:entrySubfolderMissed = 'the loader check no longer catches an entry that calls Test-CatalogScanFile without loading Shared\ScanScopeHelper.ps1'
$script:entrySubfolderFalse = 'the loader check reports an entry that loads Shared\ScanScopeHelper.ps1 and calls Test-CatalogScanFile: {0}'
$script:entryFailedLine = 'LOADER LINT: FAILED'
$script:entryPassedLine = 'LOADER LINT: PASSED'
$script:entryFailedExitCode = 1
$script:entryPassedExitCode = 0
$problems = [Collections.Generic.List[string]]::new()

$library = [ordered]@{}
foreach ($file in [IO.Directory]::GetFiles($Repo, $script:entryScriptFilter)) {
    $library[[IO.Path]::GetFileName($file)] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
}
$parsed = [ordered]@{}
foreach ($path in @(& git -C $Repo $script:entryListArguments | Sort-Object -Unique)) {
    if (-not (Test-Path -LiteralPath (Join-Path $Repo $path))) { continue }
    if ($path -like $script:entryTestFilter -or $path -match $script:entryTestFolderPattern) { continue }
    $parsed[$path] = [Management.Automation.Language.Parser]::ParseFile((Join-Path $Repo $path), [ref]$null, [ref]$null)
}
if ($parsed.Count -lt $script:entryFewestScripts) { $problems.Add(($script:entryTooFewLine -f $parsed.Count)) }
$indexed = [ordered]@{}
foreach ($leaf in $library.Keys) { $indexed[$leaf] = $library[$leaf] }
foreach ($path in $parsed.Keys) { $indexed[$path] = $parsed[$path] }
$definitions = Get-FunctionDefinitionTable $indexed
$everyScript = [ordered]@{}
foreach ($path in $parsed.Keys) {
    $leaf = [IO.Path]::GetFileName($path)
    if (-not $everyScript.Contains($leaf)) { $everyScript[$leaf] = $parsed[$path] }
}

function Get-EntryLoaderGap([Collections.IDictionary]$Scripts) {
    $followed = [ordered]@{}
    foreach ($leaf in $library.Keys) { $followed[$leaf] = $library[$leaf] }
    foreach ($path in $Scripts.Keys) {
        $leaf = [IO.Path]::GetFileName($path)
        if (-not $followed.Contains($leaf)) { $followed[$leaf] = $Scripts[$path] }
    }
    $edges = Get-DotSourceEdge -Parsed $Scripts
    $loadedSomewhere = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($set in $edges.Values) { $loadedSomewhere.UnionWith($set) }
    foreach ($path in @($Scripts.Keys | Sort-Object)) {
        $self = [IO.Path]::GetFileName($path)
        if ($loadedSomewhere.Contains($self)) { continue }
        if (-not @(Get-DotSourced $Scripts[$path] | Where-Object { $library.Contains($_) }).Count) { continue }
        foreach ($missing in @(Get-MissingCall $Scripts[$path] $self $followed $definitions | Sort-Object -Unique)) {
            $script:entryGapLine -f $path, $missing
        }
    }
}

function ConvertTo-EntryAst([string[]]$Lines) {
    [Management.Automation.Language.Parser]::ParseInput(($Lines -join $script:entryLineBreak), [ref]$null, [ref]$null)
}

foreach ($gap in @(Get-EntryLoaderGap -Scripts $parsed)) { $problems.Add($gap) }

$control = $script:entryControlScript
$planted = [ordered]@{}
foreach ($path in $parsed.Keys) { $planted[$path] = $parsed[$path] }
$withoutAdapter = [IO.File]::ReadAllText((Join-Path $Repo $control)) -replace $script:entryAdapterLoadPattern, [string]::Empty
$planted[$control] = [Management.Automation.Language.Parser]::ParseInput($withoutAdapter, [ref]$null, [ref]$null)
if (@(Get-EntryLoaderGap -Scripts $planted) -notcontains ($script:entryGapLine -f $control, $script:entryControlGap)) {
    $problems.Add(($script:entryControlMissed -f $control))
}
$rootOnly = ConvertTo-EntryAst @($script:entryFileLoad, $script:entryFolderLoad, $script:entryVariableLoad, $script:entrySlotLoad, $script:entryStateRootCall)
$rootOnlyGap = @(Get-MissingCall $rootOnly $script:entryRootOnlyName $library $definitions)
if ($rootOnlyGap.Count) {
    $problems.Add(($script:entryRootOnlyFalse -f ($rootOnlyGap -join $script:entryGapSeparator)))
}
$withoutVariable = ConvertTo-EntryAst @($script:entryFileLoad, $script:entryFolderLoad, $script:entrySlotLoad, $script:entryStateRootCall)
if (@(Get-MissingCall $withoutVariable $script:entryRootOnlyName $library $definitions) -notcontains $script:entryVariableGap) {
    $problems.Add($script:entryVariableMissed)
}
$subfolderCallOnly = ConvertTo-EntryAst @($script:entrySubfolderCall)
if (@(Get-MissingCall $subfolderCallOnly $script:entryRootOnlyName $everyScript $definitions) -notcontains $script:entrySubfolderGap) {
    $problems.Add($script:entrySubfolderMissed)
}
$subfolderLoaded = ConvertTo-EntryAst @($script:entrySubfolderLoad, $script:entrySubfolderCall)
$subfolderLoadedGap = @(Get-MissingCall $subfolderLoaded $script:entryRootOnlyName $everyScript $definitions)
if ($subfolderLoadedGap.Count) {
    $problems.Add(($script:entrySubfolderFalse -f ($subfolderLoadedGap -join $script:entryGapSeparator)))
}

$problems | ForEach-Object { Write-Output $_ }
Write-Output $(if ($problems.Count) { $script:entryFailedLine } else { $script:entryPassedLine })
exit $(if ($problems.Count) { $script:entryFailedExitCode } else { $script:entryPassedExitCode })
