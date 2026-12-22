Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'GateFileIO.ps1')
. (Join-Path $PSScriptRoot 'GateFileWriteIO.ps1')
$script:libraryModuleFilter = 'Gate*.ps1'
$script:libraryParseFailure = 'GATE: FAILED (the gate library does not load: {0}:{1} {2})'
foreach ($libraryFile in Get-GateChildFile -Path $PSScriptRoot -Filter $script:libraryModuleFilter) {
    $parseErrors = $null
    $null = [Management.Automation.Language.Parser]::ParseInput((Read-GateFileText -Path $libraryFile), [ref]$null, [ref]$parseErrors)
    if ($parseErrors) {
        $firstError, $null = $parseErrors
        throw ($script:libraryParseFailure -f [IO.Path]::GetFileName($libraryFile), $firstError.Extent.StartLineNumber, $firstError.Message)
    }
}
. (Join-Path $PSScriptRoot 'GatePaths.ps1')
. (Join-Path $PSScriptRoot 'GateOutput.ps1')
. (Join-Path $PSScriptRoot 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'GateOwner.ps1')
. (Join-Path $PSScriptRoot 'GateSlot.ps1')
. (Join-Path $PSScriptRoot 'GateScratch.ps1')
. (Join-Path $PSScriptRoot 'GateGitIO.ps1')
. (Join-Path $PSScriptRoot 'GateProcessIO.ps1')
. (Join-Path $PSScriptRoot 'GateVariableIO.ps1')
. (Join-Path $PSScriptRoot 'GateFolderIO.ps1')
. (Join-Path $PSScriptRoot 'GateRunspaceIO.ps1')
. (Join-Path $PSScriptRoot 'GateCommand.ps1')
. (Join-Path $PSScriptRoot 'GateWebIO.ps1')
. (Join-Path $PSScriptRoot 'GateExit.ps1')
. (Join-Path $PSScriptRoot 'GateTrx.ps1')
. (Join-Path $PSScriptRoot 'GateSarif.ps1')
. (Join-Path $PSScriptRoot 'GateJsonSchema.ps1')
. (Join-Path $PSScriptRoot 'GateSonar.ps1')
. (Join-Path $PSScriptRoot 'GateNode.ps1')
. (Join-Path $PSScriptRoot 'GateOrigin.ps1')
. (Join-Path $PSScriptRoot 'GateDependencyOrder.ps1')
. (Join-Path $PSScriptRoot 'GateSteps.ps1')
. (Join-Path $PSScriptRoot 'GateCarry.ps1')
. (Join-Path $PSScriptRoot 'GateEnvironment.ps1')
. (Join-Path $PSScriptRoot 'GateRecord.ps1')
. (Join-Path $PSScriptRoot 'GateLanding.ps1')
. (Join-Path $PSScriptRoot 'GateSettings.ps1')
. (Join-Path $PSScriptRoot 'GateDependencies.ps1')
. (Join-Path $PSScriptRoot 'GateRun.ps1')
. (Join-Path $PSScriptRoot 'GateCatalog.ps1')
