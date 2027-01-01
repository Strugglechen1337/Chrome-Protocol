"""Mischt alle Geräusche und die Musik von Chrome Protocol.

python tools/klang.py QUELLORDNER [Gruppe ...]     Gruppen: waffen, serie, wumms, medaillen, treffer, figur, menue, regen, musik (ohne Angabe: alles)
Echte Aufnahmen (alle CC0, Urheber in QUELLEN.md) treffen auf gerechnete Schichten: Tiefbass für die Wucht, Energie für den Cyberpunk-Klang.
Mehrere Fassungen heißen NAME_2, NAME_3 ... und werden im Spiel ausgelost. Braucht numpy (steckt in Blenders Python) und ffmpeg.
"""
import os
import subprocess
import sys

import numpy as np

SR = 44100
TAU = 2 * np.pi
SRC = sys.argv[1]
ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "assets"))
rng = np.random.default_rng(7)


def T(sec): return np.arange(int(SR * sec)) / SR
def noise(sec): return rng.uniform(-1, 1, int(SR * sec))
def top(x): return x / (np.max(np.abs(x)) + 1e-9)
def drive(x, k): return np.tanh(x * k) / np.tanh(k)
def env(t, attack, decay): return np.minimum(t / max(attack, 1e-5), 1.0) * np.exp(-np.maximum(t - attack, 0) / decay)
def sweep(f): return np.sin(TAU * np.cumsum(f) / SR)
def saw(f): p = np.cumsum(f) / SR; return 2 * (p - np.floor(p + 0.5))


def band(x, lo=0.0, hi=1e9, soft=0.35):
    n = len(x)
    f = np.fft.rfftfreq(n, 1 / SR) + 1e-3
    g = np.ones_like(f)
    if lo > 0: g *= 1 / (1 + (lo / f) ** (2 / soft))
    if hi < 1e8: g *= 1 / (1 + (f / hi) ** (2 / soft))
    return np.fft.irfft(np.fft.rfft(x) * g, n)


def hall(x, sec, mix, lo=150, hi=5000):
    """Nachhall einer Straßenschlucht."""
    t = T(sec)
    ir = band(noise(sec) * np.exp(-t * 6.9 / sec), lo, hi)
    for at, g in ((0.043, 5), (0.071, 4), (0.118, 3)):
        if at < sec: ir[int(at * SR)] += g * np.std(ir) * 6
    ir /= np.sqrt(np.sum(ir ** 2))
    m = len(x) + len(ir)
    out = np.fft.irfft(np.fft.rfft(x, m) * np.fft.rfft(ir, m), m) * mix
    out[:len(x)] += x
    return out


def take(path, pitch=1.0, start=0.0, sec=None):
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", os.path.join(SRC, path), "-ac", "1", "-ar", str(int(SR / pitch)), "-f", "f32le", "-"], stdout=subprocess.PIPE, check=True).stdout
    x = np.frombuffer(raw, np.float32).astype(float)[int(start * SR):]
    on = int(np.argmax(np.abs(x) > np.max(np.abs(x)) * 0.06)) if start == 0 else 0
    x = x[max(0, on - 40):]
    if sec: x = tail(x[:int(sec * SR)], min(0.25, sec * 0.5))
    return top(x)


def tail(x, sec=0.03):
    n = min(len(x), int(sec * SR)); x = x.copy(); x[-n:] *= np.linspace(1, 0, n) ** 1.5; return x


def mix(*layers):
    n = max(len(x) + int(at * SR) for x, _, at in layers)
    y = np.zeros(n)
    for x, g, at in layers:
        i = int(at * SR); y[i:i + len(x)] += x * g
    return y


def thump(f0, f1, decay, sec=0.5, fall=24):
    t = T(sec); return sweep(f1 + (f0 - f1) * np.exp(-t * fall)) * env(t, 0.001, decay)


def crack(sec, decay, lo=1200, hi=12000):
    return band(noise(sec) * np.exp(-T(sec) / decay), lo, hi)


def zap(f0, f1, sec, decay, fm=0.0, ratio=1.5, fall=18):
    t = T(sec); f = f1 + (f0 - f1) * np.exp(-t * fall)
    return np.sin(TAU * np.cumsum(f) / SR + fm * np.exp(-t / decay) * np.sin(TAU * np.cumsum(f * ratio) / SR)) * env(t, 0.002, decay)


def ping(notes, gap, decay, sec, bright=0.35):
    y = np.zeros(int(SR * sec))
    for i, f in enumerate(notes):
        t = T(sec - i * gap - 0.001)
        x = (np.sin(TAU * f * t) + bright * np.sin(TAU * f * 2.01 * t) * np.exp(-t * 14) + bright * 0.5 * np.sin(TAU * f * 3.02 * t) * np.exp(-t * 26)) * env(t, 0.002, decay)
        y[int(i * gap * SR):][:len(x)] += x
    return y


def save(folder, name, x, peak=0.89, q=5):
    x = tail(np.asarray(x, float)) if np.ndim(x) == 1 else np.asarray(x, float)
    x = np.atleast_2d(x)
    x = x / (np.max(np.abs(x)) + 1e-9) * peak
    os.makedirs(os.path.join(ROOT, folder), exist_ok=True)
    raw = x.T.astype("<f4").copy(order="C").tobytes()
    subprocess.run(["ffmpeg", "-y", "-v", "error", "-f", "f32le", "-ar", str(SR), "-ac", str(x.shape[0]), "-i", "-", "-map_metadata", "-1", "-c:a", "libvorbis", "-q:a", str(q), os.path.join(ROOT, folder, name + ".ogg")], input=raw, check=True)
    body = x[0][np.abs(x[0]) > 0.02]
    print("%-14s %.2f s  RMS %.2f" % (name, x.shape[1] / SR, np.sqrt(np.mean(body ** 2)) if len(body) else 0), flush=True)


def put(name, versions, peak=0.89, q=5):
    for i, x in enumerate(versions):
        save("sfx", name if i == 0 else f"{name}_{i + 1}", x, peak, q)


def waffen():
    gew = (0.58, 3.22, 5.99, 9.12)
    schnell = (0.93, 4.35, 8.21)
    put("pistol", [hall(drive(mix((take("w_schnell.wav", 0.86 + 0.03 * i, t, 0.3), 1.0, 0), (thump(190, 58, 0.07), 0.85, 0), (zap(2600, 300, 0.2, 0.045, 1.4), 0.24, 0)), 2.2), 0.55, 0.2) for i, t in enumerate(schnell)])
    put("smg", [hall(drive(mix((take("w_schnell.wav", 1.16 + 0.03 * i, t, 0.17), 1.0, 0), (thump(170, 70, 0.04, 0.2), 0.6, 0), (zap(3400, 700, 0.1, 0.02, 0.8), 0.18, 0)), 2.0), 0.3, 0.12) for i, t in enumerate(schnell)], 0.8)
    put("rifle", [hall(drive(mix((take("w_gewehr.wav", 0.93 + 0.03 * i, t, 0.34), 1.0, 0), (thump(165, 52, 0.06), 0.8, 0), (zap(1900, 260, 0.14, 0.03, 1.2), 0.16, 0)), 2.1), 0.45, 0.16) for i, t in enumerate(gew)], 0.85)
    pump = mix((take("metall/metal_open_01.ogg", 1.35, sec=0.16), 0.8, 0), (take("metall/metal_close_01.ogg", 1.25, sec=0.2), 1.0, 0.15))
    put("shotgun", [mix((hall(drive(mix((take(f, 0.8, t, 0.8), 1.0, 0), (thump(150, 38, 0.15), 1.1, 0), (take("knall/cannon_04.ogg", 1.1, sec=0.6), 0.4, 0)), 2.6), 0.9, 0.24), 1.0, 0), (pump, 0.2, 0.34)) for f, t in (("w_schrot1.wav", 0.75), ("w_schrot1.wav", 4.54), ("w_schrot2.wav", 0.66))])
    # Schwerer Schuss mit Peitschenknall, Tiefbass und langem Echo zwischen den Häusern
    put("sniper", [hall(drive(mix((take("w_gewehr.wav", 0.7, gew[i], 0.9), 1.0, 0), (take("knall/cannon_02.ogg", p, sec=1.1), 0.75, 0), (thump(135, 31, 0.3, 1.0, 16), 1.25, 0), (crack(0.12, 0.018, 2500), 0.7, 0), (zap(5200, 120, 0.6, 0.12, 2.4, 1.41, 11), 0.28, 0.004)), 2.8), 2.1, 0.42, 120, 4200) for i, p in ((0, 1.0), (2, 0.93))])
    put("plasma", [hall(drive(mix((zap(980 * k, 120, 0.4, 0.09, 4.0, 2.02), 1.0, 0), (zap(2400 * k, 500, 0.25, 0.05, 2.0, 0.5), 0.4, 0), (thump(150, 50, 0.08), 0.8, 0), (crack(0.18, 0.03, 1800), 0.35, 0)), 1.9), 0.55, 0.2) for k in (1.0, 1.07, 0.94)])
    t = T(1.0)
    put("railgun", [hall(drive(mix((zap(6500, 90, 1.0, 0.22, 5.0, 1.33, 9), 0.9, 0), (saw(70 + 900 * np.exp(-t * 14)) * env(t, 0.001, 0.16), 0.5, 0), (thump(180, 30, 0.34, 1.0, 13), 1.3, 0), (crack(0.4, 0.05, 2200), 0.8, 0), (crack(0.8, 0.16, 1400, 9000) * (0.35 + 0.65 * (rng.random(int(SR * 0.8) // 180 + 1) > 0.55)).repeat(180)[:int(SR * 0.8)], 0.55, 0), (take("knall/bang_06.ogg", 0.8, sec=0.8), 0.5, 0)), 2.6), 1.7, 0.36)])
    put("rocket", [hall(drive(mix((take("rakete.wav", 1.25, sec=1.0), 0.8, 0), (take("knall/cannon_02.ogg", 0.85, sec=0.7), 0.7, 0), (thump(140, 36, 0.2, 0.8), 1.0, 0), (band(noise(1.0) * env(T(1.0), 0.03, 0.3), 200, 3500), 0.8, 0.02)), 2.0), 0.9, 0.2)])
    def swing(k):
        t = T(0.34); f = 500 + 2600 * np.sin(np.pi * np.minimum(t / 0.2, 1)) * k
        air = noise(0.34) * np.sin(np.pi * np.minimum(t / 0.24, 1)) ** 2
        y = np.zeros(len(t)); a = 0.0; b = 0.0
        for i in range(len(t)):  # mitwandernder Bandpass
            g = 2 * np.sin(np.pi * f[i] / SR); a += g * b; h = air[i] - a - 0.35 * b; b += g * h; y[i] = b
        return mix((top(y), 1.0, 0), (saw(118 * k + 60 * np.sin(np.pi * t / 0.34)) * np.sin(np.pi * t / 0.34) ** 2, 0.25, 0), (zap(3200 * k, 1900, 0.3, 0.12, 1.0, 2.7), 0.12, 0.05))
    put("blade", [swing(k) for k in (1.0, 1.15, 0.88)], 0.75)
    put("explosion", [hall(drive(mix((take("chunky.mp3", p, sec=1.9), 1.0, 0), (take(f"knall/{a}.ogg", 0.75, sec=1.4), 0.8, 0), (thump(120, 27, 0.4, 1.4, 12), 1.2, 0), (take(f"bruch/{b}.ogg", 0.85, sec=1.4), 0.3, 0.22)), 2.4), 1.8, 0.26, 100, 3800)[:int(SR * 3)] for p, a, b in ((1.0, "bang_06", "bfh1_metal_falling_01"), (1.12, "cannon_02", "bfh1_rock_falling_05"))])
    put("plasma_hit", [hall(drive(mix((zap(700 * k, 60, 0.5, 0.12, 6.0, 1.5), 1.0, 0), (thump(150, 40, 0.14), 1.0, 0), (crack(0.35, 0.07, 900, 8000), 0.7, 0), (take("knall/bang_03.ogg", 1.2, sec=0.5), 0.4, 0)), 2.0), 0.7, 0.22) for k in (1.0, 1.15)])


def serie():
    """Revolver, Maschinengewehr und die Serien-Belohnungen Aufklärer, Drohne und Orbitalschlag."""
    gew = (0.58, 3.22, 5.99, 9.12)
    put("revolver", [hall(drive(mix((take("w_gewehr.wav", 0.8 + 0.03 * i, gew[i], 0.5), 1.0, 0), (take("knall/cannon_02.ogg", 1.3, sec=0.5), 0.5, 0), (thump(200, 44, 0.13, 0.6), 1.15, 0), (crack(0.08, 0.012, 2200), 0.5, 0), (ping((2600, 3900), 0.0, 0.05, 0.25), 0.1, 0.01)), 2.5), 1.1, 0.28) for i in range(3)])
    put("mg", [hall(drive(mix((take("w_gewehr.wav", 0.84 + 0.025 * i, gew[i], 0.24), 1.0, 0), (thump(150, 50, 0.055, 0.25), 0.9, 0), (take("metall/metal_close_01.ogg", 1.7, sec=0.08), 0.22, 0.03), (zap(1500, 240, 0.1, 0.025, 1.0), 0.12, 0)), 2.3), 0.4, 0.14) for i in range(4)], 0.84)
    put("scan", [hall(mix((zap(700, 2600, 0.5, 0.2, 0.6, 2.0, 7), 0.7, 0), (ping((1568, 2093, 1568), 0.16, 0.1, 0.8, 0.3), 0.7, 0.1)), 0.7, 0.3)], 0.7)
    put("drohne", [mix((zap(2600 * k, 700, 0.12, 0.03, 1.6, 1.5, 26), 0.9, 0), (crack(0.06, 0.01, 2500), 0.6, 0), (thump(240, 90, 0.03, 0.12), 0.7, 0)) for k in (1.0, 1.09, 0.92)], 0.65)
    t = T(1.3)
    put("orbit_ruf", [hall(mix((sweep(300 + 1900 * (t / 1.3) ** 2.2) * np.minimum(t / 0.2, 1) * (0.6 + 0.4 * np.sign(np.sin(TAU * 11 * t))), 0.5, 0), (band(noise(1.3) * (t / 1.3) ** 2, 900, 6000), 0.4, 0)), 0.5, 0.25)], 0.6)
    put("orbit", [hall(drive(mix((thump(160, 24, 0.5, 1.6, 9), 1.4, 0), (take("knall/cannon_04.ogg", 0.7, sec=1.4), 0.9, 0), (zap(5200, 70, 1.0, 0.25, 5.0, 1.33, 8), 0.5, 0), (crack(0.9, 0.2, 900, 9000), 0.6, 0)), 2.6), 2.2, 0.35, 90, 4000)[:int(SR * 3)]], 0.95)


def wumms():
    """Druckschicht für die eigenen Schüsse, rein gerechnet. Obertöne, damit auch kleine Lautsprecher sie tragen."""
    put("wumms", [drive(mix((thump(230 * k, 62, 0.055, 0.22, 34), 1.0, 0), (thump(120 * k, 44, 0.08, 0.3, 20), 0.8, 0), (crack(0.03, 0.005, 900, 5000), 0.55, 0)), 3.2) for k in (1.0, 1.08, 0.93)], 0.92)
    put("wumms_schwer", [hall(drive(mix((thump(260 * k, 55, 0.11, 0.5, 26), 1.0, 0), (thump(105 * k, 30, 0.26, 0.9, 11), 1.1, 0), (crack(0.06, 0.012, 700, 6000), 0.7, 0), (band(noise(0.5) * env(T(0.5), 0.004, 0.12), 60, 900), 0.5, 0.01)), 3.0), 0.6, 0.16, 60, 1800) for k in (1.0, 1.07)], 0.95)


def medaillen():
    """Fanfaren für die Kill-Ansagen, rein gerechnet."""
    brass = lambda f, sec, dec: band(sum(saw(f * d + 0 * T(sec)) for d in (0.994, 1.0, 1.006)) * env(T(sec), 0.012, dec), 90, 3200)
    hit = lambda: mix((thump(150, 36, 0.22, 0.8, 14), 1.0, 0), (crack(0.25, 0.05, 1500), 0.4, 0))
    put("medal_1", [hall(mix((ping((1319, 1976), 0.05, 0.12, 0.5, 0.5), 0.9, 0), (hit(), 0.5, 0)), 0.5, 0.2)], 0.8)
    put("medal_2", [hall(drive(mix((hit(), 1.0, 0), (top(brass(196, 0.3, 0.12)), 0.55, 0), (top(brass(294, 0.55, 0.22)), 0.7, 0.13)), 1.8), 0.9, 0.28)], 0.9)
    put("medal_3", [hall(drive(mix((hit(), 1.2, 0), (top(brass(147, 0.25, 0.1)), 0.6, 0), (top(brass(220, 0.25, 0.1)), 0.65, 0.11), (top(brass(294, 0.9, 0.4) + brass(370, 0.9, 0.4) + brass(440, 0.9, 0.4)), 0.9, 0.22), (hit(), 1.0, 0.22)), 2.0), 1.5, 0.32)], 0.95)
    put("medal_low", [hall(drive(mix((hit(), 1.0, 0), (top(brass(233, 0.3, 0.14)), 0.6, 0.02), (top(brass(175, 0.3, 0.14)), 0.65, 0.2), (top(brass(117, 0.9, 0.35)), 0.8, 0.38)), 2.0), 1.2, 0.3)], 0.9)


def treffer():
    put("impact", [mix((take(f"bruch/{a}.ogg", p, sec=0.35), 1.0, 0), (crack(0.08, 0.012, 2500), 0.7, 0), (take(f"metall/{b}.ogg", 1.5, sec=0.3), 0.3, 0)) for a, p, b in (("bfh1_rock_hit_01", 1.2, "metal_hit_05"), ("bfh1_hit_03", 1.3, "metal_hit_01"), ("bfh1_hit_07", 1.2, "metal_hit_04"))], 0.75)
    def whiz(k):
        t = T(0.3); g = np.exp(-((t - 0.1) / 0.045) ** 2)
        return mix((band(noise(0.3) * g, 1200, 7000), 1.0, 0), (np.sin(TAU * np.cumsum(2300 * k - 1500 * k / (1 + np.exp(-(t - 0.1) * 60))) / SR) * g, 0.3, 0), (crack(0.05, 0.006, 3000), 0.8, 0.085))
    put("whiz", [whiz(k) for k in (1.0, 1.2, 0.85)], 0.8)
    put("shell", [mix((ping((f, f * 1.51), 0.0, 0.05, 0.3), 0.7, 0), (ping((f * 1.13,), 0.0, 0.035, 0.2), 0.4, 0.09), (ping((f * 1.07,), 0.0, 0.03, 0.15), 0.25, 0.15), (crack(0.03, 0.004, 4000), 0.4, 0)) for f in (3900, 4400, 3500)], 0.6)
    # Trefferklänge für den Schützen: kurz, trocken, klar unterscheidbar
    put("hit", [mix((thump(420, 150, 0.022, 0.12, 40), 1.0, 0), (crack(0.05, 0.007, 1800, 9000), 0.9, 0), (take(f"bruch/{a}.ogg", 1.5, sec=0.1), 0.6, 0), (ping((1750,), 0, 0.018, 0.1), 0.35, 0)) for a in ("bfh1_hit_01", "bfh1_hit_05", "bfh1_hit_09")], 0.8)
    put("headshot", [mix((ping((2093, 3136), 0.022, 0.09, 0.45), 1.0, 0), (thump(300, 90, 0.05, 0.2), 1.0, 0), (crack(0.07, 0.01, 2500), 0.9, 0), (take("metall/metal_hit_05.ogg", 1.6, sec=0.3), 0.5, 0))], 0.85)
    put("hit_shield", [mix((zap(2900 * k, 1300, 0.16, 0.035, 2.5, 1.7, 30), 1.0, 0), (crack(0.07, 0.012, 3500), 0.6, 0), (thump(260, 120, 0.02, 0.1), 0.5, 0)) for k in (1.0, 1.08, 0.93)], 0.7)
    put("shield_break", [mix((take("bruch/bfh1_glass_breaking_03.ogg", 1.35, sec=0.6), 1.0, 0), (zap(3800, 180, 0.5, 0.12, 4.0, 1.41, 9), 0.7, 0), (thump(160, 50, 0.09), 0.7, 0))], 0.8)
    put("kill", [mix((thump(170, 42, 0.16, 0.6, 18), 1.2, 0), (ping((523, 784, 1047), 0.045, 0.16, 0.7, 0.5), 0.75, 0.01), (crack(0.09, 0.016, 1500), 0.6, 0), (take("metall/metal_slam_01.ogg", 1.5, sec=0.35), 0.45, 0))], 0.9)
    put("streak", [hall(mix((ping((784, 988, 1175, 1568), 0.06, 0.22, 0.9, 0.6), 0.8, 0), (saw(98 + 0 * T(0.6)) * env(T(0.6), 0.01, 0.2), 0.3, 0)), 0.6, 0.25)], 0.8)
    put("death", [hall(drive(mix((take(f"metall/{a}.ogg", 0.8, sec=0.5), 0.8, 0), (zap(1500, 50, 0.9, 0.25, 5.0, 0.51, 5), 0.8, 0), (thump(130, 38, 0.2, 0.7), 1.0, 0), (take(f"bruch/{b}.ogg", 0.95, sec=0.9), 0.5, 0.2)), 1.8), 0.6, 0.2) for a, b in (("metal_slam_01", "bfh1_metal_falling_02"), ("metal_sheet_03", "bfh1_metal_falling_05"))], 0.85)
    put("hurt", [drive(mix((thump(170, 46, 0.1, 0.35), 1.2, 0), (take(f"bruch/{a}.ogg", 0.75, sec=0.25), 0.9, 0), (band(noise(0.25) * env(T(0.25), 0.001, 0.05), 200, 2600), 0.6, 0), (zap(620, 90, 0.25, 0.06, 5.0, 1.07), 0.35, 0)), 2.0) for a in ("bfh1_metal_hit_02", "bfh1_hit_10", "bfh1_metal_hit_05")], 0.85)
    put("hurt_shield", [drive(mix((zap(1500 * k, 260, 0.3, 0.07, 4.0, 1.7), 0.9, 0), (thump(150, 55, 0.07), 1.0, 0), (crack(0.12, 0.025, 2500), 0.5, 0)), 1.6) for k in (1.0, 1.12)], 0.75)


def figur():
    put("step", [mix((band(take(f"bruch/{a}.ogg", 0.85, sec=0.16), 60, 3200), 0.7, 0), (thump(120, 55, 0.03, 0.12), 0.9, 0), (band(noise(0.2) * env(T(0.2), 0.02, 0.05), 900, 5000), 0.22, 0.02), (take(f"metall/{b}.ogg", 1.4, sec=0.1), 0.12, 0.01)) for a, b in (("bfh1_hit_02", "metal_hit_02"), ("bfh1_hit_04", "metal_hit_03"), ("bfh1_hit_06", "metal_hit_01"), ("bfh1_hit_08", "metal_hit_04"))], 0.6)
    put("land", [mix((thump(130, 42, 0.09, 0.35), 1.2, 0), (take("bruch/bfh1_hit_11.ogg", 0.7, sec=0.3), 0.8, 0), (take("metall/metal_sheet_02.ogg", 0.9, sec=0.3), 0.25, 0.01))], 0.75)
    t = T(0.42)
    air = lambda sec, lo, hi, mid, wide: band(noise(sec) * np.exp(-((T(sec) - mid) / wide) ** 2), lo, hi)
    put("jump", [mix((top(air(0.3, 400, 3500, 0.07, 0.06)), 0.6, 0), (sweep(140 + 380 * np.minimum(T(0.2) / 0.2, 1)) * env(T(0.2), 0.02, 0.06), 0.7, 0))], 0.55)
    put("slide", [mix((tail(top(band(noise(0.62) * env(T(0.62), 0.04, 0.3), 350, 4200)), 0.2), 1.0, 0), (tail(top(band(noise(0.5) * env(T(0.5), 0.01, 0.16), 90, 420)), 0.15), 0.7, 0))], 0.6)
    put("dash", [mix((top(air(0.42, 300, 7000, 0.1, 0.09)), 1.0, 0), (sweep(900 * np.exp(-t * 6) + 80) * env(t, 0.01, 0.12), 0.6, 0), (thump(110, 45, 0.09), 0.9, 0))], 0.8)
    put("jumppad", [hall(mix((sweep(120 + 1100 * (T(0.5) / 0.5) ** 1.6) * np.sin(np.pi * T(0.5) / 0.5), 0.8, 0), (thump(140, 40, 0.16), 1.2, 0), (top(air(0.5, 500, 6000, 0.15, 0.14)), 0.6, 0)), 0.4, 0.2)], 0.85)
    put("pickup", [hall(mix((ping((659, 988, 1319), 0.055, 0.14, 0.6, 0.5), 1.0, 0), (zap(300, 1500, 0.25, 0.1, 1.0, 2.0, 12), 0.25, 0)), 0.4, 0.2)], 0.75)
    put("mag_out", [mix((take("metall/lock_open_01.ogg", 1.25, sec=0.2), 1.0, 0), (take("metall/metal_spring_01.ogg", 1.3, sec=0.25), 0.4, 0.05), (band(noise(0.2) * env(T(0.2), 0.05, 0.05), 1500, 7000), 0.2, 0.06))], 0.75)
    put("mag_in", [mix((take("metall/metal_close_01.ogg", 1.15, sec=0.25), 1.0, 0.05), (thump(190, 80, 0.035, 0.15), 0.8, 0.05), (take("metall/tools_02.ogg", 1.5, sec=0.12) if os.path.exists(os.path.join(SRC, "metall/tools_02.ogg")) else crack(0.05, 0.01), 0.4, 0))], 0.8)
    put("bolt", [mix((take("metall/metal_open_01.ogg", 1.5, sec=0.12), 0.8, 0), (take("metall/metal_close_01.ogg", 1.45, sec=0.2), 1.0, 0.11), (zap(500, 2400, 0.18, 0.08, 1.0, 2.0, 14), 0.2, 0.16))], 0.75)
    put("draw", [mix((take("metall/misc_03.ogg", 1.3, sec=0.25), 0.7, 0), (zap(700, 1700, 0.16, 0.06, 1.2, 2.0, 16), 0.3, 0.06), (take("metall/lock_open_01.ogg", 1.5, sec=0.15), 0.5, 0.08))], 0.6)
    put("zoom", [mix((zap(900, 2600, 0.14, 0.05, 0.8, 1.5, 20), 0.6, 0), (crack(0.02, 0.003, 3000), 0.8, 0), (crack(0.02, 0.003, 3000), 0.6, 0.07))], 0.6)


def menue():
    put("ui_tick", [mix((ping((2350,), 0, 0.012, 0.05), 0.7, 0), (crack(0.015, 0.002, 4000), 0.4, 0))], 0.4)
    put("ui_click", [mix((ping((1175, 1760), 0.028, 0.045, 0.2), 0.7, 0), (thump(240, 110, 0.02, 0.1), 0.6, 0), (crack(0.02, 0.003, 3000), 0.5, 0))], 0.6)
    chord = lambda notes, sec, dec: sum(saw(f * d + 0 * T(sec)) for f in notes for d in (0.997, 1.003)) * env(T(sec), 0.01, dec)
    put("levelup", [hall(mix((ping((523, 659, 784, 1047, 1319), 0.07, 0.3, 1.2, 0.6), 1.0, 0), (band(chord((131, 196, 262), 1.0, 0.35), 80, 2400), 0.12, 0.28), (thump(110, 44, 0.2, 0.7), 0.9, 0.28)), 0.9, 0.3)], 0.85)
    put("xp", [mix((ping((1568, 2093), 0.03, 0.05, 0.2), 1.0, 0))], 0.5)
    put("win", [hall(mix((ping((392, 523, 659, 784, 1047), 0.11, 0.5, 2.0, 0.7), 0.9, 0), (band(chord((131, 165, 196, 262), 1.8, 0.7), 70, 2600), 0.13, 0.44), (thump(100, 38, 0.35, 1.0, 14), 1.1, 0.44), (crack(0.6, 0.18, 3000), 0.25, 0.44)), 1.4, 0.35)], 0.9)
    put("sticker", [mix((band(noise(0.16) * env(T(0.16), 0.03, 0.04), 1200, 6000), 0.7, 0), (thump(260, 120, 0.03, 0.12), 0.9, 0.1), (crack(0.04, 0.008, 1500), 0.8, 0.1))], 0.7)


def regen():
    """Regen auf Straße und Blech, darunter das Brummen der Stadt. Läuft nahtlos im Kreis."""
    n = 14
    out = []
    for side in (0, 1):
        x = band(noise(n), 900, 9000) * 0.5 + band(noise(n), 200, 900) * 0.3
        for _ in range(900):
            i = rng.integers(0, len(x) - 900); f = rng.uniform(1800, 6500); t = T(0.018)
            x[i:i + len(t)] += np.sin(TAU * f * t) * np.exp(-t / 0.003) * rng.uniform(0.1, 0.7)
        t = T(n)
        hum = sum(np.sin(TAU * round(f * n) / n * t + side) * g for f, g in ((55, 0.5), (82.4, 0.25), (110, 0.18))) * (0.75 + 0.25 * np.sin(TAU * t / n * 2))
        out.append(x + hum * 0.35)
    save("sfx", "regen", np.array(out), 0.6, 3)


SONGS = {"menue": ("musik_cp/darkcity_1.mp3", -17), "match1": ("musik_cp/ruskerdax_-_open_warfare.mp3", -14), "match2": ("musik_cp/m_cyber.mp3", -14), "match3": ("musik_cp/claimed_by_the_void_loop.mp3", -14)}


def musik():
    os.makedirs(os.path.join(ROOT, "music"), exist_ok=True)
    for name, (f, level) in SONGS.items():
        out = os.path.join(ROOT, "music", name + ".ogg")
        subprocess.run(["ffmpeg", "-v", "error", "-y", "-i", os.path.join(SRC, f), "-map", "0:a", "-map_metadata", "-1", "-af", f"loudnorm=I={level}:TP=-1.5:LRA=11", "-ar", str(SR), "-c:a", "libvorbis", "-q:a", "3", out], check=True)
        print("MUSIK", name, os.path.getsize(out) // 1024, "KB", flush=True)


if __name__ == "__main__":
    for f in (waffen, serie, wumms, medaillen, treffer, figur, menue, regen, musik):
        if len(sys.argv) < 3 or f.__name__ in sys.argv[2:]:
            f()
