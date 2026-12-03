function Get-NodeInstallDrift([string]$packageRoot) {
    $wanted = (Read-GateFileText -Path (Join-Path $packageRoot 'package-lock.json') | ConvertFrom-Json -AsHashtable)['packages']
    $drift = @($wanted.Keys | Where-Object { $_ -like 'node_modules/*' } | Sort-Object |
            ForEach-Object { Get-LockedPackageDrift -packageRoot $packageRoot -Path $_ -entry $wanted[$_] })
    $drift += @(Get-InstalledTopLevelPackage -packageRoot $packageRoot | Where-Object { -not $wanted.ContainsKey($_) } | Sort-Object |
            ForEach-Object { "$_ installed but not in the lockfile" })
    @($drift)
}

function Get-LockedPackageDrift([string]$packageRoot, [string]$path, $entry) {
    if ($entry['link']) { return }
    $manifest = Join-Path $packageRoot ($path.Replace('/', '\') + '\package.json')
    if (-not (Test-GatePath -Path $manifest)) {
        if (-not ($entry['optional'] -or $entry['devOptional'])) { "$path $($entry['version']) not installed" }
        return
    }
    $installed = (Read-GateFileText -Path $manifest | ConvertFrom-Json -AsHashtable)['version']
    if ($installed -cne $entry['version']) { "$path installed $installed, lockfile $($entry['version'])" }
}

function Get-InstalledTopLevelPackage([string]$packageRoot) {
    foreach ($folder in Get-GateChildDirectory -Path (Join-Path $packageRoot 'node_modules') -Hidden) {
        $name = Split-Path -Leaf $folder
        if ($name.StartsWith('.')) { continue }
        if ($name.StartsWith('@')) { Get-GateChildDirectory -Path $folder -Hidden | ForEach-Object { "node_modules/$name/$(Split-Path -Leaf $_)" } }
        else { "node_modules/$name" }
    }
}

function Get-PublishCommandPrefix([string]$workflowText) {
    $line = $workflowText -split "`n" | Where-Object { $_ -match 'publish-bdd-results\s+--app' } | Select-Object -First 1
    if (-not $line) { return @() }
    $before = ($line -replace '^\s*(run:\s*)?', '') -replace 'publish-bdd-results\s+--app.*$', ''
    return @($before.Trim() -split '\s+' | Where-Object { $_ })
}

function Invoke-PublishCommand([string[]]$prefix, [string]$app, [string]$workingDirectory, [string]$messagesPath, [switch]$withoutApp) {
    $appArguments = $withoutApp ? @() : @('--app', $app)
    $arguments = @($prefix | Select-Object -Skip 1) + @('publish-bdd-results') + $appArguments + @($messagesPath)
    return (Invoke-GateCommandInFolder -Command $prefix[0] -Arguments $arguments -WorkingDirectory $workingDirectory -Environment @{ GITHUB_RUN_ID = $null }) -join "`n"
}

function Test-PublishCommandLine([string]$name, [string]$workflowPath, [string]$app, [string]$workingDirectory, [string]$messagesPath) {
    Use-GateModule 'GateNode.ps1'
    $prefix = Get-PublishCommandPrefix -workflowText (Read-GateFileText -Path $workflowPath)
    if ($prefix.Count -eq 0) { Stop-GateRun $name "no 'publish-bdd-results --app' line in $workflowPath" }
    if (-not (Test-GatePath -Path (Join-Path $workingDirectory $messagesPath))) {
        Stop-GateRun $name "no Cucumber messages at $messagesPath under $workingDirectory, so the E2E step wrote none"
    }
    $reached = Invoke-PublishCommand -prefix $prefix -app $app -workingDirectory $workingDirectory -messagesPath $messagesPath
    if ($reached -notmatch 'GITHUB_RUN_ID is not set') {
        Stop-GateRun $name "the workflow's '$($prefix -join ' ') publish-bdd-results' never reached the CLI: $reached"
    }
    $control = Invoke-PublishCommand -prefix $prefix -app $app -workingDirectory $workingDirectory -messagesPath $messagesPath -withoutApp
    if ($control -notmatch 'Usage: publish-bdd-results') {
        Stop-GateRun $name "control: without --app the command did not stop at usage, so this step cannot tell a broken line from a working one: $control"
    }
    Write-Row $name 'PASS' "'$($prefix -join ' ')' reached the CLI; the control without --app stopped at usage"
}

function Test-PlaywrightBrowsersInstalled([string[]]$dryRunLines) {
    $locations = @($dryRunLines | ForEach-Object { if ($_ -match '^\s*Install location:\s*(\S.*?)\s*$') { $Matches[1] } })
    if ($locations.Count -eq 0) { return $false }
    return @($locations | Where-Object { -not (Test-GateFile -Path (Join-Path $_ 'INSTALLATION_COMPLETE')) }).Count -eq 0
}

function Install-PlaywrightBrowser([string]$name, [scriptblock]$dryRun, [scriptblock]$install) {
    Use-GateModule 'GateNode.ps1'
    if (Test-PlaywrightBrowsersInstalled -dryRunLines @(& $dryRun 2>&1 | ForEach-Object { "$_" })) {
        Write-Row $name 'PASS' 'every browser this Playwright version needs is already installed (INSTALLATION_COMPLETE present)'
        return
    }
    $global:LASTEXITCODE = $null
    & $install
    Assert-StepExit $name
}
