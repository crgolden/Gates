$script:testLanguageLaunch = @{
    '.py'  = @{ Language = 'python'; Pattern = '\[\s*["''](?:pwsh|powershell|node)(?:\.exe)?["'']\s*,|\bos\.system\(\s*["''](?:pwsh|powershell|node)\b' }
    '.ps1' = @{ Language = 'pwsh'; Pattern = '(?:^|[=({;|]|&&)\s*(?:&\s*)?(?:python3?|py|pytest|node)(?:\.exe)?(?=\s|\)|$)|\bStart-Process\s+(?:-FilePath\s+)?(?:python3?|py|node)\b' }
    '.ts'  = @{ Language = 'node'; Pattern = '\b(?:spawn|spawnSync|exec|execSync|execFile|execFileSync|execa)\s*\(\s*[''"`](?:python3?|py|pwsh|powershell|dotnet)\b' }
    '.cs'  = @{ Language = 'dotnet'; Pattern = '(?:\bnew\s+ProcessStartInfo\s*\(\s*|\bFileName\s*=\s*)"(?:python3?|py|pwsh|powershell|node)(?:\.exe)?"' }
}
$script:testLanguageLaunch['.tsx'] = $script:testLanguageLaunch['.ts']
$script:testLanguageLaunch['.js'] = $script:testLanguageLaunch['.ts']
$script:testLanguageLaunch['.mjs'] = $script:testLanguageLaunch['.ts']

function Test-TestLanguageExtension([string]$Extension) {
    $script:testLanguageLaunch.ContainsKey($Extension)
}

function Get-TestLanguageCode([string]$Extension, [string]$Line) {
    if ($Extension -eq '.ps1') { return $Line -replace "'[^']*'", "''" -replace '"[^"]*"', '""' }
    return $Line
}

function Select-TestLanguageViolation([string]$Area, [object[]]$Findings, [string]$Extension, [int]$Launches = 1) {
    if ($Extension -eq '.py' -and $Launches -eq 0) { return }
    if ($Area -eq 'test-integration' -and @($Findings).Count -le 2) { return }
    $Findings
}

function Get-TestLanguageFileFinding([string]$Extension, [string]$Area, [string[]]$Lines) {
    $launches = if (Test-ProcessLaunchExtension -Extension $Extension) { @(Get-ProcessLaunchLine -Extension $Extension -Lines $Lines).Count } else { 1 }
    foreach ($finding in @(Select-TestLanguageViolation -Area $Area -Findings @(Get-TestLanguageRow -Extension $Extension -Lines $Lines) -Extension $Extension -Launches $launches)) {
        [pscustomobject]@{ Line = $finding.Line; Raw = $finding.Raw; Category = 'test-launches-another-language'; Disposition = "rewrite-in-$($finding.Language)" }
    }
}

function Get-TestLanguageRow([string]$Extension, [string[]]$Lines) {
    $launch = $script:testLanguageLaunch[$Extension]
    $comment = if ($Extension -in '.py', '.ps1') { '^\s*#' } else { '^\s*//' }
    foreach ($i in @(Get-OutsideHereStringIndex -Extension $Extension -Lines $Lines)) {
        $line = $Lines[$i]
        if ($line -match $comment -or $line -match '^\s*["'']') { continue }
        if ((Get-TestLanguageCode -Extension $Extension -Line $line) -match $launch.Pattern) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line; Language = $launch.Language }
        }
    }
}

function Get-OutsideHereStringIndex([string]$Extension, [string[]]$Lines) {
    $inHereString = $false
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Extension -ne '.ps1') { $i; continue }
        if ($inHereString) { $inHereString = $Lines[$i] -notmatch '^[''"]@'; continue }
        if ($Lines[$i] -match '@[''"]\s*$') { $inHereString = $true; continue }
        $i
    }
}
