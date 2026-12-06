. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:onePlaceExtensions = @((Get-ScanExtensionMap).Keys) + @('.psd1', '.md', '.txt', '.mmd')
$script:onePlaceSettingsFile = 'code-style.psd1'
$script:onePlaceRefusal = 'Every OnePlace entry of {0} names its Name, its Owners and its Spellings.'
$script:onePlaceCategory = '{0}-spelled-out'
$script:onePlaceDisposition = 'call-the-owner'

function ConvertTo-OnePlaceValue($Settings) {
    foreach ($value in @($Settings.OnePlace | Where-Object { $null -ne $_ })) {
        if (-not $value.Name -or -not $value.Owners -or -not $value.Spellings) {
            throw ($script:onePlaceRefusal -f $script:onePlaceSettingsFile)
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
            [pscustomobject]@{ Line = $i + 1; Raw = $line.Trim(); Category = $script:onePlaceCategory -f $Value.Name; Disposition = $script:onePlaceDisposition }
        }
    }
}
