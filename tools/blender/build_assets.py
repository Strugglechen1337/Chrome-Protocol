"""Builds realistic, bevelled, smooth-shaded 3D GLB assets for Chrome Protocol in Blender 5.2.3.
Run via: blender -b --factory-startup -P tools/blender/build_assets.py
"""
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix, Vector

ROOT = os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__))))
OUT_DIR = os.path.join(ROOT, "assets", "models")
PH_DIR = r"D:\DevCache\assets\polyhaven"
os.makedirs(OUT_DIR, exist_ok=True)


def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_mat(name, base_color=(0.2, 0.2, 0.2, 1.0), metallic=0.0, roughness=0.5, emission=None, emission_strength=0.0):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    bsdf = m.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (*emission[:3], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return m


def assign_mat(obj, mat):
    if obj.data.materials:
        obj.data.materials[0] = mat
    else:
        obj.data.materials.append(mat)


def smooth(obj, bevel_w=0.0, segs=2):
    if bevel_w > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = segs
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(32.0)
    for poly in obj.data.polygons:
        poly.use_smooth = True


def add_box(name, size, loc=(0, 0, 0), rot=(0, 0, 0), mat=None, bevel_w=0.008):
    bpy.ops.mesh.primitive_cube_add(size=1.0, location=loc, rotation=tuple(math.radians(a) for a in rot))
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = size
    bpy.ops.object.transform_apply(scale=True)
    if mat:
        assign_mat(obj, mat)
    smooth(obj, bevel_w=bevel_w, segs=2)
    return obj


def add_cyl(name, r1, r2, depth, loc=(0, 0, 0), rot=(0, 0, 0), segs=18, mat=None):
    bpy.ops.mesh.primitive_cone_add(
        vertices=segs, radius1=r1, radius2=r2, depth=depth,
        location=loc, rotation=tuple(math.radians(a) for a in rot)
    )
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        assign_mat(obj, mat)
    smooth(obj, bevel_w=0.0)
    return obj


def add_sphere(name, r, scale=(1, 1, 1), loc=(0, 0, 0), rot=(0, 0, 0), mat=None, segs=20, rings=14):
    bpy.ops.mesh.primitive_uv_sphere_add(
        segments=segs, ring_count=rings, radius=r,
        location=loc, rotation=tuple(math.radians(a) for a in rot)
    )
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    bpy.ops.object.transform_apply(scale=True)
    if mat:
        assign_mat(obj, mat)
    smooth(obj)
    return obj


def add_torus(name, major_r, minor_r, loc=(0, 0, 0), rot=(0, 0, 0), mat=None):
    bpy.ops.mesh.primitive_torus_add(
        major_segments=28, minor_segments=12, major_radius=major_r, minor_radius=minor_r,
        location=loc, rotation=tuple(math.radians(a) for a in rot)
    )
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        assign_mat(obj, mat)
    smooth(obj)
    return obj


def export_glb(filename):
    # Apply all modifiers before export so normals & bevels are baked cleanly
    for obj in list(bpy.context.scene.objects):
        if obj.type == "MESH":
            bpy.context.view_layer.objects.active = obj
            for mod in list(obj.modifiers):
                try:
                    bpy.ops.object.modifier_apply(modifier=mod.name)
                except Exception:
                    pass
    path = os.path.join(OUT_DIR, filename)
    bpy.ops.export_scene.gltf(
        filepath=path,
        export_format="GLB",
        export_yup=True,
        export_apply=True,
        export_normals=True,
        export_materials="EXPORT",
    )
    print(f"EXPORTED: {filename}", flush=True)


# ---------------------------------------------------------------------------
# 1. REALISTIC TACTICAL CYBER-RUNNER CHARACTER (1.82m tall, facing +Y -> -Z in glTF?
#    Note: Blender +Y exports to -Z in glTF Y-up! Let's verify: in Blender right-handed Z-up,
#    +X = right, +Y = forward (-Z in Godot!), +Z = up (+Y in Godot!).
# ---------------------------------------------------------------------------
def build_runner():
    reset_scene()
    m_suit = make_mat("Suit", (0.09, 0.11, 0.14, 1.0), metallic=0.15, roughness=0.72)
    m_armor = make_mat("Armor", (0.18, 0.21, 0.26, 1.0), metallic=0.68, roughness=0.34)
    m_metal = make_mat("Metal", (0.36, 0.40, 0.46, 1.0), metallic=0.88, roughness=0.25)
    m_rubber = make_mat("Rubber", (0.05, 0.055, 0.065, 1.0), metallic=0.05, roughness=0.85)
    m_visor = make_mat("Visor", (0.04, 0.90, 1.0, 1.0), metallic=0.85, roughness=0.08, emission=(0.0, 0.92, 1.0), emission_strength=2.6)
    m_trim = make_mat("Trim", (0.0, 0.85, 1.0, 1.0), metallic=0.3, roughness=0.25, emission=(0.0, 0.85, 1.0), emission_strength=2.0)

    # Combat Boots & Shins (left & right)
    for sx in (-1.0, 1.0):
        x = sx * 0.135
        # Boot sole & foot (toes pointing +Y)
        add_box(f"BootSole_{sx}", (0.12, 0.27, 0.055), (x, 0.04, 0.028), mat=m_rubber, bevel_w=0.01)
        add_box(f"BootUpper_{sx}", (0.115, 0.23, 0.12), (x, 0.03, 0.095), mat=m_armor, bevel_w=0.018)
        # Ankle joint
        add_cyl(f"Ankle_{sx}", 0.058, 0.055, 0.09, (x, 0.0, 0.17), mat=m_metal)
        # Calf / Shin + Armored Greave
        add_cyl(f"Shin_{sx}", 0.064, 0.078, 0.34, (x, -0.005, 0.35), mat=m_suit)
        add_box(f"Greave_{sx}", (0.105, 0.08, 0.28), (x, 0.045, 0.36), (-6, 0, 0), mat=m_armor, bevel_w=0.016)
        add_box(f"ShinLED_{sx}", (0.016, 0.016, 0.14), (x + sx * 0.055, 0.03, 0.36), mat=m_trim, bevel_w=0.003)
        # Sculpted Knee Pad
        add_sphere(f"Knee_{sx}", 0.072, (0.95, 0.85, 1.05), (x, 0.052, 0.54), mat=m_armor)
        # Thigh + Tactical Thigh Plate & Holster
        add_cyl(f"Thigh_{sx}", 0.082, 0.098, 0.36, (x, 0.0, 0.72), mat=m_suit)
        add_box(f"ThighPlate_{sx}", (0.12, 0.14, 0.24), (x + sx * 0.025, 0.02, 0.74), (0, sx * 8, 0), mat=m_armor, bevel_w=0.018)
        if sx > 0:
            add_box("Holster", (0.06, 0.11, 0.16), (x + 0.095, 0.01, 0.74), mat=m_rubber, bevel_w=0.01)

    # Pelvis & Tactical Utility Belt with Pouches
    add_box("Pelvis", (0.34, 0.21, 0.17), (0, 0.0, 0.94), mat=m_suit, bevel_w=0.03)
    add_box("Belt", (0.38, 0.24, 0.075), (0, 0.0, 1.01), mat=m_rubber, bevel_w=0.012)
    add_box("BeltBuckle", (0.09, 0.04, 0.065), (0, 0.125, 1.01), mat=m_metal, bevel_w=0.008)
    for px in (-0.16, -0.09, 0.09, 0.16):
        add_box(f"Pouch_{px}", (0.055, 0.05, 0.085), (px, 0.125, 0.99), mat=m_armor, bevel_w=0.008)

    # Athletic Tapered Torso + Layered Ballistic Chest Rig
    add_cyl("Abdomen", 0.155, 0.185, 0.24, (0, 0.0, 1.13), mat=m_suit)
    add_box("ChestBase", (0.39, 0.24, 0.28), (0, 0.0, 1.32), mat=m_suit, bevel_w=0.04)
    # Front ceramic ballistic plate (angled tactical chest)
    add_box("ChestPlateFront", (0.33, 0.09, 0.26), (0, 0.115, 1.33), (-8, 0, 0), mat=m_armor, bevel_w=0.022)
    add_box("ChestPlateUpper", (0.28, 0.06, 0.10), (0, 0.135, 1.41), (-16, 0, 0), mat=m_armor, bevel_w=0.014)
    add_box("ChestMag1", (0.055, 0.045, 0.11), (-0.08, 0.155, 1.24), mat=m_rubber, bevel_w=0.008)
    add_box("ChestMag2", (0.055, 0.045, 0.11), (0.0, 0.155, 1.24), mat=m_rubber, bevel_w=0.008)
    add_box("ChestMag3", (0.055, 0.045, 0.11), (0.08, 0.155, 1.24), mat=m_rubber, bevel_w=0.008)
    add_box("ChestCoreLED", (0.14, 0.02, 0.022), (0, 0.168, 1.38), mat=m_trim, bevel_w=0.004)
    # Back Exo-Pack & Spine Cyber-Links
    add_box("BackPack", (0.26, 0.11, 0.30), (0, -0.145, 1.33), mat=m_armor, bevel_w=0.02)
    for i in range(4):
        add_box(f"Spine_{i}", (0.055, 0.035, 0.042), (0, -0.20, 1.22 + i * 0.068), mat=m_metal, bevel_w=0.006)
    add_box("SpineLED", (0.018, 0.018, 0.22), (0, -0.212, 1.32), mat=m_trim, bevel_w=0.003)

    # Armored Collar & Neck
    add_cyl("Neck", 0.064, 0.062, 0.11, (0, 0.0, 1.50), mat=m_rubber)
    add_torus("Collar", 0.115, 0.026, (0, 0.0, 1.48), (8, 0, 0), mat=m_armor)

    # Sculpted Tactical Cyberpunk Helmet (contoured, NOT a box!)
    add_sphere("HelmetDome", 0.128, (0.94, 1.10, 1.04), (0, -0.005, 1.665), mat=m_armor, segs=24, rings=16)
    # Brow ridge & jaw mandible guard
    add_box("HelmetBrow", (0.20, 0.12, 0.045), (0, 0.075, 1.715), (14, 0, 0), mat=m_armor, bevel_w=0.012)
    add_box("JawGuard", (0.175, 0.12, 0.085), (0, 0.075, 1.585), (-12, 0, 0), mat=m_armor, bevel_w=0.018)
    # Curved wrap-around glowing Visor
    add_sphere("HelmetVisor", 0.118, (0.96, 1.06, 0.42), (0, 0.036, 1.662), mat=m_visor, segs=24, rings=12)
    # Ear comms pods + thin tactical antenna
    for sx in (-1.0, 1.0):
        add_cyl(f"EarPod_{sx}", 0.042, 0.038, 0.045, (sx * 0.125, -0.005, 1.655), (0, 90, 0), mat=m_metal)
    add_cyl("Antenna", 0.006, 0.003, 0.22, (-0.138, -0.03, 1.79), (-10, 0, 0), segs=10, mat=m_metal)
    add_sphere("AntennaTip", 0.009, (1, 1, 1), (-0.138, -0.05, 1.90), mat=m_trim, segs=10, rings=8)

    # Arms (combat ready posture holding rifle forward toward +Y)
    # Left arm angled forward-inward to support weapon handguard
    add_sphere("ShoulderL", 0.088, (1.1, 1.0, 0.95), (-0.26, 0.0, 1.40), mat=m_armor)
    add_box("PauldronL", (0.12, 0.17, 0.13), (-0.295, 0.0, 1.41), (0, 18, 0), mat=m_armor, bevel_w=0.02)
    add_cyl("UpperArmL", 0.056, 0.064, 0.27, (-0.28, 0.05, 1.25), (24, 0, 0), mat=m_suit)
    add_sphere("ElbowL", 0.056, (1, 1, 1), (-0.27, 0.11, 1.13), mat=m_metal)
    add_cyl("ForearmL", 0.050, 0.056, 0.25, (-0.19, 0.22, 1.16), (78, 0, -34), mat=m_armor)
    add_box("GloveL", (0.075, 0.09, 0.065), (-0.09, 0.33, 1.18), mat=m_rubber, bevel_w=0.014)

    # Right arm positioned to hold weapon grip (+X, +Y)
    add_sphere("ShoulderR", 0.088, (1.1, 1.0, 0.95), (0.26, 0.0, 1.40), mat=m_armor)
    add_box("PauldronR", (0.12, 0.17, 0.13), (0.295, 0.0, 1.41), (0, -18, 0), mat=m_armor, bevel_w=0.02)
    add_cyl("UpperArmR", 0.056, 0.064, 0.27, (0.27, 0.06, 1.25), (28, 0, 0), mat=m_suit)
    add_sphere("ElbowR", 0.056, (1, 1, 1), (0.26, 0.13, 1.13), mat=m_metal)
    add_cyl("ForearmR", 0.050, 0.056, 0.24, (0.24, 0.25, 1.16), (82, 0, 10), mat=m_armor)
    add_box("GloveR", (0.075, 0.09, 0.065), (0.22, 0.37, 1.18), mat=m_rubber, bevel_w=0.014)

    export_glb("runner.glb")


# ---------------------------------------------------------------------------
# 2. 8 REALISTIC TACTICAL CYBERPUNK WEAPONS (forward = +Y in Blender -> -Z in Godot)
# ---------------------------------------------------------------------------
def _weapon_mats(accent_rgb):
    m_gun = make_mat("GunMetal", (0.14, 0.16, 0.19, 1.0), metallic=0.82, roughness=0.30)
    m_poly = make_mat("Polymer", (0.07, 0.08, 0.095, 1.0), metallic=0.12, roughness=0.68)
    m_steel = make_mat("ChromeSteel", (0.48, 0.53, 0.58, 1.0), metallic=0.92, roughness=0.20)
    m_glow = make_mat("WeaponGlow", (*accent_rgb, 1.0), metallic=0.2, roughness=0.15, emission=accent_rgb, emission_strength=2.8)
    return m_gun, m_poly, m_steel, m_glow


def build_pistol():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((0.0, 0.92, 1.0))
    add_box("Slide", (0.042, 0.24, 0.052), (0, 0.08, 0.03), mat=m_gun, bevel_w=0.006)
    add_box("Frame", (0.038, 0.21, 0.034), (0, 0.06, -0.005), mat=m_poly, bevel_w=0.005)
    add_cyl("Barrel", 0.011, 0.011, 0.25, (0, 0.095, 0.034), (90, 0, 0), mat=m_steel)
    add_box("Comp", (0.044, 0.05, 0.056), (0, 0.215, 0.025), mat=m_steel, bevel_w=0.005)
    add_box("Grip", (0.038, 0.065, 0.135), (0, -0.01, -0.075), (-16, 0, 0), mat=m_poly, bevel_w=0.007)
    add_box("MagBase", (0.042, 0.072, 0.018), (0, -0.03, -0.145), (-16, 0, 0), mat=m_steel, bevel_w=0.003)
    add_box("TriggerGuard", (0.018, 0.065, 0.038), (0, 0.055, -0.035), mat=m_poly, bevel_w=0.003)
    add_box("LaserMod", (0.032, 0.075, 0.026), (0, 0.145, -0.032), mat=m_gun, bevel_w=0.004)
    add_box("ReflexHousing", (0.036, 0.045, 0.030), (0, 0.005, 0.068), mat=m_gun, bevel_w=0.004)
    add_box("OpticGlow", (0.022, 0.005, 0.016), (0, 0.005, 0.070), mat=m_glow, bevel_w=0.001)
    add_box("SideStripL", (0.004, 0.14, 0.008), (-0.022, 0.10, 0.036), mat=m_glow, bevel_w=0.001)
    add_box("SideStripR", (0.004, 0.14, 0.008), (0.022, 0.10, 0.036), mat=m_glow, bevel_w=0.001)
    export_glb("w_pistol.glb")


def build_smg():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((0.15, 0.94, 1.0))
    add_box("Upper", (0.058, 0.34, 0.075), (0, 0.10, 0.035), mat=m_gun, bevel_w=0.008)
    add_box("LowerVector", (0.052, 0.16, 0.095), (0, 0.13, -0.03), (12, 0, 0), mat=m_poly, bevel_w=0.008)
    add_cyl("Suppressor", 0.022, 0.022, 0.19, (0, 0.34, 0.032), (90, 0, 0), mat=m_steel)
    add_box("ExtMag", (0.030, 0.048, 0.22), (0, 0.145, -0.145), (16, 0, 0), mat=m_poly, bevel_w=0.005)
    add_box("Grip", (0.040, 0.060, 0.13), (0, -0.02, -0.065), (-18, 0, 0), mat=m_poly, bevel_w=0.007)
    add_box("Foregrip", (0.032, 0.036, 0.095), (0, 0.23, -0.055), mat=m_poly, bevel_w=0.005)
    add_box("StockBar", (0.028, 0.17, 0.026), (0, -0.14, 0.035), mat=m_steel, bevel_w=0.004)
    add_box("StockPad", (0.036, 0.030, 0.115), (0, -0.225, 0.00), mat=m_poly, bevel_w=0.006)
    add_box("Holo", (0.044, 0.072, 0.048), (0, 0.06, 0.095), mat=m_gun, bevel_w=0.005)
    add_box("HoloGlow", (0.026, 0.006, 0.022), (0, 0.06, 0.098), mat=m_glow, bevel_w=0.001)
    add_box("LedL", (0.005, 0.18, 0.010), (-0.031, 0.12, 0.045), mat=m_glow, bevel_w=0.001)
    add_box("LedR", (0.005, 0.18, 0.010), (0.031, 0.12, 0.045), mat=m_glow, bevel_w=0.001)
    export_glb("w_smg.glb")


def build_shotgun():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((1.0, 0.68, 0.15))
    add_box("Receiver", (0.068, 0.28, 0.088), (0, 0.04, 0.02), mat=m_gun, bevel_w=0.009)
    add_cyl("Barrel", 0.019, 0.019, 0.44, (0, 0.36, 0.042), (90, 0, 0), mat=m_steel)
    add_cyl("MagTube", 0.016, 0.016, 0.40, (0, 0.34, 0.002), (90, 0, 0), mat=m_gun)
    add_box("HeatShield", (0.056, 0.30, 0.048), (0, 0.33, 0.046), mat=m_gun, bevel_w=0.007)
    add_box("Pump", (0.062, 0.17, 0.055), (0, 0.32, -0.006), mat=m_poly, bevel_w=0.008)
    add_box("Stock", (0.050, 0.22, 0.11), (0, -0.18, -0.01), (-8, 0, 0), mat=m_poly, bevel_w=0.010)
    add_box("Grip", (0.042, 0.062, 0.125), (0, -0.05, -0.065), (-20, 0, 0), mat=m_poly, bevel_w=0.007)
    add_box("TopRail", (0.034, 0.24, 0.014), (0, 0.06, 0.070), mat=m_steel, bevel_w=0.002)
    add_box("Reflex", (0.042, 0.065, 0.044), (0, 0.02, 0.096), mat=m_gun, bevel_w=0.004)
    add_box("ReflexGlow", (0.024, 0.005, 0.020), (0, 0.02, 0.098), mat=m_glow, bevel_w=0.001)
    for i in range(4):
        add_cyl(f"Shell_{i}", 0.010, 0.010, 0.055, (-0.040, -0.02 + i * 0.026, 0.02), mat=m_glow, segs=12)
    export_glb("w_shotgun.glb")


def build_rifle():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((0.18, 0.72, 1.0))
    add_box("UpperRec", (0.060, 0.30, 0.074), (0, 0.04, 0.035), mat=m_gun, bevel_w=0.008)
    add_box("LowerRec", (0.054, 0.22, 0.052), (0, 0.03, -0.015), mat=m_poly, bevel_w=0.007)
    add_box("Handguard", (0.056, 0.30, 0.068), (0, 0.33, 0.032), mat=m_gun, bevel_w=0.009)
    add_cyl("Barrel", 0.014, 0.014, 0.22, (0, 0.54, 0.036), (90, 0, 0), mat=m_steel)
    add_cyl("MuzzleBrake", 0.020, 0.018, 0.065, (0, 0.65, 0.036), (90, 0, 0), mat=m_gun)
    add_box("TopRail", (0.032, 0.54, 0.014), (0, 0.19, 0.078), mat=m_steel, bevel_w=0.002)
    add_box("CurvedMag", (0.034, 0.072, 0.19), (0, 0.115, -0.12), (14, 0, 0), mat=m_poly, bevel_w=0.006)
    add_box("Grip", (0.038, 0.058, 0.13), (0, -0.04, -0.075), (-20, 0, 0), mat=m_poly, bevel_w=0.007)
    add_box("Stock", (0.046, 0.22, 0.115), (0, -0.20, 0.015), mat=m_poly, bevel_w=0.009)
    add_box("EOTech", (0.048, 0.090, 0.058), (0, 0.05, 0.112), mat=m_gun, bevel_w=0.006)
    add_box("EOTechLens", (0.030, 0.006, 0.030), (0, 0.05, 0.114), mat=m_glow, bevel_w=0.001)
    add_box("AmmoDisplay", (0.004, 0.12, 0.012), (-0.032, 0.06, 0.048), mat=m_glow, bevel_w=0.001)
    add_box("HandStripL", (0.005, 0.20, 0.008), (-0.030, 0.34, 0.038), mat=m_glow, bevel_w=0.001)
    add_box("HandStripR", (0.005, 0.20, 0.008), (0.030, 0.34, 0.038), mat=m_glow, bevel_w=0.001)
    export_glb("w_rifle.glb")


def build_plasma():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((1.0, 0.16, 0.55))
    add_box("Body", (0.078, 0.38, 0.098), (0, 0.08, 0.025), mat=m_gun, bevel_w=0.010)
    add_box("PlasmaChamber", (0.084, 0.20, 0.048), (0, 0.18, 0.035), mat=m_glow, bevel_w=0.008)
    for i in range(5):
        add_box(f"Coil_{i}", (0.092, 0.020, 0.086), (0, 0.24 + i * 0.045, 0.032), mat=m_steel, bevel_w=0.004)
    add_cyl("Emitter", 0.030, 0.024, 0.09, (0, 0.49, 0.032), (90, 0, 0), mat=m_steel)
    add_box("Grip", (0.042, 0.062, 0.13), (0, -0.04, -0.075), (-18, 0, 0), mat=m_poly, bevel_w=0.007)
    add_box("Foregrip", (0.042, 0.09, 0.052), (0, 0.28, -0.04), mat=m_poly, bevel_w=0.006)
    add_box("Stock", (0.056, 0.20, 0.125), (0, -0.19, 0.01), mat=m_poly, bevel_w=0.010)
    add_box("Optic", (0.046, 0.085, 0.052), (0, 0.06, 0.10), mat=m_gun, bevel_w=0.006)
    add_box("OpticLens", (0.026, 0.006, 0.024), (0, 0.06, 0.102), mat=m_glow, bevel_w=0.001)
    export_glb("w_plasma.glb")


def build_railgun():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((0.55, 0.96, 1.0))
    add_box("Chassis", (0.070, 0.38, 0.092), (0, 0.04, 0.02), mat=m_gun, bevel_w=0.009)
    # Twin electromagnetic accelerator rails
    add_box("RailL", (0.022, 0.56, 0.042), (-0.030, 0.48, 0.036), mat=m_steel, bevel_w=0.004)
    add_box("RailR", (0.022, 0.56, 0.042), (0.030, 0.48, 0.036), mat=m_steel, bevel_w=0.004)
    add_box("CoreBeam", (0.014, 0.52, 0.018), (0, 0.47, 0.036), mat=m_glow, bevel_w=0.002)
    for i in range(4):
        add_box(f"Bridge_{i}", (0.086, 0.024, 0.066), (0, 0.28 + i * 0.12, 0.036), mat=m_gun, bevel_w=0.004)
    # Precision sniper scope
    add_cyl("ScopeTube", 0.022, 0.026, 0.26, (0, 0.08, 0.115), (90, 0, 0), mat=m_gun)
    add_cyl("ScopeFront", 0.032, 0.026, 0.065, (0, 0.22, 0.115), (90, 0, 0), mat=m_steel)
    add_cyl("ScopeLens", 0.028, 0.028, 0.008, (0, 0.252, 0.115), (90, 0, 0), mat=m_glow)
    add_box("Grip", (0.042, 0.060, 0.135), (0, -0.06, -0.075), (-18, 0, 0), mat=m_poly, bevel_w=0.007)
    add_box("Stock", (0.052, 0.25, 0.12), (0, -0.24, 0.005), mat=m_poly, bevel_w=0.009)
    export_glb("w_railgun.glb")


def build_rocket():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((1.0, 0.42, 0.12))
    add_cyl("MainTube", 0.076, 0.076, 0.78, (0, 0.14, 0.04), (90, 0, 0), segs=22, mat=m_gun)
    add_cyl("FrontFlange", 0.094, 0.084, 0.09, (0, 0.53, 0.04), (90, 0, 0), segs=22, mat=m_steel)
    add_cyl("RearVenturi", 0.088, 0.068, 0.14, (0, -0.28, 0.04), (90, 0, 0), segs=22, mat=m_steel)
    add_box("TargetPod", (0.068, 0.16, 0.085), (-0.098, 0.22, 0.065), mat=m_poly, bevel_w=0.008)
    add_cyl("TargetLens", 0.028, 0.028, 0.015, (-0.098, 0.305, 0.065), (90, 0, 0), mat=m_glow)
    add_box("GripFront", (0.036, 0.045, 0.12), (0, 0.28, -0.07), mat=m_poly, bevel_w=0.006)
    add_box("GripRear", (0.036, 0.052, 0.12), (0, 0.06, -0.07), (-15, 0, 0), mat=m_poly, bevel_w=0.006)
    add_torus("GlowRing", 0.082, 0.009, (0, 0.46, 0.04), (90, 0, 0), mat=m_glow)
    export_glb("w_rocket.glb")


def build_blade():
    reset_scene()
    m_gun, m_poly, m_steel, m_glow = _weapon_mats((0.16, 1.0, 0.58))
    add_cyl("Hilt", 0.020, 0.022, 0.24, (0, -0.08, -0.02), (82, 0, 0), segs=14, mat=m_poly)
    add_box("Guard", (0.078, 0.024, 0.052), (0, 0.04, 0.0), mat=m_steel, bevel_w=0.005)
    add_box("Spine", (0.012, 0.66, 0.034), (0, 0.38, 0.018), (2, 0, 0), mat=m_gun, bevel_w=0.002)
    add_box("ThermalEdge", (0.007, 0.68, 0.014), (0, 0.39, -0.002), (2, 0, 0), mat=m_glow, bevel_w=0.001)
    export_glb("w_blade.glb")


# ---------------------------------------------------------------------------
# 3. REALISTIC CYBERPUNK ENVIRONMENT PROPS & REPACKAGED CC0 POLY HAVEN SCANS
# ---------------------------------------------------------------------------
def build_streetlamp():
    reset_scene()
    m_steel = make_mat("LampSteel", (0.14, 0.16, 0.20, 1.0), metallic=0.82, roughness=0.36)
    m_base = make_mat("LampBase", (0.18, 0.19, 0.21, 1.0), metallic=0.1, roughness=0.85)
    m_glow = make_mat("LampLED", (0.65, 0.92, 1.0, 1.0), metallic=0.1, roughness=0.1, emission=(0.65, 0.92, 1.0), emission_strength=4.5)
    add_cyl("Plinth", 0.34, 0.28, 0.55, (0, 0, 0.275), segs=8, mat=m_base)
    add_cyl("Pole", 0.11, 0.08, 6.2, (0, 0, 3.6), segs=14, mat=m_steel)
    add_box("JunctionBox", (0.24, 0.16, 0.42), (0, -0.14, 1.65), mat=m_steel, bevel_w=0.01)
    add_cyl("Arm", 0.065, 0.052, 2.2, (0, 0.95, 6.72), (78, 0, 0), segs=12, mat=m_steel)
    add_box("Head", (0.42, 0.95, 0.14), (0, 2.0, 6.92), mat=m_steel, bevel_w=0.02)
    add_box("Bulb", (0.30, 0.78, 0.04), (0, 2.0, 6.84), mat=m_glow, bevel_w=0.005)
    export_glb("streetlamp.glb")


def build_server_rack():
    reset_scene()
    m_cab = make_mat("Cabinet", (0.08, 0.095, 0.12, 1.0), metallic=0.75, roughness=0.35)
    m_blade = make_mat("Blade", (0.15, 0.18, 0.22, 1.0), metallic=0.82, roughness=0.28)
    m_cyan = make_mat("LedCyan", (0.0, 0.95, 1.0, 1.0), emission=(0.0, 0.95, 1.0), emission_strength=3.0)
    m_amber = make_mat("LedAmber", (1.0, 0.55, 0.1, 1.0), emission=(1.0, 0.55, 0.1), emission_strength=2.8)
    add_box("Frame", (1.1, 1.0, 2.35), (0, 0, 1.175), mat=m_cab, bevel_w=0.018)
    for i in range(9):
        z = 0.28 + i * 0.22
        add_box(f"Unit_{i}", (0.94, 0.06, 0.16), (0, 0.50, z), mat=m_blade, bevel_w=0.008)
        add_box(f"UnitB_{i}", (0.94, 0.06, 0.16), (0, -0.50, z), mat=m_blade, bevel_w=0.008)
        led_m = m_cyan if i % 3 != 1 else m_amber
        add_box(f"LedF_{i}", (0.14, 0.015, 0.024), (-0.34, 0.535, z), mat=led_m, bevel_w=0.002)
        add_box(f"LedB_{i}", (0.14, 0.015, 0.024), (0.34, -0.535, z), mat=led_m, bevel_w=0.002)
    add_box("TopCableTray", (0.85, 0.70, 0.14), (0, 0, 2.42), mat=m_blade, bevel_w=0.012)
    export_glb("server_rack.glb")


def build_hvac():
    reset_scene()
    m_metal = make_mat("HvacMetal", (0.22, 0.24, 0.27, 1.0), metallic=0.68, roughness=0.46)
    m_dark = make_mat("HvacDark", (0.05, 0.06, 0.07, 1.0), metallic=0.4, roughness=0.7)
    add_box("Body", (2.4, 1.4, 1.25), (0, 0, 0.625), mat=m_metal, bevel_w=0.025)
    for sx in (-0.58, 0.58):
        add_cyl(f"Shroud_{sx}", 0.48, 0.48, 0.12, (sx, 0, 1.28), segs=20, mat=m_dark)
        add_torus(f"Rim_{sx}", 0.48, 0.04, (sx, 0, 1.32), mat=m_metal)
        for a in (0, 60, 120):
            add_box(f"Blade_{sx}_{a}", (0.82, 0.12, 0.02), (sx, 0, 1.26), (0, 0, a), mat=m_metal, bevel_w=0.003)
    for i in range(6):
        add_box(f"Louver_{i}", (2.1, 0.06, 0.05), (0, 0.71, 0.22 + i * 0.15), (20, 0, 0), mat=m_dark, bevel_w=0.004)
    export_glb("hvac.glb")


def build_jumppad():
    reset_scene()
    m_steel = make_mat("PadSteel", (0.16, 0.18, 0.22, 1.0), metallic=0.82, roughness=0.32)
    m_dark = make_mat("PadDark", (0.06, 0.07, 0.09, 1.0), metallic=0.5, roughness=0.55)
    m_glow = make_mat("PadGlow", (0.0, 0.92, 1.0, 1.0), emission=(0.0, 0.92, 1.0), emission_strength=3.6)
    add_cyl("OuterBase", 1.65, 1.45, 0.22, (0, 0, 0.11), segs=8, mat=m_steel)
    add_cyl("InnerWell", 1.15, 1.05, 0.24, (0, 0, 0.12), segs=16, mat=m_dark)
    add_torus("GravRingOuter", 1.22, 0.06, (0, 0, 0.23), mat=m_glow)
    add_torus("GravRingInner", 0.65, 0.04, (0, 0, 0.24), mat=m_glow)
    for i in range(8):
        ang = i * math.pi / 4.0
        add_box(f"Clamp_{i}", (0.24, 0.36, 0.14), (math.cos(ang) * 1.42, math.sin(ang) * 1.42, 0.18), (0, 0, math.degrees(ang) + 90), mat=m_steel, bevel_w=0.015)
    export_glb("jumppad.glb")


def repack_polyhaven(folder_name, out_name, scale_factor=1.0):
    gltf_path = os.path.join(PH_DIR, folder_name, f"{folder_name}.gltf")
    if not os.path.exists(gltf_path):
        print(f"SKIP missing: {gltf_path}")
        return
    reset_scene()
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    if scale_factor != 1.0:
        for obj in bpy.context.scene.objects:
            if obj.parent is None:
                obj.scale = (obj.scale[0] * scale_factor, obj.scale[1] * scale_factor, obj.scale[2] * scale_factor)
    export_glb(out_name)


def main():
    build_runner()
    build_pistol()
    build_smg()
    build_shotgun()
    build_rifle()
    build_plasma()
    build_railgun()
    build_rocket()
    build_blade()
    build_streetlamp()
    build_server_rack()
    build_hvac()
    build_jumppad()
    repack_polyhaven("concrete_road_barrier_02", "barrier.glb", 1.0)
    repack_polyhaven("old_military_crate", "crate.glb", 1.35)
    repack_polyhaven("portable_generator", "generator.glb", 1.2)
    repack_polyhaven("Barrel_01", "barrel.glb", 1.15)
    print("ALL BLENDER GLB ASSETS BUILT SUCCESSFULLY!")


if __name__ == "__main__":
    main()
