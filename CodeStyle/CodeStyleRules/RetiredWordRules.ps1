. (Join-Path (Split-Path -Parent (Split-Path -Parent $PSScriptRoot)) 'Shared\ScanScopeHelper.ps1')

$script:retiredWordExtensions = @((Get-ScanExtensionMap).Keys) + @('.psd1', '.md', '.txt', '.mmd', '.json')
$script:retiredWordRule = 26
$script:retiredWordSettingsFile = 'code-style.psd1'
$script:retiredWordRefusal = "Every Retired entry of $script:retiredWordSettingsFile names its Name, its Spellings and the word to Use."
$script:retiredWordCategory = '{0}-retired'
$script:retiredWordDisposition = 'use-{0}'

function ConvertTo-RetiredWord($Settings) {
    foreach ($word in @($Settings.Retired | Where-Object { $null -ne $_ })) {
        if (-not $word.Name -or -not $word.Spellings -or -not $word.Use) {
            throw $script:retiredWordRefusal
        }
        [pscustomobject]@{
            Name      = [string]$word.Name
            Spellings = [string[]]@($word.Spellings)
            Use       = [string]$word.Use
        }
    }
}

function Test-RetiredWordFile([System.IO.FileInfo]$File) {
    ($script:retiredWordExtensions -contains $File.Extension) -and ($File.Name -ne $script:retiredWordSettingsFile)
}

function Get-RetiredWordPattern($Word) {
    [regex]::new((@($Word.Spellings | ForEach-Object { "(?:$_)" }) -join '|'))
}

function Get-RetiredWordLine([string[]]$Lines, $Word) {
    $pattern = Get-RetiredWordPattern -Word $Word
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if ($pattern.IsMatch($line)) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line.Trim(); Category = $script:retiredWordCategory -f $Word.Name; Disposition = $script:retiredWordDisposition -f $Word.Use }
        }
    }
}
