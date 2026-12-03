#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSarif.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
}

Describe 'Test-Sarif' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }; Mock Publish-GateRow { Publish-GateLine -Text ([GateRow]::new($Name, $Verdict, $Detail, $Seconds).ToString()) }
        Mock Stop-GateRun { throw "stopped: $detail" }
        $script:sarif = "report-$(New-Guid).sarif"
        $script:step = "Step $(New-Guid)"
        $script:report = '{"runs":[{"results":[]}]}'
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { $script:report }
    }

    It 'passes a report with no result, under the step''s own name, so the pass carries' {
        Test-Sarif -Name $script:step -Sarif $script:sarif
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $verdict -eq 'PASS' -and $detail -eq '0 results' }
        Should -Invoke Read-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $script:sarif }
    }
    It 'prints every result and stops the step it names' {
        $script:report = ('{"runs":[{"results":[{"ruleId":"UnusedVariable","message":{"text":"unused x"},' +
            '"locations":[{"physicalLocation":{"artifactLocation":{"uri":"src/A.cs"},"region":{"startLine":12}}}]}]}]}')
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw 'stopped: 1 results (listed above)'
        Should -Invoke Publish-GateLine -ParameterFilter { $Text -like '*UnusedVariable src/A.cs:12 unused x*' }
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:step }
    }
    It 'records its own module, so an edit to GateSarif.ps1 reruns the step' {
        Test-Sarif -Name $script:step -Sarif $script:sarif
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq 'GateSarif.ps1' }
    }
    It 'stops when no report was written' {
        Mock Test-GateFile { $false }
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw 'stopped: no SARIF report written'
        Should -Invoke Read-GateFileText -Times 0 -Exactly
    }
    It 'stops on a report that is not JSON' {
        $script:report = "not json $(New-Guid)"
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw 'stopped: unparsable SARIF*'
    }
}

Describe 'New-InspectCodeCache' {
    It 'clears the caches folder under the gate output and returns it' {
        Mock Clear-GateDirectory { }
        $output = "output-$(New-Guid)"
        $caches = Join-Path $output 'jb-caches'
        New-InspectCodeCache -gateOutput $output | Should -Be $caches
        Should -Invoke Clear-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq $caches }
    }
}
