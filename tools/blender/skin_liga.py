"""Färbt die Textur der Figur „Crimson Proxy“ zum Liga-Skin um: schwarzer Lack, goldene Kanten und Platten.

blender -b --factory-startup -P tools/blender/skin_liga.py -- assets/textures
"""
import os
import sys

import bpy
import numpy as np

OUT = sys.argv[sys.argv.index("--") + 1]
SIZE = 1024
img = bpy.data.images.load(os.path.abspath(os.path.join(OUT, "runner_skin_4.jpg")))
px = np.empty(SIZE * SIZE * 4, dtype=np.float32)
img.pixels.foreach_get(px)
px = px.reshape(-1, 4)
rgb = px[:, :3]
hi, lo = rgb.max(1), rgb.min(1)
sat = (hi - lo) / np.maximum(hi, 0.02)
red = np.clip((sat - 0.35) * 3.0, 0, 1)[:, None]  # bisher rote Flächen
edge = np.quantile(hi[sat > 0.5], 0.80)  # das hellste Fünftel
gold = np.clip((hi - edge) * 9.0, 0, 1)[:, None] * red  # davon die hellen werden Gold
black = hi[:, None] * np.array([0.20, 0.19, 0.23])
shine = np.clip(hi[:, None] * 2.4, 0, 1) * np.array([1.0, 0.62, 0.16])
out = rgb * (1 - red) * 0.62 + (black * (1 - gold) + shine * gold) * red
new = bpy.data.images.new("runner_skin_8", SIZE, SIZE, alpha=False)
px[:, :3] = np.clip(out, 0, 1)
new.pixels.foreach_set(px.ravel())
new.filepath_raw = os.path.abspath(os.path.join(OUT, "runner_skin_8.jpg"))
new.file_format = "JPEG"
new.save(quality=90)
print("FERTIG", float(red.mean()), float(gold.mean()))
