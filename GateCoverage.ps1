Set-StrictMode -Version Latest
$script:coberturaSuffix = '.cobertura.xml'
$script:coberturaNoHits = 0
$script:coberturaSourcePath = '/coverage/sources/source'
$script:sonarCoverageOpen = '<coverage version="1">'
$script:sonarFileOpen = '  <file path="{0}">'
$script:sonarLineToCover = '    <lineToCover lineNumber="{0}" covered="{1}"/>'
$script:sonarFileClose = '  </file>'
$script:sonarCoverageClose = '</coverage>'
$script:sonarCovered = 'true'
$script:sonarUncovered = 'false'
$script:coberturaClassPath = '//class'
$script:coberturaLinePath = 'lines/line'

function Get-CoberturaPath([string]$Report) {
    "$Report$script:coberturaSuffix"
}

function Get-CoverageRelativePath([string]$Name, [string]$Source, [string]$Root) {
    $full = if ([IO.Path]::IsPathRooted($Name) -or -not $Source) { $Name } else { [IO.Path]::Combine($Source, $Name) }
    $full = [IO.Path]::GetFullPath($full)
    $relative = if ($full.StartsWith($Root + [IO.Path]::DirectorySeparatorChar, [StringComparison]::OrdinalIgnoreCase)) { [IO.Path]::GetRelativePath($Root, $full) } else { $full }
    return $relative -replace '\\', '/'
}

function ConvertTo-CoverageLineMap([string]$Cobertura, [string]$RepoRoot) {
    $root = [IO.Path]::GetFullPath($RepoRoot).TrimEnd('\', '/')
    $files = [Collections.Generic.SortedDictionary[string, Collections.Generic.SortedDictionary[int, bool]]]::new([StringComparer]::Ordinal)
    $report = [xml]$Cobertura
    $source, $null = @($report.SelectNodes($script:coberturaSourcePath) | ForEach-Object { $_.InnerText } | Where-Object { $_ })
    foreach ($class in @($report.SelectNodes($script:coberturaClassPath))) {
        $relative = Get-CoverageRelativePath -Name ([string]$class.filename) -Source ([string]$source) -Root $root
        if (-not $files.ContainsKey($relative)) { $files[$relative] = [Collections.Generic.SortedDictionary[int, bool]]::new() }
        $lines = $files[$relative]
        foreach ($line in @($class.SelectNodes($script:coberturaLinePath))) {
            $number = [int]$line.number
            $lines[$number] = ([long]$line.hits -gt $script:coberturaNoHits) -or ($lines.ContainsKey($number) -and $lines[$number])
        }
    }
    return $files
}

function Format-SonarGenericCoverage($Files) {
    $builder = [Text.StringBuilder]::new()
    [void]$builder.AppendLine($script:sonarCoverageOpen)
    foreach ($file in $Files.Keys) {
        [void]$builder.AppendLine(($script:sonarFileOpen -f [Security.SecurityElement]::Escape($file)))
        foreach ($entry in $Files[$file].GetEnumerator()) {
            $covered = if ($entry.Value) { $script:sonarCovered } else { $script:sonarUncovered }
            [void]$builder.AppendLine(($script:sonarLineToCover -f $entry.Key, $covered))
        }
        [void]$builder.AppendLine($script:sonarFileClose)
    }
    [void]$builder.Append($script:sonarCoverageClose)
    return $builder.ToString()
}

function Write-SonarGenericCoverage([string]$Report, [string]$RepoRoot) {
    $cobertura = Get-CoberturaPath -Report $Report
    if (-not (Test-GateFile -Path $cobertura)) { return $false }
    Write-GateFileText -Path $Report -Text (Format-SonarGenericCoverage -Files (ConvertTo-CoverageLineMap -Cobertura (Read-GateFileText -Path $cobertura) -RepoRoot $RepoRoot))
    return $true
}
