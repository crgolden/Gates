Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
$script:hostOutputRule = 30
$script:hostOutCommands = @('Out-Host', 'oh')
$script:consoleTypes = @('Console', 'System.Console')
$script:hostVariableName = 'Host'
$script:hostInterfaceMember = 'UI'
$script:writeMemberPrefix = 'Write'
$script:whatIfParameterName = 'WhatIf'
$script:whatIfPreferenceName = 'WhatIfPreference'
$script:unsilencedCategory = 'writes-past-every-stream'
$script:unsilencedDisposition = 'write-to-the-information-stream'
$script:whatIfCategory = 'runs-what-if-in-a-test'
$script:whatIfDisposition = 'test-the-logic-not-should-process'
$script:scopeQualifierSeparator = ':'

function Test-VariableNamed($Node, [string]$Name) {
    $Node -is [Management.Automation.Language.VariableExpressionAst] -and $Node.VariablePath.IsVariable -and
    [string]::Equals([Linq.Enumerable]::Last([string[]]($Node.VariablePath.UserPath -split $script:scopeQualifierSeparator)), $Name, [StringComparison]::OrdinalIgnoreCase)
}

function Test-WriteMember($Node) {
    ([string]$Node.Member.Value).StartsWith($script:writeMemberPrefix, [StringComparison]::OrdinalIgnoreCase)
}

function Test-ConsoleType($Node) {
    $Node -is [Management.Automation.Language.TypeExpressionAst] -and $script:consoleTypes -contains $Node.TypeName.FullName
}

function Test-ConsoleStream($Node) {
    $Node -is [Management.Automation.Language.MemberExpressionAst] -and $Node.Static -and (Test-ConsoleType $Node.Expression)
}

function Test-ConsoleWrite($Node) {
    if (-not ($Node -is [Management.Automation.Language.InvokeMemberExpressionAst]) -or -not (Test-WriteMember $Node)) { return $false }
    if ($Node.Static) { return Test-ConsoleType $Node.Expression }
    Test-ConsoleStream $Node.Expression
}

function Test-HostInterfaceWrite($Node) {
    if (-not ($Node -is [Management.Automation.Language.InvokeMemberExpressionAst]) -or $Node.Static) { return $false }
    $owner = $Node.Expression
    $owner -is [Management.Automation.Language.MemberExpressionAst] -and (Test-VariableNamed $owner.Expression $script:hostVariableName) -and
    [string]::Equals([string]$owner.Member.Value, $script:hostInterfaceMember, [StringComparison]::OrdinalIgnoreCase) -and (Test-WriteMember $Node)
}

function Test-UnsilencedWrite($Node) {
    if ($Node -is [Management.Automation.Language.CommandAst]) { return $script:hostOutCommands -contains $Node.GetCommandName() }
    (Test-ConsoleWrite $Node) -or (Test-HostInterfaceWrite $Node)
}

function Test-WhatIfName([string]$Name) {
    [string]::Equals($Name, $script:whatIfParameterName, [StringComparison]::OrdinalIgnoreCase)
}

function Test-WhatIfSplat($Node) {
    $Node -is [Management.Automation.Language.HashtableAst] -and
    [bool]@($Node.KeyValuePairs | Where-Object { $_.Item1 -is [Management.Automation.Language.StringConstantExpressionAst] -and (Test-WhatIfName $_.Item1.Value) }).Count
}

function Test-WhatIfRun($Node) {
    if ($Node -is [Management.Automation.Language.CommandParameterAst]) { return Test-WhatIfName $Node.ParameterName }
    if (Test-WhatIfSplat $Node) { return $true }
    $Node -is [Management.Automation.Language.AssignmentStatementAst] -and (Test-VariableNamed $Node.Left $script:whatIfPreferenceName)
}

function Get-HostOutputLine($Tree, [string[]]$Lines, [scriptblock]$Judge, [string]$Category, [string]$Disposition) {
    $nodes = @($Tree.FindAll($Judge, $true))
    foreach ($line in @($nodes | ForEach-Object { $_.Extent.StartLineNumber } | Sort-Object -Unique)) {
        [pscustomobject]@{ Line = $line; Raw = $Lines[$line - $script:firstLineNumber].Trim(); Category = $Category; Disposition = $Disposition }
    }
}

function Get-HostOutputFinding([string[]]$Lines, [bool]$IsTest) {
    $tree = [Management.Automation.Language.Parser]::ParseInput(($Lines -join "`n"), [ref]$null, [ref]$null)
    Get-HostOutputLine -Tree $tree -Lines $Lines -Category $script:unsilencedCategory -Disposition $script:unsilencedDisposition -Judge { param($n)
        ($n -is [Management.Automation.Language.CommandAst] -or $n -is [Management.Automation.Language.InvokeMemberExpressionAst]) -and (Test-UnsilencedWrite $n) }
    if ($IsTest) {
        Get-HostOutputLine -Tree $tree -Lines $Lines -Category $script:whatIfCategory -Disposition $script:whatIfDisposition -Judge { param($n)
            ($n -is [Management.Automation.Language.CommandParameterAst] -or $n -is [Management.Automation.Language.HashtableAst] -or
                $n -is [Management.Automation.Language.AssignmentStatementAst]) -and (Test-WhatIfRun $n) }
    }
}
