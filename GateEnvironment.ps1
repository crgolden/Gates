Set-StrictMode -Version Latest
$script:machineEnvironmentSuffix = '.environment.json'
$script:everyRepoScope = '*'
$script:environmentReposKey = 'repos'
$script:environmentVaultKey = 'keyVault'
$script:environmentFileKey = 'File'
$script:environmentKeyKey = 'Key'
$script:environmentKeyVaultKey = 'KeyVault'
$script:azCommand = 'az'
$script:keyVaultShowArguments = @('keyvault', 'secret', 'show')
$script:vaultNameOption = '--vault-name'
$script:secretNameOption = '--name'
$script:secretValueArguments = @('--query', 'value', '--output', 'tsv')
$script:placeholderUnset = 'the machine environment names {{{{{0}}}}}, which is set in neither this process nor the Machine scope'
$script:keyVaultUnreadable = 'Key Vault {0} holds no readable secret {1} (az exit {2})'
$script:environmentDirectoryAbsent = '{0} names the folder {1}, which is absent'
$script:environmentFileAbsent = 'the machine environment names a value in {0}, which is absent'
$script:environmentKeyAbsent = 'the machine environment names {0} in {1}, which does not hold it'
$script:environmentEntryShape = 'a machine environment entry is neither a string, a {"File": "<path>", "Key": "<key>"} nor a {"KeyVault": "<secret name>"} reference'
$script:keyVaultUndeclared = 'the machine environment names Key Vault secret {0} but declares no keyVault'
$script:machineEnvironmentLine = 'machine environment: {0} setting(s) for {1} from {2}'
$script:placeholderPattern = '\{\{([A-Za-z_][A-Za-z0-9_]*)\}\}'
$script:placeholderNameGroup = 1
$script:environmentPathParameter = 'Path'
$script:environmentTargetFormat = 'env:{0}'
$script:environmentSetAction = 'Set gate environment variable'

function Get-GateEnvironmentDirectory {
    $directory = Get-GateVariable -Name $script:gateEnvironmentVariable
    if (-not [string]::IsNullOrWhiteSpace($directory)) { return $directory }
    return Get-GateScopedVariable -Name $script:gateEnvironmentVariable -Scope User
}

function Get-GateMachineEnvironmentPath([string]$Directory = (Get-GateEnvironmentDirectory), [string]$Machine = (Get-GateMachineName)) {
    if ([string]::IsNullOrWhiteSpace($Directory) -or [string]::IsNullOrWhiteSpace($Machine)) { return $null }
    if (-not (Test-GateDirectory -Path $Directory)) { throw ($script:environmentDirectoryAbsent -f $script:gateEnvironmentVariable, $Directory) }
    $path = Join-Path $Directory ($Machine + $script:machineEnvironmentSuffix)
    if (Test-GateFile -Path $path) { return $path }
    return $null
}

function Read-GateEnvironmentDocument([string]$Path) {
    return Read-GateFileText -Path $Path | ConvertFrom-Json -AsHashtable
}

function Get-GateEnvironmentEntry([Collections.IDictionary]$Document, [string]$Repo) {
    $entries = [ordered]@{}
    $repos = $Document[$script:environmentReposKey]
    if ($null -eq $repos) { return $entries }
    foreach ($scope in @($script:everyRepoScope, $Repo)) {
        $section = $repos[$scope]
        if ($null -eq $section) { continue }
        foreach ($name in $section.Keys) { $entries[$name] = $section[$name] }
    }
    return $entries
}

function Resolve-GatePlaceholder([string]$Value) {
    return [regex]::Replace($Value, $script:placeholderPattern, {
            param($match)
            $name = $match.Groups[$script:placeholderNameGroup].Value
            $resolved = Get-GateVariable -Name $name
            if ([string]::IsNullOrWhiteSpace($resolved)) { $resolved = Get-GateScopedVariable -Name $name -Scope Machine }
            if ([string]::IsNullOrWhiteSpace($resolved)) { throw ($script:placeholderUnset -f $name) }
            return $resolved
        })
}

function Get-KeyVaultSecretArgument([string]$Vault, [string]$Name) {
    return @($script:keyVaultShowArguments) + @($script:vaultNameOption, $Vault, $script:secretNameOption, $Name) + $script:secretValueArguments
}

function Read-GateKeyVaultSecret([string]$Vault, [string]$Name) {
    $result = Invoke-GateCommand -Command $script:azCommand -Arguments (Get-KeyVaultSecretArgument -Vault $Vault -Name $Name)
    $value = $result.Output -join "`n"
    if ($result.ExitCode -ne $script:commandSucceeded -or [string]::IsNullOrWhiteSpace($value)) { throw ($script:keyVaultUnreadable -f $Vault, $Name, $result.ExitCode) }
    return $value
}

function Read-GateFileValue([string]$Path, [string]$Key) {
    if (-not (Test-GateFile -Path $Path)) { throw ($script:environmentFileAbsent -f $Path) }
    $value = [string](Read-GateEnvironmentDocument -Path $Path)[$Key]
    if ([string]::IsNullOrWhiteSpace($value)) { throw ($script:environmentKeyAbsent -f $Key, $Path) }
    return $value
}

function Resolve-GateEnvironmentValue($Value, [string]$Vault, [scriptblock]$ReadSecret, [string]$BaseDirectory) {
    if ($Value -is [string]) { return Resolve-GatePlaceholder $Value }
    $file = [string]$Value[$script:environmentFileKey]
    if (-not [string]::IsNullOrWhiteSpace($file)) {
        $path = if ([IO.Path]::IsPathRooted($file)) { $file } else { [IO.Path]::GetFullPath((Join-Path $BaseDirectory $file)) }
        return Read-GateFileValue -Path $path -Key ([string]$Value[$script:environmentKeyKey])
    }
    $secret = [string]$Value[$script:environmentKeyVaultKey]
    if ([string]::IsNullOrWhiteSpace($secret)) { throw $script:environmentEntryShape }
    if ([string]::IsNullOrWhiteSpace($Vault)) { throw ($script:keyVaultUndeclared -f $secret) }
    return [string](& $ReadSecret $Vault $secret)
}

function Set-GateMachineEnvironment {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Repo, [string]$Path, [scriptblock]$ReadSecret = { param($Vault, $Name) Read-GateKeyVaultSecret -Vault $Vault -Name $Name })
    if (-not [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable))) { return }
    if (-not $PSBoundParameters.ContainsKey($script:environmentPathParameter)) { $Path = Get-GateMachineEnvironmentPath }
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    $document = Read-GateEnvironmentDocument -Path $Path
    $entries = Get-GateEnvironmentEntry -Document $document -Repo $Repo
    foreach ($name in $entries.Keys) {
        if (-not $PSCmdlet.ShouldProcess(($script:environmentTargetFormat -f $name), $script:environmentSetAction)) { continue }
        Set-GateVariable -Name $name -Value (Resolve-GateEnvironmentValue -Value $entries[$name] -Vault ([string]$document[$script:environmentVaultKey]) -ReadSecret $ReadSecret -BaseDirectory (Split-Path -Parent $Path))
    }
    Publish-GateLine -Text ($script:machineEnvironmentLine -f $entries.Count, $Repo, $Path)
}
