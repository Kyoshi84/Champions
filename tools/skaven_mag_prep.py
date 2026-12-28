#!/usr/bin/env python3
"""Szczur Mag: grafika od Kyoshiego -> pixel-art (skala jak u wojowników: ok. 90 px od głowy do stóp).
Kolory: najpierw kwantyzacja do NK barw, potem barwy bliskie palecie projektu PixelWright „Skaveni – Wojownicy”
(work/sk/paleta_bez_konturu.json) przechodzą na nią, reszta to nowe barwy maga (zielone fiolki, czarna szata).
Użycie: skaven_mag_prep.py <png> <paleta_wojownikow.json> <wyjście_dir>"""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

SKALA = 0.125
NK = 34
PROG = 8.0           # odległość RGB, poniżej której barwa przechodzi na barwę z palety wojowników
OUTLINE = (26, 16, 14)

def main(src, pal_path, out):
    os.makedirs(out, exist_ok=True)
    a = np.array(Image.open(src).convert("RGBA"))
    m = a[..., 3] > 128
    lab, k = ndimage.label(m)
    if k > 1:
        s = ndimage.sum(m, lab, range(1, k + 1))
        m = lab == (int(np.argmax(s)) + 1)
    ys, xs = np.where(m)
    a = a[ys.min():ys.max() + 1, xs.min():xs.max() + 1].copy()
    m = m[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    a[..., 3] = m * 255
    a[~m, :3] = 0
    h, w = a.shape[:2]
    W, H = round(w * SKALA), round(h * SKALA)
    prem = a.astype(float); prem[..., :3] *= prem[..., 3:4] / 255.0
    s = np.array(Image.fromarray(prem.clip(0, 255).astype(np.uint8), "RGBA").resize((W, H), Image.BOX)).astype(float)
    al = s[..., 3]
    rgb = np.where(al[..., None] > 0, s[..., :3] * 255.0 / np.maximum(al[..., None], 1), 0).clip(0, 255).astype(np.uint8)
    alfa = al > 120
    q = np.array(Image.fromarray(rgb, "RGB").quantize(colors=NK, method=Image.Quantize.FASTOCTREE, dither=Image.Dither.NONE).convert("RGB")).astype(int)
    pal = np.array(json.load(open(pal_path)), int)
    out_rgb = q.copy()
    for c in np.unique(q[alfa], axis=0):
        d = np.sqrt(((pal - c) ** 2).sum(1))
        if d.min() < PROG:
            out_rgb[(q == c).all(-1)] = pal[d.argmin()]
    img = np.zeros((H, W, 4), np.uint8)
    img[..., :3] = out_rgb; img[..., 3] = alfa * 255
    kraw = alfa & ~ndimage.binary_erosion(alfa)
    img[kraw, :3] = OUTLINE
    Image.fromarray(img, "RGBA").save(os.path.join(out, "szczur_mag.png"))
    uzyte = sorted({tuple(int(v) for v in c) for c in img[alfa][:, :3]} - {OUTLINE})
    stare = {tuple(c) for c in pal.tolist()}
    json.dump({"uzyte": uzyte, "nowe": [c for c in uzyte if c not in stare]}, open(os.path.join(out, "kolory.json"), "w"))
    print(W, H, "kolorów", len(uzyte), "nowych", len([c for c in uzyte if c not in stare]))

if __name__ == "__main__":
    main(*sys.argv[1:4])
