$script:retiredWordExtensions = @('.py', '.ps1', '.psm1', '.psd1', '.md', '.txt', '.mmd', '.json', '.yml', '.yaml')
$script:retiredWordSettingsFile = 'code-style.psd1'

function ConvertTo-RetiredWord($Settings) {
    foreach ($word in @($Settings.Retired | Where-Object { $null -ne $_ })) {
        if (-not $word.Name -or -not $word.Spellings -or -not $word.Use) {
            throw "Every Retired entry of $script:retiredWordSettingsFile names its Name, its Spellings and the word to Use."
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

function Get-RetiredWordLine([string[]]$Lines, $Word) {
    for ($i = 0; $i -lt $Lines.Count; $i++) {
        $line = $Lines[$i]
        if (@($Word.Spellings | Where-Object { $line -cmatch $_ }).Count) {
            [pscustomobject]@{ Line = $i + 1; Raw = $line.Trim(); Category = "$($Word.Name)-retired"; Disposition = "use-$($Word.Use)" }
        }
    }
}
