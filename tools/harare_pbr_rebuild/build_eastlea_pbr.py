"""Reference-locked, 1:1 meter-scale, walkable-interior PBR builder for Eastlea & Milton Park landmarks.

Exports (STRICTLY LOCAL):
1. /working_dir/c_3751b31ea6c1fd78/rebuild_staging/assets/blender/eastlea_milton_park/harare_sports_club_pavilion.glb
2. /working_dir/c_3751b31ea6c1fd78/rebuild_staging/assets/blender/eastlea_milton_park/parirenyatwa_canopy.glb

Also renders exterior + cutaway interior preview PNGs for visual inspection.
"""

import io
import json
import math
import os
import struct
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from harare_pbr_kit import (
    ArchitecturalBuilder,
    height_to_normal,
    make_material_library,
    png_bytes,
)

OUT_DIR = "/working_dir/c_3751b31ea6c1fd78/rebuild_staging/assets/blender/eastlea_milton_park"
PREVIEW_DIR = "/working_dir/c_3751b31ea6c1fd78/rebuild_staging/previews"
PAVILION_GLB = os.path.join(OUT_DIR, "harare_sports_club_pavilion.glb")
PARIRENYATWA_GLB = os.path.join(OUT_DIR, "parirenyatwa_canopy.glb")

FONT_SANS_BOLD = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"
FONT_SERIF = "/usr/share/fonts/truetype/liberation/LiberationSerif-Regular.ttf"


def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def load_font(path: str, size: int):
    for candidate in (path, FONT_SANS_BOLD, FONT_SERIF):
        if os.path.exists(candidate):
            try:
                return ImageFont.truetype(candidate, size)
            except Exception:
                pass
    return ImageFont.load_default()


# ==============================================================================
# OUTWARD-NORMAL SAFE GEOMETRY HELPERS (ZERO INVERTED NORMALS)
# ==============================================================================
def add_cyl(b: ArchitecturalBuilder, mat: str, cx: float, y0: float, cz: float,
            r_bot: float, r_top: float, height: float, segs: int = 12, uv_scale: float = 0.4,
            cap_top: bool = True, cap_bot: bool = False):
    """Outward-normal verified cylinder (fixes inverted side-wall winding in base kit)."""
    y1 = y0 + height
    for i in range(segs):
        a0 = -2.0 * math.pi * i / segs
        a1 = -2.0 * math.pi * (i + 1) / segs
        p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
        p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
        p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
        p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
        b.add_quad(mat, p0, p1, p2, p3, uv_scale)
    if cap_top and r_top > 1e-4:
        pos, norm, uv, idx = b._b(mat)
        c_idx = len(pos)
        pos.append(np.array([cx, y1, cz]))
        norm.append(np.array([0.0, 1.0, 0.0]))
        uv.append((0.5, 0.5))
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            pos.append(np.array([cx + r_top * math.cos(a), y1, cz + r_top * math.sin(a)]))
            norm.append(np.array([0.0, 1.0, 0.0]))
            uv.append((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
        for i in range(segs):
            idx.extend([c_idx, c_idx + 1 + (i + 1) % segs, c_idx + 1 + i])
    if cap_bot and r_bot > 1e-4:
        pos, norm, uv, idx = b._b(mat)
        c_idx = len(pos)
        pos.append(np.array([cx, y0, cz]))
        norm.append(np.array([0.0, -1.0, 0.0]))
        uv.append((0.5, 0.5))
        for i in range(segs):
            a = 2.0 * math.pi * i / segs
            pos.append(np.array([cx + r_bot * math.cos(a), y0, cz + r_bot * math.sin(a)]))
            norm.append(np.array([0.0, -1.0, 0.0]))
            uv.append((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
        for i in range(segs):
            idx.extend([c_idx, c_idx + 1 + i, c_idx + 1 + (i + 1) % segs])


def add_beam(b: ArchitecturalBuilder, mat: str, p0, p1, radius: float, segs: int = 8, uv_scale: float = 0.4):
    """Outward-normal verified cylindrical strut between 3D points p0 and p1."""
    a = np.array(p0, dtype=float)
    c = np.array(p1, dtype=float)
    axis = c - a
    length = np.linalg.norm(axis)
    if length < 1e-6:
        return
    u = axis / length
    ref = np.array([0.0, 1.0, 0.0]) if abs(u[1]) < 0.92 else np.array([1.0, 0.0, 0.0])
    v = np.cross(u, ref)
    v /= np.linalg.norm(v)
    w = np.cross(u, v)
    ring0, ring1 = [], []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        off = radius * (math.cos(ang) * v + math.sin(ang) * w)
        ring0.append(a + off)
        ring1.append(c + off)
    for i in range(segs):
        j = (i + 1) % segs
        b.add_quad(mat, ring0[i], ring0[j], ring1[j], ring1[i], uv_scale)


def add_upright_quad(b: ArchitecturalBuilder, mat: str, p0, p1, p2, p3):
    """Quad with upright glTF UVs: p0=bottom-left, p1=bottom-right, p2=top-right, p3=top-left."""
    pos, norm, uv, idx = b._b(mat)
    v0, v1, v2, v3 = [np.array(p, float) for p in (p0, p1, p2, p3)]
    n = np.cross(v1 - v0, v3 - v0)
    ln = np.linalg.norm(n)
    if ln < 1e-8:
        return
    n /= ln
    base = len(pos)
    pos.extend([v0, v1, v2, v3])
    norm.extend([n, n, n, n])
    uv.extend([(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)])
    idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])


def add_sloped_slab(b: ArchitecturalBuilder, mat: str, p0, p1, p2, p3, thickness: float, uv_scale: float = 0.28):
    """Solid 3D sloped roof/canopy slab with strictly outward normals on all 6 faces."""
    v0, v1, v2, v3 = [np.array(p, float) for p in (p0, p1, p2, p3)]
    n = np.cross(v1 - v0, v3 - v0)
    ln = np.linalg.norm(n)
    if ln < 1e-8:
        return
    n /= ln
    if n[1] < 0:
        v0, v1, v2, v3 = v0, v3, v2, v1
        n = -n
    off = -n * thickness
    b0, b1, b2, b3 = v0 + off, v1 + off, v2 + off, v3 + off
    b.add_quad(mat, v0, v1, v2, v3, uv_scale)
    b.add_quad(mat, b0, b3, b2, b1, uv_scale)
    b.add_quad(mat, b0, b1, v1, v0, uv_scale)
    b.add_quad(mat, b1, b2, v2, v1, uv_scale)
    b.add_quad(mat, b2, b3, v3, v2, uv_scale)
    b.add_quad(mat, b3, b0, v0, v3, uv_scale)


def add_wall_x(b: ArchitecturalBuilder, mat: str, x0: float, x1: float, y0: float, y1: float,
               cz: float, thick: float, openings=None, uv_scale: float = 0.30, dado_y: float = None):
    """Build a solid 3D wall along X with rectangular cutouts [(ox0, ox1, oy0, oy1), ...].
    When dado_y is provided, splits solid piers horizontally at dado_y for clean interior cutaways & trim.
    """
    openings = sorted(openings or [], key=lambda o: o[0])
    cur_x = x0

    def emit_pier(px0, px1, py0, py1):
        if dado_y is not None and py0 < dado_y < py1:
            b.add_box(mat, (px0 + px1) * 0.5, (py0 + dado_y) * 0.5, cz, px1 - px0, dado_y - py0, thick, uv_scale)
            b.add_box(mat, (px0 + px1) * 0.5, (dado_y + py1) * 0.5, cz, px1 - px0, py1 - dado_y, thick, uv_scale)
        else:
            b.add_box(mat, (px0 + px1) * 0.5, (py0 + py1) * 0.5, cz, px1 - px0, py1 - py0, thick, uv_scale)

    for ox0, ox1, oy0, oy1 in openings:
        ox0, ox1 = max(cur_x, ox0), min(x1, ox1)
        if ox0 > cur_x + 1e-4:
            emit_pier(cur_x, ox0, y0, y1)
        if oy0 > y0 + 1e-4:
            b.add_box(mat, (ox0 + ox1) * 0.5, (y0 + oy0) * 0.5, cz, ox1 - ox0, oy0 - y0, thick, uv_scale)
        if y1 > oy1 + 1e-4:
            b.add_box(mat, (ox0 + ox1) * 0.5, (oy1 + y1) * 0.5, cz, ox1 - ox0, y1 - oy1, thick, uv_scale)
        cur_x = ox1
    if x1 > cur_x + 1e-4:
        emit_pier(cur_x, x1, y0, y1)


def add_wall_z(b: ArchitecturalBuilder, mat: str, cx: float, y0: float, y1: float, z0: float, z1: float,
               thick: float, openings=None, uv_scale: float = 0.30, dado_y: float = None):
    """Build a solid 3D wall along Z with rectangular cutouts [(oz0, oz1, oy0, oy1), ...]."""
    openings = sorted(openings or [], key=lambda o: o[0])
    cur_z = z0

    def emit_pier(pz0, pz1, py0, py1):
        if dado_y is not None and py0 < dado_y < py1:
            b.add_box(mat, cx, (py0 + dado_y) * 0.5, (pz0 + pz1) * 0.5, thick, dado_y - py0, pz1 - pz0, uv_scale)
            b.add_box(mat, cx, (dado_y + py1) * 0.5, (pz0 + pz1) * 0.5, thick, py1 - dado_y, pz1 - pz0, uv_scale)
        else:
            b.add_box(mat, cx, (py0 + py1) * 0.5, (pz0 + pz1) * 0.5, thick, py1 - py0, pz1 - pz0, uv_scale)

    for oz0, oz1, oy0, oy1 in openings:
        oz0, oz1 = max(cur_z, oz0), min(z1, oz1)
        if oz0 > cur_z + 1e-4:
            emit_pier(cur_z, oz0, y0, y1)
        if oy0 > y0 + 1e-4:
            b.add_box(mat, cx, (y0 + oy0) * 0.5, (oz0 + oz1) * 0.5, thick, oy0 - y0, oz1 - oz0, uv_scale)
        if y1 > oy1 + 1e-4:
            b.add_box(mat, cx, (oy1 + y1) * 0.5, (oz0 + oz1) * 0.5, thick, y1 - oy1, oz1 - oz0, uv_scale)
        cur_z = oz1
    if z1 > cur_z + 1e-4:
        emit_pier(cur_z, z1, y0, y1)


def add_rich_jacaranda(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, scale: float = 1.0, seed: int = 1):
    rng = np.random.default_rng(seed)
    add_cyl(b, "warm_wood", cx, y0, cz, 0.34 * scale, 0.22 * scale, 0.65 * scale, 10, 0.4)
    add_cyl(b, "warm_wood", cx, y0 + 0.60 * scale, cz, 0.22 * scale, 0.16 * scale, 2.2 * scale, 10, 0.4)
    fork_y = y0 + 2.60 * scale
    branches = [(1.35, 1.55, 0.90), (-1.40, 1.45, 0.85), (1.05, 1.65, -1.10), (-1.15, 1.50, -1.00), (0.08, 2.00, 0.12)]
    for bx, by, bz in branches:
        tip = (cx + bx * scale, fork_y + by * scale, cz + bz * scale)
        add_beam(b, "warm_wood", (cx, fork_y, cz), tip, 0.10 * scale, segs=7)
        for _ in range(3):
            ox = rng.uniform(-0.70, 0.70) * scale
            oy = rng.uniform(-0.20, 0.50) * scale
            oz = rng.uniform(-0.70, 0.70) * scale
            r_bot = rng.uniform(0.95, 1.40) * scale
            r_top = r_bot * rng.uniform(0.62, 0.84)
            h_cl = rng.uniform(0.85, 1.20) * scale
            add_cyl(b, "jacaranda_canopy", tip[0] + ox, tip[1] + oy - h_cl * 0.45, tip[2] + oz,
                    r_bot, r_top, h_cl, 10, 0.45, cap_top=True, cap_bot=True)


def add_streetlamp_clean(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, height: float = 5.0):
    add_cyl(b, "dark_bronze_metal", cx, y0, cz, 0.20, 0.14, 0.75, 10)
    add_cyl(b, "dark_bronze_metal", cx, y0 + 0.75, cz, 0.09, 0.065, height - 1.05, 10)
    b.add_box("dark_bronze_metal", cx, y0 + height - 0.25, cz, 1.05, 0.09, 0.09, 0.5)
    for ox in (-0.46, 0.46):
        add_cyl(b, "lamp_glow", cx + ox, y0 + height - 0.18, cz, 0.13, 0.18, 0.34, 10)
        add_cyl(b, "dark_bronze_metal", cx + ox, y0 + height + 0.16, cz, 0.21, 0.04, 0.15, 10)


# ==============================================================================
# REFERENCE-LOCKED CUSTOM PBR MATERIALS
# ==============================================================================
def make_hd_sign(lines, bg_rgb=(16, 62, 38), fg_rgb=(250, 248, 240), border_rgb=(220, 186, 92),
                 font_path=FONT_SANS_BOLD, font_sizes=(62, 26), w=1024, h=192,
                 metallic=0.25, roughness=0.28, medical_cross=False):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=5)
    draw.rectangle([18, 18, w - 19, h - 19], outline=border_rgb, width=2)
    if medical_cross:
        for cx in (82, w - 82):
            cy = h // 2
            draw.ellipse([cx - 46, cy - 46, cx + 46, cy + 46], fill=(246, 249, 252), outline=border_rgb, width=3)
            draw.rectangle([cx - 11, cy - 30, cx + 11, cy + 30], fill=(210, 34, 40))
            draw.rectangle([cx - 30, cy - 11, cx + 30, cy + 11], fill=(210, 34, 40))
    if isinstance(lines, str):
        lines = [lines]
    total_h, metrics = 0, []
    for i, text in enumerate(lines):
        fs = font_sizes[min(i, len(font_sizes) - 1)]
        font = load_font(font_path, fs)
        bbox = draw.textbbox((0, 0), text, font=font)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        metrics.append((text, font, bbox, tw, th))
        total_h += th + (10 if i > 0 else 0)
    cur_y = (h - total_h) // 2
    for text, font, bbox, tw, th in metrics:
        tx = (w - tw) // 2 - bbox[0]
        ty = cur_y - bbox[1]
        draw.text((tx + 2, ty + 2), text, fill=(10, 14, 18), font=font)
        draw.text((tx, ty), text, fill=fg_rgb, font=font)
        cur_y += th + 12
    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.0)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.where(lum > 0.50, int(min(0.80, metallic + 0.35) * 255), int(metallic * 255)).astype(np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_pavilion_clock_material(size: int = 512):
    img = Image.new("RGB", (size, size), (248, 245, 236))
    draw = ImageDraw.Draw(img)
    c = size // 2
    r_outer = int(size * 0.46)
    draw.ellipse([c - r_outer, c - r_outer, c + r_outer, c + r_outer], fill=(250, 247, 238), outline=(22, 68, 42), width=16)
    r_inner = int(size * 0.40)
    draw.ellipse([c - r_inner, c - r_inner, c + r_inner, c + r_inner], outline=(185, 148, 66), width=4)
    numerals = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
    font = load_font(FONT_SERIF, 34)
    for i in range(60):
        ang = math.radians(i * 6 - 90)
        r0 = r_inner - (14 if i % 5 == 0 else 7)
        draw.line([c + r0 * math.cos(ang), c + r0 * math.sin(ang),
                   c + (r_inner - 2) * math.cos(ang), c + (r_inner - 2) * math.sin(ang)],
                  fill=(24, 34, 28), width=4 if i % 5 == 0 else 2)
    for i, num in enumerate(numerals):
        ang = math.radians(i * 30 - 90)
        rn = r_inner * 0.78
        bbox = draw.textbbox((0, 0), num, font=font)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        draw.text((int(c + rn * math.cos(ang) - tw / 2 - bbox[0]), int(c + rn * math.sin(ang) - th / 2 - bbox[1])),
                  num, fill=(20, 32, 24), font=font)
    for ang_deg, length, width in ((-150, r_inner * 0.48, 11), (-30, r_inner * 0.68, 7)):
        ang = math.radians(ang_deg)
        draw.line([c - 16 * math.cos(ang), c - 16 * math.sin(ang),
                   c + length * math.cos(ang), c + length * math.sin(ang)], fill=(20, 24, 20), width=width)
    draw.ellipse([c - 14, c - 14, c + 14, c + 14], fill=(192, 152, 66), outline=(22, 34, 26), width=3)
    arr = np.array(img, dtype=np.uint8)
    lum = 1.0 - arr.mean(axis=-1) / 255.0
    return (png_bytes(arr), png_bytes(height_to_normal(lum.astype(np.float32), 2.0)),
            png_bytes(np.stack([np.full((size, size), 255, np.uint8), np.full((size, size), 56, np.uint8),
                                np.where(lum > 0.55, 140, 15).astype(np.uint8)], axis=-1)))


def make_ambulance_bay_pad(size: int = 512):
    """Lighter grey sunlit asphalt with crisp red-cross emblem & AMBULANCE BAY markings."""
    rng = np.random.default_rng(901)
    asp = rng.normal(0.0, 0.025, (size, size))
    r = np.clip(0.47 + asp, 0.36, 0.58)
    g = np.clip(0.48 + asp, 0.37, 0.59)
    b = np.clip(0.50 + asp, 0.39, 0.61)
    img = Image.fromarray(np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(img)
    draw.rectangle([18, 18, size - 19, size - 19], outline=(238, 242, 246), width=10)
    draw.rectangle([34, 34, size - 35, size - 35], outline=(212, 42, 46), width=6)
    c = size // 2
    draw.ellipse([c - 115, c - 115, c + 115, c + 115], fill=(242, 245, 248), outline=(212, 42, 46), width=8)
    draw.rectangle([c - 26, c - 78, c + 26, c + 78], fill=(210, 36, 40))
    draw.rectangle([c - 78, c - 26, c + 78, c + 26], fill=(210, 36, 40))
    font = load_font(FONT_SANS_BOLD, 34)
    for txt, ty in (("AMBULANCE BAY", 54), ("EMERGENCY DROP-OFF", size - 96)):
        bbox = draw.textbbox((0, 0), txt, font=font)
        tw = bbox[2] - bbox[0]
        draw.text(((size - tw) // 2 - bbox[0], ty), txt, fill=(246, 248, 250), font=font)
    arr = np.array(img, dtype=np.uint8)
    h = 0.5 + asp * 2.4
    return (png_bytes(arr), png_bytes(height_to_normal(h.astype(np.float32), 2.2)),
            png_bytes(np.stack([np.full((size, size), 255, np.uint8), np.full((size, size), 208, np.uint8),
                                np.zeros((size, size), np.uint8)], axis=-1)))


def make_custom_materials(size: int = 512):
    rng = np.random.default_rng(707)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Bright White/Cream Colonial Plaster
    stucco = rng.normal(0.0, 0.015, (size, size))
    wash = 0.018 * np.sin(x * 0.04) * np.cos(y * 0.03)
    base = 0.93 + stucco + wash
    alb = np.stack([base * 1.00, base * 0.985, base * 0.945], axis=-1)
    mats["cream_plaster"] = pack_pbr(alb, 0.55 + stucco * 2.0, np.clip(0.80 + stucco, 0.70, 0.90), np.zeros((size, size)), 1.8)

    # 2. Crisp White Painted Colonial Timber
    grain = 0.012 * np.sin(y * 0.24 + rng.normal(0.0, 0.01, (size, size)))
    wbase = 0.96 + grain
    alb = np.stack([wbase, wbase * 0.995, wbase * 0.98], axis=-1)
    mats["white_timber"] = pack_pbr(alb, 0.52 + grain * 1.5, np.full((size, size), 0.38), np.zeros((size, size)), 1.4)

    # 3. Heritage Green Corrugated Roof
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    weather = rng.normal(0.0, 0.02, (size, size))
    alb = np.stack([0.10 + 0.05 * rib + weather, 0.34 + 0.09 * rib + weather, 0.20 + 0.06 * rib + weather], axis=-1)
    mats["heritage_green_roof"] = pack_pbr(alb, 0.25 + 0.62 * rib, np.clip(0.42 + weather, 0.28, 0.62), np.full((size, size), 0.48), 3.2)

    # 4. Heritage Green Painted Timber Trim
    gr_t = rng.normal(0.0, 0.014, (size, size))
    alb = np.stack([0.11 + gr_t, 0.33 + gr_t, 0.19 + gr_t], axis=-1)
    mats["heritage_green_trim"] = pack_pbr(alb, 0.52 + gr_t * 1.5, np.full((size, size), 0.44), np.zeros((size, size)), 1.5)

    # 5. Lush Emerald Cricket Outfield Turf
    stripe = ((x // 48) % 2).astype(np.float32)
    blade = rng.normal(0.0, 0.028, (size, size))
    alb = np.stack([0.18 + 0.04 * stripe + blade * 0.4, 0.58 + 0.08 * stripe + blade, 0.19 + 0.03 * stripe + blade * 0.3], axis=-1)
    mats["emerald_turf"] = pack_pbr(alb, 0.50 + blade * 2.2, np.full((size, size), 0.86), np.zeros((size, size)), 2.2)

    # 6. Light Warm Sandstone / Concrete Paving
    p_m = (x % 64 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.022, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    gr = rng.normal(0.0, 0.015, (size, size))
    pb = np.where(p_m, 0.64, 0.80 + pv + gr)
    alb = np.stack([pb * 1.01, pb * 0.99, pb * 0.94], axis=-1)
    mats["light_paving"] = pack_pbr(alb, np.where(p_m, 0.30, 0.78 + gr), np.full((size, size), 0.78), np.zeros((size, size)), 2.0)

    # 7. Polished Teak Parquet Floor
    plank = (y % 48 < 2) | ((x + ((y // 48) % 2) * 64) % 128 < 2)
    gw = 0.03 * np.sin(x * 0.09 + rng.normal(0.0, 0.018, (size, size)))
    alb = np.stack([
        np.where(plank, 0.30, 0.58 + gw),
        np.where(plank, 0.20, 0.38 + gw * 0.7),
        np.where(plank, 0.12, 0.21 + gw * 0.5),
    ], axis=-1)
    mats["parquet_wood"] = pack_pbr(alb, np.where(plank, 0.25, 0.75 + gw), np.full((size, size), 0.38), np.zeros((size, size)), 1.8)

    # 8. Bright Cream Modernist Concrete (Parirenyatwa Hospital exterior)
    sy = ((y % 128) < 2).astype(np.float32)
    sx = ((x % 128) < 2).astype(np.float32)
    n1 = rng.normal(0.0, 0.016, (size, size))
    cb = 0.91 + n1 - 0.04 * sy - 0.03 * sx
    alb = np.stack([cb * 1.00, cb * 0.99, cb * 0.95], axis=-1)
    mats["cream_concrete"] = pack_pbr(alb, 0.72 + n1 * 1.5 - 0.25 * sy - 0.18 * sx, np.full((size, size), 0.72), np.zeros((size, size)), 2.0)

    # 9. Blue-Tinted Modernist Hospital Ribbon Glazing
    fx = (x % 64) < 3
    fy = (y % 64) < 3
    frame = fx | fy
    sky = 0.12 * (1.0 - (y % 128) / 128.0)
    alb = np.stack([
        np.where(frame, 0.84, 0.26 + sky * 0.5),
        np.where(frame, 0.86, 0.50 + sky * 0.8),
        np.where(frame, 0.88, 0.66 + sky * 1.0),
    ], axis=-1)
    mats["blue_hospital_glass"] = pack_pbr(alb, np.where(frame, 0.88, 0.45), np.where(frame, 0.32, 0.08), np.where(frame, 0.55, 0.32), 1.8)

    # 10. Lighter Grey Sunlit Asphalt
    asp = rng.normal(0.0, 0.025, (size, size))
    alb = np.stack([0.47 + asp, 0.48 + asp, 0.50 + asp], axis=-1)
    mats["light_asphalt"] = pack_pbr(alb, 0.5 + asp * 2.2, np.clip(0.84 + asp, 0.74, 0.94), np.zeros((size, size)), 2.2)

    # 11. Bright Hospital Terrazzo Tile Floor
    tj = (x % 64 < 2) | (y % 64 < 2)
    speck = rng.normal(0.0, 0.015, (size, size))
    tb = np.where(tj, 0.72, 0.90 + speck)
    alb = np.stack([tb * 0.97, tb * 0.99, tb * 1.01], axis=-1)
    mats["hospital_tile"] = pack_pbr(alb, np.where(tj, 0.35, 0.78 + speck), np.full((size, size), 0.26), np.zeros((size, size)), 1.6)

    # 12. Hospital Accent Blue
    gr_b = rng.normal(0.0, 0.014, (size, size))
    alb = np.stack([0.16 + gr_b, 0.42 + gr_b, 0.68 + gr_b], axis=-1)
    mats["hospital_blue"] = pack_pbr(alb, 0.5 + gr_b, np.full((size, size), 0.46), np.full((size, size), 0.08), 1.4)

    # 13. Medical Red Accent
    gr_r = rng.normal(0.0, 0.012, (size, size))
    alb = np.stack([0.82 + gr_r, 0.14 + gr_r, 0.16 + gr_r], axis=-1)
    mats["medical_red"] = pack_pbr(alb, 0.5 + gr_r, np.full((size, size), 0.34), np.full((size, size), 0.15), 1.4)

    # 14. Warm Interior/Exterior Lamp Glow
    alb = np.stack([np.full((size, size), 0.98), np.full((size, size), 0.96), np.full((size, size), 0.86)], axis=-1)
    mats["lamp_glow"] = pack_pbr(alb, np.full((size, size), 0.5), np.full((size, size), 0.12), np.full((size, size), 0.05), 1.0)

    # 15. Custom Signs, Honours Board, Clock, and Ambulance Bay Pad
    mats["pavilion_clock"] = make_pavilion_clock_material(512)
    mats["sign_harare_sports_club"] = make_hd_sign(
        ["HARARE SPORTS CLUB", "MEMBERS' PAVILION  •  EST. 1900"],
        bg_rgb=(18, 72, 42), fg_rgb=(250, 246, 232), border_rgb=(220, 186, 92),
        font_path=FONT_SERIF, font_sizes=(62, 26), w=1024, h=192,
    )
    mats["honours_board"] = make_hd_sign(
        ["HARARE SPORTS CLUB HONOURS BOARD", "TEST CENTURIES  •  ZIMBABWE CRICKET"],
        bg_rgb=(24, 48, 32), fg_rgb=(242, 208, 108), border_rgb=(208, 172, 78),
        font_path=FONT_SERIF, font_sizes=(38, 24), w=1024, h=256,
    )
    mats["sign_parirenyatwa_main"] = make_hd_sign(
        ["PARIRENYATWA HOSPITAL", "MAIN ENTRANCE  •  EMERGENCY & DROP-OFF"],
        bg_rgb=(22, 64, 114), fg_rgb=(250, 252, 255), border_rgb=(215, 226, 238),
        font_path=FONT_SANS_BOLD, font_sizes=(52, 24), w=1024, h=192, medical_cross=True,
    )
    mats["sign_hospital_interior"] = make_hd_sign(
        ["EMERGENCY RECEPTION  •  TRIAGE", "WAITING HALL  <   |   >  EXAM ROOMS"],
        bg_rgb=(24, 78, 128), fg_rgb=(248, 250, 255), border_rgb=(186, 212, 236),
        font_path=FONT_SANS_BOLD, font_sizes=(38, 26), w=1024, h=192, medical_cross=True,
    )
    mats["ambulance_bay_pad"] = make_ambulance_bay_pad(512)
    return mats


# ==============================================================================
# LANDMARK 1: HARARE SPORTS CLUB CRICKET PAVILION (1:1 WALKABLE INTERIOR)
# ==============================================================================
def build_harare_sports_club_pavilion(mat_lib: dict):
    b = ArchitecturalBuilder()
    for k, v in make_custom_materials(512).items():
        b.register_custom_material(k, v)

    gf_y = 0.40
    uf_y = 4.36
    top_y = 8.00
    wt = 0.28
    dado_gf = gf_y + 1.50  # horizontal wall seam so cutaway clearly shows every room & doorway

    # 1. Lush Emerald Cricket Outfield & Bright Stone Terrace
    b.add_box("emerald_turf", 0.0, -0.05, 11.2, 42.0, 0.10, 9.6, 0.22)
    b.add_box("light_paving", 0.0, 0.02, -0.5, 38.0, 0.10, 15.6, 0.28)

    # 2. Raised Pavilion Plinth & Interior Hardwood Floor + Wrap-around Ground Veranda Deck
    b.add_box("parquet_wood", 0.0, gf_y - 0.06, -2.0, 26.2, 0.12, 11.2, 0.35)
    b.add_box("cream_plaster", 0.0, 0.19, -2.0, 26.4, 0.28, 11.4, 0.30)
    b.add_box("warm_wood", 0.0, gf_y - 0.06, 5.0, 30.8, 0.12, 3.2, 0.40)
    b.add_box("cream_plaster", 0.0, 0.19, 5.0, 30.8, 0.28, 3.2, 0.35)
    for sx in (-1, 1):
        b.add_box("warm_wood", sx * 14.2, gf_y - 0.06, -1.2, 2.4, 0.12, 12.6, 0.40)
        b.add_box("cream_plaster", sx * 14.2, 0.19, -1.2, 2.4, 0.28, 12.6, 0.35)

    # Wide front veranda entry steps from terrace (y=0.07) up to ground veranda (y=0.40)
    for st in range(3):
        sy = 0.08 + (st + 1) * 0.105
        sz = 7.45 - st * 0.36
        b.add_box("light_paving", 0.0, sy * 0.5, sz, 5.6, sy, 0.38, 0.4)
    # White colonial cricket boundary picket fence along emerald outfield (Z = +9.4)
    for sx in (-1, 1):
        b.add_box("white_timber", sx * 10.6, 0.42, 9.4, 15.6, 0.07, 0.07, 0.5)
        b.add_box("white_timber", sx * 10.6, 0.86, 9.4, 15.6, 0.08, 0.09, 0.5)
        for px in np.linspace(sx * 2.9, sx * 18.2, 34):
            b.add_box("white_timber", float(px), 0.50, 9.4, 0.07, 0.92, 0.05, 0.6)
        b.add_box("white_timber", sx * 2.85, 0.58, 9.4, 0.18, 1.12, 0.18, 0.5)
        b.add_box("heritage_green_trim", sx * 2.85, 1.18, 9.4, 0.24, 0.08, 0.24, 0.5)

    # 3. GROUND FLOOR HOLLOW WALKABLE SHELL (y = 0.40 .. 4.36)
    gf_front_openings = [
        (-12.2, -11.0, gf_y + 0.95, gf_y + 2.65),
        (-10.4, -8.8, gf_y, gf_y + 2.65),          # OPEN doorway -> Dressing Room
        (-5.4, -3.2, gf_y + 0.85, gf_y + 2.75),
        (-1.3, 1.3, gf_y, gf_y + 2.85),            # WIDE OPEN doorway -> Members' Long Room
        (3.2, 5.4, gf_y + 0.85, gf_y + 2.75),
        (8.8, 10.4, gf_y, gf_y + 2.65),            # OPEN doorway -> Centurion Bar
        (11.0, 12.2, gf_y + 0.95, gf_y + 2.65),
    ]
    add_wall_x(b, "cream_plaster", -13.0, 13.0, gf_y, uf_y, 3.5, wt, gf_front_openings, 0.28, dado_y=dado_gf)

    for dx0, dx1, dh in ((-1.3, 1.3, 2.82), (-10.4, -8.8, 2.62), (8.8, 10.4, 2.62)):
        b.add_box("heritage_green_trim", (dx0 + dx1) * 0.5, gf_y + dh + 0.06, 3.5, (dx1 - dx0) + 0.24, 0.12, 0.34, 0.5)
        b.add_box("white_timber", dx0 - 0.05, gf_y + dh * 0.5, 3.5, 0.10, dh, 0.34, 0.5)
        b.add_box("white_timber", dx1 + 0.05, gf_y + dh * 0.5, 3.5, 0.10, dh, 0.34, 0.5)
        leaf_w = min(0.72, (dx1 - dx0) * 0.42)
        b.add_box("white_timber", dx0 + 0.05, gf_y + dh * 0.5, 3.5 - leaf_w * 0.5 - 0.14, 0.07, dh - 0.08, leaf_w, 0.5)
        b.add_box("white_timber", dx1 - 0.05, gf_y + dh * 0.5, 3.5 - leaf_w * 0.5 - 0.14, 0.07, dh - 0.08, leaf_w, 0.5)

    for wx0, wx1, wy0, wy1 in (
        (-12.2, -11.0, gf_y + 0.95, gf_y + 2.65),
        (-5.4, -3.2, gf_y + 0.85, gf_y + 2.75),
        (3.2, 5.4, gf_y + 0.85, gf_y + 2.75),
        (11.0, 12.2, gf_y + 0.95, gf_y + 2.65),
    ):
        wcx, wcy, ww, wh = (wx0 + wx1) * 0.5, (wy0 + wy1) * 0.5, wx1 - wx0, wy1 - wy0
        b.add_box("blue_hospital_glass", wcx, wcy, 3.5, ww - 0.12, wh - 0.12, 0.05, 0.5)
        b.add_box("white_timber", wcx, wy0, 3.54, ww + 0.16, 0.10, 0.36, 0.5)
        b.add_box("white_timber", wcx, wy1, 3.54, ww + 0.16, 0.10, 0.36, 0.5)
        b.add_box("white_timber", wcx, wcy, 3.54, 0.06, wh, 0.10, 0.6)
        b.add_box("white_timber", wcx, wcy, 3.54, ww, 0.06, 0.10, 0.6)

    gf_rear_openings = [
        (-10.5, -8.5, gf_y + 1.0, gf_y + 2.6),
        (-4.5, -2.5, gf_y + 1.0, gf_y + 2.6),
        (2.5, 4.5, gf_y + 1.0, gf_y + 2.6),
        (8.5, 10.5, gf_y + 1.0, gf_y + 2.6),
    ]
    add_wall_x(b, "cream_plaster", -13.0, 13.0, gf_y, uf_y, -7.5, wt, gf_rear_openings, 0.28, dado_y=dado_gf)
    for wx0, wx1, wy0, wy1 in gf_rear_openings:
        b.add_box("blue_hospital_glass", (wx0 + wx1) * 0.5, (wy0 + wy1) * 0.5, -7.5, wx1 - wx0 - 0.1, wy1 - wy0 - 0.1, 0.05, 0.5)

    gf_side_openings = [
        (-5.2, -3.4, gf_y + 1.0, gf_y + 2.6),
        (-1.0, 0.8, gf_y, gf_y + 2.60),
    ]
    for sx in (-1, 1):
        add_wall_z(b, "cream_plaster", sx * 13.0, gf_y, uf_y, -7.5, 3.5, wt, gf_side_openings, 0.28, dado_y=dado_gf)
        b.add_box("blue_hospital_glass", sx * 13.0, gf_y + 1.8, -4.3, 0.05, 1.5, 1.7, 0.5)

    # Interior Partition Walls with dado_y split so every room division is crisp & walkable
    add_wall_z(b, "cream_plaster", -6.5, gf_y, uf_y, -7.4, 3.4, 0.20,
               [(-1.0, 1.0, gf_y, gf_y + 2.65)], 0.30, dado_y=dado_gf)
    add_wall_z(b, "cream_plaster", 6.5, gf_y, uf_y, -7.4, 3.4, 0.20,
               [(-1.6, 1.4, gf_y, gf_y + 2.85)], 0.30, dado_y=dado_gf)
    add_wall_x(b, "cream_plaster", -12.85, -6.6, gf_y, uf_y, -2.0, 0.18,
               [(-10.4, -8.8, gf_y, gf_y + 2.55)], 0.30, dado_y=dado_gf)

    # Heritage green interior wainscoting trim along Long Room rear wall & ceiling beams
    b.add_box("heritage_green_trim", 0.0, gf_y + 0.55, -7.32, 12.6, 1.10, 0.06, 0.4)
    for bx in (-4.4, -1.6, 1.6, 4.4):
        b.add_box("warm_wood", bx, uf_y - 0.26, -2.0, 0.22, 0.28, 10.6, 0.45)

    # 4. GROUND FLOOR INTERIOR FURNISHINGS (1:1 WALKABLE)
    # A. Members' Long Room
    b.add_box("warm_wood", 2.0, gf_y + 2.25, -7.28, 4.4, 1.24, 0.10, 0.5)
    add_upright_quad(b, "honours_board", (-0.1, gf_y + 1.68, -7.22), (4.1, gf_y + 1.68, -7.22),
                     (4.1, gf_y + 2.82, -7.22), (-0.1, gf_y + 2.82, -7.22))
    b.add_box("warm_wood", 5.8, gf_y + 0.95, -4.5, 0.65, 1.90, 2.2, 0.5)
    b.add_box("blue_hospital_glass", 5.46, gf_y + 1.25, -4.5, 0.04, 1.10, 1.95, 0.5)
    for tx, tz in ((-3.0, 0.8), (2.8, 0.8), (2.8, -3.2)):
        b.add_box("warm_wood", tx, gf_y + 0.76, tz, 1.6, 0.07, 1.0, 0.5)
        for lx in (-0.65, 0.65):
            for lz in (-0.38, 0.38):
                b.add_box("warm_wood", tx + lx, gf_y + 0.38, tz + lz, 0.07, 0.76, 0.07, 0.6)
        for cz_off in (-0.75, 0.75):
            b.add_box("warm_wood", tx, gf_y + 0.46, tz + cz_off, 0.48, 0.06, 0.46, 0.6)
            b.add_box("warm_wood", tx, gf_y + 0.74, tz + cz_off + (0.20 if cz_off > 0 else -0.20), 0.48, 0.50, 0.06, 0.6)

    # B. The Centurion Bar & Lounge (East Wing)
    b.add_box("warm_wood", 10.6, gf_y + 0.54, -5.2, 3.2, 1.08, 0.70, 0.45)
    b.add_box("warm_wood", 9.2, gf_y + 0.54, -3.6, 0.70, 1.08, 3.2, 0.45)
    b.add_box("heritage_green_trim", 10.6, gf_y + 1.10, -5.2, 3.35, 0.07, 0.84, 0.5)
    b.add_box("heritage_green_trim", 9.2, gf_y + 1.10, -3.6, 0.84, 0.07, 3.35, 0.5)
    b.add_box("warm_wood", 12.45, gf_y + 1.15, -3.8, 0.50, 2.30, 3.8, 0.45)
    for sh_y in (gf_y + 0.95, gf_y + 1.45, gf_y + 1.95):
        b.add_box("white_timber", 12.32, sh_y, -3.8, 0.36, 0.05, 3.6, 0.5)
    for sz in (-4.4, -3.6, -2.8, -2.0):
        add_cyl(b, "dark_bronze_metal", 8.45, gf_y, sz, 0.16, 0.06, 0.72, 8)
        add_cyl(b, "warm_wood", 8.45, gf_y + 0.72, sz, 0.20, 0.20, 0.07, 10)
    b.add_box("warm_wood", 10.4, gf_y + 0.48, 1.2, 1.4, 0.07, 0.85, 0.5)

    # C. Players' Dressing Rooms (West Wing)
    for rz_c in (-4.8, 0.6):
        b.add_box("warm_wood", -12.45, gf_y + 1.05, rz_c, 0.55, 2.10, 4.2, 0.45)
        for lz in np.linspace(rz_c - 1.8, rz_c + 1.8, 7):
            b.add_box("white_timber", -12.16, gf_y + 1.05, float(lz), 0.05, 2.05, 0.06, 0.6)
        b.add_box("warm_wood", -11.55, gf_y + 0.46, rz_c, 0.48, 0.07, 3.8, 0.5)
        for blz in (rz_c - 1.5, rz_c, rz_c + 1.5):
            b.add_box("dark_bronze_metal", -11.55, gf_y + 0.23, blz, 0.42, 0.46, 0.07, 0.6)
        b.add_box("warm_wood", -7.3, gf_y + 0.46, rz_c, 0.52, 0.07, 2.6, 0.5)

    # D. WALKABLE INTERIOR STAIRCASE UP TO 2ND FLOOR (X: -5.6..-3.8, Z: -6.95..-2.1)
    n_steps = 18
    step_rise = (uf_y - gf_y) / n_steps
    step_run = 0.27
    stair_cx = -4.7
    stair_w = 1.65
    stair_z0 = -6.95
    for i in range(n_steps):
        sy_top = gf_y + (i + 1) * step_rise
        sz_c = stair_z0 + (i + 0.5) * step_run
        b.add_box("warm_wood", stair_cx, sy_top - step_rise * 0.5, sz_c, stair_w, step_rise, step_run + 0.02, 0.45)
        b.add_box("white_timber", stair_cx, sy_top + 0.01, sz_c + step_run * 0.45, stair_w, 0.025, 0.05, 0.6)
    for sx_off in (-stair_w * 0.5 - 0.04, stair_w * 0.5 + 0.04):
        add_beam(b, "warm_wood", (stair_cx + sx_off, gf_y + 0.95, stair_z0),
                 (stair_cx + sx_off, uf_y + 0.95, stair_z0 + n_steps * step_run), 0.045, 8)
        for bi in range(0, n_steps + 1, 3):
            by = gf_y + bi * step_rise
            bz = stair_z0 + bi * step_run
            b.add_box("white_timber", stair_cx + sx_off, by + 0.48, bz, 0.05, 0.95, 0.05, 0.6)

    # 5. SECOND FLOOR SLAB WITH OPEN STAIRWELL CUTOUT + WRAP-AROUND UPPER VERANDA
    slab_t = 0.20
    slab_yc = uf_y - slab_t * 0.5
    b.add_box("parquet_wood", -9.35, slab_yc, -2.0, 7.35, slab_t, 11.1, 0.35)
    b.add_box("parquet_wood", 4.65, slab_yc, -2.0, 16.75, slab_t, 11.1, 0.35)
    b.add_box("parquet_wood", -4.70, slab_yc, 0.80, 1.95, slab_t, 5.45, 0.35)
    b.add_box("white_timber", -3.72, uf_y + 0.96, -4.5, 0.08, 0.08, 5.2, 0.5)
    b.add_box("white_timber", -5.68, uf_y + 0.96, -4.5, 0.08, 0.08, 5.2, 0.5)
    for bz in np.linspace(-7.0, -2.0, 11):
        b.add_box("white_timber", -3.72, uf_y + 0.48, float(bz), 0.05, 0.94, 0.05, 0.6)
        b.add_box("white_timber", -5.68, uf_y + 0.48, float(bz), 0.05, 0.94, 0.05, 0.6)

    b.add_box("warm_wood", 0.0, slab_yc, 5.0, 30.8, slab_t, 3.2, 0.40)
    b.add_box("white_timber", 0.0, slab_yc - 0.06, 6.56, 31.0, 0.24, 0.14, 0.5)
    for sx in (-1, 1):
        b.add_box("warm_wood", sx * 14.2, slab_yc, -1.2, 2.4, slab_t, 12.6, 0.40)
        b.add_box("white_timber", sx * 15.36, slab_yc - 0.06, -1.2, 0.14, 0.24, 12.8, 0.5)

    # 6. SECOND FLOOR HOLLOW WALKABLE SHELL (y = 4.36 .. 8.00)
    uf_front_openings = [
        (-11.2, -9.2, uf_y, uf_y + 2.65),
        (-6.2, -4.2, uf_y, uf_y + 2.65),
        (-1.2, 1.2, uf_y, uf_y + 2.75),
        (4.2, 6.2, uf_y, uf_y + 2.65),
        (9.2, 11.2, uf_y, uf_y + 2.65),
    ]
    add_wall_x(b, "cream_plaster", -13.0, 13.0, uf_y, top_y, 3.5, wt, uf_front_openings, 0.28)
    for dx0, dx1, _, dy1 in uf_front_openings:
        b.add_box("heritage_green_trim", (dx0 + dx1) * 0.5, dy1 + 0.06, 3.5, (dx1 - dx0) + 0.22, 0.12, 0.34, 0.5)
    add_wall_x(b, "cream_plaster", -13.0, 13.0, uf_y, top_y, -7.5, wt,
               [(-10.0, -7.8, uf_y + 0.9, uf_y + 2.5), (-3.0, -0.8, uf_y + 0.9, uf_y + 2.5),
                (2.2, 4.4, uf_y + 0.9, uf_y + 2.5), (7.8, 10.0, uf_y + 0.9, uf_y + 2.5)], 0.28)
    for sx in (-1, 1):
        add_wall_z(b, "cream_plaster", sx * 13.0, uf_y, top_y, -7.5, 3.5, wt,
                   [(-5.0, -2.8, uf_y + 0.9, uf_y + 2.5), (-0.8, 1.2, uf_y, uf_y + 2.60)], 0.28)
        b.add_box("blue_hospital_glass", sx * 13.0, uf_y + 1.7, -3.9, 0.05, 1.5, 2.1, 0.5)

    for bx in (-9.6, -2.6, 2.6, 9.6):
        b.add_bench(bx, uf_y, 4.85, rot_90=False)
    b.add_box("warm_wood", 6.5, uf_y + 0.78, -4.5, 3.6, 0.08, 1.1, 0.5)
    for lx in (4.9, 8.1):
        b.add_box("warm_wood", lx, uf_y + 0.39, -4.5, 0.08, 0.78, 0.95, 0.5)

    # 7. WRAP-AROUND VERANDA COLUMNS & WHITE COLONIAL BALUSTRADES
    def add_col(cx, y_bot, cz, height, dir_x=True, dir_z=False):
        b.add_box("heritage_green_trim", cx, y_bot + 0.12, cz, 0.30, 0.24, 0.30, 0.6)
        add_cyl(b, "white_timber", cx, y_bot + 0.24, cz, 0.11, 0.095, height - 0.44, 12, 0.5)
        b.add_box("white_timber", cx, y_bot + height - 0.10, cz, 0.30, 0.20, 0.30, 0.6)
        if dir_x:
            for ox in (-0.48, 0.48):
                add_beam(b, "heritage_green_trim", (cx, y_bot + height - 0.68, cz), (cx + ox, y_bot + height - 0.16, cz), 0.032, 6)
        if dir_z:
            for oz in (-0.48, 0.48):
                add_beam(b, "heritage_green_trim", (cx, y_bot + height - 0.68, cz), (cx, y_bot + height - 0.16, cz + oz), 0.032, 6)

    front_cols = [-15.2, -12.0, -8.8, -5.6, -2.8, 2.8, 5.6, 8.8, 12.0, 15.2]
    for cx in front_cols:
        add_col(cx, gf_y, 6.40, uf_y - gf_y - 0.12, dir_x=True)
        add_col(cx, uf_y, 6.40, top_y - uf_y - 0.12, dir_x=True)
    side_zs = [3.2, 0.0, -3.2, -6.4]
    for sx in (-1, 1):
        for cz in side_zs:
            add_col(sx * 15.2, gf_y, cz, uf_y - gf_y - 0.12, dir_x=False, dir_z=True)
            add_col(sx * 15.2, uf_y, cz, top_y - uf_y - 0.12, dir_x=False, dir_z=True)

    b.add_box("white_timber", 0.0, top_y - 0.06, 6.40, 30.8, 0.32, 0.26, 0.45)
    b.add_box("heritage_green_trim", 0.0, top_y - 0.24, 6.44, 30.8, 0.09, 0.28, 0.5)
    for sx in (-1, 1):
        b.add_box("white_timber", sx * 15.2, top_y - 0.06, 0.0, 0.26, 0.32, 13.0, 0.45)

    def add_balustrade(p0, p1, y_bot, height=1.02, spacing=0.28):
        a, c = np.array(p0, float), np.array(p1, float)
        diff = c - a
        dist = np.linalg.norm(diff)
        if dist < 0.2:
            return
        mid = (a + c) * 0.5
        is_x = abs(diff[0]) >= abs(diff[1])
        if is_x:
            b.add_box("white_timber", mid[0], y_bot + 0.10, mid[1], dist, 0.08, 0.09, 0.5)
            b.add_box("white_timber", mid[0], y_bot + height - 0.06, mid[1], dist, 0.10, 0.13, 0.5)
            b.add_box("heritage_green_trim", mid[0], y_bot + height + 0.01, mid[1], dist, 0.04, 0.08, 0.6)
        else:
            b.add_box("white_timber", mid[0], y_bot + 0.10, mid[1], 0.09, 0.08, dist, 0.5)
            b.add_box("white_timber", mid[0], y_bot + height - 0.06, mid[1], 0.13, 0.10, dist, 0.5)
            b.add_box("heritage_green_trim", mid[0], y_bot + height + 0.01, mid[1], 0.08, 0.04, dist, 0.6)
        n_sp = max(2, int(dist / spacing))
        for i in range(1, n_sp):
            t = i / float(n_sp)
            b.add_box("white_timber", a[0] + diff[0] * t, y_bot + height * 0.5, a[1] + diff[1] * t, 0.045, height - 0.22, 0.045, 0.6)

    for i in range(len(front_cols) - 1):
        add_balustrade((front_cols[i] + 0.16, 6.40), (front_cols[i + 1] - 0.16, 6.40), uf_y, 1.02, 0.28)
    for sx in (-1, 1):
        z_pts = [6.40, 3.2, 0.0, -3.2, -6.4]
        for i in range(len(z_pts) - 1):
            add_balustrade((sx * 15.2, z_pts[i] - 0.16), (sx * 15.2, z_pts[i + 1] + 0.16), uf_y, 1.02, 0.30)
            add_balustrade((sx * 15.2, z_pts[i] - 0.16), (sx * 15.2, z_pts[i + 1] + 0.16), gf_y, 0.96, 0.32)
    for i in (0, 1, 2, 3, 5, 6, 7, 8):
        add_balustrade((front_cols[i] + 0.16, 6.40), (front_cols[i + 1] - 0.16, 6.40), gf_y, 0.96, 0.30)

    # 8. HERITAGE GREEN PITCHED CORRUGATED GABLE ROOF, DORMERS & ELEVATED CLOCK PEDIMENT
    add_sloped_slab(b, "heritage_green_roof",
                    (-15.8, top_y - 0.05, 6.85), (15.8, top_y - 0.05, 6.85),
                    (15.8, top_y + 1.15, 3.25), (-15.8, top_y + 1.15, 3.25), 0.15, 0.34)
    for sx in (-1, 1):
        if sx > 0:
            add_sloped_slab(b, "heritage_green_roof",
                            (15.8, top_y - 0.05, -6.9), (15.8, top_y - 0.05, 6.85),
                            (12.9, top_y + 1.05, 6.85), (12.9, top_y + 1.05, -6.9), 0.15, 0.34)
        else:
            add_sloped_slab(b, "heritage_green_roof",
                            (-15.8, top_y - 0.05, 6.85), (-15.8, top_y - 0.05, -6.9),
                            (-12.9, top_y + 1.05, -6.9), (-12.9, top_y + 1.05, 6.85), 0.15, 0.34)

    ridge_y = 12.80
    add_sloped_slab(b, "heritage_green_roof",
                    (-13.4, top_y + 0.05, 3.75), (13.4, top_y + 0.05, 3.75),
                    (13.4, ridge_y, -2.0), (-13.4, ridge_y, -2.0), 0.18, 0.30)
    add_sloped_slab(b, "heritage_green_roof",
                    (13.4, top_y + 0.05, -7.75), (-13.4, top_y + 0.05, -7.75),
                    (-13.4, ridge_y, -2.0), (13.4, ridge_y, -2.0), 0.18, 0.30)
    b.add_box("white_timber", 0.0, ridge_y + 0.12, -2.0, 27.0, 0.22, 0.30, 0.5)
    for sx in (-1, 1):
        gx = sx * 13.05
        if sx > 0:
            b.add_tri("cream_plaster", (gx, top_y, 3.55), (gx, top_y, -7.55), (gx, ridge_y - 0.05, -2.0), 0.30)
        else:
            b.add_tri("cream_plaster", (gx, top_y, -7.55), (gx, top_y, 3.55), (gx, ridge_y - 0.05, -2.0), 0.30)

    # Elevated Central Clock Pediment (clock sits clearly ABOVE the roofline signboard!)
    ped_z = 3.55
    ped_base = top_y + 0.65
    b.add_box("cream_plaster", 0.0, ped_base + 1.25, ped_z - 1.35, 5.2, 2.5, 2.8, 0.35)
    b.add_tri("cream_plaster", (-2.75, ped_base + 2.50, ped_z + 0.08), (2.75, ped_base + 2.50, ped_z + 0.08),
              (0.0, ped_base + 4.45, ped_z + 0.08), 0.35)
    add_sloped_slab(b, "heritage_green_roof",
                    (-3.1, ped_base + 2.40, ped_z + 0.40), (-3.1, ped_base + 2.40, ped_z - 3.0),
                    (0.0, ped_base + 4.65, ped_z - 3.0), (0.0, ped_base + 4.65, ped_z + 0.40), 0.14, 0.38)
    add_sloped_slab(b, "heritage_green_roof",
                    (3.1, ped_base + 2.40, ped_z - 3.0), (3.1, ped_base + 2.40, ped_z + 0.40),
                    (0.0, ped_base + 4.65, ped_z + 0.40), (0.0, ped_base + 4.65, ped_z - 3.0), 0.14, 0.38)
    add_cyl(b, "heritage_green_trim", 0.0, ped_base + 4.65, ped_z + 0.25, 0.10, 0.03, 1.35, 10)
    clk_y, clk_z, clk_r = ped_base + 1.65, ped_z + 0.16, 0.98
    add_upright_quad(b, "pavilion_clock",
                     (-clk_r, clk_y - clk_r, clk_z + 0.04), (clk_r, clk_y - clk_r, clk_z + 0.04),
                     (clk_r, clk_y + clk_r, clk_z + 0.04), (-clk_r, clk_y + clk_r, clk_z + 0.04))

    for dx in (-9.0, -5.2, 5.2, 9.0):
        dy0 = top_y + 1.15
        dz_f = 2.65
        b.add_box("cream_plaster", dx, dy0 + 0.65, dz_f - 0.90, 1.65, 1.30, 1.80, 0.4)
        b.add_box("blue_hospital_glass", dx, dy0 + 0.65, dz_f + 0.02, 1.15, 0.95, 0.06, 0.5)
        add_sloped_slab(b, "heritage_green_roof",
                        (dx - 1.05, dy0 + 1.25, dz_f + 0.30), (dx - 1.05, dy0 + 1.25, dz_f - 2.0),
                        (dx, dy0 + 1.98, dz_f - 2.0), (dx, dy0 + 1.98, dz_f + 0.30), 0.10, 0.45)
        add_sloped_slab(b, "heritage_green_roof",
                        (dx + 1.05, dy0 + 1.25, dz_f - 2.0), (dx + 1.05, dy0 + 1.25, dz_f + 0.30),
                        (dx, dy0 + 1.98, dz_f + 0.30), (dx, dy0 + 1.98, dz_f - 2.0), 0.10, 0.45)

    # Prominent `HARARE SPORTS CLUB` Signboard along upper veranda fascia
    sg_w, sg_h = 9.0, 1.48
    sg_yc, sg_z = top_y + 0.36, 6.62
    b.add_box("heritage_green_trim", 0.0, sg_yc, sg_z - 0.08, sg_w + 0.24, sg_h + 0.18, 0.16, 0.5)
    add_upright_quad(b, "sign_harare_sports_club",
                     (-sg_w * 0.5, sg_yc - sg_h * 0.5, sg_z + 0.02), (sg_w * 0.5, sg_yc - sg_h * 0.5, sg_z + 0.02),
                     (sg_w * 0.5, sg_yc + sg_h * 0.5, sg_z + 0.02), (-sg_w * 0.5, sg_yc + sg_h * 0.5, sg_z + 0.02))

    # 9. Exterior Benches, Vintage Streetlamps & 4 Jacaranda Trees
    for bx in (-10.4, -7.2, 7.2, 10.4):
        b.add_bench(bx, gf_y, 5.15, rot_90=False)
    for lx in (-15.8, 15.8):
        add_streetlamp_clean(b, lx, 0.07, 8.6, height=4.6)
    add_rich_jacaranda(b, -17.4, 0.04, 5.8, scale=1.18, seed=11)
    add_rich_jacaranda(b, 17.4, 0.04, 5.8, scale=1.14, seed=22)
    add_rich_jacaranda(b, -17.6, 0.04, -4.5, scale=1.08, seed=33)
    add_rich_jacaranda(b, 17.6, 0.04, -4.5, scale=1.12, seed=44)

    return b.export_glb(PAVILION_GLB, "Harare_Sports_Club_Pavilion", mat_lib)


# ==============================================================================
# LANDMARK 2: PARIRENYATWA GROUP OF HOSPITALS ENTRANCE & CANOPY (1:1 WALKABLE)
# ==============================================================================
def build_parirenyatwa_canopy(mat_lib: dict):
    b = ArchitecturalBuilder()
    for k, v in make_custom_materials(512).items():
        b.register_custom_material(k, v)

    gf_y = 0.24
    uf_y = 4.24
    wt = 0.28
    dado_gf = gf_y + 1.45  # wall split for clean cutaway visibility & dado rail alignment

    # 1. Lighter Grey Sunlit Asphalt Driveway Apron, Ambulance Bay & Bright Paving Plaza
    b.add_box("light_asphalt", 0.0, -0.04, 12.6, 40.0, 0.08, 13.6, 0.20)
    b.add_box("light_paving", 0.0, 0.05, -0.8, 38.0, 0.12, 14.0, 0.28)
    b.add_box("light_paving", 0.0, 0.05, 18.2, 40.0, 0.12, 2.6, 0.28)
    for sx in (-1, 1):
        b.add_box("emerald_turf", sx * 17.5, 0.07, 4.2, 4.6, 0.10, 3.8, 0.28)

    # Crisp Red-Cross & Ambulance Bay Pavement Marking under canopy
    add_upright_quad(b, "ambulance_bay_pad",
                     (-5.2, 0.015, 13.0), (5.2, 0.015, 13.0),
                     (5.2, 0.015, 7.2), (-5.2, 0.015, 7.2))
    for zx in np.linspace(-2.6, 2.6, 7):
        b.add_box("white_timber", float(zx), 0.012, 15.4, 0.42, 0.02, 3.2, 0.5)
    for sx in (-1, 1):
        b.add_box("white_timber", sx * 11.4, 0.012, 7.4, 10.5, 0.02, 0.18, 0.5)
        b.add_box("white_timber", sx * 11.4, 0.012, 13.0, 10.5, 0.02, 0.18, 0.5)

    # Subtle red-terracotta EXTERIOR plinth skirt ONLY (strictly below hospital_tile floor at y=0.24!)
    b.add_box("terracotta_brick", 0.0, 0.12, -3.2, 32.35, 0.12, 11.55, 0.35)

    # Wheelchair-accessible entrance ramps with brushed steel handrails flanking lobby approach
    for sx in (-1, 1):
        b.add_box("light_paving", sx * 3.8, 0.08, 6.25, 2.2, 0.12, 1.1, 0.4)
        for rx in (sx * 2.8, sx * 4.8):
            add_beam(b, "brushed_steel", (rx, 0.96, 5.7), (rx, 0.90, 6.8), 0.032, 8)
            add_cyl(b, "brushed_steel", rx, 0.11, 5.7, 0.028, 0.028, 0.85, 8)
            add_cyl(b, "brushed_steel", rx, 0.04, 6.8, 0.028, 0.028, 0.86, 8)

    # 2. GROUND FLOOR HOLLOW WALKABLE INTERIOR (y = 0.24 .. 4.24)
    # Clean bright hospital terrazzo floor slab (top at y=0.24, zero z-fighting!)
    b.add_box("hospital_tile", 0.0, gf_y - 0.04, -3.2, 31.8, 0.08, 11.0, 0.35)
    for cx in (-11.0, -4.0, 0.0, 4.0, 11.0):
        for cz in (-5.6, -1.0):
            b.add_box("lamp_glow", cx, uf_y - 0.22, cz, 2.2, 0.04, 0.85, 0.5)

    # Front wall (z = +2.4) with WIDE OPEN AUTOMATIC SLIDING ENTRANCE DOORS (x: -1.8..+1.8)
    gf_front_openings = [
        (-14.6, -7.2, gf_y + 0.85, gf_y + 3.05),
        (-5.4, -2.4, gf_y + 0.25, gf_y + 3.05),
        (-1.8, 1.8, gf_y, gf_y + 2.95),           # WIDE OPEN SLIDING ENTRANCE
        (2.4, 5.4, gf_y + 0.25, gf_y + 3.05),
        (7.2, 14.6, gf_y + 0.85, gf_y + 3.05),
    ]
    add_wall_x(b, "cream_concrete", -16.0, 16.0, gf_y, uf_y, 2.4, wt, gf_front_openings, 0.28, dado_y=dado_gf)
    for wx0, wx1, wy0, wy1 in (
        (-14.6, -7.2, gf_y + 0.85, gf_y + 3.05),
        (-5.4, -2.4, gf_y + 0.25, gf_y + 3.05),
        (2.4, 5.4, gf_y + 0.25, gf_y + 3.05),
        (7.2, 14.6, gf_y + 0.85, gf_y + 3.05),
    ):
        b.add_box("blue_hospital_glass", (wx0 + wx1) * 0.5, (wy0 + wy1) * 0.5, 2.4, wx1 - wx0 - 0.08, wy1 - wy0 - 0.08, 0.05, 0.35)
        b.add_box("cream_concrete", (wx0 + wx1) * 0.5, wy0 - 0.04, 2.52, wx1 - wx0 + 0.16, 0.12, 0.32, 0.5)
    # Parted-open automatic sliding glass doors
    b.add_box("brushed_steel", 0.0, gf_y + 3.06, 2.48, 7.6, 0.22, 0.34, 0.5)
    for sx in (-1, 1):
        b.add_box("brushed_steel", sx * 1.84, gf_y + 1.48, 2.44, 0.10, 2.96, 0.28, 0.5)
        b.add_box("blue_hospital_glass", sx * 2.65, gf_y + 1.48, 2.58, 1.50, 2.86, 0.05, 0.4)
        b.add_box("brushed_steel", sx * 2.65, gf_y + 1.48, 2.60, 1.54, 0.08, 0.08, 0.5)
    b.add_box("white_timber", 0.0, gf_y + 3.55, 2.58, 0.90, 0.90, 0.08, 0.5)
    b.add_box("medical_red", 0.0, gf_y + 3.55, 2.64, 0.20, 0.64, 0.06, 0.5)
    b.add_box("medical_red", 0.0, gf_y + 3.55, 2.64, 0.64, 0.20, 0.06, 0.5)

    # Rear & Side exterior walls with dado split
    add_wall_x(b, "cream_concrete", -16.0, 16.0, gf_y, uf_y, -8.8, wt,
               [(-14.2, -8.2, gf_y + 0.95, gf_y + 2.95), (-4.0, 4.0, gf_y + 0.95, gf_y + 2.95),
                (8.2, 14.2, gf_y + 0.95, gf_y + 2.95)], 0.28, dado_y=dado_gf)
    for sx in (-1, 1):
        add_wall_z(b, "cream_concrete", sx * 16.0, gf_y, uf_y, -8.8, 2.4, wt,
                   [(-6.6, -4.0, gf_y + 0.95, gf_y + 2.95), (-1.4, 1.0, gf_y + 0.95, gf_y + 2.95)], 0.28, dado_y=dado_gf)

    # INTERIOR PARTITIONS WITH DADO SPLIT (clearly visible in cutaway!)
    add_wall_z(b, "cream_plaster", -6.2, gf_y, uf_y, -8.6, 2.2, 0.18,
               [(-3.2, 1.4, gf_y, gf_y + 3.00)], 0.30, dado_y=dado_gf)
    add_wall_z(b, "cream_plaster", 6.2, gf_y, uf_y, -8.6, 2.2, 0.18,
               [(-4.2, -1.2, gf_y, gf_y + 2.95)], 0.30, dado_y=dado_gf)
    add_wall_x(b, "cream_plaster", 6.3, 15.8, gf_y, uf_y, -1.2, 0.16,
               [(7.4, 8.9, gf_y, gf_y + 2.50), (12.2, 13.7, gf_y, gf_y + 2.50)], 0.30, dado_y=dado_gf)
    add_wall_z(b, "cream_plaster", 11.0, gf_y, uf_y, -1.1, 2.2, 0.16, [], 0.30, dado_y=dado_gf)
    add_wall_x(b, "cream_plaster", 6.3, 15.8, gf_y, uf_y, -4.2, 0.16,
               [(7.4, 8.9, gf_y, gf_y + 2.50), (12.2, 13.7, gf_y, gf_y + 2.50)], 0.30, dado_y=dado_gf)
    add_wall_z(b, "cream_plaster", 11.0, gf_y, uf_y, -8.6, -4.3, 0.16, [], 0.30, dado_y=dado_gf)
    add_wall_x(b, "cream_plaster", -6.1, 6.1, gf_y, uf_y, -4.2, 0.18,
               [(-1.1, 1.1, gf_y, gf_y + 2.80)], 0.30, dado_y=dado_gf)

    # Blue hospital wall bumper/dado rails along the central corridor
    b.add_box("hospital_blue", 11.0, gf_y + 0.92, -1.30, 9.2, 0.10, 0.05, 0.5)
    b.add_box("hospital_blue", 11.0, gf_y + 0.92, -4.10, 9.2, 0.10, 0.05, 0.5)

    # 3. GROUND FLOOR INTERIOR FURNISHINGS
    # A. Emergency Reception & Triage Counter
    b.add_box("cream_plaster", 0.0, gf_y + 0.54, -1.4, 6.4, 1.08, 0.72, 0.45)
    b.add_box("hospital_blue", 0.0, gf_y + 1.11, -1.4, 6.6, 0.07, 0.86, 0.45)
    b.add_box("cream_plaster", -3.0, gf_y + 0.54, -2.3, 0.72, 1.08, 1.8, 0.45)
    b.add_box("hospital_blue", -3.0, gf_y + 1.11, -2.3, 0.86, 0.07, 1.9, 0.45)
    for mx in (-1.8, 0.0, 1.8):
        b.add_box("dark_bronze_metal", mx, gf_y + 1.40, -1.55, 0.52, 0.36, 0.06, 0.6)
        b.add_box("brushed_steel", mx, gf_y + 1.18, -1.55, 0.10, 0.14, 0.10, 0.6)
        add_cyl(b, "dark_bronze_metal", mx, gf_y, -2.35, 0.20, 0.06, 0.46, 8)
        b.add_box("hospital_blue", mx, gf_y + 0.48, -2.35, 0.46, 0.07, 0.46, 0.6)
        b.add_box("hospital_blue", mx, gf_y + 0.76, -2.56, 0.46, 0.48, 0.07, 0.6)
    b.add_box("brushed_steel", 0.0, gf_y + 3.05, -1.35, 4.9, 0.94, 0.10, 0.5)
    add_upright_quad(b, "sign_hospital_interior",
                     (-2.4, gf_y + 2.62, -1.29), (2.4, gf_y + 2.62, -1.29),
                     (2.4, gf_y + 3.48, -1.29), (-2.4, gf_y + 3.48, -1.29))

    # B. Waiting Hall (4 rows of 5 linked hospital-blue chairs)
    for wz in (-6.4, -4.4, -2.2, 0.0):
        b.add_box("brushed_steel", -11.4, gf_y + 0.34, wz, 5.4, 0.08, 0.12, 0.5)
        for lx in (-13.8, -11.4, -9.0):
            b.add_box("brushed_steel", lx, gf_y + 0.18, wz, 0.08, 0.36, 0.48, 0.5)
        for sx_c in np.linspace(-13.6, -9.2, 5):
            b.add_box("hospital_blue", float(sx_c), gf_y + 0.44, wz, 0.52, 0.07, 0.48, 0.5)
            b.add_box("hospital_blue", float(sx_c), gf_y + 0.72, wz - 0.22, 0.52, 0.48, 0.07, 0.5)

    # C. 4 Open Examination / Consultation Rooms (Exam Bed + Stool + Counter/Sink + IV Stand + Curtain)
    exam_rooms = [
        (8.6, 0.55, False), (13.4, 0.55, False),
        (8.6, -6.4, True), (13.4, -6.4, True),
    ]
    for rx, rz, is_rear in exam_rooms:
        b.add_box("brushed_steel", rx + 0.75, gf_y + 0.56, rz, 0.90, 0.10, 2.05, 0.5)
        b.add_box("hospital_blue", rx + 0.75, gf_y + 0.68, rz, 0.86, 0.14, 2.00, 0.5)
        b.add_box("white_timber", rx + 0.75, gf_y + 0.79, rz + (-0.75 if is_rear else 0.75), 0.68, 0.10, 0.36, 0.5)
        for lx in (rx + 0.36, rx + 1.14):
            for lz in (rz - 0.88, rz + 0.88):
                add_cyl(b, "brushed_steel", lx, gf_y, lz, 0.03, 0.03, 0.55, 6)
        b.add_box("white_timber", rx - 1.35, gf_y + 0.44, rz, 0.60, 0.88, 1.85, 0.5)
        b.add_box("brushed_steel", rx - 1.35, gf_y + 0.90, rz, 0.64, 0.06, 1.90, 0.5)
        add_cyl(b, "brushed_steel", rx - 0.40, gf_y, rz, 0.18, 0.05, 0.48, 8)
        add_cyl(b, "hospital_blue", rx - 0.40, gf_y + 0.48, rz, 0.19, 0.19, 0.07, 10)
        # IV drip stand beside exam bed
        add_cyl(b, "brushed_steel", rx + 1.45, gf_y, rz - 0.65, 0.18, 0.04, 0.12, 8)
        add_cyl(b, "brushed_steel", rx + 1.45, gf_y + 0.12, rz - 0.65, 0.025, 0.02, 1.65, 8)
        b.add_box("brushed_steel", rx + 1.45, gf_y + 1.76, rz - 0.65, 0.36, 0.03, 0.03, 0.6)
        # Privacy curtain
        b.add_box("hospital_blue", rx + 0.12, gf_y + 1.55, rz + (-0.5 if is_rear else 0.5), 0.05, 1.95, 1.25, 0.5)

    # 4. UPPER 3 STORIES (y = 4.24 .. 16.24) — BRIGHT CREAM CONCRETE + BLUE-TINTED MULTI-PANE WINDOWS
    b.add_box("cream_concrete", 0.0, uf_y - 0.10, -3.2, 32.4, 0.24, 11.6, 0.28)
    b.add_box("cream_concrete", 0.0, 10.24, -3.3, 32.0, 12.0, 11.2, 0.24)
    for sx in (-1, 1):
        b.add_box("cream_concrete", sx * 15.2, 9.24, -3.2, 2.4, 17.6, 11.8, 0.28)
        b.add_box("blue_hospital_glass", sx * 15.2, 10.4, 2.74, 0.95, 10.4, 0.08, 0.4)

    for story in range(3):
        sy0 = uf_y + story * 4.00
        b.add_box("cream_concrete", 0.0, sy0 + 0.16, -2.9, 32.6, 0.34, 12.2, 0.26)
        b.add_box("cream_concrete", 0.0, sy0 + 3.45, 2.65, 27.6, 0.18, 0.65, 0.35)
        b.add_box("blue_hospital_glass", 0.0, sy0 + 2.15, 2.34, 27.2, 2.25, 0.08, 0.32)
        # Rhythmic cream-concrete vertical sun-breakers + crisp white steel horizontal mullions
        for fx in np.linspace(-13.2, 13.2, 23):
            b.add_box("cream_concrete", float(fx), sy0 + 2.10, 2.66, 0.15, 3.25, 0.68, 0.40)
        for my in (sy0 + 1.55, sy0 + 2.15, sy0 + 2.75):
            b.add_box("white_timber", 0.0, my, 2.42, 27.2, 0.06, 0.10, 0.5)
        b.add_box("blue_hospital_glass", 0.0, sy0 + 2.15, -8.94, 27.2, 2.15, 0.08, 0.32)
        for fx in np.linspace(-12.6, 12.6, 15):
            b.add_box("cream_concrete", float(fx), sy0 + 2.10, -9.12, 0.16, 3.20, 0.42, 0.40)
        for sx in (-1, 1):
            b.add_box("blue_hospital_glass", sx * 16.44, sy0 + 2.15, -3.2, 0.08, 2.15, 7.6, 0.35)
            for fz in np.linspace(-6.6, 0.2, 8):
                b.add_box("cream_concrete", sx * 16.66, sy0 + 2.10, float(fz), 0.48, 3.20, 0.15, 0.40)

    # Top roof slab, parapet & rooftop HVAC penthouse
    b.add_box("cream_concrete", 0.0, 16.40, -2.9, 32.8, 0.40, 12.4, 0.26)
    b.add_box("cream_concrete", 0.0, 16.99, 3.12, 32.8, 0.80, 0.32, 0.35)
    b.add_box("cream_concrete", 0.0, 16.99, -8.92, 32.8, 0.80, 0.32, 0.35)
    b.add_box("cream_concrete", 0.0, 17.84, -4.6, 12.4, 2.6, 5.2, 0.30)
    for hx in (-10.4, -7.6, 7.6, 10.4):
        b.add_box("brushed_steel", hx, 17.14, -4.6, 2.2, 1.1, 1.5, 0.5)
        add_cyl(b, "dark_bronze_metal", hx - 0.45, 17.69, -4.6, 0.36, 0.36, 0.22, 10)
        add_cyl(b, "dark_bronze_metal", hx + 0.45, 17.69, -4.6, 0.36, 0.36, 0.22, 10)

    # 5. WIDE CANTILEVERED AMBULANCE / PATIENT DROP-OFF CANOPY
    can_y = 4.98
    col_pts = [(-9.6, 5.8), (-3.8, 5.8), (3.8, 5.8), (9.6, 5.8), (-9.6, 11.4), (9.6, 11.4)]
    for cx, cz in col_pts:
        add_cyl(b, "brushed_steel", cx, 0.0, cz, 0.46, 0.46, 0.48, 12, 0.5)
        add_cyl(b, "cream_concrete", cx, 0.48, cz, 0.38, 0.38, 4.28, 14, 0.40)
        add_cyl(b, "brushed_steel", cx, 4.76, cz, 0.42, 0.52, 0.22, 12, 0.5)

    for gx in (-11.4, -9.6, -6.6, -3.8, 0.0, 3.8, 6.6, 9.6, 11.4):
        b.add_box("brushed_steel", gx, can_y + 0.08, 7.6, 0.24, 0.08, 10.6, 0.5)
        b.add_box("brushed_steel", gx, can_y + 0.46, 7.6, 0.24, 0.08, 10.6, 0.5)
        for tz in np.linspace(2.8, 11.6, 8):
            add_beam(b, "brushed_steel", (gx, can_y + 0.08, float(tz)), (gx, can_y + 0.46, float(tz) + 0.58), 0.030, 6)
            add_beam(b, "brushed_steel", (gx, can_y + 0.46, float(tz) + 0.58), (gx, can_y + 0.08, float(tz) + 1.16), 0.030, 6)
    for pz in (3.2, 5.8, 8.6, 11.4, 12.7):
        b.add_box("brushed_steel", 0.0, can_y + 0.38, pz, 23.6, 0.16, 0.18, 0.5)
    for tx in (-9.6, -3.8, 3.8, 9.6):
        add_beam(b, "brushed_steel", (tx, 8.44, 2.55), (tx, can_y + 0.54, 9.6), 0.048, 8)

    add_sloped_slab(b, "blue_hospital_glass",
                    (-11.8, can_y + 0.54, 12.85), (11.8, can_y + 0.54, 12.85),
                    (11.8, can_y + 0.74, 2.35), (-11.8, can_y + 0.74, 2.35), 0.08, 0.32)
    b.add_box("cream_concrete", 0.0, can_y + 0.46, 12.96, 24.0, 0.74, 0.26, 0.40)
    b.add_box("hospital_blue", 0.0, can_y + 0.84, 12.98, 24.1, 0.10, 0.30, 0.5)
    for sx in (-1, 1):
        b.add_box("cream_concrete", sx * 11.92, can_y + 0.52, 7.6, 0.24, 0.68, 10.8, 0.40)
    for lz in (4.6, 8.2, 10.8):
        for lx in (-7.2, -3.6, 0.0, 3.6, 7.2):
            b.add_box("lamp_glow", lx, can_y + 0.01, lz, 1.45, 0.04, 0.28, 0.6)

    ms_w, ms_h = 10.4, 1.66
    ms_yc = can_y + 0.96
    b.add_box("hospital_blue", 0.0, ms_yc, 13.06, ms_w + 0.26, ms_h + 0.20, 0.20, 0.5)
    add_upright_quad(b, "sign_parirenyatwa_main",
                     (-ms_w * 0.5, ms_yc - ms_h * 0.5, 13.18), (ms_w * 0.5, ms_yc - ms_h * 0.5, 13.18),
                     (ms_w * 0.5, ms_yc + ms_h * 0.5, 13.18), (-ms_w * 0.5, ms_yc + ms_h * 0.5, 13.18))

    # 6. Safety Bollards, Streetlamps, Benches & Jacarandas
    def add_bollard(bx, y0, bz):
        add_cyl(b, "brushed_steel", bx, y0, bz, 0.10, 0.10, 0.74, 10, 0.6)
        add_cyl(b, "medical_red", bx, y0 + 0.60, bz, 0.104, 0.104, 0.09, 10, 0.6)
        add_cyl(b, "lamp_glow", bx, y0 + 0.70, bz, 0.098, 0.098, 0.06, 10, 0.6)

    for bx in (-16.5, -14.2, -12.0, -7.8, -5.6, -2.4, 2.4, 5.6, 7.8, 12.0, 14.2, 16.5):
        add_bollard(bx, 0.11, 6.0)
    for sx in (-1, 1):
        for ox, oz in ((-0.85, 0.85), (0.85, 0.85), (-0.85, -0.85), (0.85, -0.85)):
            add_bollard(sx * 9.6 + ox, 0.0, 11.4 + oz)

    for lx in (-16.0, -11.5, 11.5, 16.0):
        add_streetlamp_clean(b, lx, 0.11, 5.8, height=5.2)
    for lx in (-11.0, 0.0, 11.0):
        add_streetlamp_clean(b, lx, 0.11, 17.5, height=5.2)

    for sx in (-1, 1):
        b.add_bench(sx * 13.5, 0.12, 4.8, rot_90=False)
        add_rich_jacaranda(b, sx * 17.8, 0.11, 4.2, scale=1.12, seed=60 + sx)
        add_rich_jacaranda(b, sx * 17.8, 0.11, 18.2, scale=1.08, seed=80 + sx)

    return b.export_glb(PARIRENYATWA_GLB, "Parirenyatwa_Hospital_Canopy", mat_lib)


# ==============================================================================
# GLB VERIFICATION + EXTERIOR & CUTAWAY INTERIOR PREVIEW RENDERER
# ==============================================================================
def load_glb_triangles(path: str):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, length = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67 and version == 2 and length == len(data)
    jlen, jtype = struct.unpack("<II", data[12:20])
    assert jtype == 0x4E4F534A
    g = json.loads(data[20:20 + jlen].decode("utf-8"))
    blen, btype = struct.unpack("<II", data[20 + jlen:28 + jlen])
    assert btype == 0x004E4942
    bin_data = data[28 + jlen:]

    def read_acc(idx):
        acc = g["accessors"][idx]
        bv = g["bufferViews"][acc["bufferView"]]
        off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        ctype = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[acc["componentType"]]
        nc = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[acc["type"]]
        arr = np.frombuffer(bin_data, dtype=ctype, count=acc["count"] * nc, offset=off)
        return arr.reshape((-1, nc)) if nc > 1 else arr

    tex_imgs = []
    for img in g.get("images", []):
        bv = g["bufferViews"][img["bufferView"]]
        raw = bin_data[bv.get("byteOffset", 0):bv.get("byteOffset", 0) + bv["byteLength"]]
        tex_imgs.append(np.array(Image.open(io.BytesIO(raw)).convert("RGB"), dtype=np.float32) / 255.0)

    mats = g.get("materials", [])
    tris = []
    all_pts = []
    for prim in g["meshes"][0]["primitives"]:
        pos = read_acc(prim["attributes"]["POSITION"])
        assert np.isfinite(pos).all(), f"Non-finite vertex in {path}"
        all_pts.append(pos)
        uvs = read_acc(prim["attributes"]["TEXCOORD_0"])
        idx = read_acc(prim["indices"])
        mat = mats[prim["material"]]
        src = g["textures"][mat["pbrMetallicRoughness"]["baseColorTexture"]["index"]]["source"]
        tex = tex_imgs[src]
        for k in range(0, len(idx) - 2, 3):
            i0, i1, i2 = int(idx[k]), int(idx[k + 1]), int(idx[k + 2])
            v0, v1, v2 = pos[i0], pos[i1], pos[i2]
            n = np.cross(v1 - v0, v2 - v0)
            ln = np.linalg.norm(n)
            if ln < 1e-8:
                continue
            n /= ln
            tris.append((v0, v1, v2, n, tex, uvs[i0], uvs[i1], uvs[i2]))
    pts = np.vstack(all_pts)
    return {
        "tris": tris,
        "bmin": pts.min(axis=0),
        "bmax": pts.max(axis=0),
        "n_tris": len(tris),
        "n_mats": len(mats),
        "n_tex": len(g.get("textures", [])),
        "bytes": len(data),
    }


def render_view(tris, cam_pos, target, width=760, height=480, clip_y_max=None, fov_scale=0.88):
    cam = np.array(cam_pos, dtype=np.float32)
    tgt = np.array(target, dtype=np.float32)
    fwd = tgt - cam
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0], dtype=np.float32))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    yy = np.linspace(0.0, 1.0, height)[:, None]
    img = np.zeros((height, width, 3), dtype=np.float32)
    img[:, :, 0] = 0.56 + 0.30 * yy
    img[:, :, 1] = 0.74 + 0.16 * yy
    img[:, :, 2] = 0.92 - 0.08 * yy
    zbuf = np.full((height, width), 1e9, dtype=np.float32)

    sun = np.array([0.45, 0.78, 0.44], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    f_len = width * fov_scale

    for v0, v1, v2, n, tex, u0, u1, u2 in tris:
        if clip_y_max is not None and (v0[1] > clip_y_max or v1[1] > clip_y_max or v2[1] > clip_y_max):
            continue
        if np.dot(n, cam - v0) <= 0.0:
            continue
        vs = np.stack([v0, v1, v2]) - cam
        cz = vs @ fwd
        if np.any(cz <= 0.15):
            continue
        cx = (vs @ right) / cz * f_len + width * 0.5
        cy = -(vs @ up) / cz * f_len + height * 0.52
        minx = max(0, int(math.floor(cx.min())))
        maxx = min(width - 1, int(math.ceil(cx.max())))
        miny = max(0, int(math.floor(cy.min())))
        maxy = min(height - 1, int(math.ceil(cy.max())))
        if minx > maxx or miny > maxy:
            continue
        denom = (cy[1] - cy[2]) * (cx[0] - cx[2]) + (cx[2] - cx[1]) * (cy[0] - cy[2])
        if abs(denom) < 1e-6:
            continue
        px = np.arange(minx, maxx + 1, dtype=np.float32)[None, :]
        py = np.arange(miny, maxy + 1, dtype=np.float32)[:, None]
        w0 = ((cy[1] - cy[2]) * (px - cx[2]) + (cx[2] - cx[1]) * (py - cy[2])) / denom
        w1 = ((cy[2] - cy[0]) * (px - cx[2]) + (cx[0] - cx[2]) * (py - cy[2])) / denom
        w2 = 1.0 - w0 - w1
        mask = (w0 >= -1e-4) & (w1 >= -1e-4) & (w2 >= -1e-4)
        if not np.any(mask):
            continue
        depth = w0 * cz[0] + w1 * cz[1] + w2 * cz[2]
        sub_z = zbuf[miny:maxy + 1, minx:maxx + 1]
        hit = mask & (depth < sub_z)
        if not np.any(hit):
            continue
        sub_z[hit] = depth[hit]
        ndotl = max(0.0, float(np.dot(n, sun)))
        shade = 0.42 + 0.14 * max(0.0, float(n[1])) + 0.54 * ndotl
        th, tw, _ = tex.shape
        uu = ((w0 * u0[0] + w1 * u1[0] + w2 * u2[0]) % 1.0) * (tw - 1)
        vv = ((w0 * u0[1] + w1 * u1[1] + w2 * u2[1]) % 1.0) * (th - 1)
        tx = np.clip(uu[hit].astype(np.int32), 0, tw - 1)
        ty = np.clip(vv[hit].astype(np.int32), 0, th - 1)
        sub_img = img[miny:maxy + 1, minx:maxx + 1]
        sub_img[hit] = np.clip(tex[ty, tx] * shade, 0.0, 1.0)

    return np.clip(img * 255.0, 0, 255).astype(np.uint8)


def save_preview_pair(glb_path: str, prefix: str, ext_cam, ext_tgt, cut_cam, cut_tgt, cut_y_max: float):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    info = load_glb_triangles(glb_path)
    ext_img = render_view(info["tris"], ext_cam, ext_tgt, width=760, height=480)
    cut_img = render_view(info["tris"], cut_cam, cut_tgt, width=760, height=480, clip_y_max=cut_y_max)

    ext_path = os.path.join(PREVIEW_DIR, f"{prefix}_exterior.png")
    cut_path = os.path.join(PREVIEW_DIR, f"{prefix}_interior_cutaway.png")
    Image.fromarray(ext_img).save(ext_path, optimize=True)
    Image.fromarray(cut_img).save(cut_path, optimize=True)
    return info, ext_path, cut_path


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    mat_lib = make_material_library(512)

    build_harare_sports_club_pavilion(mat_lib)
    build_parirenyatwa_canopy(mat_lib)

    p_info, p_ext, p_cut = save_preview_pair(
        PAVILION_GLB, "harare_sports_club_pavilion",
        ext_cam=(22.0, 11.5, 29.0), ext_tgt=(0.0, 4.8, 1.0),
        cut_cam=(13.5, 16.0, 14.5), cut_tgt=(0.0, 1.2, -1.8),
        cut_y_max=4.15,
    )
    h_info, h_ext, h_cut = save_preview_pair(
        PARIRENYATWA_GLB, "parirenyatwa_canopy",
        ext_cam=(24.0, 12.0, 32.0), ext_tgt=(0.0, 6.2, 2.5),
        cut_cam=(14.5, 17.5, 14.5), cut_tgt=(0.0, 1.0, -2.5),
        cut_y_max=3.95,
    )

    for label, info, ep, cp in (
        ("harare_sports_club_pavilion.glb", p_info, p_ext, p_cut),
        ("parirenyatwa_canopy.glb", h_info, h_ext, h_cut),
    ):
        dims = [round(float(info["bmax"][i] - info["bmin"][i]), 2) for i in range(3)]
        print(json.dumps({
            "file": label,
            "tris": info["n_tris"],
            "materials": info["n_mats"],
            "textures": info["n_tex"],
            "bytes": info["bytes"],
            "dims_m_xyz": dims,
            "exterior_preview": ep,
            "cutaway_preview": cp,
        }, indent=2))
        assert info["n_tex"] >= 12


if __name__ == "__main__":
    main()
