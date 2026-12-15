Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
$script:pesterParallelRule = 25
$script:pesterManifestFile = 'gate.steps.psd1'
$script:pesterStepKey = 'Pester'
$script:pesterPathsKey = 'Paths'
$script:pesterParallelKey = 'Parallel'
$script:pesterExcludeMark = '!'
$script:pesterEnvDrive = 'env'
$script:pesterDriveSeparator = ':'
$script:pesterSystemNamespace = 'System.'
$script:pesterEnvironmentType = 'Environment'
$script:pesterEnvironmentWrites = @('SetEnvironmentVariable', 'set_CurrentDirectory')
$script:pesterDirectoryTypes = @('IO.Directory', 'Directory')
$script:pesterDirectoryWrite = 'SetCurrentDirectory'
$script:pesterLocationCommands = @('Set-Location', 'Push-Location', 'Pop-Location', 'cd', 'sl', 'chdir', 'pushd', 'popd')
$script:pesterItemCommands = @('Remove-Item', 'Set-Item', 'New-Item', 'Clear-Item', 'Rename-Item', 'ri', 'rm', 'del', 'erase', 'si', 'ni', 'cli', 'rni')
$script:pesterParallelCategory = 'writes-process-state-in-parallel'
$script:pesterParallelDisposition = 'take-the-state-as-data'
$script:commandNameElementCount = 1

function Get-PesterParallelStep($Manifest) {
    foreach ($step in @($Manifest.Steps)) {
        if ($step -is [Collections.IDictionary] -and $step.Contains($script:pesterStepKey)) {
            $pester = $step[$script:pesterStepKey]
            [pscustomobject]@{
                Name     = [string]$step.Name
                Paths    = [string[]]@($pester[$script:pesterPathsKey] | Where-Object { $_ })
                Parallel = -not ($pester.Contains($script:pesterParallelKey) -and $pester[$script:pesterParallelKey] -eq $false)
            }
        }
    }
}

function Test-PesterPathPattern([string]$File, [string[]]$Patterns) {
    $included = $false
    foreach ($pattern in $Patterns) {
        if ($pattern.StartsWith($script:pesterExcludeMark)) {
            if ($File -like $pattern.Substring($script:pesterExcludeMark.Length)) { return $false }
        }
        elseif ($File -like $pattern) { $included = $true }
    }
    return $included
}

function Test-PesterEnvPath($Element) {
    $value = if ($Element -is [Management.Automation.Language.StringConstantExpressionAst]) { $Element.Value } else { $null }
    return [bool]($value -and $value.StartsWith("$($script:pesterEnvDrive)$($script:pesterDriveSeparator)", [StringComparison]::OrdinalIgnoreCase))
}

function Test-PesterEnvAssignment($Node) {
    $target = $Node.Left
    while ($target -is [Management.Automation.Language.ConvertExpressionAst]) { $target = $target.Child }
    return $target -is [Management.Automation.Language.VariableExpressionAst] -and [string]::Equals($target.VariablePath.DriveName, $script:pesterEnvDrive, [StringComparison]::OrdinalIgnoreCase)
}

function Get-PesterTypeName([string]$FullName) {
    if ($FullName.StartsWith($script:pesterSystemNamespace, [StringComparison]::OrdinalIgnoreCase)) { return $FullName.Substring($script:pesterSystemNamespace.Length) }
    return $FullName
}

function Test-PesterStaticStateCall($Node) {
    if (-not ($Node.Static -and $Node.Expression -is [Management.Automation.Language.TypeExpressionAst])) { return $false }
    $type = Get-PesterTypeName -FullName $Node.Expression.TypeName.FullName
    $member = [string]$Node.Member.Value
    $environment = [string]::Equals($type, $script:pesterEnvironmentType, [StringComparison]::OrdinalIgnoreCase) -and $member -in $script:pesterEnvironmentWrites
    $directory = ($type -in $script:pesterDirectoryTypes) -and [string]::Equals($member, $script:pesterDirectoryWrite, [StringComparison]::OrdinalIgnoreCase)
    return $environment -or $directory
}

function Test-PesterStateCommand($Node) {
    $name = $Node.GetCommandName()
    if ($script:pesterLocationCommands -contains $name) { return $true }
    if ($script:pesterItemCommands -notcontains $name) { return $false }
    return [bool]@($Node.CommandElements | Select-Object -Skip $script:commandNameElementCount | Where-Object { Test-PesterEnvPath $_ }).Count
}

function Test-PesterStateWrite($Node) {
    if ($Node -is [Management.Automation.Language.AssignmentStatementAst]) { return Test-PesterEnvAssignment $Node }
    if ($Node -is [Management.Automation.Language.InvokeMemberExpressionAst]) { return Test-PesterStaticStateCall $Node }
    if ($Node -is [Management.Automation.Language.CommandAst]) { return Test-PesterStateCommand $Node }
    return $false
}

function Get-PesterStateWriteLine([string[]]$Lines) {
    $ast = [Management.Automation.Language.Parser]::ParseInput(($Lines -join "`n"), [ref]$null, [ref]$null)
    $nodes = @($ast.FindAll({ param($n) Test-PesterStateWrite $n }, $true))
    foreach ($line in @($nodes | ForEach-Object { $_.Extent.StartLineNumber } | Sort-Object -Unique)) {
        [pscustomobject]@{ Line = $line; Raw = $Lines[$line - $script:firstLineNumber].Trim() }
    }
}

function Get-PesterParallelFinding([string]$Suite, [string[]]$Lines, [object[]]$Steps) {
    $owing = @($Steps | Where-Object { $_.Parallel -and (Test-PesterPathPattern -File $Suite -Patterns $_.Paths) })
    if (-not $owing.Count) { return }
    foreach ($write in @(Get-PesterStateWriteLine -Lines $Lines)) {
        [pscustomobject]@{ Line = $write.Line; Raw = $write.Raw; Category = $script:pesterParallelCategory; Disposition = $script:pesterParallelDisposition }
    }
}
