#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateGitIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Moment { [DateTimeOffset]::UtcNow.AddMinutes(-(Get-GeneratedNumber)).ToString($script:gateMomentFormat) }
    function Get-OrdinalOrder([string[]]$Items) {
        $sorted = [string[]]$Items.Clone()
        [Array]::Sort($sorted, [StringComparer]::Ordinal)
        $sorted
    }
    function Get-VerdictFixture {
        [OutputType([hashtable])]
        param($Verdict = $script:gatePassVerdict, $Fingerprint = $script:now, [AllowNull()][string[]]$Modules = @())
        ConvertTo-StepVerdict -Verdict $Verdict -Fingerprint $Fingerprint -Modules $Modules -At (Get-Moment)
    }
    $script:now = Get-Word
}

Describe 'Get-CarriedVerdict' {
    BeforeAll {
        Mock Get-StepFingerprint { $script:now }
    }
    BeforeEach {
        $script:gateVerdicts = @{}
        $script:step = Get-Name
    }

    It 'carries the checkout''s own PASS on the inputs as they are now' {
        $script:gateVerdicts[$script:step] = Get-VerdictFixture
        (Get-CarriedVerdict $script:step).fingerprint | Should -Be $script:now
    }
    It 'carries nothing when the own PASS was on other inputs' {
        $script:gateVerdicts[$script:step] = Get-VerdictFixture -Fingerprint (Get-Word)
        Get-CarriedVerdict $script:step | Should -BeNullOrEmpty
    }
    It 'carries nothing from its own FAIL on the inputs as they are now' {
        $script:gateVerdicts[$script:step] = Get-VerdictFixture -Verdict $script:gateFailVerdict
        Get-CarriedVerdict $script:step | Should -BeNullOrEmpty
    }
    It 'carries nothing from a verdict saved before steps recorded their modules' {
        $script:gateVerdicts[$script:step] = Get-VerdictFixture -Modules $null
        Get-CarriedVerdict $script:step | Should -BeNullOrEmpty
    }
    It 'carries nothing from a PASS another library saved with no fingerprint' {
        $script:gateVerdicts[$script:step] = Get-VerdictFixture -Fingerprint $null
        Get-CarriedVerdict $script:step | Should -BeNullOrEmpty
    }
    It 'carries nothing for a step with no verdict' {
        Get-CarriedVerdict $script:step | Should -BeNullOrEmpty
    }
}

Describe 'ConvertTo-StepVerdictTable' {
    It 'must-complete: an entry saved without a key reads that key as null' {
        $step = Get-Name
        $table = ConvertTo-StepVerdictTable -Parsed @{ $step = @{ $script:verdictVerdictKey = $script:gatePassVerdict } }
        $table[$step][$script:verdictVerdictKey] | Should -BeExactly $script:gatePassVerdict
        $table[$step][$script:verdictModulesKey] | Should -BeNullOrEmpty
        $table[$step][$script:verdictFingerprintKey] | Should -BeNullOrEmpty
        $table[$step][$script:verdictAtKey] | Should -BeNullOrEmpty
    }
    It 'must-keep: every recorded value of a full entry' {
        $step = Get-Name
        $saved = Get-VerdictFixture -Modules @(Get-Name)
        $table = ConvertTo-StepVerdictTable -Parsed @{ $step = $saved }
        $table[$step][$script:verdictVerdictKey] | Should -BeExactly $saved[$script:verdictVerdictKey]
        $table[$step][$script:verdictFingerprintKey] | Should -BeExactly $saved[$script:verdictFingerprintKey]
        $table[$step][$script:verdictModulesKey] | Should -BeExactly $saved[$script:verdictModulesKey]
        $table[$step][$script:verdictAtKey] | Should -BeExactly $saved[$script:verdictAtKey]
    }
    It 'must-drop: an entry that is no table' {
        ConvertTo-StepVerdictTable -Parsed @{ (Get-Name) = Get-Word } | Should -BeNullOrEmpty
    }
    It 'control: a document that is no table reads as no verdicts' {
        ConvertTo-StepVerdictTable -Parsed (Get-Word) | Should -BeNullOrEmpty
    }
}

Describe 'Get-RecordedModuleList' {
    It 'returns the modules a verdict recorded' {
        $module = "$(Get-Name)$($script:gateAdapterSuffix)"
        Get-RecordedModuleList -verdict (Get-VerdictFixture -Modules @($module)) | Should -Be @($module)
    }
    It 'returns an empty list for a step that called none' {
        $modules = Get-RecordedModuleList -verdict (Get-VerdictFixture)
        $null -eq $modules | Should -BeFalse
        @($modules) | Should -BeNullOrEmpty
    }
    It 'returns null for a verdict saved before steps recorded them' {
        Get-RecordedModuleList -verdict (Get-VerdictFixture -Modules $null) | Should -BeNullOrEmpty
    }
    It 'returns null for a step with no verdict' {
        Get-RecordedModuleList -verdict $null | Should -BeNullOrEmpty
    }
}

Describe 'Carrying on the real step fingerprint' {
    BeforeAll {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCarry.ps1')
        function Write-GateStateFile([string]$path, [string]$json) { }
        $script:sourceFolder = Get-Word
        $script:called = "$(Get-Name)$($script:powerShellScriptExtension)"
        $script:adapter = "$(Get-Name)$($script:gateAdapterSuffix)"
        $script:uncalled = "$(Get-Name)$($script:powerShellScriptExtension)"
        $script:modules = [string[]]@($script:called)
        $script:carryStep = Get-Name
        function Get-SourceFile { "$($script:sourceFolder)/$(Get-Word)$($script:csharpSourceExtension)" }
        function Get-OtherFile { "$(Get-Word)/$(Get-Word).$(Get-Word)" }
        function Reset-Carry {
            [CmdletBinding(SupportsShouldProcess)]
            param([Collections.IDictionary]$Manifest)
            if ($PSCmdlet.ShouldProcess($script:carryStep)) {
                $script:gateCatalogToolFiles = [ordered]@{}
                $script:gateStepInputs = @{}
                Register-StepInput $script:carryStep @("$($script:sourceFolder)/$($script:gateEveryInput)")
                $script:gateManifest = [ordered]@{}
                foreach ($key in ($Manifest.Keys | Sort-Object)) { $script:gateManifest[$key] = $Manifest[$key] }
                $script:gateToolHashes = [ordered]@{ $script:called = (Get-Word); $script:adapter = (Get-Word); $script:uncalled = (Get-Word) }
                $script:gateVerdicts = @{}
                $script:gatePreviousManifest = $null
                $script:gatePreviousToolHashes = $null
                $script:gateRepoName = Get-Name
            }
        }
        function Get-PassFixture {
            [OutputType([hashtable])]
            param([AllowNull()][string[]]$Using = $script:modules)
            ConvertTo-StepVerdict -Verdict $script:gatePassVerdict -Fingerprint (Get-StepFingerprint -Name $script:carryStep -modules $Using) -Modules $Using -At (Get-Moment)
        }
        function Get-StalePass { ConvertTo-StepVerdict -Verdict $script:gatePassVerdict -Fingerprint (Get-Word) -Modules $script:modules -At (Get-Moment) }
        function Get-RecordedPass([Collections.IDictionary]$Inputs) {
            $pass = Get-StalePass
            $pass[$script:verdictInputsKey] = $Inputs
            $pass[$script:verdictToolInputsKey] = Get-StepToolHash -Name $script:carryStep -modules $script:modules
            $pass
        }
        function Get-Changed([string]$Path, [string]$Kind = $script:gateInputChanged) { $script:gateChangedInputFormat -f $Path, $Kind }
    }

    Context 'its own PASS' {
        BeforeEach {
            $script:source = Get-SourceFile
            $script:other = Get-OtherFile
            Reset-Carry @{ $script:source = (Get-Word); $script:other = (Get-Word) }
            $script:gateVerdicts[$script:carryStep] = Get-PassFixture
        }
        It 'carries on these exact inputs' {
            Get-CarriedVerdict $script:carryStep | Should -Not -BeNullOrEmpty
        }
        It 'still carries after an edit outside the step''s patterns' {
            $script:gateManifest[$script:other] = Get-Word
            Get-CarriedVerdict $script:carryStep | Should -Not -BeNullOrEmpty
        }
        It 'is owed after an edit inside its patterns' {
            $script:gateManifest[$script:source] = Get-Word
            Get-CarriedVerdict $script:carryStep | Should -BeNullOrEmpty
        }
        It 'is owed after an edit to a module the step called' {
            $script:gateToolHashes[$script:called] = Get-Word
            Get-CarriedVerdict $script:carryStep | Should -BeNullOrEmpty
        }
        It 'must-owe: an edit to an adapter of the library, which no step records calling' {
            $script:gateToolHashes[$script:adapter] = Get-Word
            Get-CarriedVerdict $script:carryStep | Should -BeNullOrEmpty
        }
        It 'control: still carries after an edit to a library module that is no adapter and that the step never called' {
            $script:gateToolHashes[$script:uncalled] = Get-Word
            Get-CarriedVerdict $script:carryStep | Should -Not -BeNullOrEmpty
        }
    }

    Context 'the modules a PASS recorded' {
        BeforeEach { Reset-Carry @{ (Get-SourceFile) = (Get-Word) } }
        It 'carries nothing from a PASS saved before verdicts named their modules' {
            $script:gateVerdicts[$script:carryStep] = Get-PassFixture -Using $null
            Get-CarriedVerdict $script:carryStep | Should -BeNullOrEmpty
        }
        It 'carries a PASS that called no module (an empty list)' {
            $script:gateVerdicts[$script:carryStep] = Get-PassFixture -Using ([string[]]@())
            Get-CarriedVerdict $script:carryStep | Should -Not -BeNullOrEmpty
        }
    }

    Context 'Get-StepCarryDecision' {
        BeforeEach { $script:source = Get-SourceFile }
        It 'owes a step with no PASS anywhere for that reason' {
            Reset-Carry @{ $script:source = (Get-Word) }
            $decision = Get-StepCarryDecision $script:carryStep
            $decision.decision | Should -BeExactly $script:gateOwedDecision
            $decision.reason | Should -BeExactly $script:gateNoPassReason
        }
        It 'must-not-blame: a step with no PASS anywhere lists no changed input, however the inputs moved' {
            Reset-Carry @{ $script:source = (Get-Word) }
            $script:gatePreviousManifest = @{ $script:source = (Get-Word) }
            $decision = Get-StepCarryDecision $script:carryStep
            $decision.Contains($script:decisionChangedInputsKey) | Should -BeFalse
            Format-CarryDecision $decision | Should -BeExactly $script:gateNoPassReason
        }
        It 'names its own last FAIL as the reason, not changed inputs' {
            Reset-Carry @{ $script:source = (Get-Word) }
            $script:gateVerdicts[$script:carryStep] = ConvertTo-StepVerdict -Verdict $script:gateFailVerdict -Fingerprint (Get-Word) -Modules $script:modules -At (Get-Moment)
            (Get-StepCarryDecision $script:carryStep).reason | Should -BeExactly ($script:gateOwnVerdictReasonFormat -f $script:gateFailVerdict)
        }
        It 'names every input changed since the previous run against an own PASS on other inputs' {
            $second = Get-SourceFile
            $files = Get-OrdinalOrder @($script:source, $second)
            Reset-Carry @{ $script:source = (Get-Word); $second = (Get-Word) }
            $script:gatePreviousManifest = @{ $script:source = (Get-Word); $second = (Get-Word) }
            $script:gateVerdicts[$script:carryStep] = Get-StalePass
            (Get-StepCarryDecision $script:carryStep).changedInputs | Should -Be @($files | ForEach-Object { Get-Changed -Path $_ })
        }
        It 'control: an owed step whose saved PASS carries no time is still judged' {
            Reset-Carry @{ $script:source = (Get-Word) }
            $script:gatePreviousManifest = @{ $script:source = (Get-Word) }
            $pass = Get-StalePass
            $pass.Remove($script:verdictAtKey)
            $script:gateVerdicts[$script:carryStep] = $pass
            Format-CarryDecision (Get-StepCarryDecision $script:carryStep) | Should -BeExactly ($script:gateReasonInputsFormat -f $script:gateInputsChangedReason, (Get-Changed -Path $script:source), $null)
        }
        It 'must-name: an input the checkout lost since its PASS is listed removed' {
            $lost = Get-SourceFile
            $hash = Get-Word
            Reset-Carry @{ $script:source = $hash }
            $script:gatePreviousManifest = @{ $script:source = $hash; $lost = (Get-Word) }
            $script:gateVerdicts[$script:carryStep] = Get-StalePass
            (Get-StepCarryDecision $script:carryStep).changedInputs | Should -Be @(Get-Changed -Path $lost -Kind $script:gateInputRemoved)
        }
        It 'must-name: an input new since its PASS is listed added' {
            $new = Get-SourceFile
            $hash = Get-Word
            Reset-Carry @{ $script:source = $hash; $new = (Get-Word) }
            $script:gatePreviousManifest = @{ $script:source = $hash }
            $script:gateVerdicts[$script:carryStep] = Get-StalePass
            (Get-StepCarryDecision $script:carryStep).changedInputs | Should -Be @(Get-Changed -Path $new -Kind $script:gateInputAdded)
        }
        It 'must-name: an input changed since its PASS, measured against the inputs the PASS recorded and not a later run' {
            $hash = Get-Word
            Reset-Carry @{ $script:source = $hash }
            $script:gatePreviousManifest = @{ $script:source = $hash }
            $script:gateVerdicts[$script:carryStep] = Get-RecordedPass -Inputs @{ $script:source = (Get-Word) }
            $decision = Get-StepCarryDecision $script:carryStep
            ($decision.changedInputs, $decision[$script:decisionPassBaselineKey]) | Should -Be @((Get-Changed -Path $script:source), $true)
        }
        It 'must-name: after its own FAIL, every input changed since the PASS it kept' {
            Reset-Carry @{ $script:source = (Get-Word) }
            $failed = ConvertTo-StepVerdict -Verdict $script:gateFailVerdict -Fingerprint (Get-Word) -Modules $script:modules -At (Get-Moment)
            $failed[$script:verdictLastPassKey] = Get-RecordedPass -Inputs @{ $script:source = (Get-Word) }
            $script:gateVerdicts[$script:carryStep] = $failed
            $decision = Get-StepCarryDecision $script:carryStep
            ($decision.changedInputs, $decision[$script:decisionPassBaselineKey]) | Should -Be @((Get-Changed -Path $script:source), $true)
        }
        It 'control: a PASS that recorded no inputs is measured against the previous run, and says so' {
            Reset-Carry @{ $script:source = (Get-Word) }
            $script:gatePreviousManifest = @{ $script:source = (Get-Word) }
            $script:gateVerdicts[$script:carryStep] = Get-StalePass
            (Get-StepCarryDecision $script:carryStep).Contains($script:decisionPassBaselineKey) | Should -BeFalse
        }
    }

    Context 'Save-StepVerdict' {
        BeforeAll {
            function Write-GateStateFile([string]$path, [string]$json) { }
            Mock Write-GateStateFile { }
        }
        BeforeEach {
            $script:source = Get-SourceFile
            $script:other = Get-OtherFile
            Reset-Carry @{ $script:source = (Get-Word); $script:other = (Get-Word) }
            $script:gateVerdictsFile = Join-Path $TestDrive (Get-Word)
            $script:gateUsedModules = $script:modules
        }
        It 'must-record: a PASS keeps the hash of each of its step''s inputs, and of each module it called' {
            Save-StepVerdict -Name $script:carryStep -verdict $script:gatePassVerdict
            $saved = $script:gateVerdicts[$script:carryStep]
            ($saved[$script:verdictInputsKey][$script:source], $saved[$script:verdictToolInputsKey][$script:called]) | Should -Be @($script:gateManifest[$script:source], $script:gateToolHashes[$script:called])
        }
        It 'control: a PASS keeps no hash of a file outside its step''s inputs' {
            Save-StepVerdict -Name $script:carryStep -verdict $script:gatePassVerdict
            $script:gateVerdicts[$script:carryStep][$script:verdictInputsKey].Contains($script:other) | Should -BeFalse
        }
        It 'must-keep: a FAIL saved over a PASS keeps that PASS as the step''s last PASS' {
            Save-StepVerdict -Name $script:carryStep -verdict $script:gatePassVerdict
            $pass = $script:gateVerdicts[$script:carryStep]
            Save-StepVerdict -Name $script:carryStep -verdict $script:gateFailVerdict
            Get-OwnStepPass -Name $script:carryStep | Should -Be $pass
        }
        It 'must-keep: a second FAIL keeps the PASS the first one kept' {
            Save-StepVerdict -Name $script:carryStep -verdict $script:gatePassVerdict
            $pass = $script:gateVerdicts[$script:carryStep]
            Save-StepVerdict -Name $script:carryStep -verdict $script:gateFailVerdict
            Save-StepVerdict -Name $script:carryStep -verdict $script:gateFailVerdict
            Get-OwnStepPass -Name $script:carryStep | Should -Be $pass
        }
        It 'control: a FAIL with no PASS before it keeps none' {
            Save-StepVerdict -Name $script:carryStep -verdict $script:gateFailVerdict
            Get-OwnStepPass -Name $script:carryStep | Should -BeNullOrEmpty
        }
        It 'must-read: a kept PASS and its inputs survive the verdicts file' {
            Save-StepVerdict -Name $script:carryStep -verdict $script:gatePassVerdict
            Save-StepVerdict -Name $script:carryStep -verdict $script:gateFailVerdict
            $read = ConvertTo-StepVerdictTable -Parsed ($script:gateVerdicts | ConvertTo-Json -Depth $script:carryVerdictJsonDepth | ConvertFrom-Json -AsHashtable)
            $script:gateVerdicts = $read
            (Get-OwnStepPass -Name $script:carryStep)[$script:verdictInputsKey][$script:source] | Should -BeExactly $script:gateManifest[$script:source]
        }
    }

    Context 'Get-GateDrift' {
        BeforeAll {
            Mock Get-GateManifest { $script:manifestNow }
            Mock Get-GateToolManifest { $script:gateToolHashes }
        }
        BeforeEach {
            $script:source = Get-SourceFile
            $script:other = Get-OtherFile
            Reset-Carry @{ $script:source = (Get-Word); $script:other = (Get-Word) }
            $script:gateVerdictsFile = Join-Path $TestDrive (Get-Word)
            $script:gateRepoPath = Join-Path $TestDrive (Get-Name)
            $script:gateVerdicts[$script:carryStep] = Get-PassFixture
            $script:gateFingerprint = Get-GateFingerprint -repoPath $script:gateRepoPath -manifest $script:gateManifest -tools $script:gateToolHashes
            $script:manifestNow = [ordered]@{}
            foreach ($key in $script:gateManifest.Keys) { $script:manifestNow[$key] = $script:gateManifest[$key] }
        }
        It 'control: a tree that did not move while the gate ran is no drift' {
            Get-GateDrift | Should -BeNullOrEmpty
        }
        It 'must-spare: a drift outside a step''s inputs names no step' {
            $script:manifestNow[$script:other] = Get-Word
            @((Get-GateDrift).Steps) | Should -BeNullOrEmpty
        }
        It 'must-revoke: a drift inside a step''s inputs names that step' {
            $script:manifestNow[$script:source] = Get-Word
            @((Get-GateDrift).Steps) | Should -Be @($script:carryStep)
        }
        It 'control: a verdict that was not on the tree the gate started from is not named' {
            $script:gateVerdicts[$script:carryStep].fingerprint = Get-Word
            $script:manifestNow[$script:source] = Get-Word
            @((Get-GateDrift).Steps) | Should -BeNullOrEmpty
        }
        It 'control: a gate that keeps no verdicts file reads no drift' {
            $script:gateVerdictsFile = $null
            $script:manifestNow[$script:source] = Get-Word
            Get-GateDrift | Should -BeNullOrEmpty
        }
    }
}

Describe 'Get-GateManifest' {
    BeforeAll {
        Mock Get-GateRepoFile { $script:listed }
        Mock Test-GateFile { $script:gone -notcontains $Path }
        Mock Get-GateFileHash { $Path }
    }
    BeforeEach {
        $script:listed = @()
        $script:gone = @()
        $script:repo = Join-Path $TestDrive (Get-Name)
        function Get-ListedFile { "$(Get-Word)/$(Get-Word).$(Get-Word)" }
    }
    It 'must-list: every file git lists, tracked or not, in ordinal order with its hash' {
        $folder = Get-Word
        $lower = "$folder/$(Get-Word).$(Get-Word)"
        $upper = "$folder/$(Get-Name).$(Get-Word)"
        $script:listed = @($lower, $upper)
        $manifest = Get-GateManifest $script:repo
        @($manifest.Keys) | Should -Be @($upper, $lower)
        $manifest[$lower] | Should -BeExactly (Join-Path $script:repo $lower)
    }
    It 'must-skip: markdown, the workflow folder and the gate''s own leftovers are no input (<_>)' -ForEach @($script:gateLeftoverFolders) {
        $kept = Get-ListedFile
        $script:listed = @(
            $kept
            "$(Get-Word)/$(Get-Word)$($script:gateMarkdownExtension.ToUpperInvariant())"
            "$($script:gateWorkflowFolder)$(Get-Word).$(Get-Word)"
            "$($_)/$(Get-Word).$(Get-Word)"
            "$(Get-Word)/$($_)/$(Get-Word).$(Get-Word)"
        )
        @((Get-GateManifest $script:repo).Keys) | Should -Be @($kept)
    }
    It 'control: a listed file that is no longer on disk is no input' {
        $kept = Get-ListedFile
        $gone = Get-ListedFile
        $script:listed = @($kept, $gone)
        $script:gone = @(Join-Path $script:repo $gone)
        @((Get-GateManifest $script:repo).Keys) | Should -Be @($kept)
    }
}

Describe 'Format-CarryDecision' {
    It 'must-name: a carried decision names the PASS it carries' {
        $at = Get-Moment
        Format-CarryDecision @{ decision = $script:gateCarriedDecision; passedAt = $at } | Should -BeExactly ($script:gateCarriesFormat -f $at)
    }
    It 'must-name: an owed decision lists its changed inputs after its reason, the rest counted' {
        $reason = Get-Word
        $shown = @([string[]]::new($script:gateCarryChangedInputsShown) | ForEach-Object { Get-Word })
        $hidden = @([string[]]::new((Get-GeneratedCount)) | ForEach-Object { Get-Word })
        $changed = $shown + $hidden
        $expected = $script:gateReasonInputsFormat -f $reason, ($shown -join $script:gateChangedInputsJoin), ($script:gateMoreInputsFormat -f $hidden.Count)
        Format-CarryDecision @{ decision = $script:gateOwedDecision; reason = $reason; changedInputs = $changed } | Should -BeExactly $expected
    }
    It 'control: an owed decision with no changed input is its reason alone' {
        $reason = Get-Word
        Format-CarryDecision @{ decision = $script:gateOwedDecision; reason = $reason } | Should -BeExactly $reason
    }
}

Describe 'Get-GateToolManifest and Get-GateFingerprint' {
    BeforeAll {
        Mock Get-GateChildFile { }
        Mock Get-GateChildFile { $script:widget } -ParameterFilter { $Path -eq $script:gateLibraryRoot -and $Filter -eq $script:gateModuleFilter }
        Mock Test-GateFile { $script:libraryFiles.ContainsKey($Path) }
        Mock Get-GateFileHash { $script:libraryFiles[$Path] }
    }
    BeforeEach {
        $script:gateLibraryRoot = Join-Path $TestDrive (Get-Word)
        $script:moduleName = "$(Get-Name)$($script:powerShellScriptExtension)"
        $script:widget = Join-Path $script:gateLibraryRoot $script:moduleName
        $catalogFolder = Get-Name
        $script:catalogFile = "$catalogFolder/$(Get-Name)$($script:powerShellScriptExtension)"
        $missing = "$catalogFolder/$(Get-Name)$($script:powerShellScriptExtension)"
        $script:libraryFiles = @{ $script:widget = (Get-Word); (Join-Path $script:gateLibraryRoot $script:catalogFile) = (Get-Word) }
        $script:gateCatalogToolFiles = @{ (Get-Name) = @($script:catalogFile, $missing) }
        $script:gateManifestAnalyzerToolFiles = @()
        $script:repo = Join-Path $TestDrive (Get-Name)
    }
    It 'must-hash: every Gate module and every catalog file that exists' {
        @((Get-GateToolManifest).Keys) | Should -Be (Get-OrdinalOrder @($script:catalogFile, $script:moduleName))
    }
    It 'must-hash: the analyzer step''s library files, so a pin or analyzer change reruns it' {
        $analyzerFile = Get-Name
        $script:gateManifestAnalyzerToolFiles = @($analyzerFile)
        $script:libraryFiles[(Join-Path $script:gateLibraryRoot $analyzerFile)] = Get-Word
        @((Get-GateToolManifest).Keys) | Should -Be (Get-OrdinalOrder @($script:catalogFile, $script:moduleName, $analyzerFile))
    }
    It 'must-change: an edit to a library file changes the fingerprint' {
        $manifest = [ordered]@{ "$(Get-Word)/$(Get-Word).$(Get-Word)" = (Get-Word) }
        $before = Get-GateFingerprint -repoPath $script:repo -manifest $manifest
        $script:libraryFiles[$script:widget] = Get-Word
        Get-GateFingerprint -repoPath $script:repo -manifest $manifest | Should -Not -Be $before
    }
    It 'control: the same inputs give the same fingerprint' {
        $manifest = [ordered]@{ "$(Get-Word)/$(Get-Word).$(Get-Word)" = (Get-Word) }
        Get-GateFingerprint -repoPath $script:repo -manifest $manifest | Should -Be (Get-GateFingerprint -repoPath $script:repo -manifest $manifest)
    }
}

Describe 'Save-StepVerdict and Revoke-StepVerdict' {
    BeforeAll {
        function Write-GateStateFile([string]$path, [string]$json) { }
        Mock Write-GateStateFile { $script:writes.Add($path) }
        Mock Publish-GateLine { }
        Mock Get-StepFingerprint { $script:now }
    }
    BeforeEach {
        $script:writes = [Collections.Generic.List[string]]::new()
        $script:gateVerdicts = @{}
        $script:gateUsedModules = @()
        $script:step = Get-Name
    }
    It 'must-save: a verdict is kept with its fingerprint and written' {
        $script:gateVerdictsFile = Join-Path $TestDrive (Get-Word)
        Save-StepVerdict -Name $script:step -verdict $script:gatePassVerdict
        $script:gateVerdicts[$script:step].fingerprint | Should -BeExactly $script:now
        $script:writes | Should -Be $script:gateVerdictsFile
    }
    It 'control: with no verdicts file nothing is kept or written' {
        $script:gateVerdictsFile = $null
        Save-StepVerdict -Name $script:step -verdict $script:gatePassVerdict
        $script:gateVerdicts | Should -BeNullOrEmpty
        Should -Not -Invoke Write-GateStateFile
    }
    It 'must-revoke: every named verdict is removed, written once and counted' {
        $script:gateVerdictsFile = Join-Path $TestDrive (Get-Word)
        $revoked = @([string[]]::new((Get-GeneratedCount)) | ForEach-Object { Get-Name })
        $kept = Get-Name
        $script:gateVerdicts = @{ $kept = Get-VerdictFixture }
        $revoked | ForEach-Object { $script:gateVerdicts[$_] = Get-VerdictFixture }
        $revoked | Revoke-StepVerdict
        @($script:gateVerdicts.Keys) | Should -Be @($kept)
        $script:writes | Should -Be $script:gateVerdictsFile
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq ($script:gateRevokedFormat -f $revoked.Count) }
    }
}
