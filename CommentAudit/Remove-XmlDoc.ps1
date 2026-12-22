[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Path
)
Set-StrictMode -Version Latest

$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$script:cSharpSourceFilter = '*.cs'
$script:xmlDocRemovalLine = 'Changed {0} files, removed {1} /// lines under {2}'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'XmlDocHelper.ps1')

$files = Find-GateFileItem -Root $Path -Filter $script:cSharpSourceFilter |
    Where-Object { -not (Test-XmlDocExcluded -FullName $_.FullName) }

$changedFiles = [Collections.Generic.List[string]]::new()
$removedLines = [Collections.Generic.List[int]]::new()
foreach ($f in $files) {
    $lines = Read-GateFileLine -Path $f.FullName
    if (-not $lines) { continue }
    $kept = ConvertTo-XmlDocStrippedLine -Lines $lines
    if ($kept.Count -ne $lines.Count) {
        Write-GateFileLine -Path $f.FullName -Lines $kept
        $changedFiles.Add($f.FullName)
        $removedLines.Add($lines.Count - $kept.Count)
    }
}

Show-GateConsoleLine -Text ($script:xmlDocRemovalLine -f $changedFiles.Count, [Linq.Enumerable]::Sum($removedLines), $Path)
