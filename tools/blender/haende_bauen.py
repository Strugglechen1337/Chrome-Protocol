"""Baut für jede Waffe zwei Roboterhände, deren Finger sich wirklich um Griff und Vorderschaft schließen.

blender -b --factory-startup -P tools/blender/haende_bauen.py -- assets/models [ausgabe.glb] [waffe,waffe]
Die Finger krümmen sich, bis sie die Waffe berühren; Zeigefinger und Daumen suchen Abzug und Auflage selbst.
Ergebnis arms.glb: R_<waffe>, L_<waffe>, F_<waffe> (Zeigefinger am Abzug, dreht um sein Grundgelenk).
Ursprung ist der Ursprung der Waffe. Farbe Rot = Verschattung. Materialien: panzer, gummi, stahl, licht.
"""
import math
import os
import random
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector
from mathutils.bvhtree import BVHTree

ARGS = sys.argv[sys.argv.index("--") + 1:]
SRC = ARGS[0]
OUT = ARGS[1] if len(ARGS) > 1 else os.path.join(SRC, "arms.glb")
V = Vector
MATS = ["panzer", "gummi", "stahl", "licht"]

# Blender-Achsen: x rechts, y vorn, z hoch. grip = Griffachse von oben nach unten, trigger = Abzug
# fore: ("griff", oben, unten) umschließt einen Vordergriff, ("schale", Punkt, Kippwinkel) stützt den Schaft von links unten
GUNS = {
    "pistol": dict(grip=((0.012, -0.028), (-0.008, -0.142)), trigger=(0.071, -0.055), fore=("beide",)),
    "smg": dict(grip=((0.010, -0.050), (-0.012, -0.165)), trigger=(0.061, -0.060), fore=("griff", (0.186, -0.060), (0.152, -0.150))),
    "shotgun": dict(grip=((0.004, -0.050), (-0.032, -0.165)), trigger=(0.067, -0.056), fore=("schale", (0.405, -0.016), 50)),
    "rifle": dict(grip=((0.010, -0.050), (-0.026, -0.148)), trigger=(0.072, -0.054), fore=("schale", (0.415, 0.026), 60)),
    "plasma": dict(grip=((0.004, -0.045), (-0.036, -0.160)), trigger=(0.056, -0.046), fore=("schale", (0.310, -0.005), 52)),
    "revolver": dict(grip=((0.012, -0.028), (-0.014, -0.142)), trigger=(0.066, -0.055), fore=("beide",)),
    "mg": dict(grip=((0.010, -0.050), (-0.026, -0.148)), trigger=(0.072, -0.055), fore=("griff", (0.349, -0.032), (0.333, -0.132))),
    "sniper": dict(grip=((0.006, -0.045), (-0.016, -0.145)), trigger=(0.066, -0.052), fore=("schale", (0.370, -0.010), 52)),
    "railgun": dict(grip=((-0.004, -0.050), (-0.040, -0.165)), trigger=(0.046, -0.046), fore=("schale", (0.350, 0.020), 56)),
    "rocket": dict(grip=((0.000, -0.050), (-0.038, -0.160)), trigger=(0.044, -0.046), fore=("griff", (0.430, -0.022), (0.430, -0.122))),
    "blade": dict(grip=((-0.050, 0.0), (-0.170, 0.0)), trigger=None, fore=None),
}
ELBOW = {"R": V((0.34, -0.74, -0.58)).normalized(), "L": V((-0.42, -0.52, -0.74)).normalized()}

FINGERS = [  # Lage quer (zum Zeigefinger hin positiv), Lage längs, Glieder, Dicke
    (0.0325, 0.090, (0.043, 0.028, 0.023), 0.0098),
    (0.0110, 0.094, (0.047, 0.031, 0.024), 0.0102),
    (-0.0105, 0.090, (0.043, 0.029, 0.023), 0.0098),
    (-0.0310, 0.081, (0.034, 0.023, 0.021), 0.0088),
]
THUMB = ((0.026, 0.026), (0.040, 0.032, 0.026), 0.0112)
PALM_T = 0.0135  # halbe Dicke der Hand


class Mesh:
    def __init__(self):
        self.v, self.f, self.m = [], [], []

    def add(self, verts, faces, mat):
        n = len(self.v)
        self.v += [V(p) for p in verts]
        self.f += [[i + n for i in f] for f in faces]
        self.m += [MATS.index(mat)] * len(faces)

    def loft(self, frame, rings, mat, n=16, power=3.2):
        """Querschnitte entlang der z-Achse des Rahmens: (Höhe, halbe Breite, halbe Dicke, Versatz in Dicke)."""
        verts, faces = [], []
        for z, a, b, *o in rings:
            for i in range(n):
                t = 2 * math.pi * (i + 0.5) / n
                c, s = math.cos(t), math.sin(t)
                r = (abs(c) ** power + abs(s) ** power) ** (-1 / power)
                verts.append(frame @ V((a * r * c, b * r * s + (o[0] if o else 0.0), z)))
        for k in range(len(rings) - 1):
            for i in range(n):
                j = (i + 1) % n
                faces.append([k * n + i, k * n + j, (k + 1) * n + j, (k + 1) * n + i])
        faces.append(list(range(n))[::-1])
        faces.append([len(verts) - n + i for i in range(n)])
        self.add(verts, faces, mat)

    def block(self, frame, z0, z1, a, b, o, r, mat, taper=1.0, n=16, power=5.0):
        """Kantiger Klotz mit gefasten Enden."""
        self.loft(frame, [(z0, a - r, b - r, o), (z0 + r * 0.35, a - r * 0.3, b - r * 0.3, o), (z0 + r, a, b, o),
            (z1 - r, a * taper, b * taper, o), (z1 - r * 0.35, a * taper - r * 0.3, b * taper - r * 0.3, o), (z1, a * taper - r, b * taper - r, o)], mat, n, power)

    def pin(self, frame, half, r, mat, n=14):
        """Gelenkbolzen quer zum Finger (x-Achse des Rahmens)."""
        turn = frame @ Matrix.Rotation(math.pi / 2, 4, "Y")
        c = 0.0012
        self.loft(turn, [(-half, r - c, r - c), (-half + c, r, r), (half - c, r, r), (half, r - c, r - c)], mat, n, 2.0)

    def make(self, name, origin=None):
        me = bpy.data.meshes.new(name)
        o = origin or V((0, 0, 0))
        me.from_pydata([p - o for p in self.v], [], self.f)
        for m in MATS:
            me.materials.append(bpy.data.materials.get(m) or bpy.data.materials.new(m))
        me.polygons.foreach_set("material_index", self.m)
        me.polygons.foreach_set("use_smooth", [True] * len(me.polygons))
        ob = bpy.data.objects.new(name, me)
        ob.location = o
        bpy.context.collection.objects.link(ob)
        bpy.context.view_layer.objects.active = ob
        ob.select_set(True)
        bpy.ops.object.mode_set(mode="EDIT")
        bpy.ops.mesh.select_all(action="SELECT")
        bpy.ops.mesh.normals_make_consistent(inside=False)
        bpy.ops.object.mode_set(mode="OBJECT")
        me.set_sharp_from_angle(angle=math.radians(38))
        ob.select_set(False)
        return ob


def frame_of(at, z, y):
    """Rahmen mit z = Gliedrichtung, y = Handrücken, x quer."""
    z = z.normalized()
    x = y.cross(z).normalized()
    y = z.cross(x)
    m = Matrix((x, y, z)).transposed().to_4x4()
    m.translation = at
    return m


class Hand:
    """u: quer zum Zeigefinger hin, f: Richtung der gestreckten Finger, n: aus der Handfläche heraus. at: Mitte der Handfläche (Haut)."""

    def __init__(self, side, at, u, f, tree):
        self.side, self.tree = side, tree
        self.u = u.normalized()
        self.f = (f - self.u * f.dot(self.u)).normalized()
        n = self.u.cross(self.f) * (1 if side == "R" else -1)
        self.n = n
        self.wrist = at - self.f * 0.052 - n * PALM_T
        self.bends = []

    def spot(self, u, f, n=0.0):
        return self.wrist + self.u * u + self.f * f + self.n * n

    def clear(self, a, b, r):
        """Abstand der Kapsel a-b zur Waffe, abzüglich Radius."""
        best = 1.0
        for i in range(5):
            p = a.lerp(b, i / 4)
            hit = self.tree.find_nearest(p, 0.08)
            if hit[0] is None:
                continue
            d = hit[3]
            if (p - hit[0]).dot(hit[1]) < 0 and d < 0.03:
                d = -d
            best = min(best, d - r)
        return best

    def chain(self, base, start, axis, lengths, bends, spread=0.0):
        """Gelenkpunkte eines Fingers und die Achse, um die er sich krümmt."""
        d = (Matrix.Rotation(spread, 3, self.n) @ start) if spread else start
        ax = (Matrix.Rotation(spread, 3, self.n) @ axis) if spread else axis
        pts, dirs = [base], []
        for l, b in zip(lengths, bends):
            d = Matrix.Rotation(b, 3, ax) @ d
            dirs.append(d)
            pts.append(pts[-1] + d * l)
        return pts, dirs, ax

    def curl_axis(self):
        return self.f.cross(self.n)

    def close(self, i):
        """Finger zumachen: Glieder, die anliegen, bleiben stehen, die übrigen krümmen sich weiter."""
        u, f, ls, r = FINGERS[i]
        base = self.spot(u, f)
        b = [0.0, 0.10, 0.06]
        limit = [1.65, 1.85, 1.35]
        free = 0
        step = math.radians(1.5)
        for _ in range(160):
            if free > 2:
                break
            for k in range(free, 3):
                b[k] = min(limit[k], b[k] + step * (1.0, 1.05, 0.7)[k])
            pts, _, _ = self.chain(base, self.f, self.curl_axis(), ls, b)
            touch = -1
            for k in range(3):
                if self.clear(pts[k].lerp(pts[k + 1], 0.25 if k == 0 else 0.1), pts[k + 1], r * 0.93) < 0.0:
                    touch = k
            if touch >= 0:
                for k in range(free, touch + 1 if touch >= free else free):
                    b[k] -= step * (1.0, 1.05, 0.7)[k]
                free = max(free, touch + 1)
        return b, 0.0

    def reach(self, base, start, axis, ls, r, target, limits, seed, ideal, lead=None):
        """Glieder so stellen, dass die Kuppe am Ziel liegt, ohne in die Waffe zu ragen."""
        rnd = random.Random(seed)

        def cost(x):
            pts, dirs, _ = self.chain(base, start, axis, ls, x[1:], x[0])
            c = (pts[3] - target).length * 60
            for k in range(3):
                d = self.clear(pts[k].lerp(pts[k + 1], 0.2 if k == 0 else 0.0), pts[k + 1], r * 0.95)
                if d < 0:
                    c += -d * 420
            for v, i in zip(x, ideal):
                c += abs(v - i) * 0.16
            if lead:
                c += (1 - dirs[2].dot(lead)) * 0.8
            return c

        best = list(ideal)
        score = cost(best)
        for turn in range(1500):
            s = 0.5 * (1 - turn / 1500) ** 1.5 + 0.01
            base_x = best if turn > 250 else [rnd.uniform(a, b) for a, b in limits]
            x = [min(b, max(a, v + rnd.gauss(0, s))) for v, (a, b) in zip(base_x, limits)] if turn > 250 else base_x
            c = cost(x)
            if c < score:
                best, score = x, c
        return best[1:], best[0], score

    def thumb(self, base, start, ls, r, goal, lead, seed=3):
        """Daumen: Richtung, Krümmungsebene und Beugung frei, Kuppe ans Ziel, nichts durchdringen."""
        rnd = random.Random(seed)
        side = start.cross(self.f if abs(start.dot(self.f)) < 0.8 else self.u).normalized()
        up = side.cross(start).normalized()

        def pose(x):
            d = (start + side * x[0] + up * x[1]).normalized()
            ax = (Matrix.Rotation(x[2], 3, d) @ side)
            ax = (ax - d * ax.dot(d)).normalized()
            return self.chain(base, d, ax, ls, x[3:])

        def cost(x):
            pts, dirs, _ = pose(x)
            c = (pts[3] - goal).length * 70 + (1 - dirs[2].dot(lead)) * 0.7
            for k in range(3):
                d = self.clear(pts[k].lerp(pts[k + 1], 0.35 if k == 0 else 0.0), pts[k + 1], r * 0.93)
                if d < 0:
                    c += -d * 420
            return c + abs(x[0]) * 0.1 + abs(x[1]) * 0.1 + sum(abs(v - 0.3) for v in x[3:]) * 0.12

        lim = [(-1.1, 1.1), (-1.1, 1.1), (-3.14, 3.14), (0.0, 0.9), (0.0, 1.1), (0.0, 1.1)]
        best, score = None, 1e9
        for turn in range(1800):
            if turn < 500 or best is None:
                x = [rnd.uniform(a, b) for a, b in lim]
            else:
                s = 0.45 * (1 - (turn - 500) / 1300) ** 1.6 + 0.008
                x = [min(b, max(a, v + rnd.gauss(0, s * (2.0 if i == 2 else 1.0)))) for i, (v, (a, b)) in enumerate(zip(best, lim))]
            c = cost(x)
            if c < score:
                best, score = x, c
        return pose(best), score

    # --- Formen -------------------------------------------------------------

    def finger(self, m, pts, dirs, ax, r):
        cross = ax.normalized()
        for k in range(3):
            back = dirs[k].cross(cross)
            if back.dot(-self.n if k == 0 else back) < 0:
                back = -back
            fr = frame_of(pts[k], dirs[k], back)
            l = (pts[k + 1] - pts[k]).length
            w = r * (1.0, 0.95, 0.88)[k]
            m.pin(fr, w * 1.06, w * 0.86, "stahl")
            m.pin(fr, w * 1.14, w * 0.42, "gummi", 10)
            if k < 2:
                m.block(fr, w * 0.35, l - w * 0.35, w * 0.86, w * 0.80, -w * 0.12, w * 0.35, "gummi")
                m.block(fr, w * 0.62, l - w * 0.62, w * 0.98, w * 0.42, w * 0.60, w * 0.30, "panzer", 0.94)
            else:
                # Kuppe: rund auslaufend, griffige Innenseite
                m.loft(fr, [(w * 0.3, w * 0.7, w * 0.66, -w * 0.1), (w * 0.6, w * 0.9, w * 0.84, -w * 0.1), (l - w * 0.9, w * 0.86, w * 0.82, -w * 0.1),
                    (l - w * 0.25, w * 0.7, w * 0.66, -w * 0.12), (l + w * 0.12, w * 0.42, w * 0.40, -w * 0.14), (l + w * 0.24, w * 0.14, w * 0.14, -w * 0.14)], "gummi", 14, 2.5)
                m.block(fr, w * 0.62, l - w * 0.3, w * 0.94, w * 0.36, w * 0.56, w * 0.28, "panzer", 0.8)

    def palm(self, m):
        fr = frame_of(self.wrist, self.f, -self.n)
        t = PALM_T
        s = self.u.dot(fr.to_3x3() @ V((1, 0, 0)))  # +1: Zeigefinger liegt bei +x
        # Handfläche aus Gummi, darüber Rückenplatten
        m.loft(fr, [(0.002, 0.022, t * 0.70), (0.010, 0.029, t * 0.90), (0.034, 0.038, t), (0.068, 0.0415, t), (0.080, 0.041, t * 0.86), (0.086, 0.038, t * 0.6)], "gummi", 20, 4.0)
        for u0, u1, z0, z1, h, mat in [(-0.0405, 0.0405, 0.052, 0.079, 0.0050, "panzer"), (-0.0365, -0.0020, 0.014, 0.0495, 0.0056, "panzer"), (0.0020, 0.0365, 0.014, 0.0495, 0.0056, "panzer")]:
            c = fr @ Matrix.Translation(((u0 + u1) * 0.5 * s, t, 0))
            m.block(c, z0, z1, (u1 - u0) * 0.5, h, 0.001, 0.0028, mat, 1.0, 20, 7.0)
        m.block(fr @ Matrix.Translation((0, t + 0.0035, 0)), 0.018, 0.047, 0.0015, 0.0024, 0.0, 0.0008, "licht")
        m.block(fr @ Matrix.Translation((0.016 * s, t + 0.0058, 0)), 0.058, 0.0725, 0.0105, 0.0012, 0.0, 0.0008, "stahl", 1.0, 16, 7.0)
        m.block(fr @ Matrix.Translation((-0.016 * s, t + 0.0058, 0)), 0.0635, 0.0665, 0.0125, 0.0014, 0.0, 0.0007, "licht")
        # Knöchelschutz über jedem Fingeransatz
        for u, f, ls, r in FINGERS:
            k = fr @ Matrix.Translation((u * s, 0, f))
            m.pin(k, r * 1.05, r * 1.08, "stahl")
            m.block(k @ Matrix.Translation((0, r * 0.62, 0)), -r * 0.95, r * 0.75, r * 0.98, r * 0.62, 0.0, r * 0.35, "panzer", 0.9)

    def arm(self, m, elbow):
        w = self.wrist
        fr = frame_of(w, elbow, -self.n)
        m.loft(frame_of(w + self.f * 0.006, -self.f, -self.n), [(-0.006, 0.020, 0.0125), (0.004, 0.0235, 0.0165), (0.012, 0.0235, 0.0175), (0.020, 0.018, 0.015)], "stahl", 18, 2.6)
        m.loft(fr, [(-0.004, 0.017, 0.015), (0.004, 0.0215, 0.0185), (0.014, 0.0215, 0.0185), (0.022, 0.0195, 0.017)], "gummi", 18, 2.3)
        for z in (0.016, 0.023, 0.030):
            m.loft(fr, [(z, 0.0215, 0.0190), (z + 0.0012, 0.0238, 0.0212), (z + 0.0040, 0.0238, 0.0212), (z + 0.0052, 0.0215, 0.0190)], "stahl", 20, 2.3)
        m.loft(fr, [(0.030, 0.020, 0.018), (0.060, 0.028, 0.026), (0.160, 0.039, 0.036), (0.420, 0.047, 0.044)], "gummi", 22, 2.5)
        # Manschette, Schienen und Leuchtband
        m.loft(fr, [(0.038, 0.0265, 0.0245), (0.040, 0.0300, 0.0275), (0.058, 0.0335, 0.0310), (0.060, 0.0310, 0.0285)], "panzer", 22, 3.2)
        m.loft(fr, [(0.0615, 0.0300, 0.0278), (0.0620, 0.0332, 0.0308), (0.0645, 0.0336, 0.0312), (0.0650, 0.0300, 0.0278)], "licht", 22, 3.2)
        m.loft(fr, [(0.066, 0.0315, 0.0290), (0.069, 0.0365, 0.0335), (0.150, 0.0445, 0.0415), (0.156, 0.0420, 0.0390)], "panzer", 22, 3.6)
        m.loft(fr, [(0.160, 0.0420, 0.0390), (0.164, 0.0470, 0.0435), (0.300, 0.0535, 0.0500), (0.420, 0.0560, 0.0520)], "panzer", 22, 3.6)
        for sx in (-1, 1):
            m.block(fr @ Matrix.Translation((sx * 0.019, 0.0385, 0)) @ Matrix.Rotation(-0.10, 4, "X"), 0.074, 0.148, 0.0085, 0.0035, 0.0, 0.0018, "stahl", 1.1, 16, 7.0)
        m.block(fr @ Matrix.Translation((0, 0.0365, 0)) @ Matrix.Rotation(-0.10, 4, "X"), 0.080, 0.142, 0.0024, 0.0040, 0.0, 0.0012, "licht")


def load(name):
    bpy.ops.import_scene.gltf(filepath=os.path.join(SRC, f"w_{name}.glb"))
    verts, faces = [], []
    parts = []
    for o in [o for o in bpy.context.selected_objects]:
        if o.type != "MESH":
            continue
        parts.append(o)
        n = len(verts)
        verts += [o.matrix_world @ v.co for v in o.data.vertices]
        faces += [[i + n for i in p.vertices] for p in o.data.polygons]
    return BVHTree.FromPolygons(verts, faces), parts


def side_x(tree, y, z, sign):
    """Wie weit die Waffe an dieser Stelle zur Seite reicht."""
    hit = tree.ray_cast(V((sign * 0.3, y, z)), V((-sign, 0, 0)))
    return abs(hit[0].x) if hit[0] else 0.02


def grip_hand(side, top, low, tree, turn, drop=0.0, out=0.0):
    """Hand um einen stehenden Griff: Handballen hinten außen, Finger vorn herum."""
    s = 1 if side == "R" else -1
    a, b = V((0, *top)), V((0, *low))
    up = (a - b).normalized()
    mid = a - up * (0.047 + drop)
    f = Matrix.Rotation(-s * math.radians(turn), 3, up) @ V((0, 1, 0))
    probe = Hand(side, V((0, 0, 0)), up, f, tree)
    # Von außen heranfahren, bis die Handfläche anliegt
    best = None
    for i in range(90):
        at = mid - probe.n * (0.075 - i * 0.001) - probe.f * 0.004
        h = Hand(side, at, up, f, tree)
        gap = min(h.clear(h.spot(u, 0.022), h.spot(u, 0.078), PALM_T * 0.96) for u in (-0.028, -0.010, 0.010, 0.026))
        if gap < 0:
            break
        best = h
    return best


def shell_hand(at, tilt, tree):
    """Linke Hand stützt den Schaft von unten links, Daumen nach vorn an der linken Seite."""
    t = math.radians(tilt)
    n = V((math.sin(t), 0, math.cos(t)))
    f = V((math.cos(t), 0.10, -math.sin(t)))
    u = V((0, 1, 0.0)) - f * 0.10
    mid = V((0, *at))
    best = None
    for i in range(130):
        h = Hand("L", mid - n * (0.13 - i * 0.001) - f * 0.004, u, f, tree)
        gap = min(h.clear(h.spot(k, 0.030), h.spot(k, 0.082), PALM_T * 0.96) for k in (-0.030, -0.010, 0.010, 0.030))
        if gap < 0:
            break
        best = h
    return best


def build(name, g):
    tree, parts = load(name)
    made = []
    hands = []
    r = grip_hand("R", *g["grip"], tree, 24, 0.0) if name != "blade" else None
    if name == "blade":
        # Hammergriff: Griffachse liegt längs, Handrücken rechts oben
        axis = V((0, 1, 0))
        f = V((-0.45, 0, 0.9)).normalized() * -1
        for i in range(90):
            n = axis.cross(f - axis * f.dot(axis)).normalized()
            h = Hand("R", V((0, -0.105, 0)) - n * (0.075 - i * 0.001), axis, f, tree)
            if min(h.clear(h.spot(u, 0.03), h.spot(u, 0.08), PALM_T * 0.96) for u in (-0.02, 0.02)) < 0:
                break
            r = h
    hands.append(("R", r))
    kind = g["fore"][0] if g["fore"] else ""
    if kind == "griff":
        hands.append(("L", grip_hand("L", g["fore"][1], g["fore"][2], tree, 26, 0.002)))
    elif kind == "schale":
        hands.append(("L", shell_hand(g["fore"][1], g["fore"][2], tree)))
    elif kind == "beide":
        # Stützhand liegt um die Finger der Schusshand: Hindernis ist Waffe und rechte Hand
        hands.append(("L", None))
    for side, h in hands:
        s = 1 if side == "R" else -1
        if h is None:
            verts, faces = [], []
            for o in parts + made:
                n0 = len(verts)
                verts += [o.matrix_world @ v.co for v in o.data.vertices]
                faces += [[i + n0 for i in p.vertices] for p in o.data.polygons]
            both = BVHTree.FromPolygons(verts, faces)
            h = grip_hand("L", (0.030, -0.040), (0.010, -0.154), both, 8, 0.004)
        m = Mesh()
        h.palm(m)
        h.arm(m, ELBOW[side])
        trig = Mesh()
        root = None
        for i, (u, f, ls, r) in enumerate(FINGERS):
            base = h.spot(u, f)
            if i == 0 and side == "R" and g["trigger"]:
                goal = V((0.0045, g["trigger"][0] + 0.010, g["trigger"][1]))
                ideal = (0.0, 0.25, 0.75, 0.45)
                b, sp, c = h.reach(base, h.f, h.curl_axis(), ls, r * 0.86, goal, [(-0.5, 0.5), (-0.5, 1.2), (0.0, 1.7), (0.0, 1.2)], 7, ideal)
                pts, dirs, ax = h.chain(base, h.f, h.curl_axis(), ls, b, sp)
                h.finger(trig, pts, dirs, ax, r * 0.94)
                root = base
                print("ABZUG", name, "Abstand mm", round((pts[3] - goal).length * 1000, 1), "Winkel", [round(math.degrees(x)) for x in b], "Kosten", round(c, 2))
                continue
            b, sp = h.close(i)
            pts, dirs, ax = h.chain(base, h.f, h.curl_axis(), ls, b)
            h.finger(m, pts, dirs, ax, r)
            print("FINGER", name, side, i, [round(math.degrees(x)) for x in b])
        # Daumen: Ansatz am Handballen, legt sich gegenüber an
        (tu, tf), ls, r = THUMB
        base = h.spot(tu, tf, 0.004)
        if kind == "schale" and side == "L":
            y, z = g["fore"][1]
            zt = z + 0.030
            goals = [V((-side_x(h.tree, y + dy, zt + dz, -1) - r * 0.9, y + dy, zt + dz)) for dy in (0.070, 0.050) for dz in (0.012, -0.006)]
            start = (h.u * 0.75 + h.f * 0.05 + h.n * 0.35).normalized()
            lead = V((0, 1, 0.1)).normalized()
        elif name == "blade":
            goals = [V((0.0, -0.045, 0.034)), V((-0.012, -0.055, 0.030))]
            start = (h.u * 0.7 + h.n * 0.6).normalized()
            lead = None
        else:
            top = V((0, *(g["grip"][0] if side == "R" else (g["fore"][1] if kind == "griff" else (0.045, -0.030)))))
            if side == "L" and kind == "griff":
                # Daumen liegt links am Gehäuse nach vorn
                goals = [V((-side_x(h.tree, top.y + dy, top.z + dz, -1) - r * 0.9, top.y + dy, top.z + dz)) for dy in (0.045, 0.025) for dz in (0.024, 0.010)]
            elif side == "L":
                goals = [V((-side_x(h.tree, y, z, -1) - r * 0.9, y, z)) for y, z in ((0.082, -0.016), (0.095, -0.020), (0.07, -0.022))]
            else:
                goals = [V((-side_x(h.tree, top.y + dy, top.z + dz, -1) - r * 0.9, top.y + dy, top.z + dz)) for dy in (0.034, 0.018, 0.004) for dz in (-0.012, -0.028, -0.044)]
            start = (h.u * 0.55 + h.f * 0.45 + h.n * 0.55).normalized()
            lead = V((0, 1, 0))
        best = None
        for goal in goals:
            t = h.thumb(base, start, ls, r, goal, lead or V((0, 1, 0)))
            if best is None or t[1] < best[1]:
                best = (*t, goal)
        (pts, dirs, ax), c, goal = best
        fr = frame_of(base, (pts[1] - base), -h.n)
        m.loft(fr, [(-0.016, 0.010, 0.009), (-0.008, 0.0145, 0.012), (0.006, 0.0135, 0.0115), (0.012, 0.010, 0.009)], "gummi", 14, 2.5)
        h.finger(m, pts, dirs, ax, r)
        print("DAUMEN", name, side, "Abstand mm", round((pts[3] - goal).length * 1000, 1), "Kosten", round(c, 2))
        made.append(m.make(f"{side}_{name}"))
        if root:
            made.append(trig.make(f"F_{name}", root))
    shade(made, parts)
    for o in parts:
        bpy.data.objects.remove(o)
    return made


def shade(made, parts):
    """Verschattung durch Waffe und Nachbarfinger in die Eckpunktfarben: Strahlen in die Halbkugel."""
    verts, faces = [], []
    for o in made + parts:
        n = len(verts)
        verts += [o.matrix_world @ v.co for v in o.data.vertices]
        faces += [[i + n for i in p.vertices] for p in o.data.polygons]
    tree = BVHTree.FromPolygons(verts, faces)
    rnd = random.Random(1)
    rays = []
    while len(rays) < 28:
        d = V((rnd.gauss(0, 1), rnd.gauss(0, 1), rnd.gauss(0, 1))).normalized()
        rays.append(d)
    for o in made:
        me = o.data
        nor = np.zeros(len(me.vertices) * 3, dtype=np.float32)
        me.vertices.foreach_get("normal", nor)
        nor = nor.reshape(-1, 3)
        val = []
        for v, n in zip(me.vertices, nor):
            n = V(n)
            p = o.matrix_world @ v.co + n * 0.0012
            hit = 0.0
            for d in rays:
                d = (n * 1.02 + d).normalized()
                r = tree.ray_cast(p, d, 0.06)
                if r[0]:
                    hit += 1.0 - 0.7 * r[3] / 0.06
            val.append(max(0.0, 1.0 - hit / len(rays) * 1.05))
        col = me.color_attributes.new("Col", "BYTE_COLOR", "CORNER")
        idx = np.zeros(len(me.loops), dtype=np.int32)
        me.loops.foreach_get("vertex_index", idx)
        c = np.ones((len(idx), 4), dtype=np.float32)
        a = np.array(val, dtype=np.float32)[idx]
        c[:, 0] = c[:, 1] = c[:, 2] = a
        col.data.foreach_set("color", c.ravel())
        me.color_attributes.active_color = col


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    only = ARGS[2].split(",") if len(ARGS) > 2 else list(GUNS)
    made = []
    for n in only:
        bpy.ops.object.select_all(action="DESELECT")
        made += build(n, GUNS[n])
    bpy.ops.object.select_all(action="DESELECT")
    for o in made:
        o.select_set(True)
    print("DREIECKE", sum(sum(len(p.vertices) - 2 for p in o.data.polygons) for o in made))
    bpy.ops.export_scene.gltf(filepath=OUT, export_format="GLB", export_yup=True, use_selection=True, export_animations=False,
        export_materials="EXPORT", export_vertex_color="ACTIVE", export_texcoords=False)
    print("FERTIG")


main()
