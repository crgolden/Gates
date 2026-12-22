param([Parameter(Mandatory)][string]$Repo)
Set-StrictMode -Version Latest
$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
. (Join-Path $Repo 'GateFileIO.ps1')
. (Join-Path $Repo 'GateFileWriteIO.ps1')
. (Join-Path $Repo 'CommentAudit\CommentCatalog.ps1')
$script:patternVariables = [ordered]@{
    suppression         = 'suppressionPattern'
    aaaBare             = 'aaaBarePattern'
    pinnedActionVersion = 'pinnedActionVersionPattern'
    toolingDirective    = 'toolingDirectivePattern'
}
$script:plantedPatternKey = 'suppression'
$script:plantedPatternSuffix = '(?#planted)'
$script:publishedPatternsKey = 'patterns'
$script:publishedExtensionsKey = 'extensions'
$script:patternDiffers = 'the pattern ''{0}'' differs from ${1}'
$script:extensionListDiffers = 'the extension list differs from Get-ScanExtensionMap'
$script:extensionLanguageDiffers = 'the extension ''{0}'' maps to a different language'
$script:commentPatternsFile = 'CommentAudit/comment-patterns.json'
$script:plantMissed = 'the check no longer catches comment-patterns.json with its ''{0}'' pattern changed'
$script:patternProblemLine = 'comment-patterns.json: {0}'
$script:patternsFailedLine = 'COMMENT PATTERNS: FAILED'
$script:patternsPassedLine = 'COMMENT PATTERNS: PASSED'
$script:patternsFailedExitCode = 1
$script:patternsPassedExitCode = 0

function Get-CommentPatternProblem([Collections.IDictionary]$Published, [Collections.IDictionary]$Expected) {
    $patterns = $Published[$script:publishedPatternsKey]
    $extensions = $Published[$script:publishedExtensionsKey]
    foreach ($key in $script:patternVariables.Keys) {
        $variable = $script:patternVariables[$key]
        if ($patterns[$key] -cne (Get-Variable -Name $variable -ValueOnly)) { $script:patternDiffers -f $key, $variable }
    }
    if (-not [Linq.Enumerable]::SequenceEqual([string[]]@($extensions.Keys | Sort-Object), [string[]]@($Expected.Keys | Sort-Object))) { $script:extensionListDiffers }
    foreach ($extension in $Expected.Keys) {
        if ($extensions[$extension] -cne $Expected[$extension]) { $script:extensionLanguageDiffers -f $extension }
    }
}

$text = Read-GateFileText -Path (Join-Path $Repo $script:commentPatternsFile)
$expected = Get-ScanExtensionMap
$problems = @(Get-CommentPatternProblem -Published ($text | ConvertFrom-Json -AsHashtable) -Expected $expected)
$planted = $text | ConvertFrom-Json -AsHashtable
$planted[$script:publishedPatternsKey][$script:plantedPatternKey] += $script:plantedPatternSuffix
if (-not @(Get-CommentPatternProblem -Published $planted -Expected $expected).Count) {
    $problems += $script:plantMissed -f $script:plantedPatternKey
}
$problems | ForEach-Object { Write-Output ($script:patternProblemLine -f $_) }
Write-Output $(if ($problems.Count) { $script:patternsFailedLine } else { $script:patternsPassedLine })
exit $(if ($problems.Count) { $script:patternsFailedExitCode } else { $script:patternsPassedExitCode })
