Set-StrictMode -Version Latest

function Test-GateFile([string]$Path) {
    Test-Path -LiteralPath $Path -PathType Leaf
}

function Test-GatePath([string]$Path) {
    Test-Path -LiteralPath $Path
}

function Test-GateDirectory([string]$Path) {
    Test-Path -LiteralPath $Path -PathType Container
}

function Read-GateFileText {
    [OutputType([string])]
    [CmdletBinding()]
    param([string]$Path)
    Get-Content -LiteralPath $Path -Raw
}

function Read-GateSharedText([string]$Path) {
    $reader = [IO.StreamReader]::new([IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try { $reader.ReadToEnd() }
    finally { $reader.Dispose() }
}

function Get-GateFileHash([string]$Path) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([IO.File]::ReadAllBytes($Path)))
}

function Read-GateFileLine {
    [OutputType([string[]])]
    [CmdletBinding()]
    param([string]$Path)
    [IO.File]::ReadAllLines($Path)
}

function Read-GateDataFile([string]$Path) {
    Import-PowerShellDataFile -LiteralPath $Path
}

function Read-GateCsv([string]$Path) {
    Import-Csv -LiteralPath $Path
}

function Get-GateChildName([string]$Path, [string]$Filter) {
    $child, $null = @(Get-ChildItem -LiteralPath $Path -Filter $Filter -Force -ErrorAction SilentlyContinue)
    if ($child) { $child.Name }
}

function Get-GateChildDirectory([string]$Path, [switch]$Hidden) {
    @(Get-ChildItem -LiteralPath $Path -Directory -Force:$Hidden -ErrorAction SilentlyContinue | ForEach-Object FullName)
}

function Get-GateChildFile([string]$Path, [string]$Filter) {
    @(Get-ChildItem -LiteralPath $Path -File -Filter $Filter -ErrorAction SilentlyContinue | ForEach-Object FullName)
}

function Find-GateFileItem([string]$Root, [string]$Filter = '*') {
    @(Get-ChildItem -LiteralPath $Root -Recurse -File -Filter $Filter -ErrorAction SilentlyContinue)
}

function Get-GateFileItem([string[]]$Path) {
    @(Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer })
}

function Get-GateFileStamp([IO.FileInfo]$Item) {
    "$($Item.Length):$($Item.LastWriteTimeUtc.Ticks)"
}

function Get-GateTreeFile([string]$Root) {
    @([IO.Directory]::EnumerateFiles($Root, '*', [IO.SearchOption]::AllDirectories))
}

function Get-GateItemPath([string]$Path) {
    (Get-Item -LiteralPath $Path).FullName
}

function Find-GateFile([string]$Root, [string[]]$Include) {
    @(Get-ChildItem -LiteralPath $Root -Recurse -File -Include $Include -ErrorAction SilentlyContinue | ForEach-Object FullName)
}
