#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeDiscovery {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'XmlDocHelper.ps1')
}

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'XmlDocHelper.ps1')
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
}

Describe 'Test-XmlDocExcluded' {
    It 'must-skip: a file under the excluded folder <_>' -ForEach @($XmlDocExcludedDirectories) {
        Test-XmlDocExcluded -FullName (Join-FixturePath @($script:root, (Get-LowercaseToken), $_, (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeTrue
    }
    It 'control: a source file, even one whose name holds an excluded folder name, is edited' {
        $name = "$(Get-LowercaseToken)$(Get-First $XmlDocExcludedDirectories)"
        Test-XmlDocExcluded -FullName (Join-FixturePath @($script:root, (Get-LowercaseToken), $name)) | Should -BeFalse
    }
}

Describe 'ConvertTo-XmlDocStrippedLine' {
    It 'drops indented and blank doc lines and keeps code and other comments in order' {
        $code = "$(Get-LowercaseToken) = $(Get-GeneratedNumber);"
        $comment = "// $(Get-LowercaseToken)"
        $block = "/* $(Get-LowercaseToken) */"
        $lines = @("    $script:xmlDocLineMarker <$(Get-LowercaseToken)>", $script:xmlDocLineMarker, $comment, $code, "  $script:xmlDocLineMarker $(Get-LowercaseToken)", $block)
        ConvertTo-XmlDocStrippedLine -Lines $lines | Should -Be @($comment, $code, $block)
    }
    It 'control: a file with no doc lines comes back whole' {
        $lines = @("$(Get-LowercaseToken) $(Get-LowercaseToken);", "// $(Get-LowercaseToken)")
        ConvertTo-XmlDocStrippedLine -Lines $lines | Should -Be $lines
    }
}
