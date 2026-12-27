"""Baut die Schusswaffen des Spiels als eigene Modelle: Form aus Einzelteilen, danach Abnutzung, Rillen und Schatten in Texturen gebacken.

blender -b --factory-startup -P tools/blender/waffen_bauen.py -- ZIELORDNER [--ansicht BILDORDNER] [Waffe ...]
Ohne Waffennamen: alle. --ansicht rendert nur Vorschaubilder ohne zu backen.
Maße stehen in Zeichnungspunkten der Seitenansicht (Lauf nach links, y nach unten); SCALE rechnet in Meter um.
"""
import math
import os
import random
import sys
import time

import bmesh
import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))

# Grundfarbe (linear), Metall, Rauheit, Farbe blanker Kanten, Stärke der Abnutzung, Körnung
MATS = {
    "metal": ((0.17, 0.178, 0.195), 0.85, 0.4, (0.6, 0.61, 0.63), 1.5, 0.25),
    "steel": ((0.32, 0.325, 0.34), 0.95, 0.3, (0.55, 0.55, 0.56), 0.8, 0.15),
    "shell": ((0.1, 0.106, 0.12), 0.6, 0.46, (0.5, 0.51, 0.54), 1.4, 0.35),
    "poly": ((0.04, 0.043, 0.05), 0.0, 0.58, (0.14, 0.145, 0.155), 0.6, 1.0),
    "rubber": ((0.022, 0.022, 0.024), 0.0, 0.8, (0.05, 0.05, 0.05), 0.4, 1.4),
    "black": ((0.006, 0.006, 0.007), 0.2, 0.7, (0.03, 0.03, 0.03), 0.2, 0.2),
    "paint": ((0.55, 0.3, 0.02), 0.1, 0.5, (0.3, 0.3, 0.3), 1.6, 0.3),
    "copper": ((0.55, 0.23, 0.08), 0.95, 0.3, (0.8, 0.5, 0.3), 0.7, 0.2),
    "glass": ((0.01, 0.02, 0.03), 0.0, 0.06, (0.02, 0.03, 0.04), 0.0, 0.0),
    "glow": None,
    "glow2": None,
}
NAMES = list(MATS)


T0 = time.time()


class Gun:
    """Sammelt Teile je Baugruppe: body, mag (Magazin) und bolt (beweglicher Verschluss)."""

    def __init__(self, name, scale, grip, muzzle, eject, sight, glow, glow2="ff8a2b", tint=(1, 1, 1), paint=None, credit_grip=-0.1):
        self.name, self.s, self.grip = name, scale, grip
        self.gy = credit_grip
        self.points = {"Muzzle": (*muzzle, 0), "Eject": eject, "Sight": (grip[0], sight, 0)}
        self.glow, self.glow2, self.tint, self.paint = glow, glow2, tint, paint
        self.parts = {}
        self.layer = "body"  # Baugruppe, in die alles ohne eigene Angabe wandert

    def at(self, px, py, x=0.0):
        """Zeichnungspunkt -> Blender (x rechts, y nach vorn, z oben); der Griff liegt an fester Stelle."""
        return Vector((x * self.s, (self.grip[0] - px) * self.s, self.gy + (self.grip[1] - py) * self.s))

    def _add(self, mat, part, verts, faces):
        if part == "body":
            part = self.layer
        bm = self.parts.setdefault(part, bmesh.new())
        vs = [bm.verts.new(v) for v in verts]
        new = []
        for f in faces:
            try:
                q = bm.faces.new([vs[i] for i in f])
            except ValueError:
                continue
            q.material_index = NAMES.index(mat)
            new.append(q)
        bmesh.ops.recalc_face_normals(bm, faces=new)

    def P(self, mat, pts, w, x=0.0, b=3.0, holes=(), part="body"):
        """Platte: Umriss in der Seitenansicht, Breite w, Fase b, mit Durchbrüchen."""
        cu = bpy.data.curves.new("p", "CURVE")
        cu.dimensions = "2D"
        cu.fill_mode = "BOTH"
        b = min(b, w * 0.45)
        cu.extrude = max(0.01, w / 2 - b)
        cu.bevel_depth = b
        cu.bevel_resolution = 0
        cu.offset = -b
        for ring in (pts, *holes):
            sp = cu.splines.new("POLY")
            sp.points.add(len(ring) - 1)
            for p, (a, c) in zip(sp.points, ring):
                p.co = (a, -c, 0, 1)
            sp.use_cyclic_u = True
        ob = bpy.data.objects.new("p", cu)
        bpy.context.collection.objects.link(ob)
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        bm = bmesh.new()
        bm.from_mesh(me)
        bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.05)
        bm.verts.index_update()
        self._add(mat, part, [self.at(v.co.x, -v.co.y, x + v.co.z) for v in bm.verts], [[v.index for v in f.verts] for f in bm.faces])
        bm.free()
        bpy.data.objects.remove(ob)
        bpy.data.curves.remove(cu)

    def S(self, mat, pts, xo, t, b=2.0, holes=(), part="body"):
        """Platte auf beiden Seiten, Innenseite bei xo, Dicke t."""
        for q in (-1, 1):
            self.P(mat, pts, t, q * (xo + t / 2), b, holes, part)

    def tube(self, mat, prof, a, u, v, w, n=24, part="body", caps=True):
        """Drehteil um die Achse w ab Punkt a; prof: (Weg, Radius)."""
        vs, fs = [], []
        for d, r in prof:
            for i in range(n):
                k = math.tau * (i + 0.5) / n
                vs.append(a + w * d + (u * math.cos(k) + v * math.sin(k)) * r)
        for j in range(len(prof) - 1):
            for i in range(n):
                o = (i + 1) % n
                fs.append((j * n + i, j * n + o, (j + 1) * n + o, (j + 1) * n + i))
        if caps:
            fs += [tuple(range(n)), tuple(range((len(prof) - 1) * n, len(prof) * n))]
        self._add(mat, part, vs, fs)

    def L(self, mat, prof, py, x=0.0, n=24, part="body"):
        """Drehteil entlang des Laufs: prof = (px, Radius)."""
        s = self.s
        self.tube(mat, [((prof[0][0] - p) * s, r * s) for p, r in prof], self.at(prof[0][0], py, x), Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0)), n, part)

    def V(self, mat, px, prof, x=0.0, n=20, part="body"):
        """Drehteil senkrecht: prof = (py, Radius)."""
        s = self.s
        self.tube(mat, [((prof[0][0] - p) * s, r * s) for p, r in prof], self.at(px, prof[0][0], x), Vector((1, 0, 0)), Vector((0, 1, 0)), Vector((0, 0, 1)), n, part)

    def K(self, mat, px, py, prof, n=20, part="body", sides=(-1, 1)):
        """Knopf seitlich: prof = (Abstand von der Mitte, Radius)."""
        s = self.s
        for q in sides:
            self.tube(mat, [((d - prof[0][0]) * s, r * s) for d, r in prof], self.at(px, py, q * prof[0][0]), Vector((0, 1, 0)), Vector((0, 0, 1)), Vector((q, 0, 0)), n, part)

    def bolts(self, xo, r, *pts, part="body"):
        for px, py in pts:
            self.K("steel", px, py, [(xo - 1, r), (xo + r * 0.35, r), (xo + r * 0.55, r * 0.8)], 12, part)
            self.K("black", px, py, [(xo, r * 0.45), (xo + r * 0.62, r * 0.45)], 6, part)

    def rail(self, xa, xb, top, w=34, h=12, pitch=17, up=1):
        """Montageschiene; up=-1 zeigt nach unten."""
        self.P("metal", R(xa, top + up * h * 0.55, xb, top + up * h * 1.6), w * 0.72, b=1)
        x = xa
        while x + pitch * 0.62 <= xb:
            self.P("metal", R(x, top, x + pitch * 0.62, top + up * h * 0.75), w, b=1.6)
            x += pitch

    def cable(self, mat, pts, r):
        """Kabel durch Punkte (px, py, x)."""
        cu = bpy.data.curves.new("k", "CURVE")
        cu.dimensions = "3D"
        cu.bevel_depth = r * self.s
        cu.bevel_resolution = 2
        cu.resolution_u = 6
        sp = cu.splines.new("NURBS")
        sp.points.add(len(pts) - 1)
        for p, q in zip(sp.points, pts):
            p.co = (*self.at(*q), 1)
        sp.use_endpoint_u = True
        sp.order_u = 3
        ob = bpy.data.objects.new("k", cu)
        bpy.context.collection.objects.link(ob)
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        self._add(mat, "body", [v.co.copy() for v in me.vertices], [list(p.vertices) for p in me.polygons])
        bpy.data.objects.remove(ob)
        bpy.data.curves.remove(cu)

    def text(self, mat, txt, px, py, size, xo):
        """Beschriftung auf beiden Seiten."""
        cu = bpy.data.curves.new("t", "FONT")
        cu.body = txt
        cu.size = size
        cu.extrude = 0.6
        cu.resolution_u = 2
        ob = bpy.data.objects.new("t", cu)
        bpy.context.collection.objects.link(ob)
        me = ob.evaluated_get(bpy.context.evaluated_depsgraph_get()).to_mesh()
        wide = max(v.co.x for v in me.vertices)
        for q in (-1, 1):
            self._add(mat, "body", [self.at(px + (v.co.x if q < 0 else wide - v.co.x), py - v.co.y, q * (xo + v.co.z)) for v in me.vertices], [list(p.vertices) for p in me.polygons])
        bpy.data.objects.remove(ob)
        bpy.data.curves.remove(cu)

    def stripes(self, x, y, n, xo, w=9, h=24, gap=19, mat="paint"):
        for i in range(n):
            a = x + i * gap
            self.S(mat, [(a + h * 0.6, y), (a + h * 0.6 + w, y), (a + w, y + h), (a, y + h)], xo - 0.5, 1.4, 0.3)


def R(x0, y0, x1, y1, c=0.0):
    """Rechteck, Ecken um c gebrochen."""
    x0, x1, y0, y1 = min(x0, x1), max(x0, x1), min(y0, y1), max(y0, y1)
    if c <= 0:
        return [(x0, y0), (x1, y0), (x1, y1), (x0, y1)]
    return [(x0 + c, y0), (x1 - c, y0), (x1, y0 + c), (x1, y1 - c), (x1 - c, y1), (x0 + c, y1), (x0, y1 - c), (x0, y0 + c)]


def slot(x, y, w, h, lean=0.0):
    """Schräger Schlitz um (x, y)."""
    c = min(w, h) * 0.3
    return [(px + lean * (py - y) / h, py) for px, py in R(x - w / 2, y - h / 2, x + w / 2, y + h / 2, c)]


def flip(pts, axis):
    return [(a, 2 * axis - b) for a, b in pts]


# ---------------------------------------------------------------- Backen und Ausgabe

def rgb(h):
    return [(int(h[i:i + 2], 16) / 255) ** 2.2 for i in (0, 2, 4)]


def make_material(name, gun, mode):
    """mode: farbe | orm | normal (zum Backen), ansicht (Vorschau), fertig (nur Platzhalter)."""
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    nt.nodes.clear()
    N = nt.nodes.new
    out = N("ShaderNodeOutputMaterial")
    if MATS[name] is None:
        col = rgb(gun.glow if name == "glow" else gun.glow2)
        e = N("ShaderNodeEmission")
        e.inputs[0].default_value = (*col, 1)
        e.inputs[1].default_value = 3.0
        nt.links.new(e.outputs[0], out.inputs[0])
        return m
    base, metal, rough, edge, wear, grain = MATS[name]
    if name in ("metal", "shell", "steel"):
        base = [a * b for a, b in zip(base, gun.tint)]
    if name == "paint":
        base = [c * 0.75 for c in rgb(gun.paint or gun.glow2)]
    s = gun.s

    def math_(op, a, b=None, clamp=False):
        n = N("ShaderNodeMath")
        n.operation = op
        n.use_clamp = clamp
        for i, v in enumerate((a, b)):
            if v is None:
                continue
            if isinstance(v, (int, float)):
                n.inputs[i].default_value = v
            else:
                nt.links.new(v, n.inputs[i])
        return n.outputs[0]

    def noise(scale, detail=4.0, rough_=0.6):
        n = N("ShaderNodeTexNoise")
        n.inputs["Scale"].default_value = scale
        n.inputs["Detail"].default_value = detail
        n.inputs["Roughness"].default_value = rough_
        nt.links.new(co.outputs["Object"], n.inputs["Vector"])
        return n.outputs[0]

    def mix(f, a, b, kind="MIX"):
        n = N("ShaderNodeMix")
        n.data_type = "RGBA"
        n.blend_type = kind
        for sock, v in ((n.inputs[0], f), (n.inputs[6], a), (n.inputs[7], b)):
            if hasattr(v, "links"):
                nt.links.new(v, sock)
            elif isinstance(v, (int, float)):
                sock.default_value = v
            else:
                sock.default_value = (*v, 1)
        return n.outputs[2]

    co = N("ShaderNodeTexCoord")
    geo = N("ShaderNodeNewGeometry")
    bev = N("ShaderNodeBevel")
    bev.samples = 6
    bev.inputs["Radius"].default_value = 3.2 * s
    if mode in ("normal", "ansicht"):
        bump = N("ShaderNodeBump")
        bump.inputs["Strength"].default_value = min(1.0, 0.16 * grain + 0.02)
        bump.inputs["Distance"].default_value = 0.0008
        nt.links.new(noise(900 if grain < 0.9 else 620, 2.0), bump.inputs["Height"])
        nt.links.new(bev.outputs[0], bump.inputs["Normal"])
    dot = N("ShaderNodeVectorMath")
    dot.operation = "DOT_PRODUCT"
    nt.links.new(bev.outputs[0], dot.inputs[0])
    nt.links.new(geo.outputs["Normal"], dot.inputs[1])
    ao = N("ShaderNodeAmbientOcclusion")
    ao.samples = 12
    ao.inputs["Distance"].default_value = 0.035
    occ = ao.outputs["AO"]
    sharp = math_("MULTIPLY", math_("SUBTRACT", 1.0, dot.outputs["Value"]), 14.0, True)
    # Kanten nur dort blank, wo sie frei liegen; Flecken und Kratzer unterbrechen sie
    spots = math_("MULTIPLY", math_("SUBTRACT", noise(70, 6, 0.7), 0.36), 3.2, True)
    worn = math_("MULTIPLY", math_("MULTIPLY", sharp, spots), math_("MULTIPLY", math_("POWER", occ, 1.5), wear), True)
    scratch = math_("MULTIPLY", math_("SUBTRACT", noise(260, 8, 0.8), 0.7), 5.0 * wear * (0.35 if metal > 0.4 else 0.12), True)
    worn = math_("MAXIMUM", worn, scratch)
    tone = math_("ADD", math_("MULTIPLY", noise(26, 5), 0.7), 0.62)
    col = mix(1.0, mix(0.0, base, base), N_rgb(nt, tone), "MULTIPLY")
    col = mix(worn, col, edge)
    dirt = math_("ADD", math_("MULTIPLY", math_("POWER", occ, 1.6), 0.8), 0.2)
    col = mix(1.0, col, N_rgb(nt, dirt), "MULTIPLY")
    rgh = math_("ADD", math_("SUBTRACT", rough, math_("MULTIPLY", worn, 0.14)), math_("MULTIPLY", math_("SUBTRACT", noise(48, 5), 0.5), 0.34), True)
    met = math_("MAXIMUM", metal, math_("MULTIPLY", worn, 0.9 if name != "rubber" and name != "poly" else 0.1))
    if mode == "farbe" or mode == "orm":
        e = N("ShaderNodeEmission")
        if mode == "farbe":
            nt.links.new(col, e.inputs[0])
        else:
            c = N("ShaderNodeCombineColor")
            for i, v in enumerate((occ, rgh, met)):
                if isinstance(v, float):
                    c.inputs[i].default_value = v
                else:
                    nt.links.new(v, c.inputs[i])
            nt.links.new(c.outputs[0], e.inputs[0])
        nt.links.new(e.outputs[0], out.inputs[0])
    else:
        b = N("ShaderNodeBsdfPrincipled")
        nt.links.new(col, b.inputs["Base Color"])
        nt.links.new(rgh, b.inputs["Roughness"])
        nt.links.new(met, b.inputs["Metallic"])
        nt.links.new(bump.outputs[0], b.inputs["Normal"])
        nt.links.new(b.outputs[0], out.inputs[0])
    return m


def N_rgb(nt, v):
    c = nt.nodes.new("ShaderNodeCombineColor")
    for i in range(3):
        nt.links.new(v, c.inputs[i])
    return c.outputs[0]


def dress(o, mats):
    """Materialien austauschen; clear() setzt die Zuordnung der Flächen zurück, deshalb merken."""
    idx = [0] * len(o.data.polygons)
    o.data.polygons.foreach_get("material_index", idx)
    o.data.materials.clear()
    for m in mats:
        o.data.materials.append(m)
    o.data.polygons.foreach_set("material_index", idx)


def drop_hidden(obs):
    """Flächen, die vollständig im Inneren stecken, kosten nur Texturplatz."""
    trees = []
    for o in obs:
        bm = bmesh.new()
        bm.from_mesh(o.data)
        trees.append(BVHTree.FromBMesh(bm))
        bm.free()
    rnd = random.Random(1)
    dirs = []
    while len(dirs) < 26:
        v = Vector((rnd.uniform(-1, 1), rnd.uniform(-1, 1), rnd.uniform(-1, 1)))
        if 0.2 < v.length < 1:
            dirs.append(v.normalized())
    for o in obs:
        # Magazin und Verschluss bewegen sich, deshalb prüft sich jede Baugruppe nur gegen sich selbst
        test = [trees[obs.index(o)]]
        bm = bmesh.new()
        bm.from_mesh(o.data)
        dead = []
        for f in bm.faces:
            n = f.normal
            c = f.calc_center_median()
            free = False
            for p in [c] + [c.lerp(v.co, 0.85) for v in f.verts][:8]:
                p = p + n * 0.00005
                for d in dirs:
                    if d.dot(n) < 0.08:
                        continue
                    if all(t.ray_cast(p, d, 0.6)[0] is None for t in test):
                        free = True
                        break
                if free:
                    break
            if not free:
                dead.append(f)
        bmesh.ops.delete(bm, geom=dead, context="FACES")
        bm.to_mesh(o.data)
        bm.free()


def assemble(gun):
    obs = []
    for part, bm in gun.parts.items():
        bmesh.ops.triangulate(bm, faces=[f for f in bm.faces if len(f.verts) > 4])
        me = bpy.data.meshes.new(part)
        for n in NAMES:
            me.materials.append(None)
        bm.to_mesh(me)
        bm.free()
        o = bpy.data.objects.new(part, me)
        bpy.context.collection.objects.link(o)
        obs.append(o)
    obs.sort(key=lambda o: o.name)
    drop_hidden(obs)
    for o in obs:
        o.data.polygons.foreach_set("use_smooth", [True] * len(o.data.polygons))
        o.data.set_sharp_from_angle(angle=math.radians(32))
    return obs


def bake(gun, obs, out, size=int(os.environ.get("GROESSE", 2048))):
    sc = bpy.context.scene
    sc.render.engine = "CYCLES"
    sc.cycles.device = "CPU"  # Kanten- und Schattenknoten rechnet die CPU hier deutlich schneller als eine ältere Grafikkarte
    sc.cycles.use_denoising = False
    sc.cycles.use_adaptive_sampling = False
    sc.cycles.max_bounces = 0
    for o in obs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = obs[0]
    bpy.ops.object.mode_set(mode="EDIT")
    bpy.ops.mesh.select_all(action="SELECT")
    bpy.ops.uv.smart_project(angle_limit=math.radians(60), island_margin=0.0018, area_weight=0.0, correct_aspect=True)
    print("ZERLEGT", round(time.time() - T0), "s", flush=True)
    bpy.ops.uv.select_all(action="SELECT")
    bpy.ops.uv.pack_islands(margin=0.0014, rotate=True, rotate_method="AXIS_ALIGNED", shape_method="AABB")
    bpy.ops.object.mode_set(mode="OBJECT")
    print("UV", round(time.time() - T0), "s", flush=True)
    images = {}
    for mode, px, samples in (("farbe", size, 8), ("orm", size // 2, 12), ("normal", size, 6)):
        img = bpy.data.images.new(f"{gun.name}_{mode}", px, px, alpha=False, float_buffer=False)
        if mode != "farbe":
            img.colorspace_settings.name = "Non-Color"
        images[mode] = img
        mats = [make_material(n, gun, mode) for n in NAMES]
        for m in mats:
            t = m.node_tree.nodes.new("ShaderNodeTexImage")
            t.image = img
            m.node_tree.nodes.active = t
        for o in obs:
            dress(o, mats)
        sc.cycles.samples = samples
        sc.render.bake.margin = 6
        bpy.ops.object.bake(type="NORMAL" if mode == "normal" else "EMIT", use_clear=True)
        print("GEBACKEN", mode, sc.cycles.device, round(time.time() - T0), "s", flush=True)
    # Fertige Materialien: eins mit Texturen, zwei leuchtende
    done = []
    m = bpy.data.materials.new("Waffe")
    m.use_nodes = True
    nt = m.node_tree
    b = next(n for n in nt.nodes if n.type == "BSDF_PRINCIPLED")
    for mode, img in images.items():
        img.file_format = "PNG"
        img.pack()
        t = nt.nodes.new("ShaderNodeTexImage")
        t.image = img
        if mode == "farbe":
            nt.links.new(t.outputs[0], b.inputs["Base Color"])
        elif mode == "orm":
            sep = nt.nodes.new("ShaderNodeSeparateColor")
            nt.links.new(t.outputs[0], sep.inputs[0])
            nt.links.new(sep.outputs[1], b.inputs["Roughness"])
            nt.links.new(sep.outputs[2], b.inputs["Metallic"])
        else:
            nm = nt.nodes.new("ShaderNodeNormalMap")
            nt.links.new(t.outputs[0], nm.inputs["Color"])
            nt.links.new(nm.outputs[0], b.inputs["Normal"])
    done.append(m)
    for n, h in (("Glow", gun.glow), ("Glow2", gun.glow2)):
        g = bpy.data.materials.new(n)
        g.use_nodes = True
        p = next(q for q in g.node_tree.nodes if q.type == "BSDF_PRINCIPLED")
        p.inputs["Base Color"].default_value = (*[c * 0.4 for c in rgb(h)], 1)
        p.inputs["Emission Color"].default_value = (*rgb(h), 1)
        p.inputs["Emission Strength"].default_value = 1.0
        done.append(g)
    for o in obs:
        idx = [0] * len(o.data.polygons)
        o.data.polygons.foreach_get("material_index", idx)
        o.data.materials.clear()
        for q in done:
            o.data.materials.append(q)
        o.data.polygons.foreach_set("material_index", [max(0, i - NAMES.index("glow") + 1) for i in idx])
    for n, (px, py, x) in gun.points.items():
        e = bpy.data.objects.new(n, None)
        e.location = gun.at(px, py, x)
        bpy.context.collection.objects.link(e)
        e.select_set(True)
    bpy.ops.export_scene.gltf(filepath=os.path.join(out, f"w_{gun.name}.glb"), export_format="GLB", export_yup=True, use_selection=True,
        export_animations=False, export_image_format="JPEG", export_jpeg_quality=90, export_copyright="Chrome Protocol, eigenes Modell")


def view(gun, obs, folder):
    sc = bpy.context.scene
    mats = [make_material(n, gun, "ansicht") for n in NAMES]
    for o in obs:
        dress(o, mats)
    sc.render.engine = "CYCLES"
    sc.cycles.samples = 24
    sc.cycles.use_denoising = True
    try:
        p = bpy.context.preferences.addons["cycles"].preferences
        p.compute_device_type = "CUDA"
        p.get_devices()
        for d in p.devices:
            d.use = d.type == "CUDA"
        sc.cycles.device = "GPU"
    except TypeError:
        pass
    sc.view_settings.view_transform = "AgX"
    w = bpy.data.worlds.new("w")
    w.use_nodes = True
    w.node_tree.nodes["Background"].inputs[0].default_value = (0.05, 0.06, 0.09, 1)
    w.node_tree.nodes["Background"].inputs[1].default_value = 1.2
    sc.world = w
    pts = [v.co for o in obs for v in o.data.vertices]
    mid = Vector([(min(p[i] for p in pts) + max(p[i] for p in pts)) / 2 for i in range(3)])
    span = max(p.y for p in pts) - min(p.y for p in pts)
    for loc, e, sz, c in (((-1.2, 0.6, 1.3), 30, 0.8, (1, 0.95, 0.9)), ((-0.6, -1.4, 0.5), 14, 0.5, (0.5, 0.75, 1)), ((1.2, 0.2, 0.9), 22, 0.4, (1, 0.35, 0.6))):
        l = bpy.data.lights.new("l", "AREA")
        l.energy, l.size, l.color = e, sz, c
        lo = bpy.data.objects.new("l", l)
        lo.location = mid + Vector(loc)
        lo.rotation_euler = (-Vector(loc)).to_track_quat("-Z", "Y").to_euler()
        bpy.context.collection.objects.link(lo)
    cam = bpy.data.objects.new("c", bpy.data.cameras.new("c"))
    bpy.context.collection.objects.link(cam)
    sc.camera = cam
    for tag, d, lens, res in (("seite", Vector((-1, 0, 0.12)), 0, (1400, 560)), ("ego", None, 0, (900, 560))):
        sc.render.resolution_x, sc.render.resolution_y = res
        if d:
            cam.data.type = "ORTHO"
            cam.data.ortho_scale = max(span * 1.06, 2.55 * (max(p.z for p in pts) - min(p.z for p in pts)))
            cam.location = mid + d.normalized() * 3
            cam.rotation_euler = (-d).to_track_quat("-Z", "Y").to_euler()
        else:
            cam.data.type = "PERSP"
            cam.data.angle = math.radians(80)
            cam.location = Vector((-0.17, -0.36, 0.17))
            cam.data.clip_start = 0.02
            cam.rotation_euler = Vector((0, 1, -0.06)).to_track_quat("-Z", "Y").to_euler()
        sc.render.filepath = os.path.join(folder, f"{gun.name}_{tag}.png")
        bpy.ops.render.render(write_still=True)


if __name__ == "__main__":
    from waffen_formen import GUNS

    args = sys.argv[sys.argv.index("--") + 1:]
    out = args.pop(0)
    folder = None
    if "--ansicht" in args:
        i = args.index("--ansicht")
        folder = args[i + 1]
        del args[i:i + 2]
    for name in args or list(GUNS):
        bpy.ops.wm.read_factory_settings(use_empty=True)
        gun = GUNS[name]()
        obs = assemble(gun)
        print("TEILE", name, {o.name: sum(len(p.vertices) - 2 for p in o.data.polygons) for o in obs}, flush=True)
        if folder:
            view(gun, obs, folder)
        else:
            bake(gun, obs, out)
        print("FERTIG", name, flush=True)
