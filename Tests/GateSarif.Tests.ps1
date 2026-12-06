#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSarif.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }

    function Get-SarifFixtureResult {
        $region = [pscustomobject]@{ startLine = Get-GeneratedNumber }
        $location = [pscustomobject]@{ artifactLocation = [pscustomobject]@{ uri = Get-LowercaseToken }; region = $region }
        [pscustomobject]@{ ruleId = Get-UppercaseToken; message = [pscustomobject]@{ text = Get-LowercaseToken }; locations = @([pscustomobject]@{ physicalLocation = $location }) }
    }
}

Describe 'Get-SarifResult' {
    It 'returns every result of every run, in order' {
        $first = Get-SarifFixtureResult
        $second = Get-SarifFixtureResult
        $third = Get-SarifFixtureResult
        $report = [pscustomobject]@{ runs = @([pscustomobject]@{ results = @($first, $second) }, [pscustomobject]@{ results = @($third) }) }
        Get-SarifResult $report | Should -Be @($first, $second, $third)
    }
    It 'returns none for a run with no result' {
        Get-SarifResult ([pscustomobject]@{ runs = @([pscustomobject]@{ results = @() }) }) | Should -BeNullOrEmpty
    }
}

Describe 'Format-SarifResult' {
    It 'names the rule, the file and its line, then the message' {
        $result = Get-SarifFixtureResult
        $location = $result.locations[0].physicalLocation
        Format-SarifResult $result | Should -Be ($script:sarifResultLine -f $result.ruleId, $location.artifactLocation.uri, $location.region.startLine, $result.message.text)
    }
}

Describe 'Test-Sarif' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }
        Mock Stop-GateRun { throw $detail }
        $script:sarif = Get-LowercaseToken
        $script:step = Get-LowercaseToken
        $script:results = @()
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { '{}' }
        Mock Get-SarifResult { $script:results }
        Mock Format-SarifResult { $Result.ruleId }
    }

    It 'passes a report with no result, under the step''s own name, so the pass carries' {
        Test-Sarif -Name $script:step -Sarif $script:sarif
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $verdict -eq $script:gatePassVerdict -and $detail -eq $script:sarifClean }
        Should -Invoke Read-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $script:sarif }
    }
    It 'prints every result and stops the step it names' {
        $script:results = @((Get-SarifFixtureResult), (Get-SarifFixtureResult))
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw ($script:sarifFailed -f $script:results.Count)
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq $script:results[0].ruleId }
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -eq $script:results[1].ruleId }
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:step }
    }
    It 'records the module that defines it, so an edit to that file reruns the step' {
        Test-Sarif -Name $script:step -Sarif $script:sarif
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq (Split-Path -Leaf (Get-Command Test-Sarif).ScriptBlock.File) }
    }
    It 'stops when no report was written' {
        Mock Test-GateFile { $false }
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw $script:sarifMissing
        Should -Invoke Read-GateFileText -Times 0 -Exactly
    }
    It 'stops on a report that is not JSON' {
        Mock Read-GateFileText { Get-LowercaseToken }
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw ($script:sarifUnparsable -f '*')
    }
}

Describe 'New-InspectCodeCache' {
    It 'clears the caches folder under the gate output and returns it' {
        Mock Clear-GateDirectory { }
        $output = Get-LowercaseToken
        $caches = Join-Path $output $script:inspectCodeCacheFolder
        New-InspectCodeCache -gateOutput $output | Should -Be $caches
        Should -Invoke Clear-GateDirectory -Times 1 -Exactly -ParameterFilter { $Path -eq $caches }
    }
}
