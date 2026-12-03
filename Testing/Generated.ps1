$script:generatedTokenLength = 8
$script:smallestGeneratedNumber = 2
$script:largestGeneratedNumber = 100000

function Get-LowercaseToken([int]$Length = $script:generatedTokenLength) {
    -join (1..$Length | ForEach-Object { [char](Get-Random -Minimum ([int][char]'a') -Maximum ([int][char]'z' + 1)) })
}

function Get-UppercaseToken([int]$Length = $script:generatedTokenLength) {
    (Get-LowercaseToken -Length $Length).ToUpperInvariant()
}

function Get-GeneratedNumber([int]$Minimum = $script:smallestGeneratedNumber, [int]$Maximum = $script:largestGeneratedNumber) {
    Get-Random -Minimum $Minimum -Maximum $Maximum
}
