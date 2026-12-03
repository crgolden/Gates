#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    Mock Get-GateRepoFile { throw 'Get-GateRepoFile is an adapter, which a unit test replaces' }
    Mock Read-GateFileText { throw 'Read-GateFileText is an adapter, which a unit test replaces' }
    function Get-VerdictFixture {
        [OutputType([hashtable])]
        param([string]$Verdict = 'PASS', [string]$Fingerprint = 'now', [string]$At = '2026-10-29T10:00:00Z')
        @{ verdict = $Verdict; fingerprint = $Fingerprint; modules = @(); at = $At }
    }
}

Describe 'Get-CarriedVerdict' {
    BeforeEach {
        Mock Get-StepFingerprint { 'now' }
        $script:gateVerdicts = @{}
    }

    It 'carries the checkout''s own PASS on the inputs as they are now' {
        $script:gateVerdicts['Step'] = Get-VerdictFixture
        (Get-CarriedVerdict 'Step').fingerprint | Should -Be 'now'
    }
    It 'carries nothing when the own PASS was on other inputs' {
        $script:gateVerdicts['Step'] = Get-VerdictFixture -Fingerprint 'before'
        Get-CarriedVerdict 'Step' | Should -BeNullOrEmpty
    }
    It 'carries nothing from its own FAIL on the inputs as they are now' {
        $script:gateVerdicts['Step'] = Get-VerdictFixture -Verdict 'FAIL'
        Get-CarriedVerdict 'Step' | Should -BeNullOrEmpty
    }
    It 'carries nothing from a verdict saved before steps recorded their modules' {
        $verdict = Get-VerdictFixture
        $verdict.Remove('modules')
        $script:gateVerdicts['Step'] = $verdict
        Get-CarriedVerdict 'Step' | Should -BeNullOrEmpty
    }
}

Describe 'Get-RecordedModuleList' {
    It 'returns the modules a verdict recorded' {
        Get-RecordedModuleList -verdict @{ modules = @('GateTrx.ps1') } | Should -Be @('GateTrx.ps1')
    }
    It 'returns an empty list for a step that called none' {
        $modules = Get-RecordedModuleList -verdict @{ modules = @() }
        $null -eq $modules | Should -BeFalse
        @($modules).Count | Should -Be 0
    }
    It 'returns null for a verdict saved before steps recorded them' {
        Get-RecordedModuleList -verdict @{ verdict = 'PASS' } | Should -BeNullOrEmpty
    }
}

Describe 'Carrying on the real step fingerprint' {
    BeforeAll {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
        function Write-GateStateFile([string]$path, [string]$json) { }
        $script:modules = [string[]]@('GateFixtureModule.ps1')
        function Reset-Carry {
            [CmdletBinding(SupportsShouldProcess)]
            param([hashtable]$Manifest)
            if ($PSCmdlet.ShouldProcess('carry state', 'Reset')) {
                $script:gateCatalogToolFiles = [ordered]@{}
                $script:gateStepInputs = @{}
                Register-StepInput 'First step' @('src/*')
                $script:gateManifest = [ordered]@{}
                foreach ($key in ($Manifest.Keys | Sort-Object)) { $script:gateManifest[$key] = $Manifest[$key] }
                $script:gateToolHashes = [ordered]@{ 'GateFixtureModule.ps1' = 'exit-v1'; 'GateFixtureIO.ps1' = 'io-v1'; 'GateUncalled.ps1' = 'uncalled-v1' }
                $script:gateVerdicts = @{}
                $script:gatePreviousManifest = $null
                $script:gatePreviousToolHashes = $null
                $script:gateRepoName = 'repo'
            }
        }
        function Get-PassFixture {
            [OutputType([hashtable])]
            param([string]$At, [AllowNull()][string[]]$Using = $script:modules)
            $verdict = @{ verdict = 'PASS'; fingerprint = (Get-StepFingerprint -Name 'First step' -modules $Using); at = $At }
            if ($null -ne $Using) { $verdict['modules'] = $Using }
            return $verdict
        }
    }

    Context 'its own PASS' {
        BeforeEach {
            Reset-Carry @{ 'src/code.cs' = 'A'; 'docs/notes.txt' = 'N' }
            $script:gateVerdicts['First step'] = Get-PassFixture '2026-01-01T00:00:00Z'
        }
        It 'carries on these exact inputs' {
            Get-CarriedVerdict 'First step' | Should -Not -BeNullOrEmpty
        }
        It 'still carries after an edit outside the step''s patterns' {
            $script:gateManifest['docs/notes.txt'] = 'N2'
            Get-CarriedVerdict 'First step' | Should -Not -BeNullOrEmpty
        }
        It 'is owed after an edit inside its patterns' {
            $script:gateManifest['src/code.cs'] = 'B'
            Get-CarriedVerdict 'First step' | Should -BeNullOrEmpty
        }
        It 'is owed after an edit to a module the step called' {
            $script:gateToolHashes['GateFixtureModule.ps1'] = 'exit-v2'
            Get-CarriedVerdict 'First step' | Should -BeNullOrEmpty
        }
        It 'must-owe: an edit to an adapter of the library, which no step records calling' {
            $script:gateToolHashes['GateFixtureIO.ps1'] = 'io-v2'
            Get-CarriedVerdict 'First step' | Should -BeNullOrEmpty
        }
        It 'control: still carries after an edit to a library module that is no adapter and that the step never called' {
            $script:gateToolHashes['GateUncalled.ps1'] = 'uncalled-v2'
            Get-CarriedVerdict 'First step' | Should -Not -BeNullOrEmpty
        }
    }

    Context 'the modules a PASS recorded' {
        BeforeEach { Reset-Carry @{ 'src/code.cs' = 'A' } }
        It 'carries nothing from a PASS saved before verdicts named their modules' {
            $script:gateVerdicts['First step'] = Get-PassFixture '2026-01-01T00:00:00Z' $null
            Get-CarriedVerdict 'First step' | Should -BeNullOrEmpty
        }
        It 'carries a PASS that called no module (an empty list)' {
            $script:gateVerdicts['First step'] = Get-PassFixture '2026-01-01T00:00:00Z' ([string[]]@())
            Get-CarriedVerdict 'First step' | Should -Not -BeNullOrEmpty
        }
    }

    Context 'Get-StepCarryDecision' {
        It 'owes a step with no PASS anywhere for that reason' {
            Reset-Carry @{ 'src/code.cs' = 'A' }
            $decision = Get-StepCarryDecision 'First step'
            $decision.decision | Should -BeExactly 'owed'
            $decision.reason | Should -BeExactly 'no PASS recorded for it'
        }
        It 'must-not-blame: a step with no PASS anywhere lists no changed input, however the inputs moved' {
            Reset-Carry @{ 'src/code.cs' = 'A' }
            $script:gatePreviousManifest = @{ 'src/code.cs' = 'A0' }
            $decision = Get-StepCarryDecision 'First step'
            $decision.Contains('changedInputs') | Should -BeFalse
            Format-CarryDecision $decision | Should -BeExactly 'no PASS recorded for it'
        }
        It 'names its own last FAIL as the reason, not changed inputs' {
            Reset-Carry @{ 'src/code.cs' = 'A' }
            $script:gateVerdicts['First step'] = @{ verdict = 'FAIL'; fingerprint = 'x'; modules = $script:modules; at = '2026-01-01T00:00:00Z' }
            (Get-StepCarryDecision 'First step').reason | Should -BeExactly 'its own last verdict was FAIL'
        }
        It 'names every input changed since the previous run against an own PASS on other inputs' {
            Reset-Carry @{ 'src/code.cs' = 'A'; 'src/other.cs' = 'O' }
            $script:gatePreviousManifest = @{ 'src/code.cs' = 'A0'; 'src/other.cs' = 'O0' }
            $script:gateVerdicts['First step'] = @{ verdict = 'PASS'; fingerprint = 'stale'; modules = $script:modules; at = '2026-01-01T00:00:00Z' }
            (Get-StepCarryDecision 'First step').changedInputs -join ',' | Should -BeExactly 'src/code.cs (changed),src/other.cs (changed)'
        }
        It 'control: an owed step whose saved PASS carries no time is still judged' {
            Reset-Carry @{ 'src/code.cs' = 'A' }
            $script:gatePreviousManifest = @{ 'src/code.cs' = 'A0' }
            $script:gateVerdicts['First step'] = @{ verdict = 'PASS'; fingerprint = 'stale'; modules = $script:modules }
            Format-CarryDecision (Get-StepCarryDecision 'First step') | Should -BeExactly 'its inputs changed since its PASS: src/code.cs (changed)'
        }
        It 'must-name: an input the checkout lost since its PASS is listed removed' {
            Reset-Carry @{ 'src/code.cs' = 'A' }
            $script:gatePreviousManifest = @{ 'src/code.cs' = 'A'; 'src/lost.cs' = 'L' }
            $script:gateVerdicts['First step'] = @{ verdict = 'PASS'; fingerprint = 'stale'; modules = $script:modules; at = '2026-01-01T00:00:00Z' }
            (Get-StepCarryDecision 'First step').changedInputs -join ',' | Should -BeExactly 'src/lost.cs (removed)'
        }
        It 'must-name: an input new since its PASS is listed added' {
            Reset-Carry @{ 'src/code.cs' = 'A'; 'src/new.cs' = 'N' }
            $script:gatePreviousManifest = @{ 'src/code.cs' = 'A' }
            $script:gateVerdicts['First step'] = @{ verdict = 'PASS'; fingerprint = 'stale'; modules = $script:modules; at = '2026-01-01T00:00:00Z' }
            (Get-StepCarryDecision 'First step').changedInputs -join ',' | Should -BeExactly 'src/new.cs (added)'
        }
    }

    Context 'Get-GateDrift' {
        BeforeEach {
            Reset-Carry @{ 'src/code.cs' = 'A'; 'docs/notes.txt' = 'N' }
            $script:gateVerdictsFile = 'C:\w\state\repo.json'
            $script:gateRepoPath = 'C:\w\App'
            $script:gateVerdicts['First step'] = Get-PassFixture '2026-01-01T00:00:00Z'
            $script:gateFingerprint = Get-GateFingerprint -repoPath $script:gateRepoPath -manifest $script:gateManifest -tools $script:gateToolHashes
            $script:manifestNow = [ordered]@{}
            foreach ($key in $script:gateManifest.Keys) { $script:manifestNow[$key] = $script:gateManifest[$key] }
            Mock Get-GateManifest { $script:manifestNow }
            Mock Get-GateToolManifest { $script:gateToolHashes }
        }
        It 'control: a tree that did not move while the gate ran is no drift' {
            Get-GateDrift | Should -BeNullOrEmpty
        }
        It 'must-spare: a drift outside a step''s inputs names no step' {
            $script:manifestNow['docs/notes.txt'] = 'N2'
            @((Get-GateDrift).Steps).Count | Should -Be 0
        }
        It 'must-revoke: a drift inside a step''s inputs names that step' {
            $script:manifestNow['src/code.cs'] = 'B'
            @((Get-GateDrift).Steps) | Should -Be @('First step')
        }
        It 'control: a verdict that was not on the tree the gate started from is not named' {
            $script:gateVerdicts['First step'].fingerprint = 'other'
            $script:manifestNow['src/code.cs'] = 'B'
            @((Get-GateDrift).Steps).Count | Should -Be 0
        }
        It 'control: a gate that keeps no verdicts file reads no drift' {
            $script:gateVerdictsFile = $null
            $script:manifestNow['src/code.cs'] = 'B'
            Get-GateDrift | Should -BeNullOrEmpty
        }
    }
}

Describe 'Get-GateManifest' {
    BeforeEach {
        $script:listed = @()
        Mock Get-GateRepoFile { $script:listed }
        Mock Test-GateFile { $Path -notlike '*gone*' }
        Mock Get-GateFileHash { "hash of $Path" }
    }
    It 'must-list: every file git lists, tracked or not, in ordinal order with its hash' {
        $script:listed = @('src/c.cs', 'src/B.cs', 'src/a.cs')
        $manifest = Get-GateManifest 'C:\w\App'
        @($manifest.Keys) | Should -Be @('src/B.cs', 'src/a.cs', 'src/c.cs')
        $manifest['src/a.cs'] | Should -BeExactly "hash of $(Join-Path 'C:\w\App' 'src/a.cs')"
    }
    It 'must-skip: markdown, the workflow folder and the gate''s own leftovers are no input' {
        $script:listed = @('src/a.cs', 'docs/notes.MD', '.github/ci.yml', 'StrykerOutput/report.json', 'app/.sonarqube/out.xml')
        @((Get-GateManifest 'C:\w\App').Keys) | Should -Be @('src/a.cs')
    }
    It 'control: a listed file that is no longer on disk is no input' {
        $script:listed = @('src/a.cs', 'src/gone.cs')
        @((Get-GateManifest 'C:\w\App').Keys) | Should -Be @('src/a.cs')
    }
}

Describe 'Format-CarryDecision' {
    It 'must-name: a carried decision names the PASS it carries' {
        $at = (New-Guid).Guid
        Format-CarryDecision @{ decision = 'carried'; passedAt = $at } | Should -BeExactly "carries the PASS of $at"
    }
    It 'must-name: an owed decision lists its changed inputs after its reason, the rest counted' {
        $reason = (New-Guid).Guid
        $changed = @(1..($script:gateCarryChangedInputsShown + 2) | ForEach-Object { (New-Guid).Guid })
        $text = Format-CarryDecision @{ decision = 'owed'; reason = $reason; changedInputs = $changed }
        $text | Should -BeLike "${reason}: $($changed[0])*"
        $text | Should -BeLike '* and 2 more'
    }
    It 'control: an owed decision with no changed input is its reason alone' {
        $reason = (New-Guid).Guid
        Format-CarryDecision @{ decision = 'owed'; reason = $reason } | Should -BeExactly $reason
    }
}

Describe 'Get-GateToolManifest and Get-GateFingerprint' {
    BeforeEach {
        $script:gateLibraryRoot = 'C:\w\library'
        $script:widget = Join-Path $script:gateLibraryRoot 'GateWidget.ps1'
        $script:libraryFiles = @{ $script:widget = (New-Guid).Guid; (Join-Path $script:gateLibraryRoot 'CodeStyle/Catalog.ps1') = (New-Guid).Guid }
        $script:gateCatalogToolFiles = @{ 'Code-style catalog' = @('CodeStyle/Catalog.ps1', 'CodeStyle/Missing.ps1') }
        Mock Get-GateChildFile { }
        Mock Get-GateChildFile { $script:widget } -ParameterFilter { $Path -eq 'C:\w\library' -and $Filter -eq 'Gate*.ps1' }
        Mock Test-GateFile { $script:libraryFiles.ContainsKey($Path) }
        Mock Get-GateFileHash { $script:libraryFiles[$Path] }
    }
    It 'must-hash: every Gate module and every catalog file that exists' {
        @((Get-GateToolManifest).Keys) | Should -Be @('CodeStyle/Catalog.ps1', 'GateWidget.ps1')
    }
    It 'must-change: an edit to a library file changes the fingerprint' {
        $manifest = [ordered]@{ 'src/code.cs' = (New-Guid).Guid }
        $before = Get-GateFingerprint -repoPath 'C:\w\App' -manifest $manifest
        $script:libraryFiles[$script:widget] = (New-Guid).Guid
        Get-GateFingerprint -repoPath 'C:\w\App' -manifest $manifest | Should -Not -Be $before
    }
    It 'control: the same inputs give the same fingerprint' {
        $manifest = [ordered]@{ 'src/code.cs' = (New-Guid).Guid }
        Get-GateFingerprint -repoPath 'C:\w\App' -manifest $manifest | Should -Be (Get-GateFingerprint -repoPath 'C:\w\App' -manifest $manifest)
    }
}

Describe 'Save-StepVerdict and Revoke-StepVerdict' {
    BeforeAll {
        function Write-GateStateFile([string]$path, [string]$json) { }
    }
    BeforeEach {
        Mock Write-GateStateFile { }
        Mock Publish-GateLine { }
        Mock Get-StepFingerprint { 'now' }
        $script:gateVerdicts = @{}
        $script:gateUsedModules = @()
    }
    It 'must-save: a verdict is kept with its fingerprint and written' {
        $script:gateVerdictsFile = Join-Path $TestDrive 'verdicts.json'
        Save-StepVerdict -Name 'First step' -verdict 'PASS'
        $script:gateVerdicts['First step'].fingerprint | Should -BeExactly 'now'
        Should -Invoke Write-GateStateFile -Times 1 -Exactly
    }
    It 'control: with no verdicts file nothing is kept or written' {
        $script:gateVerdictsFile = $null
        Save-StepVerdict -Name 'First step' -verdict 'PASS'
        $script:gateVerdicts.Count | Should -Be 0
        Should -Invoke Write-GateStateFile -Times 0 -Exactly
    }
    It 'must-revoke: every named verdict is removed, written once and counted' {
        $script:gateVerdictsFile = Join-Path $TestDrive 'verdicts.json'
        $script:gateVerdicts = @{ 'First step' = @{ verdict = 'PASS' }; 'Second step' = @{ verdict = 'PASS' }; 'Kept' = @{ verdict = 'PASS' } }
        'First step', 'Second step' | Revoke-StepVerdict
        @($script:gateVerdicts.Keys) | Should -Be @('Kept')
        Should -Invoke Write-GateStateFile -Times 1 -Exactly
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*: 2 step verdict(s)*' }
    }
}
