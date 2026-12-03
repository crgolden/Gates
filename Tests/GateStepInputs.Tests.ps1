#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    $gates = Split-Path -Parent $PSScriptRoot
    . (Join-Path $gates 'GateOutput.ps1')
    . (Join-Path $gates 'GateSteps.ps1')
    . (Join-Path $gates 'GateGitIO.ps1')
    . (Join-Path $gates 'GateCarry.ps1')
    . (Join-Path $gates 'GateFileIO.ps1')
    . (Join-Path $gates 'GateSettings.ps1')
    . (Join-Path $gates 'GateRun.ps1')
    . (Join-Path $gates 'GateCatalog.ps1')
    Mock Get-GateChildFile { throw 'Get-GateChildFile is an adapter, which a unit test replaces' }
    Mock Get-GateFileHash { throw 'Get-GateFileHash is an adapter, which a unit test replaces' }
    Mock Get-GateRepoFile { throw 'Get-GateRepoFile is an adapter, which a unit test replaces' }
    Mock New-GateDirectory { throw 'New-GateDirectory is an adapter, which a unit test replaces' }
    Mock Read-GateCsv { throw 'Read-GateCsv is an adapter, which a unit test replaces' }
    Mock Remove-GateFile { throw 'Remove-GateFile is an adapter, which a unit test replaces' }
    Mock Write-GateFileLine { throw 'Write-GateFileLine is an adapter, which a unit test replaces' }

    function Get-GateScriptFingerprint([string]$Name, [string]$Text) {
        $script:gateScriptText = $Text
        $manifest = [ordered]@{ 'App/Widget.cs' = 'a'; 'gate.ps1' = $Text }
        Get-StepFingerprint -Name $Name -manifest $manifest -tools @{}
    }
}

Describe 'Test-StepInputMatch' {
    It 'includes a file a pattern matches' {
        Test-StepInputMatch -file 'App/Widget.cs' -patterns @('*') | Should -BeTrue
    }
    It 'leaves out a file an exclusion matches' {
        Test-StepInputMatch -file 'App.Tests.Unit/WidgetTests.cs' -patterns @('*', '!App.Tests.Unit/*') | Should -BeFalse
    }
    It 'leaves it out whatever order the exclusion is declared in' {
        Test-StepInputMatch -file 'App.Tests.Unit/WidgetTests.cs' -patterns @('!App.Tests.Unit/*', '*') | Should -BeFalse
    }
    It 'control: keeps a file no exclusion matches' {
        Test-StepInputMatch -file 'App/Widget.cs' -patterns @('*', '!App.Tests.Unit/*') | Should -BeTrue
    }
    It 'includes nothing from exclusions alone' {
        Test-StepInputMatch -file 'App/Widget.cs' -patterns @('!App.Tests.Unit/*') | Should -BeFalse
    }
}

Describe 'The catalogs'' inputs' {
    It 'must-skip: a markdown edit owes neither catalog, since neither scans markdown' {
        $markdown = "$([guid]::NewGuid().ToString('N'))/$([guid]::NewGuid().ToString('N')).md"
        foreach ($catalog in $script:gateCatalogSteps) {
            Test-StepInputMatch -file $markdown -patterns (Get-StepInputPattern -Name $catalog) | Should -BeFalse
        }
    }
    It 'control: a code edit owes both catalogs' {
        $code = "$([guid]::NewGuid().ToString('N'))/$([guid]::NewGuid().ToString('N')).py"
        foreach ($catalog in $script:gateCatalogSteps) {
            Test-StepInputMatch -file $code -patterns (Get-StepInputPattern -Name $catalog) | Should -BeTrue
        }
    }
    It 'must-agree: a file owes a catalog exactly when that catalog''s own file selection scans it' {
        $names = @('a.cs', 'b.py', 'c.ps1', 'd.razor', 'e.css', 'f.astro', 'g.md', 'h.txt', 'i.json', 'j.yml', 'k.sql')
        foreach ($catalog in $script:gateCatalogSteps) {
            foreach ($name in $names) {
                $file = [IO.FileInfo]::new((Join-Path $TestDrive $name))
                $scanned = Test-CatalogScanFile -File $file -Catalog $catalog
                Test-StepInputMatch -file "src/$name" -patterns (Get-StepInputPattern -Name $catalog) | Should -Be $scanned -Because "$catalog and $name"
            }
        }
    }
    It 'must-owe: a project file owes the code-style catalog, whose rule 2 reads every .csproj' {
        Test-StepInputMatch -file 'App/App.csproj' -patterns (Get-StepInputPattern -Name 'Code-style catalog') | Should -BeTrue
    }
    It 'must-owe: every file a catalog dot-sources or reads is one of its tool files, rule files included' {
        $tools = "C:\w\$([guid]::NewGuid().ToString('N'))"
        $rule = "Rule$([guid]::NewGuid().ToString('N')).ps1"
        $data = "data-$([guid]::NewGuid().ToString('N')).json"
        $catalog = Join-Path $tools 'Catalog\Get-Catalog.ps1'
        $script:toolTexts = @{
            $catalog = ". `"`$PSScriptRoot\Rules\$rule`"`n`$ids = Get-Content -LiteralPath (Join-Path `$PSScriptRoot '$data') -Raw"
            (Join-Path $tools "Catalog\Rules\$rule") = '$x = 1'
            (Join-Path $tools "Catalog\$data") = '{}'
        }
        Mock Read-GateFileText { $script:toolTexts[$Path] }
        Mock Test-GateFile { $script:toolTexts.ContainsKey($Path) }
        $files = Get-ScriptLibraryFile -script $catalog -libraryRoot $tools
        $files | Should -Contain "Catalog/Rules/$rule"
        $files | Should -Contain "Catalog/$data"
    }
}

Describe 'Get-StepFingerprint with an exclusion' {
    BeforeEach {
        $script:gateStepInputs = @{ 'E2E tests' = @('*', '!App.Tests.Unit/*') }
        $script:gateCatalogToolFiles = @{}
        $before = [ordered]@{ 'App/Widget.cs' = 'a'; 'App.Tests.Unit/WidgetTests.cs' = 'b' }
        $script:fingerprint = Get-StepFingerprint -Name 'E2E tests' -manifest $before -tools @{}
    }

    It 'stays the same when only an excluded file changes' {
        $after = [ordered]@{ 'App/Widget.cs' = 'a'; 'App.Tests.Unit/WidgetTests.cs' = 'changed' }
        Get-StepFingerprint -Name 'E2E tests' -manifest $after -tools @{} | Should -Be $script:fingerprint
    }
    It 'control: changes when an included file changes' {
        $after = [ordered]@{ 'App/Widget.cs' = 'changed'; 'App.Tests.Unit/WidgetTests.cs' = 'b' }
        Get-StepFingerprint -Name 'E2E tests' -manifest $after -tools @{} | Should -Not -Be $script:fingerprint
    }
}

Describe 'Get-StepFingerprint of gate.ps1, step by step' {
    BeforeEach {
        $script:gateRepoPath = 'C:\w\App'
        $script:gateStepBlockHashes = @{}
        Mock Test-GateFile { $true }
        Mock Read-GateFileText { $script:gateScriptText }
        $script:gateCatalogToolFiles = @{}
        $script:gateStepInputs = @{ 'Unit tests' = @('*'); 'End Sonar' = @('*') }
        $script:prelude = "`$unit = 'Unit tests'`n"
        $script:unitBlock = "Invoke-GateStep -Name `$unit -Body { dotnet test }`n"
        $script:sonarBlock = "Invoke-GateStep -Name 'End Sonar' -Needs @(`$unit) -Body { dotnet-sonarscanner end }`n"
    }
    AfterEach { $script:gateRepoPath = $null }

    It 'must-resolve: a step named by a variable the script assigns and a step named by a literal are both found' {
        $ast = [Management.Automation.Language.Parser]::ParseInput($prelude + $unitBlock + $sonarBlock, [ref]$null, [ref]$null)
        @(Get-GateStepCall -Ast $ast | ForEach-Object Name) | Should -Be @('Unit tests', 'End Sonar')
    }
    It 'must-swap: gate.ps1''s hash in a step''s fingerprint is that step''s own block hash, not the file''s' {
        $script:gateScriptText = $prelude + $unitBlock + $sonarBlock
        $fileHash = [guid]::NewGuid().ToString('N')
        Get-ManifestEntryHash -Name 'Unit tests' -File 'gate.ps1' -Hash $fileHash | Should -Not -Be $fileHash
    }
    It 'must-carry: an edit inside only Sonar''s block leaves the unit tier''s fingerprint unchanged' {
        $before = Get-GateScriptFingerprint -Name 'Unit tests' -Text ($prelude + $unitBlock + $sonarBlock)
        $after = Get-GateScriptFingerprint -Name 'Unit tests' -Text ($prelude + $unitBlock + $sonarBlock.Replace('@($unit)', '@()'))
        $after | Should -Be $before
    }
    It 'control: the same edit changes Sonar''s own fingerprint' {
        $before = Get-GateScriptFingerprint -Name 'End Sonar' -Text ($prelude + $unitBlock + $sonarBlock)
        $after = Get-GateScriptFingerprint -Name 'End Sonar' -Text ($prelude + $unitBlock + $sonarBlock.Replace('@($unit)', '@()'))
        $after | Should -Not -Be $before
    }
    It 'must-owe: an edit outside every step block changes every step''s fingerprint' {
        $before = Get-GateScriptFingerprint -Name 'Unit tests' -Text ($prelude + $unitBlock + $sonarBlock)
        $after = Get-GateScriptFingerprint -Name 'Unit tests' -Text ($prelude + "`$timeout = 5`n" + $unitBlock + $sonarBlock)
        $after | Should -Not -Be $before
    }
    It 'must-owe: a step whose name cannot be resolved keeps the whole file in its fingerprint' {
        $script:gateStepInputs['Unresolved'] = @('*')
        $odd = "Invoke-GateStep -Name `"step `$(Get-Date)`" -Body { }`n"
        $before = Get-GateScriptFingerprint -Name 'Unresolved' -Text ($prelude + $unitBlock + $odd + $sonarBlock)
        $after = Get-GateScriptFingerprint -Name 'Unresolved' -Text ($prelude + $unitBlock + $odd + $sonarBlock.Replace('@($unit)', '@()'))
        $after | Should -Not -Be $before
    }
}

Describe 'Get-StepFingerprint with a dead pattern' {
    BeforeEach {
        Mock Stop-GateRun { throw "STOP $Detail" }
        $script:gateCatalogToolFiles = @{}
        $script:manifest = [ordered]@{ 'App/Widget.cs' = 'a'; 'App.Tests.Unit/WidgetTests.cs' = 'b' }
    }

    It 'accepts an exclusion that matches a fingerprinted file' {
        $script:gateStepInputs = @{ 'E2E tests' = @('*', '!App.Tests.Unit/*') }
        { Get-StepFingerprint -Name 'E2E tests' -manifest $manifest -tools @{} } | Should -Not -Throw
    }
    It 'stops the gate on an exclusion that matches no file, as on any dead pattern' {
        $script:gateStepInputs = @{ 'E2E tests' = @('*', '!App.Tests.Gone/*') }
        { Get-StepFingerprint -Name 'E2E tests' -manifest $manifest -tools @{} } | Should -Throw '*!App.Tests.Gone/**matches no file*'
    }
    It 'must-block: a declared pattern that matches no file stops the gate' {
        Register-StepInput 'Unit tests' @('App/*', '*Test-*Pester.ps1')
        try { { Get-StepFingerprint -Name 'Unit tests' -manifest $manifest -tools @{} } | Should -Throw "*'Unit tests' input '``*Test-``*Pester.ps1' matches no file*" }
        finally { $script:gateStepInputs = @{} }
    }
    It 'stops the gate on an input pattern that matches no file and names the step' {
        $script:gateStepInputs = @{ 'Unit tests' = @('absent/*') }
        { Get-StepFingerprint -Name 'Unit tests' -manifest $manifest -tools @{} } | Should -Throw "*'Unit tests' input 'absent/``*' matches no file*"
    }
    It 'control: a catalog whose derived scan scope names a language the repo lacks fingerprints without stopping' {
        $script:gateStepInputs = @{}
        { Get-StepFingerprint -Name 'Comment catalog' -manifest $manifest -tools @{} } | Should -Not -Throw
    }
}
