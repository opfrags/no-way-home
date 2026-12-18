#!/usr/bin/env python3
"""
WPN-02: Vintage Tokarev TT-33 (7.62x25mm) — Hero PBR Asset Builder
Project: No Way Home (opfrags/no-way-home, Godot 4.3 Forward+, Harare, Zimbabwe)

Coordinate convention (Blender native):
  +Y = forward (muzzle)   -> exports to Godot -Z (forward) with export_yup=True
  +Z = up (sights)        -> exports to Godot +Y (up)
  +X = right (ejection)   -> exports to Godot +X (right)

Usage:
  blender -b -t 2 -P build_wpn02_tt33_pbr.py -- \
    --tex-dir /tmp/wpn02_textures \
    --out-glb /path/to/wpn02_tt33_pbr.glb \
    --out-render /path/to/preview_wpn02_tt33.png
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

POLYHAVEN_ASSETS = {
    "blue_metal_plate": ["Diffuse", "Rough", "nor_gl"],
    "metal_plate_02": ["Diffuse", "Rough", "nor_gl"],
    "brown_leather": ["Diffuse", "Rough", "nor_gl"],
}


def parse_args():
    argv = sys.argv
    if "--" in argv:
        argv = argv[argv.index("--") + 1 :]
    else:
        argv = []
    parser = argparse.ArgumentParser(description="Build WPN-02 Tokarev TT-33 PBR GLB & render")
    parser.add_argument("--tex-dir", default="/tmp/wpn02_textures")
    parser.add_argument("--out-glb", default="/tmp/wpn02_build/wpn02_tt33_pbr.glb")
    parser.add_argument("--out-render", default="/tmp/wpn02_build/preview_wpn02_tt33.png")
    return parser.parse_args(argv)


def ensure_polyhaven_textures(tex_dir: str) -> dict:
    """Ensure Poly Haven CC0 1K PBR maps exist locally (downloads via curl if missing)."""
    import json
    import urllib.request

    os.makedirs(tex_dir, exist_ok=True)
    paths = {}
    for asset_name, maps in POLYHAVEN_ASSETS.items():
        paths[asset_name] = {}
        missing = []
        for map_key in maps:
            p = os.path.join(tex_dir, f"{asset_name}_{map_key.lower()}_1k.jpg")
            if os.path.exists(p) and os.path.getsize(p) > 1000:
                paths[asset_name][map_key] = p
            else:
                missing.append(map_key)
        if missing:
            req = urllib.request.Request(
                f"https://api.polyhaven.com/files/{asset_name}",
                headers={"User-Agent": USER_AGENT},
            )
            with urllib.request.urlopen(req, timeout=20) as resp:
                data = json.loads(resp.read().decode())
            for map_key in missing:
                fmt_dict = data[map_key]["1k"]
                fmt = "jpg" if "jpg" in fmt_dict else list(fmt_dict.keys())[0]
                url = fmt_dict[fmt]["url"]
                out_path = os.path.join(tex_dir, f"{asset_name}_{map_key.lower()}_1k.{fmt}")
                subprocess.run(
                    ["curl", "-fsSL", "--retry", "5", "-A", USER_AGENT, "-o", out_path, url],
                    check=True,
                )
                paths[asset_name][map_key] = out_path
    return paths


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def auto_uv_box(obj, scale=6.0):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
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
    bm.to_mesh(mesh)
    bm.free()


def set_smooth_with_autosmooth(obj, angle_deg=35.0):
    mesh = obj.data
    mesh.use_auto_smooth = True
    mesh.auto_smooth_angle = math.radians(angle_deg)
    for poly in mesh.polygons:
        poly.use_smooth = True


def load_image(path: str, colorspace: str = "sRGB"):
    img = bpy.data.images.load(path, check_existing=True)
    img.colorspace_settings.name = colorspace
    try:
        img.pack()
    except Exception:
        pass
    return img


def make_pbr_material(
    name: str,
    diffuse_path: str,
    rough_path: str,
    normal_path: str,
    tint_rgb: tuple,
    tint_mix: float = 0.72,
    metallic: float = 0.88,
    rough_min: float = 0.22,
    rough_max: float = 0.52,
    normal_strength: float = 0.35,
    uv_scale: float = 1.5,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nodes = mat.node_tree.nodes
    links = mat.node_tree.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (640, 0)

    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (300, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-860, 0)
    mapping = nodes.new("ShaderNodeMapping")
    mapping.location = (-660, 0)
    mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    # Diffuse tinted to authentic gunmetal / bakelite / brass
    tex_diff = nodes.new("ShaderNodeTexImage")
    tex_diff.location = (-400, 260)
    tex_diff.image = load_image(diffuse_path, "sRGB")
    links.new(mapping.outputs["Vector"], tex_diff.inputs["Vector"])

    mix_col = nodes.new("ShaderNodeMixRGB")
    mix_col.blend_type = "MIX"
    mix_col.location = (-80, 260)
    mix_col.inputs["Fac"].default_value = tint_mix
    mix_col.inputs["Color2"].default_value = (tint_rgb[0], tint_rgb[1], tint_rgb[2], 1.0)
    links.new(tex_diff.outputs["Color"], mix_col.inputs["Color1"])

    mult_col = nodes.new("ShaderNodeMixRGB")
    mult_col.blend_type = "MULTIPLY"
    mult_col.location = (110, 260)
    mult_col.inputs["Fac"].default_value = 0.55
    mult_col.inputs["Color2"].default_value = (tint_rgb[0], tint_rgb[1], tint_rgb[2], 1.0)
    links.new(mix_col.outputs["Color"], mult_col.inputs["Color1"])
    links.new(mult_col.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness
    tex_rough = nodes.new("ShaderNodeTexImage")
    tex_rough.location = (-400, -20)
    tex_rough.image = load_image(rough_path, "Non-Color")
    links.new(mapping.outputs["Vector"], tex_rough.inputs["Vector"])

    map_rough = nodes.new("ShaderNodeMapRange")
    map_rough.location = (-80, -20)
    map_rough.inputs["From Min"].default_value = 0.0
    map_rough.inputs["From Max"].default_value = 1.0
    map_rough.inputs["To Min"].default_value = rough_min
    map_rough.inputs["To Max"].default_value = rough_max
    links.new(tex_rough.outputs["Color"], map_rough.inputs["Value"])
    links.new(map_rough.outputs["Result"], bsdf.inputs["Roughness"])

    # Normal
    tex_norm = nodes.new("ShaderNodeTexImage")
    tex_norm.location = (-400, -320)
    tex_norm.image = load_image(normal_path, "Non-Color")
    links.new(mapping.outputs["Vector"], tex_norm.inputs["Vector"])

    norm_map = nodes.new("ShaderNodeNormalMap")
    norm_map.location = (-80, -320)
    norm_map.inputs["Strength"].default_value = normal_strength
    links.new(tex_norm.outputs["Color"], norm_map.inputs["Color"])
    links.new(norm_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def create_mesh_obj(name: str, bm: bmesh.types.BMesh, mat=None, parent=None, uv_scale=8.0):
    mesh = bpy.data.meshes.new(name)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    if mat is not None:
        obj.data.materials.append(mat)
    auto_uv_box(obj, scale=uv_scale)
    set_smooth_with_autosmooth(obj, 34.0)
    if parent is not None:
        obj.parent = parent
    return obj


def add_box(bm, center, size, rot_euler=(0.0, 0.0, 0.0), bevel_width=0.0):
    mat = (
        Matrix.Translation(Vector(center))
        @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
        @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    )
    ret = bmesh.ops.create_cube(bm, size=1.0, matrix=mat)
    if bevel_width > 0.0:
        verts = ret["verts"]
        edges = list({e for v in verts for e in v.link_edges})
        bmesh.ops.bevel(
            bm,
            geom=edges,
            offset=bevel_width,
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
    return ret["verts"]


def add_cylinder(bm, center, radius, depth, segments=28, rot_euler=(0.0, 0.0, 0.0), radius2=None):
    r2 = radius if radius2 is None else radius2
    mat = Matrix.Translation(Vector(center)) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    ret = bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=r2,
        depth=depth,
        matrix=mat,
    )
    return ret["verts"]


def extrude_profile_x(bm, points_yz, width_x, x_center=0.0, bevel_width=0.0008):
    """Extrude a 2D (y, z) polygon along the X axis centered at x_center."""
    half_x = width_x * 0.5
    v_left = [bm.verts.new((x_center - half_x, y, z)) for (y, z) in points_yz]
    v_right = [bm.verts.new((x_center + half_x, y, z)) for (y, z) in points_yz]
    n = len(points_yz)
    bm.faces.new(v_left)
    bm.faces.new(list(reversed(v_right)))
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((v_left[i], v_left[j], v_right[j], v_right[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0.0:
        all_edges = list({e for v in (v_left + v_right) for e in v.link_edges})
        bmesh.ops.bevel(
            bm,
            geom=all_edges,
            offset=bevel_width,
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )


def extrude_ring_x(bm, outer_yz, inner_yz, width_x, x_center=0.0):
    """Build a smooth welded trigger-guard ring extruded along X with zero gaps."""
    assert len(outer_yz) == len(inner_yz)
    n = len(outer_yz)
    hx = width_x * 0.5
    ol = [bm.verts.new((x_center - hx, y, z)) for (y, z) in outer_yz]
    or_ = [bm.verts.new((x_center + hx, y, z)) for (y, z) in outer_yz]
    il = [bm.verts.new((x_center - hx, y, z)) for (y, z) in inner_yz]
    ir = [bm.verts.new((x_center + hx, y, z)) for (y, z) in inner_yz]

    for i in range(n - 1):
        # Left & right side faces
        bm.faces.new((ol[i], ol[i + 1], il[i + 1], il[i]))
        bm.faces.new((or_[i], ir[i], ir[i + 1], or_[i + 1]))
        # Outer rim & inner rim
        bm.faces.new((ol[i], or_[i], or_[i + 1], ol[i + 1]))
        bm.faces.new((il[i], il[i + 1], ir[i + 1], ir[i]))
    # End caps
    bm.faces.new((ol[0], il[0], ir[0], or_[0]))
    bm.faces.new((ol[-1], or_[-1], ir[-1], il[-1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)


def build_slide(parent, mat_blued, mat_worn, mat_dark):
    """
    Tokarev TT-33 slide (+Y forward, +Z up, +X right):
    - Length: y from -0.056 (rear) to +0.136 (muzzle) => 192 mm
    - Rounded upper arch, flat lower sides
    - 10 iconic wide vertical slide serrations on both sides at rear
    - Fixed blade front sight & dovetail notch rear sight
    - Cylindrical barrel bushing & recoil spring plug at muzzle
    """
    bm = bmesh.new()

    # Lower flat slide walls (y: -0.056 to +0.134, z: 0.008 to 0.0245)
    add_box(bm, center=(0.0, 0.039, 0.0162), size=(0.0235, 0.190, 0.0165), bevel_width=0.0009)

    # Rounded top arch of slide (cylinder along Y -> rotate X by 90 deg)
    add_cylinder(
        bm,
        center=(0.0, 0.039, 0.0235),
        radius=0.0117,
        depth=0.190,
        segments=32,
        rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )

    # Rear beveled tail
    add_box(bm, center=(0.0, -0.055, 0.021), size=(0.022, 0.006, 0.021), bevel_width=0.0012)

    # Front nose taper around barrel bushing
    add_cylinder(
        bm,
        center=(0.0, 0.1355, 0.0225),
        radius=0.0108,
        radius2=0.0098,
        depth=0.004,
        segments=28,
        rot_euler=(-math.pi * 0.5, 0.0, 0.0),
    )

    # Iconic TT-33 WIDE VERTICAL SLIDE SERRATIONS (10 milled vertical ribs on each side at rear)
    # Rear region: y from -0.048 to -0.012
    for side in (-1.0, 1.0):
        for i in range(10):
            y_pos = -0.047 + i * 0.0038
            add_box(
                bm,
                center=(side * 0.0120, y_pos, 0.0185),
                size=(0.0016, 0.0020, 0.0170),
                bevel_width=0.00025,
            )

    # Blade front sight (y = +0.125)
    add_box(bm, center=(0.0, 0.124, 0.0365), size=(0.0026, 0.0095, 0.0062), bevel_width=0.0003)

    # Dovetail notch rear sight (y = -0.044)
    add_box(bm, center=(0.0, -0.044, 0.0345), size=(0.0135, 0.0065, 0.0036), bevel_width=0.0004)
    add_box(bm, center=(-0.0042, -0.044, 0.0378), size=(0.0045, 0.0042, 0.0042), bevel_width=0.0003)
    add_box(bm, center=(0.0042, -0.044, 0.0378), size=(0.0045, 0.0042, 0.0042), bevel_width=0.0003)

    # External extractor on right side (+X)
    add_box(bm, center=(0.0119, 0.005, 0.0235), size=(0.0014, 0.022, 0.0032), bevel_width=0.0003)

    # Recoil spring plug beneath barrel at muzzle
    add_cylinder(
        bm,
        center=(0.0, 0.1355, 0.0120),
        radius=0.0054,
        depth=0.005,
        segments=20,
        rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )

    slide_obj = create_mesh_obj("TT33_Slide", bm, mat=mat_blued, parent=parent, uv_scale=6.0)

    # Ejection port dark recess + burnished steel chamber hood
    bm_port = bmesh.new()
    add_box(bm_port, center=(0.0045, 0.028, 0.0295), size=(0.0145, 0.036, 0.0075), bevel_width=0.0006)
    create_mesh_obj("TT33_EjectionPort_Recess", bm_port, mat=mat_dark, parent=slide_obj, uv_scale=8.0)

    bm_hood = bmesh.new()
    add_cylinder(
        bm_hood,
        center=(0.002, 0.029, 0.0255),
        radius=0.0072,
        depth=0.031,
        segments=20,
        rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    create_mesh_obj("TT33_Chamber_Hood", bm_hood, mat=mat_worn, parent=slide_obj, uv_scale=10.0)

    # Cylindrical barrel bushing at muzzle
    bm_bush = bmesh.new()
    add_cylinder(
        bm_bush,
        center=(0.0, 0.1372, 0.0235),
        radius=0.0086,
        depth=0.0045,
        segments=24,
        rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    create_mesh_obj("TT33_BarrelBushing", bm_bush, mat=mat_worn, parent=slide_obj, uv_scale=10.0)

    return slide_obj


def build_barrel(parent, mat_worn, mat_dark):
    bm = bmesh.new()
    add_cylinder(
        bm,
        center=(0.0, 0.081, 0.0235),
        radius=0.0063,
        depth=0.118,
        segments=24,
        rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    barrel_obj = create_mesh_obj("TT33_Barrel", bm, mat=mat_worn, parent=parent, uv_scale=10.0)

    bm_bore = bmesh.new()
    add_cylinder(
        bm_bore,
        center=(0.0, 0.1385, 0.0235),
        radius=0.0038,
        depth=0.006,
        segments=20,
        rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    create_mesh_obj("TT33_Barrel_Bore", bm_bore, mat=mat_dark, parent=barrel_obj, uv_scale=10.0)
    return barrel_obj


def build_frame(parent, mat_blued, mat_worn):
    bm = bmesh.new()

    # Upper receiver frame + dust cover profile (y, z)
    frame_profile = [
        (0.132, 0.0085),
        (0.132, 0.0010),
        (0.072, 0.0010),
        (0.068, -0.0045),
        (0.015, -0.0045),
        (0.002, -0.0180),
        (-0.056, -0.0180),
        (-0.060, 0.0020),
        (-0.054, 0.0095),
    ]
    extrude_profile_x(bm, frame_profile, width_x=0.0222, bevel_width=0.0009)

    # Steeply raked TT-33 grip frame (y, z)
    grip_profile = [
        (0.002, -0.010),
        (-0.048, -0.010),
        (-0.064, -0.095),
        (-0.014, -0.098),
    ]
    extrude_profile_x(bm, grip_profile, width_x=0.0218, bevel_width=0.0010)

    # Curved backstrap tang
    add_cylinder(
        bm,
        center=(0.0, -0.052, -0.008),
        radius=0.0108,
        depth=0.0216,
        segments=20,
        rot_euler=(0.0, math.pi * 0.5, 0.0),
    )

    # Smooth welded oval trigger guard
    outer_tg = []
    inner_tg = []
    cy, cz = 0.027, -0.012
    ry_out, rz_out = 0.0285, 0.021
    ry_in, rz_in = 0.0250, 0.0175
    steps = 20
    for i in range(steps + 1):
        # Arc from front-top inside dust cover (42 deg) around bottom (-90 deg) to rear-top (-200 deg)
        a = math.radians(42.0 - (242.0 * i / steps))
        outer_tg.append((cy + math.cos(a) * ry_out, cz + math.sin(a) * rz_out))
        inner_tg.append((cy + math.cos(a) * ry_in, cz + math.sin(a) * rz_in))
    extrude_ring_x(bm, outer_tg, inner_tg, width_x=0.0102)

    frame_obj = create_mesh_obj("TT33_Frame", bm, mat=mat_blued, parent=parent, uv_scale=6.0)

    # Steel controls (slide stop lever, magazine release button, pins)
    bm_hw = bmesh.new()
    # Slide stop lever on left side (-X)
    add_box(bm_hw, center=(-0.0124, 0.026, 0.0052), size=(0.0022, 0.034, 0.0042), bevel_width=0.0004)
    add_box(bm_hw, center=(-0.0132, 0.010, 0.0056), size=(0.0034, 0.0075, 0.0052), bevel_width=0.0004)
    # Pivot pin
    add_cylinder(
        bm_hw,
        center=(0.0, 0.040, 0.0045),
        radius=0.0028,
        depth=0.0252,
        segments=16,
        rot_euler=(0.0, math.pi * 0.5, 0.0),
    )
    # Magazine release button (left side behind trigger guard)
    add_cylinder(
        bm_hw,
        center=(-0.0122, -0.0035, -0.0195),
        radius=0.0044,
        depth=0.0045,
        segments=18,
        rot_euler=(0.0, math.pi * 0.5, 0.0),
    )
    # Hammer & sear pins
    for (py, pz) in [(-0.044, 0.001), (-0.036, -0.008)]:
        add_cylinder(
            bm_hw,
            center=(0.0, py, pz),
            radius=0.0018,
            depth=0.0238,
            segments=12,
            rot_euler=(0.0, math.pi * 0.5, 0.0),
        )
    create_mesh_obj("TT33_Controls_Hardware", bm_hw, mat=mat_worn, parent=frame_obj, uv_scale=10.0)
    return frame_obj


def build_hammer(parent, mat_worn):
    """
    Exposed rounded checkered spur hammer with half-cock safety geometry.
    Origin at pivot (0.0, -0.044, 0.001).
    """
    bm = bmesh.new()
    hammer_profile = [
        (0.000, -0.004),
        (-0.013, -0.002),
        (-0.022, 0.010),
        (-0.021, 0.024),
        (-0.012, 0.029),
        (-0.002, 0.022),
        (0.003, 0.006),
    ]
    extrude_profile_x(bm, hammer_profile, width_x=0.0076, bevel_width=0.0006)
    # Checkered spur ridges
    for i in range(6):
        ang = math.radians(18 + i * 11)
        ry = -0.011 - math.cos(ang) * 0.0108
        rz = 0.018 + math.sin(ang) * 0.0108
        add_box(bm, center=(0.0, ry, rz), size=(0.0082, 0.0012, 0.0012), bevel_width=0.00015)

    hammer_obj = create_mesh_obj("TT33_Hammer", bm, mat=mat_worn, parent=parent, uv_scale=12.0)
    hammer_obj.location = Vector((0.0, -0.044, 0.001))
    # Iconic half-cock safety pose (+22 deg around X tilts spur rearward cleanly)
    hammer_obj.rotation_euler = Euler((math.radians(22.0), 0.0, 0.0), "XYZ")
    return hammer_obj


def build_trigger(parent, mat_worn):
    """Iconic TT-33 straight-pull vertical sliding trigger."""
    bm = bmesh.new()
    trig_profile = [
        (0.026, -0.004),
        (0.017, -0.004),
        (0.015, -0.017),
        (0.020, -0.026),
        (0.027, -0.024),
        (0.024, -0.014),
    ]
    extrude_profile_x(bm, trig_profile, width_x=0.0064, bevel_width=0.0005)
    return create_mesh_obj("TT33_Trigger", bm, mat=mat_worn, parent=parent, uv_scale=12.0)


def build_bakelite_grips(parent, mat_bakelite):
    """
    Iconic ribbed dark brown/black phenolic bakelite TT-33 grip panels
    with 15 crisp vertical ribs and embossed circular 5-point star medallion on both sides.
    """
    grip_angle = math.atan2(0.016, 0.086)  # ~10.5 deg rearward rake
    grips = []

    for side, side_name in [(-1.0, "Left"), (1.0, "Right")]:
        bm = bmesh.new()

        # Base grip slab (thickness X=0.0042, width Y=0.037, height Z=0.076)
        add_box(bm, center=(0.0, 0.0, 0.0), size=(0.0042, 0.037, 0.076), bevel_width=0.0010)

        # 14 vertical phenolic ribs on outer face
        rib_x = side * 0.0022
        for i in range(14):
            y_off = -0.0156 + i * 0.0024
            add_box(
                bm,
                center=(rib_x, y_off, 0.0),
                size=(0.0012, 0.0012, 0.068),
                bevel_width=0.0002,
            )

        # Top & bottom grip border lips
        add_box(bm, center=(rib_x, 0.0, 0.0355), size=(0.0012, 0.0345, 0.0030), bevel_width=0.0003)
        add_box(bm, center=(rib_x, 0.0, -0.0355), size=(0.0012, 0.0345, 0.0030), bevel_width=0.0003)

        # Iconic Circular Star Medallion
        med_x = side * 0.0028
        ring_r = 0.0115
        for k in range(24):
            a0 = (k / 24.0) * 2.0 * math.pi
            a1 = ((k + 1) / 24.0) * 2.0 * math.pi
            am = 0.5 * (a0 + a1)
            seg_l = 2.0 * ring_r * math.sin(math.pi / 24.0) + 0.0004
            add_box(
                bm,
                center=(med_x + side * 0.0003, math.cos(am) * ring_r, math.sin(am) * ring_r),
                size=(0.0015, seg_l, 0.0016),
                rot_euler=(am + math.pi * 0.5, 0.0, 0.0),
                bevel_width=0.0002,
            )

        # Recessed inner disc
        add_cylinder(
            bm,
            center=(med_x, 0.0, 0.0),
            radius=0.0108,
            depth=0.0012,
            segments=24,
            rot_euler=(0.0, math.pi * 0.5, 0.0),
        )

        # Embossed 5-Point Star Relief pointing straight up (+Z)
        star_outer_r = 0.0094
        star_inner_r = 0.0038
        star_x_base = med_x + side * 0.0006
        star_x_tip = med_x + side * 0.0019
        center_v = bm.verts.new((star_x_tip, 0.0, 0.0))
        ring_verts = []
        for i in range(10):
            theta = math.pi * 0.5 + i * (math.pi / 5.0)
            r = star_outer_r if (i % 2 == 0) else star_inner_r
            v = bm.verts.new((star_x_base, math.cos(theta) * r, math.sin(theta) * r))
            ring_verts.append(v)
        for i in range(10):
            j = (i + 1) % 10
            if side > 0:
                bm.faces.new((center_v, ring_verts[i], ring_verts[j]))
            else:
                bm.faces.new((center_v, ring_verts[j], ring_verts[i]))

        # Central domed boss
        add_cylinder(
            bm,
            center=(star_x_tip - side * 0.0003, 0.0, 0.0),
            radius=0.0022,
            depth=0.0011,
            segments=14,
            rot_euler=(0.0, math.pi * 0.5, 0.0),
        )

        grip_obj = create_mesh_obj(
            f"TT33_Grip_{side_name}", bm, mat=mat_bakelite, parent=parent, uv_scale=10.0
        )
        grip_obj.location = Vector((side * 0.0115, -0.0315, -0.0545))
        grip_obj.rotation_euler = Euler((-grip_angle, 0.0, 0.0), "XYZ")
        grips.append(grip_obj)

    return grips


def build_762x25_cartridge(name: str, parent, mat_brass, mat_copper, spent=True):
    """
    Physical 7.62x25mm Tokarev bottleneck brass casing (or live cartridge):
    - Oriented along +Y (mouth at +Y, rim at -Y)
    - Length: 25.1 mm, rim dia 9.96 mm, neck dia 8.44 mm
    """
    bm = bmesh.new()
    profile = [
        (-0.0125, 0.00495),  # Rim rear
        (-0.0112, 0.00495),  # Rim front
        (-0.0106, 0.00405),  # Extraction groove bottom
        (-0.0094, 0.00405),  # Extraction groove front
        (-0.0086, 0.00492),  # Case web
        (0.0045, 0.00478),   # Tapered body to shoulder
        (0.0076, 0.00422),   # Bottleneck shoulder
        (0.0125, 0.00420),   # Case mouth
    ]
    segs = 24
    rings = []
    for y, r in profile:
        rings.append([
            bm.verts.new((math.cos(2 * math.pi * i / segs) * r, y, math.sin(2 * math.pi * i / segs) * r))
            for i in range(segs)
        ])

    for k in range(len(rings) - 1):
        r0, r1 = rings[k], rings[k + 1]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((r0[i], r1[i], r1[j], r0[j]))

    bm.faces.new(rings[0])

    if spent:
        inner_mouth = [
            bm.verts.new((math.cos(2 * math.pi * i / segs) * 0.00365, 0.0125, math.sin(2 * math.pi * i / segs) * 0.00365))
            for i in range(segs)
        ]
        inner_deep = [
            bm.verts.new((math.cos(2 * math.pi * i / segs) * 0.00350, 0.0070, math.sin(2 * math.pi * i / segs) * 0.00350))
            for i in range(segs)
        ]
        for i in range(segs):
            j = (i + 1) % segs
            bm.faces.new((rings[-1][i], inner_mouth[i], inner_mouth[j], rings[-1][j]))
            bm.faces.new((inner_mouth[i], inner_deep[i], inner_deep[j], inner_mouth[j]))
        bm.faces.new(list(reversed(inner_deep)))
    else:
        bm.faces.new(list(reversed(rings[-1])))

    casing_obj = create_mesh_obj(name, bm, mat=mat_brass, parent=parent, uv_scale=28.0)

    if not spent:
        bm_bul = bmesh.new()
        bul_prof = [
            (0.0124, 0.00392),
            (0.0160, 0.00388),
            (0.0195, 0.00325),
            (0.0222, 0.00190),
            (0.0235, 0.00045),
        ]
        b_rings = []
        for y, r in bul_prof:
            b_rings.append([
                bm_bul.verts.new((math.cos(2 * math.pi * i / segs) * r, y, math.sin(2 * math.pi * i / segs) * r))
                for i in range(segs)
            ])
        for k in range(len(b_rings) - 1):
            for i in range(segs):
                j = (i + 1) % segs
                bm_bul.faces.new((b_rings[k][i], b_rings[k + 1][i], b_rings[k + 1][j], b_rings[k][j]))
        bm_bul.faces.new(list(reversed(b_rings[-1])))
        create_mesh_obj(f"{name}_Bullet", bm_bul, mat=mat_copper, parent=casing_obj, uv_scale=28.0)

    return casing_obj


def build_magazine(name: str, parent, mat_blued, mat_worn, mat_brass, mat_copper, show_top_round=False):
    """8-round single-stack TT-33 steel magazine with flanged floorplate & lanyard loop."""
    bm = bmesh.new()
    add_box(bm, center=(0.0, 0.0, 0.0), size=(0.0132, 0.0355, 0.094), bevel_width=0.0008)
    add_box(bm, center=(0.0, -0.002, -0.0485), size=(0.0175, 0.0425, 0.0046), bevel_width=0.0006)
    # Iconic steel lanyard loop at rear of magazine floorplate
    add_cylinder(
        bm,
        center=(0.0, -0.0215, -0.0515),
        radius=0.0048,
        depth=0.0045,
        segments=16,
        rot_euler=(0.0, math.pi * 0.5, 0.0),
    )
    # Feed lips at top
    add_box(bm, center=(-0.0056, 0.0, 0.0485), size=(0.0018, 0.028, 0.006), bevel_width=0.0003)
    add_box(bm, center=(0.0056, 0.0, 0.0485), size=(0.0018, 0.028, 0.006), bevel_width=0.0003)

    mag_obj = create_mesh_obj(name, bm, mat=mat_blued, parent=parent, uv_scale=8.0)

    bm_fol = bmesh.new()
    add_box(bm_fol, center=(0.0, 0.0, 0.0465), size=(0.0105, 0.028, 0.004), bevel_width=0.0004)
    create_mesh_obj(f"{name}_Follower", bm_fol, mat=mat_worn, parent=mag_obj, uv_scale=12.0)

    if show_top_round:
        rnd = build_762x25_cartridge(
            f"{name}_TopRound", mag_obj, mat_brass, mat_copper, spent=False
        )
        rnd.location = Vector((0.0, 0.002, 0.0505))
        rnd.rotation_euler = Euler((math.radians(6.0), 0.0, 0.0), "XYZ")

    return mag_obj


def setup_studio_and_render(out_render: str, hero_root):
    """Configure calibrated 3-point Cycles studio lighting and render 960x540 hero preview."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 3

    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = out_render

    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = 0.0

    # Mandatory World Cycles settings
    world = bpy.data.worlds.new("StudioWorld")
    scene.world = world
    world.use_nodes = True
    world.cycles.sampling_method = "MANUAL"
    world.cycles.sample_map_resolution = 128
    bg = world.node_tree.nodes.get("Background")
    if bg:
        bg.inputs["Color"].default_value = (0.035, 0.038, 0.044, 1.0)
        bg.inputs["Strength"].default_value = 0.45

    # Matte dark slate studio floor & seamless backdrop (removed before GLB export)
    bm_bg = bmesh.new()
    add_box(bm_bg, center=(0.0, 0.03, -0.1045), size=(1.6, 1.6, 0.008))
    add_box(bm_bg, center=(0.35, 0.03, 0.25), size=(0.01, 1.6, 0.9))
    mat_bg = bpy.data.materials.new("StudioBackdrop")
    mat_bg.use_nodes = True
    bsdf_bg = mat_bg.node_tree.nodes.get("Principled BSDF")
    bsdf_bg.inputs["Base Color"].default_value = (0.038, 0.040, 0.046, 1.0)
    bsdf_bg.inputs["Roughness"].default_value = 0.78
    bg_obj = create_mesh_obj("Studio_Backdrop", bm_bg, mat=mat_bg, parent=None, uv_scale=1.0)

    def add_area_light(name, loc, target, energy, size, color):
        ldata = bpy.data.lights.new(name=name, type="AREA")
        ldata.energy = energy
        ldata.size = size
        ldata.color = color
        lobj = bpy.data.objects.new(name, ldata)
        bpy.context.collection.objects.link(lobj)
        lobj.location = Vector(loc)
        direction = Vector(target) - lobj.location
        lobj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        return lobj

    target = (0.0, 0.032, -0.028)
    # Calibrated 3-point studio lighting so blued steel reads dark & metallic, not washed out
    add_area_light("KeyLight", (-0.42, 0.20, 0.26), target, energy=7.5, size=0.35, color=(1.0, 0.96, 0.90))
    add_area_light("FillLight", (-0.45, -0.18, 0.02), target, energy=2.8, size=0.45, color=(0.78, 0.88, 1.0))
    add_area_light("RimLight", (0.22, -0.14, 0.30), target, energy=9.0, size=0.25, color=(0.94, 0.97, 1.0))

    # Hero 3/4 Left-Side Camera (+Z up!) framing full TT-33 + spare mag + 7.62x25mm brass casings
    cam_data = bpy.data.cameras.new("PreviewCamera")
    cam_data.lens = 52.0
    cam_data.dof.use_dof = False
    cam_obj = bpy.data.objects.new("PreviewCamera", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = Vector((-0.46, 0.088, 0.018))
    cam_target = Vector((0.0, 0.036, -0.034))
    cam_obj.rotation_euler = (cam_target - cam_obj.location).to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    os.makedirs(os.path.dirname(out_render), exist_ok=True)
    bpy.ops.render.render(write_still=True)

    bpy.data.objects.remove(bg_obj, do_unlink=True)


def export_glb(out_glb: str, hero_root):
    os.makedirs(os.path.dirname(out_glb), exist_ok=True)
    bpy.ops.object.select_all(action="DESELECT")

    def select_recursive(obj):
        obj.select_set(True)
        for child in obj.children:
            select_recursive(child)

    select_recursive(hero_root)
    bpy.ops.export_scene.gltf(
        filepath=out_glb,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_normals=True,
        export_texcoords=True,
        export_yup=True,
    )


def main():
    args = parse_args()
    tex_paths = ensure_polyhaven_textures(args.tex_dir)
    clear_scene()

    # Materials using real Poly Haven CC0 1K PBR textures (no diamond tread!)
    mat_blued = make_pbr_material(
        "TT33_BluedSteel_PBR",
        tex_paths["blue_metal_plate"]["Diffuse"],
        tex_paths["blue_metal_plate"]["Rough"],
        tex_paths["blue_metal_plate"]["nor_gl"],
        tint_rgb=(0.10, 0.115, 0.145),  # Authentic worn Soviet blued/parkerized steel
        tint_mix=0.72,
        metallic=0.92,
        rough_min=0.22,
        rough_max=0.46,
        normal_strength=0.35,
        uv_scale=1.6,
    )

    mat_worn = make_pbr_material(
        "TT33_WornSteel_PBR",
        tex_paths["metal_plate_02"]["Diffuse"],
        tex_paths["metal_plate_02"]["Rough"],
        tex_paths["metal_plate_02"]["nor_gl"],
        tint_rgb=(0.30, 0.31, 0.33),  # Burnished worn steel (barrel, hammer, trigger, bushing)
        tint_mix=0.70,
        metallic=0.94,
        rough_min=0.18,
        rough_max=0.40,
        normal_strength=0.28,
        uv_scale=2.0,
    )

    mat_bakelite = make_pbr_material(
        "TT33_BakeliteGrip_PBR",
        tex_paths["brown_leather"]["Diffuse"],
        tex_paths["brown_leather"]["Rough"],
        tex_paths["brown_leather"]["nor_gl"],
        tint_rgb=(0.075, 0.036, 0.022),  # Iconic dark brown/black phenolic bakelite
        tint_mix=0.70,
        metallic=0.05,
        rough_min=0.24,
        rough_max=0.48,
        normal_strength=0.32,
        uv_scale=2.5,
    )

    mat_brass = make_pbr_material(
        "TT33_Brass762x25_PBR",
        tex_paths["metal_plate_02"]["Diffuse"],
        tex_paths["metal_plate_02"]["Rough"],
        tex_paths["metal_plate_02"]["nor_gl"],
        tint_rgb=(0.82, 0.62, 0.22),  # 7.62x25mm Tokarev brass casing
        tint_mix=0.82,
        metallic=0.96,
        rough_min=0.14,
        rough_max=0.32,
        normal_strength=0.18,
        uv_scale=2.0,
    )

    mat_copper = make_pbr_material(
        "TT33_CopperFMJ_PBR",
        tex_paths["metal_plate_02"]["Diffuse"],
        tex_paths["metal_plate_02"]["Rough"],
        tex_paths["metal_plate_02"]["nor_gl"],
        tint_rgb=(0.74, 0.38, 0.20),  # Copper-washed FMJ projectile
        tint_mix=0.84,
        metallic=0.94,
        rough_min=0.16,
        rough_max=0.30,
        normal_strength=0.15,
        uv_scale=2.0,
    )

    mat_dark = bpy.data.materials.new("TT33_DarkBore")
    mat_dark.use_nodes = True
    bsdf_d = mat_dark.node_tree.nodes.get("Principled BSDF")
    bsdf_d.inputs["Base Color"].default_value = (0.012, 0.012, 0.015, 1.0)
    bsdf_d.inputs["Metallic"].default_value = 0.5
    bsdf_d.inputs["Roughness"].default_value = 0.85

    hero_root = bpy.data.objects.new("WPN02_TT33_Root", None)
    bpy.context.collection.objects.link(hero_root)

    # Assemble Hero Tokarev TT-33
    build_frame(hero_root, mat_blued, mat_worn)
    build_slide(hero_root, mat_blued, mat_worn, mat_dark)
    build_barrel(hero_root, mat_worn, mat_dark)
    build_hammer(hero_root, mat_worn)
    build_trigger(hero_root, mat_worn)
    build_bakelite_grips(hero_root, mat_bakelite)

    # Inserted 8-round magazine seated in magwell
    grip_angle = math.atan2(0.016, 0.086)
    mag_inserted = build_magazine(
        "TT33_Magazine", hero_root, mat_blued, mat_worn, mat_brass, mat_copper, show_top_round=False
    )
    mag_inserted.location = Vector((0.0, -0.032, -0.052))
    mag_inserted.rotation_euler = Euler((-grip_angle, 0.0, 0.0), "XYZ")

    # Display & Template Extras (spare 8-rd mag + physical 7.62x25mm bottleneck brass casings)
    extras_root = bpy.data.objects.new("TT33_Display_Extras", None)
    bpy.context.collection.objects.link(extras_root)
    extras_root.parent = hero_root

    # Spare magazine lying flat on studio floor beneath front barrel
    mag_spare = build_magazine(
        "TT33_Magazine_Spare", extras_root, mat_blued, mat_worn, mat_brass, mat_copper, show_top_round=True
    )
    mag_spare.location = Vector((-0.020, 0.072, -0.094))
    mag_spare.rotation_euler = Euler((math.radians(90.0), math.radians(90.0), math.radians(-18.0)), "XYZ")

    # Physical 7.62x25mm bottleneck brass casings resting on studio floor in foreground
    c1 = build_762x25_cartridge("TT33_Casing_762x25_01", extras_root, mat_brass, mat_copper, spent=True)
    c1.location = Vector((-0.062, 0.105, -0.0955))
    c1.rotation_euler = Euler((0.0, 0.0, math.radians(32.0)), "XYZ")

    c2 = build_762x25_cartridge("TT33_Casing_762x25_02", extras_root, mat_brass, mat_copper, spent=True)
    c2.location = Vector((-0.052, 0.135, -0.0955))
    c2.rotation_euler = Euler((0.0, 0.0, math.radians(-48.0)), "XYZ")

    c3 = build_762x25_cartridge("TT33_Cartridge_762x25_Live", extras_root, mat_brass, mat_copper, spent=False)
    c3.location = Vector((-0.068, 0.048, -0.0955))
    c3.rotation_euler = Euler((0.0, 0.0, math.radians(18.0)), "XYZ")

    setup_studio_and_render(args.out_render, hero_root)
    export_glb(args.out_glb, hero_root)
    print(f"SUCCESS: GLB={args.out_glb} ({os.path.getsize(args.out_glb)} bytes)")
    print(f"SUCCESS: RENDER={args.out_render} ({os.path.getsize(args.out_render)} bytes)")


if __name__ == "__main__":
    main()
