$script:AnalyzedExtensions = @('.ps1', '.psm1', '.psd1')

function Get-AnalyzedFile([string]$Root) {
    return @(Get-GateTreeFile -Root $Root |
            Where-Object { $script:AnalyzedExtensions -contains [IO.Path]::GetExtension($_).ToLowerInvariant() } |
            Sort-Object)
}

function Read-AnalyzerCache([string]$CachePath, [string]$RunKey) {
    if (-not (Test-GateFile -Path $CachePath)) { return @{} }
    try {
        $cache = Read-GateFileText -Path $CachePath | ConvertFrom-Json -AsHashtable
    }
    catch [System.ArgumentException] {
        return @{}
    }
    if ($cache.runKey -ne $RunKey -or $cache.files -isnot [hashtable]) { return @{} }
    return $cache.files
}

function Save-AnalyzerCache([string]$CachePath, [string]$RunKey, [hashtable]$Files) {
    New-GateDirectory -Path (Split-Path -Parent $CachePath)
    $staging = "$CachePath.$([guid]::NewGuid().ToString('N'))"
    Write-GateFileText -Path $staging -Text (@{ runKey = $RunKey; files = $Files } | ConvertTo-Json -Depth 5 -Compress)
    Move-GateFile -Path $staging -Destination $CachePath
}

function Get-FileFinding([string]$File, [string]$Settings) {
    return @(Invoke-ScriptAnalyzer -Path $File -Settings $Settings | ForEach-Object {
            @{ line = $_.Line; rule = $_.RuleName; message = $_.Message }
        })
}

function Get-ScriptAnalyzerReport([string]$Path, [string]$Settings, [string]$Version, [string]$CachePath) {
    Import-Module PSScriptAnalyzer -RequiredVersion $Version
    $root = Get-GateItemPath -Path $Path
    $runKey = '{0} {1} {2}' -f $Version, $PSVersionTable.PSVersion, (Get-GateFileHash -Path $Settings)
    $cached = Read-AnalyzerCache -CachePath $CachePath -RunKey $runKey
    $files = @{}
    $analyzed = 0
    foreach ($file in Get-AnalyzedFile -Root $root) {
        $relative = $file.Substring($root.Length + 1).Replace('\', '/')
        $digest = Get-GateFileHash -Path $file
        $entry = $cached[$relative]
        if ($null -eq $entry -or $entry.digest -ne $digest) {
            $entry = @{ digest = $digest; findings = @(Get-FileFinding -File $file -Settings $Settings) }
            $analyzed++
        }
        $files[$relative] = $entry
    }
    Save-AnalyzerCache -CachePath $CachePath -RunKey $runKey -Files $files
    $lines = @(foreach ($relative in $files.Keys | Sort-Object) {
            foreach ($finding in $files[$relative].findings) { '{0}:{1} {2} {3}' -f $relative, $finding.line, $finding.rule, $finding.message }
        })
    $carried = $files.Count - $analyzed
    [pscustomobject]@{
        Lines    = $lines + "$($lines.Count) finding(s) from PSScriptAnalyzer $Version; analyzed $analyzed file(s), carried $carried on unchanged content"
        ExitCode = [int]($lines.Count -gt 0)
    }
}
