. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:unitTestStartsProcessCategory = 'unit-test-starts-a-process'
$script:moveToIntegrationDisposition = 'move-to-integration'
$script:integrationStartsNoProcessCategory = 'integration-test-starts-no-process'
$script:moveToUnitDisposition = 'move-to-unit'
$script:gateProcessMark = '# GATE-PROCESS:'
$script:gateProcessSeparator = '|'
$script:pythonAdapterSuffix = '_io'
$script:powerShellAdapterSuffix = 'IO'
$script:processLaunch = @{
    ($script:pythonModuleExtension)     = '\bsubprocess\.(?:run|Popen|call|check_call|check_output|getoutput|getstatusoutput)\s*\(|^\s*from\s+subprocess\s+import\b.*\b(?:run|Popen|call|check_call|check_output|getoutput|getstatusoutput)\b|\bos\.(?:system|popen|startfile|exec[lv]p?e?|spawn[lv]p?e?)\s*\(|\basyncio\.create_subprocess_(?:exec|shell)\s*\('
    ($script:powerShellScriptExtension) = '\bStart-Process\b|\[(?:System\.)?Diagnostics\.Process\]::Start\b|\[(?:System\.)?Net\.Sockets\.TcpListener\]::new\b|(?:^|[=({;|]|&&)\s*(?:&\s*)?(?:git|pwsh|powershell|python3?|py|pytest|node|npm|npx|dotnet|claude|gh|az|cmd|wsl|schtasks|icacls|taskkill|robocopy)(?:\.exe)?(?=\s|\)|$)(?!\s*=)'
    ($script:typeScriptExtension)       = '\bchild_process\b|(?<![.\w$])(?:spawn|spawnSync|execSync|execFile|execFileSync|fork|execa)\s*\('
    ($script:csharpSourceExtension)     = '\bProcess\.Start\s*\(|\bnew\s+ProcessStartInfo\b'
}
foreach ($extension in $script:scriptExtensions) { $script:processLaunch[$extension] = $script:processLaunch[$script:typeScriptExtension] }
$script:processLaunch[$script:powerShellModuleExtension] = $script:processLaunch[$script:powerShellScriptExtension]
$script:tieredExtensions = @($script:pythonModuleExtension) + $script:powerShellExtensions
$script:gateProcessPattern = '^' + [regex]::Escape($script:gateProcessMark) + '\s*([^' + [regex]::Escape($script:gateProcessSeparator) + ']+)'
$script:pythonAdapterTestPattern = '^' + [regex]::Escape($script:pythonTestPrefix) + '(\w+' + [regex]::Escape($script:pythonAdapterSuffix) + ')' + [regex]::Escape($script:pythonModuleExtension) + '$'
$script:powerShellAdapterSuitePattern = '^(\w+' + [regex]::Escape($script:powerShellAdapterSuffix) + ')' + [regex]::Escape("$script:pesterSuiteMark$script:powerShellScriptExtension") + '$'
$script:windowsExecutableExtension = '.exe'
$script:processLaunchExe = '(?:^|[=({;|]|&&)\s*&\s*["''][^"'']+' + [regex]::Escape($script:windowsExecutableExtension) + '["'']'

function Test-ProcessLaunchExtension([string]$Extension) {
    $script:processLaunch.ContainsKey($Extension)
}

function ConvertTo-TestTierFinding($Finding, [string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Line = $Finding.Line; Raw = $Finding.Raw; Category = $Category; Disposition = $Disposition }
}

function Get-IntegrationTierFinding([string]$Extension, [string]$Name, [string[]]$Lines, [object[]]$Launches) {
    if ($Extension -cnotin $script:tieredExtensions) { return }
    if ($Extension -eq $script:pythonModuleExtension -and @($Lines | Where-Object { $_ -match ('^\s*(?:async\s+)?def\s+' + [regex]::Escape($script:pythonTestPrefix)) }).Count) {
        $adapter = Get-TestedAdapterName -FileName $Name -Lines $Lines
        return @(Get-PythonTestsStartingNoProcess -Lines $Lines -LaunchLines @($Launches | ForEach-Object Line) -Adapter $adapter)
    }
    $startsNone = -not $Launches.Count -and $Lines.Count -and -not (Test-DeclaredProcess -Lines $Lines) -and -not (Test-PowerShellAdapterSuite -FileName $Name -Lines $Lines)
    if ($startsNone) { [pscustomobject]@{ Line = 1; Raw = $Lines[0] } }
}

function Get-TestTierFinding([string]$Extension, [string]$Name, [string]$Area, [string[]]$Lines) {
    $launches = @(Get-ProcessLaunchLine -Extension $Extension -Lines $Lines)
    if ($Area -ne $script:scanIntegrationArea) {
        foreach ($launch in $launches) { ConvertTo-TestTierFinding -Finding $launch -Category $script:unitTestStartsProcessCategory -Disposition $script:moveToIntegrationDisposition }
        return
    }
    foreach ($finding in @(Get-IntegrationTierFinding -Extension $Extension -Name $Name -Lines $Lines -Launches $launches)) {
        ConvertTo-TestTierFinding -Finding $finding -Category $script:integrationStartsNoProcessCategory -Disposition $script:moveToUnitDisposition
    }
}

function Get-ProcessLaunchLine([string]$Extension, [string[]]$Lines) {
    $launch = $script:processLaunch[$Extension]
    if (-not $launch) { return }
    $comment = if ($Extension -in $script:tieredExtensions) { '^\s*#' } else { '^\s*//' }
    foreach ($i in @(Get-LaunchScanLineIndex -Extension $Extension -Lines $Lines)) {
        $line = $Lines[$i]
        if ($line -match $comment -or $line -match '^\s*["'']' -or $line -match '^\s*Mock\b' -or $line -match '\bShould\s+-Invoke\b') { continue }
        $code = if ($Extension -in $script:tieredExtensions) { $line -replace "'[^']*'", "''" -replace '"[^"]*"', '""' } else { $line }
        if ($code -match $launch -or ($script:powerShellExtensions -contains $Extension -and $line -match $script:processLaunchExe)) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line }
        }
    }
}

function Get-DeclaredProcessName([string[]]$Lines) {
    @($Lines | ForEach-Object { if ($_ -match $script:gateProcessPattern) { $Matches[1].Trim() -split '[\s,]+' } } |
        Where-Object { $_ })
}

function Test-DeclaredProcess([string[]]$Lines) {
    $code = @($Lines | Where-Object { $_ -notmatch '^\s*#' })
    @(Get-DeclaredProcessName -Lines $Lines | Where-Object { $name = $_; @($code | Where-Object { $_ -match ('(?<![\w$-])\$?' + [regex]::Escape($name) + '(?![\w-])') }).Count }).Count -gt 0
}

function Get-TestedAdapterName([string]$FileName, [string[]]$Lines) {
    if ($FileName -notmatch $script:pythonAdapterTestPattern) { return }
    $adapter = $Matches[1]
    $imports = '^\s*(?:import\s+' + $adapter + '\b|from\s+' + $adapter + '\s+import\b)'
    if (@($Lines | Where-Object { $_ -match $imports }).Count) { $adapter }
}

function Test-PowerShellAdapterSuite([string]$FileName, [string[]]$Lines) {
    if ($FileName -notmatch $script:powerShellAdapterSuitePattern) { return $false }
    $load = '^\s*\.\s.*[''"\\/]' + [regex]::Escape("$($Matches[1])$script:powerShellScriptExtension") + '[''"]'
    [bool]@($Lines | Where-Object { $_ -match $load }).Count
}

function Get-PythonTestsStartingNoProcess([string[]]$Lines, [int[]]$LaunchLines, [string]$Adapter) {
    $functions = @(Get-PythonFunctionSpan -Lines $Lines -LaunchLines $LaunchLines)
    $callsAdapter = @(if ($Adapter) {
            $call = '(?<![\w.])' + [regex]::Escape($Adapter) + '\.\w+'
            foreach ($function in $functions) {
                $text = $Lines[$function.Start..([Math]::Max($function.Start, $function.End - 1))] -join "`n"
                if ($text -match $call) { $function.Name }
            }
        })
    $declared = Get-DeclaredProcessName -Lines $Lines
    do {
        $changed = $false
        $launching = @(@($functions | Where-Object Launches | ForEach-Object Name) + $declared)
        foreach ($function in @($functions | Where-Object { -not $_.Launches })) {
            $text = $Lines[$function.Start..([Math]::Max($function.Start, $function.End - 1))] -join "`n"
            $named = @($launching | Where-Object { $_ -ne $function.Name -and $text -match ('\b' + [regex]::Escape($_) + '\b') })
            if ($named.Count) { $function.Launches = $true; $changed = $true }
        }
    } while ($changed)
    $functions | Where-Object { $_.Name.StartsWith($script:pythonTestPrefix, [StringComparison]::Ordinal) -and -not $_.Launches -and $callsAdapter -notcontains $_.Name } |
        ForEach-Object { [pscustomobject]@{ Line = $_.Start + 1; Raw = $Lines[$_.Start] } }
}

function Get-PythonSignatureEnd([string[]]$Lines, [int]$Start) {
    $depth = 0
    for ($j = $Start; $j -lt $Lines.Count; $j++) {
        $depth += ([regex]::Matches($Lines[$j], '[(\[{]')).Count - ([regex]::Matches($Lines[$j], '[)\]}]')).Count
        if ($depth -le 0 -and $Lines[$j] -match ':\s*(#.*)?$') { return $j }
    }
    return $Start
}

function Get-PythonFunctionSpan([string[]]$Lines, [int[]]$LaunchLines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -notmatch '^(\s*)(?:async\s+)?def\s+(\w+)\s*\(') { continue }
        $indent = $Matches[1].Length
        $name = $Matches[2]
        $end = (Get-PythonSignatureEnd -Lines $Lines -Start $i) + 1
        while ($end -lt $Lines.Count -and ($Lines[$end] -match '^\s*$' -or ($Lines[$end].Length - $Lines[$end].TrimStart().Length) -gt $indent)) { $end++ }
        [pscustomobject]@{ Name = $name; Start = $i; End = $end; Launches = [bool]@($LaunchLines | Where-Object { $_ -gt $i -and $_ -le $end }).Count }
    }
}
