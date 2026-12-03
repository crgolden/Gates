#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCoverage.ps1')
    Mock Test-GateFile { throw 'a unit row reached Test-GateFile without faking it' }
    Mock Read-GateFileText { throw 'a unit row reached Read-GateFileText without faking it' }
    Mock Write-GateFileText { throw 'a unit row reached Write-GateFileText without faking it' }
    $script:root = 'C:\r' + (New-Guid).ToString('N').Substring(0, 6)
    function ConvertTo-CoberturaClass([string]$File, [hashtable]$Hits) {
        $lines = ($Hits.Keys | Sort-Object | ForEach-Object { "<line number=`"$_`" hits=`"$($Hits[$_])`"/>" }) -join ''
        "<class filename=`"$File`"><lines>$lines</lines></class>"
    }
    function ConvertTo-Cobertura([string]$Source, [string[]]$Classes) {
        "<coverage><sources><source>$Source</source></sources><packages><package><classes>$($Classes -join '')</classes></package></packages></coverage>"
    }
}

Describe 'ConvertTo-CoverageLineMap' {
    It 'must-cover: a line one class of a file misses and another covers is covered' {
        $report = ConvertTo-Cobertura -Source $script:root -Classes @(
            (ConvertTo-CoberturaClass -File 'GateRun.ps1' -Hits @{ 3 = 0; 4 = 1 }),
            (ConvertTo-CoberturaClass -File 'GateRun.ps1' -Hits @{ 3 = 2 }))
        $map = ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root
        @($map['GateRun.ps1'][3], $map['GateRun.ps1'][4]) | Should -Be @($true, $true)
    }
    It 'control: a line no class covers stays uncovered' {
        $class = ConvertTo-CoberturaClass -File 'GateRun.ps1' -Hits @{ 7 = 0 }
        (ConvertTo-CoverageLineMap -Cobertura (ConvertTo-Cobertura -Source $script:root -Classes @($class, $class)) -RepoRoot $script:root)['GateRun.ps1'][7] | Should -BeFalse
    }
    It 'names a file by its path relative to the repo, with forward slashes' {
        $report = ConvertTo-Cobertura -Source "$script:root\CodeStyle" -Classes @(ConvertTo-CoberturaClass -File 'Rules\LineText.ps1' -Hits @{ 1 = 1 })
        @((ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root).Keys) | Should -Be @('CodeStyle/Rules/LineText.ps1')
    }
}

Describe 'Format-SonarGenericCoverage' {
    It 'writes each file and line in Sonar generic coverage form' {
        $report = ConvertTo-Cobertura -Source $script:root -Classes @(ConvertTo-CoberturaClass -File 'GateRun.ps1' -Hits @{ 2 = 1; 5 = 0 })
        $text = Format-SonarGenericCoverage -Files (ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root)
        $text | Should -BeLike '<coverage version="1">*<file path="GateRun.ps1">*<lineToCover lineNumber="2" covered="true"/>*<lineToCover lineNumber="5" covered="false"/>*</coverage>'
    }
}

Describe 'Write-SonarGenericCoverage' {
    BeforeEach {
        $script:report = "$script:root\out\pester-$(New-Guid).xml"
        Mock Read-GateFileText { ConvertTo-Cobertura -Source $script:root -Classes @(ConvertTo-CoberturaClass -File 'GateRun.ps1' -Hits @{ 1 = 1 }) } -ParameterFilter { $Path -eq (Get-CoberturaPath -Report $script:report) }
        Mock Write-GateFileText { }
    }
    It 'must-convert: the step''s own Cobertura file becomes its generic report' {
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq (Get-CoberturaPath -Report $script:report) }
        Write-SonarGenericCoverage -Report $script:report -RepoRoot $script:root | Should -BeTrue
        Should -Invoke Write-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $script:report -and $Text -like '*lineNumber="1" covered="true"*' }
    }
    It 'control: a step whose Cobertura file was never written writes no report' {
        Mock Test-GateFile { $false }
        Write-SonarGenericCoverage -Report $script:report -RepoRoot $script:root | Should -BeFalse
        Should -Invoke Write-GateFileText -Times 0 -Exactly
    }
}
