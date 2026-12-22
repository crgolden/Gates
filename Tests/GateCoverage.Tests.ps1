#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateCoverage.ps1')
    Mock Test-GateFile { throw [InvalidOperationException]::new() }
    Mock Read-GateFileText { throw [InvalidOperationException]::new() }
    Mock Write-GateFileText { throw [InvalidOperationException]::new() }
    $script:root = Join-Path $TestDrive (Get-LowercaseToken)
    function ConvertTo-CoberturaLine([int]$Number, [int]$Hits) {
@"
<line number="$Number" hits="$Hits"/>
"@
    }
    function ConvertTo-CoberturaClass([string]$File, [hashtable]$Hits) {
        $lines = -join @($Hits.Keys | Sort-Object | ForEach-Object { ConvertTo-CoberturaLine -Number $_ -Hits $Hits[$_] })
@"
<class filename="$File"><lines>$lines</lines></class>
"@
    }
    function ConvertTo-Cobertura([string]$Source, [string[]]$Classes) {
        $joined = -join $Classes
        $sources = if ($Source) {
@"
<sources><source>$Source</source></sources>
"@
        }
@"
<coverage>$sources<packages><package><classes>$joined</classes></package></packages></coverage>
"@
    }
}

Describe 'ConvertTo-CoverageLineMap' {
    It 'must-cover: a line one class of a file misses and another covers is covered' {
        $name = Get-LowercaseToken
        $missed = Get-GeneratedNumber
        $hit = $missed + (Get-GeneratedNumber)
        $report = ConvertTo-Cobertura -Source $script:root -Classes @(
            (ConvertTo-CoberturaClass -File $name -Hits @{ $missed = $script:coberturaNoHits; $hit = Get-GeneratedNumber }),
            (ConvertTo-CoberturaClass -File $name -Hits @{ $missed = Get-GeneratedNumber }))
        $map = ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root
        @($map[$name][$missed], $map[$name][$hit]) | Should -Be @($true, $true)
    }
    It 'control: a line no class covers stays uncovered' {
        $name = Get-LowercaseToken
        $line = Get-GeneratedNumber
        $class = ConvertTo-CoberturaClass -File $name -Hits @{ $line = $script:coberturaNoHits }
        (ConvertTo-CoverageLineMap -Cobertura (ConvertTo-Cobertura -Source $script:root -Classes @($class, $class)) -RepoRoot $script:root)[$name][$line] | Should -BeFalse
    }
    It 'names a file by its path relative to the repo, with forward slashes' {
        $folder, $subfolder, $name = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $report = ConvertTo-Cobertura -Source (Join-Path $script:root $folder) -Classes @(ConvertTo-CoberturaClass -File (Join-Path $subfolder $name) -Hits @{ (Get-GeneratedNumber) = Get-GeneratedNumber })
        @((ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root).Keys) | Should -Be @(($folder, $subfolder, $name) -join '/')
    }
    It 'control: a report naming no source keeps each class''s own path' {
        $name = Get-LowercaseToken
        $file = Join-Path $script:root $name
        $report = ConvertTo-Cobertura -Source $null -Classes @(ConvertTo-CoberturaClass -File $file -Hits @{ (Get-GeneratedNumber) = Get-GeneratedNumber })
        @((ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root).Keys) | Should -Be @($name)
    }
}

Describe 'Format-SonarGenericCoverage' {
    It 'writes each file and line in Sonar generic coverage form' {
        $name = Get-LowercaseToken
        $covered = Get-GeneratedNumber
        $missed = $covered + (Get-GeneratedNumber)
        $text = Format-SonarGenericCoverage -Files ([ordered]@{ $name = [ordered]@{ $covered = $true; $missed = $false } })
        $text -split [Environment]::NewLine | Should -Be @(
            $script:sonarCoverageOpen,
            ($script:sonarFileOpen -f $name),
            ($script:sonarLineToCover -f $covered, $script:sonarCovered),
            ($script:sonarLineToCover -f $missed, $script:sonarUncovered),
            $script:sonarFileClose,
            $script:sonarCoverageClose)
    }
}

Describe 'Write-SonarGenericCoverage' {
    BeforeAll {
        Mock Read-GateFileText { ConvertTo-Cobertura -Source $script:root -Classes @(ConvertTo-CoberturaClass -File $script:name -Hits @{ $script:line = Get-GeneratedNumber }) } -ParameterFilter { $Path -eq (Get-CoberturaPath -Report $script:report) }
        Mock Write-GateFileText { $script:written.Add($Path); $script:texts.Add($Text) }
    }
    BeforeEach {
        $script:report = Join-Path $script:root (Get-LowercaseToken)
        $script:name = Get-LowercaseToken
        $script:line = Get-GeneratedNumber
        $script:written = [Collections.Generic.List[string]]::new()
        $script:texts = [Collections.Generic.List[string]]::new()
    }
    It 'must-convert: the step''s own Cobertura file becomes its generic report' {
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq (Get-CoberturaPath -Report $script:report) }
        Write-SonarGenericCoverage -Report $script:report -RepoRoot $script:root | Should -BeTrue
        $script:written | Should -Be $script:report
        $script:texts -split [Environment]::NewLine | Where-Object { $_ -eq ($script:sonarLineToCover -f $script:line, $script:sonarCovered) } | Should -Be ($script:sonarLineToCover -f $script:line, $script:sonarCovered)
    }
    It 'control: a step whose Cobertura file was never written writes no report' {
        Mock Test-GateFile { $false }
        Write-SonarGenericCoverage -Report $script:report -RepoRoot $script:root | Should -BeFalse
        Should -Not -Invoke Write-GateFileText
    }
}
