Set-StrictMode -Version Latest
$script:powerShellPureAliases = @(
    '%', '?', 'foreach', 'where', 'select', 'sort', 'group', 'measure', 'echo', 'write', 'compare', 'diff', 'fl', 'ft',
    'fw', 'gm', 'gv', 'sv', 'gu'
)
$script:powerShellPureCommands = @(
    'ForEach-Object', 'Where-Object', 'Select-Object', 'Sort-Object', 'Group-Object', 'Measure-Object', 'Compare-Object',
    'Get-Unique', 'Join-Path', 'Split-Path', 'Join-String', 'ConvertTo-Json', 'ConvertFrom-Json', 'ConvertTo-Csv',
    'ConvertFrom-Csv', 'ConvertTo-Xml', 'ConvertTo-Html', 'ConvertFrom-StringData', 'New-Object', 'Add-Member', 'Get-Member',
    'New-TimeSpan', 'New-Guid', 'Get-Date', 'Get-Random', 'Get-Culture', 'Get-UICulture', 'Format-Table', 'Format-List',
    'Format-Wide', 'Format-Custom', 'Out-String', 'Out-Null', 'Write-Output', 'Write-Error', 'Write-Warning',
    'Write-Verbose', 'Write-Debug', 'Write-Information', 'Set-StrictMode', 'Get-Variable', 'Set-Variable', 'New-Variable',
    'Remove-Variable', 'Clear-Variable', 'Get-PSCallStack', 'Test-Json', 'Select-String'
)
$script:powerShellPureCommandModules = @('Microsoft.PowerShell.Core', 'Microsoft.PowerShell.Utility', 'Microsoft.PowerShell.Management')
$script:pesterCommands = @('New-MockObject', 'Set-ItResult')
$script:pesterModule = 'Pester'
