#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateOutput.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateSteps.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateFileWriteIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateJsonSchema.ps1')
    function Write-Row([string]$name, [string]$verdict, [string]$detail) { }
    function Stop-GateRun {
        [CmdletBinding(SupportsShouldProcess)]
        param([string]$name, [string]$detail)
        if ($PSCmdlet.ShouldProcess($name)) { $script:GateStubBoundParameters = $PSBoundParameters }
    }
    function Use-GateModule([string]$module) { }
    function Get-SchemaRepo([hashtable]$Files) {
        $repo = Join-Path $TestDrive (Get-LowercaseToken)
        $script:repoFiles = @{}
        foreach ($file in $Files.Keys) { $script:repoFiles[[IO.Path]::GetFullPath((Join-Path $repo $file))] = $Files[$file] }
        $repo
    }
}

Describe 'Test-JsonSchemaStep' {
    BeforeAll {
        Mock Use-GateModule { $script:modules.Add($module) }
        Mock Write-Row { $script:rows.Add("$name $verdict $detail") }
        Mock Publish-GateLine { $script:published.Add($Text) }
        Mock Stop-GateRun { $script:stopped.Add("$name $detail") }
        Mock Test-GateFile { $script:repoFiles.ContainsKey($Path) }
        Mock Read-GateFileText { $script:repoFiles[$Path] }
    }
    BeforeEach {
        $script:modules = [Collections.Generic.List[string]]::new()
        $script:rows = [Collections.Generic.List[string]]::new()
        $script:published = [Collections.Generic.List[string]]::new()
        $script:stopped = [Collections.Generic.List[string]]::new()
        $script:step, $script:key, $script:value = (Get-LowercaseToken), (Get-LowercaseToken), (Get-LowercaseToken)
        $script:dataFolder, $script:schemaFolder = (Get-LowercaseToken), (Get-LowercaseToken)
        $script:schemaFile = "$($script:schemaFolder)/$(Get-LowercaseToken)"
        $script:dataFile = "$($script:dataFolder)/$(Get-LowercaseToken)"
        $script:pattern = "$($script:dataFolder)/*"
        $script:schemaReference = "../$($script:schemaFile)"
        $script:schema = @{ properties = @{ $script:jsonSchemaKey = @{}; $script:key = @{} }; additionalProperties = $false } | ConvertTo-Json
        $script:valid = @{ $script:jsonSchemaKey = $script:schemaReference; $script:key = $script:value } | ConvertTo-Json
        $script:repoFiles = @{}
    }

    It 'control: a file valid against the schema it names passes under the step''s own name' {
        $checked = @($script:dataFile)
        $repo = Get-SchemaRepo -Files @{ $script:schemaFile = $script:schema; $script:dataFile = $script:valid }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern) -Files ($checked + $script:schemaFile)
        $script:rows | Should -Be "$($script:step) $($script:gatePassVerdict) $($script:jsonSchemaPassed -f $checked.Count)"
        $script:stopped | Should -BeNullOrEmpty
    }
    It 'must-fail: a key the schema does not allow fails the step, naming the file and the key' {
        $extra = Get-LowercaseToken
        $failing = @($script:dataFile)
        $data = @{ $script:jsonSchemaKey = $script:schemaReference; $script:key = $script:value; $extra = (Get-LowercaseToken) } | ConvertTo-Json
        $repo = Get-SchemaRepo -Files @{ $script:schemaFile = $script:schema; $script:dataFile = $data }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern) -Files $failing
        $problem, $more = $script:published
        $more | Should -BeNullOrEmpty
        $problem | Should -BeLike ($script:jsonSchemaProblemLine -f ($script:jsonSchemaInvalid -f $script:dataFile, "*$extra*"))
        $script:stopped | Should -Be "$($script:step) $($script:jsonSchemaFailed -f $failing.Count, $failing.Count)"
    }
    It 'must-fail: a file that names no schema fails the step' {
        $failing = @($script:dataFile)
        $repo = Get-SchemaRepo -Files @{ $script:dataFile = (@{ $script:key = $script:value } | ConvertTo-Json) }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern) -Files $failing
        $script:published | Should -Be ($script:jsonSchemaProblemLine -f ($script:jsonNamesNoSchema -f $script:dataFile))
        $script:stopped | Should -Be "$($script:step) $($script:jsonSchemaFailed -f $failing.Count, $failing.Count)"
    }
    It 'must-fail: a schema named by URL fails the step, since a checked file names a schema file of the repo' {
        $url = [UriBuilder]::new([Uri]::UriSchemeHttps, (Get-LowercaseToken)).Uri.AbsoluteUri
        $repo = Get-SchemaRepo -Files @{ $script:dataFile = (@{ $script:jsonSchemaKey = $url; $script:key = $script:value } | ConvertTo-Json) }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern) -Files @($script:dataFile)
        $script:published | Should -Be ($script:jsonSchemaProblemLine -f ($script:jsonSchemaIsUrl -f $script:dataFile, $url))
    }
    It 'must-fail: a schema reference that names no file fails the step' {
        $repo = Get-SchemaRepo -Files @{ $script:dataFile = $script:valid }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern) -Files @($script:dataFile)
        $script:published | Should -Be ($script:jsonSchemaProblemLine -f ($script:jsonSchemaNoFile -f $script:dataFile, $script:schemaReference))
    }
    It 'must-fail: a file that is not JSON fails the step' {
        $repo = Get-SchemaRepo -Files @{ $script:dataFile = Get-LowercaseToken }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern) -Files @($script:dataFile)
        $problem, $more = $script:published
        $more | Should -BeNullOrEmpty
        $problem | Should -BeLike ($script:jsonSchemaProblemLine -f ($script:jsonNotJson -f $script:dataFile, '*'))
    }
    It 'must-fail: patterns that match no file fail the step, so a check of nothing never passes' {
        Test-JsonSchemaStep -Name $script:step -RepoPath $TestDrive -Patterns @($script:pattern) -Files @($script:schemaFile)
        $script:stopped | Should -Be "$($script:step) $($script:jsonSchemaNoMatch -f $script:pattern)"
        $script:rows | Should -BeNullOrEmpty
    }
    It 'must-fail: one pattern that matches no file fails the step, naming it, though another pattern matched' {
        $missing = "$(Get-LowercaseToken)/$(Get-LowercaseToken)"
        $repo = Get-SchemaRepo -Files @{ $script:schemaFile = $script:schema; $script:dataFile = $script:valid }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern, $missing) -Files @($script:dataFile, $script:schemaFile)
        $script:stopped | Should -Be "$($script:step) $($script:jsonSchemaNoMatch -f $missing)"
        $script:rows | Should -BeNullOrEmpty
    }
    It 'control: a pattern opening ! leaves its files out of the check' {
        $broken = "$($script:dataFolder)/$(Get-LowercaseToken)"
        $checked = @($script:dataFile)
        $repo = Get-SchemaRepo -Files @{ $script:schemaFile = $script:schema; $script:dataFile = $script:valid; $broken = Get-LowercaseToken }
        Test-JsonSchemaStep -Name $script:step -RepoPath $repo -Patterns @($script:pattern, "!$broken") -Files (@($broken) + $checked)
        $script:rows | Should -Be "$($script:step) $($script:gatePassVerdict) $($script:jsonSchemaPassed -f $checked.Count)"
        $script:stopped | Should -BeNullOrEmpty
    }
    It 'records the module that defines it, so an edit to that file reruns the step' {
        Test-JsonSchemaStep -Name $script:step -RepoPath $TestDrive -Patterns @($script:pattern) -Files @()
        $script:modules | Should -Be (Split-Path -Leaf ${function:Test-JsonSchemaStep}.File)
    }
}
