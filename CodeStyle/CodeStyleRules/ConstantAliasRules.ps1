Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:constantAliasRule = 31
$script:constantAliasCategory = 'constant-aliases-a-name'
$script:constantAliasDisposition = 'use-the-owner'
$script:constantAliasExtensions = $script:powerShellExtensions + @($script:pythonModuleExtension, $script:csharpSourceExtension, $script:shellExtension, $script:astroExtension) + $script:scriptExtensions
$script:pythonLiteralNames = @('None', 'True', 'False')
$script:typeScriptLiteralNames = @('undefined', 'NaN', 'Infinity')
$script:csharpLiteralNames = @('null', 'true', 'false', 'default')
$script:dottedName = '[A-Za-z_]\w*(?:\.[A-Za-z_]\w*)*'
$script:pythonConstantName = '[A-Z_][A-Z0-9_]*'
$script:pythonBindingName = '[A-Za-z_]\w*'
$script:pythonImportedName = '^(?<name>' + $script:dottedName + ')\s+as\s+(?<alias>' + $script:pythonBindingName + ')$'
$script:pythonImportGroup = 'name'
$script:pythonAliasGroup = 'alias'
$script:pythonFromImport = '^' + $script:pythonFromKeyword + '\s+\S+\s+' + $script:pythonImportKeyword + '\s+(?<names>.*)$'
$script:pythonPlainImport = '^' + $script:pythonImportKeyword + '\s+(?<names>.*)$'
$script:pythonNamesGroup = 'names'
$script:pythonImportBrackets = [char[]]'()'
$script:pythonClassKeyword = 'class'
$script:pythonBlockKeywords = @($script:pythonClassKeyword, 'def', 'async def')
$script:pythonTripleQuotes = @('"""', "'''")
$script:pythonListSeparator = ','
$script:pythonStringLiteral = '"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'''
$script:pythonAssignmentMark = '='
$script:pythonConstantStart = '_'
$script:noBracketChange = 0
$script:aliasNotFound = -1
$script:aliasFirstIndex = 0
$script:aliasLastIndex = -1
$script:aliasValueOffset = 1
$script:aliasLeastParts = 2
$script:aliasLastTargetOffset = 2
$script:aliasTargetGroup = 'target'
$script:aliasValueGroup = 'value'
$script:aliasDelimiterPairing = 2
$script:aliasNoTriples = 0
$script:aliasBlockWordEnd = ' '
$script:aliasWholeFormat = '^{0}$'
$script:aliasLineJoin = "`n"
$script:pythonBracketCharacters = [char[]](-join ($script:pythonOpeners + $script:pythonClosers))
$script:pythonAssignmentSplit = '(?<![=!<>:+\-*/%&|^@])' + $script:pythonAssignmentMark + '(?!' + $script:pythonAssignmentMark + ')'
$script:pythonAnnotationFormat = '^\s*(?<target>{0})\s*:.*$'
$script:typeScriptConstant = '^(?:export\s+)?const\s+(?<target>[A-Za-z_$][\w$]*)\s*(?::[^=]+)?=\s*(?<value>' + $script:dottedName + ')\s*;?\s*$'
$script:shellConstant = '^\s*(?:readonly|declare\s+-r|typeset\s+-r)\s+(?<target>[A-Za-z_]\w*)=(?<quote>"?)\$\{?(?<value>[A-Za-z_]\w*)\}?\k<quote>\s*$'
$script:csharpModifiers ='(?:(?:public|private|internal|protected|file|new)\s+)*'
$script:csharpConstant = '^\s*' + $script:csharpModifiers + '(?:const|static\s+readonly|readonly\s+static)\s+[\w<>\[\],.?\s]+?\s+(?<target>\w+)\s*=\s*(?<value>' + $script:dottedName + ')\s*;\s*$'

function ConvertTo-ConstantAliasFinding([int]$Line, [string]$Raw) {
    [pscustomobject]@{ Line = $Line; Raw = $Raw.Trim(); Category = $script:constantAliasCategory; Disposition = $script:constantAliasDisposition }
}

function Test-NamedValue([string]$Value, [string[]]$LiteralNames) {
    $Value -match ($script:aliasWholeFormat -f $script:dottedName) -and $LiteralNames -cnotcontains $Value
}

function Test-PowerShellScriptVariable($Node) {
    $Node -is [Management.Automation.Language.VariableExpressionAst] -and $Node.VariablePath.IsScript
}

function Test-PowerShellNamedValue($Node) {
    if ($Node -is [Management.Automation.Language.VariableExpressionAst]) {
        return Test-PowerShellScriptVariable $Node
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
    $tree = [Management.Automation.Language.Parser]::ParseInput(($Lines -join $script:aliasLineJoin), [ref]$null, [ref]$null)
    $statements = @(if ($tree.EndBlock) { $tree.EndBlock.Statements })
    foreach ($statement in $statements) {
        if (Test-PowerShellConstantAlias $statement) {
            ConvertTo-ConstantAliasFinding -Line $statement.Extent.StartLineNumber -Raw $Lines[$statement.Extent.StartLineNumber - $script:firstLineNumber]
        }
    }
}

function Get-PythonIndent([string]$Line) {
    $Line.Length - $Line.TrimStart().Length
}

function Get-PythonTripleCount([string]$Line) {
    [Linq.Enumerable]::Sum([int[]]@($script:pythonTripleQuotes | ForEach-Object { ([regex]::Matches($Line, [regex]::Escape($_))).Count }))
}

function Get-PythonBracketChange([string]$Line) {
    if ($Line.IndexOfAny($script:pythonBracketCharacters) -eq $script:aliasNotFound) { return $script:noBracketChange }
    Get-BracketBalance -Code ([regex]::Replace($Line, $script:pythonStringLiteral, [string]::Empty))
}

function Test-PythonTripleHeld([string]$Line) {
    foreach ($quote in $script:pythonTripleQuotes) {
        if ($Line.Contains($quote)) { return $true }
    }
    $false
}

function Test-PythonAliasCandidate([string]$Stripped, [switch]$AtModule) {
    if (-not $Stripped.Contains($script:pythonAssignmentMark)) { return $false }
    $first = $Stripped[$script:aliasFirstIndex]
    if ($AtModule) { return [char]::IsLetter($first) -or $Stripped.StartsWith($script:pythonConstantStart) }
    [char]::IsUpper($first) -or $Stripped.StartsWith($script:pythonConstantStart)
}

function Get-PythonImportedName([string]$Statement) {
    $match = [regex]::Match($Statement, $script:pythonFromImport)
    if (-not $match.Success) { $match = [regex]::Match($Statement, $script:pythonPlainImport) }
    if (-not $match.Success) { return , [string[]]@() }
    Get-PythonListPart $match.Groups[$script:pythonNamesGroup].Value.Trim().Trim($script:pythonImportBrackets)
}

function Test-PythonSameNameImport([string]$Statement) {
    $parts = Get-PythonImportedName $Statement
    foreach ($part in $parts) {
        $named = [regex]::Match($part, $script:pythonImportedName)
        if ($named.Success -and $named.Groups[$script:pythonImportGroup].Value -ceq $named.Groups[$script:pythonAliasGroup].Value) { return $true }
    }
    $false
}

function Get-PythonCode([string]$Line) {
    $at = $Line.IndexOf($script:hashCommentMark)
    if ($at -eq $script:aliasNotFound) { return $Line }
    $Line.Substring($script:aliasFirstIndex, $at)
}

function Test-PythonImportStart([string]$Stripped) {
    $Stripped.StartsWith($script:pythonImportKeyword + $script:aliasBlockWordEnd, [StringComparison]::Ordinal) -or $Stripped.StartsWith($script:pythonFromKeyword + $script:aliasBlockWordEnd, [StringComparison]::Ordinal)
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
            if ($at -ne $script:aliasNotFound) { $at }
        })
    if (-not $found.Count) { return $script:aliasNotFound }
    if ($Last) { ($found | Measure-Object -Maximum).Maximum } else { ($found | Measure-Object -Minimum).Minimum }
}

function Get-PythonBlockKind([string]$Stripped) {
    foreach ($keyword in $script:pythonBlockKeywords) {
        if ($Stripped.StartsWith($keyword + $script:aliasBlockWordEnd, [StringComparison]::Ordinal)) { return $keyword }
    }
    $null
}

function Get-PythonListPart([string]$Text) {
    , [string[]]@($Text -split $script:pythonListSeparator | ForEach-Object { $_.Trim() } | Where-Object { $_ })
}

function Test-PythonTargetList([string]$Text, [string]$NamePattern) {
    $names = Get-PythonListPart $Text
    [bool]$names.Count -and -not @($names | Where-Object { $_ -cnotmatch ($script:aliasWholeFormat -f $NamePattern) }).Count
}

function Test-PythonValueList([string]$Text) {
    $values = Get-PythonListPart $Text
    [bool]$values.Count -and -not @($values | Where-Object { -not (Test-NamedValue -Value $_ -LiteralNames $script:pythonLiteralNames) }).Count
}

function Test-PythonConstantAlias([string]$Stripped, [string]$NamePattern) {
    $parts = @([regex]::Split($Stripped, $script:pythonAssignmentSplit))
    if ($parts.Count -lt $script:aliasLeastParts) { return $false }
    $targets = @($parts[$script:aliasFirstIndex..($parts.Count - $script:aliasLastTargetOffset)])
    $annotated = [regex]::Match($targets[$script:aliasFirstIndex], ($script:pythonAnnotationFormat -f $NamePattern))
    if ($annotated.Success) { $targets[$script:aliasFirstIndex] = $annotated.Groups[$script:aliasTargetGroup].Value }
    if (@($targets | Where-Object { -not (Test-PythonTargetList $_ $NamePattern) }).Count) { return $false }
    $value = $parts[$script:aliasLastIndex]
    $count = (Get-PythonListPart $value).Count
    if (@($targets | Where-Object { (Get-PythonListPart $_).Count -ne $count }).Count) { return $false }
    Test-PythonValueList $value
}

function Get-PythonConstantAliasFinding([string[]]$Lines) {
    $blocks = [Collections.Generic.List[object]]::new()
    $inString = $false
    $depth = $script:balancedDepth
    $tripleWidth = [Linq.Enumerable]::First([string[]]$script:pythonTripleQuotes).Length
    $import = $null
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        $stripped = $raw.Trim()
        $triples = if (Test-PythonTripleHeld $raw) { Get-PythonTripleCount $raw } else { $script:aliasNoTriples }
        $opensString = [bool]($triples % $script:aliasDelimiterPairing)
        if ($inString) {
            if ($opensString) {
                $inString = $false
                $after = $raw.Substring((Get-PythonTripleIndex $raw -Last) + $tripleWidth)
                $depth = [Math]::Max($script:balancedDepth, $depth + (Get-PythonBracketChange $after))
            }
            continue
        }
        if (-not $stripped) { continue }
        $continued = $depth -gt $script:balancedDepth
        $code = if ($opensString) { $raw.Remove((Get-PythonTripleIndex $raw)) } else { $raw }
        $depth = [Math]::Max($script:balancedDepth, $depth + (Get-PythonBracketChange $code))
        $inString = $opensString
        if ($continued) {
            if ($import) { $import.Text += $script:aliasBlockWordEnd + (Get-PythonCode $stripped) }
            if ($import -and $depth -eq $script:balancedDepth) {
                if (Test-PythonSameNameImport $import.Text) { ConvertTo-ConstantAliasFinding -Line $import.Line -Raw $import.Raw }
                $import = $null
            }
            continue
        }
        $indent = Get-PythonIndent $raw
        while ($blocks.Count -and [Linq.Enumerable]::Last($blocks).Indent -ge $indent) { $blocks.RemoveAt($blocks.Count - $script:aliasValueOffset) }
        if ($inString) { continue }
        $kind = Get-PythonBlockKind $stripped
        if ($kind) {
            $blocks.Add([pscustomobject]@{ Indent = $indent; Kind = $kind })
            continue
        }
        if (Test-InsideNonClassBlock $blocks) { continue }
        $line = $i + $script:firstLineNumber
        if (Test-PythonImportStart $stripped) {
            $import = [pscustomobject]@{ Line = $line; Raw = $raw; Text = Get-PythonCode $stripped }
            if ($depth -gt $script:balancedDepth) { continue }
            if (Test-PythonSameNameImport $import.Text) { ConvertTo-ConstantAliasFinding -Line $line -Raw $raw }
            $import = $null
            continue
        }
        $atModule = -not $blocks.Count
        $names = if ($atModule) { $script:pythonBindingName } else { $script:pythonConstantName }
        if ((Test-PythonAliasCandidate $stripped -AtModule:$atModule) -and (Test-PythonConstantAlias $stripped $names)) { ConvertTo-ConstantAliasFinding -Line $line -Raw $raw }
    }
}

function Get-PatternConstantAliasFinding([string[]]$Lines, [string]$Pattern, [string[]]$LiteralNames) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $match = [regex]::Match($Lines[$i], $Pattern)
        if ($match.Success -and (Test-NamedValue -Value $match.Groups[$script:aliasValueGroup].Value -LiteralNames $LiteralNames)) {
            ConvertTo-ConstantAliasFinding -Line ($i + $script:firstLineNumber) -Raw $Lines[$i]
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
