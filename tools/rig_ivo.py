"""Klatki Kapitana Ivo Eggerta z rigu (tools/rig/ivo.json + ivo_czesci.png).

Rig i pozy są te same co w PixelWright („Kapitan Ivo Eggert”): 20 części, dwa stawy w każdej ręce i nodze, osobna stopa,
beret, włosy, herb i pochwa. Różnica jest jedna: tutaj części mają 4-krotną rozdzielczość, więc po obrocie każda klatka
jest na nowo zamieniana na piksele i kolory palety, zamiast obracać gotowe piksele. Dlatego krawędzie są czystsze.

Użycie: python3 tools/rig_ivo.py            -> podgląd ivo_animacje.png
        python3 tools/rig_ivo.py --zapisz   -> klatki do assets/characters/ivo/<animacja>/east/N.png"""
import json, math, os, shutil, sys
import cv2
import numpy as np
from PIL import Image

TU = os.path.dirname(os.path.abspath(__file__))
R = json.load(open(os.path.join(TU, 'rig', 'ivo.json')))
W, H = R['canvas']; K = R['skala']
NAZWY = [f'{r}.{i}' for r, k in R['paleta'].items() for i in range(len(k))]
PAL = np.array([[int(h[i:i + 2], 16) for i in (1, 3, 5)] for k in R['paleta'].values() for h in k], np.uint8)
LAB = cv2.cvtColor(PAL[None].astype(np.float32) / 255, cv2.COLOR_RGB2LAB)[0]
CZ = {p['name']: p for p in R['parts']}
KOLEJ = [p['name'] for p in R['parts'] if p['kolory']]
MASKA = np.zeros((len(KOLEJ), len(PAL)), bool)
for i, n in enumerate(KOLEJ):
    MASKA[i, [NAZWY.index(c) for c in CZ[n]['kolory']]] = True
KRZYZ = np.array([[0, 1, 0], [1, 1, 1], [0, 1, 0]], np.uint8)


def _wczytaj():
    ark = np.asarray(Image.open(os.path.join(TU, 'rig', 'ivo_czesci.png')).convert('RGBA')).astype(np.float32) / 255
    out = {}
    for p in R['parts']:
        if p['name'] == 'smuga':
            continue
        for v, (x, y, w, h, x0, y0) in p['warianty'].items():
            c = ark[y:y + h, x:x + w].copy(); c[..., :3] *= c[..., 3:]
            im = np.zeros((H * K, W * K, 4), np.float32); im[y0:y0 + h, x0:x0 + w] = c; out[p['name'], v] = im
    sm = np.asarray(Image.open(os.path.join(TU, 'rig', 'ivo_smugi.png')).convert('RGBA'))
    for v, (x, y, w, h, x0, y0) in CZ['smuga']['warianty'].items():
        im = np.zeros((H, W, 4), np.uint8); im[y0:y0 + h, x0:x0 + w] = sm[y:y + h, x:x + w]; out['smuga', v] = im
    return out


def macierze(poza):
    """położenie każdej części: obrót wokół stawu, ruch rodzica, a na końcu przesunięcie w osiach ekranu (jak w PixelWright)"""
    T = {}
    def f(n):
        if n not in T:
            q = poza.get(n, {}); a = np.array(CZ[n]['anchor'], float); t = math.radians(q.get('rot', 0)); c, s = math.cos(t), math.sin(t)
            M = np.eye(3); M[:2, :2] = [[c, -s], [s, c]]; M[:2, 2] = a - M[:2, :2] @ a
            M = f(CZ[n]['parent']) @ M if CZ[n]['parent'] else M; M[:2, 2] += [q.get('dx', 0), q.get('dy', 0)]
            T[n] = M
        return T[n]
    for n in CZ:
        f(n)
    return T


def klatka(poza, czesci):
    T = macierze(poza); hi = np.zeros((H * K, W * K, 4), np.float32); et = np.full((H * K, W * K), 255, np.uint8)
    for n in sorted(KOLEJ, key=lambda n: CZ[n]['z'] + poza.get(n, {}).get('z', 0)):
        q = poza.get(n, {}); v = q.get('variant', 'default')
        if q.get('hidden') or (n, v) not in czesci:
            continue
        M = T[n]; im = czesci[n, v]
        if not np.allclose(M, np.eye(3)):
            im = cv2.warpAffine(im, np.concatenate([M[:2, :2], M[:2, 2:] * K], 1), (W * K, H * K), flags=cv2.INTER_LINEAR)
        hi = im + hi * (1 - im[..., 3:]); et[im[..., 3] > .5] = KOLEJ.index(n)
    # zmniejszenie do pikseli gry, lekkie wyostrzenie tylko w obrębie sylwetki
    A = cv2.resize(hi[..., 3], (W, H), interpolation=cv2.INTER_AREA)[..., None]
    C = cv2.resize(hi[..., :3], (W, H), interpolation=cv2.INTER_AREA) / np.maximum(A, 1e-3) * 255
    rozm = cv2.GaussianBlur(C * A, (0, 0), 1.0) / np.maximum(cv2.GaussianBlur(A[..., 0], (0, 0), 1.0)[..., None], 1e-3)
    C = (C + (C - rozm) - 108) * 1.1 + 108; g = C.mean(-1, keepdims=True); C = np.clip(g + (C - g) * 1.08, 0, 255)
    # najbliższy kolor palety, ale tylko z barw materiału części, która zajmuje najwięcej miejsca w pikselu
    b = et.reshape(H, K, W, K).transpose(0, 2, 1, 3).reshape(H, W, -1); L = np.zeros((H, W), int); naj = np.zeros((H, W), int)
    for i in range(len(KOLEJ)):
        ile = (b == i).sum(-1); L = np.where(ile > naj, i, L); naj = np.maximum(naj, ile)
    lab = cv2.cvtColor((C / 255).astype(np.float32), cv2.COLOR_RGB2LAB)
    d = ((lab[:, :, None] - LAB[None, None]) ** 2 * np.array([1.25, 1, 1])).sum(-1)
    d = np.where(MASKA[L] | (naj == 0)[..., None], d, 1e9)
    m = A[..., 0] >= .5; out = np.zeros((H, W, 4), np.uint8); out[m] = np.concatenate([PAL[d.argmin(-1)[m]], np.full((m.sum(), 1), 255, np.uint8)], 1)
    out[(cv2.dilate(m.astype(np.uint8), KRZYZ) > 0) & ~m] = [*PAL[0], 255]      # ciemny obrys dookoła
    s = poza.get('smuga', {})
    if s.get('variant') and not s.get('hidden'):
        sm = czesci['smuga', s['variant']]; gdzie = (sm[..., 3] > 0) & ((out[..., 3] == 0) | (s.get('z', 0) > 10)); out[gdzie] = sm[gdzie]
    return Image.fromarray(out)


def animacje():
    cz = _wczytaj()
    return {a: [klatka(p, cz) for p in d['frames']] for a, d in R['anims'].items()}


if __name__ == '__main__':
    an = animacje(); cel = os.path.join(TU, '..', 'assets', 'characters', 'ivo')
    if '--zapisz' in sys.argv:
        for a, fr in an.items():
            d = os.path.join(cel, a, 'east'); os.makedirs(d, exist_ok=True)
            for f in os.listdir(d):
                if f.split('.')[0].isdigit() and int(f.split('.')[0]) >= len(fr):
                    os.remove(os.path.join(d, f))
            for i, f in enumerate(fr):
                f.save(os.path.join(d, f'{i}.png'))
    n = max(len(f) for f in an.values()); ark = Image.new('RGBA', (W * n, H * len(an)), (60, 40, 36, 255))
    for j, fr in enumerate(an.values()):
        for i, f in enumerate(fr):
            ark.alpha_composite(f, (W * i, H * j))
    ark.save('ivo_animacje.png')
