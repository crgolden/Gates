Set-StrictMode -Version Latest
. (Join-Path $PSScriptRoot 'LineText.ps1')

$script:repoClimbRule = 27
$script:machineBranchRule = 28
$script:repoClimbExtensions = $script:hashCommentExtensions + $script:scriptExtensions + @($script:astroExtension)
$script:machineBranchExtensions = $script:repoClimbExtensions + @($script:csharpSourceExtension)
$script:hashCommentPattern = '^\s*#'
$script:slashCommentPattern = '^\s*//'
$script:machineVariables = @('COMPUTERNAME', 'USERNAME', 'USERDOMAIN')
$script:shellMachineVariables = @('HOSTNAME', 'HOST', 'USER', 'LOGNAME')
$script:shellMachineCommands = @('hostname', 'whoami', 'uname -n', 'id -un')
$script:shellScriptPath = '$0'
$script:shellOwnLocation = [regex]::Escape($script:shellScriptPath) + '\b|\$\{?BASH_SOURCE\b'
$script:shellDirectoryCommand = 'dirname'
$script:shellParentChain = '(?:\b' + $script:shellDirectoryCommand + '\s+"?\$\(\s*)*\b' + $script:shellDirectoryCommand + '\s+"?(?:\$\(\s*(?:readlink\s+-f|realpath)\s+"?)?(?:' + $script:shellOwnLocation + ')'
$script:shellMachineRead = '\$\{?(?:' + ($script:shellMachineVariables -join '|') + ')\b|(?:\$\(|`)\s*(?:' + (@($script:shellMachineCommands | ForEach-Object { [regex]::Escape($_) }) -join '|') + ')\b'
$script:shellComparison = '(?:\[\[?|\btest\b)[^\]]*\s!?==?\s|\bcase\b.*\bin\b'
$script:repoClimbCategory = 'path-leaves-the-repo'
$script:repoClimbDisposition = 'take-it-as-an-argument'
$script:machineBranchCategory = 'branches-on-the-machine'
$script:machineBranchDisposition = 'read-one-configured-value'
$script:parentSegment = '(?:^|[\\/''"])\.\.(?=[\\/''"]|$)'
$script:powerShellParentChain = '(?:Split-Path\s+-Parent\s+\(?\s*)+(?<anchor>\$PSScriptRoot|\$PSCommandPath)\b'
$script:pythonParentChain = '(?:os\.path\.dirname\(\s*)+(?:os\.path\.(?:abspath|realpath)\(\s*)?__file__'
$script:pathlibParentChain = 'Path\(\s*__file__\s*\)(?:\.(?:resolve|absolute)\(\))?(?<parents>(?:\.parent\b)+)?(?:\.parents\[(?<index>\d+)\])?'
$script:ownLocation = '\$PSScriptRoot|\$PSCommandPath|__file__|__dirname|import\.meta\.(?:url|dirname)|' + $script:shellOwnLocation
$script:machineVariableAlternation = '(?:' + ($script:machineVariables -join '|') + ')'
$script:machineRead = '\$env:' + $script:machineVariableAlternation + '\b|os\.environ(?:\.get)?\s*[\[(]\s*[''"]' + $script:machineVariableAlternation + '[''"]|os\.getenv\s*\(\s*[''"]' + $script:machineVariableAlternation + '[''"]|socket\.gethostname\s*\(|platform\.node\s*\(|getpass\.getuser\s*\(|Environment\.(?:MachineName|UserName|UserDomainName)\b|\bos\.(?:hostname|userInfo)\s*\(|process\.env\.' + $script:machineVariableAlternation + '\b'
$script:comparison = '\s-[ci]?(?:eq|ne|like|notlike|match|notmatch|in|notin|contains|notcontains)\b|[!=]==?|\bswitch\b|\bnot\s+in\b|\bin\s*[(\[{]|\.Equals\s*\(|\.(?:startsWith|StartsWith|endsWith|EndsWith|includes|Contains)\s*\('

function Test-WhereItRunsCommentLine([string]$Line, [string]$Extension) {
    $marker = if ($Extension -in $script:hashCommentExtensions) { $script:hashCommentPattern } else { $script:slashCommentPattern }
    $Line -match $marker
}

function Get-UpwardStepCount([string]$Line) {
    $steps = [regex]::Matches($Line, $script:parentSegment).Count
    foreach ($chain in [regex]::Matches($Line, $script:powerShellParentChain)) {
        $parents = [regex]::Matches($chain.Value, 'Split-Path').Count
        $steps += if ($chain.Groups['anchor'].Value -eq '$PSCommandPath') { $parents - 1 } else { $parents }
    }
    foreach ($chain in [regex]::Matches($Line, $script:pythonParentChain)) {
        $steps += [regex]::Matches($chain.Value, 'dirname').Count - 1
    }
    foreach ($chain in [regex]::Matches($Line, $script:shellParentChain)) {
        $steps += [regex]::Matches($chain.Value, $script:shellDirectoryCommand).Count - 1
    }
    foreach ($chain in [regex]::Matches($Line, $script:pathlibParentChain)) {
        $parents = [regex]::Matches($chain.Groups['parents'].Value, 'parent').Count
        $steps += [math]::Max(0, $parents - 1)
        if ($chain.Groups['index'].Success) { $steps += [int]$chain.Groups['index'].Value + [math]::Min(1, $parents) }
    }
    return $steps
}

function Get-FolderDepth([string]$RelativeFolder) {
    @($RelativeFolder.Split([char[]]@('\', '/')) | Where-Object { $_ -and $_ -ne '.' }).Count
}

function Get-RepoClimbFinding([string[]]$Lines, [int]$Depth, [string]$Extension) {
    if ($script:repoClimbExtensions -notcontains $Extension) { return }
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ((Test-WhereItRunsCommentLine -Line $line -Extension $Extension) -or $line -notmatch $script:ownLocation) { continue }
        if ((Get-UpwardStepCount -Line $line) -gt $Depth) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line.Trim(); Category = $script:repoClimbCategory; Disposition = $script:repoClimbDisposition }
        }
    }
}

function Get-MachineBranchFinding([string[]]$Lines, [string]$Extension) {
    if ($script:machineBranchExtensions -notcontains $Extension) { return }
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if (Test-WhereItRunsCommentLine -Line $line -Extension $Extension) { continue }
        $branches = if ($Extension -eq $script:shellExtension) { $line -cmatch $script:shellMachineRead -and $line -match $script:shellComparison } else { $line -match $script:machineRead -and $line -match $script:comparison }
        if ($branches) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line.Trim(); Category = $script:machineBranchCategory; Disposition = $script:machineBranchDisposition }
        }
    }
}
