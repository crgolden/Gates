#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    $library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $library 'GatePaths.ps1')
    . (Join-Path $library 'GateSettings.ps1')
    . (Join-Path $library 'GateOutput.ps1')
    . (Join-Path $library 'GateConsoleIO.ps1')
    . (Join-Path $library 'GateProcessIO.ps1')
    . (Join-Path $library 'GateVariableIO.ps1')
    . (Join-Path $library 'GateFolderIO.ps1')
    . (Join-Path $library 'GateRunspaceIO.ps1')
    . (Join-Path $library 'GateCommand.ps1')
    . (Join-Path $library 'GateFileIO.ps1')
    . (Join-Path $library 'GateFileWriteIO.ps1')
    . (Join-Path $library 'GateSlot.ps1')
    . (Join-Path $library 'GateScratch.ps1')
    . (Join-Path $library 'GateRecord.ps1')
    . (Join-Path $library 'GateRun.ps1')
    . (Join-Path $library 'GateCarry.ps1')
    . (Join-Path $library 'GatePesterSuites.ps1')
    . (Join-Path $library 'GateSteps.ps1')
    . (Join-Path $library 'GateManifest.ps1')
    . (Join-Path $library 'GateOwner.ps1')
    . (Join-Path $library 'GatePipeIO.ps1')
    . (Join-Path $library 'GateProbeKey.ps1')
    . (Join-Path $library 'GateProbeHost.ps1')
    . (Join-Path $library 'GateProbeClient.ps1')
    . (Join-Path $library 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
    $script:sharedFolder, $null = @($script:probePesterModules | Split-Path -Parent | Where-Object { $_ } | Select-Object -Unique)
    $script:libraryScript = Join-Path $library $script:gateLibraryScript
    $script:repoName = Get-UppercaseToken
    $script:stepName = Get-Word
    $script:repo = Join-Path (Join-Path $TestDrive (Get-Word)) $script:repoName
    $script:origin = Join-Path $TestDrive (Get-Word)
    $script:state = Join-Path $TestDrive (Get-Word)
    $script:fleet = Join-Path $TestDrive (Get-Word)
    $script:machineEnvironment = Join-Path $TestDrive (Get-Word)
    $script:passingScript = "$(Get-Word)$script:powerShellScriptSuffix"
    New-Item -ItemType Directory -Path $script:repo, $script:machineEnvironment | Out-Null
    function Read-GateRecord([string]$Folder, [string]$Repo) {
        @(Get-ChildItem -LiteralPath $Folder -Recurse -File -Filter ($script:gateRecordLeaf -f $Repo, '*') | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json })
    }
    function Invoke-FixtureGit([scriptblock]$Command) {
        $output = & $Command 2>&1
        if ($LASTEXITCODE -ne $script:commandSucceeded) { throw [InvalidOperationException]::new("$output") }
    }
    $author, $email, $message = (Get-Word), "$(Get-Word)@$(Get-Word)", (Get-Word)
    $run = @($script:childPowerShell) + $script:childPowerShellFileArguments + @($script:passingScript)
    $gateScript = @'
param([string]$Only)
Set-StrictMode -Version Latest
$script:repoGateEntryName = '{0}'

& (Join-Path (Split-Path -Parent $env:GATE_LIBRARY) $script:repoGateEntryName) -RepoPath $PSScriptRoot -Only $Only
exit $LASTEXITCODE
'@ -f $script:gateEntryScript
    Set-Content -LiteralPath (Join-Path $script:repo $script:gateScriptName) -Encoding utf8 -Value $gateScript
    $schema, $null = $script:gateManifestSchemas
    Set-Content -LiteralPath (Join-Path $script:repo $script:gateManifestFile) -Encoding utf8 -Value @"
@{
    Schema = $schema
    Repo   = '$script:repoName'
    Steps  = @(
        @{ Name = '$script:stepName'; Run = @('$($run -join "', '")'); Inputs = @('$script:wholeRepoInput') }
    )
}
"@
    Set-Content -LiteralPath (Join-Path $script:repo $script:passingScript) -Encoding utf8 -Value $null
    Set-Content -LiteralPath (Join-Path $script:repo (Get-Word)) -Encoding utf8 -Value (Get-Word)
    Set-Content -LiteralPath $script:fleet -Encoding utf8 -Value (ConvertTo-FixtureJson -InputObject @{
            repos       = @(@{ name = $script:repoName; visibility = Get-UppercaseToken; agentGuide = "$(Get-Word)/$(Get-Word)" })
            machines    = @(@{ name = Get-UppercaseToken })
            privateUrls = @()
        })
    $branch = Get-Word
    Invoke-FixtureGit { git init --quiet --bare -b $branch $script:origin }
    Invoke-FixtureGit { git -C $script:repo init --quiet -b $branch }
    Invoke-FixtureGit { git -C $script:repo config core.fsmonitor false }
    Invoke-FixtureGit { git -C $script:repo config core.autocrlf false }
    Invoke-FixtureGit { git -C $script:repo config user.name $author }
    Invoke-FixtureGit { git -C $script:repo config user.email $email }
    Invoke-FixtureGit { git -C $script:repo add --all }
    Invoke-FixtureGit { git -C $script:repo commit --quiet -m $message }
    Invoke-FixtureGit { git -C $script:repo remote add origin $script:origin }
    Invoke-FixtureGit { git -C $script:repo push --quiet origin $branch }
    Invoke-FixtureGit { git -C $script:repo remote set-head origin $branch }
    Set-Content -LiteralPath (Join-Path $script:repo (Get-Word)) -Encoding utf8 -Value (Get-Word)
}

AfterAll {
    Remove-GateFixtureTree -Path $script:origin
    Remove-GateFixtureTree -Path (Split-Path -Parent $script:repo)
}

Describe 'A manifest repo''s gate.ps1 through the gate library' {
    BeforeAll {
        function Invoke-FixtureGate([string[]]$Arguments = @(), [string]$Library = $script:libraryScript, [hashtable]$Owner = @{}) {
            $environment = @{
                GATE_LIBRARY                = $Library
                GATE_STATE_ROOT             = $script:state
                GATE_FLEET_MANIFEST         = $script:fleet
                GATE_ENVIRONMENT_DIRECTORY  = $script:machineEnvironment
                GATE_SLOT_TOKEN             = $null
                GATE_OWNER_VARIABLE         = $null
                GATE_QUEUE_COMMAND          = $null
                GATE_OWNER_PROCESS_VARIABLE = $null
                GATE_RUN_KIND               = $null
            }
            foreach ($name in $Owner.Keys) { $environment[$name] = $Owner[$name] }
            Use-GateVariable -Environment $environment -Body {
                Invoke-GateCommandWithError -Command $script:childPowerShell -Arguments ($script:childPowerShellFileArguments + @(Join-Path $script:repo $script:gateScriptName) + $Arguments)
            }
        }
    }
    It 'must-fail: a probe through gate.ps1 that finds no test to run exits non-zero and says so' {
        $only = "$(Get-Word)$script:pesterSuiteSuffix$script:probeTestSeparator$(Get-Word)"
        $result = Invoke-FixtureGate -Arguments @($script:onlyOption, $only)
        $text = $result.Output -join [Environment]::NewLine
        $result.ExitCode | Should -Not -Be $script:commandSucceeded -Because $text
        $text.Contains(($script:probeNoTargetLine -f $null)) | Should -BeTrue -Because $text
        $text.Contains($script:probeStartPhase) | Should -BeTrue -Because $text
    }
    It 'must-relay: a session''s probe through gate.ps1 runs in the session''s probe host, which relays its lines and its exit code, then leaves once its owner''s process exits' {
        $copy = Join-Path $TestDrive (Get-Word)
        New-Item -ItemType Directory -Path $copy | Out-Null
        Get-ChildItem -LiteralPath $library -File | Copy-Item -Destination $copy
        Copy-Item -LiteralPath (Join-Path $library $script:sharedFolder) -Destination $copy -Recurse
        $ownerScript = Join-Path $TestDrive "$(Get-Word)$script:powerShellScriptSuffix"
        Set-Content -LiteralPath $ownerScript -Encoding utf8 -Value @'
$null = [Console]::In.ReadLine()
'@
        $ownerStart = [Diagnostics.ProcessStartInfo]::new($script:childPowerShell)
        foreach ($argument in @($script:childPowerShellFileArguments) + @($ownerScript)) { $ownerStart.ArgumentList.Add($argument) }
        $ownerStart.RedirectStandardInput = $true
        $ownerProcess = [Diagnostics.Process]::Start($ownerStart)
        $ownerVariable, $processVariable, $owner = (Get-UppercaseToken), (Get-UppercaseToken), (Get-Word)
        try {
            $only = "$(Get-Word)$script:pesterSuiteSuffix$script:probeTestSeparator$(Get-Word)"
            $result = Invoke-FixtureGate -Arguments @($script:onlyOption, $only) -Library (Join-Path $copy $script:gateLibraryScript) -Owner @{ GATE_OWNER_VARIABLE = $ownerVariable; $ownerVariable = $owner; GATE_OWNER_PROCESS_VARIABLE = $processVariable; $processVariable = "$($ownerProcess.Id)" }
            $recordPath = Use-GateVariable -Environment @{ GATE_STATE_ROOT = $script:state } -Body { Get-ProbeHostRecordPath -Owner $owner -LibraryRoot $copy }
            $hostRecord = Get-Content -LiteralPath $recordPath -Raw | ConvertFrom-Json -AsHashtable
            $probeHost = Get-Process -Id $hostRecord[$script:probeHostRecordPid]
        }
        finally { $ownerProcess.StandardInput.Close() }
        $text = $result.Output -join [Environment]::NewLine
        $result.ExitCode | Should -Not -Be $script:commandSucceeded -Because $text
        $text.Contains(($script:probeNoTargetLine -f $null)) | Should -BeTrue -Because $text
        $text.Contains($script:probeClientStartPhase) | Should -BeTrue -Because $text
        $text.Contains($script:probeClientLoadPhase) | Should -BeTrue -Because $text
        $text.Contains($script:probeHostStartedPhase) | Should -BeTrue -Because $text
        $text.Contains($script:probeHostTakeUpPhase) | Should -BeTrue -Because $text
        $text.Contains($script:probeStartPhase) | Should -BeFalse -Because $text
        $probeHost.WaitForExit()
        $probeHost.HasExited | Should -BeTrue
    }
    It 'must-wire: gate.ps1 runs the manifest''s steps through Invoke-RepoGate and records a PASSED verdict with each step''s row' {
        $result = Invoke-FixtureGate
        $text = $result.Output -join [Environment]::NewLine
        $records = Read-GateRecord -Folder $script:state -Repo $script:repoName
        $rows = @($records.steps | Where-Object { $_.name -eq $script:stepName })
        $passed = $script:gateVerdictLine -f $script:gateLabel, $script:gatePassedVerdict
        $record, $more = $records
        $result.ExitCode | Should -Be $script:commandSucceeded -Because $text
        $text.Contains($passed) | Should -BeTrue -Because $text
        $more | Should -BeNullOrEmpty
        $record.verdict | Should -Be $script:gatePassedVerdict
        $rows.verdict | Should -Be @($script:gatePassVerdict)
    }
}
