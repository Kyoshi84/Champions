#!/usr/bin/env python3
"""Skaveni: tnie pixel-art (z tools/skaveni_prep.py) na części rigu PixelWright i zapisuje je jako wiersze
tekstu dla part_write (współrzędne płótna postaci). Uruchomienie: skaveni_czesci.py <work> <wyjście>.
Każda część: <id>__<część>.txt (wiersze) + czesci.json (płótno, kotwice, origin, klucze kolorów)."""
import json, os, sys
import numpy as np
from PIL import Image, ImageDraw

ZNAKI = "0123456789abcdefghijklmnpqrstuvwxyz"   # bez "o" (kontur); małe litery - klucze nie mogą różnić się tylko wielkością
OUTLINE = (26, 16, 14)

# płótno, przesunięcie obrazka na płótnie, części (wielokąt w pikselach obrazka, kotwica, rodzic, z)
POSTACIE = {
    "szczur_miecz": {"canvas": (192, 120), "off": (30, 33), "stopy_x": 75, "biodro": (72, 60), "wypelnij": (44, 11),
        "czesci": [
            ("ogon", [(104, 40), (136, 40), (136, 62), (104, 62)], (106, 54), 0),
            ("noga_tyl", [(99, 58), (126, 58), (126, 83), (99, 83)], (101, 62), 1),
            ("noga_przod", [(24, 64), (45, 56), (54, 62), (56, 83), (24, 83)], (50, 62), 3),
            ("ramie", [(0, 24), (38, 24), (42, 29), (56, 29), (58, 36), (50, 44), (46, 54), (36, 58), (28, 62), (0, 62)], (55, 33), 4),
        ]},
    "szczur_buzdygan": {"canvas": (192, 120), "off": (29, 27), "stopy_x": 76, "biodro": (78, 62), "wypelnij": (46, 11),
        "czesci": [
            ("ogon", [(104, 24), (121, 24), (121, 68), (104, 68)], (106, 60), 0),
            ("noga_tyl", [(98, 68), (121, 68), (121, 89), (98, 89)], (102, 70), 1),
            ("noga_przod", [(30, 66), (46, 58), (56, 64), (60, 89), (30, 89)], (50, 64), 3),
            ("ramie", [(0, 6), (28, 6), (30, 24), (40, 32), (52, 34), (58, 40), (54, 48), (48, 56), (46, 62), (30, 62), (0, 40)], (54, 40), 4),
        ]},
    "sztandarowy": {"canvas": (180, 208), "off": (25, 5), "stopy_x": 65, "biodro": (70, 170), "wypelnij": (44, 11),
        "czesci": [
            ("ogon", [(110, 146), (140, 146), (140, 172), (118, 172), (110, 166)], (112, 168), 0),
            ("noga_tyl", [(96, 174), (128, 174), (128, 199), (96, 199)], (104, 176), 1),
            ("sztandar", [(0, 0), (140, 0), (140, 45), (114, 48), (112, 138), (90, 138), (88, 112), (80, 108), (44, 103), (36, 106), (24, 116), (0, 124)], (98, 125), 3),
            ("noga_przod", [(0, 178), (30, 168), (52, 172), (54, 199), (0, 199)], (46, 176), 4),
            ("ramie", [(0, 138), (36, 138), (48, 142), (50, 152), (36, 160), (22, 174), (0, 174)], (44, 146), 5),
        ]},
}

def maska(w, h, pts):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon(pts, fill=255, outline=255)
    return np.array(im) > 0

def main(work, out):
    os.makedirs(out, exist_ok=True)
    paleta = [tuple(c) for c in json.load(open(os.path.join(work, "paleta_bez_konturu.json")))]
    klucze = {"o": "outline", ".": "transparent"}
    znak = {OUTLINE: "o"}
    for i, c in enumerate(paleta):
        znak[c] = ZNAKI[i]
        klucze[ZNAKI[i]] = "s%d" % i
    opis = {"klucze": klucze, "postacie": {}}
    for pid, d in POSTACIE.items():
        src = np.array(Image.open(os.path.join(work, pid + ".png")).convert("RGBA"))
        h, w = src.shape[:2]
        alfa = src[..., 3] > 0
        ox, oy = d["off"]
        zajete = np.zeros((h, w), bool)
        maski = {}
        for nazwa, pts, kot, z in d["czesci"]:
            m = maska(w, h, pts) & alfa & ~zajete
            maski[nazwa] = m
            zajete |= m
        maski["tulow"] = alfa & ~zajete
        # pod ręką z bronią: ciemne wypełnienie, żeby zamach nie zostawiał dziury w tułowiu
        ramie = maski["ramie"]
        wx = d["wypelnij"][0]
        dziura = ramie.copy(); dziura[:, :wx] = False
        tulow_img = np.zeros_like(src); tulow_img[maski["tulow"]] = src[maski["tulow"]]
        tulow_img[dziura & ~maski["tulow"]] = list(paleta[d["wypelnij"][1]]) + [255]
        czesci = []
        bx = d["biodro"]
        lista = [("tulow", None, (bx[0], bx[1]), 2)] + [(n, None, k, z) for n, _, k, z in d["czesci"]]
        for nazwa, _, kot, z in lista:
            img = tulow_img if nazwa == "tulow" else np.where(maski[nazwa][..., None], src, 0)
            m = img[..., 3] > 0
            ys, xs = np.where(m)
            y0, y1, x0, x1 = ys.min(), ys.max() + 1, xs.min(), xs.max() + 1
            wiersze = []
            for y in range(y0, y1):
                r = "".join(znak[tuple(int(v) for v in img[y, x, :3])] if img[y, x, 3] else "." for x in range(x0, x1))
                wiersze.append("|".join(r[i:i + 8] for i in range(0, len(r), 8)))
            plik = os.path.join(out, f"{pid}__{nazwa}.txt")
            open(plik, "w").write("\n".join(wiersze))
            czesci.append({"nazwa": nazwa, "origin": [int(x0 + ox), int(y0 + oy)], "kotwica": [kot[0] + ox, kot[1] + oy], "z": z,
                           "rodzic": None if nazwa == "tulow" else "tulow", "plik": plik, "rozmiar": [int(x1 - x0), int(y1 - y0)]})
        opis["postacie"][pid] = {"canvas": d["canvas"], "pivot": [d["stopy_x"] + ox, oy + h], "czesci": czesci}
    json.dump(opis, open(os.path.join(out, "czesci.json"), "w"), ensure_ascii=False, indent=1)

if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
