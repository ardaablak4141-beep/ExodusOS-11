#!/usr/bin/env python3
"""Test sanal makinesini QEMU monitörü üzerinden yönetir.

  vmctl.py shot dosya.png        ekran görüntüsü
  vmctl.py key ret               tuş (QEMU sendkey adları: ret, tab, esc, alt-f4, shift-tab ...)
  vmctl.py key tab tab ret       birden çok tuş sırayla
  vmctl.py type "metin"          ABD klavye düzeniyle yazar (harf, rakam, boşluk, - . _)
  vmctl.py typetr "metin"        Türkçe Q klavye düzeniyle yazar (kurulu sistemde)
  vmctl.py click X Y             fare tıklaması (ekran pikseli; usb-tablet gerekir)
  vmctl.py cmd "info status"     ham monitör komutu
"""
import socket
import sys
import time
from pathlib import Path

import os
SOCK = Path(__file__).resolve().parent.parent / "vm" / os.environ.get("VM_NAME", "exodus") / "monitor.sock"


def hmp(cmd, wait=0.3):
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(str(SOCK))
    s.settimeout(2)
    try:
        s.recv(4096)
    except socket.timeout:
        pass
    s.sendall((cmd + "\n").encode())
    time.sleep(wait)
    out = b""
    try:
        while True:
            chunk = s.recv(65536)
            if not chunk:
                break
            out += chunk
    except socket.timeout:
        pass
    s.close()
    return out.decode(errors="replace")


KEYMAP = {" ": "spc", "-": "minus", ".": "dot", "_": "shift-minus", "/": "slash", ",": "comma",
          ":": "shift-semicolon", "\n": "ret", "@": "shift-2", "!": "shift-1",
          "$": "shift-4", "&": "shift-7", "\\": "backslash", '"': "shift-apostrophe", "'": "apostrophe",
          ";": "semicolon", "(": "shift-9", ")": "shift-0", "=": "equal", "+": "shift-equal", "*": "shift-8",
          "%": "shift-5", "#": "shift-3", "|": "shift-backslash", "?": "shift-slash", "<": "shift-comma",
          ">": "shift-dot", "[": "bracket_left", "]": "bracket_right", "{": "shift-bracket_left", "}": "shift-bracket_right"}


# Türkçe Q klavye: karakter -> QEMU tuş adı (ABD tuş konumları)
KEYMAP_TR = {" ": "spc", ".": "slash", ":": "shift-slash", ",": "backslash", ";": "shift-backslash",
             "-": "equal", "_": "shift-equal", "*": "minus", "?": "shift-minus", "/": "shift-7",
             "\\": "alt_r-minus", '"': "grave", "'": "shift-2", "(": "shift-8", ")": "shift-9",
             "=": "shift-0", "+": "shift-4", "&": "shift-6", "%": "shift-5", "!": "shift-1",
             "$": "alt_r-4", "{": "alt_r-7", "}": "alt_r-0", "[": "alt_r-8", "]": "alt_r-9",
             "|": "alt_r-equal", "@": "alt_r-q", "#": "alt_r-3", "<": "less", ">": "shift-less",
             "i": "apostrophe", "İ": "shift-apostrophe", "ı": "i", "I": "shift-i", "\n": "ret"}


def hmp_many(cmds, gap=0.07):
    """Birden çok monitör komutunu tek bağlantıdan gönderir (hızlı yazma)."""
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(str(SOCK))
    for c in cmds:
        s.sendall((c + "\n").encode())
        time.sleep(gap)
    time.sleep(0.2)
    s.close()


def type_tr(text):
    keys = []
    for ch in text:
        if ch in KEYMAP_TR:
            k = KEYMAP_TR[ch]
        elif ch.isupper():
            k = "shift-" + ch.lower()
        else:
            k = ch
        keys.append(f"sendkey {k}")
    hmp_many(keys)


def type_text(text):
    keys = []
    for ch in text:
        if ch in KEYMAP:
            k = KEYMAP[ch]
        elif ch.isupper():
            k = "shift-" + ch.lower()
        else:
            k = ch
        keys.append(f"sendkey {k}")
    hmp_many(keys)


def screen_size():
    from PIL import Image
    tmp = "/tmp/_vm_size.ppm"
    hmp(f"screendump {tmp}", 0.6)
    return Image.open(tmp).size


def qmp(cmd, args=None):
    import json
    s = socket.socket(socket.AF_UNIX, socket.SOCK_STREAM)
    s.connect(str(SOCK.with_name("qmp.sock")))
    f = s.makefile("rw")
    f.readline()
    for c in ({"execute": "qmp_capabilities"}, {"execute": cmd, **({"arguments": args} if args else {})}):
        f.write(json.dumps(c) + "\n"); f.flush()
        while True:
            r = json.loads(f.readline())
            if "return" in r or "error" in r:
                break
    s.close()
    return r


def click(x, y):
    """Mutlak fare tıklaması (usb-tablet, QMP input-send-event)."""
    w, h = screen_size()
    ax, ay = int(x * 32767 / (w - 1)), int(y * 32767 / (h - 1))
    move = [{"type": "abs", "data": {"axis": "x", "value": ax}},
            {"type": "abs", "data": {"axis": "y", "value": ay}}]
    qmp("input-send-event", {"events": move})
    time.sleep(0.05)
    qmp("input-send-event", {"events": [{"type": "btn", "data": {"down": True, "button": "left"}}]})
    time.sleep(0.05)
    qmp("input-send-event", {"events": [{"type": "btn", "data": {"down": False, "button": "left"}}]})


def shot(path):
    from PIL import Image
    tmp = Path(path).with_suffix(".ppm")
    hmp(f"screendump {tmp}", 0.8)
    for _ in range(20):
        if tmp.exists() and tmp.stat().st_size > 0:
            break
        time.sleep(0.2)
    Image.open(tmp).save(path)
    tmp.unlink()
    print(path)


if __name__ == "__main__":
    a = sys.argv[1:]
    if not a:
        print(__doc__)
    elif a[0] == "shot":
        shot(a[1])
    elif a[0] == "key":
        hmp_many([f"sendkey {k}" for k in a[1:]], 0.12)
    elif a[0] == "typetr":
        type_tr(a[1])
    elif a[0] == "type":
        type_text(a[1])
    elif a[0] == "click":
        click(int(a[1]), int(a[2]))
    elif a[0] == "cmd":
        print(hmp(a[1], 0.5))
