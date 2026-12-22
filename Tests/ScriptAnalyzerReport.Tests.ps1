#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateProcessIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateVariableIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFolderIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateRunspaceIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'ScriptAnalyzerReport.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-Report {
        Get-ScriptAnalyzerReport -Path $script:root -Settings $script:settings -Version $script:version -CachePath $script:cache
    }
    function Get-CleanSummary {
        $script:analyzerSummaryLine -f $script:none.Count, $script:version, $script:sources.Count, $script:none.Count
    }
    $script:none = @()
    $script:version = '{0}.{1}.{2}' -f (Get-GeneratedNumber), (Get-GeneratedNumber), (Get-GeneratedNumber)
}

Describe 'Get-ScriptAnalyzerReport' {
    BeforeAll {
        Mock Import-GateModule { $script:imported.Add($RequiredVersion) }
        Mock Get-GateItemPath { $Path }
        Mock Get-GateTreeFile { @($script:files.Keys | Where-Object { $_.StartsWith("$Root$([IO.Path]::DirectorySeparatorChar)", [StringComparison]::Ordinal) }) }
        Mock Get-GateFileHash { $script:files[$Path] }
        Mock Test-GateFile { $script:files.ContainsKey($Path) }
        Mock Read-GateFileText { $script:files[$Path] }
        Mock New-GateDirectory { }
        Mock Write-GateFileText { $script:files[$Path] = $Text }
        Mock Move-GateFile { $script:moves.Add("$Path $Destination"); $script:files[$Destination] = $script:files[$Path]; $script:files.Remove($Path) }
    }
    BeforeEach {
        $script:imported = [Collections.Generic.List[string]]::new()
        $script:analyzerRuns = [Collections.Generic.List[string]]::new()
        $script:moves = [Collections.Generic.List[string]]::new()
        $script:root = Join-Path $TestDrive (Get-LowercaseToken)
        $extension, $null = $script:AnalyzedExtensions
        $script:name = "$(Get-LowercaseToken)$extension"
        $script:file = Join-Path $script:root $script:name
        $script:sources = @($script:file)
        $script:settings = Join-Path $TestDrive (Get-LowercaseToken)
        $script:cache = Join-Path (Join-Path $TestDrive (Get-LowercaseToken)) (Get-LowercaseToken)
        $script:files = @{ $script:file = Get-LowercaseToken; $script:settings = Get-LowercaseToken }
        $script:line = Get-GeneratedNumber
        $script:rule = Get-LowercaseToken
        $script:message = Get-LowercaseToken
        $script:finding = [pscustomobject]@{ Line = $script:line; RuleName = $script:rule; Message = $script:message }
        $script:listing = $script:analyzerFindingLine -f $script:name, $script:line, $script:rule, $script:message
    }
    It 'must-fail: a finding is listed with its path, line and rule, and the exit code fails' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)"); $script:finding }
        $report = Get-Report
        $listed, $null = $report.Lines
        $report.ExitCode | Should -Be $script:commandFailed
        $listed | Should -Be $script:listing
    }
    It 'control: no finding gives a succeeding exit code and the count line only' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $report = Get-Report
        $report.ExitCode | Should -Be $script:commandSucceeded
        $report.Lines | Should -Be @(Get-CleanSummary)
    }
    It 'must-carry: a file whose content is unchanged is not analyzed again' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $null = Get-Report
        $null = Get-Report
        $script:analyzerRuns | Should -Be "$($script:file) $($script:settings)"
    }
    It 'must-carry: a carried file''s finding is still reported and still fails the step' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)"); $script:finding }
        $null = Get-Report
        $report = Get-Report
        $listed, $null = $report.Lines
        @($report.ExitCode, $listed) | Should -Be @($script:commandFailed, $script:listing)
    }
    It 'must-save: the cache lands at its path through a staging file beside it' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $null = Get-Report
        $staged, $more = $script:moves
        $more | Should -BeNullOrEmpty
        $staged | Should -BeLike "$($script:cache).* $($script:cache)"
    }
    It 'must-rerun: a file whose content changed is analyzed again' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $null = Get-Report
        $script:files[$script:file] = Get-LowercaseToken
        (Get-Report).Lines | Should -Be @(Get-CleanSummary)
    }
    It 'must-rerun: a changed settings file analyzes every file again' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $null = Get-Report
        $script:files[$script:settings] = Get-LowercaseToken
        (Get-Report).Lines | Should -Be @(Get-CleanSummary)
    }
    It 'control: a cache that is not JSON is read as empty, so every file is analyzed' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $script:files[$script:cache] = "{$(Get-LowercaseToken)"
        (Get-Report).Lines | Should -Be @(Get-CleanSummary)
    }
    It 'must-rerun: a cached entry of the current content that holds no findings is analyzed again' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $runKey = $script:analyzerRunKey -f $script:version, $PSVersionTable.PSVersion, $script:files[$script:settings]
        $script:files[$script:cache] = ConvertTo-FixtureJson @{ runKey = $runKey; files = @{ $script:name = @{ digest = $script:files[$script:file] } } }
        $null = Get-Report
        $script:analyzerRuns | Should -Be "$($script:file) $($script:settings)"
    }
    It 'control: a file of another extension is never analyzed' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $other = Join-Path $script:root "$(Get-LowercaseToken).$(Get-LowercaseToken)"
        $script:files[$other] = Get-LowercaseToken
        $null = Get-Report
        $script:analyzerRuns | Should -Be "$($script:file) $($script:settings)"
    }
    It 'must-pass: the pinned version is loaded and the settings are passed to each file''s analysis' {
        Mock Invoke-GateAnalyzer { $script:analyzerRuns.Add("$Path $($Options.Settings)") }
        $null = Get-Report
        $script:imported | Should -Be $script:version
        $script:analyzerRuns | Should -Be "$($script:file) $($script:settings)"
    }
}
