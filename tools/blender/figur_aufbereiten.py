"""Baut die Spielfigur: Soldat mit drei Köpfen, übertragene Bewegungen, beide Hände fest an der Waffe, sechs Skin-Texturen.

blender -b -Y --factory-startup -P tools/blender/figur_aufbereiten.py -- SOLDATENORDNER BEWEGUNGEN.glb assets
Herkunft und Lizenzen der Vorlagen: QUELLEN.md
"""
import math
import os
import sys

import bpy
import numpy as np
from mathutils import Matrix, Vector

SRC, LIB, OUT = sys.argv[sys.argv.index("--") + 1:][:3]
SCALE = 0.93  # wie Fighter.RUNNER_SCALE
FPS = 30
CLIPS = {"idle": "Idle_Loop", "run": "Sprint_Loop", "air": "Jump_Loop"}
BONES = {"hips": "DEF-hips", "spine": "DEF-spine.001", "chest": "DEF-spine.003", "neck": "DEF-neck", "head": "DEF-head"}
for s in "LR":
    BONES |= {f"thigh.{s}": f"DEF-thigh.{s}", f"shin.{s}": f"DEF-shin.{s}", f"foot.{s}": f"DEF-foot.{s}", f"toe.{s}": f"DEF-toe.{s}"}
# Hände in Spielmetern: rechts, hoch, vorn. "lang" für Gewehre, "kurz" für Pistole und Klinge
HOLD = {"lang": ((0.08, 1.24, 0.25), (0.03, 1.27, 0.47)), "kurz": ((0.05, 1.27, 0.40), (0.0, 1.235, 0.40))}
TWIST = {"lang": 28, "kurz": 6}
# Skin: Vorlage, Lackfarbe, Sättigung, Helligkeit
SKINS = [("FederalSoldierSkin", (0.16, 0.36, 0.55), 0.75, 1.0), ("FederalSoldierSkin", (0.52, 0.12, 0.42), 0.8, 0.95),
    ("MilitarySkin", (0.62, 0.66, 0.72), 0.12, 2.1), ("EvilSkin", (0.12, 0.3, 0.24), 0.45, 2.4),
    ("MilitarySkin", (0.62, 0.08, 0.09), 0.85, 1.7), ("EvilSkin", (0.27, 0.18, 0.5), 0.6, 2.7)]


def pixels(path, size=1024):
    img = bpy.data.images.load(os.path.join(SRC, path))
    img.scale(size, size)
    px = np.empty(size * size * 4, dtype=np.float32)
    img.pixels.foreach_get(px)
    return px.reshape(-1, 4)


def save(px, name, size=1024):
    img = bpy.data.images.new(name, size, size, alpha=False)
    img.pixels.foreach_set(np.clip(px, 0, 1).astype(np.float32).ravel())
    img.filepath_raw = os.path.join(OUT, "textures", name + ".jpg")
    img.file_format = "JPEG"
    img.save(quality=90)


def textures():
    bpy.context.scene.render.image_settings.quality = 90
    for base in {s[0] for s in SKINS}:
        short = "runner_" + base.replace("SoldierSkin", "").replace("Skin", "").lower()
        save(pixels(base + "_NormalMap.png"), short + "_normal")
        spec, occ, emi = pixels(base + "_Specular.tga"), pixels(base + "_Occlusion.png"), pixels(base + "_Emission.png")
        arm = np.ones_like(spec)
        arm[:, 0] = occ[:, 0]
        arm[:, 1] = np.clip(1 - spec[:, 3] * 0.8, 0.25, 1)
        arm[:, 2] = np.clip(spec[:, :3].max(1) * 1.2, 0, 0.5)
        save(arm, short + "_arm")
        glow = np.ones_like(emi)
        glow[:, :3] = np.clip(emi[:, :3].max(1) * 1.5, 0.035, 1)[:, None]  # Grundschimmer, damit Gegner im Dunkeln erkennbar sind
        save(glow, short + "_glow")
    for i, (base, col, sat, light) in enumerate(SKINS):
        px = pixels(base + "_Albedo.tga")
        rgb = px[:, :3]
        hi, lo = rgb.max(1), rgb.min(1)
        paint = np.clip((hi - lo) / np.maximum(hi, 0.02) * 2.5 - 0.35, 0, 1)
        if base == "FederalSoldierSkin":
            paint[rgb[:, 0] > rgb[:, 2] * 1.15] = 0  # orange Abzeichen bleiben
        if base == "EvilSkin":
            paint[:] = 0.8
        tone = np.array(col) / max(col)
        flat = hi[:, None] * (tone * sat + (1 - sat)) * light
        px[:, :3] = rgb * (1 - paint[:, None]) + flat * paint[:, None]
        save(px, f"runner_skin_{i}")


def frame_from(a, b):
    """Drehmatrix mit Achsen a, b (senkrecht gemacht) und a x b."""
    a = a.normalized()
    b = (b - a * a.dot(b)).normalized()
    return Matrix((a, b, a.cross(b))).transposed()


def game(p):
    """Spielmeter (rechts, hoch, vorn) -> Blender, Figur schaut nach -Y."""
    return Vector((-p[0], -p[2], p[1])) / SCALE


def rotation_to(a, b):
    return a.rotation_difference(b).to_matrix()


def solve(rig, src, clip, hold, name):
    act = bpy.data.actions[clip]
    src.animation_data.action = act
    src.animation_data.action_slot = act.slots[0]
    start, end = act.frame_range
    rest = {b.name: b.matrix_local.copy() for b in rig.data.bones}
    s_rest = {b.name: b.matrix_local.copy() for b in src.data.bones}
    lift = rest["hips"].translation.z / s_rest["DEF-hips"].translation.z
    new = bpy.data.actions.new(name)
    rig.animation_data_create().action = new
    count = max(1, round((end - start) / bpy.context.scene.render.fps * FPS))
    step = (end - start) / count
    prev = {}
    for f in range(count + 1):
        t = start + f * step
        bpy.context.scene.frame_set(int(t), subframe=t - int(t))
        pose = {}
        turn = Matrix.Rotation(math.radians(-TWIST[hold]), 3, "Z")
        for b in rig.data.bones:  # Eltern stehen in dieser Liste vor ihren Kindern
            base = pose[b.parent.name] @ rest[b.parent.name].inverted() @ rest[b.name] if b.parent else rest[b.name].copy()
            if b.name in BONES:
                s = BONES[b.name]
                rot = src.pose.bones[s].matrix.to_3x3() @ s_rest[s].to_3x3().inverted()
                if b.name in ("spine", "chest", "neck", "head"):
                    # Oberkörper ruhig halten, sonst wandert die Waffe beim Laufen
                    rot = Matrix.Identity(3).to_quaternion().slerp(rot.to_quaternion(), 0.45 if b.name != "head" else 0.2).to_matrix()
                if b.name == "chest":
                    rot = turn @ rot
                elif b.name == "spine":
                    rot = Matrix.Rotation(math.radians(-TWIST[hold] / 2), 3, "Z") @ rot
                m = (rot @ rest[b.name].to_3x3()).to_4x4()
                m.translation = base.translation
                if b.name == "hips":
                    d = src.pose.bones[s].matrix.translation - s_rest[s].translation
                    m.translation = rest["hips"].translation + Vector((d.x, d.y, d.z)) * lift
                base = m
            pose[b.name] = base
        for side, target in zip("RL", HOLD[hold]):
            out = -1 if side == "R" else 1
            up, fo, ha = f"upper_arm.{side}", f"forearm.{side}", f"hand.{side}"
            goal = game(target)
            # Ziel ist die Handfläche, das Gelenk liegt dahinter
            if side == "R":
                fingers, thumb = Vector((0.12, -1, -0.12)), Vector((0, -0.15, 1))
            elif hold == "lang":
                fingers, thumb = Vector((-0.55, -0.8, 0.12)), Vector((0.75, -0.3, 0.6))
            else:
                fingers, thumb = Vector((-0.45, -0.85, 0.05)), Vector((0.1, -0.2, 1))
            r_f = rest[f"f_middle.01.{side}"].translation - rest[ha].translation
            r_t = rest[f"f_index.01.{side}"].translation - rest[f"f_pinky.01.{side}"].translation
            hand_rot = frame_from(fingers, thumb) @ frame_from(r_f, r_t).transposed()
            wrist = goal - fingers.normalized() * 0.085
            root = pose[up].translation
            a, c = (rest[fo].translation - rest[up].translation).length, (rest[ha].translation - rest[fo].translation).length
            d = wrist - root
            if d.length > (a + c) * 0.985:
                if f == 0:
                    print("  Arm gestreckt", name, side, round(d.length / (a + c), 2))
                d = d.normalized() * (a + c) * 0.985
            n = d.normalized()
            pole = Vector((out * 0.55, 0.25, -1))
            pole = (pole - n * n.dot(pole)).normalized()
            cosv = (a * a + d.length_squared - c * c) / (2 * a * d.length)
            elbow = root + n * a * cosv + pole * a * math.sqrt(max(0, 1 - cosv * cosv))
            for bone, tail, frm, to in ((up, fo, root, elbow), (fo, ha, elbow, root + d)):
                r = rotation_to(rest[tail].translation - rest[bone].translation, to - frm) @ rest[bone].to_3x3()
                pose[bone] = r.to_4x4()
                pose[bone].translation = frm
            m = (hand_rot @ rest[ha].to_3x3()).to_4x4()
            m.translation = root + d
            pose[ha] = m
            # Finger um den Griff schließen
            palm = r_f.cross(r_t).normalized() * out
            axis = palm.cross(r_f).normalized()
            for b in rig.data.bones[ha].children_recursive:
                bend = 0
                if b.name.startswith("f_"):
                    bend = 48 * int(b.name.split(".")[1])
                elif b.name.startswith("thumb"):
                    bend = 14 * int(b.name.split(".")[1])
                m = (hand_rot @ Matrix.Rotation(math.radians(-bend), 3, axis) @ rest[b.name].to_3x3()).to_4x4()
                m.translation = (pose[b.parent.name] @ rest[b.parent.name].inverted() @ rest[b.name]).translation
                pose[b.name] = m
        for b in rig.data.bones:
            local = rest[b.parent.name].inverted() @ rest[b.name] if b.parent else rest[b.name]
            basis = local.inverted() @ (pose[b.parent.name].inverted() @ pose[b.name] if b.parent else pose[b.name])
            pb = rig.pose.bones[b.name]
            pb.rotation_mode = "QUATERNION"
            q = basis.to_quaternion()
            if b.name in prev and prev[b.name].dot(q) < 0:
                q.negate()
            prev[b.name] = q.copy()
            pb.rotation_quaternion = q
            pb.keyframe_insert("rotation_quaternion", frame=f)
            if b.name == "hips":
                pb.location = basis.translation
                pb.keyframe_insert("location", frame=f)
    print("BEWEGUNG", name, count + 1, "Bilder")
    return new


bpy.ops.wm.open_mainfile(filepath=os.path.join(SRC, "Mesh.blend"), use_scripts=False)
textures()
for o in list(bpy.context.scene.objects):
    if o.type in ("CAMERA", "LIGHT") or o.name == "Cannon":
        bpy.data.objects.remove(o)
rig = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE")
rig.data.pose_position = "POSE"
for pb in rig.pose.bones:
    for c in list(pb.constraints):
        pb.constraints.remove(c)
mine = [o for o in bpy.context.scene.objects]
for o in mine:  # Ausgeblendete Köpfe hätten sonst eine veraltete Lage
    o.hide_viewport = False
    o.hide_set(False)
bpy.context.view_layer.update()
bpy.ops.import_scene.gltf(filepath=LIB)
src = next(o for o in bpy.context.scene.objects if o.type == "ARMATURE" and o not in mine)
for tr in src.animation_data.nla_tracks:
    tr.mute = True
made = [solve(rig, src, clip, hold, f"{key}_{hold}") for hold in HOLD for key, clip in CLIPS.items()]
for o in list(bpy.context.scene.objects):
    if o not in mine:
        bpy.data.objects.remove(o)
for a in list(bpy.data.actions):
    if a not in made:
        bpy.data.actions.remove(a)
plain = bpy.data.materials.new("Runner")
for o in mine:
    if o.type == "MESH":
        o.data.materials.clear()
        o.data.materials.append(plain)
bpy.context.scene.render.fps = FPS
bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, "models", "runner.glb"), export_format="GLB", export_yup=True, export_animations=True,
    export_animation_mode="ACTIONS", export_force_sampling=False, export_materials="PLACEHOLDER", export_copyright="Irondust (OpenGameArt), Quaternius, CC0 1.0")
print("FERTIG")
