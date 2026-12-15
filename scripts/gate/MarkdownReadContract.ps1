Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LoadContract.ps1')
$script:markdownSuffix = '.md'
$script:markdownFilePattern = [regex]::new('[^\\/.\s]' + [regex]::Escape($script:markdownSuffix) + '$', [Text.RegularExpressions.RegexOptions]::IgnoreCase)
$script:markdownScopePrefix = '^(?:script|global|local|private):'
$script:markdownReaderCommands = [Collections.Generic.HashSet[string]]::new(
    [string[]]@('Get-Content', 'Import-Csv', 'Select-String', 'Read-GateFileLine', 'Read-GateFileText', 'Read-GateSharedText', 'Read-GateDataFile', 'Read-GateCsv'),
    [StringComparer]::OrdinalIgnoreCase)
$script:markdownReaderMethods = [Collections.Generic.HashSet[string]]::new(
    [string[]]@('ReadAllText', 'ReadAllLines', 'ReadLines', 'ReadAllBytes', 'OpenText', 'OpenRead'),
    [StringComparer]::OrdinalIgnoreCase)
$script:markdownReadLine = '{0}:{1} reads a markdown file ({2}); behavior and tests take their data from code or configuration, never from a document'

function Get-MarkdownVariableName($Variable) {
    $Variable.VariablePath.UserPath -replace $script:markdownScopePrefix
}

function Get-AssignedVariable($Assignment) {
    $target = $Assignment.Left
    if ($target -is [Management.Automation.Language.ConvertExpressionAst]) { $target = $target.Child }
    if ($target -is [Management.Automation.Language.VariableExpressionAst]) { $target }
}

function Test-MarkdownExpression($Ast, [Collections.Generic.HashSet[string]]$Tainted) {
    $found = $Ast.Find({
            param($node)
            (($node -is [Management.Automation.Language.StringConstantExpressionAst] -or $node -is [Management.Automation.Language.ExpandableStringExpressionAst]) -and $script:markdownFilePattern.IsMatch($node.Value)) -or
            ($node -is [Management.Automation.Language.VariableExpressionAst] -and $Tainted.Contains((Get-MarkdownVariableName $node)))
        }, $true)
    return $null -ne $found
}

function Get-MarkdownVariable([object[]]$Trees) {
    $tainted = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    do {
        $before = $tainted.Count
        foreach ($tree in $Trees) {
            foreach ($assignment in $tree.FindAll({ param($node) $node -is [Management.Automation.Language.AssignmentStatementAst] }, $true)) {
                $variable = Get-AssignedVariable $assignment
                if ($variable -and (Test-MarkdownExpression $assignment.Right $tainted)) { [void]$tainted.Add((Get-MarkdownVariableName $variable)) }
            }
        }
    } while ($tainted.Count -gt $before)
    return , $tainted
}

function Get-ReadSite($Ast) {
    $Ast.FindAll({
            param($node)
            ($node -is [Management.Automation.Language.CommandAst] -and $script:markdownReaderCommands.Contains([string]$node.GetCommandName())) -or
            ($node -is [Management.Automation.Language.InvokeMemberExpressionAst] -and $node.Static -and
            $node.Member -is [Management.Automation.Language.StringConstantExpressionAst] -and $script:markdownReaderMethods.Contains($node.Member.Value))
        }, $true)
}

function Get-MarkdownRead([Collections.IDictionary]$Parsed) {
    $byLeaf = Get-FileByLeaf $Parsed
    foreach ($path in $Parsed.Keys) {
        $scope = Get-LoadScope -Path $path -Parsed $Parsed -ByLeaf $byLeaf
        $tainted = Get-MarkdownVariable -Trees @($scope | ForEach-Object { $Parsed[$_] })
        foreach ($site in @(Get-ReadSite $Parsed[$path])) {
            if (Test-MarkdownExpression $site $tainted) { $script:markdownReadLine -f $path, $site.Extent.StartLineNumber, $site.Extent.Text }
        }
    }
}
