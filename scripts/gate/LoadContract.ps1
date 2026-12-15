Set-StrictMode -Version Latest
$script:dotSourcedSuffix = '.ps1'
$script:dotSourcedFile = [regex]::new('(?:^|[\\/])([\w.-]+' + [regex]::Escape($script:dotSourcedSuffix) + ')$')
$script:missingCallLine = '{0}: {1}'
$script:dotSourceGroup = 1
$script:scriptScopeSeparator = ':'
$script:scriptScopeParts = 2
$script:soleOwnerCount = 1

function Get-DotSourced($Ast) {
    foreach ($command in $Ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] -and $n.InvocationOperator -eq [Management.Automation.Language.TokenKind]::Dot }, $true)) {
        foreach ($string in $command.FindAll({ param($n) $n -is [Management.Automation.Language.StringConstantExpressionAst] -or $n -is [Management.Automation.Language.ExpandableStringExpressionAst] }, $true)) {
            $match = $script:dotSourcedFile.Match($string.Value)
            if ($match.Success) { $match.Groups[$script:dotSourceGroup].Value }
        }
    }
}

function Get-TopLevelScriptName($Ast) {
    foreach ($statement in @($Ast.EndBlock.Statements)) {
        $target = if ($statement -is [Management.Automation.Language.AssignmentStatementAst]) { $statement.Left }
        if ($target -is [Management.Automation.Language.VariableExpressionAst] -and $target.VariablePath.IsScript) {
            $null, $name = $target.VariablePath.UserPath -split $script:scriptScopeSeparator, $script:scriptScopeParts
            $name
        }
    }
}

function Get-FileByLeaf([Collections.IDictionary]$Parsed) {
    $byLeaf = @{}
    foreach ($path in $Parsed.Keys) {
        $leaf = [IO.Path]::GetFileName($path)
        if (-not $byLeaf.ContainsKey($leaf)) { $byLeaf[$leaf] = [Collections.Generic.List[string]]::new() }
        $byLeaf[$leaf].Add($path)
    }
    return $byLeaf
}

function Get-LoadScope([string]$Path, [Collections.IDictionary]$Parsed, [hashtable]$ByLeaf) {
    $scope = [Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    [void]$scope.Add($Path)
    $pending = [Collections.Generic.Queue[string]]::new()
    $pending.Enqueue($Path)
    while ($pending.Count) {
        foreach ($leaf in @(Get-DotSourced $Parsed[$pending.Dequeue()])) {
            foreach ($loaded in @(if ($ByLeaf.ContainsKey($leaf)) { $ByLeaf[$leaf] })) {
                if ($scope.Add($loaded)) { $pending.Enqueue($loaded) }
            }
        }
    }
    return , @($scope)
}

function Get-ScopeNameOwner([string[]]$Scope, [hashtable]$Names) {
    $owners = [Collections.Generic.Dictionary[string, Collections.Generic.SortedSet[string]]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($file in $Scope) {
        foreach ($name in $Names[$file]) {
            if (-not $owners.ContainsKey($name)) { $owners[$name] = [Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase) }
            [void]$owners[$name].Add($file)
        }
    }
    return , $owners
}

function Get-SharedScriptName([Collections.IDictionary]$Parsed) {
    $names = @{}
    foreach ($path in $Parsed.Keys) { $names[$path] = @(Get-TopLevelScriptName $Parsed[$path]) }
    $byLeaf = Get-FileByLeaf $Parsed
    $shared = [Collections.Generic.SortedDictionary[string, Collections.Generic.SortedSet[string]]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($path in $Parsed.Keys) {
        $owners = Get-ScopeNameOwner -Scope (Get-LoadScope -Path $path -Parsed $Parsed -ByLeaf $byLeaf) -Names $names
        foreach ($name in @($owners.Keys | Where-Object { $owners[$_].Count -gt $script:soleOwnerCount })) {
            if (-not $shared.ContainsKey($name)) { $shared[$name] = [Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase) }
            $shared[$name].UnionWith($owners[$name])
        }
    }
    foreach ($name in $shared.Keys) { [pscustomobject]@{ Name = $name; Files = @($shared[$name]) } }
}

function Get-DotSourceEdge([Collections.IDictionary]$Parsed) {
    $edges = @{}
    foreach ($path in $Parsed.Keys) {
        $leaf = [IO.Path]::GetFileName($path)
        if (-not $edges.ContainsKey($leaf)) { $edges[$leaf] = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase) }
        foreach ($loaded in @(Get-DotSourced $Parsed[$path])) { [void]$edges[$leaf].Add($loaded) }
    }
    return $edges
}

function Get-FunctionDefinitionTable([Collections.IDictionary]$Parsed) {
    $definitions = @{}
    foreach ($leaf in $Parsed.Keys) {
        foreach ($function in $Parsed[$leaf].FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
            if (-not $definitions.ContainsKey($function.Name)) { $definitions[$function.Name] = [Collections.Generic.List[string]]::new() }
            $definitions[$function.Name].Add($leaf)
        }
    }
    return $definitions
}

function Get-LoadedTreeTable($Ast, [string]$Self, [Collections.IDictionary]$Parsed) {
    $trees = [ordered]@{}
    $pending = [Collections.Generic.Queue[string]]::new()
    $pending.Enqueue($Self)
    while ($pending.Count) {
        $leaf = $pending.Dequeue()
        $tree = if ($leaf -ceq $Self) { $Ast } else { $Parsed[$leaf] }
        if ($trees.Contains($leaf) -or -not $tree) { continue }
        $trees[$leaf] = $tree
        foreach ($next in @(Get-DotSourced $tree | Where-Object { $Parsed.Contains($_) })) { $pending.Enqueue($next) }
    }
    return $trees
}

function Test-InsideFunction($Node) {
    for ($parent = $Node.Parent; $parent; $parent = $parent.Parent) {
        if ($parent -is [Management.Automation.Language.FunctionDefinitionAst]) { return $true }
    }
    return $false
}

function Get-CommandCall($Ast) {
    $Ast.FindAll({ param($n) $n -is [Management.Automation.Language.CommandAst] }, $true)
}

function Get-LoadedFunctionBody([Collections.IDictionary]$Trees) {
    $bodies = @{}
    foreach ($leaf in $Trees.Keys) {
        foreach ($function in $Trees[$leaf].FindAll({ param($n) $n -is [Management.Automation.Language.FunctionDefinitionAst] }, $true)) {
            if (-not $bodies.ContainsKey($function.Name)) { $bodies[$function.Name] = @{ Leaf = $leaf; Ast = $function } }
        }
    }
    return $bodies
}

function Get-TopLevelCall($Ast, [string]$Self, [Collections.IDictionary]$Trees) {
    foreach ($call in @(Get-CommandCall $Ast)) { @{ Leaf = $Self; Call = $call } }
    foreach ($leaf in @($Trees.Keys | Where-Object { $_ -cne $Self })) {
        foreach ($call in @(Get-CommandCall $Trees[$leaf] | Where-Object { -not (Test-InsideFunction $_) })) { @{ Leaf = $leaf; Call = $call } }
    }
}

function Get-MissingCall($Ast, [string]$Self, [Collections.IDictionary]$Parsed, [hashtable]$Definitions) {
    $trees = Get-LoadedTreeTable -Ast $Ast -Self $Self -Parsed $Parsed
    $bodies = Get-LoadedFunctionBody -Trees $trees
    $pending = [Collections.Generic.Queue[object]]::new()
    foreach ($call in @(Get-TopLevelCall -Ast $Ast -Self $Self -Trees $trees)) { $pending.Enqueue($call) }
    $walked = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    while ($pending.Count) {
        $next = $pending.Dequeue()
        $name = $next.Call.GetCommandName()
        if ($name -and $Definitions.ContainsKey($name) -and -not $bodies.ContainsKey($name)) { $script:missingCallLine -f $next.Leaf, $name }
        if (-not $name -or -not $bodies.ContainsKey($name) -or -not $walked.Add($name)) { continue }
        foreach ($call in @(Get-CommandCall $bodies[$name].Ast)) { $pending.Enqueue(@{ Leaf = $bodies[$name].Leaf; Call = $call }) }
    }
}
