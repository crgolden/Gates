Set-StrictMode -Version Latest
$script:gateScratchFolder = 's'
$script:fixtureTeardownLeft = 'fixture teardown left {0} path(s) under {1}: {2}'
$script:scratchRootAction = 'Create scratch root'
$script:fixtureRemoveAction = 'Remove'

function Get-GateScratchPath([string]$Name) {
    return Join-Path (Join-Path (Get-GateStateRoot) $script:gateScratchFolder) $Name
}

function Get-GateOutputDirectory([string]$repo) {
    $output = Join-Path (Get-GateSlotDirectory) $repo
    New-GateDirectory -Path $output
    return $output
}

function Initialize-GateScratchRoot {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    $root = Join-Path (Get-GateStateRoot) $script:gateScratchFolder
    if ($PSCmdlet.ShouldProcess($root, $script:scratchRootAction)) {
        New-GateDirectory -Path $root
    }
}

function Remove-GateFixtureTree {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, $script:fixtureRemoveAction)) {
        $left = @(Remove-GateTree -Path $Path)
        $firstLeft, $null = $left
        if ($left.Count) { throw ($script:fixtureTeardownLeft -f $left.Count, $Path, $firstLeft) }
    }
}
