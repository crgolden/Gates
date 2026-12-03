$script:gateManifestFile = 'gate.steps.psd1'
$script:gateManifestAnalyzerSettings = 'PSScriptAnalyzerSettings.psd1'
$script:gateManifestSchemas = @(1)
$script:gateManifestStepKinds = @('Run', 'Tool', 'Delivery', 'NodeInstall', 'PlaywrightInstall', 'PublishCommand', 'Mutation', 'Pester', 'JsonSchema')
$script:gateManifestStepKeys = @('Name', 'Sonar', 'Inputs', 'Needs', 'Always', 'Volatile', 'Check', 'Remove', 'WorkingDirectory', 'Environment', 'Tier') + $script:gateManifestStepKinds
$script:gateManifestTiers = @('Fast', 'Full')
$script:gateManifestFastKinds = @('Tool', 'NodeInstall')
$script:gateManifestCheckKeys = @('Trx', 'Floor', 'Sarif')
$script:gateManifestMutationKeys = @('Folder', 'Config', 'Output', 'Dashboard')
$script:gateManifestPesterKeys = @('Paths', 'Coverage', 'Report', 'Parallel')
$script:gateManifestSonarRoles = @('begin', 'build', 'scan', 'end', 'issues')
$script:gateManifestProbeKinds = @('dotnet', 'node', 'pytest', 'pester')
$script:gateManifestNodeRunners = @('vitest', 'playwright', 'pytest', 'node', 'pester')
$script:gateManifestKeys = @('Schema', 'Repo', 'Workflow', 'Sonar', 'Probe', 'Environment', 'Settings', 'Steps')
$script:gateManifestProbeKeys = @('Kind', 'Projects', 'Roots', 'Folder', 'PlaywrightArguments', 'Environment', 'Wrap', 'Before', 'Compiled')

function Read-GateManifest([string]$RepoPath) {
    $path = Join-Path $RepoPath $script:gateManifestFile
    if (-not (Test-GateFile -Path $path)) { return $null }
    return Read-GateDataFile -Path $path
}

function Get-ManifestStepKind($Step) {
    $kinds = @($script:gateManifestStepKinds | Where-Object { $Step.ContainsKey($_) })
    if ([string]::Equals([string]$Step.Sonar, 'issues', [StringComparison]::Ordinal)) { $kinds += 'Sonar issues' }
    return @($kinds)
}

function Get-ManifestStepProblem($Step, [string[]]$Names, $Manifest) {
    $name = [string]$Step.Name
    if ([string]::IsNullOrWhiteSpace($name)) { return @('a step has no Name') }
    $problems = [Collections.Generic.List[string]]::new()
    foreach ($key in @($Step.Keys | Where-Object { $_ -notin $script:gateManifestStepKeys })) { $problems.Add("'$name' holds the key '$key', which this library does not read") }
    $kinds = @(Get-ManifestStepKind -Step $Step)
    if ($kinds.Count -ne 1) { $problems.Add("'$name' is exactly one of $($script:gateManifestStepKinds -join ', ') or the Sonar issues check, and it is $(if ($kinds.Count) { $kinds -join ' and ' } else { 'none' })") }
    foreach ($needed in @($Step.Needs | Where-Object { $_ -and $_ -notin $Names })) { $problems.Add("'$name' needs '$needed', which is no step") }
    foreach ($problem in @(Get-ManifestSonarRoleProblem -Step $Step -Manifest $Manifest)) { $problems.Add($problem) }
    foreach ($problem in @(Get-ManifestTierProblem -Step $Step -Manifest $Manifest)) { $problems.Add($problem) }
    if (-not $Step.Delivery -and -not @($Step.Inputs).Count) { $problems.Add("'$name' declares no Inputs") }
    if ($Step.ContainsKey('Environment') -and -not $Step.ContainsKey('Run')) { $problems.Add("'$name' names Environment variables and runs no command of its own to give them to") }
    foreach ($problem in @(Get-ManifestStepTableProblem -Step $Step)) { $problems.Add($problem) }
    return @($problems)
}

function Get-ManifestStepTableProblem($Step) {
    $name = [string]$Step.Name
    $problems = @(@($Step.Check.Keys | Where-Object { $_ -and $_ -notin $script:gateManifestCheckKeys }) | ForEach-Object { "'$name' holds the check '$_', which this library does not read" })
    if ($Step.ContainsKey('Pester')) {
        $problems += @(@($Step.Pester.Keys | Where-Object { $_ -notin $script:gateManifestPesterKeys }) | ForEach-Object { "'$name' holds the Pester key '$_', which this library does not read" })
        if (-not @($Step.Pester.Paths | Where-Object { $_ }).Count) { $problems += "'$name' is a Pester step that names no Paths" }
        if ([bool]$Step.Pester.Coverage -ne [bool]$Step.Pester.Report) { $problems += "'$name' is a Pester step that names Coverage or Report without the other" }
        if ($Step.Pester.ContainsKey('Parallel') -and $Step.Pester.Parallel -isnot [bool]) { $problems += "'$name' is a Pester step whose Parallel is neither `$true nor `$false" }
    }
    if (-not $Step.ContainsKey('Mutation')) { return $problems }
    $problems += @(@($Step.Mutation.Keys | Where-Object { $_ -notin $script:gateManifestMutationKeys }) | ForEach-Object { "'$name' holds the Mutation key '$_', which this library does not read" })
    $problems += @(@('Folder', 'Config', 'Output' | Where-Object { [string]::IsNullOrWhiteSpace([string]$Step.Mutation[$_]) }) | ForEach-Object { "'$name' is a Mutation step that names no $_" })
    return @($problems)
}

function Get-ManifestSonarRoleProblem($Step, $Manifest) {
    if (-not $Step.Sonar) { return @() }
    $name = [string]$Step.Name
    $problems = @()
    if ($Step.Sonar -cnotin $script:gateManifestSonarRoles) { $problems += "'$name' has the Sonar role '$($Step.Sonar)', which is none of $($script:gateManifestSonarRoles -join ', ')" }
    if ([string]::IsNullOrWhiteSpace($Manifest.Sonar.ProjectKey)) { $problems += "'$name' has a Sonar role and the manifest names no Sonar.ProjectKey" }
    return @($problems)
}

function Get-ManifestStepTier($Step) {
    if ($Step.Tier) { return [string]$Step.Tier }
    if (@($script:gateManifestFastKinds | Where-Object { $Step.ContainsKey($_) }).Count) { return 'Fast' }
    return 'Full'
}

function Get-ManifestTierProblem($Step, $Manifest) {
    if (-not $Step.ContainsKey('Tier') -and $Step.Delivery) { return @() }
    $name = [string]$Step.Name
    if ($Step.ContainsKey('Tier') -and $Step.Tier -cnotin $script:gateManifestTiers) { return @("'$name' has the Tier '$($Step.Tier)', which is none of $($script:gateManifestTiers -join ', ')") }
    if ($Step.Delivery) { return @("'$name' is a delivery step, which runs in no tier") }
    if ((Get-ManifestStepTier -Step $Step) -cne 'Fast') { return @() }
    if ($Step.Sonar) { return @("'$name' has a Sonar role, which runs in the full tier") }
    $full = @($Manifest.Steps | Where-Object { [string]$_.Name -cin @($Step.Needs) -and (Get-ManifestStepTier -Step $_) -cne 'Fast' } | ForEach-Object { [string]$_.Name })
    return @($full | ForEach-Object { "'$name' is in the fast tier and needs '$_', which is not" })
}

function Get-ManifestProbeProblem($Probe) {
    if (-not $Probe) { return @() }
    $problems = [Collections.Generic.List[string]]::new()
    if ($Probe -is [hashtable]) {
        foreach ($key in @($Probe.Keys | Where-Object { $_ -cnotin $script:gateManifestProbeKeys })) { $problems.Add("Probe holds the key '$key', which this library does not read") }
    }
    if ($Probe.Kind -cnotin $script:gateManifestProbeKinds) { $problems.Add("Probe.Kind '$($Probe.Kind)' is none of $($script:gateManifestProbeKinds -join ', ')") }
    $roots = $Probe.Roots
    if (-not $roots) { return @($problems) }
    if ($roots -isnot [hashtable]) { $problems.Add('Probe.Roots maps each folder to the runner of its tests, and it is no table'); return @($problems) }
    foreach ($root in @($roots.Keys | Where-Object { $roots[$_] -cnotin $script:gateManifestNodeRunners })) {
        $problems.Add("Probe.Roots runs '$root' with '$($roots[$root])', which is none of $($script:gateManifestNodeRunners -join ', ')")
    }
    return @($problems)
}

function Get-GateManifestProblem($Manifest) {
    if ($null -eq $Manifest) { return @("the repo holds no $script:gateManifestFile") }
    $problems = [Collections.Generic.List[string]]::new()
    if ($Manifest.Schema -notin $script:gateManifestSchemas) { $problems.Add("Schema '$($Manifest.Schema)' is none this library reads ($($script:gateManifestSchemas -join ', '))") }
    if ([string]::IsNullOrWhiteSpace($Manifest.Repo)) { $problems.Add('Repo names no repository') }
    foreach ($key in @($Manifest.Keys | Where-Object { $_ -cnotin $script:gateManifestKeys })) { $problems.Add("the manifest holds the key '$key', which this library does not read") }
    foreach ($problem in @(Get-ManifestProbeProblem -Probe $Manifest.Probe)) { $problems.Add($problem) }
    $steps = @($Manifest.Steps | Where-Object { $_ })
    if (-not $steps.Count) { $problems.Add('Steps is empty') }
    $names = @($steps | ForEach-Object { [string]$_.Name })
    foreach ($group in @($names | Group-Object | Where-Object { $_.Count -gt 1 })) { $problems.Add("two steps are named '$($group.Name)'") }
    $reports = @($steps | Where-Object { $_.Pester -and $_.Pester.Report } | ForEach-Object { [string]$_.Pester.Report })
    foreach ($group in @($reports | Group-Object | Where-Object { $_.Count -gt 1 })) { $problems.Add("two Pester steps write the coverage report '$($group.Name)', so the second overwrites the first") }
    foreach ($step in $steps) {
        foreach ($problem in @(Get-ManifestStepProblem -Step $step -Names $names -Manifest $Manifest)) { $problems.Add($problem) }
    }
    return @($problems)
}

function Get-WorkflowRunStepName([string]$Text) {
    $names = [Collections.Generic.List[string]]::new()
    $item = $null
    foreach ($line in @($Text -split "`r?`n")) {
        if ($line -match '^(?<indent>\s*)-\s+(?<key>[\w-]+):\s*(?<value>.*)$') {
            $item = @{ Indent = $Matches.indent.Length; Name = $null; Counted = $false }
            $key, $value = $Matches.key, $Matches.value
        }
        elseif ($item -and $line -match '^(?<indent>\s+)(?<key>[\w-]+):\s*(?<value>.*)$' -and $Matches.indent.Length -eq $item.Indent + 2) {
            $key, $value = $Matches.key, $Matches.value
        }
        else { continue }
        if ($key -ceq 'name') { $item.Name = $value.Trim().Trim("'", '"') }
        if ($key -ceq 'run') { $item.Run = $true }
        if ($item.Name -and $item.Run -and -not $item.Counted) { $names.Add($item.Name); $item.Counted = $true }
    }
    return @($names)
}

function Get-ManifestWorkflowGap($Manifest, [string]$RepoPath) {
    if ([string]::IsNullOrWhiteSpace($Manifest.Workflow)) { return @() }
    $path = Join-Path $RepoPath $Manifest.Workflow
    if (-not (Test-GateFile -Path $path)) { return @("the workflow $($Manifest.Workflow) is no file of the repo") }
    $named = @($Manifest.Steps | ForEach-Object { [string]$_.Name })
    return @(Get-WorkflowRunStepName -Text (Read-GateFileText -Path $path) | Where-Object { $_ -notin $named } | ForEach-Object { "the workflow step '$_'" })
}

function Expand-ManifestToken([string]$Text, [hashtable]$Tokens) {
    foreach ($name in $Tokens.Keys) { $Text = $Text.Replace("{$name}", [string]$Tokens[$name]) }
    return $Text
}

function Resolve-ManifestPath([string]$Path, [hashtable]$Tokens) {
    $expanded = Expand-ManifestToken -Text $Path -Tokens $Tokens
    if ([IO.Path]::IsPathRooted($expanded)) { return $expanded }
    return Join-Path $Tokens.repo $expanded
}

function Get-ManifestStepInput($Step) {
    $patterns = @($Step.Inputs)
    if ($patterns -contains '*') { return $patterns }
    return @($patterns) + $script:gateManifestFile
}

function Get-ManifestTokenTable($Manifest, [string]$RepoPath) {
    $output = Get-GateOutputDirectory $Manifest.Repo
    $tokens = @{ repo = $RepoPath; output = $output; inspectCache = (New-InspectCodeCache $output); sonarBranch = (Get-SonarBranchName); sonarProject = [string]$Manifest.Sonar.ProjectKey; workflow = [string]$Manifest.Workflow }
    foreach ($setting in @(Get-ManifestSetting -Manifest $Manifest -RepoPath $RepoPath)) { $tokens["setting:$($setting.Name)"] = [string]$setting.Value }
    return $tokens
}

function Get-ManifestSetting($Manifest, [string]$RepoPath) {
    if ([string]::IsNullOrWhiteSpace($Manifest.Settings)) { return @() }
    return @((Read-GateFileText -Path (Join-Path $RepoPath $Manifest.Settings) | ConvertFrom-Json).PSObject.Properties)
}

function Get-ManifestWorkingFolder($Step, [hashtable]$Tokens) {
    if ($Step.WorkingDirectory) { return Resolve-ManifestPath -Path $Step.WorkingDirectory -Tokens $Tokens }
    return $Tokens.repo
}

function Invoke-ManifestNodeInstall($Step, [hashtable]$Tokens) {
    Use-GateModule 'GateNode.ps1'
    $name = [string]$Step.Name
    $packageRoot = Get-ManifestWorkingFolder -Step $Step -Tokens $Tokens
    $markers = @('node_modules\.package-lock.json') + @($Step.NodeInstall | ForEach-Object { "node_modules\.bin\$_.cmd" })
    $absent = @($markers | Where-Object { -not (Test-GatePath -Path (Join-Path $packageRoot $_)) })
    if ($absent.Count) { Stop-GateRun $name "incomplete install ($($absent -join ', ') missing); run npm ci deliberately first" }
    $drift = @(Get-NodeInstallDrift -packageRoot $packageRoot)
    if ($drift.Count) { Stop-GateRun $name ("node_modules is not the lockfile's tree ({0} difference(s): {1}); run npm ci deliberately first" -f $drift.Count, (($drift | Select-Object -First 3) -join '; ')) }
    Write-Row $name 'PASS' "$(@($Step.NodeInstall) -join ', ') present; every package matches package-lock.json"
}

function Test-ManifestKindStep($Step) {
    [bool]($Step.Tool -or $Step.ContainsKey('NodeInstall') -or $Step.PlaywrightInstall -or $Step.PublishCommand -or $Step.Mutation -or $Step.JsonSchema -or $Step.Pester)
}

function Invoke-ManifestKindStep($Step, [hashtable]$Tokens) {
    $name = [string]$Step.Name
    if ($Step.Tool) {
        if (Find-GateCommandPath -Name $Step.Tool) { Write-Row $name 'PASS' 'present on PATH' } else { Stop-GateRun $name 'not on PATH' }
        return
    }
    if ($Step.ContainsKey('NodeInstall')) { Invoke-ManifestNodeInstall -Step $Step -Tokens $Tokens; return }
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
    Invoke-ManifestCommand -Command (Get-ManifestPesterCommand -Pester $Step.Pester -Tokens $Tokens -Throttle (Get-StepConcurrency)) -Folder $Tokens.repo
    Assert-StepExit $name
}

function Get-ManifestPesterCommand($Pester, [hashtable]$Tokens, [string]$Only, [string]$OnlyFile, [int]$Throttle) {
    $command = @('pwsh', '-NoProfile', '-File', (Join-Path $PSScriptRoot 'Invoke-PesterStep.ps1'), '-RepoPath', $Tokens.repo, '-Paths', (@($Pester.Paths) -join ','))
    if ($Only) { return $command + @('-Only', $Only, '-OnlyFile', $OnlyFile) }
    $command += @('-Throttle', "$Throttle")
    if ($Pester.ContainsKey('Parallel') -and -not $Pester.Parallel) { $command += '-Sequential' }
    if ($Pester.Coverage) { $command += @('-Coverage', (@($Pester.Coverage) -join ','), '-Report', (Resolve-ManifestPath -Path $Pester.Report -Tokens $Tokens)) }
    return $command
}

function Get-ManifestMutationCommand($Step, [hashtable]$Tokens) {
    $config = Resolve-ManifestPath -Path $Step.Mutation.Config -Tokens $Tokens
    $strykerConfig = (Read-GateFileText -Path $config | ConvertFrom-Json).'stryker-config'
    $command = @('dotnet', 'stryker', '--config-file', $config, '--output', (Resolve-ManifestPath -Path $Step.Mutation.Output -Tokens $Tokens))
    if (-not $Step.Mutation.Dashboard) { return $command }
    return $command + @('--version', $Tokens.sonarBranch) + @($strykerConfig.reporters | Where-Object { $_ -cne 'dashboard' } | ForEach-Object { '--reporter', $_ })
}

function Invoke-ManifestMutation($Step, [hashtable]$Tokens) {
    $name = [string]$Step.Name
    if ($Step.Mutation.Dashboard -and [string]::IsNullOrWhiteSpace($(Get-GateVariable 'STRYKER_DASHBOARD_API_KEY'))) { Stop-GateRun $name 'STRYKER_DASHBOARD_API_KEY is not in the environment'; return }
    if ($Step.Mutation.Dashboard -and [string]::IsNullOrWhiteSpace($script:gateManifestStrykerUploader)) { Stop-GateRun $name 'the entry point named no Stryker report uploader'; return }
    $output = Resolve-ManifestPath -Path $Step.Mutation.Output -Tokens $Tokens
    if (Test-GatePath -Path $output) { Remove-GatePath -Path $output }
    Invoke-ManifestCommand -Command (Get-ManifestMutationCommand -Step $Step -Tokens $Tokens) -Folder (Resolve-ManifestPath -Path $Step.Mutation.Folder -Tokens $Tokens)
    if (-not $Step.Mutation.Dashboard) { Assert-StepExit $name; return }
    if ($global:LASTEXITCODE -ne 0) { Assert-StepExit $name; return }
    $project = (Read-GateFileText -Path (Resolve-ManifestPath -Path $Step.Mutation.Config -Tokens $Tokens) | ConvertFrom-Json).'stryker-config'.'project-info'.name
    Invoke-ManifestCommand -Command @('node', $script:gateManifestStrykerUploader,(Join-Path $output 'reports\mutation-report.json'), $project, $Tokens.sonarBranch) -Folder $Tokens.repo
    Assert-StepExit $name
}

function Complete-ManifestStep($Step, [hashtable]$Tokens) {
    $name = [string]$Step.Name
    if ($Step.Check.Trx) {
        $floor = if ($null -ne $Step.Check.Floor) { [int]$Step.Check.Floor } else { 1 }
        Test-Trx $name (Resolve-ManifestPath -Path $Step.Check.Trx -Tokens $Tokens) $global:LASTEXITCODE -floor $floor
        return
    }
    if ($Step.Check.Sarif) { Test-Sarif $name (Resolve-ManifestPath -Path $Step.Check.Sarif -Tokens $Tokens); return }
    if ([string]$Step.Sonar -cin 'scan', 'end') { Assert-SonarScanExit $name $Tokens.sonarProject $Tokens.sonarBranch; return }
    Assert-StepExit $name
}

function Invoke-ManifestCommand([string[]]$Command, [string]$Folder, [hashtable]$Environment) {
    Invoke-GateStreamedCommand -Command $Command[0] -Arguments @($Command | Select-Object -Skip 1) -WorkingDirectory $Folder -Environment $Environment
}

function Get-ManifestStepEnvironment($Step) {
    $environment = @{}
    foreach ($name in @($Step.Environment.Keys | Where-Object { $_ })) { $environment[$name] = [string]$Step.Environment[$name] }
    if ($Step.Sonar -cin 'begin', 'build', 'scan', 'end') { $environment['JAVA_HOME'] = Get-SonarScannerJavaHome ([string]$Step.Name) }
    return $environment
}

function Invoke-ManifestStepBody($Step, [hashtable]$Tokens, [hashtable]$State) {
    Use-GateModule 'GateManifest.ps1'
    $name = [string]$Step.Name
    if (Test-ManifestKindStep -Step $Step) {
        Invoke-ManifestKindStep -Step $Step -Tokens $Tokens
        return
    }
    if ([string]::Equals([string]$Step.Sonar, 'issues', [StringComparison]::Ordinal)) {
        Assert-NoOpenSonarIssue $name $Tokens.sonarProject $Tokens.sonarBranch $State.SonarStartedAt
        return
    }
    if ($Step.Sonar -cin 'begin', 'scan') { $State.SonarStartedAt = [DateTimeOffset]::UtcNow }
    foreach ($path in @($Step.Remove | Where-Object { $_ } | ForEach-Object { Resolve-ManifestPath -Path $_ -Tokens $Tokens })) {
        if (Test-GatePath -Path $path) { Remove-GatePath -Path $path }
    }
    $folder = if ($Step.WorkingDirectory) { Resolve-ManifestPath -Path $Step.WorkingDirectory -Tokens $Tokens } else { $Tokens.repo }
    Invoke-ManifestCommand -Command @($Step.Run | ForEach-Object { Expand-ManifestToken -Text $_ -Tokens $Tokens }) -Folder $folder -Environment (Get-ManifestStepEnvironment -Step $Step)
    Complete-ManifestStep -Step $Step -Tokens $Tokens
}

function Register-ManifestStep($Manifest) {
    $steps = @($Manifest.Steps | Where-Object { -not $_.Delivery })
    Register-GateStep @($steps | ForEach-Object { [string]$_.Name })
    foreach ($step in $steps) { Register-StepInput ([string]$step.Name) @(Get-ManifestStepInput -Step $step) }
    $volatile = @($steps | Where-Object { $_.Volatile } | ForEach-Object { [string]$_.Name })
    if ($volatile.Count) { Register-VolatileStep $volatile }
}

function Invoke-ManifestGate($Manifest, [string]$RepoPath) {
    Register-ManifestStep -Manifest $Manifest
    return Invoke-Gate {
        Initialize-GateState $Manifest.Repo $RepoPath
        Invoke-GateLibraryStep
        $tierTokens = Get-ManifestTokenTable -Manifest $Manifest -RepoPath $RepoPath
        $tierState = @{}
        $checks = @($Manifest.Steps | Where-Object { -not $_.Delivery })
        $fast = @($checks | Where-Object { (Get-ManifestStepTier -Step $_) -ceq 'Fast' })
        Invoke-ManifestTier -Steps $fast -Tokens $tierTokens -State $tierState -Fast
        Invoke-GateCatalogStep
        foreach ($delivery in @($Manifest.Steps | Where-Object { $_.Delivery })) { Write-Row ([string]$delivery.Name) 'NOT RUN' 'a delivery step, not a check' }
        Complete-FastTier
        Invoke-ManifestTier -Steps @($checks | Where-Object { (Get-ManifestStepTier -Step $_) -cne 'Fast' }) -Tokens $tierTokens -State $tierState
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

function Get-ManifestProbeRoot($Probe, [string]$File) {
    $roots = if ($Probe.Roots -is [hashtable]) { $Probe.Roots } else { @{} }
    $root = @($roots.Keys | Where-Object { $_ -and $File.StartsWith([string]$_, [StringComparison]::Ordinal) }) | Select-Object -First 1
    return [pscustomobject]@{ Root = [string]$root; Runner = $(if ($root) { [string]$roots[$root] }) }
}

function Test-ManifestProbeAccepted($Probe, [string]$Test, [string]$Project, [string]$Runner) {
    if (-not $Test) { return $false }
    if ($Runner) { return $true }
    return -not $Test.Contains(',') -and $Project -in @($Probe.Projects)
}

function Get-ManifestProbeRunnerFile($Probe, [string]$File, [string]$Root, [string]$Runner) {
    if (-not $Runner) { return $File }
    $compiled = Get-ManifestProbeKeyed -Table $Probe.Compiled -Key $Root
    if ($compiled) { return [string]$compiled + ($File.Substring($Root.Length) -replace '\.ts$', '.js') }
    $folder = ([string]$Probe.Folder).TrimEnd('/')
    if ($folder -and $File.StartsWith("$folder/", [StringComparison]::Ordinal)) { return $File.Substring($folder.Length + 1) }
    return $File
}

function Get-ManifestProbeTarget($Manifest, [string]$RepoPath, [string]$Only) {
    $file, $test = $Only -split '::', 2
    $file = "$file".Trim().Replace('\', '/')
    $test = "$test".Trim()
    $project = $file.Split('/')[0]
    $probeRoot = Get-ManifestProbeRoot -Probe $Manifest.Probe -File $file
    $root, $runner = $probeRoot.Root, $probeRoot.Runner
    if (-not (Test-ManifestProbeAccepted -Probe $Manifest.Probe -Test $test -Project $project -Runner $runner)) { return $null }
    if (-not (Test-GateFile -Path (Join-Path $RepoPath $file))) { return $null }
    $runnerFile = Get-ManifestProbeRunnerFile -Probe $Manifest.Probe -File $file -Root $root -Runner $runner
    return [pscustomobject]@{
        File = $file; RunnerFile = $runnerFile; Test = $test; Project = $project; Class = [IO.Path]::GetFileNameWithoutExtension($file); Runner = $runner
        Key = $(if ($runner) { [string]$root } else { $project }); PlaywrightArguments = @($Manifest.Probe.PlaywrightArguments | Where-Object { $_ })
    }
}

function Get-NodeProbeCommand($Target, [string]$Report) {
    if ([string]::Equals($Target.Runner, 'vitest', [StringComparison]::Ordinal)) {
        return @('npx', 'vitest', 'run', $Target.RunnerFile, '--coverage.enabled=false', '--reporter=json', "--outputFile=$Report", '-t', $Target.Test)
    }
    if ([string]::Equals($Target.Runner, 'pytest', [StringComparison]::Ordinal)) {
        return @('python', '-m', 'pytest', "$($Target.RunnerFile)::$($Target.Test)", '-q', '--no-cov', "--junitxml=$Report")
    }
    if ([string]::Equals($Target.Runner, 'node', [StringComparison]::Ordinal)) {
        return @('node', '--test', '--test-reporter=tap', "--test-reporter-destination=$Report", "--test-name-pattern=$($Target.Test)", $Target.RunnerFile)
    }
    return @('npx', 'playwright', 'test') + @($Target.PlaywrightArguments) + @('--reporter=json', '--grep', $Target.Test)
}

function Get-PytestProbeCount([string]$Report) {
    $suite = ([xml](Read-GateFileText -Path $Report)).SelectSingleNode('//testsuite')
    $failed = [int]$suite.failures + [int]$suite.errors + [int]$suite.skipped
    return @(([int]$suite.tests - $failed), $failed)
}

function Get-TapProbeCount([string]$Report) {
    $text = Read-GateFileText -Path $Report
    return @((Get-TapCount -Text $text -Label 'pass'), ((Get-TapCount -Text $text -Label 'fail') + (Get-TapCount -Text $text -Label 'skipped') + (Get-TapCount -Text $text -Label 'todo')))
}

function Get-TapCount([string]$Text, [string]$Label) {
    $found = [regex]::Match($Text, "(?m)^# $Label (\d+)")
    if ($found.Success) { return [int]$found.Groups[1].Value }
    return 0
}

function Get-NodeProbeVerdict([string]$Report, [string]$Runner, $ExitCode, [string]$Only) {
    if (-not (Test-GateFile -Path $Report)) { return [pscustomobject]@{ Code = 1; Line = "PROBE: FAILED (no report, exit $ExitCode)" } }
    $passed, $failed = if ([string]::Equals($Runner, 'pytest', [StringComparison]::Ordinal)) { Get-PytestProbeCount -Report $Report }
    elseif ([string]::Equals($Runner, 'node', [StringComparison]::Ordinal)) { Get-TapProbeCount -Report $Report }
    elseif ([string]::Equals($Runner, 'vitest', [StringComparison]::Ordinal)) { $document = Read-GateFileText -Path $Report | ConvertFrom-Json; [int]$document.numPassedTests, [int]$document.numFailedTests }
    else { $document = Read-GateFileText -Path $Report | ConvertFrom-Json; [int]$document.stats.expected, [int]$document.stats.unexpected }
    if ($ExitCode -ne 0 -or $passed -ne 1 -or $failed -ne 0) {
        return [pscustomobject]@{ Code = 1; Line = "PROBE: FAILED (a probe runs one test, and '$Only' passed $passed, failed $failed, exit $ExitCode)" }
    }
    return [pscustomobject]@{ Code = 0; Line = 'PROBE: PASSED for the one test named, against the last build; no verdict was saved' }
}

function Invoke-ManifestNodeProbe($Manifest, [string]$RepoPath, $Target, [string]$Only) {
    $report = Join-Path (Get-GateOutputDirectory $Manifest.Repo) "probe-report.$(@{ pytest = 'xml'; node = 'tap' }[$Target.Runner] ?? 'json')"
    if (Test-GatePath -Path $report) { Remove-GateFile -Path $report }
    Publish-GateLine -Text "PROBE: running one test, '$($Target.Test)' of $($Target.File); no gate record or verdict is written"
    $folder = if ($Manifest.Probe.Folder) { Join-Path $RepoPath $Manifest.Probe.Folder } else { $RepoPath }
    [string[]]$wrap = @(Get-ManifestProbeKeyed -Table $Manifest.Probe.Wrap -Key $Target.Key | Where-Object { $_ })
    $reportName = @{ PLAYWRIGHT_JSON_OUTPUT_NAME = $report }
    $variables = @{} + $reportName
    $keyed = Get-ManifestProbeKeyed -Table $Manifest.Probe.Environment -Key $Target.Key
    foreach ($name in @($keyed.Keys | Where-Object { $_ })) { $variables[$name] = [string]$keyed[$name] }
    [string[]]$before = @(Get-ManifestProbeKeyed -Table $Manifest.Probe.Before -Key $Target.Key | Where-Object { $_ })
    if ($before.Count) {
        Invoke-ManifestCommand -Folder $folder -Environment $reportName -Command $before | Publish-ManifestOutput
        if ($global:LASTEXITCODE -ne 0) { Publish-GateLine -Text "PROBE: FAILED ($($before -join ' ') exit $global:LASTEXITCODE)"; return 1 }
    }
    Invoke-ManifestCommand -Folder $folder -Environment $variables -Command ($wrap + @(Get-NodeProbeCommand -Target $Target -Report $report)) | Publish-ManifestOutput
    $verdict = Get-NodeProbeVerdict -Report $report -Runner $Target.Runner -ExitCode $global:LASTEXITCODE -Only $Only
    Publish-GateLine -Text $verdict.Line
    return $verdict.Code
}

function Get-ManifestProbeLintFailure([string]$RepoPath, $Target) {
    $analyzer = [string]@(Get-GateDependency | Where-Object name -EQ 'PSScriptAnalyzer')[0].version
    $settings = Join-Path $RepoPath $script:gateManifestAnalyzerSettings
    return Get-ProbeLintFailure -file (Join-Path $RepoPath $Target.File) -analyzerVersion $analyzer -analyzerSettings $(if (Test-GateFile -Path $settings) { $settings })
}

function Invoke-ManifestPesterProbe([string]$RepoPath, $Target) {
    Publish-GateLine -Text "PROBE: running one test, '$($Target.Test)' of $($Target.File); no gate record or verdict is written"
    $command = Get-ManifestPesterCommand -Pester @{ Paths = @($Target.File) } -Tokens @{ repo = $RepoPath } -Only $Target.Test -OnlyFile $Target.File
    $lock = Enter-SessionProbeLock
    try { Invoke-ManifestCommand -Command $command -Folder $RepoPath | Publish-ManifestOutput }
    finally { Exit-GateSlot -Slot $lock }
    $code = if ($global:LASTEXITCODE -eq 0) { 0 } else { 1 }
    Publish-GateLine -Text $(if ($code -eq 0) { 'PROBE: PASSED for the one test named; no verdict was saved' } else { "PROBE: FAILED ('$($Target.Test)' exit $global:LASTEXITCODE; a probe passes only on exactly one passing test)" })
    return $code
}

function Publish-ManifestOutput {
    param([Parameter(ValueFromPipeline)]$Line)
    process { Publish-GateLine -Text "$Line" }
}

function Get-ManifestProbeKeyed($Table, [string]$Key) {
    if ($Table -isnot [hashtable] -or -not $Table.ContainsKey($Key)) { return $null }
    return $Table[$Key]
}

function Get-DotnetProbeVerdict([string]$Trx, $ExitCode, [string]$Only) {
    if (-not (Test-GateFile -Path $Trx)) { return [pscustomobject]@{ Code = 1; Line = "PROBE: FAILED (no TRX, exit $ExitCode)" } }
    [xml]$document = Read-GateFileText -Path $Trx
    $counters = $document.TestRun.ResultSummary.Counters
    if ($ExitCode -ne 0 -or [int]$counters.executed -ne 1 -or [int]$counters.failed -ne 0) {
        return [pscustomobject]@{ Code = 1; Line = "PROBE: FAILED (a probe runs one test, and '$Only' executed $($counters.executed), failed $($counters.failed), exit $ExitCode)" }
    }
    return [pscustomobject]@{ Code = 0; Line = 'PROBE: PASSED for the one test named; no verdict was saved' }
}

function Get-ManifestCatalogProbeScript([string]$Only, [string]$LibraryRoot = $PSScriptRoot) {
    $file, $rule = $Only -split '::', 2
    if ([string]::IsNullOrWhiteSpace($rule)) { return $null }
    $named = "$file".Trim().Replace('\', '/')
    $catalogs = Get-GateCatalogScriptMap
    return @($catalogs.Values | Where-Object { [string]::Equals([IO.Path]::GetRelativePath($LibraryRoot, $_).Replace('\', '/'), $named, [StringComparison]::OrdinalIgnoreCase) }) | Select-Object -First 1
}

function Invoke-ManifestCatalogProbe($Manifest, [string]$RepoPath, [string]$Script, [string]$Only) {
    $rule = ($Only -split '::', 2)[1].Trim()
    $output = Get-GateOutputDirectory $Manifest.Repo
    Publish-GateLine -Text "PROBE: running one test, rule '$rule' of $([IO.Path]::GetFileName($Script)) over $($Manifest.Repo); no gate record or verdict is written"
    $command = @('pwsh', '-NoProfile', '-File', $Script, '-RepoPath', $RepoPath, '-Repo', $Manifest.Repo, '-OutputPath', (Join-Path $output 'probe-catalog.csv'), '-Only', $rule)
    Invoke-ManifestCommand -Folder $RepoPath -Command $command | Publish-ManifestOutput
    $code = if ($global:LASTEXITCODE -eq 0) { 0 } else { 1 }
    Publish-GateLine -Text $(if ($code -eq 0) { "PROBE: PASSED for rule '$rule'; no verdict was saved" } else { "PROBE: FAILED (rule '$rule' exit $global:LASTEXITCODE)" })
    return $code
}

function Invoke-ManifestProbe($Manifest, [string]$RepoPath, [string]$Only) {
    $behind = Assert-OriginCatchUp $RepoPath
    if ($behind) { Publish-GateLine -Text "PROBE: FAILED ($behind)"; return 1 }
    $catalog = Get-ManifestCatalogProbeScript -Only $Only
    if ($catalog) { return Invoke-ManifestCatalogProbe -Manifest $Manifest -RepoPath $RepoPath -Script $catalog -Only $Only }
    $target = if ($Manifest.Probe) { Get-ManifestProbeTarget -Manifest $Manifest -RepoPath $RepoPath -Only $Only }
    if (-not $target) {
        Publish-GateLine -Text "PROBE: FAILED (a probe runs exactly one test, named by the file it lives in: -Only '<a test file under $((@($Manifest.Probe.Projects) + @($Manifest.Probe.Roots.Keys) | Where-Object { $_ }) -join ' | ')>::<test>')"
        return 1
    }
    $lintFailure = Get-ManifestProbeLintFailure -RepoPath $RepoPath -Target $target
    if ($lintFailure) { Publish-GateLine -Text $lintFailure; return 1 }
    if ([string]::Equals($target.Runner, 'pester', [StringComparison]::Ordinal)) { return Invoke-ManifestPesterProbe -RepoPath $RepoPath -Target $target }
    if ($target.Runner) { return Invoke-ManifestNodeProbe -Manifest $Manifest -RepoPath $RepoPath -Target $target -Only $Only }
    $results = Join-Path (Get-GateOutputDirectory $Manifest.Repo) 'probe-results'
    $trx = Join-Path $results 'probe.trx'
    if (Test-GatePath -Path $trx) { Remove-GateFile -Path $trx }
    Publish-GateLine -Text "PROBE: running one test, '$($target.Test)' of $($target.Class) in $($target.Project); no gate record or verdict is written"
    [string[]]$wrap = @(Get-ManifestProbeKeyed -Table $Manifest.Probe.Wrap -Key $target.Key | Where-Object { $_ })
    $variables = Get-ManifestProbeKeyed -Table $Manifest.Probe.Environment -Key $target.Key
    Invoke-ManifestCommand -Folder $RepoPath -Environment $variables -Command ($wrap + @('dotnet', 'test', '--project', $target.Project, '--configuration', 'Release', '--',
            '--filter-query', "/*/*/$($target.Class)/$($target.Test)", '--report-xunit-trx', '--report-xunit-trx-filename', 'probe.trx', "--results-directory=$results")) | Publish-ManifestOutput
    $verdict = Get-DotnetProbeVerdict -Trx $trx -ExitCode $global:LASTEXITCODE -Only $Only
    Publish-GateLine -Text $verdict.Line
    return $verdict.Code
}
