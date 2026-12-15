#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    $library = Split-Path -Parent $PSScriptRoot
    . (Join-Path $library 'GateOutput.ps1')
    . (Join-Path $library 'GateConsoleIO.ps1')
    . (Join-Path $library 'GateProcessIO.ps1')
    . (Join-Path $library 'GateCommand.ps1')
    . (Join-Path $library 'GateFileIO.ps1')
    . (Join-Path $library 'GateScratch.ps1')
    . (Join-Path $library 'GateRecord.ps1')
    . (Join-Path $library 'GateRun.ps1')
    . (Join-Path $library 'GateCarry.ps1')
    . (Join-Path $library 'GatePesterSuites.ps1')
    . (Join-Path $library 'GateSteps.ps1')
    . (Join-Path $library 'GateManifest.ps1')
    . (Join-Path $library 'Testing\Generated.ps1')
    function Get-Word { Get-LowercaseToken }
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
    It 'must-wire: gate.ps1 runs the manifest''s steps through Invoke-RepoGate and records a PASSED verdict with each step''s row' {
        $environment = @{
            GATE_LIBRARY                = $script:libraryScript
            GATE_STATE_ROOT             = $script:state
            GATE_FLEET_MANIFEST         = $script:fleet
            GATE_ENVIRONMENT_DIRECTORY  = $script:machineEnvironment
            GATE_SLOT_TOKEN             = $null
            GATE_OWNER_VARIABLE         = $null
            GATE_OWNER_PROCESS_VARIABLE = $null
            GATE_RUN_KIND               = $null
        }
        $result = Use-GateVariable -Environment $environment -Body {
            Invoke-GateCommandWithError -Command $script:childPowerShell -Arguments ($script:childPowerShellFileArguments + @(Join-Path $script:repo $script:gateScriptName))
        }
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
