Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'TestTierRules.ps1')
. (Join-Path $PSScriptRoot 'LocalRunRules.ps1')

$script:unitIsolationRule = 24
$script:powerShellKindPrefix = 'powershell-'
$script:pythonKindPrefix = 'python-'
$script:powerShellUnitTestKind = $script:powerShellKindPrefix + 'unit-test'
$script:powerShellLogicKind = $script:powerShellKindPrefix + 'logic'
$script:pythonUnitTestKind = $script:pythonKindPrefix + 'unit-test'
$script:pythonLogicKind = $script:pythonKindPrefix + 'logic'
$script:csharpUnitTestKind = 'csharp-unit-test'
$script:typeScriptUnitTestKind = 'typescript-unit-test'
$script:typeScriptLogicKind = 'typescript-logic'
$script:pythonImportHatch = '__import__'
$script:pythonAttributeHatch = 'getattr'
$script:pythonHatchModules = @('os', 'os.path', 'builtins')
$script:pythonEscapeHatch = '(?<![\w.])' + [regex]::Escape($script:pythonImportHatch) + '\s*\(|(?<![\w.])' + [regex]::Escape($script:pythonAttributeHatch) + '\s*\(\s*(?:' + (@($script:pythonHatchModules | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')\s*,'
$script:pythonTemporaryFixtures = @('tmp_path_factory', 'tmp_path', 'tmpdir_factory', 'tmpdir')
$script:pythonTemporaryModule = 'tempfile'
$script:pythonFixtureByNameCalls = @('getfixturevalue', 'usefixtures')
$script:pythonUnitTestIo = '(?<![\w.])(?:' + (@($script:pythonTemporaryFixtures + $script:pythonTemporaryModule) -join '|') + ')(?!\w)(?!\s*=(?!=))'
$script:pythonFixtureByName = '(?<!\w)(?:' + ($script:pythonFixtureByNameCalls -join '|') + ')\s*\(\s*[''"](?:' + ($script:pythonTemporaryFixtures -join '|') + ')[''"]'
$script:pythonLauncherPrefix = 'launch_'
$script:csharpIoTypes = @('File', 'Directory')
$script:csharpProcessType = 'Process'
$script:csharpHttpClientType = 'HttpClient'
$script:csharpUnitIo = '(?<![\w.])(?:System\.IO\.)?(?:' + ($script:csharpIoTypes -join '|') + ')\.\w+\s*\(|(?<![\w.])' + $script:csharpProcessType + '\.Start\s*\(|\bnew\s+(?:System\.Net\.Http\.)?' + $script:csharpHttpClientType + '\s*\('
$script:nodeModulePrefix = 'node:'
$script:typeScriptIoModules = @('fs', 'fs/promises', 'child_process')
$script:typeScriptIoModule = '[''"](?:' + [regex]::Escape($script:nodeModulePrefix) + ')?(?:' + (@($script:typeScriptIoModules | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')[''"]'
$script:typeScriptIo = '\bfrom\s+' + $script:typeScriptIoModule + '|\brequire\s*\(\s*' + $script:typeScriptIoModule + '\s*\)|\bimport\s*\(\s*' + $script:typeScriptIoModule + '\s*\)'
$script:typeScriptAdapterMark = '.io'
$script:gateRunFolders = @('scripts', 'gate')
$script:gateRunScriptPattern = '(?:^|[\\/])' + (@($script:gateRunFolders | ForEach-Object { [regex]::Escape($_) }) -join '[\\/]') + '[\\/][^\\/]+' + [regex]::Escape($script:powerShellScriptExtension) + '$'
$script:unitIsolationExtensions = @($script:pythonModuleExtension, $script:csharpSourceExtension, $script:astroExtension) + $script:scriptExtensions + $script:powerShellExtensions
$script:realDependencyAreas = @($script:scanIntegrationArea, $script:scanE2EArea)
$script:mockIoCheck = @{ Category = 'unit-test-mocks-io'; Disposition = 'fake-the-adapter' }
$script:adapterReachCheck = @{ Category = 'unit-test-reaches-adapter'; Disposition = 'mock-the-adapter' }
$script:adapterReachFormat = '{0} ({1})'
$script:powerShellIoCommands = @(
    'Get-Content', 'Set-Content', 'Add-Content', 'Clear-Content', 'Out-File', 'Test-Path', 'Get-ChildItem', 'Get-Item',
    'New-Item', 'Remove-Item', 'Copy-Item', 'Move-Item', 'Rename-Item', 'Resolve-Path', 'Import-Csv', 'Export-Csv',
    'Import-Clixml', 'Export-Clixml', 'Start-Process', 'Invoke-Expression', 'Invoke-RestMethod', 'Invoke-WebRequest',
    'gc', 'cat', 'type', 'ac', 'clc', 'gci', 'ls', 'dir', 'gi', 'ni', 'rm', 'del', 'ri', 'rmdir', 'rd', 'erase', 'cp',
    'copy', 'cpi', 'mv', 'move', 'mi', 'ren', 'rni', 'rvpa', 'ipcsv', 'epcsv', 'saps', 'start', 'iex', 'irm', 'iwr'
)
$script:powerShellPureAliases = @(
    '%', '?', 'foreach', 'where', 'select', 'sort', 'group', 'measure', 'echo', 'write', 'tee', 'sleep', 'compare',
    'diff', 'fl', 'ft', 'fw', 'gm', 'gv', 'sv', 'iwmi', 'gcm', 'ghy', 'h', 'r', 'cls', 'clear', 'oh', 'gu', 'gl', 'pwd'
)
$script:pesterKeywords = @(
    'Describe', 'Context', 'It', 'Should', 'Mock', 'BeforeAll', 'BeforeEach', 'AfterAll', 'AfterEach', 'BeforeDiscovery',
    'InModuleScope'
)
$script:powerShellIoTypes = @(
    'IO.File', 'System.IO.File', 'IO.Directory', 'System.IO.Directory', 'Diagnostics.Process',
    'System.Diagnostics.Process', 'Net.WebClient', 'System.Net.WebClient', 'Net.Http.HttpClient',
    'System.Net.Http.HttpClient'
)
$script:powerShellParserTypes = @('Management.Automation.Language.Parser', 'System.Management.Automation.Language.Parser')
$script:powerShellParseFileMember = 'ParseFile'
$script:powerShellIoMembers = @($script:powerShellParserTypes | ForEach-Object { "${_}::$script:powerShellParseFileMember" })
$script:providerDrives = @('env', 'function', 'variable', 'alias')
$script:providerPathPattern = '^(?:' + ($script:providerDrives -join '|') + '):'

function Test-PythonAdapterFile([string]$Name) {
    $Name -like "*$script:pythonAdapterSuffix$script:pythonModuleExtension" -or $Name -like "$script:pythonLauncherPrefix*$script:pythonModuleExtension"
}

function Test-TypeScriptAdapterFile([string]$Name) {
    @($script:scriptExtensions | Where-Object { $Name.EndsWith("$script:typeScriptAdapterMark$_", [StringComparison]::OrdinalIgnoreCase) }).Count -gt 0
}

function Test-PowerShellAdapterFile([string]$Name, [string]$RelPath) {
    $Name.EndsWith("$script:powerShellAdapterSuffix$script:powerShellScriptExtension", [StringComparison]::Ordinal) -or ($Name -eq $script:gateScriptName) -or ($RelPath -match $script:gateRunScriptPattern)
}

function Test-PowerShellNativeName([string]$Name) {
    $Name -notmatch '-' -and $script:powerShellPureAliases -notcontains $Name -and $script:pesterKeywords -notcontains $Name
}

function Test-PowerShellIoCommandName([string]$Name) {
    ($script:powerShellIoCommands -contains $Name) -or (Test-PowerShellNativeName -Name $Name)
}

function Get-PowerShellMemberRoot([System.Management.Automation.Language.Ast]$Node) {
    $root = $Node
    while ($root -is [System.Management.Automation.Language.MemberExpressionAst] -and -not $root.Static) { $root = $root.Expression }
    return $root
}

function Get-PowerShellCallOperatorIoName([System.Management.Automation.Language.CommandAst]$Node) {
    $target = $Node.CommandElements[0]
    $computed = $target -is [System.Management.Automation.Language.ScriptBlockExpressionAst] -or
        $target -is [System.Management.Automation.Language.VariableExpressionAst] -or
        $target -is [System.Management.Automation.Language.IndexExpressionAst] -or
        ($target -is [System.Management.Automation.Language.MemberExpressionAst] -and
            (Get-PowerShellMemberRoot -Node $target) -is [System.Management.Automation.Language.VariableExpressionAst])
    return $(if ($computed) { $null } else { "& $($target.Extent.Text)" })
}

function Test-PowerShellProviderPathCommand([System.Management.Automation.Language.CommandAst]$Node) {
    $strings = @($Node.CommandElements | Select-Object -Skip 1 | Where-Object {
            $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
            $_ -is [System.Management.Automation.Language.ExpandableStringExpressionAst] })
    return @($strings | Where-Object { $_.Value -match $script:providerPathPattern }).Count -gt 0
}

function Get-PowerShellCommandIoName([System.Management.Automation.Language.CommandAst]$Node, [string[]]$Functions) {
    if ($Node.InvocationOperator -eq 'Dot') { return $null }
    if ($Node.InvocationOperator -eq 'Ampersand') { return Get-PowerShellCallOperatorIoName -Node $Node }
    $name = $Node.GetCommandName()
    if (-not $name -or $Functions -contains $name) { return $null }
    if ($script:powerShellIoCommands -contains $name) { return $(if (Test-PowerShellProviderPathCommand -Node $Node) { $null } else { $name }) }
    return $(if (Test-PowerShellNativeName -Name $name) { $name } else { $null })
}

function Get-PowerShellStaticIoName([System.Management.Automation.Language.InvokeMemberExpressionAst]$Node) {
    if (-not ($Node.Static -and $Node.Expression -is [System.Management.Automation.Language.TypeExpressionAst])) { return $null }
    $type = $Node.Expression.TypeName.FullName
    $member = $Node.Member.Extent.Text
    return $(if ($script:powerShellIoTypes -contains $type -or $script:powerShellIoMembers -contains "${type}::$member") { "[$type]::$member" } else { $null })
}

function Get-PowerShellIoName([System.Management.Automation.Language.Ast]$Node, [string[]]$Functions) {
    if ($Node -is [System.Management.Automation.Language.CommandAst]) { return Get-PowerShellCommandIoName -Node $Node -Functions $Functions }
    if ($Node -is [System.Management.Automation.Language.InvokeMemberExpressionAst]) { return Get-PowerShellStaticIoName -Node $Node }
    return $null
}

function Get-PowerShellIoFinding([string[]]$Lines, [string]$Kind) {
    $ast = [System.Management.Automation.Language.Parser]::ParseInput(($Lines -join "`n"), [ref]$null, [ref]$null)
    $functions = @($ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $true) |
            ForEach-Object Name)
    $seen = @{}
    foreach ($mock in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq 'Mock' }, $true)) {
        $target = $mock.CommandElements | Select-Object -Skip 1 | Where-Object {
                $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] } | Select-Object -First 1
        if ($target -and (Test-PowerShellIoCommandName -Name $target.Value)) {
            $seen[$mock.Extent.StartLineNumber] = $true
            [pscustomobject]@{ Line = $mock.Extent.StartLineNumber; Raw = $Lines[$mock.Extent.StartLineNumber - 1].Trim(); Category = $script:mockIoCheck.Category; Disposition = $script:mockIoCheck.Disposition }
        }
    }
    if ($Kind -eq $script:powerShellUnitTestKind) { return }
    foreach ($node in $ast.FindAll({ $true }, $true)) {
        $name = Get-PowerShellIoName -Node $node -Functions $functions
        if (-not $name) { continue }
        $line = $node.Extent.StartLineNumber
        if ($seen.ContainsKey($line)) { continue }
        $seen[$line] = $true
        [pscustomobject]@{ Line = $line; Raw = $Lines[$line - 1].Trim(); Category = $script:logicIoCheck.Category; Disposition = $script:logicIoCheck.Disposition }
    }
}

function ConvertTo-PowerShellAst([string[]]$Lines) {
    [System.Management.Automation.Language.Parser]::ParseInput(($Lines -join "`n"), [ref]$null, [ref]$null)
}

function Get-PowerShellCommandAst([System.Management.Automation.Language.Ast]$Ast) {
    $Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)
}

function Get-PowerShellDotSource([string[]]$Lines) {
    foreach ($command in @(Get-PowerShellCommandAst -Ast (ConvertTo-PowerShellAst -Lines $Lines))) {
        if ($command.InvocationOperator -ne 'Dot') { continue }
        $leaf = $command.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) |
                Where-Object { $_.Value -match '\.ps1$' } | ForEach-Object { ($_.Value -split '[\\/]')[-1] } | Select-Object -Last 1
        if ($leaf) { [pscustomobject]@{ Name = $leaf; Line = $command.Extent.StartLineNumber } }
    }
}

function Get-PowerShellFunctionName([System.Management.Automation.Language.Ast]$Ast, [bool]$Nested) {
    @($Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $Nested) | ForEach-Object Name)
}

function Get-PowerShellMockTarget([System.Management.Automation.Language.Ast]$Ast) {
    foreach ($command in @(Get-PowerShellCommandAst -Ast $Ast | Where-Object { $_.GetCommandName() -eq 'Mock' })) {
        $target = $command.CommandElements | Select-Object -Skip 1 | Where-Object {
                $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] } | Select-Object -First 1
        if ($target) { $target.Value }
    }
}

function Add-PowerShellCalledName($Called, [System.Management.Automation.Language.Ast]$Ast) {
    foreach ($name in @(Get-PowerShellCommandAst -Ast $Ast | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -and $_ -ne 'Mock' })) {
        [void]$Called.Add($name)
    }
}

function Get-PowerShellDotSourceWalk([string[]]$Lines, [scriptblock]$Lookup) {
    $visited = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $queue = [Collections.Generic.Queue[object]]::new()
    foreach ($source in @(Get-PowerShellDotSource -Lines $Lines)) { $queue.Enqueue($source) }
    while ($queue.Count) {
        $next = $queue.Dequeue()
        if (-not $visited.Add($next.Name)) { continue }
        $found = @(& $Lookup $next.Name)
        if (-not $found.Count) { continue }
        [pscustomobject]@{ Name = $next.Name; Line = $next.Line; Lines = $found }
        if (Test-PowerShellAdapterFile -Name $next.Name -RelPath $next.Name) { continue }
        foreach ($inner in @(Get-PowerShellDotSource -Lines $found)) { $queue.Enqueue([pscustomobject]@{ Name = $inner.Name; Line = $next.Line }) }
    }
}

function Get-PowerShellAdapterReachFinding([string[]]$Lines, [hashtable]$Sources) {
    $ast = ConvertTo-PowerShellAst -Lines $Lines
    $replaced = @(Get-PowerShellFunctionName -Ast $ast -Nested $true) + @(Get-PowerShellMockTarget -Ast $ast)
    $called = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    Add-PowerShellCalledName -Called $called -Ast $ast
    $adapters = [ordered]@{}
    foreach ($source in @(Get-PowerShellDotSourceWalk -Lines $Lines -Lookup { param($Name) $Sources[$Name] })) {
        $sourceAst = ConvertTo-PowerShellAst -Lines $source.Lines
        if (-not (Test-PowerShellAdapterFile -Name $source.Name -RelPath $source.Name)) {
            Add-PowerShellCalledName -Called $called -Ast $sourceAst
            continue
        }
        foreach ($definition in @(Get-PowerShellFunctionName -Ast $sourceAst -Nested $false)) {
            if (-not $adapters.Contains($definition)) { $adapters[$definition] = $source }
        }
    }
    foreach ($function in $adapters.Keys) {
        if (-not $called.Contains($function) -or $replaced -contains $function) { continue }
        $source = $adapters[$function]
        [pscustomobject]@{ Line = $source.Line; Raw = $script:adapterReachFormat -f $function, $source.Name; Category = $script:adapterReachCheck.Category; Disposition = $script:adapterReachCheck.Disposition }
    }
}

function Get-PowerShellIsolationKind([string]$Name, [string]$Area, [bool]$IsTest, [string]$RelPath) {
    if ((Test-PowerShellAdapterFile -Name $Name -RelPath $RelPath) -or $script:realDependencyAreas -contains $Area) { return $null }
    return $(if ($IsTest) { $script:powerShellUnitTestKind } else { $script:powerShellLogicKind })
}

function Get-PythonIsolationKind([string]$Name, [string]$Area, [bool]$IsTest) {
    if ($script:realDependencyAreas -contains $Area) { return $null }
    if ($IsTest -or $Area -eq $script:scanUnitArea) { return $script:pythonUnitTestKind }
    return $(if (Test-PythonAdapterFile -Name $Name) { $null } else { $script:pythonLogicKind })
}

function Get-TypeScriptIsolationKind([string]$Name, [string]$Area) {
    if (Test-TypeScriptAdapterFile -Name $Name) { return $null }
    return @{ $script:scanUnitArea = $script:typeScriptUnitTestKind; $script:scanProductionArea = $script:typeScriptLogicKind }[$Area]
}

function Get-UnitIsolationKind([string]$Extension, [string]$Name, [string]$Area, [bool]$IsTest, [string]$RelPath) {
    if ($script:powerShellExtensions -contains $Extension) { return Get-PowerShellIsolationKind -Name $Name -Area $Area -IsTest $IsTest -RelPath $RelPath }
    if ($Extension -eq $script:pythonModuleExtension) { return Get-PythonIsolationKind -Name $Name -Area $Area -IsTest $IsTest }
    if ($Extension -eq $script:csharpSourceExtension) { return $(if ($Area -eq $script:scanUnitArea) { $script:csharpUnitTestKind } else { $null }) }
    if ($script:scriptExtensions -contains $Extension) { return Get-TypeScriptIsolationKind -Name $Name -Area $Area }
    return $null
}

function Get-UnitIsolationCodeLineIndex([string]$Kind, [string[]]$Lines) {
    if ($Kind.StartsWith($script:pythonKindPrefix)) { return Get-PythonCodeLineIndex -Lines $Lines }
    for ($i = 0; $i -lt $Lines.Count; $i++) { $i }
}

$script:escapeHatchCheck = @{ Category = 'escape-hatch-outside-adapter'; Disposition = 'move-to-an-adapter' }
$script:unitTestIoCheck = @{ Category = 'unit-test-reaches-io'; Disposition = 'fake-the-adapter' }
$script:logicIoCheck = @{ Category = 'io-outside-adapter'; Disposition = 'move-to-an-adapter' }

$script:pythonEscapeHatchKeywords = @($script:pythonImportHatch, $script:pythonAttributeHatch)
$script:pythonUnitTestIoKeywords = $script:pythonTemporaryFixtures + $script:pythonTemporaryModule
$script:csharpUnitIoKeywords = $script:csharpIoTypes + @($script:csharpProcessType, $script:csharpHttpClientType)

function ConvertTo-UnitIsolationCheck([string]$Pattern, [hashtable]$Verdict, [switch]$InStrings, [string[]]$Keywords) {
    [pscustomobject]@{ Pattern = $Pattern; Category = $Verdict.Category; Disposition = $Verdict.Disposition; InStrings = [bool]$InStrings; Keywords = $Keywords }
}

function Get-UnitIsolationCheck([string]$Kind) {
    switch ($Kind) {
        { $_ -eq $script:pythonLogicKind } { ConvertTo-UnitIsolationCheck -Pattern $script:pythonEscapeHatch -Verdict $script:escapeHatchCheck -Keywords $script:pythonEscapeHatchKeywords }
        { $_ -eq $script:pythonUnitTestKind } {
            ConvertTo-UnitIsolationCheck -Pattern $script:pythonEscapeHatch -Verdict $script:escapeHatchCheck -Keywords $script:pythonEscapeHatchKeywords
            ConvertTo-UnitIsolationCheck -Pattern $script:pythonUnitTestIo -Verdict $script:unitTestIoCheck -Keywords $script:pythonUnitTestIoKeywords
            ConvertTo-UnitIsolationCheck -Pattern $script:pythonFixtureByName -Verdict $script:unitTestIoCheck -InStrings -Keywords $script:pythonFixtureByNameCalls
        }
        { $_ -eq $script:csharpUnitTestKind } { ConvertTo-UnitIsolationCheck -Pattern $script:csharpUnitIo -Verdict $script:unitTestIoCheck -Keywords $script:csharpUnitIoKeywords }
        { $_ -eq $script:typeScriptUnitTestKind } { ConvertTo-UnitIsolationCheck -Pattern $script:typeScriptIo -Verdict $script:unitTestIoCheck -InStrings -Keywords $script:typeScriptIoModules }
        { $_ -eq $script:typeScriptLogicKind } { ConvertTo-UnitIsolationCheck -Pattern $script:typeScriptIo -Verdict $script:logicIoCheck -InStrings -Keywords $script:typeScriptIoModules }
    }
}

function Get-UnitIsolationCode([string]$Kind, [string]$Line) {
    $code = ConvertTo-StringBlankedLine -Line $Line
    if ($Kind.StartsWith($script:pythonKindPrefix)) { $code = $code -replace '#.*$', '' }
    $code
}

function Get-UnitIsolationLine([string]$Kind, [string[]]$Lines) {
    if ($Kind.StartsWith($script:powerShellKindPrefix)) { return Get-PowerShellIoFinding -Lines $Lines -Kind $Kind }
    $checks = @(Get-UnitIsolationCheck -Kind $Kind)
    if (-not $checks.Count) { return }
    if (-not (Test-TextHoldsKeyword -Lines $Lines -Keywords @($checks | ForEach-Object Keywords))) { return }
    $comment = if ($Kind.StartsWith($script:pythonKindPrefix)) { '^\s*#' } else { '^\s*//' }
    foreach ($index in @(Get-UnitIsolationCodeLineIndex -Kind $Kind -Lines $Lines)) {
        $line = $Lines[$index]
        if ($line -match $comment) { continue }
        Get-UnitIsolationCheckFinding -Checks $checks -Index $index -Line $line -Code (Get-UnitIsolationCode -Kind $Kind -Line $line)
    }
}

function Get-UnitIsolationCheckFinding($Checks, [int]$Index, [string]$Line, [string]$Code) {
    foreach ($check in $Checks) {
        $text = if ($check.InStrings) { $Line } else { $Code }
        if ($text -match $check.Pattern) {
            [pscustomobject]@{ Line = $Index + 1; Raw = $Line.Trim(); Category = $check.Category; Disposition = $check.Disposition }
        }
    }
}
