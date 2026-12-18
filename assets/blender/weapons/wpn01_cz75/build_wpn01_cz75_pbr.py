#!/usr/bin/env python3
"""
WPN-01: Worn CZ-75 (9x19mm, 12-rd capacity) — Blender 3.4+ PBR Asset Builder
Project: No Way Home (opfrags/no-way-home) — Godot 4.3 Forward+, Harare, Zimbabwe

Coordinate Convention:
  Native Blender: +Y = Forward (Muzzle), +Z = Up (Sights), +X = Right (Ejection Port).
  glTF 2.0 export (export_yup=True) maps to Godot 4 standard: -Z Forward, +Y Up, +X Right.

Assets Built:
  1. Hero CZ-75 Pistol: signature internal slide rails, tapered low-bore slide, rear
     serrations, ejection port & extractor, 3-dot iron sights, smooth rounded Pre-B trigger
     guard, beavertail tang, DA/SA trigger, spur hammer, safety/slide-stop/mag-release,
     checkered walnut grips + screws, Muzzle_Socket (suppressor hook) & EjectionPort_Socket.
  2. Detachable 12-round steel magazine with rear witness holes & visible stacked 9mm brass.
  3. Physical 9x19mm Parabellum brass casing mesh (extractor groove, hollow mouth, primer).
  4. Real Poly Haven CC0 1K PBR maps (blue_metal_plate + american_walnut_veneer).
"""

import bpy
import bmesh
import math
import os
import json
import subprocess
import urllib.request
from mathutils import Vector, Euler, Matrix

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
TEX_CACHE = os.environ.get("WPN01_TEX_CACHE", "/tmp/wpn01_tex_cache")
OUT_GLB = os.environ.get("WPN01_OUT_GLB", "/tmp/wpn01_cz75_pbr.glb")
OUT_PNG = os.environ.get("WPN01_OUT_PNG", "/tmp/preview_wpn01_cz75.png")

os.makedirs(TEX_CACHE, exist_ok=True)
os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
os.makedirs(os.path.dirname(OUT_PNG), exist_ok=True)


def ensure_polyhaven_textures():
    """Ensure CC0 1K Poly Haven PBR maps exist locally (downloads via curl if missing)."""
    needed = {
        "blue_metal_plate": ["Diffuse", "Rough", "nor_gl"],
        "american_walnut_veneer": ["Diffuse", "Rough", "nor_gl"],
    }
    paths = {}
    for asset, maps in needed.items():
        paths[asset] = {}
        missing = []
        for m in maps:
            p = os.path.join(TEX_CACHE, f"{asset}_{m}_1k.jpg")
            if os.path.exists(p) and os.path.getsize(p) > 1000:
                paths[asset][m] = p
            else:
                missing.append(m)
        if missing:
            req = urllib.request.Request(
                f"https://api.polyhaven.com/files/{asset}",
                headers={"User-Agent": UA},
            )
            with urllib.request.urlopen(req, timeout=25) as resp:
                data = json.loads(resp.read().decode())
            for m in missing:
                if m in data and "1k" in data[m]:
                    fmt = "jpg" if "jpg" in data[m]["1k"] else "png"
                    url = data[m]["1k"][fmt]["url"]
                    out = os.path.join(TEX_CACHE, f"{asset}_{m}_1k.{fmt}")
                    subprocess.run(
                        ["curl", "-fsSL", "--retry", "5", "-A", UA, "-o", out, url],
                        check=True,
                    )
                    paths[asset][m] = out
    return paths


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_img(filepath, colorspace="sRGB"):
    img = bpy.data.images.load(filepath, check_existing=True)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    return img


def make_downscaled_glb_copy(src_path, dst_path, max_dim=384):
    if os.path.exists(dst_path):
        return dst_path
    try:
        from PIL import Image
        im = Image.open(src_path)
        im.thumbnail((max_dim, max_dim))
        im.save(dst_path, "JPEG", quality=72, optimize=True)
        return dst_path
    except Exception:
        return src_path


# ---------------------------------------------------------------------------
# PBR Material Builders
# ---------------------------------------------------------------------------
def build_materials(tex_paths):
    mats = {}

    # 1. Worn Blued Steel (Slide & Frame) — Poly Haven blue_metal_plate + sharp-edge wear
    m_blued = bpy.data.materials.new("Mat_CZ75_BluedSteel_Worn")
    m_blued.use_nodes = True
    nt = m_blued.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (4.0, 4.0, 4.0)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    img_diff = nt.nodes.new("ShaderNodeTexImage")
    img_diff.image = load_img(tex_paths["blue_metal_plate"]["Diffuse"], "sRGB")
    img_diff.projection = "BOX"
    img_diff.projection_blend = 0.2
    nt.links.new(mp.outputs["Vector"], img_diff.inputs["Vector"])

    img_rough = nt.nodes.new("ShaderNodeTexImage")
    img_rough.image = load_img(tex_paths["blue_metal_plate"]["Rough"], "Non-Color")
    img_rough.projection = "BOX"
    img_rough.projection_blend = 0.2
    nt.links.new(mp.outputs["Vector"], img_rough.inputs["Vector"])

    img_nor = nt.nodes.new("ShaderNodeTexImage")
    img_nor.image = load_img(tex_paths["blue_metal_plate"]["nor_gl"], "Non-Color")
    img_nor.projection = "BOX"
    img_nor.projection_blend = 0.2
    nt.links.new(mp.outputs["Vector"], img_nor.inputs["Vector"])

    # Calibrated sharp-edge wear mask (Pointiness > 0.545 modulated by fine micro-noise)
    geom = nt.nodes.new("ShaderNodeNewGeometry")
    noise = nt.nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 55.0
    noise.inputs["Detail"].default_value = 6.0
    noise.inputs["Roughness"].default_value = 0.65
    nt.links.new(tc.outputs["Object"], noise.inputs["Vector"])

    ramp_pt = nt.nodes.new("ShaderNodeValToRGB")
    ramp_pt.color_ramp.elements[0].position = 0.542
    ramp_pt.color_ramp.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    ramp_pt.color_ramp.elements[1].position = 0.610
    ramp_pt.color_ramp.elements[1].color = (1.0, 1.0, 1.0, 1.0)
    nt.links.new(geom.outputs["Pointiness"], ramp_pt.inputs["Fac"])

    mix_wear = nt.nodes.new("ShaderNodeMath")
    mix_wear.operation = "MULTIPLY"
    nt.links.new(ramp_pt.outputs["Color"], mix_wear.inputs[0])
    nt.links.new(noise.outputs["Fac"], mix_wear.inputs[1])

    wear_boost = nt.nodes.new("ShaderNodeMapRange")
    wear_boost.inputs["From Min"].default_value = 0.18
    wear_boost.inputs["From Max"].default_value = 0.55
    wear_boost.inputs["To Min"].default_value = 0.0
    wear_boost.inputs["To Max"].default_value = 0.72
    wear_boost.clamp = True
    nt.links.new(mix_wear.outputs["Value"], wear_boost.inputs["Value"])

    # Deep classic Czech blued-steel gunmetal (#121822)
    hsv_blue = nt.nodes.new("ShaderNodeHueSaturation")
    hsv_blue.inputs["Saturation"].default_value = 0.45
    hsv_blue.inputs["Value"].default_value = 0.14
    nt.links.new(img_diff.outputs["Color"], hsv_blue.inputs["Color"])

    mix_blue_tint = nt.nodes.new("ShaderNodeMix")
    mix_blue_tint.data_type = "RGBA"
    mix_blue_tint.blend_type = "MULTIPLY"
    mix_blue_tint.inputs[0].default_value = 0.85
    mix_blue_tint.inputs[7].default_value = (0.28, 0.36, 0.48, 1.0)
    nt.links.new(hsv_blue.outputs["Color"], mix_blue_tint.inputs[6])

    # Blend silver bare-steel wear onto slide/frame corners & holster edges
    mix_col = nt.nodes.new("ShaderNodeMix")
    mix_col.data_type = "RGBA"
    mix_col.inputs[7].default_value = (0.48, 0.52, 0.57, 1.0)
    nt.links.new(wear_boost.outputs["Result"], mix_col.inputs[0])
    nt.links.new(mix_blue_tint.outputs[2], mix_col.inputs[6])
    nt.links.new(mix_col.outputs[2], bsdf.inputs["Base Color"])

    rough_map = nt.nodes.new("ShaderNodeMapRange")
    rough_map.inputs["To Min"].default_value = 0.24
    rough_map.inputs["To Max"].default_value = 0.42
    nt.links.new(img_rough.outputs["Color"], rough_map.inputs["Value"])

    rough_mix = nt.nodes.new("ShaderNodeMix")
    rough_mix.data_type = "FLOAT"
    rough_mix.inputs[3].default_value = 0.16
    nt.links.new(wear_boost.outputs["Result"], rough_mix.inputs[0])
    nt.links.new(rough_map.outputs["Result"], rough_mix.inputs[2])
    nt.links.new(rough_mix.outputs[0], bsdf.inputs["Roughness"])

    bsdf.inputs["Metallic"].default_value = 0.90

    nrm = nt.nodes.new("ShaderNodeNormalMap")
    nrm.inputs["Strength"].default_value = 0.18
    nt.links.new(img_nor.outputs["Color"], nrm.inputs["Color"])
    nt.links.new(nrm.outputs["Normal"], bsdf.inputs["Normal"])

    mats["blued_steel"] = m_blued

    # 2. Polished Bare Steel (Barrel hood, trigger, hammer, internal rail wear)
    m_steel = bpy.data.materials.new("Mat_CZ75_PolishedSteel")
    m_steel.use_nodes = True
    bsdf = m_steel.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.58, 0.60, 0.64, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.96
    bsdf.inputs["Roughness"].default_value = 0.20
    mats["polished_steel"] = m_steel

    # 3. Dark Parkerized Steel (Magazine body, controls, sights, screws)
    m_mag = bpy.data.materials.new("Mat_CZ75_MagSteel")
    m_mag.use_nodes = True
    bsdf = m_mag.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.04, 0.046, 0.056, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.85
    bsdf.inputs["Roughness"].default_value = 0.38
    mats["mag_steel"] = m_mag

    # 4. Rich Oiled Turkish Walnut Checkered Grip (Poly Haven american_walnut_veneer)
    m_walnut = bpy.data.materials.new("Mat_CZ75_Walnut_Checkered")
    m_walnut.use_nodes = True
    nt = m_walnut.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (8.0, 8.0, 8.0)
    nt.links.new(tc.outputs["Object"], mp.inputs["Vector"])

    w_diff = nt.nodes.new("ShaderNodeTexImage")
    w_diff.image = load_img(tex_paths["american_walnut_veneer"]["Diffuse"], "sRGB")
    w_diff.projection = "BOX"
    w_diff.projection_blend = 0.15
    nt.links.new(mp.outputs["Vector"], w_diff.inputs["Vector"])

    w_rough = nt.nodes.new("ShaderNodeTexImage")
    w_rough.image = load_img(tex_paths["american_walnut_veneer"]["Rough"], "Non-Color")
    w_rough.projection = "BOX"
    w_rough.projection_blend = 0.15
    nt.links.new(mp.outputs["Vector"], w_rough.inputs["Vector"])

    w_nor = nt.nodes.new("ShaderNodeTexImage")
    w_nor.image = load_img(tex_paths["american_walnut_veneer"]["nor_gl"], "Non-Color")
    w_nor.projection = "BOX"
    w_nor.projection_blend = 0.15
    nt.links.new(mp.outputs["Vector"], w_nor.inputs["Vector"])

    # Deep rich walnut stain matching real CZ-75 Turkish walnut reference
    mix_stain = nt.nodes.new("ShaderNodeMix")
    mix_stain.data_type = "RGBA"
    mix_stain.blend_type = "MULTIPLY"
    mix_stain.inputs[0].default_value = 1.0
    mix_stain.inputs[7].default_value = (0.34, 0.15, 0.055, 1.0)
    nt.links.new(w_diff.outputs["Color"], mix_stain.inputs[6])
    nt.links.new(mix_stain.outputs[2], bsdf.inputs["Base Color"])

    w_rmap = nt.nodes.new("ShaderNodeMapRange")
    w_rmap.inputs["To Min"].default_value = 0.36
    w_rmap.inputs["To Max"].default_value = 0.64
    nt.links.new(w_rough.outputs["Color"], w_rmap.inputs["Value"])
    nt.links.new(w_rmap.outputs["Result"], bsdf.inputs["Roughness"])
    bsdf.inputs["Metallic"].default_value = 0.0

    # Tactile diamond checkering bump
    mp_c1 = nt.nodes.new("ShaderNodeMapping")
    mp_c1.inputs["Rotation"].default_value = (math.radians(45), 0.0, 0.0)
    nt.links.new(tc.outputs["Object"], mp_c1.inputs["Vector"])

    mp_c2 = nt.nodes.new("ShaderNodeMapping")
    mp_c2.inputs["Rotation"].default_value = (math.radians(-45), 0.0, 0.0)
    nt.links.new(tc.outputs["Object"], mp_c2.inputs["Vector"])

    wav1 = nt.nodes.new("ShaderNodeTexWave")
    wav1.wave_type = "BANDS"
    wav1.bands_direction = "Z"
    wav1.wave_profile = "SAW"
    wav1.inputs["Scale"].default_value = 68.0
    nt.links.new(mp_c1.outputs["Vector"], wav1.inputs["Vector"])

    wav2 = nt.nodes.new("ShaderNodeTexWave")
    wav2.wave_type = "BANDS"
    wav2.bands_direction = "Z"
    wav2.wave_profile = "SAW"
    wav2.inputs["Scale"].default_value = 68.0
    nt.links.new(mp_c2.outputs["Vector"], wav2.inputs["Vector"])

    mul_chk = nt.nodes.new("ShaderNodeMath")
    mul_chk.operation = "MULTIPLY"
    nt.links.new(wav1.outputs["Fac"], mul_chk.inputs[0])
    nt.links.new(wav2.outputs["Fac"], mul_chk.inputs[1])

    nrm_w = nt.nodes.new("ShaderNodeNormalMap")
    nrm_w.inputs["Strength"].default_value = 0.35
    nt.links.new(w_nor.outputs["Color"], nrm_w.inputs["Color"])

    bump_chk = nt.nodes.new("ShaderNodeBump")
    bump_chk.inputs["Strength"].default_value = 0.70
    bump_chk.inputs["Distance"].default_value = 0.0014
    nt.links.new(mul_chk.outputs["Value"], bump_chk.inputs["Height"])
    nt.links.new(nrm_w.outputs["Normal"], bump_chk.inputs["Normal"])
    nt.links.new(bump_chk.outputs["Normal"], bsdf.inputs["Normal"])

    mats["walnut_checkered"] = m_walnut

    # 5. Matte Black Polymer (Mag baseplate)
    m_poly = bpy.data.materials.new("Mat_CZ75_Polymer")
    m_poly.use_nodes = True
    bsdf = m_poly.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.035, 0.037, 0.042, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.0
    bsdf.inputs["Roughness"].default_value = 0.54
    mats["polymer"] = m_poly

    # 6. 9x19mm Brass Casing
    m_brass = bpy.data.materials.new("Mat_9mm_Brass")
    m_brass.use_nodes = True
    bsdf = m_brass.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.86, 0.65, 0.22, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.96
    bsdf.inputs["Roughness"].default_value = 0.22
    mats["brass"] = m_brass

    # 7. Copper Jacket (9mm FMJ bullet nose)
    m_copper = bpy.data.materials.new("Mat_9mm_CopperFMJ")
    m_copper.use_nodes = True
    bsdf = m_copper.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.80, 0.40, 0.20, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.94
    bsdf.inputs["Roughness"].default_value = 0.24
    mats["copper"] = m_copper

    # 8. Sight White Dot & Safety Red Dot
    m_white = bpy.data.materials.new("Mat_SightDot_White")
    m_white.use_nodes = True
    bsdf = m_white.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.96, 0.98, 0.92, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.22
    mats["sight_white"] = m_white

    m_red = bpy.data.materials.new("Mat_Safety_RedDot")
    m_red.use_nodes = True
    bsdf = m_red.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.85, 0.04, 0.04, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.28
    mats["safety_red"] = m_red

    return mats


# ---------------------------------------------------------------------------
# Mesh Utility Helpers (Native Blender: +Y forward, +Z up, +X right)
# ---------------------------------------------------------------------------
def create_mesh_obj(name, bm, mat, parent=None, bevel_w=0.0007, bevel_seg=2, smooth=True):
    bmesh.ops.remove_doubles(bm, verts=bm.verts, dist=0.0001)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat:
        obj.data.materials.append(mat)
    if parent:
        obj.parent = parent

    if bevel_w and bevel_w > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_w
        mod.segments = bevel_seg
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(32)

    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
        obj.data.use_auto_smooth = True
        obj.data.auto_smooth_angle = math.radians(38)

    return obj


def add_box(bm, center, size, rot=(0, 0, 0)):
    mat = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ Matrix.Diagonal((size[0], size[1], size[2], 1.0)))


def add_cyl(bm, center, radius, depth, segs=24, rot=(0, 0, 0)):
    mat = Matrix.Translation(center) @ Euler(rot, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius,
        depth=depth,
        matrix=mat,
    )


def add_extruded_yz_along_x(bm, pts_yz, width_x, x_center=0.0):
    x0 = x_center - width_x * 0.5
    x1 = x_center + width_x * 0.5
    v_l = [bm.verts.new((x0, y, z)) for (y, z) in pts_yz]
    v_r = [bm.verts.new((x1, y, z)) for (y, z) in pts_yz]
    bm.faces.new(v_l)
    bm.faces.new(list(reversed(v_r)))
    n = len(pts_yz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v_l[i], v_l[j], v_r[j], v_r[i]])


def add_extruded_xz_along_y(bm, pts_xz, y_start, y_end):
    v0 = [bm.verts.new((x, y_start, z)) for (x, z) in pts_xz]
    v1 = [bm.verts.new((x, y_end, z)) for (x, z) in pts_xz]
    bm.faces.new(list(reversed(v0)))
    bm.faces.new(v1)
    n = len(pts_xz)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new([v0[i], v0[j], v1[j], v1[i]])


def apply_all_modifiers(obj):
    bpy.context.view_layer.objects.active = obj
    for mod in list(obj.modifiers):
        try:
            bpy.ops.object.modifier_apply(modifier=mod.name)
        except Exception:
            pass


def boolean_cut(target_obj, cutter_obj, solver="FAST"):
    mod = target_obj.modifiers.new("BoolCut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.solver = solver
    mod.object = cutter_obj
    bpy.context.view_layer.objects.active = target_obj
    bpy.ops.object.modifier_apply(modifier=mod.name)
    bpy.data.objects.remove(cutter_obj, do_unlink=True)
    assert len(target_obj.data.polygons) > 0, f"Boolean cut emptied {target_obj.name}!"


# ---------------------------------------------------------------------------
# CZ-75 Hero Weapon Geometry
# ---------------------------------------------------------------------------
def build_cz75_weapon(mats):
    root = bpy.data.objects.new("WPN01_CZ75_Root", None)
    bpy.context.collection.objects.link(root)

    # 1. FRAME (high-walled internal slide rails + smooth Pre-B trigger guard)
    bm_frame = bmesh.new()
    frame_yz = [
        (0.146, 0.0175),
        (0.146, 0.0055),
        (0.072, 0.0045),
        (0.068, -0.007),
        (0.014, -0.007),
        (-0.012, -0.092),
        (-0.056, -0.096),
        (-0.038, -0.028),
        (-0.044, -0.002),
        (-0.056, 0.007),
        (-0.048, 0.014),
        (-0.036, 0.0185),
        (0.090, 0.0185),
        (0.098, 0.0175),
    ]
    add_extruded_yz_along_x(bm_frame, frame_yz, width_x=0.0274)
    frame_obj = create_mesh_obj("Frame_Steel", bm_frame, mats["blued_steel"], parent=root, bevel_w=0.0008, bevel_seg=2)

    # Smooth continuous rounded Pre-B Trigger Guard (clean extruded oval minus inner oval)
    bm_tg = bmesh.new()
    add_cyl(bm_tg, center=(0.0, 0.041, -0.012), radius=0.028, depth=0.0115, segs=32, rot=(0, math.radians(90), 0))
    bmesh.ops.scale(bm_tg, vec=(1.0, 1.15, 0.88), verts=bm_tg.verts, space=Matrix.Translation((0.0, -0.041, 0.012)))
    tg_obj = create_mesh_obj("Frame_TriggerGuard", bm_tg, mats["blued_steel"], parent=frame_obj, bevel_w=0.0008, bevel_seg=2)

    bm_tg_in = bmesh.new()
    add_cyl(bm_tg_in, center=(0.0, 0.041, -0.012), radius=0.022, depth=0.024, segs=32, rot=(0, math.radians(90), 0))
    bmesh.ops.scale(bm_tg_in, vec=(1.0, 1.15, 0.88), verts=bm_tg_in.verts, space=Matrix.Translation((0.0, -0.041, 0.012)))
    # Trim top half of trigger guard above frame bottom
    add_box(bm_tg_in, center=(0.0, 0.041, 0.012), size=(0.030, 0.080, 0.034))
    tg_cutter = create_mesh_obj("_tmp_tg_cut", bm_tg_in, None, bevel_w=0)
    boolean_cut(tg_obj, tg_cutter, solver="FAST")

    # Cut internal slide-rail channel in top of frame
    bm_rail_cut = bmesh.new()
    add_box(bm_rail_cut, center=(0.0, 0.056, 0.0185), size=(0.0218, 0.195, 0.012))
    rail_cutter = create_mesh_obj("_tmp_rail_cut", bm_rail_cut, None, bevel_w=0)
    boolean_cut(frame_obj, rail_cutter, solver="FAST")

    # Cut magazine well opening inside bottom of grip
    bm_mag_cut = bmesh.new()
    add_box(bm_mag_cut, center=(0.0, -0.024, -0.056), size=(0.0185, 0.031, 0.092), rot=(math.radians(-18), 0, 0))
    mag_cutter = create_mesh_obj("_tmp_mag_cut", bm_mag_cut, None, bevel_w=0)
    boolean_cut(frame_obj, mag_cutter, solver="FAST")

    # Bright-worn steel internal rail guide strips
    bm_rails = bmesh.new()
    for sx in (-0.0112, 0.0112):
        add_box(bm_rails, center=(sx, 0.048, 0.0160), size=(0.0018, 0.145, 0.0022))
    create_mesh_obj("Frame_InternalRails_Worn", bm_rails, mats["polished_steel"], parent=frame_obj, bevel_w=0.0002)

    # 2. SLIDE (watertight tapered manifold riding inside frame rails)
    bm_slide = bmesh.new()
    slide_xz = [
        (-0.0106, 0.0130),
        (-0.0106, 0.0255),
        (-0.0094, 0.0332),
        (-0.0060, 0.0370),
        (0.0060, 0.0370),
        (0.0094, 0.0332),
        (0.0106, 0.0255),
        (0.0106, 0.0130),
    ]
    add_extruded_xz_along_y(bm_slide, slide_xz, y_start=-0.038, y_end=0.152)
    slide_obj = create_mesh_obj("Slide_Steel", bm_slide, mats["blued_steel"], parent=root, bevel_w=0.0007, bevel_seg=2)

    # Ejection Port cut (+X right & top)
    bm_ep = bmesh.new()
    add_box(bm_ep, center=(0.0055, 0.044, 0.0315), size=(0.016, 0.033, 0.015))
    ep_cutter = create_mesh_obj("_tmp_ep_cut", bm_ep, None, bevel_w=0)
    boolean_cut(slide_obj, ep_cutter, solver="FAST")

    # Muzzle Bore & Recoil Spring Guide Holes
    bm_bore = bmesh.new()
    add_cyl(bm_bore, center=(0.0, 0.150, 0.0240), radius=0.0068, depth=0.024, segs=24, rot=(math.radians(90), 0, 0))
    add_cyl(bm_bore, center=(0.0, 0.146, 0.0120), radius=0.0044, depth=0.020, segs=20, rot=(math.radians(90), 0, 0))
    bore_cutter = create_mesh_obj("_tmp_bore_cut", bm_bore, None, bevel_w=0)
    boolean_cut(slide_obj, bore_cutter, solver="FAST")

    # 13 Rear Slide Serrations
    bm_serr = bmesh.new()
    for i in range(13):
        y_pos = -0.006 - i * 0.0022
        for sx in (-0.0108, 0.0108):
            add_box(bm_serr, center=(sx, y_pos, 0.0260), size=(0.0018, 0.0010, 0.014))
    serr_cutter = create_mesh_obj("_tmp_serr_cut", bm_serr, None, bevel_w=0)
    boolean_cut(slide_obj, serr_cutter, solver="FAST")

    # External Extractor bar
    bm_ext = bmesh.new()
    add_box(bm_ext, center=(0.0104, 0.014, 0.0255), size=(0.0016, 0.028, 0.0042))
    create_mesh_obj("Slide_Extractor", bm_ext, mats["mag_steel"], parent=slide_obj, bevel_w=0.0002)

    # Iron Sights + 3 White Dots
    bm_sights = bmesh.new()
    front_sight_yz = [
        (0.147, 0.0362),
        (0.135, 0.0362),
        (0.145, 0.0418),
        (0.147, 0.0418),
    ]
    add_extruded_yz_along_x(bm_sights, front_sight_yz, width_x=0.0032)
    for sx in (-0.0048, 0.0048):
        add_box(bm_sights, center=(sx, -0.026, 0.0398), size=(0.0044, 0.0095, 0.0062))
    add_box(bm_sights, center=(0.0, -0.026, 0.0372), size=(0.0140, 0.0095, 0.0024))
    create_mesh_obj("Slide_IronSights", bm_sights, mats["mag_steel"], parent=slide_obj, bevel_w=0.0003)

    bm_dots = bmesh.new()
    add_cyl(bm_dots, center=(0.0, 0.1352, 0.0398), radius=0.0009, depth=0.0012, segs=12, rot=(math.radians(90), 0, 0))
    add_cyl(bm_dots, center=(-0.0046, -0.0308, 0.0398), radius=0.0009, depth=0.0010, segs=12, rot=(math.radians(90), 0, 0))
    add_cyl(bm_dots, center=(0.0046, -0.0308, 0.0398), radius=0.0009, depth=0.0010, segs=12, rot=(math.radians(90), 0, 0))
    create_mesh_obj("Slide_SightDots", bm_dots, mats["sight_white"], parent=slide_obj, bevel_w=0)

    # 3. BARREL
    bm_barrel = bmesh.new()
    add_cyl(bm_barrel, center=(0.0, 0.096, 0.0240), radius=0.0063, depth=0.116, segs=28, rot=(math.radians(90), 0, 0))
    add_box(bm_barrel, center=(0.0, 0.044, 0.0260), size=(0.0142, 0.031, 0.0135))
    add_cyl(bm_barrel, center=(0.0, 0.145, 0.0120), radius=0.0038, depth=0.016, segs=18, rot=(math.radians(90), 0, 0))
    barrel_obj = create_mesh_obj("Barrel_9mm", bm_barrel, mats["polished_steel"], parent=root, bevel_w=0.0004)

    bm_bcut = bmesh.new()
    add_cyl(bm_bcut, center=(0.0, 0.155, 0.0240), radius=0.0045, depth=0.028, segs=24, rot=(math.radians(90), 0, 0))
    bcut_obj = create_mesh_obj("_tmp_bcut", bm_bcut, None, bevel_w=0)
    boolean_cut(barrel_obj, bcut_obj, solver="FAST")

    # 4. CHECKERED WALNUT GRIP PANELS
    grip_yz = [
        (0.004, -0.018),
        (-0.016, -0.088),
        (-0.049, -0.091),
        (-0.034, -0.031),
        (-0.028, -0.012),
    ]
    for side, name in ((-1, "Grip_Walnut_L"), (1, "Grip_Walnut_R")):
        bm_g = bmesh.new()
        add_extruded_yz_along_x(bm_g, grip_yz, width_x=0.0048, x_center=side * 0.0148)
        create_mesh_obj(name, bm_g, mats["walnut_checkered"], parent=frame_obj, bevel_w=0.0012, bevel_seg=3)

        bm_sc = bmesh.new()
        add_cyl(
            bm_sc,
            center=(side * 0.0170, -0.025, -0.056),
            radius=0.0032,
            depth=0.0020,
            segs=18,
            rot=(0, math.radians(90), 0),
        )
        create_mesh_obj(f"GripScrew_{name[-1]}", bm_sc, mats["mag_steel"], parent=frame_obj, bevel_w=0.0002)

    # 5. CONTROLS
    bm_trig = bmesh.new()
    trig_yz = [
        (0.040, -0.004),
        (0.038, -0.014),
        (0.042, -0.024),
        (0.046, -0.026),
        (0.043, -0.015),
        (0.045, -0.004),
    ]
    add_extruded_yz_along_x(bm_trig, trig_yz, width_x=0.0055)
    create_mesh_obj("Trigger_DA", bm_trig, mats["polished_steel"], parent=frame_obj, bevel_w=0.0005)

    bm_ham = bmesh.new()
    ham_yz = [
        (-0.034, 0.012),
        (-0.037, 0.025),
        (-0.049, 0.028),
        (-0.052, 0.024),
        (-0.044, 0.017),
        (-0.040, 0.010),
    ]
    add_extruded_yz_along_x(bm_ham, ham_yz, width_x=0.0068)
    create_mesh_obj("Hammer_Spur", bm_ham, mats["polished_steel"], parent=frame_obj, bevel_w=0.0005)

    bm_saf = bmesh.new()
    add_box(bm_saf, center=(-0.0156, -0.022, 0.0075), size=(0.0042, 0.020, 0.0062), rot=(math.radians(8), 0, 0))
    create_mesh_obj("Safety_Lever", bm_saf, mats["mag_steel"], parent=frame_obj, bevel_w=0.0006)

    bm_rdot = bmesh.new()
    add_cyl(bm_rdot, center=(-0.0140, -0.016, 0.0120), radius=0.0014, depth=0.0008, segs=12, rot=(0, math.radians(90), 0))
    create_mesh_obj("Safety_RedDot", bm_rdot, mats["safety_red"], parent=frame_obj, bevel_w=0)

    bm_ss = bmesh.new()
    add_box(bm_ss, center=(-0.0155, 0.030, 0.0075), size=(0.0038, 0.028, 0.0052))
    add_cyl(bm_ss, center=(0.0, 0.042, 0.0075), radius=0.0030, depth=0.0298, segs=16, rot=(0, math.radians(90), 0))
    create_mesh_obj("SlideStop_Lever", bm_ss, mats["mag_steel"], parent=frame_obj, bevel_w=0.0005)

    bm_mr = bmesh.new()
    add_cyl(bm_mr, center=(-0.0150, 0.009, -0.014), radius=0.0036, depth=0.0040, segs=16, rot=(0, math.radians(90), 0))
    create_mesh_obj("MagRelease_Btn", bm_mr, mats["mag_steel"], parent=frame_obj, bevel_w=0.0004)

    # 6. DETACHABLE 12-ROUND MAGAZINE
    mag_obj = build_cz75_magazine(mats, name="Magazine_12rd", parent=root)
    mag_obj.location = (0.0, -0.024, -0.056)
    mag_obj.rotation_euler = (math.radians(-18.0), 0.0, 0.0)

    # 7. GODOT SOCKETS
    muzzle_sock = bpy.data.objects.new("Muzzle_Socket", None)
    muzzle_sock.empty_display_size = 0.012
    muzzle_sock.location = (0.0, 0.155, 0.0240)
    muzzle_sock.parent = root
    bpy.context.collection.objects.link(muzzle_sock)

    ej_sock = bpy.data.objects.new("EjectionPort_Socket", None)
    ej_sock.empty_display_size = 0.010
    ej_sock.location = (0.012, 0.044, 0.030)
    ej_sock.parent = root
    bpy.context.collection.objects.link(ej_sock)

    return root, slide_obj, mag_obj


def build_cz75_magazine(mats, name="Magazine_12rd", parent=None):
    """Build 12-rd double-stack CZ-75 magazine with 6 staggered rear witness holes & brass."""
    mag_root = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(mag_root)
    if parent:
        mag_root.parent = parent

    bm_tube = bmesh.new()
    add_box(bm_tube, center=(0.0, 0.0, 0.0), size=(0.0168, 0.0295, 0.098))
    tube_obj = create_mesh_obj(f"{name}_Body", bm_tube, mats["mag_steel"], parent=mag_root, bevel_w=0.0010, bevel_seg=2)

    bm_holes = bmesh.new()
    for idx in range(6):
        z_h = 0.028 - idx * 0.0115
        x_off = -0.0032 if (idx % 2 == 0) else 0.0032
        add_cyl(bm_holes, center=(x_off, -0.0145, z_h), radius=0.0020, depth=0.006, segs=14, rot=(math.radians(90), 0, 0))
    hole_cutter = create_mesh_obj("_tmp_wh_cut", bm_holes, None, bevel_w=0)
    boolean_cut(tube_obj, hole_cutter, solver="FAST")

    bm_brass = bmesh.new()
    for idx in range(6):
        z_h = 0.028 - idx * 0.0115
        add_cyl(bm_brass, center=(0.0, -0.002, z_h), radius=0.0048, depth=0.022, segs=14, rot=(math.radians(90), 0, 0))
    add_cyl(bm_brass, center=(0.0, -0.001, 0.049), radius=0.0049, depth=0.019, segs=18, rot=(math.radians(90), 0, 0))
    create_mesh_obj(f"{name}_BrassStack", bm_brass, mats["brass"], parent=mag_root, bevel_w=0.0002)

    bm_nose = bmesh.new()
    bmesh.ops.create_uvsphere(
        bm_nose,
        u_segments=16,
        v_segments=10,
        radius=0.0045,
        matrix=Matrix.Translation((0.0, 0.011, 0.049)) @ Matrix.Diagonal((1.0, 1.45, 1.0, 1.0)),
    )
    create_mesh_obj(f"{name}_TopBullet", bm_nose, mats["copper"], parent=mag_root, bevel_w=0)

    bm_base = bmesh.new()
    add_box(bm_base, center=(0.0, -0.001, -0.052), size=(0.0225, 0.0365, 0.0095))
    create_mesh_obj(f"{name}_Baseplate", bm_base, mats["polymer"], parent=mag_root, bevel_w=0.0012, bevel_seg=2)

    return mag_root


def build_9mm_brass_casing(mats, name="BrassCasing_9x19", parent=None):
    """Build 9x19mm Parabellum spent brass casing (19.15mm tall, 9.93mm rim)."""
    bm = bmesh.new()
    profile = [
        (0.0022, 0.0000),
        (0.00495, 0.0000),
        (0.00495, 0.0012),
        (0.00415, 0.0017),
        (0.00415, 0.0027),
        (0.00495, 0.0033),
        (0.00482, 0.01915),
        (0.00445, 0.01915),
        (0.00445, 0.0040),
        (0.0000, 0.0035),
    ]
    segs = 24
    rings = []
    for r, z in profile:
        ring = []
        for s in range(segs):
            ang = 2.0 * math.pi * s / segs
            ring.append(bm.verts.new((r * math.cos(ang), r * math.sin(ang), z)))
        rings.append(ring)

    for i in range(len(rings) - 1):
        r0, r1 = rings[i], rings[i + 1]
        for s in range(segs):
            sn = (s + 1) % segs
            bm.faces.new([r0[s], r0[sn], r1[sn], r1[s]])

    casing_obj = create_mesh_obj(name, bm, mats["brass"], parent=parent, bevel_w=0.00012, bevel_seg=1)

    bm_p = bmesh.new()
    add_cyl(bm_p, center=(0.0, 0.0, 0.0003), radius=0.0022, depth=0.0006, segs=16)
    create_mesh_obj(f"{name}_Primer", bm_p, mats["polished_steel"], parent=casing_obj, bevel_w=0)
    return casing_obj


# ---------------------------------------------------------------------------
# Studio Stage & Cycles Render Setup
# ---------------------------------------------------------------------------
def build_studio_and_render(mats, weapon_root, casing_proto):
    studio_objs = []

    # Showcase 12-rd magazine angled in foreground showing rear witness holes + brass
    showcase_mag = build_cz75_magazine(mats, name="_Studio_ShowcaseMag", parent=None)
    showcase_mag.location = (0.055, 0.055, -0.088)
    showcase_mag.rotation_euler = (math.radians(88), math.radians(12), math.radians(122))
    studio_objs.append(showcase_mag)

    # 4 spent 9mm brass casings resting on workbench (top Z = -0.098)
    casing_spots = [
        ((0.048, 0.118, -0.093), (math.radians(90), 0.0, math.radians(38))),
        ((0.072, 0.104, -0.093), (math.radians(90), 0.0, math.radians(-52))),
        ((0.062, 0.132, -0.098), (0.0, 0.0, math.radians(15))),
        ((0.025, 0.138, -0.093), (math.radians(90), 0.0, math.radians(82))),
    ]
    for idx, (loc, rot) in enumerate(casing_spots):
        c = build_9mm_brass_casing(mats, name=f"_Studio_Casing_{idx}")
        c.location = loc
        c.rotation_euler = rot
        studio_objs.append(c)

    # Dark slate workbench surface
    bm_floor = bmesh.new()
    add_box(bm_floor, center=(0.0, 0.05, -0.103), size=(2.4, 2.4, 0.010))
    m_table = bpy.data.materials.new("_Studio_TableMat")
    m_table.use_nodes = True
    bsdf = m_table.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.022, 0.024, 0.028, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.78
    bsdf.inputs["Metallic"].default_value = 0.04
    floor_obj = create_mesh_obj("_Studio_Workbench", bm_floor, m_table, bevel_w=0)
    studio_objs.append(floor_obj)

    # Calibrated 3-Point Studio Lighting (realistic wattage for 0.4m scale)
    def add_area_light(name, loc, target, energy, size, color):
        ld = bpy.data.lights.new(name, type="AREA")
        ld.energy = energy
        ld.size = size
        ld.color = color
        lo = bpy.data.objects.new(name, ld)
        bpy.context.collection.objects.link(lo)
        lo.location = loc
        direction = Vector(target) - Vector(loc)
        lo.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lo

    aim = (0.015, 0.048, -0.032)
    l_key = add_area_light("_Studio_KeyLight", (0.36, 0.24, 0.28), aim, 4.2, 0.35, (1.0, 0.94, 0.86))
    l_rim = add_area_light("_Studio_RimLight", (-0.30, -0.15, 0.26), aim, 5.5, 0.28, (0.72, 0.85, 1.0))
    l_fill = add_area_light("_Studio_FillLight", (0.32, -0.22, 0.08), aim, 1.8, 0.45, (0.88, 0.93, 1.0))
    studio_objs.extend([l_key, l_rim, l_fill])

    # Hero 3/4 Camera framing full CZ-75, showcase 12-rd witness-hole mag, and 9mm brass casings
    cam_data = bpy.data.cameras.new("_Studio_Cam")
    cam_data.lens = 50.0
    cam_obj = bpy.data.objects.new("_Studio_Cam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (0.40, 0.14, 0.13)
    cam_dir = Vector((0.012, 0.048, -0.036)) - cam_obj.location
    cam_obj.rotation_euler = cam_dir.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj
    studio_objs.append(cam_obj)

    # Cycles CPU Render Settings (exact spec)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False

    world = bpy.data.worlds.new("_Studio_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.018, 0.022, 0.030, 1.0)
        bg.inputs["Strength"].default_value = 0.45
    world.cycles.sampling_method = "MANUAL"
    world.cycles.sample_map_resolution = 128

    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGB"
    scene.render.image_settings.compression = 100
    scene.render.filepath = OUT_PNG

    casing_proto.hide_render = True
    for ch in casing_proto.children:
        ch.hide_render = True

    bpy.ops.render.render(write_still=True)

    casing_proto.hide_render = False
    for ch in casing_proto.children:
        ch.hide_render = False

    for obj in studio_objs:
        for ch in list(obj.children):
            bpy.data.objects.remove(ch, do_unlink=True)
        if obj.name in bpy.data.objects:
            bpy.data.objects.remove(obj, do_unlink=True)


# ---------------------------------------------------------------------------
# GLB Export (Compact 384px JPEG PBR textures for Godot 4.3 Forward+)
# ---------------------------------------------------------------------------
def export_godot_glb(tex_paths):
    for img in bpy.data.images:
        if img.filepath and os.path.exists(img.filepath):
            base = os.path.basename(img.filepath)
            compact = os.path.join(TEX_CACHE, f"glb384_{base}")
            make_downscaled_glb_copy(img.filepath, compact, max_dim=384)
            img.filepath = compact
            img.reload()

    bpy.ops.object.select_all(action="DESELECT")
    for obj in list(bpy.data.objects):
        if obj.type == "MESH":
            apply_all_modifiers(obj)
            assert len(obj.data.polygons) > 0, f"Empty mesh before export: {obj.name}"

    bpy.ops.object.select_all(action="SELECT")
    bpy.ops.export_scene.gltf(
        filepath=OUT_GLB,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
    )


def main():
    tex_paths = ensure_polyhaven_textures()
    clear_scene()
    mats = build_materials(tex_paths)
    weapon_root, _slide, _mag = build_cz75_weapon(mats)

    casing_proto = build_9mm_brass_casing(mats, name="BrassCasing_9x19")
    casing_proto.location = (0.10, 0.0, 0.0)

    build_studio_and_render(mats, weapon_root, casing_proto)
    export_godot_glb(tex_paths)

    print(f"WPN01_RENDER_OK: {OUT_PNG} ({os.path.getsize(OUT_PNG)} bytes)")
    print(f"WPN01_GLB_OK:    {OUT_GLB} ({os.path.getsize(OUT_GLB)} bytes)")


if __name__ == "__main__":
    main()
