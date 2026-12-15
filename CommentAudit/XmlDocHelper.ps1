Set-StrictMode -Version Latest
$script:XmlDocExcludedDirectories = @('bin', 'obj', '.git', '.vs')
$script:xmlDocLineMarker = '///'
$script:xmlDocLinePattern = '^' + [regex]::Escape($script:xmlDocLineMarker)

function Test-XmlDocExcluded([string]$FullName) {
    [bool]@($FullName.Split([System.IO.Path]::DirectorySeparatorChar) | Where-Object { $XmlDocExcludedDirectories -contains $_ }).Count
}

function ConvertTo-XmlDocStrippedLine([string[]]$Lines) {
    @($Lines | Where-Object { $_.TrimStart() -notmatch $script:xmlDocLinePattern })
}
