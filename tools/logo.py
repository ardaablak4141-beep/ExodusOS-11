#!/usr/bin/env python3
"""ExodusOS logosu — vektör (düz / flat) sürüm.

Duvar kağıdındaki düz logodan yeniden çizilmiştir: krom ve eğim efekti yok,
tek renk dolgular, geniş geometrik yazı. Aynı kod SVG ve her boyutta PNG üretir.

Çıktılar (branding/logo/):
  exodus-logo.svg / .png          koyu zemin için tam logo
  exodus-logo-light.svg / .png    açık zemin için tam logo
  exodus-mark.svg / .png          X işareti
  exodus-mark-small.svg           16–32 px için sadeleştirilmiş X
  exodus-wordmark.svg             sadece yazı

Kullanım: python3 tools/logo.py
"""
import json
import math
from pathlib import Path

import cairo

ROOT = Path(__file__).resolve().parent.parent
OUT = ROOT / "branding" / "logo"
TOKENS = json.loads((ROOT / "branding" / "tokens.json").read_text(encoding="utf-8"))


def rgb(name):
    h = TOKENS["color"][name]["hex"].lstrip("#")
    return tuple(int(h[i:i + 2], 16) / 255 for i in (0, 2, 4))


VIOLET, INDIGO, MAGENTA = rgb("violet"), rgb("indigo"), rgb("magenta")
SILVER, INK, VOID = rgb("silver"), rgb("ink"), rgb("void")
EDGE = (0.29, 0.27, 0.36)        # siyah kolun kenarı: koyu zeminde görünür kalsın

# ---------------------------------------------------------------- X işareti
# Koordinatlar 880x580'lik işaret alanında. Kol eğimi: x += K * y
K = 0.97
TOP, MID, LOW, BOT = 108, 168, 490, 566


def ax(x0, y):
    """A kolu (sol üst → sağ alt) üzerinde, üstte x0'dan başlayan doğrunun y'deki x'i."""
    return x0 + K * (y - TOP)


def mark_paths(ctx, simple=False, light=False):
    """X işaretini mevcut dönüşümle çizer (0,0)-(880,580)."""
    # --- B kolu: sağ üst → sol alt, siyah, ince açık kenar
    kb = (752 - 205) / (BOT - TOP)
    b = [(500, TOP), (752, TOP), (752 - kb * (BOT - TOP), BOT), (500 - kb * (BOT - TOP), BOT)]
    grad = cairo.LinearGradient(0, TOP, 0, BOT)
    if light:   # açık zeminde kollar yer değiştirir: B kolu gri, A'nın beyazı koyu
        grad.add_color_stop_rgb(0, 0.80, 0.79, 0.84)
        grad.add_color_stop_rgb(1, 0.70, 0.69, 0.75)
    else:
        grad.add_color_stop_rgb(0, 0.17, 0.16, 0.20)
        grad.add_color_stop_rgb(1, *INK)
    poly(ctx, b)
    ctx.set_source(grad)
    ctx.fill_preserve()
    ctx.set_source_rgb(*((0.62, 0.61, 0.68) if light else EDGE))
    ctx.set_line_width(6 if simple else 3)
    ctx.set_line_join(cairo.LINE_JOIN_MITER)
    ctx.stroke()

    # --- A kolu: B'nin önünde. Aradaki boşluğu şeffaf kes (koyu/açık her zeminde çalışır)
    gap = 14 if simple else 10
    a_outline = [(40, TOP), (290, TOP), (ax(290, BOT), BOT), (ax(40, BOT), BOT)]
    ctx.save()
    ctx.set_operator(cairo.OPERATOR_CLEAR)
    poly(ctx, a_outline)
    ctx.set_line_width(gap * 2)
    ctx.stroke()
    ctx.restore()

    # Beyaz: üst kanca + sağ yarı
    white = [(40, TOP), (290, TOP), (ax(290, LOW), LOW), (ax(165, LOW), LOW),
             (ax(165, MID), MID), (ax(40, MID), MID)]
    poly(ctx, white)
    ctx.set_source_rgb(*(INK if light else SILVER))
    ctx.fill()

    # Mor: sol yarı + alt uç (beyazla arasında ince boşluk)
    s = 8 if not simple else 12
    violet = [(ax(40, MID + 20), MID + 20), (ax(165, MID + 20) - s, MID + 20),
              (ax(165, LOW + s) - s, LOW + s), (ax(290, LOW + s), LOW + s),
              (ax(290, BOT), BOT), (ax(40, BOT), BOT)]
    vg = cairo.LinearGradient(100, 200, 700, BOT)
    vg.add_color_stop_rgb(0, *INDIGO)
    vg.add_color_stop_rgb(1, *VIOLET)
    poly(ctx, violet)
    ctx.set_source(vg)
    ctx.fill()

    # --- Yörünge: iki elipsle hilal, sol üstte X'in arkasına geçer
    orbit(ctx, simple)


# Yörünge parametreleri (dış ve iç elips; fark = hilal kalınlığı)
ORB = dict(cx=442, cy=274, a=490, b=146, rot=-29.5,     # dış
           icx=426, icy=275, ia=460, ib=128)            # iç (sola kayık -> sağ uç ve alt kenar kalın)
GAP_FROM, GAP_TO = 196, 300   # derece, dış elips parametresinde X'in arkasında kalan aralık


def _ellipse(ctx, cx, cy, a, b, rot):
    ctx.save()
    ctx.translate(cx, cy)
    ctx.rotate(math.radians(rot))
    ctx.scale(a, b)
    ctx.arc(0, 0, 1, 0, 2 * math.pi)
    ctx.restore()


def orbit(ctx, simple=False):
    o = ORB
    # Hilal yolu
    def crescent():
        ctx.new_path()
        _ellipse(ctx, o["cx"], o["cy"], o["a"], o["b"], o["rot"])
        ctx.new_sub_path()
        k = 1 if not simple else 0
        _ellipse(ctx, o["icx"], o["icy"], o["ia"] - 22 * (1 - k), o["ib"] - 18 * (1 - k), o["rot"])
        ctx.set_fill_rule(cairo.FILL_RULE_EVEN_ODD)

    # Arkada kalan aralığı maskele: elips merkezinden dilim
    ctx.push_group()
    crescent()
    if simple:
        ctx.set_source_rgb(*VIOLET)
    else:
        g = cairo.LinearGradient(0, 560, 880, 20)
        g.add_color_stop_rgb(0, *INDIGO)
        g.add_color_stop_rgb(0.55, *VIOLET)
        g.add_color_stop_rgb(1, *MAGENTA)
        ctx.set_source(g)
    ctx.fill()
    # Aralık: dilimi temizle
    ctx.set_operator(cairo.OPERATOR_CLEAR)
    ctx.save()
    ctx.translate(o["cx"], o["cy"])
    ctx.rotate(math.radians(o["rot"]))
    ctx.move_to(0, 0)
    ctx.arc(0, 0, 2000, math.radians(GAP_FROM), math.radians(GAP_TO))
    ctx.close_path()
    ctx.restore()
    ctx.fill()
    pattern = ctx.pop_group()

    # Önce yörüngenin çevresini şeffaf kes (X ile ayrım), sonra yörüngeyi bas
    ctx.save()
    ctx.set_operator(cairo.OPERATOR_DEST_OUT)
    ctx.set_source(pattern)
    for dx, dy in [(-7, 0), (7, 0), (0, -7), (0, 7), (-5, -5), (5, 5), (-5, 5), (5, -5)]:
        ctx.save()
        ctx.translate(dx, dy)
        ctx.set_source(pattern)
        ctx.paint()
        ctx.restore()
    ctx.restore()
    ctx.set_source(pattern)
    ctx.paint()


def poly(ctx, pts):
    ctx.new_path()
    ctx.move_to(*pts[0])
    for p in pts[1:]:
        ctx.line_to(*p)
    ctx.close_path()


# ---------------------------------------------------------------- Yazı
# Geniş geometrik harfler: yükseklik H, çizgi kalınlığı T
H, T = 100, 17
LW = {"E": 120, "X": 128, "O": 140, "D": 140, "U": 136, "S": 136}
TRACK = 58


def letter(ctx, ch, x, color, accent):
    r = H * 0.30
    ctx.set_line_width(T)
    ctx.set_line_cap(cairo.LINE_CAP_BUTT)
    ctx.set_line_join(cairo.LINE_JOIN_ROUND)
    h2, t2 = H / 2, T / 2
    w = LW[ch]
    ctx.new_path()
    if ch == "E":   # sol dikey + üç çubuk, orta çubuk kısa
        ctx.rectangle(x, 0, T, H)
        ctx.rectangle(x, 0, w, T)
        ctx.rectangle(x, h2 - t2, w * 0.78, T)
        ctx.rectangle(x, H - T, w, T)
        ctx.set_source_rgb(*color)
        ctx.fill()
        return w
    if ch == "X":
        ctx.set_source_rgb(*accent)
        ctx.move_to(x + t2, t2); ctx.line_to(x + w - t2, H - t2)
        ctx.move_to(x + w - t2, t2); ctx.line_to(x + t2, H - t2)
        ctx.set_line_cap(cairo.LINE_CAP_SQUARE)
        ctx.set_line_width(T * 1.05)
        ctx.stroke()
        return w
    if ch == "O":
        rounded(ctx, x + t2, t2, w - T, H - T, r)
    elif ch == "D":
        ctx.move_to(x + t2, t2)
        ctx.line_to(x + w - t2 - r, t2)
        ctx.arc(x + w - t2 - r, t2 + r, r, -math.pi / 2, 0)
        ctx.line_to(x + w - t2, H - t2 - r)
        ctx.arc(x + w - t2 - r, H - t2 - r, r, 0, math.pi / 2)
        ctx.line_to(x + t2, H - t2)
        ctx.close_path()
    elif ch == "U":
        ctx.move_to(x + t2, 0)
        ctx.line_to(x + t2, H - t2 - r)
        ctx.arc_negative(x + t2 + r, H - t2 - r, r, math.pi, math.pi / 2)
        ctx.line_to(x + w - t2 - r, H - t2)
        ctx.arc_negative(x + w - t2 - r, H - t2 - r, r, math.pi / 2, 0)
        ctx.line_to(x + w - t2, 0)
    elif ch == "S":
        rs = r * 0.9
        ctx.move_to(x + w, t2)
        ctx.line_to(x + t2 + rs, t2)
        ctx.arc_negative(x + t2 + rs, t2 + rs, rs, -math.pi / 2, math.pi)
        ctx.arc_negative(x + t2 + rs, h2 - rs, rs, math.pi, math.pi / 2)
        ctx.line_to(x + w - t2 - rs, h2)
        ctx.arc(x + w - t2 - rs, h2 + rs, rs, -math.pi / 2, 0)
        ctx.arc(x + w - t2 - rs, H - t2 - rs, rs, 0, math.pi / 2)
        ctx.line_to(x, H - t2)
    ctx.set_source_rgb(*color)
    ctx.stroke()
    return w


def rounded(ctx, x, y, w, h, r):
    ctx.new_sub_path()
    ctx.arc(x + w - r, y + r, r, -math.pi / 2, 0)
    ctx.arc(x + w - r, y + h - r, r, 0, math.pi / 2)
    ctx.arc(x + r, y + h - r, r, math.pi / 2, math.pi)
    ctx.arc(x + r, y + r, r, math.pi, 1.5 * math.pi)
    ctx.close_path()


def word_width(text):
    return sum(LW[c] for c in text) + TRACK * (len(text) - 1)


def wordmark(ctx, color, accent, with_os=True):
    """(0,0) sol üstten EXODUS + altında —— OS —— çizer. Genişliği döndürür."""
    x = 0
    for c in "EXODUS":
        letter(ctx, c, x, color, accent)
        x += LW[c] + TRACK
    total = x - TRACK
    if with_os:
        ctx.save()
        s = 0.42
        os_w = (LW["O"] + LW["S"] + TRACK) * s
        oy = H + 52
        ox = (total - os_w) / 2
        ctx.translate(ox, oy)
        ctx.scale(s, s)
        letter(ctx, "O", 0, accent, accent)
        letter(ctx, "S", LW["O"] + TRACK, accent, accent)
        ctx.restore()
        ly = oy + H * s / 2
        line_g = cairo.LinearGradient(0, 0, total, 0)
        line_g.add_color_stop_rgba(0, *accent, 0)
        line_g.add_color_stop_rgba(0.3, *accent, 1)
        line_g.add_color_stop_rgba(0.7, *accent, 1)
        line_g.add_color_stop_rgba(1, *accent, 0)
        ctx.set_source(line_g)
        ctx.set_line_width(4)
        gap = 60
        ctx.move_to(total * 0.12, ly); ctx.line_to(ox - gap, ly)
        ctx.move_to(ox + os_w + gap, ly); ctx.line_to(total * 0.88, ly)
        ctx.stroke()
    return total


# ---------------------------------------------------------------- Çıktılar
MARK_W, MARK_H = 880, 580


def render(path, w, h, draw, png_scale=None):
    """draw(ctx) -> SVG ve isteğe bağlı PNG."""
    if path.suffix == ".svg":
        surf = cairo.SVGSurface(str(path), w, h)
        surf.set_document_unit(cairo.SVGUnit.PX)
        ctx = cairo.Context(surf)
        draw(ctx)
        surf.finish()
    else:
        s = png_scale or 1
        surf = cairo.ImageSurface(cairo.FORMAT_ARGB32, int(w * s), int(h * s))
        ctx = cairo.Context(surf)
        ctx.scale(s, s)
        draw(ctx)
        surf.write_to_png(str(path))


WORD_SCALE = 0.86


def full_logo(light=False):
    color = INK if light else SILVER
    ww = word_width("EXODUS") * WORD_SCALE
    W = max(ww, MARK_W) + 80
    Hh = 20 + MARK_H + 80 + (H + 52 + 60) * WORD_SCALE + 30

    def draw(ctx):
        ctx.save()
        ctx.translate((W - MARK_W) / 2, 20)
        mark_paths(ctx, light=light)
        ctx.restore()
        ctx.save()
        ctx.translate((W - ww) / 2, 20 + MARK_H + 80)
        ctx.scale(WORD_SCALE, WORD_SCALE)
        wordmark(ctx, color, VIOLET if light else MAGENTA)
        ctx.restore()
    return W, Hh, draw


def build():
    OUT.mkdir(parents=True, exist_ok=True)
    for light in (False, True):
        W, Hh, draw = full_logo(light)
        name = "exodus-logo-light" if light else "exodus-logo"
        render(OUT / f"{name}.svg", W, Hh, draw)
        render(OUT / f"{name}.png", W, Hh, draw, png_scale=2)
    pad = 10
    render(OUT / "exodus-mark.svg", MARK_W + pad * 2, MARK_H + pad * 2,
           lambda c: (c.translate(pad, pad), mark_paths(c)))
    render(OUT / "exodus-mark.png", MARK_W + pad * 2, MARK_H + pad * 2,
           lambda c: (c.translate(pad, pad), mark_paths(c)), png_scale=2)
    render(OUT / "exodus-mark-light.svg", MARK_W + pad * 2, MARK_H + pad * 2,
           lambda c: (c.translate(pad, pad), mark_paths(c, light=True)))
    render(OUT / "exodus-mark-light.png", MARK_W + pad * 2, MARK_H + pad * 2,
           lambda c: (c.translate(pad, pad), mark_paths(c, light=True)), png_scale=2)
    render(OUT / "exodus-mark-small.svg", MARK_W + pad * 2, MARK_H + pad * 2,
           lambda c: (c.translate(pad, pad), mark_paths(c, simple=True)))
    render(OUT / "exodus-mark-small.png", MARK_W + pad * 2, MARK_H + pad * 2,
           lambda c: (c.translate(pad, pad), mark_paths(c, simple=True)))
    ww = word_width("EXODUS")
    render(OUT / "exodus-wordmark.svg", ww + 20, H + 52 + 60 + 20,
           lambda c: (c.translate(10, 10), wordmark(c, SILVER, MAGENTA)))
    return sorted(p.name for p in OUT.iterdir())


if __name__ == "__main__":
    print("Üretildi:", ", ".join(build()))
