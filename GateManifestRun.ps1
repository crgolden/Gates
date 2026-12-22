Set-StrictMode -Version Latest
$script:gateManifestAnalyzerEntry = 'Invoke-GateScriptAnalyzer.ps1'
$script:gateManifestAnalyzerToolFiles = @($script:gateManifestAnalyzerEntry, 'ScriptAnalyzerReport.ps1', 'gate-dependencies.json')
$script:gateManifestAnalyzerPathOption = '-Path'
$script:gateManifestAnalyzerSettingsOption = '-Settings'
$script:tokenFormat = '{{{0}}}'
$script:repoToken = 'repo'
$script:outputToken = 'output'
$script:inspectCacheToken = 'inspectCache'
$script:sonarBranchToken = 'sonarBranch'
$script:sonarProjectToken = 'sonarProject'
$script:workflowToken = 'workflow'
$script:settingTokenFormat = 'setting:{0}'
$script:nodeLockMarker = 'node_modules/.package-lock.json'
$script:nodeBinMarker = 'node_modules/.bin/{0}{1}'
$script:nodeWindowsShimSuffix = '.cmd'
$script:nodeShimSuffix = if ($IsWindows) { $script:nodeWindowsShimSuffix }
$script:nodeIncomplete = 'incomplete install ({0} missing); run npm ci deliberately first'
$script:nodeDrift = "node_modules is not the lockfile's tree ({0} difference(s): {1}); run npm ci deliberately first"
$script:nodeDriftShown = 3
$script:nodeDriftJoin = '; '
$script:nodeInstalledDetail = '{0} present; every package matches package-lock.json'
$script:toolPresentDetail = 'present on PATH'
$script:toolMissingDetail = 'not on PATH'
$script:deliveryDetail = 'a delivery step, not a check'
$script:pesterStepRunner = 'Invoke-PesterStep.ps1'
$script:pathsOption = '-Paths'
$script:throttleOption = '-Throttle'
$script:sequentialOption = '-Sequential'
$script:isolatedOption = '-Isolated'
$script:coverageOption = '-Coverage'
$script:reportOption = '-Report'
$script:optionValueJoin = ','
$script:strykerCommand = @('dotnet', 'stryker')
$script:strykerConfigOption = '--config-file'
$script:strykerOutputOption = '--output'
$script:strykerVersionOption = '--version'
$script:strykerReporterOption = '--reporter'
$script:strykerDashboardReporter = 'dashboard'
$script:strykerConfigKey = 'stryker-config'
$script:strykerProjectInfoKey = 'project-info'
$script:strykerReport = 'reports/mutation-report.json'
$script:strykerKeyVariable = 'STRYKER_DASHBOARD_API_KEY'
$script:strykerKeyMissing = '{0} is not in the environment'
$script:strykerNoUploader = 'the entry point named no Stryker report uploader'
$script:nodeCommand = 'node'
$script:javaHomeVariable = 'JAVA_HOME'
$script:defaultTestFloor = 1
$script:gateManifestModules = @('GateManifest.ps1', 'GateManifestRun.ps1')

function Expand-ManifestToken([string]$Text, [hashtable]$Tokens) {
    foreach ($name in $Tokens.Keys) { $Text = $Text.Replace(($script:tokenFormat -f $name), [string]$Tokens[$name]) }
    return $Text
}

function Resolve-ManifestPath([string]$Path, [hashtable]$Tokens) {
    $expanded = Expand-ManifestToken -Text $Path -Tokens $Tokens
    if ([IO.Path]::IsPathRooted($expanded)) { return $expanded }
    return Join-Path $Tokens.repo $expanded
}

function Get-ManifestStepInput($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    $patterns = @($Step.Inputs)
    if ($patterns -contains $script:wholeRepoInput) { return $patterns }
    return @($patterns) + $script:gateManifestFile
}

function Get-ManifestSonarBranch($Manifest) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    if (-not [string]::IsNullOrWhiteSpace($Manifest.Sonar.Branch)) { return [string]$Manifest.Sonar.Branch }
    Get-SonarBranchName
}

function Get-ManifestTokenTable($Manifest, [string]$RepoPath) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $output = Get-GateOutputDirectory $Manifest.Repo
    $tokens = @{
        $script:repoToken = $RepoPath; $script:outputToken = $output; $script:inspectCacheToken = (New-InspectCodeCache $output); $script:sonarBranchToken = (Get-ManifestSonarBranch -Manifest $Manifest)
        $script:sonarProjectToken = [string]$Manifest.Sonar.ProjectKey; $script:workflowToken = [string]$Manifest.Workflow
    }
    foreach ($setting in @(Get-ManifestSetting -Manifest $Manifest -RepoPath $RepoPath)) { $tokens[($script:settingTokenFormat -f $setting.Name)] = [string]$setting.Value }
    return $tokens
}

function Get-ManifestSetting($Manifest, [string]$RepoPath) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    if ([string]::IsNullOrWhiteSpace($Manifest.Settings)) { return @() }
    return @((Read-GateFileText -Path (Join-Path $RepoPath $Manifest.Settings) | ConvertFrom-Json).PSObject.Properties)
}

function Get-ManifestWorkingFolder($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    if ($Step.WorkingDirectory) { return Resolve-ManifestPath -Path $Step.WorkingDirectory -Tokens $Tokens }
    return $Tokens.repo
}

function Invoke-ManifestNodeInstall($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    Use-GateModule $script:gateNodeModule
    $name = [string]$Step.Name
    $packageRoot = Get-ManifestWorkingFolder -Step $Step -Tokens $Tokens
    $markers = @($script:nodeLockMarker) + @($Step.NodeInstall | ForEach-Object { $script:nodeBinMarker -f $_, $script:nodeShimSuffix })
    $absent = @($markers | Where-Object { -not (Test-GatePath -Path (Join-Path $packageRoot $_)) })
    if ($absent.Count) { Stop-GateRun $name ($script:nodeIncomplete -f ($absent -join $script:manifestListJoin)) }
    $drift = @(Get-NodeInstallDrift -packageRoot $packageRoot)
    if ($drift.Count) { Stop-GateRun $name ($script:nodeDrift -f $drift.Count, (($drift | Select-Object -First $script:nodeDriftShown) -join $script:nodeDriftJoin)) }
    Write-Row $name $script:gatePassVerdict ($script:nodeInstalledDetail -f (@($Step.NodeInstall) -join $script:manifestListJoin))
}

function Test-ManifestKindStep($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    [bool]($Step.Tool -or $null -ne $Step.NodeInstall -or $Step.PlaywrightInstall -or $Step.PublishCommand -or $Step.Mutation -or $Step.JsonSchema -or $Step.ScriptAnalyzer -or $Step.Pester)
}

function Get-ManifestScriptAnalyzerCommand([hashtable]$Tokens, [string]$LibraryRoot = $PSScriptRoot) {
    @($script:childPowerShell) + $script:childPowerShellFileArguments + @(
        (Join-Path $LibraryRoot $script:gateManifestAnalyzerEntry), $script:gateManifestAnalyzerPathOption, $Tokens.repo,
        $script:gateManifestAnalyzerSettingsOption, (Join-Path $Tokens.repo $script:gateManifestAnalyzerSettings))
}

function Invoke-ManifestKindStep($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    if ($Step.Tool) {
        if (Find-GateCommandPath -Name $Step.Tool) { Write-Row $name $script:gatePassVerdict $script:toolPresentDetail } else { Stop-GateRun $name $script:toolMissingDetail }
        return
    }
    if ($null -ne $Step.NodeInstall) { Invoke-ManifestNodeInstall -Step $Step -Tokens $Tokens; return }
    $folder = Get-ManifestWorkingFolder -Step $Step -Tokens $Tokens
    if ($Step.PlaywrightInstall) {
        $manifestDryRun, $manifestInstall = @($Step.PlaywrightInstall.DryRun), @($Step.PlaywrightInstall.Install)
        Install-PlaywrightBrowser $name { Invoke-ManifestCommand -Command $manifestDryRun -Folder $folder } { Invoke-ManifestCommand -Command $manifestInstall -Folder $folder }
        return
    }
    if ($Step.PublishCommand) {
        Test-PublishCommandLine $name (Join-Path $Tokens.repo $Tokens.workflow) ([string]$Step.PublishCommand.App) $folder (Expand-ManifestToken -Text ([string]$Step.PublishCommand.Messages) -Tokens $Tokens)
        return
    }
    if ($Step.Mutation) {
        $mutationStep, $mutationTokens = $Step, $Tokens
        Invoke-SlotFreeStep -Step { Invoke-ManifestMutation -Step $mutationStep -Tokens $mutationTokens }
        return
    }
    if ($Step.JsonSchema) {
        Test-JsonSchemaStep -Name $name -RepoPath $Tokens.repo -Patterns @($Step.JsonSchema) -Files @($script:gateManifest.Keys)
        return
    }
    if ($Step.ScriptAnalyzer) {
        foreach ($file in $script:gateManifestAnalyzerToolFiles) { Use-GateModule $file }
        Invoke-ManifestCommand -Command (Get-ManifestScriptAnalyzerCommand -Tokens $Tokens) -Folder $Tokens.repo
        Assert-StepExit $name
        return
    }
    Invoke-ManifestCommand -Command (Get-ManifestPesterCommand -Pester $Step.Pester -Tokens $Tokens -Throttle (Get-StepConcurrency)) -Folder $Tokens.repo
    Assert-StepExit $name
}

function Get-ManifestPesterCommand($Pester, [hashtable]$Tokens, [int]$Throttle, [string]$LibraryRoot = $PSScriptRoot) {
    $Pester = Complete-GateTable -Table $Pester -Keys $script:gateManifestPesterKeys
    $command = @($script:childPowerShell) + $script:childPowerShellFileArguments + @((Join-Path $LibraryRoot $script:pesterStepRunner), $script:repoPathOption, $Tokens.repo, $script:pathsOption, (@($Pester.Paths) -join $script:optionValueJoin))
    if ($Pester.Isolated -eq $true) { $command += $script:isolatedOption }
    $command += @($script:throttleOption, "$Throttle")
    if ($null -ne $Pester.Parallel -and -not $Pester.Parallel) { $command += $script:sequentialOption }
    if ($Pester.Coverage) { $command += @($script:coverageOption, (@($Pester.Coverage) -join $script:optionValueJoin), $script:reportOption, (Resolve-ManifestPath -Path $Pester.Report -Tokens $Tokens)) }
    return $command
}

function Get-ManifestMutationCommand($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $config = Resolve-ManifestPath -Path $Step.Mutation.Config -Tokens $Tokens
    $strykerConfig = (Read-GateFileText -Path $config | ConvertFrom-Json).$($script:strykerConfigKey)
    $command = @($script:strykerCommand) + @($script:strykerConfigOption, $config, $script:strykerOutputOption, (Resolve-ManifestPath -Path $Step.Mutation.Output -Tokens $Tokens))
    if (-not $Step.Mutation.Dashboard) { return $command }
    return $command + @($script:strykerVersionOption, $Tokens.sonarBranch) + @($strykerConfig.reporters | Where-Object { $_ -cne $script:strykerDashboardReporter } | ForEach-Object { $script:strykerReporterOption, $_ })
}

function Invoke-ManifestMutation($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    if ($Step.Mutation.Dashboard -and [string]::IsNullOrWhiteSpace($(Get-GateVariable $script:strykerKeyVariable))) { Stop-GateRun $name ($script:strykerKeyMissing -f $script:strykerKeyVariable); return }
    if ($Step.Mutation.Dashboard -and [string]::IsNullOrWhiteSpace($script:gateManifestStrykerUploader)) { Stop-GateRun $name $script:strykerNoUploader; return }
    $output = Resolve-ManifestPath -Path $Step.Mutation.Output -Tokens $Tokens
    if (Test-GatePath -Path $output) { Remove-GatePath -Path $output }
    Invoke-ManifestCommand -Command (Get-ManifestMutationCommand -Step $Step -Tokens $Tokens) -Folder (Resolve-ManifestPath -Path $Step.Mutation.Folder -Tokens $Tokens)
    if (-not $Step.Mutation.Dashboard) { Assert-StepExit $name; return }
    if ($global:LASTEXITCODE -ne $script:commandSucceeded) { Assert-StepExit $name; return }
    $project = (Read-GateFileText -Path (Resolve-ManifestPath -Path $Step.Mutation.Config -Tokens $Tokens) | ConvertFrom-Json).$($script:strykerConfigKey).$($script:strykerProjectInfoKey).name
    Invoke-ManifestCommand -Command @($script:nodeCommand, $script:gateManifestStrykerUploader, (Join-Path $output $script:strykerReport), $project, $Tokens.sonarBranch) -Folder $Tokens.repo
    Assert-StepExit $name
}

function Complete-ManifestStep($Step, [hashtable]$Tokens) {
    $Step = Complete-GateManifestStep -Step $Step
    $name = [string]$Step.Name
    if ($Step.Check.Trx) {
        $floor = if ($null -ne $Step.Check.Floor) { [int]$Step.Check.Floor } else { $script:defaultTestFloor }
        Test-Trx $name (Resolve-ManifestPath -Path $Step.Check.Trx -Tokens $Tokens) $global:LASTEXITCODE -floor $floor
        return
    }
    if ($Step.Check.Sarif) { Test-Sarif $name (Resolve-ManifestPath -Path $Step.Check.Sarif -Tokens $Tokens); return }
    if ([string]$Step.Sonar -cin $script:sonarScanRole, $script:sonarEndRole) { Assert-SonarScanExit $name $Tokens.sonarProject $Tokens.sonarBranch; return }
    Assert-StepExit $name
}

function Get-ManifestStepEnvironment($Step) {
    $Step = Complete-GateManifestStep -Step $Step
    $environment = @{}
    if ($null -ne $Step.Environment) {
        foreach ($name in @($Step.Environment.Keys | Where-Object { $_ })) { $environment[$name] = [string]$Step.Environment[$name] }
    }
    if ($Step.Sonar -cin $script:sonarBeginRole, $script:sonarBuildRole, $script:sonarScanRole, $script:sonarEndRole) { $environment[$script:javaHomeVariable] = Get-SonarScannerJavaHome ([string]$Step.Name) }
    return $environment
}

function Invoke-ManifestStepBody($Step, [hashtable]$Tokens, [hashtable]$State) {
    $Step = Complete-GateManifestStep -Step $Step
    foreach ($module in $script:gateManifestModules) { Use-GateModule $module }
    $name = [string]$Step.Name
    if (Test-ManifestKindStep -Step $Step) {
        Invoke-ManifestKindStep -Step $Step -Tokens $Tokens
        return
    }
    if ([string]::Equals([string]$Step.Sonar, $script:sonarIssuesRole, [StringComparison]::Ordinal)) {
        Assert-NoOpenSonarIssue $name $Tokens.sonarProject $Tokens.sonarBranch $State.SonarStartedAt
        return
    }
    if ($Step.Sonar -cin $script:sonarBeginRole, $script:sonarScanRole) { $State.SonarStartedAt = [DateTimeOffset]::UtcNow }
    foreach ($path in @($Step.Remove | Where-Object { $_ } | ForEach-Object { Resolve-ManifestPath -Path $_ -Tokens $Tokens })) {
        if (Test-GatePath -Path $path) { Remove-GatePath -Path $path }
    }
    $folder = if ($Step.WorkingDirectory) { Resolve-ManifestPath -Path $Step.WorkingDirectory -Tokens $Tokens } else { $Tokens.repo }
    Invoke-ManifestCommand -Command @($Step.Run | ForEach-Object { Expand-ManifestToken -Text $_ -Tokens $Tokens }) -Folder $folder -Environment (Get-ManifestStepEnvironment -Step $Step)
    Complete-ManifestStep -Step $Step -Tokens $Tokens
}

function Register-ManifestStep($Manifest) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    $steps = @($Manifest.Steps | Where-Object { -not $_.Delivery })
    Register-GateStep @($steps | ForEach-Object { [string]$_.Name })
    foreach ($step in $steps) { Register-StepInput ([string]$step.Name) @(Get-ManifestStepInput -Step $step) }
    $volatile = @($steps | Where-Object { $_.Volatile } | ForEach-Object { [string]$_.Name })
    if ($volatile.Count) { Register-VolatileStep $volatile }
}

function Invoke-ManifestGate($Manifest, [string]$RepoPath) {
    $Manifest = Complete-GateManifest -Manifest $Manifest
    Register-ManifestStep -Manifest $Manifest
    return Invoke-Gate {
        Initialize-GateState $Manifest.Repo $RepoPath
        Invoke-GateLibraryStep
        $tierTokens = Get-ManifestTokenTable -Manifest $Manifest -RepoPath $RepoPath
        $tierState = @{ SonarStartedAt = $null }
        $checks = @($Manifest.Steps | Where-Object { -not $_.Delivery })
        $fast = @($checks | Where-Object { (Get-ManifestStepTier -Step $_) -ceq $script:fastTier })
        Invoke-ManifestTier -Steps $fast -Tokens $tierTokens -State $tierState -Fast
        Invoke-GateCatalogStep
        foreach ($delivery in @($Manifest.Steps | Where-Object { $_.Delivery })) { Write-Row ([string]$delivery.Name) $script:gateNotRunVerdict $script:deliveryDetail }
        Complete-FastTier
        Invoke-ManifestTier -Steps @($checks | Where-Object { (Get-ManifestStepTier -Step $_) -cne $script:fastTier }) -Tokens $tierTokens -State $tierState
        Complete-Gate
    }
}

function Invoke-ManifestTier([object[]]$Steps, [hashtable]$Tokens, [hashtable]$State, [switch]$Fast) {
    $manifestTokens, $manifestState = $Tokens, $State
    foreach ($manifestStep in $Steps) {
        Invoke-GateStep -Name ([string]$manifestStep.Name) -Needs @($manifestStep.Needs | Where-Object { $_ }) -Always:([bool]($Fast -or $manifestStep.Always -or $manifestStep.Sonar)) -Body {
            Invoke-ManifestStepBody -Step $manifestStep -Tokens $manifestTokens -State $manifestState
        }
    }
}
