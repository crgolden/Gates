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

function Test-LocalRunFile([string]$Path) {
    $name = [IO.Path]::GetFileName($Path)
    $script:localRunFileNames -contains $name -or $name -match $script:runnerConfigPattern
}

function Get-RunnerStrictnessCiLine([string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $code = ConvertTo-CommentStrippedLine -line $Lines[$i]
        if ($code -match $script:runnerStrictnessPattern) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:runnerKeyedOnCiCategory -Disposition $script:useConstantDisposition -Raw $Lines[$i]
        }
    }
}

function Test-WorkflowPath([string]$RelPath) {
    @($RelPath.Split([char[]]@('\', '/')) | Where-Object { $_ -eq $script:workflowFolder }).Count -gt 0
}

function ConvertTo-LocalRunFinding([int]$Line, [string]$Category, [string]$Disposition, [string]$Raw) {
    [pscustomobject]@{ Line = $Line; Category = $Category; Disposition = $Disposition; Raw = $Raw.Trim() }
}

function Get-GateScriptCiLine([string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($line -match $script:commentedLinePattern) { continue }
        if ($line -match $script:gateScriptCiPattern) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:gateSetsCiCategory -Disposition $script:removeDisposition -Raw $line
        }
        elseif ($line -match $script:gateScriptEnvironmentPattern -and $Matches['value'] -cnotmatch $script:developmentValuePattern) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:gateEnvironmentCategory -Disposition $script:useDevelopmentDisposition -Raw $line
        }
    }
}

function Get-GateManifestCiLine([string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($line -match $script:commentedLinePattern) { continue }
        if ($line -match $script:manifestCiPattern) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:gateSetsCiCategory -Disposition $script:removeDisposition -Raw $line
        }
        $environment = [regex]::Matches($line, $script:manifestEnvironmentPattern)
        if (@($environment | Where-Object { $_.Groups['value'].Value -cnotmatch $script:developmentValuePattern }).Count) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:gateEnvironmentCategory -Disposition $script:useDevelopmentDisposition -Raw $line
        }
    }
}

function Get-PackageScriptCiLine([string[]]$Lines) {
    $inScripts = $false
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if (-not $inScripts) {
            $inScripts = $line -match $script:scriptsBlockPattern
            continue
        }
        if ($line -match '^\s*\}') { $inScripts = $false; continue }
        if ($line -notmatch '^\s*"(?<name>(?:[^"\\]|\\.)*)"\s*:\s*"(?<command>(?:[^"\\]|\\.)*)"') { continue }
        if ($Matches['name'] -match $script:ciScriptNamePattern) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:scriptNamedCiCategory -Disposition $script:renameToE2eDisposition -Raw $line
        }
        elseif ($Matches['command'] -match $script:ciConfigurationPattern) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:scriptRunsCiCategory -Disposition $script:useE2eConfigurationDisposition -Raw $line
        }
    }
}

function Get-AngularCiConfigurationLine([string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match $script:angularCiPattern) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category $script:angularCiCategory -Disposition $script:useE2eConfigurationDisposition -Raw $Lines[$i]
        }
    }
}

function Test-RepoRootFile([string]$RelPath) {
    $RelPath.Split([char[]]@('\', '/')).Count -eq 2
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
        ConvertTo-LocalRunFinding -Line 1 -Category $script:environmentFileCiCategory -Disposition $script:useE2eEnvironmentDisposition -Raw $(if ($Lines.Count) { $Lines[0] } else { $Name })
    }
}
