// ExodusOS Toolbox yerel (Win32) çağrıları. Kurulumda bir kez Exodus.Native.dll olarak derlenir;
// Toolbox her açılışta derleme yapmadan bu DLL'i yükler (DLL yoksa bu dosyadan tek seferde derlenir).
using System;
using System.Runtime.InteropServices;
namespace Exodus {
public static class TI {
    [StructLayout(LayoutKind.Sequential, CharSet = CharSet.Unicode)]
    struct STARTUPINFO {
        public int cb; public string lpReserved; public string lpDesktop; public string lpTitle;
        public int dwX, dwY, dwXSize, dwYSize, dwXCountChars, dwYCountChars, dwFillAttribute, dwFlags;
        public short wShowWindow, cbReserved2;
        public IntPtr lpReserved2, hStdInput, hStdOutput, hStdError;
    }
    [StructLayout(LayoutKind.Sequential)]
    struct STARTUPINFOEX { public STARTUPINFO StartupInfo; public IntPtr lpAttributeList; }
    [StructLayout(LayoutKind.Sequential)]
    struct PROCESS_INFORMATION { public IntPtr hProcess, hThread; public int dwProcessId, dwThreadId; }

    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool InitializeProcThreadAttributeList(IntPtr list, int count, int flags, ref IntPtr size);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern bool UpdateProcThreadAttribute(IntPtr list, uint flags, IntPtr attr, IntPtr value, IntPtr size, IntPtr prev, IntPtr ret);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern void DeleteProcThreadAttributeList(IntPtr list);
    [DllImport("kernel32.dll", SetLastError = true)]
    static extern IntPtr OpenProcess(uint access, bool inherit, int pid);
    [DllImport("kernel32.dll", SetLastError = true, CharSet = CharSet.Unicode)]
    static extern bool CreateProcessW(string app, string cmd, IntPtr pa, IntPtr ta, bool inherit, uint flags,
                                      IntPtr env, string dir, ref STARTUPINFOEX si, out PROCESS_INFORMATION pi);
    [DllImport("kernel32.dll")] static extern uint WaitForSingleObject(IntPtr h, uint ms);
    [DllImport("kernel32.dll")] static extern bool GetExitCodeProcess(IntPtr h, out uint code);
    [DllImport("kernel32.dll")] static extern bool CloseHandle(IntPtr h);

    public static int Run(int parentPid, string commandLine, uint timeoutMs) {
        IntPtr size = IntPtr.Zero;
        InitializeProcThreadAttributeList(IntPtr.Zero, 1, 0, ref size);
        IntPtr list = Marshal.AllocHGlobal(size);
        IntPtr parentHandle = IntPtr.Zero, pValue = IntPtr.Zero;
        try {
            if (!InitializeProcThreadAttributeList(list, 1, 0, ref size))
                throw new Exception("InitializeProcThreadAttributeList: " + Marshal.GetLastWin32Error());
            parentHandle = OpenProcess(0x0080 /* PROCESS_CREATE_PROCESS */, false, parentPid);
            if (parentHandle == IntPtr.Zero)
                throw new Exception("OpenProcess(TrustedInstaller): " + Marshal.GetLastWin32Error());
            pValue = Marshal.AllocHGlobal(IntPtr.Size);
            Marshal.WriteIntPtr(pValue, parentHandle);
            if (!UpdateProcThreadAttribute(list, 0, (IntPtr)0x00020000 /* PARENT_PROCESS */, pValue,
                                           (IntPtr)IntPtr.Size, IntPtr.Zero, IntPtr.Zero))
                throw new Exception("UpdateProcThreadAttribute: " + Marshal.GetLastWin32Error());
            var si = new STARTUPINFOEX();
            si.StartupInfo.cb = Marshal.SizeOf(typeof(STARTUPINFOEX));
            si.StartupInfo.dwFlags = 1;      // STARTF_USESHOWWINDOW
            si.StartupInfo.wShowWindow = 0;  // SW_HIDE
            si.lpAttributeList = list;
            PROCESS_INFORMATION pi;
            if (!CreateProcessW(null, commandLine, IntPtr.Zero, IntPtr.Zero, false,
                                0x00080000 | 0x08000000 /* EXTENDED_STARTUPINFO | NO_WINDOW */,
                                IntPtr.Zero, null, ref si, out pi))
                throw new Exception("CreateProcess: " + Marshal.GetLastWin32Error());
            WaitForSingleObject(pi.hProcess, timeoutMs);
            uint code; GetExitCodeProcess(pi.hProcess, out code);
            CloseHandle(pi.hThread); CloseHandle(pi.hProcess);
            return (int)code;
        } finally {
            DeleteProcThreadAttributeList(list);
            Marshal.FreeHGlobal(list);
            if (pValue != IntPtr.Zero) Marshal.FreeHGlobal(pValue);
            if (parentHandle != IntPtr.Zero) CloseHandle(parentHandle);
        }
    }
}
public static class Wall {
    [DllImport("user32.dll", CharSet = CharSet.Unicode, SetLastError = true)]
    static extern int SystemParametersInfo(int action, int param, string value, int flags);
    public static bool Set(string path) { return SystemParametersInfo(20, 0, path, 0x01 | 0x02) != 0; }
}
public static class Shell {
    [DllImport("shell32.dll")] public static extern int SetCurrentProcessExplicitAppUserModelID([MarshalAs(UnmanagedType.LPWStr)] string id);
}
public static class Dwm {
    [DllImport("dwmapi.dll")] public static extern int DwmSetWindowAttribute(IntPtr hwnd, int attr, ref int value, int size);
}
public static class Sys {
    [StructLayout(LayoutKind.Sequential)]
    struct MEMORYSTATUSEX { public uint dwLength, dwMemoryLoad; public ulong ullTotalPhys, ullAvailPhys, ullTotalPageFile, ullAvailPageFile, ullTotalVirtual, ullAvailVirtual, ullAvailExtendedVirtual; }
    [DllImport("kernel32.dll")] static extern bool GlobalMemoryStatusEx(ref MEMORYSTATUSEX m);
    [DllImport("kernel32.dll")] public static extern ulong GetTickCount64();
    [DllImport("shell32.dll")] static extern int SHQueryUserNotificationState(out int state);
    /* tam ekran oyun / sunum / meşgul: arka plan işleri ertelenir */
    public static bool IsBusy() { int st; if (SHQueryUserNotificationState(out st) != 0) return false; return st == 2 || st == 3 || st == 4; }
    /* [toplam, boş] bayt (WMI'den çok daha hızlı) */
    public static ulong[] Memory() {
        var m = new MEMORYSTATUSEX(); m.dwLength = (uint)Marshal.SizeOf(typeof(MEMORYSTATUSEX));
        GlobalMemoryStatusEx(ref m); return new ulong[] { m.ullTotalPhys, m.ullAvailPhys };
    }
}
}
