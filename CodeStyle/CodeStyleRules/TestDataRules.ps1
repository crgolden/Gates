Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')
. (Join-Path $PSScriptRoot 'SelectorRules.ps1')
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

function ConvertTo-CodeStyleRow($repo, $relPath, $lineNum, $area, $ruleNum, $category, $disposition, $snippet) {
    [pscustomobject]@{
        Repo        = $repo
        Path        = $relPath
        Line        = $lineNum
        Area        = $area
        Rule        = $ruleNum
        Category    = $category
        Disposition = $disposition
        Snippet     = ($snippet.Trim() -replace '\s+', ' ')
    }
}

$script:protocolIdentifiers = @('sub', 'iss', 'aud', 'exp', 'iat', 'jti', 'nbf', 'scope', 'scp', 'azp', 'amr', 'acr', 'Bearer', 'Basic', 'Negotiate',
    'Authorization', 'Content-Type', 'Accept', 'User-Agent', 'WWW-Authenticate')
$script:protocolIdentifierShapes = @('X-[\w-]+')
$script:mediaTypes = @('application/json', 'text/plain', 'text/event-stream', 'application/x-www-form-urlencoded')
$script:oauthParameters = @('client_id', 'client_secret', 'grant_type', 'refresh_token', 'access_token', 'authorization_code', 'code_verifier',
    'openid', 'offline_access', 'given_name', 'family_name')
$prodIdentifierPattern = '^(' + ((@($script:protocolIdentifiers) + $script:protocolIdentifierShapes + $script:mediaTypes + $script:oauthParameters) -join '|') + ')$'
$script:configKeySuffixes = @('ConnectionString', 'Endpoint', 'Uri', 'Url', 'Host', 'Port', 'Key', 'Secret')
$script:configKeyPattern = '^[\w.]+(' + ($script:configKeySuffixes -join '|') + ')$'
$script:odataOptionMark = '$'
$script:odataSystemOptions = @('filter', 'orderby', 'top', 'skip', 'count', 'select', 'expand', 'search', 'apply', 'format')
$script:odataOptionPattern = '^' + [regex]::Escape($script:odataOptionMark) + '(' + ($script:odataSystemOptions -join '|') + ')$'
$script:odataAnnotationPrefix = '@odata.'
$script:odataAnnotationPattern = '^' + [regex]::Escape($script:odataAnnotationPrefix) + '\w+$'

$script:knownAnswerFileWords = @('TokenCrypto', 'Fingerprint', 'Crypto', 'Signature', 'Digest')
$katFilePattern = '(' + ($script:knownAnswerFileWords -join '|') + ')'
$vectorLiteralPattern = '^([0-9a-fA-F]{16,}|[A-Za-z0-9+/]{24,}={0,2})$'

$frameworkAttributePattern = '^\s*\[\s*(Trait|Fact|Theory|Collection|CollectionDefinition|MemberData|ClassData|TestCaseOrderer|Obsolete|SuppressMessage|assembly:|(?:Given|When|Then|StepDefinition|StepArgumentTransformation)\s*\()'

$tsStructuralLiteralPrefix = '(?:\b(?:import|export)\b[^;]*\bfrom\s*|^\s*\}\s*from\s*|\bimport\s*\(\s*|\brequire\s*\(\s*|' +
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
$tsQuotedLiteral = [regex]::new("'(?:\\.|[^'\\\r\n])*'|""(?:\\.|[^""\\\r\n])*""")
$tsNumericLiteral = [regex]::new('(?<![\w.$\[])-?\d[\d_]*(?:\.\d+)?(?![\w\]])')
$tsRegexLiteral = [regex]::new('(?<=(?:^|[(,=:\[!&|?{};]|\breturn)\s*)/(?![/*])(?:\\.|\[(?:\\.|[^\]\\\r\n])*\]|[^/\\\[\r\n])+/[dgimsuyv]*')

function Get-TsExpectDepth([string]$code, [int]$depth) {
    $blankedCode = $tsQuotedLiteral.Replace($code, "''")
    $start = 0
    if ($depth -le 0) {
        $open = [regex]::Match($blankedCode, '\bexpect(?:\.soft)?\s*\(')
        if (-not $open.Success) { return $depth }
        $start = $open.Index + $open.Length - 1
        $depth = 0
    }
    for ($i = $start; $i -lt $blankedCode.Length; $i++) {
        $character = $blankedCode[$i]
        if ($character -eq '(' -or $character -eq '[' -or $character -eq '{') { $depth++ }
        elseif ($character -eq ')' -or $character -eq ']' -or $character -eq '}') {
            $depth--
            if ($depth -le 0) { return 0 }
        }
    }
    return $depth
}

function Test-TsInsideTemplate {
    return $script:TsTemplateStack.Count -gt 0 -and $script:TsTemplateStack[$script:TsTemplateStack.Count - 1] -eq 'T'
}

function Step-TsTemplateStack($stack, [string]$code) {
    $quote = [char]0
    for ($i = 0; $i -lt $code.Length; $i++) {
        $c = $code[$i]
        if (Test-TsInsideTemplate) { $i += Step-TsTemplateText -stack $stack -code $code -i $i; continue }
        if ($quote -eq [char]0) { $quote = Step-TsCodeCharacter -stack $stack -c $c; continue }
        if ($c -eq '\') { $i++ }
        elseif ($c -eq $quote) { $quote = [char]0 }
    }
}

function Step-TsTemplateText($stack, [string]$code, [int]$i) {
    $c = $code[$i]
    if ($c -eq '\') { return 1 }
    if ($c -eq '`') { $stack.RemoveAt($stack.Count - 1); return 0 }
    if ($c -eq '$' -and $i + 1 -lt $code.Length -and $code[$i + 1] -eq '{') { $stack.Add('I'); return 1 }
    return 0
}

function Step-TsCodeCharacter($stack, [char]$c) {
    if ($c -eq "'" -or $c -eq '"') { return $c }
    if ($c -eq '`') { $stack.Add('T') }
    elseif ($c -eq '{' -and $stack.Count -gt 0) { $stack.Add('B') }
    elseif ($c -eq '}' -and $stack.Count -gt 0) { $stack.RemoveAt($stack.Count - 1) }
    return [char]0
}

function Get-TsLineCode([string]$raw) {
    $openedInsideTemplate = Test-TsInsideTemplate
    $stepped = if ($openedInsideTemplate) { (ConvertTo-CommentStrippedLine -line ('`' + $raw)).Substring(1) } else { ConvertTo-CommentStrippedLine -line $raw }
    $read = if ($openedInsideTemplate) { '`' + $stepped } else { $stepped }
    [pscustomobject]@{ Stepped = $stepped; Read = $read }
}

function Get-TsPreviousTrimmed {
    if ($script:TsPreviousCode) { $script:TsPreviousCode.TrimEnd() }
}

function Search-TsTestLiteralLine($repo, $relPath, $lineNum, $area, $raw) {
    if ($script:CurrentFileIsTsConstantsOwner) { return }
    $line = Get-TsLineCode -Raw $raw
    if ($line.Stepped.Trim() -eq '') { return }
    $code = $line.Read
    $previousTrimmed = Get-TsPreviousTrimmed
    if (Test-TsExpectMessageLine -code $code -previousTrimmed $previousTrimmed) { return }
    $wrappedPrefix = if ($script:TsPreviousCode) { $previousTrimmed + ' ' }
    if (Test-TsLineHasDataLiteral -code $code -wrappedPrefix $wrappedPrefix -previousTrimmed $previousTrimmed -relPath $relPath) {
        ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $script:magicStringCategory -disposition $script:generateDisposition -snippet $raw
        return
    }
    $finding = Get-TsNumberFinding -code $code
    if ($finding) { ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $finding.Category -disposition $finding.Disposition -snippet $raw }
}

function Step-TsLineState([string]$raw) {
    if ($script:CurrentFileIsTsConstantsOwner) { return }
    $line = Get-TsLineCode -Raw $raw
    if ($line.Stepped.Trim() -eq '') { return }
    $isExpectMessage = Test-TsExpectMessageLine -code $line.Read -previousTrimmed (Get-TsPreviousTrimmed)
    Step-TsTemplateStack -stack $script:TsTemplateStack -code $line.Stepped
    $script:TsPreviousCode = $line.Read
    $script:TsPreviousWasExpectMessage = $isExpectMessage
    $script:TsExpectDepth = Get-TsExpectDepth -code $line.Read -Depth $script:TsExpectDepth
}

function Test-TsExpectMessageLine([string]$code, [string]$previousTrimmed) {
    if ($code.TrimStart() -notmatch "^(?:\+\s*)?['""``]") { return $false }
    $opensMessage = ($script:TsExpectDepth -eq 1 -and $previousTrimmed.EndsWith(',')) -or
        $previousTrimmed -match '\bnew\s+(?:Error|TypeError|RangeError)\s*\(\s*$'
    $continuesMessage = $script:TsPreviousWasExpectMessage -and
        ($code.TrimStart().StartsWith('+') -or $previousTrimmed.EndsWith('+'))
    return [bool]($opensMessage -or $continuesMessage)
}

function Test-TsLineHasDataLiteral([string]$code, [string]$wrappedPrefix, [string]$previousTrimmed, [string]$relPath) {
    foreach ($m in $tsQuotedLiteral.Matches($code)) {
        $body = $m.Value.Substring(1, $m.Value.Length - 2)
        if (-not (Test-TsLiteralBodyIsData -body $body)) { continue }
        $before = $code.Substring(0, $m.Index)
        $after = $code.Substring($m.Index + $m.Length)
        if (Test-TsLiteralPositionIsData -body $body -before $before -after $after -wrappedPrefix $wrappedPrefix -previousTrimmed $previousTrimmed -relPath $relPath) { return $true }
    }
    return $false
}

function Test-TsLiteralBodyIsData([string]$body) {
    if ($body -notmatch '[A-Za-z0-9]') { return $false }
    if (($body -replace '\\(?:[nrtbfv0\\''"`]|x[0-9a-fA-F]{2}|u[0-9a-fA-F]{4})', '') -notmatch '[A-Za-z0-9]') { return $false }
    return -not ($body -match '^#[A-Za-z][\w-]*$' -or $body -match '^\[id[\^$*~|]?=[^\]]*\]$' -or $body -match '^--[a-z][\w-]*$')
}

function Test-TsLiteralPositionIsData([string]$body, [string]$before, [string]$after, [string]$wrappedPrefix, [string]$previousTrimmed, [string]$relPath) {
    if (([regex]::Matches($before, '`')).Count % 2 -eq 1) { return $false }
    if ($before -match $tsStructuralLiteralPrefix) { return $false }
    if ($before.Trim() -eq '' -and $wrappedPrefix -match $tsStructuralLiteralPrefix) { return $false }
    if (Test-TsTitleOrMessagePosition -before $before -previousTrimmed $previousTrimmed -relPath $relPath) { return $false }
    if (Test-TsRuleTesterSourcePosition -before $before) { return Test-TsSourceHasDataLiteral -body $body }
    if (Test-TsRuleTesterPosition -before $before) { return $false }
    if ($body -match '^\.\.?/' -and $before -match '\bnew\s+URL\s*\(\s*$' -and
        $after -match '^\s*,\s*import\.meta\.url\s*\)') { return $false }
    return -not (Test-CopyIsPin -extension '.ts' -before $before -after $after)
}

function Test-TsTitleOrMessagePosition([string]$before, [string]$previousTrimmed, [string]$relPath) {
    if ($script:TsTestTitleAliases.Count -gt 0 -and
        $before -match ('\b(?:' + (($script:TsTestTitleAliases | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')(?:\.\w+)*\s*\(\s*$')) { return $true }
    if ($before -match '(?:\bexpect(?:\.soft)?|\.poll)\s*\(.*\{\s*message\s*:\s*$') { return $true }
    if ($before -match '^\s*message\s*:\s*$' -and $previousTrimmed -match '(?:\bexpect(?:\.soft)?|\.poll)\s*\(.*\{$') { return $true }
    return [bool]($relPath -match ('[\\/]' + [regex]::Escape($script:syntheticFolder) + '[\\/]') -and $before -match '^\s*name\s*:\s*$')
}

function Test-TsRuleTesterSourcePosition([string]$before) {
    [bool]($script:TsFileUsesRuleTester -and $before -match '\bcode\s*:(?:(?!\b\w+\s*:).)*$')
}

function Test-TsSourceHasDataLiteral([string]$body) {
    $source = [regex]::Replace($body, '\\(.)', '$1')
    foreach ($inner in $tsQuotedLiteral.Matches($source)) {
        if (Test-TsLiteralBodyIsData -body $inner.Value.Substring(1, $inner.Value.Length - 2)) { return $true }
    }
    return $false
}

function Test-TsRuleTesterPosition([string]$before) {
    if (-not $script:TsFileUsesRuleTester) { return $false }
    if ($before -match '(?:\b(?:name|options|ecmaVersion|sourceType)\s*:.*|\.run\s*\(\s*)$') { return $true }
    if ($before -notmatch '^\s*const\s+(\w+)\s*=\s*$') { return $false }
    $scaffoldName = [regex]::Escape($Matches[1])
    return [bool]($script:TsFileText -match "(?:\+\s*$scaffoldName\b|\b$scaffoldName\s*\+)")
}

function Get-TsNumberFinding([string]$code) {
    $blanked = $tsQuotedLiteral.Replace($code, "''")
    $blanked = $tsRegexLiteral.Replace($blanked, '/re/')
    foreach ($m in $tsNumericLiteral.Matches($blanked)) {
        if (Test-TsNumberPositionIsAllowed -before $blanked.Substring(0, $m.Index)) { continue }
        $statusCode = $script:httpStatusLowest
        if ([int]::TryParse($m.Value, [ref]$statusCode) -and $statusCode -ge $script:httpStatusLowest -and $statusCode -le $script:httpStatusHighest -and $code -match '(?i)status') {
            return @{ Category = $script:httpStatusCategory; Disposition = $script:borrowDisposition }
        }
        return @{ Category = $script:magicNumberCategory; Disposition = $script:generateDisposition }
    }
}

function Test-TsNumberPositionIsAllowed([string]$before) {
    if (([regex]::Matches($before, '`')).Count % 2 -eq 1) { return $true }
    if ($before -match $tsStructuralLiteralPrefix) { return $true }
    if (Test-CopyIsPin -extension $script:typeScriptExtension -before $before) { return $true }
    return [bool]($script:TsFileUsesRuleTester -and $before -match '\b(?:ecmaVersion|options)\s*:.*$')
}

$generatedTarget = '(?:\b(?:const|let|var)\s+(?<name>\w+)|(?<![\w.])(?<name>\w+\.\w+))'
$generatedLocalPattern = "(?m)$generatedTarget\s*=\s*(?:await\s+)?(?:crypto\.)?(?:randomUUID\(\)|randomInt\(|$([regex]::Escape($script:guidGeneratorCall))|Generated\.New\w*\(|Random\.Shared\.Next)"

function Get-GeneratedLocalNameSet([string]$text, [Collections.Generic.HashSet[string]]$generatorNames) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($m in [regex]::Matches($text, $generatedLocalPattern)) { [void]$names.Add($m.Groups['name'].Value) }
    if ($generatorNames.Count -gt 0) {
        $callee = ($generatorNames | ForEach-Object { [regex]::Escape($_) }) -join '|'
        foreach ($m in [regex]::Matches($text, "(?m)$generatedTarget\s*(?::\s*[\w<>\[\]|\s]+)?=\s*(?:$callee)\s*\(")) {
            [void]$names.Add($m.Groups['name'].Value)
        }
    }
    return , $names
}

$script:RoutedNpmScopeCache = @{}
$script:npmrcFile = '.npmrc'
$script:npmRegistryKey = 'registry'
$script:publicNpmRegistry = 'registry.npmjs.org'
$script:generatorEntry = 'testing'

function Get-NearestNpmrc([string]$FullName, [string]$RepoRoot) {
    if ([string]::IsNullOrWhiteSpace($FullName) -or [string]::IsNullOrWhiteSpace($RepoRoot)) { return $null }
    $root = $RepoRoot.TrimEnd('\', '/')
    $dir = Split-Path -Parent $FullName
    while ($dir -and $dir.StartsWith($root, [StringComparison]::OrdinalIgnoreCase)) {
        $candidate = Join-Path $dir $script:npmrcFile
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
                if ($line -match ('^\s*(@[\w.-]+):' + $script:npmRegistryKey + '\s*=\s*(\S+)') -and $Matches[2] -notmatch [regex]::Escape($script:publicNpmRegistry)) { $Matches[1] }
            })
    }
    $script:RoutedNpmScopeCache[$Npmrc] = $scopes
    return $scopes
}

function Get-RepoRootFromRel([string]$FullName, [string]$Rel) {
    if ([string]::IsNullOrWhiteSpace($FullName) -or [string]::IsNullOrWhiteSpace($Rel) -or $FullName.Length -lt $Rel.Length) { return $null }
    $workspace = $FullName.Substring(0, $FullName.Length - $Rel.Length)
    return Join-Path $workspace ($Rel -split '[\\/]')[0]
}

function Get-TsGeneratorImportNameSet([string]$text, [string[]]$Scopes = @()) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    if (-not $Scopes.Count) { return , $names }
    $scopePattern = ($Scopes | ForEach-Object { [regex]::Escape($_) }) -join '|'
    foreach ($m in [regex]::Matches($text, "import\s*\{([^}]*)\}\s*from\s*['""](?:$scopePattern)/[\w.-]+/$([regex]::Escape($script:generatorEntry))['""]")) {
        foreach ($part in $m.Groups[1].Value -split ',') {
            $name = ($part -split '\s+as\s+')[-1].Trim()
            if ($name -match '^\w+$') { [void]$names.Add($name) }
        }
    }
    return , $names
}

function Search-CopyAssertionLine($repo, $relPath, $lineNum, $area, $raw) {
    $code = ConvertTo-CommentStrippedLine -line $raw
    $argument = [regex]::Match($code, '(?i)\.\s*(?:toHaveText|toContainText|ToHaveTextAsync|ToContainTextAsync)\s*\(\s*([A-Za-z_]\w*(?:\.\w+)?)\s*[,)]')
    if ($argument.Success -and $script:GeneratedLocalNames -and $script:GeneratedLocalNames.Contains($argument.Groups[1].Value)) {
        return
    }
    if ($code -match '(?i)\.\s*(toHaveText|toContainText|toHaveTitle|ToHaveTextAsync|ToContainTextAsync|ToHaveTitleAsync)\s*\(' -or
        $code -cmatch '\b(textContent|innerText)\b[^;]*\)\s*\.\s*(toBe|toEqual|toContain|toMatch)\s*\(' -or
        $code -cmatch '\bAssert\.(Equal|Contains|StartsWith|EndsWith)\s*\([^;]*\b(TextContentAsync|InnerTextAsync)\s*\(') {
        ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:selectionRule -category $script:copyAssertionCategory -disposition $script:assertIdDisposition -snippet $raw
        return
    }
    if ($code -match '(?i)\b(TextContentAsync|InnerTextAsync|InnerHTMLAsync|textContent|innerText|innerHTML)\s*\(\s*[$@]?["''](' + ($script:pageTextTargets -join '|') + ')["'']' -or
        $code -match '(?i)\blocator\s*\(\s*[$@]?["''](' + ($script:pageTextTargets -join '|') + ')["'']\s*\)\s*\.\s*(textContent|innerText|innerHTML|allInnerTexts|allTextContents|TextContentAsync|InnerTextAsync|InnerHTMLAsync|AllInnerTextsAsync|AllTextContentsAsync)\s*\(' -or
        $code -cmatch '\bpage\s*\.\s*(content|ContentAsync)\s*\(\s*\)') {
        ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:selectionRule -category $script:pageTextReadCategory -disposition $script:assertIdDisposition -snippet $raw
    }
}

function Get-LiteralDisposition([string]$literal, [bool]$isNumeric, [string]$relPath) {
    if ($relPath -match $katFilePattern) {
        if (-not $isNumeric -and $literal.Trim('"') -match $vectorLiteralPattern) {
            return @($script:knownAnswerCategory, $script:keepKatDisposition)
        }
        return @($script:cryptoTestCategory, $script:needsTriageDisposition)
    }
    if ($isNumeric) {
        return @($script:magicNumberCategory, $script:generateDisposition)
    }
    $inner = $literal.Trim('"').Trim()
    if ($inner -eq '') { return @($script:emptyStringCategory, $script:needsTriageDisposition) }
    if ($inner -eq '/') { return @($script:boundaryCategory, $script:keepBoundaryDisposition) }
    if ($inner -cmatch $script:odataOptionPattern -or $inner -cmatch $script:odataAnnotationPattern) {
        return @($script:odataNameCategory, $script:keepBoundaryDisposition)
    }
    if ($inner -match $prodIdentifierPattern) { return @($script:prodIdentifierCategory, $script:sutConstantDisposition) }
    if ($inner -match '^(https?://|[A-Za-z]+://)' -or $inner -cmatch $script:configKeyPattern) {
        return @($script:prodIdentifierCategory, $script:sutConstantDisposition)
    }
    if ($inner -match '^[0-9a-fA-F]{16,}$') { return @($script:hexVectorCategory, $script:keepKatDisposition) }
    return @($script:magicStringCategory, $script:generateDisposition)
}

$script:weakLocalNames = @('guid', 'uuid', 'id', 'ident', 'str', 's', 'n', 'num', 'number', 'value', 'val', 'v', 'x', 'y', 'z', 'i', 'random', 'rnd', 'rand',
    'test', 'temp', 'tmp', 'result', 'res', 'item', 'obj', 'o', 'data', 'd', 'thing', 'foo', 'bar', 'baz', 'dummy', 'stub', 'input', 'output', 'expected', 'actual')
$weakLocalNamePattern = '^(' + ($script:weakLocalNames -join '|') + ')\d*$'

$localDeclarationPattern = '^\s*(?:(?:private|internal|public|protected|static|readonly)\s+)*(?:(?:var|[A-Za-z_][\w.]*(?:<[^>]*>)?(?:\[\])?\??)\s+)?(\w+)\s*=(?![=>])'

$generatorMethodPattern = '^\s*(?:(?:public|internal|private|protected|static)\s+)+[\w<>?\[\],\s]+?\s+\w+\s*\([^)]*\)\s*=>'

$generatorCallPattern = [regex]::Escape($script:guidGeneratorCall) + '|Random\.Shared\.Next(?:Double)?\([^)]*\)'

$perFileGeneratorHeadPattern = '^\s*(?:(?:private|internal|public|protected|static)\s+)+[\w<>\[\]?,.]+\s+New[A-Z]\w*\s*\('
$perFileGeneratorPrimitivePattern = [regex]::Escape($script:guidGeneratorCall) + '|Random\.Shared\.|RandomNumberGenerator\.'
$generatedPassThroughPattern = '=>\s*Generated\.New[A-Z]\w*\s*\(\s*\)\s*;\s*$'

function Search-PerFileGenerator($repo, $relPath, $area, $lines) {
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ((ConvertTo-CommentStrippedLine -line $lines[$i]) -notmatch $perFileGeneratorHeadPattern) { continue }
        $body = Get-GeneratorBodyText -lines $lines -i $i
        if ($body -match $perFileGeneratorPrimitivePattern -or $body -match $generatedPassThroughPattern) {
            ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum ($i + 1) -area $area -ruleNum $script:testDataRule -category $script:perFileGeneratorCategory -disposition $script:moveToGeneratedDisposition -snippet $lines[$i]
        }
    }
}

function Get-GeneratorBodyText($lines, [int]$i) {
    $bodyLines = [Collections.Generic.List[string]]::new()
    $depth = 0
    $entered = $false
    for ($j = $i; $j -lt $lines.Count; $j++) {
        $code = ConvertTo-CommentStrippedLine -line $lines[$j]
        $bodyLines.Add($code)
        $structural = ConvertTo-LiteralBlankedLine -line $code
        $depth += ([regex]::Matches($structural, '\{')).Count - ([regex]::Matches($structural, '\}')).Count
        $entered = $entered -or $depth -gt 0
        $ended = if ($entered) { $depth -le 0 } else { $structural -match ';\s*$' }
        if ($ended) { break }
    }
    return $bodyLines -join "`n"
}

function Get-AttributeReferencedNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($attribute in [regex]::Matches($text, '(?m)^\s*\[\s*\w+\s*\(([^)]*)\)\s*\]')) {
        foreach ($identifier in [regex]::Matches($attribute.Groups[1].Value, '(?<![\w."])([A-Za-z_]\w*)')) {
            [void]$names.Add($identifier.Groups[1].Value)
        }
    }
    return , $names
}

function Get-DefaultParameterNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $signature = '(?m)^\s*(?:(?:public|internal|private|protected|static|override|virtual|sealed|async|partial|extern|new)\s+)+[\w<>\[\],.?]+\s+\w+\s*\(([^)]*)\)'
    foreach ($match in [regex]::Matches($text, $signature)) {
        foreach ($default in [regex]::Matches($match.Groups[1].Value, '=\s*([A-Za-z_]\w*)')) {
            [void]$names.Add($default.Groups[1].Value)
        }
    }
    return , $names
}

function Get-ConfigSchemaConstNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($line in ($text -split "`r?`n")) {
        foreach ($named in [regex]::Matches($line, '(?:Get|Set)EnvironmentVariable\s*\(\s*([A-Za-z_]\w*)\s*[,)]')) {
            [void]$names.Add($named.Groups[1].Value)
        }
        if ($line -notmatch 'EnvironmentSetting\.(?:Count|Percent|Text)\s*\(') { continue }
        foreach ($identifier in [regex]::Matches($line, '(?<![\w."])([A-Za-z_]\w*)')) {
            [void]$names.Add($identifier.Groups[1].Value)
        }
    }
    return , $names
}

function Get-PinnedLiteralLineSet([string[]]$lines) {
    $pinnedLines = [Collections.Generic.HashSet[int]]::new()
    $member = '[A-Z]\w*(?:\.\w+)+'
    $literal = '(?:"(?:\\.|[^"\\])*"|-?\d[\d_]*(?:\.\d+)?[dmfLuU]*)'
    $memberSource = "^(?:$member|\[\s*$member(?:\s*,\s*$member)*\s*,?\s*\])$"
    $literalSource = "^(?:$literal|\[\s*$literal(?:\s*,\s*$literal)*\s*,?\s*\])$"
    $pinnedLocals = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $literalLocals = [Collections.Generic.Dictionary[string, int[]]]::new([StringComparer]::Ordinal)

    foreach ($statement in @(Read-TestStatement -lines $lines)) {
        if ($statement.TestStart) {
            $pinnedLocals.Clear()
            $literalLocals.Clear()
            continue
        }
        if ($statement.Text -match '^(?:var|[\w.<>?\[\]]+)\s+(\w+)\s*=\s*(.+?)\s*;$') {
            Add-PinLocal -Name $Matches[1] -source $Matches[2] -span $statement.Span -pinnedLocals $pinnedLocals -literalLocals $literalLocals -memberSource $memberSource -literalSource $literalSource
            continue
        }
        foreach ($n in @(Get-PinnedAssertSpan -statement $statement -pinnedLocals $pinnedLocals -literalLocals $literalLocals -literalSource $literalSource)) { [void]$pinnedLines.Add($n) }
    }

    return , $pinnedLines
}

function Add-PinLocal([string]$name, [string]$source, [int[]]$span, $pinnedLocals, $literalLocals, [string]$memberSource, [string]$literalSource) {
    if ($source -match $memberSource) { [void]$pinnedLocals.Add($name) }
    elseif ($source -match $literalSource) { $literalLocals[$name] = $span }
}

function Get-PinnedAssertSpan($statement, $pinnedLocals, $literalLocals, [string]$literalSource) {
    if ($statement.Text -notmatch '^Assert\.Equal\s*(?:<[^>]*>)?\s*\(\s*(.+?)\s*,\s*(\w+)\s*\)\s*;$' -or
        -not $pinnedLocals.Contains($Matches[2])) { return @() }
    $expected = $Matches[1]
    if ($expected -match $literalSource) { return $statement.Span }
    if ($literalLocals.ContainsKey($expected)) { return $literalLocals[$expected] }
    return @()
}

function Read-TestStatement([string[]]$lines) {
    $statement = [Text.StringBuilder]::new()
    $statementStart = 0
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $code = (ConvertTo-CommentStrippedLine -line $lines[$i]).Trim()
        if ($code -match '^\[\s*(?:Fact|Theory)\b') {
            [void]$statement.Clear()
            [pscustomobject]@{ TestStart = $true; Text = $null; Span = [int[]]@() }
            continue
        }
        if ($code -eq '') { continue }
        if ($statement.Length -eq 0) { $statementStart = $i + 1 }
        [void]$statement.Append(' ').Append($code)
        if ($code -match ';$') {
            [pscustomobject]@{ TestStart = $false; Text = $statement.ToString().Trim(); Span = [int[]]($statementStart..($i + 1)) }
            [void]$statement.Clear()
        }
        elseif ($code -match '[{}]$') { [void]$statement.Clear() }
    }
}

$sqlReceiverPath = '[\w.?]*(?:(?:\[[^\]]*\]|\((?:[^()]|\([^()]*\))*\))[\w.?]*)*(?:[Ss]ql|CommandText)\b'
$sqlStatementOpening = '^[$@]{0,2}"\s*(?:' + ($script:sqlStatementLeads -join '|') + ')\s'

$urlReceiverPath =
    '[\w.?]*(?:(?:\[[^\]]*\]|\((?:[^()]|\([^()]*\))*\))[\w.?]*)*(?<!\w)(?:[Uu]rl|[Uu]ri|RequestUri)\b(?:\.\w+)*'

$playwrightSelectorCall =
    'Locator|QuerySelectorAsync|QuerySelectorAllAsync|WaitForSelectorAsync|' +
    'ClickAsync|DblClickAsync|FillAsync|TypeAsync|PressAsync|CheckAsync|UncheckAsync|' +
    'HoverAsync|FocusAsync|TapAsync|SelectOptionAsync|SetInputFilesAsync|' +
    'IsVisibleAsync|IsHiddenAsync|IsEnabledAsync|IsDisabledAsync|IsCheckedAsync|IsEditableAsync|' +
    'InnerTextAsync|InnerHTMLAsync|TextContentAsync|InputValueAsync|GetAttributeAsync|' +
    'EvalOnSelectorAsync|EvalOnSelectorAllAsync|DispatchEventAsync|ScrollIntoViewIfNeededAsync'

$routeLiteral = '[$@]{0,2}"(?:\*\*/|/|~/|\w+://|\{[A-Z]\w*(?:\.[A-Z]\w*)+\}[/?])(?:\\.|[^"\\])*"'
$routeArgumentCall =
    'GotoAsync|WaitForURLAsync|RouteAsync|UnrouteAsync|' +
    'GetAsync|GetStringAsync|GetByteArrayAsync|GetStreamAsync|GetFromJsonAsync|' +
    'PostAsync|PostAsJsonAsync|PutAsync|PutAsJsonAsync|PatchAsync|PatchAsJsonAsync|DeleteAsync|DeleteFromJsonAsync'

$browserScriptCall = 'EvaluateAsync|EvaluateHandleAsync|AddInitScriptAsync|WaitForFunctionAsync'
$browserScriptOpening = '(?:' + $browserScriptCall + ')\s*(?:<[^>]*>)?\s*\(\s*'

function Test-BrowserScriptBlock([string[]]$lines, [int]$start) {
    $opening = $lines[$start - 1]
    $previous = if ($start -ge 2) { $lines[$start - 2] }
    if ($opening -match ($browserScriptOpening + '[$@]*"')) { return $true }
    if ($opening -match '^\s*[$@]*"' -and $previous -match ($browserScriptOpening + '$')) { return $true }
    return $script:BrowserScriptConstNames -and
        $opening -match 'const\s+[\w.<>?\[\]]+\s+(\w+)\s*=\s*[$@]*"' -and
        $script:BrowserScriptConstNames.Contains($Matches[1])
}

function Get-BrowserScriptConstNameSet([string]$text) {
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($m in [regex]::Matches($text, $browserScriptOpening + '([A-Za-z_]\w*)\s*[,)]')) {
        [void]$names.Add($m.Groups[1].Value)
    }
    return , $names
}

function Get-ContractTextLineSet([string[]]$lines) {
    $contractLines = [Collections.Generic.HashSet[int]]::new()
    $literal = '[$@]{0,2}"(?:\\.|[^"\\])*"'
    $literalOnly = "^$literal(?:\s*\+\s*$literal)*$"
    $messageCandidates = [Collections.Generic.Dictionary[string, int[]]]::new([StringComparer]::Ordinal)

    foreach ($statement in @(Read-TestStatement -lines $lines)) {
        if ($statement.TestStart) {
            $messageCandidates.Clear()
            continue
        }
        $text = $statement.Text
        if ($text -match '^(?:(?:private|internal|public|protected|static)\s+)*const\s+string\s+(\w+)\s*=\s*(.+?)\s*;$') {
            Add-ContractConstant -Name $Matches[1] -Value $Matches[2] -span $statement.Span -contractLines $contractLines -messageCandidates $messageCandidates -literalOnly $literalOnly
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
    if ($name -cmatch 'Sql$' -and $value -cmatch $sqlStatementOpening) {
        foreach ($n in $span) { [void]$contractLines.Add($n) }
        return
    }
    $messageCandidates[$name] = $span
}

function Test-SqlLocalStatement([string]$text) {
    if ($text -notmatch '^(?:var|string)\s+(\w+)\s*=\s*(.+?)\s*;$') { return $false }
    $localName = $Matches[1]
    $localValue = $Matches[2]
    return [bool]($localName -cmatch 'Sql$' -and $localValue -cmatch $sqlStatementOpening)
}

function Get-MessageConstantSpan([string]$text, $messageCandidates) {
    if ($text -match '^Assert\.(?:True|False)\s*\(.+,\s*(\w+)\s*(?:\+[^,]*)?\)\s*;$' -and
        $messageCandidates.ContainsKey($Matches[1])) { return $messageCandidates[$Matches[1]] }
    return @()
}

function Get-SqlHelperName([string[]]$lines) {
    $direct = {
        param($parameterName, $body)
        $parameter = [regex]::Escape($parameterName)
        $parameterName -cmatch '^(?:sql|\w+Sql)$' -or
            $body -match "(?:[Ss]ql|CommandText)\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf)\s*\(\s*(?:[`$@]{0,2}""[^""]*\{\s*$parameter\s*\}[^""]*""|$parameter\b)"
    }
    Select-QualifyingHelper -helpers (Get-SingleStringParameterHelperTable -lines $lines) -direct $direct
}

function Get-SingleStringParameterHelperTable([string[]]$lines) {
    $helpers = @{}
    $declaration = '^\s*(?:(?:private|internal|public|protected|static|async)\s+)+[\w<>?\[\],\s]+?\s+(\w+)\s*\(([^)]*)\)\s*(=>|\{|$)'
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $code = ConvertTo-CommentStrippedLine -line $lines[$i]
        if ($code -notmatch $declaration) { continue }
        $name = $Matches[1]
        $stringParameters = [regex]::Matches($Matches[2], '\bstring\??\s+(\w+)')
        if ($stringParameters.Count -ne 1) { continue }
        $helpers[$name] = @{ Parameter = $stringParameters[0].Groups[1].Value; Body = Get-HelperBodyText -lines $lines -i $i -code $code }
    }
    return $helpers
}

function Get-HelperBodyText([string[]]$lines, [int]$i, [string]$code) {
    $body = [Text.StringBuilder]::new()
    [void]$body.Append($code.Substring($code.IndexOf(')') + 1))
    $depth = ([regex]::Matches($code, '\{')).Count - ([regex]::Matches($code, '\}')).Count
    $isExpression = $code -match '=>'
    $j = $i
    while (($isExpression -and $body.ToString() -notmatch ';') -or (-not $isExpression -and ($depth -gt 0 -or $j -eq $i))) {
        $j++
        if ($j -ge $lines.Count) { break }
        $next = ConvertTo-CommentStrippedLine -line $lines[$j]
        [void]$body.Append("`n").Append($next)
        if ($isExpression) { continue }
        if ($j -eq $i + 1 -and $code -notmatch '\{' -and $next -match '^\s*=>') { $isExpression = $true; continue }
        $depth += ([regex]::Matches($next, '\{')).Count - ([regex]::Matches($next, '\}')).Count
    }
    return $body.ToString()
}

function Select-QualifyingHelper($helpers, [scriptblock]$direct) {
    $qualified = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    $changed = $true
    while ($changed) {
        $changed = $false
        foreach ($name in @($helpers.Keys | Where-Object { -not $qualified.Contains($_) })) {
            $parameter = [regex]::Escape($helpers[$name].Parameter)
            $body = $helpers[$name].Body
            $forwards = @($qualified | Where-Object { $body -match "(?<![.\w])$([regex]::Escape($_))\s*\((?:[^()]|\([^()]*\))*\b$parameter\b" }).Count -gt 0
            if ($forwards -or (& $direct $helpers[$name].Parameter $body)) {
                [void]$qualified.Add($name)
                $changed = $true
            }
        }
    }
    $qualified
}

function Get-JsonPropertyHelperName([string[]]$lines) {
    $direct = { param($parameterName, $body) $body -match "(?:Try)?GetProperty\s*\(\s*$([regex]::Escape($parameterName))\b" }
    Select-QualifyingHelper -helpers (Get-SingleStringParameterHelperTable -lines $lines) -direct $direct
}

$constantsFilePattern = [regex]::Escape($script:csharpConstantsName + $script:csharpSourceExtension) + '$'
$script:ConstantsFileCache = @{}

function Test-ConstantsOnlyFile([string]$fullPath) {
    if ($script:ConstantsFileCache.ContainsKey($fullPath)) { return $script:ConstantsFileCache[$fullPath] }
    $verdict = $false
    $text = Read-GateFileText -Path $fullPath -ErrorAction SilentlyContinue
    if ($text) {
        $body = [regex]::Replace($text, '//[^\r\n]*', '')
        $body = [regex]::Replace($body, '/\*[\s\S]*?\*/', '')
        $isStaticClass = $body -match '\bstatic\s+(?:partial\s+)?class\b'
        $hasNonConstantMember = $body -match '\)\s*(?:=>|\{)' -or $body -match '\{\s*get\b' -or $body -match '\bevent\b'
        $verdict = $isStaticClass -and -not $hasNonConstantMember
    }
    $script:ConstantsFileCache[$fullPath] = $verdict
    return $verdict
}

$tsConstantsFilePattern = '(?i)(?:^|[\\/.-])' + [regex]::Escape($script:tsConstantsName) + '\.(?:tsx?|mts|cts)$'

function Test-TsConstantsOnlyFile([string]$fullPath) {
    if ($script:ConstantsFileCache.ContainsKey($fullPath)) { return $script:ConstantsFileCache[$fullPath] }
    $verdict = $false
    $text = Read-GateFileText -Path $fullPath -ErrorAction SilentlyContinue
    if ($text) {
        $body = [regex]::Replace($text, '/\*[\s\S]*?\*/', '')
        $body = [regex]::Replace($body, '(?m)//[^\r\n]*$', '')
        $body = [regex]::Replace($body, "'(?:\\.|[^'\\\r\n])*'|""(?:\\.|[^""\\\r\n])*""", "''")
        $body = [regex]::Replace($body, '(?ms)^\s*export\s+type\b.*?;', '')
        $body = [regex]::Replace($body, '(?m)^\s*import\b[^;]*;', '')
        $hasExportConst = $body -match '(?m)^\s*export\s+const\s+\w+'
        $hasNonConstant = $body -match '=>' -or $body -match '\bfunction\b' -or $body -match '\bclass\b' -or
            $body -match '\(' -or $body -match '`' -or $body -match '(?m)^\s*(?:export\s+)?(?:let|var)\b'
        $verdict = $hasExportConst -and -not $hasNonConstant
    }
    $script:ConstantsFileCache[$fullPath] = $verdict
    return $verdict
}

$pyConstantsFilePattern = '(?i)(?:^|[\\/])\w*' + [regex]::Escape($script:pyConstantsSuffix) + '\.py$'

function Test-PyConstantsOnlyFile([string]$fullPath) {
    if ($script:ConstantsFileCache.ContainsKey($fullPath)) { return $script:ConstantsFileCache[$fullPath] }
    $verdict = $false
    $text = Read-GateFileText -Path $fullPath -ErrorAction SilentlyContinue
    if ($text) {
        $body = [regex]::Replace($text, '"""[\s\S]*?"""|''''''[\s\S]*?''''''', "''")
        $body = [regex]::Replace($body, "'(?:\\.|[^'\\\r\n])*'|""(?:\\.|[^""\\\r\n])*""", "''")
        $body = [regex]::Replace($body, '(?m)#[^\r\n]*$', '')
        $body = [regex]::Replace($body, '(?m)^(?:from|import)\s[^\r\n]*$', '')
        $topLevel = @($body -split "`r?`n" | Where-Object { $_ -match '^\S' })
        $hasAssignment = @($topLevel | Where-Object { $_ -cmatch '^[A-Z_][A-Z0-9_]*\s*(?::[^=]+)?=' }).Count -gt 0
        $strayTopLevel = @($topLevel | Where-Object { $_ -cnotmatch '^(?:[A-Z_][A-Z0-9_]*\s*(?::[^=]+)?=|[)\]}])' }).Count -gt 0
        $hasNonConstant = $body -match '\b(?:def|class|lambda)\b' -or $body -match '\w\s*\('
        $verdict = $hasAssignment -and -not $strayTopLevel -and -not $hasNonConstant
    }
    $script:ConstantsFileCache[$fullPath] = $verdict
    return $verdict
}

function Test-OwnerConstantsFile([string]$Path, [string]$relPath) {
    switch -Regex ([IO.Path]::GetExtension($path)) {
        '^\.cs$' { return $relPath -match $constantsFilePattern -and (Test-ConstantsOnlyFile -fullPath $path) }
        '^\.(?:tsx?|mts|cts)$' { return $relPath -match $tsConstantsFilePattern -and (Test-TsConstantsOnlyFile -fullPath $path) }
        '^\.py$' { return $relPath -match $pyConstantsFilePattern -and (Test-PyConstantsOnlyFile -fullPath $path) }
        default { return $false }
    }
}

$generatorHeadsRhsPattern = '^(?:' + [regex]::Escape($script:guidGeneratorCall) + '|Random\.Shared\.Next(?:Double)?\([^)]*\))(?:\s*\.\w+\([^)]*\))*(?:\s*[-+*/%]\s*[\w.]+)*\s*[;,]?\s*$'

function Search-GeneratedValueLine($repo, $relPath, $lineNum, $area, $raw) {
    if ($script:RawStringInside -and $script:RawStringInside.Contains($lineNum)) { return }

    $code = ConvertTo-CommentStrippedLine -line $raw
    if ($code.Trim() -eq '') { return }

    $generators = [regex]::Matches($code, $generatorCallPattern)
    if ($generators.Count -eq 0) { return }
    if ($code -match $generatorMethodPattern) { return }

    $findings = if ($code -match $localDeclarationPattern) {
        @(Get-BoundGeneratorFinding -Name $Matches[1] -rhs $code.Substring($Matches[0].Length) -generatorCount $generators.Count)
    }
    else { @(@{ Category = $script:inlineGeneratedCategory; Disposition = $script:extractLocalDisposition }) }
    foreach ($finding in $findings) { ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $finding.Category -disposition $finding.Disposition -snippet $raw }
}

function Get-BoundGeneratorFinding([string]$name, [string]$rhs, [int]$generatorCount) {
    $headsRhs = $rhs.TrimStart() -match $generatorHeadsRhsPattern
    $inInterpolation = @([regex]::Matches($rhs, '\$@?"(?:[^"\\]|\\.)*"') | Where-Object { $_.Value -match $generatorCallPattern }).Count -gt 0
    if (-not ($headsRhs -or $inInterpolation)) { return @{ Category = $script:inlineGeneratedCategory; Disposition = $script:extractLocalDisposition } }
    if ($name -match $weakLocalNamePattern) { @{ Category = ($script:undescriptiveLocalCategory -f $name); Disposition = $script:renameLocalDisposition } }
    if ($generatorCount -gt 1 -and -not $inInterpolation) { @{ Category = $script:inlineGeneratedCategory; Disposition = $script:extractLocalDisposition } }
}

function Test-VerbatimStringClose([string]$text, [int]$from) {
    for ($i = $from; $i -lt $text.Length; $i++) {
        if ($text[$i] -ne '"') { continue }
        if ($i + 1 -lt $text.Length -and $text[$i + 1] -eq '"') { $i++; continue }
        return $true
    }
    return $false
}

function Get-VerbatimOpenMatch([string]$text) {
    foreach ($match in [regex]::Matches($text, '\$?@"|@\$"')) {
        $quotes = 0
        for ($i = 0; $i -lt $match.Index; $i++) {
            if ($text[$i] -eq '\') { $i++; continue }
            if ($text[$i] -eq '"') { $quotes++ }
        }

        if ($quotes % 2 -eq 0) { return $match }
    }

    return $null
}

function Get-RawStringMap($lines) {
    $map = @{
        Inside = [Collections.Generic.HashSet[int]]::new()
        Starts = [Collections.Generic.List[int]]::new()
        VerbatimStarts = [Collections.Generic.List[int]]::new()
        InRaw = $false
        InVerbatim = $false
    }
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($map.InVerbatim) {
            [void]$map.Inside.Add($i + 1)
            $map.InVerbatim = -not (Test-VerbatimStringClose -text $lines[$i] -from 0)
            continue
        }
        $fences = ([regex]::Matches($lines[$i], '"{3,}')).Count
        if ($fences -eq 0 -and -not $map.InRaw) { Step-VerbatimOpening -map $map -line $lines[$i] -lineNumber ($i + 1); continue }
        Step-RawFence -map $map -fences $fences -lineNumber ($i + 1)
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
    if ($map.InRaw) {
        [void]$map.Inside.Add($lineNumber)
        $map.InRaw = $fences % 2 -ne 1
        return
    }
    if ($fences -gt 0) { [void]$map.Starts.Add($lineNumber) }
    if ($fences % 2 -eq 1) {
        $map.InRaw = $true
        [void]$map.Inside.Add($lineNumber)
    }
}

function Test-InAssertMessageArgument([string]$statementPrefix) {
    if ($statementPrefix -eq '') { return $false }
    $call = [regex]::Matches($statementPrefix, 'Assert\.(?:True|False|SkipUnless|SkipWhen)\s*\(')
    if ($call.Count -eq 0) { return $false }
    $last = $call[$call.Count - 1]
    $depth = 1
    $commas = 0
    for ($i = $last.Index + $last.Length; $i -lt $statementPrefix.Length; $i++) {
        $ch = $statementPrefix[$i]
        if ($ch -eq '(') { $depth++ }
        elseif ($ch -eq ')') {
            $depth--
            if ($depth -le 0) { return $false }
        }
        elseif ($ch -eq ',' -and $depth -eq 1) { $commas++ }
    }
    return $commas -ge 1
}

function Test-InsideFrameworkAttribute([string]$statementPrefix) {
    $prefixLines = @($statementPrefix -split "`n")
    for ($k = $prefixLines.Count - 1; $k -ge 0; $k--) {
        if ($prefixLines[$k] -match $frameworkAttributePattern) {
            $opened = $prefixLines[$k..($prefixLines.Count - 1)] -join "`n"
            return ([regex]::Matches($opened, '\[').Count -gt [regex]::Matches($opened, '\]').Count)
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
    $isCSharp = $Extension -eq '.cs'
    $script:CurrentFileIsConstantsOnly = $isCSharp -and $Rel -match $constantsFilePattern -and (Test-ConstantsOnlyFile -fullPath $FullName)
    Initialize-CSharpNameState -Text $Text -Lines $Lines -isCSharp $isCSharp -sweeps ($isCSharp -and $SweepsTestData)
    $script:RawStringInside = $null
    if (-not $isCSharp) { return $null }
    $rawMap = Get-RawStringMap -lines $Lines
    $script:RawStringInside = $rawMap.Inside
    return $rawMap
}

function Initialize-TsFileState([string]$FullName, [string]$Extension, [string]$Rel, [string]$Text) {
    $script:TsPreviousCode = $null
    $script:TsFileUsesRuleTester = $Text -match '\bnew\s+RuleTester\s*\('
    $script:TsFileText = $Text
    $script:TsTestTitleAliases = @([regex]::Matches($Text, '\btest\s+as\s+([A-Za-z_$][\w$]*)') | ForEach-Object { $_.Groups[1].Value })
    $script:TsExpectDepth = 0
    $script:TsPreviousWasExpectMessage = $false
    $script:TsTemplateStack = [Collections.Generic.List[string]]::new()
    $script:CurrentFileIsTsConstantsOwner = ($script:scriptExtensions -contains $Extension) -and
        $Rel -match $tsConstantsFilePattern -and (Test-TsConstantsOnlyFile -fullPath $FullName)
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

function Search-TestLiteralLine($repo, $relPath, $lineNum, $area, $raw, [string]$statementPrefix, [string]$continuation) {
    if ((Test-ExemptLiteralLine -relPath $relPath -lineNum $lineNum) -or (Test-CompelledConstLine -Raw $raw -statementPrefix $statementPrefix)) { return }
    $code = ConvertTo-CommentStrippedLine -line $raw
    if ($code.Trim() -eq '') { return }
    $code = Get-SweepableCode -code $code -statementPrefix $statementPrefix -continuation $continuation
    if ($null -eq $code) { return }
    $isAttribute = $code -match '^\s*\['
    $withoutNameof = [regex]::Replace($code, ([regex]::Escape($script:nameofKeyword) + '\s*\([^)]*\)'), 'N')
    $withoutNameof = ConvertTo-LabelBlankedLine -withoutNameof $withoutNameof -statementPrefix $statementPrefix -continuation $continuation
    $withoutNameof = ConvertTo-HelperArgumentBlankedLine -withoutNameof $withoutNameof
    $withoutNameof = ConvertTo-WrappedLabelBlankedLine -withoutNameof $withoutNameof -statementPrefix $statementPrefix
    $withoutNameof = ConvertTo-ContractArgumentBlankedLine -withoutNameof $withoutNameof -statementPrefix $statementPrefix
    $findings = @(Get-TestStringLiteralFinding -withoutNameof $withoutNameof -isAttribute $isAttribute -relPath $relPath) + @(Get-TestNumberLiteralFinding -withoutNameof $withoutNameof -isAttribute $isAttribute -relPath $relPath)
    foreach ($finding in $findings) { ConvertTo-CodeStyleRow -repo $repo -relPath $relPath -lineNum $lineNum -area $area -ruleNum $script:testDataRule -category $finding.Category -disposition $finding.Disposition -snippet $raw }
}

function Test-ExemptLiteralLine($relPath, $lineNum) {
    if ($script:RawStringInside -and $script:RawStringInside.Contains($lineNum)) { return $true }
    if ($script:PinnedLiteralLines -and $script:PinnedLiteralLines.Contains($lineNum)) { return $true }
    if ($script:ContractTextLines -and $script:ContractTextLines.Contains($lineNum)) { return $true }
    return [bool]($relPath -match $constantsFilePattern -and $script:CurrentFileIsConstantsOnly)
}

function Test-CompelledConstLine($raw, $statementPrefix) {
    $constDeclaration = '(?:(?:private|internal|public|protected|static|readonly)\s+)*const\s+[\w.<>?\[\]]+\s+(\w+)\s*='
    if ($raw -match ('^\s*' + $constDeclaration)) {
        $name = $Matches[1]
        foreach ($names in @($script:AttributeReferencedNames, $script:DefaultParameterNames, $script:ConfigSchemaConstNames, $script:BrowserScriptConstNames)) {
            if ($names -and $names.Contains($name)) { return $true }
        }
    }
    return [bool]($script:BrowserScriptConstNames -and $script:BrowserScriptConstNames.Count -gt 0 -and
        $statementPrefix -match ($constDeclaration + '\s*$') -and $script:BrowserScriptConstNames.Contains($Matches[1]))
}

function Get-SweepableCode([string]$code, [string]$statementPrefix, [string]$continuation) {
    $code = [regex]::Replace($code, '"{3,}.*?"{3,}', 'R')
    if ($code -match '^\s*namespace\b') { return }
    $isUsingDeclaration = $code -match '^\s*using\s+(?:var\b|[\w.<>\[\],?]+\s+\w+\s*=)'
    if ($code -match '^\s*(?:global\s+)?using\b' -and -not $isUsingDeclaration) { return }
    if ($code -match $frameworkAttributePattern) { return }
    if (Test-InsideFrameworkAttribute -statementPrefix $statementPrefix) { return }

    if ($statementPrefix -match 'Assert\.Equal\s*(?:<[^>]*>)?\s*\(\s*$' -and
        $code -match '^\s*\[.*\]\s*,\s*$' -and
        $continuation -match '^\s*[A-Z]\w*(?:\.\w+)+\s*\)\s*;') {
        return
    }
    return $code
}

function ConvertTo-LabelBlankedLine {
    param([string]$withoutNameof, [string]$statementPrefix, [string]$continuation)
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        '(new\s+\w*Exception\s*\(\s*)\$@?"(?:[^"{}\\]|\\.|\{(?:[^{}"]|"(?:\\.|[^"\\])*")*\})*"',
        '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(new\s+\w*Exception\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(Columns\.Add\s*\(\s*)"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(Assert\.(?:True|False|SkipUnless|SkipWhen)\s*\(.*,\s*)[$@]{0,2}"(?:\\.|[^"\\])*"(?=\s*\)\s*;?\s*$)', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        '(Headers\.(?:Add|TryAddWithoutValidation|Remove|Contains)\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"',
        '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(Parameters\s*\[\s*)"@[^"]*"', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        '(Assert\.(?:Matches|DoesNotMatch)\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"',
        '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(Parameters\.Contains\s*\(\s*)"@[^"]*"', '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, "(Assert\.(?:Contains|DoesNotContain|StartsWith|EndsWith|Equal)\s*\()[`$@]{0,2}`"(?:\\.|[^`"\\])*`"(?=\s*,\s*$sqlReceiverPath)", '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, "($sqlReceiverPath\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf|LastIndexOf|Split)\s*\(\s*)[`$@]{0,2}`"(?:\\.|[^`"\\])*`"", '$1N')
    if ($statementPrefix -match 'Assert\.(?:Contains|DoesNotContain|StartsWith|EndsWith|Equal)\s*\(\s*$') {
        $wrappedLiteral = "^(\s*)[`$@]{0,2}`"(?:\\.|[^`"\\])*`""
        if ($withoutNameof -match "$wrappedLiteral(?=\s*,\s*$sqlReceiverPath)" -or
            ($withoutNameof -match "$wrappedLiteral\s*,\s*$" -and $continuation -match "^\s*$sqlReceiverPath\s*[,)]")) {
            $withoutNameof = [regex]::Replace($withoutNameof, $wrappedLiteral, '$1N')
        }
    }
    if ($statementPrefix -match '(?:[Ss]ql|CommandText)\s*$') {
        $withoutNameof = [regex]::Replace($withoutNameof, "^(\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf|LastIndexOf|Split)\s*\(\s*)[`$@]{0,2}`"(?:\\.|[^`"\\])*`"", '$1N')
    }
    return $withoutNameof
}

function ConvertTo-HelperArgumentBlankedLine {
    param([string]$withoutNameof)
    foreach ($helper in @(@($script:SqlHelperNames) + @($script:JsonPropertyHelperNames) | Where-Object { $_ })) {
        $withoutNameof = [regex]::Replace($withoutNameof, "((?<![.\w])$([regex]::Escape($helper))\s*\((?:[^()`"]|\([^()]*\))*?)[`$@]{0,2}`"(?:\\.|[^`"\\])*`"", '$1N')
    }
    return $withoutNameof
}

function ConvertTo-WrappedLabelBlankedLine {
    param([string]$withoutNameof, [string]$statementPrefix)
    $withoutNameof = [regex]::Replace($withoutNameof, '(ToString\s*\(\s*)"[^"]*"', '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(Assert\.Equal\s*\()"(?:\\.|[^"\\])*"(?=\s*,\s*[A-Z]\w*(?:\.\w+)+\s*\))', '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(\w*Exception\s+\w+\s*\([^)]*\)\s*=>\s*new\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(\w*Exception\s*\([^)]*\)\s*:\s*base\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    if ($statementPrefix -match 'Assert\.(?:True|False|SkipUnless|SkipWhen)\s*\(') {
        $withoutNameof = [regex]::Replace($withoutNameof, '^(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"(?=\s*\)\s*;?\s*$)', '$1N')
    }
    if (Test-InAssertMessageArgument -statementPrefix $statementPrefix) {
        $withoutNameof = [regex]::Replace(
            $withoutNameof,
            '^(\s*(?:\+\s*)?)[$@]{0,2}"(?:\\.|[^"\\])*"(?=\s*(?:\+\s*)?\)?\s*;?\s*$)',
            '$1N')
    }
    if ($statementPrefix -match 'new\s+\w*Exception\s*\(\s*$') {
        $withoutNameof = [regex]::Replace($withoutNameof, '^(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    }
    return $withoutNameof
}

function ConvertTo-ContractArgumentBlankedLine {
    param([string]$withoutNameof, [string]$statementPrefix)
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        "((?<!\w)(?:$playwrightSelectorCall)\s*\(\s*)[`$@]{0,2}`"(?:\\.|[^`"\\])*`"",
        '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        "((?<!\w)(?:$routeArgumentCall)\s*\(\s*)$routeLiteral",
        '$1N')
    if ($statementPrefix -match "(?<!\w)(?:$routeArgumentCall)\s*\(\s*$") {
        $withoutNameof = [regex]::Replace($withoutNameof, "^(\s*)$routeLiteral", '$1N')
    }
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        '(new\s+HttpRequestMessage\s*\(\s*[^,()]*,\s*)[$@]{0,2}"(?:\\.|[^"\\])*"',
        '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof, '(ToHaveURLAsync\s*\(\s*(?:new\s+Regex\s*\(\s*)?)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof, '(' + $browserScriptOpening + ')[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    if ($statementPrefix -match ($browserScriptOpening + '$')) {
        $withoutNameof = [regex]::Replace($withoutNameof, '^(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    }
    $withoutNameof = [regex]::Replace(
        $withoutNameof, '((?:Try)?GetProperty\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '(AddWithValue\s*\(\s*)"@[^"]*"', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof, '((?:Get|Set)EnvironmentVariable\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof, '(ToHaveAttributeAsync\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        '(EnvironmentSetting\.(?:Count|Percent|Text)\s*\(\s*)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        '((?:Replace|Split|Join|Trim|TrimStart|TrimEnd|Concat)\s*\(\s*)"[^A-Za-z0-9"]*"',
        '$1N')
    $withoutNameof = [regex]::Replace($withoutNameof, '^(\s*case\s+)[$@]{0,2}"(?:\\.|[^"\\])*"', '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof, '[$@]{0,2}"#[\w-]+"', 'N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof, '[$@]{0,2}"\[id[\^$*~|]?=[^"\]]*\]"', 'N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        "(Assert\.(?:Contains|DoesNotContain|StartsWith|EndsWith|Equal)\s*\()[`$@]{0,2}`"(?:\\.|[^`"\\])*`"(?=\s*,\s*$urlReceiverPath)",
        '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        '(Assert\.(?:Equal|Contains|DoesNotContain|StartsWith|EndsWith)\s*\()[$@]{0,2}"(?:\\.|[^"\\])*"(?=\s*,\s*new\s+Uri\s*\()',
        '$1N')
    $withoutNameof = [regex]::Replace(
        $withoutNameof,
        "($urlReceiverPath\s*\??\.\s*(?:Contains|StartsWith|EndsWith|IndexOf|LastIndexOf|Split)\s*\(\s*)[`$@]{0,2}`"(?:\\.|[^`"\\])*`"",
        '$1N')
    return $withoutNameof
}

function Get-TestStringLiteralFinding([string]$withoutNameof, [bool]$isAttribute, [string]$relPath) {
    foreach ($m in (Get-CodeLiteral -code $withoutNameof)) {
        if ($m.Value -match $generatorCallPattern) { continue }
        if ($isAttribute -and $m.Value -match '\{\d+\}') { continue }
        if (Test-GlueLiteral -withoutNameof $withoutNameof -m $m) { continue }
        ConvertTo-LiteralFinding -disp (Get-LiteralDisposition -literal $m.Value -isNumeric $false -relPath $relPath) -isAttribute $isAttribute
    }
}

function Test-GlueLiteral([string]$withoutNameof, $m) {
    $withoutHoles = $m.Value
    for ($stripped = [regex]::Replace($withoutHoles, '\{[^{}]*\}', ''); $stripped -ne $withoutHoles; $stripped = [regex]::Replace($withoutHoles, '\{[^{}]*\}', '')) {
        $withoutHoles = $stripped
    }
    if ($withoutHoles -match '[A-Za-z0-9]') { return $false }
    $isInterpolated = $m.Index -gt 0 -and $withoutNameof[$m.Index - 1] -eq '$'
    return [bool]($isInterpolated -or $withoutNameof.Substring(0, $m.Index) -match '\+\s*$' -or
        $withoutNameof.Substring($m.Index + $m.Length) -match '^\s*\+')
}

function ConvertTo-LiteralFinding($disp, [bool]$isAttribute) {
    if ($disp[1] -like 'keep-*') { return }
    $cat = if ($isAttribute) { ($script:inlineDataCategory -f $disp[0]) } else { $disp[0] }
    @{ Category = $cat; Disposition = $disp[1] }
}

function Get-TestNumberLiteralFinding([string]$withoutNameof, [bool]$isAttribute, [string]$relPath) {
    $noStr = ConvertTo-LiteralBlankedLine -line $withoutNameof
    foreach ($m in [regex]::Matches($noStr, '(?<![\w.])-?\d+(?:\.\d+)?[dmfLu]?(?![\w.])')) {
        ConvertTo-LiteralFinding -disp (Get-LiteralDisposition -literal $m.Value -isNumeric $true -relPath $relPath) -isAttribute $isAttribute
    }
}

$script:copyScanExtensions = @($script:csharpSourceExtension, $script:pythonModuleExtension) + $script:scriptExtensions
$copyHole = [string][char]0
$script:copyMinimumLength = 6
$moduleSpecifierPrefix = '(?:\bfrom|\bimport|\brequire\s*\(|\bvi\.(?:mock|doMock|importActual)\s*\(|\bjest\.mock\s*\(|\bdeclare\s+module)\s*$'

function Get-CopyScanArea([string]$relPath) {
    if ($relPath -match '\.py$') {
        if ($relPath -match '\\tests?\\' -or $relPath -match '(^|\\)(test_\w+|\w+_test|conftest)\.py$') {
            return $script:scanUnitArea
        }
        return 'prod'
    }
    return Get-ScanArea -RelativePath $relPath
}

function Test-CopyCandidate([string]$text) {
    $fixed = $text.Replace($copyHole, '')
    return $fixed.Length -ge $script:copyMinimumLength -and $fixed -match '[A-Za-z]' -and $fixed -notmatch '^__\w+__$'
}

function ConvertTo-CopyLiteral([int]$line, [int]$column, [int]$length, [string]$text) {
    return [pscustomobject]@{ Line = $line; Column = $column; Length = $length; Text = $text }
}

function Get-CSharpCopyLiteral($lines) {
    $rawInside = (Get-RawStringMap -lines $lines).Inside
    for ($i = 0; $i -lt $lines.Count; $i++) {
        if ($rawInside.Contains($i + 1) -or $lines[$i] -match '"{3,}') { continue }
        $code = ConvertTo-CommentStrippedLine -line $lines[$i]
        foreach ($literal in (Get-CodeLiteral -code $code)) {
            $index = $literal.Index
            $interpolated = ($index -gt 0 -and $code[$index - 1] -eq '$') -or
                ($index -gt 1 -and $code[$index - 2] -eq '$' -and $code[$index - 1] -eq '@')
            $body = $literal.Value.Substring(1, $literal.Value.Length - 2)
            if ($interpolated) {
                $body = [regex]::Replace($body, '(?<!\{)\{(?!\{)(?:[^{}]|\{[^{}]*\})*\}', $copyHole)
            }
            ConvertTo-CopyLiteral -line ($i + 1) -column $index -length $literal.Length -text $body
        }
    }
}

function Get-TsCopyLiteral([string]$text) {
    $pos = @{ Line = 1; LineStart = 0 }
    $i = 0
    $n = $text.Length
    while ($i -lt $n) {
        $c = $text[$i]
        if ($c -eq "`n") { $pos.Line++; $pos.LineStart = $i + 1; $i++; continue }
        if ($c -eq '/' -and $i + 1 -lt $n -and ($text[$i + 1] -eq '/' -or $text[$i + 1] -eq '*')) {
            $i = Skip-TsComment -text $text -i $i -pos $pos
            if ($i -lt 0) { break }
            continue
        }
        if ($c -ne "'" -and $c -ne '"' -and $c -ne '`') { $i++; continue }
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
    if ($read.Closed -and -not $read.SpansLines -and $prefix -notmatch $moduleSpecifierPrefix) {
        $literal = ConvertTo-CopyLiteral -line $startLine -column $column -length ($read.End - $i + 1) -text $read.Body
    }
    $next = if ($read.Closed) { $read.End + 1 } else { $read.End }
    return @{ Next = $next; Literal = $literal }
}

function Skip-TsComment([string]$text, [int]$i, $pos) {
    if ($text[$i + 1] -eq '/') { return $text.IndexOf("`n", $i) }
    $end = $text.IndexOf('*/', $i + 2)
    if ($end -lt 0) { return -1 }
    for ($k = $i; $k -lt $end; $k++) {
        if ($text[$k] -eq "`n") { $pos.Line++; $pos.LineStart = $k + 1 }
    }
    return $end + 2
}

function Read-TsLiteral([string]$text, [int]$i, $pos) {
    $c = $text[$i]
    $n = $text.Length
    $body = [Text.StringBuilder]::new()
    $j = $i + 1
    $closed = $false
    $spansLines = $false
    while ($j -lt $n) {
        $ch = $text[$j]
        if ($ch -eq '\' -and $j + 1 -lt $n) {
            [void]$body.Append($ch).Append($text[$j + 1])
            $j += 2
            continue
        }
        if ($ch -eq "`n") {
            if ($c -ne '`') { break }
            $spansLines = $true
            $pos.Line++
            $pos.LineStart = $j + 1
        }
        if ($ch -eq $c) { $closed = $true; break }
        if ($c -eq '`' -and $ch -eq '$' -and $j + 1 -lt $n -and $text[$j + 1] -eq '{') {
            $lineBefore = $pos.Line
            $j = Skip-TemplateHole -text $text -j ($j + 2) -pos $pos
            $spansLines = $spansLines -or $pos.Line -ne $lineBefore
            [void]$body.Append($copyHole)
            continue
        }
        [void]$body.Append($ch)
        $j++
    }
    return @{ End = $j; Closed = $closed; SpansLines = $spansLines; Body = $body.ToString() }
}

function Skip-TemplateHole([string]$text, [int]$j, $pos) {
    $depth = 1
    while ($j -lt $text.Length -and $depth -gt 0) {
        $h = $text[$j]
        if ($h -eq '{') { $depth++ }
        elseif ($h -eq '}') { $depth-- }
        elseif ($h -eq "`n") { $pos.Line++; $pos.LineStart = $j + 1 }
        $j++
    }
    return $j
}

function Get-PyCopyLiteral([string]$text) {
    $pos = @{ Line = 1; LineStart = 0 }
    $i = 0
    $n = $text.Length
    while ($i -lt $n) {
        $c = $text[$i]
        if ($c -eq "`n") { $pos.Line++; $pos.LineStart = $i + 1; $i++; continue }
        if ($c -eq '#') {
            $i = $text.IndexOf("`n", $i)
            if ($i -lt 0) { break }
            continue
        }
        if ($c -ne "'" -and $c -ne '"') { $i++; continue }
        $step = Read-PyCopyLiteral -text $text -i $i -pos $pos
        if ($step.Next -lt 0) { break }
        if ($step.Literal) { $step.Literal }
        $i = $step.Next
    }
}

function Read-PyCopyLiteral([string]$text, [int]$i, $pos) {
    $c = $text[$i]
    $column = $i - $pos.LineStart
    if ($i + 2 -lt $text.Length -and $text[$i + 1] -eq $c -and $text[$i + 2] -eq $c) {
        $end = $text.IndexOf([string]::new($c, 3), $i + 3)
        if ($end -lt 0) { return @{ Next = -1; Literal = $null } }
        return @{ Next = $end + 3; Literal = (Read-PyTripleLiteral -text $text -i $i -end $end -column $column -pos $pos) }
    }
    $read = Read-PyLiteral -text $text -i $i -isFormatted (Test-PyFormattedPrefix -text $text -i $i -lineStart $pos.LineStart)
    if (-not $read.Closed) { return @{ Next = $read.End; Literal = $null } }
    return @{ Next = $read.End + 1; Literal = (ConvertTo-CopyLiteral -line $pos.Line -column $column -length ($read.End - $i + 1) -text $read.Body) }
}

function Test-PyFormattedPrefix([string]$text, [int]$i, [int]$lineStart) {
    $p = $i - 1
    while ($p -ge $lineStart -and $i - $p -le 2 -and $text[$p] -match '[rRbBfFuU]') { $p-- }
    return $text.Substring($p + 1, $i - $p - 1) -match '[fF]'
}

function Read-PyTripleLiteral([string]$text, [int]$i, [int]$end, [int]$column, $pos) {
    $body = $text.Substring($i + 3, $end - $i - 3)
    if (-not $body.Contains("`n")) { return ConvertTo-CopyLiteral -line $pos.Line -column $column -length ($end - $i + 3) -text $body }
    for ($k = $i; $k -lt $end; $k++) {
        if ($text[$k] -eq "`n") { $pos.Line++; $pos.LineStart = $k + 1 }
    }
}

function Read-PyLiteral([string]$text, [int]$i, [bool]$isFormatted) {
    $c = $text[$i]
    $n = $text.Length
    $body = [Text.StringBuilder]::new()
    $j = $i + 1
    $closed = $false
    while ($j -lt $n -and $text[$j] -ne "`n") {
        $ch = $text[$j]
        if ($ch -eq '\' -and $j + 1 -lt $n) {
            [void]$body.Append($ch).Append($text[$j + 1])
            $j += 2
            continue
        }
        if ($ch -eq $c) { $closed = $true; break }
        if (-not $isFormatted -or $ch -ne '{') {
            [void]$body.Append($ch)
            $j++
            continue
        }
        if ($j + 1 -lt $n -and $text[$j + 1] -eq '{') {
            [void]$body.Append('{{')
            $j += 2
            continue
        }
        $j = Skip-PyFormatHole -text $text -j ($j + 1)
        [void]$body.Append($copyHole)
    }
    return @{ End = $j; Closed = $closed; Body = $body.ToString() }
}

function Skip-PyFormatHole([string]$text, [int]$j) {
    $depth = 1
    while ($j -lt $text.Length -and $depth -gt 0 -and $text[$j] -ne "`n") {
        if ($text[$j] -eq '{') { $depth++ }
        elseif ($text[$j] -eq '}') { $depth-- }
        $j++
    }
    return $j
}

function Get-CopyLiteral([string]$Path, [string]$text, $lines) {
    switch ([IO.Path]::GetExtension($path)) {
        '.cs' { return Get-CSharpCopyLiteral -lines $lines }
        '.py' { return Get-PyCopyLiteral -text $text }
        default { return Get-TsCopyLiteral -text $text }
    }
}

$copyConstantPath = @{
    '.cs' = '[A-Z]\w*(?:\.\w+)+'
    '.ts' = '(?:[A-Z][A-Z0-9_]*|[A-Z]\w*(?:\.\w+)+)'
    '.py' = '(?:_?[A-Z][A-Z0-9_]*|\w+\._?[A-Z][A-Z0-9_]*)'
}
foreach ($tsVariant in $script:scriptExtensions) { $copyConstantPath[$tsVariant] = $copyConstantPath[$script:typeScriptExtension] }

$typeofComparison = '\btypeof\s+[\w$.?\[\]]+\s*[!=]==?\s*$'

$pyQuotedLiteral = [regex]::new('"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*''')
$script:testNumberPattern = [regex]::new('(?<![\w.])-?\d[\d_]*(?:\.\d+)?(?![\w.])')
$script:fixtureLineBreak = "`n"

function Get-FixtureNumberLine([string]$Body, $QuotedPattern) {
    $lines = $Body.Replace($copyHole, ' ').Split($script:fixtureLineBreak)
    for ($i = 0; $i -lt $lines.Count; $i++) {
        $found = $script:testNumberPattern.Match($QuotedPattern.Replace($lines[$i], "''"))
        if ($found.Success) { [pscustomobject]@{ Offset = $i; Value = $found.Value } }
    }
}
$pyAdjacentLiterals = '(?:[rbuRBUfF]{0,2}(?:"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'')\s*)*'
$pyArgnamesBefore = '(?:[rbuRBU]{0,2}(?:"(?:\\.|[^"\\])*"|''(?:\\.|[^''\\])*'')\s*,\s*)*'

function Get-PyStatementPrefix([string[]]$lines, [int]$lineNumber, [string]$before) {
    $accumulated = $before.Trim()
    $earliest = [Math]::Max(0, $lineNumber - 41)
    for ($k = $lineNumber - 2; $k -ge $earliest; $k--) {
        $accumulated = $lines[$k].Trim() + ' ' + $accumulated
        $code = $pyQuotedLiteral.Replace($accumulated, "''")
        $depth = ([regex]::Matches($code, '[(\[{]')).Count - ([regex]::Matches($code, '[)\]}]')).Count
        if ($depth -gt 0 -and $lines[$k].Trim() -notmatch '^[)\]}]') { return $accumulated }
    }
    return $null
}

function Test-PyAssertMessage([string]$before) {
    if ($before -notmatch '\bassert\b(?<condition>.*),\s*[rbuRBUfF]{0,2}$') { return $false }
    $depth = 0
    foreach ($character in $pyQuotedLiteral.Replace($Matches['condition'], "''").ToCharArray()) {
        if ('([{'.Contains($character)) { $depth++ }
        elseif (')]}'.Contains($character)) { $depth-- }
        if ($depth -lt 0) { return $false }
    }
    return $depth -eq 0
}

function Test-CopyIsPin([string]$extension, [string]$before, [string]$after) {
    $constant = $copyConstantPath[$extension]
    switch ($extension) {
        '.cs' {
            return ($before -cmatch 'Assert\.Equal\s*\(\s*[$@]*$' -and $after -cmatch "^\s*,\s*$constant\s*\)") -or
                ($before -cmatch 'Assert\.Equal\s*\(\s*\[[^\]]*$' -and $after -cmatch "^[^\]]*\]\s*,\s*$constant\s*\)")
        }
        '.py' {
            $quotePrefix = '[rbuRBUfF]{0,2}$'
            return ($before -cmatch "\bassert\s+$constant\s*==\s*$quotePrefix") -or
                ($before -cmatch "\bassert\s+[rbuRBU]{0,2}$" -and $after -cmatch "^\s*==\s*$constant\s*(?:,|$)") -or
                ($before -cmatch "\bassert\s+$constant\s*==\s*[(\[{].*$quotePrefix") -or
                ($before -cmatch "\bassert\s+\(\s*$constant(?:\s*,\s*$constant)*\s*,?\s*\)\s*==\s*[(\[{].*$quotePrefix") -or
                ($before -match "(?:\bassert|\(|\bany\s*\()\s*(?:not\s+)?$quotePrefix" -and $after -match '^\s*(?:not\s+)?in\s+[\w.\[\]]*(?:sql|statement)\w*\b') -or
                ($before -match ('\.(?:execute|executemany|fetch|fetchrow|fetchval)\s*\(\s*' + $pyAdjacentLiterals + $quotePrefix)) -or
                ($before -match ("@pytest\.mark\.parametrize\s*\(\s*(?:[(\[]\s*" + $pyArgnamesBefore + ")?$quotePrefix")) -or
                ($before -match ("\b(?:ids?|match)\s*=\s*(?:[(\[]\s*" + $pyArgnamesBefore + ")?$quotePrefix")) -or
                (Test-PyAssertMessage $before) -or
                ($after -match '^\s*:(?!=)') -or
                ($before -match "\.get\s*\(\s*$quotePrefix") -or
                ($before -match "\b(?:getattr|setattr|delattr|hasattr)\s*\(\s*[^,()]+,\s*$quotePrefix") -or
                ($before -match "\bmonkeypatch\.(?:setenv|delenv)\s*\(\s*$quotePrefix") -or
                ($before -match "\b(?:patch(?:\.object)?|monkeypatch\.(?:setattr|delattr))\s*\(\s*(?:[^,()]+,\s*)?$quotePrefix") -or
                ($before -match "[\w)\]]\s*\[\s*$quotePrefix" -and $after -match '^\s*\]')
        }
        default {
            return $before -cmatch "expect\(\s*$constant\s*\)\s*\.\s*(?:toBe|toEqual|toStrictEqual)\s*\(\s*$" -or
                $before -cmatch $typeofComparison
        }
    }
}

function Invoke-CopiedProductionTextScan([object[]]$Files) {
    $read = @(foreach ($entry in $Files) { if ($entry.Text) { Read-CopyScanFile -entry $entry } })
    $productionText = Get-ProductionTextIndex -productionFiles @($read | Where-Object { $_.Area -eq 'prod' })
    foreach ($testFile in @($read | Where-Object { $_.Area -ne 'prod' })) {
        Get-CopiedTextRow -testFile $testFile -Index $productionText[$testFile.Repo]
    }
}

function Read-CopyScanFile($entry) {
    $text = $entry.Text -replace "`r`n", "`n"
    $lines = $text -split "`n"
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
    $pinnedLines = if ($testFile.File.Extension -eq '.cs') { Get-PinnedLiteralLineSet -lines $testFile.Lines } else { $null }
    foreach ($literal in $testFile.Literals) {
        if (-not (Test-CopiedTestLiteral -literal $literal -pinnedLines $pinnedLines -Index $index)) { continue }
        $lineText = $testFile.Lines[$literal.Line - 1]
        if (Test-CopyExcused -testFile $testFile -literal $literal -lineText $lineText) { continue }
        ConvertTo-CodeStyleRow -repo $testFile.Repo -relPath $testFile.Rel -lineNum $literal.Line -area $testFile.Area -ruleNum $script:testDataRule -category $script:copiedProductionCategory -disposition $script:borrowDisposition -snippet $lineText
    }
}

function Test-CopiedTestLiteral($literal, $pinnedLines, $index) {
    if (-not (Test-CopyCandidate -text $literal.Text)) { return $false }
    if ($pinnedLines -and $pinnedLines.Contains($literal.Line)) { return $false }
    return [bool](Test-CopiedLiteral -Index $index -text $literal.Text)
}

function Add-ProductionLiteral {
    param([Parameter(Mandatory)]$index, [Parameter(Mandatory, ValueFromPipeline)]$literal)
    process {
        if (-not (Test-CopyCandidate -text $literal.Text)) { return }
        if (-not $index.Exact.Add($literal.Text) -or -not $literal.Text.Contains($copyHole)) { return }
        $segments = $literal.Text.Split($copyHole)
        $anchor = ($segments | Sort-Object Length -Descending | Select-Object -First 1)
        $pattern = '^' + (($segments | ForEach-Object { [regex]::Escape($_) }) -join '.+') + '$'
        $index.Patterns.Add([pscustomobject]@{ Anchor = $anchor; Regex = [regex]::new($pattern) })
    }
}

function Test-CopiedLiteral($index, [string]$text) {
    if ($index.Exact.Contains($text)) { return $true }
    if ($text.Contains($copyHole)) { return $false }
    foreach ($template in $index.Patterns) {
        if ($text.Contains($template.Anchor) -and $template.Regex.IsMatch($text)) { return $true }
    }
    return $false
}

function Test-CopyExcused($testFile, $literal, [string]$lineText) {
    $extension = $testFile.File.Extension
    if ($extension -eq '.cs' -and $lineText -match $frameworkAttributePattern) { return $true }
    if ($extension -eq '.py' -and $lineText.Trim() -match '^[rbuRBU]{0,2}("""|'''''').*("""|'''''')$') { return $true }
    $before = $lineText.Substring(0, [Math]::Min($literal.Column, $lineText.Length))
    if ($extension -in $script:scriptExtensions -and $before -match '\b(?:test|it|describe)(?:\.\w+)*\s*\(\s*$') { return $true }
    $after = $lineText.Substring([Math]::Min($literal.Column + $literal.Length, $lineText.Length))
    if (Test-CopyIsPin -extension $extension -before $before -after $after) { return $true }
    if ($extension -ne '.py') { return $false }
    $statementPrefix = Get-PyStatementPrefix -lines $testFile.Lines -lineNumber $literal.Line -before $before
    return [bool]($statementPrefix -and (Test-CopyIsPin -extension '.py' -before $statementPrefix -after $after))
}

function Get-PyTestLiteral([string]$text) {
    $pos = @{ Line = 1; LineStart = 0 }
    $i = 0
    while ($i -lt $text.Length) {
        $c = $text[$i]
        if ($c -eq "`n") { $pos.Line++; $pos.LineStart = $i + 1; $i++; continue }
        if ($c -eq '#') {
            $i = $text.IndexOf("`n", $i)
            if ($i -lt 0) { break }
            continue
        }
        if ($c -ne "'" -and $c -ne '"') { $i++; continue }
        $step = Read-PyTestLiteral -text $text -i $i -pos $pos
        if ($step.Next -lt 0) { break }
        if ($step.Literal) { $step.Literal }
        $i = $step.Next
    }
}

function Read-PyTestLiteral([string]$text, [int]$i, $pos) {
    $c = $text[$i]
    $line = $pos.Line
    $column = $i - $pos.LineStart
    if ($i + 2 -lt $text.Length -and $text[$i + 1] -eq $c -and $text[$i + 2] -eq $c) {
        $end = $text.IndexOf([string]::new($c, 3), $i + 3)
        if ($end -lt 0) { return @{ Next = -1; Literal = $null } }
        $body = $text.Substring($i + 3, $end - $i - 3)
        for ($k = $i; $k -lt $end; $k++) {
            if ($text[$k] -eq "`n") { $pos.Line++; $pos.LineStart = $k + 1 }
        }
        $lastLine = $pos.Line
        return @{ Next = $end + 3; Literal = [pscustomobject]@{ Line = $line; LastLine = $lastLine; Column = $column; Text = $body; Triple = $true } }
    }
    $read = Read-PyLiteral -text $text -i $i -isFormatted (Test-PyFormattedPrefix -text $text -i $i -lineStart $pos.LineStart)
    if (-not $read.Closed) { return @{ Next = $read.End; Literal = $null } }
    return @{ Next = $read.End + 1; Literal = [pscustomobject]@{ Line = $line; LastLine = $line; Column = $column; Text = $read.Body; Triple = $false } }
}

function Test-PyDocstring([string[]]$lines, $literal) {
    if (-not $literal.Triple) { return $false }
    if ($lines[$literal.Line - 1].Substring(0, $literal.Column).Trim() -notmatch '^[rbuRBU]{0,2}$') { return $false }
    for ($k = $literal.Line - 2; $k -ge 0; $k--) {
        $code = $lines[$k].Trim()
        if ($code -eq '' -or $code.StartsWith('#')) { continue }
        return [bool]($code -match '^(?:async\s+def|def|class)\b.*:$' -or $code -match '^\)\s*(?:->.*)?:$')
    }
    return $true
}

function Test-PyStructuralLiteral([string]$prefix, [string]$after) {
    $quotePrefix = '[rbuRBUfF]{0,2}$'
    $constant = $copyConstantPath['.py']
    if (Test-PyAssertMessage $prefix) { return $true }
    if ($prefix -match ("@pytest\.mark\.parametrize\s*\(\s*(?:[(\[]\s*" + $pyArgnamesBefore + ")?$quotePrefix")) { return $true }
    if ($prefix -match ("\bids\s*=\s*(?:[(\[]\s*" + $pyArgnamesBefore + ")?$quotePrefix")) { return $true }
    if ($prefix -match "\b(?:getattr|setattr|delattr|hasattr)\s*\(\s*[^,()]+,\s*$quotePrefix") { return $true }
    if ($prefix -match "\b(?:patch\.object|monkeypatch\.(?:setattr|delattr))\s*\(\s*[^,()]+,\s*$quotePrefix") { return $true }
    return ($prefix -cmatch "\bassert\s+$constant\s*==\s*$quotePrefix") -or
        ($prefix -cmatch "\bassert\s+[rbuRBU]{0,2}$" -and $after -cmatch "^\s*==\s*$constant\s*(?:,|$)")
}

function Test-PyDataLiteral($Literal, [string[]]$Lines, [string]$LineText) {
    if (-not (Test-TsLiteralBodyIsData -body $Literal.Text.Replace($copyHole, ''))) { return $false }
    $before = $LineText.Substring(0, [Math]::Min($Literal.Column, $LineText.Length))
    $prefix = Get-PyStatementPrefix -lines $Lines -lineNumber $Literal.Line -before $before
    if (-not $prefix) { $prefix = $before }
    $afterStart = [Math]::Min($LineText.Length, $Literal.Column + $Literal.Text.Length + 2)
    return -not (Test-PyStructuralLiteral -prefix $prefix -after $LineText.Substring($afterStart))
}

function Search-PyTestLiteral($Repo, [string]$Rel, [string]$Area, [string[]]$Lines) {
    $tripleLines = [Collections.Generic.HashSet[int]]::new()
    foreach ($literal in @(Get-PyTestLiteral -text ($Lines -join "`n"))) {
        if ($literal.Triple) { foreach ($n in $literal.Line..$literal.LastLine) { [void]$tripleLines.Add($n) } }
        if (Test-PyDocstring -lines $Lines -literal $literal) { continue }
        $lineText = $Lines[$literal.Line - 1]
        if ($literal.Triple -and $literal.Text.Contains("`n")) {
            Search-PyFixtureSourceLiteral -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -Block $literal
            continue
        }
        if (-not (Test-PyDataLiteral -Literal $literal -Lines $Lines -LineText $lineText)) { continue }
        $category, $disposition = Get-LiteralDisposition -literal ('"' + $literal.Text + '"') -isNumeric $false -relPath $Rel
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $literal.Line -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $lineText
    }
    Search-PyTestNumber -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -TripleLines $tripleLines
}

function Search-PyFixtureSourceLiteral($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, $Block) {
    foreach ($inner in @(Get-PyTestLiteral -text $Block.Text)) {
        if (-not (Test-TsLiteralBodyIsData -body $inner.Text.Replace($copyHole, ''))) { continue }
        $lineNum = $Block.Line + $inner.Line - 1
        $category, $disposition = Get-LiteralDisposition -literal ('"' + $inner.Text + '"') -isNumeric $false -relPath $Rel
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $lineNum -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $Lines[$lineNum - 1]
    }
    foreach ($number in @(Get-FixtureNumberLine -Body $Block.Text -QuotedPattern $pyQuotedLiteral)) {
        $lineNum = $Block.Line + $number.Offset
        $category, $disposition = Get-LiteralDisposition -literal $number.Value -isNumeric $true -relPath $Rel
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $lineNum -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $Lines[$lineNum - 1]
    }
}

function Search-PyTestNumber($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, $TripleLines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($TripleLines.Contains($i + 1)) { continue }
        $code = $pyQuotedLiteral.Replace(($Lines[$i] -replace '#.*$', ''), "''")
        foreach ($m in $script:testNumberPattern.Matches($code)) {
            $category, $disposition = Get-LiteralDisposition -literal $m.Value -isNumeric $true -relPath $Rel
            ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum ($i + 1) -area $Area -ruleNum $script:testDataRule -category $category -disposition $disposition -snippet $Lines[$i]
            break
        }
    }
}

function Invoke-TestDataFileScan($Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines, $RawMap, $Contexts) {
    if ($Extension -eq '.py' -and $Area -ne 'prod') { Search-PyTestLiteral -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines }
    $sweepsCSharp = $Extension -eq '.cs' -and $Area -ne 'prod'
    if ($sweepsCSharp) {
        Get-RawBlockRow -Repo $Repo -Rel $Rel -Area $Area -Lines $Lines -RawMap $RawMap
        Search-PerFileGenerator -repo $Repo -relPath $Rel -area $Area -lines $Lines
    }
    $sweepsTypeScript = ($script:scriptExtensions -contains $Extension) -and ($Area -eq $script:scanUnitArea -or $Area -eq $script:scanE2EArea)
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        if ($raw.Trim() -eq '') { continue }
        if ($sweepsTypeScript) {
            Search-TsTestLiteralLine -repo $Repo -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $raw
            Step-TsLineState -Raw $raw
        }
        if ($sweepsCSharp) {
            Search-TestLiteralLine -repo $Repo -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $raw -statementPrefix $Contexts.PrefixBefore[$i] -continuation $Contexts.Continuation[$i]
            Search-GeneratedValueLine -repo $Repo -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $raw
        }
    }
}

function Search-E2ECopyLine($Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $raw = $Lines[$i]
        if ([string]::IsNullOrWhiteSpace($raw)) { continue }
        foreach ($finding in @(Get-SelectorFinding -Raw $raw -Extension $Extension)) {
            ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum ($i + 1) -area $Area -ruleNum $script:selectionRule -category $finding.Category -disposition $finding.Disposition -snippet $raw
        }
        Search-CopyAssertionLine -repo $Repo -relPath $Rel -lineNum ($i + 1) -area $Area -Raw $raw
    }
}

function Get-TestDataFileFinding($Repo, [string]$Rel, [string]$Area, [string]$Extension, [string[]]$Lines, $RawMap, $Contexts, [int[]]$Rules) {
    if (($Rules -contains $script:selectionRule) -and $Area -eq $script:scanE2EArea) { Search-E2ECopyLine -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $Lines }
    if ($Rules -contains $script:testDataRule) { Invoke-TestDataFileScan -Repo $Repo -Rel $Rel -Area $Area -Extension $Extension -Lines $Lines -RawMap $RawMap -Contexts $Contexts }
}

function ConvertTo-CopyScanFile([string]$Path, $Repo, [string]$Rel, [string]$Text) {
    [pscustomobject]@{ Repo = $Repo; Rel = $Rel; Area = Get-CopyScanArea -relPath $Rel; File = ConvertTo-ScanFile -Path $Path; Text = $Text }
}

function Get-RawBlockRow($Repo, [string]$Rel, [string]$Area, [string[]]$Lines, $RawMap) {
    foreach ($start in $RawMap.Starts) {
        $opening = $Lines[$start - 1]
        $firstBodyLine = if ($start -lt $Lines.Count) { $Lines[$start] }
        $namedSql = $opening -match '\bconst\s+string\s+\w*Sql\s*=\s*\$*"{3,}\s*$' -and
            $opening -cmatch 'Sql\s*=' -and
            $firstBodyLine -cmatch ('^\s*(?:' + ($script:sqlCommandLeads -join '|') + ')\s')
        if ($namedSql -or (Test-BrowserScriptBlock -lines $Lines -start $start)) { continue }
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $start -area $Area -ruleNum $script:testDataRule -category $script:rawStringCategory -disposition $script:needsTriageDisposition -snippet $opening
    }
    foreach ($start in @($RawMap.VerbatimStarts | Where-Object { -not (Test-BrowserScriptBlock -lines $Lines -start $_) })) {
        ConvertTo-CodeStyleRow -repo $Repo -relPath $Rel -lineNum $start -area $Area -ruleNum $script:testDataRule -category $script:verbatimStringCategory -disposition $script:needsTriageDisposition -snippet $Lines[$start - 1]
    }
}
