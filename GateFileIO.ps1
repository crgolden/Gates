Set-StrictMode -Version Latest
$script:emptyFileLength = 0
$script:lockedRegionStart = 0
$script:lockedRegionLength = 1
$script:removeFileAction = 'Remove file'
$script:removePathAction = 'Remove'
$script:createDirectoryAction = 'Create directory'
$script:clearDirectoryAction = 'Clear directory'
$script:treeRemovalWarning = 'Remove-GateTree {0}: {1}'
$script:gateTreeRemovalType = 'GateTreeRemoval'

function Test-GateFile([string]$Path) {
    Test-Path -LiteralPath $Path -PathType Leaf
}

function Test-GatePath([string]$Path) {
    Test-Path -LiteralPath $Path
}

function Test-GateDirectory([string]$Path) {
    Test-Path -LiteralPath $Path -PathType Container
}

function Read-GateFileText {
    [OutputType([string])]
    [CmdletBinding()]
    param([string]$Path)
    Get-Content -LiteralPath $Path -Raw
}

function Read-GateSharedText([string]$Path) {
    $reader = [IO.StreamReader]::new([IO.FileStream]::new($Path, [IO.FileMode]::Open, [IO.FileAccess]::Read, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete))
    try { $reader.ReadToEnd() }
    finally { $reader.Dispose() }
}

function Get-GateFileHash([string]$Path) {
    [Convert]::ToHexString([Security.Cryptography.SHA256]::HashData([IO.File]::ReadAllBytes($Path)))
}

function Read-GateFileLine {
    [OutputType([string[]])]
    [CmdletBinding()]
    param([string]$Path)
    [IO.File]::ReadAllLines($Path)
}

function Read-GateDataFile([string]$Path) {
    Import-PowerShellDataFile -LiteralPath $Path
}

function Read-GateCsv([string]$Path) {
    Import-Csv -LiteralPath $Path
}

function Write-GateCsv([string]$Path, [object[]]$Rows) {
    $Rows | Export-Csv -LiteralPath $Path -NoTypeInformation -Encoding UTF8
}

function Write-GateFileLine([string]$Path, [string[]]$Lines) {
    Set-Content -LiteralPath $Path -Value $Lines -Encoding utf8NoBOM
}

function Write-GateFileText {
    [CmdletBinding()]
    param([string]$Path, [string]$Text)
    Set-Content -LiteralPath $Path -Value $Text -Encoding utf8
}

function Write-GateFileInPlace([string]$Path, [byte[]]$Bytes) {
    $stream = [IO.File]::Open($Path, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::Write, [IO.FileShare]::Read)
    try {
        $stream.SetLength($script:emptyFileLength)
        $stream.Write($Bytes, $script:emptyFileLength, $Bytes.Length)
    }
    finally { $stream.Dispose() }
}

function Open-GateLockFile([string]$Path) {
    [IO.File]::Open($Path, [IO.FileMode]::OpenOrCreate, [IO.FileAccess]::ReadWrite, [IO.FileShare]::ReadWrite -bor [IO.FileShare]::Delete)
}

function Lock-GateFile($Stream) {
    $Stream.Lock($script:lockedRegionStart, $script:lockedRegionLength)
}

$script:gateFileLockType = 'GateFileLock'
$script:gateFileLockSource = @'
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class GateFileLock {
    const uint ExclusiveLock = 0x2;
    [StructLayout(LayoutKind.Sequential)]
    struct Overlapped { public IntPtr Internal; public IntPtr InternalHigh; public uint Offset; public uint OffsetHigh; public IntPtr Event; }
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool LockFileEx(SafeFileHandle handle, uint flags, uint reserved, uint lengthLow, uint lengthHigh, ref Overlapped overlapped);
    public static void Take(FileStream stream) {
        var overlapped = new Overlapped();
        if (!LockFileEx(stream.SafeFileHandle, ExclusiveLock, 0, 1, 0, ref overlapped)) { throw new Win32Exception(Marshal.GetLastWin32Error()); }
    }
}
'@

function Wait-GateFileLock($Stream) {
    if (-not ($script:gateFileLockType -as [type])) { Add-Type -TypeDefinition $script:gateFileLockSource }
    [GateFileLock]::Take($Stream)
}

function Get-GateChildName([string]$Path, [string]$Filter) {
    $child, $null = @(Get-ChildItem -LiteralPath $Path -Filter $Filter -Force -ErrorAction SilentlyContinue)
    if ($child) { $child.Name }
}

function Copy-GateFile([string]$Path, [string]$Destination) {
    Copy-Item -LiteralPath $Path -Destination $Destination
}

function Move-GateFile([string]$Path, [string]$Destination) {
    [IO.File]::Move($Path, $Destination, $true)
}

function Move-GateFileOver([string]$Path, [string]$Destination) {
    [IO.File]::Replace($Path, $Destination, [NullString]::Value)
}

function Remove-GateFile {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, $script:removeFileAction)) { Remove-Item -LiteralPath $Path }
}

function Remove-GatePath {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, $script:removePathAction)) { Remove-Item -LiteralPath $Path -Recurse -Force }
}

function New-GateDirectory {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, $script:createDirectoryAction)) { New-Item -ItemType Directory -Force -Path $Path | Out-Null }
}

function Get-GateChildDirectory([string]$Path, [switch]$Hidden) {
    @(Get-ChildItem -LiteralPath $Path -Directory -Force:$Hidden -ErrorAction SilentlyContinue | ForEach-Object FullName)
}

function Get-GateChildFile([string]$Path, [string]$Filter) {
    @(Get-ChildItem -LiteralPath $Path -File -Filter $Filter -ErrorAction SilentlyContinue | ForEach-Object FullName)
}

function Find-GateFileItem([string]$Root, [string]$Filter = '*') {
    @(Get-ChildItem -LiteralPath $Root -Recurse -File -Filter $Filter -ErrorAction SilentlyContinue)
}

function Get-GateFileItem([string[]]$Path) {
    @(Get-Item -LiteralPath $Path -Force -ErrorAction SilentlyContinue | Where-Object { -not $_.PSIsContainer })
}

function Get-GateFileStamp([IO.FileInfo]$Item) {
    "$($Item.Length):$($Item.LastWriteTimeUtc.Ticks)"
}

function Get-GateTreeFile([string]$Root) {
    @([IO.Directory]::EnumerateFiles($Root, '*', [IO.SearchOption]::AllDirectories))
}

function Get-GateItemPath([string]$Path) {
    (Get-Item -LiteralPath $Path).FullName
}

function Find-GateFile([string]$Root, [string[]]$Include) {
    @(Get-ChildItem -LiteralPath $Root -Recurse -File -Include $Include -ErrorAction SilentlyContinue | ForEach-Object FullName)
}

$script:gateTreeRemovalSource = @'
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class GateTreeRemoval {
    const uint DeleteAccess = 0x00010000, ShareAll = 7, OpenExisting = 3, BackupSemantics = 0x02000000, OpenReparsePoint = 0x00200000;
    const int FileDispositionInfoEx = 21;
    const uint DispositionDelete = 0x1, PosixSemantics = 0x2, IgnoreReadonly = 0x10;
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern SafeFileHandle CreateFileW(string name, uint access, uint share, IntPtr security, uint disposition, uint flags, IntPtr template);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool SetFileInformationByHandle(SafeFileHandle handle, int infoClass, ref uint info, uint size);
    static string LongName(string path) {
        if (path.StartsWith(@"\\?\")) { return path; }
        return path.StartsWith(@"\\") ? @"\\?\UNC\" + path.Substring(2) : @"\\?\" + Path.GetFullPath(path);
    }
    static void Unlink(string path) {
        using (var handle = CreateFileW(LongName(path), DeleteAccess, ShareAll, IntPtr.Zero, OpenExisting, BackupSemantics | OpenReparsePoint, IntPtr.Zero)) {
            if (handle.IsInvalid) { throw new Win32Exception(Marshal.GetLastWin32Error(), path); }
            uint flags = DispositionDelete | PosixSemantics | IgnoreReadonly;
            if (!SetFileInformationByHandle(handle, FileDispositionInfoEx, ref flags, 4)) { throw new Win32Exception(Marshal.GetLastWin32Error(), path); }
        }
    }
    public static void Remove(string root) {
        var info = new DirectoryInfo(root);
        if (!info.Exists) { return; }
        if ((info.Attributes & FileAttributes.ReparsePoint) == 0) {
            foreach (var entry in info.EnumerateFileSystemInfos()) {
                if (entry is DirectoryInfo) { Remove(entry.FullName); } else { Unlink(entry.FullName); }
            }
        }
        Unlink(root);
    }
}
'@

function Remove-GateTree {
    [OutputType([object[]])]
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if (-not ($script:gateTreeRemovalType -as [type])) { Add-Type -TypeDefinition $script:gateTreeRemovalSource }
    if (-not (Test-Path -LiteralPath $Path)) { return @() }
    if (-not $PSCmdlet.ShouldProcess($Path, $script:removePathAction)) { return @() }
    try { [GateTreeRemoval]::Remove($Path) } catch { Write-Warning ($script:treeRemovalWarning -f $Path, $_.Exception.Message) }
    if (-not (Test-Path -LiteralPath $Path)) { return @() }
    return @(Get-ChildItem -LiteralPath $Path -Recurse -Force -File -ErrorAction SilentlyContinue | ForEach-Object FullName) + @($Path)
}

function Clear-GateDirectory {
    [CmdletBinding(SupportsShouldProcess)]
    param([string]$Path)
    if ($PSCmdlet.ShouldProcess($Path, $script:clearDirectoryAction)) {
        Remove-Item -LiteralPath $Path -Recurse -Force -ErrorAction Ignore
        New-Item -ItemType Directory -Force -Path $Path | Out-Null
    }
}
