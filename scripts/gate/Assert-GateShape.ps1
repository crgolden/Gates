param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
. (Join-Path $PSScriptRoot 'MarkdownReadContract.ps1')
$script:shapeScriptFilter = '*.ps1'
$script:shapeHiddenPath = '^\.'
$script:shapePlantedHolder = 'planted-holder.ps1'
$script:shapePlantedReader = 'planted-reader.ps1'
$script:shapePlantedMarkdownText = "`$script:plantedDocument = 'PLANTED-RULES.md'"
$script:shapePlantedDataText = "`$script:plantedDocument = 'planted-rules.json'"
$script:shapePlantedReaderText = ". (Join-Path `$PSScriptRoot 'planted-holder.ps1')`nRead-GateFileLine -Path (Join-Path `$PSScriptRoot `$script:plantedDocument)"
$script:shapePlantedReads = 1
$script:shapeMarkdownUncaught = 'the markdown-read check no longer reports a read whose .md path a constant in a dot-sourced file holds'
$script:shapeDataReported = 'the markdown-read check reports a .json path held the same way, so it judges the indirection and not the document'
$script:shapeOwedToolFiles = [ordered]@{
    'Code-style catalog' = 'CodeStyle/CodeStyleRules/TestDataRules.ps1'
    'Comment catalog'    = 'CommentAudit/vendor-suppressions.json'
}
$script:shapeUncountedToolFile = 'the {0} does not count {1} among its tool files'
$script:shapeLibraryModuleFilter = 'Gate*.ps1'
$script:shapeLibraryExit = 'a gate library function ends the process itself: {0}:{1} in {2}'
$script:shapeFailedLine = 'GATE SHAPE: FAILED'
$script:shapePassedLine = 'GATE SHAPE: PASSED'
$script:shapeFailedExitCode = 1
$script:shapePassedExitCode = 0
$problems = [Collections.Generic.List[string]]::new()

$catalogFiles = & {
    . (Join-Path $Repo 'GatePaths.ps1')
    . (Join-Path $Repo 'GateFileIO.ps1')
    . (Join-Path $Repo 'GateFileWriteIO.ps1')
    . (Join-Path $Repo 'GateCarry.ps1')
    Get-GateCatalogToolFileMap
}
foreach ($catalog in $script:shapeOwedToolFiles.Keys) {
    $owed = $script:shapeOwedToolFiles[$catalog]
    if (@($catalogFiles[$catalog]) -notcontains $owed) { $problems.Add(($script:shapeUncountedToolFile -f $catalog, $owed)) }
}

foreach ($file in @(Get-ChildItem -LiteralPath $Repo -Filter $script:shapeLibraryModuleFilter -File)) {
    $tree = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
    foreach ($function in $tree.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
        foreach ($found in $function.Body.FindAll({ param($node) $node -is [Management.Automation.Language.ExitStatementAst] }, $true)) {
            $problems.Add(($script:shapeLibraryExit -f $file.Name, $found.Extent.StartLineNumber, $function.Name))
        }
    }
}

$scripts = [ordered]@{}
foreach ($file in [IO.Directory]::GetFiles($Repo, $script:shapeScriptFilter, [IO.SearchOption]::AllDirectories)) {
    $relative = [IO.Path]::GetRelativePath($Repo, $file)
    if ($relative -notmatch $script:shapeHiddenPath) { $scripts[$relative] = [Management.Automation.Language.Parser]::ParseFile($file, [ref]$null, [ref]$null) }
}
foreach ($read in @(Get-MarkdownRead -Parsed $scripts)) { $problems.Add($read) }
$plantedReader = [Management.Automation.Language.Parser]::ParseInput($script:shapePlantedReaderText, [ref]$null, [ref]$null)
$plantedMarkdown = @(Get-MarkdownRead -Parsed ([ordered]@{
            $script:shapePlantedHolder = [Management.Automation.Language.Parser]::ParseInput($script:shapePlantedMarkdownText, [ref]$null, [ref]$null)
            $script:shapePlantedReader = $plantedReader
        }))
if ($plantedMarkdown.Count -ne $script:shapePlantedReads) { $problems.Add($script:shapeMarkdownUncaught) }
$plantedData = @(Get-MarkdownRead -Parsed ([ordered]@{
            $script:shapePlantedHolder = [Management.Automation.Language.Parser]::ParseInput($script:shapePlantedDataText, [ref]$null, [ref]$null)
            $script:shapePlantedReader = $plantedReader
        }))
if ($plantedData.Count) { $problems.Add($script:shapeDataReported) }

$problems | ForEach-Object { Write-Output $_ }
Write-Output $(if ($problems.Count) { $script:shapeFailedLine } else { $script:shapePassedLine })
exit $(if ($problems.Count) { $script:shapeFailedExitCode } else { $script:shapePassedExitCode })
