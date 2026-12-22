Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'TestTierRules.ps1')
. (Join-Path $PSScriptRoot 'LocalRunRules.ps1')
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\PureCommands.ps1')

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
$script:csharpNetworkHandlers = @('HttpClientHandler', 'SocketsHttpHandler')
$script:csharpCaseSensitive = '(?-i)'
$script:csharpUnitIo = $script:csharpCaseSensitive + '(?<![\w.])(?:System\.IO\.)?(?:' + ($script:csharpIoTypes -join '|') + ')\.\w+\s*\(|(?<![\w.])' + $script:csharpProcessType + '\.Start\s*\(|\bnew\s+(?:System\.Net\.Http\.)?' + $script:csharpHttpClientType + '\s*\(\s*(?:\)|new\s+(?:System\.Net\.Http\.)?(?:' + ($script:csharpNetworkHandlers -join '|') + ')\b)'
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
$script:powerShellPureCommandIoParameters = @{
    'Split-Path'    = @('Resolve')
    'Join-Path'     = @('Resolve')
    'Test-Json'     = @('Path', 'LiteralPath', 'SchemaFile', 'FetchExternalReference')
    'Select-String' = @('Path', 'LiteralPath')
}
$script:powerShellSystemNamespace = 'System.'
$script:powerShellNewObjectCommand = 'New-Object'
$script:powerShellNewObjectTypeParameter = 'TypeName'
$script:pesterKeywords = @(
    'Describe', 'Context', 'It', 'Should', 'Mock', 'BeforeAll', 'BeforeEach', 'AfterAll', 'AfterEach', 'BeforeDiscovery',
    'InModuleScope'
)
$script:powerShellPureTypes = @(
    'System.Boolean', 'System.Byte', 'System.Char', 'System.Int16', 'System.Int32', 'System.Int64', 'System.UInt16',
    'System.UInt32', 'System.UInt64', 'System.Double', 'System.Single', 'System.Decimal', 'System.IntPtr', 'System.Object',
    'System.String', 'System.Void', 'System.Version', 'System.Management.Automation.SwitchParameter', 'System.Collections.ArrayList', 'System.Guid', 'System.TimeSpan', 'System.DateTime',
    'System.DateTimeOffset', 'System.DateTimeKind', 'System.Uri', 'System.UriBuilder', 'System.UriKind', 'System.UriPartial',
    'System.Math', 'System.Convert', 'System.BitConverter', 'System.Array', 'System.Enum', 'System.StringComparer',
    'System.StringComparison', 'System.StringSplitOptions', 'System.Base64FormattingOptions', 'System.Random',
    'System.EnvironmentVariableTarget', 'System.Func`2', 'System.Predicate`1', 'System.Exception',
    'System.InvalidOperationException', 'System.UnauthorizedAccessException', 'System.OperationCanceledException',
    'System.IO.IOException', 'System.IO.FileNotFoundException', 'System.IO.DirectoryNotFoundException',
    'System.IO.FileAttributes', 'System.IO.MemoryStream', 'System.IO.BinaryReader', 'System.IO.BinaryWriter',
    'System.Net.WebException', 'System.ComponentModel.Win32Exception', 'System.Collections.Generic.List`1',
    'System.Collections.Generic.HashSet`1', 'System.Collections.Generic.Dictionary`2', 'System.Collections.Generic.Queue`1',
    'System.Collections.Generic.Stack`1', 'System.Collections.Generic.SortedSet`1', 'System.Collections.Generic.SortedDictionary`2',
    'System.Collections.Generic.ReferenceEqualityComparer', 'System.Collections.Hashtable', 'System.Collections.IDictionary',
    'System.Collections.Specialized.OrderedDictionary', 'System.Linq.Enumerable', 'System.Text.StringBuilder',
    'System.Text.Encoding', 'System.Text.UTF8Encoding', 'System.Text.UnicodeEncoding', 'System.Text.RegularExpressions.Regex',
    'System.Text.RegularExpressions.RegexOptions', 'System.Text.RegularExpressions.Group', 'System.Globalization.CultureInfo',
    'System.Globalization.DateTimeStyles', 'System.Numerics.BitOperations', 'System.Management.Automation.PSObject',
    'System.Management.Automation.PSReference', 'System.Management.Automation.PSCredential',
    'System.Management.Automation.ActionPreference', 'System.Management.Automation.ErrorCategory',
    'System.Management.Automation.ErrorRecord', 'System.Management.Automation.ItemNotFoundException',
    'System.Management.Automation.SemanticVersion', 'System.Management.Automation.SignatureStatus',
    'System.Management.Automation.WildcardPattern', 'System.Management.Automation.Language.StringConstantType',
    'System.Management.Automation.Language.TokenKind', 'System.Management.Automation.Language.StaticParameterBinder',
    'Microsoft.PowerShell.Commands.HttpResponseException', 'Microsoft.PowerShell.Commands.TestPathType',
    'Microsoft.PowerShell.Commands.WebRequestMethod', 'Microsoft.Management.Infrastructure.CimException',
    'Microsoft.Win32.RegistryValueKind', 'Microsoft.Win32.RegistryValueOptions', 'System.Security.SecureString',
    'System.Security.SecurityElement', 'System.Security.Cryptography.SHA256', 'System.Security.Cryptography.Aes',
    'System.Security.Cryptography.RSA', 'System.Security.Cryptography.RandomNumberGenerator',
    'System.Security.Cryptography.RNGCryptoServiceProvider', 'System.Security.Cryptography.HashAlgorithmName',
    'System.Security.Cryptography.RSASignaturePadding', 'System.Security.Cryptography.X509Certificates.CertificateRequest',
    'System.Security.Cryptography.X509Certificates.X500DistinguishedNameBuilder',
    'System.Security.Cryptography.X509Certificates.X509NameType',
    'System.Security.Cryptography.X509Certificates.RSACertificateExtensions', 'System.Security.AccessControl.AccessControlType',
    'System.Security.AccessControl.FileSystemRights', 'System.Security.AccessControl.InheritanceFlags',
    'System.Security.AccessControl.PropagationFlags', 'System.Security.AccessControl.ControlFlags',
    'System.Security.AccessControl.CommonAce', 'System.Security.AccessControl.RawAcl',
    'System.Security.AccessControl.RawSecurityDescriptor', 'System.Security.AccessControl.GenericAcl',
    'System.Security.AccessControl.FileSystemAccessRule', 'System.Security.Principal.NTAccount',
    'System.Security.Principal.SecurityIdentifier', 'System.Security.Principal.WellKnownSidType',
    'System.Security.Principal.WindowsBuiltInRole', 'System.Security.Principal.WindowsPrincipal', 'System.Net.IPAddress',
    'System.Net.NetworkCredential', 'System.Net.HttpStatusCode', 'System.Net.WebExceptionStatus', 'System.Net.WebUtility',
    'System.Net.Http.HttpResponseMessage', 'System.Net.Sockets.AddressFamily', 'System.Net.SecurityProtocolType',
    'System.Diagnostics.Stopwatch', 'System.Diagnostics.ProcessStartInfo', 'System.Diagnostics.EventLogEntryType',
    'System.Xml.XmlDocument', 'System.Xml.XmlConvert', 'System.Xml.XmlNamespaceManager', 'System.Xml.XmlNodeType',
    'System.Xml.XmlWriterSettings', 'System.Threading.Timeout'
)
$script:powerShellPureMembers = @(
    'System.IO.Path::AltDirectorySeparatorChar', 'System.IO.Path::ChangeExtension', 'System.IO.Path::Combine',
    'System.IO.Path::DirectorySeparatorChar', 'System.IO.Path::EndsInDirectorySeparator', 'System.IO.Path::GetDirectoryName',
    'System.IO.Path::GetExtension', 'System.IO.Path::GetFileName', 'System.IO.Path::GetFileNameWithoutExtension',
    'System.IO.Path::GetFullPath', 'System.IO.Path::GetInvalidFileNameChars', 'System.IO.Path::GetInvalidPathChars',
    'System.IO.Path::GetPathRoot', 'System.IO.Path::GetRandomFileName', 'System.IO.Path::GetRelativePath',
    'System.IO.Path::HasExtension', 'System.IO.Path::IsPathFullyQualified',
    'System.IO.Path::IsPathRooted', 'System.IO.Path::Join', 'System.IO.Path::PathSeparator',
    'System.IO.Path::TrimEndingDirectorySeparator', 'System.IO.Path::VolumeSeparatorChar', 'System.Environment::NewLine',
    'System.Threading.Tasks.Task::FromResult', 'System.Management.Automation.Language.Parser::ParseInput',
    'System.Security.Cryptography.X509Certificates.X509Certificate2::CreateFromPem'
)
$script:powerShellPureConstructors = @('System.Security.AccessControl.DirectorySecurity', 'System.Security.AccessControl.FileSecurity')
$script:powerShellConstructorMember = 'new'
$script:powerShellNewObjectArgumentParameter = 'ArgumentList'
$script:powerShellMemberSeparator = '::'
$script:isolationTypeIndex = 0
$script:isolationMockCommand = 'Mock'
$script:isolationCommandNameIndex = 0
$script:isolationMockNameCount = 1
$script:isolationCallFormat = '& {0}'
$script:isolationNewObjectFormat = '{0} {1}'
$script:isolationStaticFormat = '[{0}]{1}{2}'
$script:isolationCastFormat = '[{0}]'
$script:isolationScriptLeafPattern = '\.ps1$'
$script:isolationPathSplit = '[\\/]'
$script:isolationTextJoin = "`n"
$script:isolationCommandMark = '-'
$script:pythonTrailingComment = '#.*$'
$script:powerShellMixedTypes = @(@($script:powerShellPureMembers | ForEach-Object { ($_ -split [regex]::Escape($script:powerShellMemberSeparator))[$script:isolationTypeIndex] }) + $script:powerShellPureConstructors | Sort-Object -Unique)
$script:powerShellIoParameterCommands = @($script:powerShellPureCommandIoParameters.Keys | Sort-Object)
$script:powerShellPlainPureCommands = @($script:powerShellPureCommands | Where-Object { $script:powerShellIoParameterCommands -notcontains $_ -and $_ -ne $script:powerShellNewObjectCommand })

function Test-PythonAdapterFile([string]$Name) {
    $Name -like "*$script:pythonAdapterSuffix$script:pythonModuleExtension" -or $Name -like "$script:pythonLauncherPrefix*$script:pythonModuleExtension"
}

function Test-TypeScriptAdapterFile([string]$Name) {
    [bool]@($script:scriptExtensions | Where-Object { $Name.EndsWith($script:typeScriptAdapterMark + $_, [StringComparison]::OrdinalIgnoreCase) }).Count
}

function Test-PowerShellAdapterFile([string]$Name, [string]$RelPath) {
    $Name.EndsWith("$script:powerShellAdapterSuffix$script:powerShellScriptExtension", [StringComparison]::Ordinal) -or ($Name -eq $script:gateScriptName) -or ($RelPath -match $script:gateRunScriptPattern)
}

function Test-PowerShellNativeName([string]$Name) {
    $Name -notmatch $script:isolationCommandMark -and $script:powerShellPureAliases -notcontains $Name -and $script:pesterKeywords -notcontains $Name
}

function Test-PowerShellExternalCommandName([string]$Name) {
    $Name -match $script:isolationCommandMark -and $script:powerShellPureCommands -notcontains $Name -and $script:pesterCommands -notcontains $Name
}

function Test-PowerShellIoCommandName([string]$Name, [Collections.Generic.HashSet[string]]$Names) {
    if ($Names.Contains($Name)) { return $false }
    (Test-PowerShellNativeName -Name $Name) -or (Test-PowerShellExternalCommandName -Name $Name)
}

function Get-PowerShellBoundParameter([System.Management.Automation.Language.CommandAst]$Node) {
    try { return [System.Management.Automation.Language.StaticParameterBinder]::BindCommand($Node, $true).BoundParameters }
    catch { return $null }
}

function Test-PowerShellSplatted([System.Management.Automation.Language.CommandAst]$Node) {
    [bool]@($Node.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.VariableExpressionAst] -and $_.Splatted }).Count
}

function Test-PowerShellIoParameterNamed([System.Management.Automation.Language.CommandAst]$Node, [string[]]$Parameters, [string[]]$Bound) {
    foreach ($element in @($Node.CommandElements | Where-Object { $_ -is [System.Management.Automation.Language.CommandParameterAst] -and $Bound -notcontains $_.ParameterName })) {
        if (@($Parameters | Where-Object { $_.StartsWith($element.ParameterName, [StringComparison]::OrdinalIgnoreCase) }).Count) { return $true }
    }
    return $false
}

function Test-PowerShellIoParameter([System.Management.Automation.Language.CommandAst]$Node, [string]$Name) {
    if (-not $script:powerShellPureCommandIoParameters.ContainsKey($Name)) { return $false }
    if (Test-PowerShellSplatted -Node $Node) { return $true }
    $bound = Get-PowerShellBoundParameter -Node $Node
    if ($null -eq $bound) { return $true }
    $parameters = $script:powerShellPureCommandIoParameters[$Name]
    if (@($parameters | Where-Object { $bound.ContainsKey($_) }).Count) { return $true }
    Test-PowerShellIoParameterNamed -Node $Node -Parameters $parameters -Bound @($bound.Keys)
}

function Get-PowerShellDefinedName([System.Management.Automation.Language.Ast]$Ast) {
    @($Ast.FindAll({ param($n)
                $n -is [System.Management.Automation.Language.FunctionDefinitionAst] -or $n -is [System.Management.Automation.Language.TypeDefinitionAst] }, $true) |
            ForEach-Object Name)
}

$script:powerShellTextJoin = "`n"
$script:powerShellRepoNameCache = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
$script:powerShellDotSourceCache = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)
$script:powerShellSourceFactCache = [Collections.Generic.Dictionary[string, object]]::new([StringComparer]::Ordinal)

function ConvertTo-PowerShellNameSet([string[]]$Names) {
    , [Collections.Generic.HashSet[string]]::new([string[]]@($Names | Where-Object { $_ }), [StringComparer]::OrdinalIgnoreCase)
}

function Get-PowerShellRepoName([string[]]$Lines) {
    $text = $Lines -join $script:powerShellTextJoin
    if (-not $script:powerShellRepoNameCache.ContainsKey($text)) {
        $script:powerShellRepoNameCache[$text] = @(Get-PowerShellDefinedName -Ast (ConvertTo-PowerShellAst -Lines $Lines))
    }
    $script:powerShellRepoNameCache[$text]
}

function ConvertTo-PowerShellTypeKey([Type]$Type) {
    if ($Type.IsArray) { return ConvertTo-PowerShellTypeKey -Type $Type.GetElementType() }
    if ($Type.IsGenericType) { return $Type.GetGenericTypeDefinition().FullName }
    return $Type.FullName
}

function Get-PowerShellTypeKey([System.Management.Automation.Language.ITypeName]$TypeName) {
    $resolved = $null
    try { $resolved = $TypeName.GetReflectionType() } catch { $resolved = $null }
    if ($resolved) { return ConvertTo-PowerShellTypeKey -Type $resolved }
    if ($TypeName -is [System.Management.Automation.Language.ArrayTypeName]) { return Get-PowerShellTypeKey -TypeName $TypeName.ElementType }
    if ($TypeName -is [System.Management.Automation.Language.GenericTypeName]) { return Get-PowerShellTypeKey -TypeName $TypeName.TypeName }
    return $TypeName.FullName
}

function Get-PowerShellTypeCandidate([string]$Key) {
    $Key
    if (-not $Key.StartsWith($script:powerShellSystemNamespace, [StringComparison]::Ordinal)) { "$script:powerShellSystemNamespace$Key" }
}

function Test-PowerShellPureType([string]$Key, [string]$Member, [Collections.Generic.HashSet[string]]$Names, [bool]$ArgumentFreeConstructor) {
    foreach ($candidate in @(Get-PowerShellTypeCandidate -Key $Key)) {
        if ($Names.Contains($candidate) -or $script:powerShellPureTypes -contains $candidate) { return $true }
        if ($Member -and $script:powerShellPureMembers -contains "$candidate$script:powerShellMemberSeparator$Member") { return $true }
        if ($ArgumentFreeConstructor -and $script:powerShellPureConstructors -contains $candidate) { return $true }
    }
    return $false
}

function Test-PowerShellMixedType([string]$Key) {
    [bool]@(Get-PowerShellTypeCandidate -Key $Key | Where-Object { $script:powerShellMixedTypes -contains $_ }).Count
}

function Get-PowerShellMemberRoot([System.Management.Automation.Language.Ast]$Node) {
    $root = $Node
    while ($root -is [System.Management.Automation.Language.MemberExpressionAst] -and -not $root.Static) { $root = $root.Expression }
    return $root
}

function Get-PowerShellCallOperatorIoName([System.Management.Automation.Language.CommandAst]$Node) {
    $target = $Node.CommandElements[$script:isolationCommandNameIndex]
    $computed = $target -is [System.Management.Automation.Language.ScriptBlockExpressionAst] -or
        $target -is [System.Management.Automation.Language.VariableExpressionAst] -or
        $target -is [System.Management.Automation.Language.IndexExpressionAst] -or
        ($target -is [System.Management.Automation.Language.MemberExpressionAst] -and
            (Get-PowerShellMemberRoot -Node $target) -is [System.Management.Automation.Language.VariableExpressionAst])
    return $(if ($computed) { $null } else { $script:isolationCallFormat -f $target.Extent.Text })
}

function Get-PowerShellNewObjectIoName([System.Management.Automation.Language.CommandAst]$Node, [Collections.Generic.HashSet[string]]$Names) {
    if (Test-PowerShellSplatted -Node $Node) { return $script:powerShellNewObjectCommand }
    $bound = Get-PowerShellBoundParameter -Node $Node
    if ($null -eq $bound -or -not $bound.ContainsKey($script:powerShellNewObjectTypeParameter)) { return $script:powerShellNewObjectCommand }
    $written = $bound[$script:powerShellNewObjectTypeParameter].ConstantValue
    if ($written -isnot [string]) { return $script:powerShellNewObjectCommand }
    $resolved = $written -as [type]
    $key = if ($resolved) { ConvertTo-PowerShellTypeKey -Type $resolved } else { $written }
    $argumentFree = -not $bound.ContainsKey($script:powerShellNewObjectArgumentParameter)
    return $(if (Test-PowerShellPureType -Key $key -Names $Names -ArgumentFreeConstructor $argumentFree) { $null } else { $script:isolationNewObjectFormat -f $script:powerShellNewObjectCommand, $written })
}

function Get-PowerShellCommandIoName([System.Management.Automation.Language.CommandAst]$Node, [Collections.Generic.HashSet[string]]$Names) {
    if ($Node.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Dot) { return $null }
    if ($Node.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Ampersand) { return Get-PowerShellCallOperatorIoName -Node $Node }
    $name = $Node.GetCommandName()
    if (-not $name -or $Names.Contains($name)) { return $null }
    if (Test-PowerShellIoCommandName -Name $name -Names $Names) { return $name }
    if ($name -eq $script:powerShellNewObjectCommand) { return Get-PowerShellNewObjectIoName -Node $Node -Names $Names }
    return $(if (Test-PowerShellIoParameter -Node $Node -Name $name) { $name } else { $null })
}

function Get-PowerShellStaticIoName([System.Management.Automation.Language.MemberExpressionAst]$Node, [Collections.Generic.HashSet[string]]$Names) {
    if (-not $Node.Static) { return $null }
    $member = if ($Node.Member -is [System.Management.Automation.Language.StringConstantExpressionAst]) { $Node.Member.Value } else { $null }
    if ($Node.Expression -isnot [System.Management.Automation.Language.TypeExpressionAst] -or -not $member) { return "$($Node.Expression.Extent.Text)$script:powerShellMemberSeparator" }
    $key = Get-PowerShellTypeKey -TypeName $Node.Expression.TypeName
    $argumentFree = $member -eq $script:powerShellConstructorMember -and $Node -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and -not $Node.Arguments
    return $(if (Test-PowerShellPureType -Key $key -Member $member -Names $Names -ArgumentFreeConstructor $argumentFree) { $null } else { $script:isolationStaticFormat -f $key, $script:powerShellMemberSeparator, $member })
}

function Get-PowerShellCastIoName([System.Management.Automation.Language.ConvertExpressionAst]$Node, [Collections.Generic.HashSet[string]]$Names) {
    $key = Get-PowerShellTypeKey -TypeName $Node.Type.TypeName
    return $(if ((Test-PowerShellPureType -Key $key -Names $Names) -or (Test-PowerShellMixedType -Key $key)) { $null } else { $script:isolationCastFormat -f $key })
}

function Get-PowerShellIoName([System.Management.Automation.Language.Ast]$Node, [Collections.Generic.HashSet[string]]$Names) {
    if ($Node -is [System.Management.Automation.Language.CommandAst]) { return Get-PowerShellCommandIoName -Node $Node -Names $Names }
    if ($Node -is [System.Management.Automation.Language.MemberExpressionAst]) { return Get-PowerShellStaticIoName -Node $Node -Names $Names }
    if ($Node -is [System.Management.Automation.Language.ConvertExpressionAst]) { return Get-PowerShellCastIoName -Node $Node -Names $Names }
    return $null
}

function Get-PowerShellIoFinding([string[]]$Lines, [string]$Kind, [string[]]$RepoNames = @()) {
    $ast = ConvertTo-PowerShellAst -Lines $Lines
    $names = ConvertTo-PowerShellNameSet -Names (@(Get-PowerShellDefinedName -Ast $ast) + @($RepoNames))
    $seen = @{}
    foreach ($mock in $ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] -and $n.GetCommandName() -eq $script:isolationMockCommand }, $true)) {
        $target = Get-PowerShellMockName -Command $mock
        if ($target -and (Test-PowerShellIoCommandName -Name $target.Value -Names $names)) {
            $seen[$mock.Extent.StartLineNumber] = $true
            [pscustomobject]@{ Line = $mock.Extent.StartLineNumber; Raw = $Lines[$mock.Extent.StartLineNumber - $script:firstLineNumber].Trim(); Category = $script:mockIoCheck.Category; Disposition = $script:mockIoCheck.Disposition }
        }
    }
    $verdict = if ($Kind -eq $script:powerShellUnitTestKind) { $script:unitTestIoCheck } else { $script:logicIoCheck }
    foreach ($node in $ast.FindAll({ param($n)
                $n -is [System.Management.Automation.Language.CommandAst] -or $n -is [System.Management.Automation.Language.MemberExpressionAst] -or
                $n -is [System.Management.Automation.Language.ConvertExpressionAst] }, $true)) {
        $name = Get-PowerShellIoName -Node $node -Names $names
        if (-not $name) { continue }
        $line = $node.Extent.StartLineNumber
        if ($seen.ContainsKey($line)) { continue }
        $seen[$line] = $true
        [pscustomobject]@{ Line = $line; Raw = $Lines[$line - $script:firstLineNumber].Trim(); Category = $verdict.Category; Disposition = $verdict.Disposition }
    }
}

function Get-PowerShellMockName([System.Management.Automation.Language.CommandAst]$Command) {
    $named = @($Command.CommandElements | Select-Object -Skip $script:isolationMockNameCount | Where-Object {
            $_ -is [System.Management.Automation.Language.StringConstantExpressionAst] })
    $first, $null = $named
    $first
}

function ConvertTo-PowerShellAst([string[]]$Lines) {
    [System.Management.Automation.Language.Parser]::ParseInput(($Lines -join $script:isolationTextJoin), [ref]$null, [ref]$null)
}

function Get-PowerShellCommandAst([System.Management.Automation.Language.Ast]$Ast) {
    $Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.CommandAst] }, $true)
}

function Get-PowerShellDotSource([string[]]$Lines) {
    $text = $Lines -join $script:powerShellTextJoin
    if (-not $script:powerShellDotSourceCache.ContainsKey($text)) { $script:powerShellDotSourceCache[$text] = @(Get-PowerShellParsedDotSource -Lines $Lines) }
    $script:powerShellDotSourceCache[$text]
}

function Get-PowerShellParsedDotSource([string[]]$Lines) {
    foreach ($command in @(Get-PowerShellCommandAst -Ast (ConvertTo-PowerShellAst -Lines $Lines))) {
        if ($command.InvocationOperator -ne [Management.Automation.Language.TokenKind]::Dot) { continue }
        $leaves = @($command.FindAll({ param($n) $n -is [System.Management.Automation.Language.StringConstantExpressionAst] }, $true) |
                Where-Object { $_.Value -match $script:isolationScriptLeafPattern } | ForEach-Object { [Linq.Enumerable]::Last([string[]]($_.Value -split $script:isolationPathSplit)) })
        $leaf = if ($leaves.Count) { [Linq.Enumerable]::Last([string[]]$leaves) }
        if ($leaf) { [pscustomobject]@{ Name = $leaf; Line = $command.Extent.StartLineNumber } }
    }
}

function Get-PowerShellFunctionName([System.Management.Automation.Language.Ast]$Ast, [bool]$Nested) {
    @($Ast.FindAll({ param($n) $n -is [System.Management.Automation.Language.FunctionDefinitionAst] }, $Nested) | ForEach-Object Name)
}

function Get-PowerShellMockTarget([System.Management.Automation.Language.Ast]$Ast) {
    foreach ($command in @(Get-PowerShellCommandAst -Ast $Ast | Where-Object { $_.GetCommandName() -eq $script:isolationMockCommand })) {
        $target = Get-PowerShellMockName -Command $command
        if ($target) { $target.Value }
    }
}

function Add-PowerShellCalledName($Called, [System.Management.Automation.Language.Ast]$Ast) {
    foreach ($name in @(Get-PowerShellCommandAst -Ast $Ast | ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -and $_ -ne $script:isolationMockCommand })) {
        [void]$Called.Add($name)
    }
}

function Get-PowerShellSourceFact([string[]]$Lines) {
    $text = $Lines -join $script:powerShellTextJoin
    if (-not $script:powerShellSourceFactCache.ContainsKey($text)) {
        $sourceAst = ConvertTo-PowerShellAst -Lines $Lines
        $called = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
        Add-PowerShellCalledName -Called $called -Ast $sourceAst
        $script:powerShellSourceFactCache[$text] = [pscustomobject]@{ Functions = @(Get-PowerShellFunctionName -Ast $sourceAst -Nested $false); Called = @($called) }
    }
    $script:powerShellSourceFactCache[$text]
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
        $fact = Get-PowerShellSourceFact -Lines $source.Lines
        if (-not (Test-PowerShellAdapterFile -Name $source.Name -RelPath $source.Name)) {
            $called.UnionWith([string[]]$fact.Called)
            continue
        }
        foreach ($definition in $fact.Functions) {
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
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) { $i }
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
    if ($Kind.StartsWith($script:pythonKindPrefix)) { $code = $code -replace $script:pythonTrailingComment, [string]::Empty }
    $code
}

function Get-UnitIsolationLine([string]$Kind, [string[]]$Lines, [string[]]$RepoNames = @()) {
    if ($Kind.StartsWith($script:powerShellKindPrefix)) { return Get-PowerShellIoFinding -Lines $Lines -Kind $Kind -RepoNames $RepoNames }
    $checks = @(Get-UnitIsolationCheck -Kind $Kind)
    if (-not $checks.Count) { return }
    if (-not (Test-TextHoldsKeyword -Lines $Lines -Keywords @($checks | ForEach-Object Keywords))) { return }
    $comment = if ($Kind.StartsWith($script:pythonKindPrefix)) { $script:pythonCommentLine } else { $script:slashCommentLine }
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
            [pscustomobject]@{ Line = $Index + $script:firstLineNumber; Raw = $Line.Trim(); Category = $check.Category; Disposition = $check.Disposition }
        }
    }
}
