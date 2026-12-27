#!/usr/bin/env python3
"""Copies CC0 Poly Haven PBR textures & night HDRI from local DevCache and generates
realistic cyberpunk skyscraper window facades & weathered holographic billboard textures."""
import os
import shutil
import struct
import zlib
import numpy as np

ROOT = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
TEX_DIR = os.path.join(ROOT, "assets", "textures")
PH = r"D:\DevCache\assets\polyhaven"
os.makedirs(TEX_DIR, exist_ok=True)


def write_png(path: str, arr: np.ndarray) -> None:
    a = (np.clip(arr, 0.0, 1.0) * 255.0 + 0.5).astype(np.uint8)
    h, w, c = a.shape
    rows = a.reshape(h, -1)
    diff = np.vstack([rows[:1], (rows[1:].astype(np.int16) - rows[:-1].astype(np.int16)) & 255]).astype(np.uint8)
    raw = np.hstack([np.full((h, 1), 2, np.uint8), diff]).tobytes()
    ctype = {3: 2, 4: 6}[c]

    def chunk(tag: bytes, data: bytes) -> bytes:
        return struct.pack(">I", len(data)) + tag + data + struct.pack(">I", zlib.crc32(tag + data) & 0xFFFFFFFF)

    with open(path, "wb") as f:
        f.write(
            b"\x89PNG\r\n\x1a\n"
            + chunk(b"IHDR", struct.pack(">IIBBBBB", w, h, 8, ctype, 0, 0, 0))
            + chunk(b"IDAT", zlib.compress(raw, 9))
            + chunk(b"IEND", b"")
        )


def copy_polyhaven() -> None:
    mats = [
        ("asphalt_04", "asphalt"),
        ("concrete_floor_worn_001", "concrete_floor"),
        ("concrete_wall_003", "concrete_wall"),
        ("metal_plate_02", "metal_plate"),
        ("corrugated_iron_02", "corrugated"),
        ("container_side", "container"),
    ]
    for src_name, dst_name in mats:
        for suf_src, suf_dst in [("diffuse", "albedo"), ("nor_gl", "normal"), ("arm", "arm")]:
            src = os.path.join(PH, src_name, f"{src_name}_{suf_src}.jpg")
            dst = os.path.join(TEX_DIR, f"{dst_name}_{suf_dst}.jpg")
            if os.path.exists(src):
                shutil.copy2(src, dst)
    hdr_src = os.path.join(PH, "rogland_moonlit_night", "rogland_moonlit_night.hdr")
    if os.path.exists(hdr_src):
        shutil.copy2(hdr_src, os.path.join(TEX_DIR, "night_sky.hdr"))
    print("Copied Poly Haven CC0 PBR textures and night HDRI.")


def make_skyline_facade() -> None:
    """Realistic 512x1024 cyberpunk skyscraper glass & concrete curtain-wall facade + emission mask."""
    w, h = 512, 1024
    rng = np.random.default_rng(2077)
    albedo = np.full((h, w, 3), [0.055, 0.062, 0.075], dtype=np.float32)
    emis = np.zeros((h, w, 3), dtype=np.float32)

    cols, rows = 16, 48
    cw, rh = w // cols, h // rows
    # Subtle structural mullions & concrete spandrels
    for r in range(rows):
        y0, y1 = r * rh, (r + 1) * rh
        albedo[y0 : y0 + 5, :] = [0.09, 0.10, 0.12]
        floor_on = rng.random() < 0.42
        floor_tint = rng.choice([0, 1, 2, 3], p=[0.48, 0.24, 0.18, 0.10])
        pal = [
            np.array([1.0, 0.86, 0.65]),  # warm office tungsten
            np.array([0.62, 0.88, 1.0]),  # cool fluorescent cyan
            np.array([1.0, 0.36, 0.56]),  # cyberpunk neon magenta room
            np.array([0.35, 0.96, 0.78]), # server green-cyan
        ]
        for c in range(cols):
            x0, x1 = c * cw, (c + 1) * cw
            albedo[y0:y1, x0 : x0 + 3] = [0.03, 0.035, 0.045]
            # Window glass pane
            albedo[y0 + 6 : y1 - 2, x0 + 4 : x1 - 2] = [0.035, 0.05, 0.07]
            if (floor_on and rng.random() < 0.68) or rng.random() < 0.12:
                bri = rng.uniform(0.35, 1.0)
                col_c = pal[floor_tint] * bri
                # Blinds / interior gradient inside window
                pane_h = (y1 - 2) - (y0 + 6)
                grad = np.linspace(0.65, 1.0, pane_h)[:, None, None]
                emis[y0 + 6 : y1 - 2, x0 + 4 : x1 - 2] = col_c * grad
                if rng.random() < 0.35:
                    # Partial blinds closed on top half
                    emis[y0 + 6 : y0 + 6 + pane_h // 2, x0 + 4 : x1 - 2] *= 0.25

    write_png(os.path.join(TEX_DIR, "skyline_albedo.png"), albedo)
    write_png(os.path.join(TEX_DIR, "skyline_emis.png"), emis)
    print("Generated realistic skyscraper facade textures.")


def make_billboard(filename: str, primary: tuple, secondary: tuple, style: int) -> None:
    """High-contrast weathered cyberpunk neon billboard texture with LED dot matrix & geometric graphics."""
    w, h = 512, 256
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u, v = x / w, y / h
    img = np.full((h, w, 3), [0.02, 0.028, 0.045], dtype=np.float32)
    c1 = np.array(primary, dtype=np.float32)
    c2 = np.array(secondary, dtype=np.float32)

    # Diagonal cyber stripes / tech backdrop
    stripe = ((u * 8.0 + v * 2.0) % 1.0) < 0.06
    img[stripe] += c1 * 0.14

    # Outer border frame
    frame = (x < 10) | (x > w - 11) | (y < 10) | (y > h - 11)
    img[frame] = c1 * 0.9

    if style == 0:
        # CHROME // OS corporate ad: glowing geometric emblem on left + bold data bars on right
        dx, dy = (x - 120.0) / 72.0, (y - 128.0) / 72.0
        r = np.hypot(dx, dy)
        hex_d = np.maximum(np.abs(dx) * 0.866 + np.abs(dy) * 0.5, np.abs(dy))
        img[(np.abs(hex_d - 0.82) < 0.09)] = c1
        img[(np.abs(r - 0.42) < 0.08)] = c2
        img[(r < 0.16)] = c1
        # Stylized bold typographic blocks (readable cyber logo silhouette)
        img[56:88, 224:468] = c1 * 0.95
        img[64:80, 236:456] *= 0.12
        img[64:80, 236:380] = c1
        img[106:134, 224:436] = c2 * 0.95
        for i in range(6):
            bx = 224 + i * 40
            bh = 24 + (i * 19) % 44
            img[208 - bh : 208, bx : bx + 26] = c1 if i % 2 == 0 else c2
    elif style == 1:
        # KINETIK ARMS / DANGER SECTOR holographic warning sign
        # Hazard chevron top & bottom
        chev = (((x + y) // 24) % 2 == 0) & ((y > 14) & (y < 36) | (y > h - 36) & (y < h - 14))
        img[chev] = c2 * 0.92
        # Central targeting reticle
        dx, dy = (x - 256.0) / 68.0, (y - 128.0) / 68.0
        r = np.hypot(dx, dy)
        img[(np.abs(r - 0.85) < 0.07)] = c1
        img[(np.abs(r - 0.45) < 0.05)] = c2
        cross = ((np.abs(dx) < 0.06) & (np.abs(dy) < 1.15) & (np.abs(dy) > 0.25)) | (
            (np.abs(dy) < 0.06) & (np.abs(dx) < 1.15) & (np.abs(dx) > 0.25)
        )
        img[cross] = c1
        # Side telemetry bars
        for i in range(5):
            yy = 66 + i * 26
            img[yy : yy + 14, 34 : 136 - i * 12] = c1 * 0.85
            img[yy : yy + 14, 376 + i * 12 : 478] = c2 * 0.85
    else:
        # DATA CORE // NEURAL LINK schematic
        dx, dy = (x - 138.0) / 76.0, (y - 128.0) / 76.0
        r = np.hypot(dx, dy)
        img[(np.abs(r - 0.78) < 0.06) | (np.abs(r - 0.52) < 0.05) | (np.abs(r - 0.26) < 0.05)] = c1
        wave_y = 128.0 + np.sin(u * 26.0) * 34.0 * np.exp(-((u - 0.68) * 3.0) ** 2)
        img[(x > 225) & (x < 476) & (np.abs(y - wave_y) < 5.0)] = c2
        img[48:64, 225:460] = c1
        img[192:208, 225:410] = c2

    # Realistic LED display scanline + pixel grid + slight weathering vignette
    scan = 0.78 + 0.22 * ((y.astype(int) % 4) != 0)
    pix = 0.86 + 0.14 * ((x.astype(int) % 4) != 0)
    vig = 1.0 - 0.25 * ((u - 0.5) ** 2 + (v - 0.5) ** 2)
    img *= (scan * pix * vig)[:, :, None]
    write_png(os.path.join(TEX_DIR, filename), img)


def main() -> None:
    copy_polyhaven()
    make_skyline_facade()
    make_billboard("billboard_0.png", (0.0, 0.92, 1.0), (1.0, 0.16, 0.52), 0)
    make_billboard("billboard_1.png", (1.0, 0.68, 0.12), (1.0, 0.18, 0.34), 1)
    make_billboard("billboard_2.png", (0.18, 1.0, 0.65), (0.0, 0.82, 1.0), 2)
    print("All realistic PBR & cyberpunk display textures ready.")


if __name__ == "__main__":
    main()
