#!/usr/bin/env python3
"""ExodusOS Toolbox simgesi: kullanıcının verdiği çanta + X logosunu gri zeminden ayırır.

Kaynak: branding/source/toolbox/toolbox-logo-src.webp (1536x1024)
Kesim, logonun ölçülmüş geometrisiyle (yuvarlak gövde + sap halkası) yapılır; böylece kenarlar
gürültülü zeminden etkilenmez ve net olur.
Çıktı: branding/toolbox/toolbox-logo.png (1024, şeffaf), toolbox/assets/mark.png, toolbox/assets/exodus.ico
"""
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter

ROOT = Path(__file__).resolve().parent.parent
SRC = ROOT / "branding" / "source" / "toolbox" / "toolbox-logo-src.webp"

# Kaynak görüntüde ölçülen geometri (piksel)
BODY = (514, 357, 1022, 676, 40)          # x0, y0, x1, y1, köşe yarıçapı
HANDLE_OUT = (639, 280, 897, 380, 30)
HANDLE_IN = (670, 306, 867, 380, 9)
CROP = (490, 201, 1046, 757)               # kare, gövde ortalı


def mask(size, ss=4):
    m = Image.new("L", (size[0] * ss, size[1] * ss), 0)
    d = ImageDraw.Draw(m)
    s = lambda b: [v * ss for v in b[:4]]
    d.rounded_rectangle(s(HANDLE_OUT), HANDLE_OUT[4] * ss, fill=255)
    d.rounded_rectangle(s(HANDLE_IN), HANDLE_IN[4] * ss, fill=0)
    d.rounded_rectangle(s(BODY), BODY[4] * ss, fill=255)
    m = m.filter(ImageFilter.MinFilter(5))           # ~1 px içeri: koyu hale kenara sızmasın
    return m.resize(size, Image.LANCZOS)


def write_ico(path, images):
    """Klasik ICO: 256 dışındaki boyutlar 32 bit BMP (DIB) olarak.
    PIL tüm boyutları PNG yazar; Windows kabuğu küçük boyutlarda PNG okuyamayıp genel simge gösterir."""
    import io, struct
    blobs = []
    for im in images:
        w, h = im.size
        if w >= 256:
            b = io.BytesIO(); im.save(b, "PNG"); blobs.append(b.getvalue()); continue
        px = im.convert("RGBA").transpose(Image.FLIP_TOP_BOTTOM).tobytes("raw", "BGRA")
        mask_row = ((w + 31) // 32) * 4
        hdr = struct.pack("<IiiHHIIiiII", 40, w, h * 2, 1, 32, 0, len(px) + mask_row * h, 0, 0, 0, 0)
        blobs.append(hdr + px + b"\0" * (mask_row * h))
    out = struct.pack("<HHH", 0, 1, len(images))
    off = 6 + 16 * len(images)
    for im, b in zip(images, blobs):
        w = im.size[0]
        out += struct.pack("<BBBBHHII", w % 256, w % 256, 0, 0, 1, 32, len(b), off)
        off += len(b)
    Path(path).write_bytes(out + b"".join(blobs))


def build():
    im = Image.open(SRC).convert("RGB")
    rgba = im.convert("RGBA")
    rgba.putalpha(mask(im.size))
    logo = rgba.crop(CROP).resize((1024, 1024), Image.LANCZOS)
    out = ROOT / "branding" / "toolbox"
    out.mkdir(parents=True, exist_ok=True)
    logo.save(out / "toolbox-logo.png")

    tb = ROOT / "toolbox" / "assets"
    tb.mkdir(parents=True, exist_ok=True)
    logo.resize((280, 280), Image.LANCZOS).save(tb / "mark.png")
    sizes = [16, 20, 24, 32, 40, 48, 64, 128, 256]
    imgs = {s: logo.resize((s, s), Image.LANCZOS) for s in sizes}
    for s in (16, 20, 24, 32):  # küçük boyutlarda hafif keskinleştir
        imgs[s] = imgs[s].filter(ImageFilter.UnsharpMask(radius=0.6, percent=60, threshold=0))
    write_ico(tb / "exodus.ico", [imgs[s] for s in sizes])
    return logo


if __name__ == "__main__":
    build()
    print("toolbox-logo.png, mark.png, exodus.ico üretildi")
