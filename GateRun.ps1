Set-StrictMode -Version Latest
$script:failures = 0
$script:gateExitCode = $null
$script:gateCompleted = $false
$script:gateInsideInvoke = $false
$script:gateReportedSteps = @()
$script:leastConcurrency = 1
$script:memoryRoundingGb = 1
$script:logicalProcessorsPerCore = 2
$script:pythonSuffix = '.py'
$script:powerShellLintSuffixes = @('.ps1', '.psd1')
$script:pythonCommand = 'python'
$script:ruffModule = @('-m', 'ruff')
$script:ruffCheckArguments = @('check')
$script:ruffFormatArguments = @('format', '--check')
$script:ruffRuns = @(, $script:ruffCheckArguments + , $script:ruffFormatArguments)
$script:ruffFindingLine = 'ruff {0}: {1}'
$script:lintFindingJoin = ' | '
$script:ruffProbeFailure = "PROBE: FAILED (lint in the probed file; the full gate's ruff steps would fail it): {0}"
$script:typeCheckProbeFailure = "PROBE: FAILED (a type error in the probed file; the full gate's mypy step would fail it): {0}"
$script:analyzerProbeFailure = "PROBE: FAILED (lint in the probed file; the full gate's PSScriptAnalyzer step would fail it): {0}"
$script:gateNoInputsProblem = "'{0}' declares no inputs"
$script:gateVolatileUnregistered = "'{0}' is declared volatile but is not a registered step, so the step it meant would carry"
$script:gateInputsUnregistered = "'{0}' declares inputs but is not a registered step"
$script:gateProblemJoin = '; '
$script:gateInputsDeclaredDetail = '{0} steps, each with its inputs'
$script:gateNotProbedDetail = 'not probed'
$script:gateCarriedDetail = 'passed {0} on these exact inputs'
$script:gateFastTierReason = 'the fail-fast tier failed ({0} step(s)); fix it and run the gate again'
$script:gateFailFastReason = 'fail-fast: an earlier step failed'
$script:gatePrerequisiteReason = 'its prerequisite failed: {0}'
$script:gateStepNameJoin = ', '
$script:gateThrewLine = 'GATE: FAILED (the gate script threw: {0})'
$script:gateThrewAtLine = 'the gate script threw at {0}:{1}'
$script:gateStackFramePattern = [regex]::new('(?m)^at [^,\r\n]*, (?<file>[^\r\n]+?): line (?<line>\d+)\r?$')
$script:gateNoCompleteLine = 'GATE: FAILED (the gate script ended without Complete-Gate)'
$script:gateRunCompleted = 'the gate run completed'
$script:gateExitOutsideLine = 'GATE: FAILED (Exit-GateRun {0} was called outside Invoke-Gate, which alone turns a run''s end into its exit code)'
$script:probePassedLine = 'PROBE: PASSED for the one test named; no verdict was saved, so the full gate still runs the step'
$script:probeFailedLine = 'PROBE: FAILED for the one test named; no gate record or verdict was written'
$script:gateVerdictLine = '{0}: {1}'
$script:gateFailedLine = 'GATE: FAILED ({0} failing step(s))'
$script:gateStepStartedLine = '{0}: started {1}'
$script:gateStepConcurrencyVariable = 'GATE_STEP_CONCURRENCY'
$script:cimProcessorClass = 'Win32_Processor'
$script:cimComputerClass = 'Win32_ComputerSystem'
$script:bytesPerGigabyte = 1GB
$script:noFailures = 0
$script:topStepDepth = 0
$script:unmeasuredAmount = 0
$script:stepSecondsDigits = 1
$script:gateFrameFileGroup = 'file'
$script:gateFrameLineGroup = 'line'
$script:stopRunAction = 'Stop'
$script:analyzerProbeFindingFormat = '{0}:{1} {2} {3}'

function Assert-StepInputsDeclared {
    if (-not $script:gateDeclaredSteps.Count) { return }
    $problems = [Collections.Generic.List[string]]::new()
    foreach ($step in $script:gateDeclaredSteps) {
        if (-not $script:gateStepInputs.ContainsKey($step)) { $problems.Add(($script:gateNoInputsProblem -f $step)) }
    }
    foreach ($name in @($script:gateVolatileSteps)) {
        if ($name -cnotin $script:gateDeclaredSteps) { $problems.Add(($script:gateVolatileUnregistered -f $name)) }
    }
    foreach ($name in $script:gateStepInputs.Keys) {
        if ($name -cnotin $script:gateDeclaredSteps) { $problems.Add(($script:gateInputsUnregistered -f $name)) }
    }
    if ($problems.Count) { Stop-GateRun $script:gateStepInputsStep ($problems -join $script:gateProblemJoin) }
    Write-Row -Name $script:gateStepInputsStep -verdict $script:gatePassVerdict -detail ($script:gateInputsDeclaredDetail -f $script:gateDeclaredSteps.Count)
}

function Test-StepCarried([string]$name) {
    if ($null -ne $script:gateProbeSteps) { return Test-ProbeStepSkipped -Name $name }
    $landing = Get-GateSupersedingLanding
    if ($landing) { Stop-SupersededGate $landing }
    $decision = Get-StepCarryDecision $name
    $script:gateCarryDecisions[$name] = $decision
    if ($decision.decision -cne $script:gateCarriedDecision) {
        Publish-GateRow -Name $name -Verdict $script:gateOwedVerdict -Detail (Format-CarryDecision $decision)
    }
    if (Test-VolatileStep $name) { return $false }
    $previous = Get-CarriedVerdict $name
    if ($previous) {
        Use-CarriedVerdict -Name $name -previous $previous
        return $true
    }
    Enter-GateStepInFlight $name
    Save-GateRun $script:gateRunningVerdict
    return $false
}

function Enter-GateStepInFlight([string]$name) {
    $script:gateCurrentStep = $name
    $script:gateCurrentStepStartedAt = (Get-Date).ToUniversalTime().ToString($script:gateMomentFormat)
    Publish-GateLine -Text ($script:gateStepStartedLine -f $name, $script:gateCurrentStepStartedAt)
}

function Enter-AlwaysStep([string]$name) {
    if ($null -ne $script:gateProbeSteps) { return }
    Enter-GateStepInFlight $name
    Save-GateRun $script:gateRunningVerdict
}

function Complete-FastTier {
    if (-not $script:failures) { return }
    Write-UnreachedStep -Reason ($script:gateFastTierReason -f $script:failures)
    Complete-Gate
}

function Test-ProbeStepSkipped([string]$name) {
    $script:gateReportedSteps += $name
    if (Test-ProbedStep $name) {
        Enter-GateStepInFlight $name
        return $false
    }
    Publish-GateRow -Name $name -Verdict $script:gateSkippedVerdict -Detail $script:gateNotProbedDetail
    return $true
}

function Use-CarriedVerdict([string]$name, $previous) {
    $script:gateReportedSteps += $name
    $detail = $script:gateCarriedDetail -f $previous.at
    Add-GateRunRow $name $script:gateCarriedVerdict $detail
    Publish-GateRow -Name $name -Verdict $script:gateCarriedVerdict -Detail $detail
}

function Get-StepConcurrency([Collections.IDictionary]$Settings = (Get-GateSetting)) {
    $override = $script:unmeasuredAmount
    if ([int]::TryParse([string]$(Get-GateVariable $script:gateStepConcurrencyVariable), [ref]$override) -and $override -ge $script:leastConcurrency) { return $override }
    $reserved = [int]$Settings[$script:settingReservedCoresKey]
    $perWorker = [double]$Settings[$script:settingGbPerWorkerKey]
    $cores = $script:unmeasuredAmount
    $memoryGb = $script:unmeasuredAmount
    try { $cores = [int](@(Get-GateCimInstance -ClassName $script:cimProcessorClass) | Measure-Object -Property NumberOfCores -Sum).Sum } catch { $cores = $script:unmeasuredAmount }
    try { $memoryGb = [Math]::Floor((Get-GateCimInstance -ClassName $script:cimComputerClass).TotalPhysicalMemory / $script:bytesPerGigabyte) } catch { $memoryGb = $script:unmeasuredAmount }
    if ($cores -lt $script:leastConcurrency) { $cores = [Math]::Max($script:leastConcurrency, [Math]::Floor((Get-GateProcessorCount) / $script:logicalProcessorsPerCore)) }
    $byMemory = [Math]::Max($script:leastConcurrency, [Math]::Floor(($memoryGb + $script:memoryRoundingGb) / $perWorker))
    return [int][Math]::Max($script:leastConcurrency, [Math]::Min($cores - $reserved, $byMemory))
}

function Get-ProbeLintFailure([string]$file, [string]$analyzerVersion, [string]$analyzerSettings, [string]$typeCheckFolder) {
    if ($file.EndsWith($script:pythonSuffix, [StringComparison]::OrdinalIgnoreCase)) {
        $failures = @(
            Get-ProbeRuffFailure -file $file
            if ($typeCheckFolder) { Get-ProbeTypeFailure -file $file -folder $typeCheckFolder }
        ) | Where-Object { $_ }
        if (-not $failures) { return $null }
        return @($failures) -join $script:lintFindingJoin
    }
    if (@($script:powerShellLintSuffixes | Where-Object { $file.EndsWith($_, [StringComparison]::OrdinalIgnoreCase) }).Count) {
        $findings = @(Get-ProbeScriptAnalyzerFinding -file $file -version $analyzerVersion -settings $analyzerSettings)
        if (-not $findings.Count) { return $null }
        return $script:analyzerProbeFailure -f ($findings -join $script:lintFindingJoin)
    }
    return $null
}

function Get-ProbeRuffFailure([string]$file) {
    $found = foreach ($arguments in $script:ruffRuns) {
        $result = Invoke-GateCommandWithError -Command $script:pythonCommand -Arguments (@($script:ruffModule) + $arguments + @($file))
        if ($result.ExitCode -ne $script:commandSucceeded) { $script:ruffFindingLine -f ($arguments -join ' '), ($result.Output -join "`n").Trim() }
    }
    if (-not $found) { return $null }
    return $script:ruffProbeFailure -f (@($found) -join $script:lintFindingJoin)
}

function Get-ProbeTypeFailure([string]$file, [string]$folder) {
    $result = Use-GateFolder -Path $folder -Body {
        Invoke-GateCommandWithError -Command $script:pythonCommand -Arguments @($script:pythonModuleOption, $script:typeCheckModule, $file)
    }
    if ($result.ExitCode -eq $script:commandSucceeded) { return $null }
    return $script:typeCheckProbeFailure -f ($result.Output -join "`n").Trim()
}

function Get-ProbeScriptAnalyzerFinding([string]$file, [string]$version, [string]$settings) {
    Import-GateModule -Name PSScriptAnalyzer -RequiredVersion $version
    $named = if ($settings) { @{ Settings = $settings } } else { @{} }
    @(Invoke-GateAnalyzer -Path $file -Options $named | ForEach-Object { $script:analyzerProbeFindingFormat -f $file, $_.Line, $_.RuleName, $_.Message })
}

function Write-Row([string]$name, [string]$verdict, [string]$detail) {
    $script:gateReportedSteps += $name
    $elapsed = Get-StepDuration
    $seconds = if ($null -ne $elapsed) { [Math]::Round($elapsed.TotalSeconds, $script:stepSecondsDigits) }
    Add-GateRunRow $name $verdict $detail $seconds
    if (($verdict -in @($script:gatePassVerdict, $script:gateFailVerdict)) -and $null -eq $script:gateProbeSteps) { Save-StepVerdict $name $verdict }
    $script:gateUsedModules.Clear()
    $script:gateCurrentStep = $null
    $script:gateCurrentStepStartedAt = $null
    if ($script:gateStartedAt) { Save-GateRun $script:gateRunningVerdict }
    Publish-GateRow -Name $name -Verdict $verdict -Detail $detail -Seconds $seconds
}

function Write-UnreachedStep([string]$Reason = $script:gateFailFastReason) {
    if ($null -ne $script:gateProbeSteps) { return }
    foreach ($step in $script:gateDeclaredSteps) {
        if (-not ($script:gateReportedSteps | Where-Object { $_.StartsWith($step, [StringComparison]::Ordinal) })) {
            Add-GateRunRow $step $script:gateNotReachedVerdict $Reason
            Publish-GateRow -Name $step -Verdict $script:gateNotReachedVerdict -Detail $Reason
        }
    }
}

function Get-FailedStep([string[]]$Step) {
    $failed = @($script:gateRunRows | Where-Object { $_.verdict -in @($script:gateFailVerdict, $script:gateNotReachedVerdict) } | ForEach-Object { [string]$_.name })
    @($Step | Where-Object { $failed -contains $_ })
}

class StepStopped : System.Exception {
    StepStopped([string]$message) : base($message) {}
}

$script:gateStepDepth = 0

function Initialize-GateRunCount {
    $script:failures = $script:noFailures
    $script:gateStepDepth = $script:topStepDepth
}

function Invoke-GateStep {
    param([Parameter(Mandatory)][string]$Name, [string[]]$Needs = @(), [Parameter(Mandatory)][scriptblock]$Body, [switch]$Always)
    if ($Always) { Enter-AlwaysStep $Name }
    elseif (Test-StepCarried $Name) { return }
    $failed = @(Get-FailedStep -Step $Needs)
    if ($failed.Count) {
        Write-PrerequisiteUnreached -Step @($Name) -Failed $failed
        return
    }
    $script:gateStepDepth++
    try { . $Body }
    catch [StepStopped] { $null = $_ }
    finally { $script:gateStepDepth-- }
}

function Write-PrerequisiteUnreached([string[]]$Step, [string[]]$Failed) {
    $reason = $script:gatePrerequisiteReason -f ($Failed -join $script:gateStepNameJoin)
    foreach ($name in $Step) {
        $script:gateReportedSteps += $name
        Add-GateRunRow $name $script:gateNotReachedVerdict $reason
        Publish-GateRow -Name $name -Verdict $script:gateNotReachedVerdict -Detail $reason
    }
}

class GateFailure : System.Exception {
    GateFailure([string]$message) : base($message) {}
}

function Invoke-Gate([scriptblock]$Body) {
    $InformationPreference = [Management.Automation.ActionPreference]::Continue
    $script:gateExitCode = $null
    $script:gateCompleted = $false
    $script:gateInsideInvoke = $true
    try {
        . $Body | Out-String -Stream | ForEach-Object { Publish-GateLine -Text $_ }
    } catch {
        if ($script:gateCompleted) { return $script:gateExitCode }
        if ($_.Exception.GetType().Name -eq $script:gateFailureId -or $_.FullyQualifiedErrorId -eq $script:gateFailureId) { return $script:commandFailed }
        $frame = $script:gateStackFramePattern.Match([string]$_.ScriptStackTrace)
        if ($frame.Success) { Publish-GateLine -Text ($script:gateThrewAtLine -f $frame.Groups[$script:gateFrameFileGroup].Value, $frame.Groups[$script:gateFrameLineGroup].Value) }
        Publish-GateLine -Text ($script:gateThrewLine -f $_.Exception.Message)
        return $script:commandFailed
    } finally {
        $script:gateInsideInvoke = $false
    }
    if ($null -eq $script:gateExitCode) {
        Publish-GateLine -Text $script:gateNoCompleteLine
        return $script:commandFailed
    }
    return $script:gateExitCode
}

function Exit-GateRun([int]$Code) {
    $script:gateExitCode = $Code
    if ($script:gateInsideInvoke) {
        $script:gateCompleted = $true
        throw $script:gateRunCompleted
    }
    Exit-GateFailure -Text ($script:gateExitOutsideLine -f $Code)
}

function Stop-GateRun {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$name, [string]$detail)
    if ($PSCmdlet.ShouldProcess($name, $script:stopRunAction)) {
        Write-Row -Name $name -verdict $script:gateFailVerdict -detail $detail
        $script:failures++
        if ($script:gateStepDepth -gt $script:topStepDepth) { throw [StepStopped]::new($name) }
        Write-UnreachedStep
        Complete-Gate
    }
}

function Get-GateOutputDirectory([string]$repo) {
    $output = Join-Path (Get-GateSlotDirectory) $repo
    New-GateDirectory -Path $output
    return $output
}

function Complete-Gate {
    if ($null -ne $script:gateProbeSteps) {
        Exit-GateSlot -Slot $script:gateSlot
        $script:gateSlot = $null
        if (-not $script:failures) { Publish-GateLine -Text $script:probePassedLine; Exit-GateRun -Code $script:commandSucceeded }
        Publish-GateLine -Text $script:probeFailedLine
        Exit-GateRun -Code $script:commandFailed
    }
    $landing = Get-GateSupersedingLanding
    if ($landing) { Stop-SupersededGate $landing }
    $drift = Get-GateDrift
    if ($drift) { $drift.Steps | Revoke-StepVerdict }
    $final = if ($drift) { $script:gateDriftedVerdict } elseif (-not $script:failures) { $script:gatePassedVerdict } else { $script:gateFailedVerdict }
    Save-GateRun $final
    Exit-GateSlot -Slot $script:gateSlot
    $script:gateSlot = $null
    if ($drift) { Publish-GateLine -Text ($script:gateVerdictLine -f $script:gateLabel, $script:gateDriftedVerdict); Exit-GateRun -Code $script:commandFailed }
    if (-not $script:failures) { Publish-GateLine -Text ($script:gateVerdictLine -f $script:gateLabel, $script:gatePassedVerdict); Exit-GateRun -Code $script:commandSucceeded }
    Publish-GateLine -Text ($script:gateFailedLine -f $script:failures)
    Exit-GateRun -Code $script:commandFailed
}
