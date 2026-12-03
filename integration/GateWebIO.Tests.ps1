#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GateWebIO.ps1')
}

Describe 'Read-GateWebText' {
    BeforeEach {
        $script:listener = [Net.HttpListener]::new()
        $script:prefix = "http://localhost:$(Get-Random -Minimum 20000 -Maximum 60000)/"
        $script:listener.Prefixes.Add($script:prefix)
        $script:listener.Start()
        $script:body = (New-Guid).Guid
        $listener = $script:listener
        $body = $script:body
        $script:server = Start-ThreadJob -ScriptBlock {
            $context = ($using:listener).GetContext()
            $echo = "$($using:body)|$($context.Request.Url.PathAndQuery)|$($context.Request.Headers['Authorization'])"
            $bytes = [Text.Encoding]::UTF8.GetBytes($echo)
            $context.Response.OutputStream.Write($bytes, 0, $bytes.Length)
            $context.Response.Close()
        }
    }
    AfterEach {
        $script:server | Wait-Job -Timeout 30 | Out-Null
        $script:server | Remove-Job -Force
        $script:listener.Stop()
        $script:listener.Close()
    }

    It 'returns the response body of the URI it is given, sending the headers it is given' {
        $text = Read-GateWebText -Uri "$($script:prefix)api/list?project=x%20y" -Headers @{ Authorization = 'Basic abc' }
        $text | Should -BeExactly "$($script:body)|/api/list?project=x%20y|Basic abc"
    }
}
