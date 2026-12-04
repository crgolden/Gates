. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:powerShellTestDataExtensions = @($script:powerShellScriptExtension, $script:powerShellModuleExtension)
$script:pesterTitleCommands = @('Describe', 'Context', 'It')
$script:pesterBecauseParameter = 'Because'
$script:pesterMockCommand = 'Mock'
$script:pesterMockNameParameter = 'CommandName'
$script:testDataGenerators = @('Get-LowercaseToken', 'Get-UppercaseToken', 'Get-GeneratedNumber')
$script:formatTemplateHole = [regex]::new('\{\d+(?:,[^{}]*)?(?::[^{}]*)?\}')
$script:formatTemplateBrace = [regex]::new('\{\{|\}\}')
$script:hereStringTypes = @('SingleQuotedHereString', 'DoubleQuotedHereString')

function Test-TestDataArea([string]$Area) {
    $Area -ne $script:scanProductionArea
}

function Get-PsCommandParameterBefore($Command, [int]$Index) {
    if ($Index -lt 1) { return $null }
    $previous = $Command.CommandElements[$Index - 1]
    if ($previous -is [Management.Automation.Language.CommandParameterAst]) { return $previous.ParameterName }
    return $null
}

function Test-PsExcusedCommandElement($Command, $Child) {
    $name = $Command.GetCommandName()
    $index = [array]::IndexOf(@($Command.CommandElements), $Child)
    $parameter = Get-PsCommandParameterBefore -Command $Command -Index $index
    if ($script:testDataGenerators -contains $name) { return $true }
    if ($script:pesterTitleCommands -contains $name -and $index -eq 1) { return $true }
    if ($name -eq $script:pesterMockCommand -and ($index -eq 1 -or $parameter -eq $script:pesterMockNameParameter)) { return $true }
    return $parameter -eq $script:pesterBecauseParameter
}

function Test-PsScopeBoundary($Node) {
    $Node -is [Management.Automation.Language.ScriptBlockExpressionAst] -or $Node -is [Management.Automation.Language.ScriptBlockAst]
}

function Test-PsDotSourceOperand($Node) {
    $child = $Node
    $parent = $Node.Parent
    while ($parent -and -not (Test-PsScopeBoundary $parent)) {
        if ($parent -is [Management.Automation.Language.CommandAst] -and $parent.InvocationOperator -eq 'Dot') {
            return [object]::ReferenceEquals($parent.CommandElements[0], $child)
        }
        $child = $parent
        $parent = $parent.Parent
    }
    return $false
}

function Test-PsExcusedPosition($Node) {
    if (Test-PsDotSourceOperand $Node) { return $true }
    $child = $Node
    $parent = $Node.Parent
    while ($parent -and -not (Test-PsScopeBoundary $parent)) {
        if ($parent -is [Management.Automation.Language.AttributeBaseAst]) { return $true }
        if ($parent -is [Management.Automation.Language.CommandAst]) { return Test-PsExcusedCommandElement -Command $parent -Child $child }
        $child = $parent
        $parent = $parent.Parent
    }
    return $false
}

function Test-PsHereString($Node) {
    $script:hereStringTypes -contains [string]$Node.StringConstantType
}

function Test-PsFormatTemplate($Node) {
    $parent = $Node.Parent
    $parent -is [Management.Automation.Language.BinaryExpressionAst] -and $parent.Operator -eq 'Format' -and [object]::ReferenceEquals($parent.Left, $Node)
}

function Get-PsExpandableText($Node) {
    $text = $Node.Extent.Text
    $start = $Node.Extent.StartOffset
    $builder = [Text.StringBuilder]::new()
    $cursor = 0
    foreach ($nested in @($Node.NestedExpressions | Sort-Object { $_.Extent.StartOffset })) {
        $from = $nested.Extent.StartOffset - $start
        if ($from -lt $cursor) { continue }
        [void]$builder.Append($text, $cursor, $from - $cursor).Append($copyHole)
        $cursor = $nested.Extent.EndOffset - $start
    }
    [void]$builder.Append($text, $cursor, $text.Length - $cursor)
    $held = $builder.ToString()
    if (Test-PsHereString $Node) {
        $first = $held.IndexOf("`n")
        $last = $held.LastIndexOf("`n")
        if ($first -lt 0 -or $last -le $first) { return [string]::Empty }
        return $held.Substring($first + 1, $last - $first - 1).TrimEnd("`r")
    }
    return $held.Substring(1, $held.Length - 2)
}

function Get-PsLiteralBody($Node) {
    $body = if ($Node -is [Management.Automation.Language.ExpandableStringExpressionAst]) { Get-PsExpandableText $Node } else { [string]$Node.Value }
    if (Test-PsFormatTemplate $Node) {
        $body = $script:formatTemplateHole.Replace($body, $copyHole)
        $body = $script:formatTemplateBrace.Replace($body, { param($m) $m.Value.Substring(1) })
    }
    return $body
}

function ConvertTo-PsDataFinding([int]$Line, [string]$Literal, [bool]$IsNumeric, [string]$RelPath) {
    $category, $disposition = Get-LiteralDisposition -literal $Literal -isNumeric $IsNumeric -relPath $RelPath
    if ($disposition -eq $script:keepBoundaryDisposition) { return }
    [pscustomobject]@{ Line = $Line; Category = $category; Disposition = $disposition }
}

function Get-PsHereStringFinding($Node, [string]$RelPath) {
    $body = Get-PsLiteralBody $Node
    foreach ($inner in $tsQuotedLiteral.Matches($body)) {
        $value = $inner.Value.Substring(1, $inner.Value.Length - 2).Replace($copyHole, [string]::Empty)
        if (-not (Test-TsLiteralBodyIsData -body $value)) { continue }
        $line = $Node.Extent.StartLineNumber + 1 + ([regex]::Matches($body.Substring(0, $inner.Index), "`n")).Count
        ConvertTo-PsDataFinding -Line $line -Literal ('"' + $value + '"') -IsNumeric $false -RelPath $RelPath
    }
}

function Get-PsStringFinding($Node, [string]$RelPath) {
    if (Test-PsExcusedPosition $Node) { return }
    if (Test-PsHereString $Node) { return Get-PsHereStringFinding -Node $Node -RelPath $RelPath }
    $body = (Get-PsLiteralBody $Node).Replace($copyHole, [string]::Empty)
    if (-not (Test-TsLiteralBodyIsData -body $body)) { return }
    ConvertTo-PsDataFinding -Line $Node.Extent.StartLineNumber -Literal ('"' + $body + '"') -IsNumeric $false -RelPath $RelPath
}

function Get-PsNumberFinding($Node, [string]$RelPath) {
    if (Test-PsExcusedPosition $Node) { return }
    ConvertTo-PsDataFinding -Line $Node.Extent.StartLineNumber -Literal $Node.Extent.Text -IsNumeric $true -RelPath $RelPath
}

function Test-PsJudgedString($Node) {
    ($Node -is [Management.Automation.Language.StringConstantExpressionAst] -and $Node.StringConstantType -ne 'BareWord') -or
    $Node -is [Management.Automation.Language.ExpandableStringExpressionAst]
}

function Test-PsJudgedNumber($Node) {
    $Node -is [Management.Automation.Language.ConstantExpressionAst] -and $Node -isnot [Management.Automation.Language.StringConstantExpressionAst]
}

function Get-PowerShellTestDataFinding([string[]]$Lines, [string]$RelPath) {
    $tree = [Management.Automation.Language.Parser]::ParseInput(($Lines -join "`n"), [ref]$null, [ref]$null)
    $findings = foreach ($node in @($tree.FindAll({ param($n) (Test-PsJudgedString $n) -or (Test-PsJudgedNumber $n) }, $true))) {
        if (Test-PsJudgedNumber $node) { Get-PsNumberFinding -Node $node -RelPath $RelPath } else { Get-PsStringFinding -Node $node -RelPath $RelPath }
    }
    foreach ($group in @($findings | Group-Object Line, Category | Sort-Object { $_.Group[0].Line })) {
        $first = $group.Group[0]
        [pscustomobject]@{ Line = $first.Line; Raw = $Lines[$first.Line - 1].Trim(); Category = $first.Category; Disposition = $first.Disposition }
    }
}
