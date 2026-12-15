Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:testLogicRule = 12
$script:aaaRule = 18
$script:logicCategoryFormat = '{0}-in-{1}'
$script:ifKind = 'if'
$script:nullCoalesceKind = 'null-coalesce'
$script:matchKind = 'match'
$script:testAtLineFormat = 'test-at-line-{0}'
$script:elseKind = 'else'
$script:switchKind = 'switch'
$script:loopKind = 'loop'
$script:tryCatchKind = 'try-catch'
$script:tryExceptKind = 'try-except'
$script:ternaryKind = 'ternary'
$script:useExpectThrowDisposition = 'use-expect-throw'
$script:generatedTheoryDataFormat = 'generated-theory-data-in-{0}'
$script:aaaMissingFormat = 'aaa-missing-in-{0}'
$script:splitTestDisposition = 'restructure-split-test'
$script:useTheoryDisposition = 'restructure-use-theory'
$script:useAssertThrowsDisposition = 'use-assert-throws'
$script:useEachDisposition = 'restructure-use-each'
$script:useParametrizeDisposition = 'restructure-use-parametrize'
$script:usePytestRaisesDisposition = 'use-pytest-raises'
$script:splitIntoFactsDisposition = 'split-into-facts'
$script:addAaaMarkersDisposition = 'add-aaa-markers'
$script:splitActFromAssertDisposition = 'split-act-from-assert'
$script:removeEmptyArrangeDisposition = 'remove-empty-arrange'
$script:removeDuplicateMarkerDisposition = 'remove-duplicate-marker'
$script:reorderAaaMarkersDisposition = 'reorder-aaa-markers'
$script:pythonTestDefinitionPattern = '^(\s*)(?:async\s+)?def\s+(' + [regex]::Escape($script:pythonTestPrefix) + '\w*)\s*\('
$script:bodyRoleBody = 'body'
$script:bodyRoleExpression = 'expression-test'
$script:bodyRoleStart = 'start'
$script:bodyRoleEnd = 'end'
$script:bodyRoleScope = 'scope'
$script:bodyWalkedRoles = @($script:bodyRoleBody, $script:bodyRoleExpression)
$script:bodyNoLine = 0
$script:bodyAdjacentOffset = 1
$script:bodyNotFound = -1
$script:bodyEmptyCount = 0
$script:bodyFirstGroup = 1
$script:bodySecondGroup = 2
$script:bodyTestAttribute = '^\s*\[\s*(Fact|Theory)\b'
$script:bodyBlockOpenPattern = '\{'
$script:bodyBlockClosePattern = '\}'
$script:bodyCommentLine = '^\s*//'
$script:bodyAttributeLine = '^\s*\['
$script:bodySignatureJoin = ' '
$script:bodySignatureOpenPattern = '\('
$script:bodySignatureClosePattern = '\)'
$script:bodyMethodName = '\b(\w+)\s*\('
$script:bodyArrow = '=>'
$script:bodyStatementEnd = ';'
$script:bodyGeneratorPattern = 'Generated\.\w+\s*\(|Guid\.NewGuid\s*\(|Random\.Shared\.|RandomNumberGenerator\.'
$script:bodyMemberDataPattern = '\[\s*MemberData\s*\(\s*nameof\s*\(\s*(\w+)\s*\)'
$script:bodyDeclarationStart = '^\s*(public|internal|private|protected)[^=;(]*\bstatic\b[^=;(]*\b'
$script:bodyDeclarationEnd = '\b\s*(\(\s*\))?\s*(=>|\{|$)'
$script:bodyWordBoundary = '\b'
$script:bodyStaticField = '\bstatic\s+readonly\s+[^=;]*?\b(\w+)\s*=\s*(.+)$'
$script:bodyCombinedMarker = '^\s*//\s*Act\s*(&|and)\s*Assert\s*$'
$script:bodyMarkerPattern = '^\s*//\s*(?<marker>Arrange|Act|Assert)\s*$'
$script:bodyMarkerGroup = 'marker'
$script:bodyArrangeMarker = 'Arrange'
$script:bodyActMarker = 'Act'
$script:bodyMarkerRank = @{ 'Arrange' = 1; 'Act' = 2; 'Assert' = 3 }
$script:bodySingleMarker = 1
$script:bodyCombinedFormat = 'aaa-combined-in-{0}'
$script:bodyEmptyArrangeFormat = 'aaa-empty-arrange-in-{0}'
$script:bodyDuplicateFormat = 'aaa-duplicate-in-{0}'
$script:bodyOutOfOrderFormat = 'aaa-out-of-order-in-{0}'
$script:bodyTsFunctionBody = '=>|\bfunction\b'
$script:bodyTsCallEnd = '\)\s*;?\s*$'
$script:bodyPySingleQuoted = "[rbfuRBFU]{0,2}'(?:\\.|[^'\\])*'"
$script:bodyPySingleBlank = "''"
$script:bodyPyDoubleQuoted = '[rbfuRBFU]{0,2}"(?:\\.|[^"\\])*"'
$script:bodyPyDoubleBlank = '""'
$script:bodyPyComment = '#.*$'
$script:bodyPyOpeners = '[\[\(\{]'
$script:bodyPyClosers = '[\]\)\}]'
$script:bodyPyDocstringQuotes = '"""|'''''''
$script:bodyQuotePairing = 2
$script:bodyUnpairedQuote = 1
$script:bodyPyCommentMark = '#'
$script:bodyPyIf = '^\s*(if|elif)\b'
$script:bodyPyElse = '^\s*else\s*:'
$script:bodyPyMatch = '^\s*match\s+.+:\s*$'
$script:bodyPyLoop = '^\s*(?:async\s+)?(for|while)\b'
$script:bodyPyTry = '^\s*(try|except|finally)\b[^:]*:'
$script:bodyPyTernary = '\S\s+if\s+\S.*\s+else\s+\S'

function ConvertTo-RuleFinding([int]$Line, [string]$Area, [int]$Rule, [string]$Category, [string]$Disposition, [string]$Raw) {
    [pscustomobject]@{ Line = $Line; Area = $Area; Rule = $Rule; Category = $Category; Disposition = $Disposition; Raw = $Raw }
}

function Get-TestBodyFinding([int[]]$Rules, [string]$Area, [string]$Extension, [string[]]$Lines) {
    if ($Area -ne $script:scanUnitArea) { return }
    $language = (Get-ScanExtensionMap)[$Extension]
    if ($Rules -contains $script:testLogicRule) {
        if ($language -eq $script:scanCSharpLanguage) { Search-TestLogic -area $Area -lines $Lines; Search-GeneratedTheoryData -area $Area -lines $Lines }
        elseif ($language -eq $script:scanTypeScriptLanguage -or $language -eq $script:scanJavaScriptLanguage) { Search-TsTestLogic -area $Area -lines $Lines }
        elseif ($language -eq $script:scanPythonLanguage) { Search-PyTestLogic -lines $Lines }
    }
    if ($Rules -contains $script:aaaRule -and $language -eq $script:scanCSharpLanguage) { Search-TestAaa -area $Area -lines $Lines }
}

function Search-TestLogic($area, $lines) {
    foreach ($walked in @(Read-CSharpTestLine -lines $lines | Where-Object { $_.Role -in $script:bodyWalkedRoles })) {
        Test-LogicLine -lineNum ($walked.Index + $script:firstLineNumber) -area $area -methodName $walked.MethodName -code $walked.Code -Raw $walked.Raw
    }
}

function Get-BraceBalance([string]$Code) {
    ([regex]::Matches($Code, $script:bodyBlockOpenPattern)).Count - ([regex]::Matches($Code, $script:bodyBlockClosePattern)).Count
}

function Read-CSharpTestLine($lines, [switch]$KeepCommentLines) {
    $state = @{ Pending = $false; InTest = $false; BodyEntered = $false; EntryDepth = $script:balancedDepth; Depth = $script:balancedDepth; MethodName = $null; MethodLine = $script:bodyNoLine; MethodRaw = $null; Signature = $null }
    for ($i = $script:firstLineIndex; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        $code = ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $raw)
        if (Test-SkippedTestLine -Raw $raw -code $code -keepCommentLines $KeepCommentLines) { continue }
        if ($code -match $script:bodyTestAttribute) { $state.Pending = $true }
        $net = Get-BraceBalance -Code $code
        if ($state.Pending) {
            $step = Step-TestSignature -state $state -i $i -Raw $raw -code $code
            if ($null -eq $step) { $state.Depth += $net; continue }
            $step
            if ($step.Role -ne $script:bodyRoleStart) { $state.Depth += $net; continue }
        }
        elseif ($state.InTest -and $state.BodyEntered) { ConvertTo-TestLineEvent -Role $script:bodyRoleBody -state $state -Index $i -Raw $raw -Code $code }
        $state.Depth += $net
        Step-TestBodyDepth -state $state -i $i -Raw $raw -code $code
    }
}

function Test-SkippedTestLine([string]$raw, [string]$code, [bool]$keepCommentLines) {
    if (-not [string]::IsNullOrWhiteSpace($code)) { return $false }
    return -not ($keepCommentLines -and $raw -match $script:bodyCommentLine)
}

function ConvertTo-TestLineEvent([string]$Role, $state, [int]$Index, [string]$Raw, [string]$Code) {
    [pscustomobject]@{ Role = $Role; Index = $Index; Raw = $Raw; Code = $Code; MethodName = $state.MethodName; MethodLine = $state.MethodLine
        MethodRaw = $state.MethodRaw; Depth = $state.Depth; EntryDepth = $state.EntryDepth }
}

function Step-TestSignature($state, [int]$i, [string]$raw, [string]$code) {
    if ($code -match $script:bodyAttributeLine) { return }
    if ($null -eq $state.Signature) {
        $state.MethodLine = $i + $script:firstLineNumber
        $state.MethodRaw = $raw
    }
    $state.Signature = ($state.Signature, $code) -join $script:bodySignatureJoin
    $opens = ([regex]::Matches($state.Signature, $script:bodySignatureOpenPattern)).Count
    if ($opens -eq $script:bodyEmptyCount -or $opens -ne ([regex]::Matches($state.Signature, $script:bodySignatureClosePattern)).Count) { return }
    $method = [regex]::Match($state.Signature, $script:bodyMethodName, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($method.Success) { $state.MethodName = $method.Groups[$script:bodyFirstGroup].Value }
    $expressionBodied = $state.Signature -match $script:bodyArrow -and $code.TrimEnd().EndsWith($script:bodyStatementEnd)
    $state.Pending = $false
    $state.Signature = $null
    if ($expressionBodied) { return ConvertTo-TestLineEvent -Role $script:bodyRoleExpression -state $state -Index $i -Raw $raw -Code $code }
    $state.InTest = $true
    $state.BodyEntered = $false
    $state.EntryDepth = $state.Depth
    ConvertTo-TestLineEvent -Role $script:bodyRoleStart -state $state -Index $i -Raw $raw -Code $code
}

function Step-TestBodyDepth($state, [int]$i, [string]$raw, [string]$code) {
    if (-not $state.InTest) { return }
    if (-not $state.BodyEntered) {
        if ($state.Depth -gt $state.EntryDepth) { $state.BodyEntered = $true }
        return
    }
    if ($state.Depth -le $state.EntryDepth) {
        $state.InTest = $false
        return ConvertTo-TestLineEvent -Role $script:bodyRoleEnd -state $state -Index $i -Raw $raw -Code $code
    }
    ConvertTo-TestLineEvent -Role $script:bodyRoleScope -state $state -Index $i -Raw $raw -Code $code
}

function Get-DeclarationLineIndex($lines, [string]$Pattern) {
    for ($j = $script:firstLineIndex; $j -lt $lines.Count; $j++) {
        if ((ConvertTo-CommentStrippedLine -line $lines[$j]) -match $Pattern) { return $j }
    }
    $script:bodyNotFound
}

function Search-GeneratedTheoryData($area, $lines) {
    $generatedFields = @(Get-GeneratedFieldName -lines $lines -generatorPattern $script:bodyGeneratorPattern)
    $sourceNames = [Collections.Generic.HashSet[string]]::new()
    foreach ($m in @($lines | ForEach-Object { [regex]::Matches($_, $script:bodyMemberDataPattern) })) {
        [void]$sourceNames.Add($m.Groups[$script:bodyFirstGroup].Value)
    }

    foreach ($name in $sourceNames) {
        $declPattern = $script:bodyDeclarationStart + [regex]::Escape($name) + $script:bodyDeclarationEnd
        $i = Get-DeclarationLineIndex -lines $lines -Pattern $declPattern
        if ($i -eq $script:bodyNotFound) { continue }
        $bodyText = Get-MemberBodyText -lines $lines -i $i
        $readsGeneratedField = [bool]@($generatedFields | Where-Object { $bodyText -match ($script:bodyWordBoundary + [regex]::Escape($_) + $script:bodyWordBoundary) }).Count
        if ($bodyText -match $script:bodyGeneratorPattern -or $readsGeneratedField) {
            ConvertTo-RuleFinding -Line ($i + $script:firstLineNumber) -Area $area -Rule $script:testLogicRule -Category ($script:generatedTheoryDataFormat -f $name) -Disposition $script:splitIntoFactsDisposition -Raw $lines[$i]
        }
    }
}

function Get-GeneratedFieldName($lines, [string]$generatorPattern) {
    foreach ($line in $lines) {
        $field = [regex]::Match((ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $line)), $script:bodyStaticField)
        if ($field.Success -and $field.Groups[$script:bodySecondGroup].Value -match $generatorPattern) { $field.Groups[$script:bodyFirstGroup].Value }
    }
}

function Get-MemberBodyText($lines, [int]$i) {
    $expressionBodied = (ConvertTo-CommentStrippedLine -line $lines[$i]) -match $script:bodyArrow
    $depth = $script:balancedDepth
    $sawOpen = $false
    $body = [Text.StringBuilder]::new()
    for ($j = $i; $j -lt $lines.Count; $j++) {
        $code = ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $lines[$j])
        [void]$body.AppendLine($code)
        $opens = ([regex]::Matches($code, $script:bodyBlockOpenPattern)).Count
        $depth += $opens - ([regex]::Matches($code, $script:bodyBlockClosePattern)).Count
        $sawOpen = $sawOpen -or [bool]$opens
        $ended = if ($expressionBodied) { $code.TrimEnd().EndsWith($script:bodyStatementEnd) } else { $sawOpen }
        if ($depth -le $script:balancedDepth -and $ended) { break }
    }
    return $body.ToString()
}

function Search-TestAaa($area, $lines) {
    $markers = Get-EmptyAaaMarkerState
    foreach ($walked in @(Read-CSharpTestLine -lines $lines -KeepCommentLines)) {
        $role = $walked.Role
        if ($role -eq $script:bodyRoleExpression) { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category ($script:aaaMissingFormat -f $walked.MethodName) -Disposition $script:addAaaMarkersDisposition -Raw $walked.MethodRaw }
        elseif ($role -eq $script:bodyRoleStart) { $markers = Get-EmptyAaaMarkerState }
        elseif ($role -eq $script:bodyRoleBody) { Step-AaaMarker -markers $markers -walked $walked -area $area }
        elseif ($role -eq $script:bodyRoleEnd) {
            if ($markers.SawCombined) { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category ($script:bodyCombinedFormat -f $walked.MethodName) -Disposition $script:splitActFromAssertDisposition -Raw $walked.MethodRaw }
            elseif (-not $markers.SawAct) { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category ($script:aaaMissingFormat -f $walked.MethodName) -Disposition $script:addAaaMarkersDisposition -Raw $walked.MethodRaw }
            Resolve-ScopeMarker -area $area -methodName $walked.MethodName -methodLine $walked.MethodLine -methodRaw $walked.MethodRaw -scopes $markers.Scopes -keepDepth $walked.EntryDepth
        }
        elseif ($role -eq $script:bodyRoleScope) { Resolve-ScopeMarker -area $area -methodName $walked.MethodName -methodLine $walked.MethodLine -methodRaw $walked.MethodRaw -scopes $markers.Scopes -keepDepth $walked.Depth }
    }
}

function Get-EmptyAaaMarkerState {
    @{ SawAct = $false; SawCombined = $false; PendingArrange = $false; Scopes = @{} }
}

function Step-AaaMarker($markers, $walked, $area) {
    if ($walked.Raw -match $script:bodyCombinedMarker) {
        $markers.SawCombined = $true
        $markers.PendingArrange = $false
        return
    }
    $found = [regex]::Match($walked.Raw, $script:bodyMarkerPattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $found.Success) {
        $markers.PendingArrange = $false
        return
    }
    $marker = $found.Groups[$script:bodyMarkerGroup].Value
    if (-not $markers.Scopes.ContainsKey($walked.Depth)) { $markers.Scopes[$walked.Depth] = [Collections.Generic.List[string]]::new() }
    [void]$markers.Scopes[$walked.Depth].Add($marker)
    if ($marker -eq $script:bodyActMarker) {
        $markers.SawAct = $true
        if ($markers.PendingArrange) { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category ($script:bodyEmptyArrangeFormat -f $walked.MethodName) -Disposition $script:removeEmptyArrangeDisposition -Raw $walked.MethodRaw }
    }
    $markers.PendingArrange = $marker -eq $script:bodyArrangeMarker
}

function Test-RankOutOfOrder([object[]]$Ranks) {
    for ($k = $script:bodyAdjacentOffset; $k -lt $Ranks.Count; $k++) {
        if ($Ranks[$k] -lt $Ranks[$k - $script:bodyAdjacentOffset]) { return $true }
    }
    $false
}

function Resolve-ScopeMarker($area, $methodName, $methodLine, $methodRaw, $scopes, [int]$keepDepth) {
    foreach ($scopeDepth in @($scopes.Keys | Where-Object { $_ -gt $keepDepth })) {
        $order = $scopes[$scopeDepth]
        if ([bool]@($order | Group-Object | Where-Object { $_.Count -gt $script:bodySingleMarker }).Count) {
            ConvertTo-RuleFinding -Line $methodLine -Area $area -Rule $script:aaaRule -Category ($script:bodyDuplicateFormat -f $methodName) -Disposition $script:removeDuplicateMarkerDisposition -Raw $methodRaw
        }

        if (Test-RankOutOfOrder -Ranks @($order | ForEach-Object { $script:bodyMarkerRank[$_] })) {
            ConvertTo-RuleFinding -Line $methodLine -Area $area -Rule $script:aaaRule -Category ($script:bodyOutOfOrderFormat -f $methodName) -Disposition $script:reorderAaaMarkersDisposition -Raw $methodRaw
        }

        $scopes.Remove($scopeDepth)
    }
}

$script:ternaryPattern = '[\w\)\]"'']\s+\?\s+[^:;()]+\s+:\s+'
$script:tryCatchPattern = '\b(try\s*\{|catch\s*(\(|\{))'
$script:ifPattern = '\bif\s*\('
$script:elsePattern = '^\s*\}?\s*else\b'

$script:csharpLogicShapes = @(
    @{ Pattern = $script:ifPattern; Kind = $script:ifKind; Disposition = $script:splitTestDisposition }
    @{ Pattern = $script:elsePattern; Kind = $script:elseKind; Disposition = $script:splitTestDisposition }
    @{ Pattern = '\bswitch\s*[\(\{]'; Kind = $script:switchKind; Disposition = $script:splitTestDisposition }
    @{ Pattern = '\b(for|foreach|while)\s*\('; Kind = $script:loopKind; Disposition = $script:useTheoryDisposition }
    @{ Pattern = $script:tryCatchPattern; Kind = $script:tryCatchKind; Disposition = $script:useAssertThrowsDisposition }
    @{ Pattern = $script:ternaryPattern; Kind = $script:ternaryKind; Disposition = $script:needsTriageDisposition }
)

$script:typeScriptLogicShapes = @(
    @{ Pattern = $script:ifPattern; Kind = $script:ifKind; Disposition = $script:splitTestDisposition }
    @{ Pattern = $script:elsePattern; Kind = $script:elseKind; Disposition = $script:splitTestDisposition }
    @{ Pattern = '\bswitch\s*\('; Kind = $script:switchKind; Disposition = $script:splitTestDisposition }
    @{ Pattern = '\b(for|while)\s*\('; Kind = $script:loopKind; Disposition = $script:useEachDisposition }
    @{ Pattern = $script:tryCatchPattern; Kind = $script:tryCatchKind; Disposition = $script:useExpectThrowDisposition }
    @{ Pattern = '\?\?'; Kind = $script:nullCoalesceKind; Disposition = $script:splitTestDisposition }
    @{ Pattern = $script:ternaryPattern; Kind = $script:ternaryKind; Disposition = $script:needsTriageDisposition }
)

function Get-LogicShapeFinding([object[]]$Shapes, $lineNum, $area, [string]$testName, $code, $raw) {
    foreach ($shape in $Shapes) {
        if ($code -match $shape.Pattern) {
            return ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $shape.Kind, $testName) -Disposition $shape.Disposition -Raw $raw
        }
    }
}

function Test-LogicLine($lineNum, $area, $methodName, $code, $raw) {
    Get-LogicShapeFinding -Shapes $script:csharpLogicShapes -lineNum $lineNum -area $area -testName $methodName -code $code -Raw $raw
}

$script:tsTestCallPattern = '^\s*(?:it|test)(?:\.(?:each|only|skip|todo|concurrent|fails|sequential|failing))*\s*[\(`]'

function Search-TsTestLogic($area, $lines) {
    $state = @{ Pending = $false; InBody = $false; CallDepth = $script:balancedDepth; BodyBase = $script:balancedDepth; Depth = $script:balancedDepth; TestLine = $script:bodyNoLine }
    for ($i = $script:firstLineIndex; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        $code = ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $raw)
        if ([string]::IsNullOrWhiteSpace($code)) { continue }
        $net = Get-BraceBalance -Code $code
        $before = $state.Depth
        $state.Depth += $net
        $lineNum = $i + $script:firstLineNumber
        if (-not $state.InBody) { Step-TsTestCall -state $state -code $code -net $net -before $before -lineNum $lineNum; continue }
        if ($state.Depth -le $state.BodyBase) { $state.InBody = $false; continue }
        Test-TsLogicLine -lineNum $lineNum -area $area -testName ($script:testAtLineFormat -f $state.TestLine) -code $code -Raw $raw
    }
}

function Step-TsTestCall($state, [string]$code, [int]$net, [int]$before, [int]$lineNum) {
    if (-not $state.Pending -and $code -match $script:tsTestCallPattern) {
        $state.Pending = $true
        $state.CallDepth = $before
        $state.TestLine = $lineNum
    }
    if (-not $state.Pending) { return }
    if ($net -gt $script:balancedDepth -and $code -match $script:bodyTsFunctionBody) {
        $state.Pending = $false
        $state.InBody = $true
        $state.BodyBase = $before
    }
    elseif ($state.Depth -eq $state.CallDepth -and $code -match $script:bodyTsCallEnd) {
        $state.Pending = $false
    }
}

function Test-TsLogicLine($lineNum, $area, $testName, $code, $raw) {
    Get-LogicShapeFinding -Shapes $script:typeScriptLogicShapes -lineNum $lineNum -area $area -testName $testName -code $code -Raw $raw
}

function ConvertTo-PyLiteralBlankedLine([string]$line) {
    $out = [regex]::Replace($line, $script:bodyPySingleQuoted, $script:bodyPySingleBlank)
    $out = [regex]::Replace($out, $script:bodyPyDoubleQuoted, $script:bodyPyDoubleBlank)
    return [regex]::Replace($out, $script:bodyPyComment, [string]::Empty, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
}

function Search-PyTestLogic($lines) {
    $testIndent = $script:bodyNotFound
    $testName = $null
    $bracketDepth = $script:balancedDepth
    foreach ($i in @(Get-PyStatementLineIndex -lines $lines)) {
        $raw = $lines[$i]
        $code = ConvertTo-PyLiteralBlankedLine -line $raw
        $statementStart = $bracketDepth -eq $script:balancedDepth
        $bracketDepth += ([regex]::Matches($code, $script:bodyPyOpeners)).Count - ([regex]::Matches($code, $script:bodyPyClosers)).Count
        $bracketDepth = [Math]::Max($script:balancedDepth, $bracketDepth)
        $indent = $raw.Length - $raw.TrimStart().Length
        if ($statementStart -and $testIndent -ne $script:bodyNotFound -and $indent -le $testIndent) { $testIndent = $script:bodyNotFound }
        $definition = [regex]::Match($raw, $script:pythonTestDefinitionPattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($statementStart -and $definition.Success) {
            $testIndent = $definition.Groups[$script:bodyFirstGroup].Length
            $testName = $definition.Groups[$script:bodySecondGroup].Value
            continue
        }
        if ($testIndent -eq $script:bodyNotFound) { continue }
        Test-PyLogicLine -lineNum ($i + $script:firstLineNumber) -testName $testName -code $code -Raw $raw -statementStart $statementStart
    }
}

function Get-PyStatementLineIndex($lines) {
    $inDocstring = $false
    for ($i = $script:firstLineIndex; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        $quotes = ([regex]::Matches($raw, $script:bodyPyDocstringQuotes)).Count
        $odd = $quotes % $script:bodyQuotePairing -eq $script:bodyUnpairedQuote
        if ($inDocstring) { $inDocstring = -not $odd; continue }
        if ($odd) { $inDocstring = $true; continue }
        if ($quotes -eq $script:bodyEmptyCount -and -not [string]::IsNullOrWhiteSpace($raw) -and -not $raw.TrimStart().StartsWith($script:bodyPyCommentMark)) { $i }
    }
}

function Get-PyLogicShape([string]$Code) {
    if ($Code -match $script:bodyPyIf) { return @{ Kind = $script:ifKind; Disposition = $script:splitTestDisposition } }
    if ($Code -match $script:bodyPyElse) { return @{ Kind = $script:elseKind; Disposition = $script:splitTestDisposition } }
    if ($Code -match $script:bodyPyMatch) { return @{ Kind = $script:matchKind; Disposition = $script:splitTestDisposition } }
    if ($Code -match $script:bodyPyLoop) { return @{ Kind = $script:loopKind; Disposition = $script:useParametrizeDisposition } }
    if ($Code -match $script:bodyPyTry) { return @{ Kind = $script:tryExceptKind; Disposition = $script:usePytestRaisesDisposition } }
    $null
}

function Test-PyLogicLine($lineNum, $testName, $code, $raw, $statementStart) {
    $area = $script:scanUnitArea
    $shape = if ($statementStart) { Get-PyLogicShape -Code $code } else { $null }
    if (-not $shape -and $code -match $script:bodyPyTernary) { $shape = @{ Kind = $script:ternaryKind; Disposition = $script:needsTriageDisposition } }
    if ($shape) { ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $shape.Kind, $testName) -Disposition $shape.Disposition -Raw $raw }
}
