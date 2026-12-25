#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    $gates = Split-Path -Parent $PSScriptRoot
    . (Join-Path $gates 'GateOutput.ps1')
    . (Join-Path $gates 'GateConsoleIO.ps1')
    Mock Publish-GateLine { }
    Mock Publish-GateRow { }
    . (Join-Path $gates 'GateSteps.ps1')
    . (Join-Path $gates 'GateGitIO.ps1')
    . (Join-Path $gates 'GateCarry.ps1')
    . (Join-Path $gates 'GateFileIO.ps1')
    . (Join-Path $gates 'GateFileWriteIO.ps1')
    . (Join-Path $gates 'GateSettings.ps1')
    . (Join-Path $gates 'GateRun.ps1')
    . (Join-Path $gates 'GateCatalog.ps1')
    . (Join-Path $gates 'Testing\Generated.ps1')
    Mock Get-GateChildFile { throw [InvalidOperationException]::new() }
    Mock Get-GateFileHash { throw [InvalidOperationException]::new() }
    Mock Get-GateRepoFile { throw [InvalidOperationException]::new() }
    Mock New-GateDirectory { throw [InvalidOperationException]::new() }
    Mock Read-GateCsv { throw [InvalidOperationException]::new() }
    Mock Remove-GateFile { throw [InvalidOperationException]::new() }
    Mock Write-GateFileLine { throw [InvalidOperationException]::new() }

    function Get-Word { Get-LowercaseToken }
    function Get-Name { Get-UppercaseToken }
    function Get-SourceFile([string]$Folder = (Get-Name)) { "$Folder/$(Get-Word)$($script:csharpSourceExtension)" }
    function Get-FolderPattern([string]$Folder) { "$Folder/$($script:gateEveryInput)" }
    function Get-Exclusion([string]$Folder) { "$($script:gateInputExcludeMark)$(Get-FolderPattern -Folder $Folder)" }
    function Get-DeadInputMessage([string]$Step, [string[]]$Patterns) {
        [Management.Automation.WildcardPattern]::Escape(($script:gateDeadInputFormat -f $Step, ($Patterns -join $script:gateDeadInputJoin)))
    }
    function Get-CatalogScanMismatch([string[]]$Extensions, [string]$Folder) {
        foreach ($catalog in $script:gateCatalogSteps) {
            foreach ($extension in @($Extensions | Sort-Object -Unique)) {
                $name = "$(Get-Word)$extension"
                $scanned = Test-CatalogScanFile -Path (Join-Path $TestDrive $name) -Catalog $catalog
                $owed = Test-StepInputMatch -file "$Folder/$name" -patterns (Get-StepInputPattern -Name $catalog)
                if ($owed -ne $scanned) { "$catalog $name" }
            }
        }
    }
    function Get-GateScriptFingerprint([string]$Name, [string]$Text) {
        $script:gateScriptText = $Text
        $manifest = [ordered]@{ $script:scriptSource = $script:scriptSourceHash; $script:gateScriptName = $Text }
        Get-StepFingerprint -Name $Name -manifest $manifest -tools @{}
    }
}

Describe 'Test-StepInputMatch' {
    BeforeAll {
        $script:testFolder = Get-Name
        $script:source = Get-SourceFile
        $script:test = Get-SourceFile -Folder $script:testFolder
    }
    It 'includes a file a pattern matches' {
        Test-StepInputMatch -file $script:source -patterns @($script:gateEveryInput) | Should -BeTrue
    }
    It 'leaves out a file an exclusion matches' {
        Test-StepInputMatch -file $script:test -patterns @($script:gateEveryInput, (Get-Exclusion -Folder $script:testFolder)) | Should -BeFalse
    }
    It 'leaves it out whatever order the exclusion is declared in' {
        Test-StepInputMatch -file $script:test -patterns @((Get-Exclusion -Folder $script:testFolder), $script:gateEveryInput) | Should -BeFalse
    }
    It 'control: keeps a file no exclusion matches' {
        Test-StepInputMatch -file $script:source -patterns @($script:gateEveryInput, (Get-Exclusion -Folder $script:testFolder)) | Should -BeTrue
    }
    It 'includes nothing from exclusions alone' {
        Test-StepInputMatch -file $script:source -patterns @(Get-Exclusion -Folder $script:testFolder) | Should -BeFalse
    }
}

Describe 'The catalogs'' inputs' {
    It 'must-skip: an extension neither catalog scans owes neither catalog' {
        $file = "$(Get-Name)/$(Get-Word).$(Get-Word)"
        @($script:gateCatalogSteps | Where-Object { Test-StepInputMatch -file $file -patterns (Get-StepInputPattern -Name $_) }) | Should -BeNullOrEmpty
    }
    It 'control: a code edit owes both catalogs' {
        $code = "$(Get-Name)/$(Get-Word)$($script:pythonModuleExtension)"
        @($script:gateCatalogSteps | Where-Object { -not (Test-StepInputMatch -file $code -patterns (Get-StepInputPattern -Name $_)) }) | Should -BeNullOrEmpty
    }
    It 'must-agree: a file owes a catalog exactly when that catalog''s own file selection scans it' {
        $extensions = @($script:gateCatalogSteps | ForEach-Object { Get-CatalogScanExtension -Catalog $_ }) + ".$(Get-Word)"
        Get-CatalogScanMismatch -Extensions $extensions -Folder (Get-Name) | Should -BeNullOrEmpty
    }
    It 'must-owe: a project file owes the code-style catalog, whose rule 2 reads every .csproj' {
        $project = "$(Get-Name)/$(Get-Name)$((Get-ProjectFileFilter).TrimStart($script:gateEveryInput))"
        Test-StepInputMatch -file $project -patterns (Get-StepInputPattern -Name $script:gateCodeStyleCatalogStep) | Should -BeTrue
    }
    It 'must-owe: the repo''s code-style settings owe the code-style catalog, which reads them' {
        Test-StepInputMatch -file $script:codeStyleSettingsFile -patterns (Get-StepInputPattern -Name $script:gateCodeStyleCatalogStep) | Should -BeTrue
    }
    It 'control: the code-style settings owe the comment catalog nothing' {
        Test-StepInputMatch -file $script:codeStyleSettingsFile -patterns (Get-StepInputPattern -Name $script:gateCommentCatalogStep) | Should -BeFalse
    }
    It 'must-owe: every file a catalog dot-sources or reads is one of its tool files, rule files included' {
        $tools = Join-Path $TestDrive (Get-Word)
        $catalogFolder = Get-Name
        $ruleFolder = Get-Name
        $rule = "$(Get-Name)$($script:powerShellScriptExtension)"
        $data = "$(Get-Word).$(Get-Word)"
        $catalog = Join-Path (Join-Path $tools $catalogFolder) "$(Get-Name)$($script:powerShellScriptExtension)"
        $script:toolTexts = @{
            $catalog = @"
. "$($script:scriptRootVariable)\$ruleFolder\$rule"
`$$(Get-Word) = Get-Content -LiteralPath ($($script:joinPathCommand) $($script:scriptRootVariable) '$data') -Raw
"@
            (Join-Path (Join-Path (Join-Path $tools $catalogFolder) $ruleFolder) $rule) = "`$$(Get-Word) = $(Get-GeneratedNumber)"
            (Join-Path (Join-Path $tools $catalogFolder) $data) = Get-Word
        }
        Mock Read-GateFileText { $script:toolTexts[$Path] }
        Mock Test-GateFile { $script:toolTexts.ContainsKey($Path) }
        $files = Get-ScriptLibraryFile -script $catalog -libraryRoot $tools
        $files | Should -Contain "$catalogFolder/$ruleFolder/$rule"
        $files | Should -Contain "$catalogFolder/$data"
    }
}

Describe 'Get-StepFingerprint with an exclusion' {
    BeforeEach {
        $script:step = Get-Name
        $script:testFolder = Get-Name
        $script:sourceFile = Get-SourceFile
        $script:testFile = Get-SourceFile -Folder $script:testFolder
        $script:sourceHash = Get-Word
        $script:testHash = Get-Word
        $script:gateStepInputs = @{ $script:step = @($script:gateEveryInput, (Get-Exclusion -Folder $script:testFolder)) }
        $script:gateCatalogToolFiles = @{}
        $before = [ordered]@{ $script:sourceFile = $script:sourceHash; $script:testFile = $script:testHash }
        $script:fingerprint = Get-StepFingerprint -Name $script:step -manifest $before -tools @{}
    }

    It 'stays the same when only an excluded file changes' {
        $after = [ordered]@{ $script:sourceFile = $script:sourceHash; $script:testFile = (Get-Word) }
        Get-StepFingerprint -Name $script:step -manifest $after -tools @{} | Should -Be $script:fingerprint
    }
    It 'control: changes when an included file changes' {
        $after = [ordered]@{ $script:sourceFile = (Get-Word); $script:testFile = $script:testHash }
        Get-StepFingerprint -Name $script:step -manifest $after -tools @{} | Should -Not -Be $script:fingerprint
    }
}

Describe 'Get-StepFingerprint of gate.ps1, step by step' {
    BeforeAll {
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { $script:gateScriptText }
    }
    BeforeEach {
        $script:gateRepoPath = Join-Path $TestDrive (Get-Name)
        $script:scriptSource = Get-SourceFile
        $script:scriptSourceHash = Get-Word
        $script:gateStepBlockHashes = @{}
        $script:gateCatalogToolFiles = @{}
        $script:unitStep = Get-Name
        $script:sonarStep = Get-Name
        $script:gateStepInputs = @{ $script:unitStep = @($script:gateEveryInput); $script:sonarStep = @($script:gateEveryInput) }
        $variable = Get-Word
        $needs = Get-Name
        $script:prelude = @"
`$$variable = '$($script:unitStep)'

"@
        $script:unitBlock = @"
$($script:gateStepCommand) -$($script:gateStepNameParameter) `$$variable -Body { $(Get-Word) $(Get-Word) }

"@
        $script:sonarBlock = @"
$($script:gateStepCommand) -$($script:gateStepNameParameter) '$($script:sonarStep)' -$needs @(`$$variable) -Body { $(Get-Word) $(Get-Word) }

"@
        $script:sonarEdited = $script:sonarBlock.Replace("@(`$$variable)", '@()')
    }
    AfterEach { $script:gateRepoPath = $null }

    It 'must-resolve: a step named by a variable the script assigns and a step named by a literal are both found' {
        $ast = [Management.Automation.Language.Parser]::ParseInput($script:prelude + $script:unitBlock + $script:sonarBlock, [ref]$null, [ref]$null)
        @(Get-GateStepCall -Ast $ast | ForEach-Object Name) | Should -Be @($script:unitStep, $script:sonarStep)
    }
    It 'must-swap: gate.ps1''s hash in a step''s fingerprint is that step''s own block hash, not the file''s' {
        $script:gateScriptText = $script:prelude + $script:unitBlock + $script:sonarBlock
        $fileHash = Get-Word
        Get-ManifestEntryHash -Name $script:unitStep -File $script:gateScriptName -Hash $fileHash | Should -Not -Be $fileHash
    }
    It 'must-carry: an edit inside only Sonar''s block leaves the unit tier''s fingerprint unchanged' {
        $before = Get-GateScriptFingerprint -Name $script:unitStep -Text ($script:prelude + $script:unitBlock + $script:sonarBlock)
        $after = Get-GateScriptFingerprint -Name $script:unitStep -Text ($script:prelude + $script:unitBlock + $script:sonarEdited)
        $after | Should -Be $before
    }
    It 'control: the same edit changes Sonar''s own fingerprint' {
        $before = Get-GateScriptFingerprint -Name $script:sonarStep -Text ($script:prelude + $script:unitBlock + $script:sonarBlock)
        $after = Get-GateScriptFingerprint -Name $script:sonarStep -Text ($script:prelude + $script:unitBlock + $script:sonarEdited)
        $after | Should -Not -Be $before
    }
    It 'must-owe: an edit outside every step block changes every step''s fingerprint' {
        $before = Get-GateScriptFingerprint -Name $script:unitStep -Text ($script:prelude + $script:unitBlock + $script:sonarBlock)
        $after = Get-GateScriptFingerprint -Name $script:unitStep -Text ($script:prelude + "`$$(Get-Word) = $(Get-GeneratedNumber)" + [Environment]::NewLine + $script:unitBlock + $script:sonarBlock)
        $after | Should -Not -Be $before
    }
    It 'must-owe: a step whose name cannot be resolved keeps the whole file in its fingerprint' {
        $unresolved = Get-Name
        $script:gateStepInputs[$unresolved] = @($script:gateEveryInput)
        $odd = @"
$($script:gateStepCommand) -$($script:gateStepNameParameter) "$unresolved `$($(Get-Name))" -Body { }

"@
        $before = Get-GateScriptFingerprint -Name $unresolved -Text ($script:prelude + $script:unitBlock + $odd + $script:sonarBlock)
        $after = Get-GateScriptFingerprint -Name $unresolved -Text ($script:prelude + $script:unitBlock + $odd + $script:sonarEdited)
        $after | Should -Not -Be $before
    }
}

Describe 'Get-StepFingerprint with a dead pattern' {
    BeforeAll {
        Mock Stop-GateRun { throw $Detail }
    }
    BeforeEach {
        $script:gateCatalogToolFiles = @{}
        $script:step = Get-Name
        $script:sourceFolder = Get-Name
        $script:testFolder = Get-Name
        $script:manifest = [ordered]@{ (Get-SourceFile -Folder $script:sourceFolder) = (Get-Word); (Get-SourceFile -Folder $script:testFolder) = (Get-Word) }
    }
    AfterEach { $script:gateStepInputs = @{} }

    It 'accepts an exclusion that matches a fingerprinted file' {
        $script:gateStepInputs = @{ $script:step = @($script:gateEveryInput, (Get-Exclusion -Folder $script:testFolder)) }
        { Get-StepFingerprint -Name $script:step -manifest $script:manifest -tools @{} } | Should -Not -Throw
    }
    It 'stops the gate on an exclusion that matches no file, as on any dead pattern' {
        $dead = Get-Exclusion -Folder (Get-Name)
        $script:gateStepInputs = @{ $script:step = @($script:gateEveryInput, $dead) }
        { Get-StepFingerprint -Name $script:step -manifest $script:manifest -tools @{} } | Should -Throw (Get-DeadInputMessage -Step $script:step -Patterns $dead)
    }
    It 'must-block: a declared pattern that matches no file beside one that matches stops the gate' {
        $dead = Get-FolderPattern -Folder (Get-Name)
        Register-StepInput $script:step @((Get-FolderPattern -Folder $script:sourceFolder), $dead)
        { Get-StepFingerprint -Name $script:step -manifest $script:manifest -tools @{} } | Should -Throw (Get-DeadInputMessage -Step $script:step -Patterns $dead)
    }
    It 'stops the gate on an input pattern that matches no file and names the step' {
        $dead = Get-FolderPattern -Folder (Get-Name)
        $script:gateStepInputs = @{ $script:step = @($dead) }
        { Get-StepFingerprint -Name $script:step -manifest $script:manifest -tools @{} } | Should -Throw (Get-DeadInputMessage -Step $script:step -Patterns $dead)
    }
    It 'control: a catalog whose derived scan scope names a language the repo lacks fingerprints without stopping' {
        $script:gateStepInputs = @{}
        { Get-StepFingerprint -Name $script:gateCommentCatalogStep -manifest $script:manifest -tools @{} } | Should -Not -Throw
    }
}
