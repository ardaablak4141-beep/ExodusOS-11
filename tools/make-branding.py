#!/usr/bin/env python3
"""ExodusOS marka görsellerini vektör logodan (tools/logo.py -> branding/logo/) üretir.

Çıktılar (branding/):
  wallpaper.jpg     3840x2160  masaüstü (source/wallpaper.png varsa o, yoksa logo + mor ışıma)
  lockscreen.jpg    3840x2160  kilit ekranı (tools/scene.py: gezegen, dağlar, göl; saat alanı boş)
  oemlogo.bmp       120x120    Ayarlar > Sistem > Hakkında logosu
  icon.png          256x256    şeffaf X işareti
  mark.png / wordmark.png      kırpılmış şeffaf parçalar
  brand-sheet.png              palet + önizleme sayfası

Kullanım: python3 tools/make-branding.py
"""
import math
from pathlib import Path
from PIL import Image, ImageDraw, ImageFilter, ImageFont

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "branding"

import json

TOKENS = json.loads((OUT / "tokens.json").read_text(encoding="utf-8"))


def tok(name):
    h = TOKENS["color"][name]["hex"].lstrip("#")
    return tuple(int(h[i:i + 2], 16) for i in (0, 2, 4))


# Palet — branding/tokens.json tek kaynaktır
VOID, SURFACE, RAISED, LINE = tok("void"), tok("surface"), tok("raised"), tok("line")
INK, VIOLET, INDIGO, MAGENTA = tok("ink"), tok("violet"), tok("indigo"), tok("magenta")
SILVER, STEEL = tok("silver"), tok("steel")

PALETTE = [("Void", VOID), ("Ink", INK), ("Violet", VIOLET),
           ("Indigo", INDIGO), ("Magenta", MAGENTA), ("Silver", SILVER), ("Steel", STEEL)]



def rim(img, color=None, radius=None, strength=0.75):
    """Logonun arkasına yumuşak ayırıcı ışık: koyu zeminde siyah kolun
    (Ink, Void üzerinde 1.13:1) kaybolmasını önler. Logonun kendisi değişmez."""
    color = color or INDIGO
    radius = radius or max(4, img.height // 40)
    pad = radius * 3
    canvas = Image.new("RGBA", (img.width + pad * 2, img.height + pad * 2), (0, 0, 0, 0))
    a = Image.new("L", canvas.size, 0)
    a.paste(img.getchannel("A"), (pad, pad))
    a = a.filter(ImageFilter.MaxFilter(5)).filter(ImageFilter.GaussianBlur(radius))
    glow = Image.new("RGBA", canvas.size, color + (0,))
    glow.putalpha(a.point(lambda v: int(v * strength)))
    canvas = Image.alpha_composite(canvas, glow)
    canvas.alpha_composite(img, (pad, pad))
    return canvas, pad


def hexc(c):
    return "#%02X%02X%02X" % c


def fit(img, w=None, h=None):
    if w:
        h2 = round(img.height * w / img.width)
        return img.resize((w, h2), Image.LANCZOS)
    w2 = round(img.width * h / img.height)
    return img.resize((w2, h), Image.LANCZOS)


def radial_glow(size, center, radius, color, strength):
    """Yumuşak dairesel ışıma katmanı."""
    w, h = size
    small = Image.new("L", (w // 8, h // 8), 0)
    d = ImageDraw.Draw(small)
    cx, cy, r = center[0] // 8, center[1] // 8, radius // 8
    d.ellipse([cx - r, cy - r * 0.62, cx + r, cy + r * 0.62], fill=int(255 * strength))
    mask = small.filter(ImageFilter.GaussianBlur(r * 0.45)).resize((w, h), Image.BICUBIC)
    layer = Image.new("RGBA", (w, h), color + (0,))
    layer.putalpha(mask)
    return layer


def orbit(size, center, rx, ry, angle, color, width, alpha, start=0, end=360):
    """Logodaki yörünge halkasını ekran ölçeğinde tekrar eden ince elips."""
    w, h = size
    s = 2  # süpersampling
    layer = Image.new("RGBA", (w * s, h * s), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    cx, cy = center[0] * s, center[1] * s
    pts = []
    for i in range(start * 4, end * 4 + 1):
        t = math.radians(i / 4)
        x, y = rx * s * math.cos(t), ry * s * math.sin(t)
        ca, sa = math.cos(math.radians(angle)), math.sin(math.radians(angle))
        pts.append((cx + x * ca - y * sa, cy + x * sa + y * ca))
    d.line(pts, fill=color + (alpha,), width=width * s, joint="curve")
    layer = layer.resize((w, h), Image.LANCZOS)
    glow = layer.filter(ImageFilter.GaussianBlur(width * 3))
    return Image.alpha_composite(glow, layer)


def vignette(size, amount=0.55):
    w, h = size
    small = Image.new("L", (w // 10, h // 10), 0)
    d = ImageDraw.Draw(small)
    d.ellipse([-w // 40, -h // 30, w // 10 + w // 40, h // 10 + h // 30], fill=255)
    mask = small.filter(ImageFilter.GaussianBlur(w // 60)).resize((w, h), Image.BICUBIC)
    dark = Image.new("RGBA", (w, h), (0, 0, 0, int(255 * amount)))
    inv = mask.point(lambda v: 255 - v)
    dark.putalpha(inv.point(lambda v: int(v * amount)))
    return dark


def background(size, glow_center, glow_r):
    w, h = size
    bg = Image.new("RGBA", size, VOID + (255,))
    bg = Image.alpha_composite(bg, radial_glow(size, glow_center, int(glow_r * 1.5), INDIGO, 0.22))
    bg = Image.alpha_composite(bg, radial_glow(size, glow_center, int(glow_r * 0.7), VIOLET, 0.14))
    return bg


def wallpaper(logo, size=(3840, 2160)):
    w, h = size
    center = (w // 2, int(h * 0.46))
    bg = background(size, center, int(h * 0.42))
    bg = Image.alpha_composite(bg, orbit(size, center, int(w * 0.44), int(h * 0.16), -16,
                                         VIOLET, max(3, h // 600), 190, 195, 350))
    bg = Image.alpha_composite(bg, orbit(size, center, int(w * 0.50), int(h * 0.20), -16,
                                         INDIGO, max(2, h // 1000), 120, 15, 165))
    bg = Image.alpha_composite(bg, vignette(size))
    lg = fit(logo, w=min(int(w * 0.34), logo.width))  # kaynaktan büyük çizme
    lg, pad = rim(lg)
    bg.alpha_composite(lg, (center[0] - lg.width // 2, center[1] - lg.height // 2))
    return bg.convert("RGB")


def lockscreen(mark, size=(3840, 2160)):
    w, h = size
    center = (int(w * 0.5), int(h * 0.64))  # üstte saat için boşluk
    bg = background(size, center, int(h * 0.38))
    bg = Image.alpha_composite(bg, orbit(size, center, int(w * 0.40), int(h * 0.15), -16,
                                         VIOLET, max(3, h // 700), 170, 195, 350))
    bg = Image.alpha_composite(bg, vignette(size, 0.65))
    mk = fit(mark, h=min(int(h * 0.34), mark.height))  # büyütme yok -> bulanıklık yok
    mk, pad = rim(mk)
    faded = mk.copy()
    faded.putalpha(mk.getchannel("A").point(lambda v: int(v * 0.9)))
    bg.alpha_composite(faded, (center[0] - mk.width // 2, center[1] - mk.height // 2))
    return bg.convert("RGB")


def hd(path):
    """Yapay zekâ ile 4K'ya büyütülmüş sürüm varsa onu kullan (branding/source/hd/)."""
    path = Path(path)
    rel = path.relative_to(OUT / "source")
    cand = OUT / "source" / "hd" / "__".join(rel.parts)
    return cand if cand.exists() else path


def cover(img, size):
    """Görseli oranı bozmadan hedefi tamamen kaplayacak şekilde ölçekle ve ortadan kırp."""
    w, h = size
    scale = max(w / img.width, h / img.height)
    big = img.resize((round(img.width * scale), round(img.height * scale)), Image.LANCZOS)
    if scale > 1:  # büyütmede kenarları hafif netleştir
        big = big.filter(ImageFilter.UnsharpMask(radius=2, percent=60, threshold=2))
    x, y = (big.width - w) // 2, (big.height - h) // 2
    return big.crop((x, y, x + w, y + h))


def square_mark(mark, size, pad_ratio=0.08, bg=None):
    canvas = Image.new("RGBA", (size, size), (bg + (255,)) if bg else (0, 0, 0, 0))
    inner = int(size * (1 - 2 * pad_ratio))
    mk = mark.copy()
    mk.thumbnail((inner, inner), Image.LANCZOS)
    canvas.alpha_composite(mk, ((size - mk.width) // 2, (size - mk.height) // 2))
    return canvas


def font(size, bold=False):
    for c in (["/usr/share/fonts/truetype/noto/NotoSans-Bold.ttf"] if bold else []) + [
        "/usr/share/fonts/truetype/noto/NotoSans-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans.ttf",
    ]:
        if Path(c).exists():
            return ImageFont.truetype(c, size)
    return ImageFont.load_default()


WALLPAPERS = [("xplanet", "ExodusOS X"), ("logo", "ExodusOS Logo"), ("gezegen", "ExodusOS Gezegen"), ("dalga", "ExodusOS Dalga"),
              ("neon-sehir", "ExodusOS Neon Şehir"), ("galaksi", "ExodusOS Galaksi"),
              ("gol", "ExodusOS Göl")]


def write_themes(folder, choices):
    """Her duvar kağıdı için bir Windows teması + slayt gösterisi teması.
    Ayarlar > Kişiselleştirme > Temalar'da görünür. UTF-16 LE (Türkçe karakterler için)."""
    folder.mkdir(exist_ok=True)
    for f in folder.glob("*.theme"):
        f.unlink()
    accent = "0XC4%02X%02X%02X" % VIOLET

    def theme(display, desktop_block):
        return "\r\n".join([
            "; ExodusOS teması - tools/make-branding.py tarafından üretildi",
            "[Theme]", f"DisplayName={display}", "",
            "[Control Panel\\Desktop]", *desktop_block, "TileWallpaper=0", "WallpaperStyle=10", "",
            "[VisualStyles]", "Path=%SystemRoot%\\resources\\Themes\\Aero\\Aero.msstyles",
            "ColorStyle=NormalColor", "Size=NormalSize", "AutoColorization=0",
            f"ColorizationColor={accent}", "SystemMode=Dark", "AppMode=Dark", "",
            "[MasterThemeSelector]", "MTSM=RJSPBS", "",
        ]) + "\r\n"

    def save(path, text):
        path.write_bytes(b"\xff\xfe" + text.encode("utf-16-le"))

    for name, title, _ in choices:
        save(folder / ("exodus.theme" if name == "exodus" else f"exodus-{name}.theme"),
             theme(title, [f"Wallpaper=%SystemRoot%\\Web\\Wallpaper\\ExodusOS\\{name}.jpg"]))
    slide = theme("ExodusOS Slayt Gösterisi", ["Wallpaper="]).replace(
        "[MasterThemeSelector]",
        "[Slideshow]\r\nInterval=1800000\r\nShuffle=1\r\n"
        "ImagesRootPath=%SystemRoot%\\Web\\Wallpaper\\ExodusOS\r\n\r\n[MasterThemeSelector]")
    save(folder / "exodus-slayt.theme", slide)


def brand_sheet(logo, logo_light, mark, mark_small, wp, ls, options=()):
    W, H = 1600, 2000
    sheet = Image.new("RGBA", (W, H), SURFACE + (255,))
    d = ImageDraw.Draw(sheet)
    d.text((60, 40), "ExodusOS — Marka", font=font(44, True), fill=SILVER)
    d.text((60, 100), "Palet, ikon boyutları ve sistem görselleri", font=font(22), fill=STEEL)

    # Logo açık ve koyu zeminde
    for i, (bgc, label) in enumerate([((255, 255, 255), "Açık zemin"), (VOID, "Koyu zemin")]):
        x = 60 + i * 750
        d.rounded_rectangle([x, 160, x + 720, 540], 18, fill=bgc)
        lg = fit(logo_light if i == 0 else logo, h=340)
        sheet.alpha_composite(lg, (x + (720 - lg.width) // 2, 160 + (380 - lg.height) // 2))
        d.text((x, 550), label, font=font(18), fill=STEEL)

    # Palet
    y = 610
    for i, (name, c) in enumerate(PALETTE):
        x = 60 + i * 212
        d.rounded_rectangle([x, y, x + 190, y + 110], 14, fill=c, outline=LINE, width=2)
        d.text((x, y + 120), name, font=font(20, True), fill=SILVER)
        d.text((x, y + 148), hexc(c), font=font(18), fill=STEEL)

    # İkon boyutları
    y = 820
    d.text((60, y), "İkon boyutları", font=font(22, True), fill=SILVER)
    x = 60
    for s in (256, 128, 64, 48, 32, 16):
        ic = square_mark(mark_small if s <= 48 else mark, s, 0.04)
        top = y + 50 + 256 - s
        d.rounded_rectangle([x - 6, top - 6, x + s + 6, y + 50 + 256 + 6], 8, fill=RAISED)
        sheet.alpha_composite(ic, (x, top))
        d.text((x, y + 312), f"{s}px", font=font(16), fill=STEEL)
        x += s + 40

    # Duvar kağıdı ve kilit ekranı
    y = 1200
    for i, (img, label) in enumerate([(wp, "Masaüstü"), (ls, "Kilit ekranı")]):
        x = 60 + i * 750
        th = img.copy()
        th.thumbnail((720, 405), Image.LANCZOS)
        sheet.paste(th, (x, y))
        d.text((x, y + th.height + 8), label, font=font(18), fill=STEEL)
    # Seçenekler
    y = 1740
    d.text((60, y - 40), "Duvar kağıdı / kilit ekranı seçenekleri", font=font(22, True), fill=SILVER)
    for i, (title, img) in enumerate(options[:5]):
        x = 60 + i * 300
        th = img.copy()
        th = cover(th, (280, 158))
        sheet.paste(th, (x, y))
        d.text((x, y + 166), title.replace("ExodusOS ", ""), font=font(16), fill=STEEL)
    return sheet.convert("RGB")


if __name__ == "__main__":
    import logo as vector_logo
    vector_logo.build()   # SVG/PNG logolar: branding/logo/
    L = OUT / "logo"
    logo = Image.open(L / "exodus-logo.png").convert("RGBA")
    logo_light = Image.open(L / "exodus-logo-light.png").convert("RGBA")
    mark = Image.open(L / "exodus-mark.png").convert("RGBA")
    mark_light = Image.open(L / "exodus-mark-light.png").convert("RGBA")
    mark_small = Image.open(L / "exodus-mark-small.png").convert("RGBA")

    def icon_src(size):
        return mark_small if size <= 48 else mark

    square_mark(mark, 256, 0.04).save(OUT / "icon.png")

    # Özel duvar kağıdı varsa onu kullan, yoksa logodan üret
    custom = OUT / "source" / "wallpaper.png"
    if custom.exists():
        wp = cover(Image.open(hd(custom)).convert("RGB"), (3840, 2160))
    else:
        wp = wallpaper(logo)
    # Kilit ekranı: özel görsel varsa o, yoksa tools/scene.py ile çizilir
    custom_ls = OUT / "source" / "lockscreen.png"
    if custom_ls.exists():
        ls = cover(Image.open(hd(custom_ls)).convert("RGB"), (3840, 2160))
    else:
        from scene import lockscreen_scene
        ls = lockscreen_scene((3840, 2160), {"void": VOID, "violet": VIOLET, "magenta": MAGENTA,
                                             "indigo": INDIGO, "line": LINE}, mark=mark)
    wp.save(OUT / "wallpaper.jpg", quality=97, subsampling=0)
    # Kurulum sihirbazı arka planı: ExodusOS X (gezegen) görseli
    inst_src = OUT / "source" / "wallpapers" / "xplanet.png"
    if inst_src.exists():
        cover(Image.open(hd(inst_src)).convert("RGB"), (1920, 1080)).save(OUT / "installer-bg.jpg", quality=94)
    ls.save(OUT / "lockscreen.jpg", quality=97, subsampling=0)

    # Kullanıcının seçebileceği duvar kağıtları (masaüstü veya kilit ekranı)
    # Ad, görünen isim. Sıra = Ayarlar'daki sıra. Büyütme yapılmaz; Windows "Doldur" ile ölçekler.
    WP = OUT / "wallpapers"
    WP.mkdir(exist_ok=True)
    for f in WP.glob("*.jpg"):
        f.unlink()
    # Masaüstü ve kilit ekranı aynı görselse tek seçenek olarak listelenir
    choices = [("exodus", "ExodusOS", wp)] + ([] if list(wp.getdata(band=0))[::9973] == list(ls.getdata(band=0))[::9973] else [("ufuk", "ExodusOS Ufuk", ls)])
    for name, title in WALLPAPERS:
        src = OUT / "source" / "wallpapers" / f"{name}.png"
        if src.exists():
            choices.append((name, title, cover(Image.open(hd(src)).convert("RGB"), (3840, 2160))))
    for name, title, img in choices:
        img.save(WP / f"{name}.jpg", quality=97, subsampling=0)
    write_themes(OUT / "themes", choices)
    # Toolbox Görünüm sayfası için hazır önizlemeler (4K resmi açılışta çözmek yavaş)
    TH = ROOT / "toolbox" / "assets" / "thumbs"
    TH.mkdir(parents=True, exist_ok=True)
    for f in TH.glob("*.jpg"):
        f.unlink()
    for name, title, img in choices:
        img.resize((560, 315), Image.LANCZOS).save(TH / f"{name}.jpg", quality=88)

    # OEM logosu: BMP alfa desteklemez -> beyaz zemine bas (Ayarlar açık temada beyaz kart)
    oem = square_mark(mark_light, 120, 0.06, bg=(255, 255, 255)).convert("RGB")
    oem.save(OUT / "oemlogo.bmp")

    # Varsayılan kullanıcı resmi (Başlat menüsü / giriş ekranı)
    ua = OUT / "user"
    ua.mkdir(exist_ok=True)
    for s in (448, 192, 48, 40, 32):
        pic = square_mark(icon_src(s), s, 0.14, bg=VOID).convert("RGB")
        pic.save(ua / ("user.png" if s == 448 else f"user-{s}.png"))
    square_mark(mark, 448, 0.14, bg=VOID).convert("RGB").save(ua / "user.bmp")

    # Toolbox varlıkları (kenar menü logosu + .ico): çanta + X Toolbox logosundan
    import importlib
    importlib.import_module("toolbox-icon").build()

    brand_sheet(logo, logo_light, mark, mark_small, wp, ls,
                [(t, im) for n, t, im in choices[2:]]).save(OUT / "brand-sheet.png")
    wp.resize((960, 540), Image.LANCZOS).save(OUT / "preview.png")
    print("Üretildi:", ", ".join(p.name for p in sorted(OUT.iterdir()) if p.is_file()))
