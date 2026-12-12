param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $PSScriptRoot 'LoadContract.ps1')
. (Join-Path $Repo 'GateSlot.ps1')
. (Join-Path $Repo 'GateFileIO.ps1')
. (Join-Path $Repo 'GateProcessIO.ps1')
. (Join-Path $Repo 'GateScratch.ps1')
$integration = Join-Path $Repo 'integration'
$problems = [Collections.Generic.List[string]]::new()

$parsed = [ordered]@{}
foreach ($file in [IO.Directory]::GetFiles($Repo, '*.ps1')) {
    $parsed[[IO.Path]::GetFileName($file)] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
}
$modules = @($parsed.Keys | Where-Object { $_ -clike 'Gate*.ps1' -and $_ -cne 'GateCommon.ps1' })
$definitions = Get-FunctionDefinitionTable $parsed
$suites = @([IO.Directory]::GetFiles($integration, 'Gate*.Tests.ps1') | ForEach-Object { [IO.Path]::GetFileName($_) })
foreach ($file in [IO.Directory]::GetFiles($integration, 'Gate*.Tests.ps1')) {
    $parsed[[IO.Path]::GetFileName($file)] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
}
if ($suites.Count -lt 5) { $problems.Add("only $($suites.Count) integration suite(s) found, so the load lists judged almost nothing") }

foreach ($consumer in @(@('GateCommon.ps1') + @($suites | Sort-Object))) {
    foreach ($missing in @(Get-MissingCall $parsed[$consumer] $consumer $parsed $definitions | Sort-Object -Unique)) {
        $problems.Add("$consumer does not load the library file that defines a function its loaded files call: $missing")
    }
}
foreach ($module in $modules) {
    foreach ($loaded in @(Get-DotSourced $parsed[$module] | Where-Object { $_ -clike 'Gate*.ps1' })) {
        $problems.Add("$module loads another library module ($loaded), so a consumer's load list is no longer its whole dependency")
    }
}

$slotSuite = [IO.File]::ReadAllText((Join-Path $integration 'GateSlot.Tests.ps1'))
$withoutSlot = $slotSuite -replace "(?m)^    \. \(Join-Path \(Split-Path -Parent \`$PSScriptRoot\) 'GateSlot\.ps1'\)\r?\n", ''
$planted = @(Get-MissingCall ([Management.Automation.Language.Parser]::ParseInput($withoutSlot, [ref]$null, [ref]$null)) 'GateSlot.Tests.ps1' $parsed $definitions) -join ' '
if ($withoutSlot -ceq $slotSuite -or $planted -notlike '*Enter-GateSlot*' -or $planted -notlike '*Exit-GateSlot*') {
    $problems.Add('the load check no longer catches integration/GateSlot.Tests.ps1 with its GateSlot.ps1 load removed (Enter-GateSlot and Exit-GateSlot)')
}
$rootOnly = @('. (Join-Path $library ''GateFileIO.ps1'')', '. (Join-Path $library ''GateProcessIO.ps1'')', '. (Join-Path $library ''GateSlot.ps1'')', 'Get-GateStateRoot') -join "`n"
$rootOnlyGap = @(Get-MissingCall ([Management.Automation.Language.Parser]::ParseInput($rootOnly, [ref]$null, [ref]$null)) 'root-only-harness.ps1' $parsed $definitions)
if ($rootOnlyGap.Count) {
    $problems.Add("the load check reports a harness that loads GateFileIO.ps1, GateProcessIO.ps1 and GateSlot.ps1 and calls only Get-GateStateRoot: $($rootOnlyGap -join '; ')")
}

$scopeFiles = [ordered]@{}
foreach ($file in [IO.Directory]::GetFiles($Repo, '*.ps1', [IO.SearchOption]::AllDirectories)) {
    $relative = [IO.Path]::GetRelativePath($Repo, $file)
    if ($relative -notmatch '^\.') { $scopeFiles[$relative] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null) }
}
foreach ($shared in @(Get-SharedScriptName -Parsed $scopeFiles)) {
    $problems.Add("`$script:$($shared.Name) is assigned in more than one file one scope loads, so whichever loads last decides it for both: $($shared.Files -join ', ')")
}
$plantedScope = [ordered]@{
    'planted-loader.ps1' = [Management.Automation.Language.Parser]::ParseInput(". (Join-Path `$PSScriptRoot 'planted-first.ps1')`n. (Join-Path `$PSScriptRoot 'planted-second.ps1')", [ref]$null, [ref]$null)
    'planted-first.ps1'  = [Management.Automation.Language.Parser]::ParseInput('$script:plantedShared = 1', [ref]$null, [ref]$null)
    'planted-second.ps1' = [Management.Automation.Language.Parser]::ParseInput('$script:PlantedShared = 2', [ref]$null, [ref]$null)
    'planted-apart.ps1'  = [Management.Automation.Language.Parser]::ParseInput('$script:plantedShared = 3', [ref]$null, [ref]$null)
}
$plantedShared = @(Get-SharedScriptName -Parsed $plantedScope)
if ($plantedShared.Count -ne 1 -or @($plantedShared[0].Files).Count -ne 2) {
    $problems.Add('the shared-name check no longer reports exactly the two files one loader brings into its scope under two spellings of one $script: name')
}

Initialize-GateScratchRoot
$library = Get-GateScratchPath -Name "gate-loads-lint-$PID"
try {
    New-Item -ItemType Directory -Force -Path $library | Out-Null
    Copy-Item -Path (Join-Path $Repo 'Gate*.ps1') -Destination $library
    foreach ($file in @(Get-ChildItem -LiteralPath $library -Filter 'Gate*.ps1')) {
        $parseErrors = $null
        $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$parseErrors)
        if ($parseErrors) { $problems.Add("a gate library module does not parse: $($file.Name)") }
    }
    Add-Content -LiteralPath (Join-Path $library 'GateRun.ps1') -Value 'function Broken-Brace {'
    $stopped = $false
    try { . (Join-Path $library 'GateCommon.ps1') } catch { $stopped = "$_" -like '*GateRun.ps1*' }
    if (-not $stopped) { $problems.Add('a library module that does not parse no longer stops GateCommon''s load naming the file') }
} finally {
    Remove-GateFixtureTree -Path $library
}

$problems | ForEach-Object { Write-Output $_ }
Write-Output ('GATE LOADS: ' + $(if ($problems.Count) { 'FAILED' } else { 'PASSED' }))
exit $(if ($problems.Count) { 1 } else { 0 })
