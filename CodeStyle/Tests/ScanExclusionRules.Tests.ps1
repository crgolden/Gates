Set-StrictMode -Version Latest
BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\ScanExclusionRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    function Join-FixturePath([string[]]$Part) {
        $Part -join [IO.Path]::DirectorySeparatorChar
    }
    function Get-First([object[]]$Items) {
        $first, $null = $Items
        $first
    }

    $drive, $null = (Get-UppercaseToken).ToCharArray()
    $script:root = Join-FixturePath @("$($drive):", (Get-LowercaseToken))
    $script:file = Get-LowercaseToken
}

Describe 'Test-ExcludedScanPath' {
    It 'excludes a file under an excluded folder' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, (Get-First $script:excludedFolderNames), $script:file)) | Should -BeTrue
    }
    It 'excludes a file under a virtual environment folder' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, ".$script:virtualEnvironmentPrefix$(Get-LowercaseToken)", $script:file)) | Should -BeTrue
    }
    It 'excludes a file under an excluded path fragment' {
        Test-ExcludedScanPath -Path "$script:root$(Get-First $script:excludedPathFragments)$script:file" | Should -BeTrue
    }
    It 'excludes a file whose name ends in an excluded suffix' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, "$(Get-LowercaseToken)$(Get-First $script:excludedFileSuffixes)")) | Should -BeTrue
    }
    It 'must-keep: a file under a folder that only begins with an excluded name' {
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, "$((Get-First $script:excludedFolderNames))$(Get-LowercaseToken)", $script:file)) | Should -BeFalse
    }
    It 'must-keep: a file under a folder named for a dot folder without its dot' {
        $dotted = Get-First @($script:excludedFolderNames | Where-Object { $_.StartsWith('.') })
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, $dotted.TrimStart('.'), $script:file)) | Should -BeFalse
    }
    It 'control: keeps a file whose name holds an excluded suffix before its end' {
        $name = "$(Get-LowercaseToken)$(Get-First $script:excludedFileSuffixes)$(Get-LowercaseToken)"
        Test-ExcludedScanPath -Path (Join-FixturePath @($script:root, $name)) | Should -BeFalse
    }
}

Describe 'Test-ExcludedFolderPath' {
    It 'control: keeps a file whose name ends in an excluded suffix, since only folders are judged' {
        Test-ExcludedFolderPath -Path (Join-FixturePath @($script:root, "$(Get-LowercaseToken)$(Get-First $script:excludedFileSuffixes)")) | Should -BeFalse
    }
}
