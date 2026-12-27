Set-StrictMode -Version Latest
$script:gitRepoFileArguments = @('ls-files', '-co', '--exclude-standard')
$script:gitIndexVariable = 'GIT_INDEX_FILE'
$script:gitObjectsVariable = 'GIT_OBJECT_DIRECTORY'
$script:gitAlternatesVariable = 'GIT_ALTERNATE_OBJECT_DIRECTORIES'
$script:gitFolder = '.git'

function Get-GateRepoFile([string]$RepoPath) {
    [string[]]@(git -C $RepoPath @script:gitRepoFileArguments)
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
