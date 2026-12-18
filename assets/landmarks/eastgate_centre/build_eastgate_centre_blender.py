#!/usr/bin/env python3
"""
BLDG-01 — High-Detail Reference-Locked Blender (bpy) Generator for Eastgate Centre, Harare
==========================================================================================
Built directly from real Harare architectural reference photography (Mick Pearce / Arup, 1996):
  - Street-Level & Corner Exterior (`Eastgate_05` / `Eastgate_01` / `Eastgate_Centre_Harare`):
      * Deep cantilevered horizontal precast reconstructed-stone overhangs on all 7 upper
        storeys studded with rhythmic protruding crenellated "teeth" & underside arches
        shielding warm rust-terracotta brick walls & tall recessed dark-mullioned windows.
      * Rusticated alternating stone quoin corner spines, recessed corner balconies, and
        perforated slotted concrete end stair cores on East & West elevations.
      * Four full-height projecting double-column X-braced precast concrete pier towers
        with quoin-notched jambs and crenellated crowns.
      * Vertical stacks of circular steel trellis rings wrapped in delicate individual
        leaf-card climbing vines (with subtle Harare flowering accents).
      * Projecting ground-floor sage-green steel podium canopy wrapping the perimeter,
        crowned with Eastgate's signature flared conical woven-steel basket sculptures
        at entrance corners, miniature stone chimney-cap turrets, X-lattice podium
        parapets, and multi-pane white-mullioned retail shopfronts with 3D interior
        counters & product shelves.
      * Continuous burnt red-terracotta sloped mansard roof parapet, 32 smooth 24-seg
        banded terracotta-brick exhaust chimneys with wide mushroom-flared concrete
        crowns, and alternating triangular sawtooth glazed ventilation prisms.
  - Walkable Central Glass Atrium (`Zimbabwe_Harare_Eastgate_Shopping_Mall.jpg`):
      * Glossy diagonal cream & terracotta-rose terrazzo concourse floor with charcoal
        granite diamond inlays (open 16 m E/W portals + open 10 m N/S cross-arcades).
      * Bolted sage-green steel I-beam trusses (flange + web + V-braces), translucent
        ribbed glass skylight canopy, suspended skybridges with dense 0.16 m vertical
        picket railings & vertical suspension hanger rods, open steel staircases with
        terracotta treads + metallic nosings + dark granite plinths, and the central
        mint-sage elevator tower with paneled seams & glazed lift shafts.
      * Delicate multi-branch indoor ficus trees built from hundreds of individual
        angled leaf cards on slender branching twigs (ZERO sphere/cone/box trees).
      * Polished dark-granite water fountain basins with beveled coping, terracotta
        planters, fluted concrete planters, hanging circular shop signs, and warm
        illuminated brick-pier retail alcoves.

Run with:
  blender --background --python-exit-code 1 --python assets/landmarks/eastgate_centre/build_eastgate_centre_blender.py
"""

import math
import os
import sys
import tempfile
import bpy
import bmesh
from mathutils import Matrix, Vector
import numpy as np


SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
REPO_ROOT = os.path.abspath(os.path.join(SCRIPT_DIR, "..", "..", ".."))
PBR_DIR = os.path.join(REPO_ROOT, "assets", "textures", "pbr")
PBR_CC0_DIR = os.path.join(REPO_ROOT, "assets", "textures", "pbr_cc0")
OUT_GLB = os.path.join(SCRIPT_DIR, "eastgate_centre_lookalike.glb")
_TMP_TEX_DIR = tempfile.mkdtemp(prefix="eastgate_hq_tex_")


# ---------------------------------------------------------------------------
# Crisp Pure-NumPy Bitmap Sign Renderer (Zero External Deps — Razor-Sharp Signage)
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
    "I": ["01110", "00100", "00100", "00100", "00100", "00100", "01110"],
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
    "&": ["01100", "10010", "10100", "01000", "10101", "10010", "01101"],
    "-": ["00000", "00000", "00000", "11111", "00000", "00000", "00000"],
    "+": ["00000", "00100", "00100", "11111", "00100", "00100", "00000"],
    " ": ["00000", "00000", "00000", "00000", "00000", "00000", "00000"],
}


def _render_sign_banner_img(name: str, text: str, bg_rgb, fg_rgb, accent_rgb, w: int = 512, h: int = 128):
    arr = np.ones((h, w, 4), dtype=np.float32)
    arr[..., 0], arr[..., 1], arr[..., 2] = bg_rgb
    # Crisp top/bottom accent border stripes
    arr[:9, :, :3] = accent_rgb
    arr[-9:, :, :3] = accent_rgb
    arr[12:15, 14:-14, :3] = fg_rgb
    arr[-15:-12, 14:-14, :3] = fg_rgb
    s = text.upper()
    scale = max(3, min(7, (w - 48) // max(1, len(s) * 6)))
    text_w = len(s) * 6 * scale - scale
    text_h = 7 * scale
    x0 = max(12, (w - text_w) // 2)
    y0 = max(14, (h - text_h) // 2)
    for ci, ch in enumerate(s):
        glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
        for ry, row in enumerate(glyph):
            for rx, bit in enumerate(row):
                if bit == "1":
                    py0 = y0 + ry * scale
                    px0 = x0 + (ci * 6 + rx) * scale
                    arr[py0:py0 + scale, px0:px0 + scale, :3] = fg_rgb
    return _make_blender_image(name, arr, "sRGB", "JPEG")


def _render_round_blade_img(name: str, top_text: str, sub_text: str, fg_rgb):
    """Real Eastgate sage-rimmed backlit circular hanging shop sign (Ref crop_atrium_shops.png!)."""
    sz = 256
    yy, xx = np.mgrid[0:sz, 0:sz]
    dist = np.sqrt((xx - 128.0) ** 2 + (yy - 128.0) ** 2)
    arr = np.ones((sz, sz, 4), dtype=np.float32)
    # Pale mint-white illuminated center with sage-green outer rim ring
    arr[..., 0] = np.where(dist > 112, 0.22, 0.86)
    arr[..., 1] = np.where(dist > 112, 0.39, 0.92)
    arr[..., 2] = np.where(dist > 112, 0.31, 0.88)
    inner_ring = (dist > 100) & (dist <= 106)
    arr[inner_ring, 0], arr[inner_ring, 1], arr[inner_ring, 2] = (0.24, 0.42, 0.34)
    for line_i, txt in enumerate((top_text.upper(), sub_text.upper())):
        sc = max(2, min(4, 180 // max(1, len(txt) * 6)))
        tw = len(txt) * 6 * sc - sc
        x0 = max(24, (sz - tw) // 2)
        y0 = 86 if line_i == 0 else 138
        for ci, ch in enumerate(txt):
            glyph = _FONT_5X7.get(ch, _FONT_5X7[" "])
            for ry, row in enumerate(glyph):
                for rx, bit in enumerate(row):
                    if bit == "1":
                        py0 = y0 + ry * sc
                        px0 = x0 + (ci * 6 + rx) * sc
                        arr[py0:py0 + sc, px0:px0 + sc, :3] = fg_rgb
    return _make_blender_image(name, arr, "sRGB", "JPEG")


def _render_tv_demo_img(name: str):
    """Vibrant 512x256 showroom TV screen graphic (Harare sunset skyline + audio spectrum bars)."""
    w, h = 512, 256
    yy, xx = np.mgrid[0:h, 0:w]
    u = xx / float(w)
    v = yy / float(h)
    arr = np.ones((h, w, 4), dtype=np.float32)
    # Rich sunset sky gradient (deep indigo top -> warm crimson/amber horizon)
    arr[..., 0] = np.clip(0.10 + 0.85 * (v ** 1.3), 0.0, 1.0)
    arr[..., 1] = np.clip(0.12 + 0.45 * np.sin(v * math.pi), 0.0, 1.0)
    arr[..., 2] = np.clip(0.42 * (1.0 - v * 0.75) + 0.14 * np.sin(u * math.pi), 0.0, 1.0)
    # Glowing golden sun disc on left-center
    sun_d = np.sqrt(((u - 0.32) * 2.0) ** 2 + (v - 0.46) ** 2)
    sun_mask = sun_d < 0.22
    arr[sun_mask, 0] = 1.0
    arr[sun_mask, 1] = 0.86
    arr[sun_mask, 2] = 0.36
    # Dark cityscape silhouette band along lower third
    skyline_h = 0.70 + 0.08 * np.sin(u * 26.0) + 0.05 * np.cos(u * 61.0)
    city = v > skyline_h
    arr[city, 0], arr[city, 1], arr[city, 2] = 0.05, 0.06, 0.10
    # Crisp colorful Hi-Fi audio equalizer bars on right side
    for bi in range(12):
        bx0 = int(w * (0.54 + bi * 0.034))
        bx1 = bx0 + 11
        bh = int(h * (0.18 + 0.42 * (0.5 + 0.5 * math.sin(bi * 0.85))))
        by0 = int(h * 0.76) - bh
        by1 = int(h * 0.76)
        col = (0.18, 0.86, 0.96) if bi < 5 else ((0.30, 0.95, 0.48) if bi < 9 else (0.98, 0.38, 0.22))
        arr[by0:by1, bx0:bx1, :3] = col
    # Subtle 4K HD UI corner badge
    arr[18:42, 22:92, :3] = (0.06, 0.08, 0.14)
    arr[21:39, 26:88, :3] = (0.92, 0.22, 0.18)
    return _make_blender_image(name, arr, "sRGB", "JPEG")


# ---------------------------------------------------------------------------
# High-Resolution PBR Material Library (1024x1024 Repo PBR + Procedural)
# ---------------------------------------------------------------------------

def _make_blender_image(name: str, rgba_f32: np.ndarray, colorspace: str = "sRGB", fmt: str = "JPEG"):
    h, w, _ = rgba_f32.shape
    img = bpy.data.images.new(name=name, width=w, height=h, alpha=(fmt == "PNG"))
    flipped = np.flipud(np.clip(rgba_f32, 0.0, 1.0)).astype(np.float32)
    img.pixels.foreach_set(flipped.ravel())
    img.update()
    ext = "png" if fmt == "PNG" else "jpg"
    tmp_path = os.path.join(_TMP_TEX_DIR, f"{name}.{ext}")
    img.filepath_raw = tmp_path
    img.file_format = fmt
    img.save()
    try:
        img.colorspace_settings.name = colorspace
    except Exception:
        pass
    img.pack()
    return img


def _height_to_normal_rgba(height: np.ndarray, strength: float = 2.6) -> np.ndarray:
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    nx, ny, nz = -gx, -gy, np.ones_like(height, dtype=np.float32)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    h, w = height.shape
    out = np.ones((h, w, 4), dtype=np.float32)
    out[..., 0] = nx / ln * 0.5 + 0.5
    out[..., 1] = ny / ln * 0.5 + 0.5
    out[..., 2] = nz / ln * 0.5 + 0.5
    return out


def _load_pbr_tex(rel_candidates, colorspace: str = "sRGB", max_dim: int = 1024):
    for rel in rel_candidates:
        full = os.path.join(REPO_ROOT, rel)
        if os.path.exists(full):
            img = bpy.data.images.load(full, check_existing=False)
            _ = img.pixels[0]
            if img.size[0] > max_dim or img.size[1] > max_dim:
                img.scale(min(img.size[0], max_dim), min(img.size[1], max_dim))
                img.update()
            safe = rel.replace("/", "_").replace(".", "_")
            tmp_path = os.path.join(_TMP_TEX_DIR, f"{safe}_{max_dim}.jpg")
            img.filepath_raw = tmp_path
            img.file_format = "JPEG"
            img.save()
            try:
                img.colorspace_settings.name = colorspace
            except Exception:
                pass
            img.pack()
            return img
    return None


def _make_pbr_mat(
    name: str,
    base_color=(0.5, 0.5, 0.5, 1.0),
    metallic: float = 0.0,
    roughness: float = 0.75,
    albedo_img=None,
    rough_img=None,
    normal_img=None,
    normal_strength: float = 0.95,
    tint_color=None,
    emission_color=None,
    emission_strength: float = 0.0,
    emit_from_albedo: bool = False,
    alpha: float = 1.0,
    ior: float = 1.45,
    uv_scale: float = 1.0,
    double_sided: bool = False,
):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.use_backface_culling = not double_sided
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.inputs["Base Color"].default_value = base_color
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    if "IOR" in bsdf.inputs:
        bsdf.inputs["IOR"].default_value = ior
    if alpha < 0.999:
        bsdf.inputs["Alpha"].default_value = alpha
        if hasattr(mat, "blend_method"):
            mat.blend_method = "BLEND"
    if emission_color is not None and emission_strength > 0.0 and not emit_from_albedo:
        if "Emission Color" in bsdf.inputs:
            bsdf.inputs["Emission Color"].default_value = emission_color
            bsdf.inputs["Emission Strength"].default_value = emission_strength
        elif "Emission" in bsdf.inputs:
            bsdf.inputs["Emission"].default_value = emission_color

    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    mapping = None
    if any(x is not None for x in (albedo_img, rough_img, normal_img)):
        tc = nodes.new("ShaderNodeTexCoord")
        mapping = nodes.new("ShaderNodeMapping")
        mapping.inputs["Scale"].default_value = (uv_scale, uv_scale, uv_scale)
        links.new(tc.outputs["UV"], mapping.inputs["Vector"])

    if albedo_img is not None:
        tex = nodes.new("ShaderNodeTexImage")
        tex.image = albedo_img
        links.new(mapping.outputs["Vector"], tex.inputs["Vector"])
        if tint_color is not None:
            mix = nodes.new("ShaderNodeMix")
            mix.data_type = "RGBA"
            mix.blend_type = "MULTIPLY"
            mix.inputs["Factor"].default_value = 1.0
            mix.inputs["B"].default_value = tint_color
            links.new(tex.outputs["Color"], mix.inputs["A"])
            links.new(mix.outputs["Result"], bsdf.inputs["Base Color"])
            albedo_out = mix.outputs["Result"]
        else:
            links.new(tex.outputs["Color"], bsdf.inputs["Base Color"])
            albedo_out = tex.outputs["Color"]
        if emit_from_albedo and emission_strength > 0.0 and "Emission Color" in bsdf.inputs:
            links.new(albedo_out, bsdf.inputs["Emission Color"])
            bsdf.inputs["Emission Strength"].default_value = emission_strength

    if rough_img is not None:
        rtex = nodes.new("ShaderNodeTexImage")
        rtex.image = rough_img
        links.new(mapping.outputs["Vector"], rtex.inputs["Vector"])
        links.new(rtex.outputs["Color"], bsdf.inputs["Roughness"])

    if normal_img is not None:
        ntex = nodes.new("ShaderNodeTexImage")
        ntex.image = normal_img
        nmap = nodes.new("ShaderNodeNormalMap")
        nmap.inputs["Strength"].default_value = normal_strength
        links.new(mapping.outputs["Vector"], ntex.inputs["Vector"])
        links.new(ntex.outputs["Color"], nmap.inputs["Color"])
        links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def build_materials():
    """High-res ACES-calibrated PBR materials using repo Harare PBR sets + custom 1024px maps."""
    mats = {}
    rng = np.random.default_rng(199605)

    # Load repo high-res Harare architectural PBR texture sets (512-1024px)
    sand_alb = _load_pbr_tex(["assets/textures/pbr/facades/sandstone/albedo.jpg", "assets/textures/pbr_cc0/sidewalk_diff.jpg"], "sRGB", 768)
    sand_nor = _load_pbr_tex(["assets/textures/pbr/facades/sandstone/normal.jpg", "assets/textures/pbr_cc0/sidewalk_nor_gl.jpg"], "Non-Color", 512)
    sand_rgh = _load_pbr_tex(["assets/textures/pbr/facades/sandstone/roughness.jpg", "assets/textures/pbr_cc0/sidewalk_rough.jpg"], "Non-Color", 512)

    conc_alb = _load_pbr_tex(["assets/textures/pbr/facades/modern_concrete/albedo.jpg", "assets/textures/pbr_cc0/sidewalk_diff.jpg"], "sRGB", 768)
    conc_nor = _load_pbr_tex(["assets/textures/pbr/facades/modern_concrete/normal.jpg", "assets/textures/pbr_cc0/sidewalk_nor_gl.jpg"], "Non-Color", 512)
    conc_rgh = _load_pbr_tex(["assets/textures/pbr/facades/modern_concrete/roughness.jpg", "assets/textures/pbr_cc0/sidewalk_rough.jpg"], "Non-Color", 512)

    brick_alb = _load_pbr_tex(["assets/textures/pbr/facades/brick_terracotta/albedo.jpg", "assets/textures/pbr_cc0/brick_diff.jpg"], "sRGB", 768)
    brick_nor = _load_pbr_tex(["assets/textures/pbr/facades/brick_terracotta/normal.jpg", "assets/textures/pbr_cc0/brick_nor_gl.jpg"], "Non-Color", 512)
    brick_rgh = _load_pbr_tex(["assets/textures/pbr/facades/brick_terracotta/roughness.jpg", "assets/textures/pbr_cc0/brick_rough.jpg"], "Non-Color", 512)

    kerb_alb = _load_pbr_tex(["assets/textures/pbr/kerb_stone/albedo.jpg", "assets/textures/pbr_cc0/sidewalk_diff.jpg"], "sRGB", 512)
    kerb_nor = _load_pbr_tex(["assets/textures/pbr/kerb_stone/normal.jpg", "assets/textures/pbr_cc0/sidewalk_nor_gl.jpg"], "Non-Color", 512)

    # 1. Warm ochre-buff bush-hammered reconstructed stone (overhang teeth, X-towers, corner quoins - Ref ha_5.jpg)
    mats["precast_stone"] = _make_pbr_mat(
        "mat_eg_reconstructed_stone",
        base_color=(0.58, 0.52, 0.42, 1.0),
        metallic=0.02,
        roughness=0.86,
        albedo_img=sand_alb,
        rough_img=sand_rgh,
        normal_img=sand_nor,
        normal_strength=1.15,
        tint_color=(0.88, 0.80, 0.68, 1.0),
        uv_scale=0.38,
    )

    # 2. Deeper weathered grey-taupe precast concrete (corbels, stair cores, chimney crowns, recesses)
    mats["precast_dark"] = _make_pbr_mat(
        "mat_eg_weathered_concrete",
        base_color=(0.40, 0.37, 0.33, 1.0),
        metallic=0.03,
        roughness=0.88,
        albedo_img=conc_alb,
        rough_img=conc_rgh,
        normal_img=conc_nor,
        normal_strength=1.15,
        tint_color=(0.74, 0.70, 0.64, 1.0),
        uv_scale=0.36,
    )

    # 3. Warm Harare terracotta masonry brick (recessed walls behind overhangs, ground piers, chimney stacks)
    mats["terracotta_brick"] = _make_pbr_mat(
        "mat_eg_terracotta_brick",
        base_color=(0.56, 0.29, 0.18, 1.0),
        metallic=0.02,
        roughness=0.85,
        albedo_img=brick_alb,
        rough_img=brick_rgh,
        normal_img=brick_nor,
        normal_strength=1.20,
        tint_color=(0.94, 0.76, 0.62, 1.0),
        uv_scale=0.46,
    )

    # 4. High-res 1024px burnt red-terracotta ribbed pantile roof (Ref ha_0.jpg)
    sz = 512
    yy, xx = np.mgrid[0:sz, 0:sz]
    rib = 0.5 + 0.5 * np.sin(xx * (2.0 * math.pi / 20.0))
    course = ((yy % 40) < 4).astype(np.float32)
    weather = 0.04 * np.sin(xx * 0.03) * np.cos(yy * 0.025)
    grain = rng.normal(0.0, 0.022, (sz, sz)).astype(np.float32)
    roof_rgba = np.ones((sz, sz, 4), dtype=np.float32)
    roof_rgba[..., 0] = np.clip(0.36 + 0.08 * rib - 0.12 * course + weather + grain, 0.08, 0.62)
    roof_rgba[..., 1] = np.clip(0.13 + 0.03 * rib - 0.06 * course + weather * 0.6 + grain * 0.6, 0.03, 0.28)
    roof_rgba[..., 2] = np.clip(0.09 + 0.02 * rib - 0.04 * course + weather * 0.4 + grain * 0.4, 0.02, 0.20)
    roof_h = 0.50 + 0.40 * rib - 0.45 * course + grain
    mats["terracotta_roof"] = _make_pbr_mat(
        "mat_eg_terracotta_roof",
        metallic=0.03,
        roughness=0.76,
        albedo_img=_make_blender_image("eg_roof_alb", roof_rgba, "sRGB", "JPEG"),
        normal_img=_make_blender_image("eg_roof_nrm", _height_to_normal_rgba(roof_h, 3.0), "Non-Color", "JPEG"),
        normal_strength=1.05,
        uv_scale=0.45,
    )

    # 5. High-res 1024px glossy diagonal cream & dusty-terracotta terrazzo atrium floor (Ref Photo 2!)
    tz = 1024
    ty, tx = np.mgrid[0:tz, 0:tz]
    u = (tx + ty) / float(tz)
    v = (tx - ty + tz) / float(tz)
    band = ((np.floor(u * 4.0) + np.floor(v * 4.0)).astype(np.int32) % 2) == 0
    tile_grout = ((tx % 64) < 3) | ((ty % 64) < 3)
    du = np.abs(((u * 4.0) % 1.0) - 0.5)
    dv = np.abs(((v * 4.0) % 1.0) - 0.5)
    inlay = (du < 0.085) & (dv < 0.085)
    # Fine marble/terrazzo mineral aggregate chips
    chip_fine = rng.normal(0.0, 0.024, (tz, tz)).astype(np.float32)
    chip_med = rng.normal(0.0, 0.020, (tz // 4, tz // 4)).repeat(4, axis=0).repeat(4, axis=1).astype(np.float32)
    speck = chip_fine * 0.6 + chip_med * 0.4
    ter_rgba = np.ones((tz, tz, 4), dtype=np.float32)
    r = np.where(inlay, 0.13, np.where(band, 0.72, 0.58)) + speck
    g = np.where(inlay, 0.13, np.where(band, 0.68, 0.44)) + speck
    b = np.where(inlay, 0.14, np.where(band, 0.62, 0.39)) + speck
    r = np.where(tile_grout, r * 0.66, r)
    g = np.where(tile_grout, g * 0.66, g)
    b = np.where(tile_grout, b * 0.66, b)
    ter_rgba[..., 0] = r
    ter_rgba[..., 1] = g
    ter_rgba[..., 2] = b
    ter_h = np.where(tile_grout, 0.20, 0.80 + speck * 1.2).astype(np.float32)
    ter_rgh = np.ones((tz, tz, 4), dtype=np.float32)
    rv = np.where(tile_grout, 0.82, np.clip(0.24 + speck * 1.6, 0.14, 0.36))
    ter_rgh[..., 0] = rv
    ter_rgh[..., 1] = rv
    ter_rgh[..., 2] = rv
    mats["atrium_terrazzo"] = _make_pbr_mat(
        "mat_eg_atrium_terrazzo",
        metallic=0.05,
        roughness=0.26,
        albedo_img=_make_blender_image("eg_terrazzo_alb", ter_rgba, "sRGB", "JPEG"),
        rough_img=_make_blender_image("eg_terrazzo_rgh", ter_rgh, "Non-Color", "JPEG"),
        normal_img=_make_blender_image("eg_terrazzo_nrm", _height_to_normal_rgba(ter_h, 2.0), "Non-Color", "JPEG"),
        normal_strength=0.60,
        uv_scale=0.14,
    )

    # 6. Signature Painted Sage-Green / Verdigris Structural Steel (Ref Photo 2 & ha_5 podium canopy)
    mats["sage_steel"] = _make_pbr_mat(
        "mat_eg_sage_steel",
        base_color=(0.20, 0.35, 0.27, 1.0),
        metallic=0.72,
        roughness=0.36,
    )
    mats["dark_sage_canopy"] = _make_pbr_mat(
        "mat_eg_dark_sage_canopy",
        base_color=(0.15, 0.24, 0.20, 1.0),
        metallic=0.62,
        roughness=0.42,
    )

    # 7. Mint-Sage Painted Elevator / Lift Tower Cladding (Ref Photo 2 center)
    mats["mint_lift_steel"] = _make_pbr_mat(
        "mat_eg_mint_lift_steel",
        base_color=(0.44, 0.65, 0.59, 1.0),
        metallic=0.48,
        roughness=0.34,
    )

    # 8. Brushed Galvanized / Stainless Steel (woven entrance basket cones, stair nosings, door push bars)
    mats["brushed_steel"] = _make_pbr_mat(
        "mat_eg_brushed_steel",
        base_color=(0.68, 0.70, 0.72, 1.0),
        metallic=0.92,
        roughness=0.26,
    )

    # 9. Crisp White / Cream Painted Window Mullions (Ref ha_5.jpg ground retail shopfronts!)
    mats["white_mullion"] = _make_pbr_mat(
        "mat_eg_white_mullion",
        base_color=(0.86, 0.85, 0.82, 1.0),
        metallic=0.18,
        roughness=0.36,
    )

    # 10. Dark Tinted Office Glazing with Curtain Mullions & Interior Venetian Blinds
    gz = 512
    gy, gx = np.mgrid[0:gz, 0:gz]
    mull = ((gx % 64) < 5) | ((gy % 128) < 6)
    spandrel = (gy % 128) > 104
    blinds = 0.025 * np.sin(gy * 0.7)
    sky_grad = 0.12 * (1.0 - (gy % 128) / 128.0)
    lit_office = (((gx // 64) * 5 + (gy // 128) * 11) % 6 == 0).astype(np.float32) * 0.09
    gl_rgba = np.ones((gz, gz, 4), dtype=np.float32)
    gl_rgba[..., 0] = np.where(mull, 0.07, np.where(spandrel, 0.05, 0.06 + sky_grad * 0.45 + lit_office * 0.85 + blinds))
    gl_rgba[..., 1] = np.where(mull, 0.08, np.where(spandrel, 0.07, 0.09 + sky_grad * 0.65 + lit_office * 0.70 + blinds))
    gl_rgba[..., 2] = np.where(mull, 0.08, np.where(spandrel, 0.08, 0.11 + sky_grad * 0.85 + lit_office * 0.35 + blinds))
    mats["office_glass"] = _make_pbr_mat(
        "mat_eg_office_glass",
        metallic=0.40,
        roughness=0.09,
        albedo_img=_make_blender_image("eg_office_glass_alb", gl_rgba, "sRGB", "JPEG"),
        uv_scale=0.32,
    )

    # 11. Translucent Atrium Skylight & Ribbed Skybridge Glass
    mats["skylight_glass"] = _make_pbr_mat(
        "mat_eg_skylight_glass",
        base_color=(0.74, 0.86, 0.86, 1.0),
        metallic=0.16,
        roughness=0.12,
        alpha=0.42,
    )

    # 12. Crystal-Clear Ground Retail Display Glass (low IOR + ultra-low haze so interiors stay vivid at grazing angles!)
    mats["shopfront_glass"] = _make_pbr_mat(
        "mat_eg_shopfront_glass",
        base_color=(0.94, 0.98, 1.0, 1.0),
        metallic=0.01,
        roughness=0.04,
        alpha=0.07,
        ior=1.10,
    )

    # 13. Real Ground Retail Interior Materials (textured plaster, ceramic tile grid, walnut counters, goods, HD screens)
    mats["shop_interior_wall"] = _make_pbr_mat(
        "mat_eg_shop_interior_wall",
        base_color=(0.58, 0.54, 0.48, 1.0),
        metallic=0.0,
        roughness=0.80,
        albedo_img=conc_alb,
        normal_img=conc_nor,
        normal_strength=0.35,
        tint_color=(0.76, 0.72, 0.65, 1.0),
        uv_scale=0.55,
    )
    # 512px warm ceramic 60x60cm retail tile grid with grout seams
    stz = 512
    sty, stx = np.mgrid[0:stz, 0:stz]
    sgrout = ((stx % 128) < 4) | ((sty % 128) < 4)
    st_var = (((stx // 128) * 7 + (sty // 128) * 13) % 5).astype(np.float32) * 0.015
    st_noise = rng.normal(0.0, 0.012, (stz, stz)).astype(np.float32)
    st_rgba = np.ones((stz, stz, 4), dtype=np.float32)
    st_rgba[..., 0] = np.where(sgrout, 0.28, 0.56 + st_var + st_noise)
    st_rgba[..., 1] = np.where(sgrout, 0.26, 0.52 + st_var + st_noise)
    st_rgba[..., 2] = np.where(sgrout, 0.24, 0.46 + st_var + st_noise)
    st_h = np.where(sgrout, 0.15, 0.85 + st_noise).astype(np.float32)
    mats["shop_floor_tile"] = _make_pbr_mat(
        "mat_eg_shop_floor_tile",
        metallic=0.05,
        roughness=0.26,
        albedo_img=_make_blender_image("eg_shop_tile_alb", st_rgba, "sRGB", "JPEG"),
        normal_img=_make_blender_image("eg_shop_tile_nrm", _height_to_normal_rgba(st_h, 1.8), "Non-Color", "JPEG"),
        normal_strength=0.45,
        uv_scale=0.42,
    )
    mats["shop_wood_counter"] = _make_pbr_mat(
        "mat_eg_shop_wood_counter",
        base_color=(0.28, 0.17, 0.10, 1.0),
        metallic=0.04,
        roughness=0.40,
    )
    mats["shop_goods_red"] = _make_pbr_mat(
        "mat_eg_shop_goods_red",
        base_color=(0.72, 0.15, 0.13, 1.0),
        metallic=0.05,
        roughness=0.48,
    )
    mats["shop_goods_blue"] = _make_pbr_mat(
        "mat_eg_shop_goods_blue",
        base_color=(0.11, 0.32, 0.66, 1.0),
        metallic=0.06,
        roughness=0.46,
    )
    mats["shop_goods_gold"] = _make_pbr_mat(
        "mat_eg_shop_goods_gold",
        base_color=(0.76, 0.54, 0.14, 1.0),
        metallic=0.12,
        roughness=0.44,
    )
    mats["shop_goods_green"] = _make_pbr_mat(
        "mat_eg_shop_goods_green",
        base_color=(0.11, 0.46, 0.24, 1.0),
        metallic=0.04,
        roughness=0.48,
    )
    mats["shop_electronics_black"] = _make_pbr_mat(
        "mat_eg_shop_electronics_black",
        base_color=(0.06, 0.07, 0.08, 1.0),
        metallic=0.55,
        roughness=0.26,
    )
    mats["shop_screen_glow"] = _make_pbr_mat(
        "mat_eg_shop_screen_glow",
        metallic=0.05,
        roughness=0.12,
        albedo_img=_render_tv_demo_img("eg_shop_tv_demo"),
        emission_strength=1.15,
        emit_from_albedo=True,
        uv_scale=1.0,
    )
    mats["shop_light_strip"] = _make_pbr_mat(
        "mat_eg_shop_light_strip",
        base_color=(1.0, 0.95, 0.86, 1.0),
        metallic=0.0,
        roughness=0.18,
        emission_color=(1.0, 0.92, 0.78, 1.0),
        emission_strength=2.2,
    )
    mats["globe_lamp"] = _make_pbr_mat(
        "mat_eg_globe_lamp",
        base_color=(1.0, 0.97, 0.90, 1.0),
        metallic=0.0,
        roughness=0.22,
        emission_color=(1.0, 0.93, 0.78, 1.0),
        emission_strength=2.4,
    )

    # Real Harare Eastgate Store Signage Fascia & Round Hanging Blade Materials (albedo-driven crisp backlighting!)
    sign_specs = [
        ("sign_pharmacy", "EASTGATE PHARMACY", (0.05, 0.34, 0.18), (0.98, 0.99, 0.98), (0.86, 0.95, 0.88)),
        ("sign_hifi", "HI-FI & APPLIANCES", (0.07, 0.12, 0.22), (0.98, 0.98, 1.0), (0.86, 0.20, 0.16)),
        ("sign_cafe", "EASTGATE CAFE", (0.30, 0.14, 0.07), (1.0, 0.94, 0.80), (0.84, 0.56, 0.18)),
        ("sign_fashion", "HARARE BOUTIQUE", (0.12, 0.10, 0.14), (0.96, 0.84, 0.52), (0.82, 0.68, 0.34)),
        ("sign_mobile", "ZIMTECH MOBILE", (0.05, 0.22, 0.54), (0.98, 0.99, 1.0), (0.88, 0.18, 0.18)),
        ("sign_shoes", "FOOTWEAR & SHOES", (0.54, 0.09, 0.09), (0.99, 0.98, 0.96), (0.96, 0.80, 0.20)),
        ("sign_books", "HARARE BOOKSHOP", (0.11, 0.24, 0.20), (0.98, 0.92, 0.74), (0.76, 0.56, 0.24)),
        ("sign_grill", "EASTGATE GRILL", (0.60, 0.10, 0.07), (1.0, 0.92, 0.26), (0.98, 0.82, 0.16)),
        ("sign_bank", "CBD BANK & FOREX", (0.07, 0.16, 0.34), (0.96, 0.97, 0.98), (0.80, 0.64, 0.24)),
    ]
    for skey, stext, bg, fg, acc in sign_specs:
        img = _render_sign_banner_img(f"eg_{skey}", stext, bg, fg, acc)
        mats[skey] = _make_pbr_mat(
            f"mat_eg_{skey}",
            metallic=0.04,
            roughness=0.32,
            albedo_img=img,
            emission_strength=0.45,
            emit_from_albedo=True,
            uv_scale=1.0,
        )

    blade_specs = [
        ("blade_pharmacy", "EASTGATE", "PHARMACY", (0.05, 0.34, 0.16)),
        ("blade_hifi", "KENSWOOD", "HI-FI", (0.08, 0.14, 0.28)),
        ("blade_cafe", "EASTGATE", "CAFE", (0.38, 0.16, 0.06)),
        ("blade_fashion", "HARARE", "FASHION", (0.18, 0.10, 0.20)),
        ("blade_mobile", "ZIMTECH", "MOBILE", (0.05, 0.22, 0.52)),
        ("blade_shoes", "ZIM", "SHOES", (0.58, 0.09, 0.09)),
        ("blade_books", "HARARE", "BOOKS", (0.10, 0.28, 0.20)),
        ("blade_grill", "EASTGATE", "GRILL", (0.62, 0.10, 0.07)),
        ("blade_bank", "CBD", "BANK", (0.07, 0.16, 0.36)),
    ]
    for bkey, btop, bsub, bfg in blade_specs:
        bimg = _render_round_blade_img(f"eg_{bkey}", btop, bsub, bfg)
        mats[bkey] = _make_pbr_mat(
            f"mat_eg_{bkey}",
            metallic=0.04,
            roughness=0.28,
            albedo_img=bimg,
            emission_strength=0.40,
            emit_from_albedo=True,
            uv_scale=1.0,
        )

    # 14. Dark Polished Zimbabwe Black Granite (fountain basins, stair plinth trim, elevator doors - Ref Photo 2!)
    mats["dark_granite"] = _make_pbr_mat(
        "mat_eg_dark_granite",
        base_color=(0.10, 0.10, 0.11, 1.0),
        metallic=0.12,
        roughness=0.18,
        albedo_img=kerb_alb,
        normal_img=kerb_nor,
        normal_strength=0.35,
        tint_color=(0.24, 0.24, 0.26, 1.0),
        uv_scale=0.50,
    )

    # 15. Atrium Fountain Water
    mats["water"] = _make_pbr_mat(
        "mat_eg_water",
        base_color=(0.10, 0.26, 0.28, 1.0),
        metallic=0.08,
        roughness=0.04,
        alpha=0.84,
    )

    # 16. Delicate Multi-Tone Leaf-Card Foliage & Natural Bark (double-sided leaf cards, ZERO blocky green!)
    mats["leaf_deep"] = _make_pbr_mat(
        "mat_eg_leaf_deep",
        base_color=(0.08, 0.20, 0.06, 1.0),
        metallic=0.0,
        roughness=0.58,
        double_sided=True,
    )
    mats["leaf_bright"] = _make_pbr_mat(
        "mat_eg_leaf_bright",
        base_color=(0.16, 0.30, 0.10, 1.0),
        metallic=0.0,
        roughness=0.52,
        double_sided=True,
    )
    mats["vine_blossom"] = _make_pbr_mat(
        "mat_eg_vine_blossom",
        base_color=(0.58, 0.18, 0.22, 1.0),
        metallic=0.0,
        roughness=0.62,
        double_sided=True,
    )
    mats["bark_wood"] = _make_pbr_mat(
        "mat_eg_bark_wood",
        base_color=(0.22, 0.16, 0.11, 1.0),
        metallic=0.0,
        roughness=0.88,
    )

    # 17. Terracotta Carpeted Stair Treads & Clay Planter Bowls
    mats["terracotta_accent"] = _make_pbr_mat(
        "mat_eg_terracotta_accent",
        base_color=(0.50, 0.21, 0.14, 1.0),
        metallic=0.02,
        roughness=0.72,
    )

    # 18. Continuous Sleek Blue-Slate Ribbed Atrium Arcade Canopy (Ref crop_atrium_shops.png!)
    mats["awning_blue"] = _make_pbr_mat(
        "mat_eg_awning_blue",
        base_color=(0.28, 0.38, 0.46, 1.0),
        metallic=0.36,
        roughness=0.28,
        alpha=0.88,
    )
    mats["awning_ochre"] = _make_pbr_mat(
        "mat_eg_awning_ochre",
        base_color=(0.34, 0.42, 0.44, 1.0),
        metallic=0.32,
        roughness=0.30,
        alpha=0.88,
    )

    # 19. Dark Chimney Flue Interior & Shadow Recesses
    mats["dark_flue"] = _make_pbr_mat(
        "mat_eg_dark_flue",
        base_color=(0.04, 0.04, 0.05, 1.0),
        metallic=0.10,
        roughness=0.94,
    )

    # 20. Brushed Brass / Gold Signage & Accent Trim
    mats["signage_gold"] = _make_pbr_mat(
        "mat_eg_signage_gold",
        base_color=(0.76, 0.60, 0.26, 1.0),
        metallic=0.78,
        roughness=0.28,
    )

    return mats


# ---------------------------------------------------------------------------
# High-Detail Architectural BMesh Batcher (Smooth Curves, Bevels & Leaf Cards)
# ---------------------------------------------------------------------------

class HighDetailBatcher:
    def __init__(self, materials: dict):
        self.materials = materials
        self.bmeshes = {k: bmesh.new() for k in materials}
        self.uv_quads = {k: [] for k in materials}
        self.smooth_mats = {
            "brushed_steel", "sage_steel", "terracotta_accent",
            "bark_wood", "terracotta_brick", "precast_stone", "precast_dark"
        }

    def _add_beveled_box_o1(self, bm, center, size, rot_euler, bevel: float):
        """O(1) beveled box via a tiny local temp bmesh (avoids O(N^2) full-bmesh bevel scan)."""
        sx, sy, sz = size
        tmp = bmesh.new()
        bmesh.ops.create_cube(tmp, size=1.0, matrix=Matrix.Diagonal((sx, sy, sz, 1.0)))
        bmesh.ops.bevel(tmp, geom=list(tmp.edges), offset=min(bevel, min(sx, sy, sz) * 0.25), segments=1, affect="EDGES", clamp_overlap=True)
        xform = (
            Matrix.Translation(Vector(center))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
        vmap = {v: bm.verts.new(xform @ v.co) for v in tmp.verts}
        for f in tmp.faces:
            try:
                nf = bm.faces.new([vmap[v] for v in f.verts])
                nf.smooth = False
            except ValueError:
                pass
        tmp.free()

    def add_box(self, mat_key: str, center, size, rot_euler=(0.0, 0.0, 0.0), bevel: float = 0.0):
        bm = self.bmeshes[mat_key]
        sx, sy, sz = size
        if sx <= 1e-4 or sy <= 1e-4 or sz <= 1e-4:
            return
        if bevel > 0.0:
            self._add_beveled_box_o1(bm, center, size, rot_euler, bevel)
            return
        mat = (
            Matrix.Translation(Vector(center))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
            @ Matrix.Diagonal((sx, sy, sz, 1.0))
        )
        bmesh.ops.create_cube(bm, size=1.0, matrix=mat)

    def add_cylinder(
        self,
        mat_key: str,
        center,
        r_bottom: float,
        r_top: float,
        height: float,
        segs: int = 24,
        rot_euler=(0.0, 0.0, 0.0),
        smooth: bool = True,
    ):
        bm = self.bmeshes[mat_key]
        mat = (
            Matrix.Translation(Vector(center))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
        res = bmesh.ops.create_cone(
            bm,
            cap_ends=True,
            cap_tris=False,
            segments=segs,
            radius1=r_bottom,
            radius2=r_top,
            depth=height,
            matrix=mat,
        )
        if smooth:
            for v in res["verts"]:
                for f in v.link_faces:
                    if abs(f.normal.z) < 0.85 or rot_euler != (0.0, 0.0, 0.0):
                        f.smooth = True

    def add_sphere(self, mat_key: str, center, radius: float, u_segs: int = 16, v_segs: int = 10):
        """Smooth UV sphere for frosted Eastgate globe sconces & cafe pendant globes."""
        bm = self.bmeshes[mat_key]
        res = bmesh.ops.create_uvsphere(
            bm,
            u_segments=u_segs,
            v_segments=v_segs,
            radius=radius,
            matrix=Matrix.Translation(Vector(center)),
        )
        for v in res["verts"]:
            for f in v.link_faces:
                f.smooth = True

    def add_ring(self, mat_key: str, center, radius: float, tube_r: float, segs: int = 16, rot_euler=(0.0, 0.0, 0.0)):
        """Lightweight octagonal-profile circular steel trellis ring."""
        cx, cy, cz = center
        rot_m = (
            Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
        cvec = Vector((cx, cy, cz))
        pts = []
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            local = Vector((math.cos(a) * radius, math.sin(a) * radius, 0.0))
            pts.append(cvec + (rot_m @ local))
        for i in range(segs):
            self.add_strut(mat_key, pts[i], pts[(i + 1) % segs], tube_r * 2.0)

    def add_strut(self, mat_key: str, p0, p1, thickness: float, thickness_y: float = None):
        v0 = Vector(p0)
        v1 = Vector(p1)
        diff = v1 - v0
        length = diff.length
        if length < 1e-4:
            return
        ty = thickness if thickness_y is None else thickness_y
        mid = (v0 + v1) * 0.5
        quat = Vector((0.0, 0.0, 1.0)).rotation_difference(diff.normalized())
        mat = (
            Matrix.Translation(mid)
            @ quat.to_matrix().to_4x4()
            @ Matrix.Diagonal((thickness, ty, length, 1.0))
        )
        bmesh.ops.create_cube(self.bmeshes[mat_key], size=1.0, matrix=mat)

    def add_ibeam(self, mat_key: str, p0, p1, height: float, flange_w: float, web_t: float = 0.05):
        """Real 3-piece architectural steel I-beam (top flange, bottom flange, central web)."""
        v0 = Vector(p0)
        v1 = Vector(p1)
        diff = v1 - v0
        length = diff.length
        if length < 1e-4:
            return
        mid = (v0 + v1) * 0.5
        fwd = diff.normalized()
        up = Vector((0.0, 0.0, 1.0))
        if abs(fwd.dot(up)) > 0.95:
            up = Vector((1.0, 0.0, 0.0))
        right = fwd.cross(up).normalized()
        real_up = right.cross(fwd).normalized()
        rot = Matrix((
            (right.x, fwd.x, real_up.x, 0.0),
            (right.y, fwd.y, real_up.y, 0.0),
            (right.z, fwd.z, real_up.z, 0.0),
            (0.0, 0.0, 0.0, 1.0),
        ))
        bm = self.bmeshes[mat_key]
        # Web
        bmesh.ops.create_cube(bm, size=1.0, matrix=Matrix.Translation(mid) @ rot @ Matrix.Diagonal((web_t, length, height, 1.0)))
        # Top & bottom flanges
        for sign in (-1.0, 1.0):
            off = real_up * (sign * (height * 0.5 - web_t * 0.5))
            bmesh.ops.create_cube(
                bm, size=1.0,
                matrix=Matrix.Translation(mid + off) @ rot @ Matrix.Diagonal((flange_w, length, web_t * 1.15, 1.0))
            )

    def add_leaf_card(self, mat_key: str, center, length: float, width: float, rot_euler):
        """Add a single delicate angled 4-vertex diamond botanical leaf blade."""
        bm = self.bmeshes[mat_key]
        rot = (
            Matrix.Translation(Vector(center))
            @ Matrix.Rotation(rot_euler[2], 4, "Z")
            @ Matrix.Rotation(rot_euler[1], 4, "Y")
            @ Matrix.Rotation(rot_euler[0], 4, "X")
        )
        hl = length * 0.5
        hw = width * 0.5
        v0 = bm.verts.new(rot @ Vector((0.0, -hl, 0.0)))
        v1 = bm.verts.new(rot @ Vector((hw, 0.0, 0.015)))
        v2 = bm.verts.new(rot @ Vector((0.0, hl, -0.01)))
        v3 = bm.verts.new(rot @ Vector((-hw, 0.0, 0.015)))
        try:
            bm.faces.new((v0, v1, v2, v3))
        except ValueError:
            pass

    def add_foliage_sprig(self, center, radius: float, leaf_count: int, seed: int, with_blossom: bool = False):
        """Organic airy cluster of tiny individual angled leaf cards (ZERO spheres or cones!)."""
        rng = np.random.default_rng(seed)
        cx, cy, cz = center
        for i in range(leaf_count):
            # Distribute leaves organically across a soft ellipsoidal spray
            theta = rng.uniform(0.0, 2.0 * math.pi)
            phi = math.acos(rng.uniform(-0.85, 0.95))
            r = radius * (rng.uniform(0.25, 1.0) ** 0.55)
            lx = cx + r * math.sin(phi) * math.cos(theta)
            ly = cy + r * math.sin(phi) * math.sin(theta)
            lz = cz + r * math.cos(phi) * 0.72
            rot = (
                float(rng.uniform(-0.85, 0.85)),
                float(rng.uniform(-0.85, 0.85)),
                float(rng.uniform(0.0, 2.0 * math.pi)),
            )
            if with_blossom and (i % 9 == 0):
                mat_key = "vine_blossom"
                llen, lwid = float(rng.uniform(0.11, 0.16)), float(rng.uniform(0.08, 0.12))
            else:
                mat_key = "leaf_deep" if (i % 3 != 0) else "leaf_bright"
                llen, lwid = float(rng.uniform(0.13, 0.22)), float(rng.uniform(0.06, 0.10))
            self.add_leaf_card(mat_key, (lx, ly, lz), llen, lwid, rot)

    def add_uv_quad(self, mat_key: str, p0, p1, p2, p3):
        """Add a 4-vertex quad with exact (0..1, 0..1) UVs for crisp store signage & circular blade signs."""
        self.uv_quads[mat_key].append((Vector(p0), Vector(p1), Vector(p2), Vector(p3)))

    def add_round_blade_sign(self, mat_key: str, center, radius: float, thickness: float, face_along_x: bool = True):
        """Real Eastgate sage-green rimmed circular hanging sign with exact (0..1) face UVs on both sides."""
        cx, cy, cz = center
        bm = self.bmeshes[mat_key]
        uv_layer = bm.loops.layers.uv.verify()
        r_in = radius * 0.96
        ht = thickness * 0.52
        if face_along_x:
            self.add_cylinder("sage_steel", (cx, cy, cz), radius, radius, thickness, segs=24, rot_euler=(0.0, math.pi * 0.5, 0.0))
            for side in (-1.0, 1.0):
                x = cx + side * ht
                c_v = bm.verts.new((x, cy, cz))
                ring = [bm.verts.new((x, cy + math.cos(2.0 * math.pi * i / 24.0) * r_in, cz + math.sin(2.0 * math.pi * i / 24.0) * r_in)) for i in range(24)]
                for i in range(24):
                    v1, v2 = ring[i], ring[(i + 1) % 24]
                    verts = (c_v, v1, v2) if side > 0 else (c_v, v2, v1)
                    try:
                        f = bm.faces.new(verts)
                        for lp in f.loops:
                            dy = (lp.vert.co.y - cy) / (2.0 * r_in) * (1.0 if side > 0 else -1.0)
                            dz = (lp.vert.co.z - cz) / (2.0 * r_in)
                            lp[uv_layer].uv = (0.5 + dy, 0.5 + dz)
                    except ValueError:
                        pass
        else:
            self.add_cylinder("sage_steel", (cx, cy, cz), radius, radius, thickness, segs=24, rot_euler=(math.pi * 0.5, 0.0, 0.0))
            for side in (-1.0, 1.0):
                y = cy + side * ht
                c_v = bm.verts.new((cx, y, cz))
                ring = [bm.verts.new((cx + math.cos(2.0 * math.pi * i / 24.0) * r_in, y, cz + math.sin(2.0 * math.pi * i / 24.0) * r_in)) for i in range(24)]
                for i in range(24):
                    v1, v2 = ring[i], ring[(i + 1) % 24]
                    verts = (c_v, v2, v1) if side > 0 else (c_v, v1, v2)
                    try:
                        f = bm.faces.new(verts)
                        for lp in f.loops:
                            dx = (lp.vert.co.x - cx) / (2.0 * r_in) * (-1.0 if side > 0 else 1.0)
                            dz = (lp.vert.co.z - cz) / (2.0 * r_in)
                            lp[uv_layer].uv = (0.5 + dx, 0.5 + dz)
                    except ValueError:
                        pass

    def finalize_to_scene(self, parent_empty):
        total_tris = 0
        for key, bm in self.bmeshes.items():
            has_quads = len(self.uv_quads[key]) > 0
            if len(bm.verts) == 0 and not has_quads:
                bm.free()
                continue
            bm.normal_update()
            uv_layer = bm.loops.layers.uv.verify()
            is_blade = key.startswith("blade_")
            if not is_blade:
                for face in bm.faces:
                    n = face.normal
                    ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
                    for loop in face.loops:
                        co = loop.vert.co
                        if az >= ax and az >= ay:
                            loop[uv_layer].uv = (co.x, co.y)
                        elif ax >= ay:
                            loop[uv_layer].uv = (co.y, co.z)
                        else:
                            loop[uv_layer].uv = (co.x, co.z)
            # Append exact 0..1 UV-mapped signage quads after world-space projection
            for p0, p1, p2, p3 in self.uv_quads[key]:
                vs = [bm.verts.new(p) for p in (p0, p1, p2, p3)]
                try:
                    f = bm.faces.new(vs)
                    uvs = [(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)]
                    for lp, uv in zip(f.loops, uvs):
                        lp[uv_layer].uv = uv
                except ValueError:
                    pass

            mesh = bpy.data.meshes.new(f"Eastgate_{key}")
            bm.to_mesh(mesh)
            bm.free()
            mesh.materials.append(self.materials[key])
            mesh.calc_loop_triangles()
            total_tris += len(mesh.loop_triangles)

            obj = bpy.data.objects.new(f"Eastgate_{key}", mesh)
            bpy.context.collection.objects.link(obj)
            obj.parent = parent_empty
        return total_tris


# ---------------------------------------------------------------------------
# 1. Ground Podium, Multi-Pane Retail Shopfronts & Woven Basket Entrance Canopies
# ---------------------------------------------------------------------------

def _add_facing_uv_panel(mb: HighDetailBatcher, mat_key: str, cx: float, y: float, z0: float, z1: float, half_w: float, inward_dir: float):
    """UV-mapped vertical panel facing OUT toward the shopfront/customer (-inward_dir)."""
    if inward_dir > 0:
        mb.add_uv_quad(mat_key, (cx - half_w, y, z0), (cx + half_w, y, z0), (cx + half_w, y, z1), (cx - half_w, y, z1))
    else:
        mb.add_uv_quad(mat_key, (cx + half_w, y, z0), (cx - half_w, y, z0), (cx - half_w, y, z1), (cx + half_w, y, z1))


def _furnish_real_store_interior(
    mb: HighDetailBatcher,
    store_type: str,
    bx: float,
    face_y: float,
    inward_dir: float,
    depth: float,
):
    """
    Furnishes a real Harare Eastgate retail store interior (3.2 m showcase or 5.6 m walkable hero shop):
      - Textured warm plaster walls, 60x60cm ceramic floor tiles, ceiling soffit + recessed LED bars
      - Front-window display risers & side-wall merchandising in every bay (rich depth from grazing angles!)
      - Detailed furniture & hero props per tenancy (Hi-Fi & Appliances, Cafe, Fashion, Mobile, Pharmacy,
        Footwear, Bookshop, Grill, Bank/Forex).
    """
    mid_y = face_y + inward_dir * (depth * 0.5)
    back_y = face_y + inward_dir * depth
    w_in = 4.65

    # Tiled retail floor + warm ceiling soffit + back & side plaster walls + dark skirting baseboard
    mb.add_box("shop_floor_tile", (bx, mid_y, 0.08), (w_in + 0.2, depth + 0.3, 0.16))
    mb.add_box("shop_interior_wall", (bx, mid_y, 4.10), (w_in + 0.2, depth + 0.2, 0.16))
    mb.add_box("shop_interior_wall", (bx, back_y, 2.15), (w_in + 0.2, 0.18, 4.0))
    mb.add_box("shop_interior_wall", (bx - w_in * 0.5, mid_y, 2.15), (0.14, depth, 4.0))
    mb.add_box("shop_interior_wall", (bx + w_in * 0.5, mid_y, 2.15), (0.14, depth, 4.0))
    mb.add_box("dark_granite", (bx, back_y - inward_dir * 0.10, 0.22), (w_in, 0.06, 0.14))
    for sx_s in (-w_in * 0.5 + 0.09, w_in * 0.5 - 0.09):
        mb.add_box("dark_granite", (bx + sx_s, mid_y, 0.22), (0.06, depth - 0.2, 0.14))
    # Linear architectural LED ceiling bars + dark ceiling trim channels
    for frac in (0.24, 0.58, 0.84):
        ly = face_y + inward_dir * (depth * frac)
        mb.add_box("dark_granite", (bx, ly, 4.00), (3.85, 0.30, 0.06))
        mb.add_box("shop_light_strip", (bx, ly, 3.96), (3.70, 0.20, 0.05))

    if store_type == "hifi":
        # Real Eastgate KENWOOD / Hi-Fi & Appliances flagship walk-in store (Ref crop_atrium_shops.png!)
        # Dark acoustic walnut slatwall feature back-wall + illuminated brand header above 3 HD showroom TVs
        mb.add_box("shop_wood_counter", (bx, back_y - inward_dir * 0.12, 2.15), (4.40, 0.08, 3.70))
        for sl_i in range(15):
            sl_x = bx - 2.10 + sl_i * 0.30
            mb.add_box("dark_granite", (sl_x, back_y - inward_dir * 0.17, 2.15), (0.05, 0.05, 3.65))
        # Crisp illuminated store header board above the 3 TVs
        mb.add_box("shop_electronics_black", (bx, back_y - inward_dir * 0.19, 3.30), (3.65, 0.10, 0.58))
        _add_facing_uv_panel(mb, "sign_hifi", bx, back_y - inward_dir * 0.25, 3.05, 3.55, 1.76, inward_dir)
        # 3 thin-bezel wall-mounted 4K showroom TVs with vivid UV-mapped screen graphics!
        for tx in (-1.38, 0.0, 1.38):
            mb.add_box("shop_electronics_black", (bx + tx, back_y - inward_dir * 0.20, 2.30), (1.22, 0.09, 0.72), bevel=0.015)
            _add_facing_uv_panel(mb, "shop_screen_glow", bx + tx, back_y - inward_dir * 0.26, 1.98, 2.62, 0.56, inward_dir)
        # Side dark-granite plinths with detailed Hi-Fi tower speakers (circular woofer/tweeter cones!) & silver amp stacks
        for sx in (-1.82, 1.82):
            face_in = -1.0 if sx > 0 else 1.0
            mb.add_box("dark_granite", (bx + sx, mid_y + inward_dir * 0.25, 0.44), (0.76, depth - 1.1, 0.58), bevel=0.02)
            # Side-wall brushed-steel shelving rail above plinths with boxed audio gear
            mb.add_box("shop_wood_counter", (bx + sx + (0.28 if sx > 0 else -0.28), mid_y + inward_dir * 0.25, 2.38), (0.26, depth - 1.4, 0.06))
            for dy_i, dy in enumerate((1.05, 2.05, 3.05, 4.05)):
                if dy >= depth - 0.65:
                    continue
                py = face_y + inward_dir * dy
                if dy_i % 2 == 0:
                    # Floor-standing Hi-Fi Tower Speaker with circular woofer, midrange & tweeter cones!
                    mb.add_box("shop_electronics_black", (bx + sx, py, 1.24), (0.42, 0.40, 1.02), bevel=0.02)
                    sp_x = bx + sx + face_in * 0.22
                    for cz_d, r_d in ((1.02, 0.13), (1.32, 0.10), (1.56, 0.065)):
                        mb.add_cylinder("brushed_steel", (sp_x, py, cz_d), r_d, r_d, 0.03, segs=18, rot_euler=(0.0, math.pi * 0.5, 0.0))
                        mb.add_cylinder("dark_flue", (sp_x + face_in * 0.015, py, cz_d), r_d * 0.74, r_d * 0.30, 0.03, segs=16, rot_euler=(0.0, math.pi * 0.5, 0.0))
                else:
                    # Stacked Brushed-Silver Stereo Receiver / Amplifier Deck with glowing screen & dials!
                    mb.add_box("shop_electronics_black", (bx + sx, py, 0.88), (0.44, 0.56, 0.28), bevel=0.015)
                    mb.add_box("brushed_steel", (bx + sx, py, 1.16), (0.42, 0.52, 0.26), bevel=0.015)
                    amp_x = bx + sx + face_in * 0.22
                    mb.add_box("dark_flue", (amp_x, py - 0.06, 1.19), (0.03, 0.26, 0.09))
                    mb.add_cylinder("shop_electronics_black", (amp_x, py + 0.16, 1.16), 0.045, 0.045, 0.04, segs=12, rot_euler=(0.0, math.pi * 0.5, 0.0))
                    # Boxed headphones / portable radio on upper shelf
                    gcol = "shop_goods_red" if dy_i == 1 else "shop_goods_blue"
                    mb.add_box(gcol, (bx + sx + (0.24 if sx > 0 else -0.24), py, 2.58), (0.24, 0.34, 0.30))
        # Detailed walnut slatted sales counter with glass showcase top, boxed gear inside & POS checkout stand!
        cy_c = back_y - inward_dir * 1.30
        mb.add_box("shop_wood_counter", (bx, cy_c, 0.54), (2.75, 0.76, 0.76), bevel=0.02)
        mb.add_box("brushed_steel", (bx, cy_c - inward_dir * 0.38, 0.20), (2.72, 0.04, 0.12))  # stainless kickplate
        for rib_i in range(-6, 7):
            mb.add_box("dark_granite", (bx + rib_i * 0.21, cy_c - inward_dir * 0.39, 0.56), (0.04, 0.03, 0.64))
        # Glass showcase vitrine top with boxed microphones/headphones visible inside
        mb.add_box("dark_granite", (bx, cy_c, 0.94), (2.82, 0.82, 0.06))
        mb.add_box("shopfront_glass", (bx - 0.48, cy_c, 1.10), (1.72, 0.70, 0.26))
        mb.add_box("brushed_steel", (bx - 0.48, cy_c, 1.24), (1.76, 0.74, 0.03))
        for gx_i, gmat in enumerate(("shop_goods_red", "shop_goods_gold", "shop_electronics_black", "shop_goods_blue")):
            mb.add_box(gmat, (bx - 1.10 + gx_i * 0.40, cy_c, 1.04), (0.24, 0.30, 0.14))
        # Proper POS checkout monitor on angled pedestal + keyboard + cash drawer
        mb.add_box("shop_electronics_black", (bx + 0.86, cy_c, 1.02), (0.46, 0.42, 0.12))  # cash drawer
        mb.add_box("brushed_steel", (bx + 0.86, cy_c + inward_dir * 0.04, 1.16), (0.08, 0.08, 0.20))  # monitor neck
        mb.add_box("shop_electronics_black", (bx + 0.86, cy_c + inward_dir * 0.02, 1.32), (0.44, 0.06, 0.30), rot_euler=(-0.18 * inward_dir, 0.0, 0.0))
        mb.add_box("shop_electronics_black", (bx + 0.86, cy_c - inward_dir * 0.22, 1.09), (0.36, 0.14, 0.03))  # keyboard
        # Vertical dark showcase brand pillar inside front left glass (Ref KENWOOD vertical pillar in crop_atrium_shops.png!)
        mb.add_box("shop_electronics_black", (bx - 1.48, face_y + inward_dir * 0.48, 1.52), (0.28, 0.26, 2.75), bevel=0.02)
        mb.add_box("signage_gold", (bx - 1.48, face_y + inward_dir * 0.34, 1.85), (0.16, 0.03, 1.45))

    elif store_type == "cafe":
        # Eastgate Cafe & Bakery — wooden slatted counter, glass pastry display, espresso bar & bistro tables
        cy = back_y - inward_dir * 1.25
        mb.add_box("shop_wood_counter", (bx, cy, 0.62), (3.8, 0.82, 0.98), bevel=0.02)
        mb.add_box("dark_granite", (bx, cy, 1.14), (3.86, 0.88, 0.08))
        mb.add_box("shopfront_glass", (bx - 0.85, cy - inward_dir * 0.08, 1.46), (1.45, 0.62, 0.56))
        for px in (-1.3, -0.85, -0.40):
            mb.add_box("shop_goods_gold", (bx + px, cy - inward_dir * 0.06, 1.30), (0.34, 0.38, 0.14))
        mb.add_box("brushed_steel", (bx + 0.95, cy, 1.42), (0.76, 0.48, 0.50), bevel=0.02)
        mb.add_box("dark_granite", (bx, back_y - inward_dir * 0.14, 2.55), (3.6, 0.08, 1.15))
        _add_facing_uv_panel(mb, "sign_cafe", bx, back_y - inward_dir * 0.20, 2.25, 2.85, 1.65, inward_dir)
        # Side-wall timber coffee bean & cup shelves visible from grazing arcade views
        for sx in (-2.05, 2.05):
            for sh_z in (1.15, 1.85, 2.55):
                mb.add_box("shop_wood_counter", (bx + sx, mid_y, sh_z), (0.34, depth - 1.4, 0.06))
                for ci in range(4):
                    py = face_y + inward_dir * (0.95 + ci * 0.72)
                    if py * inward_dir < (back_y - inward_dir * 0.6) * inward_dir:
                        mb.add_box(("shop_goods_gold", "terracotta_accent", "white_mullion")[ci % 3], (bx + sx, py, sh_z + 0.16), (0.20, 0.22, 0.24))
        for tx in (-1.25, 1.25):
            ty = face_y + inward_dir * 2.05
            mb.add_cylinder("shop_wood_counter", (bx + tx, ty, 0.86), 0.46, 0.46, 0.07, segs=16)
            mb.add_cylinder("dark_granite", (bx + tx, ty, 0.48), 0.06, 0.06, 0.72, segs=10)
            mb.add_cylinder("dark_granite", (bx + tx, ty, 0.16), 0.26, 0.26, 0.06, segs=12)
            for scx in (-0.58, 0.58):
                mb.add_cylinder("terracotta_accent", (bx + tx + scx, ty, 0.56), 0.19, 0.19, 0.08, segs=12)
                mb.add_cylinder("sage_steel", (bx + tx + scx, ty, 0.34), 0.04, 0.04, 0.44, segs=8)
            mb.add_cylinder("sage_steel", (bx + tx, ty, 3.35), 0.02, 0.02, 1.2, segs=6)
            mb.add_sphere("globe_lamp", (bx + tx, ty, 2.70), 0.17, u_segs=14, v_segs=10)

    elif store_type == "fashion":
        # Harare Fashion Boutique — chrome hanging rails, front-window mannequin pedestals & rear showcase
        for sx in (-1.90, 1.90):
            mb.add_cylinder("brushed_steel", (bx + sx, mid_y, 1.72), 0.03, 0.03, depth - 1.1, segs=8, rot_euler=(math.pi * 0.5, 0.0, 0.0))
            mb.add_box("shop_wood_counter", (bx + sx, mid_y, 2.25), (0.42, depth - 1.0, 0.08))
            palette = ("shop_goods_red", "shop_goods_blue", "shop_goods_gold", "white_mullion", "shop_goods_green")
            for i in range(10):
                gy = face_y + inward_dir * (0.72 + i * ((depth - 1.4) / 10.0))
                mb.add_box(palette[i % len(palette)], (bx + sx, gy, 1.24), (0.38, 0.14, 0.88))
        # Front-window display mannequin torsos on pedestals right behind the glass (visible down the arcade!)
        for mx_w, mcol in ((-1.35, "shop_goods_red"), (1.35, "shop_goods_gold")):
            wy = face_y + inward_dir * 0.72
            mb.add_box("dark_granite", (bx + mx_w, wy, 0.38), (0.58, 0.52, 0.46))
            mb.add_cylinder("brushed_steel", (bx + mx_w, wy, 0.82), 0.035, 0.035, 0.46, segs=8)
            mb.add_cylinder(mcol, (bx + mx_w, wy, 1.34), 0.18, 0.22, 0.62, segs=12)
            mb.add_sphere("precast_stone", (bx + mx_w, wy, 1.78), 0.11, u_segs=12, v_segs=8)
        mb.add_box("shop_wood_counter", (bx, face_y + inward_dir * (depth * 0.50), 0.58), (1.35, 1.05, 0.82))
        mb.add_box("shop_goods_blue", (bx - 0.32, face_y + inward_dir * (depth * 0.50), 1.08), (0.42, 0.42, 0.18))
        mb.add_box("shop_goods_red", (bx + 0.32, face_y + inward_dir * (depth * 0.50), 1.08), (0.42, 0.42, 0.18))
        mb.add_box("dark_granite", (bx, back_y - inward_dir * 0.75, 0.62), (2.4, 0.62, 0.98))
        _add_facing_uv_panel(mb, "sign_fashion", bx, back_y - inward_dir * 0.16, 2.30, 2.90, 1.65, inward_dir)

    elif store_type == "mobile":
        # ZimTech Mobile & Phone Repair Shop — vibrant blue tech back wall, HD promo screens & glass smartphone cases
        mb.add_box("shop_goods_blue", (bx, back_y - inward_dir * 0.14, 2.15), (4.5, 0.08, 3.8))
        _add_facing_uv_panel(mb, "sign_mobile", bx, back_y - inward_dir * 0.20, 2.95, 3.45, 1.70, inward_dir)
        for tx in (-1.2, 1.2):
            mb.add_box("shop_electronics_black", (bx + tx, back_y - inward_dir * 0.20, 2.18), (1.32, 0.08, 0.82))
            _add_facing_uv_panel(mb, "shop_screen_glow", bx + tx, back_y - inward_dir * 0.25, 1.82, 2.54, 0.60, inward_dir)
        for sx in (-1.78, 1.78):
            mb.add_box("white_mullion", (bx + sx, mid_y, 0.52), (0.68, depth - 1.2, 0.78))
            mb.add_box("shopfront_glass", (bx + sx, mid_y, 1.08), (0.66, depth - 1.2, 0.32))
            mb.add_box("shop_goods_blue", (bx + sx + (0.28 if sx > 0 else -0.28), mid_y, 2.20), (0.14, depth - 1.2, 1.25))
            for i in range(5):
                py = face_y + inward_dir * (0.95 + i * 0.85)
                if py * inward_dir < (back_y - inward_dir * 0.6) * inward_dir:
                    mb.add_box("shop_electronics_black", (bx + sx, py, 0.95), (0.16, 0.24, 0.05))
        mb.add_box("white_mullion", (bx, back_y - inward_dir * 1.15, 0.62), (2.5, 0.72, 0.96))
        mb.add_box("shop_goods_blue", (bx, back_y - inward_dir * 1.52, 0.62), (2.4, 0.06, 0.88))

    elif store_type == "pharmacy":
        # Eastgate Pharmacy — packed rear & side medicine shelves + front window wellness display + emerald cross
        mb.add_box("shop_goods_green", (bx, back_y - inward_dir * 0.16, 3.15), (0.26, 0.08, 0.76))
        mb.add_box("shop_goods_green", (bx, back_y - inward_dir * 0.16, 3.15), (0.76, 0.08, 0.26))
        for sh_z in (0.90, 1.48, 2.06, 2.64):
            mb.add_box("white_mullion", (bx, back_y - inward_dir * 0.28, sh_z), (4.2, 0.36, 0.06))
            for i, gx in enumerate((-1.6, -0.95, -0.3, 0.35, 1.0, 1.65)):
                gmat = ("shop_goods_green", "white_mullion", "shop_goods_blue", "shop_goods_red")[i % 4]
                mb.add_box(gmat, (bx + gx, back_y - inward_dir * 0.26, sh_z + 0.18), (0.44, 0.22, 0.28))
            # Side-wall pharmacy shelves visible right through the glass!
            for sx in (-2.06, 2.06):
                mb.add_box("white_mullion", (bx + sx, mid_y, sh_z), (0.34, depth - 0.8, 0.05))
                for yi in range(4):
                    py = face_y + inward_dir * (0.65 + yi * 0.62)
                    gmat = ("shop_goods_green", "shop_goods_blue", "white_mullion", "shop_goods_red")[(yi + int(sh_z * 2)) % 4]
                    mb.add_box(gmat, (bx + sx, py, sh_z + 0.16), (0.22, 0.34, 0.24))
        # Front-window tiered wellness plinth right behind the glass
        wy = face_y + inward_dir * 0.78
        mb.add_box("white_mullion", (bx, wy, 0.56), (3.3, 0.56, 0.84))
        mb.add_box("shop_goods_green", (bx, wy - inward_dir * 0.29, 0.56), (3.1, 0.04, 0.34))
        for i, gx in enumerate((-1.15, -0.40, 0.40, 1.15)):
            mb.add_box(("shop_goods_green", "shop_goods_blue", "shop_goods_red", "shop_goods_gold")[i], (bx + gx, wy, 1.14), (0.36, 0.28, 0.30))

    elif store_type == "books":
        # Harare Bookshop — warm mahogany rear & side bookcases packed with colorful spines + front display table
        pal = ("shop_goods_red", "shop_goods_blue", "shop_goods_gold", "shop_goods_green", "white_mullion")
        for sh_z in (0.75, 1.35, 1.95, 2.55, 3.15):
            mb.add_box("shop_wood_counter", (bx, back_y - inward_dir * 0.28, sh_z), (4.3, 0.38, 0.06))
            for bi in range(14):
                gx = -1.95 + bi * 0.30
                mb.add_box(pal[(bi + int(sh_z * 3)) % len(pal)], (bx + gx, back_y - inward_dir * 0.26, sh_z + 0.20), (0.22, 0.24, 0.32))
            for sx in (-2.06, 2.06):
                mb.add_box("shop_wood_counter", (bx + sx, mid_y, sh_z), (0.36, depth - 0.8, 0.05))
                for yi in range(6):
                    py = face_y + inward_dir * (0.55 + yi * 0.42)
                    mb.add_box(pal[(yi + int(sh_z * 5)) % len(pal)], (bx + sx, py, sh_z + 0.18), (0.24, 0.24, 0.30))
        # Front-window bestseller book table right inside glass
        wy = face_y + inward_dir * 0.92
        mb.add_box("shop_wood_counter", (bx, wy, 0.52), (2.4, 0.85, 0.78))
        for i, gx in enumerate((-0.82, -0.28, 0.28, 0.82)):
            mb.add_box(pal[i], (bx + gx, wy, 1.04), (0.38, 0.44, 0.22))

    elif store_type == "grill":
        # Eastgate Grill & Takeaway — warm red/gold menu board, stainless pass-through & front order counter
        mb.add_box("shop_goods_red", (bx, back_y - inward_dir * 0.14, 2.85), (4.2, 0.08, 0.95))
        _add_facing_uv_panel(mb, "sign_grill", bx, back_y - inward_dir * 0.20, 2.52, 3.18, 1.85, inward_dir)
        mb.add_box("brushed_steel", (bx, back_y - inward_dir * 0.45, 1.85), (3.6, 0.65, 0.35))
        # Side menu poster boards + condiment shelves
        for sx in (-2.06, 2.06):
            mb.add_box("shop_goods_red", (bx + sx, mid_y, 2.15), (0.08, depth - 1.1, 1.45))
            mb.add_box("shop_goods_gold", (bx + sx + (-0.06 if sx > 0 else 0.06), mid_y, 2.15), (0.04, depth - 1.4, 0.85))
        wy = face_y + inward_dir * 1.15
        mb.add_box("shop_goods_red", (bx, wy, 0.62), (3.6, 0.75, 0.98))
        mb.add_box("brushed_steel", (bx, wy, 1.14), (3.66, 0.80, 0.06))
        mb.add_box("shop_goods_gold", (bx - 0.9, wy, 1.32), (0.65, 0.45, 0.28))

    elif store_type == "bank":
        # CBD Bank & Forex — navy accent wall, brass trim, glass teller partitions & glowing ATM kiosk right by window
        mb.add_box("shop_goods_blue", (bx, back_y - inward_dir * 0.14, 2.15), (4.5, 0.08, 3.8))
        _add_facing_uv_panel(mb, "sign_bank", bx, back_y - inward_dir * 0.20, 2.65, 3.25, 1.75, inward_dir)
        mb.add_box("shop_wood_counter", (bx, face_y + inward_dir * (depth * 0.58), 0.62), (3.8, 0.72, 0.98))
        mb.add_box("shopfront_glass", (bx, face_y + inward_dir * (depth * 0.58), 1.62), (3.7, 0.06, 0.96))
        mb.add_box("dark_granite", (bx - 1.45, face_y + inward_dir * 0.85, 1.05), (0.72, 0.55, 1.75))  # ATM kiosk
        _add_facing_uv_panel(mb, "shop_screen_glow", bx - 1.45, face_y + inward_dir * 0.55, 1.12, 1.46, 0.22, inward_dir)
        for sx in (-2.06, 2.06):
            mb.add_box("shop_goods_blue", (bx + sx, mid_y, 2.15), (0.08, depth - 1.0, 2.4))

    else:  # "shoes"
        # Footwear & Shoes — packed side & rear shoe-display walls + stepped front-window shoe riser right behind glass!
        pal = ("shop_goods_red", "white_mullion", "shop_electronics_black", "shop_goods_gold", "shop_goods_blue")
        for sh_z in (0.85, 1.45, 2.05, 2.65):
            mb.add_box("shop_wood_counter", (bx, back_y - inward_dir * 0.28, sh_z), (4.2, 0.38, 0.06))
            for si in range(8):
                gx = -1.75 + si * 0.50
                mb.add_box(pal[(si + int(sh_z * 2)) % len(pal)], (bx + gx, back_y - inward_dir * 0.26, sh_z + 0.14), (0.36, 0.24, 0.18))
            # Side-wall shoebox & sneaker shelves right up to the front glass (eliminates blank cream grazing walls!)
            for sx in (-2.06, 2.06):
                mb.add_box("shop_wood_counter", (bx + sx, mid_y, sh_z), (0.36, depth - 0.65, 0.05))
                for yi in range(5):
                    py = face_y + inward_dir * (0.50 + yi * 0.52)
                    mb.add_box(pal[(yi + int(sh_z * 3)) % len(pal)], (bx + sx, py, sh_z + 0.14), (0.26, 0.36, 0.18))
        # Stepped front-window showcase display riser right behind the front glass packed with footwear!
        wy = face_y + inward_dir * 0.72
        mb.add_box("dark_granite", (bx, wy, 0.44), (3.4, 0.68, 0.58))
        mb.add_box("shop_wood_counter", (bx, wy + inward_dir * 0.10, 0.88), (2.8, 0.42, 0.32))
        for si in range(6):
            gx = -1.25 + si * 0.50
            mb.add_box(pal[si % len(pal)], (bx + gx, wy - inward_dir * 0.14, 0.82), (0.28, 0.18, 0.14))
            mb.add_box(pal[(si + 2) % len(pal)], (bx + gx, wy + inward_dir * 0.10, 1.12), (0.26, 0.18, 0.14))
        mb.add_box("terracotta_accent", (bx, face_y + inward_dir * (depth * 0.56), 0.42), (1.75, 0.62, 0.46))


def build_podium_and_ground_retail(mb: HighDetailBatcher):
    """
    Reference ha_5.jpg + crop_atrium_shops.png + crop_street_shops.png:
      - Glossy diagonal cream/terracotta terrazzo atrium concourse floor + N/S cross-arcades.
      - Alternating banded brick & precast stone quoin piers between every shop bay.
      - 6 distinct real Harare Eastgate retail store types with crystal-clear glass, printed
        backlit fascia signs, wavy decorative steel brackets, sage-rimmed circular hanging
        blade signs, frosted glowing globe wall sconces, and 4 open walk-in 5.6 m hero stores!
      - Ground-floor projecting sage-green steel podium canopy + flared woven-steel basket crowns.
    """
    # 1. Terrazzo concourse floor across the 84 m x 16 m atrium + open N/S cross-arcade tunnels
    mb.add_box("atrium_terrazzo", (0.0, 0.0, 0.07), (84.4, 16.6, 0.14))
    mb.add_box("atrium_terrazzo", (0.0, 19.0, 0.07), (10.4, 22.4, 0.14))
    mb.add_box("atrium_terrazzo", (0.0, -19.0, 0.07), (10.4, 22.4, 0.14))

    for y_sign in (-1.0, 1.0):
        yc = y_sign * 19.0

        # Split ground floor around X in [-5, +5] for open North & South cross-arcade passages
        for x_side in (-1.0, 1.0):
            xc = x_side * 23.5
            # Narrow central spine wall between atrium shops (depth 5.6 m) and street shops (depth 3.4 m)
            # Total block depth = 22 m (Y in [8..30]); spine occupies middle 10 m so real deep interiors fit cleanly!
            mb.add_box("terracotta_brick", (xc, yc + y_sign * 1.2, 2.7), (35.2, 10.6, 5.4))

            y_atrium = y_sign * 8.2
            y_street = y_sign * 29.8
            bay_xs = [x_side * (8.5 + i * 5.8) for i in range(6)]

            # Assign real Harare Eastgate store tenancies (Bay 1 = 4 distinct walkable hero stores!)
            hero_type = {
                (1.0, -1.0): ("hifi", "sign_hifi", "blade_hifi"),
                (1.0, 1.0): ("cafe", "sign_cafe", "blade_cafe"),
                (-1.0, -1.0): ("fashion", "sign_fashion", "blade_fashion"),
                (-1.0, 1.0): ("mobile", "sign_mobile", "blade_mobile"),
            }[(y_sign, x_side)]

            bay_catalog = [
                ("pharmacy", "sign_pharmacy", "blade_pharmacy"),
                hero_type,
                ("shoes", "sign_shoes", "blade_shoes"),
                ("books", "sign_books", "blade_books"),
                ("grill", "sign_grill", "blade_grill"),
                ("bank", "sign_bank", "blade_bank"),
            ]

            for idx, bx in enumerate(bay_xs):
                stype, sign_mat, blade_mat = bay_catalog[idx]
                for face_y, inward_dir, is_atrium in [
                    (y_atrium, y_sign, True),
                    (y_street, -y_sign, False),
                ]:
                    is_walk_in = is_atrium and (idx == 1)
                    shop_depth = 5.6 if is_walk_in else 3.2
                    _furnish_real_store_interior(mb, stype, bx, face_y, inward_dir, shop_depth)

                    # Storefront display glass + crisp mullions (glass up to Z=3.24 so printed fascia sign sits unobstructed at Z=3.28..3.94!)
                    mull_mat = "sage_steel" if is_atrium else "white_mullion"
                    fy_gl = face_y + inward_dir * 0.14
                    if is_walk_in:
                        # Left & right crystal-clear display windows flanking a 2.16 m wide OPEN walk-in doorway!
                        for side_dx in (-1.68, 1.68):
                            mb.add_box("shopfront_glass", (bx + side_dx, fy_gl, 1.78), (1.18, 0.04, 2.92))
                            mb.add_box("dark_granite", (bx + side_dx, fy_gl, 0.24), (1.26, 0.18, 0.34))
                        for mx in (-2.28, -1.08, 1.08, 2.28):
                            mb.add_box(mull_mat, (bx + mx, fy_gl, 1.78), (0.08, 0.12, 3.00))
                        mb.add_box(mull_mat, (bx, fy_gl, 3.24), (4.68, 0.14, 0.12))
                        mb.add_box(mull_mat, (bx, fy_gl, 2.66), (4.65, 0.10, 0.09))
                        mb.add_box("shopfront_glass", (bx, fy_gl, 2.95), (2.10, 0.04, 0.52))
                        # Two potted indoor leafy ficus plants flanking hero shop entrance (Ref crop_atrium_shops.png!)
                        for p_dx in (-1.52, 1.52):
                            pl_y = face_y - inward_dir * 0.58
                            mb.add_cylinder("terracotta_accent", (bx + p_dx, pl_y, 0.40), 0.22, 0.28, 0.48, segs=14)
                            mb.add_cylinder("bark_wood", (bx + p_dx, pl_y, 0.88), 0.045, 0.03, 0.65, segs=8)
                            mb.add_foliage_sprig((bx + p_dx, pl_y, 1.24), 0.44, 30, 8100 + int(abs(bx) * 13 + p_dx * 10 + (100 if y_sign > 0 else 0)))
                    else:
                        # Full multi-pane crystal-clear retail showcase window (Ref crop_street_shops.png 3x4 mullions!)
                        mb.add_box("shopfront_glass", (bx, fy_gl, 1.78), (4.55, 0.04, 2.94))
                        mb.add_box("dark_granite", (bx, fy_gl, 0.24), (4.68, 0.20, 0.34))
                        mb.add_box(mull_mat, (bx, fy_gl, 3.24), (4.68, 0.12, 0.12))
                        mb.add_box(mull_mat, (bx, fy_gl, 2.42), (4.60, 0.08, 0.07))
                        if not is_atrium:
                            mb.add_box(mull_mat, (bx, fy_gl, 1.48), (4.60, 0.07, 0.06))
                        for mx in (-2.26, -1.12, 0.0, 1.12, 2.26):
                            mb.add_box(mull_mat, (bx + mx, fy_gl, 1.78), (0.07, 0.11, 2.96))
                        mb.add_box("brushed_steel", (bx + 0.55, fy_gl - inward_dir * 0.06, 1.12), (0.85, 0.04, 0.05))

                    # Printed backlit shop fascia sign sitting UNOBSTRUCTED at Z=3.28..3.94 (below podium & arcade canopy!)
                    sign_y = face_y - inward_dir * 0.14
                    mb.add_box("dark_granite", (bx, face_y + inward_dir * 0.02, 3.61), (4.58, 0.24, 0.72))
                    _add_facing_uv_panel(mb, sign_mat, bx, sign_y, 3.29, 3.93, 2.22, inward_dir)
                    # Street-side corner circular blade sign (Ref crop_street_shops.png left!)
                    if (not is_atrium) and idx in (0, 5):
                        mb.add_strut("sage_steel", (bx - 2.34, face_y - inward_dir * 0.10, 3.15), (bx - 2.34, face_y - inward_dir * 0.78, 3.15), 0.035)
                        mb.add_round_blade_sign(blade_mat, (bx - 2.34, face_y - inward_dir * 0.78, 2.75), radius=0.35, thickness=0.07, face_along_x=True)

                    # Atrium-side sleek continuous blue-slate sloped ribbed canopy, double wavy steel brackets, round blade signs & spherical globe lamps!
                    if is_atrium:
                        tilt = -0.44 * y_sign
                        # Continuous thin slate-blue glass/metal sloped canopy ABOVE the fascia sign (Z=4.12..4.82, Ref crop_atrium_shops.png!)
                        mb.add_box("awning_blue", (bx, face_y - inward_dir * 0.78, 4.46), (5.78, 1.66, 0.045), rot_euler=(tilt, 0.0, 0.0))
                        # Slim sage-green steel canopy edge beam + intermediate rafter ribs + angled tension struts
                        mb.add_box("sage_steel", (bx, face_y - inward_dir * 1.52, 4.10), (5.80, 0.07, 0.07))
                        for rx_rib in (-2.45, -1.22, 0.0, 1.22, 2.45):
                            mb.add_strut("sage_steel", (bx + rx_rib, face_y - inward_dir * 0.06, 4.80), (bx + rx_rib, face_y - inward_dir * 1.52, 4.10), 0.035)
                        for sx in (-2.32, 2.32):
                            mb.add_strut("sage_steel", (bx + sx, face_y - inward_dir * 0.10, 3.82), (bx + sx, face_y - inward_dir * 1.46, 4.12), 0.042)
                        # Signature Eastgate DOUBLE horizontal wavy steel bracket + sage-rimmed circular hanging blade sign!
                        br_x = bx - 2.32
                        for w_zbase in (3.54, 3.38):
                            for w_i in range(6):
                                wy0 = face_y - inward_dir * (0.18 + w_i * 0.21)
                                wy1 = face_y - inward_dir * (0.18 + (w_i + 1) * 0.21)
                                wz0 = w_zbase + (0.045 if w_i % 2 == 0 else -0.045)
                                wz1 = w_zbase + (-0.045 if w_i % 2 == 0 else 0.045)
                                mb.add_strut("sage_steel", (br_x, wy0, wz0), (br_x, wy1, wz1), 0.026)
                        for tie_d in (0.45, 0.92, 1.35):
                            mb.add_strut("sage_steel", (br_x, face_y - inward_dir * tie_d, 3.35), (br_x, face_y - inward_dir * tie_d, 3.57), 0.022)
                        mb.add_round_blade_sign(blade_mat, (br_x, face_y - inward_dir * 1.05, 2.94), radius=0.38, thickness=0.07, face_along_x=True)
                        # Smooth glowing SPHERICAL frosted glass globe sconce on dark pier collar (Ref crop_atrium_shops.png!)
                        mb.add_strut("sage_steel", (br_x, face_y - inward_dir * 0.14, 2.84), (br_x, face_y - inward_dir * 0.44, 2.84), 0.035)
                        mb.add_sphere("globe_lamp", (br_x, face_y - inward_dir * 0.52, 2.84), 0.16, u_segs=16, v_segs=10)

                    # Alternating Banded Terracotta Brick & Precast Stone Quoin Piers (Ref crop_atrium_shops.png!)
                    px = bx - 2.9
                    mb.add_box("dark_granite", (px, face_y, 0.22), (1.36, 1.54, 0.44), bevel=0.03)
                    mb.add_box("precast_stone", (px, face_y, 0.68), (1.32, 1.50, 0.48), bevel=0.03)
                    mb.add_box("terracotta_brick", (px, face_y, 2.90), (1.16, 1.34, 4.05))
                    # Alternating projecting precast stone quoin bands up each brick pier!
                    for qz in (1.38, 2.28, 3.18, 4.08):
                        mb.add_box("precast_stone", (px, face_y, qz), (1.26, 1.44, 0.34), bevel=0.025)
                    # Stepped multi-tier stone corbel capital
                    mb.add_box("precast_stone", (px, face_y - inward_dir * 0.14, 4.92), (1.38, 1.62, 0.30), bevel=0.03)
                    mb.add_box("precast_dark", (px, face_y - inward_dir * 0.26, 5.24), (1.54, 1.84, 0.36), bevel=0.03)

            # Outer corner piers
            end_x = x_side * 41.4
            for face_y in (y_atrium, y_street):
                mb.add_box("dark_granite", (end_x, face_y, 0.22), (1.42, 1.60, 0.44), bevel=0.03)
                mb.add_box("terracotta_brick", (end_x, face_y, 2.85), (1.26, 1.44, 4.85))
                for qz in (1.38, 2.28, 3.18, 4.08):
                    mb.add_box("precast_stone", (end_x, face_y, qz), (1.34, 1.52, 0.34), bevel=0.025)

        # Open North/South cross-arcade passage lining & illuminated ceiling coffers
        mb.add_box("precast_stone", (0.0, yc, 5.32), (10.8, 22.2, 0.36))
        for wx in (-5.12, 5.12):
            mb.add_box("terracotta_brick", (wx, yc, 2.65), (0.42, 21.4, 5.1))
            mb.add_box("dark_granite", (wx, yc, 0.24), (0.50, 21.6, 0.46))
        for ly in (y_sign * 13.0, y_sign * 19.0, y_sign * 25.0):
            mb.add_box("shop_light_strip", (0.0, ly, 5.08), (6.4, 0.32, 0.08))
            mb.add_ibeam("sage_steel", (-5.0, ly - 2.4, 4.92), (5.0, ly - 2.4, 4.92), 0.32, 0.18)

        # Ground-floor projecting sage-green steel podium canopy wrapping street facade (Ref ha_5.jpg!)
        y_canopy = y_sign * 31.35
        mb.add_box("dark_sage_canopy", (0.0, y_canopy, 4.65), (86.8, 3.2, 0.85), bevel=0.04)
        mb.add_box("brushed_steel", (0.0, y_sign * 32.98, 4.95), (86.9, 0.08, 0.14))
        mb.add_box("brushed_steel", (0.0, y_sign * 32.98, 4.30), (86.9, 0.08, 0.10))
        # Podium deck X-lattice precast parapet + miniature stone chimney-cap turrets (Ref ha_5.jpg!)
        y_podium_edge = y_sign * 31.95
        mb.add_box("precast_stone", (0.0, y_podium_edge, 6.08), (85.6, 0.26, 0.24))
        for px in range(-40, 41, 4):
            fx = float(px)
            mb.add_strut("precast_stone", (fx, y_podium_edge, 5.10), (fx + 4.0, y_podium_edge, 6.00), 0.16)
            mb.add_strut("precast_stone", (fx + 4.0, y_podium_edge, 5.10), (fx, y_podium_edge, 6.00), 0.16)
        for turret_x in (-38.0, -26.0, -14.0, 14.0, 26.0, 38.0):
            mb.add_box("precast_dark", (turret_x, y_sign * 32.1, 5.75), (1.35, 1.35, 1.35), bevel=0.04)
            mb.add_cylinder("precast_stone", (turret_x, y_sign * 32.1, 6.62), 0.62, 0.86, 0.44, segs=12)
            if abs(turret_x) in (14.0, 26.0):
                mb.add_cylinder("brushed_steel", (turret_x, y_sign * 31.4, 8.6), 0.045, 0.03, 6.4, segs=8)

        # Signature Flared Conical Woven-Steel Entrance Basket Sculptures above N/S portals & corners (Ref ha_5.jpg!)
        for bx, by in ((0.0, y_sign * 31.8), (-41.5, y_sign * 31.8), (41.5, y_sign * 31.8)):
            _add_flared_steel_basket_crown(mb, (bx, by, 5.15), r_bot=1.8, r_top=4.6, height=3.6, ribs=22)

        # Upper 7 office storeys structural core (recessed warm brick piers + dark office window strips)
        mb.add_box("office_glass", (0.0, yc, 17.8), (81.4, 19.6, 24.8))
        for bx_w in range(-40, 41, 2):
            mb.add_box("terracotta_brick", (float(bx_w), y_sign * 28.9, 17.8), (0.85, 0.55, 24.6))
        for fl in range(8):
            fz = 5.4 + fl * 3.54
            mb.add_box("precast_stone", (0.0, yc, fz), (82.4, 20.6, 0.42))


def _add_flared_steel_basket_crown(mb: HighDetailBatcher, base_center, r_bot: float, r_top: float, height: float, ribs: int = 22):
    """Eastgate's unmistakable flared woven-steel conical basket canopy above street portals (Ref ha_5.jpg!)."""
    cx, cy, cz = base_center
    # 3 concentric horizontal steel hoops
    for frac in (0.12, 0.55, 0.96):
        rad = r_bot + (r_top - r_bot) * frac
        mb.add_ring("brushed_steel", (cx, cy, cz + height * frac), rad, 0.045, segs=ribs)
    # Flared radial steel ribs + subtle diagonal crisscross weave
    for i in range(ribs):
        a0 = 2.0 * math.pi * i / ribs
        a1 = 2.0 * math.pi * ((i + 2) % ribs) / ribs
        p0 = (cx + math.cos(a0) * r_bot, cy + math.sin(a0) * r_bot, cz)
        p1 = (cx + math.cos(a0) * r_top, cy + math.sin(a0) * r_top, cz + height)
        p1_diag = (cx + math.cos(a1) * r_top, cy + math.sin(a1) * r_top, cz + height * 0.96)
        mb.add_strut("brushed_steel", p0, p1, 0.06)
        if i % 2 == 0:
            mb.add_strut("brushed_steel", p0, p1_diag, 0.035)


# ---------------------------------------------------------------------------
# 2. Exterior Biomimetic Toothed Overhangs, Quoin Corners, X-Towers & Chimneys
# ---------------------------------------------------------------------------

def build_exterior_biomimetic_facade(mb: HighDetailBatcher):
    """
    Reference ha_5.jpg + ha_0.jpg + ha_2.jpg section:
      - Deep cantilevered horizontal concrete sun-shading ledges studded with rhythmic
        protruding crenellated precast stone "teeth" & underside circular arch coffers.
      - Rusticated alternating stone quoin corner spines & perforated concrete end stair towers.
      - 4 full-height projecting double-column X-braced precast pier towers.
      - Vertical stacks of circular steel trellis rings wrapped in dense individual leaf-card vines.
      - Burnt red-terracotta sloped mansard roof + 32 banded 24-seg brick chimneys + sawtooth vents.
    """
    storey_h = 3.54
    z_base = 5.4
    num_storeys = 7
    tower_xs = (-33.0, -11.0, 11.0, 33.0)

    for y_sign in (-1.0, 1.0):
        y_face = y_sign * 29.4

        # A. Deep Cantilevered Horizontal Precast Overhangs + Rhythmic Protruding Crenellated Teeth (Ref ha_5.jpg!)
        for s in range(num_storeys + 1):
            sz = z_base + s * storey_h
            # Main deep cantilevered horizontal eyebrow slab (projects 1.55 m beyond brick wall!)
            mb.add_box("precast_stone", (0.0, y_face + y_sign * 0.72, sz + 0.18), (83.6, 1.68, 0.34), bevel=0.03)
            # Underside shadow beam / bracket lip
            mb.add_box("precast_dark", (0.0, y_face + y_sign * 0.55, sz - 0.14), (83.2, 1.15, 0.28))

            # Signature "PRICKLY" crenellated concrete teeth along outer overhang edge (Ref ha_5.jpg + ha_2.jpg!)
            tx_cur = -40.8
            while tx_cur <= 40.9:
                if not any(abs(tx_cur - tw) < 2.6 for tw in tower_xs):
                    # Stepped bracket tooth protruding outward and slightly upward
                    mb.add_box(
                        "precast_stone",
                        (tx_cur, y_face + y_sign * 1.48, sz + 0.36),
                        (0.36, 0.62, 0.48),
                        bevel=0.025,
                    )
                    # Underside sculpted arch corbel stub creating the scalloped shadow holes in ha_5.jpg!
                    if s < num_storeys:
                        mb.add_box(
                            "precast_dark",
                            (tx_cur, y_face + y_sign * 1.05, sz - 0.36),
                            (0.32, 0.72, 0.34),
                        )
                tx_cur += 1.05

            # Recessed mid-window stone transom & deep vertical masonry mullion stubs
            if s < num_storeys:
                mb.add_box("precast_stone", (0.0, y_face + y_sign * 0.25, sz + 1.92), (82.8, 0.55, 0.22))
                for mx in range(-40, 41, 2):
                    if not any(abs(mx - tw) < 2.6 for tw in tower_xs):
                        mb.add_box("precast_stone", (float(mx), y_face + y_sign * 0.42, sz + 1.77), (0.34, 0.88, 3.25))

        # B. Vertical Circular Steel Trellis Vine Columns (Ref ha_5.jpg!)
        vine_xs = (-38.2, -27.2, -21.8, -16.4, -5.4, 0.0, 5.4, 16.4, 21.8, 27.2, 38.2)
        for v_idx, vx in enumerate(vine_xs):
            vy = y_face + y_sign * 1.42
            # Vertical steel guide rod + stacked circular trellis rings
            mb.add_cylinder("sage_steel", (vx, vy, 17.8), 0.04, 0.04, 24.4, segs=8)
            for s in range(num_storeys):
                rz = z_base + s * storey_h + 1.65
                mb.add_ring("sage_steel", (vx, vy, rz), 0.38, 0.032, segs=12)
                # Delicate organic leaf-card vine sprig with subtle Harare bougainvillea blossoms!
                mb.add_foliage_sprig(
                    (vx, vy + y_sign * 0.08, rz),
                    radius=0.52,
                    leaf_count=34,
                    seed=7000 + v_idx * 31 + s * 7 + (0 if y_sign > 0 else 500),
                    with_blossom=(v_idx % 3 == 0),
                )

        # C. Four Iconic Projecting Full-Height Double-Depth X-Braced Pier Towers (Ref ha_5.jpg + ha_0.jpg!)
        for tw_x in tower_xs:
            ty = y_face + y_sign * 1.55
            # Left & right notched rusticated concrete jamb piers (Z: 0 .. 33.8 m)
            mb.add_box("precast_stone", (tw_x - 2.05, ty, 16.9), (0.72, 2.45, 33.8), bevel=0.04)
            mb.add_box("precast_stone", (tw_x + 2.05, ty, 16.9), (0.72, 2.45, 33.8), bevel=0.04)
            # Alternating projecting quoin blocks along the tower jamb edges (Ref ha_5.jpg!)
            for qz in range(6, 33, 1):
                if qz % 2 == 0:
                    mb.add_box("precast_stone", (tw_x - 2.32, ty + y_sign * 0.45, float(qz)), (0.45, 1.4, 0.55), bevel=0.025)
                    mb.add_box("precast_stone", (tw_x + 2.32, ty + y_sign * 0.45, float(qz)), (0.45, 1.4, 0.55), bevel=0.025)
            # Deep dark shadow/louver recess behind the X-lattice struts
            mb.add_box("dark_flue", (tw_x, ty - y_sign * 0.35, 17.0), (3.4, 0.85, 32.6))
            # Stacked 3D diagonal X-braced precast bays on every storey
            for s in range(num_storeys + 1):
                bz0 = 2.0 + s * storey_h
                bz1 = bz0 + storey_h - 0.32
                y_front = ty + y_sign * 0.92
                mb.add_box("precast_stone", (tw_x, y_front, bz0), (4.5, 0.62, 0.36), bevel=0.03)
                mb.add_strut("precast_stone", (tw_x - 1.75, y_front, bz0 + 0.18), (tw_x + 1.75, y_front, bz1), 0.36)
                mb.add_strut("precast_stone", (tw_x + 1.75, y_front, bz0 + 0.18), (tw_x - 1.75, y_front, bz1), 0.36)
                # Recessed center diamond boss
                mb.add_box("precast_dark", (tw_x, y_front - y_sign * 0.20, (bz0 + bz1) * 0.5), (0.65, 0.35, 0.65))
            # Stepped crenellated crown turrets + roof antenna mast (Ref ha_0.jpg!)
            mb.add_box("precast_stone", (tw_x, ty, 33.85), (4.9, 2.75, 0.80), bevel=0.04)
            for cx_c in (-1.75, -0.58, 0.58, 1.75):
                mb.add_box("precast_stone", (tw_x + cx_c, ty, 34.72), (0.78, 2.25, 0.98), bevel=0.03)
            if tw_x in (-11.0, 11.0):
                mb.add_cylinder("brushed_steel", (tw_x, ty, 37.8), 0.06, 0.03, 5.4, segs=8)

        # D. Burnt Red-Terracotta Sloped Mansard Roof Parapet Band (Ref ha_0.jpg!)
        yc_block = y_sign * 19.0
        mb.add_box("precast_dark", (0.0, yc_block, 30.4), (83.2, 21.4, 0.52))
        tilt_out = -0.42 * y_sign
        mb.add_box("terracotta_roof", (0.0, y_face + y_sign * 0.45, 31.45), (84.4, 2.15, 2.35), rot_euler=(tilt_out, 0.0, 0.0))
        mb.add_box("terracotta_roof", (0.0, y_sign * 8.4, 31.35), (83.8, 1.75, 2.05), rot_euler=(-tilt_out, 0.0, 0.0))
        for x_end in (-41.8, 41.8):
            mb.add_box("terracotta_roof", (x_end, yc_block, 31.35), (1.75, 21.8, 2.1))

        # E. 16 High-Detail Banded Terracotta-Brick Chimneys per Block (32 Total!) + Sawtooth Roof Prisms (Ref ha_0.jpg!)
        for ci in range(16):
            cx = -37.5 + ci * 5.0
            cy = y_sign * 19.0
            # Chamfered precast square pedestal base
            mb.add_box("precast_stone", (cx, cy, 31.45), (2.55, 2.55, 1.75), bevel=0.06)
            # Smooth 24-sided tapered terracotta-brick chimney stack (Z: 32.3 .. 36.95 m)
            mb.add_cylinder("terracotta_brick", (cx, cy, 34.62), 1.12, 0.90, 4.65, segs=24, smooth=True)
            # Two decorative horizontal precast concrete banding rings around the brick stack (Ref ha_5.jpg top right!)
            mb.add_cylinder("precast_stone", (cx, cy, 33.80), 1.12, 1.10, 0.24, segs=24, smooth=True)
            mb.add_cylinder("precast_stone", (cx, cy, 35.45), 1.03, 1.01, 0.24, segs=24, smooth=True)
            # Iconic wide mushroom-flared multi-tier precast concrete crown ring (Ref ha_0.jpg + ha_5.jpg!)
            mb.add_cylinder("precast_stone", (cx, cy, 37.12), 0.94, 1.38, 0.52, segs=24, smooth=True)
            mb.add_cylinder("precast_dark", (cx, cy, 37.54), 1.42, 1.36, 0.32, segs=24, smooth=True)
            mb.add_cylinder("dark_flue", (cx, cy, 37.64), 0.88, 0.88, 0.20, segs=18, smooth=True)

            # Sharp triangular sawtooth glazed roof ventilation prism between every pair of chimneys (Ref ha_0.jpg!)
            if ci < 15:
                vx = cx + 2.5
                # Sloped sage-metal roof face + angled clerestory glazed skylight face
                mb.add_box("sage_steel", (vx, cy - y_sign * 0.85, 33.15), (2.55, 3.6, 0.18), rot_euler=(-0.58 * y_sign, 0.0, 0.0))
                mb.add_box("office_glass", (vx, cy + y_sign * 1.15, 33.15), (2.40, 2.6, 0.14), rot_euler=(0.72 * y_sign, 0.0, 0.0))
                mb.add_box("precast_stone", (vx, cy, 31.85), (2.55, 4.2, 1.55))

    # F. East & West End Elevations: Rusticated Quoin Corner Spines, Recessed Balconies & Slotted Stair Cores (Ref ha_5.jpg!)
    for x_sign in (-1.0, 1.0):
        x_end = x_sign * 41.6
        for y_sign in (-1.0, 1.0):
            yc = y_sign * 19.0
            # Rusticated alternating stone quoin corner spines (the iconic "zipper" edges in ha_5.jpg!)
            for qy in (y_sign * 29.4, y_sign * 8.6):
                mb.add_box("precast_stone", (x_end + x_sign * 0.45, qy, 17.8), (1.35, 1.55, 25.0))
                for qz in range(6, 31, 1):
                    if qz % 2 == 0:
                        mb.add_box(
                            "precast_stone",
                            (x_end + x_sign * 0.92, qy + y_sign * 0.35, float(qz)),
                            (0.95, 1.75, 0.56),
                            bevel=0.03,
                        )
            # Perforated slotted concrete vertical stair tower in the center of each end block (Ref ha_5.jpg right!)
            mb.add_box("dark_flue", (x_end + x_sign * 0.35, yc, 17.8), (1.4, 4.2, 24.8))
            mb.add_box("precast_stone", (x_end + x_sign * 0.85, yc - 2.1, 17.8), (1.2, 0.85, 25.2))
            mb.add_box("precast_stone", (x_end + x_sign * 0.85, yc + 2.1, 17.8), (1.2, 0.85, 25.2))
            for slot_z in range(6, 31, 1):
                mb.add_box("precast_stone", (x_end + x_sign * 1.15, yc, float(slot_z) + 0.25), (0.65, 4.2, 0.44), bevel=0.025)
            # Recessed end balconies with toothed stone parapets & lush balcony greenery
            for s in range(num_storeys):
                sz = z_base + s * storey_h
                mb.add_box("precast_stone", (x_end + x_sign * 0.65, yc, sz + 0.18), (1.45, 21.4, 0.36), bevel=0.03)
                mb.add_box("precast_stone", (x_end + x_sign * 1.05, yc - 6.2, sz + 0.72), (0.32, 6.2, 0.92))
                mb.add_box("precast_stone", (x_end + x_sign * 1.05, yc + 6.2, sz + 0.72), (0.32, 6.2, 0.92))
                if s % 2 == 0:
                    mb.add_foliage_sprig((x_end + x_sign * 0.75, yc - 6.0, sz + 1.25), 0.75, 24, 9000 + s * 19 + int(x_sign * 10 + y_sign * 3))

        # Grand East & West Open Atrium Entrance Portal Steel Arch Header + Gold "EASTGATE" Fascia
        mb.add_ibeam("sage_steel", (x_end + x_sign * 0.35, -8.2, 8.8), (x_end + x_sign * 0.35, 8.2, 8.8), 0.72, 0.42)
        mb.add_box("dark_sage_canopy", (x_end + x_sign * 0.55, 0.0, 8.8), (0.85, 16.4, 0.78))
        mb.add_box("signage_gold", (x_end + x_sign * 1.00, 0.0, 8.8), (0.10, 10.6, 0.48))


# ---------------------------------------------------------------------------
# 3. Walkable High-Detail Glass Atrium Interior (Ref Photo 2!)
# ---------------------------------------------------------------------------

def build_walkable_glass_atrium(mb: HighDetailBatcher):
    """
    Reference Photo 2 (`Zimbabwe_Harare_Eastgate_Shopping_Mall.jpg`):
      - Stepped corbelled concrete upper atrium balconies with X-lattice parapets (Levels 2..7).
      - Central mint-sage elevator tower with horizontal panel seams, steel collars, glazed lift shafts.
      - Suspended sage-green bolted steel I-beam skybridges with dense 0.18 m vertical picket railings,
        ribbed translucent glass-block underside grids, and vertical tension hanger rods.
      - Open steel staircases with dense vertical pickets, terracotta carpeted treads + stainless
        steel nosings, dark granite plinth bases, and upper landing support columns.
      - High overhead sage-green steel spaceframe V-trusses & translucent double-pitch skylight glass.
      - Polished dark-granite reflection fountain basins, terracotta bowls, fluted concrete planters,
        and delicate multi-branch leaf-card indoor ficus trees (ZERO sphere/cone trees!).
    """
    storey_h = 3.54

    # 1. Stepped Corbelled Precast Concrete Upper Atrium Balconies (Levels 2..7, including Z=5.4 mezzanine!)
    for y_sign in (-1.0, 1.0):
        y_edge = y_sign * 7.6
        for s in range(0, 7):
            bz = 5.4 + s * storey_h
            mb.add_box("precast_stone", (0.0, y_edge, bz), (82.2, 1.90, 0.38), bevel=0.03)
            parapet_y = y_edge - y_sign * 0.80
            mb.add_box("precast_stone", (0.0, parapet_y, bz + 1.06), (82.2, 0.28, 0.22), bevel=0.025)
            mb.add_box("precast_dark", (0.0, parapet_y, bz + 0.22), (82.2, 0.24, 0.16))
            for bx in range(-38, 40, 4):
                mb.add_box("precast_stone", (float(bx), parapet_y, bz + 0.64), (0.30, 0.28, 0.96), bevel=0.02)
                mb.add_strut("precast_dark", (float(bx) + 0.28, parapet_y, bz + 0.24), (float(bx) + 3.72, parapet_y, bz + 0.98), 0.15)
                mb.add_strut("precast_dark", (float(bx) + 3.72, parapet_y, bz + 0.24), (float(bx) + 0.28, parapet_y, bz + 0.98), 0.15)
                # Sculpted 2-step concrete corbel brackets every 6 m (Ref Photo 2 right!)
                if bx % 8 == 0:
                    mb.add_box("precast_stone", (float(bx), y_edge - y_sign * 0.18, bz - 0.38), (0.72, 1.55, 0.42), bevel=0.025)
                    mb.add_box("precast_dark", (float(bx), y_edge + y_sign * 0.10, bz - 0.72), (0.62, 1.05, 0.36), bevel=0.025)

    # 2. Central Signature Mint-Sage Vertical Elevator / Lift Shaft Tower (Ref Photo 2 center!)
    mb.add_box("dark_granite", (0.0, 0.0, 0.28), (4.45, 3.85, 0.32), bevel=0.03)
    mb.add_box("mint_lift_steel", (0.0, 0.0, 15.0), (3.80, 3.20, 29.4))
    # Corner sage-green steel I-beam guide columns + bolted floor collar rings + dark panel seam lines
    for cx in (-1.94, 1.94):
        for cy in (-1.64, 1.64):
            mb.add_box("sage_steel", (cx, cy, 15.0), (0.32, 0.32, 29.8), bevel=0.02)
    for lz in range(4, 30, 3):
        fz = float(lz)
        mb.add_box("sage_steel", (0.0, 0.0, fz), (4.16, 3.56, 0.20))
        # Recessed elevator inspection hatches & glazed panoramic lift car strips
        for sy in (-1.63, 1.63):
            mb.add_box("office_glass", (0.0, sy, fz - 1.45), (2.15, 0.08, 1.95))
            mb.add_box("sage_steel", (0.0, sy, fz - 1.45), (0.08, 0.10, 2.00))
        for sx in (-1.93, 1.93):
            mb.add_box("brushed_steel", (sx, 0.0, fz - 0.45), (0.06, 0.55, 0.18))  # floor indicator plaque
    # Ground-floor brushed elevator doors (East & West portals)
    for lx in (-1.94, 1.94):
        mb.add_box("dark_granite", (lx, 0.0, 1.55), (0.14, 2.05, 2.65))
        mb.add_box("brushed_steel", (lx + (0.04 if lx > 0 else -0.04), -0.46, 1.48), (0.05, 0.88, 2.38))
        mb.add_box("brushed_steel", (lx + (0.04 if lx > 0 else -0.04), 0.46, 1.48), (0.05, 0.88, 2.38))

    # 3. Suspended Sage-Green Bolted Steel I-Beam Skybridges (Ref Photo 2 overhead!)
    bridge_xs = (-28.0, -13.0, 13.0, 28.0)
    bridge_zs = (9.0, 16.0, 23.0)
    for bx in bridge_xs:
        # High-tension steel suspension rods with turnbuckle sleeves from roof trusses
        for side_x in (-1.38, 1.38):
            for hy in (-4.8, 0.0, 4.8):
                mb.add_cylinder("sage_steel", (bx + side_x, hy, 19.25), 0.045, 0.045, 20.5, segs=8)
                mb.add_cylinder("brushed_steel", (bx + side_x, hy, 10.6), 0.075, 0.075, 0.45, segs=8)
        for bz in bridge_zs:
            # Real 3-piece steel I-beam side girders
            mb.add_ibeam("sage_steel", (bx - 1.38, -7.8, bz), (bx - 1.38, 7.8, bz), 0.44, 0.24)
            mb.add_ibeam("sage_steel", (bx + 1.38, -7.8, bz), (bx + 1.38, 7.8, bz), 0.44, 0.24)
            # Translucent ribbed glass-block skybridge deck + dense gridded steel purlins underneath (Ref Photo 2!)
            mb.add_box("skylight_glass", (bx, 0.0, bz + 0.06), (2.48, 15.6, 0.12))
            for gx in (-0.8, 0.0, 0.8):
                mb.add_box("sage_steel", (bx + gx, 0.0, bz - 0.12), (0.08, 15.6, 0.14))
            for ry in range(-15, 16, 1):
                mb.add_box("sage_steel", (bx, ry * 0.5, bz - 0.12), (2.68, 0.07, 0.14))
            # Dense vertical picket railings (every 0.35 m) + tubular top handrails
            for side_x in (-1.34, 1.34):
                mb.add_cylinder("sage_steel", (bx + side_x, 0.0, bz + 1.18), 0.045, 0.045, 15.6, segs=8, rot_euler=(math.pi * 0.5, 0.0, 0.0))
                mb.add_box("sage_steel", (bx + side_x, 0.0, bz + 0.96), (0.06, 15.6, 0.05))
                mb.add_box("sage_steel", (bx + side_x, 0.0, bz + 0.28), (0.06, 15.6, 0.05))
                py = -7.5
                while py <= 7.55:
                    mb.add_box("sage_steel", (bx + side_x, py, bz + 0.62), (0.045, 0.045, 0.72))
                    py += 0.38

    # 4. Two Open Sage-Green Steel Atrium Staircases (Ref Photo 2 left foreground!)
    for sx in (-20.0, 20.0):
        st_y = 4.95
        # Polished black granite entry plinth + upper steel mezzanine bridge landing
        mb.add_box("dark_granite", (sx - 4.3, st_y, 0.22), (2.4, 2.35, 0.20), bevel=0.03)
        mb.add_box("sage_steel", (sx + 3.25, st_y, 5.28), (2.8, 2.55, 0.28))
        mb.add_box("sage_steel", (sx + 3.25, st_y + 1.95, 5.28), (2.6, 1.9, 0.26))  # link to Level 2 balcony
        for cy in (st_y - 1.12, st_y + 1.12):
            mb.add_cylinder("sage_steel", (sx + 4.1, cy, 2.70), 0.12, 0.12, 5.15, segs=14)
            mb.add_box("dark_granite", (sx + 4.1, cy, 0.28), (0.38, 0.38, 0.30))
            # Heavy steel stringers + tubular slanted handrails + bottom rail
            mb.add_ibeam("sage_steel", (sx - 3.6, cy, 0.32), (sx + 2.1, cy, 5.28), 0.34, 0.16)
            mb.add_strut("sage_steel", (sx - 3.6, cy, 1.38), (sx + 2.1, cy, 6.34), 0.075)
            mb.add_strut("sage_steel", (sx - 3.6, cy, 0.60), (sx + 2.1, cy, 5.56), 0.05)
        # 16 detailed terracotta-carpeted stair treads with brushed aluminum safety nosings + dense pickets!
        for step in range(16):
            t = (step + 0.5) / 16.0
            tx = (sx - 3.5) + t * 5.45
            tz = 0.32 + t * 4.88
            mb.add_box("terracotta_accent", (tx, st_y, tz), (0.36, 2.02, 0.08))
            mb.add_box("brushed_steel", (tx - 0.16, st_y, tz + 0.03), (0.045, 2.04, 0.035))  # metal nosing
            for cy in (st_y - 1.05, st_y + 1.05):
                mb.add_box("sage_steel", (tx, cy, tz + 0.54), (0.04, 0.04, 0.96))

    # 5. Overhead Sage-Green Steel Spaceframe V-Trusses & Translucent Skylight Canopy (Ref Photo 2 top!)
    mb.add_box("skylight_glass", (0.0, -4.15, 30.35), (84.2, 8.6, 0.12), rot_euler=(-0.18, 0.0, 0.0))
    mb.add_box("skylight_glass", (0.0, 4.15, 30.35), (84.2, 8.6, 0.12), rot_euler=(0.18, 0.0, 0.0))
    mb.add_ibeam("sage_steel", (-42.1, 0.0, 31.15), (42.1, 0.0, 31.15), 0.48, 0.28)
    for py in (-6.2, -3.1, 3.1, 6.2):
        pz = 31.1 - abs(py) * 0.18
        mb.add_ibeam("sage_steel", (-42.0, py, pz), (42.0, py, pz), 0.26, 0.16)
    for tx in range(-42, 43, 6):
        fx = float(tx)
        mb.add_ibeam("sage_steel", (fx, -8.1, 28.75), (fx, 8.1, 28.75), 0.36, 0.22)
        mb.add_strut("sage_steel", (fx, -8.0, 29.6), (fx, 0.0, 31.12), 0.22)
        mb.add_strut("sage_steel", (fx, 8.0, 29.6), (fx, 0.0, 31.12), 0.22)
        # Diagonal V-web lattice struts + gusset plates
        for dy in (-6.0, -3.0, 0.0, 3.0, 6.0):
            mb.add_strut("sage_steel", (fx, dy, 28.75), (fx, dy + 1.5 if dy < 0 else dy - 1.5, 30.25), 0.13)
        # Knee braces tying overhead trusses down to concrete atrium piers (Ref Photo 2!)
        mb.add_strut("sage_steel", (fx, -7.8, 26.8), (fx, -5.6, 28.75), 0.18)
        mb.add_strut("sage_steel", (fx, 7.8, 26.8), (fx, 5.6, 28.75), 0.18)

    # 6. Ground Concourse Furniture: Polished Black Granite Fountains, Terracotta Bowls & Airy Leaf-Card Ficus Trees!
    for f_idx, fx in enumerate((-31.0, -10.0, 10.0, 31.0)):
        # Stepped dark polished granite basin walls + beveled coping + recessed water
        mb.add_box("dark_granite", (fx, -0.6, 0.24), (4.85, 3.05, 0.22), bevel=0.03)
        mb.add_box("dark_granite", (fx, -0.6, 0.56), (4.55, 2.75, 0.56), bevel=0.03)
        mb.add_box("water", (fx, -0.6, 0.78), (3.95, 2.15, 0.08))
        # Central bronze water bubbler nozzle
        mb.add_cylinder("signage_gold", (fx, -0.6, 0.92), 0.08, 0.05, 0.35, segs=12)
        # Wide terracotta clay bowl planters with organic individual leaf-card shrubs
        for p_idx, px in enumerate((-1.95, 1.95)):
            mb.add_cylinder("terracotta_accent", (fx + px, -0.6, 1.02), 0.30, 0.48, 0.38, segs=20, smooth=True)
            mb.add_cylinder("terracotta_accent", (fx + px, -0.6, 1.22), 0.50, 0.48, 0.07, segs=20, smooth=True)
            mb.add_foliage_sprig((fx + px, -0.6, 1.46), radius=0.46, leaf_count=55, seed=3100 + f_idx * 40 + p_idx * 17)

    # Fluted precast circular concrete planters with delicate multi-branch indoor ficus trees (Ref Photo 2!)
    for t_idx, px in enumerate((-36.0, -24.0, -6.5, 6.5, 24.0, 36.0)):
        py = 1.65 if px < 0 else -1.65
        # Fluted segmented concrete planter drum + rim collar + dark soil bed
        mb.add_cylinder("precast_stone", (px, py, 0.56), 0.54, 0.58, 0.84, segs=16, smooth=False)
        mb.add_cylinder("precast_dark", (px, py, 0.99), 0.60, 0.60, 0.07, segs=16, smooth=False)
        mb.add_cylinder("bark_wood", (px, py, 0.95), 0.52, 0.52, 0.06, segs=14)
        # Base low fern/foliage tuft at soil level (Ref Photo 2!)
        mb.add_foliage_sprig((px, py, 1.12), radius=0.45, leaf_count=40, seed=4100 + t_idx * 13)
        # Slender curved natural trunk + multi-fork branching limbs + hundreds of tiny individual leaf cards!
        trunk_top = (px + 0.07, py - 0.05, 2.35)
        mb.add_strut("bark_wood", (px, py, 0.94), (px + 0.04, py - 0.02, 1.65), 0.095)
        mb.add_strut("bark_wood", (px + 0.04, py - 0.02, 1.65), trunk_top, 0.072)
        limb_specs = [
            ((-0.72, 0.52, 0.95), 0.68),
            ((0.76, -0.44, 1.05), 0.72),
            ((0.18, 0.74, 1.28), 0.66),
            ((-0.42, -0.68, 1.38), 0.64),
            ((0.08, 0.06, 1.72), 0.68),
            ((-0.58, 0.14, 1.55), 0.54),
            ((0.52, 0.36, 1.52), 0.56),
        ]
        for l_i, ((dx, dy, dz), rad) in enumerate(limb_specs):
            end_pt = (trunk_top[0] + dx, trunk_top[1] + dy, trunk_top[2] + dz)
            mid_pt = (trunk_top[0] + dx * 0.52, trunk_top[1] + dy * 0.52, trunk_top[2] + dz * 0.45)
            mb.add_strut("bark_wood", trunk_top, mid_pt, 0.044)
            mb.add_strut("bark_wood", mid_pt, end_pt, 0.026)
            mb.add_foliage_sprig(end_pt, radius=rad, leaf_count=62, seed=5200 + t_idx * 97 + l_i * 19)

    # Slatted sage-green cylindrical waste bins & timber/steel concourse benches (Ref Photo 2!)
    for bx in (-33.0, -15.0, 15.0, 33.0):
        # Slatted cylindrical bin (vertical slats around base & rim ring)
        mb.add_cylinder("dark_flue", (bx, -5.6, 0.56), 0.24, 0.26, 0.80, segs=12)
        mb.add_ring("sage_steel", (bx, -5.6, 0.94), 0.29, 0.035, segs=14)
        mb.add_ring("sage_steel", (bx, -5.6, 0.22), 0.27, 0.035, segs=14)
        for sl in range(12):
            ang = 2.0 * math.pi * sl / 12
            mb.add_box("sage_steel", (bx + math.cos(ang) * 0.28, -5.6 + math.sin(ang) * 0.28, 0.58), (0.045, 0.03, 0.76), rot_euler=(0.0, 0.0, ang))
        # Slatted hardwood & dark-granite public concourse bench
        for slat_y in (5.42, 5.56, 5.70, 5.84):
            mb.add_box("shop_wood_counter", (bx + 2.6, slat_y, 0.47), (2.15, 0.11, 0.045))
        mb.add_box("dark_granite", (bx + 1.82, 5.63, 0.29), (0.16, 0.56, 0.32), bevel=0.02)
        mb.add_box("dark_granite", (bx + 3.38, 5.63, 0.29), (0.16, 0.56, 0.32), bevel=0.02)


def _split_large_mesh_by_x(obj, num_slices: int):
    """Split a large static architectural mesh cleanly into spatial X-slices so every modular GLB stays < 3 MB."""
    mesh = obj.data
    mat = mesh.materials[0] if len(mesh.materials) > 0 else None
    bm_src = bmesh.new()
    bm_src.from_mesh(mesh)
    bm_src.faces.ensure_lookup_table()
    xs = [f.calc_center_median().x for f in bm_src.faces]
    lo, hi = min(xs), max(xs)
    span = max(1e-4, hi - lo)
    uv_src = bm_src.loops.layers.uv.active

    out_objs = []
    buckets = [[] for _ in range(num_slices)]
    for f, fx in zip(bm_src.faces, xs):
        bi = min(num_slices - 1, max(0, int((fx - lo) / span * num_slices)))
        buckets[bi].append(f)

    parent = obj.parent
    base_name = obj.name
    for bi, faces in enumerate(buckets):
        if not faces:
            continue
        bm_dst = bmesh.new()
        uv_dst = bm_dst.loops.layers.uv.verify()
        vmap = {}
        for f in faces:
            new_vs = []
            for v in f.verts:
                nv = vmap.get(v.index)
                if nv is None:
                    nv = bm_dst.verts.new(v.co)
                    vmap[v.index] = nv
                new_vs.append(nv)
            try:
                nf = bm_dst.faces.new(new_vs)
                nf.smooth = f.smooth
                if uv_src is not None:
                    for lp_s, lp_d in zip(f.loops, nf.loops):
                        lp_d[uv_dst].uv = lp_s[uv_src].uv
            except ValueError:
                pass
        m_dst = bpy.data.meshes.new(f"{base_name}_s{bi}")
        bm_dst.to_mesh(m_dst)
        bm_dst.free()
        if mat is not None:
            m_dst.materials.append(mat)
        o_dst = bpy.data.objects.new(f"{base_name}_s{bi}", m_dst)
        bpy.context.collection.objects.link(o_dst)
        o_dst.parent = parent
        out_objs.append(o_dst)

    bm_src.free()
    bpy.data.objects.remove(obj, do_unlink=True)
    bpy.data.meshes.remove(mesh, do_unlink=True)
    return out_objs


def _export_modular_glbs(root, parts_dir: str, max_tris_per_part: int = 24000):
    """Export all Eastgate meshes into deterministic <= 2.9 MB modular GLB parts (zero triangle or texture loss!)."""
    os.makedirs(parts_dir, exist_ok=True)
    for old in os.listdir(parts_dir):
        if old.endswith(".glb"):
            os.remove(os.path.join(parts_dir, old))

    # Split oversized material meshes into spatial X-slices (exact same materials & UVs)
    children = [o for o in list(root.children) if o.type == "MESH"]
    split_objs = []
    for o in children:
        o.data.calc_loop_triangles()
        ntris = len(o.data.loop_triangles)
        if ntris > max_tris_per_part:
            slices = max(2, math.ceil(ntris / float(max_tris_per_part)))
            split_objs.extend(_split_large_mesh_by_x(o, slices))
        else:
            split_objs.append(o)

    # Sort deterministically by (triangle count desc, name) and greedy bin-pack into parts
    items = []
    for o in split_objs:
        o.data.calc_loop_triangles()
        ntris = len(o.data.loop_triangles)
        # Estimate weight including embedded textures (terrazzo/stone/brick/concrete ~0.4-0.9MB)
        has_tex = any(
            n.type == "TEX_IMAGE"
            for m in o.data.materials if m and m.use_nodes
            for n in m.node_tree.nodes
        )
        weight = ntris + (8500 if has_tex else 0)
        items.append((weight, ntris, o.name, o))
    items.sort(key=lambda x: (-x[0], x[2]))

    bins = []  # list of [weight_sum, [objs]]
    cap = 26500
    for weight, ntris, name, o in items:
        placed = False
        for b in bins:
            if b[0] + weight <= cap:
                b[0] += weight
                b[1].append(o)
                placed = True
                break
        if not placed:
            bins.append([weight, [o]])

    exported = []
    for idx, (_, objs) in enumerate(bins, start=1):
        bpy.ops.object.select_all(action="DESELECT")
        for o in objs:
            o.select_set(True)
        part_name = f"eastgate_part_{idx:02d}.glb"
        part_path = os.path.join(parts_dir, part_name)
        bpy.ops.export_scene.gltf(
            filepath=part_path,
            export_format="GLB",
            use_selection=True,
            export_yup=True,
            export_apply=True,
            export_texcoords=True,
            export_normals=True,
            export_materials="EXPORT",
            export_image_format="JPEG",
            export_jpeg_quality=82,
        )
        kb = os.path.getsize(part_path) / 1024.0
        ptris = sum(len(o.data.loop_triangles) for o in objs)
        exported.append((part_name, kb, ptris, len(objs)))
        print(f"[BLDG-01-HQ] Part {part_name}: {kb:.1f} KB, {ptris} tris, {len(objs)} meshes")
    return exported


def main():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    mats = build_materials()

    root = bpy.data.objects.new("EastgateCentre_BLDG01_HQ", None)
    bpy.context.collection.objects.link(root)

    mb = HighDetailBatcher(mats)
    build_podium_and_ground_retail(mb)
    build_exterior_biomimetic_facade(mb)
    build_walkable_glass_atrium(mb)
    total_tris = mb.finalize_to_scene(root)

    bpy.ops.file.pack_all()
    parts_dir = os.path.join(os.path.dirname(OUT_GLB), "parts")
    exported = _export_modular_glbs(root, parts_dir)
    max_kb = max(x[1] for x in exported)
    tot_kb = sum(x[1] for x in exported)
    print(f"[BLDG-01-HQ] Exported {len(exported)} modular parts into {parts_dir} (total {tot_kb:.1f} KB, max part {max_kb:.1f} KB, {total_tris} triangles)")

    if "--render-preview" in sys.argv:
        idx = sys.argv.index("--render-preview")
        out_dir = sys.argv[idx + 1] if idx + 1 < len(sys.argv) else "/tmp/eastgate_hq_preview"
        _render_cycles_previews(out_dir)


def _render_cycles_previews(out_dir: str):
    """Render 3 high-res 1280x720 Cycles AgX shots matched to real Harare reference angles."""
    os.makedirs(out_dir, exist_ok=True)
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_denoising = True
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.image_settings.file_format = "PNG"
    scene.view_settings.view_transform = "AgX"

    # Golden late-afternoon Harare Highveld sky (matches ha_5.jpg rich warm contrast!)
    world = bpy.data.worlds.new("HarareSkyHQ")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_elevation = math.radians(28.0)
    sky.sun_rotation = math.radians(48.0)
    sky.altitude = 1490.0
    bg.inputs["Strength"].default_value = 0.58
    wout = nt.nodes.new("ShaderNodeOutputWorld")
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], wout.inputs["Surface"])

    # Textured Harare asphalt & perimeter sidewalk ground for street shots
    bpy.ops.mesh.primitive_plane_add(size=360.0, location=(0.0, 0.0, -0.02))
    gnd = bpy.context.active_object
    asph = _load_pbr_tex(["assets/textures/pbr/asphalt_harare/albedo.jpg", "assets/textures/pbr_cc0/asphalt_diff.jpg"], "sRGB", 512)
    gmat = _make_pbr_mat("mat_preview_asphalt", base_color=(0.18, 0.18, 0.19, 1.0), roughness=0.88, albedo_img=asph, uv_scale=18.0)
    gnd.data.materials.append(gmat)

    # Warm interior atrium fill lights + bright dedicated retail interior lights inside ground stores!
    for lx in (-30.0, -15.0, 0.0, 15.0, 30.0):
        ldata = bpy.data.lights.new(f"AtriumLight_{lx}", type="POINT")
        ldata.energy = 1600.0
        ldata.color = (1.0, 0.92, 0.78)
        ldata.shadow_soft_size = 1.4
        lobj = bpy.data.objects.new(f"AtriumLight_{lx}", ldata)
        lobj.location = (lx, 0.0, 6.2)
        bpy.context.collection.objects.link(lobj)

    for sy in (-10.6, 10.6, -28.0, 28.0):
        for sx in (-31.7, -20.1, -14.3, -8.5, 8.5, 14.3, 20.1, 31.7):
            sdata = bpy.data.lights.new(f"ShopLight_{sx}_{sy}", type="POINT")
            sdata.energy = 420.0
            sdata.color = (1.0, 0.93, 0.80)
            sdata.shadow_soft_size = 0.7
            sobj = bpy.data.objects.new(f"ShopLight_{sx}_{sy}", sdata)
            sobj.location = (sx, sy, 3.6)
            bpy.context.collection.objects.link(sobj)

    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    scene.camera = cam_obj

    # Matched angles: atrium arcade shops + walk-in store interior + street shopfronts!
    shots = [
        ("01_atrium_stores_arcade.png", (-28.5, -2.5, 1.9), (-8.0, -9.8, 2.5), 30.0),
        ("02_walkin_store_interior.png", (-14.3, 4.1, 1.75), (-14.3, 12.8, 1.65), 24.0),
        ("03_street_shopfronts_podium.png", (30.0, -44.0, 2.2), (14.0, -29.0, 2.6), 32.0),
    ]
    for fname, loc, target, lens in shots:
        cam_obj.location = Vector(loc)
        cam_data.lens = lens
        direction = Vector(target) - Vector(loc)
        cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
        scene.render.filepath = os.path.join(out_dir, fname)
        bpy.ops.render.render(write_still=True)
        print(f"[BLDG-01-HQ] RENDERED {scene.render.filepath}")


if __name__ == "__main__":
    main()
