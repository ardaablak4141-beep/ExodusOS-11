"""ExodusOS kilit ekranı sahnesi: duvar kağıdıyla aynı dünya (gezegen, dağlar, göl, HUD köşeleri).

Windows 11 kilit ekranı saati üst-ortada (~%8-30 yükseklik) gösterir; o alan sakin tutulur.
Sahne prosedüreldir ve tohumludur: her çalıştırmada aynı görsel çıkar.
"""
import math
import random

import numpy as np
from PIL import Image, ImageChops, ImageDraw, ImageFilter


def _lerp(a, b, t):
    return tuple(int(a[i] + (b[i] - a[i]) * t) for i in range(3))


def _vertical_gradient(w, h, stops):
    """stops: [(y_oranı, renk), ...]"""
    ys = np.linspace(0, 1, h)
    out = np.zeros((h, 3), dtype=np.float32)
    for c in range(3):
        out[:, c] = np.interp(ys, [s[0] for s in stops], [s[1][c] for s in stops])
    arr = np.repeat(out[:, None, :], w, axis=1)
    return Image.fromarray(arr.clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")


def _noise(w, h, scale, seed):
    rng = np.random.default_rng(seed)
    small = rng.random((max(2, h // scale), max(2, w // scale))).astype(np.float32)
    img = Image.fromarray((small * 255).astype(np.uint8), "L").resize((w, h), Image.BICUBIC)
    return img


def _stars(w, h, horizon, seed):
    rnd = random.Random(seed)
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    for _ in range(int(w * h / 9000)):
        x, y = rnd.random() * w, (rnd.random() ** 1.6) * horizon
        r = rnd.choice([1, 1, 1, 1.5, 2, 2.5]) * h / 2160
        a = int(rnd.uniform(60, 230) * (1 - y / horizon) ** 0.5)
        tint = rnd.choice([(255, 255, 255), (220, 200, 255), (200, 170, 255)])
        d.ellipse([x - r, y - r, x + r, y + r], fill=tint + (a,))
    glow = layer.filter(ImageFilter.GaussianBlur(h / 900))
    return Image.alpha_composite(glow, layer)


def _planet(w, h, cx, cy, r, violet, magenta, seed):
    """Koyu gezegen + sol-üst kenarda mor atmosfer ışığı."""
    s = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    disk = Image.new("L", (w, h), 0)
    ImageDraw.Draw(disk).ellipse([cx - r, cy - r, cx + r, cy + r], fill=255)

    # Yüzey: koyu, hafif dokulu
    tex = ImageChops.add(_noise(w, h, 90, seed), _noise(w, h, 22, seed + 1), scale=2.0)
    yy, xx = np.mgrid[0:h, 0:w].astype(np.float32)
    # Işık sol-üstten gelir
    lx, ly = 0.30, -0.95
    nx, ny = (xx - cx) / r, (yy - cy) / r
    lit = np.clip(nx * lx + ny * ly, 0, 1) ** 2.2
    t = np.asarray(tex.filter(ImageFilter.GaussianBlur(r * 0.012)), dtype=np.float32) / 255
    base = np.stack([10 + 60 * lit * t + 8 * t, 8 + 25 * lit * t + 6 * t, 18 + 95 * lit * t + 12 * t], -1)
    surf = Image.fromarray(base.clip(0, 255).astype(np.uint8), "RGB").convert("RGBA")
    surf.putalpha(disk)
    s = Image.alpha_composite(s, surf)

    # Atmosfer kenarı: diskin dış halkası, ışık yönüne göre maskelenmiş
    ring = Image.new("L", (w, h), 0)
    rw = max(3, int(r * 0.007))
    ImageDraw.Draw(ring).ellipse([cx - r, cy - r, cx + r, cy + r], outline=255, width=rw)
    facing = Image.fromarray((np.clip((nx * lx + ny * ly) * 1.3, 0, 1) ** 1.8 * 255).astype(np.uint8), "L")
    ring = ImageChops.multiply(ring, facing)
    for blur, col, k in [(r * 0.10, violet, 0.45), (r * 0.025, violet, 0.7), (r * 0.003, magenta, 0.9)]:
        g = ring.filter(ImageFilter.GaussianBlur(blur)) if blur > 1 else ring
        if blur > 1:
            g = g.point(lambda v: min(255, int(v * 4 * k)))
        lay = Image.new("RGBA", (w, h), col + (0,))
        lay.putalpha(g)
        s = Image.alpha_composite(s, lay)
    return s


def _ridge(w, base_y, amp, rough, seed, peaks=7):
    """Orta nokta kaydırma ile dağ silüeti noktaları."""
    rnd = random.Random(seed)
    n = 2 ** 10
    ys = [0.0] * (n + 1)
    ys[0], ys[n] = rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3)
    step, scale = n, 1.0
    while step > 1:
        half = step // 2
        for i in range(half, n, step):
            ys[i] = (ys[i - half] + ys[i + half]) / 2 + rnd.uniform(-1, 1) * scale
        step, scale = half, scale * rough
    # Birkaç belirgin zirve
    for _ in range(peaks):
        c, width, hgt = rnd.random(), rnd.uniform(0.04, 0.12), rnd.uniform(0.4, 1.0)
        for i in range(n + 1):
            d = abs(i / n - c) / width
            if d < 1:
                ys[i] += hgt * (1 - d) ** 0.9
    lo, hi = min(ys), max(ys)
    return [(i / n * w, base_y - (v - lo) / (hi - lo) * amp) for i, v in enumerate(ys)]


def _mountains(w, h, horizon, violet, seed):
    layer = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    specs = [  # (taban, genlik, pürüz, renk, sis)
        (horizon, h * 0.22, 0.58, (30, 20, 54), 0.55),
        (horizon, h * 0.16, 0.60, (17, 12, 30), 0.35),
        (horizon + h * 0.01, h * 0.08, 0.62, (7, 5, 12), 0.0),
    ]
    for k, (by, amp, rough, col, fog) in enumerate(specs):
        pts = _ridge(w, by, amp, rough, seed + k * 17)
        m = Image.new("L", (w, h), 0)
        ImageDraw.Draw(m).polygon(pts + [(w, h), (0, h)], fill=255)
        top = _lerp(col, (150, 120, 200), 0.22 if k < 2 else 0.08)
        fill = _vertical_gradient(w, h, [(0, top), (max(0.01, (by - amp) / h), top),
                                         (by / h, col), (1, col)])
        # Zirvelerde mor kenar ışığı
        edge = m.filter(ImageFilter.FIND_EDGES).filter(ImageFilter.GaussianBlur(h / 1400))
        edge = edge.point(lambda v: min(255, v * 3))
        fill.putalpha(m)
        layer = Image.alpha_composite(layer, fill)
        lit = Image.new("RGBA", (w, h), _lerp(col, violet, 0.7) + (0,))
        lit.putalpha(edge.point(lambda v: int(v * (0.5 if k < 2 else 0.25))))
        layer = Image.alpha_composite(layer, lit)
        if fog:
            band = Image.new("L", (w, h), 0)
            ImageDraw.Draw(band).rectangle([0, by - amp * 0.15, w, by + h * 0.01], fill=int(255 * fog))
            band = band.filter(ImageFilter.GaussianBlur(h * 0.03))
            fogl = Image.new("RGBA", (w, h), _lerp((40, 20, 80), violet, 0.35) + (0,))
            fogl.putalpha(band)
            layer = Image.alpha_composite(layer, fogl)
    return layer


def _hud(w, h, violet, line):
    """Duvar kağıdındaki açılı panel köşeleri."""
    layer = Image.new("RGBA", (w * 2, h * 2), (0, 0, 0, 0))
    d = ImageDraw.Draw(layer)
    W, H = w * 2, h * 2
    u = H / 1000
    # Sol üst
    d.polygon([(0, 0), (W * 0.20, 0), (W * 0.12, 130 * u), (W * 0.045, 130 * u), (0, 210 * u)],
              fill=(12, 10, 20, 235))
    d.line([(W * 0.20, 0), (W * 0.12, 130 * u), (W * 0.045, 130 * u), (0, 210 * u)],
           fill=line + (255,), width=int(3 * u))
    d.line([(W * 0.07, 150 * u), (0, 250 * u)], fill=violet + (255,), width=int(9 * u))
    # Sağ alt
    d.polygon([(W, H), (W * 0.82, H), (W * 0.88, H - 120 * u), (W * 0.955, H - 120 * u), (W, H - 200 * u)],
              fill=(12, 10, 20, 235))
    d.line([(W * 0.82, H), (W * 0.88, H - 120 * u), (W * 0.955, H - 120 * u), (W, H - 200 * u)],
           fill=line + (255,), width=int(3 * u))
    d.line([(W * 0.93, H - 140 * u), (W, H - 240 * u)], fill=violet + (255,), width=int(9 * u))
    layer = layer.resize((w, h), Image.LANCZOS)
    glow = layer.filter(ImageFilter.GaussianBlur(h / 250))
    return Image.alpha_composite(glow, layer)


def _reflect(img, horizon, lake_top, h):
    """Gölü üst sahnenin yansımasıyla doldur."""
    w = img.width
    depth = h - lake_top
    src = img.crop((0, max(0, lake_top - depth), w, lake_top)).transpose(Image.FLIP_TOP_BOTTOM)
    src = src.resize((w, depth))
    # Dalgalı, yatay bulanık
    src = src.filter(ImageFilter.BoxBlur(2)).resize((w // 6, depth), Image.BILINEAR).resize((w, depth), Image.BICUBIC)
    dark = Image.new("RGBA", src.size, (4, 3, 8, 255))
    fade = Image.linear_gradient("L").resize((w, depth)).point(lambda v: int(70 + v * 0.65))
    out = Image.composite(dark, src, fade)
    # Su çizgileri
    rnd = random.Random(7)
    d = ImageDraw.Draw(out)
    for _ in range(140):
        y = rnd.random() ** 1.7 * depth
        x = rnd.uniform(0.15, 0.85) * w
        ln = rnd.uniform(0.01, 0.08) * w * (1 - y / depth)
        d.line([(x - ln, y), (x + ln, y)], fill=(150, 70, 255, int(rnd.uniform(25, 90) * (1 - y / depth))),
               width=max(1, h // 1100))
    return out


def lockscreen_scene(size, colors, mark=None, seed=11):
    w, h = size
    void, violet, magenta, indigo, line = (colors[k] for k in ("void", "violet", "magenta", "indigo", "line"))
    horizon = int(h * 0.76)
    lake_top = int(h * 0.80)

    img = _vertical_gradient(w, h, [(0, (2, 1, 6)), (0.45, (6, 4, 14)), (0.74, (34, 12, 70)), (1, (6, 4, 12))])
    img = Image.alpha_composite(img, _stars(w, h, horizon, seed))
    # Gezegen: sağda, saat alanından uzak, ufkun arkasına batıyor
    img = Image.alpha_composite(img, _planet(w, h, int(w * 0.70), int(h * 0.80), int(h * 0.56),
                                             violet, magenta, seed))
    # Ufukta mor ışıma
    glow = Image.new("L", (w, h), 0)
    ImageDraw.Draw(glow).ellipse([w * 0.2, horizon - h * 0.08, w * 0.8, horizon + h * 0.06], fill=150)
    glow = glow.filter(ImageFilter.GaussianBlur(h * 0.06))
    gl = Image.new("RGBA", (w, h), _lerp(violet, magenta, 0.2) + (0,))
    gl.putalpha(glow)
    img = Image.alpha_composite(img, gl)
    img = Image.alpha_composite(img, _mountains(w, h, horizon, violet, seed))

    # Göl
    lake = _reflect(img, horizon, lake_top, h)
    shore = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    shore.paste(lake, (0, lake_top))
    img = Image.alpha_composite(img, shore)
    # Göl ufku parlak çizgisi
    hl = Image.new("L", (w, h), 0)
    ImageDraw.Draw(hl).line([(w * 0.25, lake_top), (w * 0.75, lake_top)], fill=200, width=max(2, h // 900))
    hl = hl.filter(ImageFilter.GaussianBlur(h / 500))
    hll = Image.new("RGBA", (w, h), _lerp(violet, (255, 255, 255), 0.3) + (0,))
    hll.putalpha(hl)
    img = Image.alpha_composite(img, hll)

    img = Image.alpha_composite(img, _hud(w, h, violet, line))

    # Vinyet
    v = Image.new("L", (w // 10, h // 10), 0)
    ImageDraw.Draw(v).ellipse([-w // 50, -h // 40, w // 10 + w // 50, h // 10 + h // 40], fill=255)
    v = v.filter(ImageFilter.GaussianBlur(w // 70)).resize((w, h), Image.BICUBIC)
    dark = Image.new("RGBA", (w, h), (0, 0, 0, 0))
    dark.putalpha(v.point(lambda x: int((255 - x) * 0.6)))
    img = Image.alpha_composite(img, dark)

    # Küçük marka işareti: sol alt, Windows'un bilgi alanlarından uzak
    if mark is not None:
        mh = int(h * 0.055)
        mk = mark.resize((round(mark.width * mh / mark.height), mh), Image.LANCZOS)
        mk.putalpha(mk.getchannel("A").point(lambda a: int(a * 0.85)))
        img.alpha_composite(mk, (int(w * 0.035), h - int(h * 0.05) - mh))
    return img.convert("RGB")
