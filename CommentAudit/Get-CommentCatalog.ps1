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

$ErrorActionPreference = [Management.Automation.ActionPreference]::Stop
$script:commentCatalogFailure = 'COMMENT CATALOG: FAILED ({0})'
$script:vendorSuppressionsPath = Join-Path $PSScriptRoot 'vendor-suppressions.json'
$script:workspaceRootParameter = 'WorkspaceRoot'
$script:outputPathParameter = 'OutputPath'
$script:commentCatalogFile = 'comment-catalog.csv'
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')

function Show-CatalogFailure([System.Management.Automation.ErrorRecord]$ErrorRecord) {
    Show-GateConsoleLine -Text ($script:commentCatalogFailure -f $ErrorRecord.Exception.Message)
    Show-GateConsoleLine -Text $ErrorRecord.InvocationInfo.PositionMessage
    Show-GateConsoleLine -Text $ErrorRecord.ScriptStackTrace
}

trap {
    Show-CatalogFailure -ErrorRecord $_
    break
}

. "$PSScriptRoot\CommentCatalog.ps1"
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOwner.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSlot.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
. "$PSScriptRoot\..\Shared\ScanListing.ps1"
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
. (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
if ([string]::IsNullOrWhiteSpace($WorkspaceRoot)) { $WorkspaceRoot = Get-GateFolder }

if ($Only -and $Only -cnotin $commentCatalogCategories) {
    Show-OnlyCategoryRefusal -Categories $commentCatalogCategories -Only $Only
    exit $script:commandFailed
}

$vendorSuppressionIds = @((Read-GateFileText -Path $script:vendorSuppressionsPath | ConvertFrom-Json).experimentalApiDiagnostics | ForEach-Object { [string]$_.id })
$PSBoundParameters[$script:workspaceRootParameter] = $WorkspaceRoot
if (-not $OutputPath) {
    Initialize-GateScratchRoot
    $PSBoundParameters[$script:outputPathParameter] = Get-GateScratchPath -Name $script:commentCatalogFile
}
exit (Invoke-CommentCatalog -VendorSuppressionIds $vendorSuppressionIds @PSBoundParameters)
