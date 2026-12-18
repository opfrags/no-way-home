#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Shared Blender 4.3 PBR Material, Geometry & Render Toolkit.
Uses authentic Harare repo PBR texture sets + procedural NumPy graphics (emit_from_albedo,
leaf-card foliage alpha textures, acoustic timber slats, broadcast UI screens).
All exported .glb files are size-audited strictly <= 2.5 MB with 0 missing materials.
"""

import math
import os
import tempfile
import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
TEX_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
MODELS_OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "mount_pleasant_loc10")
PREVIEW_OUT_DIR = "/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc10_previews"
MAX_GLB_BYTES = int(2.5 * 1024 * 1024)

_MAT_CACHE = {}
_IMG_CACHE = {}


def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _MAT_CACHE.clear()
    _IMG_CACHE.clear()


def ensure_collection(name: str):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    bpy.context.scene.collection.children.link(col)
    return col


def link_obj(obj, col=None):
    target = col if col is not None else bpy.context.scene.collection
    if obj.name not in target.objects:
        target.objects.link(obj)
    for c in list(obj.users_collection):
        if c != target:
            c.objects.unlink(obj)
    return obj


def set_smooth_by_angle(obj, angle_deg: float = 35.0):
    mesh = obj.data
    if not isinstance(mesh, bpy.types.Mesh):
        return
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()


def apply_box_uv(obj, scale: float = 0.25):
    """Deterministic cubic/box UV projection in BMesh (no viewport context needed)."""
    mesh = obj.data
    if not isinstance(mesh, bpy.types.Mesh) or len(mesh.polygons) == 0:
        return
    bm = bmesh.new()
    bm.from_mesh(mesh)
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
    bm.to_mesh(mesh)
    bm.free()
    mesh.update()


def _load_scaled_image(path: str, colorspace: str = "sRGB", max_dim: int = 384):
    """Downscale repo PBR image into a crisp native JPEG cache so glTF AUTO embeds lean JPEGs."""
    key = (path, colorspace, max_dim)
    if key in _IMG_CACHE and _IMG_CACHE[key].name in bpy.data.images:
        return _IMG_CACHE[key]
    cache_dir = "/tmp/loc10_tex_cache"
    os.makedirs(cache_dir, exist_ok=True)
    rel_safe = os.path.relpath(path, TEX_ROOT).replace(os.sep, "__").replace(".", "_")
    cached_jpg = os.path.join(cache_dir, f"{rel_safe}_{max_dim}.jpg")
    if not os.path.exists(cached_jpg):
        tmp_img = bpy.data.images.load(path, check_existing=False)
        w, h = tmp_img.size[0], tmp_img.size[1]
        if w > max_dim or h > max_dim:
            scale_f = max_dim / float(max(w, h))
            tmp_img.scale(max(64, int(round(w * scale_f))), max(64, int(round(h * scale_f))))
        tmp_img.filepath_raw = cached_jpg
        tmp_img.file_format = "JPEG"
        tmp_img.save()
        bpy.data.images.remove(tmp_img)

    img = bpy.data.images.load(cached_jpg, check_existing=False)
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    _IMG_CACHE[key] = img
    return img


def make_numpy_image(name: str, rgba: np.ndarray, colorspace: str = "sRGB"):
    """Create a real disk-backed PNG Blender Image from float32 [H, W, 4] array so Cycles & glTF read full RGBA."""
    cache_dir = "/tmp/loc10_tex_cache"
    os.makedirs(cache_dir, exist_ok=True)
    png_path = os.path.join(cache_dir, f"{name}.png")
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    h, w, _ = rgba.shape
    tmp = bpy.data.images.new(name=f"_tmp_{name}", width=w, height=h, alpha=True)
    flipped = np.ascontiguousarray(rgba[::-1, :, :], dtype=np.float32)
    tmp.pixels.foreach_set(flipped.ravel())
    tmp.filepath_raw = png_path
    tmp.file_format = "PNG"
    tmp.save()
    bpy.data.images.remove(tmp)

    img = bpy.data.images.load(png_path, check_existing=False)
    img.name = name
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    img.pack()
    return img


def make_repo_pbr_mat(
    name: str,
    rel_dir: str,
    prefix: str = "",
    tint=(1.0, 1.0, 1.0),
    uv_scale=(1.0, 1.0, 1.0),
    roughness_mult: float = 1.0,
    normal_strength: float = 0.85,
    metallic: float = 0.0,
    max_dim: int = 384,
):
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (650, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (280, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-850, 0)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.location = (-640, 0)
    mp.inputs["Scale"].default_value = uv_scale
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    base_dir = os.path.join(TEX_ROOT, rel_dir)
    alb_path = os.path.join(base_dir, f"{prefix}albedo.jpg")
    nrm_path = os.path.join(base_dir, f"{prefix}normal.jpg")
    rgh_path = os.path.join(base_dir, f"{prefix}roughness.jpg")

    if os.path.exists(alb_path):
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.location = (-360, 260)
        tex.image = _load_scaled_image(alb_path, "sRGB", max_dim)
        nt.links.new(mp.outputs["Vector"], tex.inputs["Vector"])
        if tint != (1.0, 1.0, 1.0):
            mix = nt.nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = (tint[0], tint[1], tint[2], 1.0)
            mix.location = (-40, 260)
            nt.links.new(tex.outputs["Color"], mix.inputs["A"])
            nt.links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
        else:
            nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    else:
        bsdf.inputs["Base Color"].default_value = (tint[0], tint[1], tint[2], 1.0)

    if os.path.exists(rgh_path):
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.location = (-360, -20)
        tex_r.image = _load_scaled_image(rgh_path, "Non-Color", max_dim)
        nt.links.new(mp.outputs["Vector"], tex_r.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 1e-3:
            mth = nt.nodes.new("ShaderNodeMath")
            mth.operation = "MULTIPLY"
            mth.use_clamp = True
            mth.inputs[1].default_value = roughness_mult
            mth.location = (-40, -20)
            nt.links.new(tex_r.outputs["Color"], mth.inputs[0])
            nt.links.new(mth.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = min(1.0, max(0.05, 0.55 * roughness_mult))

    if os.path.exists(nrm_path):
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.location = (-360, -300)
        tex_n.image = _load_scaled_image(nrm_path, "Non-Color", max_dim)
        nt.links.new(mp.outputs["Vector"], tex_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-40, -300)
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    _MAT_CACHE[name] = mat
    return mat


def make_solid_pbr_mat(
    name: str,
    color=(0.5, 0.5, 0.5),
    metallic: float = 0.0,
    roughness: float = 0.45,
    emission=(0.0, 0.0, 0.0),
    emission_strength: float = 0.0,
    alpha: float = 1.0,
    transmission: float = 0.0,
    ior: float = 1.5,
):
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (color[0], color[1], color[2], 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["IOR"].default_value = ior
    if "Alpha" in bsdf.inputs:
        bsdf.inputs["Alpha"].default_value = alpha
    if "Transmission Weight" in bsdf.inputs and transmission > 0.0:
        bsdf.inputs["Transmission Weight"].default_value = transmission
    if emission_strength > 0.0:
        bsdf.inputs["Emission Color"].default_value = (emission[0], emission[1], emission[2], 1.0)
        bsdf.inputs["Emission Strength"].default_value = emission_strength
    if alpha < 0.99:
        mat.blend_method = "BLEND"
    _MAT_CACHE[name] = mat
    return mat


def make_emissive_graphic_mat(
    name: str,
    rgba: np.ndarray,
    emission_strength: float = 2.4,
    roughness: float = 0.22,
    metallic: float = 0.05,
):
    """PBR material using emit_from_albedo: same crisp graphic image drives Base Color & Emission."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    img = make_numpy_image(f"tex_{name}", rgba, "sRGB")
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Emission Strength"].default_value = emission_strength
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-220, 0)
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Emission Color"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    _MAT_CACHE[name] = mat
    return mat


def make_alpha_leaf_card_mat(name: str, rgba: np.ndarray, roughness: float = 0.52):
    """Alpha-hashed/clipped leaf-card foliage material for Jacaranda & Palm fronds."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    img = make_numpy_image(f"tex_{name}", rgba, "sRGB")
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.35
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.25
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-220, 0)
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    _MAT_CACHE[name] = mat
    return mat


def make_acoustic_timber_mat(name: str = "Mat_AcousticTimberSlats"):
    """Procedural warm Mukwa/Teak vertical acoustic timber slat texture (512x512)."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    h, w = 256, 256
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    slat_period = 16.0
    phase = (x % slat_period) / slat_period
    # Dark acoustic felt groove between vertical wood slats
    is_wood = (phase > 0.18).astype(np.float32)
    grain = 0.5 + 0.5 * np.sin(y * 0.17 + np.sin(x * 0.4) * 2.5)
    fine = 0.5 + 0.5 * np.sin(x * 1.9 + y * 0.05)
    slat_id = np.floor(x / slat_period)
    slat_var = 0.88 + 0.22 * ((np.sin(slat_id * 3.71) + 1.0) * 0.5)

    r_wood = np.clip((0.46 + 0.14 * grain + 0.05 * fine) * slat_var, 0.0, 1.0)
    g_wood = np.clip((0.26 + 0.09 * grain + 0.03 * fine) * slat_var, 0.0, 1.0)
    b_wood = np.clip((0.12 + 0.04 * grain) * slat_var, 0.0, 1.0)

    r_felt, g_felt, b_felt = 0.04, 0.04, 0.05
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, 0] = is_wood * r_wood + (1.0 - is_wood) * r_felt
    rgba[:, :, 1] = is_wood * g_wood + (1.0 - is_wood) * g_felt
    rgba[:, :, 2] = is_wood * b_wood + (1.0 - is_wood) * b_felt

    img = make_numpy_image("tex_acoustic_timber", rgba, "sRGB")
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    bsdf = nt.nodes.get("Principled BSDF")
    bsdf.inputs["Roughness"].default_value = 0.42
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-320, 120)
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    _MAT_CACHE[name] = mat
    return mat


def generate_jacaranda_leaf_card_rgba(size: int = 256) -> np.ndarray:
    """Alpha-masked Harare Jacaranda blossom & fine fern foliage card."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = (x / size) * 2.0 - 1.0
    ny = (y / size) * 2.0 - 1.0
    rng = np.random.default_rng(1042)
    rgba = np.zeros((size, size, 4), dtype=np.float32)

    # Central woody twig & sub-stems
    stem = (np.abs(nx - 0.06 * np.sin(ny * 3.0)) < 0.025) & (ny > -0.9) & (ny < 0.75)
    rgba[stem] = [0.22, 0.16, 0.12, 1.0]

    # Scatter 48 fine green fern-leaf ellipses
    for _ in range(48):
        cx = rng.uniform(-0.78, 0.78)
        cy = rng.uniform(-0.72, 0.78)
        if cx * cx + cy * cy > 0.78:
            continue
        ang = rng.uniform(0.0, math.pi)
        rx = rng.uniform(0.07, 0.16)
        ry = rng.uniform(0.03, 0.07)
        dx, dy = nx - cx, ny - cy
        u = dx * math.cos(ang) + dy * math.sin(ang)
        v = -dx * math.sin(ang) + dy * math.cos(ang)
        m = (u * u) / (rx * rx) + (v * v) / (ry * ry) < 1.0
        tone = rng.uniform(0.82, 1.15)
        rgba[m, 0] = np.clip(0.14 * tone, 0.0, 1.0)
        rgba[m, 1] = np.clip(0.36 * tone, 0.0, 1.0)
        rgba[m, 2] = np.clip(0.13 * tone, 0.0, 1.0)
        rgba[m, 3] = 1.0

    # Scatter 85 Harare Jacaranda violet-lavender blossom petals
    for _ in range(85):
        cx = rng.uniform(-0.82, 0.82)
        cy = rng.uniform(-0.76, 0.82)
        if cx * cx + cy * cy > 0.80:
            continue
        rad = rng.uniform(0.045, 0.11)
        m = (nx - cx) ** 2 + (ny - cy) ** 2 < rad * rad
        violet_pick = rng.uniform(0.0, 1.0)
        r = 0.44 + 0.24 * violet_pick
        g = 0.24 + 0.18 * violet_pick
        b = 0.76 + 0.20 * violet_pick
        rgba[m, 0] = r
        rgba[m, 1] = g
        rgba[m, 2] = b
        rgba[m, 3] = 1.0

    return rgba


def generate_palm_frond_rgba(size: int = 256) -> np.ndarray:
    """Alpha-masked feathered Queen Palm frond with individual arched leaflets."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    u = x / float(size - 1)  # 0..1 across width
    v = y / float(size - 1)  # 0..1 base to tip
    rgba = np.zeros((size, size, 4), dtype=np.float32)

    # Central rachis spine along u = 0.5
    spine_w = 0.028 * (1.0 - 0.7 * v)
    spine = np.abs(u - 0.5) < spine_w
    rgba[spine] = [0.28, 0.42, 0.15, 1.0]

    # 22 pairs of tapered feathery leaflets fanning out from rachis
    n_leaflets = 22
    for i in range(n_leaflets):
        t = 0.06 + 0.88 * (i / float(n_leaflets))
        reach = 0.46 * math.sin(math.pi * min(0.98, max(0.08, t)))
        for side in (-1.0, 1.0):
            # Line from (0.5, t) to (0.5 + side*reach, t + 0.09)
            du = (u - 0.5) * side
            valid_u = (du >= 0.0) & (du <= reach)
            frac = np.clip(du / max(reach, 1e-4), 0.0, 1.0)
            center_v = t + 0.075 * frac + 0.03 * (frac * frac)
            half_h = 0.015 * (1.0 - 0.75 * frac)
            m = valid_u & (np.abs(v - center_v) < half_h)
            shade = (0.85 + 0.25 * (1.0 - frac))[m]
            rgba[m, 0] = np.clip(0.14 * shade, 0.0, 1.0)
            rgba[m, 1] = np.clip(0.42 * shade, 0.0, 1.0)
            rgba[m, 2] = np.clip(0.14 * shade, 0.0, 1.0)
            rgba[m, 3] = 1.0

    return rgba


def _draw_rect(rgba, x0, y0, x1, y1, color):
    h, w, _ = rgba.shape
    ix0 = max(0, min(w, int(x0 * w)))
    ix1 = max(0, min(w, int(x1 * w)))
    iy0 = max(0, min(h, int(y0 * h)))
    iy1 = max(0, min(h, int(y1 * h)))
    rgba[iy0:iy1, ix0:ix1, :3] = color[:3]
    rgba[iy0:iy1, ix0:ix1, 3] = 1.0


def generate_worship_led_screen_rgba(w: int = 512, h: int = 256) -> np.ndarray:
    """High-contrast glowing panoramic worship LED screen graphic for the auditorium stage."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / float(w)
    v = y / float(h)
    dx = (u - 0.5) * 1.8
    dy = v - 0.45
    rad = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    # Royal purple-indigo & warm gold volumetric light rays
    rays = 0.5 + 0.5 * np.cos(ang * 14.0)
    glow = np.exp(-rad * 2.2)
    horizon = np.exp(-((v - 0.78) * 6.0) ** 2)

    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, 0] = np.clip(0.08 + 0.88 * glow + 0.25 * rays * glow + 0.35 * horizon, 0.0, 1.0)
    rgba[:, :, 1] = np.clip(0.06 + 0.62 * glow + 0.18 * rays * glow + 0.22 * horizon, 0.0, 1.0)
    rgba[:, :, 2] = np.clip(0.24 + 0.34 * glow + 0.30 * (1.0 - rad) * 0.6, 0.0, 1.0)

    # Stylized architectural golden cross emblem centered
    _draw_rect(rgba, 0.490, 0.18, 0.510, 0.66, (1.0, 0.94, 0.72))
    _draw_rect(rgba, 0.435, 0.31, 0.565, 0.35, (1.0, 0.94, 0.72))

    # Live choir audio equalizer / 94 dB waveform bars along bottom banner
    rng = np.random.default_rng(94)
    for i in range(44):
        bx0 = 0.08 + i * (0.84 / 44.0)
        bx1 = bx0 + 0.012
        bh = 0.03 + 0.14 * float(rng.uniform(0.25, 1.0)) * (1.0 - abs(i - 22) / 28.0)
        col = (1.0, 0.78, 0.24) if bh > 0.10 else (0.45, 0.85, 1.0)
        _draw_rect(rgba, bx0, 0.88 - bh, bx1, 0.89, col)

    # Subtle LED pixel-pitch scanlines
    scan = 0.92 + 0.08 * np.sin(y * 1.5)
    rgba[:, :, :3] *= scan[:, :, None]
    # Crisp dark bezel border
    _draw_rect(rgba, 0.0, 0.0, 1.0, 0.03, (0.04, 0.04, 0.06))
    _draw_rect(rgba, 0.0, 0.97, 1.0, 1.0, (0.04, 0.04, 0.06))
    return np.clip(rgba, 0.0, 1.0)


def generate_fascia_sign_rgba(w: int = 512, h: int = 128) -> np.ndarray:
    """Exterior architectural bronze fascia panel with glowing warm-gold liturgical stripes & emblem."""
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, 0] = 0.06
    rgba[:, :, 1] = 0.065
    rgba[:, :, 2] = 0.08
    # Architectural double gold accent bars
    _draw_rect(rgba, 0.04, 0.14, 0.96, 0.20, (0.98, 0.78, 0.28))
    _draw_rect(rgba, 0.04, 0.80, 0.96, 0.86, (0.98, 0.78, 0.28))
    # Geometric illuminated lettering blocks ("MOUNT PLEASANT CELEBRATION")
    for i in range(26):
        if i in (5, 14):
            continue
        x0 = 0.08 + i * 0.032
        _draw_rect(rgba, x0, 0.34, x0 + 0.022, 0.66, (1.0, 0.92, 0.72))
        if i % 3 == 0:
            _draw_rect(rgba, x0 + 0.005, 0.44, x0 + 0.017, 0.56, (0.08, 0.08, 0.10))
    return rgba


def generate_av_multiview_rgba(w: int = 512, h: int = 256) -> np.ndarray:
    """AV Broadcast Booth 4-up quad multi-view + 94 dB SPL spectrum analyzer monitor."""
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = [0.03, 0.04, 0.06]
    # Top-left: Stage Cam 1 preview (warm amber/indigo stage)
    _draw_rect(rgba, 0.02, 0.04, 0.48, 0.48, (0.14, 0.10, 0.24))
    _draw_rect(rgba, 0.14, 0.16, 0.36, 0.36, (0.95, 0.75, 0.35))
    _draw_rect(rgba, 0.03, 0.05, 0.12, 0.10, (0.92, 0.12, 0.12))  # LIVE red tally
    # Top-right: Choir Cam 2 preview
    _draw_rect(rgba, 0.52, 0.04, 0.98, 0.48, (0.10, 0.14, 0.22))
    _draw_rect(rgba, 0.56, 0.24, 0.94, 0.44, (0.45, 0.22, 0.52))
    _draw_rect(rgba, 0.53, 0.05, 0.62, 0.10, (0.15, 0.85, 0.35))  # PREVIEW green tally
    # Bottom-left: 94.0 dB SPL Bass Acoustic Masking Meter
    _draw_rect(rgba, 0.02, 0.52, 0.48, 0.96, (0.04, 0.07, 0.10))
    for i in range(18):
        bx = 0.05 + i * 0.022
        lvl = 0.10 + 0.28 * abs(math.sin(i * 0.45 + 0.6))
        col = (0.98, 0.24, 0.18) if lvl > 0.30 else ((0.98, 0.76, 0.15) if lvl > 0.20 else (0.18, 0.92, 0.52))
        _draw_rect(rgba, bx, 0.92 - lvl, bx + 0.015, 0.92, col)
    # Bottom-right: Ku-Band Satellite Uplink Telemetry & Signal Tap
    _draw_rect(rgba, 0.52, 0.52, 0.98, 0.96, (0.04, 0.09, 0.12))
    for row in range(6):
        ry = 0.57 + row * 0.06
        _draw_rect(rgba, 0.55, ry, 0.78 + 0.14 * ((row * 37) % 10) / 10.0, ry + 0.025, (0.20, 0.88, 0.95))
    return rgba


# ------------------------------------------------------------------------------
# O(1) Clean BMesh Geometry Builders (Beveled, Properly Normal-Oriented, UV-Mapped)
# ------------------------------------------------------------------------------

def add_box(
    name: str,
    size,
    location=(0.0, 0.0, 0.0),
    rotation=(0.0, 0.0, 0.0),
    mat=None,
    bevel: float = 0.0,
    bevel_segs: int = 1,
    uv_scale: float = 0.25,
    col=None,
):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel > 0.0:
        max_b = min(size[0], size[1], size[2]) * 0.22
        b_amt = min(bevel, max_b)
        if b_amt > 1e-4:
            bmesh.ops.bevel(
                bm,
                geom=list(bm.edges),
                offset=b_amt,
                segments=bevel_segs,
                affect="EDGES",
                clamp_overlap=True,
            )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    apply_box_uv(obj, uv_scale)
    set_smooth_by_angle(obj)
    return link_obj(obj, col)


def add_cylinder(
    name: str,
    radius: float,
    depth: float,
    segments: int = 20,
    location=(0.0, 0.0, 0.0),
    rotation=(0.0, 0.0, 0.0),
    mat=None,
    radius2: float = None,
    uv_scale: float = 0.35,
    col=None,
):
    bm = bmesh.new()
    r2 = radius if radius2 is None else radius2
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=r2,
        depth=depth,
    )
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    apply_box_uv(obj, uv_scale)
    set_smooth_by_angle(obj)
    return link_obj(obj, col)


def add_uv_quad(
    name: str,
    width: float,
    height: float,
    location=(0.0, 0.0, 0.0),
    rotation=(0.0, 0.0, 0.0),
    mat=None,
    col=None,
):
    """Creates a clean 0..1 UV-mapped quad in the XZ plane facing -Y/+Y (or rotated)."""
    bm = bmesh.new()
    hw, hh = width * 0.5, height * 0.5
    v0 = bm.verts.new((-hw, 0.0, -hh))
    v1 = bm.verts.new((hw, 0.0, -hh))
    v2 = bm.verts.new((hw, 0.0, hh))
    v3 = bm.verts.new((-hw, 0.0, hh))
    f = bm.faces.new((v0, v1, v2, v3))
    uv = bm.loops.layers.uv.verify()
    coords = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
    for loop, c in zip(f.loops, coords):
        loop[uv].uv = c
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    return link_obj(obj, col)


def add_leaf_card_jacaranda(name: str, location, scale: float, bark_mat, leaf_mat, seed: int = 1, col=None):
    """Multi-segment forked trunk + crossed alpha leaf-card Jacaranda canopy (ZERO sphere/cone!)."""
    rng = np.random.default_rng(seed)
    root_x, root_y, root_z = location
    trunk_h = 3.2 * scale
    # Lower & upper trunk segments
    add_cylinder(
        f"{name}_Trunk",
        radius=0.22 * scale,
        radius2=0.14 * scale,
        depth=trunk_h,
        segments=10,
        location=(root_x, root_y, root_z + trunk_h * 0.5),
        mat=bark_mat,
        col=col,
    )
    # 5 forked structural limbs + leaf-card clusters
    bm_cards = bmesh.new()
    uv_layer = bm_cards.loops.layers.uv.verify()

    for i in range(5):
        ang = (i / 5.0) * math.tau + rng.uniform(-0.22, 0.22)
        tilt = rng.uniform(0.42, 0.72)
        limb_len = rng.uniform(2.1, 3.0) * scale
        bx = root_x + math.cos(ang) * (limb_len * 0.5 * math.sin(tilt))
        by = root_y + math.sin(ang) * (limb_len * 0.5 * math.sin(tilt))
        bz = root_z + trunk_h * 0.86 + limb_len * 0.5 * math.cos(tilt)
        # Limb orientation
        vec = Vector((math.cos(ang) * math.sin(tilt), math.sin(ang) * math.sin(tilt), math.cos(tilt)))
        rot_q = Vector((0, 0, 1)).rotation_difference(vec)
        add_cylinder(
            f"{name}_Limb_{i}",
            radius=0.10 * scale,
            radius2=0.045 * scale,
            depth=limb_len,
            segments=7,
            location=(bx, by, bz),
            rotation=tuple(rot_q.to_euler()),
            mat=bark_mat,
            col=col,
        )
        # Cluster of 7 intersecting tilted leaf cards around each limb tip
        tip = Vector((
            root_x + math.cos(ang) * limb_len * math.sin(tilt),
            root_y + math.sin(ang) * limb_len * math.sin(tilt),
            root_z + trunk_h * 0.86 + limb_len * math.cos(tilt),
        ))
        for _ in range(7):
            off = Vector((
                rng.uniform(-1.35, 1.35) * scale,
                rng.uniform(-1.35, 1.35) * scale,
                rng.uniform(-0.45, 0.85) * scale,
            ))
            cpos = tip + off
            card_w = rng.uniform(1.45, 2.25) * scale
            card_h = card_w * rng.uniform(0.85, 1.15)
            mat_rot = Euler((
                rng.uniform(-0.65, 0.65),
                rng.uniform(-0.65, 0.65),
                rng.uniform(0.0, math.tau),
            )).to_matrix()
            hw, hh = card_w * 0.5, card_h * 0.5
            pts = [
                cpos + mat_rot @ Vector((-hw, 0.0, -hh)),
                cpos + mat_rot @ Vector((hw, 0.0, -hh)),
                cpos + mat_rot @ Vector((hw, 0.0, hh)),
                cpos + mat_rot @ Vector((-hw, 0.0, hh)),
            ]
            verts = [bm_cards.verts.new(p) for p in pts]
            f = bm_cards.faces.new(verts)
            for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
                loop[uv_layer].uv = uv

    # Crown top fill cards
    for _ in range(10):
        cpos = Vector((
            root_x + rng.uniform(-1.5, 1.5) * scale,
            root_y + rng.uniform(-1.5, 1.5) * scale,
            root_z + trunk_h + rng.uniform(1.2, 2.4) * scale,
        ))
        card_w = rng.uniform(1.6, 2.4) * scale
        mat_rot = Euler((rng.uniform(-0.55, 0.55), rng.uniform(-0.55, 0.55), rng.uniform(0, math.tau))).to_matrix()
        hw = card_w * 0.5
        verts = [
            bm_cards.verts.new(cpos + mat_rot @ Vector((-hw, 0.0, -hw))),
            bm_cards.verts.new(cpos + mat_rot @ Vector((hw, 0.0, -hw))),
            bm_cards.verts.new(cpos + mat_rot @ Vector((hw, 0.0, hw))),
            bm_cards.verts.new(cpos + mat_rot @ Vector((-hw, 0.0, hw))),
        ]
        f = bm_cards.faces.new(verts)
        for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            loop[uv_layer].uv = uv

    mesh = bpy.data.meshes.new(f"{name}_LeafCards")
    bm_cards.to_mesh(mesh)
    bm_cards.free()
    obj = bpy.data.objects.new(f"{name}_LeafCards", mesh)
    obj.data.materials.append(leaf_mat)
    link_obj(obj, col)


def add_leaf_card_palm(name: str, location, height: float, bark_mat, frond_mat, seed: int = 1, col=None):
    """Tapered multi-ring Queen Palm trunk + 12 arched feathered frond leaf cards."""
    rng = np.random.default_rng(seed)
    rx, ry, rz = location
    segs = 5
    seg_h = height / segs
    cur_x, cur_y = rx, ry
    lean_x = rng.uniform(-0.08, 0.08)
    lean_y = rng.uniform(-0.08, 0.08)
    for s in range(segs):
        t0 = s / float(segs)
        r_bot = 0.24 * (1.0 - 0.35 * t0)
        r_top = 0.24 * (1.0 - 0.35 * ((s + 1) / float(segs)))
        nx = cur_x + lean_x * seg_h * (s + 0.5) * 0.4
        ny = cur_y + lean_y * seg_h * (s + 0.5) * 0.4
        add_cylinder(
            f"{name}_Trunk_{s}",
            radius=r_bot,
            radius2=r_top,
            depth=seg_h * 1.04,
            segments=10,
            location=((cur_x + nx) * 0.5, (cur_y + ny) * 0.5, rz + (s + 0.5) * seg_h),
            mat=bark_mat,
            col=col,
        )
        cur_x, cur_y = nx, ny

    crown = Vector((cur_x, cur_y, rz + height))
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    for i in range(12):
        ang = (i / 12.0) * math.tau + rng.uniform(-0.12, 0.12)
        pitch = 0.25 if i % 2 == 0 else 0.55
        frond_len = rng.uniform(2.6, 3.4)
        frond_w = 0.92
        # Build 4-segment drooping arched ribbon per frond
        n_arc = 4
        prev_l = prev_r = None
        dir_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
        side_xy = Vector((-math.sin(ang), math.cos(ang), 0.0))
        for k in range(n_arc + 1):
            frac = k / float(n_arc)
            dist = frond_len * frac
            z_off = math.sin(pitch) * dist - 0.42 * (frac * frac) * frond_len * 0.45
            center = crown + dir_xy * dist + Vector((0.0, 0.0, z_off))
            w_here = frond_w * 0.5 * (0.35 + 0.65 * math.sin(math.pi * min(0.92, max(0.1, frac))))
            vl = bm.verts.new(center - side_xy * w_here)
            vr = bm.verts.new(center + side_xy * w_here)
            if prev_l is not None:
                f = bm.faces.new((prev_l, prev_r, vr, vl))
                v0 = (k - 1) / float(n_arc)
                v1 = k / float(n_arc)
                for loop, uv in zip(f.loops, [(0.0, v0), (1.0, v0), (1.0, v1), (0.0, v1)]):
                    loop[uv_layer].uv = uv
            prev_l, prev_r = vl, vr

    mesh = bpy.data.meshes.new(f"{name}_Fronds")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{name}_Fronds", mesh)
    obj.data.materials.append(frond_mat)
    link_obj(obj, col)


def audit_and_export_glb(out_path: str):
    """Audit all meshes have materials, export clean glTF binary (GLB), enforce <= 2.5 MB."""
    os.makedirs(os.path.dirname(out_path), exist_ok=True)
    missing_mat = []
    tri_count = 0
    mesh_count = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            mesh_count += 1
            if len(obj.data.materials) == 0 or any(m is None for m in obj.data.materials):
                missing_mat.append(obj.name)
            for p in obj.data.polygons:
                tri_count += max(1, len(p.vertices) - 2)
    if missing_mat:
        raise RuntimeError(f"Missing materials on meshes: {missing_mat}")

    # Hide cameras/lights from export by selecting only MESH/EMPTY objects
    bpy.ops.object.select_all(action="DESELECT")
    for obj in bpy.data.objects:
        if obj.type in ("MESH", "EMPTY"):
            obj.select_set(True)

    bpy.ops.export_scene.gltf(
        filepath=out_path,
        export_format="GLB",
        use_selection=True,
        export_apply=True,
        export_yup=True,
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="AUTO",
        export_image_quality=78,
        export_lights=False,
        export_cameras=False,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(f"[GLB AUDIT] {os.path.basename(out_path)}: {size_mb:.3f} MB | meshes={mesh_count} | tris={tri_count} | missing_mats=0")
    if size_bytes > MAX_GLB_BYTES:
        raise RuntimeError(f"GLB exceeds 2.5 MB budget: {out_path} is {size_mb:.3f} MB")
    return {"path": out_path, "size_bytes": size_bytes, "size_mb": round(size_mb, 3), "meshes": mesh_count, "tris": tri_count}


def render_cycles_agx_preview(
    out_png: str,
    cam_location,
    look_at,
    lens: float = 28.0,
    samples: int = 24,
    width: int = 960,
    height: int = 540,
    sky_mode: str = "harare_sun",
):
    """Render a clean 960x540 Cycles AgX denoised preview PNG."""
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 8

    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    # AgX Color Management
    try:
        scene.view_settings.view_transform = "AgX"
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        scene.view_settings.view_transform = "Filmic"
    scene.view_settings.exposure = -1.15 if sky_mode == "harare_sun" else 0.15

    # World lighting
    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    if sky_mode == "harare_sun":
        sky = nt.nodes.new("ShaderNodeTexSky")
        sky.sky_type = "NISHITA"
        sky.sun_elevation = math.radians(34.0)
        sky.sun_rotation = math.radians(135.0)
        sky.altitude = 1480.0  # Harare Highveld elevation (1,483 m)
        sky.air_density = 1.0
        sky.dust_density = 1.15
        bg.inputs["Strength"].default_value = 0.55
        nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    else:
        bg.inputs["Color"].default_value = (0.04, 0.045, 0.075, 1.0)
        bg.inputs["Strength"].default_value = 0.45
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Camera setup
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = lens
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(cam_location)
    direction = Vector(look_at) - Vector(cam_location)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW RENDER] Saved {out_png} ({width}x{height}, {samples} samples, AgX)")
    # Cleanup camera & world before any subsequent export
    bpy.data.objects.remove(cam_obj, do_unlink=True)
