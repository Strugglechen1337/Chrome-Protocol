#!/usr/bin/env python3
"""Generates procedural cyberpunk icons, boot splash, and synth/weapon WAV audio using only Python stdlib."""
import math
import os
import random
import struct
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


def main() -> None:
    write_png(os.path.join(ASSETS, "icon_192.png"), 192, 192, render_icon(192, 192))
    write_png(os.path.join(ASSETS, "icon_fg.png"), 432, 432, render_icon(432, 432, fg_only=True))
    write_png(os.path.join(ASSETS, "icon_bg.png"), 432, 432, render_icon(432, 432, bg_only=True))
    write_png(os.path.join(ASSETS, "splash.png"), 640, 360, render_splash(640, 360))
    print("Generated Chrome Protocol icons and splash.")


if __name__ == "__main__":
    main()
