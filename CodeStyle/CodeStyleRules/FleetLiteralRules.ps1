Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')
$script:fleetLiteralRule = 29
$script:fleetManifestVariable = 'GATE_FLEET_MANIFEST'
$script:fleetManifestAbsent = 'rule 29 reads the fleet manifest {0}, which is absent'
$script:fleetManifestUnnamed = 'rule 29 judges nothing: neither -FleetManifest nor {0} names a fleet manifest'
$script:fleetPublicVisibility = 'PUBLIC'
$script:fleetPathCharacter = '[^\s''"`)\]>,;|*{}<]'
$script:fleetPathEnd = [char[]]@('.', ':')
$script:fleetSeparator = '/'
$script:fleetParentSegment = '..'
$script:fleetCurrentSegment = '.'
$script:fleetProfileFolder = 'Users'
$script:fleetBinaryMark = [char]0
$script:fleetProfilePath = '(?i)(?<![A-Za-z0-9])[A-Z]:[\\/]+' + $script:fleetProfileFolder + '[\\/]+[^\\/\s''"`<>%$]+'
$script:fleetUrlToken = '[A-Za-z][A-Za-z0-9+.-]*://[^\s''"`<>)\]]*'
$script:fleetActionKey = 'uses'
$script:fleetActionToken = '(?<=\b' + $script:fleetActionKey + ':\s*[''"]?)(?<action>[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+(?:/[^\s@''"]*)?)@[^\s''"]+'
$script:fleetActionHost = 'github.com/'
$script:fleetJsonExtensions = @('.json', '.map')
$script:fleetJsonSeparatorEscape = '\\[\\/]'
$script:fleetJsonOtherEscape = '\\.'
$script:fleetJsonEscapeBlank = ' '
$script:fleetDisposition = 'generate-or-configure-it'
$script:fleetPathCategory = 'names-a-fleet-path'
$script:fleetHostCategory = 'names-a-fleet-host'
$script:fleetUrlCategory = 'names-a-private-url'
$script:fleetProfileCategory = 'names-a-profile-path'
$script:fleetNoReposRefusal = 'The fleet manifest lists no repos: rule 29 judges each repo by its row.'
$script:fleetRowFieldsRefusal = 'Every repos row of the fleet manifest names its name, its visibility and its agentGuide.'
$script:fleetMachinesRefusal = 'The fleet manifest lists its machines, each by its name: rule 29 reads them as the fleet hosts.'
$script:fleetNoUrlsRefusal = 'The fleet manifest names no privateUrls: rule 29 reads them as the URL prefixes no public repo holds.'
$script:fleetNoRowRefusal = 'The fleet manifest has no repos row for {0}: rule 29 judges a repo by its row''s visibility.'
$script:fleetPathSplit = '[\\/]'
$script:fleetPathPatternFormat = '(?<![A-Za-z0-9_.-])(?<climb>(?:\.\.[\\/])*)(?<root>{0})[\\/](?<rest>{1}*)'
$script:fleetRootSeparator = '|'
$script:fleetActionGroup = 'action'
$script:fleetRootGroup = 'root'
$script:fleetClimbGroup = 'climb'
$script:fleetRestGroup = 'rest'
$script:fleetHostPatternFormat = '(?i)(?<![A-Za-z0-9-])(?:{0})(?![A-Za-z0-9-])'
$script:fleetTextJoin = "`n"
$script:fleetLastSegmentOffset = 1

function Get-FleetManifestPath {
    $path = Get-GateVariable -Name $script:fleetManifestVariable
    if (-not [string]::IsNullOrWhiteSpace($path)) { return $path }
    return Get-GateScopedVariable -Name $script:fleetManifestVariable -Scope User
}

function ConvertTo-FleetTerm($Manifest) {
    $rows = @($Manifest.repos | Where-Object { $null -ne $_ })
    if (-not $rows.Count) { throw $script:fleetNoReposRefusal }
    $visibility = [Collections.Generic.Dictionary[string, string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($row in $rows) {
        if (-not $row.name -or -not $row.visibility -or -not $row.agentGuide) {
            throw $script:fleetRowFieldsRefusal
        }
        $visibility[[string]$row.name] = [string]$row.visibility
    }
    $machines = @($Manifest.machines | Where-Object { $null -ne $_ })
    if (-not $machines.Count -or @($machines | Where-Object { -not $_.name }).Count) {
        throw $script:fleetMachinesRefusal
    }
    if ($null -eq $Manifest.privateUrls) { throw $script:fleetNoUrlsRefusal }
    $guideRoots = @($rows | ForEach-Object { $guideRoot, $null = [string]$_.agentGuide -split $script:fleetPathSplit; $guideRoot })
    [pscustomobject]@{
        Visibility = $visibility
        Roots      = [string[]]@(@($visibility.Keys) + $guideRoots | Sort-Object -Unique)
        Hosts      = [string[]]@($machines | ForEach-Object { [string]$_.name })
        Urls       = [string[]]@($Manifest.privateUrls | Where-Object { $_ })
    }
}

function Test-FleetPublicRepo($Terms, [string]$Repo) {
    if (-not $Terms.Visibility.ContainsKey($Repo)) { throw ($script:fleetNoRowRefusal -f $Repo) }
    [string]::Equals($Terms.Visibility[$Repo], $script:fleetPublicVisibility, [StringComparison]::OrdinalIgnoreCase)
}

function Resolve-FleetPath([string]$Folder, [string]$Path) {
    $segments = [Collections.Generic.List[string]]::new()
    foreach ($segment in @(($Folder + $script:fleetSeparator + $Path) -split $script:fleetPathSplit)) {
        if (-not $segment -or $segment -eq $script:fleetCurrentSegment) { continue }
        if ($segment -ne $script:fleetParentSegment) { $segments.Add($segment); continue }
        if (-not $segments.Count) { return $null }
        $segments.RemoveAt($segments.Count - $script:fleetLastSegmentOffset)
    }
    return $segments -join $script:fleetSeparator
}

function Get-FleetPathPattern($Terms) {
    $roots = @($Terms.Roots | Sort-Object { $_.Length } -Descending | ForEach-Object { [regex]::Escape($_) })
    $script:fleetPathPatternFormat -f ($roots -join $script:fleetRootSeparator), $script:fleetPathCharacter
}

function Get-FleetRepoPath([string[]]$Paths) {
    $held = [Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    $names = [Collections.Generic.HashSet[string]]::new([StringComparer]::Ordinal)
    foreach ($path in $Paths) {
        $parts = [Collections.Generic.List[string]]::new()
        foreach ($part in @($path -split $script:fleetPathSplit | Where-Object { $_ })) {
            if ($parts.Count) { [void]$names.Add([Linq.Enumerable]::Last($parts)) }
            $parts.Add($part)
            [void]$held.Add($parts -join $script:fleetSeparator)
        }
    }
    [pscustomobject]@{ Held = $held; Names = $names }
}

function Test-FleetOwnPath([string]$Folder, [string]$Path, [string]$Root, [scriptblock]$Holds, [scriptblock]$Names) {
    if ($null -ne (Resolve-FleetPath -Folder $Folder -Path $Path) -and (& $Names $Root)) { return $true }
    foreach ($base in @($null, $Folder)) {
        $resolved = Resolve-FleetPath -Folder $base -Path $Path
        if ($resolved -and (& $Holds $resolved)) { return $true }
    }
    return $false
}

function Test-FleetInsideSpan([int]$Index, [object[]]$Spans) {
    foreach ($span in $Spans) {
        if ($Index -ge $span.Index -and $Index -lt $span.Index + $span.Length) { return $true }
    }
    return $false
}

function ConvertFrom-FleetJsonEscape([string]$Line) {
    $separated = [regex]::Replace($Line, $script:fleetJsonSeparatorEscape, $script:fleetSeparator)
    [regex]::Replace($separated, $script:fleetJsonOtherEscape, $script:fleetJsonEscapeBlank)
}

function Test-FleetPrivateAction([object[]]$Actions, $Terms) {
    foreach ($action in $Actions) {
        $reference = $script:fleetActionHost + $action.Groups[$script:fleetActionGroup].Value + $script:fleetSeparator
        if (@($Terms.Urls | Where-Object { $reference.Contains($_, [StringComparison]::OrdinalIgnoreCase) }).Count) { return $true }
    }
    return $false
}

function Get-FleetLiteralCategory([string]$Line, $Terms, [string]$Folder, [scriptblock]$Holds, [scriptblock]$Names, [string]$PathPattern) {
    $actions = @([regex]::Matches($Line, $script:fleetActionToken))
    if (Test-FleetPrivateAction -Actions $actions -Terms $Terms) { return $script:fleetUrlCategory }
    $urls = @([regex]::Matches($Line, $script:fleetUrlToken)) + $actions
    foreach ($match in [regex]::Matches($Line, $PathPattern)) {
        if (Test-FleetInsideSpan -Index $match.Index -Spans $urls) { continue }
        $root = $match.Groups[$script:fleetRootGroup].Value
        $path = $match.Groups[$script:fleetClimbGroup].Value + $root + $script:fleetSeparator + $match.Groups[$script:fleetRestGroup].Value.TrimEnd($script:fleetPathEnd)
        if (-not (Test-FleetOwnPath -Folder $Folder -Path $path -Root $root -Holds $Holds -Names $Names)) { return $script:fleetPathCategory }
    }
    foreach ($fleetHost in $Terms.Hosts) {
        if ($Line -match (Get-FleetHostPattern -FleetHost $fleetHost)) { return $script:fleetHostCategory }
    }
    foreach ($url in $Terms.Urls) {
        if ($Line.Contains($url, [StringComparison]::OrdinalIgnoreCase)) { return $script:fleetUrlCategory }
    }
    if ($Line -match $script:fleetProfilePath) { return $script:fleetProfileCategory }
    return $null
}

function Get-FleetHostPattern([string]$FleetHost) {
    $script:fleetHostPatternFormat -f [regex]::Escape($FleetHost)
}

function Test-FleetTextHoldsTerm([string]$Text, $Terms, [string]$PathPattern) {
    if ([regex]::IsMatch($Text, $script:fleetActionToken) -or [regex]::IsMatch($Text, $PathPattern) -or [regex]::IsMatch($Text, $script:fleetProfilePath)) { return $true }
    foreach ($fleetHost in $Terms.Hosts) {
        if ($Text -match (Get-FleetHostPattern -FleetHost $fleetHost)) { return $true }
    }
    foreach ($url in $Terms.Urls) {
        if ($Text.Contains($url, [StringComparison]::OrdinalIgnoreCase)) { return $true }
    }
    $false
}

function Get-FleetLiteralLine([string[]]$Lines, $Terms, [string]$Folder, [scriptblock]$Holds, [scriptblock]$Names = { $false }, [switch]$Json) {
    $pattern = Get-FleetPathPattern -Terms $Terms
    [string[]]$texts = if ($Json) { @($Lines | ForEach-Object { ConvertFrom-FleetJsonEscape -Line $_ }) } else { $Lines }
    if ($null -eq $texts) { return }
    if (-not (Test-FleetTextHoldsTerm -Text ([string]::Join($script:fleetTextJoin, $texts)) -Terms $Terms -PathPattern $pattern)) { return }
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $text = $texts[$i]
        $category = Get-FleetLiteralCategory -Line $text -Terms $Terms -Folder $Folder -Holds $Holds -Names $Names -PathPattern $pattern
        if ($category) { [pscustomobject]@{ Line = $i + $script:firstLineNumber; Raw = $Lines[$i].Trim(); Category = $category; Disposition = $script:fleetDisposition } }
    }
}

function Test-FleetTextLine([string[]]$Lines) {
    -not ([string]::Join([string]::Empty, $Lines).Contains($script:fleetBinaryMark))
}

function Get-FleetFileFinding([string[]]$Lines, $Terms, [string]$RelativeFolder, [string]$Extension, $RepoPaths) {
    if (-not (Test-FleetTextLine -Lines $Lines)) { return }
    $held = $RepoPaths.Held
    $names = $RepoPaths.Names
    $holds = { param($Path) $held.Contains($Path) }.GetNewClosure()
    $named = { param($Name) $names.Contains($Name) }.GetNewClosure()
    $json = $Extension -in $script:fleetJsonExtensions
    Get-FleetLiteralLine -Lines $Lines -Terms $Terms -Folder $RelativeFolder -Holds $holds -Names $named -Json:$json
}
