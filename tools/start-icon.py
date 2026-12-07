#!/usr/bin/env python3
"""ExodusOS Başlat düğmesi: kullanıcının E + yörünge + yıldız logosu (beyaz zeminli) -> şeffaf PNG.

Kaynak: branding/source/start-logo-src.webp (şeffafsa saydamlığı kullanılır; beyaz zeminliyse zemin kaldırılır)
Beyaz zemin, renkten geri hesaplanan saydamlıkla kaldırılır (kenarlar yumuşak kalır, beyaz hale olmaz).
Yıldızın parlak beyaz merkezi korunur. Çıktı: payload/windhawk/start.png (96) ve start@2x.png (192),
branding/start-logo.png (1024, önizleme).
"""
from pathlib import Path
import numpy as np
from PIL import Image

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "branding" / "source" / "start-logo-src.webp"


def cutout(im):
    if im.mode == "RGBA" and im.getchannel("A").getextrema()[0] < 10:
        # kaynak zaten şeffaf: kenardaki silik toz noktalarını temizle
        arr = np.asarray(im).copy()
        arr[..., 3][arr[..., 3] < 40] = 0
        from PIL import ImageFilter
        img = Image.fromarray(arr, "RGBA")
        m = img.getchannel("A").point(lambda v: 255 if v > 0 else 0).filter(ImageFilter.MinFilter(3)).filter(ImageFilter.MaxFilter(5))
        arr[..., 3] = np.minimum(arr[..., 3], np.asarray(m))
        img = Image.fromarray(arr, "RGBA")
        return img.crop(img.getbbox())
    a = np.asarray(im.convert("RGB")).astype(np.float32)
    mn = a.min(axis=2)
    # beyazdan uzaklık: logo renkleri koyu/doygun, zemin beyaz
    alpha = np.clip((255.0 - mn) * 1.35, 0, 255)
    # yıldızın parlak merkezi (beyaz ama logonun parçası): merkez çevresinde opak tut
    h, w = mn.shape
    yy, xx = np.mgrid[0:h, 0:w]
    sx, sy = 0.513 * w, 0.497 * h          # yıldız merkezi (kaynakta ölçüldü)
    r = np.hypot(xx - sx, yy - sy)
    star = r < 0.018 * w
    alpha[star] = np.maximum(alpha[star], 255 * np.clip(1 - r[star] / (0.018 * w), 0, 1) ** 0.5)
    af = np.maximum(alpha / 255.0, 1e-3)[..., None]
    rgb = np.clip((a - (1 - af) * 255.0) / af, 0, 255)       # beyazla karışımı geri çöz
    rgb[star] = a[star]
    out = np.dstack([rgb, alpha]).astype(np.uint8)
    img = Image.fromarray(out, "RGBA")
    return img.crop(img.getbbox())


def square(img, size, pad=0.04):
    s = int(size * (1 - 2 * pad))
    im = img.copy(); im.thumbnail((s, s), Image.LANCZOS)
    canvas = Image.new("RGBA", (size, size), (0, 0, 0, 0))
    canvas.alpha_composite(im, ((size - im.width) // 2, (size - im.height) // 2))
    return canvas


def build():
    logo = cutout(Image.open(SRC))
    square(logo, 1024).save(ROOT / "branding" / "start-logo.png")
    wh = ROOT / "payload" / "windhawk"
    square(logo, 192).save(wh / "start@2x.png")
    square(logo, 96).save(wh / "start.png")
    return logo


if __name__ == "__main__":
    build()
    print("start.png, start@2x.png, start-logo.png üretildi")
