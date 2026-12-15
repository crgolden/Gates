Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:pythonLanguage = 'python'
$script:powerShellLanguage = 'pwsh'
$script:nodeLanguage = 'node'
$script:dotnetLanguage = 'dotnet'
$script:launchedPowerShells = @('pwsh', 'powershell')
$script:launchedPythons = @('python', 'python3', 'py')
$script:pytestProgram = 'pytest'
$script:nodeProgram = 'node'
$script:dotnetProgram = 'dotnet'
$script:exeSuffix = '.exe'
$script:osSystemCall = 'os.system'
$script:startProcessCommand = 'Start-Process'
$script:filePathParameter = '-FilePath'
$script:nodeLaunchFunctions = @('spawn', 'spawnSync', 'exec', 'execSync', 'execFile', 'execFileSync', 'execa')
$script:processStartInfoType = 'ProcessStartInfo'
$script:fileNameProperty = 'FileName'
$script:integrationEntryCrossings = 2
$script:testLanguageCategory = 'test-launches-another-language'
$script:rewriteDispositionFormat = 'rewrite-in-{0}'
$script:singleLaunch = 1
$script:noLaunch = 0
$script:launchCommentIndent = '^\s*'
$script:quotedLineStart = '^\s*["'']'
$script:hereStringClose = '^[''"]@'
$script:hereStringOpen = '@[''"]\s*$'

function Join-LaunchAlternative([string[]]$Words) {
    '(?:' + (@($Words | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')'
}

$script:launchExe = '(?:' + [regex]::Escape($script:exeSuffix) + ')?'
$script:launchQuote = '["'']'
$script:pythonLaunchTargets = Join-LaunchAlternative ($script:launchedPowerShells + $script:nodeProgram)
$script:powerShellLaunchTargets = Join-LaunchAlternative ($script:launchedPythons + $script:pytestProgram + $script:nodeProgram)
$script:startProcessTargets = Join-LaunchAlternative ($script:launchedPythons + $script:nodeProgram)
$script:nodeLaunchTargets = Join-LaunchAlternative ($script:launchedPythons + $script:launchedPowerShells + $script:dotnetProgram)
$script:dotnetLaunchTargets = Join-LaunchAlternative ($script:launchedPythons + $script:launchedPowerShells + $script:nodeProgram)

$script:testLanguageLaunch = @{
    $script:pythonModuleExtension = @{
        Language = $script:pythonLanguage
        Pattern  = '\[\s*' + $script:launchQuote + $script:pythonLaunchTargets + $script:launchExe + $script:launchQuote + '\s*,|\b' +
            [regex]::Escape($script:osSystemCall) + '\(\s*' + $script:launchQuote + $script:pythonLaunchTargets + '\b'
    }
    $script:powerShellScriptExtension = @{
        Language = $script:powerShellLanguage
        Pattern  = '(?:^|[=({;|]|&&)\s*(?:&\s*)?' + $script:powerShellLaunchTargets + $script:launchExe + '(?=\s|\)|$)|\b' +
            [regex]::Escape($script:startProcessCommand) + '\s+(?:' + [regex]::Escape($script:filePathParameter) + '\s+)?' + $script:startProcessTargets + '\b'
    }
    $script:csharpSourceExtension = @{
        Language = $script:dotnetLanguage
        Pattern  = '(?:\b' + [regex]::Escape($script:newKeyword) + '\s+' + [regex]::Escape($script:processStartInfoType) + '\s*\(\s*|\b' +
            [regex]::Escape($script:fileNameProperty) + '\s*=\s*)"' + $script:dotnetLaunchTargets + $script:launchExe + '"'
    }
}
$script:nodeLaunch = @{
    Language = $script:nodeLanguage
    Pattern  = '\b' + (Join-LaunchAlternative $script:nodeLaunchFunctions) + '\s*\(\s*[''"`]' + $script:nodeLaunchTargets + '\b'
}
foreach ($extension in $script:scriptExtensions) { $script:testLanguageLaunch[$extension] = $script:nodeLaunch }
$script:testLanguageLaunch[$script:powerShellModuleExtension] = $script:testLanguageLaunch[$script:powerShellScriptExtension]

function Test-TestLanguageExtension([string]$Extension) {
    $script:testLanguageLaunch.ContainsKey($Extension)
}

function Get-TestLanguageCode([string]$Extension, [string]$Line) {
    if ($script:powerShellExtensions -contains $Extension) { return $Line -replace "'[^']*'", "''" -replace '"[^"]*"', '""' }
    return $Line
}

function Select-TestLanguageViolation([string]$Area, [object[]]$Findings, [string]$Extension, [int]$Launches = $script:singleLaunch) {
    if ($Extension -eq $script:pythonModuleExtension -and $Launches -eq $script:noLaunch) { return }
    if ($Area -eq $script:scanIntegrationArea -and @($Findings).Count -le $script:integrationEntryCrossings) { return }
    $Findings
}

function Get-TestLanguageFileFinding([string]$Extension, [string]$Area, [string[]]$Lines) {
    $launches = if (Test-ProcessLaunchExtension -Extension $Extension) { @(Get-ProcessLaunchLine -Extension $Extension -Lines $Lines).Count } else { $script:singleLaunch }
    foreach ($finding in @(Select-TestLanguageViolation -Area $Area -Findings @(Get-TestLanguageLaunchLine -Extension $Extension -Lines $Lines) -Extension $Extension -Launches $launches)) {
        [pscustomobject]@{ Line = $finding.Line; Raw = $finding.Raw; Category = $script:testLanguageCategory; Disposition = ($script:rewriteDispositionFormat -f $finding.Language) }
    }
}

function Get-TestLanguageLaunchLine([string]$Extension, [string[]]$Lines) {
    $launch = $script:testLanguageLaunch[$Extension]
    $mark = if ($script:hashCommentExtensions -contains $Extension) { $script:hashCommentMark } else { $script:slashCommentMark }
    $comment = $script:launchCommentIndent + [regex]::Escape($mark)
    foreach ($i in @(Get-OutsideHereStringIndex -Extension $Extension -Lines $Lines)) {
        $line = $Lines[$i]
        if ($line -match $comment -or $line -match $script:quotedLineStart) { continue }
        if ((Get-TestLanguageCode -Extension $Extension -Line $line) -match $launch.Pattern) {
            [pscustomobject]@{ Line = $i + $script:firstLineNumber; Raw = $line; Language = $launch.Language }
        }
    }
}

function Get-OutsideHereStringIndex([string]$Extension, [string[]]$Lines) {
    $inHereString = $false
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        if ($Extension -ne $script:powerShellScriptExtension) { $i; continue }
        if ($inHereString) { $inHereString = $Lines[$i] -notmatch $script:hereStringClose; continue }
        if ($Lines[$i] -match $script:hereStringOpen) { $inHereString = $true; continue }
        $i
    }
}
