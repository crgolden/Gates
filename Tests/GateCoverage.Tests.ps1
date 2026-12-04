#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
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
@"
<coverage><sources><source>$Source</source></sources><packages><package><classes>$joined</classes></package></packages></coverage>
"@
    }
}

Describe 'ConvertTo-CoverageLineMap' {
    It 'must-cover: a line one class of a file misses and another covers is covered' {
        $name = Get-LowercaseToken
        $missed = Get-GeneratedNumber
        $hit = $missed + 1
        $report = ConvertTo-Cobertura -Source $script:root -Classes @(
            (ConvertTo-CoberturaClass -File $name -Hits @{ $missed = 0; $hit = 1 }),
            (ConvertTo-CoberturaClass -File $name -Hits @{ $missed = Get-GeneratedNumber }))
        $map = ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root
        @($map[$name][$missed], $map[$name][$hit]) | Should -Be @($true, $true)
    }
    It 'control: a line no class covers stays uncovered' {
        $name = Get-LowercaseToken
        $line = Get-GeneratedNumber
        $class = ConvertTo-CoberturaClass -File $name -Hits @{ $line = 0 }
        (ConvertTo-CoverageLineMap -Cobertura (ConvertTo-Cobertura -Source $script:root -Classes @($class, $class)) -RepoRoot $script:root)[$name][$line] | Should -BeFalse
    }
    It 'names a file by its path relative to the repo, with forward slashes' {
        $folder, $subfolder, $name = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $report = ConvertTo-Cobertura -Source (Join-Path $script:root $folder) -Classes @(ConvertTo-CoberturaClass -File (Join-Path $subfolder $name) -Hits @{ (Get-GeneratedNumber) = 1 })
        @((ConvertTo-CoverageLineMap -Cobertura $report -RepoRoot $script:root).Keys) | Should -Be @(($folder, $subfolder, $name) -join '/')
    }
}

Describe 'Format-SonarGenericCoverage' {
    It 'writes each file and line in Sonar generic coverage form' {
        $name = Get-LowercaseToken
        $covered = Get-GeneratedNumber
        $missed = $covered + 1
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
    BeforeEach {
        $script:report = Join-Path $script:root (Get-LowercaseToken)
        $script:name = Get-LowercaseToken
        $script:line = Get-GeneratedNumber
        Mock Read-GateFileText { ConvertTo-Cobertura -Source $script:root -Classes @(ConvertTo-CoberturaClass -File $script:name -Hits @{ $script:line = 1 }) } -ParameterFilter { $Path -eq (Get-CoberturaPath -Report $script:report) }
        Mock Write-GateFileText { }
    }
    It 'must-convert: the step''s own Cobertura file becomes its generic report' {
        Mock Test-GateFile { $true } -ParameterFilter { $Path -eq (Get-CoberturaPath -Report $script:report) }
        Write-SonarGenericCoverage -Report $script:report -RepoRoot $script:root | Should -BeTrue
        Should -Invoke Write-GateFileText -Times 1 -Exactly -ParameterFilter { $Path -eq $script:report -and $Text -like "*$($script:sonarLineToCover -f $script:line, $script:sonarCovered)*" }
    }
    It 'control: a step whose Cobertura file was never written writes no report' {
        Mock Test-GateFile { $false }
        Write-SonarGenericCoverage -Report $script:report -RepoRoot $script:root | Should -BeFalse
        Should -Invoke Write-GateFileText -Times 0 -Exactly
    }
}
