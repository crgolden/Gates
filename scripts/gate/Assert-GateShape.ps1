param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$problems = [Collections.Generic.List[string]]::new()

$catalogFiles = & {
    . (Join-Path $Repo 'GatePaths.ps1')
    . (Join-Path $Repo 'GateFileIO.ps1')
    . (Join-Path $Repo 'GateCatalog.ps1')
    $script:gateCatalogToolFiles
}
foreach ($owed in @(@('Code-style catalog', 'CodeStyle/CodeStyleRules/TestDataRules.ps1'), @('Comment catalog', 'CommentAudit/vendor-suppressions.json'))) {
    if (@($catalogFiles[$owed[0]]) -notcontains $owed[1]) { $problems.Add("the $($owed[0]) does not count $($owed[1]) among its tool files") }
}

foreach ($file in @(Get-ChildItem -LiteralPath $Repo -Filter 'Gate*.ps1' -File)) {
    $tree = [Management.Automation.Language.Parser]::ParseFile($file.FullName, [ref]$null, [ref]$null)
    foreach ($function in $tree.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
        foreach ($found in $function.Body.FindAll({ param($node) $node -is [Management.Automation.Language.ExitStatementAst] }, $true)) {
            $problems.Add("a gate library function ends the process itself: $($file.Name):$($found.Extent.StartLineNumber) in $($function.Name)")
        }
    }
}

$problems | ForEach-Object { Write-Output $_ }
Write-Output ('GATE SHAPE: ' + $(if ($problems.Count) { 'FAILED' } else { 'PASSED' }))
exit $(if ($problems.Count) { 1 } else { 0 })
