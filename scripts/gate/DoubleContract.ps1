Set-StrictMode -Version Latest
$script:gateModulePrefix = 'Gate'
$script:gateModuleSuffix = '.ps1'
$script:gateModulePattern = '^' + [regex]::Escape($script:gateModulePrefix) + '[A-Z]\w*' + [regex]::Escape($script:gateModuleSuffix) + '$'
$script:standInSuffix = '.Tests.ps1'
$script:doubleParameterJoin = ','
$script:doubleContractProblem = '{0} {1}({2}) differs from {3} {1}({4})'

function Get-DefinedFunctionTable([string]$Text) {
    $ast = [Management.Automation.Language.Parser]::ParseInput($Text, [ref]$null, [ref]$null)
    $found = [ordered]@{}
    foreach ($function in $ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
        $parameters = if ($function.Parameters) { $function.Parameters } elseif ($function.Body.ParamBlock) { $function.Body.ParamBlock.Parameters } else { @() }
        $found[$function.Name] = @($parameters | ForEach-Object { $_.Name.VariablePath.UserPath.ToLowerInvariant() })
    }
    return $found
}

function Get-ContractReport([Collections.IDictionary]$RealSources, [Collections.IDictionary]$StandInSources) {
    $real = @{}
    foreach ($file in $RealSources.Keys) {
        $defined = Get-DefinedFunctionTable $RealSources[$file]
        foreach ($name in $defined.Keys) { $real[$name] = [pscustomobject]@{ File = Split-Path -Leaf $file; Parameters = $defined[$name] } }
    }
    $problems = [Collections.Generic.List[string]]::new()
    $checked = [Collections.Generic.List[string]]::new()
    foreach ($file in $StandInSources.Keys) {
        $defined = Get-DefinedFunctionTable $StandInSources[$file]
        foreach ($name in $defined.Keys) {
            if (-not $real.ContainsKey($name)) { continue }
            $checked.Add($name)
            $wanted = $real[$name].Parameters -join $script:doubleParameterJoin
            $got = $defined[$name] -join $script:doubleParameterJoin
            if ($wanted -cne $got) { $problems.Add(($script:doubleContractProblem -f (Split-Path -Leaf $file), $name, $got, $real[$name].File, $wanted)) }
        }
    }
    return [pscustomobject]@{ Problems = @($problems); Checked = $checked.Count }
}

function Select-GateModule([string[]]$Names) {
    @($Names | Where-Object { [IO.Path]::GetFileName($_) -cmatch $script:gateModulePattern })
}

function Select-GateStandIn([string[]]$Names) {
    @($Names | Where-Object { [IO.Path]::GetFileName($_) -clike "*$script:standInSuffix" })
}
