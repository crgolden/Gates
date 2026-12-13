#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSettings.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRun.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Invoke-GateCommandWithError { throw [InvalidOperationException]::new() }
    Mock Get-GateVariable { throw [InvalidOperationException]::new() }
    Mock Import-GateModule { throw [InvalidOperationException]::new() }
    Mock Invoke-GateAnalyzer { throw [InvalidOperationException]::new() }
    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-Folder { Join-Path $TestDrive (Get-Word) }
    function Register-RowPublisher {
        $script:published = [Collections.Generic.List[string]]::new()
        Mock Publish-GateLine { $script:published.Add($Text) }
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
        Invoke-Gate -Body { $script:written = $written; throw [GateFailure]::new((Get-Word)) } | Should -Be $script:commandFailed
        $script:written | Should -Be $written
    }
    It 'must-print: a body that throws something else returns 1 and prints the error' {
        $message = Get-Word
        Invoke-Gate -Body { throw $message } | Should -Be $script:commandFailed
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq ($script:gateThrewLine -f $message) }
    }
    It 'must-print: a body that throws names the file and line it threw at' {
        $script:throwingFile = $PSCommandPath
        Invoke-Gate -Body { throw (Get-Word) } | Should -Be $script:commandFailed
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like ($script:gateThrewAtLine -f $script:throwingFile, '*') }
    }
    It 'must-print: a throw inside a function the body calls is named at the function''s own line, not the call' {
        function Invoke-ThrowingStep { throw (Get-Word) }
        $script:throwingLine = ${function:Invoke-ThrowingStep}.Ast.Extent.StartLineNumber
        $script:throwingFile = $PSCommandPath
        Invoke-Gate -Body { Invoke-ThrowingStep } | Should -Be $script:commandFailed
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq ($script:gateThrewAtLine -f $script:throwingFile, $script:throwingLine) }
    }
    It 'must-fail: a body that ended without Complete-Gate returns 1, saying so' {
        Invoke-Gate -Body { $null = Get-Word } | Should -Be $script:commandFailed
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $script:gateNoCompleteLine }
    }
    It 'control: a code an earlier run recorded is never read' {
        $script:gateExitCode = $script:commandSucceeded
        Invoke-Gate -Body { $null = Get-Word } | Should -Be $script:commandFailed
    }
    It 'must-return: only the code, never the output a body''s native command wrote' {
        $line = Get-Word
        $returned = @(Invoke-Gate -Body { Write-Output $line; Exit-GateRun -Code $script:commandSucceeded })
        $returned | Should -Be @($script:commandSucceeded)
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq $line }
    }
    It 'must-stop: a library failure returns 1 and prints its own line once, never a thrown-script line' {
        $line = Get-Word
        Invoke-Gate -Body { Exit-GateFailure -Text $line } | Should -Be $script:commandFailed
        $script:published | Where-Object { $_ -eq $line } | Should -Be $line
        Should -Not -Invoke Publish-GateLine -ParameterFilter { $Text -eq ($script:gateThrewLine -f $line) }
    }
}

Describe 'Exit-GateRun' {
    BeforeEach {
        Register-RowPublisher
        $script:after = $null
    }
    It 'control: outside Invoke-Gate it throws a GateFailure rather than ending the process' {
        $script:gateInsideInvoke = $false
        { Exit-GateRun -Code $script:commandSucceeded } | Should -Throw -ErrorId $script:gateFailureId
    }
    It 'must-stop: inside Invoke-Gate the body ends at the call, returning its code and printing no thrown-error line' {
        $code = Get-GeneratedNumber
        Invoke-Gate -Body { Exit-GateRun -Code $code; $script:after = Get-Word } | Should -Be $code
        $script:after | Should -BeNullOrEmpty
        Should -Not -Invoke Publish-GateLine -ParameterFilter { $Text -eq ($script:gateThrewLine -f $script:gateRunCompleted) }
    }
    It 'must-leave: Invoke-Gate before the next run, so a call outside it is refused instead of unwinding' {
        $null = Invoke-Gate -Body { Exit-GateRun -Code $script:commandSucceeded }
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
        Initialize-GateRunCount
        $script:gateProbeSteps = $null
        $script:gateSlot = $null
        $script:gateReportedSteps = @()
        $script:gateUsedModules = [Collections.Generic.List[string]]::new()
        $script:gateStartedAt = $null
        $script:after = $null
        Register-RowPublisher
        Mock Get-GateSupersedingLanding { $null }
        Mock Get-GateDrift { $null }
        $script:revoked = [Collections.Generic.List[string]]::new()
        $script:saved = [Collections.Generic.List[string]]::new()
        $script:freed = [Collections.Generic.List[string]]::new()
        $script:unreached = [Collections.Generic.List[string]]::new()
        $script:mark = Get-Word
        Mock Revoke-StepVerdict { $script:revoked.Add($Name) }
        Mock Save-GateRun { $script:saved.Add($verdict) }
        Mock Exit-GateSlot { $script:freed.Add($script:mark) }
        Mock Write-UnreachedStep { $script:unreached.Add($script:mark) }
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
        Invoke-Gate -Body { Complete-Gate } | Should -Be $script:commandSucceeded
        @($script:calls) | Should -Be @($landing, $drift, $script:gatePassedVerdict, $exit,($script:gateVerdictLine -f $script:gateLabel, $script:gatePassedVerdict))
    }
    It 'must-fail: a gate with failing steps saves FAILED, says how many and returns 1' {
        $script:failures = Get-GeneratedNumber
        Invoke-Gate -Body { Complete-Gate } | Should -Be $script:commandFailed
        $script:saved | Should -Be $script:gateFailedVerdict
        $script:published | Where-Object { $_ -eq ($script:gateFailedLine -f $script:failures) } | Should -Be ($script:gateFailedLine -f $script:failures)
    }
    It 'must-fail: a gate whose verdicts drifted revokes the moved ones and saves DRIFTED' {
        $moved = Get-Word
        Mock Get-GateDrift { [pscustomobject]@{ Steps = @($moved) } }
        $null = Invoke-Gate -Body { Complete-Gate }
        $script:revoked | Should -Be $moved
        $script:saved | Should -Be $script:gateDriftedVerdict
    }
    It 'must-fail: a drifted gate with no failing step says DRIFTED, never PASSED, and returns 1' {
        Mock Get-GateDrift { [pscustomobject]@{ Steps = @(Get-Word) } }
        Invoke-Gate -Body { Complete-Gate } | Should -Be $script:commandFailed
        $drifted = $script:gateVerdictLine -f $script:gateLabel, $script:gateDriftedVerdict
        $script:published | Where-Object { $_ -eq $drifted } | Should -Be $drifted
        Should -Not -Invoke Publish-GateLine -ParameterFilter { $Text -eq ($script:gateVerdictLine -f $script:gateLabel, $script:gatePassedVerdict) }
    }
    It 'control: a gate with no drift revokes nothing' {
        $null = Invoke-Gate -Body { Complete-Gate }
        $script:revoked | Should -BeNullOrEmpty
    }
    It 'must-free: a probe frees the slot and saves no run' {
        $script:gateProbeSteps = @(Get-Word)
        Invoke-Gate -Body { Complete-Gate } | Should -Be $script:commandSucceeded
        $script:freed | Should -Be $script:mark
        $script:saved | Should -BeNullOrEmpty
        $script:published | Where-Object { $_ -eq $script:probePassedLine } | Should -Be $script:probePassedLine
    }
    It 'must-stop: a gate superseded by a landing ends on that landing''s code and saves no run of its own' {
        $code = Get-GeneratedNumber
        Mock Get-GateSupersedingLanding { @{ verdict = Get-Name } }
        Mock Stop-SupersededGate { Exit-GateRun -Code $code }
        Invoke-Gate -Body { Complete-Gate } | Should -Be $code
        $script:saved | Should -BeNullOrEmpty
    }
    It 'must-stop: Stop-GateRun names the unreached steps, saves FAILED and ends the body there' {
        Invoke-Gate -Body { Stop-GateRun (Get-Word) (Get-Word); $script:after = Get-Word } | Should -Be $script:commandFailed
        $script:after | Should -BeNullOrEmpty
        $script:unreached | Should -Be $script:mark
        $script:saved | Should -Be $script:gateFailedVerdict
    }
}

Describe 'Get-GateOutputDirectory' {
    BeforeAll {
        function Get-GateSlotDirectory { throw [InvalidOperationException]::new() }
    }
    It 'must-make: the repo''s own folder under the gate slot directory' {
        $script:slot = Get-Folder
        Mock Get-GateSlotDirectory { $script:slot }
        $script:made = [Collections.Generic.List[string]]::new()
        Mock New-GateDirectory { $script:made.Add($Path) }
        $repo = Get-Name
        Get-GateOutputDirectory $repo | Should -Be (Join-Path $script:slot $repo)
        $script:made | Should -Be (Join-Path $script:slot $repo)
    }
}

Describe 'Assert-StepInputsDeclared' {
    BeforeEach {
        $script:step = Get-Word
        $script:stray = Get-Word
        $script:gateDeclaredSteps = @($script:step)
        $script:gateVolatileSteps = @()
        $script:stops = [Collections.Generic.List[string]]::new()
        $script:rows = [Collections.Generic.List[string]]::new()
        Mock Stop-GateRun { $script:stops.Add($detail) }
        Mock Write-Row { $script:rows.Add("$verdict $detail") }
    }
    It 'must-block: a registered step that declares no inputs stops the gate' {
        $script:gateStepInputs = @{}
        Assert-StepInputsDeclared
        $script:stops | Should -Be ($script:gateNoInputsProblem -f $script:step)
    }
    It 'control: every registered step declaring inputs passes, counting them' {
        $script:gateStepInputs = @{ $script:step = @(Get-Word) }
        Assert-StepInputsDeclared
        $script:stops | Should -BeNullOrEmpty
        $script:rows | Should -Be "$($script:gatePassVerdict) $($script:gateInputsDeclaredDetail -f $script:gateDeclaredSteps.Count)"
    }
    It 'must-block: inputs declared for a step that is not registered' {
        $script:gateStepInputs = @{ $script:step = @(Get-Word); $script:stray = @(Get-Word) }
        Assert-StepInputsDeclared
        $script:stops | Should -Be ($script:gateInputsUnregistered -f $script:stray)
    }
    It 'must-block: a volatile step that is not registered' {
        $script:gateStepInputs = @{ $script:step = @(Get-Word) }
        $script:gateVolatileSteps = @($script:stray)
        Assert-StepInputsDeclared
        $script:stops | Should -Be ($script:gateVolatileUnregistered -f $script:stray)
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
        $script:saved = [Collections.Generic.List[string]]::new()
        Mock Save-GateRun { $script:saved.Add($verdict) }
        Mock Get-StepCarryDecision { [ordered]@{ decision = Get-Word } }
        Mock Get-CarriedVerdict { $null }
    }
    It 'must-carry: its own PASS on these inputs, reporting when it passed and naming nothing owed' {
        $at = Get-Word
        Mock Get-StepCarryDecision { [ordered]@{ decision = $script:gateCarriedDecision } }
        Mock Get-CarriedVerdict { @{ at = $at } }
        Test-StepCarried $script:step | Should -BeTrue
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateCarriedVerdict -Detail ($script:gateCarriedDetail -f $at)) }
        Should -Not -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateOwedVerdict -Detail $script:reason) }
        Should -Not -Invoke Save-GateRun
    }
    It 'must-run: an owed step, naming why it is owed and saving the run as RUNNING' {
        Test-StepCarried $script:step | Should -BeFalse
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateOwedVerdict -Detail $script:reason) }
        $script:saved | Should -Be $script:gateRunningVerdict
    }
    It 'must-skip: a step a probe did not name, saving nothing' {
        $script:gateProbeSteps = @(Get-Word)
        Mock Test-ProbedStep { $false }
        Test-StepCarried $script:step | Should -BeTrue
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -eq (Get-RowLine -Name $script:step -Verdict $script:gateSkippedVerdict -Detail $script:gateNotProbedDetail) }
        Should -Not -Invoke Save-GateRun
        Should -Not -Invoke Get-StepCarryDecision
    }
    It 'control: the step a probe named runs, with nothing published but its start' {
        $script:gateProbeSteps = @($script:step)
        Mock Test-ProbedStep { $true }
        Test-StepCarried $script:step | Should -BeFalse
        Should -Not -Invoke Publish-GateLine -ParameterFilter { $Text -notlike ($script:gateStepStartedLine -f $script:step, '*') }
    }
    It 'must-stop: a landing written since the gate started stops it before the step is judged' {
        $script:landing = @{ verdict = Get-Name }
        Mock Get-GateSupersedingLanding { $script:landing }
        $script:stopped = [Collections.Generic.List[object]]::new()
        Mock Stop-SupersededGate { $script:stopped.Add($landing); throw [OperationCanceledException]::new() }
        { Test-StepCarried $script:step } | Should -Throw -ExceptionType ([OperationCanceledException])
        $script:stopped | ForEach-Object { [object]::ReferenceEquals($_, $script:landing) } | Should -Be $true
        Should -Not -Invoke Get-StepCarryDecision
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
        $started = $script:gateStepStartedLine -f $script:step, $script:gateCurrentStepStartedAt
        $script:published | Where-Object { $_ -eq $started } | Should -Be $started
    }
    It 'control: a carried step prints no start' {
        Mock Get-StepCarryDecision { [ordered]@{ decision = $script:gateCarriedDecision } }
        Mock Get-CarriedVerdict { @{ at = Get-Word } }
        $null = Test-StepCarried $script:step
        Should -Not -Invoke Publish-GateLine -ParameterFilter { $Text -like ($script:gateStepStartedLine -f $script:step, '*') }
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
        $script:runRows = [Collections.Generic.List[string]]::new()
        $script:verdicts = [Collections.Generic.List[string]]::new()
        $script:saved = [Collections.Generic.List[string]]::new()
        Mock Add-GateRunRow { $script:runRows.Add("$name $verdict") }
        Mock Save-StepVerdict { $script:verdicts.Add("$name $verdict") }
        Mock Save-GateRun { $script:saved.Add($verdict) }
    }
    It 'must-save: a gate''s PASS as the step''s verdict' {
        Write-Row $script:step $script:gatePassVerdict (Get-Word)
        $script:verdicts | Should -Be "$($script:step) $($script:gatePassVerdict)"
    }
    It 'control: a probe''s FAIL is a run row and saves no verdict' {
        $script:gateProbeSteps = @($script:step)
        Write-Row $script:step $script:gateFailVerdict (Get-Word)
        $script:runRows | Should -Be "$($script:step) $($script:gateFailVerdict)"
        $script:verdicts | Should -BeNullOrEmpty
    }
    It 'must-clear: a finished row is saved while the gate runs, its step no longer in flight' {
        $script:gateStartedAt = Get-Word
        $script:gateCurrentStep = $script:step
        $script:gateCurrentStepStartedAt = Get-Word
        Mock Save-GateRun { $script:saved.Add($verdict); $script:savedStep = $script:gateCurrentStep; $script:savedAt = $script:gateCurrentStepStartedAt }
        Write-Row $script:step $script:gatePassVerdict (Get-Word)
        $script:saved | Should -Be $script:gateRunningVerdict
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
        $script:runRows = [Collections.Generic.List[object]]::new()
        Mock Add-GateRunRow { $script:runRows.Add([pscustomobject]@{ Name = $name; Verdict = $verdict; Detail = $detail }) }
    }
    It 'must-find: a step the gate never reported is NOT REACHED, and one reported under a longer row name is not' {
        $script:gateReportedSteps = @("$($script:first) $(Get-Word)")
        Write-UnreachedStep
        $script:runRows | ForEach-Object { "$($_.Name) $($_.Verdict)" } | Should -Be "$($script:second) $($script:gateNotReachedVerdict)"
    }
    It 'must-say: a gate stopped by fail-fast says so by default' {
        Write-UnreachedStep
        $script:runRows.Detail | Should -Be $script:gateFailFastReason
    }
    It 'control: a run with no fail-fast names its own reason instead' {
        $reason = Get-Word
        Write-UnreachedStep -Reason $reason
        $script:runRows.Detail | Should -Be $reason
    }
    It 'control: a probe names no unreached step' {
        $script:gateProbeSteps = @($script:first)
        $script:gateReportedSteps = @()
        Write-UnreachedStep
        Should -Not -Invoke Add-GateRunRow
    }
}

Describe 'Get-StepConcurrency' {
    BeforeEach {
        $script:concurrency = $null
        Mock Get-GateVariable { $script:concurrency } -ParameterFilter { $Name -eq $script:gateStepConcurrencyVariable }
        $script:reserved = Get-GeneratedNumber
        $script:perWorker = Get-GeneratedNumber
        $script:settings = Complete-GateSetting -Parsed @{ $script:settingReservedCoresKey = $script:reserved; $script:settingGbPerWorkerKey = $script:perWorker }
        $script:cores = $null
        $script:memoryGb = $null
        Mock Get-GateCimInstance { [pscustomobject]@{ NumberOfCores = $script:cores } } -ParameterFilter { $ClassName -eq $script:cimProcessorClass }
        Mock Get-GateCimInstance { [pscustomobject]@{ TotalPhysicalMemory = [long]$script:memoryGb * $script:bytesPerGigabyte } } -ParameterFilter { $ClassName -eq $script:cimComputerClass }
        $script:processors = $null
        Mock Get-GateProcessorCount { $script:processors }
    }
    It 'must-use: half the logical processors when the processor class cannot be read' {
        $workers = Get-GeneratedNumber
        $script:processors = ($script:reserved + $workers) * $script:logicalProcessorsPerCore
        $script:memoryGb = $script:perWorker * $script:processors
        Mock Get-GateCimInstance { throw [InvalidOperationException]::new() } -ParameterFilter { $ClassName -eq $script:cimProcessorClass }
        Get-StepConcurrency -Settings $script:settings | Should -Be $workers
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
        $script:memoryGb = $script:perWorker * $workers - $script:memoryRoundingGb
        Get-StepConcurrency -Settings $script:settings | Should -Be $workers
    }
    It 'must-run: one on a machine with no core to spare, never none' {
        $script:cores = $script:reserved
        $script:memoryGb = $script:perWorker * $script:cores
        Get-StepConcurrency -Settings $script:settings | Should -Be $script:leastConcurrency
    }
    It 'must-take: the concurrency variable over the hardware' {
        $script:concurrency = Get-GeneratedNumber
        Get-StepConcurrency -Settings $script:settings | Should -Be $script:concurrency
    }
    It 'control: an override below one is ignored' {
        $workers = Get-GeneratedNumber
        $script:cores = $script:reserved + $workers
        $script:memoryGb = $script:perWorker * $script:cores
        $script:concurrency = $script:leastConcurrency - (Get-GeneratedNumber)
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
        $script:runRows = [Collections.Generic.List[string]]::new()
        Mock Add-GateRunRow { $script:runRows.Add("$name $verdict $detail") }
        $script:producer, $script:independent, $script:consumer = (Get-Word), (Get-Word), (Get-Word)
    }
    It 'must-skip: a consumer whose producer failed is NOT REACHED naming that producer, never PASS' {
        $script:gateRunRows = @([ordered]@{ name = $script:producer; verdict = $script:gateFailVerdict }, [ordered]@{ name = $script:independent; verdict = $script:gatePassVerdict })
        $failed = @(Get-FailedStep -Step @($script:producer, $script:independent))
        $failed | Should -Be @($script:producer)
        Write-PrerequisiteUnreached -Step @($script:consumer) -Failed $failed
        $script:runRows | Should -Be "$($script:consumer) $($script:gateNotReachedVerdict) $($script:gatePrerequisiteReason -f $script:producer)"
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
        Initialize-GateRunCount
        $script:gateReportedSteps = @()
        $script:gateRunRows = [Collections.Generic.List[object]]::new()
        $script:ran = [Collections.Generic.List[string]]::new()
        Mock Test-StepCarried { $false }
        Mock Publish-GateRow { }
        Mock Add-GateRunRow { $script:gateRunRows.Add([ordered]@{ name = $name; verdict = $verdict; detail = $detail }) }
        Mock Write-Row { $script:gateRunRows.Add([ordered]@{ name = $name; verdict = $verdict; detail = $detail }) }
        $script:mark = Get-Word
        $script:unreached = [Collections.Generic.List[string]]::new()
        $script:completed = [Collections.Generic.List[string]]::new()
        $script:saved = [Collections.Generic.List[string]]::new()
        Mock Write-UnreachedStep { $script:unreached.Add($script:mark) }
        Mock Complete-Gate { $script:completed.Add($script:mark) }
        Mock Save-GateRun { $script:saved.Add($verdict) }
        $script:build, $script:tests, $script:lint = (Get-Word), (Get-Word), (Get-Word)
    }
    It 'must-continue: a red step ends only its own block, its consumer is NOT REACHED naming it, and an independent step still runs' {
        $after = Get-Word
        Invoke-GateStep -Name $script:build -Body { $script:ran.Add($script:build); Stop-GateRun $script:build (Get-Word); $script:ran.Add($after) }
        Invoke-GateStep -Name $script:tests -Needs @($script:build) -Body { $script:ran.Add($script:tests) }
        Invoke-GateStep -Name $script:lint -Body { $script:ran.Add($script:lint) }
        @($script:ran) | Should -Be @($script:build, $script:lint)
        $failed = @($script:gateRunRows | Where-Object { $_.verdict -eq $script:gateFailVerdict })
        $failed.name | Should -Be $script:build
        $script:failures | Should -Be $failed.Count
        $consumer = @($script:gateRunRows | Where-Object { $_.name -eq $script:tests })
        $consumer.verdict | Should -Be $script:gateNotReachedVerdict
        $consumer.detail | Should -Be ($script:gatePrerequisiteReason -f $script:build)
        Should -Not -Invoke Complete-Gate
        Should -Not -Invoke Write-UnreachedStep
    }
    It 'control: a Stop-GateRun outside any step block still ends the gate, naming the steps it never reached' {
        Stop-GateRun $script:build (Get-Word)
        $script:unreached | Should -Be $script:mark
        $script:completed | Should -Be $script:mark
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
        Should -Not -Invoke Test-StepCarried
        $script:saved | Should -Be $script:gateRunningVerdict
    }
}

Describe 'Complete-FastTier' {
    BeforeEach {
        $script:mark = Get-Word
        $script:unreached = [Collections.Generic.List[string]]::new()
        $script:completed = [Collections.Generic.List[string]]::new()
        Mock Write-UnreachedStep { $script:unreached.Add($Reason) }
        Mock Complete-Gate { $script:completed.Add($script:mark) }
    }
    It 'must-end: a failed fast step leaves every step not yet reported NOT REACHED, naming the tier, and completes the gate' {
        $script:failures = Get-GeneratedNumber
        Complete-FastTier
        $script:unreached | Should -Be ($script:gateFastTierReason -f $script:failures)
        $script:completed | Should -Be $script:mark
    }
    It 'control: a fast tier with no failure goes on to the full tier' {
        Initialize-GateRunCount
        Complete-FastTier
        $script:unreached | Should -BeNullOrEmpty
        $script:completed | Should -BeNullOrEmpty
    }
}
