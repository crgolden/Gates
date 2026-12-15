Set-StrictMode -Version Latest
$script:AnalyzedExtensions = @('.ps1', '.psm1', '.psd1')
$script:analyzerRunKey = '{0} {1} {2}'
$script:analyzerFindingLine = '{0}:{1} {2} {3}'
$script:analyzerSummaryLine = '{0} finding(s) from PSScriptAnalyzer {1}; analyzed {2} file(s), carried {3} on unchanged content'
$script:analyzerCacheRunKey = 'runKey'
$script:analyzerCacheFilesKey = 'files'
$script:analyzerCacheDigestKey = 'digest'
$script:analyzerCacheFindingsKey = 'findings'
$script:analyzerFindingLineKey = 'line'
$script:analyzerFindingRuleKey = 'rule'
$script:analyzerFindingMessageKey = 'message'
$script:analyzerStagingFormat = '{0}.{1}'
$script:analyzerStagingGuidFormat = 'N'
$script:analyzerCacheDepth = 5
$script:analyzerReportSeparator = '/'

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
    if ($cache -isnot [Collections.IDictionary] -or $cache[$script:analyzerCacheRunKey] -ne $RunKey -or $cache[$script:analyzerCacheFilesKey] -isnot [Collections.IDictionary]) { return @{} }
    $entries = @{}
    $cachedFiles = $cache[$script:analyzerCacheFilesKey]
    foreach ($relative in $cachedFiles.Keys) {
        $entry = $cachedFiles[$relative]
        if ($entry -is [Collections.IDictionary] -and $entry[$script:analyzerCacheDigestKey] -is [string] -and $entry[$script:analyzerCacheFindingsKey] -is [Collections.IEnumerable]) { $entries[$relative] = $entry }
    }
    return $entries
}

function Save-AnalyzerCache([string]$CachePath, [string]$RunKey, [hashtable]$Files) {
    New-GateDirectory -Path (Split-Path -Parent $CachePath)
    $staging = $script:analyzerStagingFormat -f $CachePath, [guid]::NewGuid().ToString($script:analyzerStagingGuidFormat)
    Write-GateFileText -Path $staging -Text (@{ $script:analyzerCacheRunKey = $RunKey; $script:analyzerCacheFilesKey = $Files } | ConvertTo-Json -Depth $script:analyzerCacheDepth -Compress)
    Move-GateFile -Path $staging -Destination $CachePath
}

function Get-FileFinding([string]$File, [string]$Settings) {
    return @(Invoke-GateAnalyzer -Path $File -Options @{ Settings = $Settings } | ForEach-Object {
            @{ $script:analyzerFindingLineKey = $_.Line; $script:analyzerFindingRuleKey = $_.RuleName; $script:analyzerFindingMessageKey = $_.Message }
        })
}

function Get-ScriptAnalyzerReport([string]$Path, [string]$Settings, [string]$Version, [string]$CachePath) {
    Import-GateModule -Name PSScriptAnalyzer -RequiredVersion $Version
    $root = Get-GateItemPath -Path $Path
    $runKey = $script:analyzerRunKey -f $Version, $PSVersionTable.PSVersion, (Get-GateFileHash -Path $Settings)
    $cached = Read-AnalyzerCache -CachePath $CachePath -RunKey $runKey
    $files = @{}
    $analyzed = [Collections.Generic.List[string]]::new()
    foreach ($file in Get-AnalyzedFile -Root $root) {
        $relative = [IO.Path]::GetRelativePath($root, $file).Replace([IO.Path]::DirectorySeparatorChar, $script:analyzerReportSeparator)
        $digest = Get-GateFileHash -Path $file
        $entry = $cached[$relative]
        if ($null -eq $entry -or $entry[$script:analyzerCacheDigestKey] -ne $digest) {
            $entry = @{ $script:analyzerCacheDigestKey = $digest; $script:analyzerCacheFindingsKey = @(Get-FileFinding -File $file -Settings $Settings) }
            $analyzed.Add($relative)
        }
        $files[$relative] = $entry
    }
    Save-AnalyzerCache -CachePath $CachePath -RunKey $runKey -Files $files
    $lines = @(foreach ($relative in $files.Keys | Sort-Object) {
            foreach ($finding in $files[$relative][$script:analyzerCacheFindingsKey]) {
                $script:analyzerFindingLine -f $relative, $finding[$script:analyzerFindingLineKey], $finding[$script:analyzerFindingRuleKey], $finding[$script:analyzerFindingMessageKey]
            }
        })
    $carried = $files.Count - $analyzed.Count
    [pscustomobject]@{
        Lines    = $lines + ($script:analyzerSummaryLine -f $lines.Count, $Version, $analyzed.Count, $carried)
        ExitCode = if ($lines.Count) { $script:commandFailed } else { $script:commandSucceeded }
    }
}
