Set-StrictMode -Version Latest
$script:gateNodeModule = Split-Path -Leaf $PSCommandPath
$script:nodeLockFile = 'package-lock.json'
$script:nodePackageManifest = 'package.json'
$script:nodeModulesFolder = 'node_modules'
$script:nodePathSeparator = '/'
$script:nodeScopeMark = '@'
$script:nodeHiddenMark = '.'
$script:nodeLockPackages = 'packages'
$script:nodeLockVersion = 'version'
$script:nodeLockLink = 'link'
$script:nodeLockOptional = 'optional'
$script:nodeLockDevOptional = 'devOptional'
$script:nodeNotInstalledFormat = '{0} {1} not installed'
$script:nodeVersionDriftFormat = '{0} installed {1}, lockfile {2}'
$script:nodeExtraneousFormat = '{0} installed but not in the lockfile'
$script:workflowRunKey = 'run:'
$script:publishCommand = 'publish-bdd-results'
$script:publishAppOption = '--app'
$script:publishRunIdVariable = 'GITHUB_RUN_ID'
$script:publishReachedMark = "$($script:publishRunIdVariable) is not set"
$script:publishUsageMark = "Usage: $($script:publishCommand)"
$script:publishOutputJoin = "`n"
$script:publishNoLineFormat = "no '{0} {1}' line in {2}"
$script:publishNoMessagesFormat = 'no Cucumber messages at {0} under {1}, so the E2E step wrote none'
$script:publishUnreachedFormat = "the workflow's '{0} {1}' never reached the CLI: {2}"
$script:publishBlindControlFormat = 'control: without {0} the command did not stop at usage, so this step cannot tell a broken line from a working one: {1}'
$script:publishPassFormat = "'{0}' reached the CLI; the control without {1} stopped at usage"
$script:playwrightLocationLabel = 'Install location:'
$script:playwrightCompleteMarker = 'INSTALLATION_COMPLETE'
$script:playwrightInstalledDetail = "every browser this Playwright version needs is already installed ($($script:playwrightCompleteMarker) present)"

function Get-NodePackagePath([string]$Name) {
    $script:nodeModulesFolder + $script:nodePathSeparator + $Name
}

function Get-NodeInstallDrift([string]$packageRoot) {
    $wanted = (Read-GateFileText -Path (Join-Path $packageRoot $script:nodeLockFile) | ConvertFrom-Json -AsHashtable)[$script:nodeLockPackages]
    $prefix = $script:nodeModulesFolder + $script:nodePathSeparator
    $drift = @($wanted.Keys | Where-Object { $_.StartsWith($prefix, [StringComparison]::OrdinalIgnoreCase) } | Sort-Object |
            ForEach-Object { Get-LockedPackageDrift -packageRoot $packageRoot -Path $_ -entry $wanted[$_] })
    $drift += @(Get-InstalledTopLevelPackage -packageRoot $packageRoot | Where-Object { -not $wanted.ContainsKey($_) } | Sort-Object |
            ForEach-Object { $script:nodeExtraneousFormat -f $_ })
    @($drift)
}

function Get-LockedPackageDrift([string]$packageRoot, [string]$path, $entry) {
    if ($entry[$script:nodeLockLink]) { return }
    $manifest = Join-Path (Join-Path $packageRoot $path.Replace($script:nodePathSeparator, [IO.Path]::DirectorySeparatorChar)) $script:nodePackageManifest
    if (-not (Test-GatePath -Path $manifest)) {
        if (-not ($entry[$script:nodeLockOptional] -or $entry[$script:nodeLockDevOptional])) { $script:nodeNotInstalledFormat -f $path, $entry[$script:nodeLockVersion] }
        return
    }
    $installed = (Read-GateFileText -Path $manifest | ConvertFrom-Json -AsHashtable)[$script:nodeLockVersion]
    if ($installed -cne $entry[$script:nodeLockVersion]) { $script:nodeVersionDriftFormat -f $path, $installed, $entry[$script:nodeLockVersion] }
}

function Get-InstalledTopLevelPackage([string]$packageRoot) {
    foreach ($folder in Get-GateChildDirectory -Path (Join-Path $packageRoot $script:nodeModulesFolder) -Hidden) {
        $name = Split-Path -Leaf $folder
        if ($name.StartsWith($script:nodeHiddenMark)) { continue }
        if ($name.StartsWith($script:nodeScopeMark)) {
            Get-GateChildDirectory -Path $folder -Hidden | ForEach-Object { Get-NodePackagePath ($name + $script:nodePathSeparator + (Split-Path -Leaf $_)) }
        }
        else { Get-NodePackagePath $name }
    }
}

function Get-PublishLinePattern {
    [regex]::Escape($script:publishCommand) + '\s+' + [regex]::Escape($script:publishAppOption)
}

function Get-PublishCommandPrefix([string]$workflowText) {
    $published = Get-PublishLinePattern
    $line = $workflowText -split "`n" | Where-Object { $_ -match $published } | Select-Object -First 1
    if (-not $line) { return @() }
    $before = ($line -replace ('^\s*(' + [regex]::Escape($script:workflowRunKey) + '\s*)?'), '') -replace ($published + '.*$'), ''
    return @($before.Trim() -split '\s+' | Where-Object { $_ })
}

function Invoke-PublishCommand([string[]]$prefix, [string]$app, [string]$workingDirectory, [string]$messagesPath, [switch]$withoutApp) {
    $appArguments = $withoutApp ? @() : @($script:publishAppOption, $app)
    $arguments = @($prefix | Select-Object -Skip 1) + @($script:publishCommand) + $appArguments + @($messagesPath)
    return (Invoke-GateCommandInFolder -Command $prefix[0] -Arguments $arguments -WorkingDirectory $workingDirectory -Environment @{ $script:publishRunIdVariable = $null }) -join $script:publishOutputJoin
}

function Test-PublishCommandLine([string]$name, [string]$workflowPath, [string]$app, [string]$workingDirectory, [string]$messagesPath) {
    Use-GateModule $script:gateNodeModule
    $prefix = @(Get-PublishCommandPrefix -workflowText (Read-GateFileText -Path $workflowPath))
    if ($prefix.Count -eq 0) { Stop-GateRun $name ($script:publishNoLineFormat -f $script:publishCommand, $script:publishAppOption, $workflowPath) }
    if (-not (Test-GatePath -Path (Join-Path $workingDirectory $messagesPath))) {
        Stop-GateRun $name ($script:publishNoMessagesFormat -f $messagesPath, $workingDirectory)
    }
    $reached = Invoke-PublishCommand -prefix $prefix -app $app -workingDirectory $workingDirectory -messagesPath $messagesPath
    if (-not $reached.Contains($script:publishReachedMark, [StringComparison]::OrdinalIgnoreCase)) {
        Stop-GateRun $name ($script:publishUnreachedFormat -f ($prefix -join ' '), $script:publishCommand, $reached)
    }
    $control = Invoke-PublishCommand -prefix $prefix -app $app -workingDirectory $workingDirectory -messagesPath $messagesPath -withoutApp
    if (-not $control.Contains($script:publishUsageMark, [StringComparison]::OrdinalIgnoreCase)) {
        Stop-GateRun $name ($script:publishBlindControlFormat -f $script:publishAppOption, $control)
    }
    Write-Row $name $script:gatePassVerdict ($script:publishPassFormat -f ($prefix -join ' '), $script:publishAppOption)
}

function Test-PlaywrightBrowsersInstalled([string[]]$dryRunLines) {
    $pattern = '^\s*' + [regex]::Escape($script:playwrightLocationLabel) + '\s*(\S.*?)\s*$'
    $locations = @($dryRunLines | ForEach-Object { if ($_ -match $pattern) { $Matches[1] } })
    if ($locations.Count -eq 0) { return $false }
    return @($locations | Where-Object { -not (Test-GateFile -Path (Join-Path $_ $script:playwrightCompleteMarker)) }).Count -eq 0
}

function Install-PlaywrightBrowser([string]$name, [scriptblock]$dryRun, [scriptblock]$install) {
    Use-GateModule $script:gateNodeModule
    if (Test-PlaywrightBrowsersInstalled -dryRunLines @(& $dryRun 2>&1 | ForEach-Object { "$_" })) {
        Write-Row $name $script:gatePassVerdict $script:playwrightInstalledDetail
        return
    }
    $global:LASTEXITCODE = $null
    & $install
    Assert-StepExit $name
}
