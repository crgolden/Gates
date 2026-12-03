$script:pesterManifestFile = 'gate.steps.psd1'
$script:pesterLocationCommands = @('Set-Location', 'Push-Location', 'Pop-Location', 'cd', 'sl', 'chdir', 'pushd', 'popd')
$script:pesterItemCommands = @('Remove-Item', 'Set-Item', 'New-Item', 'Clear-Item', 'Rename-Item', 'ri', 'rm', 'del', 'erase', 'si', 'ni', 'cli', 'rni')

function Get-PesterParallelStep($Manifest) {
    foreach ($step in @($Manifest.Steps)) {
        if ($step -is [Collections.IDictionary] -and $step.Contains('Pester')) {
            [pscustomobject]@{
                Name     = [string]$step.Name
                Paths    = [string[]]@($step.Pester.Paths | Where-Object { $_ })
                Parallel = -not ($step.Pester.Contains('Parallel') -and $step.Pester.Parallel -eq $false)
            }
        }
    }
}

function Test-PesterPathPattern([string]$File, [string[]]$Patterns) {
    $included = $false
    foreach ($pattern in $Patterns) {
        if ($pattern.StartsWith('!')) {
            if ($File -like $pattern.Substring(1)) { return $false }
        }
        elseif ($File -like $pattern) { $included = $true }
    }
    return $included
}

function Test-PesterEnvPath($Element) {
    $value = if ($Element -is [Management.Automation.Language.StringConstantExpressionAst]) { $Element.Value } else { $null }
    return [bool]($value -and $value -match '^(?i)env:')
}

function Test-PesterEnvAssignment($Node) {
    $target = $Node.Left
    while ($target -is [Management.Automation.Language.ConvertExpressionAst]) { $target = $target.Child }
    return $target -is [Management.Automation.Language.VariableExpressionAst] -and [string]::Equals($target.VariablePath.DriveName, 'env', [StringComparison]::OrdinalIgnoreCase)
}

function Test-PesterStaticStateCall($Node) {
    if (-not ($Node.Static -and $Node.Expression -is [Management.Automation.Language.TypeExpressionAst])) { return $false }
    $type = $Node.Expression.TypeName.FullName -replace '^System\.', ''
    $member = [string]$Node.Member.Value
    $environment = [string]::Equals($type, 'Environment', [StringComparison]::OrdinalIgnoreCase) -and $member -in 'SetEnvironmentVariable', 'set_CurrentDirectory'
    $directory = ($type -in 'IO.Directory', 'Directory') -and [string]::Equals($member, 'SetCurrentDirectory', [StringComparison]::OrdinalIgnoreCase)
    return $environment -or $directory
}

function Test-PesterStateCommand($Node) {
    $name = $Node.GetCommandName()
    if ($script:pesterLocationCommands -contains $name) { return $true }
    if ($script:pesterItemCommands -notcontains $name) { return $false }
    return @($Node.CommandElements | Select-Object -Skip 1 | Where-Object { Test-PesterEnvPath $_ }).Count -gt 0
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
        [pscustomobject]@{ Line = $line; Raw = $Lines[$line - 1].Trim() }
    }
}

function Get-PesterParallelFinding([string]$Suite, [string[]]$Lines, [object[]]$Steps) {
    $owing = @($Steps | Where-Object { $_.Parallel -and (Test-PesterPathPattern -File $Suite -Patterns $_.Paths) })
    if (-not $owing.Count) { return }
    foreach ($write in @(Get-PesterStateWriteLine -Lines $Lines)) {
        [pscustomobject]@{ Line = $write.Line; Raw = $write.Raw; Category = 'writes-process-state-in-parallel'; Disposition = 'take-the-state-as-data' }
    }
}
