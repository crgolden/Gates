function Get-GateRepoFile([string]$RepoPath) {
    [string[]]@(git -C $RepoPath ls-files -co --exclude-standard)
}

function Invoke-GateGit([string]$RepoPath, [string[]]$Arguments) {
    $global:LASTEXITCODE = $null
    $output = @(git -C $RepoPath @Arguments 2>$null)
    [pscustomobject]@{ ExitCode = $global:LASTEXITCODE; Output = [string[]]$output }
}

function Invoke-GateGitWithError([string]$RepoPath, [string[]]$Arguments) {
    $global:LASTEXITCODE = $null
    $output = @(git -C $RepoPath @Arguments 2>&1 | ForEach-Object { "$_" })
    [pscustomobject]@{ ExitCode = $global:LASTEXITCODE; Output = [string[]]$output }
}
