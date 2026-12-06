BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'CodeStyleRules\LayerFolderRules.ps1')
    . (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Testing\Generated.ps1')
    function Get-Layer { Get-Random -InputObject $script:layerFolderNames }
    function Get-FileName { "$(Get-UppercaseToken)$($script:csharpSourceExtension)" }
}

Describe 'Get-LayerFolderFinding' {
    It 'must-fire: a file under a layer folder names the folder' {
        $layer = Get-Layer
        (Get-LayerFolderFinding -RelPath (Join-Path (Join-Path (Get-UppercaseToken) $layer) (Get-FileName))).Raw | Should -Be $layer
    }
    It 'must-fire: the row asks for a move into the slice' {
        (Get-LayerFolderFinding -RelPath (Join-Path (Get-Layer) (Get-FileName))).Disposition | Should -Be $script:layerFolderDisposition
    }
    It 'must-fire: a layer folder in lower case' {
        Get-LayerFolderFinding -RelPath (Join-Path (Get-Layer).ToLowerInvariant() (Get-FileName)) | Should -HaveCount 1
    }
    It 'must-fire: a layer folder behind a forward slash' {
        Get-LayerFolderFinding -RelPath ((Get-UppercaseToken), (Get-Layer), (Get-FileName) -join '/') | Should -HaveCount 1
    }
    It 'control: a feature folder' {
        Get-LayerFolderFinding -RelPath (Join-Path (Get-UppercaseToken) (Get-FileName)) | Should -HaveCount 0
    }
    It 'control: a file named like a layer is no folder' {
        Get-LayerFolderFinding -RelPath (Join-Path (Get-UppercaseToken) (Get-Layer)) | Should -HaveCount 0
    }
    It 'control: a folder whose name only contains a layer name' {
        Get-LayerFolderFinding -RelPath (Join-Path "$(Get-UppercaseToken)$(Get-Layer)" (Get-FileName)) | Should -HaveCount 0
    }
    It 'must-fire: a component under a routing folder no framework routes by' {
        Get-LayerFolderFinding -RelPath (Join-Path $script:routingFolder (Get-FileName)) | Should -HaveCount 1
    }
    It 'control: a Razor page under its routing folder' {
        Get-LayerFolderFinding -RelPath (Join-Path $script:routingFolder "$(Get-UppercaseToken)$script:razorPageMark") | Should -HaveCount 0
    }
    It 'control: a Razor page model under its routing folder' {
        Get-LayerFolderFinding -RelPath (Join-Path $script:routingFolder "$(Get-UppercaseToken)$script:razorPageMark$($script:csharpSourceExtension)") | Should -HaveCount 0
    }
    It 'control: a file under the Astro routing folder' {
        Get-LayerFolderFinding -RelPath ($script:astroSourceFolder, $script:routingFolder.ToLowerInvariant(), "$(Get-LowercaseToken)$script:astroExtension" -join '/') | Should -HaveCount 0
    }
    It 'must-fire: a layer folder above a Razor page' {
        $layer = Get-Random -InputObject @($script:layerFolderNames | Where-Object { $_ -ne $script:routingFolder })
        Get-LayerFolderFinding -RelPath (Join-Path (Join-Path $layer $script:routingFolder) "$(Get-UppercaseToken)$script:razorPageMark") | Should -HaveCount 1
    }
}
