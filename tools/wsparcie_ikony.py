#!/usr/bin/env python3
"""Ikony i kursory Wsparcia Taktycznego - pixel art z kodu (rysunek w dużej rozdzielczości, zmniejszony do siatki i z ograniczoną paletą).
Wynik: assets/ui/wsparcie/<id>.png (medalion 48x48) i <id>_kursor.png (sam symbol 32x32). Użycie: python3 tools/wsparcie_ikony.py"""
import math, os
import numpy as np
from PIL import Image, ImageDraw, ImageFilter
KAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui", "wsparcie", "")
S = 960                                   # płótno robocze


def nowe():
    im = Image.new("RGBA", (S, S)); return im, ImageDraw.Draw(im)


def p(*xy):
    return [(xy[i] * S, xy[i + 1] * S) for i in range(0, len(xy), 2)]


def piorun():
    im, d = nowe()
    d.polygon(p(.60, .04, .24, .56, .46, .56, .34, .97, .78, .40, .55, .40, .74, .04), fill=(70, 150, 255, 255))
    d.polygon(p(.60, .08, .30, .53, .50, .53, .40, .86, .71, .43, .50, .43, .69, .08), fill=(160, 212, 255, 255))
    d.polygon(p(.61, .12, .38, .49, .52, .49, .46, .72, .62, .46, .47, .46, .64, .12), fill=(250, 253, 255, 255))
    for x0, y0, x1, y1, x2, y2 in ((.20, .22, .27, .31, .20, .38), (.84, .58, .77, .66, .85, .74)):
        d.line(p(x0, y0, x1, y1, x2, y2), fill=(120, 190, 255, 255), width=int(S * .035))
    return im


def podmuch():
    im, d = nowe()
    def smuga(pkt, gr, kol):
        for i in range(len(pkt) - 1):
            u = i / (len(pkt) - 1)
            g = gr * (0.35 + 0.65 * min(1, u * 2.2)) * (1 - 0.55 * max(0, u - .75) * 4)
            x, y = pkt[i]
            d.ellipse([(x - g) * S, (y - g) * S, (x + g) * S, (y + g) * S], fill=kol)
    def zawijas(x0, y0, dl, r, w_gore, obr=1.45):
        s = -1 if w_gore else 1
        out = [(x0 + dl * i / 120, y0) for i in range(120)]
        cx, cy = x0 + dl, y0 + s * r
        for i in range(220):
            u = i / 219
            k = -s * math.pi / 2 + s * u * obr * 2 * math.pi * .62
            rr = r * (1 - .62 * u)
            cyy = y0 + s * r
            out.append((cx + rr * math.cos(k), cyy + rr * math.sin(k)))
        return out
    for gr, kol in ((.052, (112, 150, 180, 255)), (.032, (206, 228, 242, 255)), (.013, (255, 255, 255, 255))):
        smuga(zawijas(.08, .44, .50, .155, True), gr, kol)
        smuga(zawijas(.04, .57, .66, .125, False), gr, kol)
        smuga(zawijas(.18, .70, .22, .095, False), gr * .9, kol)
    return im


def uleczenie():
    im, d = nowe()
    c = (.5, .5)
    for i in range(16):                   # złoty blask
        k = math.pi * 2 * i / 16 - math.pi / 2
        r1, w = (.49, .085) if i % 2 == 0 else (.40, .07)
        a = lambda r, kk: (c[0] + r * math.cos(kk), c[1] + r * math.sin(kk))
        d.polygon([tuple(v * S for v in q) for q in (a(.22, k - w * 1.7), a(r1, k), a(.22, k + w * 1.7))], fill=(255, 206, 84, 255) if i % 2 == 0 else (236, 158, 44, 255))
    def serce(sk, dy, kol):
        pk = []
        for i in range(120):
            t = 2 * math.pi * i / 120
            x = 16 * math.sin(t) ** 3
            y = -(13 * math.cos(t) - 5 * math.cos(2 * t) - 2 * math.cos(3 * t) - math.cos(4 * t))
            pk.append(((.5 + x * sk / 34) * S, (.5 + dy + y * sk / 34) * S))
        d.polygon(pk, fill=kol)
    serce(.80, .0, (24, 74, 30, 255)); serce(.68, .0, (74, 176, 58, 255)); serce(.52, -.012, (130, 224, 84, 255))
    d.ellipse([S * .355, S * .365, S * .455, S * .455], fill=(236, 255, 196, 255))
    return im


def siatka(im, n, kolory):
    a = np.asarray(im).astype(float) / 255
    a[..., :3] *= a[..., 3:]
    b = S // n
    a = a[:b * n, :b * n].reshape(n, b, n, b, 4).mean((1, 3))
    a[..., :3] /= np.maximum(a[..., 3:], 1e-6)
    m = a[..., 3] > .45
    rgb = (np.clip(a[..., :3], 0, 1) * 255).astype("uint8")
    pal = Image.fromarray(rgb[m][None]).quantize(kolory, Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    rgb = np.asarray(Image.fromarray(rgb).quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB"))
    out = np.zeros((n, n, 4), "uint8"); out[m, :3] = rgb[m]; out[m, 3] = 255
    return out


def obrys(a, kol=(16, 9, 8)):
    m = np.pad(a[..., 3] > 0, 1)
    s = (m[:-2, 1:-1] | m[2:, 1:-1] | m[1:-1, :-2] | m[1:-1, 2:]) & (a[..., 3] == 0)
    a[s] = (*kol, 255)
    return a


def medalion(symbol, wn, wz):
    """Okrągłe pole w złotej obręczy, symbol pośrodku."""
    im, d = nowe()
    d.ellipse([S * .01, S * .01, S * .99, S * .99], fill=(96, 62, 22, 255))
    d.ellipse([S * .03, S * .03, S * .97, S * .97], fill=(222, 172, 78, 255))
    d.ellipse([S * .065, S * .065, S * .935, S * .935], fill=(118, 76, 28, 255))
    yy, xx = np.mgrid[0:S, 0:S] / S
    r = np.hypot(xx - .5, yy - .5)
    g = np.clip(1 - np.hypot(xx - .42, yy - .36) / .62, 0, 1)[..., None]
    tlo = np.array(wz) * (1 - g) + np.array(wn) * g
    pole = Image.fromarray(np.dstack([tlo, np.where(r < .415, 255, 0)]).astype("uint8"), "RGBA")
    im.alpha_composite(pole)
    d = ImageDraw.Draw(im)
    for k in range(4):                    # nity obręczy
        x, y = .5 + .463 * math.cos(k * math.pi / 2 + math.pi / 4), .5 + .463 * math.sin(k * math.pi / 2 + math.pi / 4)
        d.ellipse([(x - .028) * S, (y - .028) * S, (x + .028) * S, (y + .028) * S], fill=(255, 226, 150, 255))
    s = symbol.resize((int(S * .74), int(S * .74)), Image.LANCZOS)
    cien = Image.new("RGBA", s.size, (8, 5, 8, 0)); cien.putalpha(s.getchannel("A").point(lambda v: int(v * .7)))
    o = int(S * .13)
    im.alpha_composite(cien, (o + 18, o + 22)); im.alpha_composite(s, (o, o))
    return im


if __name__ == "__main__":
    os.makedirs(KAT, exist_ok=True)
    for id_, f, wn, wz in (("piorun", piorun, (58, 72, 132), (16, 16, 44)), ("podmuch", podmuch, (72, 100, 118), (18, 28, 40)), ("uleczenie", uleczenie, (120, 82, 30), (40, 20, 12))):
        sym = f()
        Image.fromarray(obrys(siatka(medalion(sym, wn, wz), 48, 28))).save(KAT + id_ + ".png")
        Image.fromarray(obrys(siatka(sym, 32, 14))).save(KAT + id_ + "_kursor.png")
        print(id_)
