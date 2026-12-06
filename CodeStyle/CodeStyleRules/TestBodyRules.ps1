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
$script:splitIntoItsDisposition = 'split-into-its'
$script:useShouldThrowDisposition = 'use-should-throw'
$script:pesterTestCommand = 'It'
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

function ConvertTo-RuleFinding([int]$Line, [string]$Area, [int]$Rule, [string]$Category, [string]$Disposition, [string]$Raw) {
    [pscustomobject]@{ Line = $Line; Area = $Area; Rule = $Rule; Category = $Category; Disposition = $Disposition; Raw = $Raw }
}

function Get-TestBodyFinding([int[]]$Rules, [string]$Area, [string]$Extension, [string[]]$Lines) {
    if ($Area -ne $script:scanUnitArea) { return }
    $language = (Get-ScanExtensionMap)[$Extension]
    if ($Rules -contains $script:testLogicRule) {
        switch ($language) {
            'CSharp' { Search-TestLogic -area $Area -lines $Lines; Search-GeneratedTheoryData -area $Area -lines $Lines }
            'TypeScript' { Search-TsTestLogic -area $Area -lines $Lines }
            'JavaScript' { Search-TsTestLogic -area $Area -lines $Lines }
            'Python' { Search-PyTestLogic -lines $Lines }
            'PowerShell' { Search-PesterTestLogic -area $Area -lines $Lines }
        }
    }
    if ($Rules -contains $script:aaaRule -and $language -eq 'CSharp') { Search-TestAaa -area $Area -lines $Lines }
}

function Search-TestLogic($area, $lines) {
    foreach ($walked in @(Read-CSharpTestLine -lines $lines | Where-Object { $_.Role -in 'body', 'expression-test' })) {
        Test-LogicLine -lineNum ($walked.Index + 1) -area $area -methodName $walked.MethodName -code $walked.Code -Raw $walked.Raw
    }
}

function Read-CSharpTestLine($lines, [switch]$KeepCommentLines) {
    $state = @{ Pending = $false; InTest = $false; BodyEntered = $false; EntryDepth = 0; Depth = 0; MethodName = $null; MethodLine = 0; MethodRaw = $null; Signature = $null }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        $code = ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $raw)
        if (Test-SkippedTestLine -Raw $raw -code $code -keepCommentLines $KeepCommentLines) { continue }
        if ($code -match '^\s*\[\s*(Fact|Theory)\b') { $state.Pending = $true }
        $net = ([regex]::Matches($code, '\{')).Count - ([regex]::Matches($code, '\}')).Count
        if ($state.Pending) {
            $step = Step-TestSignature -state $state -i $i -Raw $raw -code $code
            if ($step) { $step }
            if ($step.Role -ne 'start') { $state.Depth += $net; continue }
        }
        elseif ($state.InTest -and $state.BodyEntered) { ConvertTo-TestLineEvent -Role 'body' -state $state -Index $i -Raw $raw -Code $code }
        $state.Depth += $net
        Step-TestBodyDepth -state $state -i $i -Raw $raw -code $code
    }
}

function Test-SkippedTestLine([string]$raw, [string]$code, [bool]$keepCommentLines) {
    if ($code.Trim() -ne '') { return $false }
    return -not ($keepCommentLines -and $raw -match '^\s*//')
}

function ConvertTo-TestLineEvent([string]$Role, $state, [int]$Index, [string]$Raw, [string]$Code) {
    [pscustomobject]@{ Role = $Role; Index = $Index; Raw = $Raw; Code = $Code; MethodName = $state.MethodName; MethodLine = $state.MethodLine
        MethodRaw = $state.MethodRaw; Depth = $state.Depth; EntryDepth = $state.EntryDepth }
}

function Step-TestSignature($state, [int]$i, [string]$raw, [string]$code) {
    if ($code -match '^\s*\[') { return }
    if ($null -eq $state.Signature) {
        $state.MethodLine = $i + 1
        $state.MethodRaw = $raw
    }
    $state.Signature = ($state.Signature, $code) -join ' '
    $opens = ([regex]::Matches($state.Signature, '\(')).Count
    if ($opens -eq 0 -or $opens -ne ([regex]::Matches($state.Signature, '\)')).Count) { return }
    if ($state.Signature -match '\b(\w+)\s*\(') { $state.MethodName = $Matches[1] }
    $expressionBodied = $state.Signature -match '=>' -and $code.TrimEnd().EndsWith(';')
    $state.Pending = $false
    $state.Signature = $null
    if ($expressionBodied) { return ConvertTo-TestLineEvent -Role 'expression-test' -state $state -Index $i -Raw $raw -Code $code }
    $state.InTest = $true
    $state.BodyEntered = $false
    $state.EntryDepth = $state.Depth
    ConvertTo-TestLineEvent -Role 'start' -state $state -Index $i -Raw $raw -Code $code
}

function Step-TestBodyDepth($state, [int]$i, [string]$raw, [string]$code) {
    if (-not $state.InTest) { return }
    if (-not $state.BodyEntered) {
        if ($state.Depth -gt $state.EntryDepth) { $state.BodyEntered = $true }
        return
    }
    if ($state.Depth -le $state.EntryDepth) {
        $state.InTest = $false
        return ConvertTo-TestLineEvent -Role 'end' -state $state -Index $i -Raw $raw -Code $code
    }
    ConvertTo-TestLineEvent -Role 'scope' -state $state -Index $i -Raw $raw -Code $code
}

function Search-GeneratedTheoryData($area, $lines) {
    $generatorPattern = 'Generated\.\w+\s*\(|Guid\.NewGuid\s*\(|Random\.Shared\.|RandomNumberGenerator\.'
    $generatedFields = @(Get-GeneratedFieldName -lines $lines -generatorPattern $generatorPattern)
    $sourceNames = [Collections.Generic.HashSet[string]]::new()
    foreach ($m in @($lines | ForEach-Object { [regex]::Matches($_, '\[\s*MemberData\s*\(\s*nameof\s*\(\s*(\w+)\s*\)') })) {
        [void]$sourceNames.Add($m.Groups[1].Value)
    }

    foreach ($name in $sourceNames) {
        $declPattern = '^\s*(public|internal|private|protected)[^=;(]*\bstatic\b[^=;(]*\b' + [regex]::Escape($name) + '\b\s*(\(\s*\))?\s*(=>|\{|$)'
        $i = @(0..($lines.Count - 1) | Where-Object { (ConvertTo-CommentStrippedLine -line $lines[$_]) -match $declPattern } | Select-Object -First 1)
        if (-not $i.Count -or $lines.Count -eq 0) { continue }
        $bodyText = Get-MemberBodyText -lines $lines -i $i[0]
        $readsGeneratedField = @($generatedFields | Where-Object { $bodyText -match ('\b' + [regex]::Escape($_) + '\b') }).Count -gt 0
        if ($bodyText -match $generatorPattern -or $readsGeneratedField) {
            ConvertTo-RuleFinding -Line ($i[0] + 1) -Area $area -Rule $script:testLogicRule -Category ($script:generatedTheoryDataFormat -f $name) -Disposition $script:splitIntoFactsDisposition -Raw $lines[$i[0]]
        }
    }
}

function Get-GeneratedFieldName($lines, [string]$generatorPattern) {
    foreach ($line in $lines) {
        $field = [regex]::Match((ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $line)), '\bstatic\s+readonly\s+[^=;]*?\b(\w+)\s*=\s*(.+)$')
        if ($field.Success -and $field.Groups[2].Value -match $generatorPattern) { $field.Groups[1].Value }
    }
}

function Get-MemberBodyText($lines, [int]$i) {
    $expressionBodied = (ConvertTo-CommentStrippedLine -line $lines[$i]) -match '=>'
    $depth = 0
    $sawOpen = $false
    $body = [Text.StringBuilder]::new()
    for ($j = $i; $j -lt $lines.Count; $j++) {
        $code = ConvertTo-LiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $lines[$j])
        [void]$body.AppendLine($code)
        $opens = ([regex]::Matches($code, '\{')).Count
        $depth += $opens - ([regex]::Matches($code, '\}')).Count
        $sawOpen = $sawOpen -or $opens -gt 0
        $ended = if ($expressionBodied) { $code.TrimEnd().EndsWith(';') } else { $sawOpen }
        if ($depth -le 0 -and $ended) { break }
    }
    return $body.ToString()
}

function Search-TestAaa($area, $lines) {
    $markers = Get-EmptyAaaMarkerState
    foreach ($walked in @(Read-CSharpTestLine -lines $lines -KeepCommentLines)) {
        switch ($walked.Role) {
            'expression-test' { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category ($script:aaaMissingFormat -f $walked.MethodName) -Disposition $script:addAaaMarkersDisposition -Raw $walked.MethodRaw }
            'start' { $markers = Get-EmptyAaaMarkerState }
            'body' { Step-AaaMarker -markers $markers -walked $walked -area $area }
            'end' {
                if ($markers.SawCombined) { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category "aaa-combined-in-$($walked.MethodName)" -Disposition $script:splitActFromAssertDisposition -Raw $walked.MethodRaw }
                elseif (-not $markers.SawAct) { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category ($script:aaaMissingFormat -f $walked.MethodName) -Disposition $script:addAaaMarkersDisposition -Raw $walked.MethodRaw }
                Resolve-ScopeMarker -area $area -methodName $walked.MethodName -methodLine $walked.MethodLine -methodRaw $walked.MethodRaw -scopes $markers.Scopes -keepDepth $walked.EntryDepth
            }
            'scope' { Resolve-ScopeMarker -area $area -methodName $walked.MethodName -methodLine $walked.MethodLine -methodRaw $walked.MethodRaw -scopes $markers.Scopes -keepDepth $walked.Depth }
        }
    }
}

function Get-EmptyAaaMarkerState {
    @{ SawAct = $false; SawCombined = $false; PendingArrange = $false; Scopes = @{} }
}

function Step-AaaMarker($markers, $walked, $area) {
    if ($walked.Raw -match '^\s*//\s*Act\s*(&|and)\s*Assert\s*$') {
        $markers.SawCombined = $true
        $markers.PendingArrange = $false
        return
    }
    if ($walked.Raw -notmatch '^\s*//\s*(?<marker>Arrange|Act|Assert)\s*$') {
        $markers.PendingArrange = $false
        return
    }
    $marker = $Matches['marker']
    if (-not $markers.Scopes.ContainsKey($walked.Depth)) { $markers.Scopes[$walked.Depth] = [Collections.Generic.List[string]]::new() }
    [void]$markers.Scopes[$walked.Depth].Add($marker)
    if ($marker -eq 'Act') {
        $markers.SawAct = $true
        if ($markers.PendingArrange) { ConvertTo-RuleFinding -Line $walked.MethodLine -Area $area -Rule $script:aaaRule -Category "aaa-empty-arrange-in-$($walked.MethodName)" -Disposition $script:removeEmptyArrangeDisposition -Raw $walked.MethodRaw }
    }
    $markers.PendingArrange = $marker -eq 'Arrange'
}

function Resolve-ScopeMarker($area, $methodName, $methodLine, $methodRaw, $scopes, [int]$keepDepth) {
    $markerRank = @{ 'Arrange' = 1; 'Act' = 2; 'Assert' = 3 }
    foreach ($scopeDepth in @($scopes.Keys | Where-Object { $_ -gt $keepDepth })) {
        $order = $scopes[$scopeDepth]
        if (@($order | Group-Object | Where-Object { $_.Count -gt 1 }).Count -gt 0) {
            ConvertTo-RuleFinding -Line $methodLine -Area $area -Rule $script:aaaRule -Category "aaa-duplicate-in-$methodName" -Disposition $script:removeDuplicateMarkerDisposition -Raw $methodRaw
        }

        $ranks = @($order | ForEach-Object { $markerRank[$_] })
        for ($k = 1; $k -lt $ranks.Count; $k++) {
            if ($ranks[$k] -lt $ranks[$k - 1]) {
                ConvertTo-RuleFinding -Line $methodLine -Area $area -Rule $script:aaaRule -Category "aaa-out-of-order-in-$methodName" -Disposition $script:reorderAaaMarkersDisposition -Raw $methodRaw
                break
            }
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

$script:pesterLogicShapes = @(
    @{ Type = [Management.Automation.Language.IfStatementAst]; Kind = $script:ifKind; Disposition = $script:splitTestDisposition }
    @{ Type = [Management.Automation.Language.SwitchStatementAst]; Kind = $script:switchKind; Disposition = $script:splitTestDisposition }
    @{ Type = [Management.Automation.Language.LoopStatementAst]; Kind = $script:loopKind; Disposition = $script:splitIntoItsDisposition }
    @{ Type = [Management.Automation.Language.TryStatementAst]; Kind = $script:tryCatchKind; Disposition = $script:useShouldThrowDisposition }
    @{ Type = [Management.Automation.Language.TernaryExpressionAst]; Kind = $script:ternaryKind; Disposition = $script:needsTriageDisposition }
)
$script:pesterCoalesceOperators = @([Management.Automation.Language.TokenKind]::QuestionQuestion, [Management.Automation.Language.TokenKind]::QuestionQuestionEquals)

function Get-PesterLogicShape([Management.Automation.Language.Ast]$Node) {
    foreach ($shape in $script:pesterLogicShapes) {
        if ($Node -is $shape.Type) { return $shape }
    }
    $operator = if ($Node -is [Management.Automation.Language.BinaryExpressionAst] -or $Node -is [Management.Automation.Language.AssignmentStatementAst]) { $Node.Operator }
    if ($null -ne $operator -and $script:pesterCoalesceOperators -contains $operator) {
        return @{ Kind = $script:nullCoalesceKind; Disposition = $script:splitTestDisposition }
    }
}

function Get-PesterTestBody([Management.Automation.Language.CommandAst]$Test) {
    @($Test.CommandElements | Where-Object { $_ -is [Management.Automation.Language.ScriptBlockExpressionAst] }) | Select-Object -Last 1
}

function Search-PesterTestLogic($area, $lines) {
    $ast = [Management.Automation.Language.Parser]::ParseInput(($lines -join "`n"), [ref]$null, [ref]$null)
    $tests = $ast.FindAll({ param($node) $node -is [Management.Automation.Language.CommandAst] -and $node.GetCommandName() -eq $script:pesterTestCommand }, $true)
    foreach ($test in $tests) {
        $body = Get-PesterTestBody -Test $test
        if (-not $body) { continue }
        $name = $script:testAtLineFormat -f $test.Extent.StartLineNumber
        foreach ($node in $body.FindAll({ param($candidate) $null -ne (Get-PesterLogicShape -Node $candidate) }, $true)) {
            $shape = Get-PesterLogicShape -Node $node
            $line = $node.Extent.StartLineNumber
            ConvertTo-RuleFinding -Line $line -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $shape.Kind, $name) -Disposition $shape.Disposition -Raw $lines[$line - 1]
        }
    }
}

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

$tsTestCallPattern = '^\s*(?:it|test)(?:\.(?:each|only|skip|todo|concurrent|fails|sequential|failing))*\s*[\(`]'

function Search-TsTestLogic($area, $lines) {
    $state = @{ Pending = $false; InBody = $false; CallDepth = 0; BodyBase = 0; Depth = 0; TestLine = 0 }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        $code = ConvertTo-TsLiteralBlankedLine -line (ConvertTo-CommentStrippedLine -line $raw)
        if ($code.Trim() -eq '') { continue }
        $net = ([regex]::Matches($code, '\{')).Count - ([regex]::Matches($code, '\}')).Count
        $before = $state.Depth
        $state.Depth += $net
        if (-not $state.InBody) { Step-TsTestCall -state $state -code $code -net $net -before $before -lineNum ($i + 1); continue }
        if ($state.Depth -le $state.BodyBase) { $state.InBody = $false; continue }
        Test-TsLogicLine -lineNum ($i + 1) -area $area -testName ($script:testAtLineFormat -f $state.TestLine) -code $code -Raw $raw
    }
}

function Step-TsTestCall($state, [string]$code, [int]$net, [int]$before, [int]$lineNum) {
    if (-not $state.Pending -and $code -match $tsTestCallPattern) {
        $state.Pending = $true
        $state.CallDepth = $before
        $state.TestLine = $lineNum
    }
    if (-not $state.Pending) { return }
    if ($net -gt 0 -and $code -match '=>|\bfunction\b') {
        $state.Pending = $false
        $state.InBody = $true
        $state.BodyBase = $before
    }
    elseif ($state.Depth -eq $state.CallDepth -and $code -match '\)\s*;?\s*$') {
        $state.Pending = $false
    }
}

function Test-TsLogicLine($lineNum, $area, $testName, $code, $raw) {
    Get-LogicShapeFinding -Shapes $script:typeScriptLogicShapes -lineNum $lineNum -area $area -testName $testName -code $code -Raw $raw
}

function ConvertTo-PyLiteralBlankedLine([string]$line) {
    $out = [regex]::Replace($line, "[rbfuRBFU]{0,2}'(?:\\.|[^'\\])*'", "''")
    $out = [regex]::Replace($out, '[rbfuRBFU]{0,2}"(?:\\.|[^"\\])*"', '""')
    return ($out -replace '#.*$', '')
}

function Search-PyTestLogic($lines) {
    $testIndent = -1
    $testName = $null
    $bracketDepth = 0
    foreach ($i in @(Get-PyStatementLineIndex -lines $lines)) {
        $raw = $lines[$i]
        $code = ConvertTo-PyLiteralBlankedLine -line $raw
        $statementStart = $bracketDepth -eq 0
        $bracketDepth += ([regex]::Matches($code, '[\[\(\{]')).Count - ([regex]::Matches($code, '[\]\)\}]')).Count
        if ($bracketDepth -lt 0) { $bracketDepth = 0 }
        $indent = $raw.Length - $raw.TrimStart().Length
        if ($statementStart -and $testIndent -ge 0 -and $indent -le $testIndent) { $testIndent = -1 }
        if ($statementStart -and $raw -match $script:pythonTestDefinitionPattern) {
            $testIndent = $Matches[1].Length
            $testName = $Matches[2]
            continue
        }
        if ($testIndent -lt 0) { continue }
        Test-PyLogicLine -lineNum ($i + 1) -testName $testName -code $code -Raw $raw -statementStart $statementStart
    }
}

function Get-PyStatementLineIndex($lines) {
    $inDocstring = $false
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $raw = $lines[$i]
        $quotes = ([regex]::Matches($raw, '"""|''''''')).Count
        if ($inDocstring) { $inDocstring = $quotes % 2 -ne 1; continue }
        if ($quotes % 2 -eq 1) { $inDocstring = $true; continue }
        if ($quotes -eq 0 -and $raw.Trim() -ne '' -and -not $raw.TrimStart().StartsWith('#')) { $i }
    }
}

function Test-PyLogicLine($lineNum, $testName, $code, $raw, $statementStart) {
    $area = $script:scanUnitArea
    if ($statementStart) {
        if ($code -match '^\s*(if|elif)\b') { ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $script:ifKind, $testName) -Disposition $script:splitTestDisposition -Raw $raw; return }
        if ($code -match '^\s*else\s*:') { ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $script:elseKind, $testName) -Disposition $script:splitTestDisposition -Raw $raw; return }
        if ($code -match '^\s*match\s+.+:\s*$') { ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $script:matchKind, $testName) -Disposition $script:splitTestDisposition -Raw $raw; return }
        if ($code -match '^\s*(?:async\s+)?(for|while)\b') { ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $script:loopKind, $testName) -Disposition $script:useParametrizeDisposition -Raw $raw; return }
        if ($code -match '^\s*(try|except|finally)\b[^:]*:') { ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $script:tryExceptKind, $testName) -Disposition $script:usePytestRaisesDisposition -Raw $raw; return }
    }
    if ($code -match '\S\s+if\s+\S.*\s+else\s+\S') { ConvertTo-RuleFinding -Line $lineNum -Area $area -Rule $script:testLogicRule -Category ($script:logicCategoryFormat -f $script:ternaryKind, $testName) -Disposition $script:needsTriageDisposition -Raw $raw }
}
