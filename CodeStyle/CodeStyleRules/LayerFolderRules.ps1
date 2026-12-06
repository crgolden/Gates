. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:layerFolderRule = 7
$script:layerFolderCategory = 'grouped-by-layer'
$script:layerFolderDisposition = 'move-into-its-slice'
$script:routingFolder = 'Pages'
$script:layerFolderNames = @('Controllers', 'Services', 'Models', 'Entities', 'Enums', 'Repositories', 'Helpers', 'Utils', 'DTOs', 'Interfaces', 'Managers', 'Mappers', 'Validators', 'Extensions', 'Components', $script:routingFolder)
$script:razorPageMark = '.cshtml'
$script:astroSourceFolder = 'src'
$script:pathSegmentSplit = '[\\/]'

function Test-FolderRoutedFile([string[]]$Folders, [int]$At, [string]$Name) {
    if ($Folders[$At] -ne $script:routingFolder) { return $false }
    if ($Name.EndsWith($script:razorPageMark, [StringComparison]::OrdinalIgnoreCase) -or $Name.Contains("$script:razorPageMark.", [StringComparison]::OrdinalIgnoreCase)) { return $true }
    $At -gt 0 -and $Folders[$At - 1] -eq $script:astroSourceFolder
}

function Get-LayerFolder([string]$RelPath) {
    $segments = @($RelPath -split $script:pathSegmentSplit)
    $name = $segments[-1]
    $folders = @($segments | Select-Object -SkipLast 1)
    for ($i = 0; $i -lt $folders.Count; $i++) {
        if ($script:layerFolderNames -contains $folders[$i] -and -not (Test-FolderRoutedFile -Folders $folders -At $i -Name $name)) { return $folders[$i] }
    }
}

function Get-LayerFolderFinding([string]$RelPath) {
    $layer = Get-LayerFolder -RelPath $RelPath
    if ($layer) { [pscustomobject]@{ Line = 1; Raw = $layer; Category = $script:layerFolderCategory; Disposition = $script:layerFolderDisposition } }
}
