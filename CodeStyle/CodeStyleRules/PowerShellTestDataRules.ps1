Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:pesterTitleCommands = @('Describe', 'Context', 'It')
$script:pesterBecauseParameter = 'Because'
$script:pesterMockCommand = 'Mock'
$script:pesterMockNameParameter = 'CommandName'
$script:formatTemplateHole = [regex]::new('\{\d+(?:,[^{}]*)?(?::[^{}]*)?\}')
$script:formatTemplateBrace = [regex]::new('\{\{|\}\}')
$script:hereStringTypes = @('SingleQuotedHereString', 'DoubleQuotedHereString')
$script:psFirstArgumentIndex = 1
$script:psCommandNameIndex = 0
$script:psTextStart = 0
$script:psLineBreak = "`n"
$script:psCarriageReturn = "`r"
$script:psBreakWidth = 1
$script:psQuoteWidth = 1
$script:psQuotePairWidth = 2
$script:psBraceWidth = 1
$script:psBodyLineOffset = 1
$script:psQuoteMark = '"'
$script:psColumnBase = 1

function Test-ProductionDataArea([string]$Area) {
    $Area -eq $script:scanProductionArea
}

function Get-PsConstantDefinitionNodeSet($Tree) {
    $held = [Collections.Generic.HashSet[object]]::new()
    $statements = if ($Tree.EndBlock) { @($Tree.EndBlock.Statements) } else { @() }
    foreach ($statement in $statements) {
        if ($statement -isnot [Management.Automation.Language.AssignmentStatementAst]) { continue }
        $target = $statement.Left
        if ($target -isnot [Management.Automation.Language.VariableExpressionAst] -or -not $target.VariablePath.IsScript) { continue }
        foreach ($node in @($statement.Right.FindAll({ $true }, $false))) { [void]$held.Add($node) }
    }
    return , $held
}

function Get-PsCommandParameterBefore($Command, [int]$Index) {
    if ($Index -lt $script:psFirstArgumentIndex) { return $null }
    $previous = $Command.CommandElements[$Index - $script:psFirstArgumentIndex]
    if ($previous -is [Management.Automation.Language.CommandParameterAst]) { return $previous.ParameterName }
    return $null
}

function Test-PsExcusedCommandElement($Command, $Child) {
    $name = $Command.GetCommandName()
    $index = [array]::IndexOf(@($Command.CommandElements), $Child)
    $parameter = Get-PsCommandParameterBefore -Command $Command -Index $index
    if ($script:pesterTitleCommands -contains $name -and $index -eq $script:psFirstArgumentIndex) { return $true }
    if ($name -eq $script:pesterMockCommand -and ($index -eq $script:psFirstArgumentIndex -or $parameter -eq $script:pesterMockNameParameter)) { return $true }
    return $parameter -eq $script:pesterBecauseParameter
}

function Test-PsScopeBoundary($Node) {
    $Node -is [Management.Automation.Language.ScriptBlockExpressionAst] -or $Node -is [Management.Automation.Language.ScriptBlockAst]
}

function Test-PsDotSourceOperand($Node) {
    $child = $Node
    $parent = $Node.Parent
    while ($parent -and -not (Test-PsScopeBoundary $parent)) {
        if ($parent -is [Management.Automation.Language.CommandAst] -and $parent.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Dot) {
            return [object]::ReferenceEquals($parent.CommandElements[$script:psCommandNameIndex], $child)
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
    $parent -is [Management.Automation.Language.BinaryExpressionAst] -and $parent.Operator -eq [Management.Automation.Language.TokenKind]::Format -and [object]::ReferenceEquals($parent.Left, $Node)
}

function Get-PsExpandableText($Node) {
    $text = $Node.Extent.Text
    $start = $Node.Extent.StartOffset
    $builder = [Text.StringBuilder]::new()
    $cursor = $script:psTextStart
    foreach ($nested in @($Node.NestedExpressions | Sort-Object { $_.Extent.StartOffset })) {
        $from = $nested.Extent.StartOffset - $start
        if ($from -lt $cursor) { continue }
        [void]$builder.Append($text, $cursor, $from - $cursor).Append($copyHole)
        $cursor = $nested.Extent.EndOffset - $start
    }
    [void]$builder.Append($text, $cursor, $text.Length - $cursor)
    $held = $builder.ToString()
    if (Test-PsHereString $Node) {
        $first = $held.IndexOf($script:psLineBreak)
        $last = $held.LastIndexOf($script:psLineBreak)
        if ($first -lt $script:psTextStart -or $last -le $first) { return $null }
        return $held.Substring($first + $script:psBreakWidth, $last - $first - $script:psBreakWidth).TrimEnd($script:psCarriageReturn)
    }
    return $held.Substring($script:psQuoteWidth, $held.Length - $script:psQuotePairWidth)
}

function Get-PsLiteralBody($Node) {
    [string]$body = if ($Node -is [Management.Automation.Language.ExpandableStringExpressionAst]) { Get-PsExpandableText $Node } else { $Node.Value }
    if (Test-PsFormatTemplate $Node) {
        $body = $script:formatTemplateHole.Replace($body, $copyHole)
        $body = $script:formatTemplateBrace.Replace($body, { param($m) $m.Value.Substring($script:psBraceWidth) })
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
    foreach ($inner in $script:singleLineQuotedLiteral.Matches($body)) {
        $value = $inner.Value.Substring($script:psQuoteWidth, $inner.Value.Length - $script:psQuotePairWidth).Replace($copyHole, [string]::Empty)
        if (-not (Test-TsLiteralBodyIsData -body $value)) { continue }
        $line = $Node.Extent.StartLineNumber + $script:psBodyLineOffset + ([regex]::Matches($body.Substring($script:psTextStart, $inner.Index), $script:psLineBreak)).Count
        ConvertTo-PsDataFinding -Line $line -Literal ($script:psQuoteMark + $value + $script:psQuoteMark) -IsNumeric $false -RelPath $RelPath
    }
    foreach ($number in @(Get-FixtureNumberLine -Body $body -QuotedPattern $script:singleLineQuotedLiteral)) {
        ConvertTo-PsDataFinding -Line ($Node.Extent.StartLineNumber + $script:psBodyLineOffset + $number.Offset) -Literal $number.Value -IsNumeric $true -RelPath $RelPath
    }
}

function Get-PsStringFinding($Node, [string]$RelPath, [bool]$Production) {
    if (Test-PsExcusedPosition $Node) { return }
    if ((Test-PsHereString $Node) -and -not $Production) { return Get-PsHereStringFinding -Node $Node -RelPath $RelPath }
    $body = (Get-PsLiteralBody $Node).Replace($copyHole, [string]::Empty)
    if (-not (Test-TsLiteralBodyIsData -body $body)) { return }
    ConvertTo-PsDataFinding -Line $Node.Extent.StartLineNumber -Literal ($script:psQuoteMark + $body + $script:psQuoteMark) -IsNumeric $false -RelPath $RelPath
}

function Get-PsNumberFinding($Node, [string]$RelPath, [bool]$Production) {
    if (Test-PsExcusedPosition $Node) { return }
    $start = $Node.Extent.StartScriptPosition
    $column = $start.ColumnNumber - $script:psColumnBase
    $after = [Math]::Min($start.Line.Length, $column + $Node.Extent.Text.Length)
    $judgement = Get-NumberJudgement -Value $Node.Extent.Text -Before $start.Line.Substring($script:psTextStart, $column) -After $start.Line.Substring($after) -Production $Production
    if ($judgement -ceq $script:numberStructural) { return }
    ConvertTo-PsDataFinding -Line $Node.Extent.StartLineNumber -Literal $Node.Extent.Text -IsNumeric $true -RelPath $RelPath
}

function Test-PsJudgedString($Node) {
    ($Node -is [Management.Automation.Language.StringConstantExpressionAst] -and $Node.StringConstantType -ne [Management.Automation.Language.StringConstantType]::BareWord) -or
    $Node -is [Management.Automation.Language.ExpandableStringExpressionAst]
}

function Test-PsJudgedNumber($Node) {
    $Node -is [Management.Automation.Language.ConstantExpressionAst] -and $Node -isnot [Management.Automation.Language.StringConstantExpressionAst]
}

function Get-PowerShellTestDataFinding([string[]]$Lines, [string]$RelPath, [switch]$Production) {
    $tree = [Management.Automation.Language.Parser]::ParseInput(($Lines -join $script:psLineBreak), [ref]$null, [ref]$null)
    $defined = if ($Production) { Get-PsConstantDefinitionNodeSet -Tree $tree } else { , [Collections.Generic.HashSet[object]]::new() }
    $findings = foreach ($node in @($tree.FindAll({ param($n) (Test-PsJudgedString $n) -or (Test-PsJudgedNumber $n) }, $true))) {
        if ($defined.Contains($node)) { continue }
        if (Test-PsJudgedNumber $node) { Get-PsNumberFinding -Node $node -RelPath $RelPath -Production $Production.IsPresent } else { Get-PsStringFinding -Node $node -RelPath $RelPath -Production $Production.IsPresent }
    }
    foreach ($group in @($findings | Group-Object Line, Category | Sort-Object { $_.Group[$script:firstItemIndex].Line })) {
        $first, $null = $group.Group
        [pscustomobject]@{ Line = $first.Line; Raw = $Lines[$first.Line - $script:firstLineNumber].Trim(); Category = $first.Category; Disposition = $first.Disposition }
    }
}
