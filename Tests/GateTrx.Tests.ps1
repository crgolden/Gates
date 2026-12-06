#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateTrx.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    function Get-TrxResult([string]$Test, [string]$Outcome, [string]$Message) {
@"
<UnitTestResult testName="$Test" outcome="$Outcome"><Output><ErrorInfo><Message>$Message</Message></ErrorInfo></Output></UnitTestResult>
"@
    }
    function Get-TrxText([int]$Executed, [int]$Failed = 0, [int]$NotExecuted = 0, [string]$Results) {
@"
<TestRun><Results>$Results</Results><ResultSummary><Counters executed="$Executed" failed="$Failed" notExecuted="$NotExecuted" /></ResultSummary></TestRun>
"@
    }
}

Describe 'Test-Trx' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }
        Mock Stop-GateRun { throw $detail }
        $script:step = Get-LowercaseToken
        $script:trx = Get-LowercaseToken
        $script:floor = Get-GeneratedNumber
        $script:trxText = Get-TrxText -Executed $script:floor
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { $script:trxText }
    }

    It 'passes a clean run at the floor' {
        Test-Trx -Name $script:step -trx $script:trx -exit 0 -floor $script:floor
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $verdict -eq $script:gatePassVerdict -and $detail -ceq ($script:trxDetail -f $script:floor, $script:floor, 0, 0, 0) }
        Should -Invoke Read-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $script:trx }
    }
    It 'records the module that defines it, so an edit to that file reruns the steps that called it' {
        Test-Trx -Name $script:step -trx $script:trx -exit 0 -floor $script:floor
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq (Split-Path -Leaf (Get-Command Test-Trx).ScriptBlock.File) }
    }
    It 'passes a TRX whose counters carry no notExecuted and which lists no results' {
        $script:trxText = @"
<TestRun><ResultSummary><Counters executed="$($script:floor)" failed="0" /></ResultSummary></TestRun>
"@
        Test-Trx -Name $script:step -trx $script:trx -exit 0 -floor $script:floor
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $verdict -eq $script:gatePassVerdict -and $detail -ceq ($script:trxDetail -f $script:floor, $script:floor, 0, 0, 0) }
    }
    It 'stops a run below the floor' {
        $script:trxText = Get-TrxText -Executed ($script:floor - 1)
        { Test-Trx -Name $script:step -trx $script:trx -exit 0 -floor $script:floor } | Should -Throw -ExpectedMessage ($script:trxDetail -f ($script:floor - 1), $script:floor, 0, 0, 0)
    }
    It 'stops a run with a failed test and prints it' {
        $test, $message = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:trxText = Get-TrxText -Executed $script:floor -Failed 1 -Results (Get-TrxResult -Test $test -Outcome (Get-UppercaseToken) -Message $message)
        { Test-Trx -Name $script:step -trx $script:trx -exit 0 -floor $script:floor } | Should -Throw -ExpectedMessage ($script:trxDetail -f $script:floor, $script:floor, 1, 0, 0)
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq ($script:trxFailureLine -f $test, $message) }
    }
    It 'control: a passed result in a failed run is not printed' {
        $results = Get-TrxResult -Test (Get-LowercaseToken) -Outcome $script:trxPassedOutcome -Message (Get-LowercaseToken)
        $script:trxText = Get-TrxText -Executed $script:floor -Failed 1 -Results $results
        { Test-Trx -Name $script:step -trx $script:trx -exit 0 -floor $script:floor } | Should -Throw
        Should -Invoke Publish-GateLine -Times 0 -Exactly
    }
    It 'stops a run that left tests unexecuted' {
        $notExecuted = Get-GeneratedNumber
        $script:trxText = Get-TrxText -Executed $script:floor -NotExecuted $notExecuted
        { Test-Trx -Name $script:step -trx $script:trx -exit 0 -floor $script:floor } | Should -Throw -ExpectedMessage ($script:trxDetail -f $script:floor, $script:floor, 0, $notExecuted, 0)
    }
    It 'stops a run that exited nonzero even with clean counters' {
        $exit = Get-GeneratedNumber
        { Test-Trx -Name $script:step -trx $script:trx -exit $exit -floor $script:floor } | Should -Throw -ExpectedMessage ($script:trxDetail -f $script:floor, $script:floor, 0, 0, $exit)
    }
    It 'stops when no TRX was written' {
        Mock Test-GateFile { $false }
        $exit = Get-GeneratedNumber
        { Test-Trx -Name $script:step -trx $script:trx -exit $exit -floor $script:floor } | Should -Throw -ExpectedMessage ($script:trxMissing -f $exit)
        Should -Invoke Read-GateFileText -Times 0 -Exactly
    }
}
