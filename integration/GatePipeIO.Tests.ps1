#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '6.0' }
Set-StrictMode -Version Latest

BeforeAll {
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'Testing\Generated.ps1')
    . (Join-Path (Split-Path -Parent $PSScriptRoot) 'GatePipeIO.ps1')
    function Get-PipeName { "$(Get-LowercaseToken)$(Get-HexToken)" }
}

Describe 'New-GatePipeServer, Connect-GatePipe, Start-GatePipeWait and Wait-GatePipeClient' {
    It 'must-connect: a client of this account to a server by the pipe''s name, each end reading the other''s lines' {
        $name, $toServer, $toClient = (Get-PipeName), (Get-LowercaseToken), (Get-LowercaseToken)
        $server = New-GatePipeServer -Name $name
        $client = Connect-GatePipe -Name $name
        try {
            Wait-GatePipeClient -Wait (Start-GatePipeWait -Server $server) | Should -BeTrue
            Write-GatePipeLine -Writer (New-GatePipeWriter -Stream $client) -Text $toServer
            Write-GatePipeLine -Writer (New-GatePipeWriter -Stream $server) -Text $toClient
            Read-GatePipeLine -Reader (New-GatePipeReader -Stream $server) | Should -BeExactly $toServer
            Read-GatePipeLine -Reader (New-GatePipeReader -Stream $client) | Should -BeExactly $toClient
        }
        finally {
            Close-GatePipe -Stream $client
            Close-GatePipe -Stream $server
        }
    }
    It 'must-connect: a second client while the first is still served, to the next server opened on the name' {
        $name = Get-PipeName
        $first = New-GatePipeServer -Name $name
        $firstClient = Connect-GatePipe -Name $name
        $second = New-GatePipeServer -Name $name
        $secondClient = Connect-GatePipe -Name $name
        try { Wait-GatePipeClient -Wait (Start-GatePipeWait -Server $second) | Should -BeTrue }
        finally { $secondClient, $second, $firstClient, $first | ForEach-Object { Close-GatePipe -Stream $_ } }
    }
    It 'must-connect: a client that comes after the wait started, to that wait' {
        $name = Get-PipeName
        $server = New-GatePipeServer -Name $name
        $wait = Start-GatePipeWait -Server $server
        $client = Connect-GatePipe -Name $name
        try { Wait-GatePipeClient -Wait $wait | Should -BeTrue }
        finally { $client, $server | ForEach-Object { Close-GatePipe -Stream $_ } }
    }
    It 'must-stop: a connect to a name no server holds, once what it waits with ends first' {
        Connect-GatePipe -Name (Get-PipeName) -Until ([Threading.Tasks.Task]::CompletedTask) | Should -BeNullOrEmpty
    }
    It 'control: a connect to a held name while what it waits with never ends' {
        $name = Get-PipeName
        $server = New-GatePipeServer -Name $name
        $client = Connect-GatePipe -Name $name -Until ([Threading.Tasks.TaskCompletionSource[bool]]::new().Task)
        try { $client | Should -Not -BeNullOrEmpty }
        finally { $client, $server | Where-Object { $_ } | ForEach-Object { Close-GatePipe -Stream $_ } }
    }
    It 'must-stop: a wait for a client once what it waits with ends first' {
        $server = New-GatePipeServer -Name (Get-PipeName)
        try { Wait-GatePipeClient -Wait (Start-GatePipeWait -Server $server) -Until ([Threading.Tasks.Task]::CompletedTask) | Should -BeFalse }
        finally { Close-GatePipe -Stream $server }
    }
    It 'must-end: a reader at the end of a pipe its other end closed' {
        $name = Get-PipeName
        $server = New-GatePipeServer -Name $name
        $client = Connect-GatePipe -Name $name
        try {
            Close-GatePipe -Stream $server
            Read-GatePipeLine -Reader (New-GatePipeReader -Stream $client) | Should -BeNullOrEmpty
        }
        finally { Close-GatePipe -Stream $client }
    }
}
