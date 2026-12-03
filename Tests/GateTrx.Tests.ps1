#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateTrx.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    function Get-TrxText {
        [OutputType([string])]
        param([int]$Executed = 10, [int]$Failed = 0, [int]$NotExecuted = 0)
        $failure = if ($Failed) { '<UnitTestResult testName="Adds" outcome="Failed"><Output><ErrorInfo><Message>expected 2</Message></ErrorInfo></Output></UnitTestResult>' } else { '' }
        "<TestRun><Results>$failure</Results><ResultSummary>" +
        "<Counters executed=`"$Executed`" failed=`"$Failed`" notExecuted=`"$NotExecuted`" /></ResultSummary></TestRun>"
    }
}

Describe 'Test-Trx' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw "stopped: $detail" }
        $script:trx = "results-$(New-Guid).trx"
        $script:trxText = Get-TrxText
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { $script:trxText }
    }

    It 'passes a clean run at or above the floor' {
        $script:trxText = Get-TrxText -Executed 10
        Test-Trx -Name 'Unit tests' -trx $script:trx -exit 0 -floor 10
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -like 'executed 10 (floor 10)*' }
        Should -Invoke Read-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $script:trx }
    }
    It 'records its own module, so an edit to GateTrx.ps1 reruns the steps that called it' {
        Test-Trx -Name 'Unit tests' -trx $script:trx -exit 0 -floor 10
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq 'GateTrx.ps1' }
    }
    It 'passes a TRX whose counters carry no notExecuted and which lists no results' {
        $script:trxText = '<TestRun><ResultSummary><Counters executed="4" failed="0" /></ResultSummary></TestRun>'
        Test-Trx -Name 'Unit tests' -trx $script:trx -exit 0 -floor 4
        Should -Invoke Write-Row -ParameterFilter { $verdict -eq 'PASS' -and $detail -ceq 'executed 4 (floor 4), failed 0, not executed 0, exit 0' }
    }
    It 'stops a run below the floor' {
        $script:trxText = Get-TrxText -Executed 9
        { Test-Trx -Name 'Unit tests' -trx $script:trx -exit 0 -floor 10 } | Should -Throw 'stopped: executed 9 (floor 10)*'
    }
    It 'stops a run with a failed test and prints it' {
        $script:trxText = Get-TrxText -Failed 1
        { Test-Trx -Name 'Unit tests' -trx $script:trx -exit 0 -floor 1 } | Should -Throw 'stopped:*failed 1*'
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*Adds: expected 2*' }
    }
    It 'stops a run that left tests unexecuted' {
        $script:trxText = Get-TrxText -NotExecuted 2
        { Test-Trx -Name 'Unit tests' -trx $script:trx -exit 0 -floor 1 } | Should -Throw 'stopped:*not executed 2*'
    }
    It 'stops a run that exited nonzero even with clean counters' {
        { Test-Trx -Name 'Unit tests' -trx $script:trx -exit 1 -floor 1 } | Should -Throw 'stopped:*exit 1'
    }
    It 'stops when no TRX was written' {
        Mock Test-GateFile { $false }
        { Test-Trx -Name 'Unit tests' -trx $script:trx -exit 1 -floor 1 } | Should -Throw 'stopped: no TRX (exit 1)'
        Should -Invoke Read-GateFileText -Times 0 -Exactly
    }
}
