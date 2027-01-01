Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')
. (Join-Path $PSScriptRoot 'SelectorRules.ps1')
. (Join-Path $PSScriptRoot 'StructuralNumberRules.ps1')
$script:selectionRule = 10
$script:testDataRule = 11
$script:sqlSelect = 'SELECT'
$script:sqlInsertInto = 'INSERT INTO'
$script:sqlUpdate = 'UPDATE'
$script:sqlDeleteFrom = 'DELETE FROM'
$script:sqlFrom = 'FROM'
$script:sqlWith = 'WITH'
$script:sqlCommandLeads = @($script:sqlSelect, $script:sqlInsertInto, $script:sqlUpdate, $script:sqlDeleteFrom, $script:sqlWith)
$script:sqlStatementLeads = @($script:sqlSelect, $script:sqlInsertInto, $script:sqlUpdate, $script:sqlDeleteFrom, $script:sqlFrom, $script:sqlWith)
$script:pageTextTargets = @('body', 'html')
$script:nameofKeyword = 'nameof'
$script:guidGeneratorCall = 'Guid.NewGuid()'
$script:csharpConstantsName = 'Constants'
$script:tsConstantsName = 'constants'
$script:pyConstantsSuffix = '_constants'
$script:syntheticFolder = 'synthetic'
$script:undescriptiveLocalCategory = 'undescriptive-local-{0}'
$script:inlineDataCategory = 'inlinedata-{0}'
$script:magicStringCategory = 'magic-string'
$script:magicNumberCategory = 'magic-number'
$script:httpStatusCategory = 'http-status-code'
$script:httpStatusLowest = 100
$script:httpStatusHighest = 599
$script:copiedProductionCategory = 'copied-production-text'
$script:copyAssertionCategory = 'copy-assertion'
$script:pageTextReadCategory = 'page-text-read'
$script:knownAnswerCategory = 'known-answer-or-wire-constant'
$script:hexVectorCategory = 'hex-vector'
$script:cryptoTestCategory = 'in-crypto-or-digest-test'
$script:emptyStringCategory = 'empty-string-literal'
$script:boundaryCategory = 'boundary-or-sentinel'
$script:odataNameCategory = 'odata-system-name'
$script:prodIdentifierCategory = 'prod-owned-identifier'
$script:perFileGeneratorCategory = 'per-file-generator'
$script:inlineGeneratedCategory = 'inline-generated-value'
$script:rawStringCategory = 'raw-string-block'
$script:verbatimStringCategory = 'verbatim-string-block'
$script:generateDisposition = 'generate'
$script:borrowDisposition = 'borrow-from-production'
$script:assertIdDisposition = 'assert-id-or-url'
$script:keepKatDisposition = 'keep-kat'
$script:keepBoundaryDisposition = 'keep-boundary'
$script:sutConstantDisposition = 'move-to-sut-constant'
$script:moveToGeneratedDisposition = 'move-to-generated'
$script:extractLocalDisposition = 'extract-to-named-local'
$script:renameLocalDisposition = 'rename-local'
$script:tdWhitespaceRun = '\s+'
$script:tdCodeSeparator = ' '
$script:tdAdjacentOffset = 1
$script:tdPairWidth = 2
$script:tdTripleWidth = 3
$script:tdCountStart = 0
$script:tdFirstGroup = 1
$script:tdSecondGroup = 2
$script:tdDelimiterPairing = 2
$script:tdUnpairedRemainder = 1
$script:tdNameGroup = 'name'
$script:tdScanLineBreak = "`n"
$script:tdLineSplit = "`r?`n"
$script:tdNeutralToken = 'N'
$script:tdKeepFirstGroup = '$1N'
$script:tdEscapeCharacter = [char]'\'
$script:tdTemplateDelimiter = [char]'`'
$script:tdInterpolationSigil = [char]'$'
$script:tdNestingOpener = [char]'{'
$script:tdNestingCloser = [char]'}'
$script:tdStringDelimiter = [char]'"'
$script:tdAlternateStringDelimiter = [char]"'"
$script:tdCommentLead = [char]'/'
$script:tdRootPath = '/'
$script:tdSkipNothing = 0
$script:tdSkipFollowing = 1
$script:tdBlockCommentMark = [char]'*'
$script:tdVerbatimSigil = [char]'@'
$script:tdArgumentSeparatorMark = [char]','
$script:tdNoQuote = [char]0
$script:tdBlockCommentClose = '*/'

function ConvertTo-CodeStyleRow($repo, $relPath, $lineNum, $area, $ruleNum, $category, $disposition, $snippet) {
    [pscustomobject]@{
        Repo        = $repo
        Path        = $relPath
        Line        = $lineNum
        Area        = $area
        Rule        = $ruleNum
        Category    = $category
        Disposition = $disposition
        Snippet     = ($snippet.Trim() -replace $script:tdWhitespaceRun, $script:tdCodeSeparator)
    }
}

$script:protocolIdentifiers = @('sub', 'iss', 'aud', 'exp', 'iat', 'jti', 'nbf', 'scope', 'scp', 'azp', 'amr', 'acr', 'Bearer', 'Basic', 'Negotiate',
    'Authorization', 'Content-Type', 'Accept', 'User-Agent', 'WWW-Authenticate')
$script:protocolIdentifierShapes = @('X-[\w-]+')
$script:mediaTypes = @('application/json', 'text/plain', 'text/event-stream', 'application/x-www-form-urlencoded')
$script:oauthParameters = @('client_id', 'client_secret', 'grant_type', 'refresh_token', 'access_token', 'authorization_code', 'code_verifier',
    'openid', 'offline_access', 'given_name', 'family_name')
$script:prodIdentifierPattern = '^(' + ((@($script:protocolIdentifiers) + $script:protocolIdentifierShapes + $script:mediaTypes + $script:oauthParameters) -join '|') + ')$'
$script:configKeySuffixes = @('ConnectionString', 'Endpoint', 'Uri', 'Url', 'Host', 'Port', 'Key', 'Secret')
$script:configKeyPattern = '^[\w.]+(' + ($script:configKeySuffixes -join '|') + ')$'
$script:odataOptionMark = '$'
$script:odataSystemOptions = @('filter', 'orderby', 'top', 'skip', 'count', 'select', 'expand', 'search', 'apply', 'format')
$script:odataOptionPattern = '^' + [regex]::Escape($script:odataOptionMark) + '(' + ($script:odataSystemOptions -join '|') + ')$'
$script:odataAnnotationPrefix = '@odata.'
$script:odataAnnotationPattern = '^' + [regex]::Escape($script:odataAnnotationPrefix) + '\w+$'

$script:knownAnswerFileWords = @('TokenCrypto', 'Fingerprint', 'Crypto', 'Signature', 'Digest')
$script:katFilePattern = '(' + ($script:knownAnswerFileWords -join '|') + ')'
$script:vectorLiteralPattern = '^([0-9a-fA-F]{16,}|[A-Za-z0-9+/]{24,}={0,2})$'

$script:frameworkAttributePattern = '^\s*\[\s*(Trait|Fact|Theory|Collection|CollectionDefinition|MemberData|ClassData|TestCaseOrderer|Obsolete|SuppressMessage|assembly:|(?:Given|When|Then|StepDefinition|StepArgumentTransformation)\s*\()'

$script:tsStructuralLiteralPrefix = '(?:\b(?:import|export)\b[^;]*\bfrom\s*|^\s*\}\s*from\s*|\bimport\s*\(\s*|\brequire\s*\(\s*|' +
    '^\s*declare\s+module\s+|\bhost\s*:\s*\{\s*class\s*:\s*|' +
    '\bconsole\.(?:log|info|warn|error)\s*\(\s*|\bprocess\.(?:stdout|stderr)\.write\s*\(\s*|\bassert\.ok\s*\([^,]*,\s*|' +
    '\b(?:prefixLocator|pickFromPrefix|hasPrefix)\s*\([^,()]*,\s*|' +
    '\b(?:vi|jest)\.(?:mock|doMock|importActual|requireActual|stubGlobal)\s*\(\s*|' +
    '\b(?:test|it|describe|beforeEach|afterEach|beforeAll|afterAll)(?:\.\w+)*\s*\(\s*|' +
    '\b(?:Given|When|Then|Step)\s*\(\s*|' +
    '\b(?:test|it|describe)(?:\.\w+)*\.each\s*\(.*?\)\s*\(\s*|^\s*\]\s*\)\s*\(\s*|' +
    '\b(?:vi|jest)\.spyOn\s*\(.*,\s*|\.setInput\s*\(\s*|\bcreateElement(?:NS)?\s*\(\s*|' +
    '\.tagName\b.*\.(?:toBe|toEqual)\s*\(\s*|\bselector\s*:\s*|' +
    '\b(?:test|it|describe)\.(?:skip|fixme|fail)\s*\([^,()]*(?:\([^()]*\))?[^,()]*,\s*|' +
    '\b\w*ById\s*\(\s*(?:[\w.$]+\s*,\s*)?|\bBy\.css\s*\(\s*|' +
    '\b(?:expectOne|expectNone)\s*\(\s*|' +
    '[\w$)\]]\s*\[\s*|' +
    '\b[A-Z]\w*\s*<[^<>()=;{}]*$|' +
    '\.(?:on|once|off|addEventListener|removeEventListener|waitForEvent|waitForLoadState|press|grantPermissions)\s*\(\s*\[?\s*|' +
    '\bnew\s+(?:Custom|Keyboard|Mouse|Focus|Input)?Event\s*\(\s*|\bwaitUntil\s*:\s*|\.type\(\)\s*[!=]==?\s*|' +
    '\bgetPropertyValue\s*\(\s*|\b\w*[Ss]tyleOf\s*\((?:[^(),]*,\s*)*|' +
    '\bexpect(?:\.soft)?\s*\([^,]*,\s*|' +
    '\b(?:locator|waitForSelector|querySelector(?:All)?|getElementById|getByTestId|closest|matches)\s*(?:<[^<>()]*>)?\s*\(\s*|' +
    '\bObject\.defineProperty\s*\([^,()]*,\s*|' +
    '\b(?:goto|waitForURL|toHaveURL|route|unroute)\s*\(\s*|' +
    '\b(?:toHaveAttribute|getAttribute|setAttribute|hasAttribute|removeAttribute)\s*\(\s*|' +
    '\btypeof\s+[\w.$?\[\]]+\s*[!=]==?\s*|' +
    '\bnew\s+(?:Error|TypeError|RangeError)\s*\(\s*|\bthrow\s+)$'
$script:singleLineQuotedLiteral = [regex]::new("'(?:\\.|[^'\\\r\n])*'|""(?:\\.|[^""\\\r\n])*""")
$script:tsNumericLiteral = [regex]::new('(?<![\w.$\[])-?\d[\d_]*(?:\.\d+)?(?![\w\]])')
$script:tsRegexLiteral = [regex]::new('(?<=(?:^|[(,=:\[!&|?{};]|\breturn)\s*)/(?![/*])(?:\\.|\[(?:\\.|[^\]\\\r\n])*\]|[^/\\\[\r\n])+/[dgimsuyv]*')

$script:tsExpectOpen = '\bexpect(?:\.soft)?\s*\('
$script:tsDepthOpeners = @([char]'(', [char]'[', [char]'{')
$script:tsDepthClosers = @([char]')', [char]']', [char]'}')
$script:tsTemplateFrame = 'T'
$script:tsHoleFrame = 'I'
$script:tsBraceFrame = 'B'
$script:tsTemplateMark = '`'

function Get-TsExpectDepth([string]$code, [int]$depth) {
    $blankedCode = $script:singleLineQuotedLiteral.Replace($code, $script:blankedLiteral)
    $start = $script:firstCharacterIndex
    if ($depth -le $script:balancedDepth) {
        $open = [regex]::Match($blankedCode, $script:tsExpectOpen)
        if (-not $open.Success) { return $depth }
        $start = $open.Index + $open.Length - $script:tdAdjacentOffset
        $depth = $script:balancedDepth
    }
    for ($i = $start; $i -lt $blankedCode.Length; $i++) {
        $character = $blankedCode[$i]
        if ($script:tsDepthOpeners -contains $character) { $depth++ }
        elseif ($script:tsDepthClosers -contains $character) {
            $depth--
            if ($depth -le $script:balancedDepth) { return $script:balancedDepth }
        }
    }
    return $depth
}

function Test-TsInsideTemplate {
    return [bool]$script:TsTemplateStack.Count -and [Linq.Enumerable]::Last([string[]]$script:TsTemplateStack) -eq $script:tsTemplateFrame
}

function Step-TsTemplateStack($stack, [string]$code) {
    $quote = $script:tdNoQuote
    for ($i = $script:firstCharacterIndex; $i -lt $code.Length; $i++) {
        $c = $code[$i]
        if (Test-TsInsideTemplate) { $i += Step-TsTemplateText -stack $stack -code $code -i $i; continue }
        if ($quote -eq $script:tdNoQuote) { $quote = Step-TsCodeCharacter -stack $stack -c $c; continue }
        if ($c -eq $script:tdEscapeCharacter) { $i++ }
        elseif ($c -eq $quote) { $quote = $script:tdNoQuote }
    }
}

function Pop-TsTemplateFrame($stack) {
    $stack.RemoveAt($stack.Count - $script:tdAdjacentOffset)
}

function Step-TsTemplateText($stack, [string]$code, [int]$i) {
    $c = $code[$i]
    $next = $i + $script:tdAdjacentOffset
    if ($c -eq $script:tdEscapeCharacter) { return $script:tdSkipFollowing }
    if ($c -eq $script:tdTemplateDelimiter) { Pop-TsTemplateFrame -stack $stack; return $script:tdSkipNothing }
    if ($c -eq $script:tdInterpolationSigil -and $next -lt $code.Length -and $code[$next] -eq $script:tdNestingOpener) { $stack.Add($script:tsHoleFrame); return $script:tdSkipFollowing }
    return $script:tdSkipNothing
}

function Step-TsCodeCharacter($stack, [char]$c) {
    if ($c -eq $script:tdAlternateStringDelimiter -or $c -eq $script:tdStringDelimiter) { return $c }
    if ($c -eq $script:tdTemplateDelimiter) { $stack.Add($script:tsTemplateFrame) }
    elseif ($c -eq $script:tdNestingOpener -and $stack.Count) { $stack.Add($script:tsBraceFrame) }
    elseif ($c -eq $script:tdNestingCloser -and $stack.Count) { Pop-TsTemplateFrame -stack $stack }
    return $script:tdNoQuote
}

function Get-TsLineCode([string]$raw) {
    $openedInsideTemplate = Test-TsInsideTemplate
    $stepped = if ($openedInsideTemplate) { (ConvertTo-CommentStrippedLine -line ($script:tsTemplateMark + $raw)).Substring($script:tsTemplateMark.Length) } else { ConvertTo-CommentStrippedLine -line $raw }
    $read = if ($openedInsideTemplate) { $script:tsTemplateMark + $stepped } else { $stepped }
    [pscustomobject]@{ Stepped = $stepped; Read = $read }
}

function Get-TsPreviousTrimmed {
    if ($script:TsPreviousCode) { $script:TsPreviousCode.TrimEnd() }
}

function Search-TsTestLiteralLine($repo, $relPath, $lineNum, $area, $raw) {
    if ($script:CurrentFileIsTsConstantsOwner) { return }
    $line = Get-TsLineCode -Raw $raw
    if ([string]::IsNullOrWhiteSpace($line.Stepped)) { return }
    $code = $line.Read
    $previousTrimmed = Get-TsPreviousTrimmed
    if (Test-TsExpectMessageLine -code $code -previousTrimmed $previousTrimmed) { return }
    $wrappedPrefix = if ($script:TsPreviousCode) { $previousTrimmed + ' ' }
    if (Test-TsLineHasDataLiteral -code $code -wrappedPrefix $wrappedPrefix -previousTrimmed $previousTrimmed -relPath $relPath) {
        ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $script:magicStringCategory -disposition $script:generateDisposition -snippet $raw
        return
    }
    $finding = Get-TsNumberFinding -code $code -area $area
    if ($finding) { ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $finding.Category -disposition $finding.Disposition -snippet $raw }
}

function Step-TsLineState([string]$raw) {
    if ($script:CurrentFileIsTsConstantsOwner) { return }
    $line = Get-TsLineCode -Raw $raw
    if ([string]::IsNullOrWhiteSpace($line.Stepped)) { return }
    $isExpectMessage = Test-TsExpectMessageLine -code $line.Read -previousTrimmed (Get-TsPreviousTrimmed)
    Step-TsTemplateStack -stack $script:TsTemplateStack -code $line.Stepped
    $script:TsPreviousCode = $line.Read
    $script:TsPreviousWasExpectMessage = $isExpectMessage
    $script:TsExpectDepth = Get-TsExpectDepth -code $line.Read -Depth $script:TsExpectDepth
}

$script:tsMessageLineStart = "^(?:\+\s*)?['""``]"
$script:tsArgumentSeparator = ','
$script:tsErrorConstruction = '\bnew\s+(?:Error|TypeError|RangeError)\s*\(\s*$'
$script:tsConcatenation = '+'
$script:tsExpectArgumentDepth = 1
$script:tsAlphanumeric = '[A-Za-z0-9]'
$script:tsEscapeSequence = '\\(?:[nrtbfv0\\''"`]|x[0-9a-fA-F]{2}|u[0-9a-fA-F]{4})'
$script:tsIdSelector = '^#[A-Za-z][\w-]*$'
$script:tsIdAttributeSelector = '^\[id[\^$*~|]?=[^\]]*\]$'
$script:tsCustomProperty = '^--[a-z][\w-]*$'
$script:tsTemplateDelimiterPattern = '`'
$script:tsRelativePath = '^\.\.?/'
$script:tsUrlConstruction = '\bnew\s+URL\s*\(\s*$'
$script:tsImportMetaUrl = '^\s*,\s*import\.meta\.url\s*\)'
$script:tsTitleAliasFormat = '\b(?:{0})(?:\.\w+)*\s*\(\s*$'
$script:tsAliasJoin = '|'
$script:tsExpectMessageOption = '(?:\bexpect(?:\.soft)?|\.poll)\s*\(.*\{\s*message\s*:\s*$'
$script:tsMessageKey = '^\s*message\s*:\s*$'
$script:tsExpectOptionsOpen = '(?:\bexpect(?:\.soft)?|\.poll)\s*\(.*\{$'
$script:tsFolderFormat = '[\\/]{0}[\\/]'
$script:tsNameKey = '^\s*name\s*:\s*$'
$script:tsRuleTesterCode = '\bcode\s*:(?:(?!\b\w+\s*:).)*$'
$script:tsEscapedCharacter = '\\(.)'
$script:tsUnescapedCharacter = '$1'
$script:tsRuleTesterOption = '(?:\b(?:name|options|ecmaVersion|sourceType)\s*:.*|\.run\s*\(\s*)$'
$script:tsConstDeclaration = '^\s*const\s+(\w+)\s*=\s*$'
$script:tsScaffoldUseFormat = '(?:\+\s*{0}\b|\b{0}\s*\+)'
$script:tsRegexPlaceholder = '/re/'
$script:tsStatusWord = '(?i)status'
$script:tsRuleTesterNumberOption = '\b(?:ecmaVersion|options)\s*:.*$'

function Test-TsExpectMessageLine([string]$code, [string]$previousTrimmed) {
    if ($code.TrimStart() -notmatch $script:tsMessageLineStart) { return $false }
    $opensMessage = ($script:TsExpectDepth -eq $script:tsExpectArgumentDepth -and $previousTrimmed.EndsWith($script:tsArgumentSeparator)) -or
        $previousTrimmed -match $script:tsErrorConstruction
    $continuesMessage = $script:TsPreviousWasExpectMessage -and
        ($code.TrimStart().StartsWith($script:tsConcatenation) -or $previousTrimmed.EndsWith($script:tsConcatenation))
    return [bool]($opensMessage -or $continuesMessage)
}

function Get-QuotedBody([string]$Quoted) {
    $Quoted.Substring($script:tdAdjacentOffset, $Quoted.Length - $script:tdPairWidth)
}

function Test-TsLineHasDataLiteral([string]$code, [string]$wrappedPrefix, [string]$previousTrimmed, [string]$relPath) {
    foreach ($m in $script:singleLineQuotedLiteral.Matches($code)) {
        $body = Get-QuotedBody -Quoted $m.Value
        if (-not (Test-TsLiteralBodyIsData -body $body)) { continue }
        $before = $code.Remove($m.Index)
        $after = $code.Substring($m.Index + $m.Length)
        if (Test-TsLiteralPositionIsData -body $body -before $before -after $after -wrappedPrefix $wrappedPrefix -previousTrimmed $previousTrimmed -relPath $relPath) { return $true }
    }
    return $false
}

function Test-TsLiteralBodyIsData([string]$body) {
    if ($body -notmatch $script:tsAlphanumeric) { return $false }
    if (($body -replace $script:tsEscapeSequence) -notmatch $script:tsAlphanumeric) { return $false }
    return -not ($body -match $script:tsIdSelector -or $body -match $script:tsIdAttributeSelector -or $body -match $script:tsCustomProperty)
}

function Test-InsideTemplateText([string]$Before) {
    ([regex]::Matches($Before, $script:tsTemplateDelimiterPattern)).Count % $script:tdDelimiterPairing -eq $script:tdUnpairedRemainder
}

function Test-TsLiteralPositionIsData([string]$body, [string]$before, [string]$after, [string]$wrappedPrefix, [string]$previousTrimmed, [string]$relPath) {
    if (Test-InsideTemplateText -Before $before) { return $false }
    if ($before -match $script:tsStructuralLiteralPrefix) { return $false }
    if ([string]::IsNullOrWhiteSpace($before) -and $wrappedPrefix -match $script:tsStructuralLiteralPrefix) { return $false }
    if (Test-TsTitleOrMessagePosition -before $before -previousTrimmed $previousTrimmed -relPath $relPath) { return $false }
    if (Test-TsRuleTesterSourcePosition -before $before) { return Test-TsSourceHasDataLiteral -body $body }
    if (Test-TsRuleTesterPosition -before $before) { return $false }
    if ($body -match $script:tsRelativePath -and $before -match $script:tsUrlConstruction -and
        $after -match $script:tsImportMetaUrl) { return $false }
    return -not (Test-CopyIsPin -extension $script:typeScriptExtension -before $before -after $after)
}

function Test-TsTitleOrMessagePosition([string]$before, [string]$previousTrimmed, [string]$relPath) {
    if ($script:TsTestTitleAliases.Count -and
        $before -match ($script:tsTitleAliasFormat -f (($script:TsTestTitleAliases | ForEach-Object { [regex]::Escape($_) }) -join $script:tsAliasJoin))) { return $true }
    if ($before -match $script:tsExpectMessageOption) { return $true }
    if ($before -match $script:tsMessageKey -and $previousTrimmed -match $script:tsExpectOptionsOpen) { return $true }
    return [bool]($relPath -match ($script:tsFolderFormat -f [regex]::Escape($script:syntheticFolder)) -and $before -match $script:tsNameKey)
}

function Test-TsRuleTesterSourcePosition([string]$before) {
    [bool]($script:TsFileUsesRuleTester -and $before -match $script:tsRuleTesterCode)
}

function Test-TsSourceHasDataLiteral([string]$body) {
    $source = [regex]::Replace($body, $script:tsEscapedCharacter, $script:tsUnescapedCharacter)
    foreach ($inner in $script:singleLineQuotedLiteral.Matches($source)) {
        if (Test-TsLiteralBodyIsData -body (Get-QuotedBody -Quoted $inner.Value)) { return $true }
    }
    return $false
}

function Test-TsRuleTesterPosition([string]$before) {
    if (-not $script:TsFileUsesRuleTester) { return $false }
    if ($before -match $script:tsRuleTesterOption) { return $true }
    $declaration = [regex]::Match($before, $script:tsConstDeclaration, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $declaration.Success) { return $false }
    $scaffoldName = [regex]::Escape($declaration.Groups[$script:tdFirstGroup].Value)
    return [bool]($script:TsFileText -match ($script:tsScaffoldUseFormat -f $scaffoldName))
}

function Get-TsNumberFinding([string]$code, [string]$area) {
    $blanked = $script:singleLineQuotedLiteral.Replace($code, $script:blankedLiteral)
    $blanked = $script:tsRegexLiteral.Replace($blanked, $script:tsRegexPlaceholder)
    foreach ($m in $script:tsNumericLiteral.Matches($blanked)) {
        $before = $blanked.Remove($m.Index)
        if (Test-TsNumberPositionIsAllowed -before $before) { continue }
        $statusCode = $script:httpStatusLowest
        if ([int]::TryParse($m.Value, [ref]$statusCode) -and $statusCode -ge $script:httpStatusLowest -and $statusCode -le $script:httpStatusHighest -and $code -match $script:tsStatusWord) {
            return @{ Category = $script:httpStatusCategory; Disposition = $script:borrowDisposition }
        }
        $judgement = Get-NumberJudgement -Value $m.Value -Before $before -After $blanked.Substring($m.Index + $m.Length) -Production ($area -eq $script:scanProductionArea)
        if ($judgement -ceq $script:numberStructural) { continue }
        if ($judgement -ceq $script:numberGeneratorArgument) { return @{ Category = $script:generatorArgumentCategory; Disposition = $script:roleNamedGeneratorDisposition } }
        return @{ Category = $script:magicNumberCategory; Disposition = $script:generateDisposition }
    }
}

function Test-TsNumberPositionIsAllowed([string]$before) {
    if (Test-InsideTemplateText -Before $before) { return $true }
    if ($before -match $script:tsStructuralLiteralPrefix) { return $true }
    if (Test-CopyIsPin -extension $script:typeScriptExtension -before $before) { return $true }
    return [bool]($script:TsFileUsesRuleTester -and $before -match $script:tsRuleTesterNumberOption)
}

$script:generatedTarget = '(?:\b(?:const|let|var)\s+(?<name>\w+)|(?<![\w.])(?<name>\w+\.\w+))'
$script:generatedLocalPattern = "(?m)$script:generatedTarget\s*=\s*(?:await\s+)?(?:crypto\.)?(?:randomUUID\(\)|randomInt\(|$([regex]::Escape($script:guidGeneratorCall))|Generated\.New\w*\(|Random\.Shared\.Next)"

$script:generatedCallFormat = '(?m){0}\s*(?::\s*[\w<>\[\]|\s]+)?=\s*(?:{1})\s*\('
$script:tdAlternation = '|'

function Get-GeneratedLocalNameSet([string]$text, [Collections.Generic.HashSet[string]]$generatorNames) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($m in [regex]::Matches($text, $script:generatedLocalPattern)) { [void]$names.Add($m.Groups[$script:tdNameGroup].Value) }
    if ($generatorNames.Count) {
        $callee = ($generatorNames | ForEach-Object { [regex]::Escape($_) }) -join $script:tdAlternation
        foreach ($m in [regex]::Matches($text, ($script:generatedCallFormat -f $script:generatedTarget, $callee))) {
            [void]$names.Add($m.Groups[$script:tdNameGroup].Value)
        }
    }
    return , $names
}

$script:RoutedNpmScopeCache = @{}
$script:generatorNpmrcFile = '.npmrc'
$script:generatorRegistryKey = 'registry'
$script:publicNpmRegistry = 'registry.npmjs.org'
$script:generatorEntry = 'testing'

function Get-NearestNpmrc([string]$FullName, [string]$RepoRoot) {
    if ([string]::IsNullOrWhiteSpace($FullName) -or [string]::IsNullOrWhiteSpace($RepoRoot)) { return $null }
    $root = $RepoRoot.TrimEnd('\', '/')
    $dir = Split-Path -Parent $FullName
    while ($dir -and $dir.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
        $candidate = Join-Path $dir $script:generatorNpmrcFile
        if (Test-GateFile -Path $candidate) { return $candidate }
        if ($dir.Length -le $root.Length) { break }
        $dir = Split-Path -Parent $dir
    }
    return $null
}

function Get-RoutedNpmScope([string]$Npmrc) {
    if ([string]::IsNullOrWhiteSpace($Npmrc)) { return @() }
    if ($script:RoutedNpmScopeCache.ContainsKey($Npmrc)) { return $script:RoutedNpmScopeCache[$Npmrc] }
    $scopes = @()
    $npmrc = $Npmrc
    if (Test-GateFile -Path $npmrc) {
        $scopes = @(foreach ($line in Read-GateFileLine -Path $npmrc) {
                $routed = [regex]::Match($line, ($script:npmScopeRegistryFormat -f $script:generatorRegistryKey), [Text.RegularExpressions.RegexOptions]::IgnoreCase)
                if ($routed.Success -and $routed.Groups[$script:tdSecondGroup].Value -notmatch [regex]::Escape($script:publicNpmRegistry)) { $routed.Groups[$script:tdFirstGroup].Value }
            })
    }
    $script:RoutedNpmScopeCache[$Npmrc] = $scopes
    return $scopes
}

$script:npmScopeRegistryFormat = '^\s*(@[\w.-]+):{0}\s*=\s*(\S+)'
$script:tdPathSeparators = '[\\/]'

function Get-RepoRootFromRel([string]$FullName, [string]$Rel) {
    if ([string]::IsNullOrWhiteSpace($FullName) -or [string]::IsNullOrWhiteSpace($Rel) -or $FullName.Length -lt $Rel.Length) { return $null }
    $workspace = $FullName.Remove($FullName.Length - $Rel.Length)
    $repoFolder, $null = $Rel -split $script:tdPathSeparators
    return Join-Path $workspace $repoFolder
}

$script:tsGeneratorImportFormat = "import\s*\{{([^}}]*)\}}\s*from\s*['""](?:{0})/[\w.-]+/{1}['""]"
$script:tsImportSeparator = ','
$script:tsImportAlias = '\s+as\s+'
$script:tsImportName = '^\w+$'

function Get-TsGeneratorImportNameSet([string]$text, [string[]]$Scopes = @()) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    if (-not $Scopes.Count) { return , $names }
    $scopePattern = ($Scopes | ForEach-Object { [regex]::Escape($_) }) -join $script:tdAlternation
    foreach ($m in [regex]::Matches($text, ($script:tsGeneratorImportFormat -f $scopePattern, [regex]::Escape($script:generatorEntry)))) {
        foreach ($part in $m.Groups[$script:tdFirstGroup].Value -split $script:tsImportSeparator) {
            $name = [Linq.Enumerable]::Last([string[]]($part -split $script:tsImportAlias)).Trim()
            if ($name -match $script:tsImportName) { [void]$names.Add($name) }
        }
    }
    return , $names
}

$script:copyTextArgument = '(?i)\.\s*(?:toHaveText|toContainText|ToHaveTextAsync|ToContainTextAsync)\s*\(\s*([A-Za-z_]\w*(?:\.\w+)?)\s*[,)]'
$script:copyTextAssertion = '(?i)\.\s*(toHaveText|toContainText|toHaveTitle|ToHaveTextAsync|ToContainTextAsync|ToHaveTitleAsync)\s*\('
$script:copyTextContentAssertion = '\b(textContent|innerText)\b[^;]*\)\s*\.\s*(toBe|toEqual|toContain|toMatch)\s*\('
$script:copyAssertTextContent = '\bAssert\.(Equal|Contains|StartsWith|EndsWith)\s*\([^;]*\b(TextContentAsync|InnerTextAsync)\s*\('
$script:pageTextTargetAlternation = $script:pageTextTargets -join '|'
$script:pageTextReadCall = '(?i)\b(TextContentAsync|InnerTextAsync|InnerHTMLAsync|textContent|innerText|innerHTML)\s*\(\s*[$@]?["''](' + $script:pageTextTargetAlternation + ')["'']'
$script:pageTextLocatorRead = '(?i)\blocator\s*\(\s*[$@]?["''](' + $script:pageTextTargetAlternation + ')["'']\s*\)\s*\.\s*(textContent|innerText|innerHTML|allInnerTexts|allTextContents|TextContentAsync|InnerTextAsync|InnerHTMLAsync|AllInnerTextsAsync|AllTextContentsAsync)\s*\('
$script:pageContentRead = '\bpage\s*\.\s*(content|ContentAsync)\s*\(\s*\)'

function Search-CopyAssertionLine($repo, $relPath, $lineNum, $area, $raw) {
    $code = ConvertTo-CommentStrippedLine -line $raw
    $argument = [regex]::Match($code, $script:copyTextArgument)
    if ($argument.Success -and $script:GeneratedLocalNames -and $script:GeneratedLocalNames.Contains($argument.Groups[$script:tdFirstGroup].Value)) {
        return
    }
    if ($code -match $script:copyTextAssertion -or
        $code -cmatch $script:copyTextContentAssertion -or
        $code -cmatch $script:copyAssertTextContent) {
        ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:selectionRule -category $script:copyAssertionCategory -disposition $script:assertIdDisposition -snippet $raw
        return
    }
    if ($code -match $script:pageTextReadCall -or
        $code -match $script:pageTextLocatorRead -or
        $code -cmatch $script:pageContentRead) {
        ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:selectionRule -category $script:pageTextReadCategory -disposition $script:assertIdDisposition -snippet $raw
    }
}

function Get-LiteralDisposition([string]$literal, [bool]$isNumeric, [string]$relPath) {
    if ($relPath -match $script:katFilePattern) {
        if (-not $isNumeric -and $literal.Trim($script:tdStringDelimiter) -match $script:vectorLiteralPattern) {
            return @($script:knownAnswerCategory, $script:keepKatDisposition)
        }
        return @($script:cryptoTestCategory, $script:needsTriageDisposition)
    }
    if ($isNumeric) {
        return @($script:magicNumberCategory, $script:generateDisposition)
    }
    $inner = $literal.Trim($script:tdStringDelimiter).Trim()
    if ([string]::IsNullOrWhiteSpace($inner)) { return @($script:emptyStringCategory, $script:needsTriageDisposition) }
    if ($inner -eq $script:tdRootPath) { return @($script:boundaryCategory, $script:keepBoundaryDisposition) }
    if ($inner -cmatch $script:odataOptionPattern -or $inner -cmatch $script:odataAnnotationPattern) {
        return @($script:odataNameCategory, $script:keepBoundaryDisposition)
    }
    if ($inner -match $script:prodIdentifierPattern) { return @($script:prodIdentifierCategory, $script:sutConstantDisposition) }
    if ($inner -match $script:urlSchemePattern -or $inner -cmatch $script:configKeyPattern) {
        return @($script:prodIdentifierCategory, $script:sutConstantDisposition)
    }
    if ($inner -match $script:hexVectorPattern) { return @($script:hexVectorCategory, $script:keepKatDisposition) }
    return @($script:magicStringCategory, $script:generateDisposition)
}

$script:urlSchemePattern = '^(https?://|[A-Za-z]+://)'
$script:hexVectorPattern = '^[0-9a-fA-F]{16,}$'

$script:weakLocalNames = @('guid', 'uuid', 'id', 'ident', 'str', 's', 'n', 'num', 'number', 'value', 'val', 'v', 'x', 'y', 'z', 'i', 'random', 'rnd', 'rand',
    'test', 'temp', 'tmp', 'result', 'res', 'item', 'obj', 'o', 'data', 'd', 'thing', 'foo', 'bar', 'baz', 'dummy', 'stub', 'input', 'output', 'expected', 'actual')
$script:weakLocalNamePattern = '^(' + ($script:weakLocalNames -join '|') + ')\d*$'

$script:localDeclarationPattern = '^\s*(?:(?:private|internal|public|protected|static|readonly)\s+)*(?:(?:var|[A-Za-z_][\w.]*(?:<[^>]*>)?(?:\[\])?\??)\s+)?(\w+)\s*=(?![=>])'

$script:generatorMethodPattern = '^\s*(?:(?:public|internal|private|protected|static)\s+)+[\w<>?\[\],\s]+?\s+\w+\s*\([^)]*\)\s*=>'

$script:generatorCallPattern = [regex]::Escape($script:guidGeneratorCall) + '|Random\.Shared\.Next(?:Double)?\([^)]*\)'

$script:perFileGeneratorHeadPattern = '^\s*(?:(?:private|internal|public|protected|static)\s+)+[\w<>\[\]?,.]+\s+New[A-Z]\w*\s*\('
$script:perFileGeneratorPrimitivePattern = [regex]::Escape($script:guidGeneratorCall) + '|Random\.Shared\.|RandomNumberGenerator\.'
$script:generatedPassThroughPattern = '=>\s*Generated\.New[A-Z]\w*\s*\(\s*\)\s*;\s*$'

function Search-PerFileGenerator($repo, $relPath, $area, $lines) {
    $number = $script:firstLineIndex
    foreach ($line in $lines) {
        $index = $number
        $number++
        if ((ConvertTo-CommentStrippedLine -line $line) -notmatch $script:perFileGeneratorHeadPattern) { continue }
        $body = Get-GeneratorBodyText -lines $lines -i $index
        if ($body -match $script:perFileGeneratorPrimitivePattern -or $body -match $script:generatedPassThroughPattern) {
            ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $number -area $area -ruleNum $script:testDataRule -category $script:perFileGeneratorCategory -disposition $script:moveToGeneratedDisposition -snippet $line
        }
    }
}

$script:tdBlockOpenPattern = '\{'
$script:tdBlockClosePattern = '\}'
$script:tdStatementEnd = ';\s*$'

function Get-GeneratorBodyText($lines, [int]$i) {
    $bodyLines = [Collections.Generic.List[string]]::new()
    $depth = $script:balancedDepth
    $entered = $false
    for ($j = $i; $j -lt $lines.Count; $j++) {
        $code = ConvertTo-CommentStrippedLine -line $lines[$j]
        $bodyLines.Add($code)
        $structural = ConvertTo-LiteralBlankedLine -line $code
        $depth += ([regex]::Matches($structural, $script:tdBlockOpenPattern)).Count - ([regex]::Matches($structural, $script:tdBlockClosePattern)).Count
        $entered = $entered -or $depth -gt $script:balancedDepth
        $ended = if ($entered) { $depth -le $script:balancedDepth } else { $structural -match $script:tdStatementEnd }
        if ($ended) { break }
    }
    return $bodyLines -join $script:tdScanLineBreak
}

$script:attributeArgumentsPattern = '(?m)^\s*\[\s*\w+\s*\(([^)]*)\)\s*\]'
$script:bareIdentifierPattern = '(?<![\w."])([A-Za-z_]\w*)'
$script:csharpSignaturePattern = '(?m)^\s*(?:(?:public|internal|private|protected|static|override|virtual|sealed|async|partial|extern|new)\s+)+[\w<>\[\],.?]+\s+\w+\s*\(([^)]*)\)'
$script:defaultArgumentPattern = '=\s*([A-Za-z_]\w*)'
$script:environmentVariableCallPattern = '(?:Get|Set)EnvironmentVariable\s*\(\s*([A-Za-z_]\w*)\s*[,)]'
$script:environmentSettingCallPattern = 'EnvironmentSetting\.(?:Count|Percent|Text)\s*\('

function Add-GroupValue($Names, $Found) {
    foreach ($match in $Found) { [void]$Names.Add($match.Groups[$script:tdFirstGroup].Value) }
}

function Get-AttributeReferencedNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($attribute in [regex]::Matches($text, $script:attributeArgumentsPattern)) {
        Add-GroupValue -Names $names -Found ([regex]::Matches($attribute.Groups[$script:tdFirstGroup].Value, $script:bareIdentifierPattern))
    }
    return , $names
}

function Get-DefaultParameterNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($match in [regex]::Matches($text, $script:csharpSignaturePattern)) {
        Add-GroupValue -Names $names -Found ([regex]::Matches($match.Groups[$script:tdFirstGroup].Value, $script:defaultArgumentPattern))
    }
    return , $names
}

function Get-ConfigSchemaConstNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($line in ($text -split $script:tdLineSplit)) {
        Add-GroupValue -Names $names -Found ([regex]::Matches($line, $script:environmentVariableCallPattern))
        if ($line -notmatch $script:environmentSettingCallPattern) { continue }
        Add-GroupValue -Names $names -Found ([regex]::Matches($line, $script:bareIdentifierPattern))
    }
    return , $names
}

$script:pinMember = '[A-Z]\w*(?:\.\w+)+'
$script:pinLiteral = '(?:"(?:\\.|[^"\\])*"|-?\d[\d_]*(?:\.\d+)?[dmfLuU]*)'
$script:pinSourceFormat = '^(?:{0}|\[\s*{0}(?:\s*,\s*{0})*\s*,?\s*\])$'
$script:pinMemberSource = $script:pinSourceFormat -f $script:pinMember
$script:pinLiteralSource = $script:pinSourceFormat -f $script:pinLiteral
$script:pinLocalDeclaration = '^(?:var|[\w.<>?\[\]]+)\s+(\w+)\s*=\s*(.+?)\s*;$'
$script:pinAssertEqual = '^Assert\.Equal\s*(?:<[^>]*>)?\s*\(\s*(.+?)\s*,\s*(\w+)\s*\)\s*;$'

function Get-PinnedLiteralLineSet([string[]]$lines) {
    $pinnedLines = [Collections.Generic.HashSet[int]]::new()
    $pinnedLocals = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $literalLocals = [Collections.Generic.Dictionary[string, int[]]]::new([StringComparer]::Ordinal)

    foreach ($statement in @(Read-TestStatement -lines $lines)) {
        if ($statement.TestStart) {
            $pinnedLocals.Clear()
            $literalLocals.Clear()
            continue
        }
        $declaration = [regex]::Match($statement.Text, $script:pinLocalDeclaration, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($declaration.Success) {
            Add-PinLocal -Name $declaration.Groups[$script:tdFirstGroup].Value -source $declaration.Groups[$script:tdSecondGroup].Value -span $statement.Span -pinnedLocals $pinnedLocals -literalLocals $literalLocals -memberSource $script:pinMemberSource -literalSource $script:pinLiteralSource
            continue
        }
        foreach ($n in @(Get-PinnedAssertSpan -statement $statement -pinnedLocals $pinnedLocals -literalLocals $literalLocals -literalSource $script:pinLiteralSource)) { [void]$pinnedLines.Add($n) }
    }

    return , $pinnedLines
}

function Add-PinLocal([string]$name, [string]$source, [int[]]$span, $pinnedLocals, $literalLocals, [string]$memberSource, [string]$literalSource) {
    if ($source -match $memberSource) { [void]$pinnedLocals.Add($name) }
    elseif ($source -match $literalSource) { $literalLocals[$name] = $span }
}

function Get-PinnedAssertSpan($statement, $pinnedLocals, $literalLocals, [string]$literalSource) {
    $assertion = [regex]::Match($statement.Text, $script:pinAssertEqual, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $assertion.Success -or -not $pinnedLocals.Contains($assertion.Groups[$script:tdSecondGroup].Value)) { return @() }
    $expected = $assertion.Groups[$script:tdFirstGroup].Value
    if ($expected -match $literalSource) { return $statement.Span }
    if ($literalLocals.ContainsKey($expected)) { return $literalLocals[$expected] }
    return @()
}

$script:testAttributeStart = '^\[\s*(?:Fact|Theory)\b'
$script:statementTerminator = ';$'
$script:blockBoundaryEnd = '[{}]$'

function Read-TestStatement([string[]]$lines) {
    $statement = [Text.StringBuilder]::new()
    $statementStart = $script:firstLineNumber
    $number = $script:noLinesCounted
    foreach ($line in $lines) {
        $number++
        $code = (ConvertTo-CommentStrippedLine -line $line).Trim()
        if ($code -match $script:testAttributeStart) {
            [void]$statement.Clear()
            [pscustomobject]@{ TestStart = $true; Text = $null; Span = [int[]]@() }
            continue
        }
        if ([string]::IsNullOrWhiteSpace($code)) { continue }
        if (-not $statement.Length) { $statementStart = $number }
        [void]$statement.Append($script:tdCodeSeparator).Append($code)
        if ($code -match $script:statementTerminator) {
            [pscustomobject]@{ TestStart = $false; Text = $statement.ToString().Trim(); Span = [int[]]($statementStart..$number) }
            [void]$statement.Clear()
        }
        elseif ($code -match $script:blockBoundaryEnd) { [void]$statement.Clear() }
    }
}

$script:sqlReceiverPath = '[\w.?]*(?:(?:\[[^\]]*\]|\((?:[^()]|\([^()]*\))*\))[\w.?]*)*(?:[Ss]ql|CommandText)\b'
$script:sqlStatementOpening = '^[$@]{0,2}"\s*(?:' + ($script:sqlStatementLeads -join '|') + ')\s'

$script:urlReceiverPath =
    '[\w.?]*(?:(?:\[[^\]]*\]|\((?:[^()]|\([^()]*\))*\))[\w.?]*)*(?<!\w)(?:[Uu]rl|[Uu]ri|RequestUri)\b(?:\.\w+)*'

$script:playwrightSelectorCall =
    'Locator|QuerySelectorAsync|QuerySelectorAllAsync|WaitForSelectorAsync|' +
    'ClickAsync|DblClickAsync|FillAsync|TypeAsync|PressAsync|CheckAsync|UncheckAsync|' +
    'HoverAsync|FocusAsync|TapAsync|SelectOptionAsync|SetInputFilesAsync|' +
    'IsVisibleAsync|IsHiddenAsync|IsEnabledAsync|IsDisabledAsync|IsCheckedAsync|IsEditableAsync|' +
    'InnerTextAsync|InnerHTMLAsync|TextContentAsync|InputValueAsync|GetAttributeAsync|' +
    'EvalOnSelectorAsync|EvalOnSelectorAllAsync|DispatchEventAsync|ScrollIntoViewIfNeededAsync'

$script:routeLiteral = '[$@]{0,2}"(?:\*\*/|/|~/|\w+://|\{[A-Z]\w*(?:\.[A-Z]\w*)+\}[/?])(?:\\.|[^"\\])*"'
$script:routeArgumentCall =
    'GotoAsync|WaitForURLAsync|RouteAsync|UnrouteAsync|' +
    'GetAsync|GetStringAsync|GetByteArrayAsync|GetStreamAsync|GetFromJsonAsync|' +
    'PostAsync|PostAsJsonAsync|PutAsync|PutAsJsonAsync|PatchAsync|PatchAsJsonAsync|DeleteAsync|DeleteFromJsonAsync'

$script:browserScriptCall = 'EvaluateAsync|EvaluateHandleAsync|AddInitScriptAsync|WaitForFunctionAsync'
$script:browserScriptOpening = '(?:' + $script:browserScriptCall + ')\s*(?:<[^>]*>)?\s*\(\s*'

$script:browserScriptStringOpen = '[$@]*"'
$script:browserScriptLineOpen = '^\s*[$@]*"'
$script:lineEndAnchor = '$'
$script:browserScriptConstOpen = 'const\s+[\w.<>?\[\]]+\s+(\w+)\s*=\s*[$@]*"'
$script:browserScriptNamedArgument = '([A-Za-z_]\w*)\s*[,)]'
$script:previousLineOffset = 2

function Test-BrowserScriptBlock([string[]]$lines, [int]$start) {
    $opening = $lines[$start - $script:tdAdjacentOffset]
    $previous = if ($start -ge $script:previousLineOffset) { $lines[$start - $script:previousLineOffset] }
    if ($opening -match ($script:browserScriptOpening + $script:browserScriptStringOpen)) { return $true }
    if ($opening -match $script:browserScriptLineOpen -and $previous -match ($script:browserScriptOpening + $script:lineEndAnchor)) { return $true }
    if (-not $script:BrowserScriptConstNames) { return $false }
    $constant = [regex]::Match($opening, $script:browserScriptConstOpen, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    return $constant.Success -and $script:BrowserScriptConstNames.Contains($constant.Groups[$script:tdFirstGroup].Value)
}

function Get-BrowserScriptConstNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    Add-GroupValue -Names $names -Found ([regex]::Matches($text, $script:browserScriptOpening + $script:browserScriptNamedArgument))
    return , $names
}

$script:contractLiteral = '[$@]{0,2}"(?:\\.|[^"\\])*"'
$script:contractLiteralOnly = '^{0}(?:\s*\+\s*{0})*$' -f $script:contractLiteral
$script:contractConstDeclaration = '^(?:(?:private|internal|public|protected|static)\s+)*const\s+string\s+(\w+)\s*=\s*(.+?)\s*;$'
$script:sqlNameSuffix = 'Sql$'
$script:sqlLocalDeclaration = '^(?:var|string)\s+(\w+)\s*=\s*(.+?)\s*;$'
$script:assertMessageArgument = '^Assert\.(?:True|False)\s*\(.+,\s*(\w+)\s*(?:\+[^,]*)?\)\s*;$'

function Get-ContractTextLineSet([string[]]$lines) {
    $contractLines = [Collections.Generic.HashSet[int]]::new()
    $messageCandidates = [Collections.Generic.Dictionary[string, int[]]]::new([StringComparer]::Ordinal)

    foreach ($statement in @(Read-TestStatement -lines $lines)) {
        if ($statement.TestStart) {
            $messageCandidates.Clear()
            continue
        }
        $text = $statement.Text
        $constant = [regex]::Match($text, $script:contractConstDeclaration, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($constant.Success) {
            Add-ContractConstant -Name $constant.Groups[$script:tdFirstGroup].Value -Value $constant.Groups[$script:tdSecondGroup].Value -span $statement.Span -contractLines $contractLines -messageCandidates $messageCandidates -literalOnly $script:contractLiteralOnly
            continue
        }
        if (Test-SqlLocalStatement -text $text) {
            foreach ($n in $statement.Span) { [void]$contractLines.Add($n) }
            continue
        }
        foreach ($n in @(Get-MessageConstantSpan -text $text -messageCandidates $messageCandidates)) { [void]$contractLines.Add($n) }
    }

    return , $contractLines
}

function Add-ContractConstant([string]$name, [string]$value, [int[]]$span, $contractLines, $messageCandidates, [string]$literalOnly) {
    if ($value -notmatch $literalOnly) { return }
    if ($name -cmatch $script:sqlNameSuffix -and $value -cmatch $script:sqlStatementOpening) {
        foreach ($n in $span) { [void]$contractLines.Add($n) }
        return
    }
    $messageCandidates[$name] = $span
}

function Test-SqlLocalStatement([string]$text) {
    $local = [regex]::Match($text, $script:sqlLocalDeclaration, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $local.Success) { return $false }
    return [bool]($local.Groups[$script:tdFirstGroup].Value -cmatch $script:sqlNameSuffix -and $local.Groups[$script:tdSecondGroup].Value -cmatch $script:sqlStatementOpening)
}

function Get-MessageConstantSpan([string]$text, $messageCandidates) {
    $assertion = [regex]::Match($text, $script:assertMessageArgument, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $assertion.Success) { return @() }
    $name = $assertion.Groups[$script:tdFirstGroup].Value
    if ($messageCandidates.ContainsKey($name)) { return $messageCandidates[$name] }
    return @()
}

$script:sqlParameterName = '^(?:sql|\w+Sql)$'
$script:sqlParameterUseFormat = '(?:[Ss]ql|CommandText)\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf)\s*\(\s*(?:[$@]{{0,2}}"[^"]*\{{\s*{0}\s*\}}[^"]*"|{0}\b)'

function Get-SqlHelperName([string[]]$lines) {
    $direct = {
        param($parameterName, $body)
        $parameter = [regex]::Escape($parameterName)
        $parameterName -cmatch $script:sqlParameterName -or
            $body -match ($script:sqlParameterUseFormat -f $parameter)
    }
    Select-QualifyingHelper -helpers (Get-SingleStringParameterHelperTable -lines $lines) -direct $direct
}

$script:helperDeclaration = '^\s*(?:(?:private|internal|public|protected|static|async)\s+)+[\w<>?\[\],\s]+?\s+(\w+)\s*\(([^)]*)\)\s*(=>|\{|$)'
$script:stringParameterPattern = '\bstring\??\s+(\w+)'
$script:helperStringParameterCount = 1

function Get-SingleStringParameterHelperTable([string[]]$lines) {
    $helpers = @{}
    $index = $script:firstLineIndex
    foreach ($line in $lines) {
        $current = $index
        $index++
        $code = ConvertTo-CommentStrippedLine -line $line
        $declaration = [regex]::Match($code, $script:helperDeclaration, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if (-not $declaration.Success) { continue }
        $stringParameters = [regex]::Matches($declaration.Groups[$script:tdSecondGroup].Value, $script:stringParameterPattern)
        if ($stringParameters.Count -ne $script:helperStringParameterCount) { continue }
        $only, $null = $stringParameters
        $helpers[$declaration.Groups[$script:tdFirstGroup].Value] = @{ Parameter = $only.Groups[$script:tdFirstGroup].Value; Body = Get-HelperBodyText -lines $lines -i $current -code $code }
    }
    return $helpers
}

$script:parameterListClose = ')'
$script:expressionArrow = '=>'
$script:expressionBodyEnd = ';'
$script:expressionBodyStart = '^\s*=>'

function Get-BraceBalanceOf([string]$Text) {
    ([regex]::Matches($Text, $script:tdBlockOpenPattern)).Count - ([regex]::Matches($Text, $script:tdBlockClosePattern)).Count
}

function Get-HelperBodyText([string[]]$lines, [int]$i, [string]$code) {
    $body = [Text.StringBuilder]::new()
    [void]$body.Append($code.Substring($code.IndexOf($script:parameterListClose) + $script:tdAdjacentOffset))
    $depth = Get-BraceBalanceOf -Text $code
    $isExpression = $code -match $script:expressionArrow
    $j = $i
    while (($isExpression -and $body.ToString() -notmatch $script:expressionBodyEnd) -or (-not $isExpression -and ($depth -gt $script:balancedDepth -or $j -eq $i))) {
        $j++
        if ($j -ge $lines.Count) { break }
        $next = ConvertTo-CommentStrippedLine -line $lines[$j]
        [void]$body.Append($script:tdScanLineBreak).Append($next)
        if ($isExpression) { continue }
        if ($j -eq $i + $script:tdAdjacentOffset -and $code -notmatch $script:tdBlockOpenPattern -and $next -match $script:expressionBodyStart) { $isExpression = $true; continue }
        $depth += Get-BraceBalanceOf -Text $next
    }
    return $body.ToString()
}

$script:forwardCallFormat = '(?<![.\w]){0}\s*\((?:[^()]|\([^()]*\))*\b{1}\b'

function Select-QualifyingHelper($helpers, [scriptblock]$direct) {
    $qualified = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $changed = $true
    while ($changed) {
        $changed = $false
        foreach ($name in @($helpers.Keys | Where-Object { -not $qualified.Contains($_) })) {
            $parameter = [regex]::Escape($helpers[$name].Parameter)
            $body = $helpers[$name].Body
            $forwards = [bool]@($qualified | Where-Object { $body -match ($script:forwardCallFormat -f [regex]::Escape($_), $parameter) }).Count
            if ($forwards -or (& $direct $helpers[$name].Parameter $body)) {
                [void]$qualified.Add($name)
                $changed = $true
            }
        }
    }
    $qualified
}

$script:jsonPropertyCallFormat = '(?:Try)?GetProperty\s*\(\s*{0}\b'

function Get-JsonPropertyHelperName([string[]]$lines) {
    $direct = { param($parameterName, $body) $body -match ($script:jsonPropertyCallFormat -f [regex]::Escape($parameterName)) }
    Select-QualifyingHelper -helpers (Get-SingleStringParameterHelperTable -lines $lines) -direct $direct
}

$script:constantsFilePattern = [regex]::Escape($script:csharpConstantsName + $script:csharpSourceExtension) + '$'
$script:csLineCommentPattern = '//[^\r\n]*'
$script:blockCommentPattern = '/\*[\s\S]*?\*/'
$script:staticClassPattern = '\bstatic\s+(?:partial\s+)?class\b'
$script:memberBodyPattern = '\)\s*(?:=>|\{)'
$script:propertyGetterPattern = '\{\s*get\b'
$script:eventPattern = '\bevent\b'
$script:lineCommentToEndPattern = '(?m)//[^\r\n]*$'
$script:tsExportTypePattern = '(?ms)^\s*export\s+type\b.*?;'
$script:tsImportStatementPattern = '(?m)^\s*import\b[^;]*;'
$script:tsExportConstPattern = '(?m)^\s*export\s+const\s+\w+'
$script:tsNonConstantPatterns = @('=>', '\bfunction\b', '\bclass\b', '\(', '`', '(?m)^\s*(?:export\s+)?(?:let|var)\b')
$script:pyTripleStringPattern = '"""[\s\S]*?"""|''''''[\s\S]*?'''''''
$script:pyHashCommentPattern = '(?m)#[^\r\n]*$'
$script:pyImportLinePattern = '(?m)^(?:from|import)\s[^\r\n]*$'
$script:pyTopLevelLinePattern = '^\S'
$script:pyConstantAssignmentPattern = '^[A-Z_][A-Z0-9_]*\s*(?::[^=]+)?='
$script:pyAllowedTopLevelPattern = '^(?:[A-Z_][A-Z0-9_]*\s*(?::[^=]+)?=|[)\]}])'
$script:pyDefinitionPattern = '\b(?:def|class|lambda)\b'
$script:pyCallPattern = '\w\s*\('
$script:ConstantsFileCache = @{}

function Test-ConstantsOnlyFile([string]$fullPath) {
    if ($script:ConstantsFileCache.ContainsKey($fullPath)) { return $script:ConstantsFileCache[$fullPath] }
    $verdict = $false
    $text = Read-GateFileText -Path $fullPath -ErrorAction SilentlyContinue
    if ($text) {
        $body = [regex]::Replace($text, $script:csLineCommentPattern, [string]::Empty)
        $body = [regex]::Replace($body, $script:blockCommentPattern, [string]::Empty)
        $isStaticClass = $body -match $script:staticClassPattern
        $hasNonConstantMember = $body -match $script:memberBodyPattern -or $body -match $script:propertyGetterPattern -or $body -match $script:eventPattern
        $verdict = $isStaticClass -and -not $hasNonConstantMember
    }
    $script:ConstantsFileCache[$fullPath] = $verdict
    return $verdict
}

$script:tsConstantsFilePattern = '(?i)(?:^|[\\/.-])' + [regex]::Escape($script:tsConstantsName) + '\.(?:tsx?|mts|cts)$'

function Test-TsConstantsOnlyFile([string]$fullPath) {
    if ($script:ConstantsFileCache.ContainsKey($fullPath)) { return $script:ConstantsFileCache[$fullPath] }
    $verdict = $false
    $text = Read-GateFileText -Path $fullPath -ErrorAction SilentlyContinue
    if ($text) {
        $body = [regex]::Replace($text, $script:blockCommentPattern, [string]::Empty)
        $body = [regex]::Replace($body, $script:lineCommentToEndPattern, [string]::Empty)
        $body = $script:singleLineQuotedLiteral.Replace($body, $script:blankedLiteral)
        $body = [regex]::Replace($body, $script:tsExportTypePattern, [string]::Empty)
        $body = [regex]::Replace($body, $script:tsImportStatementPattern, [string]::Empty)
        $hasExportConst = $body -match $script:tsExportConstPattern
        $hasNonConstant = [bool]@($script:tsNonConstantPatterns | Where-Object { $body -match $_ }).Count
        $verdict = $hasExportConst -and -not $hasNonConstant
    }
    $script:ConstantsFileCache[$fullPath] = $verdict
    return $verdict
}

$script:pyConstantsFilePattern = '(?i)(?:^|[\\/])\w*' + [regex]::Escape($script:pyConstantsSuffix) + '\.py$'

function Test-PyConstantsOnlyFile([string]$fullPath) {
    if ($script:ConstantsFileCache.ContainsKey($fullPath)) { return $script:ConstantsFileCache[$fullPath] }
    $verdict = $false
    $text = Read-GateFileText -Path $fullPath -ErrorAction SilentlyContinue
    if ($text) {
        $body = [regex]::Replace($text, $script:pyTripleStringPattern, $script:blankedLiteral)
        $body = $script:singleLineQuotedLiteral.Replace($body, $script:blankedLiteral)
        $body = [regex]::Replace($body, $script:pyHashCommentPattern, [string]::Empty)
        $body = [regex]::Replace($body, $script:pyImportLinePattern, [string]::Empty)
        $topLevel = @($body -split $script:tdLineSplit | Where-Object { $_ -match $script:pyTopLevelLinePattern })
        $hasAssignment = [bool]@($topLevel | Where-Object { $_ -cmatch $script:pyConstantAssignmentPattern }).Count
        $strayTopLevel = [bool]@($topLevel | Where-Object { $_ -cnotmatch $script:pyAllowedTopLevelPattern }).Count
        $hasNonConstant = $body -match $script:pyDefinitionPattern -or $body -match $script:pyCallPattern
        $verdict = $hasAssignment -and -not $strayTopLevel -and -not $hasNonConstant
    }
    $script:ConstantsFileCache[$fullPath] = $verdict
    return $verdict
}

function Test-OwnerConstantsFile([string]$Path, [string]$relPath) {
    $extension = [IO.Path]::GetExtension($path)
    if ($extension -eq $script:csharpSourceExtension) { return $relPath -match $script:constantsFilePattern -and (Test-ConstantsOnlyFile -fullPath $path) }
    if ($extension -in $script:typeScriptExtensions) { return $relPath -match $script:tsConstantsFilePattern -and (Test-TsConstantsOnlyFile -fullPath $path) }
    if ($extension -eq $script:pythonModuleExtension) { return $relPath -match $script:pyConstantsFilePattern -and (Test-PyConstantsOnlyFile -fullPath $path) }
    return $false
}

$script:generatorHeadsRhsPattern = '^(?:' + [regex]::Escape($script:guidGeneratorCall) + '|Random\.Shared\.Next(?:Double)?\([^)]*\))(?:\s*\.\w+\([^)]*\))*(?:\s*[-+*/%]\s*[\w.]+)*\s*[;,]?\s*$'
$script:interpolatedStringPattern = '\$@?"(?:[^"\\]|\\.)*"'
$script:boundGeneratorLimit = 1

function Search-GeneratedValueLine($repo, $relPath, $lineNum, $area, $raw) {
    if ($script:RawStringInside -and $script:RawStringInside.Contains($lineNum)) { return }

    $code = ConvertTo-CommentStrippedLine -line $raw
    if ([string]::IsNullOrWhiteSpace($code)) { return }

    $generators = [regex]::Matches($code, $script:generatorCallPattern)
    if (-not $generators.Count) { return }
    if ($code -match $script:generatorMethodPattern) { return }

    $declaration = [regex]::Match($code, $script:localDeclarationPattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    $findings = if ($declaration.Success) {
        @(Get-BoundGeneratorFinding -Name $declaration.Groups[$script:tdFirstGroup].Value -rhs $code.Substring($declaration.Length) -generatorCount $generators.Count)
    }
    else { @(@{ Category = $script:inlineGeneratedCategory; Disposition = $script:extractLocalDisposition }) }
    foreach ($finding in $findings) { ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $finding.Category -disposition $finding.Disposition -snippet $raw }
}

function Get-BoundGeneratorFinding([string]$name, [string]$rhs, [int]$generatorCount) {
    $headsRhs = $rhs.TrimStart() -match $script:generatorHeadsRhsPattern
    $inInterpolation = [bool]@([regex]::Matches($rhs, $script:interpolatedStringPattern) | Where-Object { $_.Value -match $script:generatorCallPattern }).Count
    if (-not ($headsRhs -or $inInterpolation)) { return @{ Category = $script:inlineGeneratedCategory; Disposition = $script:extractLocalDisposition } }
    if ($name -match $script:weakLocalNamePattern) { @{ Category = ($script:undescriptiveLocalCategory -f $name); Disposition = $script:renameLocalDisposition } }
    if ($generatorCount -gt $script:boundGeneratorLimit -and -not $inInterpolation) { @{ Category = $script:inlineGeneratedCategory; Disposition = $script:extractLocalDisposition } }
}

function Test-VerbatimStringClose([string]$text, [int]$from) {
    for ($i = $from; $i -lt $text.Length; $i++) {
        if ($text[$i] -ne $script:tdStringDelimiter) { continue }
        $next = $i + $script:tdAdjacentOffset
        if ($next -lt $text.Length -and $text[$next] -eq $script:tdStringDelimiter) { $i++; continue }
        return $true
    }
    return $false
}

$script:verbatimOpenPattern = '\$?@"|@\$"'

function Get-VerbatimOpenMatch([string]$text) {
    foreach ($match in [regex]::Matches($text, $script:verbatimOpenPattern)) {
        $quotes = $script:tdCountStart
        for ($i = $script:firstCharacterIndex; $i -lt $match.Index; $i++) {
            if ($text[$i] -eq $script:tdEscapeCharacter) { $i++; continue }
            if ($text[$i] -eq $script:tdStringDelimiter) { $quotes++ }
        }

        if ($quotes % $script:tdDelimiterPairing -ne $script:tdUnpairedRemainder) { return $match }
    }

    return $null
}

$script:rawFencePattern = '"{3,}'

function Get-RawStringMap($lines) {
    $map = @{
        Inside = [Collections.Generic.HashSet[int]]::new()
        Starts = [Collections.Generic.List[int]]::new()
        VerbatimStarts = [Collections.Generic.List[int]]::new()
        InRaw = $false
        InVerbatim = $false
    }
    $number = $script:noLinesCounted
    foreach ($line in $lines) {
        $number++
        if ($map.InVerbatim) {
            [void]$map.Inside.Add($number)
            $map.InVerbatim = -not (Test-VerbatimStringClose -text $line -from $script:firstCharacterIndex)
            continue
        }
        $fences = ([regex]::Matches($line, $script:rawFencePattern)).Count
        if (-not $fences -and -not $map.InRaw) { Step-VerbatimOpening -map $map -line $line -lineNumber $number; continue }
        Step-RawFence -map $map -fences $fences -lineNumber $number
    }
    return @{ Inside = $map.Inside; Starts = $map.Starts; VerbatimStarts = $map.VerbatimStarts }
}

function Step-VerbatimOpening($map, [string]$line, [int]$lineNumber) {
    $open = Get-VerbatimOpenMatch -text $line
    if ($null -eq $open -or (Test-VerbatimStringClose -text $line -from ($open.Index + $open.Length))) { return }
    $map.InVerbatim = $true
    [void]$map.VerbatimStarts.Add($lineNumber)
    [void]$map.Inside.Add($lineNumber)
}

function Step-RawFence($map, [int]$fences, [int]$lineNumber) {
    $opensOrCloses = $fences % $script:tdDelimiterPairing -eq $script:tdUnpairedRemainder
    if ($map.InRaw) {
        [void]$map.Inside.Add($lineNumber)
        $map.InRaw = -not $opensOrCloses
        return
    }
    if ($fences) { [void]$map.Starts.Add($lineNumber) }
    if ($opensOrCloses) {
        $map.InRaw = $true
        [void]$map.Inside.Add($lineNumber)
    }
}

$script:assertConditionCall = 'Assert\.(?:True|False|SkipUnless|SkipWhen)\s*\('
$script:assertArgumentOpener = [char]'('
$script:assertArgumentCloser = [char]')'
$script:callArgumentDepth = 1

function Test-InAssertMessageArgument([string]$statementPrefix) {
    if ([string]::IsNullOrEmpty($statementPrefix)) { return $false }
    $last = [regex]::Match($statementPrefix, $script:assertConditionCall, [Text.RegularExpressions.RegexOptions]::RightToLeft)
    if (-not $last.Success) { return $false }
    $depth = $script:callArgumentDepth
    $commas = $script:tdCountStart
    for ($i = $last.Index + $last.Length; $i -lt $statementPrefix.Length; $i++) {
        $ch = $statementPrefix[$i]
        if ($ch -eq $script:assertArgumentOpener) { $depth++ }
        elseif ($ch -eq $script:assertArgumentCloser) {
            $depth--
            if ($depth -le $script:balancedDepth) { return $false }
        }
        elseif ($ch -eq $script:tdArgumentSeparatorMark -and $depth -eq $script:callArgumentDepth) { $commas++ }
    }
    return [bool]$commas
}

$script:attributeOpenPattern = '\['
$script:attributeClosePattern = '\]'

function Test-InsideFrameworkAttribute([string]$statementPrefix) {
    $prefixLines = @($statementPrefix -split $script:tdScanLineBreak)
    for ($k = $prefixLines.Count - $script:tdAdjacentOffset; $k -ge $script:firstLineIndex; $k--) {
        if ($prefixLines[$k] -match $script:frameworkAttributePattern) {
            $opened = $prefixLines[$k..($prefixLines.Count - $script:tdAdjacentOffset)] -join $script:tdScanLineBreak
            return ([regex]::Matches($opened, $script:attributeOpenPattern).Count -gt [regex]::Matches($opened, $script:attributeClosePattern).Count)
        }
    }
    return $false
}

$script:TsGeneratorNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$script:GeneratedLocalNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$script:CurrentFileIsConstantsOnly = $false
$script:RawStringInside = $null
$script:TsPreviousCode = $null
$script:TsFileUsesRuleTester = $false
$script:TsFileText = $null
$script:TsTestTitleAliases = @()
$script:TsExpectDepth = 0
$script:TsPreviousWasExpectMessage = $false
$script:TsTemplateStack = [Collections.Generic.List[string]]::new()
$script:CurrentFileIsTsConstantsOwner = $false
$script:AttributeReferencedNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$script:DefaultParameterNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$script:BrowserScriptConstNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$script:ConfigSchemaConstNames = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
$script:PinnedLiteralLines = $null
$script:ContractTextLines = $null
$script:SqlHelperNames = $null
$script:JsonPropertyHelperNames = $null

function Initialize-TestDataFileState([string]$FullName,[string]$Extension, [string]$Rel, [string]$Area, [string]$Text,
                                      [string[]]$Lines, [bool]$SweepsTestData) {
    $script:TsGeneratorNames = Get-TsGeneratorImportNameSet -text $Text -Scopes @(Get-RoutedNpmScope -Npmrc (Get-NearestNpmrc -FullName $FullName -RepoRoot (Get-RepoRootFromRel -FullName $FullName -Rel $Rel)))
    $script:GeneratedLocalNames = Get-GeneratedLocalNameSet -text $Text -generatorNames $script:TsGeneratorNames
    Initialize-TsFileState -FullName $FullName -Extension $Extension -Rel $Rel -Text $Text
    $isCSharp = $Extension -eq $script:csharpSourceExtension
    $script:CurrentFileIsConstantsOnly = $isCSharp -and $Rel -match $script:constantsFilePattern -and (Test-ConstantsOnlyFile -fullPath $FullName)
    Initialize-CSharpNameState -Text $Text -Lines $Lines -isCSharp $isCSharp -sweeps ($isCSharp -and $SweepsTestData)
    $script:RawStringInside = $null
    if (-not $isCSharp) { return $null }
    $rawMap = Get-RawStringMap -lines $Lines
    $script:RawStringInside = $rawMap.Inside
    return $rawMap
}

$script:ruleTesterConstruction = '\bnew\s+RuleTester\s*\('
$script:testTitleAliasImport = '\btest\s+as\s+([A-Za-z_$][\w$]*)'

function Initialize-TsFileState([string]$FullName, [string]$Extension, [string]$Rel, [string]$Text) {
    $script:TsPreviousCode = $null
    $script:TsFileUsesRuleTester = $Text -match $script:ruleTesterConstruction
    $script:TsFileText = $Text
    $script:TsTestTitleAliases = @([regex]::Matches($Text, $script:testTitleAliasImport) | ForEach-Object { $_.Groups[$script:tdFirstGroup].Value })
    $script:TsExpectDepth = $script:balancedDepth
    $script:TsPreviousWasExpectMessage = $false
    $script:TsTemplateStack = [Collections.Generic.List[string]]::new()
    $script:CurrentFileIsTsConstantsOwner = ($script:scriptExtensions -contains $Extension) -and
        $Rel -match $script:tsConstantsFilePattern -and (Test-TsConstantsOnlyFile -fullPath $FullName)
}

function Initialize-CSharpNameState([string]$Text, [string[]]$Lines, [bool]$isCSharp, [bool]$sweeps) {
    $empty = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $script:AttributeReferencedNames = $empty
    $script:DefaultParameterNames = $empty
    if ($isCSharp) {
        $script:AttributeReferencedNames = Get-AttributeReferencedNameSet -text $Text
        $script:DefaultParameterNames = Get-DefaultParameterNameSet -text $Text
    }
    $script:BrowserScriptConstNames = $empty
    $script:ConfigSchemaConstNames = $empty
    $script:PinnedLiteralLines = $null
    $script:ContractTextLines = $null
    $script:SqlHelperNames = $null
    $script:JsonPropertyHelperNames = $null
    if (-not $sweeps) { return }
    $script:BrowserScriptConstNames = Get-BrowserScriptConstNameSet -text $Text
    $script:ConfigSchemaConstNames = Get-ConfigSchemaConstNameSet -text $Text
    $script:PinnedLiteralLines = Get-PinnedLiteralLineSet -lines $Lines
    $script:ContractTextLines = Get-ContractTextLineSet -lines $Lines
    $script:SqlHelperNames = @(Get-SqlHelperName -lines $Lines)
    $script:JsonPropertyHelperNames = @(Get-JsonPropertyHelperName -lines $Lines)
}

$script:attributeLineStart = '^\s*\['
$script:nameofCallPattern = [regex]::Escape($script:nameofKeyword) + '\s*\([^)]*\)'

function Search-TestLiteralLine($repo, $relPath, $lineNum, $area, $raw, [string]$statementPrefix, [string]$continuation) {
    if ((Test-ExemptLiteralLine -relPath $relPath -lineNum $lineNum) -or (Test-CompelledConstLine -Raw $raw -statementPrefix $statementPrefix)) { return }
    $code = ConvertTo-CommentStrippedLine -line $raw
    if ([string]::IsNullOrWhiteSpace($code)) { return }
    $code = Get-SweepableCode -code $code -statementPrefix $statementPrefix -continuation $continuation
    if ($null -eq $code) { return }
    $isAttribute = $code -match $script:attributeLineStart
    $withoutNameof = [regex]::Replace($code, $script:nameofCallPattern, $script:tdNeutralToken)
    $withoutNameof = ConvertTo-LabelBlankedLine -withoutNameof $withoutNameof -statementPrefix $statementPrefix -continuation $continuation
    $withoutNameof = ConvertTo-HelperArgumentBlankedLine -withoutNameof $withoutNameof
    $withoutNameof = ConvertTo-WrappedLabelBlankedLine -withoutNameof $withoutNameof -statementPrefix $statementPrefix
    $withoutNameof = ConvertTo-ContractArgumentBlankedLine -withoutNameof $withoutNameof -statementPrefix $statementPrefix
    $findings = @(Get-TestStringLiteralFinding -withoutNameof $withoutNameof -isAttribute $isAttribute -relPath $relPath) + @(Get-TestNumberLiteralFinding -withoutNameof $withoutNameof -isAttribute $isAttribute -relPath $relPath -area $area)
    foreach ($finding in $findings) { ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $finding.Category -disposition $finding.Disposition -snippet $raw }
}

function Test-ExemptLiteralLine($relPath, $lineNum) {
    if ($script:RawStringInside -and $script:RawStringInside.Contains($lineNum)) { return $true }
    if ($script:PinnedLiteralLines -and $script:PinnedLiteralLines.Contains($lineNum)) { return $true }
    if ($script:ContractTextLines -and $script:ContractTextLines.Contains($lineNum)) { return $true }
    return [bool]($relPath -match $script:constantsFilePattern -and $script:CurrentFileIsConstantsOnly)
}

$script:compelledConstDeclaration = '(?:(?:private|internal|public|protected|static|readonly)\s+)*const\s+[\w.<>?\[\]]+\s+(\w+)\s*='
$script:compelledConstLineStart = '^\s*' + $script:compelledConstDeclaration
$script:compelledConstPrefixEnd = $script:compelledConstDeclaration + '\s*$'

function Test-CompelledConstLine($raw, $statementPrefix) {
    $declaration = [regex]::Match($raw, $script:compelledConstLineStart, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if ($declaration.Success) {
        $name = $declaration.Groups[$script:tdFirstGroup].Value
        foreach ($names in @($script:AttributeReferencedNames, $script:DefaultParameterNames, $script:ConfigSchemaConstNames, $script:BrowserScriptConstNames)) {
            if ($names -and $names.Contains($name)) { return $true }
        }
    }
    if (-not ($script:BrowserScriptConstNames -and $script:BrowserScriptConstNames.Count)) { return $false }
    $prefixDeclaration = [regex]::Match($statementPrefix, $script:compelledConstPrefixEnd, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    return [bool]($prefixDeclaration.Success -and $script:BrowserScriptConstNames.Contains($prefixDeclaration.Groups[$script:tdFirstGroup].Value))
}

$script:rawStringSpanPattern = '"{3,}.*?"{3,}'
$script:rawStringPlaceholder = 'R'
$script:namespaceLinePattern = '^\s*namespace\b'
$script:usingDeclarationPattern = '^\s*using\s+(?:var\b|[\w.<>\[\],?]+\s+\w+\s*=)'
$script:usingDirectivePattern = '^\s*(?:global\s+)?using\b'
$script:assertEqualOpenAtEnd = 'Assert\.Equal\s*(?:<[^>]*>)?\s*\(\s*$'
$script:collectionArgumentLine = '^\s*\[.*\]\s*,\s*$'
$script:memberClosingArgument = '^\s*[A-Z]\w*(?:\.\w+)+\s*\)\s*;'

function Get-SweepableCode([string]$code, [string]$statementPrefix, [string]$continuation) {
    $code = [regex]::Replace($code, $script:rawStringSpanPattern, $script:rawStringPlaceholder)
    if ($code -match $script:namespaceLinePattern) { return }
    $isUsingDeclaration = $code -match $script:usingDeclarationPattern
    if ($code -match $script:usingDirectivePattern -and -not $isUsingDeclaration) { return }
    if ($code -match $script:frameworkAttributePattern) { return }
    if (Test-InsideFrameworkAttribute -statementPrefix $statementPrefix) { return }

    if ($statementPrefix -match $script:assertEqualOpenAtEnd -and
        $code -match $script:collectionArgumentLine -and
        $continuation -match $script:memberClosingArgument) {
        return
    }
    return $code
}

$script:plainQuotedLiteral = '"(?:\\.|[^"\\])*"'
$script:leadingContractLiteral = '^(\s*)' + $script:contractLiteral
$script:labelBlankPatterns = @(
    '(new\s+\w*Exception\s*\(\s*)\$@?"(?:[^"{}\\]|\\.|\{(?:[^{}"]|"(?:\\.|[^"\\])*")*\})*"',
    ('(new\s+\w*Exception\s*\(\s*)' + $script:contractLiteral),
    ('(Columns\.Add\s*\(\s*)' + $script:plainQuotedLiteral),
    ('(Assert\.(?:True|False|SkipUnless|SkipWhen)\s*\(.*,\s*)' + $script:contractLiteral + '(?=\s*\)\s*;?\s*$)'),
    ('(Headers\.(?:Add|TryAddWithoutValidation|Remove|Contains)\s*\(\s*)' + $script:contractLiteral),
    '(Parameters\s*\[\s*)"@[^"]*"',
    ('(Assert\.(?:Matches|DoesNotMatch)\s*\(\s*)' + $script:contractLiteral),
    '(Parameters\.Contains\s*\(\s*)"@[^"]*"',
    ('(Assert\.(?:Contains|DoesNotContain|StartsWith|EndsWith|Equal)\s*\()' + $script:contractLiteral + '(?=\s*,\s*' + $script:sqlReceiverPath + ')'),
    ('(' + $script:sqlReceiverPath + '\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf|LastIndexOf|Split)\s*\(\s*)' + $script:contractLiteral))
$script:assertTextCallOpenAtEnd = 'Assert\.(?:Contains|DoesNotContain|StartsWith|EndsWith|Equal)\s*\(\s*$'
$script:wrappedSqlArgument = $script:leadingContractLiteral + '(?=\s*,\s*' + $script:sqlReceiverPath + ')'
$script:wrappedArgumentAtEnd = $script:leadingContractLiteral + '\s*,\s*$'
$script:sqlReceiverContinuation = '^\s*' + $script:sqlReceiverPath + '\s*[,)]'
$script:sqlReceiverAtEnd = '(?:[Ss]ql|CommandText)\s*$'
$script:wrappedSqlMethodArgument = '^(\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf|LastIndexOf|Split)\s*\(\s*)' + $script:contractLiteral

function ConvertTo-PatternBlankedText([string]$Text, [string[]]$Patterns, [string]$Replacement) {
    foreach ($pattern in $Patterns) { $Text = [regex]::Replace($Text, $pattern, $Replacement) }
    return $Text
}

function ConvertTo-LabelBlankedLine {
    param([string]$withoutNameof, [string]$statementPrefix, [string]$continuation)
    $withoutNameof = ConvertTo-PatternBlankedText -Text $withoutNameof -Patterns $script:labelBlankPatterns -Replacement $script:tdKeepFirstGroup
    if ($statementPrefix -match $script:assertTextCallOpenAtEnd) {
        if ($withoutNameof -match $script:wrappedSqlArgument -or
            ($withoutNameof -match $script:wrappedArgumentAtEnd -and $continuation -match $script:sqlReceiverContinuation)) {
            $withoutNameof = [regex]::Replace($withoutNameof, $script:leadingContractLiteral, $script:tdKeepFirstGroup)
        }
    }
    if ($statementPrefix -match $script:sqlReceiverAtEnd) {
        $withoutNameof = [regex]::Replace($withoutNameof, $script:wrappedSqlMethodArgument, $script:tdKeepFirstGroup)
    }
    return $withoutNameof
}

$script:helperCallOpenFormat = '((?<![.\w]){0}\s*\((?:[^()"]|\([^()]*\))*?)'

function ConvertTo-HelperArgumentBlankedLine {
    param([string]$withoutNameof)
    foreach ($helper in @(@($script:SqlHelperNames) + @($script:JsonPropertyHelperNames) | Where-Object { $_ })) {
        $withoutNameof = [regex]::Replace($withoutNameof, ($script:helperCallOpenFormat -f [regex]::Escape($helper)) + $script:contractLiteral, $script:tdKeepFirstGroup)
    }
    return $withoutNameof
}

$script:wrappedLabelBlankPatterns = @(
    '(ToString\s*\(\s*)"[^"]*"',
    ('(Assert\.Equal\s*\()' + $script:plainQuotedLiteral + '(?=\s*,\s*[A-Z]\w*(?:\.\w+)+\s*\))'),
    ('(\w*Exception\s+\w+\s*\([^)]*\)\s*=>\s*new\s*\(\s*)' + $script:contractLiteral),
    ('(\w*Exception\s*\([^)]*\)\s*:\s*base\s*\(\s*)' + $script:contractLiteral))
$script:leadingConditionMessage = $script:leadingContractLiteral + '(?=\s*\)\s*;?\s*$)'
$script:leadingMessagePiece = '^(\s*(?:\+\s*)?)' + $script:contractLiteral + '(?=\s*(?:\+\s*)?\)?\s*;?\s*$)'
$script:exceptionOpenAtEnd = 'new\s+\w*Exception\s*\(\s*$'

function ConvertTo-WrappedLabelBlankedLine {
    param([string]$withoutNameof, [string]$statementPrefix)
    $withoutNameof = ConvertTo-PatternBlankedText -Text $withoutNameof -Patterns $script:wrappedLabelBlankPatterns -Replacement $script:tdKeepFirstGroup
    if ($statementPrefix -match $script:assertConditionCall) {
        $withoutNameof = [regex]::Replace($withoutNameof, $script:leadingConditionMessage, $script:tdKeepFirstGroup)
    }
    if (Test-InAssertMessageArgument -statementPrefix $statementPrefix) {
        $withoutNameof = [regex]::Replace($withoutNameof, $script:leadingMessagePiece, $script:tdKeepFirstGroup)
    }
    if ($statementPrefix -match $script:exceptionOpenAtEnd) {
        $withoutNameof = [regex]::Replace($withoutNameof, $script:leadingContractLiteral, $script:tdKeepFirstGroup)
    }
    return $withoutNameof
}

$script:routeCallOpen = '((?<!\w)(?:' + $script:routeArgumentCall + ')\s*\(\s*)'
$script:selectorCallBlankPatterns = @(
    ('((?<!\w)(?:' + $script:playwrightSelectorCall + ')\s*\(\s*)' + $script:contractLiteral),
    ($script:routeCallOpen + $script:routeLiteral))
$script:routeCallOpenAtEnd = '(?<!\w)(?:' + $script:routeArgumentCall + ')\s*\(\s*$'
$script:leadingRouteLiteral = '^(\s*)' + $script:routeLiteral
$script:requestBlankPatterns = @(
    ('(new\s+HttpRequestMessage\s*\(\s*[^,()]*,\s*)' + $script:contractLiteral),
    ('(ToHaveURLAsync\s*\(\s*(?:new\s+Regex\s*\(\s*)?)' + $script:contractLiteral),
    ('(' + $script:browserScriptOpening + ')' + $script:contractLiteral))
$script:browserScriptOpenAtEnd = $script:browserScriptOpening + '$'
$script:contractArgumentBlankPatterns = @(
    ('((?:Try)?GetProperty\s*\(\s*)' + $script:contractLiteral),
    '(AddWithValue\s*\(\s*)"@[^"]*"',
    ('((?:Get|Set)EnvironmentVariable\s*\(\s*)' + $script:contractLiteral),
    ('(ToHaveAttributeAsync\s*\(\s*)' + $script:contractLiteral),
    ('(EnvironmentSetting\.(?:Count|Percent|Text)\s*\(\s*)' + $script:contractLiteral),
    '((?:Replace|Split|Join|Trim|TrimStart|TrimEnd|Concat)\s*\(\s*)"[^A-Za-z0-9"]*"',
    ('^(\s*case\s+)' + $script:contractLiteral))
$script:selectorLiteralPatterns = @('[$@]{0,2}"#[\w-]+"', '[$@]{0,2}"\[id[\^$*~|]?=[^"\]]*\]"')
$script:urlArgumentBlankPatterns = @(
    ('(Assert\.(?:Contains|DoesNotContain|StartsWith|EndsWith|Equal)\s*\()' + $script:contractLiteral + '(?=\s*,\s*' + $script:urlReceiverPath + ')'),
    ('(Assert\.(?:Equal|Contains|DoesNotContain|StartsWith|EndsWith)\s*\()' + $script:contractLiteral + '(?=\s*,\s*new\s+Uri\s*\()'),
    ('(' + $script:urlReceiverPath + '\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf|LastIndexOf|Split)\s*\(\s*)' + $script:contractLiteral))

function ConvertTo-ContractArgumentBlankedLine {
    param([string]$withoutNameof, [string]$statementPrefix)
    $withoutNameof = ConvertTo-PatternBlankedText -Text $withoutNameof -Patterns $script:selectorCallBlankPatterns -Replacement $script:tdKeepFirstGroup
    if ($statementPrefix -match $script:routeCallOpenAtEnd) {
        $withoutNameof = [regex]::Replace($withoutNameof, $script:leadingRouteLiteral, $script:tdKeepFirstGroup)
    }
    $withoutNameof = ConvertTo-PatternBlankedText -Text $withoutNameof -Patterns $script:requestBlankPatterns -Replacement $script:tdKeepFirstGroup
    if ($statementPrefix -match $script:browserScriptOpenAtEnd) {
        $withoutNameof = [regex]::Replace($withoutNameof, $script:leadingContractLiteral, $script:tdKeepFirstGroup)
    }
    $withoutNameof = ConvertTo-PatternBlankedText -Text $withoutNameof -Patterns $script:contractArgumentBlankPatterns -Replacement $script:tdKeepFirstGroup
    $withoutNameof = ConvertTo-PatternBlankedText -Text $withoutNameof -Patterns $script:selectorLiteralPatterns -Replacement $script:tdNeutralToken
    return ConvertTo-PatternBlankedText -Text $withoutNameof -Patterns $script:urlArgumentBlankPatterns -Replacement $script:tdKeepFirstGroup
}

$script:formatHolePattern = '\{\d+\}'

function Get-TestStringLiteralFinding([string]$withoutNameof, [bool]$isAttribute, [string]$relPath) {
    foreach ($m in (Get-CodeLiteral -code $withoutNameof)) {
        if ($m.Value -match $script:generatorCallPattern) { continue }
        if ($isAttribute -and $m.Value -match $script:formatHolePattern) { continue }
        if (Test-GlueLiteral -withoutNameof $withoutNameof -m $m) { continue }
        ConvertTo-LiteralFinding -disp (Get-LiteralDisposition -literal $m.Value -isNumeric $false -relPath $relPath) -isAttribute $isAttribute
    }
}

$script:interpolationHolePattern = '\{[^{}]*\}'
$script:concatenationBefore = '\+\s*$'
$script:concatenationAfter = '^\s*\+'

function Test-GlueLiteral([string]$withoutNameof, $m) {
    $withoutHoles = $m.Value
    for ($stripped = [regex]::Replace($withoutHoles, $script:interpolationHolePattern, [string]::Empty); $stripped -ne $withoutHoles; $stripped = [regex]::Replace($withoutHoles, $script:interpolationHolePattern, [string]::Empty)) {
        $withoutHoles = $stripped
    }
    if ($withoutHoles -match $script:tsAlphanumeric) { return $false }
    $isInterpolated = $m.Index -and $withoutNameof[$m.Index - $script:tdAdjacentOffset] -eq $script:tdInterpolationSigil
    return [bool]($isInterpolated -or $withoutNameof.Remove($m.Index) -match $script:concatenationBefore -or
        $withoutNameof.Substring($m.Index + $m.Length) -match $script:concatenationAfter)
}

$script:keepDispositionPattern = 'keep-*'

function ConvertTo-LiteralFinding($disp, [bool]$isAttribute) {
    $category, $disposition = $disp
    if ($disposition -like $script:keepDispositionPattern) { return }
    $cat = if ($isAttribute) { ($script:inlineDataCategory -f $category) } else { $category }
    @{ Category = $cat; Disposition = $disposition }
}

$script:csNumericLiteralPattern = '(?<![\w.])-?\d+(?:\.\d+)?[dmfLu]?(?![\w.])'

function Get-TestNumberLiteralFinding([string]$withoutNameof, [bool]$isAttribute, [string]$relPath, [string]$area) {
    $noStr = ConvertTo-LiteralBlankedLine -line $withoutNameof
    foreach ($m in [regex]::Matches($noStr, $script:csNumericLiteralPattern)) {
        $disp = Get-NumberJudgementRow -Value $m.Value -Before $noStr.Remove($m.Index) -After $noStr.Substring($m.Index + $m.Length) -Production ($area -eq $script:scanProductionArea) -RelPath $relPath
        if ($null -eq $disp) { continue }
        ConvertTo-LiteralFinding -disp $disp -isAttribute $isAttribute
    }
}

$script:copyScanExtensions = @($script:csharpSourceExtension, $script:pythonModuleExtension) + $script:scriptExtensions
$script:copyHole = [string][char]0
$script:copyMinimumLength = 6
$script:moduleSpecifierPrefix = '(?:\bfrom|\bimport|\brequire\s*\(|\bvi\.(?:mock|doMock|importActual)\s*\(|\bjest\.mock\s*\(|\bdeclare\s+module)\s*$'

$script:pythonModulePattern = '\.py$'
$script:pythonTestFolderPattern = '\\tests?\\'
$script:pythonTestFilePattern = '(^|\\)(test_\w+|\w+_test|conftest)\.py$'
$script:letterPattern = '[A-Za-z]'
$script:dunderNamePattern = '^__\w+__$'

function Get-CopyScanArea([string]$relPath) {
    if ($relPath -match $script:pythonModulePattern) {
        if ($relPath -match $script:pythonTestFolderPattern -or $relPath -match $script:pythonTestFilePattern) {
            return $script:scanUnitArea
        }
        return $script:scanProductionArea
    }
    return Get-ScanArea -RelativePath $relPath
}

function Test-CopyCandidate([string]$text) {
    $fixed = $text.Replace($script:copyHole, [string]::Empty)
    return $fixed.Length -ge $script:copyMinimumLength -and $fixed -match $script:letterPattern -and $fixed -notmatch $script:dunderNamePattern
}

function ConvertTo-CopyLiteral([int]$line, [int]$column, [int]$length, [string]$text) {
    return [pscustomobject]@{ Line = $line; Column = $column; Length = $length; Text = $text }
}

$script:csInterpolationHolePattern = '(?<!\{)\{(?!\{)(?:[^{}]|\{[^{}]*\})*\}'

function Test-CSharpInterpolatedAt([string]$code, [int]$index) {
    $one = $index - $script:tdAdjacentOffset
    $two = $index - $script:tdPairWidth
    ($one -ge $script:firstCharacterIndex -and $code[$one] -eq $script:tdInterpolationSigil) -or
        ($two -ge $script:firstCharacterIndex -and $code[$two] -eq $script:tdInterpolationSigil -and $code[$one] -eq $script:tdVerbatimSigil)
}

function Get-CSharpCopyLiteral($lines) {
    $rawInside = (Get-RawStringMap -lines $lines).Inside
    $number = $script:noLinesCounted
    foreach ($line in $lines) {
        $number++
        if ($rawInside.Contains($number) -or $line -match $script:rawFencePattern) { continue }
        $code = ConvertTo-CommentStrippedLine -line $line
        foreach ($literal in (Get-CodeLiteral -code $code)) {
            $index = $literal.Index
            $body = Get-QuotedBody -Quoted $literal.Value
            if (Test-CSharpInterpolatedAt -code $code -Index $index) {
                $body = [regex]::Replace($body, $script:csInterpolationHolePattern, $script:copyHole)
            }
            ConvertTo-CopyLiteral -line $number -column $index -length $literal.Length -text $body
        }
    }
}

function Get-CopyStartPosition {
    @{ Line = $script:firstLineNumber; LineStart = $script:firstCharacterIndex }
}

function Step-CopyLine($pos, [int]$At) {
    $pos.Line++
    $pos.LineStart = $At + $script:tdAdjacentOffset
}

$script:tsQuoteCharacters = @($script:tdAlternateStringDelimiter, $script:tdStringDelimiter, $script:tdTemplateDelimiter)

function Test-TsCommentStart([string]$text, [int]$i) {
    $next = $i + $script:tdAdjacentOffset
    $text[$i] -eq $script:tdCommentLead -and $next -lt $text.Length -and ($text[$next] -eq $script:tdCommentLead -or $text[$next] -eq $script:tdBlockCommentMark)
}

function Get-TsCopyLiteral([string]$text) {
    $pos = Get-CopyStartPosition
    $i = $script:firstCharacterIndex
    $n = $text.Length
    while ($i -lt $n) {
        $c = $text[$i]
        if ($c -eq $script:tdScanLineBreak) { Step-CopyLine -pos $pos -At $i; $i++; continue }
        if (Test-TsCommentStart -text $text -i $i) {
            $i = Skip-TsComment -text $text -i $i -pos $pos
            if ($i -eq $script:notFoundIndex) { break }
            continue
        }
        if ($c -notin $script:tsQuoteCharacters) { $i++; continue }
        $step = Read-TsCopyLiteral -text $text -i $i -pos $pos
        if ($step.Literal) { $step.Literal }
        $i = $step.Next
    }
}

function Read-TsCopyLiteral([string]$text, [int]$i, $pos) {
    $startLine = $pos.Line
    $column = $i - $pos.LineStart
    $prefix = $text.Substring($pos.LineStart, $column)
    $read = Read-TsLiteral -text $text -i $i -pos $pos
    $literal = $null
    if ($read.Closed -and -not $read.SpansLines -and $prefix -notmatch $script:moduleSpecifierPrefix) {
        $literal = ConvertTo-CopyLiteral -line $startLine -column $column -length ($read.End - $i + $script:tdAdjacentOffset) -text $read.Body
    }
    $next = if ($read.Closed) { $read.End + $script:tdAdjacentOffset } else { $read.End }
    return @{ Next = $next; Literal = $literal }
}

function Skip-TsComment([string]$text, [int]$i, $pos) {
    if ($text[$i + $script:tdAdjacentOffset] -eq $script:tdCommentLead) { return $text.IndexOf($script:tdScanLineBreak, $i) }
    $end = $text.IndexOf($script:tdBlockCommentClose, $i + $script:tdBlockCommentClose.Length)
    if ($end -eq $script:notFoundIndex) { return $script:notFoundIndex }
    for ($k = $i; $k -lt $end; $k++) {
        if ($text[$k] -eq $script:tdScanLineBreak) { Step-CopyLine -pos $pos -At $k }
    }
    return $end + $script:tdBlockCommentClose.Length
}

function Test-TemplateHoleOpen([string]$text, [int]$j) {
    $next = $j + $script:tdAdjacentOffset
    $text[$j] -eq $script:tdInterpolationSigil -and $next -lt $text.Length -and $text[$next] -eq $script:tdNestingOpener
}

function Read-TsLiteral([string]$text, [int]$i, $pos) {
    $c = $text[$i]
    $n = $text.Length
    $body = [Text.StringBuilder]::new()
    $j = $i + $script:tdAdjacentOffset
    $closed = $false
    $spansLines = $false
    while ($j -lt $n) {
        $ch = $text[$j]
        if ($ch -eq $script:tdEscapeCharacter -and $j + $script:tdAdjacentOffset -lt $n) {
            [void]$body.Append($ch).Append($text[$j + $script:tdAdjacentOffset])
            $j += $script:tdPairWidth
            continue
        }
        if ($ch -eq $script:tdScanLineBreak) {
            if ($c -ne $script:tdTemplateDelimiter) { break }
            $spansLines = $true
            Step-CopyLine -pos $pos -At $j
        }
        if ($ch -eq $c) { $closed = $true; break }
        if ($c -eq $script:tdTemplateDelimiter -and (Test-TemplateHoleOpen -text $text -j $j)) {
            $lineBefore = $pos.Line
            $j = Skip-TemplateHole -text $text -j ($j + $script:tdPairWidth) -pos $pos
            $spansLines = $spansLines -or $pos.Line -ne $lineBefore
            [void]$body.Append($script:copyHole)
            continue
        }
        [void]$body.Append($ch)
        $j++
    }
    return @{ End = $j; Closed = $closed; SpansLines = $spansLines; Body = $body.ToString() }
}

$script:holeDepth = 1

function Skip-TemplateHole([string]$text, [int]$j, $pos) {
    $depth = $script:holeDepth
    while ($j -lt $text.Length -and $depth -gt $script:balancedDepth) {
        $h = $text[$j]
        if ($h -eq $script:tdNestingOpener) { $depth++ }
        elseif ($h -eq $script:tdNestingCloser) { $depth-- }
        elseif ($h -eq $script:tdScanLineBreak) { Step-CopyLine -pos $pos -At $j }
        $j++
    }
    return $j
}

$script:pyCommentMark = [char]'#'
$script:pyQuoteCharacters = @($script:tdAlternateStringDelimiter, $script:tdStringDelimiter)

function Get-PyCopyLiteral([string]$text) {
    $pos = Get-CopyStartPosition
    $i = $script:firstCharacterIndex
    $n = $text.Length
    while ($i -lt $n) {
        $c = $text[$i]
        if ($c -eq $script:tdScanLineBreak) { Step-CopyLine -pos $pos -At $i; $i++; continue }
        if ($c -eq $script:pyCommentMark) {
            $i = $text.IndexOf($script:tdScanLineBreak, $i)
            if ($i -eq $script:notFoundIndex) { break }
            continue
        }
        if ($c -notin $script:pyQuoteCharacters) { $i++; continue }
        $step = Read-PyCopyLiteral -text $text -i $i -pos $pos
        if ($step.Next -eq $script:notFoundIndex) { break }
        if ($step.Literal) { $step.Literal }
        $i = $step.Next
    }
}

function Test-PyTripleQuoteAt([string]$text, [int]$i) {
    $c = $text[$i]
    $last = $i + $script:tdTripleWidth - $script:tdAdjacentOffset
    $last -lt $text.Length -and $text[$i + $script:tdAdjacentOffset] -eq $c -and $text[$last] -eq $c
}

function Read-PyCopyLiteral([string]$text, [int]$i, $pos) {
    $c = $text[$i]
    $column = $i - $pos.LineStart
    if (Test-PyTripleQuoteAt -text $text -i $i) {
        $end = $text.IndexOf([string]::new($c, $script:tdTripleWidth), $i + $script:tdTripleWidth)
        if ($end -eq $script:notFoundIndex) { return @{ Next = $script:notFoundIndex; Literal = $null } }
        return @{ Next = $end + $script:tdTripleWidth; Literal = (Read-PyTripleLiteral -text $text -i $i -end $end -column $column -pos $pos) }
    }
    $read = Read-PyLiteral -text $text -i $i -isFormatted (Test-PyFormattedPrefix -text $text -i $i -lineStart $pos.LineStart)
    if (-not $read.Closed) { return @{ Next = $read.End; Literal = $null } }
    return @{ Next = $read.End + $script:tdAdjacentOffset; Literal = (ConvertTo-CopyLiteral -line $pos.Line -column $column -length ($read.End - $i + $script:tdAdjacentOffset) -text $read.Body) }
}

$script:pyStringPrefixCharacter = '[rRbBfFuU]'
$script:pyFormattedMark = '[fF]'
$script:pyMaxPrefixLength = 2

function Test-PyFormattedPrefix([string]$text, [int]$i, [int]$lineStart) {
    $p = $i - $script:tdAdjacentOffset
    while ($p -ge $lineStart -and $i - $p -le $script:pyMaxPrefixLength -and $text[$p] -match $script:pyStringPrefixCharacter) { $p-- }
    $start = $p + $script:tdAdjacentOffset
    return $text.Substring($start, $i - $start) -match $script:pyFormattedMark
}

function Read-PyTripleLiteral([string]$text, [int]$i, [int]$end, [int]$column, $pos) {
    $start = $i + $script:tdTripleWidth
    $body = $text.Substring($start, $end - $start)
    if (-not $body.Contains($script:tdScanLineBreak)) { return ConvertTo-CopyLiteral -line $pos.Line -column $column -length ($end - $i + $script:tdTripleWidth) -text $body }
    for ($k = $i; $k -lt $end; $k++) {
        if ($text[$k] -eq $script:tdScanLineBreak) { Step-CopyLine -pos $pos -At $k }
    }
}

$script:pyEscapedBrace = '{{'

function Read-PyLiteral([string]$text, [int]$i, [bool]$isFormatted) {
    $c = $text[$i]
    $n = $text.Length
    $body = [Text.StringBuilder]::new()
    $j = $i + $script:tdAdjacentOffset
    $closed = $false
    while ($j -lt $n -and $text[$j] -ne $script:tdScanLineBreak) {
        $ch = $text[$j]
        $next = $j + $script:tdAdjacentOffset
        if ($ch -eq $script:tdEscapeCharacter -and $next -lt $n) {
            [void]$body.Append($ch).Append($text[$next])
            $j += $script:tdPairWidth
            continue
        }
        if ($ch -eq $c) { $closed = $true; break }
        if (-not $isFormatted -or $ch -ne $script:tdNestingOpener) {
            [void]$body.Append($ch)
            $j++
            continue
        }
        if ($next -lt $n -and $text[$next] -eq $script:tdNestingOpener) {
            [void]$body.Append($script:pyEscapedBrace)
            $j += $script:tdPairWidth
            continue
        }
        $j = Skip-PyFormatHole -text $text -j $next
        [void]$body.Append($script:copyHole)
    }
    return @{ End = $j; Closed = $closed; Body = $body.ToString() }
}

function Skip-PyFormatHole([string]$text, [int]$j) {
    $depth = $script:holeDepth
    while ($j -lt $text.Length -and $depth -gt $script:balancedDepth -and $text[$j] -ne $script:tdScanLineBreak) {
        if ($text[$j] -eq $script:tdNestingOpener) { $depth++ }
        elseif ($text[$j] -eq $script:tdNestingCloser) { $depth-- }
        $j++
    }
    return $j
}

function Get-CopyLiteral([string]$Path, [string]$text, $lines) {
    $extension = [IO.Path]::GetExtension($path)
    if ($extension -eq $script:csharpSourceExtension) { return Get-CSharpCopyLiteral -lines $lines }
    if ($extension -eq $script:pythonModuleExtension) { return Get-PyCopyLiteral -text $text }
    return Get-TsCopyLiteral -text $text
}

$script:copyConstantPath = @{
    '.cs' = '[A-Z]\w*(?:\.\w+)+'
    '.ts' = '(?:[A-Z][A-Z0-9_]*|[A-Z]\w*(?:\.\w+)+)'
    '.py' = '(?:_?[A-Z][A-Z0-9_]*|\w+\._?[A-Z][A-Z0-9_]*)'
}
foreach ($tsVariant in $script:scriptExtensions) { $script:copyConstantPath[$tsVariant] = $script:copyConstantPath[$script:typeScriptExtension] }

$script:typeofComparison = '\btypeof\s+[\w$.?\[\]]+\s*[!=]==?\s*$'

$script:pyQuotedLiteral = [regex]::new('"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*''')
$script:pyCodeLineLiteral = [regex]::new('"""[\s\S]*?(?:"""|$)|''''''[\s\S]*?(?:''''''|$)|"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*''')
$script:testNumberPattern = [regex]::new('(?<![\w.])-?\d[\d_]*(?:\.\d+)?(?![\w.])')
$script:pyConstantDefinitionPattern = [regex]::new('^\s*_?[A-Z][A-Z0-9_]*\s*(?::[^=]+)?=(?!=)')
$script:csConstantDefinitionPattern = [regex]::new('^\s*(?=(?:\w+\s+)*?(?:const\s|static\s+(?:\w+\s+)*?readonly\s|readonly\s+(?:\w+\s+)*?static\s))(?:(?:public|private|internal|protected|new|static|readonly|const)\s+)+[\w.<>?\[\], ]+?\s+\w+\s*=(?!=)')
$script:tsConstantDefinitionPattern = [regex]::new('^(?:(?:export\s+)?const|\s*(?:(?:public|private|protected)\s+)?static\s+readonly)\s+[A-Z][A-Z0-9_]*\s*(?::[^=]+)?=(?!=)')
$script:pyFunctionMarkerPattern = [regex]::new('\blambda\b')
$script:bracedFunctionMarkerPattern = [regex]::new('=>|\bfunction\b|\bdelegate\b')
$script:openingBracketPattern = [regex]::new('[(\[{]')
$script:closingBracketPattern = [regex]::new('[)\]}]')
$script:pyCommentPattern = '#.*$'
$script:trailingSlashCommentPattern = '//.*$'
$script:pyContinuationPattern = [regex]::new('\\$')
$script:bracedContinuationPattern = [regex]::new('(?:[=+,(\[{?:]|=>)$')
$script:blankedLiteral = "''"
$script:fixtureLineBreak = "`n"

function Get-FixtureNumberLine([string]$Body, $QuotedPattern) {
    $lines = $Body.Replace($script:copyHole, $script:tdCodeSeparator).Split($script:fixtureLineBreak)
    $offset = $script:firstLineIndex
    foreach ($line in $lines) {
        $found = $script:testNumberPattern.Match($QuotedPattern.Replace($line, $script:blankedLiteral))
        if ($found.Success) { [pscustomobject]@{ Offset = $offset; Value = $found.Value } }
        $offset++
    }
}
$script:pyAdjacentLiterals = '(?:[rbuRBUfF]{0,2}(?:"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'')\s*)*'
$script:pyArgnamesBefore = '(?:[rbuRBU]{0,2}(?:"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'')\s*,\s*)*'

$script:pyStatementLookbackLines = 40
$script:closingLineStart = '^[)\]}]'

function Get-PyStatementPrefix([string[]]$lines, [int]$lineNumber, [string]$before) {
    $accumulated = $before.Trim()
    $current = $lineNumber - $script:firstLineNumber
    $earliest = [Math]::Max($script:firstLineIndex, $current - $script:pyStatementLookbackLines)
    for ($k = $current - $script:tdAdjacentOffset; $k -ge $earliest; $k--) {
        $accumulated = $lines[$k].Trim() + $script:tdCodeSeparator + $accumulated
        $code = $script:pyQuotedLiteral.Replace($accumulated, $script:blankedLiteral)
        $depth = $script:openingBracketPattern.Matches($code).Count - $script:closingBracketPattern.Matches($code).Count
        if ($depth -gt $script:balancedDepth -and $lines[$k].Trim() -notmatch $script:closingLineStart) { return $accumulated }
    }
    return $null
}

$script:pyAssertWithMessage = '\bassert\b(?<condition>.*),\s*[rbuRBUfF]{0,2}$'
$script:pyConditionGroup = 'condition'
$script:openingBrackets = '([{'
$script:closingBrackets = ')]}'

function Test-PyAssertMessage([string]$before) {
    $assertion = [regex]::Match($before, $script:pyAssertWithMessage, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
    if (-not $assertion.Success) { return $false }
    $depth = $script:balancedDepth
    foreach ($character in $script:pyQuotedLiteral.Replace($assertion.Groups[$script:pyConditionGroup].Value, $script:blankedLiteral).ToCharArray()) {
        if ($script:openingBrackets.Contains($character)) { $depth++ }
        elseif ($script:closingBrackets.Contains($character)) { $depth-- }
        if ($depth -lt $script:balancedDepth) { return $false }
    }
    return $depth -eq $script:balancedDepth
}

$script:csPinConstant = $script:copyConstantPath[$script:csharpSourceExtension]
$script:csPinScalarBefore = 'Assert\.Equal\s*\(\s*[$@]*$'
$script:csPinScalarAfter = '^\s*,\s*' + $script:csPinConstant + '\s*\)'
$script:csPinArrayBefore = 'Assert\.Equal\s*\(\s*\[[^\]]*$'
$script:csPinArrayAfter = '^[^\]]*\]\s*,\s*' + $script:csPinConstant + '\s*\)'
$script:pyQuotePrefix = '[rbuRBUfF]{0,2}$'
$script:pyPinConstant = $script:copyConstantPath[$script:pythonModuleExtension]
$script:pyAssertEqualsConstant = '\bassert\s+' + $script:pyPinConstant + '\s*==\s*' + $script:pyQuotePrefix
$script:pyAssertOpen = '\bassert\s+[rbuRBU]{0,2}$'
$script:pyEqualsConstantAfter = '^\s*==\s*' + $script:pyPinConstant + '\s*(?:,|$)'
$script:pyCaseSensitivePinBefore = @(
    $script:pyAssertEqualsConstant,
    ('\bassert\s+' + $script:pyPinConstant + '\s*==\s*[(\[{].*' + $script:pyQuotePrefix),
    ('\bassert\s+\(\s*' + $script:pyPinConstant + '(?:\s*,\s*' + $script:pyPinConstant + ')*\s*,?\s*\)\s*==\s*[(\[{].*' + $script:pyQuotePrefix))
$script:pyMembershipBefore = '(?:\bassert|\(|\bany\s*\()\s*(?:not\s+)?' + $script:pyQuotePrefix
$script:pySqlMembershipAfter = '^\s*(?:not\s+)?in\s+[\w.\[\]]*(?:sql|statement)\w*\b'
$script:pyParametrizeBefore = '@pytest\.mark\.parametrize\s*\(\s*(?:[(\[]\s*' + $script:pyArgnamesBefore + ')?' + $script:pyQuotePrefix
$script:pyAttributeCallBefore = '\b(?:getattr|setattr|delattr|hasattr)\s*\(\s*[^,()]+,\s*' + $script:pyQuotePrefix
$script:pyPinBefore = @(
    ('\.(?:execute|executemany|fetch|fetchrow|fetchval)\s*\(\s*' + $script:pyAdjacentLiterals + $script:pyQuotePrefix),
    $script:pyParametrizeBefore,
    ('\b(?:ids?|match)\s*=\s*(?:[(\[]\s*' + $script:pyArgnamesBefore + ')?' + $script:pyQuotePrefix),
    ('\.get\s*\(\s*' + $script:pyQuotePrefix),
    $script:pyAttributeCallBefore,
    ('\bmonkeypatch\.(?:setenv|delenv)\s*\(\s*' + $script:pyQuotePrefix),
    ('\b(?:patch(?:\.object)?|monkeypatch\.(?:setattr|delattr))\s*\(\s*(?:[^,()]+,\s*)?' + $script:pyQuotePrefix))
$script:pyDictKeyAfter = '^\s*:(?!=)'
$script:pySubscriptBefore = '[\w)\]]\s*\[\s*' + $script:pyQuotePrefix
$script:pySubscriptCloseAfter = '^\s*\]'
$script:tsPinExpect = 'expect\(\s*' + $script:copyConstantPath[$script:typeScriptExtension] + '\s*\)\s*\.\s*(?:toBe|toEqual|toStrictEqual)\s*\(\s*$'

function Test-AnyPattern([string]$Text, [string[]]$Patterns, [switch]$CaseSensitive) {
    foreach ($pattern in $Patterns) {
        $matched = if ($CaseSensitive) { $Text -cmatch $pattern } else { $Text -match $pattern }
        if ($matched) { return $true }
    }
    return $false
}

function Test-CSharpCopyIsPin([string]$before, [string]$after) {
    ($before -cmatch $script:csPinScalarBefore -and $after -cmatch $script:csPinScalarAfter) -or
        ($before -cmatch $script:csPinArrayBefore -and $after -cmatch $script:csPinArrayAfter)
}

function Test-PyCopyIsPin([string]$before, [string]$after) {
    (Test-AnyPattern -Text $before -Patterns $script:pyCaseSensitivePinBefore -CaseSensitive) -or
        ($before -cmatch $script:pyAssertOpen -and $after -cmatch $script:pyEqualsConstantAfter) -or
        ($before -match $script:pyMembershipBefore -and $after -match $script:pySqlMembershipAfter) -or
        (Test-AnyPattern -Text $before -Patterns $script:pyPinBefore) -or
        (Test-PyAssertMessage $before) -or
        ($after -match $script:pyDictKeyAfter) -or
        ($before -match $script:pySubscriptBefore -and $after -match $script:pySubscriptCloseAfter)
}

function Test-CopyIsPin([string]$extension, [string]$before, [string]$after) {
    if ($extension -eq $script:csharpSourceExtension) { return Test-CSharpCopyIsPin -before $before -after $after }
    if ($extension -eq $script:pythonModuleExtension) { return Test-PyCopyIsPin -before $before -after $after }
    return $before -cmatch $script:tsPinExpect -or $before -cmatch $script:typeofComparison
}

function Invoke-CopiedProductionTextScan([object[]]$Files) {
    $read = @(foreach ($entry in $Files) { if ($entry.Text) { Read-CopyScanFile -entry $entry } })
    $productionText = Get-ProductionTextIndex -productionFiles @($read | Where-Object { $_.Area -eq $script:scanProductionArea })
    foreach ($testFile in @($read | Where-Object { $_.Area -ne $script:scanProductionArea })) {
        Get-CopiedTextRow -testFile $testFile -Index $productionText[$testFile.Repo]
    }
}

$script:windowsLineBreak = "`r`n"

function Read-CopyScanFile($entry) {
    $text = $entry.Text -replace $script:windowsLineBreak, $script:fixtureLineBreak
    $lines = $text -split $script:fixtureLineBreak
    [pscustomobject]@{ Repo = $entry.Repo; Rel = $entry.Rel; Area = $entry.Area; File = $entry.File; Lines = $lines
        Literals = @(Get-CopyLiteral -Path $entry.File.FullName -text $text -lines $lines) }
}

function Get-ProductionTextIndex([object[]]$productionFiles) {
    $productionText = @{}
    foreach ($file in $productionFiles) {
        if (-not $productionText.ContainsKey($file.Repo)) {
            $productionText[$file.Repo] = [pscustomobject]@{
                Exact    = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
                Patterns = [Collections.Generic.List[object]]::new()
            }
        }
        $file.Literals | Add-ProductionLiteral -Index $productionText[$file.Repo]
    }
    return $productionText
}

function Get-CopiedTextRow($testFile, $index) {
    if ($null -eq $index) { return }
    if (Test-OwnerConstantsFile -Path $testFile.File.FullName -relPath $testFile.Rel) { return }
    $pinnedLines = if ($testFile.File.Extension -eq $script:csharpSourceExtension) { Get-PinnedLiteralLineSet -lines $testFile.Lines } else { $null }
    foreach ($literal in $testFile.Literals) {
        if (-not (Test-CopiedTestLiteral -literal $literal -pinnedLines $pinnedLines -Index $index)) { continue }
        $lineText = $testFile.Lines[$literal.Line - $script:firstLineNumber]
        if (Test-CopyExcused -testFile $testFile -literal $literal -lineText $lineText) { continue }
        ConvertTo-CodeStyleRow -repo $testFile.Repo -relPath $testFile.Rel -lineNum $literal.Line -area $testFile.Area -ruleNum $script:testDataRule -category $script:copiedProductionCategory -disposition $script:borrowDisposition -snippet $lineText
    }
}

function Test-CopiedTestLiteral($literal, $pinnedLines, $index) {
    if (-not (Test-CopyCandidate -text $literal.Text)) { return $false }
    if ($pinnedLines -and $pinnedLines.Contains($literal.Line)) { return $false }
    return [bool](Test-CopiedLiteral -Index $index -text $literal.Text)
}

$script:holeTemplateFormat = '^{0}$'
$script:holeTemplateJoin = '.+'

function Add-ProductionLiteral {
    param([Parameter(Mandatory)]$index, [Parameter(Mandatory, ValueFromPipeline)]$literal)
    process {
        if (-not (Test-CopyCandidate -text $literal.Text)) { return }
        if (-not $index.Exact.Add($literal.Text) -or -not $literal.Text.Contains($script:copyHole)) { return }
        $segments = $literal.Text.Split($script:copyHole)
        $anchor, $rest = $segments
        foreach ($segment in $rest) { if ($segment.Length -gt $anchor.Length) { $anchor = $segment } }
        $pattern = $script:holeTemplateFormat -f (($segments | ForEach-Object { [regex]::Escape($_) }) -join $script:holeTemplateJoin)
        $index.Patterns.Add([pscustomobject]@{ Anchor = $anchor; Regex = [regex]::new($pattern) })
    }
}

function Test-CopiedLiteral($index, [string]$text) {
    if ($index.Exact.Contains($text)) { return $true }
    if ($text.Contains($script:copyHole)) { return $false }
    foreach ($template in $index.Patterns) {
        if ($text.Contains($template.Anchor) -and $template.Regex.IsMatch($text)) { return $true }
    }
    return $false
}

$script:pyDocstringLine = '^[rbuRBU]{0,2}("""|'''''').*("""|'''''')$'
$script:tsTestTitleCallOpen = '\b(?:test|it|describe)(?:\.\w+)*\s*\(\s*$'

function Test-CopyExcused($testFile, $literal, [string]$lineText) {
    $extension = $testFile.File.Extension
    if ($extension -eq $script:csharpSourceExtension -and $lineText -match $script:frameworkAttributePattern) { return $true }
    if ($extension -eq $script:pythonModuleExtension -and $lineText.Trim() -match $script:pyDocstringLine) { return $true }
    $before = $lineText.Remove([Math]::Min($literal.Column, $lineText.Length))
    if ($extension -in $script:scriptExtensions -and $before -match $script:tsTestTitleCallOpen) { return $true }
    $after = $lineText.Substring([Math]::Min($literal.Column + $literal.Length, $lineText.Length))
    if (Test-CopyIsPin -extension $extension -before $before -after $after) { return $true }
    if ($extension -ne $script:pythonModuleExtension) { return $false }
    $statementPrefix = Get-PyStatementPrefix -lines $testFile.Lines -lineNumber $literal.Line -before $before
    return [bool]($statementPrefix -and (Test-CopyIsPin -extension $script:pythonModuleExtension -before $statementPrefix -after $after))
}

function Get-PyTestLiteral([string]$text) {
    $pos = Get-CopyStartPosition
    $i = $script:firstCharacterIndex
    while ($i -lt $text.Length) {
        $c = $text[$i]
        if ($c -eq $script:tdScanLineBreak) { Step-CopyLine -pos $pos -At $i; $i++; continue }
        if ($c -eq $script:pyCommentMark) {
            $i = $text.IndexOf($script:tdScanLineBreak, $i)
            if ($i -eq $script:notFoundIndex) { break }
            continue
        }
        if ($c -notin $script:pyQuoteCharacters) { $i++; continue }
        $step = Read-PyTestLiteral -text $text -i $i -pos $pos
        if ($step.Next -eq $script:notFoundIndex) { break }
        if ($step.Literal) { $step.Literal }
        $i = $step.Next
    }
}

function Read-PyTestLiteral([string]$text, [int]$i, $pos) {
    $c = $text[$i]
    $line = $pos.Line
    $column = $i - $pos.LineStart
    if (Test-PyTripleQuoteAt -text $text -i $i) {
        $start = $i + $script:tdTripleWidth
        $end = $text.IndexOf([string]::new($c, $script:tdTripleWidth), $start)
        if ($end -eq $script:notFoundIndex) { return @{ Next = $script:notFoundIndex; Literal = $null } }
        $body = $text.Substring($start, $end - $start)
        for ($k = $i; $k -lt $end; $k++) {
            if ($text[$k] -eq $script:tdScanLineBreak) { Step-CopyLine -pos $pos -At $k }
        }
        $lastLine = $pos.Line
        return @{ Next = $end + $script:tdTripleWidth; Literal = [pscustomobject]@{ Line = $line; LastLine = $lastLine; Column = $column; Text = $body; Triple = $true } }
    }
    $read = Read-PyLiteral -text $text -i $i -isFormatted (Test-PyFormattedPrefix -text $text -i $i -lineStart $pos.LineStart)
    if (-not $read.Closed) { return @{ Next = $read.End; Literal = $null } }
    return @{ Next = $read.End + $script:tdAdjacentOffset; Literal = [pscustomobject]@{ Line = $line; LastLine = $line; Column = $column; Text = $read.Body; Triple = $false } }
}

$script:pyStringPrefixOnly = '^[rbuRBU]{0,2}$'
$script:pyDefinitionHeader = '^(?:async\s+def|def|class)\b.*:$'
$script:pySignatureClose = '^\)\s*(?:->.*)?:$'

function Test-PyDocstring([string[]]$lines, $literal) {
    if (-not $literal.Triple) { return $false }
    $lineIndex = $literal.Line - $script:firstLineNumber
    if ($lines[$lineIndex].Remove($literal.Column).Trim() -notmatch $script:pyStringPrefixOnly) { return $false }
    for ($k = $lineIndex - $script:tdAdjacentOffset; $k -ge $script:firstLineIndex; $k--) {
        $code = $lines[$k].Trim()
        if ([string]::IsNullOrEmpty($code) -or $code.StartsWith($script:pyCommentMark)) { continue }
        return [bool]($code -match $script:pyDefinitionHeader -or $code -match $script:pySignatureClose)
    }
    return $true
}

$script:pyStructuralPrefixPatterns = @(
    $script:pyParametrizeBefore,
    ('\bids\s*=\s*(?:[(\[]\s*' + $script:pyArgnamesBefore + ')?' + $script:pyQuotePrefix),
    $script:pyAttributeCallBefore,
    ('\b(?:patch\.object|monkeypatch\.(?:setattr|delattr))\s*\(\s*[^,()]+,\s*' + $script:pyQuotePrefix))

function Test-PyStructuralLiteral([string]$prefix, [string]$after) {
    if (Test-PyAssertMessage $prefix) { return $true }
    if (Test-AnyPattern -Text $prefix -Patterns $script:pyStructuralPrefixPatterns) { return $true }
    return ($prefix -cmatch $script:pyAssertEqualsConstant) -or
        ($prefix -cmatch $script:pyAssertOpen -and $after -cmatch $script:pyEqualsConstantAfter)
}

function Test-PyDataLiteral($Literal, [string[]]$Lines, [string]$LineText) {
    if (-not (Test-TsLiteralBodyIsData -body $Literal.Text.Replace($script:copyHole, [string]::Empty))) { return $false }
    $before = $LineText.Remove([Math]::Min($Literal.Column, $LineText.Length))
    $prefix = Get-PyStatementPrefix -lines $Lines -lineNumber $Literal.Line -before $before
    if (-not $prefix) { $prefix = $before }
    $afterStart = [Math]::Min($LineText.Length, $Literal.Column + $Literal.Text.Length + $script:tdPairWidth)
    return -not (Test-PyStructuralLiteral -prefix $prefix -after $LineText.Substring($afterStart))
}

function Get-PyTripleInteriorLineSet([object[]]$Literals) {
    $interior = [Collections.Generic.Dictionary[int, int]]::new()
    foreach ($literal in $Literals) {
        if (-not $literal.Triple -or $literal.LastLine -le $literal.Line) { continue }
        foreach ($lineNumber in ($literal.Line + $script:firstLineNumber)..$literal.LastLine) { $interior[$lineNumber] = $literal.Line }
    }
    return , $interior
}

function Add-ConstantDefinitionLine([Collections.Generic.HashSet[int]]$Held, [Collections.Generic.List[int]]$Pending, [bool]$HoldsFunction) {
    if (-not $HoldsFunction) { $Held.UnionWith($Pending) }
    $Pending.Clear()
}

function Get-ConstantDefinitionLineSet([string[]]$Lines, $Language, [Collections.Generic.Dictionary[int, int]]$Interior) {
    $held = [Collections.Generic.HashSet[int]]::new()
    $pending = [Collections.Generic.List[int]]::new()
    $holdsFunction = $false
    $depth = $script:balancedDepth
    $continued = $false
    for ($index = $script:firstLineIndex; $index -lt $Lines.Count; $index++) {
        $lineNumber = $index + $script:firstLineNumber
        if ($Interior.ContainsKey($lineNumber)) {
            if ($pending.Contains($Interior[$lineNumber]) -or $held.Contains($Interior[$lineNumber])) { $pending.Add($lineNumber) }
            continue
        }
        $code = ($Language.Quoted.Replace($Lines[$index], $script:blankedLiteral) -replace $Language.Comment).TrimEnd()
        $inside = $depth -gt $script:balancedDepth -or $continued
        if (-not $inside) {
            Add-ConstantDefinitionLine -Held $held -Pending $pending -HoldsFunction $holdsFunction
            $depth, $continued, $holdsFunction = $script:balancedDepth, $false, $false
            if (-not $Language.Definition.IsMatch($code)) { continue }
        }
        $pending.Add($lineNumber)
        $holdsFunction = $holdsFunction -or $Language.FunctionMarker.IsMatch($code)
        $depth += $script:openingBracketPattern.Matches($code).Count - $script:closingBracketPattern.Matches($code).Count
        $continued = $Language.Continuation.IsMatch($code)
    }
    Add-ConstantDefinitionLine -Held $held -Pending $pending -HoldsFunction $holdsFunction
    return , $held
}

function Get-ConstantDefinitionLanguage([string]$Extension) {
    if ($Extension -eq $script:pythonModuleExtension) {
        return [pscustomobject]@{ Definition = $script:pyConstantDefinitionPattern; Quoted = $script:pyCodeLineLiteral; Comment = $script:pyCommentPattern; Continuation = $script:pyContinuationPattern; FunctionMarker = $script:pyFunctionMarkerPattern }
    }
    $definition = if ($Extension -eq $script:csharpSourceExtension) { $script:csConstantDefinitionPattern } else { $script:tsConstantDefinitionPattern }
    return [pscustomobject]@{ Definition = $definition; Quoted = $script:singleLineQuotedLiteral; Comment = $script:trailingSlashCommentPattern; Continuation = $script:bracedContinuationPattern; FunctionMarker = $script:bracedFunctionMarkerPattern }
}

function Get-ProductionConstantLineSet([string]$Area, [string]$Extension, [string[]]$Lines, [Collections.Generic.Dictionary[int, int]]$Interior) {
    if ($Area -ne $script:scanProductionArea) { return , [Collections.Generic.HashSet[int]]::new() }
    if ($null -eq $Interior) { $Interior = [Collections.Generic.Dictionary[int, int]]::new() }
    return , (Get-ConstantDefinitionLineSet -Lines $Lines -Language (Get-ConstantDefinitionLanguage -Extension $Extension) -Interior $Interior)
}

function Get-PyExemptLineSet([string]$Area, [string[]]$Lines, [object[]]$Literals) {
    return , (Get-ProductionConstantLineSet -Area $Area -Extension $script:pythonModuleExtension -Lines $Lines -Interior (Get-PyTripleInteriorLineSet -Literals $Literals))
}

function Search-PyTestLiteral($Repo, [string]$Rel, [string]$Area, [string[]]$Lines) {
    $tripleLines = [Collections.Generic.HashSet[int]]::new()
    $literals = @(Get-PyTestLiteral -text ($Lines -join $script:fixtureLineBreak))
    $exempt = Get-PyExemptLineSet -Area $Area -Lines $Lines -Literals $literals
    foreach ($literal in $literals) {
        if ($literal.Triple) { foreach ($n in $literal.Line..$literal.LastLine) { [void]$tripleLines.Add($n) } }
        if ($exempt.Contains($literal.Line)) { continue }
        if (Test-PyDocstring -lines $Lines -literal $literal) { continue }
        Search-PyLiteralRow -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -Literal $literal
    }
    $tripleLines.UnionWith($exempt)
    Search-PyTestNumber -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -TripleLines $tripleLines
}

function Search-PyLiteralRow($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, $Literal) {
    $lineText = $Lines[$Literal.Line - $script:firstLineNumber]
    $multiLine = $Literal.Triple -and $Literal.Text.Contains($script:fixtureLineBreak)
    if ($multiLine -and $Area -ne $script:scanProductionArea) {
        Search-PyFixtureSourceLiteral -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -Block $Literal
        return
    }
    if ($multiLine) {
        if (Test-TsLiteralBodyIsData -body $Literal.Text) { ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $Literal.Line -area $Area -ruleNum $script:testDataRule -category $script:magicStringCategory -disposition $script:generateDisposition -snippet $lineText }
        return
    }
    if (-not (Test-PyDataLiteral -Literal $Literal -Lines $Lines -LineText $lineText)) { return }
    $category, $disposition = Get-LiteralDisposition -literal ($script:quotedTextFormat -f $Literal.Text) -isNumeric $false -relPath $Rel
    if ($disposition -like $script:keepDispositionPattern) { return }
    ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $Literal.Line -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $lineText
}

$script:quotedTextFormat = '"{0}"'

function Search-PyFixtureSourceLiteral($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, $Block) {
    foreach ($inner in @(Get-PyTestLiteral -text $Block.Text)) {
        if (-not (Test-TsLiteralBodyIsData -body $inner.Text.Replace($script:copyHole, [string]::Empty))) { continue }
        $lineNum = $Block.Line + $inner.Line - $script:firstLineNumber
        $category, $disposition = Get-LiteralDisposition -literal ($script:quotedTextFormat -f $inner.Text) -isNumeric $false -relPath $Rel
        if ($disposition -like $script:keepDispositionPattern) { continue }
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $lineNum -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $Lines[$lineNum - $script:firstLineNumber]
    }
    foreach ($number in @(Get-FixtureNumberLine -Body $Block.Text -QuotedPattern $script:pyQuotedLiteral)) {
        $lineNum = $Block.Line + $number.Offset
        $category, $disposition = Get-LiteralDisposition -literal $number.Value -isNumeric $true -relPath $Rel
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $lineNum -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $Lines[$lineNum - $script:firstLineNumber]
    }
}

function Search-PyTestNumber($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, $TripleLines) {
    $number = $script:noLinesCounted
    foreach ($line in $Lines) {
        $number++
        if ($TripleLines.Contains($number)) { continue }
        $code = $script:pyQuotedLiteral.Replace(($line -replace $script:pyCommentPattern), $script:blankedLiteral)
        $row = $null
        foreach ($found in $script:testNumberPattern.Matches($code)) {
            $row = Get-NumberJudgementRow -Value $found.Value -Before $code.Remove($found.Index) -After $code.Substring($found.Index + $found.Length) -Production ($Area -eq $script:scanProductionArea) -RelPath $Rel
            if ($null -ne $row) { break }
        }
        if ($null -eq $row) { continue }
        $category, $disposition = $row
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $number -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $line
    }
}

function Invoke-TestDataFileScan($Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines, $RawMap, $Contexts) {
    if ($Extension -eq $script:pythonModuleExtension) { Search-PyTestLiteral -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines }
    $production = $Area -eq $script:scanProductionArea
    $sweepsCSharp = $Extension -eq $script:csharpSourceExtension
    $sweepsTypeScript = ($script:scriptExtensions -contains $Extension) -and $Area -ne $script:scanConfigArea
    $defined = if ($sweepsCSharp -or $sweepsTypeScript) { Get-ProductionConstantLineSet -Area $Area -Extension $Extension -Lines $Lines -Interior $null }
    if ($sweepsCSharp) { Get-RawBlockRow -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -RawMap $RawMap -Defined $defined }
    if ($sweepsCSharp -and -not $production) { Search-PerFileGenerator -repo $Repo -relPath $Rel -area $Area -lines $Lines }
    $sweeps = [pscustomobject]@{ CSharp = $sweepsCSharp; TypeScript = $sweepsTypeScript; Production = $production }
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        Search-TestDataLine -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -Index $i -Contexts $Contexts -Defined $defined -Sweeps $sweeps
    }
}

function Search-TestDataLine($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, [int]$Index, $Contexts, $Defined, $Sweeps) {
    $raw = $Lines[$Index]
    if ([string]::IsNullOrWhiteSpace($raw)) { return }
    $lineNumber = $Index + $script:firstLineNumber
    $judged = -not ($Defined -and $Defined.Contains($lineNumber))
    if ($Sweeps.TypeScript) {
        if ($judged) { Search-TsTestLiteralLine -repo $Repo -relPath $Rel -lineNum $lineNumber -area $Area -Raw $raw }
        Step-TsLineState -Raw $raw
    }
    if ($Sweeps.CSharp -and $judged) {
        Search-TestLiteralLine -repo $Repo -relPath $Rel -lineNum $lineNumber -area $Area -Raw $raw -statementPrefix $Contexts.PrefixBefore[$Index] -continuation $Contexts.Continuation[$Index]
    }
    if ($Sweeps.CSharp -and -not $Sweeps.Production) { Search-GeneratedValueLine -repo $Repo -relPath $Rel -lineNum $lineNumber -area $Area -Raw $raw }
}

function Search-E2ECopyLine($Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines) {
    $number = $script:noLinesCounted
    foreach ($raw in $Lines) {
        $number++
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        foreach ($finding in @(Get-SelectorFinding -Raw $raw -Extension $Extension)) {
            ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $number -area $Area -ruleNum $script:selectionRule -category $finding.Category -disposition $finding.Disposition -snippet $raw
        }
        Search-CopyAssertionLine -repo $Repo -relPath $Rel -lineNum $number -area $Area -Raw $raw
    }
}

function Get-TestDataFileFinding($Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines, $RawMap, $Contexts, [int[]]$Rules) {
    if (($Rules -contains $script:selectionRule) -and $Area -eq $script:scanE2EArea) { Search-E2ECopyLine -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $Lines }
    if ($Rules -contains $script:testDataRule) { Invoke-TestDataFileScan -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $Lines -RawMap $RawMap -Contexts $Contexts }
}

function ConvertTo-CopyScanFile([string]$Path, $Repo, [string]$Rel, [string]$Text) {
    [pscustomobject]@{ Repo = $Repo; Rel = $Rel; Area = Get-CopyScanArea -relPath $Rel; File = ConvertTo-ScanFile -Path $Path; Text = $Text }
}

$script:namedSqlRawOpening = '\bconst\s+string\s+\w*Sql\s*=\s*\$*"{3,}\s*$'
$script:sqlNameAssignment = 'Sql\s*='
$script:sqlCommandLineStart = '^\s*(?:' + ($script:sqlCommandLeads -join '|') + ')\s'

function Get-RawBlockRow($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, $RawMap, [Collections.Generic.HashSet[int]]$Defined) {
    foreach ($start in @($RawMap.Starts | Where-Object { -not ($Defined -and $Defined.Contains($_)) })) {
        $opening = $Lines[$start - $script:firstLineNumber]
        $firstBodyLine = if ($start -lt $Lines.Count) { $Lines[$start] }
        $namedSql = $opening -match $script:namedSqlRawOpening -and
            $opening -cmatch $script:sqlNameAssignment -and
            $firstBodyLine -cmatch $script:sqlCommandLineStart
        if ($namedSql -or (Test-BrowserScriptBlock -lines $Lines -start $start)) { continue }
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $start -area $Area -ruleNum $script:testDataRule -category $script:rawStringCategory -disposition $script:needsTriageDisposition -snippet $opening
    }
    foreach ($start in @($RawMap.VerbatimStarts | Where-Object { -not ($Defined -and $Defined.Contains($_)) -and -not (Test-BrowserScriptBlock -lines $Lines -start $_) })) {
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $start -area $Area -ruleNum $script:testDataRule -category $script:verbatimStringCategory -disposition $script:needsTriageDisposition -snippet $Lines[$start - $script:firstLineNumber]
    }
}
