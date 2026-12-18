"""
LOC-07 Mid-Ring West (ZoneRoot_MidRingWest) — Shared Blender 4.3 PBR Library
----------------------------------------------------------------------------
Provides:
  - Repo Harare PBR texture loading with cached 512px JPEG downscaling so every
    exported .glb stays crisp AND strictly <= 2.5 MB.
  - Pure-NumPy 5x7 crisp bitmap signage generator with `emit_from_albedo`.
  - Crystal-clear `shopfront_glass` material (visible furnished interiors).
  - Pure-NumPy alpha-cutout leaf-card foliage generator (Jacaranda blossoms,
    green canopy leaves, magenta Bougainvillea) — ZERO sphere/cone trees.
  - O(1) bmesh architectural primitives (beveled trim, arches, pitched tiled
    roofs, mullions, colonnade piers, pergola rafters, tubular canopies).
  - Cycles AgX 960x540 (24-sample denoised) preview renderer.
"""

import math
import os
import bpy
import bmesh
import numpy as np
from mathutils import Vector, Matrix, Euler

REPO_ROOT = os.path.abspath(
    os.path.join(os.path.dirname(__file__), "..", "..", "..")
)
PBR_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
OUT_MODEL_DIR = os.path.join(REPO_ROOT, "assets", "models", "mid_ring_west_loc07")
TEX_CACHE_DIR = "/tmp/loc07_pbr_tex_cache"
PREVIEW_DIR = "/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc07_previews"

os.makedirs(OUT_MODEL_DIR, exist_ok=True)
os.makedirs(TEX_CACHE_DIR, exist_ok=True)
os.makedirs(PREVIEW_DIR, exist_ok=True)


# ---------------------------------------------------------------------------
# Scene & Mesh Utilities
# ---------------------------------------------------------------------------

def reset_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene
    scene.unit_settings.system = "METRIC"
    scene.unit_settings.scale_length = 1.0
    col = bpy.data.collections.new("LOC07_Asset")
    scene.collection.children.link(col)
    return col


def link_obj(obj, col):
    if obj.name not in col.objects:
        col.objects.link(obj)
    return obj


def set_box_uvs(bm, scale=0.35):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def finalize_bmesh(bm, name, mat, col, uv_scale=0.35, smooth=False, bevel_width=0.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0.0 and len(bm.edges) > 0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel_width,
            segments=1,
            affect="EDGES",
            clamp_overlap=True,
        )
    set_box_uvs(bm, scale=uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col)
    return obj


def add_box(bm, center, size, rot_euler=None):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    sx, sy, sz = size
    scale_m = Matrix.Diagonal((sx, sy, sz, 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat @ scale_m)


def add_cylinder(bm, center, radius, depth, segments=12, rot_euler=None, cap_ends=True):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=depth,
        matrix=mat,
    )


def add_cone(bm, center, r1, r2, depth, segments=12, rot_euler=None, cap_ends=True):
    mat = Matrix.Translation(Vector(center))
    if rot_euler is not None:
        mat = mat @ Euler(rot_euler, "XYZ").to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm,
        cap_ends=cap_ends,
        cap_tris=False,
        segments=segments,
        radius1=r1,
        radius2=r2,
        depth=depth,
        matrix=mat,
    )


def add_pitched_roof_hip(bm, cx, cy, z_base, width, depth, ridge_h, overhang=0.45):
    """Creates a clean pitched hipped roof volume (ideal for Harare tiles)."""
    w2 = width * 0.5 + overhang
    d2 = depth * 0.5 + overhang
    rx = max(0.25, w2 - d2 * 0.65)
    v0 = bm.verts.new((cx - w2, cy - d2, z_base))
    v1 = bm.verts.new((cx + w2, cy - d2, z_base))
    v2 = bm.verts.new((cx + w2, cy + d2, z_base))
    v3 = bm.verts.new((cx - w2, cy + d2, z_base))
    r0 = bm.verts.new((cx - rx, cy, z_base + ridge_h))
    r1 = bm.verts.new((cx + rx, cy, z_base + ridge_h))
    # Sloped faces
    bm.faces.new((v0, v1, r1, r0))
    bm.faces.new((v2, v3, r0, r1))
    bm.faces.new((v1, v2, r1))
    bm.faces.new((v3, v0, r0))
    # Bottom soffit
    bm.faces.new((v3, v2, v1, v0))


def add_gable_roof(bm, cx, cy, z_base, width, depth, ridge_h, overhang=0.4, thickness=0.14):
    """Creates a pitched gable roof along X with crisp soffit thickness."""
    w2 = width * 0.5 + overhang
    d2 = depth * 0.5 + overhang
    slope_len = math.hypot(d2, ridge_h)
    angle = math.atan2(ridge_h, d2)
    # South slope
    add_box(
        bm,
        (cx, cy - d2 * 0.5, z_base + ridge_h * 0.5),
        (w2 * 2.0, slope_len + 0.08, thickness),
        rot_euler=(angle, 0.0, 0.0),
    )
    # North slope
    add_box(
        bm,
        (cx, cy + d2 * 0.5, z_base + ridge_h * 0.5),
        (w2 * 2.0, slope_len + 0.08, thickness),
        rot_euler=(-angle, 0.0, 0.0),
    )
    # Ridge cap
    add_box(bm, (cx, cy, z_base + ridge_h + thickness * 0.45), (w2 * 2.02, 0.22, 0.14))


def add_arch_spandrel(bm, cx, cy, z_spring, span_w, arch_r, wall_thick, spandrel_top_z, axis="X", segs=10):
    """Creates a true semicircular arched wall spandrel (e.g. Westgate colonnade)."""
    half_w = span_w * 0.5
    ht = wall_thick * 0.5
    # Generate arc points from left (-arch_r) to right (+arch_r)
    arc_pts = []
    for i in range(segs + 1):
        ang = math.pi - (math.pi * i / segs)
        ax = math.cos(ang) * arch_r
        az = z_spring + math.sin(ang) * arch_r
        arc_pts.append((ax, az))

    for i in range(segs):
        x0, z0 = arc_pts[i]
        x1, z1 = arc_pts[i + 1]
        # Build wedge prism from arc segment up to spandrel_top_z
        if axis == "X":
            pts_f = [(cx + x0, cy - ht, z0), (cx + x1, cy - ht, z1),
                     (cx + x1, cy - ht, spandrel_top_z), (cx + x0, cy - ht, spandrel_top_z)]
            pts_b = [(cx + x0, cy + ht, z0), (cx + x1, cy + ht, z1),
                     (cx + x1, cy + ht, spandrel_top_z), (cx + x0, cy + ht, spandrel_top_z)]
        else:
            pts_f = [(cx - ht, cy + x0, z0), (cx - ht, cy + x1, z1),
                     (cx - ht, cy + x1, spandrel_top_z), (cx - ht, cy + x0, spandrel_top_z)]
            pts_b = [(cx + ht, cy + x0, z0), (cx + ht, cy + x1, z1),
                     (cx + ht, cy + x1, spandrel_top_z), (cx + ht, cy + x0, spandrel_top_z)]
        vf = [bm.verts.new(p) for p in pts_f]
        vb = [bm.verts.new(p) for p in pts_b]
        bm.faces.new((vf[0], vf[1], vf[2], vf[3]))
        bm.faces.new((vb[3], vb[2], vb[1], vb[0]))
        bm.faces.new((vf[0], vb[0], vb[1], vf[1]))
        bm.faces.new((vf[3], vf[2], vb[2], vb[3]))

    # Side filler triangles if half_w > arch_r
    side_w = half_w - arch_r
    if side_w > 0.02:
        h = spandrel_top_z - z_spring
        for s in (-1.0, 1.0):
            off = s * (arch_r + side_w * 0.5)
            if axis == "X":
                add_box(bm, (cx + off, cy, z_spring + h * 0.5), (side_w, wall_thick, h))
            else:
                add_box(bm, (cx, cy + off, z_spring + h * 0.5), (wall_thick, side_w, h))


# ---------------------------------------------------------------------------
# Compact Cached Repo PBR Texture Loader (keeps GLB <= 2.5 MB)
# ---------------------------------------------------------------------------

def _get_cached_jpg(src_path, max_dim=384, quality=78):
    if not os.path.exists(src_path):
        return None
    rel_key = os.path.relpath(src_path, PBR_ROOT).replace("/", "_").replace("\\", "_")
    base_key = os.path.splitext(rel_key)[0]
    dst_path = os.path.join(TEX_CACHE_DIR, f"{base_key}_{max_dim}_q{quality}.jpg")
    if os.path.exists(dst_path):
        return dst_path

    img = bpy.data.images.load(src_path, check_existing=False)
    w, h = img.size[0], img.size[1]
    if w > max_dim or h > max_dim:
        scale = max_dim / float(max(w, h))
        img.scale(max(16, int(w * scale)), max(16, int(h * scale)))
    scene = bpy.context.scene
    old_fmt = scene.render.image_settings.file_format
    old_q = scene.render.image_settings.quality
    scene.render.image_settings.file_format = "JPEG"
    scene.render.image_settings.quality = quality
    img.save_render(dst_path, scene=scene)
    scene.render.image_settings.file_format = old_fmt
    scene.render.image_settings.quality = old_q
    bpy.data.images.remove(img)
    return dst_path


def make_repo_pbr_material(
    name,
    rel_folder,
    albedo_file="albedo.jpg",
    normal_file="normal.jpg",
    roughness_file="roughness.jpg",
    tint=(1.0, 1.0, 1.0),
    rough_mult=1.0,
    normal_strength=0.75,
    max_dim=384,
    include_roughness_map=False,
):
    """Builds a Principled BSDF material backed by cached Harare repo PBR textures."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Roughness"].default_value = min(0.96, max(0.15, 0.72 * rough_mult))
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    folder = os.path.join(PBR_ROOT, rel_folder)
    alb_src = _get_cached_jpg(os.path.join(folder, albedo_file), max_dim=max_dim, quality=80)
    nrm_src = _get_cached_jpg(os.path.join(folder, normal_file), max_dim=max_dim, quality=75)

    if alb_src:
        tex_a = nt.nodes.new("ShaderNodeTexImage")
        tex_a.image = bpy.data.images.load(alb_src, check_existing=True)
        tex_a.image.colorspace_settings.name = "sRGB"
        if tint != (1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs[7].default_value = (tint[0], tint[1], tint[2], 1.0)
            nt.links.new(tex_a.outputs["Color"], mix.inputs[6])
            nt.links.new(mix.outputs[2], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)

    if nrm_src:
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.image = bpy.data.images.load(nrm_src, check_existing=True)
        tex_n.image.colorspace_settings.name = "Non-Color"
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    if include_roughness_map:
        rgh_src = _get_cached_jpg(os.path.join(folder, roughness_file), max_dim=256, quality=72)
        if rgh_src:
            tex_r = nt.nodes.new("ShaderNodeTexImage")
            tex_r.image = bpy.data.images.load(rgh_src, check_existing=True)
            tex_r.image.colorspace_settings.name = "Non-Color"
            nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    return mat


def make_pbr_solid(name, color, roughness=0.55, metallic=0.0, emission=None, emission_strength=0.0):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    if emission is not None and emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    return mat


def make_shopfront_glass(name="shopfront_glass", tint=(0.78, 0.90, 0.94), alpha=0.22):
    """Crystal-clear architectural shopfront glass so furnished interiors read sharply."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)
    bsdf.inputs["Roughness"].default_value = 0.04
    bsdf.inputs["Metallic"].default_value = 0.05
    bsdf.inputs["IOR"].default_value = 1.50
    bsdf.inputs["Alpha"].default_value = alpha
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = 0.75
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


def make_water_material(name="fountain_water"):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.14, 0.48, 0.56, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.06
    bsdf.inputs["Metallic"].default_value = 0.08
    bsdf.inputs["Alpha"].default_value = 0.78
    if hasattr(mat, "blend_method"):
        mat.blend_method = "BLEND"
    return mat


# ---------------------------------------------------------------------------
# Pure-NumPy 5x7 Crisp Bitmap Signage Renderer (`emit_from_albedo`)
# ---------------------------------------------------------------------------

_FONT_5X7 = {
    "A": ["01110", "10001", "10001", "11111", "10001", "10001", "10001"],
    "B": ["11110", "10001", "10001", "11110", "10001", "10001", "11110"],
    "C": ["01110", "10001", "10000", "10000", "10000", "10001", "01110"],
    "D": ["11100", "10010", "10001", "10001", "10001", "10010", "11100"],
    "E": ["11111", "10000", "10000", "11110", "10000", "10000", "11111"],
    "F": ["11111", "10000", "10000", "11110", "10000", "10000", "10000"],
    "G": ["01110", "10001", "10000", "10111", "10001", "10001", "01110"],
    "H": ["10001", "10001", "10001", "11111", "10001", "10001", "10001"],
    "I": ["11111", "00100", "00100", "00100", "00100", "00100", "11111"],
    "J": ["00111", "00010", "00010", "00010", "10010", "10010", "01100"],
    "K": ["10001", "10010", "10100", "11000", "10100", "10010", "10001"],
    "L": ["10000", "10000", "10000", "10000", "10000", "10000", "11111"],
    "M": ["10001", "11011", "10101", "10101", "10001", "10001", "10001"],
    "N": ["10001", "11001", "10101", "10011", "10001", "10001", "10001"],
    "O": ["01110", "10001", "10001", "10001", "10001", "10001", "01110"],
    "P": ["11110", "10001", "10001", "11110", "10000", "10000", "10000"],
    "Q": ["01110", "10001", "10001", "10001", "10101", "10010", "01101"],
    "R": ["11110", "10001", "10001", "11110", "10100", "10010", "10001"],
    "S": ["01111", "10000", "10000", "01110", "00001", "00001", "11110"],
    "T": ["11111", "00100", "00100", "00100", "00100", "00100", "00100"],
    "U": ["10001", "10001", "10001", "10001", "10001", "10001", "01110"],
    "V": ["10001", "10001", "10001", "10001", "10001", "01010", "00100"],
    "W": ["10001", "10001", "10001", "10101", "10101", "11011", "10001"],
    "X": ["10001", "10001", "01010", "00100", "01010", "10001", "10001"],
    "Y": ["10001", "10001", "01010", "00100", "00100", "00100", "00100"],
    "Z": ["11111", "00001", "00010", "00100", "01000", "10000", "11111"],
    "0": ["01110", "10011", "10101", "10101", "11001", "10001", "01110"],
    "1": ["00100", "01100", "00100", "00100", "00100", "00100", "01110"],
    "2": ["01110", "10001", "00001", "00110", "01000", "10000", "11111"],
    "3": ["11110", "00001", "00001", "01110", "00001", "00001", "11110"],
    "4": ["00010", "00110", "01010", "10010", "11111", "00010", "00010"],
    "5": ["11111", "10000", "11110", "00001", "00001", "10001", "01110"],
    "6": ["01110", "10000", "11110", "10001", "10001", "10001", "01110"],
    "7": ["11111", "00001", "00010", "00100", "01000", "01000", "01000"],
    "8": ["01110", "10001", "10001", "01110", "10001", "10001", "01110"],
    "9": ["01110", "10001", "10001", "01111", "00001", "00010", "01100"],
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    ".": ["00000", "00000", "00000", "00000", "00000", "01100", "01100"],
    ":": ["00000", "01100", "01100", "00000", "01100", "01100", "00000"],
    "/": ["00001", "00010", "00100", "00100", "01000", "10000", "00000"],
    "$": ["00100", "01111", "10100", "01110", "00101", "11110", "00100"],
    "'": ["00100", "00100", "00000", "00000", "00000", "00000", "00000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def _draw_text_rgba(arr, text, y_top, fg_rgba, scale=3):
    h, w, _ = arr.shape
    text = text.upper()
    char_w = 6 * scale
    total_w = max(1, len(text) * char_w - scale)
    x0 = max(4, (w - total_w) // 2)
    for ch in text:
        glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
        for row_i, row in enumerate(glyph):
            for col_i, bit in enumerate(row):
                if bit == "1":
                    py0 = y_top + row_i * scale
                    px0 = x0 + col_i * scale
                    py1 = min(h, py0 + scale)
                    px1 = min(w, px0 + scale)
                    if py0 >= 0 and px0 >= 0 and py0 < h and px0 < w:
                        arr[py0:py1, px0:px1, :] = fg_rgba
        x0 += char_w


def make_sign_material(
    name,
    lines,
    bg_rgb=(0.08, 0.24, 0.16),
    fg_rgb=(0.98, 0.94, 0.80),
    accent_rgb=(0.88, 0.68, 0.18),
    width=512,
    height=128,
    emit_from_albedo=0.35,
):
    """Generates a crisp pure-NumPy bitmap signage texture packed into Blender."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    arr = np.zeros((height, width, 4), dtype=np.float32)
    arr[:, :, 0] = bg_rgb[0]
    arr[:, :, 1] = bg_rgb[1]
    arr[:, :, 2] = bg_rgb[2]
    arr[:, :, 3] = 1.0

    # Top & bottom accent border stripes
    border = max(4, height // 18)
    arr[:border, :, :3] = accent_rgb
    arr[-border:, :, :3] = accent_rgb
    arr[:, :border, :3] = accent_rgb
    arr[:, -border:, :3] = accent_rgb

    fg_rgba = np.array([fg_rgb[0], fg_rgb[1], fg_rgb[2], 1.0], dtype=np.float32)
    sub_rgba = np.array([accent_rgb[0], accent_rgb[1], accent_rgb[2], 1.0], dtype=np.float32)

    if len(lines) == 1:
        max_chars = max(1, len(lines[0]))
        sc = max(2, min(6, (width - 28) // (max_chars * 6)))
        y_top = max(border + 4, (height - 7 * sc) // 2)
        _draw_text_rgba(arr, lines[0], y_top, fg_rgba, scale=sc)
    else:
        sc1 = max(2, min(5, (width - 28) // (max(1, len(lines[0])) * 6)))
        sc2 = max(2, min(3, (width - 28) // (max(1, len(lines[1])) * 6)))
        y1 = max(border + 6, int(height * 0.20))
        y2 = min(height - border - 7 * sc2 - 4, int(height * 0.62))
        _draw_text_rgba(arr, lines[0], y1, fg_rgba, scale=sc1)
        _draw_text_rgba(arr, lines[1], y2, sub_rgba, scale=sc2)

    # Flip vertically for Blender image buffer (bottom-up)
    arr_flip = np.flipud(arr).copy()
    img = bpy.data.images.new(f"img_{name}", width=width, height=height, alpha=False)
    img.pixels.foreach_set(arr_flip.ravel())
    img.pack()

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.image.colorspace_settings.name = "sRGB"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    bsdf.inputs["Roughness"].default_value = 0.32
    if emit_from_albedo > 0.0:
        nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
        bsdf.inputs["Emission Strength"].default_value = emit_from_albedo
    return mat


def add_sign_panel(col, name, center, width, height, mat, yaw_rad=0.0, thickness=0.06, frame_mat=None):
    """Creates a framed architectural signboard with clean 0..1 front UVs."""
    # Backing frame
    if frame_mat is not None:
        bm_f = bmesh.new()
        add_box(bm_f, (0.0, 0.0, 0.0), (width + 0.08, thickness, height + 0.08))
        f_obj = finalize_bmesh(bm_f, f"{name}_frame", frame_mat, col, uv_scale=0.5)
        f_obj.location = Vector(center)
        f_obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")

    # Front graphic quad facing -Y (local front)
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    fy = -(thickness * 0.5 + 0.006)
    v0 = bm.verts.new((-hw, fy, -hh))
    v1 = bm.verts.new((hw, fy, -hh))
    v2 = bm.verts.new((hw, fy, hh))
    v3 = bm.verts.new((-hw, fy, hh))
    face = bm.faces.new((v0, v1, v2, v3))
    uv_layer = bm.loops.layers.uv.verify()
    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, uv in zip(face.loops, uvs):
        loop[uv_layer].uv = uv
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.location = Vector(center)
    obj.rotation_euler = Euler((0.0, 0.0, yaw_rad), "XYZ")
    link_obj(obj, col)
    return obj


# ---------------------------------------------------------------------------
# Leaf-Card Foliage Generator (Jacaranda / Bougainvillea / Greenery)
# ---------------------------------------------------------------------------

def make_leaf_card_material(name, base_rgb, tip_rgb, seed=11, size=128):
    """Pure-NumPy alpha-cutout botanical leaf cluster card (ZERO sphere/cone trees)."""
    if name in bpy.data.materials:
        return bpy.data.materials[name]

    rng = np.random.default_rng(seed)
    arr = np.zeros((size, size, 4), dtype=np.float32)
    yy, xx = np.mgrid[0:size, 0:size]
    nx = (xx / float(size - 1)) * 2.0 - 1.0
    ny = (yy / float(size - 1)) * 2.0 - 1.0

    # Paint 26 overlapping botanical elliptical leaflets / blossom sprigs
    for _ in range(26):
        cx = rng.uniform(-0.56, 0.56)
        cy = rng.uniform(-0.56, 0.56)
        ang = rng.uniform(0.0, math.pi)
        rx = rng.uniform(0.14, 0.28)
        ry = rng.uniform(0.06, 0.14)
        dx = nx - cx
        dy = ny - cy
        ca, sa = math.cos(ang), math.sin(ang)
        u = (dx * ca + dy * sa) / rx
        v = (-dx * sa + dy * ca) / ry
        mask = (u * u + v * v) <= 1.0
        mix_t = float(rng.uniform(0.0, 1.0))
        col_c = (
            base_rgb[0] * (1.0 - mix_t) + tip_rgb[0] * mix_t,
            base_rgb[1] * (1.0 - mix_t) + tip_rgb[1] * mix_t,
            base_rgb[2] * (1.0 - mix_t) + tip_rgb[2] * mix_t,
        )
        arr[mask, 0] = col_c[0]
        arr[mask, 1] = col_c[1]
        arr[mask, 2] = col_c[2]
        arr[mask, 3] = 1.0

    # Save compact RGBA PNG to cache so glTF keeps alpha cleanly
    img = bpy.data.images.new(f"img_{name}", width=size, height=size, alpha=True)
    img.pixels.foreach_set(np.flipud(arr).ravel())
    img.pack()

    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.image = img
    tex.image.colorspace_settings.name = "sRGB"
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    bsdf.inputs["Roughness"].default_value = 0.65
    if hasattr(mat, "blend_method"):
        mat.blend_method = "CLIP"
    if hasattr(mat, "alpha_threshold"):
        mat.alpha_threshold = 0.45
    mat.use_backface_culling = False
    return mat


def add_leaf_card_cluster(bm, center, radius, card_count=16, card_size=1.15, seed=7):
    """Adds crossed botanical leaf-cards with 0..1 UVs (zero solid spheres/cones)."""
    rng = np.random.default_rng(seed)
    uv_layer = bm.loops.layers.uv.verify()
    cx, cy, cz = center
    for _ in range(card_count):
        # Distribute inside flattened umbrella crown
        theta = rng.uniform(0.0, math.tau)
        rad = radius * math.sqrt(rng.uniform(0.05, 1.0))
        px = cx + math.cos(theta) * rad
        py = cy + math.sin(theta) * rad
        pz = cz + rng.uniform(-radius * 0.35, radius * 0.40)

        rot = Euler(
            (rng.uniform(-0.75, 0.75), rng.uniform(-0.75, 0.75), rng.uniform(0.0, math.tau)),
            "XYZ",
        ).to_matrix()
        hs = card_size * rng.uniform(0.75, 1.25) * 0.5
        corners = [
            Vector((-hs, 0.0, -hs)),
            Vector((hs, 0.0, -hs)),
            Vector((hs, 0.0, hs)),
            Vector((-hs, 0.0, hs)),
        ]
        verts = [bm.verts.new(Vector((px, py, pz)) + (rot @ c)) for c in corners]
        f = bm.faces.new(verts)
        for loop, uv in zip(f.loops, [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]):
            loop[uv_layer].uv = uv


def build_jacaranda_tree(col, name, base_xy, height=6.5, crown_r=3.2, seed=42):
    """Builds a forked-trunk Harare Jacaranda with angled blossom leaf-cards."""
    bark_mat = make_pbr_solid("jacaranda_bark", (0.14, 0.10, 0.07), roughness=0.90)
    blossom_mat = make_leaf_card_material(
        "jacaranda_blossom_cards",
        base_rgb=(0.44, 0.28, 0.74),
        tip_rgb=(0.68, 0.54, 0.92),
        seed=seed,
    )
    bx, by = base_xy
    bm_t = bmesh.new()
    # Main trunk slightly leaning
    trunk_h = height * 0.48
    add_cone(bm_t, (bx, by, trunk_h * 0.5), 0.28, 0.18, trunk_h, segments=8, rot_euler=(0.04, -0.03, 0.0))
    # 5 forked boughs spreading outward
    bough_tips = []
    for i in range(5):
        ang = (i / 5.0) * math.tau + (seed % 7) * 0.2
        tilt = 0.55 + (i % 2) * 0.12
        b_len = height * 0.44
        dx = math.cos(ang) * math.sin(tilt) * b_len
        dy = math.sin(ang) * math.sin(tilt) * b_len
        dz = math.cos(tilt) * b_len
        mid = (bx + dx * 0.5, by + dy * 0.5, trunk_h + dz * 0.45)
        # Align cylinder along vector (dx, dy, dz)
        v_dir = Vector((dx, dy, dz)).normalized()
        quat = Vector((0.0, 0.0, 1.0)).rotation_difference(v_dir)
        add_cone(bm_t, mid, 0.14, 0.06, b_len, segments=6, rot_euler=quat.to_euler())
        bough_tips.append((bx + dx, by + dy, trunk_h + dz))
    finalize_bmesh(bm_t, f"{name}_trunk", bark_mat, col, uv_scale=0.6, smooth=True)

    # Leaf-card canopy clusters at each bough tip + crown center
    bm_l = bmesh.new()
    for idx, tip in enumerate(bough_tips):
        add_leaf_card_cluster(bm_l, tip, radius=crown_r * 0.55, card_count=16, card_size=1.25, seed=seed + idx * 13)
    add_leaf_card_cluster(
        bm_l,
        (bx, by, height * 0.92),
        radius=crown_r * 0.58,
        card_count=18,
        card_size=1.35,
        seed=seed + 99,
    )
    mesh = bpy.data.meshes.new(f"{name}_canopy")
    bm_l.to_mesh(mesh)
    bm_l.free()
    obj = bpy.data.objects.new(f"{name}_canopy", mesh)
    obj.data.materials.append(blossom_mat)
    link_obj(obj, col)


# ---------------------------------------------------------------------------
# Export & Cycles AgX Preview Renderer
# ---------------------------------------------------------------------------

def export_glb(out_path):
    """Exports pure-core glTF 2.0 binary with compact embedded textures."""
    # Audit: ensure every mesh has at least 1 material
    missing = []
    total_tris = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            if len(obj.data.materials) == 0 or any(m is None for m in obj.data.materials):
                missing.append(obj.name)
            obj.data.calc_loop_triangles()
            total_tris += len(obj.data.loop_triangles)
    if missing:
        raise RuntimeError(f"Meshes missing materials: {missing}")

    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=False,
        export_apply=True,
        export_yup=True,
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
        export_image_format="AUTO",
        export_jpeg_quality=78,
        export_lights=False,
        export_cameras=False,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(f"[LOC07_EXPORT] {os.path.basename(out_path)} | {size_mb:.3f} MB ({size_bytes} B) | {total_tris} tris")
    if size_mb > 2.5:
        raise RuntimeError(f"GLB size {size_mb:.3f} MB exceeds 2.5 MB limit: {out_path}")
    return size_bytes, total_tris


def render_cycles_agx_preview(out_png, cam_loc, cam_target, lens=32.0, samples=24, sun_elev_deg=32.0, sun_azim_deg=135.0, interior_lights=None):
    """Renders a 960x540 Cycles AgX denoised preview PNG into scratch."""
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 8

    scene.render.resolution_x = 960
    scene.render.resolution_y = 540
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Punchy"
    except Exception:
        scene.view_settings.look = "None"
    scene.view_settings.exposure = -0.45

    # Nishita physical sky (Harare Highveld crisp afternoon sunlight)
    world = bpy.data.worlds.new("LOC07_PreviewWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out_w = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = True
    sky.sun_elevation = math.radians(sun_elev_deg)
    sky.sun_rotation = math.radians(sun_azim_deg)
    sky.altitude = 1483.0  # Harare elevation in metres
    sky.air_density = 1.0
    sky.dust_density = 1.15
    bg.inputs["Strength"].default_value = 0.28
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out_w.inputs["Surface"])

    # Optional warm interior practical lights (excluded from GLB since export runs before render)
    if interior_lights:
        for idx, linfo in enumerate(interior_lights):
            ldata = bpy.data.lights.new(f"preview_light_{idx}", type=linfo.get("type", "POINT"))
            ldata.energy = linfo.get("energy", 120.0)
            ldata.color = linfo.get("color", (1.0, 0.88, 0.72))
            if ldata.type == "POINT":
                ldata.shadow_soft_size = linfo.get("radius", 0.35)
            elif ldata.type == "AREA":
                ldata.size = linfo.get("size", 1.8)
            lobj = bpy.data.objects.new(f"preview_light_{idx}", ldata)
            lobj.location = Vector(linfo["loc"])
            if "rot" in linfo:
                lobj.rotation_euler = Euler(linfo["rot"], "XYZ")
            scene.collection.objects.link(lobj)

    # Camera
    cam_data = bpy.data.cameras.new("LOC07_PreviewCam")
    cam_data.lens = lens
    cam_data.clip_start = 0.1
    cam_data.clip_end = 250.0
    cam_obj = bpy.data.objects.new("LOC07_PreviewCam", cam_data)
    cam_obj.location = Vector(cam_loc)
    direction = Vector(cam_target) - Vector(cam_loc)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[LOC07_PREVIEW] Rendered {out_png}")
