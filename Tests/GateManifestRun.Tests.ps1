#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifest.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateManifestRun.ps1')
}

BeforeAll {
    $script:library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $script:library 'GateOutput.ps1')
    . (Join-Path $script:library 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path $script:library 'GateFileIO.ps1')
    . (Join-Path $script:library 'GateFileWriteIO.ps1')
    . (Join-Path $script:library 'GateProcessIO.ps1')
    . (Join-Path $script:library 'GateVariableIO.ps1')
    . (Join-Path $script:library 'GateFolderIO.ps1')
    . (Join-Path $script:library 'GateRunspaceIO.ps1')
    . (Join-Path $script:library 'GateCommand.ps1')
    . (Join-Path $script:library 'GateNode.ps1')
    . (Join-Path $script:library 'GateSteps.ps1')
    . (Join-Path $script:library 'GateManifest.ps1')
    . (Join-Path $script:library 'GateManifestRun.ps1')
    . (Join-Path $script:library 'Testing\Generated.ps1')
    $script:files = @{}
    $script:schema, $null = $script:gateManifestSchemas
    function Add-FakeFile([string]$Path, [string]$Text = (Get-LowercaseToken)) { $script:files[$Path.Replace('/', '\')] = $Text }
    Mock Test-GateFile { $script:files.ContainsKey($Path.Replace('/', '\')) }
    Mock Test-GatePath {
        $key = $Path.Replace('/', '\')
        $script:files.ContainsKey($key) -or @($script:files.Keys | Where-Object { $_.StartsWith("$key\", [StringComparison]::OrdinalIgnoreCase) }).Count
    }
    Mock Read-GateFileText { $script:files[$Path.Replace('/', '\')] }
    Mock Remove-GatePath { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Remove-GateFile { $script:files.Remove($Path.Replace('/', '\')) }
    Mock Find-GateCommandPath { if ($Name -cne $script:missingTool) { Join-Path $TestDrive $Name } }
    Mock Invoke-GateStreamedCommand { throw [InvalidOperationException]::new() }
    Mock Get-GateChildDirectory { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Get-GateScopedVariable { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Read-GateDataFile { throw [InvalidOperationException]::new() }
    Mock Get-GateProcessAge { throw [InvalidOperationException]::new() }
    Mock Set-GateFolder { throw [InvalidOperationException]::new() }
    Mock Get-GateFolder { throw [InvalidOperationException]::new() }
    Mock Start-GateScriptJob { throw [InvalidOperationException]::new() }
    Mock Receive-GateJob { throw [InvalidOperationException]::new() }
    Mock Publish-GateLine { }
    function Use-GateModule([string]$module) { }
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Assert-StepExit([string]$name) { }
    function Get-StepConcurrency($Settings) { Get-GeneratedNumber }
    function Test-Trx([string]$name, [string]$trx, [int]$exit, [int]$floor) { }
    function Test-Sarif([string]$name, [string]$sarif) { }
    function Assert-SonarScanExit([string]$name, [string]$projectKey, [string]$branch, [string]$server) { }
    function Assert-NoOpenSonarIssue([string]$name, [string]$projectKey, [string]$branch, $since, [string]$server) { }
    function Get-SonarScannerJavaHome([string]$name) { }
    function Get-SonarBranchName { }
    function Get-GateOutputDirectory([string]$repo) { }
    function New-InspectCodeCache {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$gateOutput)
        if ($PSCmdlet.ShouldProcess($gateOutput)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Get-NodeInstallDrift([string]$packageRoot) { }
    function Install-PlaywrightBrowser([string]$name, [scriptblock]$dryRun, [scriptblock]$install) { }
    function Test-PublishCommandLine([string]$name, [string]$workflowPath, [string]$app, [string]$workingDirectory, [string]$messagesPath) { }
    function Test-JsonSchemaStep([string]$Name, [string]$RepoPath, [string[]]$Patterns, [string[]]$Files) { }
    function Invoke-SlotFreeStep([scriptblock]$Step) { & $Step }
    function Invoke-StoppedGateBody([scriptblock]$Body) {
        try { & $Body }
        catch [OperationCanceledException] { $null = $_ }
        $script:exit
    }
    function Register-GateStep([string[]]$Name) { }
    function Register-StepInput([string]$Step, [string[]]$Pattern) { }
    function Register-VolatileStep([string[]]$Name) { }
    function Initialize-GateState([string]$repo, [string]$repoPath, [string]$directory) { }
    function Invoke-GateLibraryStep { }
    function Invoke-GateCatalogStep { }
    function Complete-Gate { }
    function Complete-FastTier { }
    function Test-StepCarried([string]$name) { }
    function Invoke-Gate([scriptblock]$Body) { }
    function Invoke-GateStep([string]$Name, [string[]]$Needs, [scriptblock]$Body, [switch]$Always) { }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Get-Token([string]$Name) { $script:tokenFormat -f $Name }
    function Test-CommandPrefix([object[]]$Command, [object[]]$Opening, [object[]]$Before = @()) { "$($Command | Select-Object -Skip $Before.Count -First $Opening.Count)" -eq "$Opening" }
    function Get-OptionValue([object[]]$Command, [string]$Option) {
        $named = $false
        foreach ($word in $Command) {
            if ($named) { return $word }
            $named = $word -eq $Option
        }
    }
    function Get-ScriptOpening { @($script:childPowerShell) + $script:childPowerShellFileArguments }
    function Get-RunStep([string]$Name = (Get-Word), [hashtable]$With = @{}) {
        $step = @{ Name = $Name; Run = @((Get-Word), (Get-Word)); Inputs = @($script:wholeRepoInput) }
        foreach ($key in $With.Keys) { $step[$key] = $With[$key] }
        return $step
    }
    function Get-Manifest([object[]]$Steps = @(Get-RunStep), [hashtable]$With = @{}) {
        $manifest = @{ Schema = $script:schema; Repo = Get-Name; Steps = $Steps }
        foreach ($key in $With.Keys) { $manifest[$key] = $With[$key] }
        return $manifest
    }
    function Get-SonarManifest([object[]]$Steps) { Get-Manifest -Steps $Steps -With @{ Sonar = @{ ProjectKey = Get-Word } } }
    function Get-BareKindStep([string]$Kind) {
        $values = @{
            Run = @(Get-Word); Tool = Get-Word; Delivery = $true; NodeInstall = @(); PlaywrightInstall = @{ DryRun = @(Get-Word); Install = @(Get-Word) }
            PublishCommand = @{ App = Get-Word; Messages = Get-Word }; Mutation = @{ Folder = Get-Word; Config = Get-Word; Output = Get-Word }
            Pester = @{ Paths = @(Get-Word) }; JsonSchema = @(Get-Word); ScriptAnalyzer = $true
        }
        @{ Name = Get-Name; Inputs = @($script:wholeRepoInput); $Kind = $values[$Kind] }
    }
    function Get-TokenTable { @{ repo = "$TestDrive"; output = Get-Folder; sonarBranch = Get-Word; sonarProject = Get-Word; workflow = Get-Word } }
    function Initialize-NodeRepo([string[]]$Tool) {
        $repo = Get-Folder
        Add-FakeFile (Join-Path $repo $script:nodeLockMarker)
        foreach ($name in $Tool) { Add-FakeFile (Join-Path $repo ($script:nodeBinMarker -f $name, $script:nodeShimSuffix)) }
        return $repo
    }
}

Describe 'a step of every kind' {
    It 'control: a <_> step naming none of its optional keys is planned and given its environment' -ForEach $script:gateManifestStepKinds {
        $step = Get-BareKindStep -Kind $_
        { Register-ManifestStep -Manifest (Get-Manifest -Steps @($step)); Get-ManifestStepEnvironment -Step $step; Test-ManifestKindStep -Step $step } | Should -Not -Throw
    }
}

Describe 'manifest paths and inputs' {
    BeforeEach { $script:tokens = Get-TokenTable }
    It 'must-expand: every token in a text is replaced by its value' {
        $before, $between = (Get-Word), (Get-Word)
        Expand-ManifestToken -Text "$before$(Get-Token $script:outputToken)$between$(Get-Token $script:sonarBranchToken)" -Tokens $script:tokens |
            Should -Be "$before$($script:tokens.output)$between$($script:tokens.sonarBranch)"
    }
    It 'must-resolve: a relative path is under the repo' {
        $leaf = Get-Word
        Resolve-ManifestPath -Path $leaf -Tokens $script:tokens | Should -Be (Join-Path $script:tokens.repo $leaf)
    }
    It 'control: a path rooted by a token stays where the token points' {
        $leaf = Get-Word
        Resolve-ManifestPath -Path (Join-Path (Get-Token $script:outputToken) $leaf) -Tokens $script:tokens | Should -Be (Join-Path $script:tokens.output $leaf)
    }
    It 'must-add: a step with narrowed inputs also reads the manifest' {
        $pattern = Get-Word
        Get-ManifestStepInput -Step (Get-RunStep -With @{ Inputs = @($pattern) }) | Should -Be @($pattern, $script:gateManifestFile)
    }
    It 'control: a whole-repo step already reads the manifest' {
        Get-ManifestStepInput -Step (Get-RunStep) | Should -Be @($script:wholeRepoInput)
    }
}

Describe 'Complete-ManifestStep' {
    BeforeAll {
        Mock Test-Trx { $script:trxCalls.Add("$name $trx $floor") }
        Mock Test-Sarif { $script:sarifCalls.Add("$name $sarif") }
        Mock Assert-SonarScanExit { $script:scanCalls.Add("$projectKey $branch") }
        Mock Assert-StepExit { $script:exitCalls.Add($name) }
    }
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:trxCalls = [Collections.Generic.List[string]]::new()
        $script:sarifCalls = [Collections.Generic.List[string]]::new()
        $script:scanCalls = [Collections.Generic.List[string]]::new()
        $script:exitCalls = [Collections.Generic.List[string]]::new()
    }
    It 'must-check: a TRX check reads the TRX with its floor' {
        $script:expectedFloor, $script:leaf = (Get-GeneratedNumber), (Get-Word)
        $script:checked = Get-RunStep -With @{ Check = @{ Trx = $script:leaf; Floor = $script:expectedFloor } }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        $script:trxCalls | Should -Be "$($script:checked.Name) $(Join-Path $script:tokens.repo $script:leaf) $($script:expectedFloor)"
    }
    It 'must-check: a SARIF check reads the report under the step''s own name' {
        $script:leaf = Get-Word
        $script:checked = Get-RunStep -With @{ Check = @{ Sarif = Join-Path (Get-Token $script:outputToken) $script:leaf } }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        $script:sarifCalls | Should -Be "$($script:checked.Name) $(Join-Path $script:tokens.output $script:leaf)"
    }
    It 'must-check: a Sonar scan step is judged by the Sonar scan exit check' {
        Complete-ManifestStep -Step (Get-RunStep -With @{ Sonar = $script:sonarScanRole }) -Tokens $script:tokens
        $script:scanCalls | Should -Be "$($script:tokens.sonarProject) $($script:tokens.sonarBranch)"
    }
    It 'control: a Sonar begin step is judged by its exit code' {
        $script:checked = Get-RunStep -With @{ Sonar = $script:sonarBeginRole }
        Complete-ManifestStep -Step $script:checked -Tokens $script:tokens
        $script:scanCalls | Should -BeNullOrEmpty
        $script:exitCalls | Should -Be $script:checked.Name
    }
}

Describe 'Invoke-ManifestStepBody' {
    BeforeAll {
        Mock Invoke-ManifestCommand { $script:ran.Add([pscustomobject]@{ Folder = $Folder; Command = "$Command"; Environment = $Environment }) }
        Mock Complete-ManifestStep { $script:completed.Add($Step) }
        Mock Write-Row { $script:rows.Add([pscustomobject]@{ Name = $name; Verdict = $verdict; Detail = $detail }) }
        Mock Stop-GateRun { $script:stops.Add("$name $detail") }
        Mock Assert-NoOpenSonarIssue { $script:issueChecks.Add("$name $since") }
    }
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:state = @{}
        $script:missingTool = $null
        $script:ran = [Collections.Generic.List[object]]::new()
        $script:completed = [Collections.Generic.List[object]]::new()
        $script:rows = [Collections.Generic.List[object]]::new()
        $script:stops = [Collections.Generic.List[string]]::new()
        $script:issueChecks = [Collections.Generic.List[string]]::new()
        Mock Get-SonarScannerJavaHome { }
    }
    It 'must-run: a run step runs its command, tokens expanded, in the repo' {
        $script:tool, $script:option = (Get-Word), "--$(Get-Word)="
        $step = Get-RunStep -With @{ Run = @($script:tool, "$($script:option)$(Get-Token $script:outputToken)") }
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State $script:state
        $script:ran | ForEach-Object { "$($_.Command) $($_.Folder)" } | Should -Be "$($script:tool) $($script:option)$($script:tokens.output) $($script:tokens.repo)"
        $script:completed.Name | Should -Be $step.Name
    }
    It 'must-run: a step with a working directory runs there' {
        $script:working = Get-Word
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ WorkingDirectory = $script:working }) -Tokens $script:tokens -State $script:state
        $script:ran.Folder | Should -Be (Join-Path $script:tokens.repo $script:working)
    }
    It 'must-run: a step that names environment variables hands them to its command' {
        $script:variable, $script:value = (Get-Name), (Get-Word)
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Environment = @{ $script:variable = $script:value } }) -Tokens $script:tokens -State $script:state
        $script:ran | ForEach-Object { $_.Environment[$script:variable] } | Should -Be $script:value
    }
    It 'must-register: a step body names <_>, which it runs, so a change to that module reruns the step' -ForEach $script:gateManifestModules {
        $script:module = $_
        $script:used = [Collections.Generic.List[string]]::new()
        Mock Use-GateModule { $script:used.Add($module) }
        Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state
        @($script:used | Where-Object { $_ -ceq $script:module }) | Should -Be @($script:module)
    }
    It 'control: a step that names no environment variables hands its command none' {
        Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state
        $script:ran.Folder | Should -Be $script:tokens.repo
        $script:ran | ForEach-Object { $_.Environment.Keys } | Should -BeNullOrEmpty
    }
    It 'must-remove: a path the step removes is gone before its command runs' {
        $script:stale = Get-Folder
        Add-FakeFile $script:stale
        $script:removed = [Collections.Generic.List[string]]::new()
        Mock Remove-GatePath { $script:removed.Add($Path); $script:files.Remove($Path.Replace('/', '\')) }
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Remove = @(Split-Path -Leaf $script:stale) }) -Tokens $script:tokens -State $script:state
        $script:removed | Should -Be $script:stale
    }
    It 'control: a path the step removes that is not there is left alone' {
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Remove = @(Get-Word) }) -Tokens $script:tokens -State $script:state
        Should -Not -Invoke Remove-GatePath
    }
    It 'must-pass: a tool on PATH passes its row and runs nothing' {
        $script:checked = @{ Name = Get-Word; Tool = Get-Word; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        $script:rows | ForEach-Object { "$($_.Name) $($_.Verdict) $($_.Detail)" } | Should -Be "$($script:checked.Name) $($script:gatePassVerdict) $($script:toolPresentDetail)"
        $script:ran | Should -BeNullOrEmpty
    }
    It 'must-fail: a tool not on PATH stops the step' {
        $script:missingTool = Get-Word
        $script:checked = @{ Name = Get-Word; Tool = $script:missingTool; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        $script:stops | Should -Be "$($script:checked.Name) $($script:toolMissingDetail)"
    }
    It 'must-pass: a node install holding its markers and matching the lockfile passes its row' {
        $tool = Get-Word
        $script:tokens.repo = Initialize-NodeRepo -Tool @($tool)
        Mock Get-NodeInstallDrift { }
        $script:checked = @{ Name = Get-Word; NodeInstall = @($tool); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        $script:stops | Should -BeNullOrEmpty
        $script:rows | ForEach-Object { "$($_.Name) $($_.Verdict) $($_.Detail)" } | Should -Be "$($script:checked.Name) $($script:gatePassVerdict) $($script:nodeInstalledDetail -f $tool)"
        $script:ran | Should -BeNullOrEmpty
    }
    It 'must-fail: a node install missing a tool''s marker stops the step, naming it' {
        $script:tool = Get-Word
        $script:tokens.repo = Initialize-NodeRepo -Tool @()
        Mock Get-NodeInstallDrift { }
        $script:checked = @{ Name = Get-Word; NodeInstall = @($script:tool); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        $script:stops | Should -Be "$($script:checked.Name) $($script:nodeIncomplete -f ($script:nodeBinMarker -f $script:tool, $script:nodeShimSuffix))"
    }
    It 'must-fail: a node install that is not the lockfile''s tree stops the step, naming the difference' {
        $tool = Get-Word
        $script:tokens.repo = Initialize-NodeRepo -Tool @($tool)
        $script:drift = @((Get-Word), (Get-Word))
        Mock Get-NodeInstallDrift { $script:drift }
        $script:checked = @{ Name = Get-Word; NodeInstall = @($tool); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        $script:stops | Should -Be "$($script:checked.Name) $($script:nodeDrift -f $script:drift.Count, ($script:drift -join $script:nodeDriftJoin))"
    }
    It 'must-run: a Playwright install hands its dry run and its install to the browser check, each run in the repo' {
        $script:dryRun, $script:install = @((Get-Word), (Get-Word)), @((Get-Word), (Get-Word))
        $script:browserChecks = [Collections.Generic.List[string]]::new()
        Mock Install-PlaywrightBrowser { $script:browserChecks.Add($name); & $dryRun; & $install }
        $script:checked = @{ Name = Get-Word; PlaywrightInstall = @{ DryRun = $script:dryRun; Install = $script:install }; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        $script:browserChecks | Should -Be $script:checked.Name
        $script:ran | ForEach-Object { "$($_.Command) $($_.Folder)" } | Should -Be @("$($script:dryRun) $($script:tokens.repo)", "$($script:install) $($script:tokens.repo)")
        $script:completed | Should -BeNullOrEmpty
    }
    It 'must-run: a publish-command check reads the manifest''s workflow, its app and its messages file, tokens expanded' {
        $script:app, $script:messages, $setting = (Get-Name), (Get-Word), (Get-Word)
        $script:tokens[($script:settingTokenFormat -f $setting)] = $script:messages
        $script:published = [Collections.Generic.List[string]]::new()
        Mock Test-PublishCommandLine { $script:published.Add("$name $workflowPath $app $workingDirectory $messagesPath") }
        $script:checked = @{ Name = Get-Word; PublishCommand = @{ App = $script:app; Messages = Get-Token ($script:settingTokenFormat -f $setting) }; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State $script:state
        $script:published | Should -Be "$($script:checked.Name) $(Join-Path $script:tokens.repo $script:tokens.workflow) $($script:app) $($script:tokens.repo) $($script:messages)"
        $script:ran | Should -BeNullOrEmpty
    }
    It 'must-read: a node install with a working directory reads its markers and its lockfile there' {
        $tool = Get-Word
        $script:packageRoot = Initialize-NodeRepo -Tool @($tool)
        $script:driftReads = [Collections.Generic.List[string]]::new()
        Mock Get-NodeInstallDrift { $script:driftReads.Add($packageRoot) }
        $checked = @{ Name = Get-Word; NodeInstall = @($tool); WorkingDirectory = (Split-Path -Leaf $script:packageRoot); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state
        $script:stops | Should -BeNullOrEmpty
        $script:driftReads | Should -Be $script:packageRoot
    }
    It 'must-run: a Playwright install with a working directory runs its commands there' {
        $script:working = Get-Word
        Mock Install-PlaywrightBrowser { & $dryRun; & $install }
        $checked = @{ Name = Get-Word; PlaywrightInstall = @{ DryRun = @(Get-Word); Install = @(Get-Word) }; WorkingDirectory = $script:working; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state
        Should -Invoke Invoke-ManifestCommand -Times $checked.PlaywrightInstall.Count -Exactly -ParameterFilter { $Folder -eq (Join-Path $script:tokens.repo $script:working) }
    }
    It 'must-run: a publish-command check with a working directory reads its messages file from there' {
        $script:working = Get-Word
        $script:published = [Collections.Generic.List[string]]::new()
        Mock Test-PublishCommandLine { $script:published.Add($workingDirectory) }
        $checked = @{ Name = Get-Word; PublishCommand = @{ App = Get-Name; Messages = Get-Word }; WorkingDirectory = $script:working; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state
        $script:published | Should -Be (Join-Path $script:tokens.repo $script:working)
    }
    It 'must-check: a JsonSchema step checks the fingerprinted files its patterns name, under its own name' {
        $script:schemaChecks = [Collections.Generic.List[string]]::new()
        Mock Test-JsonSchemaStep { $script:schemaChecks.Add("$Name|$RepoPath|$Patterns|$Files") }
        $script:gateManifest = [ordered]@{ (Get-Word) = Get-Word; (Get-Word) = Get-Word }
        $script:schemaStep = @{ Name = Get-Word; JsonSchema = @(Get-Word); Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:schemaStep -Tokens $script:tokens -State $script:state
        $script:schemaChecks | Should -Be "$($script:schemaStep.Name)|$($script:tokens.repo)|$($script:schemaStep.JsonSchema)|$(@($script:gateManifest.Keys))"
        $script:ran | Should -BeNullOrEmpty
    }
    It 'must-run: a ScriptAnalyzer step runs the library''s analyzer entry over the repo with its root settings file, judged by its exit' {
        $script:exited = [Collections.Generic.List[string]]::new()
        Mock Assert-StepExit { $script:exited.Add($name) }
        Mock Use-GateModule { }
        $script:analyzerStep = @{ Name = Get-Word; ScriptAnalyzer = $true; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:analyzerStep -Tokens $script:tokens -State $script:state
        $script:ran | ForEach-Object { "$($_.Command) $($_.Folder)" } | Should -Be "$(Get-ManifestScriptAnalyzerCommand -Tokens $script:tokens) $($script:tokens.repo)"
        $script:exited | Should -Be $script:analyzerStep.Name
        Should -Invoke Use-GateModule -Times $script:gateManifestAnalyzerToolFiles.Count -Exactly -ParameterFilter { $module -cin $script:gateManifestAnalyzerToolFiles }
    }
    It 'must-publish: a Pester step''s runner lines leave the step body, where the step runner prints them' {
        $script:runnerLine = Get-Word
        Mock Invoke-ManifestCommand { $script:runnerLine }
        $checked = @{ Name = Get-Word; Pester = @{ Paths = @(Get-Word) }; Inputs = @($script:wholeRepoInput) }
        @(Invoke-ManifestStepBody -Step $checked -Tokens $script:tokens -State $script:state) | Should -Contain $script:runnerLine
        Should -Not -Invoke Complete-ManifestStep
    }
    It 'control: a run step''s command lines leave the step body the same way' {
        $script:runnerLine = Get-Word
        Mock Invoke-ManifestCommand { $script:runnerLine }
        @(Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state) | Should -Contain $script:runnerLine
    }
    It 'must-record: a Sonar begin records when the analysis started, which the issues check reads' {
        Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = $script:sonarBeginRole }) -Tokens $script:tokens -State $script:state
        $script:issues = @{ Name = Get-Word; Sonar = $script:sonarIssuesRole; Inputs = @($script:wholeRepoInput) }
        Invoke-ManifestStepBody -Step $script:issues -Tokens $script:tokens -State $script:state
        $script:state.SonarStartedAt | Should -Not -BeNullOrEmpty
        $script:issueChecks | Should -Be "$($script:issues.Name) $($script:state.SonarStartedAt)"
    }
    Context 'the scanner JRE' {
        BeforeEach {
            $script:javaHome = Get-Folder
            Mock Get-SonarScannerJavaHome { $script:javaHome }
        }
        It 'must-set: a Sonar analysis step runs with the scanner''s bundled JRE as JAVA_HOME' {
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = $script:sonarScanRole }) -Tokens $script:tokens -State $script:state
            $script:ran | ForEach-Object { $_.Environment[$script:javaHomeVariable] } | Should -Be $script:javaHome
        }
        It 'must-keep: a Sonar step''s own environment variables beside the JRE' {
            $script:variable = Get-Name
            Invoke-ManifestStepBody -Step (Get-RunStep -With @{ Sonar = $script:sonarScanRole; Environment = @{ $script:variable = $script:javaHome } }) -Tokens $script:tokens -State $script:state
            $script:ran | ForEach-Object { "$($_.Environment[$script:javaHomeVariable]) $($_.Environment[$script:variable])" } | Should -Be "$($script:javaHome) $($script:javaHome)"
        }
        It 'control: a step that runs no Sonar analysis never looks up the scanner JRE' {
            Invoke-ManifestStepBody -Step (Get-RunStep) -Tokens $script:tokens -State $script:state
            Should -Not -Invoke Get-SonarScannerJavaHome
        }
    }
}

Describe 'a mutation step' {
    BeforeAll {
        Mock Invoke-ManifestCommand { $script:commands.Add([pscustomobject]@{ Folder = $Folder; Command = $Command }); $global:LASTEXITCODE = $script:commandSucceeded }
        Mock Assert-StepExit { $script:exited.Add($name) }
        Mock Stop-GateRun { $script:stops.Add("$name $detail") }
        Mock Get-GateVariable { $script:strykerKey } -ParameterFilter { $Name -eq $script:strykerKeyVariable }
    }
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:config, $script:project, $script:reporter = (Get-Word), (Get-Word), (Get-Word)
        Add-FakeFile (Join-Path $TestDrive $script:config) (ConvertTo-FixtureJson @{
                $script:strykerConfigKey = @{ reporters = @($script:reporter, $script:strykerDashboardReporter); $script:strykerProjectInfoKey = @{ name = $script:project } }
            })
        $script:folder, $script:output = (Get-Word), (Get-Word)
        $script:commands = [Collections.Generic.List[object]]::new()
        function Get-MutationStep([bool]$Dashboard) { @{ Name = Get-Word; Inputs = @($script:wholeRepoInput); Mutation = @{ Folder = $script:folder; Config = $script:config; Output = $script:output; Dashboard = $Dashboard } } }
        $script:exited = [Collections.Generic.List[string]]::new()
        $script:stops = [Collections.Generic.List[string]]::new()
        $script:strykerKey = $null
        $script:gateManifestStrykerUploader = Get-Folder
        $script:configPath, $script:outputPath = (Join-Path $TestDrive $script:config), (Join-Path $TestDrive $script:output)
    }
    AfterEach { $script:gateManifestStrykerUploader = $null }
    It 'must-run: a run with no dashboard runs Stryker on its config and output alone' {
        Get-ManifestMutationCommand -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens |
            Should -Be (@($script:strykerCommand) + @($script:strykerConfigOption, $script:configPath, $script:strykerOutputOption, $script:outputPath))
    }
    It 'must-run: a dashboard run versions the report by the Sonar branch and keeps every reporter but the dashboard' {
        Get-ManifestMutationCommand -Step (Get-MutationStep -Dashboard $true) -Tokens $script:tokens |
            Should -Be (@($script:strykerCommand) + @($script:strykerConfigOption, $script:configPath, $script:strykerOutputOption, $script:outputPath,
                    $script:strykerVersionOption, $script:tokens.sonarBranch, $script:strykerReporterOption, $script:reporter))
    }
    It 'must-fail: a dashboard run with no API key stops the step and runs nothing' {
        $script:checked = Get-MutationStep -Dashboard $true
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State @{}
        $script:stops | Should -Be "$($script:checked.Name) $($script:strykerKeyMissing -f $script:strykerKeyVariable)"
        $script:commands | Should -BeNullOrEmpty
    }
    It 'must-run: a dashboard run runs Stryker in its folder, then uploads the report under the project and the Sonar branch' {
        $script:strykerKey = Get-Word
        $step = Get-MutationStep -Dashboard $true
        Invoke-ManifestStepBody -Step $step -Tokens $script:tokens -State @{}
        $stryker, $upload = $script:commands
        $stryker.Folder | Should -Be (Join-Path $TestDrive $script:folder)
        Test-CommandPrefix -Command $stryker.Command -Opening $script:strykerCommand | Should -BeTrue
        $upload.Folder | Should -Be $script:tokens.repo
        $upload.Command | Should -Be @($script:nodeCommand, $script:gateManifestStrykerUploader, (Join-Path $script:outputPath $script:strykerReport), $script:project, $script:tokens.sonarBranch)
        $script:exited | Should -Be $step.Name
    }
    It 'must-fail: a dashboard run with no uploader named by the entry point stops the step and runs nothing' {
        $script:strykerKey = Get-Word
        $script:gateManifestStrykerUploader = $null
        $script:checked = Get-MutationStep -Dashboard $true
        Invoke-ManifestStepBody -Step $script:checked -Tokens $script:tokens -State @{}
        $script:stops | Should -Be "$($script:checked.Name) $($script:strykerNoUploader)"
        $script:commands | Should -BeNullOrEmpty
    }
    It 'must-free: Stryker runs with the gate slot given back, so a peer''s gate runs beside the mutation run' {
        $script:freed = Get-Word
        Mock Invoke-SlotFreeStep { $script:commands.Add($script:freed); & $Step }
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens -State @{}
        $freed, $stryker = $script:commands
        $freed | Should -Be $script:freed
        $stryker.Folder | Should -Be (Join-Path $TestDrive $script:folder)
    }
    It 'control: a run with no dashboard uploads nothing' {
        Invoke-ManifestStepBody -Step (Get-MutationStep -Dashboard $false) -Tokens $script:tokens -State @{}
        $script:commands.Folder | Should -Be (Join-Path $TestDrive $script:folder)
        $script:stops | Should -BeNullOrEmpty
    }
}

Describe 'Get-ManifestTokenTable' {
    BeforeAll {
        Mock Get-GateOutputDirectory { $script:output }
        Mock New-InspectCodeCache { $script:cache }
        Mock Get-SonarBranchName { $script:branch }
    }
    BeforeEach {
        $script:output, $script:cache, $script:branch = (Get-Folder), (Get-Folder), (Get-Word)
    }
    It 'must-name: the repo, the output folder, the inspection cache, and the Sonar branch and project' {
        $key = Get-Word
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Sonar = @{ ProjectKey = $key } }) -RepoPath $TestDrive
        ($tokens.repo, $tokens.output, $tokens.inspectCache, $tokens.sonarBranch, $tokens.sonarProject) |
            Should -Be @("$TestDrive", $script:output, $script:cache, $script:branch, $key)
    }
    It 'must-name: the Sonar branch the manifest names, over the machine''s own branch' {
        $named = Get-Word
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Sonar = @{ ProjectKey = (Get-Word); Branch = $named } }) -RepoPath $TestDrive
        $tokens.sonarBranch | Should -BeExactly $named
    }
    It 'control: a blank Sonar branch is the machine''s own branch' {
        $blank = Get-BlankLine
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Sonar = @{ ProjectKey = (Get-Word); Branch = $blank } }) -RepoPath $TestDrive
        $tokens.sonarBranch | Should -BeExactly $script:branch
    }
    It 'must-name: the workflow, and each top-level property of the settings file as a setting token' {
        $workflow, $leaf, $property, $value = (Get-Word), (Get-Word), (Get-Word), (Get-Word)
        Add-FakeFile (Join-Path $TestDrive $leaf) (ConvertTo-FixtureJson @{ $property = $value })
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest -With @{ Workflow = $workflow; Settings = $leaf }) -RepoPath $TestDrive
        ($tokens.workflow, $tokens[($script:settingTokenFormat -f $property)]) | Should -Be @($workflow, $value)
    }
    It 'control: a manifest naming no settings file has only the repo, output, cache, Sonar and workflow tokens, so it reaches no other checkout' {
        $tokens = Get-ManifestTokenTable -Manifest (Get-Manifest) -RepoPath $TestDrive
        @($tokens.Keys | Sort-Object) | Should -Be @(@($script:repoToken, $script:outputToken, $script:inspectCacheToken, $script:sonarBranchToken, $script:sonarProjectToken, $script:workflowToken) | Sort-Object)
    }
}

Describe 'Register-ManifestStep' {
    BeforeAll {
        Mock Register-GateStep { $script:steps.Add("$Name") }
        Mock Register-StepInput { $script:stepInputs.Add("$Step $Pattern") }
        Mock Register-VolatileStep { $script:volatile.Add("$Name") }
    }
    BeforeEach {
        $script:steps = [Collections.Generic.List[string]]::new()
        $script:stepInputs = [Collections.Generic.List[string]]::new()
        $script:volatile = [Collections.Generic.List[string]]::new()
    }
    It 'must-register: every step that is no delivery, with its inputs' {
        $script:registered = Get-RunStep
        Register-ManifestStep -Manifest (Get-Manifest -Steps @($script:registered, @{ Name = Get-Word; Delivery = $true }))
        $script:steps | Should -Be $script:registered.Name
        $script:stepInputs | Should -Be "$($script:registered.Name) $($script:wholeRepoInput)"
        $script:volatile | Should -BeNullOrEmpty
    }
    It 'must-register: a volatile step as volatile' {
        $script:registered = Get-RunStep -With @{ Volatile = $true }
        Register-ManifestStep -Manifest (Get-Manifest -Steps @($script:registered))
        $script:volatile | Should -Be $script:registered.Name
    }
}

Describe 'Invoke-ManifestGate' {
    BeforeAll {
        Mock Invoke-Gate { & $Body; $script:exit }
        Mock Invoke-GateStep { $script:ran.Add($Name); if ($Always) { $script:always.Add($Name) }; & $Body }
        Mock Invoke-ManifestStepBody { }
        Mock Test-StepCarried { $name -in $script:carried }
        Mock Get-ManifestTokenTable { @{} }
        Mock Write-Row { $script:rows.Add("$name $verdict $detail") }
        Mock Complete-Gate { $script:completions.Add($script:completeMark) }
        Mock Initialize-GateState { $script:states.Add("$repo $repoPath") }
    }
    BeforeEach {
        $script:exit = Get-GeneratedNumber
        $script:ran = [Collections.Generic.List[string]]::new()
        $script:always = [Collections.Generic.List[string]]::new()
        $script:carried = @()
        $script:rows = [Collections.Generic.List[string]]::new()
        $script:completions = [Collections.Generic.List[string]]::new()
        $script:states = [Collections.Generic.List[string]]::new()
        $script:completeMark = Get-Word
        $script:build = Get-RunStep -With @{ Sonar = $script:sonarBuildRole }
        $script:test = Get-RunStep -With @{ Needs = @($script:build.Name) }
        $script:issues = @{ Name = Get-Word; Sonar = $script:sonarIssuesRole; Inputs = @($script:wholeRepoInput) }
        $script:delivery = @{ Name = Get-Word; Delivery = $true }
        $script:manifest = Get-SonarManifest -Steps @($script:build, $script:test, $script:issues, $script:delivery)
    }
    It 'must-run: every step that is no delivery, in order, and returns the gate''s exit code' {
        Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive | Should -Be $script:exit
        $script:ran | Should -Be @($script:build.Name, $script:test.Name, $script:issues.Name)
        Should -Invoke Invoke-ManifestStepBody -Times $script:ran.Count -Exactly
        $script:states | Should -Be "$($script:manifest.Repo) $TestDrive"
        $script:completions | Should -Be $script:completeMark
    }
    It 'must-run: a Sonar step every time, and any other full-tier step only when owed' {
        $null = Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive
        $script:always | Should -Be @($script:build.Name, $script:issues.Name)
    }
    It 'must-run: every Sonar step even when the open-issue check carried' {
        $script:carried = @($script:issues.Name)
        $null = Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive
        $script:ran | Should -Be @($script:build.Name, $script:test.Name, $script:issues.Name)
        Should -Not -Invoke Test-StepCarried
    }
    It 'must-run: the fast tier first, every fast step every time and the catalogs last within it, then the tier boundary and the full tier' {
        $fast, $tool = (Get-RunStep -With @{ Tier = $script:fastTier }), @{ Name = Get-Word; Tool = Get-Word; Inputs = @($script:wholeRepoInput) }
        $script:origin, $script:boundary, $script:catalogs = (Get-Word), (Get-Word), (Get-Word)
        Mock Invoke-GateLibraryStep { $script:ran.Add($script:origin) }
        Mock Complete-FastTier { $script:ran.Add($script:boundary) }
        Mock Invoke-GateCatalogStep { $script:ran.Add($script:catalogs) }
        $null = Invoke-ManifestGate -Manifest (Get-SonarManifest -Steps @($script:build, $fast, $script:test, $tool, $script:issues)) -RepoPath $TestDrive
        $script:ran | Should -Be @($script:origin, $fast.Name, $tool.Name, $script:catalogs, $script:boundary, $script:build.Name, $script:test.Name, $script:issues.Name)
        $script:always | Should -Be @($fast.Name, $tool.Name, $script:build.Name, $script:issues.Name)
    }
    It 'must-stop: a fast tier that ends the gate, catalogs included, runs no full-tier step' {
        $fast = Get-RunStep -With @{ Tier = $script:fastTier }
        $script:catalogs = Get-Word
        Mock Complete-FastTier { throw [OperationCanceledException]::new() }
        Mock Invoke-Gate { Invoke-StoppedGateBody -Body $Body }
        Mock Invoke-GateCatalogStep { $script:ran.Add($script:catalogs) }
        $null = Invoke-ManifestGate -Manifest (Get-SonarManifest -Steps @($fast, $script:build, $script:test, $script:issues, $script:delivery)) -RepoPath $TestDrive
        $script:ran | Should -Be @($fast.Name, $script:catalogs)
        $script:rows | Should -Be "$($script:delivery.Name) $($script:gateNotRunVerdict) $($script:deliveryDetail)"
    }
    It 'must-report: a delivery step is a row that did not run' {
        $null = Invoke-ManifestGate -Manifest $script:manifest -RepoPath $TestDrive
        $script:rows | Should -Be "$($script:delivery.Name) $($script:gateNotRunVerdict) $($script:deliveryDetail)"
    }
}

Describe 'Get-ManifestScriptAnalyzerCommand' {
    It 'must-name: the analyzer entry in the library folder, the repo, and the settings file at the repo root' {
        $library, $repo = (Get-Folder), (Get-Folder)
        $command = Get-ManifestScriptAnalyzerCommand -Tokens @{ $script:repoToken = $repo } -LibraryRoot $library
        $command | Should -Be (@($script:childPowerShell) + $script:childPowerShellFileArguments + @(
                (Join-Path $library $script:gateManifestAnalyzerEntry), $script:gateManifestAnalyzerPathOption, $repo,
                $script:gateManifestAnalyzerSettingsOption, (Join-Path $repo $script:gateManifestAnalyzerSettings)))
    }
    It 'control: the default library folder is the one holding the gate library' {
        $repo = Get-Folder
        $entry = Join-Path (Split-Path -Parent ${function:Get-ManifestScriptAnalyzerCommand}.File) $script:gateManifestAnalyzerEntry
        Test-CommandPrefix -Command (Get-ManifestScriptAnalyzerCommand -Tokens @{ $script:repoToken = $repo }) -Opening @($entry) -Before (Get-ScriptOpening) | Should -BeTrue
    }
}

Describe 'Get-ManifestPesterCommand' {
    BeforeEach {
        $script:tokens = Get-TokenTable
        $script:paths = @((Get-Word), (Get-Word))
        $script:throttle = Get-GeneratedNumber
    }
    It 'must-run: a full run hands the step runner its repo, paths and throttle' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths } -Tokens $script:tokens -Throttle $script:throttle |
            Should -Be (@($script:childPowerShell) + $script:childPowerShellFileArguments + @((Join-Path $script:library $script:pesterStepRunner), $script:repoPathOption, $script:tokens.repo,
                    $script:pathsOption, ($script:paths -join $script:optionValueJoin), $script:throttleOption, "$($script:throttle)"))
    }
    It 'must-name: the step runner comes from the library folder it is handed' {
        $library = Get-Folder
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths } -Tokens $script:tokens -Throttle $script:throttle -LibraryRoot $library |
            Should -Contain (Join-Path $library $script:pesterStepRunner)
    }
    It 'must-hold: a step whose Parallel is false tells the step runner to run its files one at a time' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Parallel = $false } -Tokens $script:tokens -Throttle $script:throttle | Should -Contain $script:sequentialOption
    }
    It 'control: a step whose Parallel is true runs its files in parallel' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Parallel = $true } -Tokens $script:tokens -Throttle $script:throttle | Should -Not -Contain $script:sequentialOption
    }
    It 'must-isolate: an Isolated step tells the step runner to run its files under the isolation hook' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Parallel = $false; Isolated = $true } -Tokens $script:tokens -Throttle $script:throttle | Should -Contain $script:isolatedOption
    }
    It 'control: a step that does not say Isolated runs its files without the hook' {
        Get-ManifestPesterCommand -Pester @{ Paths = $script:paths } -Tokens $script:tokens -Throttle $script:throttle | Should -Not -Contain $script:isolatedOption
    }
    It 'must-name: a step with coverage hands the step runner its sources and its own report, under the repo' {
        $coverage, $report = (Get-Word), (Get-Word)
        $command = @(Get-ManifestPesterCommand -Pester @{ Paths = $script:paths; Coverage = @($coverage); Report = $report } -Tokens $script:tokens -Throttle $script:throttle)
        @((Get-OptionValue -Command $command -Option $script:coverageOption), (Get-OptionValue -Command $command -Option $script:reportOption)) | Should -Be @($coverage, (Join-Path $script:tokens.repo $report))
    }
}
