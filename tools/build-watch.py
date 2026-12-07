#!/usr/bin/env python3
"""ExodusOS derlemesini canlı gösterir: ilerleme, sıcaklık grafiği, duraklatma durumu, tahmini bitiş.
Kullanım: python3 tools/build-watch.py [günlük]   (varsayılan logs/build-v1.1.log) — çıkmak için Ctrl-C"""
import os, re, subprocess, sys, time, shutil
from collections import deque

LOG = sys.argv[1] if len(sys.argv) > 1 else os.path.join(os.path.dirname(__file__), '..', 'logs', 'build-v1.1.log')
THERM = os.path.join(os.path.dirname(__file__), '..', 'logs', 'thermal.log')
V, M, G, Y, R, D, B, X = '\033[38;5;135m', '\033[38;5;201m', '\033[38;5;84m', '\033[38;5;220m', '\033[38;5;203m', '\033[38;5;245m', '\033[1m', '\033[0m'

def temp():
    try:
        out = subprocess.run(['sensors'], capture_output=True, text=True).stdout
        return int(float(re.search(r'Package id 0:\s+\+([\d.]+)', out).group(1)))
    except Exception: return None

def progress():
    try:
        with open(LOG, 'rb') as f:
            f.seek(max(0, os.path.getsize(LOG) - 4000)); tail = f.read().decode('utf-8', 'replace')
    except OSError: return None, '', ''
    pct = re.findall(r'\((\d+)%\) done', tail)
    try: steps = re.findall(r'^==> (.*)$', open(LOG, encoding='utf-8', errors='replace').read(), re.M)
    except OSError: steps = []
    last = re.split(r'[\r\n]', tail.strip())[-1][-90:] if tail.strip() else ''
    return (int(pct[-1]) if pct else None), (steps[-1] if steps else ''), last

def wim_state():
    try:
        pid = subprocess.run(['pgrep', '-x', 'wimlib-imagex'], capture_output=True, text=True).stdout.split()
        if not pid: return None
        st = open(f'/proc/{pid[0]}/stat').read().split(')')[1].split()[0]
        return 'durdu' if st == 'T' else 'çalışıyor'
    except Exception: return None

def build_running():
    return subprocess.run(['pgrep', '-f', r'^bash \./build\.sh'], capture_output=True).returncode == 0

SPARK = ' ▁▂▃▄▅▆▇█'
temps, hist = deque(maxlen=600), deque(maxlen=600)   # (zaman, yüzde)
t0 = time.time()
print('\033[?25l', end='')
try:
    while True:
        w = shutil.get_terminal_size().columns
        t, (pct, step, last), ws = temp(), progress(), wim_state()
        if t is not None: temps.append(t)
        if pct is not None and (not hist or hist[-1][1] != pct): hist.append((time.time(), pct))
        out = ['\033[H\033[2J', f'{B}{V}  ExodusOS{M} ISO derlemesi{X}   {D}{time.strftime("%H:%M:%S")}{X}\n']
        out.append(f'  {D}Adım:{X} {step or "-"}\n')
        bw = max(10, w - 20)
        if pct is not None:
            fill = int(bw * pct / 100)
            out.append(f'\n  {V}{"█" * fill}{D}{"░" * (bw - fill)}{X} {B}{pct:3d}%{X}\n')
            win = [h for h in hist if h[0] >= time.time() - 180]   # son 3 dakikanın hızı (duraklamalar dahil)
            if len(win) >= 2 and win[-1][1] > win[0][1] and time.time() - win[0][0] >= 30:
                rate = (win[-1][1] - win[0][1]) / (time.time() - win[0][0])
                eta = (100 - pct) / rate if rate > 0 else 0
                out.append(f'  {D}Kalan (tahmini):{X} {int(eta // 60)} dk {int(eta % 60):02d} sn   {D}hız:{X} %{rate * 60:.1f}/dk\n')
            else: out.append(f'  {D}Kalan: hesaplanıyor...{X}\n')
        else:
            out.append(f'\n  {D}{last}{X}\n\n')
        if ws: out.append(f'  {D}Sıkıştırma:{X} {(G if ws == "çalışıyor" else Y) + ws + X}\n')
        # sıcaklık grafiği
        if temps:
            c = R if temps[-1] >= 95 else Y if temps[-1] >= 85 else G
            out.append(f'\n  {D}İşlemci sıcaklığı:{X} {c}{B}{temps[-1]}°C{X}   {D}en yüksek {max(temps)}°C · sınır 98°C (94°C\'de sürer){X}\n')
            gw = max(10, w - 12); data = list(temps)[-gw:]; lo, hi = 60, 100
            rows = 8
            for r in range(rows, 0, -1):
                level = lo + (hi - lo) * r / rows
                line = ''
                for v in data:
                    h = (v - lo) / (hi - lo) * rows
                    ch = '█' if h >= r else SPARK[int((h - (r - 1)) * 8)] if h > r - 1 else ' '
                    col = R if v >= 95 else Y if v >= 85 else G
                    line += col + ch
                lab = f'{int(level):3d}°' if r in (rows, rows // 2, 1) else '    '
                out.append(f'  {D}{lab}{X}│{line}{X}\n')
            out.append(f'      └{"─" * len(data)}\n      {D}son {len(data) * 2 // 60} dk {len(data) * 2 % 60} sn{X}\n')
        try:
            ev = [l.strip() for l in open(THERM, encoding='utf-8') if l.strip()][-3:]
            out.append(f'\n  {D}Isı koruması:{X} ' + f'  {D}|{X}  '.join(ev) + '\n')
        except OSError: pass
        if not build_running():
            out.append(f'\n  {G}{B}Derleme bitti.{X} {D}{last}{X}\n')
            print(''.join(out), end='', flush=True); break
        print(''.join(out), end='', flush=True)
        time.sleep(2)
except KeyboardInterrupt: pass
finally: print('\033[?25h')
