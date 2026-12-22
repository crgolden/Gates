Set-StrictMode -Version Latest
$script:processFolderAction = 'Set-Location'

function Enter-GateFolder([string]$Path) {
    Push-Location -LiteralPath $Path
}

function Exit-GateFolder {
    Pop-Location
}

function Get-GateFolder {
    (Get-Location).ProviderPath
}

function Set-GateFolder {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, $script:processFolderAction)) {
        Set-Location -LiteralPath $Path
        [Environment]::CurrentDirectory = (Get-Location).ProviderPath
    }
}

function Get-GateTempFolder {
    [IO.Path]::GetTempPath()
}
