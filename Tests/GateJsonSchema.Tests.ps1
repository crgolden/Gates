#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateJsonSchema.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name, 'Stop')) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    function Get-SchemaRepo {
        [OutputType([string])]
        param([hashtable]$Files)
        $repo = Join-Path $TestDrive "repo-$(New-Guid)"
        $script:repoFiles = @{}
        foreach ($file in $Files.Keys) { $script:repoFiles[[IO.Path]::GetFullPath((Join-Path $repo $file))] = $Files[$file] }
        $repo
    }
    $script:schema = '{"$schema":"https://json-schema.org/draft/2020-12/schema","type":"object","properties":{"$schema":{"type":"string"},"name":{"type":"string"}},"required":["name"],"unevaluatedProperties":false}'
}

Describe 'Test-JsonSchemaStep' {
    BeforeEach {
        Mock Use-GateModule { }
        Mock Write-Row { }
        Mock Publish-GateLine { }
        Mock Stop-GateRun { }
        $script:step = "Step $(New-Guid)"
        $script:value = "value-$(New-Guid)"
        $script:repoFiles = @{}
        Mock Test-GateFile { $script:repoFiles.ContainsKey($Path) }
        Mock Read-GateFileText { $script:repoFiles[$Path] }
    }

    It 'control: a file valid against the schema it names passes under the step''s own name' {
        $repo = Get-SchemaRepo -Files @{ 'schemas/item.schema.json' = $script:schema; 'data/item.json' = "{`"`$schema`":`"../schemas/item.schema.json`",`"name`":`"$($script:value)`"}" }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @('data/*.json') -Files @('data/item.json', 'schemas/item.schema.json')
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $verdict -eq 'PASS' -and $detail -like '1 file(s)*' }
        Should -Invoke Stop-GateRun -Times 0 -Exactly
    }
    It 'must-fail: a key the schema does not allow fails the step, naming the file' {
        $repo = Get-SchemaRepo -Files @{ 'schemas/item.schema.json' = $script:schema; 'data/item.json' = "{`"`$schema`":`"../schemas/item.schema.json`",`"name`":`"$($script:value)`",`"extra`":1}" }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @('data/*.json') -Files @('data/item.json')
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -like '*data/item.json:*extra*' }
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $detail -like '1 of 1 file(s) fail*' }
    }
    It 'must-fail: a file that names no schema fails the step' {
        $repo = Get-SchemaRepo -Files @{ 'data/item.json' = "{`"name`":`"$($script:value)`"}" }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @('data/*.json') -Files @('data/item.json')
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -like '*data/item.json: names no $schema*' }
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:step }
    }
    It 'must-fail: a schema named by URL fails the step, since a checked file names a schema file of the repo' {
        $repo = Get-SchemaRepo -Files @{ 'data/item.json' = "{`"`$schema`":`"https://example.invalid/$($script:value).json`",`"name`":`"x`"}" }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @('data/*.json') -Files @('data/item.json')
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -like '*is a URL*' }
    }
    It 'must-fail: a file that is not JSON fails the step' {
        $repo = Get-SchemaRepo -Files @{ 'data/item.json' = "not json $($script:value)" }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @('data/*.json') -Files @('data/item.json')
        Should -Invoke Publish-GateLine -Times 1 -Exactly -ParameterFilter { $Text -like '*data/item.json: not JSON*' }
    }
    It 'must-fail: patterns that match no file fail the step, so a check of nothing never passes' {
        Test-JsonSchemaStep -Name $script:step -RepoPath $TestDrive -Patterns @("missing-$($script:value)/*.json") -Files @('data/item.json')
        Should -Invoke Stop-GateRun -Times 1 -Exactly -ParameterFilter { $name -eq $script:step -and $detail -like 'no file matches*' }
        Should -Invoke Write-Row -Times 0 -Exactly
    }
    It 'control: a pattern opening ! leaves its files out of the check' {
        $repo = Get-SchemaRepo -Files @{ 'schemas/item.schema.json' = $script:schema; 'data/item.json' = "{`"`$schema`":`"../schemas/item.schema.json`",`"name`":`"$($script:value)`"}"; 'data/broken.json' = 'not json' }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @('data/*.json', '!data/broken.json') -Files @('data/broken.json', 'data/item.json')
        Should -Invoke Write-Row -Times 1 -Exactly -ParameterFilter { $verdict -eq 'PASS' }
        Should -Invoke Stop-GateRun -Times 0 -Exactly
    }
    It 'records its own module, so an edit to GateJsonSchema.ps1 reruns the step' {
        Test-JsonSchemaStep -Name $script:step -RepoPath $TestDrive -Patterns @('none/*.json') -Files @()
        Should -Invoke Use-GateModule -Times 1 -Exactly -ParameterFilter { $module -eq 'GateJsonSchema.ps1' }
    }
}
