BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\ScanExclusionRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    function Join-FixturePath([string[]]$Part) {
        $Part -join [IO.Path]::DirectorySeparatorChar
    }

    $script:root = Join-FixturePath @("$(Get-UppercaseToken -Length 1):", (Get-LowercaseToken))
    $script:file = Get-LowercaseToken
}

Describe 'Test-ExcludedScanPath' {
    It 'excludes a file under an excluded folder' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, $script:excludedFolderNames[0], $script:file)) | Should -BeTrue
    }
    It 'excludes a file under a virtual environment folder' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, ".$script:virtualEnvironmentPrefix$(Get-LowercaseToken)", $script:file)) | Should -BeTrue
    }
    It 'excludes a file under an excluded path fragment' {
        Test-ExcludedScanPath -Path "$script:root$($script:excludedPathFragments[0])$script:file" | Should -BeTrue
    }
    It 'excludes a file whose name ends in an excluded suffix' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, "$(Get-LowercaseToken)$($script:excludedFileSuffixes[0])")) | Should -BeTrue
    }
    It 'must-keep: a file under a folder that only begins with an excluded name' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, "$($script:excludedFolderNames[0])$(Get-LowercaseToken)", $script:file)) | Should -BeFalse
    }
    It 'must-keep: a file under a folder named for a dot folder without its dot' {
        $dotted = @($script:excludedFolderNames | Where-Object { $_.StartsWith('.') })[0]
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, $dotted.Substring(1), $script:file)) | Should -BeFalse
    }
    It 'control: keeps a file whose name holds an excluded suffix before its end' {
        $name = "$(Get-LowercaseToken)$($script:excludedFileSuffixes[0])$(Get-LowercaseToken)"
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, $name)) | Should -BeFalse
    }
}

Describe 'Test-ExcludedFolderPath' {
    It 'control: keeps a file whose name ends in an excluded suffix, since only folders are judged' {
        Test-ExcludedFolderPath -Path (Join-FixturePath @($script:root, "$(Get-LowercaseToken)$($script:excludedFileSuffixes[0])")) | Should -BeFalse
    }
}
