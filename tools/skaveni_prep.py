#!/usr/bin/env python3
"""Skaveni (wojownicy i sztandarowy): grafiki od Kyoshiego -> pixel-art we wspólnej palecie.
Wejście: zrodla/skaveni/<id>.png (przezroczyste tło). Wyjście: work/<id>.png + work/paleta.json.
Zostawia tylko największy kawałek obrazka (bez okruchów i kresek okrzyku), skaluje wspólną skalą."""
import json, os, sys
import numpy as np
from PIL import Image
from scipy import ndimage

SKALA = 0.19
KOLORY = 34
OUTLINE = (26, 16, 14)
ID = ["szczur_miecz", "szczur_buzdygan", "sztandarowy"]

def wczytaj(p):
    a = np.array(Image.open(p).convert("RGBA"))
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
    return a

def main(src, dst):
    os.makedirs(dst, exist_ok=True)
    male = {}
    for i in ID:
        a = wczytaj(os.path.join(src, i + ".png"))
        h, w = a.shape[:2]
        W, H = max(1, round(w * SKALA)), max(1, round(h * SKALA))
        # kolor: średnia tylko z pikseli postaci (premultiplied), alfa: próg
        prem = a.astype(float); prem[..., :3] *= prem[..., 3:4] / 255.0
        im = Image.fromarray(prem.clip(0, 255).astype(np.uint8), "RGBA").resize((W, H), Image.BOX)
        s = np.array(im).astype(float)
        al = s[..., 3]
        rgb = np.where(al[..., None] > 0, s[..., :3] * 255.0 / np.maximum(al[..., None], 1), 0)
        male[i] = (rgb.clip(0, 255).astype(np.uint8), al > 120)
    # wspólna paleta
    wszystkie = np.concatenate([m[0][m[1]] for m in male.values()])[None, :, :]
    pal_img = Image.fromarray(wszystkie, "RGB").quantize(colors=KOLORY, method=Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    pal = np.array(pal_img.getpalette()[:KOLORY * 3]).reshape(-1, 3)
    for i, (rgb, al) in male.items():
        q = np.array(Image.fromarray(rgb, "RGB").quantize(palette=pal_img, dither=Image.Dither.NONE).convert("RGB"))
        out = np.zeros(q.shape[:2] + (4,), np.uint8)
        out[..., :3] = q; out[..., 3] = al * 255
        kraw = al & ~ndimage.binary_erosion(al)
        out[kraw, :3] = OUTLINE
        Image.fromarray(out, "RGBA").save(os.path.join(dst, i + ".png"))
        print(i, out.shape[1], out.shape[0])
    uzyte = set()
    for i in ID:
        a = np.array(Image.open(os.path.join(dst, i + ".png")))
        for c in a[a[..., 3] > 0][:, :3]:
            uzyte.add(tuple(int(v) for v in c))
    json.dump(sorted(uzyte), open(os.path.join(dst, "paleta.json"), "w"))
    print("kolorów:", len(uzyte))

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
