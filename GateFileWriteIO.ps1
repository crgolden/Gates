Set-StrictMode -Version Latest
$script:emptyFileLength = 0
$script:removeFileAction = 'Remove file'
$script:removePathAction = 'Remove'
$script:createDirectoryAction = 'Create directory'
$script:clearDirectoryAction = 'Clear directory'
$script:treeRemovalWarning = 'Remove-GateTree {0}: {1}'
$script:gateTreeRemovalType = 'GateTreeRemoval'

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
    Use-GateFileLockType
    return [GateFileLock]::Open($Path)
}

$script:gateFileLockType = 'GateFileLock'
$script:gateFileLockSource = @'
using System;
using System.ComponentModel;
using System.IO;
using System.Runtime.InteropServices;
using Microsoft.Win32.SafeHandles;
public static class GateFileLock {
    const uint ExclusiveLock = 0x2, FailImmediately = 0x1, Reserved = 0, LengthLow = 1, LengthHigh = 0;
    const int SharingViolation = 32, LockViolation = 33, Win32ErrorMask = 0xFFFF;
    const int SetLock = 6, SetLockWait = 7, InterruptedCall = 4, TryAgain = 11, AccessDenied = 13;
    const short WriteLock = 1, FromStart = 0;
    const long RegionStart = 0, RegionLength = 1;
    [StructLayout(LayoutKind.Sequential)]
    struct Overlapped { public IntPtr Internal; public IntPtr InternalHigh; public uint Offset; public uint OffsetHigh; public IntPtr Event; }
    [StructLayout(LayoutKind.Sequential)]
    struct LinuxRegion { public short Type; public short Whence; public long Start; public long Length; public int Pid; }
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool LockFileEx(SafeFileHandle handle, uint flags, uint reserved, uint lengthLow, uint lengthHigh, ref Overlapped overlapped);
    [DllImport("libc", EntryPoint = "fcntl", SetLastError = true)]
    static extern int LinuxControl(int descriptor, int command, ref LinuxRegion region);
    const int MacReadWrite = 2, MacExclusive = 2, MacNoWait = 4, MacTryAgain = 35;
    [DllImport("libc", EntryPoint = "open", SetLastError = true)]
    static extern int MacOpen(string path, int flags);
    [DllImport("libc", EntryPoint = "flock", SetLastError = true)]
    static extern int MacFileLock(int descriptor, int operation);
    static FileStream OpenOnMac(string path) {
        try { new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.ReadWrite | FileShare.Delete).Dispose(); }
        catch (IOException failure) when (failure.HResult == MacTryAgain) { }
        int descriptor = MacOpen(path, MacReadWrite);
        if (descriptor < 0) { int error = Marshal.GetLastWin32Error(); throw new IOException(new Win32Exception(error).Message, error); }
        return new FileStream(new SafeFileHandle((IntPtr)descriptor, true), FileAccess.ReadWrite);
    }
    static bool TakeOnMac(FileStream stream, bool waits) {
        int descriptor = stream.SafeFileHandle.DangerousGetHandle().ToInt32();
        while (MacFileLock(descriptor, waits ? MacExclusive : MacExclusive | MacNoWait) != 0) {
            int error = Marshal.GetLastWin32Error();
            if (error == InterruptedCall) { continue; }
            if (!waits && error == MacTryAgain) { return false; }
            throw new IOException(new Win32Exception(error).Message, error);
        }
        return true;
    }
    static bool TakeOnWindows(FileStream stream, bool waits) {
        var overlapped = new Overlapped();
        if (LockFileEx(stream.SafeFileHandle, waits ? ExclusiveLock : ExclusiveLock | FailImmediately, Reserved, LengthLow, LengthHigh, ref overlapped)) { return true; }
        int error = Marshal.GetLastWin32Error();
        if (!waits && error == LockViolation) { return false; }
        throw new Win32Exception(error);
    }
    static bool TakeOnLinux(FileStream stream, bool waits) {
        var region = new LinuxRegion { Type = WriteLock, Whence = FromStart, Start = RegionStart, Length = RegionLength };
        int descriptor = stream.SafeFileHandle.DangerousGetHandle().ToInt32();
        while (LinuxControl(descriptor, waits ? SetLockWait : SetLock, ref region) != 0) {
            int error = Marshal.GetLastWin32Error();
            if (error == InterruptedCall) { continue; }
            if (!waits && (error == TryAgain || error == AccessDenied)) { return false; }
            throw new IOException(new Win32Exception(error).Message, error);
        }
        return true;
    }
    static bool OpenedWithNoSharing(IOException failure) {
        if (OperatingSystem.IsWindows()) { return (failure.HResult & Win32ErrorMask) == SharingViolation; }
        return OperatingSystem.IsLinux() && failure.HResult == TryAgain;
    }
    public static FileStream Open(string path) {
        if (OperatingSystem.IsMacOS()) { return OpenOnMac(path); }
        try { return new FileStream(path, FileMode.OpenOrCreate, FileAccess.ReadWrite, FileShare.ReadWrite | FileShare.Delete); }
        catch (IOException failure) when (OpenedWithNoSharing(failure)) { return null; }
    }
    public static bool Take(FileStream stream, bool waits) {
        if (OperatingSystem.IsWindows()) { return TakeOnWindows(stream, waits); }
        if (OperatingSystem.IsLinux()) { return TakeOnLinux(stream, waits); }
        if (OperatingSystem.IsMacOS()) { return TakeOnMac(stream, waits); }
        throw new PlatformNotSupportedException("the gate lock is LockFileEx on Windows, an fcntl record lock on Linux and flock on macOS; this platform has none of them");
    }
}
'@

function Use-GateFileLockType {
    if (-not ($script:gateFileLockType -as [type])) { Add-Type -TypeDefinition $script:gateFileLockSource }
}

function Lock-GateFile($Stream) {
    Use-GateFileLockType
    return [GateFileLock]::Take($Stream, $false)
}

function Wait-GateFileLock($Stream) {
    Use-GateFileLockType
    $null = [GateFileLock]::Take($Stream, $true)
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
    static void RemoveElsewhere(DirectoryInfo info) {
        if (info.LinkTarget != null) { info.Delete(); } else { info.Delete(true); }
    }
    public static void Remove(string root) {
        var info = new DirectoryInfo(root);
        if (!info.Exists) { return; }
        if (!OperatingSystem.IsWindows()) {
            RemoveElsewhere(info);
            return;
        }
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
