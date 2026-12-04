#!/usr/bin/env python3
"""Animacje gości karczmy (prolog): rig z części wyciętych z grafik postaci.

Każda postać (assets/characters/goscie/<id>/zrodlo.png, pixel-art ~112 px) jest cięta na części
(nogi, dolna i górna połowa ciała, ramiona, opcjonalnie kufel). Animacje pozują części
(przesunięcie, obrót wokół stawu, dziedziczenie po rodzicu) i są zapisywane jako klatki
<anim>/east/N.png + sprite.json, tak jak pozostałe postacie (czyta je scripts/view/actor.gd).

Uruchomienie z katalogu repo:  python3 tools/goscie_rig.py
Animacje: idle (oddech), walk (bieg: nogi i ramiona), catch (łapanie kufla z piwem).
"""
import json, math, os
import numpy as np
from PIL import Image, ImageDraw
from scipy import ndimage

ROOT = os.path.join(os.path.dirname(__file__), "..", "assets", "characters", "goscie")
KUFEL = os.path.join(os.path.dirname(__file__), "..", "assets", "levels", "karczma", "props", "kufel.png")
OUTLINE = (24, 16, 14, 255)
CANVAS = (104, 128)          # szerokość, wysokość klatki
PODLOGA = 124                # y stóp na klatce

# --- definicje postaci: wielokąty części we współrzędnych zrodlo.png -------------------------
POSTACIE = {
    "mieszczka": {
        "nazwa": "Mieszczka z kuflem",
        "patrzy": "east",
        "stopy_x": 22,
        "pas_y": 58,
        "nogi_y": 98, "nogi_x": 22,
        "ramie_wolne": {"wielokat": [(41, 28), (57, 28), (57, 58), (47, 58), (45, 52), (41, 50)], "staw": (42, 30)},
        "ramie_trzyma": {"wielokat": [(2, 0), (20, 0), (20, 17), (23, 20), (26, 24), (26, 36), (20, 40), (10, 46), (0, 46), (0, 20)], "staw": (24, 28)},
        # dłoń wolnego ramienia (tu łapie drugi kufel) i jej kierunek "w górę" przy łapaniu
        "dlon": (47, 50),
        "lap": "akimbo",
    },
    "chlop_miotla": {
        "nazwa": "Chłop z miotłą",
        "patrzy": "west",
        "stopy_x": 25,
        "pas_y": 56,
        "nogi_y": 88, "nogi_x": 24,
        "ramie_wolne": {"wielokat": [(11, 25), (20, 25), (20, 47), (16, 50), (15, 57), (4, 57), (0, 50), (0, 35), (6, 27)], "staw": (16, 30)},
        "ramie_trzyma": {"wielokat": [(41, 26), (48, 27), (51, 44), (55, 58), (58, 75), (67, 84), (67, 110), (48, 110), (48, 88), (52, 80), (50, 64), (46, 53), (41, 47)], "staw": (44, 30)},
        "dlon": (9, 53),
        "lap": "wisi",
    },
    "chlop_kij": {
        "nazwa": "Chłop z kijem",
        "patrzy": "east",
        "stopy_x": 27,
        "pas_y": 58,
        "nogi_y": 90, "nogi_x": 26,
        "ramie_wolne": {"wielokat": [(8, 26), (14, 26), (14, 48), (12, 54), (12, 65), (3, 65), (0, 57), (0, 44), (4, 31)], "staw": (12, 30)},
        "ramie_trzyma": {"wielokat": [(42, 22), (55, 22), (55, 112), (44, 112), (44, 52), (41, 48), (41, 30)], "staw": (43, 29)},
        "dlon": (7, 61),
        "lap": "wisi",
    },
}


def maska_wielokata(w, h, pts):
    im = Image.new("L", (w, h), 0)
    ImageDraw.Draw(im).polygon(pts, fill=255, outline=255)
    return np.array(im) > 0


class Czesc:
    def __init__(self, nazwa, obraz, staw, rodzic=None, z=0):
        self.nazwa, self.obraz, self.staw, self.rodzic, self.z = nazwa, obraz, np.array(staw, float), rodzic, z


def potnij(src, d):
    """Dzieli obraz na części. Zwraca dict nazwa -> Czesc (współrzędne źródła)."""
    h, w = src.shape[:2]
    alfa = src[..., 3] > 0
    wolne = maska_wielokata(w, h, d["ramie_wolne"]["wielokat"]) & alfa
    trzyma = maska_wielokata(w, h, d["ramie_trzyma"]["wielokat"]) & alfa & ~wolne
    yy, xx = np.mgrid[0:h, 0:w]
    reszta = alfa & ~wolne & ~trzyma
    noga_l = reszta & (yy >= d["nogi_y"]) & (xx < d["nogi_x"])
    noga_p = reszta & (yy >= d["nogi_y"]) & (xx >= d["nogi_x"])
    reszta &= ~(noga_l | noga_p)
    gora = reszta & (yy < d["pas_y"])
    dol = reszta & (yy >= d["pas_y"] - 3)      # 3 wiersze zakładki pod górą: ruch tułowia nie otwiera szpary

    def wytnij(m):
        o = np.zeros_like(src)
        o[m] = src[m]
        return o
    sx = d["stopy_x"]
    c = {
        "noga_l": Czesc("noga_l", wytnij(noga_l), (sx - 5, d["nogi_y"]), None, 0),
        "noga_p": Czesc("noga_p", wytnij(noga_p), (sx + 5, d["nogi_y"]), None, 1),
        "dol": Czesc("dol", wytnij(dol), (sx, d["pas_y"]), None, 2),
        "gora": Czesc("gora", wytnij(gora), (sx, d["pas_y"]), "dol", 3),
        "ramie_trzyma": Czesc("ramie_trzyma", wytnij(trzyma), d["ramie_trzyma"]["staw"], "gora", 4),
        "ramie_wolne": Czesc("ramie_wolne", wytnij(wolne), d["ramie_wolne"]["staw"], "gora", 5),
    }
    # kufel łapany w wolną dłoń (rysowany przed dłonią, zawsze pionowo)
    k = Image.open(KUFEL).convert("RGBA")
    k = k.resize((13, 15), Image.BOX)
    ka = np.array(k)
    ka[..., 3] = np.where(ka[..., 3] > 110, 255, 0)
    m = ka[..., 3] > 0
    kraw = m & ~ndimage.binary_erosion(m)
    ka[kraw] = OUTLINE
    kufel = np.zeros_like(src)
    kx, ky = d["dlon"]
    x0, y0 = kx - 6, ky - 13
    for y in range(15):
        for x in range(13):
            if ka[y, x, 3] and 0 <= y0 + y < h and 0 <= x0 + x < w:
                kufel[y0 + y, x0 + x] = ka[y, x]
    c["kufel"] = Czesc("kufel", kufel, d["dlon"], "ramie_wolne", 6)
    return c


def obroc_punkt(p, staw, kat):
    a = math.radians(kat)
    v = p - staw
    return staw + np.array([v[0] * math.cos(a) - v[1] * math.sin(a), v[0] * math.sin(a) + v[1] * math.cos(a)])


def transformacje(czesci, poza):
    """Dla każdej części: (kąt w stopniach, funkcja punkt_zrodla -> punkt_ekranu), z dziedziczeniem po rodzicu."""
    wynik = {}

    def licz(n):
        if n in wynik:
            return wynik[n]
        c = czesci[n]
        p = poza.get(n, {})
        kat = float(p.get("rot", 0))
        przes = np.array([p.get("dx", 0), p.get("dy", 0)], float)
        if c.rodzic:
            kat_r, f_r = licz(c.rodzic)
            staw_ekr = f_r(c.staw)
            kat_c = kat_r + kat
            if p.get("pion"):
                kat_c = float(p.get("rot", 0))
        else:
            staw_ekr = c.staw.copy()
            kat_c = kat
        staw_ekr = staw_ekr + przes

        def f(pt, c=c, kat_c=kat_c, staw_ekr=staw_ekr):
            return obroc_punkt(np.array(pt, float), c.staw, kat_c) - c.staw + staw_ekr
        wynik[n] = (kat_c, f)
        return wynik[n]
    for n in czesci:
        licz(n)
    return wynik


def renderuj(czesci, poza, przes_x, przes_y):
    W, H = CANVAS
    out = np.zeros((H, W, 4), np.uint8)
    tr = transformacje(czesci, poza)
    kolej = sorted(czesci.values(), key=lambda c: c.z + poza.get(c.nazwa, {}).get("z", 0))
    yy, xx = np.mgrid[0:H, 0:W]
    for c in kolej:
        if poza.get(c.nazwa, {}).get("ukryj", c.nazwa == "kufel" and not poza.get("kufel", {}).get("pokaz")):
            continue
        kat, f = tr[c.nazwa]
        # odwzorowanie odwrotne: piksel ekranu -> piksel źródła (najbliższy sąsiad, bez wygładzania)
        staw_ekr = f(c.staw)
        a = math.radians(-kat)
        vx = xx - przes_x - staw_ekr[0] + 0.0
        vy = yy - przes_y - staw_ekr[1] + 0.0
        sx = vx * math.cos(a) - vy * math.sin(a) + c.staw[0]
        sy = vx * math.sin(a) + vy * math.cos(a) + c.staw[1]
        h, w = c.obraz.shape[:2]
        px = np.zeros((H, W, 4), np.uint8)
        # najbliższy sąsiad; przy obrocie dziury w cienkich liniach (trzonek, kij) łata sąsiedni piksel źródła
        kandydaci = [(np.floor(sx + 0.5), np.floor(sy + 0.5))]
        if abs(kat) > 0.01:
            kandydaci += [(np.floor(sx), np.floor(sy)), (np.ceil(sx), np.floor(sy)), (np.floor(sx), np.ceil(sy)), (np.ceil(sx), np.ceil(sy))]
        for kx, ky in kandydaci:
            ix, iy = kx.astype(int), ky.astype(int)
            ok = (ix >= 0) & (ix < w) & (iy >= 0) & (iy < h) & (px[..., 3] == 0)
            src = np.zeros((H, W, 4), np.uint8)
            src[ok] = c.obraz[iy[ok], ix[ok]]
            m2 = src[..., 3] > 0
            px[m2] = src[m2]
        m = px[..., 3] > 0
        out[m] = px[m]
    # kontur sylwetki (części odsłonięte przez ruch dostają obwódkę jak reszta postaci)
    m = out[..., 3] > 0
    kraw = m & ~ndimage.binary_erosion(m)
    out[kraw] = OUTLINE
    return out


# --- animacje ------------------------------------------------------------------------------

def anim_idle(d):
    """Oddech: górna połowa opada o piksel, ramiona lekko za nią."""
    return [
        (650, {}),
        (160, {"gora": {"dy": 1}}),
        (600, {"gora": {"dy": 1}, "ramie_wolne": {"rot": 2}}),
        (160, {"gora": {"dy": 1}}),
    ]


def anim_walk(d):
    """Bieg: 6 klatek, nogi na przemian do przodu i w górę, ramiona wahadłowo, podskok tułowia."""
    klatki = []
    trzyma_amp = 6 if d["lap"] == "akimbo" else 5
    for i in range(6):
        p = i / 6.0 * math.tau
        s, c = math.sin(p), math.cos(p)
        lot = -1 if i in (1, 4) else 0
        klatki.append((95, {
            "noga_l": {"dx": round(4 * s), "dy": -round(3 * max(0.0, c)) + lot},
            "noga_p": {"dx": -round(4 * s), "dy": -round(3 * max(0.0, -c)) + lot},
            "dol": {"dy": lot, "dx": round(s)},
            "gora": {"dx": 1, "dy": 0},
            "ramie_wolne": {"rot": round(-28 * s) if d["lap"] != "akimbo" else round(-8 * s)},
            "ramie_trzyma": {"rot": round(trzyma_amp * s)},
        }))
    return klatki


def anim_catch(d):
    """Łapanie kufla: sięgnięcie w górę wolną ręką, podskok, kufel w dłoni, triumf i opuszczenie."""
    if d["lap"] == "akimbo":
        # mieszczka: kufel w uniesionej ręce już ma - drugi łapie wolną ręką z biodra
        r = lambda k: {"rot": k}
        return [
            (90, {"ramie_wolne": r(-35), "gora": {"dy": -1}}),
            (90, {"ramie_wolne": r(-80), "dol": {"dy": -2}, "noga_l": {"dy": -2}, "noga_p": {"dy": -2}, "gora": {"dy": -1}}),
            (140, {"ramie_wolne": r(-95), "kufel": {"pokaz": True, "pion": True}, "dol": {"dy": -2}, "noga_l": {"dy": -2}, "noga_p": {"dy": -2}}),
            (220, {"ramie_wolne": r(-90), "ramie_trzyma": r(14), "kufel": {"pokaz": True, "pion": True}}),
            (260, {"ramie_wolne": r(-80), "ramie_trzyma": r(18), "gora": {"dy": 1}, "kufel": {"pokaz": True, "pion": True}}),
            (200, {"ramie_wolne": r(-40), "kufel": {"pokaz": True, "pion": True}}),
        ]
    r = lambda k: {"rot": k}
    return [
        (90, {"ramie_wolne": r(60), "gora": {"dx": -1, "dy": -1}}),
        (90, {"ramie_wolne": r(122), "dol": {"dy": -2}, "noga_l": {"dy": -3}, "noga_p": {"dy": -2}, "gora": {"dy": -1}}),
        (140, {"ramie_wolne": r(140), "kufel": {"pokaz": True, "pion": True}, "dol": {"dy": -2}, "noga_l": {"dy": -3}, "noga_p": {"dy": -2}}),
        (220, {"ramie_wolne": r(136), "kufel": {"pokaz": True, "pion": True}}),
        (260, {"ramie_wolne": r(130), "gora": {"dy": 1}, "kufel": {"pokaz": True, "pion": True}}),
        (200, {"ramie_wolne": r(90), "kufel": {"pokaz": True, "pion": True}}),
    ]


ANIMACJE = {"idle": anim_idle, "walk": anim_walk, "catch": anim_catch}


def buduj(pid, d):
    folder = os.path.join(ROOT, pid)
    src = np.array(Image.open(os.path.join(folder, "zrodlo.png")).convert("RGBA"))
    czesci = potnij(src, d)
    W, H = CANVAS
    przes_x = W // 2 - d["stopy_x"]
    przes_y = PODLOGA - src.shape[0]
    czasy = {}
    for nazwa, fn in ANIMACJE.items():
        klatki = fn(d)
        kat = os.path.join(folder, nazwa, "east")
        os.makedirs(kat, exist_ok=True)
        for f in os.listdir(kat):
            if f.endswith(".png"):
                os.remove(os.path.join(kat, f))
        for i, (ms, poza) in enumerate(klatki):
            Image.fromarray(renderuj(czesci, poza, przes_x, przes_y), "RGBA").save(os.path.join(kat, f"{i}.png"))
        czasy[nazwa] = [ms for ms, _ in klatki]
    meta = {
        "canvas": [W, H],
        "pivot": [W // 2, PODLOGA],
        "patrzy": d["patrzy"],
        "czasy": czasy,
        "_opis": "Gość karczmy (%s). Klatki generuje tools/goscie_rig.py z zrodlo.png: części noga_l, noga_p, dol, gora, "
                 "ramie_trzyma, ramie_wolne (+ kufel). idle = oddech, walk = bieg, catch = łapanie kufla. "
                 "patrzy = w którą stronę patrzy rysunek (Actor odbija sprite, gdy idzie w drugą)." % d["nazwa"],
    }
    with open(os.path.join(folder, "sprite.json"), "w", encoding="utf-8") as f:
        json.dump(meta, f, ensure_ascii=False, indent=1)
    print(pid, {k: len(v) for k, v in czasy.items()})


if __name__ == "__main__":
    for pid, d in POSTACIE.items():
        buduj(pid, d)
