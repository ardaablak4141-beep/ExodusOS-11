#!/usr/bin/env python3
"""Test sanal makinesinde onay penceresi (UAC) görünürse 'Yes/Evet'e tıklar. Görünmüyorsa hiçbir şeye dokunmaz.
Kullanım: VM_NAME=fresh python3 tools/uac-yes.py [bekleme_sn]"""
import sys, time, subprocess
from pathlib import Path
from PIL import Image
here = Path(__file__).resolve().parent
shot = Path('/tmp/exodus-uac.png')
deadline = time.time() + float(sys.argv[1] if len(sys.argv) > 1 else 60)
while time.time() < deadline:
    subprocess.run([sys.executable, str(here / 'vmctl.py'), 'shot', str(shot)], capture_output=True)
    p = Image.open(shot).convert('RGB').getpixel((1100, 700))
    if (p[0] < 110 and 170 < p[1] < 215 and p[2] > 230) or (p[0] < 30 and 80 < p[1] < 130 and p[2] > 170):   # mavi 'No' düğmesi (koyu/açık tema)
        subprocess.run([sys.executable, str(here / 'vmctl.py'), 'click', '858', '686'], capture_output=True)
        print('UAC onaylandı'); sys.exit(0)
    time.sleep(2)
print('UAC görünmedi'); sys.exit(1)
