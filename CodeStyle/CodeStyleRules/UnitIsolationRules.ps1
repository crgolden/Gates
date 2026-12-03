$script:pythonEscapeHatch = '(?<![\w.])__import__\s*\(|(?<![\w.])getattr\s*\(\s*(?:os|os\.path|builtins)\s*,'
$script:csharpUnitIo = '(?<![\w.])(?:System\.IO\.)?(?:File|Directory)\.\w+\s*\(|(?<![\w.])Process\.Start\s*\(|\bnew\s+(?:System\.Net\.Http\.)?HttpClient\s*\('
$script:typeScriptIo = '\bfrom\s+[''"](?:node:)?(?:fs|fs/promises|child_process)[''"]|\brequire\s*\(\s*[''"](?:node:)?(?:fs|fs/promises|child_process)[''"]\s*\)|\bimport\s*\(\s*[''"](?:node:)?(?:fs|fs/promises|child_process)[''"]\s*\)'
$script:typeScriptIoExtensions = @('.ts', '.tsx', '.mts', '.cts')
$script:powerShellExtensions = @('.ps1', '.psm1')
$script:realDependencyAreas = @('test-integration', 'test-e2e')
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
$script:powerShellIoMembers = @(
    'Management.Automation.Language.Parser::ParseFile', 'System.Management.Automation.Language.Parser::ParseFile'
)

function Test-PythonAdapterFile([string]$Name) {
    $Name -like '*_io.py' -or $Name -like 'launch_*.py'
}

function Test-TypeScriptAdapterFile([string]$Name) {
    $Name -match '\.io\.(?:tsx?|mts|cts)$'
}

function Test-PowerShellAdapterFile([string]$Name, [string]$RelPath) {
    ($Name -cmatch 'IO\.ps1$') -or ($Name -eq 'gate.ps1') -or ($RelPath -match '(?:^|[\\/])scripts[\\/]gate[\\/][^\\/]+\.ps1$')
}

function Test-PowerShellNativeName([string]$Name) {
    $Name -notmatch '-' -and $script:powerShellPureAliases -notcontains $Name -and $script:pesterKeywords -notcontains $Name
}

function Test-PowerShellIoCommandName([string]$Name) {
    ($script:powerShellIoCommands -contains $Name) -or (Test-PowerShellNativeName -Name $Name)
}

function Get-PowerShellCallOperatorIoName([System.Management.Automation.Language.CommandAst]$Node) {
    $target = $Node.CommandElements[0]
    $computed = $target -is [System.Management.Automation.Language.ScriptBlockExpressionAst] -or
        $target -is [System.Management.Automation.Language.VariableExpressionAst] -or
        $target -is [System.Management.Automation.Language.IndexExpressionAst]
    return $(if ($computed) { $null } else { "& $($target.Extent.Text)" })
}

function Test-PowerShellProviderPathCommand([System.Management.Automation.Language.CommandAst]$Node) {
    $strings = @($Node.CommandElements | Select-Object -Skip 1 | Where-Object {
            $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] -or
            $_ -is [System.Management.Automation.Language.ExpandableStringExpressionAst] })
    return @($strings | Where-Object { $_.Value -match '^(?:env|function|variable|alias):' }).Count -gt 0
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
        $target = @($mock.CommandElements | Select-Object -Skip 1 | Where-Object {
                $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] })[0]
        if ($target -and (Test-PowerShellIoCommandName -Name $target.Value)) {
            $seen[$mock.Extent.StartLineNumber] = $true
            [pscustomobject]@{ Line = $mock.Extent.StartLineNumber; Raw = $Lines[$mock.Extent.StartLineNumber - 1].Trim(); Category = 'unit-test-mocks-io'; Disposition = 'fake-the-adapter' }
        }
    }
    if ($Kind -eq 'powershell-unit-test') { return }
    foreach ($node in $ast.FindAll({ $true }, $true)) {
        $name = Get-PowerShellIoName -Node $node -Functions $functions
        if (-not $name) { continue }
        $line = $node.Extent.StartLineNumber
        if ($seen.ContainsKey($line)) { continue }
        $seen[$line] = $true
        [pscustomobject]@{ Line = $line; Raw = $Lines[$line - 1].Trim(); Category = 'io-outside-adapter'; Disposition = 'move-to-an-adapter' }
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
        $leaf = @($command.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) |
                Where-Object { $_.Value -match '\.ps1$' } | ForEach-Object { ($_.Value -split '[\\/]')[-1] })[-1]
        if ($leaf) { [pscustomobject]@{ Name = $leaf; Line = $command.Extent.StartLineNumber } }
    }
}

function Get-PowerShellFunctionName([System.Management.Automation.Language.Ast]$Ast, [bool]$Nested) {
    @($Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $Nested) | ForEach-Object Name)
}

function Get-PowerShellMockTarget([System.Management.Automation.Language.Ast]$Ast) {
    foreach ($command in @(Get-PowerShellCommandAst -Ast $Ast | Where-Object { $_.GetCommandName() -eq 'Mock' })) {
        $target = @($command.CommandElements | Select-Object -Skip 1 | Where-Object {
                $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] })[0]
        if ($target) { $target.Value }
    }
}

function Add-PowerShellCalledName($Called, [System.Management.Automation.Language.Ast]$Ast) {
    foreach ($name in @(Get-PowerShellCommandAst -Ast $Ast | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -and $_ -ne 'Mock' })) {
        [void]$Called.Add($name)
    }
}

function Get-PowerShellAdapterReachFinding([string[]]$Lines, [hashtable]$Sources) {
    $ast = ConvertTo-PowerShellAst -Lines $Lines
    $replaced = @(Get-PowerShellFunctionName -Ast $ast -Nested $true) + @(Get-PowerShellMockTarget -Ast $ast)
    $called = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    Add-PowerShellCalledName -Called $called -Ast $ast
    $adapters = [ordered]@{}
    foreach ($source in @(Get-PowerShellDotSource -Lines $Lines | Where-Object { $Sources.ContainsKey($_.Name) })) {
        $sourceAst = ConvertTo-PowerShellAst -Lines $Sources[$source.Name]
        if (-not (Test-PowerShellAdapterFile -Name $source.Name -RelPath $source.Name)) {
            Add-PowerShellCalledName -Called $called -Ast $sourceAst
            continue
        }
        foreach ($definition in @(Get-PowerShellFunctionName -Ast $sourceAst -Nested $false)) { $adapters[$definition] = $source }
    }
    foreach ($function in $adapters.Keys) {
        if (-not $called.Contains($function) -or $replaced -contains $function) { continue }
        $source = $adapters[$function]
        [pscustomobject]@{ Line = $source.Line; Raw = "$function ($($source.Name))"; Category = 'unit-test-reaches-adapter'; Disposition = 'mock-the-adapter' }
    }
}

function Get-PowerShellIsolationKind([string]$Name, [string]$Area, [bool]$IsTest, [string]$RelPath) {
    if ((Test-PowerShellAdapterFile -Name $Name -RelPath $RelPath) -or $script:realDependencyAreas -contains $Area) { return $null }
    return $(if ($IsTest) { 'powershell-unit-test' } else { 'powershell-logic' })
}

function Get-PythonIsolationKind([string]$Name, [string]$Area, [bool]$IsTest) {
    $exempt = $IsTest -or $script:realDependencyAreas -contains $Area -or (Test-PythonAdapterFile -Name $Name)
    return $(if ($exempt) { $null } else { 'python-logic' })
}

function Get-TypeScriptIsolationKind([string]$Name, [string]$Area) {
    if (Test-TypeScriptAdapterFile -Name $Name) { return $null }
    return @{ 'test-unit' = 'typescript-unit-test'; 'prod' = 'typescript-logic' }[$Area]
}

function Get-UnitIsolationKind([string]$Extension, [string]$Name, [string]$Area, [bool]$IsTest, [string]$RelPath) {
    if ($script:powerShellExtensions -contains $Extension) { return Get-PowerShellIsolationKind -Name $Name -Area $Area -IsTest $IsTest -RelPath $RelPath }
    if ($Extension -eq '.py') { return Get-PythonIsolationKind -Name $Name -Area $Area -IsTest $IsTest }
    if ($Extension -eq '.cs') { return $(if ($Area -eq 'test-unit') { 'csharp-unit-test' } else { $null }) }
    if ($script:typeScriptIoExtensions -contains $Extension) { return Get-TypeScriptIsolationKind -Name $Name -Area $Area }
    return $null
}

function Get-UnitIsolationCodeLineIndex([string]$Kind, [string[]]$Lines) {
    if ($Kind -eq 'python-logic') { return Get-PythonCodeLineIndex -Lines $Lines }
    for ($i = 0; $i -lt $Lines.Count; $i++) { $i }
}

function Get-UnitIsolationLine([string]$Kind, [string[]]$Lines) {
    if ($Kind -like 'powershell-*') { return Get-PowerShellIoFinding -Lines $Lines -Kind $Kind }
    $pattern, $category, $disposition = switch ($Kind) {
        'python-logic' { $script:pythonEscapeHatch, 'escape-hatch-outside-adapter', 'move-to-an-adapter' }
        'csharp-unit-test' { $script:csharpUnitIo, 'unit-test-reaches-io', 'fake-the-adapter' }
        'typescript-unit-test' { $script:typeScriptIo, 'unit-test-reaches-io', 'fake-the-adapter' }
        'typescript-logic' { $script:typeScriptIo, 'io-outside-adapter', 'move-to-an-adapter' }
        default { return }
    }
    $comment = if ($Kind -eq 'python-logic') { '^\s*#' } else { '^\s*//' }
    foreach ($index in @(Get-UnitIsolationCodeLineIndex -Kind $Kind -Lines $Lines)) {
        $line = $Lines[$index]
        if ($line -match $comment) { continue }
        $code = if ($Kind -like 'typescript-*') { $line } else { ConvertTo-StringBlankedLine -Line $line }
        if ($code -match $pattern) {
            [pscustomobject]@{ Line = $index + 1; Raw = $line.Trim(); Category = $category; Disposition = $disposition }
        }
    }
}
