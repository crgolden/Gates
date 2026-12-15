Set-StrictMode -Version Latest
$script:childPowerShell = 'pwsh'
$script:childPowerShellFileArguments = @('-NoProfile', '-File')
$script:gateRunKindVariable = 'GATE_RUN_KIND'
$script:gateTriageRunKind = 'triage'
$script:gateRunKindRefusal = "{0} '{1}' is neither unset nor {2}"
$script:machineNameVariable = 'COMPUTERNAME'
$script:commandSucceeded = 0
$script:commandFailed = 1
$script:pythonModuleOption = '-m'
$script:typeCheckModule = 'mypy'
$script:processVariableTarget = 'env:{0}'
$script:processSetAction = 'Set'
$script:processFolderAction = 'Set-Location'
$script:commandLookupTarget = 'PostCommandLookupAction'

function Get-GateVariable([string]$Name) {
    [Environment]::GetEnvironmentVariable($Name)
}

function Get-GateScopedVariable([string]$Name, [EnvironmentVariableTarget]$Scope) {
    [Environment]::GetEnvironmentVariable($Name, $Scope)
}

function Set-GateVariable {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name, [AllowNull()][object]$Value)
    if ($PSCmdlet.ShouldProcess(($script:processVariableTarget -f $Name), $script:processSetAction)) { [Environment]::SetEnvironmentVariable($Name, $(if ($null -eq $Value) { [NullString]::Value } else { [string]$Value })) }
}

function Enter-GateFolder([string]$Path) {
    Push-Location -LiteralPath $Path
}

function Exit-GateFolder {
    Pop-Location
}

function Get-GateFolder {
    (Get-Location).ProviderPath
}

function Set-GateFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, $script:processFolderAction)) { Set-Location -LiteralPath $Path }
}

function Get-GateProcess([int]$Id) {
    Get-Process -Id $Id -ErrorAction SilentlyContinue
}

function Get-GateCimInstance([string]$ClassName) {
    Get-CimInstance $ClassName -ErrorAction Stop
}

function Get-GateProcessorCount {
    [Environment]::ProcessorCount
}

function Get-GateTempFolder {
    [IO.Path]::GetTempPath()
}

function Get-GateCommandLookupAction {
    $ExecutionContext.InvokeCommand.PostCommandLookupAction
}

function Set-GateCommandLookupAction {
    [CmdletBinding(SupportsShouldProcess)]
    param([AllowNull()][scriptblock]$Action)
    if ($PSCmdlet.ShouldProcess($script:commandLookupTarget, $script:processSetAction)) { $ExecutionContext.InvokeCommand.PostCommandLookupAction = $Action }
}

function Import-GateModule([string]$Name, [string]$RequiredVersion, [switch]$Force) {
    Import-Module $Name -RequiredVersion $RequiredVersion -Force:$Force
}

function Get-GateAvailableModule([string]$Name) {
    Get-Module -ListAvailable -Name $Name
}

function Install-GateModule([string]$Name, [string]$RequiredVersion, [string]$Scope, [string]$Repository) {
    Install-Module -Name $Name -RequiredVersion $RequiredVersion -Scope $Scope -Repository $Repository -Force -SkipPublisherCheck -AllowClobber -ErrorAction Stop
}

function Invoke-GatePester([hashtable]$Configuration) {
    Invoke-Pester -Configuration (New-PesterConfiguration -Hashtable $Configuration)
}

function Invoke-GateAnalyzer([string]$Path, [hashtable]$Options = @{}) {
    Invoke-ScriptAnalyzer -Path $Path @Options
}

function Invoke-GateNative([string]$Command, [string[]]$Arguments) {
    & $Command @Arguments
}

function Find-GateCommandPath([string]$Name) {
    $found, $null = @(Get-Command $Name -CommandType Application -ErrorAction SilentlyContinue)
    if ($found) { $found.Source }
}

function Invoke-GateCommand([string]$Command, [string[]]$Arguments) {
    $global:LASTEXITCODE = $null
    $output = @(& $Command @Arguments 2>$null)
    [pscustomobject]@{ ExitCode = $global:LASTEXITCODE; Output = [string[]]$output }
}

function Invoke-GateCommandWithError([string]$Command, [string[]]$Arguments) {
    $global:LASTEXITCODE = $null
    $output = @(& $Command @Arguments 2>&1 | ForEach-Object { "$_" })
    [pscustomobject]@{ ExitCode = $global:LASTEXITCODE; Output = [string[]]$output }
}

function Invoke-GateScriptToLog([string]$Script, [string[]]$Arguments, [string]$LogPath) {
    $global:LASTEXITCODE = $null
    & pwsh -File $Script @Arguments *>&1 | ForEach-Object { "$_" } | Tee-Object -FilePath $LogPath | ForEach-Object { Write-Information -MessageData $_ }
    $global:LASTEXITCODE
}
