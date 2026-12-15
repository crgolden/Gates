Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:localRunRule = 22
$script:gateScriptName = 'gate.ps1'
$script:gateManifestName = 'gate.steps.psd1'
$script:packageManifestName = 'package.json'
$script:angularManifestName = 'angular.json'
$script:ciEnvironmentFileName = 'environment.ci.ts'
$script:localRunFileNames = @($script:gateScriptName, $script:gateManifestName, $script:packageManifestName, $script:angularManifestName, $script:ciEnvironmentFileName)
$script:workflowFolder = '.github'
$script:ciVariable = 'CI'
$script:hostEnvironmentVariable = 'ASPNETCORE_ENVIRONMENT'
$script:developmentEnvironment = 'Development'
$script:scriptsKey = 'scripts'
$script:ciScriptSuffix = ':ci'
$script:configurationOption = '--configuration'
$script:ciConfiguration = 'ci'
$script:gateSetsCiCategory = 'gate-sets-ci'
$script:removeDisposition = 'remove'
$script:gateEnvironmentCategory = 'gate-environment-not-development'
$script:useDevelopmentDisposition = 'use-development'
$script:scriptNamedCiCategory = 'script-named-ci'
$script:renameToE2eDisposition = 'rename-to-e2e'
$script:scriptRunsCiCategory = 'script-runs-ci-configuration'
$script:useE2eConfigurationDisposition = 'use-e2e-configuration'
$script:angularCiCategory = 'angular-configuration-named-ci'
$script:environmentFileCiCategory = 'environment-file-named-ci'
$script:useE2eEnvironmentDisposition = 'use-e2e-environment'
$script:runnerStrictnessKeys = @('forbidOnly', 'reuseExistingServer')
$script:runnerKeyedOnCiCategory = 'runner-strictness-keyed-on-ci'
$script:useConstantDisposition = 'use-a-constant'
$script:runnerConfigPattern = '^' + (Join-ScanAlternative $script:testRunnerConfigs) + [regex]::Escape($script:testRunnerConfigMark) + (Join-ScanAlternative $script:scriptExtensions) + '$'
$script:runnerStrictnessPattern = '\b' + (Join-ScanAlternative $script:runnerStrictnessKeys) + '\b.*\bprocess\.env(?:\.' + [regex]::Escape($script:ciVariable) + '\b|\[\s*[''"]' + [regex]::Escape($script:ciVariable) + '[''"]\s*\])'

$script:commentedLinePattern = '^\s*' + [regex]::Escape($script:hashCommentMark)
$script:developmentValuePattern ='^([''"])' + [regex]::Escape($script:developmentEnvironment) + '\1$'
$script:gateScriptCiPattern = '\$env:' + [regex]::Escape($script:ciVariable) + '\b\s*=(?!=)'
$script:gateScriptEnvironmentPattern = '\$env:' + [regex]::Escape($script:hostEnvironmentVariable) + '\s*=(?!=)\s*(?<value>\S.*?)\s*$'
$script:manifestCiPattern = '(?<![\w$.-])[''"]?' + [regex]::Escape($script:ciVariable) + '[''"]?\s*=(?!=)'
$script:manifestEnvironmentPattern = '(?<![\w$.-])[''"]?' + [regex]::Escape($script:hostEnvironmentVariable) + '[''"]?\s*=(?!=)\s*(?<value>''[^'']*''|"[^"]*"|[^\s;}]+)'
$script:scriptsBlockPattern = '"' + [regex]::Escape($script:scriptsKey) + '"\s*:\s*\{'
$script:ciScriptNamePattern = [regex]::Escape($script:ciScriptSuffix) + '$'
$script:ciConfigurationPattern = [regex]::Escape($script:configurationOption) + '(?:=|\s+)' + [regex]::Escape($script:ciConfiguration) + '(?![\w-])'
$script:angularCiPattern = '^\s*"' + [regex]::Escape($script:ciConfiguration) + '"\s*:\s*\{'
$script:repoPathSeparators = [char[]]@('\', '/')
$script:repoRootFileDepth = 2
$script:scriptsBlockEndPattern = '^\s*\}'
$script:packageScriptPattern = '^\s*"(?<name>(?:[^"\\]|\\.)*)"\s*:\s*"(?<command>(?:[^"\\]|\\.)*)"'
$script:localRunValueGroup = 'value'
$script:packageScriptNameGroup = 'name'
$script:packageScriptCommandGroup = 'command'

function Test-LocalRunFile([string]$Path) {
    $name = [IO.Path]::GetFileName($Path)
    $script:localRunFileNames -contains $name -or $name -match $script:runnerConfigPattern
}

function Get-RunnerStrictnessCiLine([string[]]$Lines) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $code = ConvertTo-CommentStrippedLine -line $Lines[$i]
        if ($code -match $script:runnerStrictnessPattern) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:runnerKeyedOnCiCategory -Disposition $script:useConstantDisposition -Raw $Lines[$i]
        }
    }
}

function Test-WorkflowPath([string]$RelPath) {
    [bool]@($RelPath.Split($script:repoPathSeparators) | Where-Object { $_ -eq $script:workflowFolder }).Count
}

function ConvertTo-LocalRunFinding([int]$Line, [string]$Category, [string]$Disposition, [string]$Raw) {
    [pscustomobject]@{ Line = $Line; Category = $Category; Disposition = $Disposition; Raw = $Raw.Trim() }
}

function Get-GateScriptCiLine([string[]]$Lines) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($line -match $script:commentedLinePattern) { continue }
        $environment = [regex]::Match($line, $script:gateScriptEnvironmentPattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if ($line -match $script:gateScriptCiPattern) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:gateSetsCiCategory -Disposition $script:removeDisposition -Raw $line
        }
        elseif ($environment.Success -and $environment.Groups[$script:localRunValueGroup].Value -cnotmatch $script:developmentValuePattern) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:gateEnvironmentCategory -Disposition $script:useDevelopmentDisposition -Raw $line
        }
    }
}

function Get-GateManifestCiLine([string[]]$Lines) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($line -match $script:commentedLinePattern) { continue }
        if ($line -match $script:manifestCiPattern) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:gateSetsCiCategory -Disposition $script:removeDisposition -Raw $line
        }
        $environment = [regex]::Matches($line, $script:manifestEnvironmentPattern)
        if (@($environment | Where-Object { $_.Groups[$script:localRunValueGroup].Value -cnotmatch $script:developmentValuePattern }).Count) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:gateEnvironmentCategory -Disposition $script:useDevelopmentDisposition -Raw $line
        }
    }
}

function Get-PackageScriptCiLine([string[]]$Lines) {
    $inScripts = $false
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if (-not $inScripts) {
            $inScripts = $line -match $script:scriptsBlockPattern
            continue
        }
        if ($line -match $script:scriptsBlockEndPattern) { $inScripts = $false; continue }
        $entry = [regex]::Match($line, $script:packageScriptPattern, [Text.RegularExpressions.RegexOptions]::IgnoreCase)
        if (-not $entry.Success) { continue }
        if ($entry.Groups[$script:packageScriptNameGroup].Value -match $script:ciScriptNamePattern) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:scriptNamedCiCategory -Disposition $script:renameToE2eDisposition -Raw $line
        }
        elseif ($entry.Groups[$script:packageScriptCommandGroup].Value -match $script:ciConfigurationPattern) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:scriptRunsCiCategory -Disposition $script:useE2eConfigurationDisposition -Raw $line
        }
    }
}

function Get-AngularCiConfigurationLine([string[]]$Lines) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match $script:angularCiPattern) {
            ConvertTo-LocalRunFinding -Line ($i + $script:firstLineNumber) -Category $script:angularCiCategory -Disposition $script:useE2eConfigurationDisposition -Raw $Lines[$i]
        }
    }
}

function Test-RepoRootFile([string]$RelPath) {
    $RelPath.Split($script:repoPathSeparators).Count -eq $script:repoRootFileDepth
}

function Get-LocalRunFileFinding([string]$RelPath, [string]$Name, [string[]]$Lines) {
    if (Test-WorkflowPath -RelPath $RelPath) { return }
    Get-LocalRunFinding -Name $Name -Lines $Lines -AtRepoRoot (Test-RepoRootFile -RelPath $RelPath)
}

function Get-LocalRunFinding([string]$Name, [string[]]$Lines, [bool]$AtRepoRoot) {
    if ($Name -eq $script:gateScriptName) { if ($AtRepoRoot) { Get-GateScriptCiLine -Lines $Lines }; return }
    if ($Name -eq $script:gateManifestName) { if ($AtRepoRoot) { Get-GateManifestCiLine -Lines $Lines }; return }
    if ($Name -eq $script:packageManifestName) { Get-PackageScriptCiLine -Lines $Lines; return }
    if ($Name -eq $script:angularManifestName) { Get-AngularCiConfigurationLine -Lines $Lines; return }
    if ($Name -match $script:runnerConfigPattern) { Get-RunnerStrictnessCiLine -Lines $Lines; return }
    if ($Name -eq $script:ciEnvironmentFileName) {
        $firstLine, $null = $Lines
        ConvertTo-LocalRunFinding -Line $script:firstLineNumber -Category $script:environmentFileCiCategory -Disposition $script:useE2eEnvironmentDisposition -Raw $(if ($Lines.Count) { $firstLine } else { $Name })
    }
}
