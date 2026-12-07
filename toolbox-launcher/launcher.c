/* ExodusOS Toolbox başlatıcısı.
 * 1) Toolbox zaten açıksa yenisini başlatmaz, açık pencereyi öne getirir (birden çok tıklama = tek pencere).
 * 2) Kullanıcının "\ExodusOS\Toolbox_<kullanıcı>" görevi varsa onu çalıştırır: Toolbox onay penceresi olmadan yönetici açılır.
 *    Görev yoksa kendini yönetici olarak (/elevated) yeniden başlatır (onay penceresi bir kez çıkar).
 * 3) Toolbox penceresi gelene kadar hemen küçük bir "açılıyor" ekranı gösterir; pencere gelince onu öne getirip kapanır.
 * 4) /elevated: Toolbox'ı konsol penceresi olmadan başlatır.
 * 5) /page:update: Toolbox'ı Güncelleme sayfasında açar (bildirimden). */
#include <windows.h>
#include <shellapi.h>
#include <shlwapi.h>

#define SPLASH_CLASS L"ExodusToolboxSplash"
#define SPLASH_W 360
#define SPLASH_H 132
#define TIMEOUT_MS 120000

static HWND g_found;
static HICON g_icon;
static const wchar_t *g_text;
static DWORD g_start;
static wchar_t g_cmd[2048], g_self[MAX_PATH], g_dir[MAX_PATH];
#define WM_LAUNCH (WM_APP + 1)

static DWORD RunHidden(wchar_t *cmd, const wchar_t *dir, BOOL wait) {
    STARTUPINFOW si = { sizeof si }; PROCESS_INFORMATION pi; DWORD code = 1;
    si.dwFlags = STARTF_USESHOWWINDOW; si.wShowWindow = SW_HIDE;
    if (!CreateProcessW(NULL, cmd, NULL, NULL, FALSE, CREATE_NO_WINDOW, NULL, dir, &si, &pi)) return (DWORD)-1;
    if (wait) { WaitForSingleObject(pi.hProcess, 15000); GetExitCodeProcess(pi.hProcess, &code); } else code = 0;
    CloseHandle(pi.hThread); CloseHandle(pi.hProcess); return code;
}

/* Toolbox'ın WPF penceresi: başlık "ExodusOS Toolbox", sınıf "HwndWrapper[...]" */
static BOOL CALLBACK FindToolbox(HWND w, LPARAM l) {
    wchar_t t[64], c[64];
    if (!IsWindowVisible(w)) return TRUE;
    if (!GetWindowTextW(w, t, 64) || lstrcmpW(t, L"ExodusOS Toolbox")) return TRUE;
    if (!GetClassNameW(w, c, 64) || wcsncmp(c, L"HwndWrapper", 11)) return TRUE;
    g_found = w; return FALSE;
}

static HWND ToolboxWindow(void) { g_found = NULL; EnumWindows(FindToolbox, 0); return g_found; }

static void Activate(HWND w) {
    if (IsIconic(w)) ShowWindow(w, SW_RESTORE);
    SetForegroundWindow(w);
}

static DWORD WINAPI LaunchThread(LPVOID w) {
    DWORD r = RunHidden(g_cmd, g_dir, TRUE);
    PostMessageW((HWND)w, WM_LAUNCH, r, 0); return 0;
}

static LRESULT CALLBACK SplashProc(HWND w, UINT m, WPARAM wp, LPARAM lp) {
    switch (m) {
    case WM_TIMER: {
        HWND tb = ToolboxWindow();
        if (tb) { Activate(tb); DestroyWindow(w); }
        else if (GetTickCount() - g_start > TIMEOUT_MS) DestroyWindow(w);
        else InvalidateRect(w, NULL, FALSE);
        return 0;
    }
    case WM_PAINT: {
        PAINTSTRUCT ps; HDC dc = BeginPaint(w, &ps); RECT r; GetClientRect(w, &r);
        HBRUSH bg = CreateSolidBrush(RGB(0x12, 0x0C, 0x22)); FillRect(dc, &r, bg); DeleteObject(bg);
        HBRUSH edge = CreateSolidBrush(RGB(0x7C, 0x3A, 0xED)); FrameRect(dc, &r, edge); DeleteObject(edge);
        DrawIconEx(dc, 28, (SPLASH_H - 48) / 2, g_icon, 48, 48, 0, NULL, DI_NORMAL);
        SetBkMode(dc, TRANSPARENT);
        HFONT big = CreateFontW(-20, 0, 0, 0, FW_SEMIBOLD, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
        HFONT small = CreateFontW(-14, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, CLEARTYPE_QUALITY, 0, L"Segoe UI");
        HGDIOBJ old = SelectObject(dc, big); SetTextColor(dc, RGB(0xF4, 0xF0, 0xFF));
        RECT t1 = { 92, 38, SPLASH_W - 16, 66 }; DrawTextW(dc, L"ExodusOS Toolbox", -1, &t1, DT_SINGLELINE | DT_VCENTER);
        SelectObject(dc, small); SetTextColor(dc, RGB(0xB8, 0xA8, 0xE0));
        RECT t2 = { 92, 68, SPLASH_W - 16, 92 }; DrawTextW(dc, g_text, -1, &t2, DT_SINGLELINE | DT_VCENTER);
        /* ilerleme çubuğu: kayan parça */
        RECT bar = { 92, 98, SPLASH_W - 28, 101 };
        HBRUSH track = CreateSolidBrush(RGB(0x2A, 0x20, 0x44)); FillRect(dc, &bar, track); DeleteObject(track);
        int bw = (bar.right - bar.left), seg = bw / 3, pos = (int)((GetTickCount() / 6) % (bw + seg)) - seg;
        RECT s = { bar.left + (pos < 0 ? 0 : pos), bar.top, bar.left + (pos + seg > bw ? bw : pos + seg), bar.bottom };
        HBRUSH acc = CreateSolidBrush(RGB(0xA8, 0x55, 0xF7)); if (s.right > s.left) FillRect(dc, &s, acc); DeleteObject(acc);
        SelectObject(dc, old); DeleteObject(big); DeleteObject(small);
        EndPaint(w, &ps); return 0;
    }
    case WM_LAUNCH:   /* wp = görev çalıştırma sonucu (arka iş parçacığından) */
        /* görev çalıştıysa onay penceresi yok; yoksa bir kez onayla yönetici olarak başlat */
        if (wp != 0 &&
            (INT_PTR)ShellExecuteW(w, L"runas", g_self, L"/elevated", g_dir, SW_HIDE) <= 32) { DestroyWindow(w); return 0; }
        g_start = GetTickCount();
        return 0;
    case WM_DESTROY: PostQuitMessage(0); return 0;
    }
    return DefWindowProcW(w, m, wp, lp);
}

static void Splash(HINSTANCE h) {
    BOOL tr = PRIMARYLANGID(GetUserDefaultUILanguage()) == LANG_TURKISH;
    g_text = tr ? L"Açılıyor, lütfen bekleyin..." : L"Starting, please wait...";
    g_icon = (HICON)LoadImageW(h, MAKEINTRESOURCEW(1), IMAGE_ICON, 48, 48, 0);
    WNDCLASSW wc = { 0 }; wc.lpfnWndProc = SplashProc; wc.hInstance = h; wc.lpszClassName = SPLASH_CLASS;
    wc.hCursor = LoadCursor(NULL, IDC_APPSTARTING); wc.hIcon = g_icon; RegisterClassW(&wc);
    RECT wa; SystemParametersInfoW(SPI_GETWORKAREA, 0, &wa, 0);
    HWND w = CreateWindowExW(WS_EX_TOOLWINDOW | WS_EX_TOPMOST, SPLASH_CLASS, L"ExodusOS Toolbox", WS_POPUP,
                             wa.left + (wa.right - wa.left - SPLASH_W) / 2, wa.top + (wa.bottom - wa.top - SPLASH_H) / 2,
                             SPLASH_W, SPLASH_H, NULL, NULL, h, NULL);
    HRGN rg = CreateRoundRectRgn(0, 0, SPLASH_W + 1, SPLASH_H + 1, 16, 16); SetWindowRgn(w, rg, FALSE);
    g_start = GetTickCount();
    ShowWindow(w, SW_SHOW); SetForegroundWindow(w); UpdateWindow(w);
    SetTimer(w, 1, 40, NULL);
    HANDLE th = CreateThread(NULL, 0, LaunchThread, w, 0, NULL);   /* önce ekran görünsün, başlatma arkada */
    if (th) CloseHandle(th); else PostMessageW(w, WM_LAUNCH, RunHidden(g_cmd, g_dir, TRUE), 0);
    MSG msg; while (GetMessageW(&msg, NULL, 0, 0) > 0) { TranslateMessage(&msg); DispatchMessageW(&msg); }
}

/* /page:update (bildirim, exodusos:update): Toolbox açılınca ya da öne gelince o sayfayı açsın */
static void RequestPage(const wchar_t *args) {
    const wchar_t *p = wcsstr(args, L"/page:"); wchar_t path[MAX_PATH]; char page[32]; int i = 0;
    if (!p) return;
    for (p += 6; *p && *p != L' ' && *p != L'"' && i < 31; p++) page[i++] = (char)*p;
    page[i] = 0;
    if (!GetEnvironmentVariableW(L"LOCALAPPDATA", path, MAX_PATH)) return;
    lstrcatW(path, L"\\ExodusOS"); CreateDirectoryW(path, NULL); lstrcatW(path, L"\\toolbox-page.txt");
    HANDLE f = CreateFileW(path, GENERIC_WRITE, 0, NULL, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, NULL);
    if (f != INVALID_HANDLE_VALUE) { DWORD w; WriteFile(f, page, i, &w, NULL); CloseHandle(f); }
}

int WINAPI wWinMain(HINSTANCE h, HINSTANCE p, LPWSTR a, int n) {
    wchar_t self[MAX_PATH], dir[MAX_PATH], sys[MAX_PATH], cmd[2048], user[256] = L"";
    GetModuleFileNameW(NULL, self, MAX_PATH); lstrcpyW(dir, self); PathRemoveFileSpecW(dir);
    GetSystemDirectoryW(sys, MAX_PATH);
    if (!wcsstr(a, L"/elevated")) {
        RequestPage(a);
        HWND tb = ToolboxWindow();
        if (tb) { AllowSetForegroundWindow(ASFW_ANY); Activate(tb); return 0; }
        /* başka bir başlatıcı zaten açılış ekranını gösteriyorsa onu öne getir, ikinci kez başlatma */
        HANDLE mx = CreateMutexW(NULL, TRUE, L"Local\\ExodusToolboxLauncher");
        if (GetLastError() == ERROR_ALREADY_EXISTS) {
            HWND sp = FindWindowW(SPLASH_CLASS, NULL); if (sp) SetForegroundWindow(sp);
            return 0;
        }
        AllowSetForegroundWindow(ASFW_ANY);
        GetEnvironmentVariableW(L"USERNAME", user, 256);
        wsprintfW(g_cmd, L"\"%s\\schtasks.exe\" /run /tn \"\\ExodusOS\\Toolbox_%s\"", sys, user);
        lstrcpyW(g_self, self); lstrcpyW(g_dir, dir);
        Splash(h);
        CloseHandle(mx);
        return 0;
    }
    wsprintfW(cmd, L"\"%s\\WindowsPowerShell\\v1.0\\powershell.exe\" -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -Command \"try { . '%s\\ExodusToolbox.ps1' } "
              L"catch { Add-Type -AssemblyName PresentationFramework; [void][Windows.MessageBox]::Show($_.ToString(), 'ExodusOS Toolbox') }\"", sys, dir);
    if (RunHidden(cmd, dir, FALSE) != 0) { MessageBoxW(NULL, L"ExodusOS Toolbox could not start.", L"ExodusOS Toolbox", MB_ICONERROR); return 1; }
    return 0;
}
