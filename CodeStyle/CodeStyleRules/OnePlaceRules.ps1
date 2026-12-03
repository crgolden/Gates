$script:onePlaceExtensions = @('.py', '.ps1', '.psm1', '.psd1', '.md', '.txt', '.mmd')
$script:onePlaceSettingsFile = 'code-style.psd1'

function ConvertTo-OnePlaceValue($Settings) {
    foreach ($value in @($Settings.OnePlace | Where-Object { $null -ne $_ })) {
        if (-not $value.Name -or -not $value.Owners -or -not $value.Spellings) {
            throw "Every OnePlace entry of $script:onePlaceSettingsFile names its Name, its Owners and its Spellings."
        }
        [pscustomobject]@{
            Name      = [string]$value.Name
            Owners    = [string[]]@($value.Owners)
            Spellings = [string[]]@($value.Spellings)
        }
    }
}

function Test-OnePlaceFile([System.IO.FileInfo]$File, $Value) {
    ($script:onePlaceExtensions -contains $File.Extension) -and
    ($File.Name -ne $script:onePlaceSettingsFile) -and
    (@($Value.Owners) -notcontains $File.Name)
}

function Get-OnePlaceSpellingLine([string[]]$Lines, $Value) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if (@($Value.Spellings | Where-Object { $line -match $_ }).Count) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line.Trim(); Category = "$($Value.Name)-spelled-out"; Disposition = 'call-the-owner' }
        }
    }
}
