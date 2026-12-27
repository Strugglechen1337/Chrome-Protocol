"""Bringt die freien Waffenmodelle auf Spielmaße: Lauf nach -Z, Länge und Visierhöhe wie im Spiel, Texturen höchstens 1024.

blender -b --factory-startup -P tools/blender/waffen_aufbereiten.py -- QUELLORDNER ZIELORDNER
Herkunft und Lizenzen der Vorlagen: QUELLEN.md
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

SRC, OUT = sys.argv[sys.argv.index("--") + 1:][:2]
VINISH = '"%s" by vinish.dev (https://vinish.dev/free-3d-models/), CC BY 4.0, modified'
# Ziel: Datei, Länge, vorderes Ende (-Z), Oberkante (Y) in Metern, Urhebervermerk
GUNS = {
    "pistol": ("pistole.glb", 0.30, -0.24, 0.083, "Mint (mint.gg), CC0 1.0"),
    "smg": ("mp.glb", 0.66, -0.43, 0.119, VINISH % "Pulse SMG"),
    "shotgun": ("schrotflinte.glb", 0.875, -0.58, 0.118, VINISH % "Arc Shotgun"),
    "rifle": ("gewehr.glb", 0.92, -0.65, 0.135, VINISH % "Laser Carbine"),
    "plasma": ("Alternativen-Stilset/plasma.glb", 0.9, -0.6, 0.128, VINISH % "Plasma Rifle"),
    "railgun": ("railgun.glb", 1.125, -0.76, 0.147, VINISH % "Railgun"),
    "rocket": ("raketenwerfer.glb", 0.925, -0.6, 0.134, VINISH % "Plasma Launcher"),
    "blade": ("klinge.glb", 0.98, -0.76, 0.09, "Mint (mint.gg), CC0 1.0"),
}
# Weißer Kunststoff wirkt wie Spielzeug: Gehäuse als dunkel eloxiertes Metall
PAINT = {"SciFi_White": ((0.2, 0.215, 0.24), 0.55, 0.4), "SciFi_Grey": ((0.11, 0.12, 0.135), 0.55, 0.42)}
# Leuchtteile in der Schussfarbe der Waffe (scripts/data.gd)
GLOW = {"smg": "38f6ff", "shotgun": "ffb833", "rifle": "44aaff", "plasma": "ff2a85", "railgun": "a6f9ff", "rocket": "ff6b2b"}
DARKEN = {"pistol": 0.65}
TO_BLENDER = Matrix(((1, 0, 0, 0), (0, 0, -1, 0), (0, 1, 0, 0), (0, 0, 0, 1)))

for shape, (file, length, front, top, credit) in GUNS.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, file))
    turn = Matrix.Rotation(-math.pi / 2, 4, "X") if shape == "blade" else Matrix.Rotation(math.pi, 4, "Y")
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    pts = []
    for o in meshes:
        o.data = o.data.copy()
        o.data.transform(TO_BLENDER @ turn @ TO_BLENDER.inverted() @ o.matrix_world)
        pts += [TO_BLENDER.inverted() @ v.co for v in o.data.vertices]
    lo = Vector([min(p[i] for p in pts) for i in range(3)])
    hi = Vector([max(p[i] for p in pts) for i in range(3)])
    s = length / (hi.z - lo.z)
    move = Matrix.Translation((-(lo.x + hi.x) / 2 * s, top - hi.y * s, front - lo.z * s)) @ Matrix.Scale(s, 4)
    for o in meshes:
        o.data.transform(TO_BLENDER @ move @ TO_BLENDER.inverted())
        o.parent = None
        o.matrix_world = Matrix()
    for o in list(bpy.context.scene.objects):
        if o not in meshes:
            bpy.data.objects.remove(o)
    bpy.ops.object.select_all(action="SELECT")
    bpy.context.view_layer.objects.active = meshes[0]
    if len(meshes) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = "w_" + shape
    for m in obj.data.materials:
        if m and m.name in PAINT:
            col, metal, rough = PAINT[m.name]
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for name, val in (("Base Color", (*col, 1)), ("Metallic", metal), ("Roughness", rough)):
                for l in list(b.inputs[name].links):
                    m.node_tree.links.remove(l)
                b.inputs[name].default_value = val
        if m and m.name.startswith("Energy") and shape in GLOW:
            col = [(int(GLOW[shape][i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]
            if m.name.endswith("Core"):
                col = [0.5 + c / 2 for c in col]
            b = next(n for n in m.node_tree.nodes if n.type == "BSDF_PRINCIPLED")
            for name in ("Base Color", "Emission Color"):
                for l in list(b.inputs[name].links):
                    m.node_tree.links.remove(l)
                b.inputs[name].default_value = (*col, 1)
            b.inputs["Emission Strength"].default_value = 1.6
    if shape in DARKEN:
        b = next(n for n in obj.data.materials[0].node_tree.nodes if n.type == "BSDF_PRINCIPLED")
        img = b.inputs["Base Color"].links[0].from_node.image
        px = np.empty(len(img.pixels), dtype=np.float32)
        img.pixels.foreach_get(px)
        px = px.reshape(-1, 4)
        # Nur helle, graue Flächen abdunkeln, Farbakzente behalten
        grey = 1 - np.clip((px[:, :3].max(1) - px[:, :3].min(1)) * 4, 0, 1)
        px[:, :3] *= (1 - grey * (1 - DARKEN[shape]))[:, None]
        img.pixels.foreach_set(px.ravel())
        img.update()
        img.pack()
    for img in bpy.data.images:
        if max(img.size) > 1024:
            img.scale(1024, 1024)
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, f"w_{shape}.glb"), export_format="GLB", export_yup=True,
        export_animations=False, export_image_format="JPEG", export_jpeg_quality=88, export_copyright=credit)
    print("FERTIG", shape, len(obj.data.materials), "Materialien", len(obj.data.loop_triangles) or len(obj.data.polygons))
