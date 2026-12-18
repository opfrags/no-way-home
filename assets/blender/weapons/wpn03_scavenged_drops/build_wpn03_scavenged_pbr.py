"""
WPN-03: Scarce Scavenged Drops — Blender 3.4+ Procedural + Poly Haven CC0 1K PBR Builder
Project: No Way Home (opfrags/no-way-home) — Godot 4.3 Forward+, Harare, Zimbabwe
Builds:
  1. WPN03_Makarov_PM      — Syndicate Makarov PM (9x18mm, 8-rd mag, reddish-brown checkered bakelite grip, slide/stovepipe pivot)
  2. WPN03_SawedOff_DB     — Sawed-Off Double-Barrel Break-Action Shotgun (hinged barrel assembly, weathered wood stock & forend, dual barrels)

Usage:
  blender -b -t 2 --python build_wpn03_scavenged_pbr.py -- \
    --glb-out /path/to/wpn03_scavenged_drops_pbr.glb \
    --render-out /path/to/preview_wpn03_scavenged_drops.png \
    --tex-cache /tmp/wpn03_polyhaven_cache
"""

import argparse
import math
import os
import subprocess
import sys

import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

USER_AGENT = (
    "Mozilla/5.0 (compatible; Google-Agent; "
    "+https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
)

POLYHAVEN_MAPS = {
    "dark_wood_diff_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/dark_wood/dark_wood_diff_1k.jpg",
    "dark_wood_rough_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/dark_wood/dark_wood_rough_1k.jpg",
    "dark_wood_nor_gl_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/dark_wood/dark_wood_nor_gl_1k.jpg",
    "metal_plate_diff_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/metal_plate/metal_plate_diff_1k.jpg",
    "metal_plate_rough_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/metal_plate/metal_plate_rough_1k.jpg",
    "metal_plate_nor_gl_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/metal_plate/metal_plate_nor_gl_1k.jpg",
    "metal_plate_metal_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/metal_plate/metal_plate_metal_1k.jpg",
    "rusty_metal_02_diff_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rusty_metal_02/rusty_metal_02_diff_1k.jpg",
    "rusty_metal_02_rough_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rusty_metal_02/rusty_metal_02_rough_1k.jpg",
    "rusty_metal_02_nor_gl_1k.jpg": "https://dl.polyhaven.org/file/ph-assets/Textures/jpg/1k/rusty_metal_02/rusty_metal_02_nor_gl_1k.jpg",
}


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser()
    parser.add_argument("--glb-out", required=True)
    parser.add_argument("--render-out", required=True)
    parser.add_argument("--tex-cache", default="/tmp/wpn03_polyhaven_cache")
    return parser.parse_args(argv)


def ensure_textures(cache_dir: str) -> dict:
    os.makedirs(cache_dir, exist_ok=True)
    paths = {}
    for fname, url in POLYHAVEN_MAPS.items():
        dst = os.path.join(cache_dir, fname)
        if not os.path.isfile(dst) or os.path.getsize(dst) < 1024:
            subprocess.run(
                ["curl", "-fsSL", "--retry", "5", "-A", USER_AGENT, "-o", dst, url],
                check=True,
            )
        paths[fname] = dst
    return paths


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def load_image(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    return img


def make_pbr_metal_material(
    name: str,
    diff_path: str,
    rough_path: str,
    nor_path: str,
    tint=(0.24, 0.26, 0.30, 1.0),
    metallic=0.92,
    rough_scale=0.45,
    uv_scale=(3.0, 3.0, 3.0),
    normal_strength=0.45,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = uv_scale
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    # Albedo tinted with gunmetal/blued steel color
    tex_diff = nt.nodes.new("ShaderNodeTexImage")
    tex_diff.image = load_image(diff_path, "sRGB")
    nt.links.new(mp.outputs["Vector"], tex_diff.inputs["Vector"])

    mix_col = nt.nodes.new("ShaderNodeMixRGB")
    mix_col.blend_type = "MULTIPLY"
    mix_col.inputs["Fac"].default_value = 0.88
    mix_col.inputs["Color2"].default_value = tint
    nt.links.new(tex_diff.outputs["Color"], mix_col.inputs["Color1"])
    nt.links.new(mix_col.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness
    tex_rough = nt.nodes.new("ShaderNodeTexImage")
    tex_rough.image = load_image(rough_path, "Non-Color")
    nt.links.new(mp.outputs["Vector"], tex_rough.inputs["Vector"])

    math_r = nt.nodes.new("ShaderNodeMath")
    math_r.operation = "MULTIPLY"
    math_r.inputs[1].default_value = rough_scale
    nt.links.new(tex_rough.outputs["Color"], math_r.inputs[0])
    nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])

    # Normal
    tex_nor = nt.nodes.new("ShaderNodeTexImage")
    tex_nor.image = load_image(nor_path, "Non-Color")
    nt.links.new(mp.outputs["Vector"], tex_nor.inputs["Vector"])

    nor_map = nt.nodes.new("ShaderNodeNormalMap")
    nor_map.inputs["Strength"].default_value = normal_strength
    nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
    nt.links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_weathered_wood_material(
    name: str,
    diff_path: str,
    rough_path: str,
    nor_path: str,
    tint=(0.68, 0.44, 0.28, 1.0),
    uv_scale=(2.4, 2.4, 2.4),
    rough_mult=0.72,
    normal_strength=0.65,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Metallic"].default_value = 0.0
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = uv_scale
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    tex_diff = nt.nodes.new("ShaderNodeTexImage")
    tex_diff.image = load_image(diff_path, "sRGB")
    nt.links.new(mp.outputs["Vector"], tex_diff.inputs["Vector"])

    mix_col = nt.nodes.new("ShaderNodeMixRGB")
    mix_col.blend_type = "MULTIPLY"
    mix_col.inputs["Fac"].default_value = 0.65
    mix_col.inputs["Color2"].default_value = tint
    nt.links.new(tex_diff.outputs["Color"], mix_col.inputs["Color1"])
    nt.links.new(mix_col.outputs["Color"], bsdf.inputs["Base Color"])

    tex_rough = nt.nodes.new("ShaderNodeTexImage")
    tex_rough.image = load_image(rough_path, "Non-Color")
    nt.links.new(mp.outputs["Vector"], tex_rough.inputs["Vector"])

    math_r = nt.nodes.new("ShaderNodeMath")
    math_r.operation = "MULTIPLY"
    math_r.inputs[1].default_value = rough_mult
    nt.links.new(tex_rough.outputs["Color"], math_r.inputs[0])
    nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])

    tex_nor = nt.nodes.new("ShaderNodeTexImage")
    tex_nor.image = load_image(nor_path, "Non-Color")
    nt.links.new(mp.outputs["Vector"], tex_nor.inputs["Vector"])

    nor_map = nt.nodes.new("ShaderNodeNormalMap")
    nor_map.inputs["Strength"].default_value = normal_strength
    nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])
    nt.links.new(nor_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_bakelite_grip_material(name: str, rough_path: str, nor_path: str):
    """Reddish-brown checkered Soviet Makarov PM bakelite grip."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = (0.24, 0.045, 0.032, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.02
    bsdf.inputs["Specular"].default_value = 0.55
    if "Clearcoat" in bsdf.inputs:
        bsdf.inputs["Clearcoat"].default_value = 0.25
    elif "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = 0.25
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.inputs["Scale"].default_value = (8.0, 8.0, 8.0)
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    tex_rough = nt.nodes.new("ShaderNodeTexImage")
    tex_rough.image = load_image(rough_path, "Non-Color")
    nt.links.new(mp.outputs["Vector"], tex_rough.inputs["Vector"])

    math_r = nt.nodes.new("ShaderNodeMath")
    math_r.operation = "MULTIPLY"
    math_r.inputs[1].default_value = 0.55
    nt.links.new(tex_rough.outputs["Color"], math_r.inputs[0])
    nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])

    # Procedural fine diamond checkering bump combined with Poly Haven micro-normal
    mp_chk = nt.nodes.new("ShaderNodeMapping")
    mp_chk.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(45.0))
    mp_chk.inputs["Scale"].default_value = (52.0, 52.0, 52.0)
    nt.links.new(tc.outputs["Object"], mp_chk.inputs["Vector"])

    chk = nt.nodes.new("ShaderNodeTexChecker")
    chk.inputs["Scale"].default_value = 18.0
    nt.links.new(mp_chk.outputs["Vector"], chk.inputs["Vector"])

    tex_nor = nt.nodes.new("ShaderNodeTexImage")
    tex_nor.image = load_image(nor_path, "Non-Color")
    nt.links.new(mp.outputs["Vector"], tex_nor.inputs["Vector"])

    nor_map = nt.nodes.new("ShaderNodeNormalMap")
    nor_map.inputs["Strength"].default_value = 0.25
    nt.links.new(tex_nor.outputs["Color"], nor_map.inputs["Color"])

    bump = nt.nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.55
    bump.inputs["Distance"].default_value = 0.0012
    nt.links.new(chk.outputs["Fac"], bump.inputs["Height"])
    nt.links.new(nor_map.outputs["Normal"], bump.inputs["Normal"])
    nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_simple_pbr(name: str, color, metallic=0.0, roughness=0.4):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def auto_uv_box(obj, scale=6.0):
    """Deterministic triplanar box UV projection in bmesh without needing edit-mode UI context."""
    me = obj.data
    bm = bmesh.new()
    bm.from_mesh(me)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            elif ay >= ax and ay >= az:
                u, v = co.x * scale, co.z * scale
            else:
                u, v = co.x * scale, co.y * scale
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(me)
    bm.free()


def finalize_mesh(obj, mat, parent=None, smooth=True, bevel_width=0.0, bevel_segs=2):
    if bevel_width > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel_width
        mod.segments = bevel_segs
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(32.0)
        bpy.context.view_layer.objects.active = obj
        bpy.ops.object.modifier_apply(modifier=mod.name)

    if smooth:
        for p in obj.data.polygons:
            p.use_smooth = True
        obj.data.use_auto_smooth = True
        obj.data.auto_smooth_angle = math.radians(38.0)

    auto_uv_box(obj, scale=6.5)
    obj.data.materials.clear()
    obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


def add_box(name, size, loc, rot=(0, 0, 0), mat=None, parent=None, bevel=0.0012):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    return finalize_mesh(obj, mat, parent=parent, bevel_width=bevel)


def add_cylinder(name, radius, depth, loc, rot=(0, 0, 0), segs=24, mat=None, parent=None, bevel=0.0):
    bm = bmesh.new()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segs,
        radius1=radius,
        radius2=radius,
        depth=depth,
    )
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    return finalize_mesh(obj, mat, parent=parent, bevel_width=bevel)


def add_hollow_tube(name, outer_r, inner_r, length, loc, rot=(0, 0, 0), segs=28, mat=None, parent=None):
    """Creates a realistic hollowed-out gun barrel aligned along +Y by default when rotated."""
    bm = bmesh.new()
    half = length * 0.5
    outer_f, outer_b, inner_f, inner_b = [], [], [], []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        ca, sa = math.cos(ang), math.sin(ang)
        outer_f.append(bm.verts.new((ca * outer_r, half, sa * outer_r)))
        outer_b.append(bm.verts.new((ca * outer_r, -half, sa * outer_r)))
        inner_f.append(bm.verts.new((ca * inner_r, half, sa * inner_r)))
        inner_b.append(bm.verts.new((ca * inner_r, -half, sa * inner_r)))
    for i in range(segs):
        j = (i + 1) % segs
        bm.faces.new((outer_b[i], outer_b[j], outer_f[j], outer_f[i]))
        bm.faces.new((inner_f[i], inner_f[j], inner_b[j], inner_b[i]))
        bm.faces.new((outer_f[i], outer_f[j], inner_f[j], inner_f[i]))
        bm.faces.new((inner_b[i], inner_b[j], outer_b[j], outer_b[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = Vector(loc)
    obj.rotation_euler = Euler(rot, "XYZ")
    return finalize_mesh(obj, mat, parent=parent, smooth=True)


def add_lofted_profile(name, sections, mat, parent=None, closed=True):
    """Builds a smooth lofted mesh from a list of 3D ring vertex loops (each same length)."""
    bm = bmesh.new()
    rings = []
    for pts in sections:
        rings.append([bm.verts.new(Vector(p)) for p in pts])
    n_pts = len(rings[0])
    for r in range(len(rings) - 1):
        for i in range(n_pts):
            j = (i + 1) % n_pts
            bm.faces.new((rings[r][i], rings[r][j], rings[r + 1][j], rings[r + 1][i]))
    if closed:
        bm.faces.new(list(reversed(rings[0])))
        bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    me = bpy.data.meshes.new(name)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    return finalize_mesh(obj, mat, parent=parent, smooth=True)


def ellipse_ring_yz(x_center, y_center, z_center, rx, rz, n=16, tilt_y=0.0):
    pts = []
    ct, st = math.cos(tilt_y), math.sin(tilt_y)
    for i in range(n):
        ang = 2.0 * math.pi * i / n
        lx = math.cos(ang) * rx
        lz = math.sin(ang) * rz
        # Rotate slightly in YZ plane if needed
        y = y_center - lz * st
        z = z_center + lz * ct
        pts.append((x_center + lx, y, z))
    return pts


def build_makarov_pm(mats, root_loc=(0, 0, 0), root_rot=(0, 0, 0)):
    """
    Syndicate Makarov PM (9x18mm Makarov, 8-rd mag, reddish-brown checkered bakelite grip).
    Orientation: +Y = muzzle forward, +Z = up, +X = right.
    Scale: ~0.162m length, ~0.125m height.
    """
    root = bpy.data.objects.new("WPN03_Makarov_PM", None)
    bpy.context.scene.collection.objects.link(root)
    root.location = Vector(root_loc)
    root.rotation_euler = Euler(root_rot, "XYZ")

    # Slide pivot so Godot can reciprocate / lock back on stovepipe FTE jam
    slide_pivot = bpy.data.objects.new("Makarov_Slide_Pivot", None)
    bpy.context.scene.collection.objects.link(slide_pivot)
    slide_pivot.parent = root
    slide_pivot.location = Vector((0.0, 0.0, 0.0))

    # Main Slide body: rounded top profile lofted along Y (-0.072 to +0.088)
    def slide_ring(y, w, h_bot, h_top, round_top=0.0055):
        hw = w * 0.5
        return [
            (-hw, y, h_bot),
            (hw, y, h_bot),
            (hw, y, h_top - round_top),
            (hw * 0.72, y, h_top - round_top * 0.25),
            (0.0, y, h_top),
            (-hw * 0.72, y, h_top - round_top * 0.25),
            (-hw, y, h_top - round_top),
        ]

    slide_sections = [
        slide_ring(-0.070, 0.023, 0.013, 0.036, 0.005),
        slide_ring(-0.066, 0.025, 0.011, 0.0385, 0.006),
        slide_ring(0.068, 0.025, 0.011, 0.0385, 0.006),
        slide_ring(0.085, 0.0235, 0.0135, 0.037, 0.006),
        slide_ring(0.088, 0.020, 0.016, 0.035, 0.005),
    ]
    add_lofted_profile("Makarov_Slide", slide_sections, mats["blued_steel"], parent=slide_pivot)

    # Ejection port recessed dark panel on right side of slide
    add_box(
        "Makarov_EjectionPort_Recess",
        (0.003, 0.030, 0.011),
        (0.0118, 0.008, 0.0285),
        mat=mats["dark_chamber"],
        parent=slide_pivot,
        bevel=0.0004,
    )

    # Rear cocking serrations (10 crisp angled ribs on both sides)
    for side in (-1.0, 1.0):
        for i in range(10):
            y_pos = -0.056 + i * 0.0032
            add_box(
                f"Makarov_Serration_{'R' if side > 0 else 'L'}_{i}",
                (0.0014, 0.0014, 0.017),
                (side * 0.0126, y_pos, 0.0245),
                rot=(math.radians(-12.0), 0.0, 0.0),
                mat=mats["worn_steel"],
                parent=slide_pivot,
                bevel=0.0002,
            )

    # Fixed low-profile front blade sight & notched rear sight
    add_box(
        "Makarov_FrontSight",
        (0.0026, 0.009, 0.005),
        (0.0, 0.080, 0.040),
        mat=mats["blued_steel"],
        parent=slide_pivot,
        bevel=0.0004,
    )
    add_box(
        "Makarov_RearSight_L",
        (0.0045, 0.0065, 0.005),
        (-0.0045, -0.058, 0.040),
        mat=mats["blued_steel"],
        parent=slide_pivot,
        bevel=0.0004,
    )
    add_box(
        "Makarov_RearSight_R",
        (0.0045, 0.0065, 0.005),
        (0.0045, -0.058, 0.040),
        mat=mats["blued_steel"],
        parent=slide_pivot,
        bevel=0.0004,
    )

    # Iconic plum-blued thumb safety/decocker on rear left of slide
    add_box(
        "Makarov_Safety_Body",
        (0.004, 0.016, 0.0085),
        (-0.0138, -0.056, 0.0295),
        rot=(math.radians(8.0), 0.0, 0.0),
        mat=mats["plum_steel"],
        parent=slide_pivot,
        bevel=0.0009,
    )
    add_cylinder(
        "Makarov_Safety_Pivot",
        0.0038,
        0.0045,
        (-0.014, -0.062, 0.029),
        rot=(0.0, math.radians(90.0), 0.0),
        segs=16,
        mat=mats["plum_steel"],
        parent=slide_pivot,
    )

    # Fixed barrel (hollowed 9x18mm bore) protruding slightly at muzzle
    add_hollow_tube(
        "Makarov_Barrel",
        outer_r=0.0064,
        inner_r=0.0046,
        length=0.094,
        loc=(0.0, 0.043, 0.0255),
        segs=24,
        mat=mats["worn_steel"],
        parent=root,
    )

    # Lower Frame & Dust Cover
    add_box(
        "Makarov_Frame_DustCover",
        (0.0225, 0.145, 0.0145),
        (0.0, 0.006, 0.0065),
        mat=mats["blued_steel"],
        parent=root,
        bevel=0.0014,
    )
    # Beavertail rear tang
    add_box(
        "Makarov_Frame_Tang",
        (0.020, 0.024, 0.012),
        (0.0, -0.066, 0.008),
        rot=(math.radians(-14.0), 0.0, 0.0),
        mat=mats["blued_steel"],
        parent=root,
        bevel=0.0015,
    )
    # Slide release lever (left side)
    add_box(
        "Makarov_SlideRelease",
        (0.003, 0.018, 0.0045),
        (-0.0125, -0.018, 0.011),
        mat=mats["worn_steel"],
        parent=root,
        bevel=0.0006,
    )

    # External rounded serrated hammer
    add_cylinder(
        "Makarov_Hammer",
        0.0075,
        0.007,
        (0.0, -0.072, 0.0245),
        rot=(0.0, math.radians(90.0), 0.0),
        segs=18,
        mat=mats["plum_steel"],
        parent=root,
    )
    add_box(
        "Makarov_Hammer_Spur",
        (0.0072, 0.011, 0.0055),
        (0.0, -0.078, 0.029),
        rot=(math.radians(28.0), 0.0, 0.0),
        mat=mats["plum_steel"],
        parent=root,
        bevel=0.0008,
    )

    # Elongated teardrop trigger guard (built from curved lofted segments)
    tg_pts = [
        (0.028, 0.001),
        (0.026, -0.013),
        (0.018, -0.023),
        (0.004, -0.026),
        (-0.012, -0.024),
        (-0.024, -0.016),
        (-0.028, -0.002),
    ]
    for i in range(len(tg_pts) - 1):
        y0, z0 = tg_pts[i]
        y1, z1 = tg_pts[i + 1]
        cy, cz = (y0 + y1) * 0.5, (z0 + z1) * 0.5
        seg_len = math.hypot(y1 - y0, z1 - z0) + 0.0012
        ang = math.atan2(z1 - z0, y1 - y0)
        add_box(
            f"Makarov_TriggerGuard_{i}",
            (0.0085, seg_len, 0.0032),
            (0.0, cy, cz),
            rot=(ang, 0.0, 0.0),
            mat=mats["blued_steel"],
            parent=root,
            bevel=0.0006,
        )

    # Curved steel trigger
    add_box(
        "Makarov_Trigger_Upper",
        (0.0055, 0.005, 0.015),
        (0.0, 0.002, -0.006),
        rot=(math.radians(-18.0), 0.0, 0.0),
        mat=mats["worn_steel"],
        parent=root,
        bevel=0.0008,
    )
    add_box(
        "Makarov_Trigger_Lower",
        (0.0055, 0.0045, 0.011),
        (0.0, 0.006, -0.016),
        rot=(math.radians(-42.0), 0.0, 0.0),
        mat=mats["worn_steel"],
        parent=root,
        bevel=0.0008,
    )

    # Grip inner steel frame core (angled back ~16 deg)
    add_box(
        "Makarov_GripFrame_Core",
        (0.021, 0.040, 0.084),
        (0.0, -0.052, -0.038),
        rot=(math.radians(-16.0), 0.0, 0.0),
        mat=mats["blued_steel"],
        parent=root,
        bevel=0.0012,
    )

    # Iconic Reddish-Brown Checkered Bakelite Wraparound Grip
    grip_sections = [
        ellipse_ring_yz(0.0, -0.044, 0.000, 0.0145, 0.022, n=18, tilt_y=math.radians(74.0)),
        ellipse_ring_yz(0.0, -0.050, -0.022, 0.0155, 0.0235, n=18, tilt_y=math.radians(74.0)),
        ellipse_ring_yz(0.0, -0.056, -0.046, 0.0160, 0.024, n=18, tilt_y=math.radians(74.0)),
        ellipse_ring_yz(0.0, -0.062, -0.072, 0.0152, 0.023, n=18, tilt_y=math.radians(74.0)),
        ellipse_ring_yz(0.0, -0.065, -0.081, 0.0135, 0.021, n=18, tilt_y=math.radians(74.0)),
    ]
    add_lofted_profile("Makarov_Bakelite_Grip", grip_sections, mats["bakelite_grip"], parent=root)

    # Circular star medallion badge on both sides of the bakelite grip
    for side in (-1.0, 1.0):
        add_cylinder(
            f"Makarov_GripMedallion_{'R' if side > 0 else 'L'}",
            0.0085,
            0.0025,
            (side * 0.0152, -0.055, -0.046),
            rot=(0.0, math.radians(90.0), 0.0),
            segs=20,
            mat=mats["bakelite_medallion"],
            parent=root,
        )

    # 8-rd Steel Magazine baseplate + heel latch + lanyard loop
    add_box(
        "Makarov_Mag_Floorplate",
        (0.020, 0.036, 0.0075),
        (0.0, -0.064, -0.084),
        rot=(math.radians(-16.0), 0.0, 0.0),
        mat=mats["worn_steel"],
        parent=root,
        bevel=0.001,
    )
    add_cylinder(
        "Makarov_LanyardLoop",
        0.0042,
        0.006,
        (0.0, -0.084, -0.077),
        rot=(0.0, math.radians(90.0), 0.0),
        segs=16,
        mat=mats["worn_steel"],
        parent=root,
    )

    # Optional Stovepipe Brass Casing (positioned at ejection port for FTE jam toggle in Godot)
    stovepipe = add_cylinder(
        "Makarov_Stovepipe_Casing",
        0.0046,
        0.018,
        (0.014, 0.009, 0.036),
        rot=(math.radians(-20.0), math.radians(52.0), math.radians(15.0)),
        segs=16,
        mat=mats["brass"],
        parent=slide_pivot,
    )
    # Hide in preview render so Makarov looks clean by default, while keeping it in GLB
    stovepipe.hide_render = True

    return root


def build_sawed_off_db(mats, root_loc=(0, 0, 0), root_rot=(0, 0, 0)):
    """
    Sawed-Off Double-Barrel Break-Action Shotgun (12-gauge, 4 shells max scarce reserve from S05_04).
    Orientation: +Y = barrels forward, +Z = up, +X = right.
    Scale: ~0.52m overall length.
    """
    root = bpy.data.objects.new("WPN03_SawedOff_DB", None)
    bpy.context.scene.collection.objects.link(root)
    root.location = Vector(root_loc)
    root.rotation_euler = Euler(root_rot, "XYZ")

    # Boxlock Receiver (centered around Y = -0.03 to +0.065)
    add_box(
        "DB_Receiver_Main",
        (0.044, 0.092, 0.048),
        (0.0, 0.018, 0.008),
        mat=mats["weathered_steel"],
        parent=root,
        bevel=0.0028,
    )
    # Standing breech bolster shoulders
    add_box(
        "DB_Receiver_BreechWall",
        (0.045, 0.022, 0.052),
        (0.0, -0.020, 0.014),
        mat=mats["weathered_steel"],
        parent=root,
        bevel=0.0025,
    )
    # Visible break-action cross-hinge pin
    add_cylinder(
        "DB_Hinge_Pin",
        0.0055,
        0.048,
        (0.0, 0.056, -0.004),
        rot=(0.0, math.radians(90.0), 0.0),
        segs=18,
        mat=mats["worn_steel"],
        parent=root,
    )

    # Top tang break-action opening lever
    add_cylinder(
        "DB_TopLever_Post",
        0.0055,
        0.010,
        (0.0, -0.028, 0.041),
        segs=16,
        mat=mats["blued_steel"],
        parent=root,
    )
    add_box(
        "DB_TopLever_Thumb",
        (0.0075, 0.036, 0.0055),
        (0.0, -0.046, 0.042),
        rot=(math.radians(-16.0), 0.0, 0.0),
        mat=mats["blued_steel"],
        parent=root,
        bevel=0.0012,
    )

    # Dual exposed sidelock hammers (classic rugged scavenged coach-gun silhouette)
    for side, label in ((-1.0, "L"), (1.0, "R")):
        add_box(
            f"DB_Lockplate_{label}",
            (0.004, 0.072, 0.030),
            (side * 0.0225, -0.018, 0.006),
            mat=mats["rusty_iron"],
            parent=root,
            bevel=0.001,
        )
        add_box(
            f"DB_Hammer_Arm_{label}",
            (0.005, 0.014, 0.026),
            (side * 0.0245, -0.036, 0.028),
            rot=(math.radians(-26.0), 0.0, 0.0),
            mat=mats["worn_steel"],
            parent=root,
            bevel=0.001,
        )
        add_box(
            f"DB_Hammer_Spur_{label}",
            (0.006, 0.016, 0.007),
            (side * 0.025, -0.045, 0.041),
            rot=(math.radians(22.0), 0.0, 0.0),
            mat=mats["worn_steel"],
            parent=root,
            bevel=0.001,
        )

    # Steel Trigger Guard & Double Triggers
    db_tg = [
        (0.028, -0.015),
        (0.025, -0.034),
        (0.012, -0.045),
        (-0.010, -0.046),
        (-0.032, -0.038),
        (-0.044, -0.020),
    ]
    for i in range(len(db_tg) - 1):
        y0, z0 = db_tg[i]
        y1, z1 = db_tg[i + 1]
        cy, cz = (y0 + y1) * 0.5, (z0 + z1) * 0.5
        seg_len = math.hypot(y1 - y0, z1 - z0) + 0.0015
        ang = math.atan2(z1 - z0, y1 - y0)
        add_box(
            f"DB_TriggerGuard_{i}",
            (0.012, seg_len, 0.0038),
            (0.0, cy, cz),
            rot=(ang, 0.0, 0.0),
            mat=mats["blued_steel"],
            parent=root,
            bevel=0.0007,
        )

    # Double triggers (left & right barrel)
    add_box(
        "DB_Trigger_Front",
        (0.005, 0.005, 0.020),
        (0.002, 0.003, -0.026),
        rot=(math.radians(-20.0), 0.0, 0.0),
        mat=mats["worn_steel"],
        parent=root,
        bevel=0.0008,
    )
    add_box(
        "DB_Trigger_Rear",
        (0.005, 0.005, 0.019),
        (-0.002, -0.012, -0.027),
        rot=(math.radians(-26.0), 0.0, 0.0),
        mat=mats["worn_steel"],
        parent=root,
        bevel=0.0008,
    )

    # Hinged Barrel Assembly Pivot (rotate around X negative in Godot to crack barrels open!)
    barrel_pivot = bpy.data.objects.new("DB_BarrelAssembly_Pivot", None)
    bpy.context.scene.collection.objects.link(barrel_pivot)
    barrel_pivot.parent = root
    barrel_pivot.location = Vector((0.0, 0.056, -0.004))

    # Dual Side-by-Side Sawed-Off Barrels (length 0.31m, starting at breech y=-0.068 relative to pivot)
    barrel_len = 0.315
    barrel_y_center = -0.068 + barrel_len * 0.5
    for side, label in ((-1.0, "Left"), (1.0, "Right")):
        add_hollow_tube(
            f"DB_Barrel_{label}",
            outer_r=0.0118,
            inner_r=0.0092,
            length=barrel_len,
            loc=(side * 0.0122, barrel_y_center, 0.027),
            segs=28,
            mat=mats["blued_steel"],
            parent=barrel_pivot,
        )
        # 12-gauge red hull + brass rim shell seated at the breech
        add_cylinder(
            f"DB_Shell_Hull_{label}",
            0.0090,
            0.048,
            (side * 0.0122, -0.040, 0.027),
            rot=(math.radians(90.0), 0.0, 0.0),
            segs=18,
            mat=mats["shell_red"],
            parent=barrel_pivot,
        )
        add_cylinder(
            f"DB_Shell_Brass_{label}",
            0.0102,
            0.012,
            (side * 0.0122, -0.062, 0.027),
            rot=(math.radians(90.0), 0.0, 0.0),
            segs=18,
            mat=mats["brass"],
            parent=barrel_pivot,
        )

    # Top & bottom soldered center ribs between the dual barrels
    add_box(
        "DB_Top_Rib",
        (0.010, barrel_len - 0.006, 0.0055),
        (0.0, barrel_y_center, 0.0382),
        mat=mats["weathered_steel"],
        parent=barrel_pivot,
        bevel=0.0008,
    )
    add_box(
        "DB_Bottom_Rib",
        (0.010, barrel_len - 0.010, 0.005),
        (0.0, barrel_y_center, 0.0155),
        mat=mats["weathered_steel"],
        parent=barrel_pivot,
        bevel=0.0008,
    )
    # Brass bead front sight near sawed-off muzzle
    add_cylinder(
        "DB_Front_Bead",
        0.0022,
        0.0038,
        (0.0, barrel_y_center + barrel_len * 0.5 - 0.014, 0.0422),
        segs=14,
        mat=mats["brass"],
        parent=barrel_pivot,
    )

    # Underlug locking block
    add_box(
        "DB_Barrel_Underlug",
        (0.016, 0.056, 0.018),
        (0.0, -0.028, 0.007),
        mat=mats["weathered_steel"],
        parent=barrel_pivot,
        bevel=0.0012,
    )

    # Weathered Wood Forend hugging underside of dual barrels
    forend_sections = [
        ellipse_ring_yz(0.0, 0.006, 0.007, 0.021, 0.014, n=18, tilt_y=0.0),
        ellipse_ring_yz(0.0, 0.055, 0.008, 0.022, 0.015, n=18, tilt_y=0.0),
        ellipse_ring_yz(0.0, 0.115, 0.010, 0.0195, 0.013, n=18, tilt_y=0.0),
        ellipse_ring_yz(0.0, 0.158, 0.013, 0.014, 0.009, n=18, tilt_y=0.0),
        ellipse_ring_yz(0.0, 0.172, 0.015, 0.008, 0.005, n=18, tilt_y=0.0),
    ]
    add_lofted_profile("DB_Wood_Forend", forend_sections, mats["weathered_wood"], parent=barrel_pivot)

    # Sawed-Off Curved Weathered Hardwood Pistol-Grip Stock
    stock_sections = [
        ellipse_ring_yz(0.0, -0.026, 0.008, 0.021, 0.022, n=20, tilt_y=math.radians(8.0)),
        ellipse_ring_yz(0.0, -0.058, 0.002, 0.0185, 0.019, n=20, tilt_y=math.radians(18.0)),
        ellipse_ring_yz(0.0, -0.095, -0.014, 0.0175, 0.018, n=20, tilt_y=math.radians(32.0)),
        ellipse_ring_yz(0.0, -0.132, -0.042, 0.0185, 0.020, n=20, tilt_y=math.radians(46.0)),
        ellipse_ring_yz(0.0, -0.165, -0.078, 0.0205, 0.023, n=20, tilt_y=math.radians(56.0)),
        ellipse_ring_yz(0.0, -0.184, -0.104, 0.019, 0.021, n=20, tilt_y=math.radians(60.0)),
    ]
    add_lofted_profile("DB_Wood_Stock", stock_sections, mats["weathered_wood"], parent=root)

    return root


def build_studio_backdrop(mats):
    """Studio presentation plinth for the preview render (excluded from GLB export)."""
    col = bpy.data.collections.new("Studio_Render_Only")
    bpy.context.scene.collection.children.link(col)

    def link_only_to(obj, target_col):
        for c in list(obj.users_collection):
            c.objects.unlink(obj)
        target_col.objects.link(obj)

    # Dark slate studio sweep / table
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector((1.8, 1.2, 0.04)), verts=bm.verts)
    me = bpy.data.meshes.new("Studio_Table")
    bm.to_mesh(me)
    bm.free()
    table = bpy.data.objects.new("Studio_Table", me)
    col.objects.link(table)
    table.location = Vector((0.0, 0.0, -0.11))
    auto_uv_box(table, scale=2.5)
    table.data.materials.append(mats["studio_slate"])

    # Soft studio lighting (key, fill, rim)
    def add_area_light(name, loc, rot_deg, energy, size, color=(1.0, 1.0, 1.0)):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name=name, object_data=ldata)
        col.objects.link(lobj)
        lobj.location = Vector(loc)
        lobj.rotation_euler = Euler([math.radians(a) for a in rot_deg], "XYZ")
        return lobj

    add_area_light("Key_Light", (0.55, -0.55, 0.65), (52.0, 0.0, 42.0), 42.0, 0.65, (1.0, 0.96, 0.90))
    add_area_light("Fill_Light", (-0.65, -0.35, 0.45), (60.0, 0.0, -58.0), 18.0, 0.90, (0.85, 0.92, 1.0))
    add_area_light("Rim_Light", (0.05, 0.70, 0.50), (-58.0, 0.0, 180.0), 32.0, 0.75, (1.0, 0.98, 0.94))

    # Camera framed for hero showcase of both weapons side-by-side
    cdata = bpy.data.cameras.new("Preview_Camera")
    cdata.lens = 42.0
    cam = bpy.data.objects.new("Preview_Camera", cdata)
    col.objects.link(cam)
    cam.location = Vector((0.02, -0.82, 0.36))
    direction = Vector((0.02, 0.01, -0.02)) - cam.location
    cam.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam

    return col


def configure_cycles_render(render_out: str):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3

    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = render_out

    # World settings per WPN-03 specification
    world = bpy.data.worlds.new("WPN03_Studio_World")
    scene.world = world
    world.use_nodes = True
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.055, 0.060, 0.072, 1.0)
        bg.inputs["Strength"].default_value = 0.75
    world.cycles.sampling_method = "MANUAL"
    world.cycles.sample_map_resolution = 128

    # Filmic tone mapping for crisp metallic speculars and wood tones
    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = 0.25


def export_weapons_glb(glb_out: str, weapon_roots: list):
    """Export only the two weapon hierarchies (cleanly at origin offsets) to a single PBR GLB."""
    bpy.ops.object.select_all(action="DESELECT")

    def select_hierarchy(obj):
        obj.select_set(True)
        for ch in obj.children:
            select_hierarchy(ch)

    for r in weapon_roots:
        select_hierarchy(r)

    os.makedirs(os.path.dirname(os.path.abspath(glb_out)), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=glb_out,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_yup=True,
    )


def main():
    args = parse_args()
    tex = ensure_textures(args.tex_cache)
    clear_scene()

    mats = {
        "blued_steel": make_pbr_metal_material(
            "Mat_BluedSteel_PBR",
            tex["rusty_metal_02_diff_1k.jpg"],
            tex["metal_plate_rough_1k.jpg"],
            tex["rusty_metal_02_nor_gl_1k.jpg"],
            tint=(0.10, 0.12, 0.16, 1.0),
            metallic=0.92,
            rough_scale=0.32,
            uv_scale=(2.2, 2.2, 2.2),
            normal_strength=0.08,
        ),
        "worn_steel": make_pbr_metal_material(
            "Mat_WornSteel_PBR",
            tex["rusty_metal_02_diff_1k.jpg"],
            tex["metal_plate_rough_1k.jpg"],
            tex["rusty_metal_02_nor_gl_1k.jpg"],
            tint=(0.26, 0.28, 0.31, 1.0),
            metallic=0.93,
            rough_scale=0.38,
            uv_scale=(2.8, 2.8, 2.8),
            normal_strength=0.12,
        ),
        "weathered_steel": make_pbr_metal_material(
            "Mat_WeatheredSteel_PBR",
            tex["rusty_metal_02_diff_1k.jpg"],
            tex["rusty_metal_02_rough_1k.jpg"],
            tex["rusty_metal_02_nor_gl_1k.jpg"],
            tint=(0.11, 0.10, 0.10, 1.0),
            metallic=0.88,
            rough_scale=0.52,
            uv_scale=(2.5, 2.5, 2.5),
            normal_strength=0.22,
        ),
        "rusty_iron": make_pbr_metal_material(
            "Mat_RustyIron_PBR",
            tex["rusty_metal_02_diff_1k.jpg"],
            tex["rusty_metal_02_rough_1k.jpg"],
            tex["rusty_metal_02_nor_gl_1k.jpg"],
            tint=(0.16, 0.12, 0.10, 1.0),
            metallic=0.78,
            rough_scale=0.62,
            uv_scale=(2.8, 2.8, 2.8),
            normal_strength=0.28,
        ),
        "plum_steel": make_pbr_metal_material(
            "Mat_PlumSteel_PBR",
            tex["metal_plate_diff_1k.jpg"],
            tex["metal_plate_rough_1k.jpg"],
            tex["metal_plate_nor_gl_1k.jpg"],
            tint=(0.26, 0.11, 0.12, 1.0),
            metallic=0.88,
            rough_scale=0.35,
            uv_scale=(4.0, 4.0, 4.0),
            normal_strength=0.30,
        ),
        "weathered_wood": make_weathered_wood_material(
            "Mat_WeatheredWood_PBR",
            tex["dark_wood_diff_1k.jpg"],
            tex["dark_wood_rough_1k.jpg"],
            tex["dark_wood_nor_gl_1k.jpg"],
            tint=(0.76, 0.46, 0.26, 1.0),
            uv_scale=(2.2, 2.2, 2.2),
            rough_mult=0.76,
            normal_strength=0.65,
        ),
        "bakelite_grip": make_bakelite_grip_material(
            "Mat_MakarovBakelite_PBR",
            tex["dark_wood_rough_1k.jpg"],
            tex["dark_wood_nor_gl_1k.jpg"],
        ),
        "bakelite_medallion": make_simple_pbr(
            "Mat_BakeliteMedallion", (0.29, 0.06, 0.04, 1.0), metallic=0.05, roughness=0.32
        ),
        "brass": make_simple_pbr("Mat_Brass", (0.78, 0.58, 0.22, 1.0), metallic=0.95, roughness=0.28),
        "shell_red": make_simple_pbr("Mat_ShellRed", (0.58, 0.06, 0.05, 1.0), metallic=0.0, roughness=0.45),
        "dark_chamber": make_simple_pbr("Mat_DarkChamber", (0.04, 0.04, 0.045, 1.0), metallic=0.6, roughness=0.55),
        "studio_slate": make_simple_pbr("Mat_StudioSlate", (0.10, 0.11, 0.13, 1.0), metallic=0.05, roughness=0.62),
    }

    # Place both weapons cleanly in hero showcase layout:
    # Makarov PM in foreground-left, Sawed-Off Double-Barrel behind/right
    makarov = build_makarov_pm(
        mats,
        root_loc=(-0.21, -0.14, 0.00),
        root_rot=(math.radians(6.0), math.radians(12.0), math.radians(82.0)),
    )
    shotgun = build_sawed_off_db(
        mats,
        root_loc=(0.07, 0.09, 0.015),
        root_rot=(math.radians(5.0), math.radians(-8.0), math.radians(-82.0)),
    )

    # Export clean GLB first (weapons only, reset to clean horizontal alignment for Godot)
    saved_transforms = [
        (makarov.location.copy(), makarov.rotation_euler.copy()),
        (shotgun.location.copy(), shotgun.rotation_euler.copy()),
    ]
    makarov.location = Vector((-0.20, 0.0, 0.0))
    makarov.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    shotgun.location = Vector((0.20, 0.0, 0.0))
    shotgun.rotation_euler = Euler((0.0, 0.0, 0.0), "XYZ")
    bpy.context.view_layer.update()

    export_weapons_glb(args.glb_out, [makarov, shotgun])

    # Restore hero presentation transforms for studio Cycles preview render
    makarov.location, makarov.rotation_euler = saved_transforms[0]
    shotgun.location, shotgun.rotation_euler = saved_transforms[1]
    bpy.context.view_layer.update()

    build_studio_backdrop(mats)
    configure_cycles_render(args.render_out)
    os.makedirs(os.path.dirname(os.path.abspath(args.render_out)), exist_ok=True)
    bpy.ops.render.render(write_still=True)
    print(f"[WPN-03] Exported GLB: {args.glb_out} ({os.path.getsize(args.glb_out)} bytes)")
    print(f"[WPN-03] Rendered PNG: {args.render_out} ({os.path.getsize(args.render_out)} bytes)")


if __name__ == "__main__":
    main()
