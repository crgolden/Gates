Set-StrictMode -Version Latest
. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:retiredWordExtensions = @((Get-ScanExtensionMap).Keys) + @('.psd1', '.txt', '.mmd', '.json')
$script:retiredWordRule = 26
$script:retiredWordSettingsFile = 'code-style.psd1'
$script:retiredWordRefusal = "Every Retired entry of $script:retiredWordSettingsFile names its Name, its Spellings and the word to Use."
$script:retiredWordCategory = '{0}-retired'
$script:retiredWordDisposition = 'use-{0}'
$script:retiredWordKey = 'Retired'
$script:retiredWordNameKey = 'Name'
$script:retiredWordSpellingsKey = 'Spellings'
$script:retiredWordUseKey = 'Use'

function ConvertTo-RetiredWord([Collections.IDictionary]$Settings) {
    foreach ($word in @($Settings[$script:retiredWordKey] | Where-Object { $null -ne $_ })) {
        if ($word -isnot [Collections.IDictionary] -or -not $word[$script:retiredWordNameKey] -or -not $word[$script:retiredWordSpellingsKey] -or -not $word[$script:retiredWordUseKey]) {
            throw $script:retiredWordRefusal
        }
        [pscustomobject]@{
            Name      = [string]$word[$script:retiredWordNameKey]
            Spellings = [string[]]@($word[$script:retiredWordSpellingsKey])
            Use       = [string]$word[$script:retiredWordUseKey]
        }
    }
}

function Test-RetiredWordFile([string]$Path) {
    ($script:retiredWordExtensions -contains [IO.Path]::GetExtension($Path)) -and ([IO.Path]::GetFileName($Path) -ne $script:retiredWordSettingsFile)
}

function Get-RetiredWordPattern($Word) {
    [regex]::new((@($Word.Spellings | ForEach-Object { "(?:$_)" }) -join '|'))
}

function Get-RetiredWordLine([string[]]$Lines, $Word) {
    $pattern = Get-RetiredWordPattern -Word $Word
    for ($i = $script:firstLineIndex; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($pattern.IsMatch($line)) {
            [pscustomobject]@{ Line = $i + $script:firstLineNumber; Raw = $line.Trim(); Category = $script:retiredWordCategory -f $Word.Name; Disposition = $script:retiredWordDisposition -f $Word.Use }
        }
    }
}
