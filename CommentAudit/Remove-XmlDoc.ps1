[CmdletBinding()]
param(
    [Parameter(Mandatory)]
    [string]$Path
)
Set-StrictMode -Version Latest

$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
. (Join-Path $PSScriptRoot 'XmlDocHelper.ps1')

$files = Find-GateFileItem -Root $Path -Filter '*.cs' |
    Where-Object { -not (Test-XmlDocExcluded -FullName $_.FullName) }

$changedCount = 0
$removedLines = 0
foreach ($f in $files) {
    $lines = Read-GateFileLine -Path $f.FullName
    if (-not $lines) { continue }
    $kept = ConvertTo-XmlDocStrippedLine -Lines $lines
    if ($kept.Count -ne $lines.Count) {
        Write-GateFileLine -Path $f.FullName -Lines $kept
        $changedCount++
        $removedLines += ($lines.Count - $kept.Count)
    }
}

Show-GateConsoleLine -Text "Changed $changedCount files, removed $removedLines /// lines under $Path"
