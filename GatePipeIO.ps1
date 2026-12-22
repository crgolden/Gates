Set-StrictMode -Version Latest
$script:pipeServerName = '.'
$script:pipeBufferSize = 4096
$script:pipeServerAction = 'Open a named pipe server'
$script:pipeWaitAction = 'Wait for a pipe client'
$script:pipeReaderAction = 'Open a pipe reader'
$script:pipeWriterAction = 'Open a pipe writer'
$script:pipeStreamTarget = 'pipe stream'
$script:pipeAnsweredTask = 0

function New-GatePipeServer {
    [OutputType([IO.Pipes.NamedPipeServerStream])]
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Name)
    if ($PSCmdlet.ShouldProcess($Name, $script:pipeServerAction)) {
        [IO.Pipes.NamedPipeServerStream]::new($Name, [IO.Pipes.PipeDirection]::InOut, [IO.Pipes.NamedPipeServerStream]::MaxAllowedServerInstances, [IO.Pipes.PipeTransmissionMode]::Byte, [IO.Pipes.PipeOptions]::Asynchronous -bor [IO.Pipes.PipeOptions]::CurrentUserOnly, $script:pipeBufferSize, $script:pipeBufferSize)
    }
}

function Start-GatePipeWait {
    [OutputType([Threading.Tasks.Task])]
    [CmdletBinding(SupportsShouldProcess)]
    param($Server)
    if ($PSCmdlet.ShouldProcess($script:pipeStreamTarget, $script:pipeWaitAction)) { $Server.WaitForConnectionAsync() }
}

function Wait-GatePipeClient($Wait, [object[]]$Until = @()) {
    [Threading.Tasks.Task]::WaitAny([Threading.Tasks.Task[]](@($Wait) + @($Until))) -eq $script:pipeAnsweredTask
}

function Connect-GatePipe([string]$Name, [object[]]$Until = @()) {
    $client = [IO.Pipes.NamedPipeClientStream]::new($script:pipeServerName, $Name, [IO.Pipes.PipeDirection]::InOut, [IO.Pipes.PipeOptions]::CurrentUserOnly)
    $cancel = [Threading.CancellationTokenSource]::new()
    $connect = $client.ConnectAsync($cancel.Token)
    $answered = [Threading.Tasks.Task]::WaitAny([Threading.Tasks.Task[]](@($connect) + @($Until))) -eq $script:pipeAnsweredTask
    if ($answered -and $connect.IsCompletedSuccessfully) { return $client }
    $cancel.Cancel()
    $client.Dispose()
    return $null
}

function New-GatePipeReader {
    [OutputType([IO.StreamReader])]
    [CmdletBinding(SupportsShouldProcess)]
    param($Stream)
    if ($PSCmdlet.ShouldProcess($script:pipeStreamTarget, $script:pipeReaderAction)) {
        [IO.StreamReader]::new($Stream, [Text.UTF8Encoding]::new($false), $false, $script:pipeBufferSize, $true)
    }
}

function New-GatePipeWriter {
    [OutputType([IO.StreamWriter])]
    [CmdletBinding(SupportsShouldProcess)]
    param($Stream)
    if ($PSCmdlet.ShouldProcess($script:pipeStreamTarget, $script:pipeWriterAction)) {
        $writer = [IO.StreamWriter]::new($Stream, [Text.UTF8Encoding]::new($false), $script:pipeBufferSize, $true)
        $writer.AutoFlush = $true
        $writer
    }
}

function Read-GatePipeLine($Reader) {
    $Reader.ReadLine()
}

function Write-GatePipeLine($Writer, [string]$Text) {
    $Writer.WriteLine($Text)
}

function Close-GatePipe($Stream) {
    $Stream.Dispose()
}
