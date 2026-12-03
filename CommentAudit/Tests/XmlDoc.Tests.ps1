#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'XmlDocHelper.ps1')
    function Get-RandomWord { [guid]::NewGuid().ToString('N').Substring(0, 8) }
}

Describe 'Test-XmlDocExcluded' {
    It 'must-skip: a file under bin' {
        Test-XmlDocExcluded -FullName "C:\repo\$(Get-RandomWord)\bin\Debug\$(Get-RandomWord).cs" | Should -BeTrue
    }
    It 'must-skip: a file under obj' {
        Test-XmlDocExcluded -FullName "C:\repo\$(Get-RandomWord)\obj\Debug\$(Get-RandomWord).cs" | Should -BeTrue
    }
    It 'must-skip: a file under .git' {
        Test-XmlDocExcluded -FullName "C:\repo\$(Get-RandomWord)\.git\Debug\$(Get-RandomWord).cs" | Should -BeTrue
    }
    It 'must-skip: a file under .vs' {
        Test-XmlDocExcluded -FullName "C:\repo\$(Get-RandomWord)\.vs\Debug\$(Get-RandomWord).cs" | Should -BeTrue
    }
    It 'control: a source file, even one whose name holds bin, is edited' {
        Test-XmlDocExcluded -FullName "C:\repo\src\$(Get-RandomWord)bin.cs" | Should -BeFalse
    }
}

Describe 'ConvertTo-XmlDocStrippedLine' {
    It 'drops indented and blank /// lines and keeps code and other comments in order' {
        $code, $comment, $block = "var x = $(Get-Random);", "// $(Get-RandomWord)", "/* $(Get-RandomWord) */"
        ConvertTo-XmlDocStrippedLine -Lines @('    /// <summary>', '///', $comment, $code, "  /// $(Get-RandomWord)", $block) | Should -Be @($comment, $code, $block)
    }
    It 'control: a file with no doc lines comes back whole' {
        $lines = @("int $(Get-RandomWord);", "// $(Get-RandomWord)")
        ConvertTo-XmlDocStrippedLine -Lines $lines | Should -Be $lines
    }
}
