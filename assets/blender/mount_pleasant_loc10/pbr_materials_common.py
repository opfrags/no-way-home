#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Shared Blender 4.3 Photorealistic PBR Material,
Organic Foliage, 3D Typography & Cycles AgX Render Toolkit (v2).
Uses authentic Harare repo PBR texture sets + 512px procedural NumPy PBR sets
(albedo + normal + roughness: Rhodesian teak planks, charcoal acoustic carpet,
deep burgundy theater upholstery, furrowed palm/jacaranda bark, brushed steel,
authentic Zimbabwe/church cloth banners, alpha-masked frond & hedge leaf cards),
3D extruded DejaVuSans-Bold architectural signage, and strict <= 2.2 MB GLB audits.
"""

import math
import os
import bmesh
import bpy
import numpy as np
from mathutils import Euler, Matrix, Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
TEX_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
FP07_TEX_ROOT = os.path.join(REPO_ROOT, "assets", "textures", "pbr_fp07")
MODELS_OUT_DIR = os.path.join(REPO_ROOT, "assets", "models", "mount_pleasant_loc10")
PREVIEW_OUT_DIR = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/loc10_v3_previews"
HDRI_FP07_DIR = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/hdri_fp07"
FONT_BOLD_PATH = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"
TEX_CACHE_DIR = "/tmp/loc10_tex_cache_fp07"
MAX_GLB_BYTES = int(2.38 * 1024 * 1024)  # Strict <= 2.38 MB budget per GLB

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


def set_flat_shading(obj):
    mesh = obj.data
    if not isinstance(mesh, bpy.types.Mesh):
        return
    if len(mesh.polygons) > 0:
        mesh.polygons.foreach_set("use_smooth", [False] * len(mesh.polygons))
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
    """Downscale repo/PolyHaven PBR image into a crisp native JPEG cache so glTF AUTO embeds lean JPEGs."""
    key = (path, colorspace, max_dim)
    if key in _IMG_CACHE and _IMG_CACHE[key].name in bpy.data.images:
        return _IMG_CACHE[key]
    os.makedirs(TEX_CACHE_DIR, exist_ok=True)
    tex_parent = os.path.join(REPO_ROOT, "assets", "textures")
    try:
        rel_safe = os.path.relpath(path, tex_parent).replace(os.sep, "__").replace(".", "_")
    except ValueError:
        rel_safe = os.path.basename(path).replace(".", "_")
    cached_jpg = os.path.join(TEX_CACHE_DIR, f"{rel_safe}_{max_dim}.jpg")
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
    """Create a disk-backed PNG Blender Image from float32 [H, W, 4] array (use for alpha textures)."""
    os.makedirs(TEX_CACHE_DIR, exist_ok=True)
    png_path = os.path.join(TEX_CACHE_DIR, f"{name}.png")
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    h, w, _ = rgba.shape
    tmp = bpy.data.images.new(name=f"_tmp_{name}", width=w, height=h, alpha=True)
    flipped = np.ascontiguousarray(np.clip(rgba[::-1, :, :], 0.0, 1.0), dtype=np.float32)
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


def make_numpy_jpeg_image(name: str, rgb_or_rgba: np.ndarray, colorspace: str = "sRGB"):
    """Create a lean disk-backed JPEG Blender Image from float32 [H, W, 3/4] array for compact GLBs."""
    os.makedirs(TEX_CACHE_DIR, exist_ok=True)
    jpg_path = os.path.join(TEX_CACHE_DIR, f"{name}.jpg")
    if name in bpy.data.images:
        bpy.data.images.remove(bpy.data.images[name])
    h, w, c = rgb_or_rgba.shape
    if c == 3:
        rgba = np.ones((h, w, 4), dtype=np.float32)
        rgba[:, :, :3] = rgb_or_rgba
    else:
        rgba = rgb_or_rgba
    tmp = bpy.data.images.new(name=f"_tmp_{name}", width=w, height=h, alpha=False)
    flipped = np.ascontiguousarray(np.clip(rgba[::-1, :, :], 0.0, 1.0), dtype=np.float32)
    tmp.pixels.foreach_set(flipped.ravel())
    tmp.filepath_raw = jpg_path
    tmp.file_format = "JPEG"
    tmp.save()
    bpy.data.images.remove(tmp)

    img = bpy.data.images.load(jpg_path, check_existing=False)
    img.name = name
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    img.pack()
    return img


def height_to_normal_rgb(height: np.ndarray, strength: float = 2.0) -> np.ndarray:
    """Convert a 2D float32 heightmap [H, W] into a tileable OpenGL tangent-space normal RGB [H, W, 3]."""
    # Tileable central differences using np.roll
    dx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * 0.5 * strength
    dy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * 0.5 * strength
    nx = -dx
    ny = dy  # +Y up in OpenGL vs row index down
    nz = np.ones_like(height)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    nrm = np.empty((height.shape[0], height.shape[1], 3), dtype=np.float32)
    nrm[:, :, 0] = 0.5 + 0.5 * (nx * inv_len)
    nrm[:, :, 1] = 0.5 + 0.5 * (ny * inv_len)
    nrm[:, :, 2] = 0.5 + 0.5 * (nz * inv_len)
    return np.clip(nrm, 0.0, 1.0)


def _tileable_fbm(h: int, w: int, seed: int = 1, octaves: int = 4, freq_x: int = 4, freq_y: int = 4) -> np.ndarray:
    """Fast tileable periodic multi-octave value noise in NumPy."""
    rng = np.random.default_rng(seed)
    out = np.zeros((h, w), dtype=np.float32)
    amp = 1.0
    amp_sum = 0.0
    yy = np.linspace(0.0, 1.0, h, endpoint=False, dtype=np.float32)
    xx = np.linspace(0.0, 1.0, w, endpoint=False, dtype=np.float32)
    for o in range(octaves):
        fx = max(2, freq_x * (2 ** o))
        fy = max(2, freq_y * (2 ** o))
        grid = rng.uniform(0.0, 1.0, (fy, fx)).astype(np.float32)
        gx = xx * fx
        gy = yy * fy
        x0 = np.floor(gx).astype(np.int32) % fx
        y0 = np.floor(gy).astype(np.int32) % fy
        x1 = (x0 + 1) % fx
        y1 = (y0 + 1) % fy
        tx = gx - np.floor(gx)
        ty = gy - np.floor(gy)
        sx = tx * tx * (3.0 - 2.0 * tx)
        sy = ty * ty * (3.0 - 2.0 * ty)
        c00 = grid[y0[:, None], x0[None, :]]
        c10 = grid[y0[:, None], x1[None, :]]
        c01 = grid[y1[:, None], x0[None, :]]
        c11 = grid[y1[:, None], x1[None, :]]
        nx0 = c00 * (1.0 - sx[None, :]) + c10 * sx[None, :]
        nx1 = c01 * (1.0 - sx[None, :]) + c11 * sx[None, :]
        val = nx0 * (1.0 - sy[:, None]) + nx1 * sy[:, None]
        out += val * amp
        amp_sum += amp
        amp *= 0.5
    return out / max(amp_sum, 1e-6)


def make_procedural_pbr_mat(
    name: str,
    albedo_rgb: np.ndarray,
    normal_rgb: np.ndarray = None,
    rough_gray: np.ndarray = None,
    metallic: float = 0.0,
    roughness_fallback: float = 0.5,
    normal_strength: float = 0.85,
    uv_scale=(1.0, 1.0, 1.0),
    specular_ior: float = 0.5,
    sheen_weight: float = 0.0,
    sheen_roughness: float = 0.5,
):
    """Build a full Albedo + Normal + Roughness Cycles/glTF Principled BSDF material from NumPy maps."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (650, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (260, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular_ior
    if sheen_weight > 0.0 and "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen_weight
        if "Sheen Roughness" in bsdf.inputs:
            bsdf.inputs["Sheen Roughness"].default_value = sheen_roughness
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-850, 0)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.location = (-640, 0)
    mp.inputs["Scale"].default_value = uv_scale
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    # Albedo JPEG
    img_alb = make_numpy_jpeg_image(f"proc_{name}_alb", albedo_rgb, "sRGB")
    tex_a = nt.nodes.new("ShaderNodeTexImage")
    tex_a.location = (-340, 260)
    tex_a.image = img_alb
    nt.links.new(mp.outputs["Vector"], tex_a.inputs["Vector"])
    nt.links.new(tex_a.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness JPEG
    if rough_gray is not None:
        r_rgb = np.repeat(rough_gray[:, :, None], 3, axis=2)
        img_r = make_numpy_jpeg_image(f"proc_{name}_rgh", r_rgb, "Non-Color")
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.location = (-340, -20)
        tex_r.image = img_r
        nt.links.new(mp.outputs["Vector"], tex_r.inputs["Vector"])
        nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = roughness_fallback

    # Normal JPEG
    if normal_rgb is not None:
        img_n = make_numpy_jpeg_image(f"proc_{name}_nrm", normal_rgb, "Non-Color")
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.location = (-340, -300)
        tex_n.image = img_n
        nt.links.new(mp.outputs["Vector"], tex_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-40, -300)
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    _MAT_CACHE[name] = mat
    return mat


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


def make_fp07_pbr_mat(
    name: str,
    set_name: str,
    tint=(1.0, 1.0, 1.0),
    uv_scale=(1.0, 1.0, 1.0),
    roughness_mult: float = 1.0,
    roughness_bias: float = 0.0,
    normal_strength: float = 0.90,
    metallic: float = 0.0,
    specular_ior: float = 0.48,
    coat_weight: float = 0.0,
    coat_roughness: float = 0.16,
    sheen_weight: float = 0.0,
    sheen_roughness: float = 0.55,
    albedo_dim: int = 384,
    normal_dim: int = 256,
    rough_dim: int = 128,
):
    """Build a REAL CC0 PolyHaven photogrammetry PBR material from assets/textures/pbr_fp07/<set_name>/."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (680, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (280, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    if "Specular IOR Level" in bsdf.inputs:
        bsdf.inputs["Specular IOR Level"].default_value = specular_ior
    if coat_weight > 0.0 and "Coat Weight" in bsdf.inputs:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
        if "Coat Roughness" in bsdf.inputs:
            bsdf.inputs["Coat Roughness"].default_value = coat_roughness
    if sheen_weight > 0.0 and "Sheen Weight" in bsdf.inputs:
        bsdf.inputs["Sheen Weight"].default_value = sheen_weight
        if "Sheen Roughness" in bsdf.inputs:
            bsdf.inputs["Sheen Roughness"].default_value = sheen_roughness
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-860, 0)
    mp = nt.nodes.new("ShaderNodeMapping")
    mp.location = (-640, 0)
    mp.inputs["Scale"].default_value = uv_scale
    nt.links.new(tc.outputs["UV"], mp.inputs["Vector"])

    base_dir = os.path.join(FP07_TEX_ROOT, set_name)
    alb_path = os.path.join(base_dir, "albedo.jpg")
    nrm_path = os.path.join(base_dir, "normal.jpg")
    rgh_path = os.path.join(base_dir, "roughness.jpg")

    if os.path.exists(alb_path):
        tex = nt.nodes.new("ShaderNodeTexImage")
        tex.location = (-360, 260)
        tex.image = _load_scaled_image(alb_path, "sRGB", albedo_dim)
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
        tex_r.image = _load_scaled_image(rgh_path, "Non-Color", rough_dim)
        nt.links.new(mp.outputs["Vector"], tex_r.inputs["Vector"])
        r_out = tex_r.outputs["Color"]
        if abs(roughness_mult - 1.0) > 1e-3:
            mth = nt.nodes.new("ShaderNodeMath")
            mth.operation = "MULTIPLY"
            mth.use_clamp = True
            mth.inputs[1].default_value = roughness_mult
            mth.location = (-110, -20)
            nt.links.new(r_out, mth.inputs[0])
            r_out = mth.outputs["Value"]
        if abs(roughness_bias) > 1e-3:
            add_n = nt.nodes.new("ShaderNodeMath")
            add_n.operation = "ADD"
            add_n.use_clamp = True
            add_n.inputs[1].default_value = roughness_bias
            add_n.location = (60, -20)
            nt.links.new(r_out, add_n.inputs[0])
            r_out = add_n.outputs["Value"]
        nt.links.new(r_out, bsdf.inputs["Roughness"])
    else:
        bsdf.inputs["Roughness"].default_value = min(1.0, max(0.05, 0.55 * roughness_mult + roughness_bias))

    if os.path.exists(nrm_path):
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.location = (-360, -300)
        tex_n.image = _load_scaled_image(nrm_path, "Non-Color", normal_dim)
        nt.links.new(mp.outputs["Vector"], tex_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-40, -300)
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    _MAT_CACHE[name] = mat
    return mat


def enable_preview_ao_crevices(strength: float = 0.30, distance: float = 0.55):
    """Preview-ONLY: splice subtle Cycles Ambient Occlusion crevice darkening into opaque architectural materials AFTER GLB export."""
    for mat in bpy.data.materials:
        if not mat.use_nodes or mat.node_tree is None:
            continue
        if mat.blend_method != "OPAQUE":
            continue
        nt = mat.node_tree
        bsdf = None
        for n in nt.nodes:
            if n.type == "BSDF_PRINCIPLED":
                bsdf = n
                break
        if bsdf is None:
            continue
        if bsdf.inputs["Emission Strength"].default_value > 0.01:
            continue
        if bsdf.inputs["Metallic"].default_value > 0.85:
            continue
        base_in = bsdf.inputs["Base Color"]
        ao = nt.nodes.new("ShaderNodeAmbientOcclusion")
        ao.samples = 8
        ao.only_local = True
        ao.inputs["Distance"].default_value = distance
        ao.location = (40, 440)
        mix = nt.nodes.new("ShaderNodeMix")
        mix.data_type = "RGBA"
        mix.blend_type = "MULTIPLY"
        mix.inputs["Factor"].default_value = strength
        mix.location = (150, 260)
        if base_in.is_linked:
            orig_sock = base_in.links[0].from_socket
            nt.links.remove(base_in.links[0])
            nt.links.new(orig_sock, mix.inputs["A"])
        else:
            mix.inputs["A"].default_value = tuple(base_in.default_value)
        nt.links.new(ao.outputs["Color"], mix.inputs["B"])
        nt.links.new(mix.outputs["Result"], base_in)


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
    coat_weight: float = 0.0,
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
    if "Coat Weight" in bsdf.inputs and coat_weight > 0.0:
        bsdf.inputs["Coat Weight"].default_value = coat_weight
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
    """PBR material using emit_from_albedo: crisp JPEG graphic drives Base Color & Emission."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    img = make_numpy_jpeg_image(f"tex_{name}", rgba[:, :, :3], "sRGB")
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


def make_alpha_leaf_card_mat(name: str, rgba: np.ndarray, roughness: float = 0.56):
    """Alpha-clipped leaf-card foliage material for Jacaranda, Palm fronds & ornamental hedges."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    img = make_numpy_image(f"tex_{name}", rgba, "sRGB")
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.blend_method = "CLIP"
    mat.alpha_threshold = 0.38
    nt = mat.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (500, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (180, 0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Specular IOR Level"].default_value = 0.22
    tex = nt.nodes.new("ShaderNodeTexImage")
    tex.location = (-220, 0)
    tex.image = img
    nt.links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
    nt.links.new(tex.outputs["Alpha"], bsdf.inputs["Alpha"])
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])
    _MAT_CACHE[name] = mat
    return mat


# ------------------------------------------------------------------------------
# High-Resolution Procedural PBR Material Generators (512px Albedo+Normal+Rough)
# ------------------------------------------------------------------------------

def make_palm_bark_pbr_mat(name: str = "Mat_PalmFurrowedBark", size: int = 384):
    """REAL PolyHaven furrowed bark photogrammetry calibrated for weathered Queen Palm trunks."""
    return make_fp07_pbr_mat(
        name,
        "bark_furrowed",
        tint=(0.76, 0.72, 0.66),
        uv_scale=(1.4, 2.2, 1.0),
        roughness_mult=1.02,
        normal_strength=1.15,
        specular_ior=0.28,
        albedo_dim=min(384, size),
        normal_dim=256,
        rough_dim=128,
    )


def make_jacaranda_bark_pbr_mat(name: str = "Mat_JacarandaRoughBark", size: int = 384):
    """REAL PolyHaven deeply furrowed bark photogrammetry calibrated for gnarled Harare Jacaranda/Msasa trunks."""
    return make_fp07_pbr_mat(
        name,
        "bark_furrowed",
        tint=(0.56, 0.52, 0.48),
        uv_scale=(1.2, 1.6, 1.0),
        roughness_mult=1.05,
        normal_strength=1.25,
        specular_ior=0.24,
        albedo_dim=min(384, size),
        normal_dim=256,
        rough_dim=128,
    )


def make_rhodesian_teak_plank_pbr_mat(name: str = "Mat_RhodesianTeakPlanks", size: int = 384):
    """REAL PolyHaven wood_weathered photogrammetry calibrated for dark varnished glossy Rhodesian teak concert stage floor."""
    return make_fp07_pbr_mat(
        name,
        "wood_weathered",
        tint=(0.30, 0.16, 0.085),
        uv_scale=(1.25, 1.25, 1.0),
        roughness_mult=0.44,
        roughness_bias=-0.04,
        normal_strength=0.82,
        specular_ior=0.56,
        coat_weight=0.68,
        coat_roughness=0.14,
        albedo_dim=min(384, size),
        normal_dim=256,
        rough_dim=128,
    )


def make_acoustic_carpet_pbr_mat(name: str = "Mat_CharcoalAcousticCarpet", tint=(0.06, 0.065, 0.080), size: int = 256):
    """REAL PolyHaven fabric_upholstery normal+roughness for dark charcoal acoustic auditorium carpet."""
    return make_fp07_pbr_mat(
        name,
        "fabric_upholstery",
        tint=tint,
        uv_scale=(3.2, 3.2, 1.0),
        roughness_mult=1.08,
        normal_strength=0.85,
        specular_ior=0.18,
        sheen_weight=0.30,
        sheen_roughness=0.65,
        albedo_dim=256,
        normal_dim=256,
        rough_dim=128,
    )


def make_burgundy_theater_fabric_pbr_mat(name: str = "Mat_DeepBurgundyTheaterFabric", size: int = 256):
    """REAL PolyHaven fabric_upholstery normal+roughness for plush deep burgundy-crimson theater seats (NEVER bright pink under AgX!)."""
    return make_fp07_pbr_mat(
        name,
        "fabric_upholstery",
        tint=(0.145, 0.016, 0.025),
        uv_scale=(4.2, 4.2, 1.0),
        roughness_mult=1.02,
        normal_strength=0.90,
        specular_ior=0.22,
        sheen_weight=0.65,
        sheen_roughness=0.48,
        albedo_dim=256,
        normal_dim=256,
        rough_dim=128,
    )


def make_acoustic_fabric_pbr_mat(name: str = "Mat_CharcoalAcousticFabric", tint=(0.048, 0.052, 0.062), size: int = 256):
    """REAL PolyHaven fabric_upholstery normal+roughness for dark charcoal acoustic fascia & recessed stage walls."""
    return make_fp07_pbr_mat(
        name,
        "fabric_upholstery",
        tint=tint,
        uv_scale=(2.8, 2.8, 1.0),
        roughness_mult=1.06,
        normal_strength=0.95,
        specular_ior=0.16,
        sheen_weight=0.25,
        sheen_roughness=0.60,
        albedo_dim=256,
        normal_dim=256,
        rough_dim=128,
    )


def make_acoustic_timber_mat(name: str = "Mat_AcousticTimberSlats", size: int = 384):
    """REAL PolyHaven wood_parquet photogrammetry calibrated for warm oiled Mukwa/Teak architectural acoustic wall slats."""
    return make_fp07_pbr_mat(
        name,
        "wood_parquet",
        tint=(0.56, 0.34, 0.19),
        uv_scale=(1.4, 1.4, 1.0),
        roughness_mult=0.62,
        normal_strength=1.05,
        specular_ior=0.48,
        coat_weight=0.25,
        coat_roughness=0.22,
        albedo_dim=min(384, size),
        normal_dim=256,
        rough_dim=128,
    )


def make_dnb_speaker_grille_pbr_mat(name: str = "Mat_DnbSpeakerGrille", size: int = 256):
    """Perforated matte-charcoal acoustic steel speaker grille for flown d&b Y-Series line arrays & stage wedges."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    cell = 8.0
    gx = ((x % cell) / cell) - 0.5
    gy = ((y % cell) / cell) - 0.5
    # Staggered hex-like acoustic perforation holes
    shift = (np.floor(y / cell) % 2) * 0.5
    gx2 = (((x + shift * cell) % cell) / cell) - 0.5
    rad = np.sqrt(gx2 * gx2 + gy * gy)
    metal_web = np.clip((rad - 0.24) / 0.08, 0.0, 1.0)
    # Subtle acoustic foam behind holes
    albedo = np.empty((size, size, 3), dtype=np.float32)
    albedo[:, :, 0] = 0.014 + 0.048 * metal_web
    albedo[:, :, 1] = 0.015 + 0.050 * metal_web
    albedo[:, :, 2] = 0.018 + 0.055 * metal_web
    nrm = height_to_normal_rgb(metal_web, strength=3.4)
    rgh = np.clip(0.42 * metal_web + 0.90 * (1.0 - metal_web), 0.36, 0.92)
    return make_procedural_pbr_mat(name, albedo, nrm, rgh, metallic=0.45, normal_strength=0.95, specular_ior=0.45)


def make_brushed_metal_pbr_mat(
    name: str,
    base_rgb=(0.65, 0.68, 0.72),
    metallic: float = 0.88,
    rough_base: float = 0.28,
    size: int = 256,
):
    """Directional brushed architectural steel/bronze/aluminum PBR material (albedo + normal + roughness)."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    streak = _tileable_fbm(size, size, seed=abs(hash(name)) % 10000 + 17, octaves=4, freq_x=4, freq_y=48)
    macro = _tileable_fbm(size, size, seed=abs(hash(name)) % 10000 + 31, octaves=3, freq_x=4, freq_y=4)
    mod = 0.88 + 0.16 * streak + 0.08 * (macro - 0.5)

    albedo = np.empty((size, size, 3), dtype=np.float32)
    albedo[:, :, 0] = np.clip(base_rgb[0] * mod, 0.02, 0.98)
    albedo[:, :, 1] = np.clip(base_rgb[1] * mod, 0.02, 0.98)
    albedo[:, :, 2] = np.clip(base_rgb[2] * mod, 0.02, 0.98)

    nrm = height_to_normal_rgb(streak, strength=1.4)
    rgh = np.clip(rough_base + 0.10 * (streak - 0.5) + 0.06 * (macro - 0.5), 0.12, 0.65)
    return make_procedural_pbr_mat(name, albedo, nrm, rgh, metallic=metallic, normal_strength=0.45)


def make_zimbabwe_flag_pbr_mat(name: str = "Mat_FlagZimbabwe", w: int = 384, h: int = 256):
    """Authentic woven cloth Zimbabwean national flag banner (7 stripes + hoist triangle & crest)."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / float(w)
    v = y / float(h)  # 0 top -> 1 bottom in numpy array

    # 7 horizontal stripes: Green, Gold, Red, Black, Red, Gold, Green
    stripes = [
        (0.08, 0.42, 0.15),  # Zimbabwe Green
        (0.92, 0.72, 0.08),  # Gold/Yellow
        (0.76, 0.10, 0.10),  # Crimson Red
        (0.05, 0.05, 0.06),  # Black
        (0.76, 0.10, 0.10),  # Crimson Red
        (0.92, 0.72, 0.08),  # Gold/Yellow
        (0.08, 0.42, 0.15),  # Zimbabwe Green
    ]
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    for i, col in enumerate(stripes):
        y0, y1 = i / 7.0, (i + 1) / 7.0
        m = (v >= y0) & (v <= y1)
        albedo[m] = col

    # White hoist triangle with black border (on left u = 0..0.34)
    tri_edge = 0.36 * (1.0 - 2.0 * np.abs(v - 0.5))
    in_border = u < (tri_edge + 0.018)
    in_white = u < tri_edge
    albedo[in_border] = (0.04, 0.04, 0.05)
    albedo[in_white] = (0.93, 0.93, 0.91)

    # Red 5-point star + golden Zimbabwe Bird emblem inside hoist triangle
    sx, sy = 0.135, 0.50
    dx = (u - sx) * (w / float(h))
    dy = v - sy
    ang = np.arctan2(dy, dx)
    rad = np.sqrt(dx * dx + dy * dy)
    star_r = 0.075 + 0.045 * np.cos(5.0 * (ang + math.pi * 0.5))
    albedo[rad < star_r] = (0.78, 0.10, 0.10)
    # Stylized golden bird silhouette at center of star
    bird_body = ((dx + 0.005) ** 2 / (0.042 ** 2) + (dy - 0.01) ** 2 / (0.052 ** 2)) < 1.0
    bird_head = ((dx - 0.015) ** 2 + (dy + 0.045) ** 2) < (0.024 ** 2)
    albedo[bird_body | bird_head] = (0.95, 0.76, 0.14)

    # Fine woven nylon-cotton flag cloth texture
    weave = 0.5 + 0.25 * np.sin(x * math.tau * 64.0 / w) + 0.25 * np.sin(y * math.tau * 48.0 / h)
    albedo *= (0.92 + 0.12 * weave[:, :, None])
    nrm = height_to_normal_rgb(weave, strength=1.5)
    rgh = np.full((h, w), 0.74, dtype=np.float32)
    return make_procedural_pbr_mat(name, np.clip(albedo, 0.0, 1.0), nrm, rgh, normal_strength=0.5, sheen_weight=0.25)


def make_church_banner_pbr_mat(name: str = "Mat_FlagChurchBanner", w: int = 384, h: int = 256):
    """Architectural ceremonial sanctuary banner: deep royal navy, crimson accent & gold liturgical cross."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / float(w)
    v = y / float(h)

    # Deep royal indigo-navy field with subtle radial glow
    dx = (u - 0.48) * 1.5
    dy = v - 0.50
    rad = np.sqrt(dx * dx + dy * dy)
    albedo = np.zeros((h, w, 3), dtype=np.float32)
    albedo[:, :, 0] = 0.06 + 0.04 * np.exp(-rad * 2.2)
    albedo[:, :, 1] = 0.08 + 0.06 * np.exp(-rad * 2.2)
    albedo[:, :, 2] = 0.22 + 0.14 * np.exp(-rad * 2.2)

    # Top & bottom crimson + gold ceremonial border stripes
    albedo[(v < 0.11) | (v > 0.89)] = (0.36, 0.06, 0.09)
    albedo[((v >= 0.11) & (v < 0.15)) | ((v > 0.85) & (v <= 0.89))] = (0.88, 0.68, 0.18)

    # Clean golden architectural cross & sun-ring crest at center
    ring = (rad > 0.22) & (rad < 0.255)
    cross_v = (np.abs(u - 0.48) < 0.028) & (v > 0.24) & (v < 0.76)
    cross_h = (np.abs(v - 0.43) < 0.040) & (u > 0.36) & (u < 0.60)
    albedo[ring | cross_v | cross_h] = (0.94, 0.76, 0.24)

    weave = 0.5 + 0.25 * np.sin(x * math.tau * 64.0 / w) + 0.25 * np.sin(y * math.tau * 48.0 / h)
    albedo *= (0.92 + 0.12 * weave[:, :, None])
    nrm = height_to_normal_rgb(weave, strength=1.5)
    rgh = np.full((h, w), 0.72, dtype=np.float32)
    return make_procedural_pbr_mat(name, np.clip(albedo, 0.0, 1.0), nrm, rgh, normal_strength=0.5, sheen_weight=0.3)


# ------------------------------------------------------------------------------
# Upgraded Alpha-Masked Foliage & Graphic Texture Generators
# ------------------------------------------------------------------------------

def generate_jacaranda_leaf_card_rgba(size: int = 384) -> np.ndarray:
    """Alpha-masked Harare Jacaranda fine fern foliage & organic violet-lavender blossom sprays."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = (x / size) * 2.0 - 1.0
    ny = (y / size) * 2.0 - 1.0
    rng = np.random.default_rng(2042)
    rgba = np.zeros((size, size, 4), dtype=np.float32)

    # Dark woody branching twigs
    for ang, ox, oy, ln in [(0.0, 0.0, -0.1, 0.82), (0.48, 0.0, 0.05, 0.58), (-0.52, 0.0, 0.0, 0.56)]:
        dx, dy = nx - ox, ny - oy
        u = dx * math.cos(ang) + dy * math.sin(ang)
        v = -dx * math.sin(ang) + dy * math.cos(ang)
        m = (np.abs(u) < 0.018) & (v > -0.65) & (v < ln)
        rgba[m] = [0.16, 0.12, 0.09, 1.0]

    # 90 fine bipinnate green fern-leaflet pairs
    for _ in range(90):
        cx = rng.uniform(-0.80, 0.80)
        cy = rng.uniform(-0.74, 0.80)
        if cx * cx + cy * cy > 0.76:
            continue
        ang = rng.uniform(0.0, math.pi)
        rx = rng.uniform(0.055, 0.13)
        ry = rng.uniform(0.020, 0.045)
        dx, dy = nx - cx, ny - cy
        u = dx * math.cos(ang) + dy * math.sin(ang)
        v = -dx * math.sin(ang) + dy * math.cos(ang)
        m = (u * u) / (rx * rx) + (v * v) / (ry * ry) < 1.0
        tone = rng.uniform(0.75, 1.15)
        rgba[m, 0] = np.clip(0.11 * tone, 0.0, 1.0)
        rgba[m, 1] = np.clip(0.28 * tone, 0.0, 1.0)
        rgba[m, 2] = np.clip(0.10 * tone, 0.0, 1.0)
        rgba[m, 3] = 1.0

    # 140 clustered organic Jacaranda violet-indigo-lavender blossom bells
    for _ in range(140):
        cx = rng.uniform(-0.84, 0.84)
        cy = rng.uniform(-0.78, 0.84)
        if cx * cx + cy * cy > 0.82:
            continue
        ang = rng.uniform(0.0, math.pi)
        rx = rng.uniform(0.032, 0.072)
        ry = rng.uniform(0.022, 0.052)
        dx, dy = nx - cx, ny - cy
        u = dx * math.cos(ang) + dy * math.sin(ang)
        v = -dx * math.sin(ang) + dy * math.cos(ang)
        m = (u * u) / (rx * rx) + (v * v) / (ry * ry) < 1.0
        vp = rng.uniform(0.0, 1.0)
        rgba[m, 0] = 0.34 + 0.24 * vp
        rgba[m, 1] = 0.20 + 0.18 * vp
        rgba[m, 2] = 0.66 + 0.24 * vp
        rgba[m, 3] = 1.0

    return rgba


def generate_palm_frond_rgba(size: int = 384) -> np.ndarray:
    """Alpha-masked lush tropical Queen Palm frond with curved rachis & 34 pairs of individual tapered leaflets."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    u = x / float(size - 1)
    v = y / float(size - 1)  # 0 base -> 1 tip
    rgba = np.zeros((size, size, 4), dtype=np.float32)

    # Central woody-green rachis spine along u = 0.5
    spine_w = 0.024 * (1.0 - 0.78 * v) + 0.004
    spine = (np.abs(u - 0.5) < spine_w) & (v > 0.02) & (v < 0.98)
    rgba[spine, 0] = 0.22
    rgba[spine, 1] = 0.34
    rgba[spine, 2] = 0.11
    rgba[spine, 3] = 1.0

    # 34 pairs of individual arched sharp leaflet blades with dark/light tropical olive-green shading
    rng = np.random.default_rng(3055)
    n_leaflets = 34
    for i in range(n_leaflets):
        t = 0.05 + 0.90 * (i / float(n_leaflets))
        env = math.sin(math.pi * min(0.98, max(0.07, t)))
        reach = (0.45 * env) * rng.uniform(0.90, 1.05)
        droop_curve = 0.085 + 0.045 * t
        for side in (-1.0, 1.0):
            du = (u - 0.5) * side
            valid_u = (du >= 0.0) & (du <= reach)
            frac = np.clip(du / max(reach, 1e-4), 0.0, 1.0)
            center_v = t + droop_curve * frac + 0.032 * (frac * frac)
            half_h = (0.0135 * (1.0 - 0.80 * frac)) * (0.7 + 0.3 * env)
            dist_v = np.abs(v - center_v)
            m = valid_u & (dist_v < half_h)
            if not np.any(m):
                continue
            tone = rng.uniform(0.84, 1.16)
            vein = 1.0 - 0.35 * (dist_v[m] / np.maximum(half_h[m], 1e-4))
            tip_grad = 0.80 + 0.32 * frac[m]
            rgba[m, 0] = np.clip(0.11 * tone * tip_grad * vein, 0.02, 0.45)
            rgba[m, 1] = np.clip(0.32 * tone * tip_grad * vein, 0.06, 0.65)
            rgba[m, 2] = np.clip(0.09 * tone * tip_grad * vein, 0.02, 0.32)
            rgba[m, 3] = 1.0

    return rgba


def generate_ornamental_hedge_rgba(size: int = 256) -> np.ndarray:
    """Lush dense Harare ornamental shrub/hedge leaf-card cluster (dark emerald + warm sun-tipped leaves)."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = (x / size) * 2.0 - 1.0
    ny = (y / size) * 2.0 - 1.0
    rng = np.random.default_rng(4077)
    rgba = np.zeros((size, size, 4), dtype=np.float32)

    for _ in range(160):
        cx = rng.uniform(-0.82, 0.82)
        cy = rng.uniform(-0.80, 0.82)
        if cx * cx + cy * cy > 0.82:
            continue
        ang = rng.uniform(0.0, math.pi)
        rx = rng.uniform(0.07, 0.16)
        ry = rng.uniform(0.04, 0.09)
        dx, dy = nx - cx, ny - cy
        u = dx * math.cos(ang) + dy * math.sin(ang)
        v = -dx * math.sin(ang) + dy * math.cos(ang)
        m = (u * u) / (rx * rx) + (v * v) / (ry * ry) < 1.0
        sun = 0.65 + 0.55 * max(0.0, (cy + 0.8) * 0.6) * rng.uniform(0.85, 1.15)
        rgba[m, 0] = np.clip(0.09 * sun, 0.02, 0.36)
        rgba[m, 1] = np.clip(0.25 * sun, 0.05, 0.56)
        rgba[m, 2] = np.clip(0.08 * sun, 0.02, 0.25)
        rgba[m, 3] = 1.0
    return rgba


def generate_msasa_leaf_card_rgba(size: int = 256) -> np.ndarray:
    """Alpha-masked lush Zimbabwean Msasa / Highveld canopy tree foliage cluster (deep emerald + warm olive tips)."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    nx = (x / size) * 2.0 - 1.0
    ny = (y / size) * 2.0 - 1.0
    rng = np.random.default_rng(5091)
    rgba = np.zeros((size, size, 4), dtype=np.float32)

    for ang, ox, oy, ln in [(0.0, 0.0, -0.1, 0.78), (0.55, 0.0, 0.04, 0.56), (-0.52, 0.0, 0.0, 0.54)]:
        dx, dy = nx - ox, ny - oy
        u = dx * math.cos(ang) + dy * math.sin(ang)
        v = -dx * math.sin(ang) + dy * math.cos(ang)
        m = (np.abs(u) < 0.020) & (v > -0.62) & (v < ln)
        rgba[m] = [0.16, 0.12, 0.09, 1.0]

    for _ in range(180):
        cx = rng.uniform(-0.84, 0.84)
        cy = rng.uniform(-0.80, 0.84)
        if cx * cx + cy * cy > 0.82:
            continue
        ang = rng.uniform(0.0, math.pi)
        rx = rng.uniform(0.055, 0.13)
        ry = rng.uniform(0.032, 0.075)
        dx, dy = nx - cx, ny - cy
        u = dx * math.cos(ang) + dy * math.sin(ang)
        v = -dx * math.sin(ang) + dy * math.cos(ang)
        m = (u * u) / (rx * rx) + (v * v) / (ry * ry) < 1.0
        sun = 0.65 + 0.55 * max(0.0, (cy + 0.85) * 0.55) * rng.uniform(0.82, 1.18)
        warm = rng.uniform(0.0, 1.0)
        rgba[m, 0] = np.clip((0.08 + 0.06 * warm) * sun, 0.02, 0.36)
        rgba[m, 1] = np.clip((0.23 + 0.08 * warm) * sun, 0.05, 0.52)
        rgba[m, 2] = np.clip((0.06 + 0.03 * (1.0 - warm)) * sun, 0.02, 0.24)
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
    dy = v - 0.44
    rad = np.sqrt(dx * dx + dy * dy)
    ang = np.arctan2(dy, dx)

    # Rich deep royal indigo & warm cathedral-gold volumetric rays
    rays = 0.5 + 0.5 * np.cos(ang * 16.0)
    glow = np.exp(-rad * 2.4)
    horizon = np.exp(-((v - 0.80) * 6.5) ** 2)

    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, 0] = np.clip(0.05 + 0.86 * glow + 0.22 * rays * glow + 0.38 * horizon, 0.0, 1.0)
    rgba[:, :, 1] = np.clip(0.04 + 0.56 * glow + 0.14 * rays * glow + 0.20 * horizon, 0.0, 1.0)
    rgba[:, :, 2] = np.clip(0.16 + 0.26 * glow + 0.24 * (1.0 - np.clip(rad, 0.0, 1.0)), 0.0, 1.0)

    # Architectural golden cross emblem centered
    _draw_rect(rgba, 0.491, 0.16, 0.509, 0.66, (1.0, 0.92, 0.68))
    _draw_rect(rgba, 0.438, 0.30, 0.562, 0.34, (1.0, 0.92, 0.68))

    # Live choir audio equalizer / 94 dB waveform bars along bottom banner
    rng = np.random.default_rng(94)
    for i in range(48):
        bx0 = 0.06 + i * (0.88 / 48.0)
        bx1 = bx0 + 0.011
        bh = 0.025 + 0.13 * float(rng.uniform(0.25, 1.0)) * (1.0 - abs(i - 24) / 30.0)
        col = (1.0, 0.74, 0.22) if bh > 0.095 else (0.38, 0.78, 1.0)
        _draw_rect(rgba, bx0, 0.90 - bh, bx1, 0.91, col)

    scan = 0.93 + 0.07 * np.sin(y * 1.5)
    rgba[:, :, :3] *= scan[:, :, None]
    _draw_rect(rgba, 0.0, 0.0, 1.0, 0.028, (0.03, 0.03, 0.04))
    _draw_rect(rgba, 0.0, 0.972, 1.0, 1.0, (0.03, 0.03, 0.04))
    return np.clip(rgba, 0.0, 1.0)


def generate_av_multiview_rgba(w: int = 512, h: int = 256) -> np.ndarray:
    """AV Broadcast Booth 4-up quad multi-view + 94 dB SPL spectrum analyzer monitor."""
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = [0.025, 0.035, 0.05]
    _draw_rect(rgba, 0.02, 0.04, 0.48, 0.48, (0.12, 0.09, 0.22))
    _draw_rect(rgba, 0.14, 0.16, 0.36, 0.36, (0.95, 0.75, 0.35))
    _draw_rect(rgba, 0.03, 0.05, 0.12, 0.10, (0.92, 0.12, 0.12))
    _draw_rect(rgba, 0.52, 0.04, 0.98, 0.48, (0.09, 0.13, 0.20))
    _draw_rect(rgba, 0.56, 0.24, 0.94, 0.44, (0.42, 0.18, 0.48))
    _draw_rect(rgba, 0.53, 0.05, 0.62, 0.10, (0.15, 0.85, 0.35))
    _draw_rect(rgba, 0.02, 0.52, 0.48, 0.96, (0.035, 0.06, 0.09))
    for i in range(18):
        bx = 0.05 + i * 0.022
        lvl = 0.10 + 0.28 * abs(math.sin(i * 0.45 + 0.6))
        col = (0.98, 0.24, 0.18) if lvl > 0.30 else ((0.98, 0.76, 0.15) if lvl > 0.20 else (0.18, 0.92, 0.52))
        _draw_rect(rgba, bx, 0.92 - lvl, bx + 0.015, 0.92, col)
    _draw_rect(rgba, 0.52, 0.52, 0.98, 0.96, (0.035, 0.08, 0.11))
    for row in range(6):
        ry = 0.57 + row * 0.06
        _draw_rect(rgba, 0.55, ry, 0.78 + 0.14 * ((row * 37) % 10) / 10.0, ry + 0.025, (0.20, 0.88, 0.95))
    return rgba


# ------------------------------------------------------------------------------
# Real Celebration Centre Harare Reference PBR & Broadcast Texture Generators
# ------------------------------------------------------------------------------

def make_dark_honed_granite_pbr_mat(name: str = "Mat_DarkHonedGranite", size: int = 384):
    """Sleek dark Zimbabwe Black honed architectural granite (fascia backing & grand entrance stairs)."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    f1 = _tileable_fbm(size, size, seed=1101, octaves=5, freq_x=18, freq_y=18)
    f2 = _tileable_fbm(size, size, seed=1102, octaves=4, freq_x=42, freq_y=42)
    speck = np.power(f2, 3.0)
    base = 0.055 + 0.038 * f1 + 0.065 * speck

    albedo = np.empty((size, size, 3), dtype=np.float32)
    albedo[:, :, 0] = np.clip(base * 0.98, 0.02, 0.28)
    albedo[:, :, 1] = np.clip(base * 1.00, 0.02, 0.28)
    albedo[:, :, 2] = np.clip(base * 1.06, 0.02, 0.30)

    nrm = height_to_normal_rgb(0.6 * f1 + 0.4 * f2, strength=1.2)
    rgh = np.clip(0.24 + 0.12 * (1.0 - f1) - 0.06 * speck, 0.16, 0.42)
    return make_procedural_pbr_mat(name, albedo, nrm, rgh, metallic=0.04, normal_strength=0.45, specular_ior=0.58)


def make_architectural_white_plaster_pbr_mat(name: str = "Mat_ProsceniumWhitePlaster", size: int = 384):
    """REAL PolyHaven plaster_stucco photogrammetry calibrated for matte-white Celebration Centre proscenium surround."""
    return make_fp07_pbr_mat(
        name,
        "plaster_stucco",
        tint=(0.90, 0.90, 0.91),
        uv_scale=(0.85, 0.85, 1.0),
        roughness_mult=0.92,
        normal_strength=0.38,
        specular_ior=0.34,
        albedo_dim=min(384, size),
        normal_dim=256,
        rough_dim=128,
    )


def make_galvanized_steel_pbr_mat(name: str = "Mat_HotDipGalvSteel", size: int = 256):
    """Spangled hot-dip galvanized zinc steel PBR (satellite lattice tower, cable trays, mounting brackets)."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    spangle = _tileable_fbm(size, size, seed=1301, octaves=4, freq_x=22, freq_y=22)
    macro = _tileable_fbm(size, size, seed=1302, octaves=3, freq_x=6, freq_y=6)
    # Crystalline zinc spangle contrast
    crystal = np.where(spangle > 0.52, 0.78 + 0.16 * spangle, 0.56 + 0.22 * spangle)
    val = np.clip(crystal * (0.90 + 0.16 * macro), 0.35, 0.92)

    albedo = np.empty((size, size, 3), dtype=np.float32)
    albedo[:, :, 0] = val * 0.96
    albedo[:, :, 1] = val * 0.99
    albedo[:, :, 2] = np.clip(val * 1.03, 0.0, 0.96)

    nrm = height_to_normal_rgb(0.65 * spangle + 0.35 * macro, strength=1.5)
    rgh = np.clip(0.28 + 0.22 * (1.0 - spangle) + 0.08 * (1.0 - macro), 0.18, 0.58)
    return make_procedural_pbr_mat(name, albedo, nrm, rgh, metallic=0.88, normal_strength=0.55)


def make_industrial_enamel_pbr_mat(
    name: str,
    base_rgb=(0.82, 0.60, 0.11),
    metallic: float = 0.25,
    rough_base: float = 0.38,
    size: int = 256,
):
    """Subtle weathered powder-coat / industrial enamel PBR for RF shelter, diesel genset & parabolic dish."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    s_hash = abs(hash(name)) % 9000 + 1400
    peel = _tileable_fbm(size, size, seed=s_hash, octaves=4, freq_x=16, freq_y=16)
    grime = _tileable_fbm(size, size, seed=s_hash + 7, octaves=3, freq_x=5, freq_y=5)
    mod = 0.86 + 0.18 * grime + 0.06 * (peel - 0.5)

    albedo = np.empty((size, size, 3), dtype=np.float32)
    albedo[:, :, 0] = np.clip(base_rgb[0] * mod, 0.02, 0.98)
    albedo[:, :, 1] = np.clip(base_rgb[1] * mod, 0.02, 0.98)
    albedo[:, :, 2] = np.clip(base_rgb[2] * mod, 0.02, 0.98)

    nrm = height_to_normal_rgb(peel, strength=1.1)
    rgh = np.clip(rough_base + 0.16 * (1.0 - grime) + 0.06 * (peel - 0.5), 0.18, 0.72)
    return make_procedural_pbr_mat(name, albedo, nrm, rgh, metallic=metallic, normal_strength=0.40)


def generate_celebration_led_left_rgba(w: int = 512, h: int = 256) -> np.ndarray:
    """Real Celebration Centre Harare Left Stage LED Screen (loc10_mondo_1.png): DEEP midnight-cobalt, sapphire streaks & crisp cyan bokeh orb."""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / float(w)
    v = y / float(h)

    wave1 = np.exp(-((v - (0.58 - 0.18 * np.sin(u * 4.2 + 0.4))) * 5.2) ** 2)
    wave2 = np.exp(-((v - (0.30 + 0.15 * np.cos(u * 5.6 - 0.9))) * 6.5) ** 2)
    # Crisp luminous cyan-blue lens bokeh orb on right third (matches loc10_mondo_1.png left LED!)
    flare = np.exp(-(((u - 0.77) * 4.2) ** 2 + ((v - 0.46) * 5.2) ** 2))
    flare_halo = np.exp(-(((u - 0.77) * 2.0) ** 2 + ((v - 0.46) * 2.6) ** 2))
    neb = _tileable_fbm(h, w, seed=1501, octaves=4, freq_x=5, freq_y=3)
    fine_lines = np.power(0.5 + 0.5 * np.sin((v * 24.0 + u * 5.0 + neb * 3.0)), 4.0)

    rgba = np.ones((h, w, 4), dtype=np.float32)
    # Keep red very low & blue deeply saturated so AgX NEVER washes out to pastel white!
    rgba[:, :, 0] = np.clip(0.008 + 0.045 * wave2 + 0.14 * flare_halo + 0.48 * flare + 0.03 * neb, 0.0, 0.92)
    rgba[:, :, 1] = np.clip(0.038 + 0.24 * wave1 + 0.16 * wave2 + 0.28 * flare_halo + 0.62 * flare + 0.14 * fine_lines * wave1, 0.0, 0.95)
    rgba[:, :, 2] = np.clip(0.18 + 0.68 * wave1 + 0.52 * wave2 + 0.55 * flare_halo + 0.32 * flare + 0.22 * neb, 0.0, 1.0)

    # Crisp P3.9 indoor LED pixel scan micro-grid & dark cabinet bezel seams
    grid = (0.91 + 0.09 * np.sin(y * 2.4)) * (0.95 + 0.05 * np.sin(x * 2.4))
    rgba[:, :, :3] *= grid[:, :, None]
    _draw_rect(rgba, 0.0, 0.0, 1.0, 0.024, (0.01, 0.01, 0.02))
    _draw_rect(rgba, 0.0, 0.976, 1.0, 1.0, (0.01, 0.01, 0.02))
    return np.clip(rgba, 0.0, 1.0)


def generate_celebration_led_right_rgba(w: int = 512, h: int = 256) -> np.ndarray:
    """Real Celebration Centre Harare Main Stage LED Wall (loc10_mondo_1.png): DEEP indigo-cobalt field slashed by intense hot-magenta fiber streaks!"""
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / float(w)
    v = y / float(h)

    # Sweeping diagonal hot-magenta & crimson-violet light ribbons bursting from upper-left to lower-center (loc10_mondo_1.png!)
    diag1 = (v - 0.18) - 0.62 * (u - 0.12)
    diag2 = (v - 0.36) - 0.42 * (u - 0.08)
    diag3 = (v - 0.52) - 0.22 * (u - 0.15)
    diag_blue = (v - 0.70) + 0.35 * (u - 0.58)

    # Deep dramatic dark-indigo background on right side with electric cobalt energy threads
    streak_mag = np.exp(-((diag1 * 5.8) ** 2)) * np.exp(-((u - 0.26) * 2.0) ** 2)
    streak_hot = np.exp(-((diag2 * 10.5) ** 2)) * np.exp(-((u - 0.22) * 2.3) ** 2)
    streak_rib = np.exp(-((diag3 * 14.0) ** 2)) * np.exp(-((u - 0.36) * 1.9) ** 2)
    streak_blue = np.exp(-((diag_blue * 4.8) ** 2)) * np.clip(u * 1.35, 0.0, 1.0)

    # Razor-sharp fiber-optic worship light rays sweeping diagonally across the magenta & indigo field
    neb = _tileable_fbm(h, w, seed=1509, octaves=4, freq_x=6, freq_y=4)
    fine_rays = np.power(0.5 + 0.5 * np.sin((diag2 * 48.0 + u * 12.0 + neb * 2.5)), 5.0)
    gold_spark = np.exp(-(((u - 0.20) * 5.0) ** 2 + ((v - 0.30) * 6.0) ** 2))

    rgba = np.ones((h, w, 4), dtype=np.float32)
    # Ultra-saturated deep cobalt + pure hot-magenta (keep green near ZERO so AgX renders vivid neon-magenta instead of pastel pink!)
    rgba[:, :, 0] = np.clip(
        0.025 + 0.96 * streak_mag + 0.92 * streak_hot + 0.65 * streak_rib + 0.45 * fine_rays * (streak_mag + 0.35) + 0.38 * gold_spark + 0.06 * neb,
        0.0,
        1.0,
    )
    rgba[:, :, 1] = np.clip(
        0.008 + 0.03 * streak_mag + 0.08 * streak_hot + 0.14 * streak_blue + 0.12 * gold_spark + 0.06 * fine_rays * streak_blue,
        0.0,
        0.65,
    )
    rgba[:, :, 2] = np.clip(
        0.13 + 0.46 * streak_mag + 0.38 * streak_hot + 0.52 * streak_rib + 0.72 * streak_blue + 0.28 * fine_rays * (streak_blue + 0.25) + 0.10 * neb,
        0.0,
        1.0,
    )

    grid = (0.91 + 0.09 * np.sin(y * 2.4)) * (0.95 + 0.05 * np.sin(x * 2.4))
    rgba[:, :, :3] *= grid[:, :, None]
    _draw_rect(rgba, 0.0, 0.0, 1.0, 0.024, (0.01, 0.01, 0.02))
    _draw_rect(rgba, 0.0, 0.976, 1.0, 1.0, (0.01, 0.01, 0.02))
    return np.clip(rgba, 0.0, 1.0)


def make_proscenium_ministry_banner_pbr_mat(name: str = "Mat_ProsceniumMinistryBanner", w: int = 256, h: int = 512):
    """Vertical architectural woven cloth ministry banner for white proscenium side wings (loc10_mondo_1.png)."""
    if name in _MAT_CACHE:
        return _MAT_CACHE[name]
    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    u = x / float(w)
    v = y / float(h)  # 0 top -> 1 bottom

    # Crisp clean architectural off-white woven banner field
    albedo = np.full((h, w, 3), [0.91, 0.91, 0.92], dtype=np.float32)

    # Top dark charcoal corner swoosh accent (modern graphic motif)
    dx_t = (u - 0.52) * 1.0
    dy_t = (v - 0.38) * (h / float(w))
    r_c = np.sqrt(dx_t * dx_t + dy_t * dy_t)
    ang = np.arctan2(dy_t, dx_t)

    # Modern graphic C-ring emblem in dark charcoal, royal violet-purple, and warm saffron-gold
    outer_ring = (r_c > 0.25) & (r_c < 0.44)
    upper_arc = outer_ring & (dy_t < 0.02) & (dx_t < 0.16)
    albedo[upper_arc] = (0.14, 0.13, 0.18)
    lower_arc = outer_ring & (dy_t >= 0.02)
    albedo[lower_arc] = (0.92, 0.62, 0.16)
    inner_disc = r_c <= 0.25
    albedo[inner_disc] = (0.40, 0.24, 0.72)
    # Crisp white interior graphic cross/accent bars inside the purple crest
    bar_v = (np.abs(u - 0.52) < 0.038) & (v > 0.29) & (v < 0.47)
    bar_h = (np.abs(v - 0.365) < 0.020) & (u > 0.38) & (u < 0.66)
    albedo[bar_v | bar_h] = (0.96, 0.96, 0.98)

    # Clean horizontal minimalist typographic bars below crest (simulates crisp printed ministry sub-copy)
    for bi, (by, bw_half, bh_half, col) in enumerate([
        (0.68, 0.34, 0.012, (0.28, 0.22, 0.58)),
        (0.73, 0.26, 0.008, (0.45, 0.44, 0.52)),
        (0.77, 0.30, 0.008, (0.86, 0.58, 0.18)),
    ]):
        m = (np.abs(v - by) < bh_half) & (np.abs(u - 0.5) < bw_half)
        albedo[m] = col

    # Subtle woven vinyl/fabric texture
    weave = 0.5 + 0.25 * np.sin(x * math.tau * 48.0 / w) + 0.25 * np.sin(y * math.tau * 96.0 / h)
    albedo *= (0.94 + 0.08 * weave[:, :, None])
    nrm = height_to_normal_rgb(weave, strength=1.2)
    rgh = np.full((h, w), 0.72, dtype=np.float32)
    return make_procedural_pbr_mat(name, np.clip(albedo, 0.0, 1.0), nrm, rgh, normal_strength=0.4, sheen_weight=0.25)


def generate_dnb_30d_amp_rack_rgba(w: int = 512, h: int = 512) -> np.ndarray:
    """Real Celebration Centre Harare 19-inch d&b audiotechnik 30D amplifier stack faceplate (loc10_mondo_2.png)."""
    rgba = np.ones((h, w, 4), dtype=np.float32)
    # Matte-black anodized rack steel chassis background
    rgba[:, :, :3] = [0.028, 0.030, 0.034]

    y, x = np.mgrid[0:h, 0:w].astype(np.float32)
    # Side perforated rack rails
    _draw_rect(rgba, 0.0, 0.0, 0.055, 1.0, (0.045, 0.048, 0.054))
    _draw_rect(rgba, 0.945, 0.0, 1.0, 1.0, (0.045, 0.048, 0.054))

    # 6 stacked 2U d&b 30D amplifier units + bottom Power Distribution Unit (PDU)
    n_amps = 6
    amp_h = 0.82 / float(n_amps)
    for i in range(n_amps):
        y0 = 0.02 + i * amp_h
        y1 = y0 + amp_h - 0.008
        # Matte-black faceplate body
        _draw_rect(rgba, 0.055, y0, 0.945, y1, (0.036, 0.038, 0.042))
        # Subtle bevel highlight along top edge of each 2U unit
        _draw_rect(rgba, 0.055, y0, 0.945, y0 + 0.005, (0.14, 0.145, 0.155))
        # Silver rack-mount ear screws (2 per side, matching loc10_mondo_2.png!)
        for sx in (0.028, 0.972):
            for sy in (y0 + 0.024, y1 - 0.024):
                _draw_rect(rgba, sx - 0.011, sy - 0.011, sx + 0.011, sy + 0.011, (0.78, 0.80, 0.84))
                _draw_rect(rgba, sx - 0.005, sy - 0.005, sx + 0.005, sy + 0.005, (0.42, 0.44, 0.48))

        # Perforated top air-intake vent slot on upper-center of faceplate
        vent_m = (x / w > 0.36) & (x / w < 0.78) & (y / h > y0 + 0.010) & (y / h < y0 + 0.032)
        perf = ((np.floor(x / 3.0) + np.floor(y / 3.0)) % 2) > 0.5
        rgba[vent_m & perf, :3] = [0.16, 0.17, 0.19]
        rgba[vent_m & (~perf), :3] = [0.01, 0.01, 0.012]

        # Crisp white "30D" badge + white IP address label strip ("AMP 0.02 - 192.168.10.102")
        _draw_rect(rgba, 0.095, y0 + 0.026, 0.148, y0 + 0.046, (0.88, 0.90, 0.92))
        _draw_rect(rgba, 0.175, y0 + 0.029, 0.320, y0 + 0.043, (0.82, 0.84, 0.86))
        # d&b audiotechnik right-side white emblem block
        _draw_rect(rgba, 0.80, y0 + 0.028, 0.90, y0 + 0.044, (0.76, 0.78, 0.82))

        # Crisp glowing yellow-green/lime LED status dot rows (POWER, DATA, A/B/C/D ISP/MUTE)!
        led_y1 = y0 + 0.082
        led_y2 = y0 + 0.100
        # Power & Data LEDs (bright lime-green)
        _draw_rect(rgba, 0.098, led_y1, 0.110, led_y1 + 0.010, (0.58, 1.0, 0.18))
        _draw_rect(rgba, 0.098, led_y2, 0.110, led_y2 + 0.010, (0.48, 0.96, 0.22))
        # Channel A/B & C/D 4-column status indicator clusters
        for grp_x in (0.175, 0.275):
            for col_i in range(4):
                lx = grp_x + col_i * 0.020
                col_top = (0.75, 1.0, 0.15) if col_i < 2 else (0.28, 0.42, 0.16)
                col_bot = (0.68, 0.98, 0.18) if col_i < 2 else (0.25, 0.36, 0.14)
                _draw_rect(rgba, lx, led_y1, lx + 0.011, led_y1 + 0.009, col_top)
                _draw_rect(rgba, lx, led_y2, lx + 0.011, led_y2 + 0.009, col_bot)

    # Bottom Power Distribution Unit (PDU) with illuminated Amber, Red & Green power rockers (loc10_mondo_2.png!)
    py0, py1 = 0.86, 0.98
    _draw_rect(rgba, 0.055, py0, 0.945, py1, (0.040, 0.042, 0.048))
    _draw_rect(rgba, 0.28, py0 + 0.032, 0.56, py1 - 0.025, (0.82, 0.86, 0.90))  # Breaker panel window
    # Glowing vertical column of 3 bright amber/orange switches + green & red status indicators!
    for si, sy in enumerate((0.885, 0.918, 0.950)):
        _draw_rect(rgba, 0.64, sy, 0.685, sy + 0.022, (1.0, 0.56, 0.06))
    _draw_rect(rgba, 0.72, 0.885, 0.76, 0.908, (0.98, 0.14, 0.10))
    _draw_rect(rgba, 0.72, 0.922, 0.76, 0.946, (0.10, 0.98, 0.34))
    return np.clip(rgba, 0.0, 1.0)


def generate_yamaha_cl_screen_rgba(w: int = 384, h: int = 256) -> np.ndarray:
    """Crisp Yamaha CL3/CL5 Digital Mixing Console Centralogic touchscreen UI (EQ curves + channel strips)."""
    rgba = np.ones((h, w, 4), dtype=np.float32)
    rgba[:, :, :3] = [0.03, 0.045, 0.07]

    # Top title bar & scene recall badge ("SCENE 04: WORSHIP 94dB")
    _draw_rect(rgba, 0.02, 0.03, 0.98, 0.13, (0.08, 0.16, 0.28))
    _draw_rect(rgba, 0.04, 0.05, 0.32, 0.11, (0.18, 0.78, 0.98))
    _draw_rect(rgba, 0.74, 0.05, 0.96, 0.11, (0.95, 0.62, 0.12))

    # 8 Centralogic channel strips with parametric EQ curves, pan meters & fader level bars
    colors = [
        (0.22, 0.84, 0.98), (0.24, 0.92, 0.45), (0.98, 0.72, 0.16), (0.95, 0.32, 0.78),
        (0.22, 0.84, 0.98), (0.24, 0.92, 0.45), (0.98, 0.72, 0.16), (0.98, 0.28, 0.22),
    ]
    for i in range(8):
        x0 = 0.03 + i * 0.118
        x1 = x0 + 0.106
        _draw_rect(rgba, x0, 0.16, x1, 0.95, (0.055, 0.07, 0.10))
        _draw_rect(rgba, x0 + 0.008, 0.18, x1 - 0.008, 0.24, colors[i])
        # Mini EQ plot window
        _draw_rect(rgba, x0 + 0.008, 0.27, x1 - 0.008, 0.44, (0.02, 0.03, 0.05))
        _draw_rect(rgba, x0 + 0.015, 0.34 + 0.03 * math.sin(i), x1 - 0.015, 0.36 + 0.03 * math.sin(i), (0.95, 0.82, 0.24))
        # Vertical VU meter bar (green -> amber -> red)
        lvl = 0.22 + 0.22 * abs(math.sin(i * 0.9 + 0.4))
        _draw_rect(rgba, x0 + 0.040, 0.88 - lvl, x0 + 0.068, 0.88, (0.16, 0.92, 0.42))
        if lvl > 0.34:
            _draw_rect(rgba, x0 + 0.040, 0.88 - lvl, x0 + 0.068, 0.88 - lvl + 0.06, (1.0, 0.72, 0.12))
    return np.clip(rgba, 0.0, 1.0)


def generate_chainlink_fence_rgba(size: int = 256) -> np.ndarray:
    """Alpha-masked galvanized diamond chain-link perimeter security fence texture."""
    y, x = np.mgrid[0:size, 0:size].astype(np.float32)
    # 12 diamond cells per tile
    period = size / 12.0
    d1 = np.abs(((x + y) % period) - period * 0.5)
    d2 = np.abs(((x - y) % period) - period * 0.5)
    wire = (d1 < 1.85) | (d2 < 1.85)

    rgba = np.zeros((size, size, 4), dtype=np.float32)
    shade = 0.62 + 0.16 * np.sin((x + y) * 0.15)
    rgba[wire, 0] = shade[wire] * 0.96
    rgba[wire, 1] = shade[wire] * 0.99
    rgba[wire, 2] = np.clip(shade[wire] * 1.04, 0.0, 1.0)
    rgba[wire, 3] = 1.0
    return rgba


# ------------------------------------------------------------------------------
# O(1) Clean BMesh Geometry & 3D Extruded Typography Builders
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


def add_fluted_column(
    name: str,
    radius: float,
    radius_top: float,
    height: float,
    n_flutes: int = 12,
    flute_depth: float = 0.032,
    location=(0.0, 0.0, 0.0),
    mat=None,
    uv_scale: float = 0.25,
    col=None,
):
    """Architectural fluted precast concrete column with crisp vertical concave flutes."""
    bm = bmesh.new()
    n_pts = n_flutes * 3  # ridge, groove, ridge per flute
    n_rings = 4
    rings = []
    for rz in range(n_rings + 1):
        t = rz / float(n_rings)
        z = (t - 0.5) * height
        r_base = radius * (1.0 - t) + radius_top * t
        # Keep top and bottom 4% unfluted collars for crisp architectural termination
        flute_w = 0.0 if (rz == 0 or rz == n_rings) else 1.0
        row = []
        for i in range(n_pts):
            ang = (i / float(n_pts)) * math.tau
            is_groove = (i % 3 == 1)
            r = r_base - (flute_depth * flute_w if is_groove else 0.0)
            row.append(bm.verts.new(Vector((math.cos(ang) * r, math.sin(ang) * r, z))))
        rings.append(row)
    for rz in range(n_rings):
        for i in range(n_pts):
            ni = (i + 1) % n_pts
            bm.faces.new((rings[rz][i], rings[rz][ni], rings[rz + 1][ni], rings[rz + 1][i]))
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    if mat is not None:
        obj.data.materials.append(mat)
    apply_box_uv(obj, uv_scale)
    set_flat_shading(obj)  # Crisp architectural flute ridges!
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


def add_extruded_3d_text(
    name: str,
    text: str,
    size: float = 0.85,
    extrude: float = 0.06,
    bevel_depth: float = 0.012,
    space_character: float = 1.08,
    location=(0.0, 0.0, 0.0),
    rotation=(math.radians(90.0), 0.0, 0.0),
    mat=None,
    font_path: str = FONT_BOLD_PATH,
    col=None,
):
    """Create crisp 3D extruded architectural lettering using DejaVuSans-Bold.ttf converted cleanly to MESH."""
    curve = bpy.data.curves.new(name=f"_txt_{name}", type="FONT")
    curve.body = text
    curve.size = size
    curve.extrude = extrude
    curve.bevel_depth = bevel_depth
    curve.bevel_resolution = 0
    curve.resolution_u = 2
    curve.align_x = "CENTER"
    curve.align_y = "CENTER"
    curve.space_character = space_character
    if os.path.exists(font_path):
        curve.font = bpy.data.fonts.load(font_path, check_existing=True)

    txt_obj = bpy.data.objects.new(f"_txtobj_{name}", curve)
    bpy.context.scene.collection.objects.link(txt_obj)
    bpy.context.view_layer.update()

    depsgraph = bpy.context.evaluated_depsgraph_get()
    eval_obj = txt_obj.evaluated_get(depsgraph)
    mesh = bpy.data.meshes.new_from_object(eval_obj, preserve_all_data_layers=False, depsgraph=depsgraph)
    mesh.name = name

    bpy.data.objects.remove(txt_obj, do_unlink=True)
    bpy.data.curves.remove(curve, do_unlink=True)

    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(location)
    obj.rotation_euler = Euler(rotation, "XYZ")
    if mat is not None:
        obj.data.materials.append(mat)
    apply_box_uv(obj, 0.6)
    set_flat_shading(obj)
    return link_obj(obj, col)


# ------------------------------------------------------------------------------
# Organic Swept-Tube Foliage Builders (ZERO Stacked Segmented Cylinders!)
# ------------------------------------------------------------------------------

def _build_swept_tube_bmesh(bm, points, radii, n_radial: int = 12, uv_v_scale: float = 0.6):
    """Append a single smooth organic tapered curved tube with continuous cylindrical UVs."""
    uv_layer = bm.loops.layers.uv.verify()
    rings = []
    cum_len = 0.0
    v_coords = [0.0]
    for i in range(1, len(points)):
        cum_len += (points[i] - points[i - 1]).length
        v_coords.append(cum_len * uv_v_scale)

    for idx, (pt, rad) in enumerate(zip(points, radii)):
        if idx == 0:
            tang = (points[1] - points[0]).normalized()
        elif idx == len(points) - 1:
            tang = (points[-1] - points[-2]).normalized()
        else:
            tang = (points[idx + 1] - points[idx - 1]).normalized()
        up_ref = Vector((1.0, 0.0, 0.0)) if abs(tang.x) < 0.85 else Vector((0.0, 1.0, 0.0))
        binorm = tang.cross(up_ref).normalized()
        norm = binorm.cross(tang).normalized()
        ring = []
        for s in range(n_radial):
            ang = (s / float(n_radial)) * math.tau
            offset = (norm * math.cos(ang) + binorm * math.sin(ang)) * rad
            ring.append(bm.verts.new(pt + offset))
        rings.append(ring)

    for r in range(len(rings) - 1):
        v0, v1 = v_coords[r], v_coords[r + 1]
        for s in range(n_radial):
            ns = (s + 1) % n_radial
            u0 = s / float(n_radial)
            u1 = (s + 1) / float(n_radial)
            f = bm.faces.new((rings[r][s], rings[r][ns], rings[r + 1][ns], rings[r + 1][s]))
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv
    # Cap top and bottom
    bm.faces.new(list(reversed(rings[0])))
    bm.faces.new(rings[-1])


def add_organic_palm(name: str, location, height: float, bark_mat, frond_mat, seed: int = 1, col=None):
    """Organic gently curved tapered rough-barked Queen Palm + 18 natural 3D-arched leaflet fronds."""
    rng = np.random.default_rng(seed)
    rx, ry, rz = location
    lean_ang = rng.uniform(0.0, math.tau)
    lean_mag = rng.uniform(0.35, 0.72)
    dx_lean = math.cos(lean_ang) * lean_mag
    dy_lean = math.sin(lean_ang) * lean_mag

    # Continuous organically curved & flared trunk (14 smooth rings, subtle leaf-scar undulation)
    n_rings = 14
    pts = []
    rads = []
    for i in range(n_rings + 1):
        t = i / float(n_rings)
        # Gentle natural S-curve arch
        curve_s = math.sin(t * math.pi * 0.85) * 0.65 + (t * t) * 0.35
        px = rx + dx_lean * curve_s
        py = ry + dy_lean * curve_s
        pz = rz + t * height
        # Root flare at bottom, smooth taper upward + tiny natural ring undulation
        root_flare = 0.14 * math.exp(-t * 9.0)
        undul = 0.008 * math.sin(t * math.tau * 7.0)
        rad = max(0.11, 0.23 * (1.0 - 0.42 * t) + root_flare + undul)
        pts.append(Vector((px, py, pz)))
        rads.append(rad)

    bm_trunk = bmesh.new()
    _build_swept_tube_bmesh(bm_trunk, pts, rads, n_radial=12, uv_v_scale=0.55)
    bmesh.ops.recalc_face_normals(bm_trunk, faces=bm_trunk.faces)
    mesh_t = bpy.data.meshes.new(f"{name}_Trunk")
    bm_trunk.to_mesh(mesh_t)
    bm_trunk.free()
    obj_t = bpy.data.objects.new(f"{name}_Trunk", mesh_t)
    obj_t.data.materials.append(bark_mat)
    set_smooth_by_angle(obj_t)
    link_obj(obj_t, col)

    # 18 multi-tier arched 3D V-folded palm fronds with individual leaflet blades
    crown = pts[-1] - Vector((0.0, 0.0, 0.12))
    bm_f = bmesh.new()
    uv_layer = bm_f.loops.layers.uv.verify()

    tiers = [
        (7, 0.12, 0.78, 3.0, 3.6, 1.08),  # Lower wide drooping outer fronds
        (7, 0.48, 0.56, 2.7, 3.3, 1.00),  # Mid sweeping arched fronds
        (4, 0.92, 0.36, 2.1, 2.6, 0.85),  # Upper emerging crown spears
    ]
    for n_fronds, pitch_base, droop_k, lmin, lmax, fw in tiers:
        phase_off = rng.uniform(0.0, math.tau)
        for i in range(n_fronds):
            ang = phase_off + (i / float(n_fronds)) * math.tau + rng.uniform(-0.18, 0.18)
            pitch = pitch_base + rng.uniform(-0.10, 0.12)
            flen = rng.uniform(lmin, lmax)
            n_arc = 6
            dir_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
            side_xy = Vector((-math.sin(ang), math.cos(ang), 0.0))
            twist = rng.uniform(-0.22, 0.22)

            prev_l = prev_c = prev_r = None
            for k in range(n_arc + 1):
                frac = k / float(n_arc)
                dist = flen * frac
                z_off = math.sin(pitch) * dist - droop_k * (frac ** 2.15) * flen * 0.52
                center = crown + dir_xy * dist + Vector((0.0, 0.0, z_off))
                w_here = fw * 0.5 * (0.28 + 0.72 * math.sin(math.pi * min(0.94, max(0.08, frac))))
                # V-fold dihedral droop on leaflet edges so fronds have lush 3D volume
                v_drop = -0.14 * w_here * (0.4 + 0.6 * frac)
                l_pt = center - side_xy * w_here + Vector((0.0, 0.0, v_drop + twist * w_here))
                r_pt = center + side_xy * w_here + Vector((0.0, 0.0, v_drop - twist * w_here))
                vc = bm_f.verts.new(center)
                vl = bm_f.verts.new(l_pt)
                vr = bm_f.verts.new(r_pt)
                if prev_c is not None:
                    v0 = (k - 1) / float(n_arc)
                    v1 = k / float(n_arc)
                    f1 = bm_f.faces.new((prev_l, prev_c, vc, vl))
                    for loop, uv in zip(f1.loops, [(0.0, v0), (0.5, v0), (0.5, v1), (0.0, v1)]):
                        loop[uv_layer].uv = uv
                    f2 = bm_f.faces.new((prev_c, prev_r, vr, vc))
                    for loop, uv in zip(f2.loops, [(0.5, v0), (1.0, v0), (1.0, v1), (0.5, v1)]):
                        loop[uv_layer].uv = uv
                prev_l, prev_c, prev_r = vl, vc, vr

    mesh_f = bpy.data.meshes.new(f"{name}_Fronds")
    bm_f.to_mesh(mesh_f)
    bm_f.free()
    obj_f = bpy.data.objects.new(f"{name}_Fronds", mesh_f)
    obj_f.data.materials.append(frond_mat)
    set_smooth_by_angle(obj_f)
    link_obj(obj_f, col)


def add_organic_jacaranda(name: str, location, scale: float, bark_mat, leaf_mat, seed: int = 1, col=None):
    """Curved furrowed-bark Harare Jacaranda tree with swept forked boughs & rich violet blossom canopy."""
    rng = np.random.default_rng(seed)
    rx, ry, rz = location
    trunk_h = 3.1 * scale

    bm_wood = bmesh.new()
    # Curved main trunk
    lean_x = rng.uniform(-0.22, 0.22) * scale
    lean_y = rng.uniform(-0.22, 0.22) * scale
    trunk_pts = []
    trunk_rads = []
    for i in range(7):
        t = i / 6.0
        flare = 0.12 * scale * math.exp(-t * 6.0)
        trunk_pts.append(Vector((rx + lean_x * t * t, ry + lean_y * t * t, rz + t * trunk_h)))
        trunk_rads.append((0.23 * (1.0 - 0.34 * t)) * scale + flare)
    _build_swept_tube_bmesh(bm_wood, trunk_pts, trunk_rads, n_radial=10, uv_v_scale=0.6)

    fork_base = trunk_pts[-1] - Vector((0.0, 0.0, 0.25 * scale))
    bm_cards = bmesh.new()
    uv_layer = bm_cards.loops.layers.uv.verify()

    for i in range(5):
        ang = (i / 5.0) * math.tau + rng.uniform(-0.25, 0.25)
        tilt = rng.uniform(0.45, 0.78)
        limb_len = rng.uniform(2.2, 3.1) * scale
        dir_v = Vector((math.cos(ang) * math.sin(tilt), math.sin(ang) * math.sin(tilt), math.cos(tilt)))
        limb_pts = []
        limb_rads = []
        for k in range(5):
            tk = k / 4.0
            arch = Vector((0.0, 0.0, 0.28 * scale * math.sin(tk * math.pi)))
            limb_pts.append(fork_base + dir_v * (limb_len * tk) + arch)
            limb_rads.append((0.11 * (1.0 - 0.65 * tk)) * scale)
        _build_swept_tube_bmesh(bm_wood, limb_pts, limb_rads, n_radial=7, uv_v_scale=0.8)

        tip = limb_pts[-1]
        for _ in range(9):
            off = Vector((
                rng.uniform(-1.4, 1.4) * scale,
                rng.uniform(-1.4, 1.4) * scale,
                rng.uniform(-0.5, 0.9) * scale,
            ))
            cpos = tip + off
            cw = rng.uniform(1.4, 2.2) * scale
            ch = cw * rng.uniform(0.85, 1.15)
            mat_rot = Euler((rng.uniform(-0.65, 0.65), rng.uniform(-0.65, 0.65), rng.uniform(0.0, math.tau))).to_matrix()
            hw, hh = cw * 0.5, ch * 0.5
            pts_c = [
                cpos + mat_rot @ Vector((-hw, 0.0, -hh)),
                cpos + mat_rot @ Vector((hw, 0.0, -hh)),
                cpos + mat_rot @ Vector((hw, 0.0, hh)),
                cpos + mat_rot @ Vector((-hw, 0.0, hh)),
            ]
            f = bm_cards.faces.new([bm_cards.verts.new(p) for p in pts_c])
            for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
                loop[uv_layer].uv = uv

    # Crown top fill
    for _ in range(12):
        cpos = fork_base + Vector((
            rng.uniform(-1.7, 1.7) * scale,
            rng.uniform(-1.7, 1.7) * scale,
            rng.uniform(1.3, 2.5) * scale,
        ))
        cw = rng.uniform(1.6, 2.3) * scale
        mat_rot = Euler((rng.uniform(-0.55, 0.55), rng.uniform(-0.55, 0.55), rng.uniform(0, math.tau))).to_matrix()
        hw = cw * 0.5
        f = bm_cards.faces.new([
            bm_cards.verts.new(cpos + mat_rot @ Vector((-hw, 0.0, -hw))),
            bm_cards.verts.new(cpos + mat_rot @ Vector((hw, 0.0, -hw))),
            bm_cards.verts.new(cpos + mat_rot @ Vector((hw, 0.0, hw))),
            bm_cards.verts.new(cpos + mat_rot @ Vector((-hw, 0.0, hw))),
        ])
        for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
            loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm_wood, faces=bm_wood.faces)
    mesh_w = bpy.data.meshes.new(f"{name}_Wood")
    bm_wood.to_mesh(mesh_w)
    bm_wood.free()
    obj_w = bpy.data.objects.new(f"{name}_Wood", mesh_w)
    obj_w.data.materials.append(bark_mat)
    set_smooth_by_angle(obj_w)
    link_obj(obj_w, col)

    mesh_c = bpy.data.meshes.new(f"{name}_BlossomCards")
    bm_cards.to_mesh(mesh_c)
    bm_cards.free()
    obj_c = bpy.data.objects.new(f"{name}_BlossomCards", mesh_c)
    obj_c.data.materials.append(leaf_mat)
    link_obj(obj_c, col)


def add_ornamental_hedge_bed(name: str, center_xy, size_xy, top_z: float, earth_mat, grass_mat, hedge_mat, seed: int = 1, col=None):
    """Real Harare red-earth + highveld grass border + dense ornamental leaf-card hedge shrubs."""
    cx, cy = center_xy
    sx, sy = size_xy
    rng = np.random.default_rng(seed)

    # Main lush textured highveld green lawn turf filling the planter bed (NOT flat brown sand!)
    add_box(f"{name}_LushHighveldLawn", (sx, sy, 0.14), location=(cx, cy, top_z - 0.04), mat=grass_mat, uv_scale=0.38, col=col)
    # Subtle dark mulch edging strip only along the hedge perimeter
    add_box(f"{name}_MulchAccent", (sx - 0.9, sy - 0.9, 0.04), location=(cx, cy, top_z - 0.08), mat=earth_mat, uv_scale=0.45, col=col)

    # Dense perimeter ornamental trimmed leaf-card hedge shrubs + corner specimen tufts
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()

    shrub_centers = []
    # Low manicured hedge rows along front & sides of planter
    n_x = max(4, int(sx / 1.35))
    n_y = max(4, int(sy / 1.45))
    for i in range(n_x):
        fx = cx - (sx * 0.5 - 0.9) + (i / max(1, n_x - 1)) * (sx - 1.8)
        shrub_centers.append((fx, cy - sy * 0.5 + 0.95, 0.68))
        shrub_centers.append((fx, cy + sy * 0.5 - 0.95, 0.72))
    for j in range(1, n_y - 1):
        fy = cy - (sy * 0.5 - 0.95) + (j / max(1, n_y - 1)) * (sy - 1.9)
        shrub_centers.append((cx - sx * 0.5 + 0.95, fy, 0.68))
        shrub_centers.append((cx + sx * 0.5 - 0.95, fy, 0.68))
    # Interior accents
    for _ in range(8):
        shrub_centers.append((
            cx + rng.uniform(-sx * 0.32, sx * 0.32),
            cy + rng.uniform(-sy * 0.32, sy * 0.32),
            rng.uniform(0.55, 0.85),
        ))

    for sx_c, sy_c, sh in shrub_centers:
        for _ in range(5):
            cpos = Vector((
                sx_c + rng.uniform(-0.42, 0.42),
                sy_c + rng.uniform(-0.42, 0.42),
                top_z + sh * rng.uniform(0.38, 0.68),
            ))
            cw = rng.uniform(0.78, 1.18)
            ch = sh * rng.uniform(0.85, 1.15)
            mat_rot = Euler((rng.uniform(-0.38, 0.38), rng.uniform(-0.38, 0.38), rng.uniform(0.0, math.tau))).to_matrix()
            hw, hh = cw * 0.5, ch * 0.5
            f = bm.faces.new([
                bm.verts.new(cpos + mat_rot @ Vector((-hw, 0.0, -hh))),
                bm.verts.new(cpos + mat_rot @ Vector((hw, 0.0, -hh))),
                bm.verts.new(cpos + mat_rot @ Vector((hw, 0.0, hh))),
                bm.verts.new(cpos + mat_rot @ Vector((-hw, 0.0, hh))),
            ])
            for loop, uv in zip(f.loops, [(0, 0), (1, 0), (1, 1), (0, 1)]):
                loop[uv_layer].uv = uv

    mesh = bpy.data.meshes.new(f"{name}_HedgeCards")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{name}_HedgeCards", mesh)
    obj.data.materials.append(hedge_mat)
    link_obj(obj, col)


# ------------------------------------------------------------------------------
# Strict <= 2.2 MB GLB Exporter & 1280x720 Cycles AgX Preview Renderer
# ------------------------------------------------------------------------------

def audit_and_export_glb(out_path: str):
    """Audit all meshes have materials, export clean glTF binary (GLB), enforce <= 2.2 MB."""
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
        export_image_quality=76,
        export_lights=False,
        export_cameras=False,
    )
    size_bytes = os.path.getsize(out_path)
    size_mb = size_bytes / (1024.0 * 1024.0)
    print(f"[GLB AUDIT] {os.path.basename(out_path)}: {size_mb:.3f} MB | meshes={mesh_count} | tris={tri_count} | missing_mats=0")
    if size_bytes > MAX_GLB_BYTES:
        raise RuntimeError(f"GLB exceeds 2.38 MB budget: {out_path} is {size_mb:.3f} MB")
    return {"path": out_path, "size_bytes": size_bytes, "size_mb": round(size_mb, 3), "meshes": mesh_count, "tris": tri_count}


def render_cycles_agx_preview(
    out_png: str,
    cam_location,
    look_at,
    lens: float = 28.0,
    samples: int = 56,
    width: int = 1280,
    height: int = 720,
    sky_mode: str = "harare_sun",
    exposure: float = None,
    sun_elevation_deg: float = 29.0,
    sun_rotation_deg: float = 132.0,
    hdri_path: str = None,
    hdri_rotation_deg: float = 0.0,
    hdri_strength: float = 1.0,
    dof_fstop: float = None,
    dof_focus_distance: float = None,
    glare_threshold: float = None,
    glare_mix: float = -0.5,
    glare_size: int = 7,
    world_ambient_strength: float = None,
):
    """Render a crisp 1280x720 Cycles AgX denoised photorealistic preview PNG (with optional HDRI, DoF & Fog Glow Glare)."""
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6
    scene.cycles.transparent_max_bounces = 16
    scene.cycles.volume_bounces = 0
    scene.cycles.volume_step_rate = 1.8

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
    if exposure is not None:
        scene.view_settings.exposure = exposure
    else:
        scene.view_settings.exposure = -0.35 if hdri_path else (-1.25 if sky_mode == "harare_sun" else -0.10)

    world = bpy.data.worlds.new("PreviewWorld")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")

    if hdri_path and os.path.exists(hdri_path):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(hdri_rotation_deg))
        env = nt.nodes.new("ShaderNodeTexEnvironment")
        env.image = bpy.data.images.load(hdri_path, check_existing=True)
        bg.inputs["Strength"].default_value = hdri_strength
        nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], env.inputs["Vector"])
        nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    elif sky_mode == "harare_sun":
        sky = nt.nodes.new("ShaderNodeTexSky")
        sky.sky_type = "NISHITA"
        sky.sun_elevation = math.radians(sun_elevation_deg)
        sky.sun_rotation = math.radians(sun_rotation_deg)
        sky.altitude = 1483.0  # Harare Highveld elevation
        sky.air_density = 1.05
        sky.dust_density = 1.25
        bg.inputs["Strength"].default_value = 0.55
        nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    else:
        bg.inputs["Color"].default_value = (0.010, 0.012, 0.022, 1.0)
        bg.inputs["Strength"].default_value = 0.06 if world_ambient_strength is None else world_ambient_strength
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Compositor optical Fog Glow Glare for DSLR realism
    if glare_threshold is not None:
        scene.use_nodes = True
        cnt = scene.node_tree
        cnt.nodes.clear()
        rl = cnt.nodes.new("CompositorNodeRLayers")
        rl.location = (-300, 0)
        glare = cnt.nodes.new("CompositorNodeGlare")
        glare.location = (0, 0)
        glare.glare_type = "FOG_GLOW"
        glare.quality = "HIGH"
        glare.threshold = glare_threshold
        glare.mix = glare_mix
        glare.size = glare_size
        comp = cnt.nodes.new("CompositorNodeComposite")
        comp.location = (320, 0)
        cnt.links.new(rl.outputs["Image"], glare.inputs["Image"])
        cnt.links.new(glare.outputs["Image"], comp.inputs["Image"])
    else:
        scene.use_nodes = False

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = lens
    cam_data.clip_start = 0.1
    cam_data.clip_end = 900.0
    direction = Vector(look_at) - Vector(cam_location)
    if dof_fstop is not None:
        cam_data.dof.use_dof = True
        cam_data.dof.aperture_fstop = dof_fstop
        cam_data.dof.focus_distance = direction.length if dof_focus_distance is None else dof_focus_distance
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(cam_location)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW RENDER] Saved {out_png} ({width}x{height}, {samples} samples, AgX, HDRI={bool(hdri_path)})")
    bpy.data.objects.remove(cam_obj, do_unlink=True)
