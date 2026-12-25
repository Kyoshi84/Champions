#!/usr/bin/env python3
"""Rekwizyty karczmy „Tłusty Prosiak” i ekranu kościanego pokera - pixel art składany z kodu.
Drewno pochodzi z tła karczmy (assets/levels/karczma/tlo.png), więc meble pasują do sali.
Wynik: assets/levels/karczma/sala/*.png i assets/ui/kosci/*.png. Każdy plik można podmienić własną grafiką o tym samym rozmiarze.
Użycie: python3 tools/karczma_grafika.py"""
import os
import numpy as np
from PIL import Image, ImageDraw, ImageEnhance, ImageFilter
KAT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..")
SALA, UI = KAT + "/assets/levels/karczma/sala/", KAT + "/assets/ui/kosci/"
TLO = Image.open(KAT + "/assets/levels/karczma/tlo.png").convert("RGB")
KUFEL = Image.open(KAT + "/assets/levels/karczma/props/kufel.png").convert("RGBA")
OBR = (18, 10, 8, 255)
rng = np.random.default_rng(7)


def drewno(w, h, x=330, y=566, jasno=1.35, cieplo=(1.08, 1.0, 0.9)):
    """Wycinek podłogi z tła (deski poziome), rozjaśniony."""
    a = np.asarray(TLO.crop((x, y, x + w, y + h))).astype(float) * jasno * np.array(cieplo)
    return Image.fromarray(np.clip(a, 0, 255).astype("uint8")).convert("RGBA")


def boazeria(w, h, jasno=1.5):
    a = np.asarray(TLO.crop((545, 420, 545 + min(w, 175), 420 + min(h, 100)))).astype(float) * jasno
    im = Image.fromarray(np.clip(a, 0, 255).astype("uint8")).convert("RGBA")
    out = Image.new("RGBA", (w, h))
    for x in range(0, w, im.size[0]):
        out.paste(im, (x, 0))
    return out


def ramka(im, box, kol=OBR):
    ImageDraw.Draw(im).rectangle(box, outline=kol)


def blat(im, x, y, w, h, grub, src_x=330):
    """Blat w lekkim rzucie: jasna góra, krawędź i cień pod spodem."""
    g = drewno(w, h, src_x, 572, 1.75)
    im.paste(g, (x, y))
    k = drewno(w, grub, src_x + 40, 600, 1.05)
    im.paste(k, (x, y + h))
    d = ImageDraw.Draw(im)
    d.line([(x + 1, y + 1), (x + w - 2, y + 1)], fill=(150, 106, 66, 255))
    d.line([(x + 1, y + h), (x + w - 2, y + h)], fill=(128, 88, 52, 255))
    d.rectangle([x, y, x + w - 1, y + h + grub - 1], outline=OBR)


def noga(im, x, y, w, h):
    im.paste(drewno(w, h, 700, 600, 0.95), (x, y))
    ramka(im, [x, y, x + w - 1, y + h - 1])


def cien(im, x0, y0, x1, y1):
    c = Image.new("RGBA", im.size)
    ImageDraw.Draw(c).ellipse([x0, y0, x1, y1], fill=(0, 0, 0, 110))
    im.alpha_composite(c)


def swieca(d, x, y, h=12):
    """x, y = środek podstawy. Płomień: 3 kolory."""
    d.rectangle([x - 5, y - 2, x + 5, y], fill=(120, 84, 34, 255), outline=OBR)
    d.rectangle([x - 2, y - 2 - h, x + 2, y - 3], fill=(226, 208, 164, 255), outline=(96, 74, 50, 255))
    d.line([(x - 1, y - 1 - h), (x - 1, y - 5)], fill=(250, 238, 204, 255))
    d.rectangle([x - 1, y - 8 - h, x + 1, y - 3 - h], fill=(255, 150, 40, 255))
    d.point([(x, y - 10 - h), (x, y - 9 - h)], fill=(255, 190, 80, 255))
    d.rectangle([x, y - 6 - h, x, y - 4 - h], fill=(255, 244, 190, 255))


def moneta(d, x, y):
    d.rectangle([x, y, x + 6, y + 2], fill=(226, 168, 48, 255), outline=(92, 58, 14, 255))
    d.point([(x + 2, y + 1), (x + 3, y + 1)], fill=(255, 226, 130, 255))


def kosc_mala(d, x, y):
    d.rectangle([x, y, x + 6, y + 6], fill=(228, 212, 176, 255), outline=(60, 44, 32, 255))
    for px, py in ((2, 2), (4, 4)):
        d.point((x + px, y + py), fill=(50, 26, 20, 255))


def meble():
    # lada: front z boazerii, gruby blat, kufle
    im = Image.new("RGBA", (236, 92))
    cien(im, 2, 80, 234, 92)
    im.paste(boazeria(216, 58), (10, 28))
    ramka(im, [10, 28, 225, 85])
    for x in (10, 80, 150, 217):
        noga(im, x, 28, 9, 58)
    blat(im, 0, 16, 236, 9, 6)
    for x in (18, 150, 196):
        im.alpha_composite(KUFEL, (x, 0) if x != 18 else (x, 0))
    im.save(SALA + "lada.png")
    # długi stół Smoczego Cechu
    im = Image.new("RGBA", (270, 92))
    cien(im, 8, 78, 262, 92)
    for x in (18, 240):
        noga(im, x, 40, 12, 46)
    im.paste(drewno(212, 7, 420, 610, 0.8), (29, 64)); ramka(im, [29, 64, 240, 70])
    blat(im, 0, 24, 270, 15, 7)
    d = ImageDraw.Draw(im)
    swieca(d, 135, 33)
    for x in (34, 92, 190, 222):
        im.alpha_composite(KUFEL, (x, 6 if x in (34, 190) else 9))
    d.ellipse([150, 27, 178, 36], fill=(110, 78, 48, 255), outline=OBR)          # misa z chlebem
    d.ellipse([155, 24, 173, 32], fill=(176, 118, 58, 255), outline=(70, 40, 20, 255))
    im.save(SALA + "stol.png")
    # mały stół
    im = Image.new("RGBA", (150, 80))
    cien(im, 6, 66, 144, 80)
    for x in (16, 122):
        noga(im, x, 34, 11, 40)
    blat(im, 0, 20, 150, 13, 6, 700)
    im.alpha_composite(KUFEL, (24, 3)); im.alpha_composite(KUFEL, (96, 5))
    im.save(SALA + "stol_maly.png")
    # stół do kości: zielone sukno, kubek, pięć kości, korony, świeca, kufle
    im = Image.new("RGBA", (222, 92))
    cien(im, 6, 78, 216, 92)
    for x in (16, 194):
        noga(im, x, 42, 12, 44)
    blat(im, 0, 22, 222, 19, 7, 820)
    d = ImageDraw.Draw(im)
    d.rectangle([44, 25, 176, 37], fill=(74, 20, 20, 255), outline=(150, 108, 44, 255))
    swieca(d, 68 + 134 + 1, 32, 13)
    d.polygon([(56, 14), (72, 14), (70, 31), (58, 31)], fill=(112, 70, 36, 255), outline=OBR)     # kubek
    d.ellipse([56, 11, 72, 17], fill=(40, 22, 14, 255), outline=(160, 108, 58, 255))
    d.line([(59, 24), (69, 24)], fill=(188, 142, 60, 255))
    for i, (x, y) in enumerate([(84, 25), (94, 29), (104, 25), (114, 29), (124, 25)]):
        kosc_mala(d, x, y)
    for i in range(4):
        moneta(d, 146, 33 - i * 2)
    for i in range(3):
        moneta(d, 155, 34 - i * 2)
    moneta(d, 163, 33)
    im.alpha_composite(KUFEL, (14, 6))
    im.save(SALA + "stol_kosci.png")


def powieksz(im, n):
    return im.resize((im.size[0] * n, im.size[1] * n), Image.NEAREST)


def kosci():
    """Sześć ścian starej kości (28x28, x3) - żółtawa kość zwierzęca z rysami i wypalonymi oczkami."""
    n = 28
    pol = {1: [(1, 1)], 2: [(0, 0), (2, 2)], 3: [(0, 0), (1, 1), (2, 2)], 4: [(0, 0), (2, 0), (0, 2), (2, 2)],
           5: [(0, 0), (2, 0), (1, 1), (0, 2), (2, 2)], 6: [(0, 0), (2, 0), (0, 1), (2, 1), (0, 2), (2, 2)]}
    paleta = [(126, 96, 62), (168, 138, 96), (202, 176, 130), (224, 204, 160), (240, 226, 190)]
    for w in range(1, 7):
        im = Image.new("RGBA", (n, n)); px = im.load()
        szum = rng.random((n, n))
        for y in range(n):
            for x in range(n):
                rog = min(x, n - 1 - x) + min(y, n - 1 - y)
                if rog < 3:
                    continue
                brzeg = min(x, y, n - 1 - x, n - 1 - y)
                if brzeg == 0 or rog == 3:
                    px[x, y] = (42, 26, 18, 255); continue
                t = 3 if x + y < n + 4 else 2
                if x <= 2 or y <= 2: t = 4
                if x >= n - 4 or y >= n - 4: t = 1
                if x >= n - 2 or y >= n - 2: t = 0
                if szum[y, x] > 0.93: t = max(0, t - 1)
                px[x, y] = paleta[t] + (255,)
        x, y = int(rng.integers(4, 22)), 3                                   # pęknięcie
        for _ in range(int(rng.integers(5, 10))):
            px[x, y] = (150, 118, 78, 255); y += 1; x = int(np.clip(x + rng.integers(-1, 2), 3, n - 5))
        d = ImageDraw.Draw(im)
        for cx, cy in pol[w]:
            X, Y = 4 + cx * 8, 4 + cy * 8
            d.ellipse([X, Y, X + 4, Y + 4], fill=(52, 20, 16, 255))
            d.point([(X + 1, Y + 1), (X + 2, Y + 1)], fill=(24, 8, 8, 255))
            d.point([(X + 3, Y + 4), (X + 4, Y + 3)], fill=(150, 104, 74, 255))
        powieksz(im, 3).save(UI + "kosc_%d.png" % w)


def rekwizyty_ui():
    # kubek 40x46 x3
    im = Image.new("RGBA", (40, 46)); px = im.load()
    for y in range(6, 44):
        pol = 17 - (y - 6) * 4 // 38
        for x in range(20 - pol, 20 + pol):
            f = (x - (20 - pol)) / (2 * pol)
            c = np.array([[74, 42, 22], [124, 78, 42], [154, 102, 58], [112, 68, 36], [66, 36, 20]][min(4, int(f * 5))], float)
            c *= 0.9 + 0.18 * rng.random()
            if y in (15, 16, 36, 37): c = np.array([168, 124, 50]) * (0.7 + 0.5 * (1 - abs(f - .4)))
            px[x, y] = tuple(int(v) for v in np.clip(c, 0, 255)) + (255,)
    d = ImageDraw.Draw(im)
    d.line([(3, 7), (7, 43), (33, 43), (37, 7)], fill=OBR)
    d.ellipse([3, 1, 37, 11], fill=(150, 98, 54, 255), outline=OBR)
    d.ellipse([6, 3, 34, 10], fill=(30, 16, 12, 255))
    powieksz(im, 3).save(UI + "kubek.png")
    # stos koron 46x30 x3
    im = Image.new("RGBA", (46, 30)); d = ImageDraw.Draw(im)
    for x, y0, n in [(26, 20, 4), (4, 22, 5), (15, 25, 7), (31, 25, 2)]:
        for i in range(n):
            y = y0 - i * 2
            d.ellipse([x, y - 1, x + 12, y + 3], fill=(196, 134, 34, 255), outline=(84, 50, 12, 255))
        d.ellipse([x + 1, y - 1, x + 11, y + 2], fill=(238, 188, 70, 255))
        d.line([(x + 4, y), (x + 7, y)], fill=(255, 238, 160, 255))
    powieksz(im, 3).save(UI + "korony.png")
    # sakiewka 34x36 x3
    im = Image.new("RGBA", (34, 36)); d = ImageDraw.Draw(im)
    d.ellipse([2, 11, 31, 34], fill=(104, 60, 34, 255), outline=OBR)
    d.ellipse([5, 13, 20, 28], fill=(132, 80, 46, 255))
    d.polygon([(11, 12), (8, 3), (14, 6), (17, 2), (20, 6), (26, 3), (22, 12)], fill=(118, 70, 40, 255), outline=OBR)
    d.rectangle([10, 11, 23, 13], fill=(178, 130, 52, 255), outline=(70, 44, 16, 255))
    d.arc([8, 16, 26, 32], 20, 80, fill=(72, 40, 22, 255))
    powieksz(im, 3).save(UI + "sakiewka.png")
    # świeca 22x44 x3 (bez płomienia - rysuje go gra)
    im = Image.new("RGBA", (22, 44)); d = ImageDraw.Draw(im)
    d.ellipse([1, 35, 20, 43], fill=(112, 78, 32, 255), outline=OBR); d.ellipse([4, 35, 17, 40], fill=(150, 108, 46, 255))
    d.rectangle([6, 8, 15, 37], fill=(214, 194, 148, 255), outline=(82, 60, 40, 255))
    d.rectangle([7, 9, 9, 36], fill=(244, 230, 192, 255)); d.rectangle([13, 9, 14, 36], fill=(172, 146, 102, 255))
    for x, h in ((8, 18), (12, 26), (14, 14)):
        d.line([(x, 9), (x, h)], fill=(250, 240, 210, 255))
    d.line([(10, 5), (10, 8)], fill=(40, 24, 18, 255))
    powieksz(im, 3).save(UI + "swieca.png")
    powieksz(KUFEL, 4).save(UI + "kufel.png")


def stol():
    """Blat stołu na cały ekran: deski z podłogi karczmy ułożone rzędami, sukno pośrodku nie zasłania desek, winieta."""
    W, H = 1600, 720
    im = Image.new("RGB", (W, H)); y = 0; i = 0
    while y < H:
        h = 60
        x0, y0 = [(140, 560), (330, 556), (240, 566), (430, 560), (190, 554)][i % 5]     # bez plam krwi i słomy
        kaw = TLO.crop((x0, y0, x0 + 280, y0 + 30)).resize((560, 60), Image.NEAREST)
        rzad = Image.new("RGB", (560 * 4, 60))
        for j in range(4):
            rzad.paste(kaw.transpose(Image.FLIP_LEFT_RIGHT) if (i + j) % 2 else kaw, (560 * j, 0))
        rzad = Image.blend(rzad, Image.new("RGB", rzad.size, (52, 34, 24)), 0.45)              # spokojniejsze słoje
        im.paste(rzad.crop(((i * 173) % 560, 0, (i * 173) % 560 + W, h)), (0, y))
        d = ImageDraw.Draw(im)
        d.rectangle([0, y + h - 3, W, y + h - 1], fill=(12, 7, 5)); d.line([(0, y), (W, y)], fill=(96, 64, 40))
        sz = 300 + (i * 377) % 900
        d.rectangle([sz, y, sz + 2, y + h - 3], fill=(14, 8, 6))
        for gx in (sz - 14, sz + 14):
            d.rectangle([gx, y + 26, gx + 4, y + 30], fill=(20, 14, 12)); d.point((gx + 1, y + 27), fill=(120, 110, 100))
        y += h; i += 1
    a = np.asarray(im).astype(float) * 1.55 * np.array([1.1, 0.96, 0.82])
    yy, xx = np.mgrid[0:H, 0:W]
    r = np.sqrt(((xx - W / 2) / (W * 0.56)) ** 2 + ((yy - H * 0.55) / (H * 0.75)) ** 2)
    sw = np.clip(1.15 - 0.85 * r ** 1.6, 0.18, 1.2)
    a *= (np.floor(sw * 28) / 28)[..., None]
    for px, py, pr in [(330, 300, 46), (1290, 520, 52), (1180, 210, 40)]:          # mokre ślady po kuflach
        rr = np.sqrt((xx - px) ** 2 + ((yy - py) * 1.15) ** 2)
        a[(rr > pr - 4) & (rr < pr)] *= 0.72
    Image.fromarray(np.clip(a, 0, 255).astype("uint8")).save(UI + "stol.png")


if __name__ == "__main__":
    os.makedirs(SALA, exist_ok=True); os.makedirs(UI, exist_ok=True)
    meble(); kosci(); rekwizyty_ui(); stol()
