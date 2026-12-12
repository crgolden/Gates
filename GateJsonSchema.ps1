Set-StrictMode -Version Latest
$script:gateJsonSchemaModule = Split-Path -Leaf $PSCommandPath
$script:jsonSchemaKey = '$schema'
$script:jsonSchemaUrl = '^[A-Za-z][A-Za-z0-9+.-]*://'
$script:jsonNotJson = '{0}: not JSON ({1})'
$script:jsonNamesNoSchema = '{0}: names no $schema'
$script:jsonSchemaIsUrl = '{0}: $schema ''{1}'' is a URL, and a checked file names a schema file of the repo'
$script:jsonSchemaNoFile = '{0}: $schema ''{1}'' is no file'
$script:jsonSchemaInvalid = '{0}: {1}'
$script:jsonSchemaNoMatch = 'no file matches {0}'
$script:jsonSchemaProblemLine = '    {0}'
$script:jsonSchemaFailed = '{0} of {1} file(s) fail (listed above)'
$script:jsonSchemaPassed = '{0} file(s), each valid against the schema it names'

function Get-JsonSchemaProblem([string]$RepoPath, [string]$File) {
    $path = [IO.Path]::GetFullPath((Join-Path $RepoPath $File))
    $text = Read-GateFileText -Path $path
    try { $document = $text | ConvertFrom-Json -AsHashtable -ErrorAction Stop }
    catch { return $script:jsonNotJson -f $File, $_.Exception.Message }
    $schema = if ($document -is [hashtable]) { [string]$document[$script:jsonSchemaKey] }
    if ([string]::IsNullOrWhiteSpace($schema)) { return $script:jsonNamesNoSchema -f $File }
    if ($schema -match $script:jsonSchemaUrl) { return $script:jsonSchemaIsUrl -f $File, $schema }
    $schemaPath = [IO.Path]::GetFullPath((Join-Path (Split-Path -Parent $path) $schema))
    if (-not (Test-GateFile -Path $schemaPath)) { return $script:jsonSchemaNoFile -f $File, $schema }
    try { $null = Test-Json -Json $text -Schema (Read-GateFileText -Path $schemaPath) -ErrorAction Stop }
    catch { return $script:jsonSchemaInvalid -f $File, $_.Exception.Message }
    return $null
}

function Test-JsonSchemaStep([string]$Name, [string]$RepoPath, [string[]]$Patterns, [string[]]$Files) {
    Use-GateModule $script:gateJsonSchemaModule
    $checked = @($Files | Where-Object { $_ -and (Test-StepInputMatch -file $_ -patterns $Patterns) } | Sort-Object)
    $unmatched = @($Patterns | Where-Object { -not $_.StartsWith($script:gateInputExcludeMark) } | Where-Object { $pattern = $_; -not @($checked | Where-Object { $_ -like $pattern }).Count })
    if ($unmatched.Count) { Stop-GateRun $Name ($script:jsonSchemaNoMatch -f ($unmatched -join ', ')); return }
    $problems = @($checked | ForEach-Object { Get-JsonSchemaProblem -RepoPath $RepoPath -File $_ } | Where-Object { $_ })
    foreach ($problem in $problems) { Publish-GateLine -Text ($script:jsonSchemaProblemLine -f $problem) }
    if ($problems.Count) { Stop-GateRun $Name ($script:jsonSchemaFailed -f $problems.Count, $checked.Count); return }
    Write-Row $Name $script:gatePassVerdict ($script:jsonSchemaPassed -f $checked.Count)
}
