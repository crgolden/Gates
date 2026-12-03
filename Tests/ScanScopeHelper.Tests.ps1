BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Shared\ScanScopeHelper.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    $script:repo = Get-LowercaseToken
    $script:folder = Get-LowercaseToken
    $script:module = Get-LowercaseToken
    $script:script = Get-LowercaseToken
}

Describe 'Get-ScanArea' {
    It 'must-classify: a Python test under a tests folder is a unit test' {
        Get-ScanArea -RelativePath "$repo\tests\$folder\test_$module.py" | Should -Be 'test-unit'
    }
    It 'must-classify: a Python test_ file beside its module is a unit test' {
        Get-ScanArea -RelativePath "$repo\$folder\test_$module.py" | Should -Be 'test-unit'
    }
    It 'must-classify: a conftest is a unit test' {
        Get-ScanArea -RelativePath "$repo\conftest.py" | Should -Be 'test-unit'
    }
    It 'must-classify: a Pester file is a unit test' {
        Get-ScanArea -RelativePath "$repo\Tests\$script.Tests.ps1" | Should -Be 'test-unit'
    }
    It 'must-classify: a Pester support script in a Tests folder is a unit test' {
        Get-ScanArea -RelativePath "$repo\$folder\Tests\$script.ps1" | Should -Be 'test-unit'
    }
    It 'must-classify: a Python test under integration stays an integration test' {
        Get-ScanArea -RelativePath "$repo\integration\$folder\test_$module.py" | Should -Be 'test-integration'
    }
    It 'control: a Python module outside every test shape is production' {
        Get-ScanArea -RelativePath "$repo\$folder\$module.py" | Should -Be 'prod'
    }
    It 'control: a PowerShell library outside a Tests folder is production' {
        Get-ScanArea -RelativePath "$repo\$folder\$script.ps1" | Should -Be 'prod'
    }
    It 'must-classify: a synthetic-walker engine file is an E2E test' {
        Get-ScanArea -RelativePath "$repo\$folder\synthetic-walker\$module.ts" | Should -Be 'test-e2e'
    }
    It 'control: the operator enrollment script beside the walker engine is production' {
        Get-ScanArea -RelativePath "$repo\$folder\synthetic-walker\enroll-passkey.ts" | Should -Be 'prod'
    }
    It 'must-classify: a file in a .Tests.Load project is an integration test' {
        Get-ScanArea -RelativePath "$repo\$module.Tests.Load\$script.cs" | Should -Be 'test-integration'
    }
    It 'must-classify: a Playwright config is a test config' {
        Get-ScanArea -RelativePath "$repo\playwright.config.ts" | Should -Be 'test-config'
    }
    It 'must-classify: an ESM Vitest config is a test config' {
        Get-ScanArea -RelativePath "$repo\vitest.config.mts" | Should -Be 'test-config'
    }
    It 'must-classify: a spec beside its source written as .mts is a unit test' {
        Get-ScanArea -RelativePath "$repo\src\$module.spec.mts" | Should -Be 'test-unit'
    }
}

Describe 'Test-TestFileName' {
    It 'must-name: a Python test_ file' {
        Test-TestFileName -Name "test_$module.py" -Extension '.py' -Area 'prod' | Should -BeTrue
    }
    It 'must-name: a Python _test file' {
        Test-TestFileName -Name "$($module)_test.py" -Extension '.py' -Area 'prod' | Should -BeTrue
    }
    It 'must-name: a conftest' {
        Test-TestFileName -Name 'conftest.py' -Extension '.py' -Area 'prod' | Should -BeTrue
    }
    It 'control: a Python module beside the tests is not a test' {
        Test-TestFileName -Name "$($module)_helper.py" -Extension '.py' -Area 'test-unit' | Should -BeFalse
    }
    It 'must-name: a Test- harness script' {
        Test-TestFileName -Name "Test-$script.ps1" -Extension '.ps1' -Area 'prod' | Should -BeTrue
    }
    It 'must-name: a Pester suite' {
        Test-TestFileName -Name "$script.Tests.ps1" -Extension '.ps1' -Area 'prod' | Should -BeTrue
    }
    It 'control: a PowerShell library is not a test' {
        Test-TestFileName -Name "$script.ps1" -Extension '.ps1' -Area 'test-unit' | Should -BeFalse
    }
    It 'must-name: a C# file outside production' {
        Test-TestFileName -Name "$script.cs" -Extension '.cs' -Area 'test-unit' | Should -BeTrue
    }
    It 'control: a C# file in production is not a test' {
        Test-TestFileName -Name "$($script)Tests.cs" -Extension '.cs' -Area 'prod' | Should -BeFalse
    }
    It 'must-name: a TypeScript spec' {
        Test-TestFileName -Name "$module.spec.ts" -Extension '.ts' -Area 'prod' | Should -BeTrue
    }
    It 'must-name: a JavaScript test module' {
        Test-TestFileName -Name "$module.test.mjs" -Extension '.mjs' -Area 'prod' | Should -BeTrue
    }
    It 'control: a TypeScript module is not a test' {
        Test-TestFileName -Name "$module.ts" -Extension '.ts' -Area 'test-unit' | Should -BeFalse
    }
}
