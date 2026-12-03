$script:gateEnvironmentVariable = 'GATE_ENVIRONMENT_DIRECTORY'

function Get-GateEnvironmentDirectory {
    $directory = Get-GateVariable -Name $script:gateEnvironmentVariable
    if (-not [string]::IsNullOrWhiteSpace($directory)) { return $directory }
    return Get-GateScopedVariable -Name $script:gateEnvironmentVariable -Scope User
}

function Get-GateMachineEnvironmentPath([string]$Directory = (Get-GateEnvironmentDirectory), [string]$Machine = (Get-GateVariable -Name 'COMPUTERNAME')) {
    if ([string]::IsNullOrWhiteSpace($Directory) -or [string]::IsNullOrWhiteSpace($Machine)) { return $null }
    $path = Join-Path $Directory "$Machine.environment.json"
    if (Test-GateFile -Path $path) { return $path }
    return $null
}

function Get-GateEnvironmentEntry($Document, [string]$Repo) {
    $entries = [ordered]@{}
    foreach ($scope in @('*', $Repo)) {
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
            if ([string]::IsNullOrWhiteSpace($resolved)) { throw "the machine environment names {{$name}}, which is set in neither this process nor the Machine scope" }
            return $resolved
        })
}

function Read-GateKeyVaultSecret([string]$Vault, [string]$Name) {
    $result = Invoke-GateCommand -Command 'az' -Arguments @('keyvault', 'secret', 'show', '--vault-name', $Vault, '--name', $Name, '--query', 'value', '--output', 'tsv')
    $value = $result.Output -join "`n"
    if ($result.ExitCode -ne 0 -or [string]::IsNullOrWhiteSpace($value)) { throw "Key Vault $Vault holds no readable secret $Name (az exit $($result.ExitCode))" }
    return $value
}

function Read-GateFileValue([string]$Path, [string]$Key) {
    if (-not (Test-GateFile -Path $Path)) { throw "the machine environment names a value in $Path, which is absent" }
    $value = [string](Read-GateFileText -Path $Path | ConvertFrom-Json).$Key
    if ([string]::IsNullOrWhiteSpace($value)) { throw "the machine environment names $Key in $Path, which does not hold it" }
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
    if ([string]::IsNullOrWhiteSpace($secret)) { throw 'a machine environment entry is neither a string, a {"File": "<path>", "Key": "<key>"} nor a {"KeyVault": "<secret name>"} reference' }
    if ([string]::IsNullOrWhiteSpace($Vault)) { throw "the machine environment names Key Vault secret $secret but declares no keyVault" }
    return [string](& $ReadSecret $Vault $secret)
}

function Set-GateMachineEnvironment {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Repo, [string]$Path, [scriptblock]$ReadSecret = { param($Vault, $Name) Read-GateKeyVaultSecret -Vault $Vault -Name $Name })
    if (-not [string]::IsNullOrWhiteSpace($(Get-GateVariable 'GATE_RUN_KIND'))) { return }
    if (-not $PSBoundParameters.ContainsKey('Path')) { $Path = Get-GateMachineEnvironmentPath }
    if ([string]::IsNullOrWhiteSpace($Path)) { return }
    $document = Read-GateFileText -Path $Path | ConvertFrom-Json
    $entries = Get-GateEnvironmentEntry -Document $document -Repo $Repo
    foreach ($name in $entries.Keys) {
        if (-not $PSCmdlet.ShouldProcess("env:$name", 'Set gate environment variable')) { continue }
        Set-GateVariable -Name $name -Value (Resolve-GateEnvironmentValue -Value $entries[$name] -Vault ([string]$document.keyVault) -ReadSecret $ReadSecret -BaseDirectory (Split-Path -Parent $Path))
    }
    Publish-GateLine -Text ("machine environment: {0} setting(s) for {1} from {2}" -f $entries.Count, $Repo, $Path)
}
