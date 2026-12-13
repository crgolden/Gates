Set-StrictMode -Version Latest
BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\ScanScopeHelper.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    $script:repo = Get-LowercaseToken
    $script:folder = Get-LowercaseToken
    $script:module = Get-LowercaseToken
    $script:script = Get-LowercaseToken
    $script:pythonTest = "$script:pythonTestPrefix$script:module$script:pythonModuleExtension"
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }
    function Get-TypeScriptExtension { Get-First $script:typeScriptExtensions }
}

Describe 'ConvertTo-ScanFile' {
    It 'must-name: the full path, file name, extension and folder a listed file carries' {
        $parent = Join-Path $TestDrive $script:folder
        $name = "$script:script$script:powerShellScriptExtension"
        $path = Join-Path $parent $name
        $file = ConvertTo-ScanFile -Path $path
        @($file.FullName, $file.Name, $file.Extension, $file.DirectoryName) | Should -Be @($path, $name, $script:powerShellScriptExtension, $parent)
    }
}

Describe 'Get-ScanArea' {
    It 'must-classify: a Python test under a tests folder is a unit test (<_>)' -ForEach @($script:pythonTestFolders) {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, ($_), $folder, $script:pythonTest)) | Should -Be $script:scanUnitArea
    }
    It 'must-classify: a Python test_ file beside its module is a unit test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $folder, $script:pythonTest)) | Should -Be $script:scanUnitArea
    }
    It 'must-classify: a conftest is a unit test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, "$script:pythonFixtureModule$script:pythonModuleExtension")) | Should -Be $script:scanUnitArea
    }
    It 'must-classify: a Pester file is a unit test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $script:pesterTestFolder, "$script$script:pesterSuiteMark$script:powerShellScriptExtension")) | Should -Be $script:scanUnitArea
    }
    It 'must-classify: a Pester support script in a Tests folder is a unit test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $folder, $script:pesterTestFolder, "$script$script:powerShellScriptExtension")) | Should -Be $script:scanUnitArea
    }
    It 'must-classify: a Python test under integration stays an integration test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $script:integrationFolder, $folder, $script:pythonTest)) | Should -Be $script:scanIntegrationArea
    }
    It 'control: a Python module outside every test shape is production' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $folder, "$module$script:pythonModuleExtension")) | Should -Be $script:scanProductionArea
    }
    It 'control: a PowerShell library outside a Tests folder is production' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $folder, "$script$script:powerShellScriptExtension")) | Should -Be $script:scanProductionArea
    }
    It 'must-classify: a synthetic-walker engine file is an E2E test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $folder, $script:walkerFolder, "$module$(Get-TypeScriptExtension)")) | Should -Be $script:scanE2EArea
    }
    It 'control: the operator enrollment script beside the walker engine is production' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $folder, $script:walkerFolder, $script:walkerEnrollmentFile)) | Should -Be $script:scanProductionArea
    }
    It 'must-classify: a file in a .Tests.Load project is an integration test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, "$module$script:loadTestProjectMark", "$script$script:csharpSourceExtension")) | Should -Be $script:scanIntegrationArea
    }
    It 'must-classify: a file in a .Tests.Unit project is a unit test' {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, "$module$script:unitTestProjectMark", "$script$script:csharpSourceExtension")) | Should -Be $script:scanUnitArea
    }
    It 'must-classify: a test runner''s config is a test config (<_>)' -ForEach @($script:testRunnerConfigs) {
        $config = "$($_)$script:testRunnerConfigMark$(Get-TypeScriptExtension)"
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $config)) | Should -Be $script:scanConfigArea
    }
    It 'must-classify: a spec beside its source is a unit test (<_>)' -ForEach @($script:specMarks) {
        Get-ScanArea -RelativePath ([IO.Path]::Combine($repo, $folder, "$module$($_)$(Get-TypeScriptExtension)")) | Should -Be $script:scanUnitArea
    }
}

Describe 'Test-TestFileName' {
    It 'must-name: a Python test_ file' {
        Test-TestFileName -Name $script:pythonTest -Extension $script:pythonModuleExtension -Area $script:scanProductionArea | Should -BeTrue
    }
    It 'must-name: a Python _test file' {
        Test-TestFileName -Name "$module$script:pythonTestSuffix$script:pythonModuleExtension" -Extension $script:pythonModuleExtension -Area $script:scanProductionArea | Should -BeTrue
    }
    It 'must-name: a conftest' {
        Test-TestFileName -Name "$script:pythonFixtureModule$script:pythonModuleExtension" -Extension $script:pythonModuleExtension -Area $script:scanProductionArea | Should -BeTrue
    }
    It 'control: a Python module beside the tests is not a test' {
        Test-TestFileName -Name "$module$script:pythonModuleExtension" -Extension $script:pythonModuleExtension -Area $script:scanUnitArea | Should -BeFalse
    }
    It 'must-name: a Test- harness script' {
        Test-TestFileName -Name "$script:harnessScriptPrefix$script$script:powerShellScriptExtension" -Extension $script:powerShellScriptExtension -Area $script:scanProductionArea | Should -BeTrue
    }
    It 'must-name: a Pester suite' {
        Test-TestFileName -Name "$script$script:pesterSuiteMark$script:powerShellScriptExtension" -Extension $script:powerShellScriptExtension -Area $script:scanProductionArea | Should -BeTrue
    }
    It 'control: a PowerShell library is not a test' {
        Test-TestFileName -Name "$script$script:powerShellScriptExtension" -Extension $script:powerShellScriptExtension -Area $script:scanUnitArea | Should -BeFalse
    }
    It 'must-name: a C# file outside production' {
        Test-TestFileName -Name "$script$script:csharpSourceExtension" -Extension $script:csharpSourceExtension -Area $script:scanUnitArea | Should -BeTrue
    }
    It 'control: a C# file in production is not a test' {
        Test-TestFileName -Name "$script$script:csharpSourceExtension" -Extension $script:csharpSourceExtension -Area $script:scanProductionArea | Should -BeFalse
    }
    It 'must-name: a TypeScript spec (<_>)' -ForEach @($script:specMarks) {
        $extension = Get-TypeScriptExtension
        Test-TestFileName -Name "$module$($_)$extension" -Extension $extension -Area $script:scanProductionArea | Should -BeTrue
    }
    It 'control: a TypeScript module is not a test' {
        $extension = Get-TypeScriptExtension
        Test-TestFileName -Name "$module$extension" -Extension $extension -Area $script:scanUnitArea | Should -BeFalse
    }
}
