$script:localRunFileNames = @('gate.ps1', 'gate.steps.psd1', 'package.json', 'angular.json', 'environment.ci.ts')

function Test-LocalRunFile([System.IO.FileInfo]$File) {
    $script:localRunFileNames -contains $File.Name
}

function Test-WorkflowPath([string]$RelPath) {
    @($RelPath.Split([char[]]@('\', '/')) | Where-Object { $_ -eq '.github' }).Count -gt 0
}

function ConvertTo-LocalRunFinding([int]$Line, [string]$Category, [string]$Disposition, [string]$Raw) {
    [pscustomobject]@{ Line = $Line; Category = $Category; Disposition = $Disposition; Raw = $Raw.Trim() }
}

function Get-GateScriptCiLine([string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($line -match '^\s*#') { continue }
        if ($line -match '\$env:CI\b\s*=(?!=)') {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category 'gate-sets-ci' -Disposition 'remove' -Raw $line
        }
        elseif ($line -match '\$env:ASPNETCORE_ENVIRONMENT\s*=(?!=)\s*(?<value>\S.*?)\s*$' -and $Matches['value'] -cnotmatch '^([''"])Development\1$') {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category 'gate-environment-not-development' -Disposition 'use-development' -Raw $line
        }
    }
}

function Get-GateManifestCiLine([string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($line -match '^\s*#') { continue }
        if ($line -match '(?<![\w$.-])[''"]?CI[''"]?\s*=(?!=)') {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category 'gate-sets-ci' -Disposition 'remove' -Raw $line
        }
        $environment = [regex]::Matches($line, '(?<![\w$.-])[''"]?ASPNETCORE_ENVIRONMENT[''"]?\s*=(?!=)\s*(?<value>''[^'']*''|"[^"]*"|[^\s;}]+)')
        if (@($environment | Where-Object { $_.Groups['value'].Value -cnotmatch '^([''"])Development\1$' }).Count) {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category 'gate-environment-not-development' -Disposition 'use-development' -Raw $line
        }
    }
}

function Get-PackageScriptCiLine([string[]]$Lines) {
    $inScripts = $false
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if (-not $inScripts) {
            $inScripts = $line -match '"scripts"\s*:\s*\{'
            continue
        }
        if ($line -match '^\s*\}') { $inScripts = $false; continue }
        if ($line -notmatch '^\s*"(?<name>(?:[^"\\]|\\.)*)"\s*:\s*"(?<command>(?:[^"\\]|\\.)*)"') { continue }
        if ($Matches['name'] -match ':ci$') {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category 'script-named-ci' -Disposition 'rename-to-e2e' -Raw $line
        }
        elseif ($Matches['command'] -match '--configuration(?:=|\s+)ci(?![\w-])') {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category 'script-runs-ci-configuration' -Disposition 'use-e2e-configuration' -Raw $line
        }
    }
}

function Get-AngularCiConfigurationLine([string[]]$Lines) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        if ($Lines[$i] -match '^\s*"ci"\s*:\s*\{') {
            ConvertTo-LocalRunFinding -Line ($i + 1) -Category 'angular-configuration-named-ci' -Disposition 'use-e2e-configuration' -Raw $Lines[$i]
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
    switch ($Name) {
        'gate.ps1' { if ($AtRepoRoot) { Get-GateScriptCiLine -Lines $Lines } }
        'gate.steps.psd1' { if ($AtRepoRoot) { Get-GateManifestCiLine -Lines $Lines } }
        'package.json' { Get-PackageScriptCiLine -Lines $Lines }
        'angular.json' { Get-AngularCiConfigurationLine -Lines $Lines }
        'environment.ci.ts' { ConvertTo-LocalRunFinding -Line 1 -Category 'environment-file-named-ci' -Disposition 'use-e2e-environment' -Raw $(if ($Lines.Count) { $Lines[0] } else { $Name }) }
    }
}
