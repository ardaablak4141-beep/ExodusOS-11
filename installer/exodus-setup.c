/*
 * ExodusOS Kurulum
 * Windows kurulum ortamında (WinPE, boot.wim) Windows Setup yerine çalışan kurulum sihirbazı.
 *
 * Akış: Dil ve bölge -> Hoş geldin -> Sürüm -> Hesap -> Disk -> Kurulum (diskpart, DISM, bcdboot) -> Bitti
 * Arayüz Türkçe/İngilizce; dil, bölge, klavye ve saat dilimi kurulan sisteme uygulanır.
 * Kurulan sisteme Panther\unattend.xml yazar: hesap hazır gelir, ilk açılış ekranları atlanır.
 *
 * Derleme (Linux): x86_64-w64-mingw32-gcc -O2 -municode -mwindows -static \
 *   -o ExodusSetup.exe exodus-setup.c -lgdiplus -lgdi32 -lcomctl32 -lshlwapi
 */
#ifndef UNICODE
#define UNICODE
#endif
#ifndef _UNICODE
#define _UNICODE
#endif
#define WIN32_LEAN_AND_MEAN
#define _WIN32_WINNT 0x0A00
#include <windows.h>
#include <windowsx.h>
#include <winioctl.h>
#include <shlwapi.h>
#include <stdio.h>
#include <stdlib.h>
#include <wchar.h>

/* ---- GDI+ düz API (C) ---------------------------------------------------- */
typedef struct { UINT32 GdiplusVersion; void *DebugEventCallback; BOOL SuppressBackgroundThread; BOOL SuppressExternalCodecs; } GdiplusStartupInput;
typedef void GpGraphics, GpImage, GpBrush, GpPath, GpPen;
typedef struct { float X, Y; } GpPointF;
WINAPI int GdiplusStartup(ULONG_PTR *, const GdiplusStartupInput *, void *);
WINAPI void GdiplusShutdown(ULONG_PTR);
WINAPI int GdipCreateFromHDC(HDC, GpGraphics **);
WINAPI int GdipDeleteGraphics(GpGraphics *);
WINAPI int GdipSetSmoothingMode(GpGraphics *, int);
WINAPI int GdipSetInterpolationMode(GpGraphics *, int);
WINAPI int GdipSetPixelOffsetMode(GpGraphics *, int);
WINAPI int GdipLoadImageFromFile(const WCHAR *, GpImage **);
WINAPI int GdipGetImageWidth(GpImage *, UINT *);
WINAPI int GdipGetImageHeight(GpImage *, UINT *);
WINAPI int GdipDrawImageRectI(GpGraphics *, GpImage *, INT, INT, INT, INT);
WINAPI int GdipDrawImageRectRectI(GpGraphics *, GpImage *, INT, INT, INT, INT, INT, INT, INT, INT, int, void *, void *, void *);
WINAPI int GdipCreateSolidFill(DWORD, GpBrush **);
WINAPI int GdipCreateLineBrushI(const POINT *, const POINT *, DWORD, DWORD, int, GpBrush **);
WINAPI int GdipDeleteBrush(GpBrush *);
WINAPI int GdipCreatePath(int, GpPath **);
WINAPI int GdipDeletePath(GpPath *);
WINAPI int GdipAddPathArcI(GpPath *, INT, INT, INT, INT, float, float);
WINAPI int GdipClosePathFigure(GpPath *);
WINAPI int GdipFillPath(GpGraphics *, GpBrush *, GpPath *);
WINAPI int GdipDrawPath(GpGraphics *, GpPen *, GpPath *);
WINAPI int GdipCreatePen1(DWORD, float, int, GpPen **);
WINAPI int GdipDeletePen(GpPen *);
WINAPI int GdipFillEllipseI(GpGraphics *, GpBrush *, INT, INT, INT, INT);
WINAPI int GdipFillRectangleI(GpGraphics *, GpBrush *, INT, INT, INT, INT);

/* ---- Renkler (branding/tokens.json) -------------------------------------- */
#define ARGB(a, r, g, b) ((DWORD)(((a) << 24) | ((r) << 16) | ((g) << 8) | (b)))
#define C_VOID    RGB(0x07, 0x05, 0x0E)
#define C_CARD    RGB(0x12, 0x0F, 0x1C)
#define C_FIELD   RGB(0x1E, 0x1A, 0x2C)
#define C_LINE    RGB(0x3C, 0x38, 0x50)
#define C_SILVER  RGB(0xF0, 0xF0, 0xF0)
#define C_STEEL   RGB(0xC4, 0xC3, 0xC6)
#define C_MUTED   RGB(0x8E, 0x8A, 0x9E)
#define C_VIOLET  RGB(0x8A, 0x02, 0xF9)
#define C_MAGENTA RGB(0xC8, 0x28, 0xFF)
#define C_WARN    RGB(0xFF, 0xB5, 0x47)
#define C_ERR     RGB(0xFF, 0x6B, 0x81)

/* ---- Sabitler ------------------------------------------------------------ */
enum { P_LANG, P_WELCOME, P_MODE, P_ACCOUNT, P_DISK, P_INSTALL, P_DONE, P_ERROR };
enum { ID_NEXT = 100, ID_BACK, ID_SHUTDOWN, ID_USER, ID_PASS, ID_PASS2, ID_PC, ID_DISKS, ID_CONFIRM, ID_RETRY, ID_MODE_LITE, ID_MODE_SUPER,
       ID_CB_LANG, ID_CB_REGION, ID_CB_KB, ID_CB_TZ };
#define WM_PROGRESS (WM_APP + 1)
#define WM_FINISHED (WM_APP + 2)
#define CARD_W 780
#define CARD_H 540
#define MIN_DISK_GB 30

typedef struct { int number; ULONGLONG size; WCHAR model[128]; WCHAR bus[16]; BOOL removable; } DiskInfo;

static HINSTANCE g_inst;
static HWND g_modeLite, g_modeSuper, g_wnd, g_next, g_back, g_shutdown, g_user, g_pass, g_pass2, g_pc, g_disks, g_confirm;
static HFONT g_fTitle, g_fSub, g_fBody, g_fSmall, g_fBtn, g_fBig;
static HBRUSH g_brCard, g_brField;
static GpImage *g_bg, *g_logo, *g_mark;
static int g_page = P_LANG, g_progress = 0, g_countdown = 10;
static WCHAR g_status[256] = L"", g_error[1024] = L"", g_hint[256] = L"";
static WCHAR g_edition[64] = L"ExodusOS 11";
static WCHAR g_media[MAX_PATH] = L"", g_image[MAX_PATH] = L"";
static WCHAR g_dir[MAX_PATH];  /* X:\Windows\System32\ExodusOS */
static DiskInfo g_diskList[16];
static int g_diskCount = 0;
static BOOL g_uefi = TRUE;
static BOOL g_confirmed = FALSE;
static int g_mode = 0;          /* 0 = Lite (Defender ile), 1 = Superlite */
static int g_imageCount = 1;
static RECT g_card;
static WCHAR g_logPath[MAX_PATH] = L"X:\\ExodusSetup.log";

/* ---- Dil ve bölge -------------------------------------------------------- */
#include "locales.h"
static BOOL g_en = FALSE;                 /* arayüz dili: FALSE Türkçe, TRUE İngilizce */
#define T(tr, en) (g_en ? (en) : (tr))
static HWND g_cbLang, g_cbRegion, g_cbKb, g_cbTz;
static int g_selLang = 0, g_selRegion = 0, g_selKb = 0, g_selTz = 0;
static WCHAR g_imgLang[24] = L"tr-TR";    /* kurulum imajındaki görüntü dili (image-lang.txt) */

/* ---- Günlük -------------------------------------------------------------- */
static void Log(const WCHAR *fmt, ...) {
    WCHAR buf[2048]; va_list ap; va_start(ap, fmt); _vsnwprintf(buf, 2047, fmt, ap); va_end(ap); buf[2047] = 0;
    FILE *f = _wfopen(g_logPath, L"a, ccs=UTF-8");
    if (f) { SYSTEMTIME t; GetLocalTime(&t); fwprintf(f, L"[%02d:%02d:%02d] %ls\n", t.wHour, t.wMinute, t.wSecond, buf); fclose(f); }
}

/* ---- Çizim yardımcıları -------------------------------------------------- */
static HFONT MakeFont(int px, int weight) {
    return CreateFontW(-px, 0, 0, 0, weight, 0, 0, 0, DEFAULT_CHARSET, OUT_DEFAULT_PRECIS, CLIP_DEFAULT_PRECIS,
                       CLEARTYPE_QUALITY, DEFAULT_PITCH, L"Segoe UI");
}

static void RoundRectPath(GpPath *p, int x, int y, int w, int h, int r) {
    int d = r * 2;
    GdipAddPathArcI(p, x, y, d, d, 180, 90);
    GdipAddPathArcI(p, x + w - d, y, d, d, 270, 90);
    GdipAddPathArcI(p, x + w - d, y + h - d, d, d, 0, 90);
    GdipAddPathArcI(p, x, y + h - d, d, d, 90, 90);
    GdipClosePathFigure(p);
}

static void FillRound(GpGraphics *g, int x, int y, int w, int h, int r, DWORD argb) {
    GpPath *p; GpBrush *b;
    GdipCreatePath(0, &p); RoundRectPath(p, x, y, w, h, r);
    GdipCreateSolidFill(argb, &b); GdipFillPath(g, b, p);
    GdipDeleteBrush(b); GdipDeletePath(p);
}

static void FillRoundGradient(GpGraphics *g, int x, int y, int w, int h, int r, DWORD a1, DWORD a2) {
    GpPath *p; GpBrush *b; POINT p1 = {x, y}, p2 = {x + w, y + h};
    GdipCreatePath(0, &p); RoundRectPath(p, x, y, w, h, r);
    GdipCreateLineBrushI(&p1, &p2, a1, a2, 0, &b); GdipFillPath(g, b, p);
    GdipDeleteBrush(b); GdipDeletePath(p);
}

static void StrokeRound(GpGraphics *g, int x, int y, int w, int h, int r, DWORD argb, float width) {
    GpPath *p; GpPen *pen;
    GdipCreatePath(0, &p); RoundRectPath(p, x, y, w, h, r);
    GdipCreatePen1(argb, width, 2, &pen); GdipDrawPath(g, pen, p);
    GdipDeletePen(pen); GdipDeletePath(p);
}

static void DrawImageCover(GpGraphics *g, GpImage *img, int W, int H) {
    UINT iw, ih; GdipGetImageWidth(img, &iw); GdipGetImageHeight(img, &ih);
    double s = (double)W / iw > (double)H / ih ? (double)W / iw : (double)H / ih;
    int sw = (int)(W / s), sh = (int)(H / s);
    GdipDrawImageRectRectI(g, img, 0, 0, W, H, (iw - sw) / 2, (ih - sh) / 2, sw, sh, 2 /*UnitPixel*/, 0, 0, 0);
}

static void DrawImageFit(GpGraphics *g, GpImage *img, int x, int y, int maxW, int maxH, BOOL center) {
    UINT iw, ih; GdipGetImageWidth(img, &iw); GdipGetImageHeight(img, &ih);
    double s = (double)maxW / iw < (double)maxH / ih ? (double)maxW / iw : (double)maxH / ih;
    int w = (int)(iw * s), h = (int)(ih * s);
    GdipDrawImageRectI(g, img, center ? x + (maxW - w) / 2 : x, y + (maxH - h) / 2, w, h);
}

static void Text(HDC dc, HFONT f, COLORREF c, int x, int y, int w, int h, const WCHAR *s, UINT fmt) {
    RECT r = {x, y, x + w, y + h};
    SelectObject(dc, f); SetTextColor(dc, c); SetBkMode(dc, TRANSPARENT);
    DrawTextW(dc, s, -1, &r, fmt | DT_NOPREFIX);
}

/* ---- Dil / bölge yardımcıları -------------------------------------------- */
static BOOL LangInImage(int i) { return !lstrcmpiW(g_langs[i].tag, g_imgLang); }
static int FindRegion(const WCHAR *tag) {
    for (int i = 0; i < N_REGIONS; i++) if (!lstrcmpiW(g_regions[i].tag, tag)) return i;
    for (int i = 0; i < N_REGIONS; i++) if (!wcsncmp(g_regions[i].tag, tag, 2)) return i;   /* aynı dilin başka bölgesi */
    return 0;
}
static void ApplyKeyboard(void) {
    /* Seçilen düzen kurulum ekranında hemen geçerli olsun: kullanıcı adını kendi klavyesiyle yazar */
    const WCHAR *id = wcschr(g_kbs[g_selKb].id, L':');
    if (!id) return;
    WCHAR klid[9]; lstrcpynW(klid, id + 1, 9);
    HKL h = LoadKeyboardLayoutW(klid, KLF_ACTIVATE | KLF_SETFORPROCESS | KLF_SUBSTITUTE_OK);
    Log(L"Klavye: %ls -> %ls", klid, h ? L"etkin" : L"yüklenemedi");
}
static void SetCombo(HWND cb, int i) { SendMessageW(cb, CB_SETCURSEL, i, 0); }
static void SelectRegion(int r) {
    g_selRegion = r; g_selKb = g_regions[r].kb; g_selTz = g_regions[r].tz;
    SetCombo(g_cbRegion, r); SetCombo(g_cbKb, g_selKb); SetCombo(g_cbTz, g_selTz);
    ApplyKeyboard();
}
static void ApplyUiTexts(void);
static void SelectLang(int i) {
    g_selLang = i;
    g_en = wcsncmp(g_langs[i].tag, L"tr", 2) != 0;
    SetCombo(g_cbLang, i);
    SelectRegion(FindRegion(g_langs[i].tag));
    ApplyUiTexts();
}

/* ---- Diskler ------------------------------------------------------------- */
static void FormatSize(ULONGLONG b, WCHAR *out, int n) {
    double gb = b / 1e9;
    if (gb >= 1000) _snwprintf(out, n, L"%.1f TB", gb / 1000); else _snwprintf(out, n, L"%.0f GB", gb);
}

static int MediaDiskNumber(void) {
    /* Kurulum medyası bir USB diskteyse o disk listelenmez */
    if (!g_media[0]) return -1;
    WCHAR vol[16]; _snwprintf(vol, 16, L"\\\\.\\%c:", g_media[0]);
    HANDLE h = CreateFileW(vol, 0, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
    if (h == INVALID_HANDLE_VALUE) return -1;
    BYTE buf[256]; DWORD got;
    int num = -1;
    if (DeviceIoControl(h, IOCTL_VOLUME_GET_VOLUME_DISK_EXTENTS, NULL, 0, buf, sizeof buf, &got, NULL))
        num = ((VOLUME_DISK_EXTENTS *)buf)->Extents[0].DiskNumber;
    CloseHandle(h);
    return num;
}

static void EnumerateDisks(void) {
    static const WCHAR *busNames[] = {L"?", L"SCSI", L"ATAPI", L"ATA", L"1394", L"SSA", L"Fibre", L"USB", L"RAID",
                                      L"iSCSI", L"SAS", L"SATA", L"SD", L"MMC", L"Virtual", L"Virtual", L"Spaces", L"NVMe"};
    int mediaDisk = MediaDiskNumber();
    g_diskCount = 0;
    for (int i = 0; i < 16 && g_diskCount < 16; i++) {
        if (i == mediaDisk) continue;
        WCHAR path[64]; _snwprintf(path, 64, L"\\\\.\\PhysicalDrive%d", i);
        HANDLE h = CreateFileW(path, 0, FILE_SHARE_READ | FILE_SHARE_WRITE, NULL, OPEN_EXISTING, 0, NULL);
        if (h == INVALID_HANDLE_VALUE) continue;
        DiskInfo *d = &g_diskList[g_diskCount];
        ZeroMemory(d, sizeof *d);
        d->number = i;
        DISK_GEOMETRY_EX geo; DWORD got;
        if (DeviceIoControl(h, IOCTL_DISK_GET_DRIVE_GEOMETRY_EX, NULL, 0, &geo, sizeof geo, &got, NULL))
            d->size = geo.DiskSize.QuadPart;
        STORAGE_PROPERTY_QUERY q = {StorageDeviceProperty, PropertyStandardQuery};
        BYTE buf[1024];
        if (DeviceIoControl(h, IOCTL_STORAGE_QUERY_PROPERTY, &q, sizeof q, buf, sizeof buf, &got, NULL)) {
            STORAGE_DEVICE_DESCRIPTOR *sd = (STORAGE_DEVICE_DESCRIPTOR *)buf;
            char model[200] = "";
            if (sd->VendorIdOffset && sd->VendorIdOffset < got) { strncat(model, (char *)buf + sd->VendorIdOffset, 60); strcat(model, " "); }
            if (sd->ProductIdOffset && sd->ProductIdOffset < got) strncat(model, (char *)buf + sd->ProductIdOffset, 100);
            StrTrimA(model, " ");
            MultiByteToWideChar(CP_ACP, 0, model[0] ? model : "Disk", -1, d->model, 128);
            int bt = sd->BusType < 18 ? sd->BusType : 0;
            lstrcpynW(d->bus, busNames[bt], 16);
            d->removable = sd->RemovableMedia || sd->BusType == BusTypeUsb;
        } else lstrcpyW(d->model, L"Disk");
        CloseHandle(h);
        if (d->size > 0) g_diskCount++;
    }
    SendMessageW(g_disks, LB_RESETCONTENT, 0, 0);
    for (int i = 0; i < g_diskCount; i++) SendMessageW(g_disks, LB_ADDSTRING, 0, (LPARAM)g_diskList[i].model);
    Log(L"%d disk bulundu (medya diski: %d)", g_diskCount, mediaDisk);
}

/* ---- Komut çalıştırma ---------------------------------------------------- */
typedef void (*LineCb)(const char *chunk);

static DWORD RunCmd(const WCHAR *cmdline, LineCb cb) {
    Log(L"> %ls", cmdline);
    SECURITY_ATTRIBUTES sa = {sizeof sa, NULL, TRUE};
    HANDLE rd, wr;
    CreatePipe(&rd, &wr, &sa, 0);
    SetHandleInformation(rd, HANDLE_FLAG_INHERIT, 0);
    STARTUPINFOW si = {sizeof si};
    si.dwFlags = STARTF_USESTDHANDLES | STARTF_USESHOWWINDOW; si.wShowWindow = SW_HIDE;
    si.hStdOutput = wr; si.hStdError = wr; si.hStdInput = GetStdHandle(STD_INPUT_HANDLE);
    PROCESS_INFORMATION pi;
    WCHAR cmd[2048]; lstrcpynW(cmd, cmdline, 2048);
    if (!CreateProcessW(NULL, cmd, NULL, NULL, TRUE, CREATE_NO_WINDOW, NULL, NULL, &si, &pi)) {
        CloseHandle(rd); CloseHandle(wr);
        Log(L"  CreateProcess hatası %lu", GetLastError());
        return (DWORD)-1;
    }
    CloseHandle(wr);
    char buf[4096]; DWORD n;
    FILE *f = _wfopen(g_logPath, L"ab");
    while (ReadFile(rd, buf, sizeof buf - 1, &n, NULL) && n) {
        buf[n] = 0;
        if (f) fwrite(buf, 1, n, f);
        if (cb) cb(buf);
    }
    if (f) fclose(f);
    CloseHandle(rd);
    WaitForSingleObject(pi.hProcess, INFINITE);
    DWORD code = 0; GetExitCodeProcess(pi.hProcess, &code);
    CloseHandle(pi.hProcess); CloseHandle(pi.hThread);
    Log(L"  çıkış kodu %lu", code);
    return code;
}

static void SetProgress(int pct, const WCHAR *status) {
    if (status) lstrcpynW(g_status, status, 256);
    PostMessageW(g_wnd, WM_PROGRESS, pct, 0);
}

/* DISM ilerlemesi: "[====   45.0%   ]" veya Türkçe "%45,0" */
static void DismProgress(const char *s) {
    int best = -1;
    for (const char *p = s; *p; p++) {
        if (*p >= '0' && *p <= '9') {
            int v = 0; const char *q = p;
            while (*q >= '0' && *q <= '9' && v < 1000) v = v * 10 + (*q++ - '0');
            if ((*q == '.' || *q == ',') && q[1] >= '0' && q[1] <= '9' && v <= 100) {
                const char *r = q + 2;
                BOOL pct = (*r == '%') || (p > s && p[-1] == '%');
                if (pct) best = v;
            }
            p = q;
        }
    }
    if (best >= 0) SetProgress(8 + best * 82 / 100, NULL);
}

static BOOL WriteTextFile(const WCHAR *path, const WCHAR *text) {
    FILE *f = _wfopen(path, L"w, ccs=UTF-8");
    if (!f) return FALSE;
    fputws(text, f); fclose(f); return TRUE;
}

static WCHAR FreeLetter(WCHAR start, WCHAR avoid) {
    DWORD used = GetLogicalDrives();
    for (WCHAR c = start; c <= L'Z'; c++)
        if (!(used & (1u << (c - L'A'))) && c != avoid) return c;
    for (WCHAR c = L'H'; c < start; c++)
        if (!(used & (1u << (c - L'A'))) && c != avoid) return c;
    return 0;
}

/* Parola kodlama: base64(UTF-16LE(parola + sonek)) — unattend.xml biçimi */
static void B64(const BYTE *in, int n, WCHAR *out) {
    static const char t[] = "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/";
    int o = 0;
    for (int i = 0; i < n; i += 3) {
        int v = in[i] << 16 | (i + 1 < n ? in[i + 1] << 8 : 0) | (i + 2 < n ? in[i + 2] : 0);
        out[o++] = t[v >> 18 & 63]; out[o++] = t[v >> 12 & 63];
        out[o++] = i + 1 < n ? t[v >> 6 & 63] : '=';
        out[o++] = i + 2 < n ? t[v & 63] : '=';
    }
    out[o] = 0;
}

static void EncodePassword(const WCHAR *pass, const WCHAR *suffix, WCHAR *out) {
    WCHAR tmp[300]; _snwprintf(tmp, 300, L"%ls%ls", pass, suffix);
    B64((const BYTE *)tmp, lstrlenW(tmp) * 2, out);
}

/* ---- Kurulum iş parçacığı ------------------------------------------------ */
static WCHAR g_uUser[64], g_uPass[128], g_uPc[32];
static int g_uDisk;

static BOOL Fail(const WCHAR *msg) {
    lstrcpynW(g_error, msg, 1024);
    Log(L"HATA: %ls", msg);
    PostMessageW(g_wnd, WM_FINISHED, 0, 0);
    return FALSE;
}

static DWORD WINAPI InstallThread(LPVOID arg) {
    (void)arg;
    WCHAR cmd[1024], path[MAX_PATH];
    Log(L"Kurulum başladı: disk %d, %ls, %ls", g_uDisk, g_uefi ? L"UEFI" : L"BIOS", g_image);

    /* 1. Disk */
    SetProgress(2, T(L"Disk hazırlanıyor...", L"Preparing the disk..."));
    WCHAR sys = FreeLetter(L'S', 0), win = FreeLetter(L'W', sys);
    if (!sys || !win) return Fail(T(L"Boş sürücü harfi bulunamadı.", L"No free drive letter was found."));
    WCHAR script[2048];
    if (g_uefi)
        _snwprintf(script, 2048,
            L"select disk %d\nclean\nconvert gpt\n"
            L"create partition efi size=300\nformat quick fs=fat32 label=\"System\"\nassign letter=%c\n"
            L"create partition msr size=16\n"
            L"create partition primary\nformat quick fs=ntfs label=\"ExodusOS\"\nassign letter=%c\nexit\n",
            g_uDisk, sys, win);
    else
        _snwprintf(script, 2048,
            L"select disk %d\nclean\nconvert mbr\n"
            L"create partition primary size=500\nformat quick fs=ntfs label=\"System\"\nactive\nassign letter=%c\n"
            L"create partition primary\nformat quick fs=ntfs label=\"ExodusOS\"\nassign letter=%c\nexit\n",
            g_uDisk, sys, win);
    if (!WriteTextFile(L"X:\\exodus-diskpart.txt", script)) return Fail(T(L"Disk betiği yazılamadı.", L"Could not write the disk script."));
    if (RunCmd(L"diskpart.exe /s X:\\exodus-diskpart.txt", NULL) != 0)
        return Fail(T(L"Disk bölümlenemedi. Disk kullanımda, salt okunur veya arızalı olabilir.", L"The disk could not be partitioned. It may be in use, read-only or faulty."));
    _snwprintf(path, MAX_PATH, L"%c:\\", win);
    if (GetFileAttributesW(path) == INVALID_FILE_ATTRIBUTES) return Fail(T(L"Yeni bölüm bulunamadı.", L"The new partition was not found."));

    /* 2. İmaj */
    SetProgress(8, T(L"ExodusOS dosyaları kopyalanıyor...", L"Copying ExodusOS files..."));
    int index = (g_mode == 1 && g_imageCount > 1) ? 2 : 1;
    Log(L"Sürüm: %ls (imaj %d)", index == 2 ? L"Superlite" : L"Lite", index);
    _snwprintf(cmd, 1024, L"dism.exe /English /Apply-Image /ImageFile:\"%ls\" /Index:%d /ApplyDir:%c:\\ /Compact", g_image, index, win);  /* CompactOS: 2-3 GB daha az disk */
    if (RunCmd(cmd, DismProgress) != 0) return Fail(T(L"Dosyalar kopyalanamadı. Kurulum medyası hasarlı olabilir.", L"Files could not be copied. The installation media may be damaged."));

    /* 2b. Güncel dosyalar (geliştirme): ExodusOS\overlay varsa kurulan sistemin üstüne kopyala */
    WCHAR overlay[MAX_PATH]; _snwprintf(overlay, MAX_PATH, L"%ls\\overlay", g_dir);
    if (GetFileAttributesW(overlay) != INVALID_FILE_ATTRIBUTES) {
        _snwprintf(cmd, 1024, L"xcopy.exe \"%ls\" %c:\\ /E /H /Y /I /Q", overlay, win);
        RunCmd(cmd, NULL);
    }

    /* 3. Önyükleme */
    SetProgress(91, T(L"Başlangıç ayarları yapılıyor...", L"Setting up startup..."));
    _snwprintf(cmd, 1024, L"bcdboot.exe %c:\\Windows /s %c: /f %ls /l %ls", win, sys, g_uefi ? L"UEFI" : L"BIOS", g_imgLang);
    if (RunCmd(cmd, NULL) != 0) return Fail(T(L"Önyükleme kaydı oluşturulamadı.", L"The boot record could not be created."));
    WCHAR store[MAX_PATH];
    if (g_uefi) _snwprintf(store, MAX_PATH, L"%c:\\EFI\\Microsoft\\Boot\\BCD", sys);
    else _snwprintf(store, MAX_PATH, L"%c:\\Boot\\BCD", sys);
    _snwprintf(cmd, 1024, L"bcdedit.exe /store %ls /set {default} description \"ExodusOS 11\"", store);
    RunCmd(cmd, NULL);
    _snwprintf(cmd, 1024, L"bcdedit.exe /store %ls /set {bootmgr} description \"ExodusOS\"", store);
    RunCmd(cmd, NULL);
    /* UEFI önyükleme menüsündeki ad ("Windows Boot Manager" yerine) */
    if (g_uefi) RunCmd(L"bcdedit.exe /set {bootmgr} description \"ExodusOS\"", NULL);

    /* 4. İlk açılış yanıt dosyası */
    SetProgress(96, T(L"Hesabınız hazırlanıyor...", L"Preparing your account..."));
    WCHAR tmplPath[MAX_PATH]; _snwprintf(tmplPath, MAX_PATH, L"%ls\\unattend-template.xml", g_dir);
    FILE *tf = _wfopen(tmplPath, L"r, ccs=UTF-8");
    if (!tf) return Fail(T(L"Yanıt dosyası şablonu bulunamadı.", L"The setup answer template was not found."));
    static WCHAR tmpl[32768], out[40000];
    size_t len = fread(tmpl, sizeof(WCHAR), 32767, tf); tmpl[len] = 0; fclose(tf);
    WCHAR pAcc[600], pAuto[600];
    EncodePassword(g_uPass, L"Password", pAcc);
    EncodePassword(g_uPass, L"Password", pAuto);
    /* {USER} {PC} {PASS_ACC} {PASS_AUTO} yer tutucuları */
    /* Görüntü dili imajda yoksa sistem imaj diliyle kurulur, seçilen dil ilk açılışta indirilir (language.txt) */
    const WCHAR *uiLang = LangInImage(g_selLang) ? g_langs[g_selLang].tag : g_imgLang;
    const WCHAR *region = g_regions[g_selRegion].tag;
    struct { const WCHAR *k, *v; } rep[] = {{L"{USER}", g_uUser}, {L"{PC}", g_uPc}, {L"{PASS_ACC}", pAcc}, {L"{PASS_AUTO}", pAuto},
        {L"{UILANG}", uiLang}, {L"{LOCALE}", region}, {L"{INPUT}", g_kbs[g_selKb].id}, {L"{TZ}", g_tzs[g_selTz].id}};
    Log(L"Dil: %ls (sistem %ls), bölge %ls, klavye %ls, saat dilimi %ls", g_langs[g_selLang].tag, uiLang, region, g_kbs[g_selKb].id, g_tzs[g_selTz].id);
    out[0] = 0;
    for (WCHAR *p = tmpl; *p;) {
        BOOL done = FALSE;
        for (int i = 0; i < (int)(sizeof rep / sizeof *rep); i++) {
            int kl = lstrlenW(rep[i].k);
            if (wcsncmp(p, rep[i].k, kl) == 0) { wcscat(out, rep[i].v); p += kl; done = TRUE; break; }
        }
        if (!done) { int l = lstrlenW(out); out[l] = *p++; out[l + 1] = 0; }
    }
    _snwprintf(path, MAX_PATH, L"%c:\\Windows\\Panther", win);
    CreateDirectoryW(path, NULL);
    _snwprintf(path, MAX_PATH, L"%c:\\Windows\\Panther\\unattend.xml", win);
    if (!WriteTextFile(path, out)) return Fail(T(L"Yanıt dosyası yazılamadı.", L"The setup answer file could not be written."));
    SecureZeroMemory(g_uPass, sizeof g_uPass);
    _snwprintf(path, MAX_PATH, L"%c:\\Windows\\Setup\\Scripts\\language.txt", win);
    if (!LangInImage(g_selLang)) WriteTextFile(path, g_langs[g_selLang].tag); else DeleteFileW(path);

    /* 5. Günlüğü kurulu sisteme kopyala */
    _snwprintf(path, MAX_PATH, L"%c:\\Windows\\Panther\\ExodusSetup.log", win);
    Log(L"Kurulum tamamlandı.");
    CopyFileW(g_logPath, path, FALSE);
    SetProgress(100, T(L"Tamamlandı", L"Done"));
    PostMessageW(g_wnd, WM_FINISHED, 1, 0);
    return 0;
}

/* ---- Sayfalar ------------------------------------------------------------ */
static void Show(HWND h, BOOL on) { ShowWindow(h, on ? SW_SHOW : SW_HIDE); }

static void Layout(void) {
    int x = g_card.left + 56, y = g_card.top, w = CARD_W - 112;
    int by = g_card.bottom - 56 - 44;
    SetWindowPos(g_next, NULL, g_card.right - 56 - 200, by, 200, 44, SWP_NOZORDER);
    SetWindowPos(g_back, NULL, g_card.right - 56 - 200 - 12 - 120, by, 120, 44, SWP_NOZORDER);
    SetWindowPos(g_shutdown, NULL, x, by, 170, 44, SWP_NOZORDER);
    int fy = y + 170, fw = (w - 24) / 2;
    SetWindowPos(g_user,  NULL, x, fy + 26, fw, 36, SWP_NOZORDER);
    SetWindowPos(g_pc,    NULL, x + fw + 24, fy + 26, fw, 36, SWP_NOZORDER);
    SetWindowPos(g_pass,  NULL, x, fy + 26 + 92, fw, 36, SWP_NOZORDER);
    SetWindowPos(g_pass2, NULL, x + fw + 24, fy + 26 + 92, fw, 36, SWP_NOZORDER);
    SetWindowPos(g_disks, NULL, x, y + 160, w, 220, SWP_NOZORDER);
    SetWindowPos(g_confirm, NULL, x, y + 392, w, 28, SWP_NOZORDER);
    int cw = (w - 20) / 2;
    SetWindowPos(g_modeLite,  NULL, x, y + 168, cw, 250, SWP_NOZORDER);
    SetWindowPos(g_modeSuper, NULL, x + cw + 20, y + 168, cw, 250, SWP_NOZORDER);
    /* Dil sayfası: 2x2 seçim kutusu (açılır liste yüksekliği 360) */
    SetWindowPos(g_cbLang,   NULL, x, fy + 26, fw, 360, SWP_NOZORDER);
    SetWindowPos(g_cbRegion, NULL, x + fw + 24, fy + 26, fw, 360, SWP_NOZORDER);
    SetWindowPos(g_cbKb,     NULL, x, fy + 26 + 92, fw, 360, SWP_NOZORDER);
    SetWindowPos(g_cbTz,     NULL, x + fw + 24, fy + 26 + 92, fw, 360, SWP_NOZORDER);
}

static void SetPage(int p) {
    g_page = p; g_hint[0] = 0;
    Show(g_user, p == P_ACCOUNT); Show(g_pass, p == P_ACCOUNT); Show(g_pass2, p == P_ACCOUNT); Show(g_pc, p == P_ACCOUNT);
    Show(g_disks, p == P_DISK); Show(g_confirm, p == P_DISK);
    Show(g_modeLite, p == P_MODE); Show(g_modeSuper, p == P_MODE);
    Show(g_cbLang, p == P_LANG); Show(g_cbRegion, p == P_LANG); Show(g_cbKb, p == P_LANG); Show(g_cbTz, p == P_LANG);
    Show(g_back, p == P_WELCOME || p == P_MODE || p == P_ACCOUNT || p == P_DISK || p == P_ERROR);
    Show(g_shutdown, p == P_LANG || p == P_ERROR);
    Show(g_next, p != P_INSTALL);
    const WCHAR *nt = T(L"Devam", L"Next");
    switch (p) {
        case P_WELCOME: nt = T(L"Kuruluma başla", L"Start installation"); break;
        case P_DISK: nt = T(L"ExodusOS'u kur", L"Install ExodusOS"); break;
        case P_DONE: nt = T(L"Şimdi yeniden başlat", L"Restart now"); break;
        case P_ERROR: nt = T(L"Tekrar dene", L"Try again"); break;
    }
    SetWindowTextW(g_next, nt);
    SetWindowTextW(g_back, p == P_ERROR ? T(L"Başa dön", L"Start over") : T(L"Geri", L"Back"));
    if (p == P_DISK) {
        EnumerateDisks();
        g_confirmed = FALSE;
        if (g_diskCount == 1) SendMessageW(g_disks, LB_SETCURSEL, 0, 0);
    }
    if (p == P_ACCOUNT) SetFocus(g_user); else if (p == P_DISK) SetFocus(g_disks); else if (p == P_LANG) SetFocus(g_cbLang);
    else if (p == P_MODE) SetFocus(g_mode ? g_modeSuper : g_modeLite); else SetFocus(g_next);
    EnableWindow(g_next, p != P_DISK);
    if (p == P_DISK) {
        int sel = (int)SendMessageW(g_disks, LB_GETCURSEL, 0, 0);
        EnableWindow(g_next, sel >= 0 && g_confirmed);
    }
    if (p == P_DONE) { g_countdown = 15; SetTimer(g_wnd, 1, 1000, NULL); }
    InvalidateRect(g_wnd, NULL, FALSE);
}

static BOOL ValidAccount(void) {
    GetWindowTextW(g_user, g_uUser, 64); GetWindowTextW(g_pc, g_uPc, 32);
    WCHAR p2[128]; GetWindowTextW(g_pass, g_uPass, 128); GetWindowTextW(g_pass2, p2, 128);
    StrTrimW(g_uUser, L" "); StrTrimW(g_uPc, L" ");
    if (!g_uUser[0]) { lstrcpyW(g_hint, T(L"Bir kullanıcı adı yazın.", L"Enter a user name.")); return FALSE; }
    if (lstrlenW(g_uUser) > 20) { lstrcpyW(g_hint, T(L"Kullanıcı adı en fazla 20 karakter olabilir.", L"The user name can be at most 20 characters.")); return FALSE; }
    for (WCHAR *c = g_uUser; *c; c++)
        if (wcschr(L"\\/[]:;|=,+*?<>\"@&'%", *c)) { lstrcpyW(g_hint, T(L"Kullanıcı adında \\ / [ ] : ; | = , + * ? < > \" @ & ' % kullanılamaz.", L"The user name cannot contain \\ / [ ] : ; | = , + * ? < > \" @ & ' %")); return FALSE; }
    static const WCHAR *reserved[] = {L"Administrator", L"Guest", L"DefaultAccount", L"WDAGUtilityAccount", L"System", L"Yönetici", L"Konuk"};
    for (int i = 0; i < 7; i++) if (!lstrcmpiW(g_uUser, reserved[i])) { lstrcpyW(g_hint, T(L"Bu kullanıcı adı sisteme ayrılmış, başka bir ad seçin.", L"This user name is reserved by the system. Choose another one.")); return FALSE; }
    if (lstrcmpW(g_uPass, p2)) { lstrcpyW(g_hint, T(L"Şifreler aynı değil.", L"The passwords do not match.")); return FALSE; }
    if (!g_uPc[0]) lstrcpyW(g_uPc, L"EXODUS-PC");
    int digits = 0, n = lstrlenW(g_uPc);
    if (n > 15) { lstrcpyW(g_hint, T(L"Bilgisayar adı en fazla 15 karakter olabilir.", L"The computer name can be at most 15 characters.")); return FALSE; }
    for (WCHAR *c = g_uPc; *c; c++) {
        if (!((*c >= 'A' && *c <= 'Z') || (*c >= 'a' && *c <= 'z') || (*c >= '0' && *c <= '9') || *c == '-')) {
            lstrcpyW(g_hint, T(L"Bilgisayar adında sadece İngilizce harf, rakam ve - kullanın.", L"Use only English letters, digits and - in the computer name.")); return FALSE; }
        if (*c >= '0' && *c <= '9') digits++;
    }
    if (digits == n) { lstrcpyW(g_hint, T(L"Bilgisayar adı sadece rakamdan oluşamaz.", L"The computer name cannot be only digits.")); return FALSE; }
    return TRUE;
}

static void OnNext(void) {
    switch (g_page) {
        case P_LANG: SetPage(P_WELCOME); break;
        case P_WELCOME: SetPage(g_imageCount > 1 ? P_MODE : P_ACCOUNT); break;
        case P_MODE: SetPage(P_ACCOUNT); break;
        case P_ACCOUNT:
            if (ValidAccount()) SetPage(P_DISK); else InvalidateRect(g_wnd, NULL, FALSE);
            break;
        case P_DISK: {
            int sel = (int)SendMessageW(g_disks, LB_GETCURSEL, 0, 0);
            if (sel < 0) return;
            DiskInfo *d = &g_diskList[sel];
            if (d->size < (ULONGLONG)MIN_DISK_GB * 1000000000ULL) {
                _snwprintf(g_hint, 256, T(L"Bu disk çok küçük. ExodusOS için en az %d GB gerekir.", L"This disk is too small. ExodusOS needs at least %d GB."), MIN_DISK_GB);
                InvalidateRect(g_wnd, NULL, FALSE); return;
            }
            g_uDisk = d->number;
            g_progress = 0; lstrcpyW(g_status, T(L"Başlıyor...", L"Starting..."));
            SetPage(P_INSTALL);
            CloseHandle(CreateThread(NULL, 0, InstallThread, NULL, 0, NULL));
            break;
        }
        case P_DONE: case P_ERROR:
            if (g_page == P_ERROR) { SetPage(P_DISK); break; }
            RunCmd(L"wpeutil.exe reboot", NULL);
            break;
    }
}

/* ---- Pencere ------------------------------------------------------------- */
static void Paint(HWND hw) {
    PAINTSTRUCT ps; HDC wdc = BeginPaint(hw, &ps);
    RECT rc; GetClientRect(hw, &rc);
    int W = rc.right, H = rc.bottom;
    HDC dc = CreateCompatibleDC(wdc);
    HBITMAP bmp = CreateCompatibleBitmap(wdc, W, H), old = SelectObject(dc, bmp);

    GpGraphics *g; GdipCreateFromHDC(dc, &g);
    GdipSetSmoothingMode(g, 4); GdipSetInterpolationMode(g, 7); GdipSetPixelOffsetMode(g, 4);
    if (g_bg) DrawImageCover(g, g_bg, W, H); else { GpBrush *b; GdipCreateSolidFill(ARGB(255, 7, 5, 14), &b); GdipFillRectangleI(g, b, 0, 0, W, H); GdipDeleteBrush(b); }
    { GpBrush *b; GdipCreateSolidFill(ARGB(120, 4, 2, 10), &b); GdipFillRectangleI(g, b, 0, 0, W, H); GdipDeleteBrush(b); }

    /* Kart */
    FillRound(g, g_card.left + 4, g_card.top + 8, CARD_W, CARD_H, 22, ARGB(90, 0, 0, 0));
    FillRound(g, g_card.left, g_card.top, CARD_W, CARD_H, 20, ARGB(255, 0x12, 0x0F, 0x1C));
    StrokeRound(g, g_card.left, g_card.top, CARD_W, CARD_H, 20, ARGB(255, 0x2A, 0x25, 0x40), 1.2f);

    int x = g_card.left + 56, y = g_card.top, w = CARD_W - 112;

    /* Adım göstergesi */
    if (g_page >= P_MODE && g_page <= P_INSTALL) {
        for (int i = 0; i < 4; i++) {
            int active = (g_page - P_MODE) >= i;
            FillRound(g, x + i * 44, y + 44, 36, 5, 2, active ? ARGB(255, 0x8A, 0x02, 0xF9) : ARGB(255, 0x3C, 0x38, 0x50));
        }
    }
    /* İlerleme çubuğu */
    if (g_page == P_INSTALL || g_page == P_DONE) {
        int pw = w, pv = pw * g_progress / 100;
        FillRound(g, x, y + 300, pw, 10, 5, ARGB(255, 0x1E, 0x1A, 0x2C));
        if (pv > 10) FillRoundGradient(g, x, y + 300, pv, 10, 5, ARGB(255, 0x4D, 0x00, 0xDD), ARGB(255, 0xC8, 0x28, 0xFF));
    }
    /* Logo */
    if (g_page == P_WELCOME && g_logo) DrawImageFit(g, g_logo, x, y + 56, w, 210, TRUE);
    else if (g_mark && g_page != P_WELCOME) DrawImageFit(g, g_mark, g_card.right - 56 - 74, y + 30, 74, 48, FALSE);
    if (g_page == P_DONE && g_mark) DrawImageFit(g, g_mark, x, y + 120, 140, 92, FALSE);
    GdipDeleteGraphics(g);

    /* Metinler */
    WCHAR t[512];
    switch (g_page) {
        case P_LANG:
            Text(dc, g_fTitle, C_SILVER, x, y + 70, w, 44, T(L"Dil ve bölge", L"Language and region"), DT_SINGLELINE);
            Text(dc, g_fBody, C_MUTED, x, y + 116, w, 44, T(L"ExodusOS'un dilini, klavyenizi ve saat diliminizi seçin. Hepsi kurulumdan sonra Ayarlar'dan değiştirilebilir.",
                                                            L"Choose the ExodusOS language, your keyboard and time zone. You can change all of them later in Settings."), DT_WORDBREAK);
            Text(dc, g_fSmall, C_STEEL, x, y + 170, 320, 22, T(L"Görüntü dili", L"Display language"), DT_SINGLELINE);
            Text(dc, g_fSmall, C_STEEL, x + (w - 24) / 2 + 24, y + 170, 320, 22, T(L"Bölge ve biçim (tarih, saat, para)", L"Region and format (date, time, currency)"), DT_SINGLELINE);
            Text(dc, g_fSmall, C_STEEL, x, y + 262, 320, 22, T(L"Klavye düzeni", L"Keyboard layout"), DT_SINGLELINE);
            Text(dc, g_fSmall, C_STEEL, x + (w - 24) / 2 + 24, y + 262, 320, 22, T(L"Saat dilimi", L"Time zone"), DT_SINGLELINE);
            if (!LangInImage(g_selLang))
                Text(dc, g_fSmall, C_WARN, x, y + 354, w, 40, T(L"Bu dil ilk açılışta internetten indirilir; o zamana kadar sistem kurulum dilinde görünür.",
                                                             L"This language is downloaded from the internet at first start-up; until then the system uses the installation language."), DT_WORDBREAK);
            else
                Text(dc, g_fSmall, C_MUTED, x, y + 354, w, 40, T(L"Yazdığınız tuşlar seçtiğiniz klavye düzenine göre hemen değişir.",
                                                              L"Your keys follow the selected keyboard layout right away."), DT_WORDBREAK);
            break;
        case P_WELCOME:
            _snwprintf(t, 512, T(L"%ls'e hoş geldiniz", L"Welcome to %ls"), g_edition);
            Text(dc, g_fTitle, C_SILVER, x, y + 282, w, 44, t, DT_CENTER | DT_SINGLELINE);
            Text(dc, g_fSub, C_STEEL, x, y + 330, w, 28, T(L"Hafif, hızlı, senin.", L"Light, fast, yours."), DT_CENTER | DT_SINGLELINE);
            Text(dc, g_fSmall, C_MUTED, x, y + 372, w, 40,
                 T(L"Kurulum birkaç dakika sürer. Başlamadan önce önemli dosyalarınızı yedekleyin.", L"Installation takes a few minutes. Back up your important files before you start."), DT_CENTER | DT_WORDBREAK);
            break;
        case P_MODE:
            Text(dc, g_fTitle, C_SILVER, x, y + 70, w, 44, T(L"Sürümünüzü seçin", L"Choose your edition"), DT_SINGLELINE);
            Text(dc, g_fBody, C_MUTED, x, y + 116, w, 44, T(L"İkisi de aynı hafif ExodusOS. Fark sadece virüs koruması ve arka plan servisleri.", L"Both are the same light ExodusOS. The only difference is virus protection and background services."), DT_WORDBREAK);
            break;
        case P_ACCOUNT:
            Text(dc, g_fTitle, C_SILVER, x, y + 70, w, 44, T(L"Hesabınızı oluşturun", L"Create your account"), DT_SINGLELINE);
            Text(dc, g_fBody, C_MUTED, x, y + 116, w, 44, T(L"Bu bilgisayarı kullanacak kişinin adı. Şifre isteğe bağlıdır; boş bırakırsanız şifresiz açılır.", L"The name of the person who will use this PC. The password is optional; leave it empty to sign in without one."), DT_WORDBREAK);
            Text(dc, g_fSmall, C_STEEL, x, y + 170, 300, 22, T(L"Kullanıcı adı", L"User name"), DT_SINGLELINE);
            Text(dc, g_fSmall, C_STEEL, x + (w - 24) / 2 + 24, y + 170, 300, 22, T(L"Bilgisayar adı", L"Computer name"), DT_SINGLELINE);
            Text(dc, g_fSmall, C_STEEL, x, y + 262, 300, 22, T(L"Şifre (isteğe bağlı)", L"Password (optional)"), DT_SINGLELINE);
            Text(dc, g_fSmall, C_STEEL, x + (w - 24) / 2 + 24, y + 262, 300, 22, T(L"Şifre (tekrar)", L"Confirm password"), DT_SINGLELINE);
            break;
        case P_DISK:
            Text(dc, g_fTitle, C_SILVER, x, y + 70, w, 44, T(L"Nereye kuralım?", L"Where should we install?"), DT_SINGLELINE);
            Text(dc, g_fBody, C_MUTED, x, y + 116, w, 40, T(L"ExodusOS seçtiğiniz diskin tamamını kullanır.", L"ExodusOS uses the whole disk you select."), DT_WORDBREAK);
            if (g_diskCount == 0)
                Text(dc, g_fBody, C_WARN, x, y + 250, w, 60, T(L"Disk bulunamadı. Diskin takılı olduğundan ve BIOS'ta AHCI/NVMe modunun açık olduğundan emin olun.", L"No disk found. Make sure the disk is connected and AHCI/NVMe mode is enabled in the BIOS."), DT_CENTER | DT_WORDBREAK);
            break;
        case P_INSTALL:
            Text(dc, g_fTitle, C_SILVER, x, y + 70, w, 44, T(L"ExodusOS kuruluyor", L"Installing ExodusOS"), DT_SINGLELINE);
            Text(dc, g_fBody, C_MUTED, x, y + 116, w, 44, T(L"Bilgisayarınızı kapatmayın. Bu işlem birkaç dakika sürer.", L"Do not turn off your PC. This takes a few minutes."), DT_WORDBREAK);
            _snwprintf(t, 512, L"%d%%", g_progress);
            Text(dc, g_fBig, C_SILVER, x, y + 220, w, 60, t, DT_SINGLELINE);
            Text(dc, g_fBody, C_STEEL, x, y + 324, w, 28, g_status, DT_SINGLELINE | DT_END_ELLIPSIS);
            break;
        case P_DONE:
            Text(dc, g_fTitle, C_SILVER, x, y + 70, w, 44, T(L"ExodusOS hazır", L"ExodusOS is ready"), DT_SINGLELINE);
            _snwprintf(t, 512, T(L"Kurulum tamamlandı. Kurulum medyasını çıkarabilirsiniz. Bilgisayar %d saniye içinde yeniden başlayacak.", L"Installation is complete. You can remove the installation media. Your PC will restart in %d seconds."), g_countdown);
            Text(dc, g_fBody, C_MUTED, x + 170, y + 128, w - 170, 80, t, DT_WORDBREAK);
            break;
        case P_ERROR:
            Text(dc, g_fTitle, C_ERR, x, y + 70, w, 44, T(L"Kurulum tamamlanamadı", L"Installation could not be completed"), DT_SINGLELINE);
            Text(dc, g_fBody, C_SILVER, x, y + 130, w, 80, g_error, DT_WORDBREAK);
            _snwprintf(t, 512, T(L"Ayrıntılar: %ls", L"Details: %ls"), g_logPath);
            Text(dc, g_fSmall, C_MUTED, x, y + 220, w, 24, t, DT_SINGLELINE);
            break;
    }
    if (g_hint[0]) Text(dc, g_fSmall, C_WARN, x, g_card.bottom - 56 - 44 - 36, w, 24, g_hint, DT_SINGLELINE | DT_END_ELLIPSIS);
    Text(dc, g_fSmall, RGB(0x6E, 0x6A, 0x7E), 0, H - 34, W - 24, 24, g_edition, DT_RIGHT | DT_SINGLELINE);

    BitBlt(wdc, 0, 0, W, H, dc, 0, 0, SRCCOPY);
    SelectObject(dc, old); DeleteObject(bmp); DeleteDC(dc);
    EndPaint(hw, &ps);
}

static void DrawCheck(DRAWITEMSTRUCT *d) {
    RECT r = d->rcItem; int w = r.right, h = r.bottom;
    BOOL focus = d->itemState & ODS_FOCUS;
    HDC dc = CreateCompatibleDC(d->hDC);
    HBITMAP bmp = CreateCompatibleBitmap(d->hDC, w, h), old = SelectObject(dc, bmp);
    HBRUSH bg = CreateSolidBrush(C_CARD); FillRect(dc, &r, bg); DeleteObject(bg);
    GpGraphics *g; GdipCreateFromHDC(dc, &g); GdipSetSmoothingMode(g, 4);
    int b = 20, by = (h - b) / 2;
    if (g_confirmed) FillRound(g, 1, by, b, b, 5, ARGB(255, 0x8A, 0x02, 0xF9));
    else StrokeRound(g, 1, by, b - 1, b - 1, 5, focus ? ARGB(255, 0xC8, 0x28, 0xFF) : ARGB(255, 0x8E, 0x8A, 0x9E), 1.6f);
    if (g_confirmed) {
        GpPen *pen; GdipCreatePen1(ARGB(255, 255, 255, 255), 2.4f, 2, &pen);
        GpPath *p; GdipCreatePath(0, &p);
        GpPointF pts[3] = {{6, by + 10.5f}, {9.5f, by + 14}, {16, by + 6.5f}};
        extern int __stdcall GdipAddPathLine2(GpPath *, const GpPointF *, INT);
        GdipAddPathLine2(p, pts, 3); GdipDrawPath(g, pen, p);
        GdipDeletePath(p); GdipDeletePen(pen);
    }
    if (focus) StrokeRound(g, 0, 0, w - 1, h - 1, 6, ARGB(90, 0xC8, 0x28, 0xFF), 1.0f);
    GdipDeleteGraphics(g);
    WCHAR t[128]; GetWindowTextW(d->hwndItem, t, 128);
    Text(dc, g_fBody, g_confirmed ? C_SILVER : C_STEEL, b + 12, 0, w - b - 12, h, t, DT_VCENTER | DT_SINGLELINE);
    BitBlt(d->hDC, 0, 0, w, h, dc, 0, 0, SRCCOPY);
    SelectObject(dc, old); DeleteObject(bmp); DeleteDC(dc);
}

static void DrawMode(DRAWITEMSTRUCT *d) {
    BOOL super = d->CtlID == ID_MODE_SUPER, sel = (g_mode == super), focus = d->itemState & ODS_FOCUS;
    RECT r = d->rcItem; int w = r.right, h = r.bottom;
    HDC dc = CreateCompatibleDC(d->hDC);
    HBITMAP bmp = CreateCompatibleBitmap(d->hDC, w, h), old = SelectObject(dc, bmp);
    HBRUSH bg = CreateSolidBrush(C_CARD); FillRect(dc, &r, bg); DeleteObject(bg);
    GpGraphics *g; GdipCreateFromHDC(dc, &g); GdipSetSmoothingMode(g, 4);
    FillRound(g, 0, 0, w - 1, h - 1, 14, sel ? ARGB(255, 0x24, 0x1A, 0x3D) : ARGB(255, 0x1A, 0x17, 0x27));
    StrokeRound(g, 1, 1, w - 3, h - 3, 13, sel ? ARGB(255, 0x8A, 0x02, 0xF9) : (focus ? ARGB(255, 0x6A, 0x60, 0x8A) : ARGB(255, 0x3C, 0x38, 0x50)), sel ? 2.2f : 1.0f);
    /* seçim göstergesi */
    if (sel) { FillRound(g, w - 40, 20, 20, 20, 10, ARGB(255, 0x8A, 0x02, 0xF9)); FillRound(g, w - 34, 26, 8, 8, 4, ARGB(255, 255, 255, 255)); }
    else StrokeRound(g, w - 40, 20, 19, 19, 10, ARGB(255, 0x8E, 0x8A, 0x9E), 1.4f);
    GdipDeleteGraphics(g);
    Text(dc, g_fSub, C_SILVER, 22, 18, w - 70, 28, super ? L"ExodusOS Superlite" : L"ExodusOS Lite", DT_SINGLELINE);
    Text(dc, g_fSmall, super ? C_WARN : C_MAGENTA, 22, 48, w - 44, 22, super ? T(L"En hafif · Oyun odaklı", L"Lightest · Gaming focused") : T(L"Önerilen · Virüs korumalı", L"Recommended · Virus protection"), DT_SINGLELINE);
    const WCHAR *lite = T(L"✓  Gerçek zamanlı virüs koruması\n✓  Otomatik güvenlik güncellemeleri\n✓  Kurtarma ortamı\n✓  Günlük kullanım ve internet için",
                          L"✓  Real-time virus protection\n✓  Automatic security updates\n✓  Recovery environment\n✓  For everyday use and the web");
    const WCHAR *sup  = T(L"✓  Daha az RAM ve işlemci\n✓  Güncellemeler siz isteyince\n✓  Gereksiz servisler kapalı\n!  Virüs koruması yok",
                          L"✓  Less RAM and CPU use\n✓  Updates only when you want\n✓  Unneeded services off\n!  No virus protection");
    Text(dc, g_fBody, C_STEEL, 22, 88, w - 44, h - 100, super ? sup : lite, DT_WORDBREAK);
    BitBlt(d->hDC, 0, 0, w, h, dc, 0, 0, SRCCOPY);
    SelectObject(dc, old); DeleteObject(bmp); DeleteDC(dc);
}

static void DrawButton(DRAWITEMSTRUCT *d) {
    if (d->CtlID == ID_CONFIRM) { DrawCheck(d); return; }
    if (d->CtlID == ID_MODE_LITE || d->CtlID == ID_MODE_SUPER) { DrawMode(d); return; }
    BOOL primary = d->CtlID == ID_NEXT;
    BOOL disabled = d->itemState & ODS_DISABLED, pressed = d->itemState & ODS_SELECTED, focus = d->itemState & ODS_FOCUS;
    RECT r = d->rcItem; int w = r.right, h = r.bottom;
    HDC dc = CreateCompatibleDC(d->hDC);
    HBITMAP bmp = CreateCompatibleBitmap(d->hDC, w, h), old = SelectObject(dc, bmp);
    HBRUSH bg = CreateSolidBrush(C_CARD); FillRect(dc, &r, bg); DeleteObject(bg);
    GpGraphics *g; GdipCreateFromHDC(dc, &g); GdipSetSmoothingMode(g, 4);
    BYTE a = disabled ? 90 : (pressed ? 200 : 255);
    if (primary) FillRoundGradient(g, 0, 0, w - 1, h - 1, 10, ARGB(a, 0x4D, 0x00, 0xDD), ARGB(a, 0xA0, 0x10, 0xFF));
    else { FillRound(g, 0, 0, w - 1, h - 1, 10, ARGB(255, 0x1E, 0x1A, 0x2C)); StrokeRound(g, 0, 0, w - 2, h - 2, 10, focus ? ARGB(255, 0x8A, 0x02, 0xF9) : ARGB(255, 0x3C, 0x38, 0x50), 1.2f); }
    if (primary && focus && !disabled) StrokeRound(g, 1, 1, w - 3, h - 3, 9, ARGB(160, 255, 255, 255), 1.2f);
    GdipDeleteGraphics(g);
    WCHAR t[64]; GetWindowTextW(d->hwndItem, t, 64);
    Text(dc, g_fBtn, disabled ? C_MUTED : C_SILVER, 0, 0, w, h, t, DT_CENTER | DT_VCENTER | DT_SINGLELINE);
    BitBlt(d->hDC, 0, 0, w, h, dc, 0, 0, SRCCOPY);
    SelectObject(dc, old); DeleteObject(bmp); DeleteDC(dc);
}

static const WCHAR *ComboText(int id, int i, const WCHAR **extra) {
    if (extra) *extra = NULL;
    if (i < 0) return L"";
    switch (id) {
        case ID_CB_LANG:   if (extra && !LangInImage(i)) *extra = T(L"indirilir", L"download"); return g_langs[i].name;
        case ID_CB_REGION: return g_regions[i].name;
        case ID_CB_KB:     return T(g_kbs[i].tr, g_kbs[i].en);
        case ID_CB_TZ:     return g_tzs[i].name;
    }
    return L"";
}

/* Kapalı kutu: klasik 3B kenar ve ok yerine yuvarlak, koyu, mor odaklı alan */
static WNDPROC g_comboProc;
static LRESULT CALLBACK ComboProc(HWND h, UINT m, WPARAM wp, LPARAM lp) {
    if (m == WM_PAINT) {
        PAINTSTRUCT ps; HDC wdc = BeginPaint(h, &ps);
        RECT r; GetClientRect(h, &r); int w = r.right, hh = r.bottom;
        HDC dc = CreateCompatibleDC(wdc);
        HBITMAP bmp = CreateCompatibleBitmap(wdc, w, hh), old = SelectObject(dc, bmp);
        HBRUSH bg = CreateSolidBrush(C_CARD); FillRect(dc, &r, bg); DeleteObject(bg);
        BOOL focus = GetFocus() == h, open = (BOOL)SendMessageW(h, CB_GETDROPPEDSTATE, 0, 0);
        GpGraphics *g; GdipCreateFromHDC(dc, &g); GdipSetSmoothingMode(g, 4);
        FillRound(g, 0, 0, w - 1, hh - 1, 8, ARGB(255, 0x1E, 0x1A, 0x2C));
        StrokeRound(g, 0, 0, w - 2, hh - 2, 8, (focus || open) ? ARGB(255, 0x8A, 0x02, 0xF9) : ARGB(255, 0x3C, 0x38, 0x50), (focus || open) ? 1.6f : 1.0f);
        /* aşağı ok (chevron) */
        GpPen *pen; GdipCreatePen1(ARGB(255, 0xC4, 0xC3, 0xC6), 1.8f, 2, &pen);
        GpPath *p; GdipCreatePath(0, &p);
        float cx = (float)w - 22, cy = hh / 2.0f;
        GpPointF pts[3] = {{cx - 5, cy - 2.5f}, {cx, cy + 2.5f}, {cx + 5, cy - 2.5f}};
        extern int __stdcall GdipAddPathLine2(GpPath *, const GpPointF *, INT);
        GdipAddPathLine2(p, pts, 3); GdipDrawPath(g, pen, p);
        GdipDeletePath(p); GdipDeletePen(pen); GdipDeleteGraphics(g);
        int sel = (int)SendMessageW(h, CB_GETCURSEL, 0, 0);
        Text(dc, g_fSub, C_SILVER, 14, 0, w - 50, hh, ComboText(GetDlgCtrlID(h), sel, NULL), DT_VCENTER | DT_SINGLELINE | DT_END_ELLIPSIS);
        BitBlt(wdc, 0, 0, w, hh, dc, 0, 0, SRCCOPY);
        SelectObject(dc, old); DeleteObject(bmp); DeleteDC(dc);
        EndPaint(h, &ps);
        return 0;
    }
    if (m == WM_ERASEBKGND) return 1;
    LRESULT res = CallWindowProcW(g_comboProc, h, m, wp, lp);
    if (m == WM_SETFOCUS || m == WM_KILLFOCUS || m == WM_LBUTTONDOWN || m == CB_SETCURSEL || m == WM_KEYDOWN) InvalidateRect(h, NULL, FALSE);
    return res;
}

static void DrawCombo(DRAWITEMSTRUCT *d) {
    RECT r = d->rcItem; int w = r.right - r.left, h = r.bottom - r.top;
    if (w <= 0 || h <= 0) return;
    BOOL field = d->itemState & ODS_COMBOBOXEDIT, sel = d->itemState & ODS_SELECTED, focus = d->itemState & ODS_FOCUS;
    int i = (int)d->itemID;
    HDC dc = CreateCompatibleDC(d->hDC);
    HBITMAP bmp = CreateCompatibleBitmap(d->hDC, w, h), old = SelectObject(dc, bmp);
    RECT lr = {0, 0, w, h};
    HBRUSH bg = CreateSolidBrush(field ? C_FIELD : (sel ? RGB(0x2E, 0x1D, 0x52) : C_FIELD)); FillRect(dc, &lr, bg); DeleteObject(bg);
    const WCHAR *extra = NULL, *txt = ComboText(d->CtlID, i, field ? NULL : &extra);
    int right = extra ? 90 : 12;
    Text(dc, field ? g_fSub : g_fBody, C_SILVER, 12, 0, w - 12 - right - (field ? 18 : 0), h, txt, DT_VCENTER | DT_SINGLELINE | DT_END_ELLIPSIS);
    if (extra && !field) Text(dc, g_fSmall, C_MUTED, w - right, 0, right - 10, h, extra, DT_RIGHT | DT_VCENTER | DT_SINGLELINE);
    BitBlt(d->hDC, r.left, r.top, w, h, dc, 0, 0, SRCCOPY);
    SelectObject(dc, old); DeleteObject(bmp); DeleteDC(dc);
    (void)focus;
}

static void DrawDisk(DRAWITEMSTRUCT *d) {
    if (d->itemID == (UINT)-1) return;
    DiskInfo *k = &g_diskList[d->itemID];
    RECT r = d->rcItem; int w = r.right - r.left, h = r.bottom - r.top;
    HDC dc = CreateCompatibleDC(d->hDC);
    HBITMAP bmp = CreateCompatibleBitmap(d->hDC, w, h), old = SelectObject(dc, bmp);
    RECT lr = {0, 0, w, h}; HBRUSH bg = CreateSolidBrush(C_CARD); FillRect(dc, &lr, bg); DeleteObject(bg);
    BOOL sel = d->itemState & ODS_SELECTED;
    GpGraphics *g; GdipCreateFromHDC(dc, &g); GdipSetSmoothingMode(g, 4);
    FillRound(g, 0, 4, w - 2, h - 10, 10, sel ? ARGB(255, 0x24, 0x1A, 0x3D) : ARGB(255, 0x1E, 0x1A, 0x2C));
    StrokeRound(g, 0, 4, w - 3, h - 11, 10, sel ? ARGB(255, 0x8A, 0x02, 0xF9) : ARGB(255, 0x3C, 0x38, 0x50), sel ? 2.0f : 1.0f);
    FillRound(g, 18, h / 2 - 15, 30, 26, 5, sel ? ARGB(255, 0x8A, 0x02, 0xF9) : ARGB(255, 0x3C, 0x38, 0x50));
    GdipDeleteGraphics(g);
    WCHAR size[32], sub[96]; FormatSize(k->size, size, 32);
    _snwprintf(sub, 96, L"Disk %d  ·  %ls%ls", k->number, !lstrcmpW(k->bus, L"Virtual") ? T(L"Sanal", L"Virtual") : k->bus,
               k->removable ? T(L"  ·  Çıkarılabilir", L"  ·  Removable") : L"");
    Text(dc, g_fBody, C_SILVER, 66, 12, w - 220, 24, k->model, DT_SINGLELINE | DT_END_ELLIPSIS);
    Text(dc, g_fSmall, C_MUTED, 66, 38, w - 220, 20, sub, DT_SINGLELINE);
    Text(dc, g_fSub, C_SILVER, w - 160, 0, 140, h - 4, size, DT_RIGHT | DT_VCENTER | DT_SINGLELINE);
    BitBlt(d->hDC, r.left, r.top, w, h, dc, 0, 0, SRCCOPY);
    SelectObject(dc, old); DeleteObject(bmp); DeleteDC(dc);
}

static LRESULT CALLBACK WndProc(HWND hw, UINT msg, WPARAM wp, LPARAM lp) {
    switch (msg) {
        case WM_ERASEBKGND: return 1;
        case WM_PAINT: Paint(hw); return 0;
        case WM_SIZE: {
            int W = LOWORD(lp), H = HIWORD(lp);
            g_card.left = (W - CARD_W) / 2; g_card.top = (H - CARD_H) / 2;
            g_card.right = g_card.left + CARD_W; g_card.bottom = g_card.top + CARD_H;
            Layout(); InvalidateRect(hw, NULL, FALSE); return 0;
        }
        case WM_DRAWITEM: {
            DRAWITEMSTRUCT *d = (DRAWITEMSTRUCT *)lp;
            if (d->CtlType == ODT_BUTTON) DrawButton(d); else if (d->CtlType == ODT_LISTBOX) DrawDisk(d);
            else if (d->CtlType == ODT_COMBOBOX) DrawCombo(d);
            return TRUE;
        }
        case WM_MEASUREITEM: {
            MEASUREITEMSTRUCT *m = (MEASUREITEMSTRUCT *)lp;
            m->itemHeight = m->CtlType == ODT_COMBOBOX ? ((int)m->itemID == -1 ? 30 : 32) : 72; return TRUE;
        }
        case WM_CTLCOLOREDIT: {
            HDC dc = (HDC)wp; SetTextColor(dc, C_SILVER); SetBkColor(dc, C_FIELD); return (LRESULT)g_brField;
        }
        case WM_CTLCOLORSTATIC: case WM_CTLCOLORBTN: case WM_CTLCOLORLISTBOX: {
            /* açılır listenin zemini de koyu */
            HDC dc = (HDC)wp; SetTextColor(dc, C_STEEL); SetBkColor(dc, C_CARD); return (LRESULT)g_brCard;
        }
        case WM_COMMAND:
            switch (LOWORD(wp)) {
                case ID_NEXT: OnNext(); break;
                case ID_BACK:
                    if (g_page == P_ERROR) SetPage(P_LANG);
                    else if (g_page == P_ACCOUNT && g_imageCount < 2) SetPage(P_WELCOME);
                    else SetPage(g_page - 1);
                    break;
                case ID_SHUTDOWN:
                    if (MessageBoxW(hw, T(L"Bilgisayar kapatılsın mı?", L"Shut down the PC?"), T(L"ExodusOS Kurulum", L"ExodusOS Setup"), MB_YESNO | MB_ICONQUESTION) == IDYES)
                        RunCmd(L"wpeutil.exe shutdown", NULL);
                    break;
                case ID_MODE_LITE: case ID_MODE_SUPER:
                    g_mode = LOWORD(wp) == ID_MODE_SUPER;
                    InvalidateRect(g_modeLite, NULL, FALSE); InvalidateRect(g_modeSuper, NULL, FALSE);
                    if (HIWORD(wp) == BN_DOUBLECLICKED) OnNext();
                    break;
                case ID_CB_LANG: case ID_CB_REGION: case ID_CB_KB: case ID_CB_TZ:
                    if (HIWORD(wp) == CBN_SELCHANGE) {
                        int sel = (int)SendMessageW((HWND)lp, CB_GETCURSEL, 0, 0);
                        if (sel < 0) break;
                        switch (LOWORD(wp)) {
                            case ID_CB_LANG: SelectLang(sel); break;
                            case ID_CB_REGION: SelectRegion(sel); break;
                            case ID_CB_KB: g_selKb = sel; ApplyKeyboard(); break;
                            case ID_CB_TZ: g_selTz = sel; break;
                        }
                        InvalidateRect(hw, NULL, FALSE);
                        InvalidateRect(g_cbLang, NULL, FALSE); InvalidateRect(g_cbRegion, NULL, FALSE);
                        InvalidateRect(g_cbKb, NULL, FALSE); InvalidateRect(g_cbTz, NULL, FALSE);
                    }
                    if (HIWORD(wp) == CBN_CLOSEUP || HIWORD(wp) == CBN_DROPDOWN) InvalidateRect((HWND)lp, NULL, FALSE);
                    break;
                case ID_DISKS: case ID_CONFIRM:
                    if (LOWORD(wp) == ID_CONFIRM && HIWORD(wp) == BN_CLICKED) { g_confirmed = !g_confirmed; InvalidateRect(g_confirm, NULL, FALSE); }
                    if (g_page == P_DISK) {
                        int sel = (int)SendMessageW(g_disks, LB_GETCURSEL, 0, 0);
                        g_hint[0] = 0;
                        EnableWindow(g_next, sel >= 0 && g_confirmed);
                        InvalidateRect(hw, NULL, FALSE);
                    }
                    break;
            }
            return 0;
        case WM_PROGRESS: g_progress = (int)wp; InvalidateRect(hw, NULL, FALSE); return 0;
        case WM_FINISHED: SetPage(wp ? P_DONE : P_ERROR); return 0;
        case WM_TIMER:
            if (--g_countdown <= 0) { KillTimer(hw, 1); RunCmd(L"wpeutil.exe reboot", NULL); }
            InvalidateRect(hw, NULL, FALSE); return 0;
        case WM_CLOSE: return 0;  /* kurulum ortamında pencere kapatılmaz */
        case WM_DESTROY: PostQuitMessage(0); return 0;
    }
    return DefWindowProcW(hw, msg, wp, lp);
}

static HWND MakeEdit(int id, BOOL password) {
    HWND h = CreateWindowExW(0, L"EDIT", L"", WS_CHILD | WS_TABSTOP | ES_AUTOHSCROLL | (password ? ES_PASSWORD : 0),
                             0, 0, 10, 10, g_wnd, (HMENU)(INT_PTR)id, g_inst, NULL);
    SendMessageW(h, WM_SETFONT, (WPARAM)g_fSub, TRUE);
    SendMessageW(h, EM_SETMARGINS, EC_LEFTMARGIN | EC_RIGHTMARGIN, MAKELPARAM(10, 10));
    if (password) SendMessageW(h, EM_SETPASSWORDCHAR, 0x25CF, 0);
    SendMessageW(h, EM_LIMITTEXT, id == ID_PC ? 15 : (id == ID_USER ? 20 : 120), 0);
    return h;
}

static void FindMedia(void) {
    for (WCHAR c = L'C'; c <= L'Z'; c++) {
        WCHAR p[MAX_PATH];
        const WCHAR *names[] = {L"install.esd", L"install.wim"};
        for (int i = 0; i < 2; i++) {
            _snwprintf(p, MAX_PATH, L"%c:\\sources\\%ls", c, names[i]);
            if (GetFileAttributesW(p) != INVALID_FILE_ATTRIBUTES) {
                _snwprintf(g_media, MAX_PATH, L"%c:\\", c); lstrcpyW(g_image, p);
                Log(L"Kurulum medyası: %ls", g_image); return;
            }
        }
    }
    Log(L"Kurulum medyası bulunamadı!");
}

static void ApplyUiTexts(void) {
    if (g_confirm) SetWindowTextW(g_confirm, T(L"Bu diskteki tüm dosyaların silineceğini anlıyorum.", L"I understand that all files on this disk will be deleted."));
    if (g_shutdown) SetWindowTextW(g_shutdown, T(L"Bilgisayarı kapat", L"Shut down"));
    if (g_wnd) { SetPage(g_page); InvalidateRect(g_wnd, NULL, TRUE);
        HWND all[] = {g_cbLang, g_cbRegion, g_cbKb, g_cbTz, g_modeLite, g_modeSuper, g_confirm, g_shutdown, g_back, g_next};
        for (int i = 0; i < 10; i++) if (all[i]) InvalidateRect(all[i], NULL, TRUE); }
}

int WINAPI wWinMain(HINSTANCE inst, HINSTANCE prev, LPWSTR cmd, int show) {
    (void)prev; (void)cmd; (void)show;
    g_inst = inst;
    SetProcessDPIAware();
    GetModuleFileNameW(NULL, g_dir, MAX_PATH); PathRemoveFileSpecW(g_dir); PathAppendW(g_dir, L"ExodusOS");
    Log(L"ExodusOS Kurulum başladı");

    /* Firmware türü */
    FIRMWARE_TYPE ft = FirmwareTypeUnknown;
    if (GetFirmwareType(&ft)) g_uefi = (ft == FirmwareTypeUefi);
    Log(L"Firmware: %ls", g_uefi ? L"UEFI" : L"BIOS");
    FindMedia();
    /* İmaj sayısı: 2 ise Lite + Superlite seçimi gösterilir */
    if (g_image[0]) {
        WCHAR c2[600]; _snwprintf(c2, 600, L"dism.exe /English /Get-ImageInfo /ImageFile:\"%ls\" /Index:2", g_image);
        g_imageCount = RunCmd(c2, NULL) == 0 ? 2 : 1;
        Log(L"İmaj sayısı: %d", g_imageCount);
    }

    /* Sürüm adı */
    WCHAR ep[MAX_PATH]; _snwprintf(ep, MAX_PATH, L"%ls\\edition.txt", g_dir);
    FILE *ef = _wfopen(ep, L"r, ccs=UTF-8");
    if (ef) { if (fgetws(g_edition, 64, ef)) StrTrimW(g_edition, L" \r\n"); fclose(ef); }
    /* İmajdaki görüntü dili */
    _snwprintf(ep, MAX_PATH, L"%ls\\image-lang.txt", g_dir);
    ef = _wfopen(ep, L"r, ccs=UTF-8");
    if (ef) { if (fgetws(g_imgLang, 24, ef)) StrTrimW(g_imgLang, L" \r\n"); fclose(ef); }
    Log(L"İmaj dili: %ls", g_imgLang);

    /* Kurulum ortamında normal Segoe UI sistem fontu değil; Setup'ın kendi kopyasını yükle.
       Yoksa Windows italik yüze düşer. */
    {
        const WCHAR *fonts[] = {L"X:\\sources\\segoeui.ttf", L"X:\\Windows\\Fonts\\segoeui.ttf"};
        for (int i = 0; i < 2; i++)
            if (GetFileAttributesW(fonts[i]) != INVALID_FILE_ATTRIBUTES && AddFontResourceExW(fonts[i], FR_PRIVATE, NULL)) {
                Log(L"Yazı tipi yüklendi: %ls", fonts[i]); break;
            }
        WCHAR own[MAX_PATH]; _snwprintf(own, MAX_PATH, L"%ls\\segoeui.ttf", g_dir);
        if (GetFileAttributesW(own) != INVALID_FILE_ATTRIBUTES) AddFontResourceExW(own, FR_PRIVATE, NULL);
    }
    ULONG_PTR tok; GdiplusStartupInput gsi = {1, NULL, FALSE, FALSE}; GdiplusStartup(&tok, &gsi, NULL);
    WCHAR p[MAX_PATH];
    _snwprintf(p, MAX_PATH, L"%ls\\background.jpg", g_dir); GdipLoadImageFromFile(p, &g_bg);
    _snwprintf(p, MAX_PATH, L"%ls\\logo.png", g_dir); GdipLoadImageFromFile(p, &g_logo);
    _snwprintf(p, MAX_PATH, L"%ls\\mark.png", g_dir); GdipLoadImageFromFile(p, &g_mark);

    g_fTitle = MakeFont(32, FW_SEMIBOLD); g_fSub = MakeFont(19, FW_NORMAL); g_fBody = MakeFont(17, FW_NORMAL);
    g_fSmall = MakeFont(15, FW_NORMAL); g_fBtn = MakeFont(17, FW_SEMIBOLD); g_fBig = MakeFont(52, FW_LIGHT);
    g_brCard = CreateSolidBrush(C_CARD); g_brField = CreateSolidBrush(C_FIELD);

    WNDCLASSW wc = {0};
    wc.lpfnWndProc = WndProc; wc.hInstance = inst; wc.lpszClassName = L"ExodusSetup";
    wc.hCursor = LoadCursor(NULL, IDC_ARROW); wc.hbrBackground = NULL;
    RegisterClassW(&wc);
    int W = GetSystemMetrics(SM_CXSCREEN), H = GetSystemMetrics(SM_CYSCREEN);
    g_wnd = CreateWindowExW(0, L"ExodusSetup", L"ExodusOS Kurulum", WS_POPUP | WS_CLIPCHILDREN, 0, 0, W, H, NULL, NULL, inst, NULL);

    /* Oluşturma sırası = Tab sırası (görsel sıra) */
    /* Dil sayfası kutuları (sahip-çizimli, koyu) */
    {
        HWND *cbs[] = {&g_cbLang, &g_cbRegion, &g_cbKb, &g_cbTz};
        int ids[] = {ID_CB_LANG, ID_CB_REGION, ID_CB_KB, ID_CB_TZ}, counts[] = {N_LANGS, N_REGIONS, N_KBS, N_TZS};
        for (int k = 0; k < 4; k++) {
            *cbs[k] = CreateWindowExW(0, L"COMBOBOX", L"", WS_CHILD | WS_TABSTOP | WS_VSCROLL | CBS_DROPDOWNLIST | CBS_OWNERDRAWFIXED | CBS_HASSTRINGS,
                                      0, 0, 10, 10, g_wnd, (HMENU)(INT_PTR)ids[k], inst, NULL);
            SendMessageW(*cbs[k], WM_SETFONT, (WPARAM)g_fBody, TRUE);
            g_comboProc = (WNDPROC)SetWindowLongPtrW(*cbs[k], GWLP_WNDPROC, (LONG_PTR)ComboProc);
            for (int i = 0; i < counts[k]; i++) SendMessageW(*cbs[k], CB_ADDSTRING, 0, (LPARAM)L"");
        }
    }
    g_modeLite = CreateWindowExW(0, L"BUTTON", L"Lite", WS_CHILD | WS_TABSTOP | BS_OWNERDRAW | BS_NOTIFY, 0, 0, 10, 10, g_wnd, (HMENU)ID_MODE_LITE, inst, NULL);
    g_modeSuper = CreateWindowExW(0, L"BUTTON", L"Superlite", WS_CHILD | WS_TABSTOP | BS_OWNERDRAW | BS_NOTIFY, 0, 0, 10, 10, g_wnd, (HMENU)ID_MODE_SUPER, inst, NULL);
    g_user = MakeEdit(ID_USER, FALSE); g_pc = MakeEdit(ID_PC, FALSE);
    g_pass = MakeEdit(ID_PASS, TRUE);  g_pass2 = MakeEdit(ID_PASS2, TRUE);
    SetWindowTextW(g_pc, L"EXODUS-PC");
    g_disks = CreateWindowExW(0, L"LISTBOX", L"", WS_CHILD | WS_TABSTOP | WS_VSCROLL | LBS_OWNERDRAWFIXED | LBS_NOTIFY | LBS_NOINTEGRALHEIGHT,
                              0, 0, 10, 10, g_wnd, (HMENU)ID_DISKS, inst, NULL);
    g_confirm = CreateWindowExW(0, L"BUTTON", L"Bu diskteki tüm dosyaların silineceğini anlıyorum.", WS_CHILD | WS_TABSTOP | BS_OWNERDRAW,
                                0, 0, 10, 10, g_wnd, (HMENU)ID_CONFIRM, inst, NULL);
    g_shutdown = CreateWindowExW(0, L"BUTTON", L"Bilgisayarı kapat", WS_CHILD | WS_TABSTOP | BS_OWNERDRAW, 0, 0, 10, 10, g_wnd, (HMENU)ID_SHUTDOWN, inst, NULL);
    g_back = CreateWindowExW(0, L"BUTTON", L"Geri", WS_CHILD | WS_TABSTOP | BS_OWNERDRAW, 0, 0, 10, 10, g_wnd, (HMENU)ID_BACK, inst, NULL);
    g_next = CreateWindowExW(0, L"BUTTON", L"", WS_CHILD | WS_TABSTOP | BS_OWNERDRAW, 0, 0, 10, 10, g_wnd, (HMENU)ID_NEXT, inst, NULL);

    RECT rc; GetClientRect(g_wnd, &rc); SendMessageW(g_wnd, WM_SIZE, 0, MAKELPARAM(rc.right, rc.bottom));
    if (!g_image[0]) {
        lstrcpyW(g_error, T(L"Kurulum dosyaları (sources\\install.esd) bulunamadı. Kurulum medyasını yeniden oluşturun.", L"Installation files (sources\\install.esd) were not found. Recreate the installation media."));
        SetPage(P_ERROR);
    } else {
        int li = 0;
        for (int i = 0; i < N_LANGS; i++) if (LangInImage(i)) { li = i; break; }
        SelectLang(li);
        SetPage(P_LANG);
    }
    ShowWindow(g_wnd, SW_SHOW); UpdateWindow(g_wnd);

    MSG m;
    while (GetMessageW(&m, NULL, 0, 0)) {
        if (m.message == WM_KEYDOWN && g_page == P_MODE && (m.wParam == VK_LEFT || m.wParam == VK_RIGHT)) {
            g_mode = m.wParam == VK_RIGHT; SetFocus(g_mode ? g_modeSuper : g_modeLite);
            InvalidateRect(g_modeLite, NULL, FALSE); InvalidateRect(g_modeSuper, NULL, FALSE); continue;
        }
        HWND fc = GetFocus();
        if (m.message == WM_KEYDOWN && m.wParam == VK_RETURN && (fc == g_cbLang || fc == g_cbRegion || fc == g_cbKb || fc == g_cbTz)
            && SendMessageW(fc, CB_GETDROPPEDSTATE, 0, 0)) { TranslateMessage(&m); DispatchMessageW(&m); continue; }
        if (m.message == WM_KEYDOWN && m.wParam == VK_RETURN && IsWindowEnabled(g_next) && IsWindowVisible(g_next)
            && GetFocus() != g_back && GetFocus() != g_shutdown) { OnNext(); continue; }
        if (!IsDialogMessageW(g_wnd, &m)) { TranslateMessage(&m); DispatchMessageW(&m); }
    }
    GdiplusShutdown(tok);
    return 0;
}
