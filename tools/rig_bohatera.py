"""Rig bohatera: dzieli obraz (assets/characters/<id>/rig_zrodlo.png) na części wg rig_bohatera.json
i renderuje klatki animacji z tymi samymi pozami, co rig w PixelWright (projekty „Smoczy Cech – Artur”,
„Kapłanka Shaily”). Użycie: python3 tools/rig_bohatera.py artur shaily  -> podgląd *_animacje.png."""
import json, math, sys, os
import numpy as np
from PIL import Image, ImageDraw
R = json.load(open(os.path.join(os.path.dirname(__file__), 'rig_bohatera.json')))

def czesci(n):
    cfg = R[n]; src = Image.open(os.path.join(os.path.dirname(__file__), '..', 'assets', 'characters', n, 'rig_zrodlo.png')).convert('RGBA')
    W, H = cfg['canvas']; ox, oy = cfg['offset']
    full = Image.new('RGBA', (W, H)); full.paste(src, (ox, oy), src)
    zajete = Image.new('L', (W, H), 0)
    out = {}
    for p in cfg['parts']:
        if 'poly' in p:
            m = Image.new('L', (W, H), 0)
            ImageDraw.Draw(m).polygon([(x + ox, y + oy) for x, y in p['poly']], fill=255)
            img = Image.new('RGBA', (W, H)); img.paste(full, (0, 0), m)
            out[p['name']] = img
            zajete.paste(255, (0, 0), m)
    for p in cfg['parts']:
        if p.get('reszta'):
            m = Image.eval(zajete, lambda v: 255 - v)
            img = Image.new('RGBA', (W, H)); img.paste(full, (0, 0), m); out[p['name']] = img
        elif p['name'] not in out:
            out[p['name']] = Image.new('RGBA', (W, H))
    return out

def _mac(a, d, rot):
    t = math.radians(rot); c, s = math.cos(t), math.sin(t)
    # p' = R (p - a) + a + d   (obrót zgodnie z ruchem wskazówek zegara na ekranie, y w dół)
    Rm = np.array([[c, -s], [s, c]])
    M = np.eye(3); M[:2, :2] = Rm; M[:2, 2] = -Rm @ np.array(a) + np.array(a) + np.array(d)
    return M

def klatka(n, poza, cz=None):
    cfg = R[n]; cz = cz or czesci(n); W, H = cfg['canvas']
    P = {p['name']: p for p in cfg['parts']}
    cache = {}
    def T(name):
        if name in cache: return cache[name]
        p = P[name]; q = poza.get(name, {})
        M = _mac(p['anchor'], (q.get('dx', 0), q.get('dy', 0)), q.get('rot', 0))
        if p.get('parent'): M = T(p['parent']) @ M
        cache[name] = M; return M
    out = np.zeros((H, W, 4), np.uint8)
    ys, xs = np.mgrid[0:H, 0:W]
    for p in sorted(cfg['parts'], key=lambda p: p.get('z', 0)):
        src = np.asarray(cz[p['name']])
        if src[..., 3].max() == 0: continue
        Mi = np.linalg.inv(T(p['name']))
        sx = np.floor(Mi[0, 0] * (xs + .5) + Mi[0, 1] * (ys + .5) + Mi[0, 2]).astype(int)
        sy = np.floor(Mi[1, 0] * (xs + .5) + Mi[1, 1] * (ys + .5) + Mi[1, 2]).astype(int)
        ok = (sx >= 0) & (sx < W) & (sy >= 0) & (sy < H)
        pix = np.zeros_like(out); pix[ok] = src[sy[ok], sx[ok]]
        m = pix[..., 3] > 0; out[m] = pix[m]
    return Image.fromarray(out, 'RGBA')

def animacje(n):
    cz = czesci(n); res = {}
    for a, d in R[n]['anims'].items():
        res[a] = [klatka(n, f, cz) for f in d['frames']]
    return res

if __name__ == '__main__':
    for n in sys.argv[1:]:
        an = animacje(n); W, H = R[n]['canvas']
        rows = [];
        for a, fr in an.items():
            row = Image.new('RGBA', (W * 6, H), (60, 40, 36, 255))
            for i, f in enumerate(fr): row.paste(f, (W * i, 0), f)
            rows.append(row)
        sheet = Image.new('RGBA', (W * 6, H * len(rows)), (60, 40, 36, 255))
        for i, r in enumerate(rows): sheet.paste(r, (0, H * i))
        sheet.resize((sheet.size[0] * 2, sheet.size[1] * 2), Image.NEAREST).save(f'{n}_animacje.png')
