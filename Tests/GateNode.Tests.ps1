#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateExit.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateNode.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    $script:files = @{}
    $script:dirs = @{}
    Mock Read-GateFileText { $script:files[$Path] }
    Mock Test-GatePath { $script:files.ContainsKey($Path) }
    Mock Get-GateChildDirectory { $script:dirs[$Path] }
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Set-GateVariable { throw [InvalidOperationException]::new() }
    Mock Enter-GateFolder { throw [InvalidOperationException]::new() }
    Mock Exit-GateFolder { throw [InvalidOperationException]::new() }
    Mock Invoke-GateNative { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Version { [version]::new((Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)).ToString() }
    function Get-Escaped([string]$Text) { [WildcardPattern]::Escape($Text) }
    function Get-ScopedName { "$($script:nodeScopeMark)$(Get-Word)$($script:nodePathSeparator)$(Get-Word)" }
    function Get-Locked([string]$Version, [string]$Flag) {
        $entry = @{ $script:nodeLockVersion = $Version }
        if ($Flag) { $entry[$Flag] = $true }
        $entry
    }
    function New-NodeFixture {
        [OutputType([string])]
        [CmdletBinding(SupportsShouldProcess)]
        param([hashtable]$Locked, [hashtable]$Installed)
        $root = Join-Path $TestDrive (Get-Word)
        if ($PSCmdlet.ShouldProcess($root)) {
            $modules = Join-Path $root $script:nodeModulesFolder
            $packages = [ordered]@{}
            foreach ($package in $Locked.Keys) { $packages[(Get-NodePackagePath $package)] = $Locked[$package] }
            $script:files = @{ (Join-Path $root $script:nodeLockFile) = @{ $script:nodeLockPackages = $packages } | ConvertTo-FixtureJson }
            $script:dirs = @{ $modules = [Collections.Generic.List[string]]@((Join-Path $modules "$($script:nodeHiddenMark)$(Get-Word)")) }
            foreach ($package in $Installed.Keys) {
                $folder = Join-Path $modules $package.Replace($script:nodePathSeparator, [IO.Path]::DirectorySeparatorChar)
                $script:files[(Join-Path $folder $script:nodePackageManifest)] = @{ $script:nodeLockVersion = $Installed[$package] } | ConvertTo-Json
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
    BeforeEach {
        $script:plain = Get-Word
        $script:version = Get-Version
    }

    It 'control: an install matching the lockfile has no drift' {
        $scoped = Get-ScopedName
        $scopedVersion = Get-Version
        $root = New-NodeFixture -Locked @{ $scoped = (Get-Locked $scopedVersion); $script:plain = (Get-Locked $script:version) } -Installed @{ $scoped = $scopedVersion; $script:plain = $script:version }
        @(Get-NodeInstallDrift -packageRoot $root) | Should -BeNullOrEmpty
    }
    It 'must-block: a package at another version than the lockfile is drift, whatever npm''s summary says' {
        $installed = Get-Version
        $root = New-NodeFixture -Locked @{ $script:plain = (Get-Locked $script:version) } -Installed @{ $script:plain = $installed }
        @(Get-NodeInstallDrift -packageRoot $root) | Should -Be @($script:nodeVersionDriftFormat -f (Get-NodePackagePath $script:plain), $installed, $script:version)
    }
    It 'control: an optional package left uninstalled is no drift' {
        $root = New-NodeFixture -Locked @{ $script:plain = (Get-Locked $script:version); (Get-Name) = (Get-Locked (Get-Version) $script:nodeLockOptional) } -Installed @{ $script:plain = $script:version }
        @(Get-NodeInstallDrift -packageRoot $root) | Should -BeNullOrEmpty
    }
    It 'control: a dev-optional package left uninstalled is no drift' {
        $root = New-NodeFixture -Locked @{ $script:plain = (Get-Locked $script:version); (Get-Name) = (Get-Locked (Get-Version) $script:nodeLockDevOptional) } -Installed @{ $script:plain = $script:version }
        @(Get-NodeInstallDrift -packageRoot $root) | Should -BeNullOrEmpty
    }
    It 'control: a linked workspace package is not compared' {
        $root = New-NodeFixture -Locked @{ $script:plain = (Get-Locked $script:version); (Get-Name) = @{ $script:nodeLockLink = $true } } -Installed @{ $script:plain = $script:version }
        @(Get-NodeInstallDrift -packageRoot $root) | Should -BeNullOrEmpty
    }
    It 'must-block: a required package not installed is drift' {
        $missing = Get-Name
        $missingVersion = Get-Version
        $root = New-NodeFixture -Locked @{ $script:plain = (Get-Locked $script:version); $missing = (Get-Locked $missingVersion) } -Installed @{ $script:plain = $script:version }
        @(Get-NodeInstallDrift -packageRoot $root) | Should -Be @($script:nodeNotInstalledFormat -f (Get-NodePackagePath $missing), $missingVersion)
    }
    It 'must-block: a top-level package the lockfile no longer names is drift' {
        $extra = Get-ScopedName
        $root = New-NodeFixture -Locked @{ $script:plain = (Get-Locked $script:version) } -Installed @{ $script:plain = $script:version; $extra = (Get-Version) }
        @(Get-NodeInstallDrift -packageRoot $root) | Should -Be @($script:nodeExtraneousFormat -f (Get-NodePackagePath $extra))
    }
}

Describe 'Install-PlaywrightBrowser' {
    BeforeAll {
        function New-Browser {
            [OutputType([System.Array])]
            [CmdletBinding(SupportsShouldProcess)]
            param([switch]$Complete)
            $browsers = Join-Path $TestDrive (Get-Word)
            if ($PSCmdlet.ShouldProcess($browsers)) {
                $done = Join-Path $browsers (Get-Word)
                $partial = Join-Path $browsers (Get-Word)
                $script:markers = @(Join-Path $done $script:playwrightCompleteMarker)
                if ($Complete) { $script:markers += Join-Path $partial $script:playwrightCompleteMarker }
                @($done, $partial) | ForEach-Object { "  $($script:playwrightLocationLabel)    $_" }
            }
        }
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Stop-GateRun { throw $detail }
        Mock Test-GateFile { $script:markers -contains $Path }
    }
    BeforeEach {
        $script:installs = [Collections.Generic.List[string]]::new()
        $script:installMark = Get-Word
        $script:step = Get-Name
    }
    AfterEach { $global:LASTEXITCODE = $script:commandSucceeded }

    It 'control: every browser complete installs nothing and passes' {
        $listing = New-Browser -Complete
        Install-PlaywrightBrowser -Name $script:step -dryRun { $listing } -install { $script:installs.Add($script:installMark); $global:LASTEXITCODE = $script:commandSucceeded }
        $script:installs | Should -BeNullOrEmpty
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq $script:playwrightInstalledDetail }
    }
    It 'must-pass: a browser missing its completion marker is installed' {
        $listing = New-Browser
        Install-PlaywrightBrowser -Name $script:step -dryRun { $listing } -install { $script:installs.Add($script:installMark); $global:LASTEXITCODE = $script:commandSucceeded }
        $script:installs | Should -Be $script:installMark
    }
    It 'must-pass: a dry run naming no install location installs' {
        $listing = "$(Get-Name) $(Get-Version)"
        Install-PlaywrightBrowser -Name $script:step -dryRun { $listing } -install { $script:installs.Add($script:installMark); $global:LASTEXITCODE = $script:commandSucceeded }
        $script:installs | Should -Be $script:installMark
    }
    It 'must-block: a failed install stops the gate with its exit code' {
        $listing = New-Browser
        $code = Get-GeneratedNumber
        { Install-PlaywrightBrowser -Name $script:step -dryRun { $listing } -install { $script:installs.Add($script:installMark); $global:LASTEXITCODE = $code } } |
            Should -Throw -ExpectedMessage (Get-Escaped ($script:commandExited -f $code))
        $script:installs | Should -Be $script:installMark
    }
}

Describe 'Get-PublishCommandPrefix' {
    BeforeEach {
        $script:prefix = @((Get-Word), "--$(Get-Word)", '--')
        $script:line = "$($script:prefix -join ' ') $($script:publishCommand) $($script:publishAppOption) $(Get-Name) $(Get-Word)"
    }

    It 'reads the command before publish-bdd-results on a run line' {
        $workflow = @"
$(Get-Word):
  $($script:workflowRunKey) $($script:line)
"@
        Get-PublishCommandPrefix -workflowText $workflow | Should -Be $script:prefix
    }
    It 'reads the command from a line of a run block' {
        $script:prefix = @((Get-Word), "--$(Get-Word)", "--$(Get-Word)", (Get-ScopedName), '--')
        $workflow = @"
  $($script:workflowRunKey) |
    $($script:prefix -join ' ') $($script:publishCommand) $($script:publishAppOption) $(Get-Name)
"@
        Get-PublishCommandPrefix -workflowText $workflow | Should -Be $script:prefix
    }
    It 'reads nothing from a workflow that never publishes' {
        $workflow = @"
$(Get-Word):
  $($script:workflowRunKey) $(Get-Word) $(Get-Word)
"@
        @(Get-PublishCommandPrefix -workflowText $workflow) | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-PublishCommand and Test-PublishCommandLine' {
    BeforeAll {
        function New-PublishCase {
            [OutputType([string])]
            [CmdletBinding(SupportsShouldProcess)]
            param([string]$Line = "$($script:prefix -join ' ') $($script:publishCommand) $($script:publishAppOption) $($script:app) $($script:messages)")
            $folder = Join-Path $TestDrive (Get-Word)
            if ($PSCmdlet.ShouldProcess($folder)) {
                $script:workflow = Join-Path $folder (Get-Word)
                $script:files = @{
                    $script:workflow = @"
$(Get-Word):
  $($script:workflowRunKey) $Line
"@
                    (Join-Path $folder $script:messages) = Get-Word
                }
                $folder
            }
        }
        function Invoke-PublishCase([string]$Folder) {
            Test-PublishCommandLine -Name $script:step -workflowPath $script:workflow -app $script:app -workingDirectory $Folder -messagesPath $script:messages
        }
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Stop-GateRun { throw $detail }
        Mock Invoke-GateCommandInFolder { $script:commands.Add([pscustomobject]@{ Command = $Command; Arguments = ($Arguments -join ' '); WorkingDirectory = $WorkingDirectory; Environment = $Environment }); $script:controlOutput }
        Mock Invoke-GateCommandInFolder { $script:commands.Add([pscustomobject]@{ Command = $Command; Arguments = ($Arguments -join ' '); WorkingDirectory = $WorkingDirectory; Environment = $Environment }); $script:reachedOutput } -ParameterFilter { $Arguments -contains $script:publishAppOption }
    }
    BeforeEach {
        $script:step = Get-Name
        $script:app = Get-Name
        $script:messages = Get-Word
        $script:prefix = @((Get-Word), "--$(Get-Word)")
        $script:folder = Join-Path $TestDrive (Get-Word)
        $script:reachedOutput = [string[]]@("$($script:publishReachedMark) $(Get-Word)")
        $script:controlOutput = [string[]]@("$($script:publishUsageMark) $(Get-Word)")
        $script:commands = [Collections.Generic.List[object]]::new()
    }

    It 'one option before publish-bdd-results reaches the command in order' {
        Invoke-PublishCommand -prefix $script:prefix -app $script:app -workingDirectory $script:folder -messagesPath $script:messages | Out-Null
        $tool, $option = $script:prefix
        $expected = @($option, $script:publishCommand, $script:publishAppOption, $script:app, $script:messages) -join ' '
        $script:commands | ForEach-Object { "$($_.Command) $($_.Arguments) $($_.WorkingDirectory)" } | Should -Be "$tool $expected $($script:folder)"
    }
    It 'two options before publish-bdd-results reach the command in order' {
        $first, $second = "--$(Get-Word)", "--$(Get-Word)"
        $script:prefix = @((Get-Word), $first, $second)
        Invoke-PublishCommand -prefix $script:prefix -app $script:app -workingDirectory $script:folder -messagesPath $script:messages | Out-Null
        $expected = @($first, $second, $script:publishCommand, $script:publishAppOption, $script:app, $script:messages) -join ' '
        $script:commands.Arguments | Should -Be $expected
    }
    It 'must-unset: the command runs with GITHUB_RUN_ID removed from its environment' {
        Invoke-PublishCommand -prefix $script:prefix -app $script:app -workingDirectory $script:folder -messagesPath $script:messages | Out-Null
        $script:commands | ForEach-Object { $_.Environment.ContainsKey($script:publishRunIdVariable) -and $null -eq $_.Environment[$script:publishRunIdVariable] } | Should -Be $true
    }
    It 'must-block: a publish line whose arguments never reach the CLI stops the gate' {
        $folder = New-PublishCase
        $script:reachedOutput = $script:controlOutput
        $expected = $script:publishUnreachedFormat -f ($script:prefix -join ' '), $script:publishCommand, ($script:controlOutput -join $script:publishOutputJoin)
        { Invoke-PublishCase $folder } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
    }
    It 'must-block: a command that cannot fail its control stops the gate' {
        $folder = New-PublishCase
        $script:controlOutput = $script:reachedOutput
        $expected = $script:publishBlindControlFormat -f $script:publishAppOption, ($script:reachedOutput -join $script:publishOutputJoin)
        { Invoke-PublishCase $folder } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
    }
    It 'must-block: a workflow with no publish line stops the gate' {
        $folder = New-PublishCase -Line "$(Get-Word) $(Get-Word)"
        $expected = $script:publishNoLineFormat -f $script:publishCommand, $script:publishAppOption, $script:workflow
        { Invoke-PublishCase $folder } | Should -Throw -ExpectedMessage (Get-Escaped $expected)
    }
    It 'must-block: no Cucumber messages stops the gate' {
        $folder = New-PublishCase
        $script:files.Remove((Join-Path $folder $script:messages))
        { Invoke-PublishCase $folder } | Should -Throw -ExpectedMessage (Get-Escaped ($script:publishNoMessagesFormat -f $script:messages, $folder))
    }
    It 'control: a line that reaches the CLI, with a control stopping at usage, passes' {
        $folder = New-PublishCase
        Invoke-PublishCase $folder
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq ($script:publishPassFormat -f ($script:prefix -join ' '), $script:publishAppOption) }
    }
    It 'control: a line naming a package passes the same way' {
        $script:prefix = @((Get-Word), "--$(Get-Word)", "--$(Get-Word)", "$(Get-ScopedName)$($script:nodeScopeMark)$(Get-Version)", '--')
        $folder = New-PublishCase
        Invoke-PublishCase $folder
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq ($script:publishPassFormat -f ($script:prefix -join ' '), $script:publishAppOption) }
    }
}
