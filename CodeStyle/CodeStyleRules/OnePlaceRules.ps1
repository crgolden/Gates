Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:onePlaceExtensions = @((Get-ScanExtensionMap).Keys) + @('.psd1', '.txt', '.mmd')
$script:onePlaceSettingsFile = 'code-style.psd1'
$script:onePlaceRefusal = 'Every OnePlace entry of {0} names its Name, its Owners and its Spellings.'
$script:onePlaceCategory = '{0}-spelled-out'
$script:onePlaceDisposition = 'call-the-owner'
$script:onePlaceKey = 'OnePlace'
$script:onePlaceNameKey = 'Name'
$script:onePlaceOwnersKey = 'Owners'
$script:onePlaceSpellingsKey = 'Spellings'

function ConvertTo-OnePlaceValue([Collections.IDictionary]$Settings) {
    foreach ($value in @($Settings[$script:onePlaceKey] | Where-Object { $null -ne $_ })) {
        if ($value -isnot [Collections.IDictionary] -or -not $value[$script:onePlaceNameKey] -or -not $value[$script:onePlaceOwnersKey] -or -not $value[$script:onePlaceSpellingsKey]) {
            throw ($script:onePlaceRefusal -f $script:onePlaceSettingsFile)
        }
        [pscustomobject]@{
            Name      = [string]$value[$script:onePlaceNameKey]
            Owners    = [string[]]@($value[$script:onePlaceOwnersKey])
            Spellings = [string[]]@($value[$script:onePlaceSpellingsKey])
        }
    }
}

function Test-OnePlaceFile([string]$Path, $Value) {
    $name = [IO.Path]::GetFileName($Path)
    ($script:onePlaceExtensions -contains [IO.Path]::GetExtension($Path)) -and
    ($name -ne $script:onePlaceSettingsFile) -and
    (@($Value.Owners) -notcontains $name)
}

function Get-OnePlaceSpellingLine([string[]]$Lines, $Value) {
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if (@($Value.Spellings | Where-Object { $line -match $_ }).Count) {
            [pscustomobject]@{ Line = $i + $script:firstLineNumber; Raw = $line.Trim(); Category = $script:onePlaceCategory -f $Value.Name; Disposition = $script:onePlaceDisposition }
        }
    }
}
