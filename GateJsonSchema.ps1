function Get-JsonSchemaProblem([string]$RepoPath, [string]$File) {
    $path = [IO.Path]::GetFullPath((Join-Path $RepoPath $File))
    $text = Read-GateFileText -Path $path
    try { $document = $text | ConvertFrom-Json -AsHashtable -ErrorAction Stop }
    catch { return "${File}: not JSON ($($_.Exception.Message))" }
    $schema = if ($document -is [hashtable]) { [string]$document['$schema'] }
    if ([string]::IsNullOrWhiteSpace($schema)) { return "${File}: names no `$schema" }
    if ($schema -match '^[A-Za-z][A-Za-z0-9+.-]*://') { return "${File}: `$schema '$schema' is a URL, and a checked file names a schema file of the repo" }
    $schemaPath = [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $path) $schema))
    if (-not (Test-GateFile -Path $schemaPath)) { return "${File}: `$schema '$schema' is no file" }
    try { $null = Test-Json -Json $text -Schema (Read-GateFileText -Path $schemaPath) -ErrorAction Stop }
    catch { return "${File}: $($_.Exception.Message)" }
    return $null
}

function Test-JsonSchemaStep([string]$Name, [string]$RepoPath, [string[]]$Patterns, [string[]]$Files) {
    Use-GateModule 'GateJsonSchema.ps1'
    $checked = @($Files | Where-Object { $_ -and (Test-StepInputMatch -file $_ -patterns $Patterns) } | Sort-Object)
    if (-not $checked.Count) { Stop-GateRun $Name "no file matches $($Patterns -join ', ')"; return }
    $problems = @($checked | ForEach-Object { Get-JsonSchemaProblem -RepoPath $RepoPath -File $_ } | Where-Object { $_ })
    foreach ($problem in $problems) { Publish-GateLine -Text "    $problem" }
    if ($problems.Count) { Stop-GateRun $Name "$($problems.Count) of $($checked.Count) file(s) fail (listed above)"; return }
    Write-Row $Name 'PASS' "$($checked.Count) file(s), each valid against the schema it names"
}
