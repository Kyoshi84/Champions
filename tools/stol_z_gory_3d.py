#!/usr/bin/env python3
"""Rekwizyty stołu do kościanego pokera - widok prosto z góry.
Modele 3D budowane z kodu w Blenderze (moduł bpy), kamera ortogonalna patrząca pionowo w dół i jedno światło z lewej u góry
(tak jak cieniowanie kości), potem zamiana na pixel art w siatce kości: 1 piksel rysunku = 3 piksele ekranu.
Wynik: assets/ui/kosci/{kufel,kufel_2,swieca,sakiewka,korony}.png (z cieniem) oraz kubek*.png + kubek_cien*.png (cień osobno, bo kubek się unosi).
Użycie: pip install bpy pillow numpy; python3 tools/stol_z_gory_3d.py [nazwa...]"""
import math, os, random, sys, tempfile
import bpy
import numpy as np
from PIL import Image, ImageFilter

UI = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "ui", "kosci", "")
NA_JEDN = 20          # pikseli rysunku na jednostkę modelu
NAD = 8               # nadpróbkowanie renderu
SKALA = 3             # piksel rysunku na ekranie
TMP = tempfile.mkdtemp()


# ------------------------------------------------------------------ scena
def scena():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    s = bpy.context.scene
    s.render.engine = "CYCLES"
    s.cycles.samples = 48
    s.cycles.use_denoising = False
    s.render.film_transparent = True
    s.view_settings.view_transform = "Standard"
    s.render.image_settings.file_format = "PNG"
    s.render.image_settings.color_mode = "RGBA"
    w = bpy.data.worlds.new("w"); s.world = w
    w.use_nodes = True
    t = w.node_tree
    b = next((n for n in t.nodes if n.type == "BACKGROUND"), None)
    if b is None:
        b = t.nodes.new("ShaderNodeBackground")
        o = t.nodes.new("ShaderNodeOutputWorld")
        t.links.new(b.outputs[0], o.inputs[0])
    b.inputs[0].default_value = (1.0, 0.86, 0.72, 1); b.inputs[1].default_value = 0.55
    l = bpy.data.lights.new("slonce", "SUN"); l.energy = 3.6; l.angle = 0.12; l.color = (1.0, 0.9, 0.74)
    o = bpy.data.objects.new("slonce", l); s.collection.objects.link(o)
    o.rotation_euler = (math.radians(-32), math.radians(-32), 0)          # z lewej u góry ekranu
    c = bpy.data.cameras.new("k"); c.type = "ORTHO"
    k = bpy.data.objects.new("k", c); s.collection.objects.link(k); s.camera = k
    k.location = (0, 0, 20)
    random.seed(5)


MAT = {}
def mat(kolor, chrop=0.7, metal=0.0, swiec=0.0):
    m = bpy.data.materials.new("m"); m.use_nodes = True
    p = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
    p.inputs["Base Color"].default_value = tuple((v / 255) ** 2.2 for v in kolor) + (1,)
    p.inputs["Roughness"].default_value = chrop
    p.inputs["Metallic"].default_value = metal
    return m


def odcien(k, r):
    f = 1 + random.uniform(-r, r)
    return tuple(max(0, min(255, v * f)) for v in k)


def siatka(verts, faces, m, gladko=True):
    me = bpy.data.meshes.new("s"); me.from_pydata(verts, [], faces); me.update()
    if gladko:
        for p in me.polygons: p.use_smooth = True
    me.materials.append(m)
    o = bpy.data.objects.new("o", me); bpy.context.scene.collection.objects.link(o)
    return o


def obrot(profil, m, n=96, fala=None, gladko=True):
    """Bryła obrotowa: profil = [(r, z)...]; fala(kat, i) -> (mnożnik r, dodatek z)."""
    v, f = [], []
    for i, (r, z) in enumerate(profil):
        for j in range(n):
            a = 2 * math.pi * j / n
            mr, dz = fala(a, i) if fala else (1, 0)
            v.append((r * mr * math.cos(a), r * mr * math.sin(a), z + dz))
    for i in range(len(profil) - 1):
        for j in range(n):
            f.append((i * n + j, i * n + (j + 1) % n, (i + 1) * n + (j + 1) % n, (i + 1) * n + j))
    return siatka(v, f, m, gladko)


def kolo(r, z, m, n=64):
    return siatka([(r * math.cos(2 * math.pi * i / n), r * math.sin(2 * math.pi * i / n), z) for i in range(n)], [tuple(range(n))], m)


def klepka(a0, a1, r_dol, r_gora, h, grub, m):
    """Jedna klepka beczułki (wycinek pierścienia, zwężany)."""
    v, n = [], 4
    for z, r in ((0, r_dol), (h, r_gora)):
        for rr in (r - grub, r):
            for i in range(n + 1):
                a = a0 + (a1 - a0) * i / n
                v.append((rr * math.cos(a), rr * math.sin(a), z))
    q = n + 1
    f = []
    for i in range(n):
        f += [(i, i + 1, q + i + 1, q + i), (2 * q + i, 3 * q + i, 3 * q + i + 1, 2 * q + i + 1),
              (q + i, q + i + 1, 3 * q + i + 1, 3 * q + i), (i + 1, i, 2 * q + i, 2 * q + i + 1)]
    f += [(0, q, 3 * q, 2 * q), (q - 1, 3 * q - 1, 4 * q - 1, 2 * q - 1)]
    return siatka(v, f, m, False)


def kula(p, r, m, splaszcz=1.0):
    bpy.ops.mesh.primitive_uv_sphere_add(segments=24, ring_count=12, radius=r, location=p)
    o = bpy.context.object; o.scale = (1, 1, splaszcz)
    for q in o.data.polygons: q.use_smooth = True
    o.data.materials.append(m)
    return o


def pudlo(p, wym, m, obr=0.0, faza=0.0):
    bpy.ops.mesh.primitive_cube_add(size=1, location=p, rotation=(0, 0, obr))
    o = bpy.context.object; o.scale = wym; o.data.materials.append(m)
    bpy.ops.object.transform_apply(location=False, rotation=False, scale=True)
    if faza:
        b = o.modifiers.new("b", "BEVEL"); b.width = faza; b.segments = 4
    return o


def rura(punkty, r, m):
    c = bpy.data.curves.new("c", "CURVE"); c.dimensions = "3D"; c.bevel_depth = r; c.bevel_resolution = 4; c.use_fill_caps = True
    s = c.splines.new("POLY"); s.points.add(len(punkty) - 1)
    for i, p in enumerate(punkty): s.points[i].co = tuple(p) + (1,)
    o = bpy.data.objects.new("r", c); o.data.materials.append(m); bpy.context.scene.collection.objects.link(o)
    return o


DREWNO = (140, 88, 46)
ZELAZO = (112, 116, 124)
MOSIADZ = (198, 142, 52)


# ------------------------------------------------------------------ modele
def kufel(piana=True, obr=0.0):
    n, h = 14, 1.35
    for i in range(n):
        a = 2 * math.pi * i / n
        klepka(a + 0.022, a + 2 * math.pi / n - 0.022, 1.2, 1.02, h * random.uniform(0.98, 1.0), 0.2, mat(odcien(DREWNO, 0.24)))
    zel = mat(ZELAZO, 0.4, 0.5)
    obrot([(1.17, 0.12), (1.26, 0.12), (1.25, 0.34), (1.14, 0.34)], zel)
    obrot([(1.06, 0.84), (1.15, 0.84), (1.13, 1.04), (1.04, 1.04)], zel)
    # ucho: gruba listwa odchodząca od ściany, z żelaznym okuciem
    c, s = math.cos(obr), math.sin(obr)
    d = mat(odcien((122, 74, 38), 0.05))
    for x, z, w in ((1.5, 0.95, (0.86, 0.34, 0.2)), (1.5, 0.3, (0.74, 0.34, 0.2)), (1.88, 0.62, (0.26, 0.42, 0.86))):
        pudlo((x * c, x * s, z), w, d, obr, 0.07)
    pudlo((1.88 * c, 1.88 * s, 1.06), (0.12, 0.44, 0.05), zel, obr, 0.02)
    pudlo((1.24 * c, 1.24 * s, 1.06), (0.14, 0.38, 0.05), zel, obr, 0.02)
    if piana:
        kolo(0.86, 1.12, mat((214, 186, 130)))
        for i in range(70):
            r = 0.72 * math.sqrt(random.random()); a = random.random() * 2 * math.pi
            kula((r * math.cos(a), r * math.sin(a), 1.12 + 0.16 * (1 - r)), random.uniform(0.12, 0.26), mat(odcien((250, 236, 204), 0.05)), 0.75)
        for a in (0.7, 2.6, 4.4):                                      # piana przelana przez brzeg
            kula((0.95 * math.cos(a), 0.95 * math.sin(a), 1.32), 0.2, mat((246, 230, 196)), 0.6)
    else:
        kolo(0.9, 0.86, mat((158, 84, 20), 0.12))                      # niedopite piwo z resztką piany
        for i in range(34):
            a = random.uniform(-2.2, 1.1); r = random.uniform(0.62, 0.8)
            kula((r * math.cos(a), r * math.sin(a), 0.87), random.uniform(0.04, 0.12), mat((236, 214, 168)), 0.5)


def moneta(x, y, z, obr=0.0, prz=(0, 0), r=0.36):
    m = mat(odcien((236, 172, 52), 0.07), 0.38, 0.35)
    c = mat((168, 104, 24), 0.5, 0.3)
    rodz = bpy.data.objects.new("e", None); bpy.context.scene.collection.objects.link(rodz)
    cz = [obrot([(0.001, 0.055), (r * 0.74, 0.055), (r * 0.78, 0.08), (r * 0.96, 0.08), (r, 0.055), (r, 0.0), (0.001, 0.0)], m, 48)]
    # korona wybita na awersie
    for dx, hh in ((-0.12, 0.17), (0, 0.23), (0.12, 0.17)):
        cz.append(pudlo((dx * r / 0.36, (-0.07 + hh / 2) * r / 0.36, 0.06), (0.07 * r / 0.36, hh * r / 0.36, 0.05), c))
    cz.append(pudlo((0, -0.1 * r / 0.36, 0.06), (0.32 * r / 0.36, 0.09 * r / 0.36, 0.05), c))
    for o in cz: o.parent = rodz
    rodz.location = (x, y, z); rodz.rotation_euler = (prz[0], prz[1], obr)


def korony():
    for x, y, n in ((-0.5, 0.5, 6), (0.24, 0.7, 3), (0.12, -0.02, 8), (0.86, 0.22, 4), (-0.6, -0.26, 3), (0.7, -0.52, 5)):
        dx, dy = random.uniform(-0.03, 0.03), random.uniform(-0.03, 0.03)             # stosy lekko krzywe
        for i in range(n):
            moneta(x + dx * i + random.uniform(-0.03, 0.03), y + dy * i + random.uniform(-0.03, 0.03), i * 0.085, random.uniform(-0.5, 0.5))
    for x, y, o in ((-1.2, 0.2, 0.4), (0.06, -0.86, -0.7), (1.46, -0.34, 1.2), (-1.02, -0.86, 2.4), (-0.96, 0.98, 0.9), (1.24, 0.92, -0.3)):
        moneta(x, y, 0, o)
    moneta(-0.3, -0.72, 0.08, 0.9, (0.1, 0.18))


def sakiewka():
    n = 15
    prof = [(0.9, 0.0), (1.2, 0.1), (1.36, 0.34), (1.34, 0.6), (1.14, 0.86), (0.86, 1.02), (0.7, 1.1), (0.74, 1.2), (0.94, 1.3), (1.0, 1.32), (0.9, 1.31),
            (0.66, 1.16), (0.6, 0.95), (0.58, 0.7)]
    sila = [0, .01, .015, .03, .06, .09, .1, .1, .12, .13, .12, .1, .08, .05]
    faz = [random.uniform(-0.25, 0.25) for _ in range(n)]
    def fala(a, i):
        f = math.cos(n * a + 0.7 * math.sin(3 * a)) * 0.75 + 0.35 * math.sin(5 * a + 1)
        return 1 + sila[i] * f, sila[i] * 0.5 * math.sin(4 * a)
    obrot(prof, mat((134, 78, 42), 0.75), 180, fala)
    kolo(0.66, 0.8, mat((60, 34, 18)))
    for x, y, z, o, p in ((-0.2, 0.16, 0.92, 0.3, (0.1, 0.1)), (0.24, 0.2, 0.9, 1.4, (-0.15, 0.1)), (0.02, -0.24, 0.98, -0.5, (0.12, -0.1)), (0.32, -0.16, 0.86, 2.0, (0, 0.3)),
                          (-0.32, -0.18, 0.86, 0.9, (0.1, -0.25))):
        moneta(x, y, z, o, p, 0.29)
    # rzemień: węzeł z boku i dwa końce leżące na blacie
    rz = mat((206, 158, 74), 0.6)
    kula((0.98, -0.62, 1.0), 0.12, rz)
    rura([(0.98, -0.62, 1.0), (1.16, -0.82, 0.72), (1.36, -0.94, 0.3), (1.52, -0.88, 0.06), (1.72, -0.98, 0.05), (1.84, -0.86, 0.05)], 0.05, rz)
    rura([(0.98, -0.62, 1.0), (1.0, -0.94, 0.74), (1.1, -1.14, 0.3), (1.24, -1.26, 0.06), (1.46, -1.24, 0.05)], 0.05, rz)


def swieca():
    mo = mat(MOSIADZ, 0.35, 0.45)
    obrot([(0.001, 0.05), (0.95, 0.05), (1.12, 0.12), (1.26, 0.28), (1.33, 0.28), (1.3, 0.18), (1.1, 0.0)], mo)
    obrot([(0.62, 0.05), (0.62, 0.3), (0.68, 0.33), (0.72, 0.28), (0.72, 0.05)], mo)
    rura([(-1.05 + 0.3 * math.cos(a), -1.1 + 0.3 * math.sin(a), 0.2) for a in [i * math.pi / 12 for i in range(25)]], 0.075, mo)      # ucho lichtarza
    wosk = mat((238, 222, 180), 0.5)
    def fala(a, i):
        return 1 + 0.04 * math.sin(3 * a + 0.6) + 0.025 * math.sin(7 * a), 0
    obrot([(0.62, 0.05), (0.6, 0.9), (0.58, 1.2), (0.53, 1.27), (0.46, 1.2), (0.34, 1.1), (0.001, 1.08)], wosk, 96, fala)
    kolo(0.4, 1.125, mat((246, 206, 116), 0.1))                        # stopiony wosk
    for a, r in ((0.5, 0.16), (1.0, 0.1), (3.5, 0.18), (4.0, 0.12), (5.3, 0.12)):                        # krótkie zacieki po ściance
        c, s = math.cos(a), math.sin(a)
        rura([(0.52 * c, 0.52 * s, 1.18), (0.6 * c, 0.6 * s, 0.9), (0.64 * c, 0.64 * s, 0.4)], r, wosk)
    def kaluza(a, i):                                                  # zastygły wosk na lichtarzu
        return 1 + 0.12 * math.sin(2 * a + 2.2) + 0.09 * math.sin(5 * a) + 0.05 * math.sin(9 * a), 0
    obrot([(0.6, 0.16), (0.78, 0.15), (0.88, 0.09), (0.92, 0.04)], wosk, 96, kaluza)
    rura([(0, 0, 1.08), (0.02, 0.01, 1.36)], 0.06, mat((34, 20, 14)))


KUBEK_H = 1.75
def kubek(przechyl=0.0, pelny=False):
    rodz = bpy.data.objects.new("e", None); bpy.context.scene.collection.objects.link(rodz)
    przed = set(bpy.context.scene.collection.objects)
    n = 12
    for i in range(n):
        a = 2 * math.pi * i / n
        klepka(a + 0.02, a + 2 * math.pi / n - 0.02, 0.84, 1.0, KUBEK_H, 0.15, mat(odcien((132, 80, 40), 0.2)))
    mo = mat(MOSIADZ, 0.35, 0.4)
    obrot([(0.8, KUBEK_H - 0.02), (1.05, KUBEK_H - 0.02), (1.07, KUBEK_H - 0.2), (0.98, KUBEK_H - 0.2)], mo)
    obrot([(0.8, KUBEK_H - 0.02), (0.84, KUBEK_H + 0.03), (1.0, KUBEK_H + 0.03), (1.05, KUBEK_H - 0.02)], mo)
    obrot([(0.84, 0.16), (0.92, 0.16), (0.94, 0.36), (0.86, 0.36)], mo)
    kolo(0.84, 0.02, mat((110, 66, 34))); kolo(0.76, 0.14, mat((58, 32, 18)))
    if pelny:
        kosc, ocz = mat((232, 214, 168), 0.6), mat((44, 18, 14))
        for x, y, z, o, k in ((-0.3, 0.26, 0.75, 0.4, 5), (0.28, 0.3, 0.7, 1.1, 1), (-0.02, -0.3, 0.8, 0.15, 3), (0.42, -0.24, 0.5, 0.7, 2), (-0.44, -0.2, 0.5, 0.9, 6)):
            pudlo((x, y, z), (0.44, 0.44, 0.44), kosc, o, 0.06)
            for u, w in {1: [(0, 0)], 2: [(-1, 1), (1, -1)], 3: [(-1, 1), (0, 0), (1, -1)], 5: [(-1, 1), (1, 1), (0, 0), (-1, -1), (1, -1)], 6: [(-1, 1), (-1, 0), (-1, -1), (1, 1), (1, 0), (1, -1)]}[k]:
                u *= 0.12; w *= 0.12
                kula((x + u * math.cos(o) - w * math.sin(o), y + u * math.sin(o) + w * math.cos(o), z + 0.22), 0.05, ocz, 0.4)
    for o in set(bpy.context.scene.collection.objects) - przed:
        if o.parent is None: o.parent = rodz
    # przechył w lewo wokół lewej krawędzi dna; kubek trzyma ręka, więc przy dużym kącie unosi się lekko nad blat
    f = math.radians(przechyl)
    r = 0.84
    rodz.rotation_euler = (0, -f, 0)
    rodz.location = (-r + r * math.cos(f), 0, r * math.sin(f) * 1.0 + (0.35 if przechyl > 60 else 0.0))


# ------------------------------------------------------------------ render -> pixel art
def render(kadr, plik):
    x0, y0, x1, y1 = kadr
    s = bpy.context.scene; k = s.camera
    w, h = round((x1 - x0) * NA_JEDN), round((y1 - y0) * NA_JEDN)
    k.location = ((x0 + x1) / 2, (y0 + y1) / 2, 20); k.data.ortho_scale = max(x1 - x0, y1 - y0)
    s.render.resolution_x, s.render.resolution_y = w * NAD, h * NAD
    s.render.filepath = plik
    bpy.ops.render.render(write_still=True)
    a = np.asarray(Image.open(plik).convert("RGBA")).astype(float) / 255
    a[..., :3] *= a[..., 3:]
    a = a.reshape(h, NAD, w, NAD, 4).mean((1, 3))
    a[..., :3] /= np.maximum(a[..., 3:], 1e-6)
    return a


def rysuj(kadr, kolory=22, nasyc=1.12):
    """-> (rysunek RGBA, cień RGBA) w siatce docelowej."""
    o = render(kadr, TMP + "/o.png")
    bpy.ops.mesh.primitive_plane_add(size=40, location=(0, 0, -0.001))
    pl = bpy.context.object; pl.is_shadow_catcher = True
    c = render(kadr, TMP + "/c.png")
    bpy.data.objects.remove(pl)
    maska = o[..., 3] > 0.5
    rgb = np.clip(o[..., :3], 0, 1)
    rgb = np.clip((rgb - rgb.mean(-1, keepdims=True)) * nasyc + rgb.mean(-1, keepdims=True), 0, 1)
    im = Image.fromarray((rgb * 255).astype("uint8")).filter(ImageFilter.UnsharpMask(1.0, 70, 0))
    rgb = np.asarray(im).copy()
    probki = Image.fromarray(rgb[maska][None])                          # paleta tylko z pikseli przedmiotu
    pal = probki.quantize(kolory, Image.Quantize.MEDIANCUT, dither=Image.Dither.NONE)
    rgb = np.asarray(Image.fromarray(rgb).quantize(palette=pal, dither=Image.Dither.NONE).convert("RGB")).copy()
    # obrys sylwetki: zewnętrzny piksel, ciemniejszy od strony cienia
    m = np.pad(maska, 1)
    sas = (m[:-2, 1:-1] | m[2:, 1:-1] | m[1:-1, :-2] | m[1:-1, 2:]) & ~maska
    out = np.zeros(maska.shape + (4,), "uint8")
    out[maska, :3] = rgb[maska]; out[maska, 3] = 255
    out[sas] = (20, 11, 8, 255)
    cien = np.zeros_like(out)
    al = c[..., 3] * ~maska
    cien[..., 3] = np.where(al > 0.42, 125, np.where(al > 0.16, 62, 0))
    cien[..., :3] = (8, 4, 3)
    return Image.fromarray(out), Image.fromarray(cien)


def zapisz(im, nazwa):
    im.resize((im.width * SKALA, im.height * SKALA), Image.NEAREST).save(UI + nazwa + ".png")
    print(nazwa, im.width * SKALA, im.height * SKALA)


KADR_KUBKA = (-3.4, -2.4, 2.3, 1.8)        # wspólny dla wszystkich klatek; środek dna stojącego kubka = (0, 0)
PRZECHYL = [0, 30, 62, 97]
RZECZY = {
    "kufel": (lambda: kufel(True, math.radians(-28)), (-1.5, -2.3, 2.7, 1.5)),
    "kufel_2": (lambda: kufel(False, math.radians(205)), (-2.3, -2.3, 2.3, 1.5)),
    "swieca": (swieca, (-1.6, -2.0, 2.0, 1.6)),
    "sakiewka": (sakiewka, (-1.6, -2.1, 2.2, 1.6)),
    "korony": (korony, (-1.7, -1.6, 2.2, 1.5)),
}

if __name__ == "__main__":
    chce = sys.argv[1:]
    for n, (f, kadr) in RZECZY.items():
        if chce and n not in chce: continue
        scena(); f()
        r, c = rysuj(kadr)
        c.alpha_composite(r); zapisz(c, n)
    if not chce or "kubek" in chce:
        for i, p in enumerate(PRZECHYL + ["pelny"]):
            scena(); kubek(0 if p == "pelny" else p, p == "pelny")
            r, c = rysuj(KADR_KUBKA)
            n = "_pelny" if p == "pelny" else "_%d" % i
            zapisz(r, "kubek" + n)
            if p != "pelny": zapisz(c, "kubek_cien" + n)
