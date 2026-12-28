#!/usr/bin/env python3
"""Warstwy planszy Areny (assets/levels/arena/) z dwóch grafik autora gry:
  mury.png  - mury areny z chorągwią Carroburga (RGBA, przezroczyste niebo),
  pasy.png  - arkusz czterech pasów: niebo, dalekie mury, ziemia, pierwszy plan (szachownica zamiast przezroczystości).
Użycie: python3 tools/arena_tlo.py mury.png pasy.png
Wynik (1280x720 każda, zgodnie z docs/SPECYFIKACJA_GRAFIKI_POZIOMOW.md): niebo.png, mury.png, ziemia.png, przod.png."""
import sys
import numpy as np
from PIL import Image
from scipy import ndimage

W, H = 1280, 720
HORYZONT = 318            # tu mur styka się z ziemią (pierwszy tor: stopy na y = 340)
MUR_DOL = 665             # ten sam styk na obrazku źródłowym
OUT = "assets/levels/arena/"
mury = Image.open(sys.argv[1]).convert("RGBA")
pasy = Image.open(sys.argv[2]).convert("RGB")
S = W / mury.width


def zapisz(a, nazwa):
    Image.fromarray(a, "RGBA").save(OUT + nazwa)


# --- mury: skala do szerokości ekranu, styk z ziemią na HORYZONT, góra ucięta; alfa tylko 0 albo 255
m = np.array(mury.resize((W, round(mury.height * S)), Image.LANCZOS))
m[..., 3] = np.where(m[..., 3] > 140, 255, 0)
gora = round(MUR_DOL * S) - HORYZONT
warstwa = np.zeros((H, W, 4), np.uint8)
KON = 392                 # do tego wiersza ziemia pochodzi z obrazka murów (cienie i rekwizyty pod murem)
warstwa[:KON] = m[gora:gora + KON]

# --- ziemia: pas z arkusza powiększony, dopasowany barwą, z postrzępionym przejściem w ziemię spod murów
zr = pasy.crop((300, 440, 1200, 621))
k = (H - 352) / zr.height
z = np.array(zr.resize((round(zr.width * k), H - 352), Image.NEAREST)).astype(float)[:, :W]
wzor = m[gora + 338:gora + 392, :, :3].reshape(-1, 3).astype(float)
z = (z - z.reshape(-1, 3).mean(0)) * 0.8 + wzor.mean(0)
ziemia = np.zeros((H, W, 4), np.uint8)
ziemia[352:, :, :3] = np.clip(z, 0, 255)
ziemia[352:, :, 3] = 255
rng = np.random.default_rng(7)
szum = np.repeat(np.repeat(rng.random((H // 3 + 1, W // 9 + 1)), 3, 0), 9, 1)[:H, :W]
y = np.arange(H)[:, None]
prog = np.clip((y - 356) / (KON - 356), 0, 1)
warstwa[..., 3] = np.where((y > 356) & (szum < prog), 0, warstwa[..., 3])
szare = (warstwa[..., :3].max(2).astype(int) - warstwa[..., :3].min(2) < 34) & (warstwa[..., :3].max(2) > 95)
warstwa[..., 3] = np.where((y > 356) & szare, 0, warstwa[..., 3])      # ucięte w połowie kamienie
warstwa[KON:, :, 3] = 0
warstwa[warstwa[..., 3] == 0] = 0
zapisz(warstwa, "mury.png")
zapisz(ziemia, "ziemia.png")

# --- niebo
n = np.array(pasy.crop((60, 62, 60 + W, 203)))
niebo = np.zeros((H, W, 4), np.uint8)
niebo[:n.shape[0], :, :3] = n
niebo[n.shape[0]:, :, :3] = n[-1].mean(0)
niebo[..., 3] = 255
zapisz(niebo, "niebo.png")

# --- pierwszy plan: szachownica (jasna, bezbarwna) połączona z górną krawędzią znika, biel na tarczy zostaje
p = np.array(pasy.crop((0, 628, pasy.width, pasy.height)))
jasne = (p.min(2) > 205) & (p.max(2).astype(int) - p.min(2) < 16)
lab, ile = ndimage.label(jasne)
gorne = set(lab[0])
tlo = np.isin(lab, [i for i in range(1, ile + 1) if i in gorne])
tlo |= jasne & ~((np.arange(p.shape[1]) > 625) & (np.arange(p.shape[1]) < 725))[None, :]      # prześwity (np. w pętli wstęgi)
a = np.dstack([p, np.where(ndimage.binary_dilation(tlo), 0, 255).astype(np.uint8)])
a[a[..., 3] == 0] = 0
f = np.array(Image.fromarray(a, "RGBA").resize((W, round(a.shape[0] * S)), Image.NEAREST))
przod = np.zeros((H, W, 4), np.uint8)
przod[H - f.shape[0]:] = f
zapisz(przod, "przod.png")
