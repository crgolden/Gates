#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateWebIO.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    function Get-FreeLoopbackPort {
        $probe = [Net.Sockets.TcpListener]::new([Net.IPAddress]::Loopback, 0)
        $probe.Start()
        $port = $probe.LocalEndpoint.Port
        $probe.Stop()
        $port
    }
    $script:header = [Net.HttpRequestHeader]::Authorization.ToString()
}

Describe 'Read-GateWebText' {
    BeforeEach {
        $builder = [UriBuilder]::new()
        $builder.Port = Get-FreeLoopbackPort
        $script:prefix = $builder.Uri.AbsoluteUri
        $script:listener = [Net.HttpListener]::new()
        $script:listener.Prefixes.Add($script:prefix)
        $script:listener.Start()
        $script:body = Get-LowercaseToken
        $listener = $script:listener
        $body = $script:body
        $header = $script:header
        $script:server = Start-ThreadJob -ScriptBlock {
            $context = ($using:listener).GetContext()
            $echo = "$($using:body)|$($context.Request.Url.PathAndQuery)|$($context.Request.Headers[$using:header])"
            $bytes = [Text.Encoding]::UTF8.GetBytes($echo)
            $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            $context.Response.Close()
        }
    }
    AfterEach {
        $script:listener.Stop()
        $script:listener.Close()
        $script:server | Wait-Job | Out-Null
        $script:server | Remove-Job -Force
    }

    It 'returns the response body of the URI it is given, sending the headers it is given' {
        $query = [Uri]::EscapeDataString("$(Get-LowercaseToken) $(Get-LowercaseToken)")
        $path = "$(Get-LowercaseToken)/$(Get-LowercaseToken)?$(Get-LowercaseToken)=$query"
        $credential = "$(Get-LowercaseToken) $(Get-LowercaseToken)"
        $text = Read-GateWebText -Uri "$($script:prefix)$path" -Headers @{ $script:header = $credential }
        $text | Should -BeExactly "$($script:body)|/$path|$credential"
    }
}
