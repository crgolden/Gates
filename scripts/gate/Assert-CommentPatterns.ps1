param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
. (Join-Path $Repo 'GateFileIO.ps1')
. (Join-Path $Repo 'CommentAudit\CommentCatalog.ps1')
$patternVariables = [ordered]@{
    suppression         = 'suppressionPattern'
    aaaBare             = 'aaaBarePattern'
    pinnedActionVersion = 'pinnedActionVersionPattern'
    toolingDirective    = 'toolingDirectivePattern'
}
$plantedPatternKey = 'suppression'
$plantedPatternSuffix = '(?#planted)'

function Get-CommentPatternProblem([Collections.IDictionary]$Published, [Collections.IDictionary]$Expected) {
    foreach ($key in $patternVariables.Keys) {
        if ($Published.patterns[$key] -cne (Get-Variable -Name $patternVariables[$key] -ValueOnly)) { "the pattern '$key' differs from `$$($patternVariables[$key])" }
    }
    if (Compare-Object @($Published.extensions.Keys | Sort-Object) @($Expected.Keys | Sort-Object)) { 'the extension list differs from Get-ScanExtensionMap' }
    foreach ($extension in $Expected.Keys) {
        if ($Published.extensions[$extension] -cne $Expected[$extension]) { "the extension '$extension' maps to a different language" }
    }
}

$text = Read-GateFileText -Path (Join-Path $Repo 'CommentAudit\comment-patterns.json')
$expected = Get-ScanExtensionMap
$problems = @(Get-CommentPatternProblem -Published ($text | ConvertFrom-Json -AsHashtable) -Expected $expected)
$planted = $text | ConvertFrom-Json -AsHashtable
$planted.patterns[$plantedPatternKey] += $plantedPatternSuffix
if (-not @(Get-CommentPatternProblem -Published $planted -Expected $expected).Count) {
    $problems += "the check no longer catches comment-patterns.json with its '$plantedPatternKey' pattern changed"
}
$problems | ForEach-Object { Write-Output "comment-patterns.json: $_" }
Write-Output ('COMMENT PATTERNS: ' + $(if ($problems.Count) { 'FAILED' } else { 'PASSED' }))
exit $(if ($problems.Count) { 1 } else { 0 })
