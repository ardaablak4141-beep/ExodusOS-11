/* ExodusOS Memory (ExodusMemory.exe)
 *  (argümansız) : uygulama penceresi — bellek kullanımı, otomatik temizlik durumu, son temizlik, "Şimdi temizle".
 *  /system : "\\ExodusOS\\MemorySystem" görevi (SYSTEM, açılışta; kapanana kadar). 3 dakikada bir — ya da pencereden
 *            "Şimdi temizle" denince — düşük öncelikli bekleme listesini (önemsiz önbellek) boşaltır.
 *  /user   : "\\ExodusOS\\MemoryUser" görevi (her kullanıcı, oturum açınca; oturum kapanınca çıkar). 3 dakikada bir,
 *            bellek kullanımı %50'yi geçtiyse yalnızca bu oturumdaki ARKA PLAN programlarının çalışma kümesini küçültür.
 *            Öndeki pencereye ve tam ekran oyun/sunum sırasında hiçbir şeye dokunmaz. Penceresiz, bildirimsiz.
 *  /once   : tek seferlik temizlik.
 * İstatistik: HKCU\Software\ExodusOS\Memory (LastRun, LastFreedMB, TotalFreedMB). */
#include <windows.h>
#include <psapi.h>
#include <tlhelp32.h>
#include <shellapi.h>
#include <shlwapi.h>
#include <sddl.h>
#include <dwmapi.h>

#define INTERVAL_MS (3 * 60 * 1000)
#define SystemMemoryListInformation 80
#define MemoryPurgeLowPriorityStandbyList 5   /* SYSTEM_MEMORY_LIST_COMMAND (0 tabanlı) */
#define USER_THRESHOLD 50                    /* bellek yükü % */
#define MIN_TRIM_BYTES (24u << 20)           /* 24 MB altındaki programlara dokunma */
#define EVENT_NAME L"Global\\ExodusMemoryCleanNow"
#define STATS_KEY L"Software\\ExodusOS\\Memory"

typedef LONG (NTAPI *NtSetSystemInformation_t)(INT, PVOID, ULONG);

/* ------------------------------------------------------------------ temizlik */
static void EnablePrivilege(LPCWSTR name) {
    HANDLE t; TOKEN_PRIVILEGES tp;
    if (!OpenProcessToken(GetCurrentProcess(), TOKEN_ADJUST_PRIVILEGES | TOKEN_QUERY, &t)) return;
    tp.PrivilegeCount = 1; tp.Privileges[0].Attributes = SE_PRIVILEGE_ENABLED;
    if (LookupPrivilegeValueW(NULL, name, &tp.Privileges[0].Luid)) AdjustTokenPrivileges(t, FALSE, &tp, 0, NULL, NULL);
    CloseHandle(t);
}

static int SystemClean(void) {
    NtSetSystemInformation_t f = (NtSetSystemInformation_t)GetProcAddress(GetModuleHandleW(L"ntdll.dll"), "NtSetSystemInformation");
    INT cmd = MemoryPurgeLowPriorityStandbyList;
    if (!f) return 1;
    EnablePrivilege(L"SeProfileSingleProcessPrivilege");
    return (int)f(SystemMemoryListInformation, &cmd, sizeof cmd);   /* 0 = başarılı, aksi NTSTATUS */
}

/* Arka plan programlarını küçültür; boşaltılan bayt döner. force: elle (eşik ve tam ekran denetimi yok) */
static ULONGLONG UserClean(BOOL force) {
    MEMORYSTATUSEX m = { sizeof m }; QUERY_USER_NOTIFICATION_STATE q;
    DWORD fg = 0, self = GetCurrentProcessId(), mySession = 0, sess = 0;
    HWND w; HANDLE snap; PROCESSENTRY32W pe = { sizeof pe }; ULONGLONG freed = 0;
    if (!force) {
        if (SUCCEEDED(SHQueryUserNotificationState(&q)) &&
            (q == QUNS_BUSY || q == QUNS_RUNNING_D3D_FULL_SCREEN || q == QUNS_PRESENTATION_MODE)) return 0;   /* oyun */
        if (!GlobalMemoryStatusEx(&m) || m.dwMemoryLoad < USER_THRESHOLD) return 0;                            /* bellek bol */
    }
    ProcessIdToSessionId(self, &mySession);
    if ((w = GetForegroundWindow())) GetWindowThreadProcessId(w, &fg);
    snap = CreateToolhelp32Snapshot(TH32CS_SNAPPROCESS, 0);
    if (snap == INVALID_HANDLE_VALUE) return 0;
    for (BOOL ok = Process32FirstW(snap, &pe); ok; ok = Process32NextW(snap, &pe)) {
        if (pe.th32ProcessID == self || pe.th32ProcessID <= 4) continue;
        if (!force && (pe.th32ProcessID == fg || (fg && pe.th32ParentProcessID == fg))) continue;   /* öndeki program */
        if (!ProcessIdToSessionId(pe.th32ProcessID, &sess) || sess != mySession || sess == 0) continue;   /* yalnız bu oturum */
        HANDLE p = OpenProcess(PROCESS_QUERY_LIMITED_INFORMATION | PROCESS_SET_QUOTA, FALSE, pe.th32ProcessID);
        if (!p) continue;                                        /* başka kullanıcının/sistemin süreci: dokunulmaz */
        PROCESS_MEMORY_COUNTERS a = { sizeof a }, b = { sizeof b };
        if (GetProcessMemoryInfo(p, &a, sizeof a) && a.WorkingSetSize >= MIN_TRIM_BYTES && EmptyWorkingSet(p) &&
            GetProcessMemoryInfo(p, &b, sizeof b) && a.WorkingSetSize > b.WorkingSetSize)
            freed += a.WorkingSetSize - b.WorkingSetSize;
        CloseHandle(p);
    }
    CloseHandle(snap);
    return freed;
}

static void SaveStats(ULONGLONG freed) {
    HKEY k; FILETIME ft; DWORD mb = (DWORD)(freed >> 20), tot = 0, sz = sizeof tot;
    if (RegCreateKeyExW(HKEY_CURRENT_USER, STATS_KEY, 0, NULL, 0, KEY_READ | KEY_WRITE, NULL, &k, NULL)) return;
    RegQueryValueExW(k, L"TotalFreedMB", NULL, NULL, (BYTE *)&tot, &sz); tot += mb;
    GetSystemTimeAsFileTime(&ft);
    RegSetValueExW(k, L"LastRun", 0, REG_QWORD, (BYTE *)&ft, sizeof ft);
    RegSetValueExW(k, L"LastFreedMB", 0, REG_DWORD, (BYTE *)&mb, sizeof mb);
    RegSetValueExW(k, L"TotalFreedMB", 0, REG_DWORD, (BYTE *)&tot, sizeof tot);
    RegCloseKey(k);
}

static void SignalSystemClean(void) {
    HANDLE e = OpenEventW(EVENT_MODIFY_STATE, FALSE, EVENT_NAME);
    if (e) { SetEvent(e); CloseHandle(e); }
}

/* ------------------------------------------------------------------ arka plan modları */
static LRESULT CALLBACK HiddenProc(HWND w, UINT m, WPARAM wp, LPARAM lp) {
    switch (m) {
    case WM_TIMER: { ULONGLONG f = UserClean(FALSE); if (f) SaveStats(f); return 0; }
    case WM_QUERYENDSESSION: return TRUE;                    /* kapanışı asla engelleme */
    case WM_ENDSESSION: if (wp) PostQuitMessage(0); return 0;
    case WM_DESTROY: PostQuitMessage(0); return 0;
    }
    return DefWindowProcW(w, m, wp, lp);
}

static int RunUser(HINSTANCE h) {
    HANDLE mx = CreateMutexW(NULL, TRUE, L"Local\\ExodusMemoryUser");      /* oturum başına tek kopya */
    if (GetLastError() == ERROR_ALREADY_EXISTS) return 0;
    WNDCLASSW wc = { 0 }; wc.lpfnWndProc = HiddenProc; wc.hInstance = h; wc.lpszClassName = L"ExodusMemoryAgent";
    RegisterClassW(&wc);
    /* görünmez üst düzey pencere: kapanış/oturum kapatma iletilerini alır */
    HWND w = CreateWindowExW(0, wc.lpszClassName, L"ExodusOS Memory", WS_OVERLAPPED, 0, 0, 0, 0, NULL, NULL, h, NULL);
    if (!w) return 1;
    SetProcessShutdownParameters(0x100, SHUTDOWN_NORETRY);
    SetTimer(w, 1, INTERVAL_MS, NULL);
    MSG msg; while (GetMessageW(&msg, NULL, 0, 0) > 0) DispatchMessageW(&msg);
    CloseHandle(mx); return 0;
}

static int RunSystem(void) {
    HANDLE mx = CreateMutexW(NULL, TRUE, L"Global\\ExodusMemorySystem");
    if (GetLastError() == ERROR_ALREADY_EXISTS) return 0;
    /* kullanıcılar "Şimdi temizle" sinyali gönderebilsin (yalnız sinyal; başka yetki yok) */
    SECURITY_ATTRIBUTES sa = { sizeof sa, NULL, FALSE };
    ConvertStringSecurityDescriptorToSecurityDescriptorW(L"D:(A;;GA;;;SY)(A;;0x100002;;;IU)(A;;0x100002;;;BU)",
                                                         SDDL_REVISION_1, &sa.lpSecurityDescriptor, NULL);
    HANDLE ev = CreateEventW(&sa, FALSE, FALSE, EVENT_NAME);
    for (;;) { WaitForSingleObject(ev, INTERVAL_MS); SystemClean(); }   /* sistem kapanınca süreç sonlanır */
    CloseHandle(mx); return 0;
}

/* ------------------------------------------------------------------ uygulama penceresi */
#define WIN_W 520
#define WIN_H 400
static HICON g_logo; static BOOL g_tr; static HWND g_main;
static RECT g_btnClean, g_btnSettings; static int g_hot = 0;
static wchar_t g_msg[160] = L"";
static COLORREF C_BG = RGB(0x0B, 0x08, 0x16), C_CARD = RGB(0x17, 0x12, 0x26), C_LINE = RGB(0x3C, 0x38, 0x50),
                C_TEXT = RGB(0xF4, 0xF0, 0xFF), C_MUTED = RGB(0x9C, 0x96, 0xB4), C_VIOLET = RGB(0x8A, 0x02, 0xF9),
                C_MAGENTA = RGB(0xC8, 0x28, 0xFF), C_TRACK = RGB(0x2A, 0x20, 0x44);
#define T(tr, en) (g_tr ? (tr) : (en))

static void FillRound(HDC dc, RECT r, int rad, COLORREF fill, COLORREF edge) {
    HBRUSH b = CreateSolidBrush(fill); HPEN p = CreatePen(PS_SOLID, 1, edge);
    HGDIOBJ ob = SelectObject(dc, b), op = SelectObject(dc, p);
    RoundRect(dc, r.left, r.top, r.right, r.bottom, rad, rad);
    SelectObject(dc, ob); SelectObject(dc, op); DeleteObject(b); DeleteObject(p);
}
static HFONT Font(int px, int weight) {
    return CreateFontW(-px, 0, 0, 0, weight, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
}
static void Text(HDC dc, const wchar_t *s, int x, int y, int w, int h, HFONT f, COLORREF c, UINT fmt) {
    RECT r = { x, y, x + w, y + h }; HGDIOBJ o = SelectObject(dc, f); SetTextColor(dc, c);
    DrawTextW(dc, s, -1, &r, fmt | DT_NOPREFIX); SelectObject(dc, o);
}
static void FmtGB(wchar_t *out, ULONGLONG b) {
    ULONGLONG t = (b * 10 + (1ull << 29)) >> 30;                    /* 0,1 GB hassasiyet */
    wsprintfW(out, g_tr ? L"%u,%u GB" : L"%u.%u GB", (UINT)(t / 10), (UINT)(t % 10));
}

static void Paint(HWND w, HDC dc) {
    RECT rc; GetClientRect(w, &rc);
    HBRUSH bg = CreateSolidBrush(C_BG); FillRect(dc, &rc, bg); DeleteObject(bg);
    SetBkMode(dc, TRANSPARENT);
    HFONT fTitle = Font(24, FW_SEMIBOLD), fSub = Font(14, FW_NORMAL), fBig = Font(30, FW_SEMIBOLD),
          fBody = Font(15, FW_NORMAL), fBtn = Font(15, FW_SEMIBOLD), fSmall = Font(13, FW_NORMAL);
    int W = rc.right;
    DrawIconEx(dc, 28, 24, g_logo, 64, 64, 0, NULL, DI_NORMAL);
    Text(dc, L"ExodusOS Memory", 108, 30, W - 130, 32, fTitle, C_TEXT, DT_SINGLELINE);
    Text(dc, T(L"Otomatik bellek iyileştirme", L"Automatic memory optimization"), 108, 62, W - 130, 22, fSub, C_MUTED, DT_SINGLELINE);

    /* bellek kartı */
    RECT card = { 24, 108, W - 24, 214 }; FillRound(dc, card, 16, C_CARD, C_LINE);
    MEMORYSTATUSEX m = { sizeof m }; GlobalMemoryStatusEx(&m);
    wchar_t used[32], tot[32], big[96];
    FmtGB(used, m.ullTotalPhys - m.ullAvailPhys); FmtGB(tot, m.ullTotalPhys);
    Text(dc, T(L"Bellek kullanımı", L"Memory in use"), 44, 120, 300, 20, fSmall, C_MUTED, DT_SINGLELINE);
    wsprintfW(big, L"%s / %s", used, tot);
    Text(dc, big, 44, 138, 320, 40, fBig, C_TEXT, DT_SINGLELINE);
    wchar_t pct[16]; wsprintfW(pct, L"%%%u", (UINT)m.dwMemoryLoad); if (!g_tr) wsprintfW(pct, L"%u%%", (UINT)m.dwMemoryLoad);
    Text(dc, pct, W - 160, 140, 116, 40, fBig, C_MAGENTA, DT_SINGLELINE | DT_RIGHT);
    RECT bar = { 44, 186, W - 44, 196 }; FillRound(dc, bar, 10, C_TRACK, C_TRACK);
    RECT fill = bar; fill.right = bar.left + (LONG)((bar.right - bar.left) * m.dwMemoryLoad / 100);
    if (fill.right - fill.left > 10) FillRound(dc, fill, 10, m.dwMemoryLoad >= 80 ? C_MAGENTA : C_VIOLET, m.dwMemoryLoad >= 80 ? C_MAGENTA : C_VIOLET);

    /* durum satırları */
    HANDLE mx = OpenMutexW(SYNCHRONIZE, FALSE, L"Local\\ExodusMemoryUser"); BOOL on = mx != NULL; if (mx) CloseHandle(mx);
    wchar_t line[192];
    wsprintfW(line, L"%s  %s", T(L"Otomatik temizlik:", L"Automatic cleanup:"),
              on ? T(L"Açık · 3 dakikada bir, bildirimsiz", L"On · every 3 minutes, silently")
                 : T(L"Kapalı (Toolbox > Ayarlar'dan açılır)", L"Off (turn on in Toolbox > Settings)"));
    Text(dc, line, 28, 230, W - 56, 22, fBody, on ? C_TEXT : C_MAGENTA, DT_SINGLELINE | DT_END_ELLIPSIS);

    HKEY k; DWORD last = 0, total = 0, sz; ULONGLONG ft = 0; BOOL have = FALSE;
    if (!RegOpenKeyExW(HKEY_CURRENT_USER, STATS_KEY, 0, KEY_READ, &k)) {
        sz = sizeof ft; have = !RegQueryValueExW(k, L"LastRun", NULL, NULL, (BYTE *)&ft, &sz);
        sz = sizeof last; RegQueryValueExW(k, L"LastFreedMB", NULL, NULL, (BYTE *)&last, &sz);
        sz = sizeof total; RegQueryValueExW(k, L"TotalFreedMB", NULL, NULL, (BYTE *)&total, &sz);
        RegCloseKey(k);
    }
    if (have) {
        FILETIME u, l; CopyMemory(&u, &ft, sizeof u); SYSTEMTIME st; FileTimeToLocalFileTime(&u, &l); FileTimeToSystemTime(&l, &st);
        wsprintfW(line, T(L"Son temizlik:  %02u:%02u · %u MB boşaltıldı · toplam %u MB", L"Last cleanup:  %02u:%02u · %u MB freed · %u MB in total"),
                  st.wHour, st.wMinute, last, total);
    } else lstrcpyW(line, T(L"Son temizlik:  henüz yok (bellek %50'yi geçince başlar)", L"Last cleanup:  none yet (starts when memory passes 50%)"));
    Text(dc, line, 28, 256, W - 56, 22, fBody, C_MUTED, DT_SINGLELINE | DT_END_ELLIPSIS);
    Text(dc, T(L"Öndeki pencereye ve oyunlara dokunmaz.", L"Never touches the app in front or games."), 28, 280, W - 56, 20, fSmall, C_MUTED, DT_SINGLELINE);

    /* düğmeler */
    g_btnClean = (RECT){ 24, WIN_H - 66, 24 + 190, WIN_H - 24 };
    g_btnSettings = (RECT){ 224, WIN_H - 66, 224 + 150, WIN_H - 24 };
    FillRound(dc, g_btnClean, 12, g_hot == 1 ? C_MAGENTA : C_VIOLET, g_hot == 1 ? C_MAGENTA : C_VIOLET);
    Text(dc, T(L"Şimdi temizle", L"Clean now"), g_btnClean.left, g_btnClean.top, 190, 42, fBtn, RGB(255, 255, 255), DT_SINGLELINE | DT_CENTER | DT_VCENTER);
    FillRound(dc, g_btnSettings, 12, g_hot == 2 ? RGB(0x24, 0x1A, 0x3D) : C_CARD, g_hot == 2 ? C_VIOLET : C_LINE);
    Text(dc, T(L"Ayarlar", L"Settings"), g_btnSettings.left, g_btnSettings.top, 150, 42, fBtn, C_TEXT, DT_SINGLELINE | DT_CENTER | DT_VCENTER);
    if (g_msg[0]) Text(dc, g_msg, 388, WIN_H - 66, W - 400, 42, fSmall, C_MAGENTA, DT_SINGLELINE | DT_VCENTER | DT_END_ELLIPSIS);

    DeleteObject(fTitle); DeleteObject(fSub); DeleteObject(fBig); DeleteObject(fBody); DeleteObject(fBtn); DeleteObject(fSmall);
}

static void CleanNow(HWND w) {
    MEMORYSTATUSEX a = { sizeof a }, b = { sizeof b };
    SetCursor(LoadCursor(NULL, IDC_WAIT));
    GlobalMemoryStatusEx(&a);
    SignalSystemClean();
    ULONGLONG f = UserClean(TRUE);
    Sleep(600);
    GlobalMemoryStatusEx(&b);
    ULONGLONG gain = b.ullAvailPhys > a.ullAvailPhys ? b.ullAvailPhys - a.ullAvailPhys : 0;
    if (f > gain) gain = f;
    SaveStats(gain);
    wsprintfW(g_msg, T(L"✓ %u MB boşaltıldı", L"✓ %u MB freed"), (UINT)(gain >> 20));
    InvalidateRect(w, NULL, FALSE);
}

static LRESULT CALLBACK MainProc(HWND w, UINT m, WPARAM wp, LPARAM lp) {
    switch (m) {
    case WM_CREATE: SetTimer(w, 1, 1000, NULL); return 0;
    case WM_TIMER: InvalidateRect(w, NULL, FALSE); return 0;
    case WM_ERASEBKGND: return 1;
    case WM_PAINT: {
        PAINTSTRUCT ps; HDC dc = BeginPaint(w, &ps); RECT rc; GetClientRect(w, &rc);
        HDC mem = CreateCompatibleDC(dc); HBITMAP bmp = CreateCompatibleBitmap(dc, rc.right, rc.bottom);
        HGDIOBJ ob = SelectObject(mem, bmp); Paint(w, mem);
        BitBlt(dc, 0, 0, rc.right, rc.bottom, mem, 0, 0, SRCCOPY);
        SelectObject(mem, ob); DeleteObject(bmp); DeleteDC(mem); EndPaint(w, &ps); return 0;
    }
    case WM_MOUSEMOVE: {
        POINT p = { (short)LOWORD(lp), (short)HIWORD(lp) };
        int hot = PtInRect(&g_btnClean, p) ? 1 : PtInRect(&g_btnSettings, p) ? 2 : 0;
        if (hot != g_hot) { g_hot = hot; InvalidateRect(w, NULL, FALSE); }
        TRACKMOUSEEVENT t = { sizeof t, TME_LEAVE, w, 0 }; TrackMouseEvent(&t); return 0;
    }
    case WM_MOUSELEAVE: if (g_hot) { g_hot = 0; InvalidateRect(w, NULL, FALSE); } return 0;
    case WM_SETCURSOR: if (g_hot) { SetCursor(LoadCursor(NULL, IDC_HAND)); return TRUE; } break;
    case WM_LBUTTONUP: {
        POINT p = { (short)LOWORD(lp), (short)HIWORD(lp) };
        if (PtInRect(&g_btnClean, p)) CleanNow(w);
        else if (PtInRect(&g_btnSettings, p)) {
            wchar_t exe[MAX_PATH]; GetModuleFileNameW(NULL, exe, MAX_PATH); PathRemoveFileSpecW(exe);
            lstrcatW(exe, L"\\ExodusToolbox.exe"); ShellExecuteW(w, NULL, exe, NULL, NULL, SW_SHOWNORMAL);
        }
        return 0;
    }
    case WM_DESTROY: PostQuitMessage(0); return 0;
    }
    return DefWindowProcW(w, m, wp, lp);
}

static int RunWindow(HINSTANCE h) {
    HWND old = FindWindowW(L"ExodusMemoryWindow", NULL);
    if (old) { if (IsIconic(old)) ShowWindow(old, SW_RESTORE); SetForegroundWindow(old); return 0; }
    g_tr = PRIMARYLANGID(GetUserDefaultUILanguage()) == LANG_TURKISH;
    g_logo = (HICON)LoadImageW(h, MAKEINTRESOURCEW(1), IMAGE_ICON, 64, 64, 0);
    WNDCLASSW wc = { 0 }; wc.lpfnWndProc = MainProc; wc.hInstance = h; wc.lpszClassName = L"ExodusMemoryWindow";
    wc.hCursor = LoadCursor(NULL, IDC_ARROW); wc.hIcon = LoadIconW(h, MAKEINTRESOURCEW(1));
    RegisterClassW(&wc);
    DWORD style = WS_OVERLAPPED | WS_CAPTION | WS_SYSMENU | WS_MINIMIZEBOX;
    RECT r = { 0, 0, WIN_W, WIN_H }; AdjustWindowRect(&r, style, FALSE);
    RECT wa; SystemParametersInfoW(SPI_GETWORKAREA, 0, &wa, 0);
    int ww = r.right - r.left, wh = r.bottom - r.top;
    g_main = CreateWindowExW(0, wc.lpszClassName, L"ExodusOS Memory", style,
                             wa.left + (wa.right - wa.left - ww) / 2, wa.top + (wa.bottom - wa.top - wh) / 2, ww, wh, NULL, NULL, h, NULL);
    BOOL dark = TRUE; DwmSetWindowAttribute(g_main, 20, &dark, sizeof dark);      /* koyu başlık çubuğu */
    ShowWindow(g_main, SW_SHOW); UpdateWindow(g_main);
    MSG msg; while (GetMessageW(&msg, NULL, 0, 0) > 0) { TranslateMessage(&msg); DispatchMessageW(&msg); }
    return 0;
}

int WINAPI wWinMain(HINSTANCE h, HINSTANCE p, LPWSTR a, int s) {
    if (wcsstr(a, L"/system") || wcsstr(a, L"/user") || wcsstr(a, L"/once")) {
        SetPriorityClass(GetCurrentProcess(), IDLE_PRIORITY_CLASS);
        SetProcessWorkingSetSize(GetCurrentProcess(), (SIZE_T)-1, (SIZE_T)-1);   /* kendi belleğini de küçük tut */
        if (wcsstr(a, L"/system")) return RunSystem();
        if (wcsstr(a, L"/user")) return RunUser(h);
        SystemClean(); SaveStats(UserClean(TRUE)); return 0;
    }
    return RunWindow(h);
}
