param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'LoadContract.ps1')
$problems = [Collections.Generic.List[string]]::new()

$library = [ordered]@{}
foreach ($file in [IO.Directory]::GetFiles($Repo, '*.ps1')) {
    $library[[IO.Path]::GetFileName($file)] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
}
$definitions = Get-FunctionDefinitionTable $library

$parsed = [ordered]@{}
foreach ($path in @(& git -C $Repo ls-files --cached --others --exclude-standard '*.ps1' | Sort-Object -Unique)) {
    if (-not (Test-Path -LiteralPath (Join-Path $Repo $path))) { continue }
    if ($path -like '*.Tests.ps1' -or $path -match '(^|/)Tests/') { continue }
    $parsed[$path] = [Management.Automation.Language.Parser]::ParseFile((Join-Path $Repo $path), [ref]$null, [ref]$null)
}
if ($parsed.Count -lt 50) { $problems.Add("only $($parsed.Count) script(s) were read, so the loader check judged almost nothing") }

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
            "$path does not load the library file that defines a function its loaded files call: $missing"
        }
    }
}
foreach ($gap in @(Get-EntryLoaderGap -Scripts $parsed)) { $problems.Add($gap) }

$control = 'Invoke-PesterStep.ps1'
$planted = [ordered]@{}
foreach ($path in $parsed.Keys) { $planted[$path] = $parsed[$path] }
$withoutAdapter = [IO.File]::ReadAllText((Join-Path $Repo $control)) -replace "(?m)^.*'GateGitIO\.ps1'.*\r?\n", ''
$planted[$control] = [Management.Automation.Language.Parser]::ParseInput($withoutAdapter, [ref]$null, [ref]$null)
if (@(Get-EntryLoaderGap -Scripts $planted) -notcontains "$control does not load the library file that defines a function its loaded files call: GatePesterSuites.ps1: Get-GateRepoFile") {
    $problems.Add("the loader check no longer catches $control with its GateGitIO.ps1 load removed")
}
$rootOnly = @('. (Join-Path $PSScriptRoot ''GateFileIO.ps1'')', '. (Join-Path $PSScriptRoot ''GateProcessIO.ps1'')', '. (Join-Path $PSScriptRoot ''GateSlot.ps1'')', 'Get-GateStateRoot') -join "`n"
$rootOnlyGap = @(Get-MissingCall ([Management.Automation.Language.Parser]::ParseInput($rootOnly, [ref]$null, [ref]$null)) 'root-only-entry.ps1' $library $definitions)
if ($rootOnlyGap.Count) {
    $problems.Add("the loader check reports an entry that loads GateFileIO.ps1, GateProcessIO.ps1 and GateSlot.ps1 and calls only Get-GateStateRoot: $($rootOnlyGap -join '; ')")
}
$withoutProcess = @('. (Join-Path $PSScriptRoot ''GateFileIO.ps1'')', '. (Join-Path $PSScriptRoot ''GateSlot.ps1'')', 'Get-GateStateRoot') -join "`n"
if (@(Get-MissingCall ([Management.Automation.Language.Parser]::ParseInput($withoutProcess, [ref]$null, [ref]$null)) 'root-only-entry.ps1' $library $definitions) -notcontains 'GateSlot.ps1: Get-GateVariable') {
    $problems.Add('the loader check no longer catches an entry that loads GateSlot.ps1 without GateProcessIO.ps1 and calls Get-GateStateRoot')
}

$problems | ForEach-Object { Write-Output $_ }
Write-Output ('LOADER LINT: ' + $(if ($problems.Count) { 'FAILED' } else { 'PASSED' }))
exit $(if ($problems.Count) { 1 } else { 0 })
