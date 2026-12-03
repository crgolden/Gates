[CmdletBinding()]
param(
    [string]$WorkspaceRoot = (Get-Location).Path,
    [string]$OutputPath,
    [string]$Repo,
    [string]$RepoPath,
    [string]$Only,
    [string]$PathsFile
)

$ErrorActionPreference = 'Stop'

function Show-CatalogFailure([System.Management.Automation.ErrorRecord]$ErrorRecord) {
    Write-Host ("COMMENT CATALOG: FAILED ({0})" -f $ErrorRecord.Exception.Message)
    Write-Host $ErrorRecord.InvocationInfo.PositionMessage
    Write-Host $ErrorRecord.ScriptStackTrace
}

trap {
    Show-CatalogFailure -ErrorRecord $_
    break
}

. "$PSScriptRoot\CommentCatalog.ps1"
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')

if ($Only -and $Only -cnotin $commentCatalogCategories) {
    Show-OnlyCategoryRefusal -Categories $commentCatalogCategories -Only $Only
    exit 1
}

$vendorSuppressionIds = @((Read-GateFileText -Path (Join-Path $PSScriptRoot 'vendor-suppressions.json') | ConvertFrom-Json).experimentalApiDiagnostics | ForEach-Object { [string]$_.id })
$PSBoundParameters['WorkspaceRoot'] = $WorkspaceRoot
if (-not $OutputPath) {
    Initialize-GateScratchRoot
    $PSBoundParameters['OutputPath'] = Get-GateScratchPath -Name 'comment-catalog.csv'
}
exit (Invoke-CommentCatalog -VendorSuppressionIds $vendorSuppressionIds @PSBoundParameters)
