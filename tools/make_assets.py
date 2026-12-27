#!/usr/bin/env python3
"""Generates procedural cyberpunk icons, boot splash, and synth/weapon WAV audio using only Python stdlib."""
import math
import os
import random
import struct
import wave
import zlib

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
ASSETS = os.path.join(ROOT, "assets")
SFX_DIR = os.path.join(ASSETS, "sfx")
MUSIC_DIR = os.path.join(ASSETS, "music")
os.makedirs(SFX_DIR, exist_ok=True)
os.makedirs(MUSIC_DIR, exist_ok=True)


def write_png(path: str, w: int, h: int, rgba: bytearray) -> None:
    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    raw = bytearray()
    stride = w * 4
    for y in range(h):
        raw.append(0)
        raw.extend(rgba[y * stride : (y + 1) * stride])
    ihdr = struct.pack(">IIBBBBB", w, h, 8, 6, 0, 0, 0)
    png = b"\x89PNG\r\n\x1a\n" + chunk(b"IHDR", ihdr) + chunk(b"IDAT", zlib.compress(bytes(raw), 9)) + chunk(b"IEND", b"")
    with open(path, "wb") as f:
        f.write(png)


def clamp(v: float, lo: float = 0.0, hi: float = 1.0) -> float:
    return lo if v < lo else (hi if v > hi else v)


def lerp(a: float, b: float, t: float) -> float:
    return a + (b - a) * t


def render_icon(w: int, h: int, bg_only: bool = False, fg_only: bool = False) -> bytearray:
    buf = bytearray(w * h * 4)
    cx, cy = w * 0.5, h * 0.5
    s = min(w, h) * 0.5
    for y in range(h):
        for x in range(w):
            u = (x - cx) / s
            v = (y - cy) / s
            r = math.hypot(u, v)
            t = clamp((x / w + y / h) * 0.5)
            # Dark cyberpunk backdrop
            br = lerp(9, 26, t)
            bg = lerp(13, 12, t)
            bb = lerp(28, 42, t)
            # Subtle cyber grid
            gx = abs(((x % max(8, w // 12)) / max(8, w // 12)) - 0.5)
            gy = abs(((y % max(8, h // 12)) / max(8, h // 12)) - 0.5)
            if gx < 0.04 or gy < 0.04:
                br += 8
                bg += 20
                bb += 30
            if bg_only:
                cr, cg, cb, ca = br, bg, bb, 255.0
            else:
                # Hex SDF
                ax, ay = abs(u), abs(v)
                hex_d = max(ax * 0.866025 + ay * 0.5, ay)
                cyan = (0.0, 240.0, 255.0)
                mag = (255.0, 42.0, 133.0)
                mix_c = clamp((u + v) * 0.5 + 0.5)
                nr = lerp(cyan[0], mag[0], mix_c)
                ng = lerp(cyan[1], mag[1], mix_c)
                nb = lerp(cyan[2], mag[2], mix_c)
                alpha = 0.0
                fr, fg, fb = 0.0, 0.0, 0.0

                # Outer hex ring
                d_hex = abs(hex_d - 0.72)
                if d_hex < 0.08:
                    glow = clamp(1.0 - d_hex / 0.08)
                    alpha = max(alpha, glow)
                    fr, fg, fb = nr, ng, nb
                # Reticle ring
                d_ring = abs(r - 0.36)
                if d_ring < 0.055:
                    glow = clamp(1.0 - d_ring / 0.055)
                    alpha = max(alpha, glow)
                    fr, fg, fb = mag
                # Crosshair ticks
                tick = (abs(u) < 0.045 and 0.22 < abs(v) < 0.54) or (abs(v) < 0.045 and 0.22 < abs(u) < 0.54)
                if tick:
                    alpha = 1.0
                    fr, fg, fb = cyan
                # Center dot
                if r < 0.095:
                    alpha = 1.0
                    fr, fg, fb = cyan

                if fg_only:
                    cr, cg, cb, ca = fr, fg, fb, alpha * 255.0
                else:
                    cr = lerp(br, fr, alpha)
                    cg = lerp(bg, fg, alpha)
                    cb = lerp(bb, fb, alpha)
                    ca = 255.0

            idx = (y * w + x) * 4
            buf[idx] = int(clamp(cr, 0, 255))
            buf[idx + 1] = int(clamp(cg, 0, 255))
            buf[idx + 2] = int(clamp(cb, 0, 255))
            buf[idx + 3] = int(clamp(ca, 0, 255))
    return buf


def render_splash(w: int = 640, h: int = 360) -> bytearray:
    buf = bytearray(w * h * 4)
    cx, cy = w * 0.5, h * 0.5
    for y in range(h):
        for x in range(w):
            u = (x - cx) / (h * 0.5)
            v = (y - cy) / (h * 0.5)
            r = math.hypot(u, v)
            br, bg, bb = 9.0, 12.0, 21.0
            # Perspective grid at bottom
            if v > 0.12:
                depth = 1.0 / (v + 0.05)
                gx = abs(((u * depth * 0.65) % 1.0) - 0.5)
                gy = abs(((depth * 0.65) % 1.0) - 0.5)
                if gx < 0.04 or gy < 0.04:
                    fade = clamp((v - 0.12) * 1.4)
                    br += 0.0 * fade
                    bg += 95.0 * fade
                    bb += 135.0 * fade
            # Horizon glow
            h_glow = math.exp(-abs(v - 0.12) * 18.0)
            br += 255.0 * 0.25 * h_glow
            bg += 42.0 * 0.25 * h_glow
            bb += 133.0 * 0.25 * h_glow
            # Center emblem
            d_ring = abs(r - 0.34)
            if d_ring < 0.03:
                g = clamp(1.0 - d_ring / 0.03)
                br = lerp(br, 0.0, g)
                bg = lerp(bg, 240.0, g)
                bb = lerp(bb, 255.0, g)
            if (abs(u) < 0.025 and 0.18 < abs(v) < 0.48) or (abs(v) < 0.025 and 0.18 < abs(u) < 0.48):
                br, bg, bb = 255.0, 42.0, 133.0
            if r < 0.06:
                br, bg, bb = 0.0, 240.0, 255.0
            idx = (y * w + x) * 4
            buf[idx] = int(clamp(br, 0, 255))
            buf[idx + 1] = int(clamp(bg, 0, 255))
            buf[idx + 2] = int(clamp(bb, 0, 255))
            buf[idx + 3] = 255
    return buf


def save_wav(path: str, samples: list[float], sr: int = 22050) -> None:
    with wave.open(path, "wb") as wf:
        wf.setnchannels(1)
        wf.setsampwidth(2)
        wf.setframerate(sr)
        frames = bytearray()
        for s in samples:
            val = int(max(-1.0, min(1.0, s)) * 32767.0)
            frames.extend(struct.pack("<h", val))
        wf.writeframes(bytes(frames))


def synth_sfx() -> None:
    sr = 22050
    rng = random.Random(42)

    def make(dur: float, fn) -> list[float]:
        n = int(sr * dur)
        return [fn(i / sr, i / max(1, n - 1)) for i in range(n)]

    # 1. Chrome-9 Pistol: crisp laser-kinetic crack
    save_wav(os.path.join(SFX_DIR, "pistol.wav"), make(0.16, lambda t, u: (
        math.sin(2 * math.pi * (950 * math.exp(-t * 28) + 120) * t) * 0.65
        + (rng.uniform(-1, 1) * math.exp(-t * 36) * 0.45)
    ) * math.exp(-t * 18)))

    # 2. Vektor-X SMG: tight rapid pulse
    save_wav(os.path.join(SFX_DIR, "smg.wav"), make(0.11, lambda t, u: (
        math.sin(2 * math.pi * (1200 * math.exp(-t * 35) + 190) * t) * 0.5
        + rng.uniform(-1, 1) * math.exp(-t * 45) * 0.5
    ) * math.exp(-t * 24)))

    # 3. Kinetik-12 Shotgun: heavy booming blast
    save_wav(os.path.join(SFX_DIR, "shotgun.wav"), make(0.32, lambda t, u: (
        math.sin(2 * math.pi * (240 * math.exp(-t * 14) + 52) * t) * 0.7
        + rng.uniform(-1, 1) * math.exp(-t * 13) * 0.75
    ) * math.exp(-t * 8)))

    # 4. Helix-AR Rifle: punchy mid-range burst
    save_wav(os.path.join(SFX_DIR, "rifle.wav"), make(0.15, lambda t, u: (
        math.sin(2 * math.pi * (720 * math.exp(-t * 24) + 110) * t) * 0.55
        + rng.uniform(-1, 1) * math.exp(-t * 32) * 0.55
    ) * math.exp(-t * 16)))

    # 5. Hyper-Plasma: sci-fi plasma zap
    save_wav(os.path.join(SFX_DIR, "plasma.wav"), make(0.22, lambda t, u: (
        math.sin(2 * math.pi * (1600 * math.exp(-t * 14) + 220) * t) * 0.55
        + math.sin(2 * math.pi * (800 * math.exp(-t * 10) + 110) * t) * 0.35
    ) * math.exp(-t * 11)))

    # 6. Rail-V8 Railgun: resonant electromagnetic crack + whine
    save_wav(os.path.join(SFX_DIR, "railgun.wav"), make(0.45, lambda t, u: (
        math.sin(2 * math.pi * (2400 * math.exp(-t * 9) + 140) * t) * 0.5
        + math.sin(2 * math.pi * (180 * math.exp(-t * 6) + 55) * t) * 0.5
        + rng.uniform(-1, 1) * math.exp(-t * 18) * 0.55
    ) * math.exp(-t * 5.5)))

    # 7. Hydra-RL Rocket launch: whoosh thump
    save_wav(os.path.join(SFX_DIR, "rocket.wav"), make(0.36, lambda t, u: (
        math.sin(2 * math.pi * (190 * math.exp(-t * 8) + 60) * t) * 0.55
        + rng.uniform(-1, 1) * (0.2 + 0.8 * math.exp(-t * 6)) * 0.55
    ) * math.exp(-t * 5.0)))

    # 8. Overdrive Blade / Pulse Arc: high cyber slash
    save_wav(os.path.join(SFX_DIR, "blade.wav"), make(0.24, lambda t, u: (
        math.sin(2 * math.pi * (420 + 1800 * math.sin(u * math.pi)) * t) * 0.55
        + rng.uniform(-1, 1) * math.exp(-t * 16) * 0.3
    ) * math.exp(-t * 9)))

    # Explosion
    save_wav(os.path.join(SFX_DIR, "explosion.wav"), make(0.55, lambda t, u: (
        math.sin(2 * math.pi * (120 * math.exp(-t * 6) + 32) * t) * 0.7
        + rng.uniform(-1, 1) * math.exp(-t * 5.5) * 0.8
    ) * math.exp(-t * 4.2)))

    # Hitmarker tick
    save_wav(os.path.join(SFX_DIR, "hit.wav"), make(0.06, lambda t, u: (
        math.sin(2 * math.pi * 1950 * t) * 0.6 + math.sin(2 * math.pi * 2800 * t) * 0.3
    ) * math.exp(-t * 60)))

    # Kill confirm chime
    save_wav(os.path.join(SFX_DIR, "kill.wav"), make(0.22, lambda t, u: (
        math.sin(2 * math.pi * (880 if t < 0.08 else 1320) * t) * 0.55
    ) * math.exp(-t * 12)))

    # Gun Game tier up synth arpeggio
    save_wav(os.path.join(SFX_DIR, "levelup.wav"), make(0.38, lambda t, u: (
        math.sin(2 * math.pi * ([523.25, 659.25, 783.99, 1046.5][min(3, int(u * 4))] * t)) * 0.6
    ) * math.exp(-t * 4.5)))

    # Dash whoosh
    save_wav(os.path.join(SFX_DIR, "dash.wav"), make(0.18, lambda t, u: (
        math.sin(2 * math.pi * (260 + 600 * u) * t) * 0.35
        + rng.uniform(-1, 1) * math.sin(u * math.pi) * 0.45
    ) * math.exp(-t * 8)))

    # Jump & Jump Pad
    save_wav(os.path.join(SFX_DIR, "jump.wav"), make(0.12, lambda t, u: math.sin(2 * math.pi * (180 + 360 * u) * t) * 0.4 * math.exp(-t * 18)))
    save_wav(os.path.join(SFX_DIR, "jumppad.wav"), make(0.32, lambda t, u: math.sin(2 * math.pi * (220 + 980 * u) * t) * 0.55 * math.exp(-t * 6)))

    # Pickup & Reload & Hurt & Win & UI
    save_wav(os.path.join(SFX_DIR, "pickup.wav"), make(0.18, lambda t, u: math.sin(2 * math.pi * (660 if t < 0.08 else 990) * t) * 0.45 * math.exp(-t * 11)))
    save_wav(os.path.join(SFX_DIR, "reload.wav"), make(0.22, lambda t, u: (math.sin(2 * math.pi * (500 if t < 0.1 else 760) * t) * 0.35 + rng.uniform(-1, 1) * 0.15) * math.exp(-((t % 0.11) * 35))))
    save_wav(os.path.join(SFX_DIR, "hurt.wav"), make(0.18, lambda t, u: (math.sin(2 * math.pi * (160 - 70 * u) * t) * 0.65 + rng.uniform(-1, 1) * 0.3) * math.exp(-t * 14)))
    save_wav(os.path.join(SFX_DIR, "win.wav"), make(0.65, lambda t, u: math.sin(2 * math.pi * ([440, 554.37, 659.25, 880][min(3, int(u * 4))] * t)) * 0.55 * math.exp(-t * 2.4)))
    save_wav(os.path.join(SFX_DIR, "ui_tick.wav"), make(0.035, lambda t, u: math.sin(2 * math.pi * 1500 * t) * 0.3 * math.exp(-t * 95)))
    save_wav(os.path.join(SFX_DIR, "ui_click.wav"), make(0.07, lambda t, u: math.sin(2 * math.pi * (900 + 500 * u) * t) * 0.45 * math.exp(-t * 45)))

    # Dark Cyberpunk Synthwave Loop (8 seconds at 120 BPM = 16 beats)
    dur = 8.0
    n = int(sr * dur)
    bass_notes = [55.0, 55.0, 65.41, 73.42, 55.0, 55.0, 82.41, 73.42]  # A1, C2, D2, E2
    arp_notes = [220.0, 261.63, 329.63, 392.0, 440.0, 392.0, 329.63, 261.63]
    music = []
    for i in range(n):
        t = i / sr
        beat = t * 2.0  # 120 BPM -> 2 beats/sec
        b_idx = int(beat / 2.0) % len(bass_notes)
        sub_beat = beat % 0.5
        bfreq = bass_notes[b_idx]
        # Saw-ish bass pulse
        bass = ((2.0 * ((t * bfreq) % 1.0) - 1.0) * 0.55 + math.sin(2 * math.pi * bfreq * t) * 0.45) * math.exp(-sub_beat * 4.5)
        # Kick on every beat
        kick_t = beat % 1.0
        kick = math.sin(2 * math.pi * (120 * math.exp(-kick_t * 24) + 42) * kick_t) * math.exp(-kick_t * 14) * 0.55
        # Snare on 1 and 3
        snare = 0.0
        if int(beat) % 2 == 1 and kick_t < 0.14:
            snare = rng.uniform(-1, 1) * math.exp(-kick_t * 26) * 0.25
        # Synth arp on 16th notes
        a_idx = int(beat * 4.0) % len(arp_notes)
        afreq = arp_notes[a_idx] * (1.0 if int(beat / 8.0) % 2 == 0 else 1.12246)
        arp_t = (beat * 4.0) % 1.0
        arp = math.sin(2 * math.pi * afreq * t) * math.exp(-arp_t * 5.0) * 0.22
        music.append((bass * 0.34 + kick * 0.42 + snare + arp) * 0.65)
    save_wav(os.path.join(MUSIC_DIR, "cyber_loop.wav"), music, sr)


def main() -> None:
    write_png(os.path.join(ASSETS, "icon_192.png"), 192, 192, render_icon(192, 192))
    write_png(os.path.join(ASSETS, "icon_fg.png"), 432, 432, render_icon(432, 432, fg_only=True))
    write_png(os.path.join(ASSETS, "icon_bg.png"), 432, 432, render_icon(432, 432, bg_only=True))
    write_png(os.path.join(ASSETS, "splash.png"), 640, 360, render_splash(640, 360))
    synth_sfx()
    print("Generated Chrome Protocol icons, splash, SFX, and synthwave loop.")


if __name__ == "__main__":
    main()
