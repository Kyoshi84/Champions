#!/usr/bin/env python3
"""Szczur Mag: tnie pixel-art (tools/skaven_mag_prep.py) na części rigu PixelWright, zapisuje wiersze dla part_write
w blokach (każdy z własnym origin) i mapę znak -> token palety projektu „Skaveni – Wojownicy”.
Barwy z palety wojowników mają tokeny s0..s33, nowe barwy maga - m0, m1, ...
Użycie: skaven_mag_czesci.py <work/mag> <work/sk/paleta_bez_konturu.json> <wyjście>"""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw

ZNAKI = "0123456789abcdefghijklmnpqrstuvwxyz"   # bez "o" (kontur); klucze nie mogą różnić się tylko wielkością liter
OUTLINE = (26, 16, 14)
CANVAS = (160, 184)
OFF = (16, 4)
STOPY_X = 55
BIODRO = (55, 150)
CZESCI = [   # nazwa, wielokąt (piksele obrazka), kotwica, z
    ("ogon", [(0, 93), (22, 92), (22, 108), (14, 116), (10, 128), (14, 134), (32, 136), (32, 147), (0, 147)], (30, 141), 0),
    ("noga_tyl", [(70, 160), (100, 160), (100, 176), (70, 176)], (80, 162), 1),
    ("laska", [(78, 0), (127, 0), (127, 50), (116, 62), (106, 78), (102, 86), (103, 97), (87, 97), (88, 84), (93, 75), (93, 46), (80, 44), (78, 40)], (94, 91), 3),
    ("noga_przod", [(8, 157), (40, 157), (40, 176), (8, 176)], (28, 160), 4),
    ("ramie", [(8, 64), (36, 64), (40, 80), (46, 88), (47, 99), (36, 99), (28, 96), (18, 92), (8, 88)], (44, 94), 5),
]
WYPELNIJ_X = 34        # pod ręką (od tej kolumny w prawo) ciemna szata, żeby gest nie zostawiał dziury

def maska(w, h, pts):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon(pts, fill=255, outline=255)
    return np.array(im) > 0

def main(work, pal_path, out, B=40):
    os.makedirs(out, exist_ok=True)
    src = np.array(Image.open(os.path.join(work, "szczur_mag.png")).convert("RGBA"))
    h, w = src.shape[:2]
    pal = [tuple(c) for c in json.load(open(pal_path))]
    kol = json.load(open(os.path.join(work, "kolory.json")))
    uzyte = [tuple(c) for c in kol["uzyte"]]
    nowe = [tuple(c) for c in kol["nowe"]]
    token = {OUTLINE: "outline"}
    for c in uzyte:
        token[c] = "s%d" % pal.index(c) if c in pal else "m%d" % nowe.index(c)
    znak = {OUTLINE: "o"}
    klucze = {"o": "outline", ".": "transparent"}
    for i, c in enumerate(uzyte):
        znak[c] = ZNAKI[i]; klucze[ZNAKI[i]] = token[c]
    alfa = src[..., 3] > 0
    zajete = np.zeros((h, w), bool); maski = {}
    for n, pts, _, _ in CZESCI:
        maski[n] = maska(w, h, pts) & alfa & ~zajete; zajete |= maski[n]
    maski["tulow"] = alfa & ~zajete
    tul = np.where(maski["tulow"][..., None], src, 0)
    dz = maski["ramie"].copy(); dz[:, :WYPELNIJ_X] = False
    ciemny = min(uzyte, key=lambda c: (c[0] - 55) ** 2 + (c[1] - 57) ** 2 + (c[2] - 69) ** 2)     # ciemnoszara szata
    tul[dz & ~maski["tulow"]] = list(ciemny) + [255]
    czesci = [("tulow", BIODRO, 2)] + [(n, k, z) for n, _, k, z in CZESCI]
    wynik = {"klucze": klucze, "nowe_kolory": {"m%d" % i: "#%02x%02x%02x" % c for i, c in enumerate(nowe)},
             "canvas": CANVAS, "pivot": [STOPY_X + OFF[0], OFF[1] + h], "czesci": []}
    for n, kot, z in czesci:
        img = tul if n == "tulow" else np.where(maski[n][..., None], src, 0)
        m = img[..., 3] > 0
        ys, xs = np.where(m)
        x0, x1 = xs.min(), xs.max() + 1
        L = ["".join(znak[tuple(int(v) for v in img[y, x, :3])] if img[y, x, 3] else "." for x in range(x0, x1)) for y in range(ys.min(), ys.max() + 1)]
        bloki = []
        for i in range(0, len(L), B):
            g = L[i:i + B]
            lead = min((len(l) - len(l.lstrip(".")) for l in g if l.strip(".")), default=0)
            rows = [l[lead:].rstrip(".") for l in g]
            while rows and rows[-1] == "": rows.pop()
            if not any(rows): continue
            wm = max(len(r) for r in rows)
            bloki.append({"origin": [int(x0 + lead + OFF[0]), int(ys.min() + i + OFF[1])], "rows": [r.ljust(wm, ".") for r in rows]})
        wynik["czesci"].append({"nazwa": n, "kotwica": [kot[0] + OFF[0], kot[1] + OFF[1]], "z": z, "rodzic": None if n in ("tulow", "noga_tyl", "noga_przod") else "tulow", "bloki": bloki})
    json.dump(wynik, open(os.path.join(out, "mag_czesci.json"), "w"), ensure_ascii=False)
    print("pivot", wynik["pivot"], "kolory", len(uzyte), "nowe", len(nowe), "znaków", sum(len(r) for c in wynik["czesci"] for b in c["bloki"] for r in b["rows"]))

if __name__ == "__main__":
    main(*sys.argv[1:4])
