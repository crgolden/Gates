#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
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
    function Get-TrxText([int]$Executed, [string[]]$Failed = @(), [string[]]$NotExecuted = @(), [string]$Results) {
@"
<TestRun><Results>$Results</Results><ResultSummary><Counters executed="$Executed" failed="$($Failed.Count)" notExecuted="$($NotExecuted.Count)" /></ResultSummary></TestRun>
"@
    }
}

Describe 'Test-Trx' {
    BeforeAll {
        Mock Use-GateModule { $script:modules.Add($module) }
        Mock Write-Row { $script:rows.Add("$name $verdict $detail") }
        Mock Publish-GateLine { $script:lines.Add($Text) }
        Mock Stop-GateRun { throw $detail }
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { $script:reads.Add($Path); $script:trxText }
    }
    BeforeEach {
        $script:none = @()
        $script:rows = [Collections.Generic.List[string]]::new()
        $script:reads = [Collections.Generic.List[string]]::new()
        $script:modules = [Collections.Generic.List[string]]::new()
        $script:lines = [Collections.Generic.List[string]]::new()
        $script:step = Get-LowercaseToken
        $script:trx = Get-LowercaseToken
        $script:floor = Get-GeneratedNumber
        $script:trxText = Get-TrxText -Executed $script:floor
    }

    It 'passes a clean run at the floor' {
        Test-Trx -Name $script:step -trx $script:trx -exit $script:commandSucceeded -floor $script:floor
        $script:rows | Should -BeExactly "$($script:step) $($script:gatePassVerdict) $($script:trxDetail -f $script:floor, $script:floor, $script:none.Count, $script:none.Count, $script:commandSucceeded)"
        $script:reads | Should -Be $script:trx
    }
    It 'records the module that defines it, so an edit to that file reruns the steps that called it' {
        Test-Trx -Name $script:step -trx $script:trx -exit $script:commandSucceeded -floor $script:floor
        $script:modules | Should -Be (Split-Path -Leaf ${function:Test-Trx}.File)
    }
    It 'passes a TRX whose counters carry no notExecuted and which lists no results' {
        $script:trxText = @"
<TestRun><ResultSummary><Counters executed="$($script:floor)" failed="$($script:none.Count)" /></ResultSummary></TestRun>
"@
        Test-Trx -Name $script:step -trx $script:trx -exit $script:commandSucceeded -floor $script:floor
        $script:rows | Should -BeExactly "$($script:step) $($script:gatePassVerdict) $($script:trxDetail -f $script:floor, $script:floor, $script:none.Count, $script:none.Count, $script:commandSucceeded)"
    }
    It 'stops a run below the floor' {
        $executed = Get-GeneratedNumber
        $script:floor = $executed + (Get-GeneratedNumber)
        $script:trxText = Get-TrxText -Executed $executed
        { Test-Trx -Name $script:step -trx $script:trx -exit $script:commandSucceeded -floor $script:floor } |
            Should -Throw -ExpectedMessage ($script:trxDetail -f $executed, $script:floor, $script:none.Count, $script:none.Count, $script:commandSucceeded)
    }
    It 'stops a run with a failed test and prints it' {
        $test, $message = (Get-LowercaseToken), (Get-LowercaseToken)
        $failed = @($test)
        $script:trxText = Get-TrxText -Executed $script:floor -Failed $failed -Results (Get-TrxResult -Test $test -Outcome (Get-UppercaseToken) -Message $message)
        { Test-Trx -Name $script:step -trx $script:trx -exit $script:commandSucceeded -floor $script:floor } |
            Should -Throw -ExpectedMessage ($script:trxDetail -f $script:floor, $script:floor, $failed.Count, $script:none.Count, $script:commandSucceeded)
        $script:lines | Should -Be ($script:trxFailureLine -f $test, $message)
    }
    It 'control: a passed result in a failed run is not printed' {
        $results = Get-TrxResult -Test (Get-LowercaseToken) -Outcome $script:trxPassedOutcome -Message (Get-LowercaseToken)
        $script:trxText = Get-TrxText -Executed $script:floor -Failed @(Get-LowercaseToken) -Results $results
        { Test-Trx -Name $script:step -trx $script:trx -exit $script:commandSucceeded -floor $script:floor } | Should -Throw
        $script:lines | Should -BeNullOrEmpty
    }
    It 'stops a run that left tests unexecuted' {
        $notExecuted = @((Get-LowercaseToken), (Get-LowercaseToken))
        $script:trxText = Get-TrxText -Executed $script:floor -NotExecuted $notExecuted
        { Test-Trx -Name $script:step -trx $script:trx -exit $script:commandSucceeded -floor $script:floor } |
            Should -Throw -ExpectedMessage ($script:trxDetail -f $script:floor, $script:floor, $script:none.Count, $notExecuted.Count, $script:commandSucceeded)
    }
    It 'stops a run that exited nonzero even with clean counters' {
        $exit = Get-GeneratedNumber
        { Test-Trx -Name $script:step -trx $script:trx -exit $exit -floor $script:floor } |
            Should -Throw -ExpectedMessage ($script:trxDetail -f $script:floor, $script:floor, $script:none.Count, $script:none.Count, $exit)
    }
    It 'stops when no TRX was written' {
        Mock Test-GateFile { $false }
        $exit = Get-GeneratedNumber
        { Test-Trx -Name $script:step -trx $script:trx -exit $exit -floor $script:floor } | Should -Throw -ExpectedMessage ($script:trxMissing -f $exit)
        $script:reads | Should -BeNullOrEmpty
    }
}
