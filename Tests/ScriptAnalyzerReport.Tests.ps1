#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'ScriptAnalyzerReport.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-Report {
        Get-ScriptAnalyzerReport -Path $script:root -Settings $script:settings -Version $script:version -CachePath $script:cache
    }
    function Get-CleanSummary {
        $script:analyzerSummaryLine -f 0, $script:version, 1, 0
    }
    $script:version = '{0}.{1}.{2}' -f (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)
}

Describe 'Get-ScriptAnalyzerReport' {
    BeforeEach {
        Mock Import-Module { }
        $script:root = Join-Path $TestDrive (Get-LowercaseToken)
        $script:name = "$(Get-LowercaseToken)$($script:AnalyzedExtensions[0])"
        $script:file = Join-Path $script:root $script:name
        $script:settings = Join-Path $TestDrive (Get-LowercaseToken)
        $script:cache = Join-Path (Join-Path $TestDrive (Get-LowercaseToken)) (Get-LowercaseToken)
        $script:files = @{ $script:file = Get-LowercaseToken; $script:settings = Get-LowercaseToken }
        $script:line = Get-GeneratedNumber
        $script:rule = Get-LowercaseToken
        $script:message = Get-LowercaseToken
        $script:finding = [pscustomobject]@{ Line = $script:line; RuleName = $script:rule; Message = $script:message }
        Mock Get-GateItemPath { $Path }
        Mock Get-GateTreeFile { @($script:files.Keys | Where-Object { $_.StartsWith("$Root\", [StringComparison]::Ordinal) }) }
        Mock Get-GateFileHash { $script:files[$Path] }
        Mock Test-GateFile { $script:files.ContainsKey($Path) }
        Mock Read-GateFileText { $script:files[$Path] }
        Mock New-GateDirectory { }
        Mock Write-GateFileText { $script:files[$Path] = $Text }
        Mock Move-GateFile { $script:files[$Destination] = $script:files[$Path]; $script:files.Remove($Path) }
    }
    It 'must-fail: a finding is listed with its path, line and rule, and the exit code is 1' {
        Mock Invoke-ScriptAnalyzer { $script:finding }
        $report = Get-Report
        $report.ExitCode | Should -Be 1
        $report.Lines[0] | Should -Be ($script:analyzerFindingLine -f $script:name, $script:line, $script:rule, $script:message)
    }
    It 'control: no finding gives exit code 0 and the count line only' {
        Mock Invoke-ScriptAnalyzer { }
        $report = Get-Report
        $report.ExitCode | Should -Be 0
        $report.Lines | Should -Be @(Get-CleanSummary)
    }
    It 'must-carry: a file whose content is unchanged is not analyzed again' {
        Mock Invoke-ScriptAnalyzer { }
        $null = Get-Report
        $null = Get-Report
        Should -Invoke Invoke-ScriptAnalyzer -Times 1 -Exactly
    }
    It 'must-carry: a carried file''s finding is still reported and still fails the step' {
        Mock Invoke-ScriptAnalyzer { $script:finding }
        $null = Get-Report
        $report = Get-Report
        $report.ExitCode, $report.Lines[0] | Should -Be @(1, ($script:analyzerFindingLine -f $script:name, $script:line, $script:rule, $script:message))
    }
    It 'must-save: the cache lands at its path through a staging file beside it' {
        Mock Invoke-ScriptAnalyzer { }
        $null = Get-Report
        Should -Invoke Move-GateFile -Times 1 -Exactly -ParameterFilter { $Destination -eq $script:cache -and $Path -like "$($script:cache).*" }
    }
    It 'must-rerun: a file whose content changed is analyzed again' {
        Mock Invoke-ScriptAnalyzer { }
        $null = Get-Report
        $script:files[$script:file] = Get-LowercaseToken
        (Get-Report).Lines[-1] | Should -Be (Get-CleanSummary)
    }
    It 'must-rerun: a changed settings file analyzes every file again' {
        Mock Invoke-ScriptAnalyzer { }
        $null = Get-Report
        $script:files[$script:settings] = Get-LowercaseToken
        (Get-Report).Lines[-1] | Should -Be (Get-CleanSummary)
    }
    It 'control: a cache that is not JSON is read as empty, so every file is analyzed' {
        Mock Invoke-ScriptAnalyzer { }
        $script:files[$script:cache] = "{$(Get-LowercaseToken)"
        (Get-Report).Lines[-1] | Should -Be (Get-CleanSummary)
    }
    It 'control: a file of another extension is never analyzed' {
        Mock Invoke-ScriptAnalyzer { }
        $other = Join-Path $script:root "$(Get-LowercaseToken).$(Get-LowercaseToken)"
        $script:files[$other] = Get-LowercaseToken
        $null = Get-Report
        Should -Invoke Invoke-ScriptAnalyzer -Times 0 -Exactly -ParameterFilter { $Path -eq $other }
    }
    It 'must-pass: the pinned version is loaded and the settings are passed to each file''s analysis' {
        Mock Invoke-ScriptAnalyzer { }
        $null = Get-Report
        Should -Invoke Import-Module -Times 1 -Exactly -ParameterFilter { $RequiredVersion -eq $script:version }
        Should -Invoke Invoke-ScriptAnalyzer -Times 1 -Exactly -ParameterFilter { $Settings -eq $script:settings -and $Path -eq $script:file }
    }
}
