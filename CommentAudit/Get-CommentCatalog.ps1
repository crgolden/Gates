[CmdletBinding()]
param(
    [string]$WorkspaceRoot,
    [string]$OutputPath,
    [string]$Repo,
    [string]$RepoPath,
    [string]$Only,
    [string]$PathsFile
)
Set-StrictMode -Version Latest

$ErrorActionPreference = 'Stop'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')

function Show-CatalogFailure([System.Management.Automation.ErrorRecord]$ErrorRecord) {
    Show-GateConsoleLine -Text ("COMMENT CATALOG: FAILED ({0})" -f $ErrorRecord.Exception.Message)
    Show-GateConsoleLine -Text $ErrorRecord.InvocationInfo.PositionMessage
    Show-GateConsoleLine -Text $ErrorRecord.ScriptStackTrace
}

trap {
    Show-CatalogFailure -ErrorRecord $_
    break
}

. "$PSScriptRoot\CommentCatalog.ps1"
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
. "$PSScriptRoot\..\Shared\ScanListing.ps1"
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
if ([string]::IsNullOrWhiteSpace($WorkspaceRoot)) { $WorkspaceRoot = Get-GateFolder }

if ($Only -and $Only -cnotin $commentCatalogCategories) {
    Show-OnlyCategoryRefusal -Categories $commentCatalogCategories -Only $Only
    exit $script:commandFailed
}

$vendorSuppressionIds = @((Read-GateFileText -Path (Join-Path $PSScriptRoot 'vendor-suppressions.json') | ConvertFrom-Json).experimentalApiDiagnostics | ForEach-Object { [string]$_.id })
$PSBoundParameters['WorkspaceRoot'] = $WorkspaceRoot
if (-not $OutputPath) {
    Initialize-GateScratchRoot
    $PSBoundParameters['OutputPath'] = Get-GateScratchPath -Name 'comment-catalog.csv'
}
exit (Invoke-CommentCatalog -VendorSuppressionIds $vendorSuppressionIds @PSBoundParameters)
