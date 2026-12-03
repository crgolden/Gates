#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRun.ps1')
    Mock Read-GateFileText { throw 'Read-GateFileText is an adapter, which a unit test replaces' }
    Mock Invoke-GateCommandWithError { throw 'Invoke-GateCommandWithError is an adapter, which a unit test replaces' }
    function Get-RandomWord { [guid]::NewGuid().ToString('N') }
}

Describe 'Invoke-Gate' {
    BeforeEach { Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) } }

    It 'returns the exit code Complete-Gate recorded for a body that finished green' {
        Invoke-Gate -Body { $script:gateExitCode = 0 } | Should -Be 0
    }
    It 'returns the exit code Complete-Gate recorded for a body that finished red' {
        Invoke-Gate -Body { $script:gateExitCode = 1 } | Should -Be 1
    }
    It 'returns 1 for a step that stopped the gate with a GateFailure' {
        Invoke-Gate -Body { throw [GateFailure]::new('Build failed') } | Should -Be 1
    }
    It 'keeps what a body wrote before its GateFailure' {
        $script:written = $null
        Invoke-Gate -Body { $script:written = 'FAILED'; throw [GateFailure]::new('Build failed') } | Should -Be 1
        $script:written | Should -Be 'FAILED'
    }
    It 'returns 1 and prints the error for a body that throws something else' {
        Invoke-Gate -Body { throw 'not a gate failure' } | Should -Be 1
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like 'GATE: FAILED (the gate script threw: not a gate failure)' }
    }
    It 'returns 1 for a body that ended without Complete-Gate' {
        Invoke-Gate -Body { $null = 'no verdict' } | Should -Be 1
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*ended without Complete-Gate*' }
    }
    It 'never reads a code an earlier run recorded' {
        $script:gateExitCode = 0
        Invoke-Gate -Body { $null = 'no verdict' } | Should -Be 1
    }
    It 'returns only the code, never the output a body''s native command wrote' {
        $line = Get-RandomWord
        $returned = @(Invoke-Gate -Body { Write-Output $line; Exit-GateRun -Code 0 })
        $returned | Should -Be @(0)
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $line }
    }
    It 'must-stop: a library failure returns 1 and prints its own line once, never a thrown-script line' {
        $line = "GATE: FAILED ($(Get-RandomWord))"
        Invoke-Gate -Body { Exit-GateFailure -Text $line } | Should -Be 1
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq $line }
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { "$Text" -like '*the gate script threw*' }
    }
}

Describe 'The gate library never ends the process itself' {
    It 'control: an Exit-GateRun outside Invoke-Gate throws a GateFailure rather than ending the process' {
        Mock Publish-GateLine { }
        $script:gateInsideInvoke = $false
        { Exit-GateRun -Code 0 } | Should -Throw -ErrorId 'GateFailure'
    }
}

Describe 'Exit-GateRun inside Invoke-Gate' {
    BeforeEach {
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        $script:after = $null
    }
    It 'must-stop: the body ends at the call, returning its code' {
        Invoke-Gate -Body { Exit-GateRun -Code 1; $script:after = 'ran on' } | Should -Be 1
        $script:after | Should -BeNullOrEmpty
    }
    It 'control: a green exit returns 0 and prints no thrown-error line' {
        Invoke-Gate -Body { Exit-GateRun -Code 0 } | Should -Be 0
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { "$Text" -like '*the gate script threw*' }
    }
    It 'leaves Invoke-Gate before the next run, so a call outside it is refused instead of unwinding' {
        $null = Invoke-Gate -Body { Exit-GateRun -Code 0 }
        $script:gateInsideInvoke | Should -BeFalse
    }
}

Describe 'Complete-Gate and Stop-GateRun inside Invoke-Gate' {
    BeforeAll {
        . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateExit.ps1')
        function Use-GateModule([string]$module) { }
        function Get-GateSupersedingLanding { }
        function Stop-SupersededGate {
            [CmdletBinding(SupportsShouldProcess)]
            param($landing)
            if ($PSCmdlet.ShouldProcess('gate', 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
        }
        function Get-GateDrift { }
        function Revoke-StepVerdict { param([Parameter(ValueFromPipeline)][string]$Name) process { $script:GateStubBoundParameters = $PSBoundParameters } }
        function Save-GateRun([string]$verdict) { }
        function Exit-GateSlot($Slot) { }
        function Write-GateQueueNext([scriptblock]$IsLive, [DateTimeOffset]$Now = [DateTimeOffset]::UtcNow, [string]$From) { }
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { }
        function Save-StepVerdict([string]$name, [string]$verdict) { }
        function Get-StepDuration { }
    }
    BeforeEach {
        $script:failures = 0
        $script:gateProbeSteps = $null
        $script:gateSlot = $null
        $script:gateReportedSteps = @()
        $script:gateUsedModules = [Collections.Generic.List[string]]::new()
        $script:gateStartedAt = $null
        $script:after = $null
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Get-GateSupersedingLanding { $null }
        Mock Stop-SupersededGate { Exit-GateRun -Code 3 }
        Mock Get-GateDrift { $null }
        Mock Revoke-StepVerdict { }
        Mock Save-GateRun { }
        Mock Exit-GateSlot { }
        Mock Write-GateQueueNext { }
        Mock Write-UnreachedStep { }
        Mock Add-GateRunRow { }
        Mock Save-StepVerdict { }
        Mock Get-StepDuration { $null }
    }
    It 'reads a superseding landing first, then saves, frees the slot and prints the verdict last' {
        $script:calls = [Collections.Generic.List[string]]::new()
        Mock Get-GateSupersedingLanding { $script:calls.Add('landing'); $null }
        Mock Get-GateDrift { $script:calls.Add('drift'); $null }
        Mock Save-GateRun { $script:calls.Add("save $verdict") }
        Mock Exit-GateSlot { $script:calls.Add('slot') }
        Mock Publish-GateLine { $script:calls.Add("$Text") }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        $null = Invoke-Gate -Body { Complete-Gate }
        @($script:calls) | Should -Be @('landing', 'drift', 'save PASSED', 'slot', 'GATE: PASSED')
    }
    It 'a green gate saves PASSED, frees the slot and returns 0' {
        Invoke-Gate -Body { Complete-Gate } | Should -Be 0
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq 'PASSED' }
        Should -Invoke Exit-GateSlot -Times 1 -Exactly
        Should -Invoke Publish-GateLine -ParameterFilter { "$Text" -eq 'GATE: PASSED' }
    }
    It 'must-fail: a gate with a failing step saves FAILED and returns 1' {
        $script:failures = 1
        Invoke-Gate -Body { Complete-Gate } | Should -Be 1
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq 'FAILED' }
    }
    It 'must-fail: a gate whose verdicts drifted revokes the moved ones and saves DRIFTED' {
        $moved = Get-RandomWord
        Mock Get-GateDrift { [pscustomobject]@{ Steps = @($moved) } }
        $null = Invoke-Gate -Body { Complete-Gate }
        Should -Invoke Revoke-StepVerdict -Times 1 -Exactly -ParameterFilter { $Name -eq $moved }
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq 'DRIFTED' }
    }
    It 'control: a gate with no drift revokes nothing' {
        $null = Invoke-Gate -Body { Complete-Gate }
        Should -Invoke Revoke-StepVerdict -Times 0
    }
    It 'a probe frees the slot and saves no run' {
        $script:gateProbeSteps = @('First step')
        Invoke-Gate -Body { Complete-Gate } | Should -Be 0
        Should -Invoke Exit-GateSlot -Times 1 -Exactly
        Should -Invoke Save-GateRun -Times 0
    }
    It 'must-stop: a gate superseded by a landing ends on that landing''s code and saves no run of its own' {
        Mock Get-GateSupersedingLanding { @{ verdict = 'LANDED' } }
        Invoke-Gate -Body { Complete-Gate } | Should -Be 3
        Should -Invoke Save-GateRun -Times 0
    }
    It 'must-stop: Stop-GateRun names the unreached steps, saves FAILED and ends the body there' {
        Invoke-Gate -Body { Stop-GateRun 'First step' 'exit 3'; $script:after = 'ran on' } | Should -Be 1
        $script:after | Should -BeNullOrEmpty
        Should -Invoke Write-UnreachedStep -Times 1 -Exactly
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq 'FAILED' }
    }
    It 'must-stop: the real Assert-StepExit stops the gate on a nonzero exit, naming the code, and the body ends there' {
        $global:LASTEXITCODE = 3
        Invoke-Gate -Body { Assert-StepExit 'First step'; $script:after = 'ran on' } | Should -Be 1
        $script:after | Should -BeNullOrEmpty
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $name -eq 'First step' -and $verdict -eq 'FAIL' -and $detail -eq 'exit 3' }
    }
    It 'control: the real Assert-StepExit passes a command that exited 0, and the body runs on to its verdict' {
        $global:LASTEXITCODE = 0
        Invoke-Gate -Body { Assert-StepExit 'First step'; $script:after = 'ran on'; Complete-Gate } | Should -Be 0
        $script:after | Should -Be 'ran on'
    }
    AfterEach { $global:LASTEXITCODE = 0 }
}

Describe 'Get-GateOutputDirectory' {
    BeforeAll {
        function Get-GateSlotDirectory { }
    }
    It 'makes the repo''s own folder under the gate slot directory' {
        Mock Get-GateSlotDirectory { 'C:\w\slot' }
        Mock New-GateDirectory { }
        $repo = [guid]::NewGuid().ToString('N')
        Get-GateOutputDirectory $repo | Should -Be "C:\w\slot\$repo"
        Should -Invoke New-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq "C:\w\slot\$repo" }
    }
}

Describe 'Assert-StepInputsDeclared' {
    BeforeEach {
        $script:gateDeclaredSteps = @('Alpha unit tests')
        $script:gateVolatileSteps = @()
        $script:gateManifest = [ordered]@{ 'Library/GateRun.ps1' = 'a'; 'Hooks/test_alpha.py' = 'b' }
        Mock Stop-GateRun {}
        Mock Write-Row {}
    }
    It 'must-block: a registered step that declares no inputs stops the gate' {
        $script:gateStepInputs = @{}
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 1 -Exactly
    }
    It 'control: every input matching a file passes the check' {
        $script:gateStepInputs = @{ 'Alpha unit tests' = @('Hooks/test_*.py', 'Library/Gate*.ps1') }
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 0
        Should -Invoke Write-Row -Times 1
    }
}

Describe 'Assert-StepInputsDeclared names a step it does not register' {
    BeforeEach {
        $script:gateDeclaredSteps = @('First step')
        $script:gateVolatileSteps = @()
        $script:gateManifest = [ordered]@{}
        Mock Stop-GateRun {}
        Mock Write-Row {}
    }
    It 'must-block: inputs declared for a step that is not registered' {
        $script:gateStepInputs = @{ 'First step' = @('*'); 'Frist step' = @('*') }
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $detail -like "*'Frist step' declares inputs but is not a registered step*" }
    }
    It 'must-block: a volatile step that is not registered' {
        $script:gateStepInputs = @{ 'First step' = @('*') }
        $script:gateVolatileSteps = @('Frist step')
        Assert-StepInputsDeclared
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $detail -like "*'Frist step' is declared volatile but is not a registered step*" }
    }
}

Describe 'Test-StepCarried' {
    BeforeAll {
        function Test-ProbedStep([string]$name) { }
        function Get-GateSupersedingLanding { }
        function Stop-SupersededGate {
            [CmdletBinding(SupportsShouldProcess)]
            param($landing)
            if ($PSCmdlet.ShouldProcess('gate', 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
        }
        function Get-StepCarryDecision([string]$name) { }
        function Format-CarryDecision($decision) { }
        function Test-VolatileStep([string]$name) { }
        function Get-CarriedVerdict([string]$name) { }
        function Write-GateStateFile([string]$path, [string]$json) { }
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { }
        function Save-GateRun([string]$verdict) { }
    }
    BeforeEach {
        $script:gateProbeSteps = $null
        $script:gateVerdicts = @{}
        $script:gateCarryDecisions = @{}
        $script:gateVerdictsFile = $null
        $script:gateReportedSteps = @()
        Mock Publish-GateLine {}; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Get-GateSupersedingLanding { $null }
        Mock Test-VolatileStep { $false }
        Mock Format-CarryDecision { $decision.reason }
        Mock Write-GateStateFile {}
        Mock Add-GateRunRow {}
        Mock Save-GateRun {}
    }
    It 'carries its own PASS on these inputs, reporting when it passed and naming nothing owed' {
        $at = [DateTimeOffset]::UtcNow.ToString('o')
        Mock Get-StepCarryDecision { [ordered]@{ decision = 'carried'; passedAt = $at } }
        Mock Get-CarriedVerdict { @{ verdict = 'PASS'; fingerprint = (New-Guid).Guid; modules = @(); at = $at } }
        Test-StepCarried 'First step' | Should -BeTrue
        Should -Invoke Publish-GateLine -ParameterFilter { "$Text" -like "*CARRIED*passed $at on these exact inputs*" }
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { "$Text" -like '*OWED*' }
        Should -Invoke Save-GateRun -Times 0
    }
    It 'runs an owed step, naming why it is owed and saving the run as RUNNING' {
        Mock Get-StepCarryDecision { [ordered]@{ decision = 'owed'; reason = 'no PASS recorded for it' } }
        Mock Get-CarriedVerdict { $null }
        Test-StepCarried 'First step' | Should -BeFalse
        Should -Invoke Publish-GateLine -ParameterFilter { "$Text" -like '*OWED*no PASS recorded for it*' }
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq 'RUNNING' }
    }
    It 'skips a step a probe did not name, saving nothing' {
        $script:gateProbeSteps = @('First step')
        Mock Test-ProbedStep { $false }
        Test-StepCarried 'Second step' | Should -BeTrue
        Should -Invoke Publish-GateLine -ParameterFilter { "$Text" -like '*SKIPPED*not probed*' }
        Should -Invoke Save-GateRun -Times 0
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { "$Text" -like '*OWED*' }
    }
    It 'runs the step a probe named' {
        $script:gateProbeSteps = @('First step')
        Mock Test-ProbedStep { $true }
        Test-StepCarried 'First step' | Should -BeFalse
        Should -Invoke Publish-GateLine -Times 0 -ParameterFilter { "$Text" -like '*SKIPPED*' -or "$Text" -like '*OWED*' }
    }
    It 'must-stop: a landing written since the gate started stops it before the step is judged' {
        $head = (New-Guid).Guid
        Mock Get-GateSupersedingLanding { @{ verdict = 'LANDED'; head = $head } }
        Mock Stop-SupersededGate { throw "stopped on $($landing['head'])" }
        Mock Get-StepCarryDecision { [ordered]@{ decision = 'owed'; reason = 'no PASS recorded for it' } }
        { Test-StepCarried 'First step' } | Should -Throw "stopped on $head"
        Should -Invoke Get-StepCarryDecision -Times 0
    }
    It 'must-report: an owed step becomes the record''s step in flight, with its start' {
        $script:gateCurrentStep = $null
        $script:gateCurrentStepStartedAt = $null
        Mock Get-StepCarryDecision { [ordered]@{ decision = 'owed'; reason = 'no PASS recorded for it' } }
        Mock Get-CarriedVerdict { $null }
        Mock Save-GateRun { $script:inFlight = "$script:gateCurrentStep|$([bool]$script:gateCurrentStepStartedAt)" }
        $null = Test-StepCarried 'First step'
        $script:inFlight | Should -Be 'First step|True'
    }
}

Describe 'Write-Row' {
    BeforeAll {
        function Get-StepDuration { }
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { }
        function Save-StepVerdict([string]$name, [string]$verdict) { }
        function Save-GateRun([string]$verdict) { }
    }
    BeforeEach {
        $script:gateUsedModules = [Collections.Generic.List[string]]::new()
        $script:gateStartedAt = $null
        $script:gateReportedSteps = @()
        Mock Publish-GateLine {}; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Get-StepDuration { $null }
        Mock Add-GateRunRow {}
        Mock Save-StepVerdict {}
    }
    It 'saves a gate''s PASS as the step''s verdict' {
        $script:gateProbeSteps = $null
        Write-Row 'First step' 'PASS' ''
        Should -Invoke Save-StepVerdict -Times 1 -Exactly -ParameterFilter { $name -eq 'First step' -and $verdict -eq 'PASS' }
    }
    It 'records a probe''s FAIL as a run row and saves no verdict' {
        $script:gateProbeSteps = @('First step')
        Write-Row 'First step' 'FAIL' 'planted'
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $name -eq 'First step' -and $verdict -eq 'FAIL' }
        Should -Invoke Save-StepVerdict -Times 0
    }
    It 'must-clear: a finished row is saved while the gate runs, its step no longer in flight' {
        $script:gateProbeSteps = $null
        $script:gateStartedAt = [DateTimeOffset]::UtcNow.ToString('o')
        $script:gateCurrentStep = 'First step'
        $script:gateCurrentStepStartedAt = $script:gateStartedAt
        $script:saved = [Collections.Generic.List[string]]::new()
        Mock Save-GateRun { $script:saved.Add("$verdict|$($null -eq $script:gateCurrentStep)|$($null -eq $script:gateCurrentStepStartedAt)") }
        Write-Row 'First step' 'PASS' ''
        @($script:saved) | Should -Be @('RUNNING|True|True')
    }
}

Describe 'Write-UnreachedStep' {
    BeforeAll {
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { }
    }
    BeforeEach {
        $script:gateDeclaredSteps = @('First step', 'Second step')
        Mock Publish-GateLine {}; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Add-GateRunRow {}
    }
    It 'must-find: a step the gate never reported is NOT REACHED, and a reported one is not' {
        $script:gateProbeSteps = $null
        $script:gateReportedSteps = @('First step (dotnet build)')
        Write-UnreachedStep
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $name -eq 'Second step' -and $verdict -eq 'NOT REACHED' }
        Should -Invoke Add-GateRunRow -Times 0 -ParameterFilter { $name -eq 'First step' }
    }
    It 'a gate stopped by fail-fast says so by default' {
        $script:gateProbeSteps = $null
        $script:gateReportedSteps = @('First step')
        Write-UnreachedStep
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $detail -eq 'fail-fast: an earlier step failed' }
    }
    It 'control: a run with no fail-fast names its own reason instead' {
        $script:gateProbeSteps = $null
        $script:gateReportedSteps = @('First step')
        $reason = (New-Guid).Guid
        Write-UnreachedStep -Reason $reason
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter { $detail -eq $reason }
    }
    It 'control: a probe names no unreached step' {
        $script:gateProbeSteps = @('First step')
        $script:gateReportedSteps = @()
        Write-UnreachedStep
        Should -Invoke Add-GateRunRow -Times 0
        $script:gateProbeSteps = $null
    }
}

Describe 'Get-StepConcurrency' {
    BeforeEach {
        $script:concurrency = $null
        Mock Get-GateVariable { throw "unexpected read of $Name" }
        Mock Get-GateVariable { $script:concurrency } -ParameterFilter { $Name -eq 'GATE_STEP_CONCURRENCY' }
    }
    BeforeAll {
        $script:settings = [pscustomobject]@{ stepConcurrencyReservedCores = 2; stepConcurrencyGbPerWorker = 2 }
        function Register-HardwareMock([int]$Cores, [double]$MemoryGb) {
            $bytes = [long]($MemoryGb * 1GB)
            Mock Get-CimInstance { [pscustomobject]@{ NumberOfCores = $Cores } }.GetNewClosure() -ParameterFilter { $ClassName -eq 'Win32_Processor' }
            Mock Get-CimInstance { [pscustomobject]@{ TotalPhysicalMemory = $bytes } }.GetNewClosure() -ParameterFilter { $ClassName -eq 'Win32_ComputerSystem' }
        }
    }

    It 'runs physical cores less two on a machine with memory to spare' {
        Register-HardwareMock -Cores 8 -MemoryGb 32
        Get-StepConcurrency -Settings $script:settings | Should -Be 6
    }
    It 'reads the reserved cores and memory per worker from the settings' {
        Register-HardwareMock -Cores 8 -MemoryGb 32
        $settings = [pscustomobject]@{ stepConcurrencyReservedCores = 4; stepConcurrencyGbPerWorker = 16 }
        Get-StepConcurrency -Settings $settings | Should -Be 2
    }
    It 'runs two on a 4-core 8 GB machine' {
        Register-HardwareMock -Cores 4 -MemoryGb 7.9
        Get-StepConcurrency -Settings $script:settings | Should -Be 2
    }
    It 'runs one on a 2-core machine, never none' {
        Register-HardwareMock -Cores 2 -MemoryGb 16
        Get-StepConcurrency -Settings $script:settings | Should -Be 1
    }
    It 'caps at one worker per 2 GB of memory' {
        Register-HardwareMock -Cores 16 -MemoryGb 4
        Get-StepConcurrency -Settings $script:settings | Should -Be 2
    }
    It 'takes GATE_STEP_CONCURRENCY over the hardware' {
        Register-HardwareMock -Cores 8 -MemoryGb 32
        $script:concurrency = '3'
        Get-StepConcurrency -Settings $script:settings | Should -Be 3
    }
    It 'ignores an override below one' {
        Register-HardwareMock -Cores 8 -MemoryGb 32
        $script:concurrency = '0'
        Get-StepConcurrency -Settings $script:settings | Should -Be 6
    }
}

Describe 'Get-FailedStep and Write-PrerequisiteUnreached' {
    BeforeAll {
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { }
    }
    BeforeEach {
        $script:gateReportedSteps = @()
        Mock Publish-GateRow { }
        Mock Add-GateRunRow { }
        $script:producer, $script:independent, $script:consumer = (Get-RandomWord), (Get-RandomWord), (Get-RandomWord)
    }

    It 'must-skip: a consumer whose producer failed is NOT REACHED naming that producer, never PASS' {
        $script:gateRunRows = @([ordered]@{ name = $script:producer; verdict = 'FAIL' }, [ordered]@{ name = $script:independent; verdict = 'PASS' })
        $failed = @(Get-FailedStep -Step @($script:producer, $script:independent))
        $failed | Should -Be @($script:producer)
        Write-PrerequisiteUnreached -Step @($script:consumer) -Failed $failed
        Should -Invoke Add-GateRunRow -Times 1 -Exactly -ParameterFilter {
            $name -eq $script:consumer -and $verdict -eq 'NOT REACHED' -and $detail -eq "its prerequisite failed: $($script:producer)" }
        Should -Invoke Add-GateRunRow -Times 0 -ParameterFilter { $verdict -eq 'PASS' }
    }
    It 'control: with every producer passed no step is failed, so the consumer runs' {
        $script:gateRunRows = @([ordered]@{ name = $script:producer; verdict = 'PASS' }, [ordered]@{ name = $script:independent; verdict = 'PASS' })
        @(Get-FailedStep -Step @($script:producer, $script:independent)) | Should -BeNullOrEmpty
    }
}

Describe 'Invoke-GateStep' {
    BeforeAll {
        function Add-GateRunRow([string]$name, [string]$verdict, [string]$detail, $seconds = $null) { }
        function Save-GateRun([string]$verdict) { }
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
        $script:build, $script:tests, $script:lint = (Get-RandomWord), (Get-RandomWord), (Get-RandomWord)
    }

    It 'must-continue: a red step ends only its own block, its consumer is NOT REACHED naming it, and an independent step still runs' {
        Invoke-GateStep -Name $script:build -Body { $script:ran.Add('build'); Stop-GateRun $script:build 'exit 1'; $script:ran.Add('after stop') }
        Invoke-GateStep -Name $script:tests -Needs @($script:build) -Body { $script:ran.Add('tests') }
        Invoke-GateStep -Name $script:lint -Body { $script:ran.Add('lint') }
        @($script:ran) | Should -Be @('build', 'lint')
        $script:failures | Should -Be 1
        @($script:gateRunRows | Where-Object { $_.name -eq $script:tests }).verdict | Should -Be 'NOT REACHED'
        @($script:gateRunRows | Where-Object { $_.name -eq $script:tests }).detail | Should -Be "its prerequisite failed: $($script:build)"
        Should -Invoke Complete-Gate -Times 0
        Should -Invoke Write-UnreachedStep -Times 0
    }
    It 'control: a Stop-GateRun outside any step block still ends the gate, naming the steps it never reached' {
        Stop-GateRun $script:build 'exit 1'
        Should -Invoke Write-UnreachedStep -Times 1 -Exactly
        Should -Invoke Complete-Gate -Times 1 -Exactly
    }
    It 'control: a step whose prerequisite passed runs its body' {
        Invoke-GateStep -Name $script:build -Body { $script:gateRunRows.Add([ordered]@{ name = $script:build; verdict = 'PASS' }) }
        Invoke-GateStep -Name $script:tests -Needs @($script:build) -Body { $script:ran.Add('tests') }
        @($script:ran) | Should -Be @('tests')
    }
    It 'must-run: -Always runs a step whose verdict would carry' {
        Mock Test-StepCarried { $true }
        Invoke-GateStep -Name $script:build -Always -Body { $script:ran.Add('build') }
        @($script:ran) | Should -Be @('build')
    }
    It 'control: without -Always a step whose verdict carries does not run' {
        Mock Test-StepCarried { $true }
        Invoke-GateStep -Name $script:build -Body { $script:ran.Add('build') }
        @($script:ran) | Should -BeNullOrEmpty
    }
    It 'must-start: -Always marks the step as the one running, reads no carry decision, and saves the run' {
        $script:gateProbeSteps = $null
        Mock Save-GateRun { }
        Invoke-GateStep -Name $script:build -Always -Body { $script:ran.Add($script:gateCurrentStep) }
        @($script:ran) | Should -Be @($script:build)
        Should -Invoke Test-StepCarried -Times 0 -Exactly
        Should -Invoke Save-GateRun -Times 1 -Exactly -ParameterFilter { $verdict -eq 'RUNNING' }
    }
}

Describe 'Complete-FastTier' {
    BeforeEach {
        Mock Write-UnreachedStep { }
        Mock Complete-Gate { }
    }
    It 'must-end: a failed fast step leaves every step not yet reported NOT REACHED, naming the tier, and completes the gate' {
        $script:failures = Get-Random -Minimum 1 -Maximum 9
        Complete-FastTier
        Should -Invoke Write-UnreachedStep -Times 1 -Exactly -ParameterFilter { $Reason -like "the fail-fast tier failed ($($script:failures) step(s))*" }
        Should -Invoke Complete-Gate -Times 1 -Exactly
    }
    It 'control: a fast tier with no failure goes on to the full tier' {
        $script:failures = 0
        Complete-FastTier
        Should -Invoke Write-UnreachedStep -Times 0 -Exactly
        Should -Invoke Complete-Gate -Times 0 -Exactly
    }
}
