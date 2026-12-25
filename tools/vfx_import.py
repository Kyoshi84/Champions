#!/usr/bin/env python3
"""Arkusze efektów walki (assets/vfx/*.png).

1. Taśmy klatek z PixelWright (projekt „Carroburg – VFX”): podgląd całej animacji przy zoom 1, tło „none”.
   Podgląd ma nad każdym rzędem pasek z numerami (21 px) i 1 px odstępu między kolumnami - skrypt wycina klatki
   co do piksela, odrzuca puste i składa z nich zwarty arkusz.
2. Grafiki liczone w kodzie: kręgi runiczne w perspektywie, poświata z ditheringiem, szum dla shadera postaci.

Użycie: python3 tools/vfx_import.py <katalog z taśmami>   (bez katalogu: tylko punkt 2)
Pierwotne efekty z biblioteki PixelWright: Sprite Fusion i Codixel (licencja MIT).
"""
import json, math, os, sys
import numpy as np
from PIL import Image

OUT = os.path.join(os.path.dirname(__file__), "..", "assets", "vfx")
NAGLOWEK = 21

# nazwa: (szer, wys, liczba klatek, które klatki zostają)
TASMY = {
    "plomien": (56, 88, 8, None), "plomien_maly": (48, 64, 8, None), "slup_ognia": (112, 192, 10, None),
    "eksplozja": (240, 208, 15, None), "eksplozja_mala": (112, 104, 12, None), "nova": (200, 160, 16, range(1, 15)),
    "leczenie": (112, 152, 14, None), "mroz": (176, 112, 14, range(1, 11)), "piorun": (200, 440, 10, [0, 1, 7, 8, 9, 4, 5, 6]),
    "wyladowanie": (128, 128, 9, None), "trafienie": (128, 128, 8, range(0, 7)), "ciecie": (160, 160, 8, None),
    "swiatlo": (144, 320, 12, [1, 2, 3, 4, 5, 6, 7, 8, 9]), "krew": (128, 112, 9, None), "opary": (64, 88, 8, None),
}

def klatki(sciezka, w, h, n):
    a = np.array(Image.open(sciezka).convert("RGBA"))
    kol = (a.shape[1] + 1) // (w + 1)
    out = []
    for i in range(n):
        x, y = (i % kol) * (w + 1), (i // kol) * (h + NAGLOWEK) + NAGLOWEK
        k = a[y:y + h, x:x + w]
        assert k.shape[:2] == (h, w), (sciezka, i, k.shape)
        out.append(k)
    return out

def arkusz(nazwa, kl, meta):
    """Wspólne przycięcie wszystkich klatek do obrysu, potem siatka. Pivot w meta liczony od przyciętej klatki."""
    maska = np.any([k[..., 3] > 0 for k in kl], axis=0)
    ys, xs = np.where(maska)
    x0, x1, y0, y1 = xs.min(), xs.max() + 1, ys.min(), ys.max() + 1
    w, h = int(x1 - x0), int(y1 - y0)
    kol = max(1, min(len(kl), 2040 // w))
    rz = math.ceil(len(kl) / kol)
    o = np.zeros((rz * h, kol * w, 4), np.uint8)
    for i, k in enumerate(kl):
        o[(i // kol) * h:(i // kol + 1) * h, (i % kol) * w:(i % kol + 1) * w] = k[y0:y1, x0:x1]
    Image.fromarray(o).save(os.path.join(OUT, nazwa + ".png"))
    meta[nazwa] = {"w": w, "h": h, "kolumny": kol, "klatki": len(kl), "od": [int(x0), int(y0)]}

BAYER = np.array([[0, 8, 2, 10], [12, 4, 14, 6], [3, 11, 1, 9], [15, 7, 13, 5]]) / 16.0

def krag(meta):
    """Krąg runiczny leżący na ziemi: 12 klatek = ćwierć obrotu (4 powtórzenia znaków), więc pętla jest bez szwu."""
    W, H, SS = 128, 50, 5
    znaki = [  # kreski rune w układzie (kąt, promień) sektora: -1..1 x 0..1
        [(-.5, 0, -.5, 1), (-.5, 1, .5, .55), (.5, .55, -.5, .3)],
        [(0, 0, 0, 1), (0, 1, .7, .6), (0, 1, -.7, .6)],
        [(-.6, 0, -.6, 1), (.6, 0, .6, 1), (-.6, .7, .6, .3)],
        [(-.5, 1, .5, .66), (.5, .66, -.5, .33), (-.5, .33, .5, 0)],
    ]
    kl = []
    ys, xs = np.mgrid[0:H * SS, 0:W * SS]
    X = (xs / SS + .5 / SS - W / 2) / (W / 2 - 1)
    Y = (ys / SS + .5 / SS - H / 2) / (H / 2 - 1)
    R = np.hypot(X, Y)
    for f in range(12):
        obr = f / 12 * math.pi / 2
        A = np.arctan2(Y, X) - obr
        m = ((R > .95) & (R < .995)) | ((R > .70) & (R < .725))
        s16 = math.tau / 16
        kat = np.mod(A, s16) / s16 * 2 - 1
        nr = (np.floor(np.mod(A, math.tau) / s16).astype(int)) % 4
        rr = (R - .755) / .155
        for z, kreski in enumerate(znaki):
            for (x0, y0, x1, y1) in kreski:
                px, py = kat * 1.25, rr
                dx, dy = x1 - x0, y1 - y0
                t = np.clip(((px - x0) * dx + (py - y0) * dy) / (dx * dx + dy * dy), 0, 1)
                m |= (nr == z) & (np.hypot(px - x0 - t * dx, (py - y0 - t * dy)) < .17) & (rr > -.08) & (rr < 1.08)
        # ośmioramienna gwiazda w środku kręci się w drugą stronę
        for o in (0, math.pi / 4):
            B = np.mod(np.arctan2(Y, X) + obr + o + math.pi / 4, math.pi / 2) - math.pi / 4
            m |= np.abs(R * np.cos(B) - .47) < .017
        cov = m.reshape(H, SS, W, SS).mean(axis=(1, 3))
        v = np.where(cov > .42, 128, np.where(cov > .2, 105, 0)).astype(np.uint8)
        # delikatna mgiełka w środku (dithering)
        r = np.hypot((np.arange(W) + .5 - W / 2) / (W / 2 - 1), ((np.arange(H) + .5 - H / 2) / (H / 2 - 1))[:, None])
        mg = (np.clip(1 - r, 0, 1) * .55 > np.tile(BAYER, (H // 4 + 1, W // 4 + 1))[:H, :W])
        v = np.where((v == 0) & mg & (r < .93), 70, v).astype(np.uint8)
        k = np.zeros((H, W, 4), np.uint8)
        k[..., :3] = v[..., None]
        k[..., 3] = np.where(v > 0, np.where(v > 120, 255, np.where(v > 100, 190, 110)), 0)
        kl.append(k)
    arkusz("krag", kl, meta)

def poswiata():
    n = 96
    r = np.hypot(np.arange(n) + .5 - n / 2, (np.arange(n) + .5 - n / 2)[:, None]) / (n / 2)
    v = np.clip(1 - r, 0, 1) ** 1.7 * 6
    v = np.floor(v + np.tile(BAYER, (n // 4, n // 4))) / 6
    k = np.full((n, n, 4), 255, np.uint8)
    k[..., 3] = np.clip(v * 255, 0, 255)
    Image.fromarray(k).save(os.path.join(OUT, "poswiata.png"))

def szum():
    """Kafelkowany szum 64x64: R - języki ognia (wydłużone w pionie), G - drobniejszy, B - komórki (bąble, kryształy)."""
    rng = np.random.default_rng(7)
    n = 64
    def widmo(fx, fy):
        f = np.fft.fft2(rng.standard_normal((n, n)))
        kx = np.fft.fftfreq(n)[None, :] * n / fx
        ky = np.fft.fftfreq(n)[:, None] * n / fy
        a = np.real(np.fft.ifft2(f * np.exp(-(kx ** 2 + ky ** 2))))
        return np.argsort(np.argsort(a.ravel())).reshape(n, n) / (n * n - 1)      # wyrównany histogram
    pk = rng.uniform(0, n, (26, 2))
    yy, xx = np.mgrid[0:n, 0:n]
    d = []
    for p in pk:
        dx, dy = np.abs(xx - p[0]), np.abs(yy - p[1])
        d.append(np.hypot(np.minimum(dx, n - dx), np.minimum(dy, n - dy)))
    d = np.sort(np.array(d), axis=0)
    kom = np.clip((d[1] - d[0]) / 7.0, 0, 1)
    k = np.stack([widmo(7, 3.4), widmo(12, 8), kom], -1)
    Image.fromarray((k * 255).astype(np.uint8)).save(os.path.join(OUT, "szum.png"))

if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    meta = {}
    if len(sys.argv) > 1:
        for n, (w, h, ile, wybor) in TASMY.items():
            kl = klatki(os.path.join(sys.argv[1], n + ".png"), w, h, ile)
            arkusz(n, [kl[i] for i in wybor] if wybor is not None else kl, meta)
        # kępa lodu przy stopach spowolnionej postaci: wycinek jednej klatki mrozu
        m = klatki(os.path.join(sys.argv[1], "mroz.png"), 176, 112, 14)[9]
        arkusz("lod", [m[66:112, 88:152]], meta)
    krag(meta)
    poswiata()
    szum()
    for n in sorted(meta):
        print(json.dumps({n: meta[n]}))
