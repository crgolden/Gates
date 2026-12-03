#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommand.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateScratch.ps1')
    $script:libraryScript = Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCommon.ps1'
    $script:repoName = "App$((New-Guid).ToString('N').Substring(0, 8))"
    $script:stepName = "Wiring step $((New-Guid).ToString('N').Substring(0, 8))"
    $script:repo = Join-Path (Join-Path $TestDrive 'workspace') $script:repoName
    $script:origin = Join-Path $TestDrive 'origin.git'
    $script:state = Join-Path $TestDrive 'state'
    $script:fleet = Join-Path $TestDrive 'fleet.json'
    $script:machineEnvironment = Join-Path $TestDrive 'environment'
    New-Item -ItemType Directory -Path $script:repo, $script:machineEnvironment | Out-Null
    function Read-GateRecord([string]$Folder, [string]$Repo) {
        @(Get-ChildItem -LiteralPath $Folder -Recurse -File -Filter "$Repo.*.last.json" | ForEach-Object { Get-Content -LiteralPath $_.FullName -Raw | ConvertFrom-Json })
    }
    function Invoke-FixtureGit([string[]]$Arguments) {
        $output = & git -c user.name=gate-wiring -c user.email=gate-wiring@example.invalid -c core.autocrlf=false -c core.fsmonitor=false @Arguments 2>&1
        if ($LASTEXITCODE -ne 0) { throw "git $($Arguments -join ' ') exited $LASTEXITCODE`: $output" }
    }
    Set-Content -LiteralPath (Join-Path $script:repo 'gate.ps1') -Encoding utf8 -Value @'
param([string]$Only)
& (Join-Path (Split-Path -Parent $env:GATE_LIBRARY) 'Invoke-RepoGate.ps1') -RepoPath $PSScriptRoot -Only $Only
exit $LASTEXITCODE
'@
    Set-Content -LiteralPath (Join-Path $script:repo 'gate.steps.psd1') -Encoding utf8 -Value @"
@{
    Schema = 1
    Repo   = '$script:repoName'
    Steps  = @(
        @{ Name = '$script:stepName'; Run = @('pwsh', '-NoProfile', '-Command', 'exit 0'); Inputs = @('*') }
    )
}
"@
    Set-Content -LiteralPath (Join-Path $script:repo 'notes.txt') -Encoding utf8 -Value (New-Guid).Guid
    Set-Content -LiteralPath $script:fleet -Encoding utf8 -Value (@{
            repos       = @(@{ name = $script:repoName; visibility = 'PRIVATE'; agentGuide = "Guides$((New-Guid).ToString('N').Substring(0, 6))/$script:repoName.md" })
            machines    = @(@{ name = "HOST$((New-Guid).ToString('N').Substring(0, 6))" })
            privateUrls = @()
        } | ConvertTo-Json -Depth 4)
    Invoke-FixtureGit -Arguments @('init', '--quiet', '--bare', '--initial-branch=main', $script:origin)
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'init', '--quiet', '--initial-branch=main')
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'config', 'core.fsmonitor', 'false')
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'config', 'core.autocrlf', 'false')
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'add', '--all')
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'commit', '--quiet', '-m', 'fixture')
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'remote', 'add', 'origin', $script:origin)
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'push', '--quiet', 'origin', 'main')
    Invoke-FixtureGit -Arguments @('-C', $script:repo, 'remote', 'set-head', 'origin', 'main')
    Set-Content -LiteralPath (Join-Path $script:repo 'pending.txt') -Encoding utf8 -Value (New-Guid).Guid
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
            CRGOLDEN_GATE_SLOT_TOKEN    = $null
            GATE_OWNER_VARIABLE         = $null
            GATE_OWNER_PROCESS_VARIABLE = $null
            GATE_RUN_KIND               = $null
        }
        $result = Use-GateVariable -Environment $environment -Body {
            Invoke-GateCommandWithError -Command 'pwsh' -Arguments @('-NoProfile', '-File', (Join-Path $script:repo 'gate.ps1'))
        }
        $text = $result.Output -join "`n"
        $records = Read-GateRecord -Folder $script:state -Repo $script:repoName
        $rows = @($records.steps | Where-Object { $_.name -eq $script:stepName })
        @($result.ExitCode, $text.Contains('GATE: PASSED'), $records.Count, ($records.verdict -join ','), ($rows.verdict -join ',')) | Should -Be @(0, $true, 1, 'PASSED', 'PASS') -Because $text
    }
}
