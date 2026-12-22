Set-StrictMode -Version Latest
function Use-GateVariable([hashtable]$Environment, [scriptblock]$Body) {
    $names = if ($null -eq $Environment) { @() } else { @($Environment.Keys | Where-Object { $_ }) }
    $before = @{}
    foreach ($name in $names) { $before[$name] = Get-GateVariable -Name $name }
    try {
        foreach ($name in $names) { Set-GateVariable -Name $name -Value $Environment[$name] }
        & $Body
    }
    finally {
        foreach ($name in $names) { Set-GateVariable -Name $name -Value $before[$name] }
    }
}

function Use-GateFolder([string]$Path, [scriptblock]$Body) {
    Enter-GateFolder -Path $Path
    try { & $Body }
    finally { Exit-GateFolder }
}

function Invoke-GateCommandInFolder([string]$Command, [string[]]$Arguments, [string]$WorkingDirectory, [hashtable]$Environment) {
    Use-GateFolder -Path $WorkingDirectory -Body {
        Use-GateVariable -Environment $Environment -Body { (Invoke-GateCommandWithError -Command $Command -Arguments $Arguments).Output }
    }
}

function Get-GateGitValue([string]$RepoPath, [string[]]$Arguments) {
    $found = Invoke-GateGit -RepoPath $RepoPath -Arguments $Arguments
    if ($found.ExitCode -ne $script:commandSucceeded) { return $null }
    $value = ($found.Output -join [string]::Empty).Trim()
    if ($value) { return $value }
    return $null
}

function Invoke-GateStreamedCommand([string]$Command, [string[]]$Arguments, [string]$WorkingDirectory, [hashtable]$Environment) {
    Use-GateFolder -Path $WorkingDirectory -Body {
        $global:LASTEXITCODE = $null
        Use-GateVariable -Environment $Environment -Body { Invoke-GateNative -Command $Command -Arguments $Arguments }
    }
}
