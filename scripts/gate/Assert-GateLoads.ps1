param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
. (Join-Path $PSScriptRoot 'LoadContract.ps1')
. (Join-Path $Repo 'GateSlot.ps1')
. (Join-Path $Repo 'GateFileIO.ps1')
. (Join-Path $Repo 'GateFileWriteIO.ps1')
. (Join-Path $Repo 'GateProcessIO.ps1')
. (Join-Path $Repo 'GateVariableIO.ps1')
. (Join-Path $Repo 'GateFolderIO.ps1')
. (Join-Path $Repo 'GateRunspaceIO.ps1')
. (Join-Path $Repo 'GateScratch.ps1')
. (Join-Path $Repo 'GatePaths.ps1')
. (Join-Path $Repo 'GateSettings.ps1')
. (Join-Path $Repo 'GateProbeClient.ps1')
$script:loadsIntegrationFolder = 'integration'
$script:loadsScriptFilter = '*.ps1'
$script:loadsModuleLike = 'Gate*.ps1'
$script:loadsLoaderModule = 'GateCommon.ps1'
$script:loadsSuiteFilter = 'Gate*.Tests.ps1'
$script:loadsLeastSuites = 5
$script:loadsFewSuites = 'only {0} integration suite(s) found, so the load lists judged almost nothing'
$script:loadsMissingLine = '{0} does not load the library file that defines a function its loaded files call: {1}'
$script:loadsNestedLine = "{0} loads another library module ({1}), so a consumer's load list is no longer its whole dependency"
$script:loadsSlotSuite = 'GateSlot.Tests.ps1'
$script:loadsSlotLoadLine = "(?m)^    \. \(Join-Path \(Split-Path -Parent \`$PSScriptRoot\) 'GateSlot\.ps1'\)\r?\n"
$script:loadsPlantedJoin = ' '
$script:loadsEnterSlotLike = '*Enter-GateSlot*'
$script:loadsExitSlotLike = '*Exit-GateSlot*'
$script:loadsSlotUncaught = 'the load check no longer catches integration/GateSlot.Tests.ps1 with its GateSlot.ps1 load removed (Enter-GateSlot and Exit-GateSlot)'
$script:loadsRootOnlyText = @(". (Join-Path `$library 'GateFileIO.ps1')", ". (Join-Path `$library 'GateFolderIO.ps1')", ". (Join-Path `$library 'GateVariableIO.ps1')", ". (Join-Path `$library 'GateSlot.ps1')", 'Get-GateStateRoot') -join "`n"
$script:loadsRootOnlyHarness = 'root-only-harness.ps1'
$script:loadsGapJoin = '; '
$script:loadsRootOnlyLine = 'the load check reports a harness that loads GateFileIO.ps1, GateFolderIO.ps1, GateVariableIO.ps1 and GateSlot.ps1 and calls only Get-GateStateRoot: {0}'
$script:loadsHiddenPath = '^\.'
$script:loadsSharedLine = '$script:{0} is assigned in more than one file one scope loads, so whichever loads last decides it for both: {1}'
$script:loadsFileJoin = ', '
$script:loadsPlantedLoader = 'planted-loader.ps1'
$script:loadsPlantedFirst = 'planted-first.ps1'
$script:loadsPlantedSecond = 'planted-second.ps1'
$script:loadsPlantedApart = 'planted-apart.ps1'
$script:loadsPlantedLoaderText = ". (Join-Path `$PSScriptRoot 'planted-first.ps1')`n. (Join-Path `$PSScriptRoot 'planted-second.ps1')"
$script:loadsPlantedFirstText = '$script:plantedShared = 1'
$script:loadsPlantedSecondText = '$script:PlantedShared = 2'
$script:loadsPlantedApartText = '$script:plantedShared = 3'
$script:loadsPlantedNames = 1
$script:loadsPlantedFiles = 2
$script:loadsSharedUncaught = 'the shared-name check no longer reports exactly the two files one loader brings into its scope under two spellings of one $script: name'
$script:loadsScratchFormat = 'gate-loads-lint-{0}'
$script:loadsDirectoryType = 'Directory'
$script:loadsUnparsedLine = 'a gate library module does not parse: {0}'
$script:loadsBrokenModule = 'GateRun.ps1'
$script:loadsBrokenText = 'function Broken-Brace {'
$script:loadsBrokenLike = '*GateRun.ps1*'
$script:loadsBrokenUncaught = "a library module that does not parse no longer stops GateCommon's load naming the file"
$script:loadsKeyMissingLine = '{0} loads {1}, which {2} leaves out of {3}, so an edit to it would leave a stale probe host running'
$script:loadsKeyAbsentLine = '{0} lists {1} in {2}, and the library holds no such file'
$script:loadsKeyPlantedFile = 'planted-key-file.ps1'
$script:loadsKeyMissingUncaught = 'the probe host key check no longer reports a file the host loads that the key files leave out'
$script:loadsKeyAbsentUncaught = 'the probe host key check no longer reports a key file the library does not hold'
$script:loadsVerdictFormat = 'GATE LOADS: {0}'
$script:loadsFailedWord = 'FAILED'
$script:loadsPassedWord = 'PASSED'

function Get-ProbeHostKeyGap([string[]]$Loads, [string[]]$KeyFiles, [string]$Library) {
    foreach ($load in $Loads) {
        if ($KeyFiles -cnotcontains $load) { $script:loadsKeyMissingLine -f $script:probeHostScript, $load, $script:gateSettingsFile, $script:settingProbeHostKeyFilesKey }
    }
    foreach ($file in $KeyFiles) {
        if (-not (Test-GateFile -Path (Join-Path $Library $file))) { $script:loadsKeyAbsentLine -f $script:gateSettingsFile, $file, $script:settingProbeHostKeyFilesKey }
    }
}

$integration = Join-Path $Repo $script:loadsIntegrationFolder
$problems = [Collections.Generic.List[string]]::new()

$parsed = [ordered]@{}
foreach ($file in [IO.Directory]::GetFiles($Repo, $script:loadsScriptFilter)) {
    $parsed[[IO.Path]::GetFileName($file)] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
}
$modules = @($parsed.Keys | Where-Object { $_ -clike $script:loadsModuleLike -and $_ -cne $script:loadsLoaderModule })
$definitions = Get-FunctionDefinitionTable $parsed
$suites = @([IO.Directory]::GetFiles($integration, $script:loadsSuiteFilter) | ForEach-Object { [IO.Path]::GetFileName($_) })
foreach ($file in [IO.Directory]::GetFiles($integration, $script:loadsSuiteFilter)) {
    $parsed[[IO.Path]::GetFileName($file)] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null)
}
if ($suites.Count -lt $script:loadsLeastSuites) { $problems.Add(($script:loadsFewSuites -f $suites.Count)) }

foreach ($consumer in @(@($script:loadsLoaderModule) + @($suites | Sort-Object))) {
    foreach ($missing in @(Get-MissingCall $parsed[$consumer] $consumer $parsed $definitions | Sort-Object -Unique)) {
        $problems.Add(($script:loadsMissingLine -f $consumer, $missing))
    }
}
foreach ($module in $modules) {
    foreach ($loaded in @(Get-DotSourced $parsed[$module] | Where-Object { $_ -clike $script:loadsModuleLike })) {
        $problems.Add(($script:loadsNestedLine -f $module, $loaded))
    }
}

$slotSuite = [IO.File]::ReadAllText((Join-Path $integration $script:loadsSlotSuite))
$withoutSlot = $slotSuite -replace $script:loadsSlotLoadLine, [string]::Empty
$planted = @(Get-MissingCall ([Management.Automation.Language.Parser]::ParseInput($withoutSlot, [ref]$null, [ref]$null)) $script:loadsSlotSuite $parsed $definitions) -join $script:loadsPlantedJoin
if ($withoutSlot -ceq $slotSuite -or $planted -notlike $script:loadsEnterSlotLike -or $planted -notlike $script:loadsExitSlotLike) {
    $problems.Add($script:loadsSlotUncaught)
}
$rootOnlyGap = @(Get-MissingCall ([Management.Automation.Language.Parser]::ParseInput($script:loadsRootOnlyText, [ref]$null, [ref]$null)) $script:loadsRootOnlyHarness $parsed $definitions)
if ($rootOnlyGap.Count) {
    $problems.Add(($script:loadsRootOnlyLine -f ($rootOnlyGap -join $script:loadsGapJoin)))
}

$hostLoads = @(@($script:probeHostScript) + @(Get-DotSourced $parsed[$script:probeHostScript]))
$keyFiles = @((Get-GateSetting -Path (Join-Path $Repo $script:gateSettingsFile))[$script:settingProbeHostKeyFilesKey])
foreach ($gap in @(Get-ProbeHostKeyGap -Loads $hostLoads -KeyFiles $keyFiles -Library $Repo)) { $problems.Add($gap) }
$plantedLoad = $hostLoads[-1]
$withoutLoad = @($keyFiles | Where-Object { $_ -cne $plantedLoad })
if (@(Get-ProbeHostKeyGap -Loads $hostLoads -KeyFiles $withoutLoad -Library $Repo) -cnotcontains ($script:loadsKeyMissingLine -f $script:probeHostScript, $plantedLoad, $script:gateSettingsFile, $script:settingProbeHostKeyFilesKey)) {
    $problems.Add($script:loadsKeyMissingUncaught)
}
$withAbsent = @($keyFiles) + @($script:loadsKeyPlantedFile)
if (@(Get-ProbeHostKeyGap -Loads $hostLoads -KeyFiles $withAbsent -Library $Repo) -cnotcontains ($script:loadsKeyAbsentLine -f $script:gateSettingsFile, $script:loadsKeyPlantedFile, $script:settingProbeHostKeyFilesKey)) {
    $problems.Add($script:loadsKeyAbsentUncaught)
}

$scopeFiles = [ordered]@{}
foreach ($file in [IO.Directory]::GetFiles($Repo, $script:loadsScriptFilter, [IO.SearchOption]::AllDirectories)) {
    $relative = [IO.Path]::GetRelativePath($Repo, $file)
    if ($relative -notmatch $script:loadsHiddenPath) { $scopeFiles[$relative] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null) }
}
foreach ($shared in @(Get-SharedScriptName -Parsed $scopeFiles)) {
    $problems.Add(($script:loadsSharedLine -f $shared.Name, ($shared.Files -join $script:loadsFileJoin)))
}
$plantedScope = [ordered]@{
    $script:loadsPlantedLoader = [Management.Automation.Language.Parser]::ParseInput($script:loadsPlantedLoaderText, [ref]$null, [ref]$null)
    $script:loadsPlantedFirst  = [Management.Automation.Language.Parser]::ParseInput($script:loadsPlantedFirstText, [ref]$null, [ref]$null)
    $script:loadsPlantedSecond = [Management.Automation.Language.Parser]::ParseInput($script:loadsPlantedSecondText, [ref]$null, [ref]$null)
    $script:loadsPlantedApart  = [Management.Automation.Language.Parser]::ParseInput($script:loadsPlantedApartText, [ref]$null, [ref]$null)
}
$plantedShared = @(Get-SharedScriptName -Parsed $plantedScope)
$plantedFirst, $null = $plantedShared
if ($plantedShared.Count -ne $script:loadsPlantedNames -or @($plantedFirst.Files).Count -ne $script:loadsPlantedFiles) {
    $problems.Add($script:loadsSharedUncaught)
}

Initialize-GateScratchRoot
$library = Get-GateScratchPath -Name ($script:loadsScratchFormat -f $PID)
try {
    New-Item -ItemType $script:loadsDirectoryType -Force -Path $library | Out-Null
    Copy-Item -Path (Join-Path $Repo $script:loadsModuleLike) -Destination $library
    foreach ($file in @(Get-ChildItem -LiteralPath $library -Filter $script:loadsModuleLike)) {
        $parseErrors = $null
        $null = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$parseErrors)
        if ($parseErrors) { $problems.Add(($script:loadsUnparsedLine -f $file.Name)) }
    }
    Add-Content -LiteralPath (Join-Path $library $script:loadsBrokenModule) -Value $script:loadsBrokenText
    $stopped = $false
    try { . (Join-Path $library 'GateCommon.ps1') } catch { $stopped = "$_" -like $script:loadsBrokenLike }
    if (-not $stopped) { $problems.Add($script:loadsBrokenUncaught) }
} finally {
    Remove-GateFixtureTree -Path $library
}

$problems | ForEach-Object { Write-Output $_ }
Write-Output ($script:loadsVerdictFormat -f $(if ($problems.Count) { $script:loadsFailedWord } else { $script:loadsPassedWord }))
exit $(if ($problems.Count) { $script:commandFailed } else { $script:commandSucceeded })
