Set-StrictMode -Version Latest
function Read-GateWebText([string]$Uri, [hashtable]$Headers) {
    [Text.Encoding]::UTF8.GetString((Invoke-WebRequest -Uri $Uri -Headers $Headers).RawContentStream.ToArray())
}
