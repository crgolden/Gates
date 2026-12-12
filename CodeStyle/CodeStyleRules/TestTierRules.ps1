Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:unitTestStartsProcessCategory = 'unit-test-starts-a-process'
$script:moveToIntegrationDisposition = 'move-to-integration'
$script:integrationStartsNoProcessCategory = 'integration-test-starts-no-process'
$script:moveToUnitDisposition = 'move-to-unit'
$script:pythonImportKeyword = 'import'
$script:pythonFromKeyword = 'from'
$script:pythonAliasKeyword = 'as'
$script:pythonModuleSeparator = '.'
$script:pythonPackageModule = '__init__'
$script:pythonImportJoin = ','
$script:pythonAdapterSuffix = '_io'
$script:powerShellAdapterSuffix = 'IO'
$script:fileFindingLine = 1
$script:processLaunch = @{
    ($script:pythonModuleExtension)     = '\bsubprocess\.(?:run|Popen|call|check_call|check_output|getoutput|getstatusoutput)\s*\(|^\s*from\s+subprocess\s+import\b.*\b(?:run|Popen|call|check_call|check_output|getoutput|getstatusoutput)\b|\bos\.(?:system|popen|startfile|exec[lv]p?e?|spawn[lv]p?e?)\s*\(|\basyncio\.create_subprocess_(?:exec|shell)\s*\('
    ($script:powerShellScriptExtension) = '\bStart-Process\b|\[(?:System\.)?Diagnostics\.Process\]::Start\b|\[(?:System\.)?Net\.Sockets\.TcpListener\]::new\b|(?:^|[=({;|]|&&)\s*(?:&\s*)?(?:git|pwsh|powershell|python3?|py|pytest|node|npm|npx|dotnet|claude|gh|az|cmd|wsl|schtasks|icacls|taskkill|robocopy)(?:\.exe)?(?=\s|\)|$)(?!\s*=)'
    ($script:typeScriptExtension)       = '\bchild_process\b|(?<![.\w$])(?:spawn|spawnSync|execSync|execFile|execFileSync|fork|execa)\s*\('
    ($script:csharpSourceExtension)     = '\bProcess\.Start\s*\(|\bnew\s+ProcessStartInfo\b'
}
foreach ($extension in $script:scriptExtensions) { $script:processLaunch[$extension] = $script:processLaunch[$script:typeScriptExtension] }
$script:processLaunch[$script:powerShellModuleExtension] = $script:processLaunch[$script:powerShellScriptExtension]
$script:tieredExtensions = @($script:pythonModuleExtension) + $script:powerShellExtensions
$script:pythonImportOpening = '^\s*(?:' + $script:pythonImportKeyword + '|' + $script:pythonFromKeyword + ')\s'
$script:pythonImportPattern = '^\s*' + $script:pythonImportKeyword + '\s+(.+)$'
$script:pythonFromImportPattern = '^\s*' + $script:pythonFromKeyword + '\s+([\w.]+)\s+' + $script:pythonImportKeyword + '\s+(.+)$'
$script:pythonImportedNamePattern = '^([\w.]+)(?:\s+' + $script:pythonAliasKeyword + '\s+(\w+))?$'
$script:pythonAdapterTestPattern = '^' + [regex]::Escape($script:pythonTestPrefix) + '(\w+' + [regex]::Escape($script:pythonAdapterSuffix) + ')' + [regex]::Escape($script:pythonModuleExtension) + '$'
$script:powerShellAdapterSuitePattern = '^(\w+' + [regex]::Escape($script:powerShellAdapterSuffix) + ')' + [regex]::Escape("$script:pesterSuiteMark$script:powerShellScriptExtension") + '$'
$script:windowsExecutableExtension = '.exe'
$script:processLaunchExe = '(?:^|[=({;|]|&&)\s*&\s*["''][^"'']+' + [regex]::Escape($script:windowsExecutableExtension) + '["'']'
$script:powerShellExeVariablePattern = '^\s*\$(\w+)\s*=.*["''][^"'']+' + [regex]::Escape($script:windowsExecutableExtension) + '["'']'
$script:powerShellVariableCallOpening = '(?:^|[=({;|]|&&)\s*&\s*\$(?:'

function Test-ProcessLaunchExtension([string]$Extension) {
    $script:processLaunch.ContainsKey($Extension)
}

function ConvertTo-TestTierFinding($Finding, [string]$Category, [string]$Disposition) {
    [pscustomobject]@{ Line = $Finding.Line; Raw = $Finding.Raw; Category = $Category; Disposition = $Disposition }
}

function Get-IntegrationTierFinding([string]$Extension, [string]$Name, [string[]]$Lines, [object[]]$Launches, [hashtable]$Modules, [scriptblock]$ReadLines, [hashtable]$Memo) {
    if ($Extension -cnotin $script:tieredExtensions) { return }
    if ($Extension -eq $script:pythonModuleExtension) {
        $adapter = Get-TestedAdapterName -FileName $Name -Lines $Lines
        $reached = @(Get-PythonReachedName -Lines $Lines -Modules $Modules -ReadLines $ReadLines -Memo $Memo)
        return @(Get-PythonTestsStartingNoProcess -Lines $Lines -LaunchLines @($Launches | ForEach-Object Line) -Adapter $adapter -Reached $reached)
    }
    $startsNone = -not $Launches.Count -and $Lines.Count -and -not (Test-PowerShellAdapterSuite -FileName $Name -Lines $Lines)
    if ($startsNone) {
        $first, $null = $Lines
        [pscustomobject]@{ Line = $script:fileFindingLine; Raw = $first }
    }
}

function Get-TestTierFinding([string]$Extension, [string]$Name, [string]$Area, [string[]]$Lines, [hashtable]$Modules = @{}, [scriptblock]$ReadLines = {}, [hashtable]$Memo = @{}) {
    $launches = @(Get-ProcessLaunchLine -Extension $Extension -Lines $Lines)
    if ($Area -ne $script:scanIntegrationArea) {
        foreach ($launch in $launches) { ConvertTo-TestTierFinding -Finding $launch -Category $script:unitTestStartsProcessCategory -Disposition $script:moveToIntegrationDisposition }
        return
    }
    foreach ($finding in @(Get-IntegrationTierFinding -Extension $Extension -Name $Name -Lines $Lines -Launches $launches -Modules $Modules -ReadLines $ReadLines -Memo $Memo)) {
        ConvertTo-TestTierFinding -Finding $finding -Category $script:integrationStartsNoProcessCategory -Disposition $script:moveToUnitDisposition
    }
}

function Test-LaunchSkippedLine([string]$Line, [string]$Comment) {
    $Line -match $Comment -or $Line -match '^\s*["'']' -or $Line -match '^\s*Mock\b' -or $Line -match '\bShould\s+-Invoke\b'
}

function ConvertTo-LaunchCode([string]$Extension, [string]$Line) {
    if ($Extension -in $script:tieredExtensions) { return $Line -replace "'[^']*'", "''" -replace '"[^"]*"', '""' }
    $Line
}

function Test-PowerShellLaunchLine([string]$Extension, [string]$Line, [string]$Code, [string]$VariableCall) {
    $script:powerShellExtensions -contains $Extension -and ($Line -match $script:processLaunchExe -or ($VariableCall -and $Code -match $VariableCall))
}

function Get-ProcessLaunchLine([string]$Extension, [string[]]$Lines) {
    $launch = $script:processLaunch[$Extension]
    if (-not $launch) { return }
    $comment = if ($Extension -in $script:tieredExtensions) { '^\s*#' } else { '^\s*//' }
    $index = @(Get-LaunchScanLineIndex -Extension $Extension -Lines $Lines)
    $variableCall = if ($script:powerShellExtensions -contains $Extension) { Get-PowerShellExeVariableCall -Lines $Lines -Index $index }
    foreach ($i in $index) {
        $line = $Lines[$i]
        if (Test-LaunchSkippedLine -Line $line -Comment $comment) { continue }
        $code = ConvertTo-LaunchCode -Extension $Extension -Line $line
        if ($code -match $launch -or (Test-PowerShellLaunchLine -Extension $Extension -Line $line -Code $code -VariableCall $variableCall)) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line }
        }
    }
}

function Get-PowerShellExeVariableCall([string[]]$Lines, [int[]]$Index) {
    $names = @($Index | ForEach-Object { if ($Lines[$_] -match $script:powerShellExeVariablePattern) { [regex]::Escape($Matches[1]) } } | Select-Object -Unique)
    if ($names.Count) { $script:powerShellVariableCallOpening + ($names -join '|') + ')\b' }
}

function Get-PythonImportStatement([string[]]$Lines) {
    $index = @(Get-PythonCodeLineIndex -Lines $Lines)
    for ($k = 0; $k -lt $index.Count; $k++) {
        if ($Lines[$index[$k]] -notmatch $script:pythonImportOpening) { continue }
        $statement = ConvertTo-QuoteBlankedCodeLine -Line $Lines[$index[$k]] -CommentMark $script:hashCommentMark
        while ((Get-BracketBalance -Code $statement) -gt 0 -and $k + 1 -lt $index.Count) {
            $k++
            $statement = $statement + ' ' + (ConvertTo-QuoteBlankedCodeLine -Line $Lines[$index[$k]] -CommentMark $script:hashCommentMark)
        }
        ($statement -replace $script:pythonOpenerPattern, ' ' -replace $script:pythonCloserPattern, ' ').Trim()
    }
}

function ConvertTo-PythonImportBinding([string]$Part, [string]$Module) {
    if ($Part.Trim() -notmatch $script:pythonImportedNamePattern) { return }
    $name = $Matches[1]
    $local = if ($Matches[2]) { $Matches[2] } else { $name }
    if ($Module) { [pscustomobject]@{ Local = $local; Module = $Module; Member = $name } }
    else { [pscustomobject]@{ Local = $local; Module = $name; Member = $null } }
}

function Get-PythonImportBinding([string[]]$Lines) {
    foreach ($statement in @(Get-PythonImportStatement -Lines $Lines)) {
        if ($statement -match $script:pythonFromImportPattern) {
            $module = $Matches[1]
            $names = $Matches[2]
            if ($module.StartsWith($script:pythonModuleSeparator)) { continue }
            foreach ($part in ($names -split $script:pythonImportJoin)) { ConvertTo-PythonImportBinding -Part $part -Module $module }
        }
        elseif ($statement -match $script:pythonImportPattern) {
            foreach ($part in ($Matches[1] -split $script:pythonImportJoin)) { ConvertTo-PythonImportBinding -Part $part -Module $null }
        }
    }
}

function ConvertTo-PythonModuleName([string]$RelativePath) {
    $parts = @(($RelativePath -replace ([regex]::Escape($script:pythonModuleExtension) + '$')) -split '[\\/]' | Where-Object { $_ })
    if ($parts.Count -and $parts[-1] -eq $script:pythonPackageModule) { $parts = @($parts | Select-Object -SkipLast 1) }
    $parts -join $script:pythonModuleSeparator
}

function ConvertTo-PythonModuleIndex([object[]]$Modules) {
    $index = @{}
    foreach ($module in $Modules) { if ($module.Name -and -not $index.ContainsKey($module.Name)) { $index[$module.Name] = $module.Handle } }
    foreach ($module in $Modules) {
        $parts = @($module.Name -split [regex]::Escape($script:pythonModuleSeparator))
        for ($i = 1; $i -lt $parts.Count; $i++) {
            $suffix = $parts[$i..($parts.Count - 1)] -join $script:pythonModuleSeparator
            if (-not $index.ContainsKey($suffix)) { $index[$suffix] = $module.Handle }
        }
    }
    $index
}

function Get-PythonModuleLaunchingName([string]$Module, [hashtable]$Modules, [scriptblock]$ReadLines, [hashtable]$Memo) {
    if ($Memo.ContainsKey($Module)) { return @($Memo[$Module]) }
    $Memo[$Module] = @()
    if (-not $Modules.ContainsKey($Module)) { return @() }
    $lines = @(& $ReadLines $Modules[$Module])
    $launches = @(Get-ProcessLaunchLine -Extension $script:pythonModuleExtension -Lines $lines | ForEach-Object Line)
    $reached = @(Get-PythonReachedName -Lines $lines -Modules $Modules -ReadLines $ReadLines -Memo $Memo)
    $functions = @(Get-PythonFunctionSpan -Lines $lines -LaunchLines $launches)
    $Memo[$Module] = @(Get-PythonLaunchingFunctionName -Lines $lines -Functions $functions -Reached $reached)
    @($Memo[$Module])
}

function Get-PythonReachedName([string[]]$Lines, [hashtable]$Modules, [scriptblock]$ReadLines, [hashtable]$Memo) {
    foreach ($binding in @(Get-PythonImportBinding -Lines $Lines)) {
        $whole = if ($binding.Member) { $binding.Module + $script:pythonModuleSeparator + $binding.Member } else { $binding.Module }
        foreach ($name in @(Get-PythonModuleLaunchingName -Module $whole -Modules $Modules -ReadLines $ReadLines -Memo $Memo)) {
            $binding.Local + $script:pythonModuleSeparator + $name
        }
        if ($binding.Member -and @(Get-PythonModuleLaunchingName -Module $binding.Module -Modules $Modules -ReadLines $ReadLines -Memo $Memo) -contains $binding.Member) {
            $binding.Local
        }
    }
}

function Get-TestedAdapterName([string]$FileName, [string[]]$Lines) {
    if ($FileName -notmatch $script:pythonAdapterTestPattern) { return }
    $adapter = $Matches[1]
    foreach ($binding in @(Get-PythonImportBinding -Lines $Lines)) {
        $whole = if ($binding.Member) { $binding.Module + $script:pythonModuleSeparator + $binding.Member } else { $binding.Module }
        if (@($whole -split [regex]::Escape($script:pythonModuleSeparator))[-1] -eq $adapter) { return $binding.Local }
    }
}

function Test-PowerShellAdapterSuite([string]$FileName, [string[]]$Lines) {
    if ($FileName -notmatch $script:powerShellAdapterSuitePattern) { return $false }
    $load = '^\s*\.\s.*[''"\\/]' + [regex]::Escape("$($Matches[1])$script:powerShellScriptExtension") + '[''"]'
    [bool]@($Lines | Where-Object { $_ -match $load }).Count
}

function Get-PythonFunctionText([string[]]$Lines, $Function) {
    $Lines[$Function.Start..([Math]::Max($Function.Start, $Function.End - 1))] -join "`n"
}

function Get-PythonFunctionCode([string[]]$Lines, $Function) {
    @($Lines[$Function.Start..([Math]::Max($Function.Start, $Function.End - 1))] |
            ForEach-Object { ConvertTo-QuoteBlankedCodeLine -Line $_ -CommentMark $script:hashCommentMark }) -join "`n"
}

function Get-PythonLaunchingFunctionName([string[]]$Lines, [object[]]$Functions, [string[]]$Reached) {
    $texts = @($Functions | ForEach-Object { Get-PythonFunctionText -Lines $Lines -Function $_ })
    do {
        $changed = $false
        $launching = @(@($Functions | Where-Object Launches | ForEach-Object Name) + $Reached | Where-Object { $_ } | Select-Object -Unique | Sort-Object Length -Descending)
        if (-not $launching.Count) { break }
        $pattern = '\b(?:' + (($launching | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')\b'
        for ($i = 0; $i -lt $Functions.Count; $i++) {
            $function = $Functions[$i]
            if ($function.Launches) { continue }
            $named = @([regex]::Matches($texts[$i], $pattern) | Where-Object { $_.Value -ne $function.Name })
            if ($named.Count) { $function.Launches = $true; $changed = $true }
        }
    } while ($changed)
    @($Functions | Where-Object Launches | ForEach-Object Name)
}

function Get-PythonTestsStartingNoProcess([string[]]$Lines, [int[]]$LaunchLines, [string]$Adapter, [string[]]$Reached) {
    $functions = @(Get-PythonFunctionSpan -Lines $Lines -LaunchLines $LaunchLines)
    $callsAdapter = @(if ($Adapter) {
            $call = '(?<![\w.])' + [regex]::Escape($Adapter) + '(?!\w)'
            foreach ($function in $functions) {
                if ((Get-PythonFunctionCode -Lines $Lines -Function $function) -match $call) { $function.Name }
            }
        })
    $null = Get-PythonLaunchingFunctionName -Lines $Lines -Functions $functions -Reached $Reached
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
