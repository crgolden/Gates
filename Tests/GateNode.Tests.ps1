#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateExit.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateNode.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    $script:files = @{}
    $script:dirs = @{}
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Test-GatePath { $script:files.ContainsKey($Path) }
    Mock Get-GateChildDirectory { $script:dirs[$Path] }
    Mock Get-GateVariable { throw 'Get-GateVariable is an adapter, which a unit test replaces' }
    Mock Set-GateVariable { throw 'Set-GateVariable is an adapter, which a unit test replaces' }
    Mock Enter-GateFolder { throw 'Enter-GateFolder is an adapter, which a unit test replaces' }
    Mock Exit-GateFolder { throw 'Exit-GateFolder is an adapter, which a unit test replaces' }
    Mock Invoke-GateNative { throw 'Invoke-GateNative is an adapter, which a unit test replaces' }
    Mock Invoke-GateCommandWithError { throw 'Invoke-GateCommandWithError is an adapter, which a unit test replaces' }
    function New-NodeFixture {
        [OutputType([string])]
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$Name, [hashtable]$Locked, [hashtable]$Installed)
        if ($PSCmdlet.ShouldProcess($Name, 'Create node fixture')) {
            $root = "C:\w\node-$Name"
            $modules = Join-Path $root 'node_modules'
            $packages = [ordered]@{ '' = @{ name = 'fixture' } }
            foreach ($package in $Locked.Keys) { $packages["node_modules/$package"] = $Locked[$package] }
            $script:files = @{ (Join-Path $root 'package-lock.json') = @{ lockfileVersion = 3; packages = $packages } | ConvertTo-Json -Depth 5 }
            $script:dirs = @{ $modules = [Collections.Generic.List[string]]@((Join-Path $modules '.bin')) }
            foreach ($package in $Installed.Keys) {
                $folder = Join-Path $modules $package.Replace('/', '\')
                $script:files[(Join-Path $folder 'package.json')] = @{ name = $package; version = $Installed[$package] } | ConvertTo-Json
                $parent = Split-Path -Parent $folder
                if (-not $script:dirs.ContainsKey($parent)) {
                    $script:dirs[$parent] = [Collections.Generic.List[string]]::new()
                    $script:dirs[$modules].Add($parent)
                }
                $script:dirs[$parent].Add($folder)
            }
            $root
        }
    }
}

Describe 'Get-NodeInstallDrift' {

    It 'control: an install matching the lockfile has no drift' {
        @(Get-NodeInstallDrift -packageRoot (New-NodeFixture -Name 'current' -Locked @{ '@scope/a' = @{ version = '1.0.0' }; 'b' = @{ version = '2.0.0' } } -Installed @{ '@scope/a' = '1.0.0'; 'b' = '2.0.0' })).Count | Should -Be 0
    }
    It 'must-block: a package at another version than the lockfile is drift, whatever npm''s summary says' {
        $drift = @(Get-NodeInstallDrift -packageRoot (New-NodeFixture -Name 'stale' -Locked @{ 'b' = @{ version = '2.1.0' } } -Installed @{ 'b' = '2.0.0' }))
        $drift.Count | Should -Be 1
        $drift[0] | Should -BeExactly 'node_modules/b installed 2.0.0, lockfile 2.1.0'
    }
    It 'control: an optional package left uninstalled is no drift' {
        @(Get-NodeInstallDrift -packageRoot (New-NodeFixture -Name 'optional' -Locked @{ 'b' = @{ version = '2.0.0' }; 'c' = @{ version = '3.0.0'; optional = $true } } -Installed @{ 'b' = '2.0.0' })).Count | Should -Be 0
    }
    It 'control: a dev-optional package left uninstalled is no drift' {
        @(Get-NodeInstallDrift -packageRoot (New-NodeFixture -Name 'dev-optional' -Locked @{ 'b' = @{ version = '2.0.0' }; 'd' = @{ version = '4.0.0'; devOptional = $true } } -Installed @{ 'b' = '2.0.0' })).Count | Should -Be 0
    }
    It 'control: a linked workspace package is not compared' {
        @(Get-NodeInstallDrift -packageRoot (New-NodeFixture -Name 'linked' -Locked @{ 'b' = @{ version = '2.0.0' }; 'ws' = @{ link = $true } } -Installed @{ 'b' = '2.0.0' })).Count | Should -Be 0
    }
    It 'must-block: a required package not installed is drift' {
        $drift = @(Get-NodeInstallDrift -packageRoot (New-NodeFixture -Name 'required' -Locked @{ 'b' = @{ version = '2.0.0' }; 'c' = @{ version = '3.0.0' } } -Installed @{ 'b' = '2.0.0' }))
        $drift.Count | Should -Be 1
        $drift[0] | Should -BeExactly 'node_modules/c 3.0.0 not installed'
    }
    It 'must-block: a top-level package the lockfile no longer names is drift' {
        $drift = @(Get-NodeInstallDrift -packageRoot (New-NodeFixture -Name 'extraneous' -Locked @{ 'b' = @{ version = '2.0.0' } } -Installed @{ 'b' = '2.0.0'; '@old/linter' = '1.0.0' }))
        $drift.Count | Should -Be 1
        $drift[0] | Should -BeExactly 'node_modules/@old/linter installed but not in the lockfile'
    }
}

Describe 'Install-PlaywrightBrowser' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Stop-GateRun { throw "stopped: $detail" }
        Mock Test-GateFile { $script:markers -contains $Path }
        $script:installs = 0
    }
    AfterEach { $global:LASTEXITCODE = 0 }
    BeforeAll {
        function New-Browser {
            [OutputType([System.Array])]
            [CmdletBinding(SupportsShouldProcess)]
            param([string]$Case)
            if ($PSCmdlet.ShouldProcess($Case, 'Create browser fixture')) {
                $browsers = "C:\w\ms-playwright-$Case"
                $complete = Join-Path $browsers 'chromium-1'
                $partial = Join-Path $browsers 'chromium_headless_shell-1'
                $script:markers = @(Join-Path $complete 'INSTALLATION_COMPLETE')
                if ($Case -ceq 'complete') { $script:markers += Join-Path $partial 'INSTALLATION_COMPLETE' }
                @("  Install location:    $complete", "  Install location:    $partial")
            }
        }
    }

    It 'control: every browser complete installs nothing and passes' {
        $listing = New-Browser 'complete'
        Install-PlaywrightBrowser -Name 'Playwright browsers' -dryRun { $listing } -install { $script:installs++; $global:LASTEXITCODE = 0 }
        $installs | Should -Be 0
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -like '*already installed*' }
    }
    It 'must-pass: a browser missing its completion marker is installed' {
        $listing = New-Browser 'incomplete'
        Install-PlaywrightBrowser -Name 'Playwright browsers' -dryRun { $listing } -install { $script:installs++; $global:LASTEXITCODE = 0 }
        $installs | Should -Be 1
    }
    It 'must-pass: a dry run naming no install location installs' {
        Install-PlaywrightBrowser -Name 'Playwright browsers' -dryRun { 'Version 1.0.0' } -install { $script:installs++; $global:LASTEXITCODE = 0 }
        $installs | Should -Be 1
    }
    It 'must-block: a failed install stops the gate with its exit code' {
        $listing = New-Browser 'install-fails'
        { Install-PlaywrightBrowser -Name 'Playwright browsers' -dryRun { $listing } -install { $script:installs++; $global:LASTEXITCODE = 1 } } | Should -Throw 'stopped: exit 1'
        $installs | Should -Be 1
    }
}

Describe 'Get-PublishCommandPrefix' {
    It 'reads the command before publish-bdd-results on a run line' {
        Get-PublishCommandPrefix -workflowText "      - name: Publish`n        run: npx --no -- publish-bdd-results --app App x.ndjson" |
            Should -Be @('npx', '--no', '--')
    }
    It 'reads the command from a line of a run block' {
        Get-PublishCommandPrefix -workflowText "        run: |`n          npx --yes --package @fleet/modules@0.18.0 -- publish-bdd-results --app App `$messages" |
            Should -Be @('npx', '--yes', '--package', '@fleet/modules@0.18.0', '--')
    }
    It 'reads nothing from a workflow that never publishes' {
        @(Get-PublishCommandPrefix -workflowText "steps:`n  - run: npm test").Count | Should -Be 0
    }
}

Describe 'Invoke-PublishCommand and Test-PublishCommandLine' {
    BeforeAll {
        function New-PublishCase {
            [OutputType([string])]
            [CmdletBinding(SupportsShouldProcess)]
            param([string]$Case, [string]$Line = '        run: npx --no -- publish-bdd-results --app Probe messages.ndjson')
            if ($PSCmdlet.ShouldProcess($Case, 'Create publish case')) {
                $folder = "C:\w\publish-$Case"
                $script:files = @{ (Join-Path $folder 'workflow.yml') = "steps:`n$Line"; (Join-Path $folder 'messages.ndjson') = '{}' }
                $folder
            }
        }
    }
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Stop-GateRun { throw "stopped: $detail" }
        $script:reachedOutput = [string[]]@('GITHUB_RUN_ID is not set, so the run cannot be identified.')
        $script:controlOutput = [string[]]@('Usage: publish-bdd-results --app <app> <cucumber-messages.ndjson>')
        Mock Invoke-GateCommandInFolder { $script:controlOutput }
        Mock Invoke-GateCommandInFolder { $script:reachedOutput } -ParameterFilter { $Arguments -contains '--app' }
    }

    It 'one option before publish-bdd-results reaches the command in order' {
        Invoke-PublishCommand -prefix @('npx', '--no') -app 'Probe' -workingDirectory 'C:\w' -messagesPath 'messages.ndjson' | Out-Null
        Should -Invoke Invoke-GateCommandInFolder -Times 1 -Exactly -ParameterFilter {
            $Command -eq 'npx' -and ($Arguments -join ' ') -eq '--no publish-bdd-results --app Probe messages.ndjson' -and $WorkingDirectory -eq 'C:\w' }
    }
    It 'two options before publish-bdd-results reach the command in order' {
        Invoke-PublishCommand -prefix @('npx', '--no', '--') -app 'Probe' -workingDirectory 'C:\w' -messagesPath 'messages.ndjson' | Out-Null
        Should -Invoke Invoke-GateCommandInFolder -Times 1 -Exactly -ParameterFilter { ($Arguments -join ' ') -eq '--no -- publish-bdd-results --app Probe messages.ndjson' }
    }
    It 'must-unset: the command runs with GITHUB_RUN_ID removed from its environment' {
        Invoke-PublishCommand -prefix @('npx', '--no') -app 'Probe' -workingDirectory 'C:\w' -messagesPath 'messages.ndjson' | Out-Null
        Should -Invoke Invoke-GateCommandInFolder -Times 1 -Exactly -ParameterFilter { $Environment.ContainsKey('GITHUB_RUN_ID') -and $null -eq $Environment['GITHUB_RUN_ID'] }
    }
    It 'must-block: a publish line whose arguments never reach the CLI stops the gate' {
        $folder = New-PublishCase 'broken' '        run: npx --no publish-bdd-results --app Probe messages.ndjson'
        $script:reachedOutput = $script:controlOutput
        { Test-PublishCommandLine -Name 'Publish' -workflowPath (Join-Path $folder 'workflow.yml') -app 'Probe' -workingDirectory $folder -messagesPath 'messages.ndjson' } | Should -Throw '*never reached the CLI*Usage: publish-bdd-results*'
    }
    It 'must-block: a command that cannot fail its control stops the gate' {
        $folder = New-PublishCase 'blind-control'
        $script:controlOutput = $script:reachedOutput
        { Test-PublishCommandLine -Name 'Publish' -workflowPath (Join-Path $folder 'workflow.yml') -app 'Probe' -workingDirectory $folder -messagesPath 'messages.ndjson' } | Should -Throw 'stopped: control: without --app the command did not stop at usage*'
    }
    It 'must-block: a workflow with no publish line stops the gate' {
        $folder = New-PublishCase 'no-line' '        run: npm test'
        { Test-PublishCommandLine -Name 'Publish' -workflowPath (Join-Path $folder 'workflow.yml') -app 'Probe' -workingDirectory $folder -messagesPath 'messages.ndjson' } | Should -Throw "stopped: no 'publish-bdd-results --app' line*"
    }
    It 'must-block: no Cucumber messages stops the gate' {
        $folder = New-PublishCase 'no-messages'
        $script:files.Remove((Join-Path $folder 'messages.ndjson'))
        { Test-PublishCommandLine -Name 'Publish' -workflowPath (Join-Path $folder 'workflow.yml') -app 'Probe' -workingDirectory $folder -messagesPath 'messages.ndjson' } | Should -Throw 'stopped: no Cucumber messages at messages.ndjson*'
    }
    It 'control: a line that reaches the CLI, with a control stopping at usage, passes' {
        $folder = New-PublishCase 'reaches'
        Test-PublishCommandLine -Name 'Publish' -workflowPath (Join-Path $folder 'workflow.yml') -app 'Probe' -workingDirectory $folder -messagesPath 'messages.ndjson'
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -like '*reached the CLI; the control without --app stopped at usage' }
    }
    It 'control: a line naming a package passes the same way' {
        $folder = New-PublishCase 'reaches-package' '        run: npx --yes --package @fleet/modules@0.18.0 -- publish-bdd-results --app Probe messages.ndjson'
        Test-PublishCommandLine -Name 'Publish' -workflowPath (Join-Path $folder 'workflow.yml') -app 'Probe' -workingDirectory $folder -messagesPath 'messages.ndjson'
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -like '*--package @fleet/modules@0.18.0 --'' reached the CLI; the control without --app stopped at usage' }
    }
}
