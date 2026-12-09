#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRun.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Register-RowPublisher {
        Mock Publish-GateLine { }
        Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
    }
    function Get-RowLine([string]$Name, [string]$Verdict, [string]$Detail) { [GateRow]::new($Name, $Verdict, $Detail, $null).ToString() }
}

Describe 'Invoke-Gate' {
    BeforeEach { Register-RowPublisher }

    It 'must-return: the exit code Complete-Gate recorded for the body' {
        $code = Get-GeneratedNumber
        Invoke-Gate -Body { $script:gateExitCode = $code } | Should -Be $code
    }
    It 'must-keep: what a body wrote before its GateFailure, returning 1' {
        $written = Get-Word
        $script:written = $null
        Invoke-Gate -Body { $script:written = $written; throw [GateFailure]::new((Get-Word)) } | Should -Be 1
        $script:written | Should -Be $written
    }
    It 'must-print: a body that throws something else returns 1 and prints the error' {
        $message = Get-Word
        Invoke-Gate -Body { throw $message } | Should -Be 1
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq ($script:gateThrewLine -f $message) }
    }
    It 'must-fail: a body that ended without Complete-Gate returns 1, saying so' {
        Invoke-Gate -Body { $null = Get-Word } | Should -Be 1
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $script:gateNoCompleteLine }
    }
    It 'control: a code an earlier run recorded is never read' {
        $script:gateExitCode = 0
        Invoke-Gate -Body { $null = Get-Word } | Should -Be 1
    }
    It 'must-return: only the code, never the output a body''s native command wrote' {
        $line = Get-Word
        $returned = @(Invoke-Gate -Body { Write-Output $line; Exit-GateRun -Code 0 })
        $returned | Should -Be @(0)
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $line }
    }
    It 'must-stop: a library failure returns 1 and prints its own line once, never a thrown-script line' {
        $line = Get-Word
        Invoke-Gate -Body { Exit-GateFailure -Text $line } | Should -Be 1
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq $line }
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { $Text -eq ($script:gateThrewLine -f $line) }
    }
}

Describe 'Exit-GateRun' {
    BeforeEach {
        Register-RowPublisher
        $script:after = $null
    }
    It 'control: outside Invoke-Gate it throws a GateFailure rather than ending the process' {
        $script:gateInsideInvoke = $false
        { Exit-GateRun -Code 0 } | Should -Throw -ErrorId $script:gateFailureId
    }
    It 'must-stop: inside Invoke-Gate the body ends at the call, returning its code and printing no thrown-error line' {
        $code = Get-GeneratedNumber
        Invoke-Gate -Body { Exit-GateRun -Code $code; $script:after = Get-Word } | Should -Be $code
        $script:after | Should -BeNullOrEmpty
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { $Text -eq ($script:gateThrewLine -f $script:gateRunCompleted) }
    }
    It 'must-leave: Invoke-Gate before the next run, so a call outside it is refused instead of unwinding' {
        $null = Invoke-Gate -Body { Exit-GateRun -Code 0 }
        $script:gateInsideInvoke | Should -BeFalse
    }
}

Describe 'Complete-Gate and Stop-GateRun inside Invoke-Gate' {
    BeforeAll {
        function Get-GateSupersedingLanding { throw [InvalidOperationException]::new() }
        function Stop-SupersededGate {
            [CmdletBinding(SupportsShouldProcess)]
            param($landing)
            if ($PSCmdlet.ShouldProcess($landing)) { throw [InvalidOperationException]::new() }
        }
        function Get-GateDrift { throw [InvalidOperationException]::new() }
        function Revoke-StepVerdict { param([Parameter(ValueFromPipeline)][string]$Name) process { throw [InvalidOperationException]::new($Name) } }
        function Save-GateRun([string]$verdict) { throw [InvalidOperationException]::new() }
        function Exit-GateSlot($Slot) { throw [InvalidOperationException]::new() }
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { throw [InvalidOperationException]::new() }
        function Save-StepVerdict([string]$name, [string]$verdict) { throw [InvalidOperationException]::new() }
        function Get-StepDuration { throw [InvalidOperationException]::new() }
    }
    BeforeEach {
        $script:failures = 0
        $script:gateProbeSteps = $null
        $script:gateSlot = $null
        $script:gateReportedSteps = @()
        $script:gateUsedModules = [Collections.Generic.List[string]]::new()
        $script:gateStartedAt = $null
        $script:after = $null
        Register-RowPublisher
        Mock Get-GateSupersedingLanding { $null }
        Mock Get-GateDrift { $null }
        Mock Revoke-StepVerdict { }
        Mock Save-GateRun { }
        Mock Exit-GateSlot { }
        Mock Write-UnreachedStep { }
        Mock Add-GateRunRow { }
        Mock Save-StepVerdict { }
        Mock Get-StepDuration { $null }
    }
    It 'must-order: a green gate reads a superseding landing first, then saves PASSED, frees the slot, prints the verdict last and returns 0' {
        $landing, $drift, $exit = (Get-Word), (Get-Word), (Get-Word)
        $script:calls = [Collections.Generic.List[string]]::new()
        Mock Get-GateSupersedingLanding { $script:calls.Add($landing); $null }
        Mock Get-GateDrift { $script:calls.Add($drift); $null }
        Mock Save-GateRun { $script:calls.Add($verdict) }
        Mock Exit-GateSlot { $script:calls.Add($exit) }
        Mock Publish-GateLine { $script:calls.Add($Text) }
        Invoke-Gate -Body { Complete-Gate } | Should -Be 0
        @($script:calls) | Should -Be @($landing, $drift, $script:gatePassedVerdict, $exit,($script:gateVerdictLine -f $script:gateLabel, $script:gatePassedVerdict))
    }
    It 'must-fail: a gate with failing steps saves FAILED, says how many and returns 1' {
        $script:failures = Get-GeneratedNumber
        Invoke-Gate -Body { Complete-Gate } | Should -Be 1
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gateFailedVerdict }
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq ($script:gateFailedLine -f $script:failures) }
    }
    It 'must-fail: a gate whose verdicts drifted revokes the moved ones and saves DRIFTED' {
        $moved = Get-Word
        Mock Get-GateDrift { [pscustomobject]@{ Steps = @($moved) } }
        $null = Invoke-Gate -Body { Complete-Gate }
        Should -Invoke Revoke-StepVerdict -Times 1 -Exactly -ParameterFilter { $Name -eq $moved }
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gateDriftedVerdict }
    }
    It 'must-fail: a drifted gate with no failing step says DRIFTED, never PASSED, and returns 1' {
        Mock Get-GateDrift { [pscustomobject]@{ Steps = @(Get-Word) } }
        Invoke-Gate -Body { Complete-Gate } | Should -Be 1
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq ($script:gateVerdictLine -f $script:gateLabel, $script:gateDriftedVerdict) }
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { $Text -eq ($script:gateVerdictLine -f $script:gateLabel, $script:gatePassedVerdict) }
    }
    It 'control: a gate with no drift revokes nothing' {
        $null = Invoke-Gate -Body { Complete-Gate }
        Should -Invoke Revoke-StepVerdict -Times 0
    }
    It 'must-free: a probe frees the slot and saves no run' {
        $script:gateProbeSteps = @(Get-Word)
        Invoke-Gate -Body { Complete-Gate } | Should -Be 0
        Should -Invoke Exit-GateSlot -Times 1 -Exactly
        Should -Invoke Save-GateRun -Times 0
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq $script:probePassedLine }
    }
    It 'must-stop: a gate superseded by a landing ends on that landing''s code and saves no run of its own' {
        $code = Get-GeneratedNumber
        Mock Get-GateSupersedingLanding { @{ verdict = Get-Name } }
        Mock Stop-SupersededGate { Exit-GateRun -Code $code }
        Invoke-Gate -Body { Complete-Gate } | Should -Be $code
        Should -Invoke Save-GateRun -Times 0
    }
    It 'must-stop: Stop-GateRun names the unreached steps, saves FAILED and ends the body there' {
        Invoke-Gate -Body { Stop-GateRun (Get-Word) (Get-Word); $script:after = Get-Word } | Should -Be 1
        $script:after | Should -BeNullOrEmpty
        Should -Invoke Write-UnreachedStep -Times 1 -Exactly
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gateFailedVerdict }
    }
}

Describe 'Get-GateOutputDirectory' {
    BeforeAll {
        function Get-GateSlotDirectory { throw [InvalidOperationException]::new() }
    }
    It 'must-make: the repo''s own folder under the gate slot directory' {
        $script:slot = Get-Folder
        Mock Get-GateSlotDirectory { $script:slot }
        Mock New-GateDirectory { }
        $repo = Get-Name
        Get-GateOutputDirectory $repo | Should -Be (Join-Path $script:slot $repo)
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq (Join-Path $script:slot $repo) }
    }
}

Describe 'Assert-StepInputsDeclared' {
    BeforeEach {
        $script:step = Get-Word
        $script:stray = Get-Word
        $script:gateDeclaredSteps = @($script:step)
        $script:gateVolatileSteps = @()
        Mock Stop-GateRun { }
        Mock Write-Row { }
    }
    It 'must-block: a registered step that declares no inputs stops the gate' {
        $script:gateStepInputs = @{}
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $detail -eq ($script:gateNoInputsProblem -f $script:step) }
    }
    It 'control: every registered step declaring inputs passes, counting them' {
        $script:gateStepInputs = @{ $script:step = @(Get-Word) }
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 0
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -eq ($script:gateInputsDeclaredDetail -f 1) }
    }
    It 'must-block: inputs declared for a step that is not registered' {
        $script:gateStepInputs = @{ $script:step = @(Get-Word); $script:stray = @(Get-Word) }
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $detail -eq ($script:gateInputsUnregistered -f $script:stray) }
    }
    It 'must-block: a volatile step that is not registered' {
        $script:gateStepInputs = @{ $script:step = @(Get-Word) }
        $script:gateVolatileSteps = @($script:stray)
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $detail -eq ($script:gateVolatileUnregistered -f $script:stray) }
    }
}

Describe 'Test-StepCarried' {
    BeforeAll {
        function Test-ProbedStep([string]$name) { throw [InvalidOperationException]::new() }
        function Get-GateSupersedingLanding { throw [InvalidOperationException]::new() }
        function Stop-SupersededGate {
            [CmdletBinding(SupportsShouldProcess)]
            param($landing)
            if ($PSCmdlet.ShouldProcess($landing)) { throw [InvalidOperationException]::new() }
        }
        function Get-StepCarryDecision([string]$name) { throw [InvalidOperationException]::new() }
        function Format-CarryDecision($decision) { throw [InvalidOperationException]::new() }
        function Test-VolatileStep([string]$name) { throw [InvalidOperationException]::new() }
        function Get-CarriedVerdict([string]$name) { throw [InvalidOperationException]::new() }
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { throw [InvalidOperationException]::new() }
        function Save-GateRun([string]$verdict) { throw [InvalidOperationException]::new() }
    }
    BeforeEach {
        $script:step = Get-Word
        $script:reason = Get-Word
        $script:gateProbeSteps = $null
        $script:gateCarryDecisions = @{}
        $script:gateReportedSteps = @()
        $script:gateCarriedDecision = Get-Word
        Register-RowPublisher
        Mock Get-GateSupersedingLanding { $null }
        Mock Test-VolatileStep { $false }
        Mock Format-CarryDecision { $script:reason }
        Mock Add-GateRunRow { }
        Mock Save-GateRun { }
        Mock Get-StepCarryDecision { [ordered]@{ decision = Get-Word } }
        Mock Get-CarriedVerdict { $null }
    }
    It 'must-carry: its own PASS on these inputs, reporting when it passed and naming nothing owed' {
        $at = Get-Word
        Mock Get-StepCarryDecision { [ordered]@{ decision = $script:gateCarriedDecision } }
        Mock Get-CarriedVerdict { @{ at = $at } }
        Test-StepCarried $script:step | Should -BeTrue
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateCarriedVerdict -Detail ($script:gateCarriedDetail -f $at)) }
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateOwedVerdict -Detail $script:reason) }
        Should -Invoke Save-GateRun -Times 0
    }
    It 'must-run: an owed step, naming why it is owed and saving the run as RUNNING' {
        Test-StepCarried $script:step | Should -BeFalse
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateOwedVerdict -Detail $script:reason) }
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gateRunningVerdict }
    }
    It 'must-skip: a step a probe did not name, saving nothing' {
        $script:gateProbeSteps = @(Get-Word)
        Mock Test-ProbedStep { $false }
        Test-StepCarried $script:step | Should -BeTrue
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateSkippedVerdict -Detail $script:gateNotProbedDetail) }
        Should -Invoke Save-GateRun -Times 0
        Should -Invoke Get-StepCarryDecision -Times 0
    }
    It 'control: the step a probe named runs, with nothing published but its start' {
        $script:gateProbeSteps = @($script:step)
        Mock Test-ProbedStep { $true }
        Test-StepCarried $script:step | Should -BeFalse
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { $Text -notlike ($script:gateStepStartedLine -f $script:step, '*') }
    }
    It 'must-stop: a landing written since the gate started stops it before the step is judged' {
        $script:landing = @{ verdict = Get-Name }
        Mock Get-GateSupersedingLanding { $script:landing }
        Mock Stop-SupersededGate { throw [OperationCanceledException]::new() }
        { Test-StepCarried $script:step } | Should -Throw -ExceptionType ([OperationCanceledException])
        Should -Invoke Stop-SupersededGate -Times 1 -Exactly -ParameterFilter { $landing -eq $script:landing }
        Should -Invoke Get-StepCarryDecision -Times 0
    }
    It 'must-report: an owed step becomes the record''s step in flight, with its start' {
        $script:gateCurrentStep = $null
        $script:gateCurrentStepStartedAt = $null
        Mock Save-GateRun { $script:inFlight = $script:gateCurrentStep; $script:inFlightAt = $script:gateCurrentStepStartedAt }
        $null = Test-StepCarried $script:step
        $script:inFlight | Should -Be $script:step
        $script:inFlightAt | Should -Not -BeNullOrEmpty
    }
    It 'must-announce: an owed step prints its name and the moment it started before it runs' {
        $null = Test-StepCarried $script:step
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq ($script:gateStepStartedLine -f $script:step, $script:gateCurrentStepStartedAt) }
    }
    It 'control: a carried step prints no start' {
        Mock Get-StepCarryDecision { [ordered]@{ decision = $script:gateCarriedDecision } }
        Mock Get-CarriedVerdict { @{ at = Get-Word } }
        $null = Test-StepCarried $script:step
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { $Text -like ($script:gateStepStartedLine -f $script:step, '*') }
    }
}

Describe 'Write-Row' {
    BeforeAll {
        function Get-StepDuration { throw [InvalidOperationException]::new() }
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { throw [InvalidOperationException]::new() }
        function Save-StepVerdict([string]$name, [string]$verdict) { throw [InvalidOperationException]::new() }
        function Save-GateRun([string]$verdict) { throw [InvalidOperationException]::new() }
    }
    BeforeEach {
        $script:step = Get-Word
        $script:gateUsedModules = [Collections.Generic.List[string]]::new()
        $script:gateStartedAt = $null
        $script:gateReportedSteps = @()
        $script:gateProbeSteps = $null
        Register-RowPublisher
        Mock Get-StepDuration { $null }
        Mock Add-GateRunRow { }
        Mock Save-StepVerdict { }
        Mock Save-GateRun { }
    }
    It 'must-save: a gate''s PASS as the step''s verdict' {
        Write-Row $script:step $script:gatePassVerdict (Get-Word)
        Should -Invoke Save-StepVerdict -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $verdict -eq $script:gatePassVerdict }
    }
    It 'control: a probe''s FAIL is a run row and saves no verdict' {
        $script:gateProbeSteps = @($script:step)
        Write-Row $script:step $script:gateFailVerdict (Get-Word)
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $verdict -eq $script:gateFailVerdict }
        Should -Invoke Save-StepVerdict -Times 0
    }
    It 'must-clear: a finished row is saved while the gate runs, its step no longer in flight' {
        $script:gateStartedAt = Get-Word
        $script:gateCurrentStep = $script:step
        $script:gateCurrentStepStartedAt = Get-Word
        Mock Save-GateRun { $script:savedStep = $script:gateCurrentStep; $script:savedAt = $script:gateCurrentStepStartedAt }
        Write-Row $script:step $script:gatePassVerdict (Get-Word)
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gateRunningVerdict }
        $script:savedStep | Should -BeNullOrEmpty
        $script:savedAt | Should -BeNullOrEmpty
    }
}

Describe 'Write-UnreachedStep' {
    BeforeAll {
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { throw [InvalidOperationException]::new() }
    }
    BeforeEach {
        $script:first, $script:second = (Get-Word), (Get-Word)
        $script:gateDeclaredSteps = @($script:first, $script:second)
        $script:gateProbeSteps = $null
        $script:gateReportedSteps = @($script:first)
        Register-RowPublisher
        Mock Add-GateRunRow { }
    }
    It 'must-find: a step the gate never reported is NOT REACHED, and one reported under a longer row name is not' {
        $script:gateReportedSteps = @("$($script:first) $(Get-Word)")
        Write-UnreachedStep
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $name -eq $script:second -and $verdict -eq $script:gateNotReachedVerdict }
        Should -Invoke Add-GateRunRow -Times 0 -ParameterFilter { $name -eq $script:first }
    }
    It 'must-say: a gate stopped by fail-fast says so by default' {
        Write-UnreachedStep
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $detail -eq $script:gateFailFastReason }
    }
    It 'control: a run with no fail-fast names its own reason instead' {
        $reason = Get-Word
        Write-UnreachedStep -Reason $reason
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $detail -eq $reason }
    }
    It 'control: a probe names no unreached step' {
        $script:gateProbeSteps = @($script:first)
        $script:gateReportedSteps = @()
        Write-UnreachedStep
        Should -Invoke Add-GateRunRow -Times 0
    }
}

Describe 'Get-StepConcurrency' {
    BeforeEach {
        $script:concurrency = $null
        Mock Get-GateVariable { $script:concurrency } -ParameterFilter { $Name -eq $script:gateStepConcurrencyVariable }
        $script:reserved = Get-GeneratedNumber
        $script:perWorker = Get-GeneratedNumber
        $script:settings = [pscustomobject]@{ stepConcurrencyReservedCores = $script:reserved; stepConcurrencyGbPerWorker = $script:perWorker }
        $script:cores = $null
        $script:memoryGb = $null
        Mock Get-CimInstance { [pscustomobject]@{ NumberOfCores = $script:cores } } -ParameterFilter { $ClassName -eq $script:cimProcessorClass }
        Mock Get-CimInstance { [pscustomobject]@{ TotalPhysicalMemory = [long]$script:memoryGb * $script:bytesPerGigabyte } } -ParameterFilter { $ClassName -eq $script:cimComputerClass }
    }
    It 'must-use: physical cores less the reserved ones on a machine with memory to spare' {
        $workers = Get-GeneratedNumber
        $script:cores = $script:reserved + $workers
        $script:memoryGb = $script:perWorker * $script:cores
        Get-StepConcurrency -Settings $script:settings | Should -Be $workers
    }
    It 'must-cap: at one worker per the memory each worker takes' {
        $workers = Get-GeneratedNumber
        $script:cores = $script:reserved + $workers + $workers
        $script:memoryGb = $script:perWorker * $workers - 1
        Get-StepConcurrency -Settings $script:settings | Should -Be $workers
    }
    It 'must-run: one on a machine with no core to spare, never none' {
        $script:cores = $script:reserved
        $script:memoryGb = $script:perWorker * $script:cores
        Get-StepConcurrency -Settings $script:settings | Should -Be 1
    }
    It 'must-take: the concurrency variable over the hardware' {
        $script:concurrency = Get-GeneratedNumber
        Get-StepConcurrency -Settings $script:settings | Should -Be $script:concurrency
    }
    It 'control: an override below one is ignored' {
        $workers = Get-GeneratedNumber
        $script:cores = $script:reserved + $workers
        $script:memoryGb = $script:perWorker * $script:cores
        $script:concurrency = 0
        Get-StepConcurrency -Settings $script:settings | Should -Be $workers
    }
}

Describe 'Get-FailedStep and Write-PrerequisiteUnreached' {
    BeforeAll {
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { throw [InvalidOperationException]::new() }
    }
    BeforeEach {
        $script:gateReportedSteps = @()
        Mock Publish-GateRow { }
        Mock Add-GateRunRow { }
        $script:producer, $script:independent, $script:consumer = (Get-Word), (Get-Word), (Get-Word)
    }
    It 'must-skip: a consumer whose producer failed is NOT REACHED naming that producer, never PASS' {
        $script:gateRunRows = @([ordered]@{ name = $script:producer; verdict = $script:gateFailVerdict }, [ordered]@{ name = $script:independent; verdict = $script:gatePassVerdict })
        $failed = @(Get-FailedStep -Step @($script:producer, $script:independent))
        $failed | Should -Be @($script:producer)
        Write-PrerequisiteUnreached -Step @($script:consumer) -Failed $failed
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter {
            $name -eq $script:consumer -and $verdict -eq $script:gateNotReachedVerdict -and $detail -eq ($script:gatePrerequisiteReason -f $script:producer) }
        Should -Invoke Add-GateRunRow -Times 0 -ParameterFilter { $verdict -eq $script:gatePassVerdict }
    }
    It 'control: with every producer passed no step is failed, so the consumer runs' {
        $script:gateRunRows = @([ordered]@{ name = $script:producer; verdict = $script:gatePassVerdict }, [ordered]@{ name = $script:independent; verdict = $script:gatePassVerdict })
        @(Get-FailedStep -Step @($script:producer, $script:independent)) | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-GateStep' {
    BeforeAll {
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { throw [InvalidOperationException]::new() }
        function Save-GateRun([string]$verdict) { throw [InvalidOperationException]::new() }
    }
    BeforeEach {
        $script:gateStepDepth = 0
        $script:failures = 0
        $script:gateReportedSteps = @()
        $script:gateRunRows = [Collections.Generic.List[object]]::new()
        $script:ran = [Collections.Generic.List[string]]::new()
        Mock Test-StepCarried { $false }
        Mock Publish-GateRow { }
        Mock Add-GateRunRow { $script:gateRunRows.Add([ordered]@{ name = $name; verdict = $verdict; detail = $detail }) }
        Mock Write-Row { $script:gateRunRows.Add([ordered]@{ name = $name; verdict = $verdict; detail = $detail }) }
        Mock Write-UnreachedStep { }
        Mock Complete-Gate { }
        Mock Save-GateRun { }
        $script:build, $script:tests, $script:lint = (Get-Word), (Get-Word), (Get-Word)
    }
    It 'must-continue: a red step ends only its own block, its consumer is NOT REACHED naming it, and an independent step still runs' {
        $after = Get-Word
        Invoke-GateStep -Name $script:build -Body { $script:ran.Add($script:build); Stop-GateRun $script:build (Get-Word); $script:ran.Add($after) }
        Invoke-GateStep -Name $script:tests -Needs @($script:build) -Body { $script:ran.Add($script:tests) }
        Invoke-GateStep -Name $script:lint -Body { $script:ran.Add($script:lint) }
        @($script:ran) | Should -Be @($script:build, $script:lint)
        $script:failures | Should -Be 1
        $consumer = @($script:gateRunRows | Where-Object { $_.name -eq $script:tests })
        $consumer.verdict | Should -Be $script:gateNotReachedVerdict
        $consumer.detail | Should -Be ($script:gatePrerequisiteReason -f $script:build)
        Should -Invoke Complete-Gate -Times 0
        Should -Invoke Write-UnreachedStep -Times 0
    }
    It 'control: a Stop-GateRun outside any step block still ends the gate, naming the steps it never reached' {
        Stop-GateRun $script:build (Get-Word)
        Should -Invoke Write-UnreachedStep -Times 1 -Exactly
        Should -Invoke Complete-Gate -Times 1 -Exactly
    }
    It 'control: a step whose prerequisite passed runs its body' {
        Invoke-GateStep -Name $script:build -Body { $script:gateRunRows.Add([ordered]@{ name = $script:build; verdict = $script:gatePassVerdict }) }
        Invoke-GateStep -Name $script:tests -Needs @($script:build) -Body { $script:ran.Add($script:tests) }
        @($script:ran) | Should -Be @($script:tests)
    }
    It 'must-run: -Always runs a step whose verdict would carry' {
        Mock Test-StepCarried { $true }
        Invoke-GateStep -Name $script:build -Always -Body { $script:ran.Add($script:build) }
        @($script:ran) | Should -Be @($script:build)
    }
    It 'control: without -Always a step whose verdict carries does not run' {
        Mock Test-StepCarried { $true }
        Invoke-GateStep -Name $script:build -Body { $script:ran.Add($script:build) }
        @($script:ran) | Should -BeNullOrEmpty
    }
    It 'must-start: -Always marks the step as the one running, reads no carry decision, and saves the run' {
        $script:gateProbeSteps = $null
        Invoke-GateStep -Name $script:build -Always -Body { $script:ran.Add($script:gateCurrentStep) }
        @($script:ran) | Should -Be @($script:build)
        Should -Invoke Test-StepCarried -Times 0 -Exactly
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gateRunningVerdict }
    }
}

Describe 'Complete-FastTier' {
    BeforeEach {
        Mock Write-UnreachedStep { }
        Mock Complete-Gate { }
    }
    It 'must-end: a failed fast step leaves every step not yet reported NOT REACHED, naming the tier, and completes the gate' {
        $script:failures = Get-GeneratedNumber
        Complete-FastTier
        Should -Invoke Write-UnreachedStep -Times 1 -Exactly -ParameterFilter { $Reason -eq ($script:gateFastTierReason -f $script:failures) }
        Should -Invoke Complete-Gate -Times 1 -Exactly
    }
    It 'control: a fast tier with no failure goes on to the full tier' {
        $script:failures = 0
        Complete-FastTier
        Should -Invoke Write-UnreachedStep -Times 0 -Exactly
        Should -Invoke Complete-Gate -Times 0 -Exactly
    }
}
