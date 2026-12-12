Set-StrictMode -Version Latest
$script:gateScratchFolder = 's'
$script:fixtureTeardownLeft = 'fixture teardown left {0} path(s) under {1}: {2}'

function Get-GateScratchPath([string]$Name) {
    return Join-Path (Join-Path (Get-GateStateRoot) $script:gateScratchFolder) $Name
}

function Initialize-GateScratchRoot {
    [CmdletBinding(SupportsShouldProcess)]
    param()
    $root = Join-Path (Get-GateStateRoot) $script:gateScratchFolder
    if ($PSCmdlet.ShouldProcess($root, 'Create scratch root')) {
        New-GateDirectory -Path $root
    }
}

function Remove-GateFixtureTree {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, 'Remove')) {
        $left = @(Remove-GateTree -Path $Path)
        if ($left.Count) { throw ($script:fixtureTeardownLeft -f $left.Count, $Path, $left[0]) }
    }
}
