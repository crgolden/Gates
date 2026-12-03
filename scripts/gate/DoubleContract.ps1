function Get-DefinedFunctionTable([string]$Path) {
    $tokens = $null
    $errors = $null
    $ast = [Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors)
    $found = [ordered]@{}
    foreach ($function in $ast.FindAll({ param($node) $node -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
        $parameters = if ($function.Parameters) { $function.Parameters } elseif ($function.Body.ParamBlock) { $function.Body.ParamBlock.Parameters } else { @() }
        $found[$function.Name] = @($parameters | ForEach-Object { $_.Name.VariablePath.UserPath.ToLowerInvariant() })
    }
    return $found
}

function Get-ContractReport([string[]]$RealFiles, [string[]]$StandInFiles) {
    $real = @{}
    foreach ($file in $RealFiles) {
        $defined = Get-DefinedFunctionTable $file
        foreach ($name in $defined.Keys) { $real[$name] = [pscustomobject]@{ File = Split-Path -Leaf $file; Parameters = $defined[$name] } }
    }
    $problems = [Collections.Generic.List[string]]::new()
    $checked = 0
    foreach ($file in $StandInFiles) {
        $defined = Get-DefinedFunctionTable $file
        foreach ($name in $defined.Keys) {
            if (-not $real.ContainsKey($name)) { continue }
            $checked++
            $wanted = $real[$name].Parameters -join ','
            $got = $defined[$name] -join ','
            if ($wanted -cne $got) { $problems.Add("$(Split-Path -Leaf $file) $name($got) differs from $($real[$name].File) $name($wanted)") }
        }
    }
    return [pscustomobject]@{ Problems = @($problems); Checked = $checked }
}

function Select-GateModule([string[]]$Names) {
    @($Names | Where-Object { [IO.Path]::GetFileName($_) -cmatch '^Gate[A-Z]\w*\.ps1$' })
}

function Select-GateStandIn([string[]]$Names) {
    @($Names | Where-Object { [IO.Path]::GetFileName($_) -clike '*.Tests.ps1' })
}
