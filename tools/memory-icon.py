#!/usr/bin/env python3
"""ExodusMemory simgesi: kullanıcının RAM + fırça + X logosu (şeffaf zeminli).
Kaynak: branding/source/memory-logo-src.webp. Çıktı: memory-opt/memory.ico (EXE simgesi), toolbox/assets/memory.png
"""
import sys
from pathlib import Path
import numpy as np
from PIL import Image, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
sys.path.insert(0, str(ROOT / "tools"))
from importlib import import_module
write_ico = import_module("toolbox-icon").write_ico

SRC = ROOT / "branding" / "source" / "memory-logo-src.webp"


def build():
    im = Image.open(SRC).convert("RGBA")
    a = np.asarray(im).copy()
    a[..., 3][a[..., 3] < 40] = 0                       # kenardaki silik toz noktaları
    im = Image.fromarray(a, "RGBA")
    im = im.crop(im.getbbox())
    s = max(im.size)
    sq = Image.new("RGBA", (s, s), (0, 0, 0, 0))
    sq.alpha_composite(im, ((s - im.width) // 2, (s - im.height) // 2))
    logo = sq.resize((1024, 1024), Image.LANCZOS)
    (ROOT / "branding" / "memory").mkdir(parents=True, exist_ok=True)
    logo.save(ROOT / "branding" / "memory" / "memory-logo.png")
    logo.resize((256, 256), Image.LANCZOS).save(ROOT / "toolbox" / "assets" / "memory.png")
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    imgs = {z: logo.resize((z, z), Image.LANCZOS) for z in sizes}
    for z in (16, 20, 24, 32):
        imgs[z] = imgs[z].filter(ImageFilter.UnsharpMask(radius=0.6, percent=60, threshold=0))
    write_ico(ROOT / "memory-opt" / "memory.ico", [imgs[z] for z in sizes])


if __name__ == "__main__":
    build()
    print("memory.ico, memory.png üretildi")
