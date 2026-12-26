#!/usr/bin/env python3
"""Generator efektów dźwiękowych Carroburg Champions (synteza wielowarstwowa, offline).

Każdy dźwięk to kilka warstw: szum filtrowany ruchomym filtrem (świst, ogień, szelest), rezonanse modalne
(stal, drewno, szkło, monety), struna Karplus-Strong (cięciwa), formanty (warczenie, chór), impulsy (trzask,
pioruny) i pogłos Schroedera (przestrzeń). Warianty różnią się losowymi parametrami, nie tylko wysokością.

Użycie:  python3 tools/dzwieki.py [katalog_wyjściowy]     (domyślnie assets/audio/sfx)
Wynik:   <nazwa>_<n>.ogg (Vorbis, 44,1 kHz, mono) + lista w data/audio.json (ręcznie, sekcja "dzwieki").
Wymaga:  numpy, scipy, ffmpeg z libvorbis.
"""
import os
import subprocess
import sys
import numpy as np
from scipy import signal

SR = 44100
rng = np.random.default_rng(1)


# ---------------------------------------------------------------- narzędzia
def t_(d):
    return np.arange(int(d * SR)) / SR


def szum(d):
    return rng.standard_normal(int(d * SR))


def rozowy(d):
    w = szum(d)
    b, a = [0.049922035, -0.095993537, 0.050612699, -0.004408786], [1, -2.494956002, 2.017265875, -0.522189400]
    return signal.lfilter(b, a, w) * 3.0


def bp(x, lo, hi, rzad=4):
    lo = max(20.0, lo)
    hi = min(SR / 2 - 100, hi)
    sos = signal.butter(rzad, [lo, hi], btype="band", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def lp(x, f, rzad=4):
    sos = signal.butter(rzad, min(f, SR / 2 - 100), btype="low", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def hp(x, f, rzad=4):
    sos = signal.butter(rzad, max(f, 20), btype="high", fs=SR, output="sos")
    return signal.sosfilt(sos, x)


def svf(x, fc, q=0.7, tryb="bp"):
    """Filtr stanu (Chamberlin) z częstotliwością zmienną w czasie: fc - tablica albo liczba."""
    fc = np.broadcast_to(np.asarray(fc, dtype=float), x.shape)
    f = 2 * np.sin(np.pi * np.clip(fc, 20, SR / 6) / SR)
    dq = 1.0 / q
    lo = bd = 0.0
    out = np.empty_like(x)
    for i in range(len(x)):
        hi_ = x[i] - lo - dq * bd
        bd += f[i] * hi_
        lo += f[i] * bd
        out[i] = bd if tryb == "bp" else (lo if tryb == "lp" else hi_)
    return out


def env_exp(d, tau, atak=0.002):
    t = t_(d)
    e = np.exp(-t / tau)
    if atak > 0:
        e *= np.clip(t / atak, 0, 1)
    return e


def env_dzwon(d, szczyt, szer):
    """Obwiednia w kształcie dzwonu (świst przelatującej broni)."""
    t = t_(d)
    return np.exp(-((t - szczyt) / szer) ** 2)


def modal(d, czest, zaniki, glosnosci, rozstroj=0.0):
    t = t_(d)
    y = np.zeros_like(t)
    for f, z, g in zip(czest, zaniki, glosnosci):
        f = f * (1 + rng.uniform(-rozstroj, rozstroj))
        y += g * np.sin(2 * np.pi * f * t + rng.uniform(0, 6.28)) * np.exp(-t / z)
    return y


def karplus(f, d, tlumienie=0.996, jasnosc=0.5):
    n = int(d * SR)
    p = max(2, int(SR / f))
    buf = rng.uniform(-1, 1, p)
    buf = lp(buf, 1500 + 6000 * jasnosc, 2) if p > 30 else buf
    out = np.empty(n)
    idx = 0
    for i in range(n):
        v = buf[idx]
        nxt = buf[(idx + 1) % p]
        buf[idx] = tlumienie * 0.5 * (v + nxt)
        out[i] = v
        idx = (idx + 1) % p
    return out


def impulsy(d, gestosc, zanik, jasnosc=3000.0, start=0.0):
    """Trzaski: losowe krótkie impulsy (ogień, iskry, gruz)."""
    n = int(d * SR)
    y = np.zeros(n)
    t = start
    while t < d:
        t += rng.exponential(1.0 / gestosc)
        i = int(t * SR)
        if i >= n:
            break
        dl = int(rng.uniform(0.0008, 0.004) * SR)
        g = rng.uniform(0.3, 1.0) * np.exp(-t / zanik)
        y[i:i + dl] += g * rng.standard_normal(min(dl, n - i)) * np.hanning(min(dl, n - i) * 2)[:min(dl, n - i)][::-1]
    return hp(y, jasnosc * 0.4, 2)


def formanty(x, f1, f2, f3, q=8.0):
    return svf(x, f1, q / 3) * 1.0 + svf(x, f2, q / 2) * 0.6 + svf(x, f3, q) * 0.3


def puls(f, d, szer=0.3):
    t = t_(d)
    faza = np.cumsum(np.broadcast_to(np.asarray(f, dtype=float), t.shape)) / SR
    return np.where((faza % 1.0) < szer, 1.0, -1.0) - (2 * szer - 1)


def pila(f, d):
    t = t_(d)
    faza = np.cumsum(np.broadcast_to(np.asarray(f, dtype=float), t.shape)) / SR
    return 2 * (faza % 1.0) - 1


def poglos(x, mokro=0.25, rozmiar=1.0, tlumienie=0.5):
    """Pogłos Schroedera: 4 grzebienie równolegle + 2 filtry wszechprzepustowe."""
    ogon = int(SR * 1.2 * rozmiar)
    x = np.concatenate([wycisz(x, 0.06), np.zeros(ogon)])
    y = np.zeros_like(x)
    for d_ms, g in [(29.7, 0.805), (37.1, 0.827), (41.1, 0.783), (43.7, 0.764)]:
        d = int(d_ms * rozmiar * SR / 1000)
        a = np.zeros(d + 1)
        a[0] = 1
        a[d] = -g * (1 - tlumienie * 0.3)
        y += signal.lfilter([1], a, x)
    for d_ms, g in [(5.0, 0.7), (1.7, 0.7)]:
        d = int(d_ms * SR / 1000)
        b = np.zeros(d + 1)
        a = np.zeros(d + 1)
        b[0], b[d] = -g, 1
        a[0], a[d] = 1, -g
        y = signal.lfilter(b, a, y)
    y = lp(y, 5200 - 2500 * tlumienie, 2)
    return x * (1 - mokro) + y * mokro * 0.25


def wycisz(x, s=0.03):
    """Krótkie wyciszenie końca warstwy - bez trzasku, gdy obwiednia nie zdążyła opaść do zera."""
    n = min(len(x), int(s * SR))
    if n > 1:
        x = x.copy()
        x[-n:] *= np.linspace(1, 0, n) ** 2
    return x


def miks(*warstwy):
    n = max(len(w) for w in warstwy)
    y = np.zeros(n)
    for w in warstwy:
        y[:len(w)] += wycisz(w, 0.012)
    return y


def suma(warstwy):
    return miks(*list(warstwy))


def przesun(x, s):
    return np.concatenate([np.zeros(int(s * SR)), x])


def gotowe(x, szczyt_db=-1.0, wygas=0.02):
    x = hp(x, 30, 2)
    n = int(wygas * SR)
    if n > 0 and len(x) > n:
        x[-n:] *= np.linspace(1, 0, n)
    # obcięcie ciszy na końcu
    prog = np.max(np.abs(x)) * 0.0015
    ost = np.nonzero(np.abs(x) > prog)[0]
    if len(ost):
        x = x[: min(len(x), ost[-1] + int(0.03 * SR))]
    x = x / (np.max(np.abs(x)) + 1e-9) * (10 ** (szczyt_db / 20))
    return x


def nasyc(x, k=1.5):
    return np.tanh(x * k) / np.tanh(k)


# ---------------------------------------------------------------- broń i trafienia
def swist(d=0.3, f0=600, f1=2600, f2=900, szer=0.07, spiew=0.12):
    t = t_(d)
    szczyt = d * rng.uniform(0.42, 0.55)
    fc = np.where(t < szczyt, f0 + (f1 - f0) * (t / szczyt) ** 1.5, f1 + (f2 - f1) * ((t - szczyt) / (d - szczyt)))
    s = svf(rozowy(d), fc, 1.6) * env_dzwon(d, szczyt, szer)
    stal = np.sin(2 * np.pi * rng.uniform(3200, 4100) * t) * env_dzwon(d, szczyt + 0.01, szer * 0.7) * spiew
    return s + stal * 0.4


def miecz_swist():
    return gotowe(swist(rng.uniform(0.26, 0.32), rng.uniform(500, 700), rng.uniform(2300, 3000), rng.uniform(700, 1000), rng.uniform(0.05, 0.07)))


def miecz_ciezki_swist():
    d = rng.uniform(0.36, 0.44)
    s = swist(d, rng.uniform(250, 350), rng.uniform(1200, 1600), rng.uniform(400, 600), rng.uniform(0.08, 0.1), 0.05)
    dudnienie = lp(szum(d), 220) * env_dzwon(d, d * 0.5, 0.09) * 2.2
    return gotowe(s + dudnienie)


def zamach_krotki():
    return gotowe(swist(0.17, 400, 1300, 700, 0.035, 0.0))


def trafienie_cialo():
    d = 0.32
    t = t_(d)
    f = rng.uniform(85, 110) * np.exp(-t / 0.06) + 45
    gluch = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(d, 0.08)
    mies = lp(szum(d), 1400) * env_exp(d, 0.045) * 0.9
    ciecie = bp(szum(d), 2200, 5200) * env_exp(d, 0.018) * 0.5
    mokre = bp(szum(d), 500, 1500) * env_exp(d, 0.09, 0.01) * 0.25 * (1 + 0.6 * np.sin(2 * np.pi * 35 * t))
    return gotowe(nasyc(gluch + mies + ciecie + mokre, 1.8))


def metal(d, f, jasny=1.0):
    proporcje = [1.0, 2.32, 3.88, 5.41, 6.93, 8.6, 11.2]
    zaniki = [0.42, 0.3, 0.22, 0.15, 0.11, 0.07, 0.05]
    gl = [1.0, 0.75, 0.6, 0.45, 0.35, 0.25, 0.18]
    return modal(d, [f * p for p in proporcje], [z * jasny for z in zaniki], gl, 0.01)


def trafienie_pancerz():
    d = 0.6
    f = rng.uniform(480, 720)
    dzwiek = metal(d, f) * 0.55
    trzask = hp(szum(d), 2500) * env_exp(d, 0.008) * 1.2
    gluch = lp(szum(d), 300) * env_exp(d, 0.03) * 0.8
    return gotowe(poglos(nasyc(dzwiek + trzask + gluch, 1.3), 0.18, 0.6))


def trafienie_ciezkie():
    d = 0.6
    t = t_(d)
    f = 70 * np.exp(-t / 0.08) + 38
    bum = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(d, 0.14) * 1.2
    chrup = impulsy(d, 260, 0.08, 1800) * 2.0
    mies = lp(szum(d), 900) * env_exp(d, 0.07) * 0.8
    stal = metal(d, rng.uniform(300, 420), 0.6) * 0.18
    return gotowe(poglos(nasyc(bum + chrup + mies + stal, 2.0), 0.15, 0.7))


def blok_tarcza():
    d = 0.7
    drewno = modal(d, [rng.uniform(170, 200), 410, 690, 1040], [0.09, 0.06, 0.04, 0.03], [1, 0.6, 0.4, 0.25], 0.03)
    okucie = metal(d, rng.uniform(820, 980), 0.9) * 0.35
    gluch = lp(szum(d), 500) * env_exp(d, 0.03) * 1.0
    return gotowe(poglos(nasyc(drewno + okucie + gluch, 1.5), 0.22, 0.7))


def cios_tepy():
    d = 0.25
    t = t_(d)
    f = rng.uniform(65, 85) * np.exp(-t / 0.05) + 40
    gluch = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(d, 0.07) * 1.2
    klaps = bp(szum(d), 700, 2300) * env_exp(d, 0.02) * 0.9
    skora = bp(szum(d), 300, 900) * env_exp(d, 0.05, 0.005) * 0.3
    return gotowe(nasyc(gluch + klaps + skora, 1.6))


def luk_strzal():
    d = 0.5
    t = t_(d)
    skrzyp = bp(szum(0.08), 600, 1400) * (0.5 + 0.5 * np.sin(2 * np.pi * 70 * t_(0.08))) * np.linspace(0.2, 1, int(0.08 * SR)) * 0.2
    cieciwa = karplus(rng.uniform(105, 135), d, 0.985, 0.35) * env_exp(d, 0.11)
    swist_ = svf(szum(0.06), np.linspace(1200, 4200, int(0.06 * SR)), 2.0) * np.hanning(int(0.06 * SR)) * 0.8
    trzask = hp(szum(0.006), 1500) * 0.7
    return gotowe(miks(skrzyp, przesun(miks(cieciwa * 0.9, trzask), 0.07), przesun(swist_, 0.075)))


def strzala_trafienie():
    d = 0.35
    t = t_(d)
    tep = np.sin(2 * np.pi * rng.uniform(140, 170) * t) * env_exp(d, 0.03) * 0.9
    trzask = hp(szum(d), 3000) * env_exp(d, 0.004) * 1.0
    drganie = modal(d, [rng.uniform(280, 330), rng.uniform(620, 700)], [0.12, 0.08], [1, 0.5], 0.02) * (0.6 + 0.4 * np.sin(2 * np.pi * 24 * t)) * 0.35
    return gotowe(nasyc(tep + trzask + drganie, 1.5))


def rzut():
    return gotowe(swist(0.22, 300, 1100, 500, 0.05, 0.0) * 0.8)


def wybuch(d=0.9, jasny=1800, zanik=0.25):
    t = t_(d)
    trzon = lp(szum(d), jasny) * env_exp(d, zanik, 0.004)
    f = 55 * np.exp(-t / 0.1) + 32
    bas = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(d, 0.18) * 1.4
    gruz = impulsy(d, 90, 0.35, 2500, 0.05) * 1.2
    return poglos(nasyc(trzon + bas + gruz, 2.0), 0.25, 0.9)


def wybuch_maly():
    return gotowe(wybuch(0.75, rng.uniform(1500, 2200), 0.16))


def granat_trujacy():
    d = 1.1
    t = t_(d)
    pyk = lp(szum(d), 1600) * env_exp(d, 0.05, 0.002) * 1.2 + np.sin(2 * np.pi * 70 * t) * env_exp(d, 0.08) * 0.8
    chlup = bp(szum(d), 500, 2200) * env_exp(d, 0.15, 0.01) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * rng.uniform(16, 22) * t))) * 0.7
    babelki = suma(przesun(modal(0.08, [rng.uniform(500, 1400)], [0.02], [1]), rng.uniform(0.08, 0.6)) for _ in range(9)) * 0.25
    syk = hp(szum(d), 4500) * np.clip((t - 0.06) / 0.08, 0, 1) * np.exp(-t / 0.45) * 0.55
    return gotowe(poglos(miks(pyk + chlup + syk, babelki), 0.18, 0.6))


def magia_pocisk():
    d = 0.5
    t = t_(d)
    f = 280 * (1 + 2.2 * (t / d) ** 1.4)
    mod = np.sin(2 * np.pi * np.cumsum(f * 1.5) / SR) * 2.0
    rdzen = np.sin(2 * np.pi * np.cumsum(f) / SR + mod) * np.clip(t / 0.25, 0, 1) * np.exp(-np.clip(t - 0.38, 0, 1) / 0.05)
    szum_ = svf(szum(d), np.linspace(800, 5000, len(t)), 3.0) * np.clip(t / 0.3, 0, 1) * 0.45
    chor = sum(np.sin(2 * np.pi * np.cumsum(f * r) / SR) for r in (1.005, 0.995, 2.01)) * 0.12 * np.clip(t / 0.3, 0, 1)
    return gotowe(poglos(rdzen * 0.6 + szum_ + chor, 0.25, 0.6, 0.3))


def magia_trafienie():
    d = 0.6
    t = t_(d)
    zap = hp(szum(d), 1800) * env_exp(d, 0.03) * 1.1
    f = 1300 * np.exp(-t / 0.08) + 260
    ping = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(d, 0.12) * 0.7
    gluch = np.sin(2 * np.pi * 80 * t) * env_exp(d, 0.08) * 0.7
    iskry = impulsy(d, 180, 0.12, 5000) * 0.7
    return gotowe(poglos(nasyc(zap + ping + gluch + iskry, 1.4), 0.3, 0.7, 0.3))


def kula_ognia():
    d = 0.55
    t = t_(d)
    plomien = svf(rozowy(d), 300 + 1500 * np.sin(np.pi * t / d), 0.9) * np.sin(np.pi * t / d) ** 0.7
    trzaski = impulsy(d, 70, 0.4, 2600) * 0.8
    return gotowe(poglos(nasyc(plomien * 1.3 + trzaski, 1.4), 0.15, 0.6))


def ogien_wybuch():
    d = 0.9
    w = wybuch(d, 2600, 0.22)
    trzaski = impulsy(d, 120, 0.5, 3000) * 1.4
    return gotowe(miks(w, trzaski))


def piorun():
    d = 1.3
    t = t_(d)
    trzask = szum(d) * env_exp(d, 0.004, 0.0003) * 1.6
    ziarna = impulsy(d, 420, 0.12, 4500) * 1.5
    brz = pila(rng.uniform(70, 110) * (1 + 0.3 * rng.standard_normal(1))[0] * np.ones(len(t)), d)
    brzecz = bp(brz, 200, 3000) * env_exp(d, 0.09) * 0.35 * (0.6 + 0.4 * np.sign(np.sin(2 * np.pi * 37 * t)))
    grzmot = lp(np.cumsum(szum(d)) * 0.02, 140) * np.clip(t / 0.05, 0, 1) * np.exp(-t / 0.35) * 1.6
    return gotowe(poglos(nasyc(trzask + ziarna + brzecz + grzmot, 1.6), 0.22, 1.0))


def akord(d, czest, atak=0.01, zanik=0.6, harm=(1, 0.25, 0.08), vibr=0.0):
    t = t_(d)
    y = np.zeros_like(t)
    for f in czest:
        for k, g in enumerate(harm, 1):
            ff = f * k * (1 + vibr * np.sin(2 * np.pi * 5.2 * t + rng.uniform(0, 6)))
            y += g * np.sin(2 * np.pi * np.cumsum(ff * np.ones_like(t)) / SR)
    return y * np.clip(t / atak, 0, 1) * np.exp(-t / zanik)


def leczenie():
    d = 1.3
    nuty = [523.25, 659.25, 783.99, 1046.5]
    y = suma(przesun(akord(d, [f], 0.01, 0.45, (1, 0.18, 0.05)) * (0.8 - 0.1 * i), 0.055 * i) for i, f in enumerate(nuty))
    powiew = hp(szum(d), 5000) * np.clip(t_(d) / 0.3, 0, 1) * np.exp(-t_(d) / 0.5) * 0.12
    return gotowe(poglos(miks(y, powiew), 0.45, 1.2, 0.2))


def blogoslawienstwo():
    d = 1.6
    y = akord(d, [293.66, 440.0, 587.33, 739.99], 0.25, 0.8, (1, 0.35, 0.15, 0.06), 0.003)
    return gotowe(poglos(y, 0.5, 1.4, 0.25))


def klatwa():
    d = 1.4
    t = t_(d)
    gruby = sum(pila(f * (1 + 0.004 * np.sin(2 * np.pi * 0.7 * t)), d) for f in (55.0, 58.27, 82.4))
    gruby = svf(gruby, 300 + 250 * np.sin(2 * np.pi * 1.3 * t), 2.0) * np.clip(t / 0.4, 0, 1) * np.exp(-np.clip(t - 0.8, 0, 9) / 0.25)
    wsteczny = hp(szum(d), 2000) * (t / d) ** 3 * 0.3
    return gotowe(poglos(gruby * 0.5 + wsteczny, 0.45, 1.3, 0.5))


def ogluszenie():
    d = 0.7
    t = t_(d)
    f = 120 * np.exp(-t / 0.05) + 65
    gluch = np.sin(2 * np.pi * np.cumsum(f) / SR) * env_exp(d, 0.09) * 1.2 + lp(szum(d), 600) * env_exp(d, 0.03) * 0.6
    dzwonienie = np.sin(2 * np.pi * rng.uniform(2100, 2500) * t) * np.clip(t / 0.06, 0, 1) * np.exp(-t / 0.35) * 0.12
    return gotowe(nasyc(gluch, 1.6) + dzwonienie)


# ---------------------------------------------------------------- stworzenia
def smierc_szczur():
    d = 0.5
    t = t_(d)
    f = rng.uniform(1300, 1600) * np.exp(-t / 0.25) + 450 + 90 * np.sin(2 * np.pi * 28 * t)
    pisk = np.sin(2 * np.pi * np.cumsum(f) / SR + 1.5 * np.sin(2 * np.pi * np.cumsum(f * 2.01) / SR)) * env_exp(d, 0.18, 0.01)
    chrypa = bp(szum(d), 1500, 4500) * env_exp(d, 0.12, 0.01) * 0.35
    upadek = przesun(lp(szum(0.15), 400) * env_exp(0.15, 0.04) * 0.7, 0.28)
    return gotowe(miks(pisk * 0.7 + chrypa, upadek))


def smierc_bestia():
    d = 0.8
    t = t_(d)
    f0 = rng.uniform(95, 120) * np.exp(-t / 0.5) + 55
    zrodlo = puls(f0, d, 0.25) + szum(d) * 0.35
    warkot = formanty(zrodlo, 350, 850, 2400, 10) * (0.5 + 0.5 * np.sin(2 * np.pi * 21 * t) ** 2) * env_exp(d, 0.3, 0.02)
    upadek = przesun(lp(szum(0.25), 300) * env_exp(0.25, 0.06), 0.45)
    return gotowe(poglos(miks(warkot * 0.8, upadek * 0.9), 0.15, 0.7))


def smierc_ciezka():
    d = 1.4
    t = t_(d)
    jek = formanty(puls(70 * np.exp(-t / 1.2) + 40, d, 0.3), 300, 700, 2200, 9) * env_exp(d, 0.45, 0.05) * 0.6
    bum = przesun(np.sin(2 * np.pi * np.cumsum(45 * np.exp(-t_(0.6) / 0.15) + 30) / SR) * env_exp(0.6, 0.2) * 1.4 + lp(szum(0.6), 500) * env_exp(0.6, 0.08), 0.45)
    brzek = suma(przesun(metal(0.35, rng.uniform(600, 1100), 0.4) * 0.25, 0.5 + rng.uniform(0, 0.35)) for _ in range(4))
    return gotowe(poglos(miks(jek, bum, brzek), 0.25, 1.1))


def smierc_bohater():
    d = 1.8
    t = t_(d)
    chor = sum(formanty(pila(f * (1 + 0.003 * np.sin(2 * np.pi * 4.8 * t + i)), d), 700, 1150, 2600, 6) for i, f in enumerate([110.0, 130.81, 164.81]))
    chor *= np.clip(t / 0.3, 0, 1) * np.exp(-t / 0.7) * 0.4
    bum = przesun(lp(szum(0.5), 300) * env_exp(0.5, 0.1), 0.25)
    return gotowe(poglos(miks(chor, bum), 0.5, 1.4, 0.4))


def bol():
    d = 0.35
    t = t_(d)
    gluch = np.sin(2 * np.pi * np.cumsum(90 * np.exp(-t / 0.05) + 55) / SR) * env_exp(d, 0.07)
    brzek = suma(przesun(modal(0.15, [rng.uniform(2500, 4200), rng.uniform(5000, 6500)], [0.03, 0.02], [1, 0.5]), rng.uniform(0.0, 0.07)) for _ in range(3)) * 0.25
    oddech = przesun(lp(szum(0.14), 1100) * np.hanning(int(0.14 * SR)) * 0.4, 0.03)
    return gotowe(miks(nasyc(gluch, 1.5), brzek, oddech))


def ultimate():
    d = 2.0
    t = t_(d)
    bum = np.sin(2 * np.pi * np.cumsum(50 * np.exp(-t / 0.2) + 35) / SR) * env_exp(d, 0.35) * 1.5 + lp(szum(d), 700) * env_exp(d, 0.2) * 0.9
    wznios = svf(szum(d), 400 + 4000 * np.clip(t / 0.6, 0, 1), 4.0) * np.clip(t / 0.5, 0, 1) * np.exp(-np.clip(t - 0.6, 0, 9) / 0.4) * 0.5
    chor = akord(d, [146.83, 220.0, 293.66, 369.99], 0.25, 0.9, (1, 0.4, 0.2), 0.004) * 0.35
    stal = metal(d, 260, 1.4) * 0.25
    return gotowe(poglos(nasyc(bum + wznios + chor + stal, 1.4), 0.4, 1.5))


# ---------------------------------------------------------------- ekonomia
def moneta(d=0.4):
    f = rng.uniform(2200, 3400)
    return modal(d, [f, f * 2.76, f * 4.1], [0.12, 0.06, 0.03], [1, 0.5, 0.25], 0.02)


def monety():
    d = 0.6
    y = suma(przesun(moneta() * rng.uniform(0.5, 1.0), rng.uniform(0, 0.12) + 0.04 * i) for i in range(rng.integers(3, 6)))
    return gotowe(poglos(y, 0.15, 0.5))


def awans():
    d = 1.6
    nuty = [(392.0, 0.0, 0.16), (523.25, 0.16, 0.16), (659.25, 0.32, 0.16), (783.99, 0.48, 1.0)]
    y = np.zeros(int(d * SR))
    for f, s, dl in nuty:
        tt = t_(dl + 0.3)
        zr = pila(f * (1 + 0.004 * np.sin(2 * np.pi * 5.5 * tt)), dl + 0.3)
        ob = np.clip(tt / 0.03, 0, 1) * np.exp(-np.clip(tt - dl, 0, 9) / 0.1)
        jasnosc = 900 + 2200 * ob
        trabka = svf(zr, jasnosc, 1.2, "lp") * ob
        y = miks(y, przesun(trabka, s))
    return gotowe(poglos(y, 0.35, 1.2, 0.3))


# ---------------------------------------------------------------- interfejs
def ui_klik():
    d = 0.12
    trzask = hp(szum(d), 3000) * env_exp(d, 0.003) * 0.9
    metal_ = modal(d, [rng.uniform(3200, 4200), rng.uniform(6200, 7600)], [0.025, 0.015], [1, 0.5], 0.03) * 0.5
    tyk = np.sin(2 * np.pi * rng.uniform(700, 900) * t_(d)) * env_exp(d, 0.012) * 0.6
    return gotowe(trzask + metal_ + tyk, -3.0)


def ui_najechanie():
    d = 0.06
    return gotowe(bp(szum(d), 2500, 6000) * env_exp(d, 0.008) * 0.6 + np.sin(2 * np.pi * 1800 * t_(d)) * env_exp(d, 0.01) * 0.2, -6.0)


def ui_wybor():
    d = 0.25
    return gotowe(modal(d, [rng.uniform(1700, 2100), rng.uniform(4300, 4900)], [0.07, 0.04], [1, 0.4], 0.02) + hp(szum(d), 4000) * env_exp(d, 0.003) * 0.5, -4.0)


def szelest(d, gestosc=180, lo=1500, hi=7000, ksztalt=None):
    n = int(d * SR)
    y = np.zeros(n)
    t = 0.0
    while t < d:
        t += rng.exponential(1.0 / gestosc)
        i = int(t * SR)
        dl = int(rng.uniform(0.004, 0.02) * SR)
        if i + dl >= n:
            break
        g = rng.uniform(0.2, 1.0) * (ksztalt(t / d) if ksztalt else 1.0)
        y[i:i + dl] += rng.standard_normal(dl) * np.hanning(dl) * g
    return bp(y, lo, hi)


def ui_tab():
    return gotowe(szelest(0.2, 220, 1800, 7500, lambda u: np.sin(np.pi * u)), -4.0)


def ui_pergamin():
    d = 0.75
    y = szelest(d, 260, 1200, 7000, lambda u: np.clip(u * 3, 0, 1) * (1 - u) ** 0.8)
    tep = przesun(lp(szum(0.08), 500) * env_exp(0.08, 0.02) * 0.4, d - 0.1)
    return gotowe(miks(y, tep), -3.0)


def ui_samouczek():
    return gotowe(miks(szelest(0.18, 200, 2000, 7000, lambda u: np.sin(np.pi * u)) * 0.7, przesun(ui_klik() * 0.5, 0.1)), -5.0)


def ui_drzwi():
    d = 1.4
    t = t_(0.75)
    skrzyp_f = 95 + 40 * np.sin(2 * np.pi * 1.3 * t) + 25 * rng.standard_normal(len(t)).cumsum() / 400
    skrzyp = svf(pila(skrzyp_f, 0.75) * (0.6 + 0.4 * (np.sin(2 * np.pi * 11 * t) > 0)), 900, 6.0) * np.sin(np.pi * t / 0.75) * 0.6
    bum = np.sin(2 * np.pi * np.cumsum(70 * np.exp(-t_(0.6) / 0.08) + 40) / SR) * env_exp(0.6, 0.15) * 1.2 + modal(0.6, [190, 430, 780], [0.12, 0.07, 0.05], [1, 0.6, 0.3]) * 0.5
    zatrzask = modal(0.2, [2400, 5200], [0.03, 0.02], [1, 0.5]) * 0.5
    return gotowe(poglos(miks(skrzyp, przesun(bum, 0.72), przesun(zatrzask, 0.8)), 0.3, 1.0, 0.5))


def ui_zbrojownia():
    k1 = modal(0.25, [1500, 3400, 5100], [0.05, 0.03, 0.02], [1, 0.6, 0.3]) + hp(szum(0.25), 3000) * env_exp(0.25, 0.004)
    k2 = modal(0.4, [1100, 2600, 4300], [0.09, 0.05, 0.03], [1, 0.6, 0.3]) * 0.9 + lp(szum(0.4), 600) * env_exp(0.4, 0.03) * 0.6
    lancuch = suma(przesun(moneta(0.2) * 0.25, 0.25 + rng.uniform(0, 0.25)) for _ in range(6))
    return gotowe(poglos(miks(k1, przesun(k2, 0.16), lancuch), 0.25, 0.6), -2.0)


def zaloz_metal():
    d = 0.6
    kolczuga = suma(przesun(moneta(0.12) * rng.uniform(0.15, 0.4), rng.uniform(0, 0.35)) for _ in range(22))
    stuk = metal(0.4, rng.uniform(420, 560), 0.5) * 0.3 + lp(szum(0.4), 700) * env_exp(0.4, 0.03) * 0.6
    return gotowe(miks(kolczuga, przesun(stuk, 0.05)), -2.0)


def zaloz_skora():
    d = 0.35
    t = t_(d)
    skrzyp = svf(pila(160 + 60 * np.sin(2 * np.pi * 7 * t), d), 1100, 5.0) * np.sin(np.pi * t / d) * 0.3
    klaps = bp(szum(d), 600, 2500) * env_exp(d, 0.03) * 0.8
    return gotowe(skrzyp + klaps, -3.0)


def zaloz_tkanina():
    return gotowe(szelest(0.32, 300, 800, 5000, lambda u: np.sin(np.pi * u)), -5.0)


def zaloz_szklo():
    f = rng.uniform(1700, 2100)
    return gotowe(poglos(modal(0.6, [f, f * 2.63, f * 4.9, f * 7.1], [0.25, 0.14, 0.08, 0.05], [1, 0.6, 0.4, 0.2], 0.01), 0.2, 0.6), -3.0)


def ui_odmowa():
    d = 0.22
    return gotowe(lp(szum(d), 450) * env_exp(d, 0.03) * 1.0 + np.sin(2 * np.pi * 95 * t_(d)) * env_exp(d, 0.06) * 0.8 + lp(hp(szum(d), 800) * env_exp(d, 0.004), 2500) * 0.6, -4.0)


# ---------------------------------------------------------------- karczma
def kufel_lap():
    d = 0.35
    stuk = modal(d, [rng.uniform(380, 460), 920, 1650], [0.06, 0.04, 0.03], [1, 0.5, 0.3]) + lp(szum(d), 900) * env_exp(d, 0.02) * 0.6
    chlup = przesun(bp(szum(0.2), 400, 1600) * env_exp(0.2, 0.06, 0.01) * (0.5 + 0.5 * np.sin(2 * np.pi * 18 * t_(0.2))) * 0.5, 0.03)
    return gotowe(miks(stuk, chlup))


def kufel_rozbity():
    d = 0.8
    trzask = hp(szum(d), 2500) * env_exp(d, 0.03) * 1.2
    odlamki = suma(przesun(modal(0.2, [rng.uniform(2500, 6000)], [rng.uniform(0.02, 0.06)], [1]) * rng.uniform(0.2, 0.6), rng.uniform(0.0, 0.4)) for _ in range(14))
    plusk = bp(szum(d), 400, 2000) * env_exp(d, 0.18, 0.02) * 0.5
    return gotowe(poglos(miks(trzask + plusk, odlamki), 0.15, 0.6))


def stuk_kosci(sila=1.0):
    """Jedna kość uderza o drewniany blat: krótki, suchy klik kości i głuche drewno."""
    d = 0.12
    kosc = modal(d, [rng.uniform(1900, 2600), rng.uniform(3300, 4300), rng.uniform(5200, 6400)], [0.008, 0.006, 0.004], [1, 0.6, 0.3])
    blat = modal(d, [rng.uniform(210, 280), rng.uniform(430, 560)], [0.028, 0.018], [0.7, 0.4])
    return (kosc + blat + hp(szum(d), 2500) * env_exp(d, 0.003) * 0.5) * sila


def kosci_kubek():
    """Potrząsanie kubkiem: grzechot pięciu kości w drewnie, rytm kilku ruchów ręki."""
    d = 0.95
    y = np.zeros(int(d * SR))
    for ruch in np.arange(0.03, 0.8, rng.uniform(0.115, 0.14)):
        for _ in range(rng.integers(4, 7)):
            y = miks(y, przesun(stuk_kosci(rng.uniform(0.25, 0.8)), ruch + rng.uniform(0, 0.055)))
    pudlo = bp(y, 350, 1500, 2) * 1.3 + y * 0.45
    return gotowe(poglos(pudlo, 0.1, 0.25))


def kosci_rzut():
    """Pięć kości wypada na stół: seria odbić coraz słabszych i gęstszych, krótkie toczenie."""
    czesci = []
    for k in range(5):
        s, odst, g = rng.uniform(0.0, 0.09), rng.uniform(0.13, 0.19), rng.uniform(0.7, 1.0)
        while odst > 0.018 and s < 0.85:
            czesci.append(przesun(stuk_kosci(g), s))
            s += odst
            odst *= rng.uniform(0.62, 0.78)
            g *= 0.72
    return gotowe(poglos(suma(czesci), 0.12, 0.35))


def kosc_stuk():
    return gotowe(stuk_kosci())


def monety_przesun():
    """Garść koron przesuwana po blacie: szuranie i brzęk na końcu."""
    d = 0.6
    szur = bp(szum(d), 1200, 5200) * env_dzwon(d, 0.2, 0.13) * 0.4
    brzek = suma(przesun(moneta() * rng.uniform(0.25, 0.6), 0.1 + 0.07 * i + rng.uniform(0, 0.04)) for i in range(5))
    return gotowe(poglos(miks(szur, brzek), 0.12, 0.4))


def kufel_przesun():
    d = 0.5
    szur = bp(rozowy(d), 180, 900) * env_dzwon(d, 0.2, 0.12) * (0.7 + 0.3 * np.sin(2 * np.pi * 34 * t_(d)))
    stuk = przesun(modal(0.18, [320, 760], [0.05, 0.03], [0.6, 0.3]), 0.3)
    return gotowe(poglos(miks(szur, stuk), 0.1, 0.35))


def toast():
    """Dwa kufle zderzają się, piwo chlupie, w tle okrzyk sali."""
    d = 1.3
    t = t_(d)
    brzdek = modal(0.5, [rng.uniform(620, 700), 1180, 1910, 2850], [0.09, 0.07, 0.05, 0.04], [1, 0.7, 0.5, 0.3])
    chlup = przesun(bp(szum(0.35), 400, 1700) * env_exp(0.35, 0.1, 0.01) * 0.5, 0.05)
    glosy = suma(formanty(puls(f * (1 + 0.05 * np.sin(2 * np.pi * 1.3 * t)), d, 0.25) + szum(d) * 0.15, 560, 1050, 2500, 6) for f in (112, 131, 158, 176))
    okrzyk = glosy * env_dzwon(d, 0.55, 0.3) * 0.09
    return gotowe(poglos(miks(brzdek, chlup, okrzyk), 0.25, 0.9))


def podmuch():
    """Wsparcie: gwałtowny świst powietrza i krótkie, głębokie uderzenie podmuchu."""
    d = rng.uniform(0.85, 0.95)
    t = t_(d)
    fc = np.where(t < 0.16, 350 + (2100 - 350) * (t / 0.16) ** 1.4, 500 + 1600 * np.exp(-(t - 0.16) / 0.17))
    swi = svf(rozowy(d), fc, 1.9) * env_dzwon(d, 0.17, 0.11) * 1.5 + svf(szum(d), fc * 1.9, 3.0) * env_dzwon(d, 0.15, 0.07) * 0.35
    ogon = bp(rozowy(d), 220, 900) * np.clip((t - 0.12) / 0.1, 0, 1) * np.exp(-np.clip(t - 0.2, 0, None) / 0.2) * (0.8 + 0.2 * np.sin(2 * np.pi * 13 * t)) * 0.7
    huk = przesun(np.sin(2 * np.pi * np.cumsum(52 * np.exp(-t / 0.09) + 40) / SR) * env_exp(d, 0.13, 0.006) * 1.3, 0.11)
    return gotowe(poglos(nasyc(miks(swi, ogon, huk), 1.3), 0.18, 0.8))


def uleczenie():
    """Wsparcie: krótki harmonijny rezonans z miękkim chórem w tle - jak błogosławieństwo, ale zwięźle."""
    d = 1.5
    t = t_(d)
    baza = rng.choice([392.0, 440.0])
    dzwon = suma(przesun(akord(d, [baza * k], 0.004, 0.55, (1, 0.3, 0.12, 0.05), 0.002) * g, o) for k, g, o in ((1.0, 0.7, 0), (1.5, 0.55, 0.05), (2.0, 0.45, 0.1), (2.52, 0.25, 0.16)))
    chor = suma(formanty(puls(baza * k * (1 + 0.004 * np.sin(2 * np.pi * 4.8 * t + k)), d, 0.3), 520, 980, 2500, 7) for k in (0.5, 0.75, 1.0)) * env_dzwon(d, 0.45, 0.28) * 0.07
    pyl = hp(szum(d), 6000) * np.clip(t / 0.2, 0, 1) * np.exp(-t / 0.45) * 0.1
    return gotowe(poglos(miks(dzwon, chor, pyl), 0.45, 1.3, 0.2))


def drzwi():
    d = 1.0
    t = t_(d)
    bum = np.sin(2 * np.pi * np.cumsum(60 * np.exp(-t / 0.08) + 35) / SR) * env_exp(d, 0.2) * 1.4
    drzazgi = impulsy(d, 160, 0.25, 1500) * 1.5 + bp(szum(d), 300, 1800) * env_exp(d, 0.08) * 0.8
    stuk = suma(przesun(modal(0.3, [rng.uniform(180, 320), rng.uniform(500, 800)], [0.06, 0.04], [1, 0.5]) * 0.4, 0.25 + rng.uniform(0, 0.4)) for _ in range(3))
    return gotowe(poglos(miks(nasyc(bum + drzazgi, 1.8), stuk), 0.3, 1.0, 0.5))


# ---------------------------------------------------------------- otoczenie (pętle)
def petla(x, zakladka=0.5):
    n = int(zakladka * SR)
    a = x[:n] * np.linspace(0, 1, n)
    b = x[-n:] * np.linspace(1, 0, n)
    y = x[n:].copy()
    y[-n:] = y[-n:] + a[:n] * 0  # miejsce
    y[-n:] = x[-n:] * np.linspace(1, 0, n) + x[:n] * np.linspace(0, 1, n)
    return y


def ambient(rodzaj):
    d = 10.5
    t = t_(d)
    if rodzaj == "wies":
        wiatr = svf(rozowy(d), 350 + 150 * np.sin(2 * np.pi * 0.09 * t), 0.8) * (0.6 + 0.4 * np.sin(2 * np.pi * 0.13 * t)) * 0.5
        ogien = lp(rozowy(d), 500) * 0.35 + impulsy(d, 25, 1e9, 2000) * 0.9
        y = wiatr + ogien
    elif rodzaj == "las":
        wiatr = svf(rozowy(d), 500 + 300 * np.sin(2 * np.pi * 0.07 * t), 0.7) * (0.5 + 0.5 * np.sin(2 * np.pi * 0.11 * t) ** 2) * 0.6
        liscie = szelest(d, 40, 2000, 7000) * 0.25
        kruk = np.zeros(len(t))
        for s in (2.2, 6.8):
            tt = t_(0.32)
            f = 520 + 120 * np.sin(2 * np.pi * 3 * tt)
            kr = formanty(puls(f, 0.32, 0.2) + szum(0.32) * 0.3, 700, 1500, 2700, 8) * np.sin(np.pi * tt / 0.32) * 0.18
            kruk = miks(kruk, przesun(kr, s))[:len(t)]
        y = wiatr + liscie + kruk
    elif rodzaj == "piwnice":
        szum_ = lp(rozowy(d), 180) * 0.6 + np.sin(2 * np.pi * 48 * t) * 0.05
        krople = np.zeros(len(t))
        for s in rng.uniform(0.3, d - 0.5, 9):
            krople = miks(krople, przesun(modal(0.25, [rng.uniform(900, 1800)], [0.04], [1]) * np.linspace(1, 0.8, int(0.25 * SR)) * 0.25, s))[:len(t)]
        y = poglos(szum_ + krople, 0.5, 1.4, 0.4)[:len(t)]
    else:  # karczma: ogień w kominku i gwar w tle
        ogien = lp(rozowy(d), 400) * 0.25 + impulsy(d, 18, 1e9, 2200) * 0.7
        gwar = formanty(rozowy(d), 500, 1300, 2600, 3) * (0.5 + 0.5 * np.abs(np.sin(2 * np.pi * 2.7 * t + np.sin(2 * np.pi * 0.4 * t)))) * 0.12
        y = ogien + gwar
    y = petla(y, 0.5)
    return gotowe(y, -6.0, 0.0)


# ---------------------------------------------------------------- lista
DZWIEKI = {
    "miecz_swist": (miecz_swist, 3), "miecz_ciezki_swist": (miecz_ciezki_swist, 3), "zamach_krotki": (zamach_krotki, 2),
    "trafienie_cialo": (trafienie_cialo, 3), "trafienie_pancerz": (trafienie_pancerz, 3), "trafienie_ciezkie": (trafienie_ciezkie, 2),
    "blok_tarcza": (blok_tarcza, 2), "cios_tepy": (cios_tepy, 3), "luk_strzal": (luk_strzal, 3), "strzala_trafienie": (strzala_trafienie, 3),
    "rzut": (rzut, 2), "wybuch_maly": (wybuch_maly, 2), "granat_trujacy": (granat_trujacy, 2), "magia_pocisk": (magia_pocisk, 2),
    "magia_trafienie": (magia_trafienie, 2), "kula_ognia": (kula_ognia, 2), "ogien_wybuch": (ogien_wybuch, 2), "piorun": (piorun, 3),
    "leczenie": (leczenie, 2), "blogoslawienstwo": (blogoslawienstwo, 1), "klatwa": (klatwa, 1), "ogluszenie": (ogluszenie, 2),
    "smierc_szczur": (smierc_szczur, 3), "smierc_bestia": (smierc_bestia, 2), "smierc_ciezka": (smierc_ciezka, 1),
    "smierc_bohater": (smierc_bohater, 1), "bol": (bol, 3), "ultimate": (ultimate, 2), "monety": (monety, 3), "awans": (awans, 1),
    "ui_klik": (ui_klik, 4), "ui_najechanie": (ui_najechanie, 2), "ui_wybor": (ui_wybor, 2), "ui_tab": (ui_tab, 3),
    "ui_pergamin": (ui_pergamin, 1), "ui_samouczek": (ui_samouczek, 1), "ui_drzwi": (ui_drzwi, 1), "ui_zbrojownia": (ui_zbrojownia, 1),
    "zaloz_metal": (zaloz_metal, 2), "zaloz_skora": (zaloz_skora, 2), "zaloz_tkanina": (zaloz_tkanina, 2), "zaloz_szklo": (zaloz_szklo, 1),
    "ui_odmowa": (ui_odmowa, 1), "kufel_lap": (kufel_lap, 2), "kufel_rozbity": (kufel_rozbity, 2), "drzwi": (drzwi, 1),
    "kosci_kubek": (kosci_kubek, 3), "kosci_rzut": (kosci_rzut, 4), "kosc_stuk": (kosc_stuk, 3), "monety_przesun": (monety_przesun, 2),
    "kufel_przesun": (kufel_przesun, 2), "toast": (toast, 2), "podmuch": (podmuch, 3), "uleczenie": (uleczenie, 2),
}
OTOCZENIE = ["wies", "las", "piwnice", "karczma"]


def zapisz(x, sciezka):
    pcm = (np.clip(x, -1, 1) * 32767).astype(np.int16).tobytes()
    subprocess.run(["ffmpeg", "-y", "-loglevel", "error", "-f", "s16le", "-ar", str(SR), "-ac", "1", "-i", "-",
                    "-c:a", "libvorbis", "-q:a", "5", sciezka], input=pcm, check=True)


def main():
    cel = sys.argv[1] if len(sys.argv) > 1 else "assets/audio/sfx"
    os.makedirs(cel, exist_ok=True)
    tylko = set(sys.argv[2:])
    for nazwa, (f, ile) in DZWIEKI.items():
        if tylko and nazwa not in tylko:
            continue
        for i in range(1, ile + 1):
            zapisz(f(), os.path.join(cel, "%s_%d.ogg" % (nazwa, i)))
        print("ok", nazwa, ile)
    for r in OTOCZENIE:
        if tylko and ("otoczenie_" + r) not in tylko:
            continue
        zapisz(ambient(r), os.path.join(cel, "otoczenie_%s.ogg" % r))
        print("ok otoczenie", r)


if __name__ == "__main__":
    main()
