. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:constantAliasRule = 31
$script:constantAliasCategory = 'constant-aliases-a-name'
$script:constantAliasDisposition = 'use-the-owner'
$script:constantAliasExtensions = $script:powerShellExtensions + @($script:pythonModuleExtension, $script:csharpSourceExtension, $script:shellExtension, $script:astroExtension) + $script:scriptExtensions
$script:powerShellLiteralNames = @('null', 'true', 'false')
$script:pythonLiteralNames = @('None', 'True', 'False')
$script:typeScriptLiteralNames = @('undefined', 'NaN', 'Infinity')
$script:csharpLiteralNames = @('null', 'true', 'false', 'default')
$script:dottedName = '[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*'
$script:pythonConstantName = '[A-Z_][A-Z0-9_]*'
$script:pythonClassKeyword = 'class'
$script:pythonBlockKeywords = @($script:pythonClassKeyword, 'def', 'async def')
$script:pythonTripleQuotes = @('"""', "'''")
$script:pythonListSeparator = ','
$script:pythonStringLiteral = '"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'''
$script:pythonAssignmentMark = '='
$script:pythonConstantStart = '_'
$script:noBracketChange = 0
$script:pythonBracketCharacters = [char[]](-join ($script:pythonOpeners + $script:pythonClosers))
$script:pythonAssignmentSplit = '(?<![=!<>:+\-*/%&|^@])' + $script:pythonAssignmentMark + '(?!' + $script:pythonAssignmentMark + ')'
$script:pythonAnnotation = '^\s*(?<target>' + $script:pythonConstantName + ')\s*:.*$'
$script:typeScriptConstant = '^(?:export\s+)?const\s+(?<target>[A-Za-z_$][\w$]*)\s*(?::[^=]+)?=\s*(?<value>' + $script:dottedName + ')\s*;?\s*$'
$script:shellConstant = '^\s*(?:readonly|declare\s+-r|typeset\s+-r)\s+(?<target>[A-Za-z_]\w*)=(?<quote>"?)\$\{?(?<value>[A-Za-z_]\w*)\}?\k<quote>\s*$'
$script:csharpModifiers ='(?:(?:public|private|internal|protected|file|new)\s+)*'
$script:csharpConstant = '^\s*' + $script:csharpModifiers + '(?:const|static\s+readonly|readonly\s+static)\s+[\w<>\[\],.?\s]+?\s+(?<target>\w+)\s*=\s*(?<value>' + $script:dottedName + ')\s*;\s*$'

function ConvertTo-ConstantAliasFinding([int]$Line, [string]$Raw) {
    [pscustomobject]@{ Line = $Line; Raw = $Raw.Trim(); Category = $script:constantAliasCategory; Disposition = $script:constantAliasDisposition }
}

function Test-NamedValue([string]$Value, [string[]]$LiteralNames) {
    $Value -match ('^' + $script:dottedName + '$') -and $LiteralNames -cnotcontains $Value
}

function Test-PowerShellScriptVariable($Node) {
    $Node -is [Management.Automation.Language.VariableExpressionAst] -and $Node.VariablePath.IsScript
}

function Test-PowerShellNamedValue($Node) {
    if ($Node -is [Management.Automation.Language.VariableExpressionAst]) {
        return (Test-PowerShellScriptVariable $Node) -and $script:powerShellLiteralNames -notcontains $Node.VariablePath.UnqualifiedPath
    }
    if ($Node -is [Management.Automation.Language.TypeExpressionAst]) { return $true }
    if ($Node -is [Management.Automation.Language.MemberExpressionAst] -and -not ($Node -is [Management.Automation.Language.InvokeMemberExpressionAst])) {
        return $Node.Member -is [Management.Automation.Language.StringConstantExpressionAst] -and (Test-PowerShellNamedValue $Node.Expression)
    }
    $false
}

function Test-PowerShellConstantAlias($Statement) {
    if (-not ($Statement -is [Management.Automation.Language.AssignmentStatementAst]) -or $Statement.Operator -ne [Management.Automation.Language.TokenKind]::Equals) { return $false }
    if (-not (Test-PowerShellScriptVariable $Statement.Left)) { return $false }
    $right = $Statement.Right
    $right -is [Management.Automation.Language.CommandExpressionAst] -and -not $right.Redirections.Count -and (Test-PowerShellNamedValue $right.Expression)
}

function Get-PowerShellConstantAliasFinding([string[]]$Lines) {
    $tree = [Management.Automation.Language.Parser]::ParseInput(($Lines -join "`n"), [ref]$null, [ref]$null)
    $statements = @(if ($tree.EndBlock) { $tree.EndBlock.Statements })
    foreach ($statement in $statements) {
        if (Test-PowerShellConstantAlias $statement) {
            ConvertTo-ConstantAliasFinding -Line $statement.Extent.StartLineNumber -Raw $Lines[$statement.Extent.StartLineNumber - 1]
        }
    }
}

function Get-PythonIndent([string]$Line) {
    $Line.Length - $Line.TrimStart().Length
}

function Get-PythonTripleCount([string]$Line) {
    $count = 0
    foreach ($quote in $script:pythonTripleQuotes) { $count += ([regex]::Matches($Line, [regex]::Escape($quote))).Count }
    $count
}

function Get-PythonBracketChange([string]$Line) {
    if ($Line.IndexOfAny($script:pythonBracketCharacters) -lt 0) { return $script:noBracketChange }
    Get-BracketBalance -Code ([regex]::Replace($Line, $script:pythonStringLiteral, ''))
}

function Test-PythonTripleHeld([string]$Line) {
    foreach ($quote in $script:pythonTripleQuotes) {
        if ($Line.Contains($quote)) { return $true }
    }
    $false
}

function Test-PythonAliasCandidate([string]$Stripped) {
    $Stripped.Contains($script:pythonAssignmentMark) -and ([char]::IsUpper($Stripped[0]) -or $Stripped.StartsWith($script:pythonConstantStart))
}

function Test-InsideNonClassBlock($Blocks) {
    foreach ($block in $Blocks) {
        if ($block.Kind -ne $script:pythonClassKeyword) { return $true }
    }
    $false
}

function Get-PythonTripleIndex([string]$Line, [switch]$Last) {
    $found = @(foreach ($quote in $script:pythonTripleQuotes) {
            $at = if ($Last) { $Line.LastIndexOf($quote, [StringComparison]::Ordinal) } else { $Line.IndexOf($quote, [StringComparison]::Ordinal) }
            if ($at -ge 0) { $at }
        })
    if (-not $found.Count) { return -1 }
    if ($Last) { ($found | Measure-Object -Maximum).Maximum } else { ($found | Measure-Object -Minimum).Minimum }
}

function Get-PythonBlockKind([string]$Stripped) {
    foreach ($keyword in $script:pythonBlockKeywords) {
        if ($Stripped.StartsWith($keyword + ' ', [StringComparison]::Ordinal)) { return $keyword }
    }
    $null
}

function Get-PythonListPart([string]$Text) {
    @($Text -split $script:pythonListSeparator | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Test-PythonTargetList([string]$Text) {
    $names = Get-PythonListPart $Text
    $names.Count -gt 0 -and @($names | Where-Object { $_ -cnotmatch ('^' + $script:pythonConstantName + '$') }).Count -eq 0
}

function Test-PythonValueList([string]$Text) {
    $values = Get-PythonListPart $Text
    $values.Count -gt 0 -and @($values | Where-Object { -not (Test-NamedValue -Value $_ -LiteralNames $script:pythonLiteralNames) }).Count -eq 0
}

function Test-PythonConstantAlias([string]$Stripped) {
    $parts = @([regex]::Split($Stripped, $script:pythonAssignmentSplit))
    if ($parts.Count -lt 2) { return $false }
    $targets = @($parts[0..($parts.Count - 2)])
    $annotated = [regex]::Match($targets[0], $script:pythonAnnotation)
    if ($annotated.Success) { $targets[0] = $annotated.Groups['target'].Value }
    if (@($targets | Where-Object { -not (Test-PythonTargetList $_) }).Count) { return $false }
    $count = (Get-PythonListPart $parts[-1]).Count
    if (@($targets | Where-Object { (Get-PythonListPart $_).Count -ne $count }).Count) { return $false }
    Test-PythonValueList $parts[-1]
}

function Get-PythonConstantAliasFinding([string[]]$Lines) {
    $blocks = [Collections.Generic.List[object]]::new()
    $inString = $false
    $depth = 0
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        $stripped = $raw.Trim()
        $triples = if (Test-PythonTripleHeld $raw) { Get-PythonTripleCount $raw } else { 0 }
        if ($inString) {
            if ($triples % 2) {
                $inString = $false
                $after = $raw.Substring((Get-PythonTripleIndex $raw -Last) + $script:pythonTripleQuotes[0].Length)
                $depth = [Math]::Max(0, $depth + (Get-PythonBracketChange $after))
            }
            continue
        }
        if (-not $stripped) { continue }
        $continued = $depth -gt 0
        $code = if ($triples % 2) { $raw.Substring(0, (Get-PythonTripleIndex $raw)) } else { $raw }
        $depth = [Math]::Max(0, $depth + (Get-PythonBracketChange $code))
        $inString = [bool]($triples % 2)
        if ($continued) { continue }
        $indent = Get-PythonIndent $raw
        while ($blocks.Count -and $blocks[$blocks.Count - 1].Indent -ge $indent) { $blocks.RemoveAt($blocks.Count - 1) }
        if ($inString) { continue }
        $kind = Get-PythonBlockKind $stripped
        if ($kind) {
            $blocks.Add([pscustomobject]@{ Indent = $indent; Kind = $kind })
            continue
        }
        if (Test-InsideNonClassBlock $blocks) { continue }
        if ((Test-PythonAliasCandidate $stripped) -and (Test-PythonConstantAlias $stripped)) { ConvertTo-ConstantAliasFinding -Line ($i + 1) -Raw $raw }
    }
}

function Get-PatternConstantAliasFinding([string[]]$Lines, [string]$Pattern, [string[]]$LiteralNames) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $match = [regex]::Match($Lines[$i], $Pattern)
        if ($match.Success -and (Test-NamedValue -Value $match.Groups['value'].Value -LiteralNames $LiteralNames)) {
            ConvertTo-ConstantAliasFinding -Line ($i + 1) -Raw $Lines[$i]
        }
    }
}

function Get-ConstantAliasFinding([string[]]$Lines, [string]$Extension) {
    if ($script:powerShellExtensions -contains $Extension) { return Get-PowerShellConstantAliasFinding -Lines $Lines }
    if ($Extension -eq $script:pythonModuleExtension) { return Get-PythonConstantAliasFinding -Lines $Lines }
    if ($Extension -eq $script:csharpSourceExtension) { return Get-PatternConstantAliasFinding -Lines $Lines -Pattern $script:csharpConstant -LiteralNames $script:csharpLiteralNames }
    if ($script:scriptExtensions -contains $Extension) { return Get-PatternConstantAliasFinding -Lines $Lines -Pattern $script:typeScriptConstant -LiteralNames $script:typeScriptLiteralNames }
    if ($Extension -eq $script:shellExtension) { return Get-PatternConstantAliasFinding -Lines $Lines -Pattern $script:shellConstant -LiteralNames @() }
}
