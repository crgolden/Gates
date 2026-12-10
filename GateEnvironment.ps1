$script:gateEnvironmentVariable = 'GATE_ENVIRONMENT_DIRECTORY'
$script:machineEnvironmentSuffix = '.environment.json'
$script:everyRepoScope = '*'
$script:azCommand = 'az'
$script:keyVaultShowArguments = @('keyvault', 'secret', 'show')
$script:vaultNameOption = '--vault-name'
$script:secretNameOption = '--name'
$script:secretValueArguments = @('--query', 'value', '--output', 'tsv')
$script:placeholderUnset = 'the machine environment names {{{{{0}}}}}, which is set in neither this process nor the Machine scope'
$script:keyVaultUnreadable = 'Key Vault {0} holds no readable secret {1} (az exit {2})'
$script:environmentFileAbsent = 'the machine environment names a value in {0}, which is absent'
$script:environmentKeyAbsent = 'the machine environment names {0} in {1}, which does not hold it'
$script:environmentEntryShape = 'a machine environment entry is neither a string, a {"File": "<path>", "Key": "<key>"} nor a {"KeyVault": "<secret name>"} reference'
$script:keyVaultUndeclared = 'the machine environment names Key Vault secret {0} but declares no keyVault'
$script:machineEnvironmentLine = 'machine environment: {0} setting(s) for {1} from {2}'

function Get-GateEnvironmentDirectory {
    $directory = Get-GateVariable -Name $script:gateEnvironmentVariable
    if (-not [string]::IsNullOrWhiteSpace($directory)) { return $directory }
    return Get-GateScopedVariable -Name $script:gateEnvironmentVariable -Scope User
}

function Get-GateMachineEnvironmentPath([string]$Directory = (Get-GateEnvironmentDirectory), [string]$Machine = (Get-GateVariable -Name $script:machineNameVariable)) {
    if ([string]::IsNullOrWhiteSpace($Directory) -or [string]::IsNullOrWhiteSpace($Machine)) { return $null }
    $path = Join-Path $Directory ($Machine + $script:machineEnvironmentSuffix)
    if (Test-GateFile -Path $path) { return $path }
    return $null
}

function Get-GateEnvironmentEntry($Document, [string]$Repo) {
    $entries = [ordered]@{}
    foreach ($scope in @($script:everyRepoScope, $Repo)) {
        $section = $Document.repos.PSObject.Properties[$scope]
        if (-not $section) { continue }
        foreach ($entry in @($section.Value.PSObject.Properties)) { $entries[$entry.Name] = $entry.Value }
    }
    return $entries
}

function Resolve-GatePlaceholder([string]$Value) {
    return [regex]::Replace($Value, '\{\{([A-Za-z_][A-Za-z0-9_]*)\}\}', {
            param($match)
            $name = $match.Groups[1].Value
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
    $value = [string](Read-GateFileText -Path $Path | ConvertFrom-Json).$Key
    if ([string]::IsNullOrWhiteSpace($value)) { throw ($script:environmentKeyAbsent -f $Key, $Path) }
    return $value
}

function Resolve-GateEnvironmentValue($Value, [string]$Vault, [scriptblock]$ReadSecret, [string]$BaseDirectory) {
    if ($Value -is [string]) { return Resolve-GatePlaceholder $Value }
    $file = [string]$Value.File
    if (-not [string]::IsNullOrWhiteSpace($file)) {
        $path = if ([IO.Path]::IsPathRooted($file)) { $file } else { [IO.Path]::GetFullPath((Join-Path $BaseDirectory $file)) }
        return Read-GateFileValue -Path $path -Key ([string]$Value.Key)
    }
    $secret = [string]$Value.KeyVault
    if ([string]::IsNullOrWhiteSpace($secret)) { throw $script:environmentEntryShape }
    if ([string]::IsNullOrWhiteSpace($Vault)) { throw ($script:keyVaultUndeclared -f $secret) }
    return [string](& $ReadSecret $Vault $secret)
}

function Set-GateMachineEnvironment {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Repo, [string]$Path, [scriptblock]$ReadSecret = { param($Vault, $Name) Read-GateKeyVaultSecret -Vault $Vault -Name $Name })
    if (-not [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:gateRunKindVariable))) { return }
    if (-not $PSBoundParameters.ContainsKey('Path')) { $Path = Get-GateMachineEnvironmentPath }
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    $document = Read-GateFileText -Path $Path | ConvertFrom-Json
    $entries = Get-GateEnvironmentEntry -Document $document -Repo $Repo
    foreach ($name in $entries.Keys) {
        if (-not $PSCmdlet.ShouldProcess("env:$name", 'Set gate environment variable')) { continue }
        Set-GateVariable -Name $name -Value (Resolve-GateEnvironmentValue -Value $entries[$name] -Vault ([string]$document.keyVault) -ReadSecret $ReadSecret -BaseDirectory (Split-Path -Parent $Path))
    }
    Publish-GateLine -Text ($script:machineEnvironmentLine -f $entries.Count, $Repo, $Path)
}
