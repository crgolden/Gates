Set-StrictMode -Version Latest
$script:generatedTokenLength = 8
$script:smallestGeneratedNumber = 2
$script:largestGeneratedNumber = 100000
$script:largestGeneratedCount = 64
$script:fixtureJsonDepth = 100
$script:hexTokenBytes = 16
$script:hexDigitsPerByte = 2
$script:largestBlankWidth = 8
$script:blankCharacter = [char]0x20

function Get-HexToken([int]$Length = $script:hexTokenBytes * $script:hexDigitsPerByte) {
    [Convert]::ToHexString([Security.Cryptography.RandomNumberGenerator]::GetBytes([int][Math]::Ceiling($Length / $script:hexDigitsPerByte))).Substring(0, $Length)
}

function ConvertTo-FixtureJson([Parameter(ValueFromPipeline)]$InputObject) {
    process { ConvertTo-Json -InputObject $InputObject -Depth $script:fixtureJsonDepth }
}

function Get-LowercaseToken([int]$Length = $script:generatedTokenLength) {
    -join (1..$Length | ForEach-Object { [char](Get-Random -Minimum ([int][char]'a') -Maximum ([int][char]'z' + 1)) })
}

function Get-UppercaseToken([int]$Length = $script:generatedTokenLength) {
    (Get-LowercaseToken -Length $Length).ToUpperInvariant()
}

function Get-BlankLine([int]$Width = (Get-Random -Minimum 1 -Maximum ($script:largestBlankWidth + 1))) {
    [string]::new($script:blankCharacter, $Width)
}

function Get-GeneratedNumber([int]$Minimum = $script:smallestGeneratedNumber, [int]$Maximum = $script:largestGeneratedNumber) {
    Get-Random -Minimum $Minimum -Maximum $Maximum
}

function Get-GeneratedCount {
    Get-GeneratedNumber -Maximum $script:largestGeneratedCount
}
