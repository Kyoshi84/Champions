#!/usr/bin/env python3
"""Animacje karczmarza (prolog, karczma): oddech i rzut kuflem.

Źródło: assets/characters/karczmarz/zrodlo.png (pixel-art 105×140, zmniejszony z grafiki od Kyoshiego).
Części: dol, gora (tułów z głową), ramie (ręka z kuflem, staw w barku), kufel_w_dloni, taca.
Klatki: idle/east/N.png, attack/east/N.png (rzut) + sprite.json, czytane przez scripts/view/actor.gd.
W rzucie kufel znika z dłoni w klatce "wypuszczenie" (sprite.json -> "wypuszczenie_ms") -
wtedy gra wypuszcza latający kufel.  Uruchomienie z katalogu repo: python3 tools/karczmarz_rig.py
"""
import json, os, sys
import numpy as np
from PIL import Image
sys.path.insert(0, os.path.dirname(__file__))
import goscie_rig as R

FOLDER = os.path.join(os.path.dirname(__file__), "..", "assets", "characters", "karczmarz")
CANVAS = (136, 148)
PODLOGA = 145
STOPY_X = 52
PAS_Y = 78
BARK = (30, 47)
RAMIE = [(3, 10), (17, 10), (17, 39), (27, 39), (33, 43), (34, 55), (24, 62), (10, 64), (2, 60), (0, 40), (0, 22)]
KUFEL = [(13, 0), (42, 0), (42, 21), (37, 22), (36, 39), (17, 39), (17, 14), (13, 10)]
TACA = [(64, 40), (105, 38), (105, 73), (64, 73)]
SUKNIA = (70, 38, 26, 255)      # kolor szaty pod ręką, gdy ręka się odsunie


def potnij(src):
    h, w = src.shape[:2]
    alfa = src[..., 3] > 0
    kufel = R.maska_wielokata(w, h, KUFEL) & alfa
    ramie = R.maska_wielokata(w, h, RAMIE) & alfa & ~kufel
    taca = R.maska_wielokata(w, h, TACA) & alfa
    yy, _ = np.mgrid[0:h, 0:w]
    reszta = alfa & ~kufel & ~ramie & ~taca

    def wytnij(m):
        o = np.zeros_like(src)
        o[m] = src[m]
        return o
    gora = wytnij(reszta & (yy < PAS_Y))
    # pod ręką (od barku w dół) szata - żeby odsunięta ręka nie zostawiała dziury
    pod = ramie & (yy >= 41)
    gora[pod] = SUKNIA
    return {
        "dol": R.Czesc("dol", wytnij(reszta & (yy >= PAS_Y - 3)), (STOPY_X, PAS_Y), None, 0),
        "gora": R.Czesc("gora", gora, (STOPY_X, PAS_Y), "dol", 1),
        "taca": R.Czesc("taca", wytnij(taca), (70, 55), "gora", 2),
        "ramie": R.Czesc("ramie", wytnij(ramie), BARK, "gora", 3),
        "kufel_w_dloni": R.Czesc("kufel_w_dloni", wytnij(kufel), (20, 30), "ramie", 4),
    }


def bez_okruchow(img, min_px=6):
    """Usuwa pojedyncze zabłąkane piksele po obrocie (małe, odłączone kawałki)."""
    from scipy import ndimage
    lab, n = ndimage.label(img[..., 3] > 0)
    if n > 1:
        rozm = ndimage.sum(np.ones_like(lab), lab, range(1, n + 1))
        for i, r in enumerate(rozm, 1):
            if r < min_px:
                img[lab == i] = 0
    return img


def idle():
    return [
        (700, {}),
        (160, {"gora": {"dy": 1}, "taca": {"dy": 1}}),
        (650, {"gora": {"dy": 1}, "taca": {"dy": 1}, "ramie": {"rot": -2}}),
        (160, {"gora": {"dy": 1}}),
    ]


def rzut():
    bez = {"ukryj": True}
    return [
        (100, {"gora": {"dx": 1}, "ramie": {"rot": 14}}),                       # zamach
        (120, {"gora": {"dx": 2}, "ramie": {"rot": 30}, "taca": {"dy": 1}}),
        (70, {"gora": {"dx": -1}, "ramie": {"rot": -22}, "kufel_w_dloni": bez}),  # wypuszczenie
        (100, {"gora": {"dx": -2}, "ramie": {"rot": -44}, "kufel_w_dloni": bez, "taca": {"dy": -1}}),
        (160, {"gora": {"dx": -1}, "ramie": {"rot": -30}, "kufel_w_dloni": bez}),
        (180, {"ramie": {"rot": -12}, "kufel_w_dloni": bez}),
        (220, {"ramie": {"rot": -4}}),                                          # nowy kufel w dłoni
    ]


def main():
    R.CANVAS, R.PODLOGA = CANVAS, PODLOGA
    src = np.array(Image.open(os.path.join(FOLDER, "zrodlo.png")).convert("RGBA"))
    czesci = potnij(src)
    W, H = CANVAS
    px, py = W // 2 - STOPY_X, PODLOGA - src.shape[0]
    czasy = {}
    for nazwa, klatki in (("idle", idle()), ("attack", rzut())):
        kat = os.path.join(FOLDER, nazwa, "east")
        os.makedirs(kat, exist_ok=True)
        for f in os.listdir(kat):
            if f.endswith(".png"):
                os.remove(os.path.join(kat, f))
        for i, (ms, poza) in enumerate(klatki):
            Image.fromarray(bez_okruchow(R.renderuj(czesci, poza, px, py)), "RGBA").save(os.path.join(kat, f"{i}.png"))
        czasy[nazwa] = [ms for ms, _ in klatki]
    meta = {
        "canvas": [W, H], "pivot": [W // 2, PODLOGA], "patrzy": "east", "czasy": czasy,
        "wypuszczenie_ms": sum(czasy["attack"][:2]),
        "dlon": [px + 26 - W // 2, py + 22 - PODLOGA],
        "_opis": "Karczmarz (prolog). Klatki generuje tools/karczmarz_rig.py z zrodlo.png. attack = rzut kuflem; "
                 "wypuszczenie_ms = moment, w którym kufel opuszcza dłoń; dlon = miejsce kufla względem pivotu.",
    }
    with open(os.path.join(FOLDER, "sprite.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)
    print(czasy, meta["wypuszczenie_ms"], meta["dlon"])


if __name__ == "__main__":
    main()
