$script:failures = 0
$script:gateReportedSteps = @()

function Assert-StepInputsDeclared {
    if ($script:gateDeclaredSteps.Count -eq 0) { return }
    $problems = [Collections.Generic.List[string]]::new()
    foreach ($step in $script:gateDeclaredSteps) {
        if (-not $script:gateStepInputs.ContainsKey($step)) { $problems.Add("'$step' declares no inputs") }
    }
    foreach ($name in @($script:gateVolatileSteps)) {
        if ($name -cnotin $script:gateDeclaredSteps) { $problems.Add("'$name' is declared volatile but is not a registered step, so the step it meant would carry") }
    }
    foreach ($name in $script:gateStepInputs.Keys) {
        if ($name -cnotin $script:gateDeclaredSteps) { $problems.Add("'$name' declares inputs but is not a registered step") }
    }
    if ($problems.Count -gt 0) { Stop-GateRun 'Step inputs declared' ($problems -join '; ') }
    Write-Row -Name 'Step inputs declared' -verdict 'PASS' -detail "$($script:gateDeclaredSteps.Count) steps, each with its inputs"
}

function Test-StepCarried([string]$name) {
    if ($null -ne $script:gateProbeSteps) { return Test-ProbeStepSkipped -Name $name }
    $landing = Get-GateSupersedingLanding
    if ($landing) { Stop-SupersededGate $landing }
    $decision = Get-StepCarryDecision $name
    $script:gateCarryDecisions[$name] = $decision
    if ($decision.decision -cne 'carried') {
        Publish-GateRow -Name $name -Verdict 'OWED' -Detail (Format-CarryDecision $decision)
    }
    if (Test-VolatileStep $name) { return $false }
    $previous = Get-CarriedVerdict $name
    if ($previous) {
        Use-CarriedVerdict -Name $name -previous $previous
        return $true
    }
    $script:gateCurrentStep = $name
    $script:gateCurrentStepStartedAt = (Get-Date).ToUniversalTime().ToString('o')
    Save-GateRun 'RUNNING'
    return $false
}

function Enter-AlwaysStep([string]$name) {
    if ($null -ne $script:gateProbeSteps) { return }
    $script:gateCurrentStep = $name
    $script:gateCurrentStepStartedAt = (Get-Date).ToUniversalTime().ToString('o')
    Save-GateRun 'RUNNING'
}

function Complete-FastTier {
    if ($script:failures -eq 0) { return }
    Write-UnreachedStep -Reason "the fail-fast tier failed ($script:failures step(s)); fix it and run the gate again"
    Complete-Gate
}

function Test-ProbeStepSkipped([string]$name) {
    $script:gateReportedSteps += $name
    if (Test-ProbedStep $name) {
        $script:gateCurrentStep = $name
        $script:gateCurrentStepStartedAt = (Get-Date).ToUniversalTime().ToString('o')
        return $false
    }
    Publish-GateRow -Name $name -Verdict 'SKIPPED' -Detail 'not probed'
    return $true
}

function Use-CarriedVerdict([string]$name, $previous) {
    $script:gateReportedSteps += $name
    Add-GateRunRow $name 'CARRIED' "passed $($previous.at) on these exact inputs"
    Publish-GateRow -Name $name -Verdict 'CARRIED' -Detail "passed $($previous.at) on these exact inputs"
}

function Get-StepConcurrency($Settings = (Get-GateSetting)) {
    $override = 0
    if ([int]::TryParse([string]$(Get-GateVariable 'GATE_STEP_CONCURRENCY'), [ref]$override) -and $override -ge 1) { return $override }
    $reserved = [int]$Settings.stepConcurrencyReservedCores
    $perWorker = [double]$Settings.stepConcurrencyGbPerWorker
    $cores = 0
    $memoryGb = 0
    try { $cores = [int](@(Get-CimInstance Win32_Processor -ErrorAction Stop) | Measure-Object -Property NumberOfCores -Sum).Sum } catch { $cores = 0 }
    try { $memoryGb = [Math]::Floor((Get-CimInstance Win32_ComputerSystem -ErrorAction Stop).TotalPhysicalMemory / 1GB) } catch { $memoryGb = 0 }
    if ($cores -lt 1) { $cores = [Math]::Max(1, [Math]::Floor([Environment]::ProcessorCount / 2)) }
    $byMemory = [Math]::Max(1, [Math]::Floor(($memoryGb + 1) / $perWorker))
    return [int][Math]::Max(1, [Math]::Min($cores - $reserved, $byMemory))
}

function Get-ProbeLintFailure([string]$file, [string]$analyzerVersion, [string]$analyzerSettings) {
    if ($file.EndsWith('.py', [StringComparison]::OrdinalIgnoreCase)) {
        $found = foreach ($arguments in @(, @('check') + , @('format', '--check'))) {
            $result = Invoke-GateCommandWithError -Command 'python' -Arguments (@('-m', 'ruff') + $arguments + @($file))
            if ($result.ExitCode -ne 0) { "ruff $($arguments -join ' '): $(($result.Output -join "`n").Trim())" }
        }
        if (-not $found) { return $null }
        return "PROBE: FAILED (lint in the probed file; the full gate's ruff steps would fail it): $(@($found) -join ' | ')"
    }
    if ($file.EndsWith('.ps1', [StringComparison]::OrdinalIgnoreCase) -or $file.EndsWith('.psd1', [StringComparison]::OrdinalIgnoreCase)) {
        $findings = @(Get-ProbeScriptAnalyzerFinding -file $file -version $analyzerVersion -settings $analyzerSettings)
        if (-not $findings.Count) { return $null }
        return "PROBE: FAILED (lint in the probed file; the full gate's PSScriptAnalyzer step would fail it): $($findings -join ' | ')"
    }
    return $null
}

function Get-ProbeScriptAnalyzerFinding([string]$file, [string]$version, [string]$settings) {
    Import-Module PSScriptAnalyzer -RequiredVersion $version
    $named = if ($settings) { @{ Settings = $settings } } else { @{} }
    @(Invoke-ScriptAnalyzer -Path $file @named | ForEach-Object { '{0}:{1} {2} {3}' -f $file, $_.Line, $_.RuleName, $_.Message })
}

function Write-Row([string]$name, [string]$verdict, [string]$detail) {
    $script:gateReportedSteps += $name
    $elapsed = Get-StepDuration
    $seconds = if ($null -ne $elapsed) { [Math]::Round($elapsed.TotalSeconds, 1) }
    Add-GateRunRow $name $verdict $detail $seconds
    if (($verdict -in @('PASS', 'FAIL')) -and $null -eq $script:gateProbeSteps) { Save-StepVerdict $name $verdict }
    $script:gateUsedModules.Clear()
    $script:gateCurrentStep = $null
    $script:gateCurrentStepStartedAt = $null
    if ($script:gateStartedAt) { Save-GateRun 'RUNNING' }
    Publish-GateRow -Name $name -Verdict $verdict -Detail $detail -Seconds $seconds
}

function Write-UnreachedStep([string]$Reason = 'fail-fast: an earlier step failed') {
    if ($null -ne $script:gateProbeSteps) { return }
    foreach ($step in $script:gateDeclaredSteps) {
        if (-not ($script:gateReportedSteps | Where-Object { $_.StartsWith($step, [StringComparison]::Ordinal) })) {
            Add-GateRunRow $step 'NOT REACHED' $Reason
            Publish-GateRow -Name $step -Verdict 'NOT REACHED' -Detail $Reason
        }
    }
}

function Get-FailedStep([string[]]$Step) {
    $failed = @($script:gateRunRows | Where-Object { $_.verdict -in @('FAIL', 'NOT REACHED') } | ForEach-Object { [string]$_.name })
    @($Step | Where-Object { $failed -contains $_ })
}

class StepStopped : System.Exception {
    StepStopped([string]$message) : base($message) {}
}

$script:gateStepDepth = 0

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
    catch [StepStopped] { Write-Verbose "step '$Name' failed and ended; the gate goes on: $($_.Exception.Message)" }
    finally { $script:gateStepDepth-- }
}

function Write-PrerequisiteUnreached([string[]]$Step, [string[]]$Failed) {
    $reason = "its prerequisite failed: $($Failed -join ', ')"
    foreach ($name in $Step) {
        $script:gateReportedSteps += $name
        Add-GateRunRow $name 'NOT REACHED' $reason
        Publish-GateRow -Name $name -Verdict 'NOT REACHED' -Detail $reason
    }
}

class GateFailure : System.Exception {
    GateFailure([string]$message) : base($message) {}
}

function Invoke-Gate([scriptblock]$Body) {
    $InformationPreference = 'Continue'
    $script:gateExitCode = $null
    $script:gateCompleted = $false
    $script:gateInsideInvoke = $true
    try {
        . $Body | Out-String -Stream | ForEach-Object { Publish-GateLine -Text $_ }
    } catch {
        if ($script:gateCompleted) { return $script:gateExitCode }
        if ($_.Exception.GetType().Name -eq 'GateFailure' -or $_.FullyQualifiedErrorId -eq 'GateFailure') { return 1 }
        Publish-GateLine -Text "GATE: FAILED (the gate script threw: $($_.Exception.Message))"
        return 1
    } finally {
        $script:gateInsideInvoke = $false
    }
    if ($null -eq $script:gateExitCode) {
        Publish-GateLine -Text 'GATE: FAILED (the gate script ended without Complete-Gate)'
        return 1
    }
    return $script:gateExitCode
}

function Exit-GateRun([int]$Code) {
    $script:gateExitCode = $Code
    if ($script:gateInsideInvoke) {
        $script:gateCompleted = $true
        throw 'the gate run completed'
    }
    Exit-GateFailure -Text "GATE: FAILED (Exit-GateRun $Code was called outside Invoke-Gate, which alone turns a run's end into its exit code)"
}

function Stop-GateRun {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$name, [string]$detail)
    if ($PSCmdlet.ShouldProcess($name, 'Stop')) {
        Write-Row -Name $name -verdict 'FAIL' -detail $detail
        $script:failures++
        if ($script:gateStepDepth -gt 0) { throw [StepStopped]::new($name) }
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
        if ($script:failures -eq 0) { Publish-GateLine -Text 'PROBE: PASSED for the one test named; no verdict was saved, so the full gate still runs the step'; Exit-GateRun -Code 0 }
        Publish-GateLine -Text 'PROBE: FAILED for the one test named; no gate record or verdict was written'
        Exit-GateRun -Code 1
    }
    $landing = Get-GateSupersedingLanding
    if ($landing) { Stop-SupersededGate $landing }
    $drift = Get-GateDrift
    if ($drift) { $drift.Steps | Revoke-StepVerdict }
    $final = if ($drift) { 'DRIFTED' } elseif ($script:failures -eq 0) { 'PASSED' } else { 'FAILED' }
    Save-GateRun $final
    Exit-GateSlot -Slot $script:gateSlot
    $script:gateSlot = $null
    if ($script:failures -eq 0) { Publish-GateLine -Text 'GATE: PASSED'; Exit-GateRun -Code 0 }
    Publish-GateLine -Text "GATE: FAILED ($script:failures failing step(s))"
    Exit-GateRun -Code 1
}
