#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'XmlDocHelper.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')

    function Join-FixturePath([string[]]$Part) {
        $Part -join [IO.Path]::DirectorySeparatorChar
    }

    $script:root = Join-FixturePath @("$(Get-UppercaseToken -Length 1):", (Get-LowercaseToken))
}

Describe 'Test-XmlDocExcluded' {
    It 'must-skip: a file under an excluded folder' {
        $folder = Get-Random -InputObject $XmlDocExcludedDirectories
        Test-XmlDocExcluded -FullName (Join-FixturePath @($script:root, (Get-LowercaseToken), $folder, (Get-LowercaseToken), (Get-LowercaseToken))) | Should -BeTrue
    }
    It 'control: a source file, even one whose name holds an excluded folder name, is edited' {
        $name = "$(Get-LowercaseToken)$($XmlDocExcludedDirectories[0])"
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
