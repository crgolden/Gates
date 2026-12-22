#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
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
        $located, $null = $result.locations
        $location = $located.physicalLocation
        Format-SarifResult $result | Should -Be ($script:sarifResultLine -f $result.ruleId, $location.artifactLocation.uri, $location.region.startLine, $result.message.text)
    }
}

Describe 'Test-Sarif' {
    BeforeAll {
        Mock Use-GateModule { $script:modules.Add($module) }
        Mock Write-Row { $script:rows.Add("$name $verdict $detail") }
        Mock Publish-GateLine { $script:published.Add($Text) }
        Mock Stop-GateRun { $script:stopped.Add($name); throw $detail }
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { $script:reads.Add($Path); '{}' }
        Mock Get-SarifResult { $script:results }
        Mock Format-SarifResult { $Result.ruleId }
    }
    BeforeEach {
        $script:modules = [Collections.Generic.List[string]]::new()
        $script:rows = [Collections.Generic.List[string]]::new()
        $script:published = [Collections.Generic.List[string]]::new()
        $script:stopped = [Collections.Generic.List[string]]::new()
        $script:reads = [Collections.Generic.List[string]]::new()
        $script:sarif = Get-LowercaseToken
        $script:step = Get-LowercaseToken
        $script:results = @()
    }

    It 'passes a report with no result, under the step''s own name, so the pass carries' {
        Test-Sarif -Name $script:step -Sarif $script:sarif
        $script:rows | Should -Be "$($script:step) $($script:gatePassVerdict) $($script:sarifClean)"
        $script:reads | Should -Be $script:sarif
    }
    It 'prints every result and stops the step it names' {
        $script:results = @((Get-SarifFixtureResult), (Get-SarifFixtureResult))
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw ($script:sarifFailed -f $script:results.Count)
        $script:published | Should -Be $script:results.ruleId
        $script:stopped | Should -Be $script:step
    }
    It 'records the module that defines it, so an edit to that file reruns the step' {
        Test-Sarif -Name $script:step -Sarif $script:sarif
        $script:modules | Should -Be (Split-Path -Leaf ${function:Test-Sarif}.File)
    }
    It 'stops when no report was written' {
        Mock Test-GateFile { $false }
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw $script:sarifMissing
        Should -Not -Invoke Read-GateFileText
    }
    It 'stops on a report that is not JSON' {
        Mock Read-GateFileText { Get-LowercaseToken }
        { Test-Sarif -Name $script:step -Sarif $script:sarif } | Should -Throw ($script:sarifUnparsable -f '*')
    }
}

Describe 'New-InspectCodeCache' {
    It 'clears the caches folder under the gate output and returns it' {
        $script:cleared = [Collections.Generic.List[string]]::new()
        Mock Clear-GateDirectory { $script:cleared.Add($Path) }
        $output = Get-LowercaseToken
        $caches = Join-Path $output $script:inspectCodeCacheFolder
        New-InspectCodeCache -gateOutput $output | Should -Be $caches
        $script:cleared | Should -Be $caches
    }
}
