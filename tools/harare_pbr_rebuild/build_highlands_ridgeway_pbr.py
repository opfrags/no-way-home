#!/usr/bin/env python3
"""
Reference-Locked + 1:1 Walkable Interior Architectural PBR GLB Builder for
Highlands Park & Ridgeway's 4 Hero Landmarks (Harare, Zimbabwe):

  1. ridgeway/ridgeway_north_estate_villa.glb     (Crew Safehouse — 2-story walkable villa)
  2. ridgeway/ridgeway_corner_veranda.glb         (Colonial-revival walkable veranda café/house)
  3. highlands_park/highlands_park_mall_pavilion.glb (Sunlit modern retail pavilion, 3 shops + corridor)
  4. highlands_park/highlands_enterprise_gate.glb (Suburban/commercial security gatehouse + guard booth)

Strict 1:1 meter scale (1 unit = 1 meter), 2.4m+ open doorways, bright sunlit Harare materials,
zero black/dark ground slabs, zero inverted normals. Strictly local (zero GitHub pushes).
"""

import io
import json
import math
import os
import struct
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
if SCRIPT_DIR not in sys.path:
    sys.path.insert(0, SCRIPT_DIR)

from harare_pbr_kit import (
    ArchitecturalBuilder,
    height_to_normal,
    make_material_library,
    png_bytes,
)

HIGHLANDS_OUT_DIR = os.path.join(SCRIPT_DIR, "assets", "blender", "highlands_park")
RIDGEWAY_OUT_DIR = os.path.join(SCRIPT_DIR, "assets", "blender", "ridgeway")
PREVIEW_DIR = os.path.join(SCRIPT_DIR, "previews")

FONT_PATHS = [
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/texmf/fonts/opentype/public/tex-gyre/texgyreheros-bold.otf",
]


def _load_font(size: int):
    for fp in FONT_PATHS:
        if os.path.exists(fp):
            try:
                return ImageFont.truetype(fp, size)
            except Exception:
                pass
    return ImageFont.load_default()


# ---------------------------------------------------------------------------
# Bright Sunlit Harare Procedural PBR Material Library
# ---------------------------------------------------------------------------

def _pack_pbr(albedo: np.ndarray, height: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    h_px, w_px = height.shape
    alb_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(height, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full((h_px, w_px), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(alb_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_sunlit_harare_materials(size: int = 512):
    """Bright, warm, sunlit Harare architectural PBR materials (no dark/black slabs)."""
    rng = np.random.default_rng(808)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Sunlit Harare Ivory/Cream Exterior Plaster
    trowel = 0.018 * np.sin(x * 0.045 + np.cos(y * 0.04) * 1.6) + rng.normal(0.0, 0.012, (size, size))
    alb = np.stack([0.94 + trowel, 0.90 + trowel * 0.9, 0.82 + trowel * 0.8], axis=-1)
    mats["sunlit_plaster"] = _pack_pbr(alb, 0.65 + trowel * 2.2, np.clip(0.82 + trowel, 0.70, 0.94), np.zeros((size, size)), 1.8)

    # 2. Bright Interior Eggshell Plaster (walls & ceilings)
    n_int = rng.normal(0.0, 0.009, (size, size))
    alb = np.stack([0.96 + n_int, 0.94 + n_int, 0.89 + n_int], axis=-1)
    mats["interior_plaster"] = _pack_pbr(alb, 0.60 + n_int * 1.5, np.full((size, size), 0.80), np.zeros((size, size)), 1.2)

    # 3. Sunlit Architectural Light Concrete (bright warm grey-buff)
    sy = ((y % 128) < 2).astype(np.float32)
    sx = ((x % 128) < 2).astype(np.float32)
    nc = rng.normal(0.0, 0.022, (size, size))
    cb = 0.82 + nc - 0.05 * sy - 0.04 * sx
    alb = np.stack([cb * 1.01, cb * 0.99, cb * 0.95], axis=-1)
    mats["sunlit_concrete"] = _pack_pbr(alb, 0.70 + nc * 1.5 - 0.25 * sy - 0.20 * sx, np.clip(0.76 + nc, 0.62, 0.90), np.zeros((size, size)), 2.0)

    # 4. Sunlit Travertine / Sandstone Interlocking Paving (driveways, courtyards, lanes)
    pm = (x % 32 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.032, (16, 8))[(x // 32) % 16, (y // 64) % 8]
    gr = rng.normal(0.0, 0.016, (size, size))
    alb = np.stack([
        np.where(pm, 0.62, 0.84 + pv + gr),
        np.where(pm, 0.58, 0.78 + pv * 0.9 + gr),
        np.where(pm, 0.52, 0.68 + pv * 0.8 + gr),
    ], axis=-1)
    mats["travertine_paving"] = _pack_pbr(alb, np.where(pm, 0.25, 0.80 + gr), np.where(pm, 0.92, 0.78), np.zeros((size, size)), 2.4)

    # 5. Sunlit Cream Porcelain Interior Floor Tile
    tm = (x % 64 < 2) | (y % 64 < 2)
    tv = rng.normal(0.0, 0.014, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    alb = np.stack([
        np.where(tm, 0.76, 0.92 + tv),
        np.where(tm, 0.73, 0.89 + tv),
        np.where(tm, 0.68, 0.83 + tv),
    ], axis=-1)
    mats["interior_tile"] = _pack_pbr(alb, np.where(tm, 0.35, 0.82), np.where(tm, 0.85, 0.32), np.zeros((size, size)), 1.6)

    # 6. Warm Sunlit Zimbabwean Mukwa / Teak Timber (floors, pergolas, furniture)
    plank = (y % 48) < 2
    grain_w = 0.03 * np.sin(x * 0.07 + rng.normal(0.0, 0.018, (size, size)))
    alb = np.stack([
        np.where(plank, 0.42, 0.66 + grain_w),
        np.where(plank, 0.28, 0.46 + grain_w * 0.75),
        np.where(plank, 0.16, 0.28 + grain_w * 0.55),
    ], axis=-1)
    mats["parquet_wood"] = _pack_pbr(alb, np.where(plank, 0.28, 0.76 + grain_w * 1.8), np.full((size, size), 0.52), np.zeros((size, size)), 2.0)

    # 7. Sunlit Harare Face Brick
    rows, cols = 16, 8
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.045, (rows, cols))[ri % rows, ci % cols]
    alb = np.stack([
        np.where(mortar, 0.74, 0.74 + bvar + gr),
        np.where(mortar, 0.71, 0.43 + bvar * 0.65 + gr),
        np.where(mortar, 0.65, 0.30 + bvar * 0.45 + gr),
    ], axis=-1)
    mats["harare_brick"] = _pack_pbr(alb, np.where(mortar, 0.25, 0.80 + gr), np.where(mortar, 0.90, 0.76), np.zeros((size, size)), 2.8)

    # 8. Bright Terracotta Clay Roof Tiles
    tcols, trows = 16, 8
    tcw, trh = size // tcols, size // trows
    wave = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / tcw))
    lap = ((y % trh) < 4).astype(np.float32)
    tvar = rng.normal(0.0, 0.038, (trows, tcols))[(y // trh) % trows, (x // tcw) % tcols]
    alb = np.stack([
        0.74 + 0.09 * wave + tvar + gr - 0.12 * lap,
        0.37 + 0.06 * wave + tvar * 0.6 + gr - 0.08 * lap,
        0.23 + 0.04 * wave + tvar * 0.4 + gr - 0.06 * lap,
    ], axis=-1)
    mats["terracotta_tile"] = _pack_pbr(alb, 0.35 + 0.52 * wave - 0.24 * lap + gr, np.clip(0.72 - 0.08 * wave, 0.52, 0.88), np.zeros((size, size)), 3.0)

    # 9. Sunlit Corrugated Heritage Roof (bright galvanized silver-sage)
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    alb = np.stack([0.62 + 0.14 * rib, 0.66 + 0.14 * rib, 0.68 + 0.14 * rib], axis=-1)
    mats["sunlit_corrugated"] = _pack_pbr(alb, 0.30 + 0.55 * rib, np.full((size, size), 0.38), np.full((size, size), 0.68), 3.0)

    # 10. Sunlit Suburban Harare Lawn
    stripe = 0.032 * np.sin(x * (2.0 * math.pi / 128.0))
    blade = rng.normal(0.0, 0.04, (size, size))
    alb = np.stack([0.34 + stripe + blade * 0.5, 0.58 + stripe * 1.3 + blade * 0.8, 0.25 + stripe * 0.4 + blade * 0.4], axis=-1)
    mats["sunlit_lawn"] = _pack_pbr(alb, 0.50 + blade * 2.2, np.full((size, size), 0.88), np.zeros((size, size)), 2.0)

    # 11. Sunlit Tropical Shrubs / Hedges
    leaf = rng.normal(0.0, 0.065, (size, size)) + 0.04 * np.sin(x * 0.16) * np.cos(y * 0.16)
    alb = np.stack([0.22 + leaf * 0.5, 0.48 + leaf * 0.9, 0.20 + leaf * 0.4], axis=-1)
    mats["lush_foliage"] = _pack_pbr(alb, 0.50 + leaf * 2.6, np.full((size, size), 0.82), np.zeros((size, size)), 2.4)

    # 12. Sunlit Sky-Reflective Glazing
    px = (x % 64) < 3
    py = (y % 128) < 3
    frame = px | py
    sky = 0.16 * (1.0 - (y % 128) / 128.0)
    alb = np.stack([
        np.where(frame, 0.34, 0.54 + sky * 0.5),
        np.where(frame, 0.36, 0.72 + sky * 0.6),
        np.where(frame, 0.38, 0.84 + sky * 0.6),
    ], axis=-1)
    mats["sky_glass"] = _pack_pbr(alb, np.where(frame, 0.85, 0.45), np.where(frame, 0.38, 0.09), np.where(frame, 0.75, 0.28), 1.8)

    # 13. Warm Architectural Bronze Metal (medium-dark anodized, never pitch black)
    br = rng.normal(0.0, 0.012, (size, 1)) + rng.normal(0.0, 0.008, (size, size))
    alb = np.stack([0.33 + br, 0.29 + br, 0.25 + br], axis=-1)
    mats["bronze_trim"] = _pack_pbr(alb, 0.5 + br * 1.6, np.clip(0.32 + br, 0.20, 0.46), np.full((size, size), 0.82), 1.4)

    # 14. Brushed Satin Aluminum / Steel
    alb = np.stack([0.78 + br, 0.80 + br, 0.83 + br], axis=-1)
    mats["satin_steel"] = _pack_pbr(alb, 0.5 + br * 1.5, np.clip(0.28 + br, 0.18, 0.42), np.full((size, size), 0.86), 1.4)

    # 15. Sparkling Turquoise Swimming Pool Water
    wave_w = 0.05 * np.sin(x * 0.11 + y * 0.09) + 0.04 * np.cos(x * 0.08 - y * 0.13)
    alb = np.stack([0.22 + wave_w, 0.72 + wave_w * 1.2, 0.83 + wave_w * 1.1], axis=-1)
    mats["water_pool"] = _pack_pbr(alb, 0.5 + wave_w * 2.5, np.full((size, size), 0.08), np.full((size, size), 0.12), 1.6)

    # 16. Sunlit Jacaranda Lavender-Violet Blossom Canopy
    j_leaf = rng.normal(0.0, 0.07, (size, size))
    purple = (rng.random((size, size)) > 0.22).astype(np.float32)
    alb = np.stack([
        np.where(purple > 0.5, 0.62 + j_leaf, 0.30 + j_leaf * 0.5),
        np.where(purple > 0.5, 0.44 + j_leaf * 0.7, 0.52 + j_leaf * 0.6),
        np.where(purple > 0.5, 0.82 + j_leaf, 0.26 + j_leaf * 0.4),
    ], axis=-1)
    mats["jacaranda_canopy"] = _pack_pbr(alb, 0.5 + j_leaf * 2.2, np.full((size, size), 0.82), np.zeros((size, size)), 2.2)

    # 17. Warm Sunlit Interior Fabric / Upholstery (sand/terracotta linen)
    weave = 0.02 * (np.sin(x * 0.45) + np.sin(y * 0.45))
    alb = np.stack([0.84 + weave, 0.77 + weave, 0.66 + weave], axis=-1)
    mats["linen_fabric"] = _pack_pbr(alb, 0.5 + weave * 2.0, np.full((size, size), 0.88), np.zeros((size, size)), 1.6)

    # 18. Warm Architectural Ceiling / Accent Light
    alb = np.stack([np.full((size, size), 0.99), np.full((size, size), 0.95), np.full((size, size), 0.82)], axis=-1)
    mats["warm_light"] = _pack_pbr(alb, np.full((size, size), 0.5), np.full((size, size), 0.15), np.full((size, size), 0.05), 0.6)

    return mats


def make_highres_sign_material(
    title: str,
    subtitle: str = "",
    bg_rgb=(42, 48, 56),
    fg_rgb=(252, 236, 182),
    sub_rgb=(218, 206, 168),
    border_rgb=(212, 178, 102),
    w: int = 1024,
    h: int = 256,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([10, 10, w - 11, h - 11], outline=border_rgb, width=6)
    f_title = _load_font(74 if len(title) <= 16 else 56)
    f_sub = _load_font(30)
    tb = draw.textbbox((0, 0), title, font=f_title)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx = (w - tw) // 2
    ty = (h - th) // 2 - (22 if subtitle else 4)
    draw.text((tx, ty), title, fill=fg_rgb, font=f_title)
    if subtitle:
        sb = draw.textbbox((0, 0), subtitle, font=f_sub)
        sw = sb[2] - sb[0]
        draw.text(((w - sw) // 2, ty + th + 18), subtitle, fill=sub_rgb, font=f_sub)
    arr = np.array(img, dtype=np.uint8)
    luma = arr.mean(axis=-1).astype(np.float32) / 255.0
    nrm = height_to_normal(0.5 + 0.30 * luma, 1.6)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 68, np.uint8), np.full((h, w), 110, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_safehouse_map_board(w: int = 512, h: int = 320):
    """Tactical Harare city map planning board for the Ridgeway North Crew Safehouse."""
    img = Image.new("RGB", (w, h), (235, 228, 210))
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=(82, 62, 42), width=6)
    # Grid streets of Harare
    for gx in range(36, w - 30, 44):
        draw.line([(gx, 32), (gx, h - 32)], fill=(185, 178, 160), width=2)
    for gy in range(44, h - 30, 38):
        draw.line([(28, gy), (w - 28, gy)], fill=(185, 178, 160), width=2)
    # Major arterial roads (Enterprise Rd, Samora Machel Ave, Borrowdale Rd)
    draw.line([(40, 240), (460, 72)], fill=(195, 110, 72), width=5)
    draw.line([(60, 170), (450, 178)], fill=(195, 110, 72), width=4)
    draw.line([(220, 42), (255, 285)], fill=(115, 145, 185), width=4)
    # Tactical red pins & route connections
    pins = [(120, 210), (245, 165), (365, 108), (310, 230)]
    for i in range(len(pins) - 1):
        draw.line([pins[i], pins[i + 1]], fill=(205, 52, 42), width=3)
    for px, py in pins:
        draw.ellipse([px - 9, py - 9, px + 9, py + 9], fill=(215, 48, 38), outline=(255, 245, 220), width=2)
    f = _load_font(22)
    draw.text((28, 18), "HARARE OPS — RIDGEWAY SAFEHOUSE", fill=(45, 38, 32), font=f)
    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 140, np.uint8), np.full((h, w), 10, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


# ---------------------------------------------------------------------------
# Walkable Architectural Builder (Outward Normals Guaranteed!)
# ---------------------------------------------------------------------------

class WalkableArchitecturalBuilder(ArchitecturalBuilder):
    """Fixes harare_pbr_kit's inverted cylinder side normals and provides true
    hollow walkable rooms, 2.4m+ open doorways, open stairwells, staircases,
    furniture, hipped roofs, and lush Harare jacarandas."""

    def add_cylinder(self, mat, cx, y0, cz, r_bot, r_top, height, segs=14, uv_scale=0.35, cap_top=True, cap_bot=False):
        """Outward-facing cylinder (overrides harare_pbr_kit's inverted side winding)."""
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
            p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
            p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
            p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
            # Reversed horizontal order (p1, p0, p3, p2) produces outward radial normals!
            self.add_quad(mat, p1, p0, p3, p2, uv_scale)
        if cap_top and r_top > 1e-4:
            pos, norm, uv, idx = self._b(mat)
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
            pos, norm, uv, idx = self._b(mat)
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

    def add_uv_quad(self, mat, p0, p1, p2, p3):
        """Upright glTF UV quad: p0=BL, p1=BR, p2=TR, p3=TL."""
        pos, norm, uv, idx = self._b(mat)
        v0, v1, v2, v3 = np.array(p0, float), np.array(p1, float), np.array(p2, float), np.array(p3, float)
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

    def add_beam(self, mat, p0, p1, w=0.16, h=0.16, uv_scale=0.35):
        """3D oriented rectangular beam with outward normals on all 6 faces."""
        a = np.array(p0, dtype=float)
        b = np.array(p1, dtype=float)
        d = b - a
        length = np.linalg.norm(d)
        if length < 1e-5:
            return
        axis = d / length
        up_ref = np.array([0.0, 1.0, 0.0]) if abs(axis[1]) < 0.94 else np.array([1.0, 0.0, 0.0])
        side = np.cross(axis, up_ref)
        side /= np.linalg.norm(side)
        up = np.cross(side, axis)
        up /= np.linalg.norm(up)
        hw, hh = w * 0.5, h * 0.5
        c00 = a - side * hw - up * hh
        c10 = a + side * hw - up * hh
        c11 = a + side * hw + up * hh
        c01 = a - side * hw + up * hh
        d00 = b - side * hw - up * hh
        d10 = b + side * hw - up * hh
        d11 = b + side * hw + up * hh
        d01 = b - side * hw + up * hh
        self.add_quad(mat, c00, d00, d01, c01, uv_scale)
        self.add_quad(mat, c10, c11, d11, d10, uv_scale)
        self.add_quad(mat, c01, d01, d11, c11, uv_scale)
        self.add_quad(mat, c00, c10, d10, d00, uv_scale)
        self.add_quad(mat, c00, c01, c11, c10, uv_scale)
        self.add_quad(mat, d00, d10, d11, d01, uv_scale)

    def add_wall_x(
        self,
        mat: str,
        x0: float,
        x1: float,
        z_center: float,
        y0: float,
        height: float,
        thickness: float = 0.24,
        openings=None,
        frame_mat: str = "parquet_wood",
        glass_mat: str = "sky_glass",
        uv_scale: float = 0.28,
    ):
        """Builds a solid 3D wall running along X from x0 to x1 at z_center, carving
        real physical open doorways and framed windows.
        openings: list of dicts {cx, w, y_bot, y_top, kind='door'|'window'|'open'}."""
        if x1 < x0:
            x0, x1 = x1, x0
        ops = sorted(openings or [], key=lambda o: o["cx"] - o["w"] * 0.5)
        cur_x = x0
        for op in ops:
            ox0 = max(x0, op["cx"] - op["w"] * 0.5)
            ox1 = min(x1, op["cx"] + op["w"] * 0.5)
            if ox0 > cur_x + 0.02:
                self.add_box(mat, 0.5 * (cur_x + ox0), y0 + height * 0.5, z_center, ox0 - cur_x, height, thickness, uv_scale)
            ow = ox1 - ox0
            yb = op.get("y_bot", 0.0)
            yt = min(height, op.get("y_top", 2.45))
            # Wall below opening (for windows)
            if yb > 0.02:
                self.add_box(mat, 0.5 * (ox0 + ox1), y0 + yb * 0.5, z_center, ow, yb, thickness, uv_scale)
            # Wall header above opening
            if yt < height - 0.02:
                hh = height - yt
                self.add_box(mat, 0.5 * (ox0 + ox1), y0 + yt + hh * 0.5, z_center, ow, hh, thickness, uv_scale)
            kind = op.get("kind", "door")
            # Frame jambs & lintel (leaving the doorway 100% open!)
            ft = 0.07
            if kind in ("door", "window"):
                self.add_box(frame_mat, ox0 + ft * 0.5, y0 + 0.5 * (yb + yt), z_center, ft, yt - yb, thickness + 0.04, 0.5)
                self.add_box(frame_mat, ox1 - ft * 0.5, y0 + 0.5 * (yb + yt), z_center, ft, yt - yb, thickness + 0.04, 0.5)
                self.add_box(frame_mat, 0.5 * (ox0 + ox1), y0 + yt - ft * 0.5, z_center, ow, ft, thickness + 0.05, 0.5)
            if kind == "window":
                self.add_box("sunlit_concrete", 0.5 * (ox0 + ox1), y0 + yb + 0.04, z_center, ow + 0.16, 0.09, thickness + 0.14, 0.4)
                # Glazed pane + central mullion
                self.add_box(glass_mat, 0.5 * (ox0 + ox1), y0 + 0.5 * (yb + yt), z_center, ow - ft * 2.0, yt - yb - ft * 1.5, 0.04, 0.4)
                self.add_box(frame_mat, 0.5 * (ox0 + ox1), y0 + 0.5 * (yb + yt), z_center, 0.045, yt - yb - ft, 0.07, 0.6)
                self.add_box(frame_mat, 0.5 * (ox0 + ox1), y0 + 0.5 * (yb + yt), z_center, ow - ft, 0.045, 0.07, 0.6)
            elif kind == "door" and op.get("open_leaf", False):
                # Swung-open door leaf tucked cleanly against interior wall (out of walk path)
                leaf_w = min(0.92, ow * 0.48)
                self.add_box(frame_mat, ox0 + 0.09, y0 + (yt - yb) * 0.5, z_center - leaf_w * 0.5 - thickness * 0.5, 0.05, yt - yb - 0.06, leaf_w, 0.5)
            cur_x = max(cur_x, ox1)
        if x1 > cur_x + 0.02:
            self.add_box(mat, 0.5 * (cur_x + x1), y0 + height * 0.5, z_center, x1 - cur_x, height, thickness, uv_scale)

    def add_wall_z(
        self,
        mat: str,
        z0: float,
        z1: float,
        x_center: float,
        y0: float,
        height: float,
        thickness: float = 0.24,
        openings=None,
        frame_mat: str = "parquet_wood",
        glass_mat: str = "sky_glass",
        uv_scale: float = 0.28,
    ):
        """Builds a solid 3D wall running along Z from z0 to z1 at x_center, carving
        real physical open doorways and framed windows."""
        if z1 < z0:
            z0, z1 = z1, z0
        ops = sorted(openings or [], key=lambda o: o["cz"] - o["w"] * 0.5)
        cur_z = z0
        for op in ops:
            oz0 = max(z0, op["cz"] - op["w"] * 0.5)
            oz1 = min(z1, op["cz"] + op["w"] * 0.5)
            if oz0 > cur_z + 0.02:
                self.add_box(mat, x_center, y0 + height * 0.5, 0.5 * (cur_z + oz0), thickness, height, oz0 - cur_z, uv_scale)
            ow = oz1 - oz0
            yb = op.get("y_bot", 0.0)
            yt = min(height, op.get("y_top", 2.45))
            if yb > 0.02:
                self.add_box(mat, x_center, y0 + yb * 0.5, 0.5 * (oz0 + oz1), thickness, yb, ow, uv_scale)
            if yt < height - 0.02:
                hh = height - yt
                self.add_box(mat, x_center, y0 + yt + hh * 0.5, 0.5 * (oz0 + oz1), thickness, hh, ow, uv_scale)
            kind = op.get("kind", "door")
            ft = 0.07
            if kind in ("door", "window"):
                self.add_box(frame_mat, x_center, y0 + 0.5 * (yb + yt), oz0 + ft * 0.5, thickness + 0.04, yt - yb, ft, 0.5)
                self.add_box(frame_mat, x_center, y0 + 0.5 * (yb + yt), oz1 - ft * 0.5, thickness + 0.04, yt - yb, ft, 0.5)
                self.add_box(frame_mat, x_center, y0 + yt - ft * 0.5, 0.5 * (oz0 + oz1), thickness + 0.05, ft, ow, 0.5)
            if kind == "window":
                self.add_box("sunlit_concrete", x_center, y0 + yb + 0.04, 0.5 * (oz0 + oz1), thickness + 0.14, 0.09, ow + 0.16, 0.4)
                self.add_box(glass_mat, x_center, y0 + 0.5 * (yb + yt), 0.5 * (oz0 + oz1), 0.04, yt - yb - ft * 1.5, ow - ft * 2.0, 0.4)
                self.add_box(frame_mat, x_center, y0 + 0.5 * (yb + yt), 0.5 * (oz0 + oz1), 0.07, yt - yb - ft, 0.045, 0.6)
                self.add_box(frame_mat, x_center, y0 + 0.5 * (yb + yt), 0.5 * (oz0 + oz1), 0.07, 0.045, ow - ft, 0.6)
            cur_z = max(cur_z, oz1)
        if z1 > cur_z + 0.02:
            self.add_box(mat, x_center, y0 + height * 0.5, 0.5 * (cur_z + z1), thickness, height, z1 - cur_z, uv_scale)

    def add_slab_with_hole(self, mat, x0, x1, z0, z1, y0, thickness, hole=None, uv_scale=0.30):
        """Builds a floor/ceiling slab with an optional rectangular stairwell cutout
        hole=(hx0, hx1, hz0, hz1)."""
        yc = y0 + thickness * 0.5
        if hole is None:
            self.add_box(mat, 0.5 * (x0 + x1), yc, 0.5 * (z0 + z1), x1 - x0, thickness, z1 - z0, uv_scale)
            return
        hx0, hx1, hz0, hz1 = hole
        # Left strip (x0..hx0)
        if hx0 > x0 + 0.02:
            self.add_box(mat, 0.5 * (x0 + hx0), yc, 0.5 * (z0 + z1), hx0 - x0, thickness, z1 - z0, uv_scale)
        # Right strip (hx1..x1)
        if x1 > hx1 + 0.02:
            self.add_box(mat, 0.5 * (hx1 + x1), yc, 0.5 * (z0 + z1), x1 - hx1, thickness, z1 - z0, uv_scale)
        # Back strip (z0..hz0) between hx0..hx1
        if hz0 > z0 + 0.02:
            self.add_box(mat, 0.5 * (hx0 + hx1), yc, 0.5 * (z0 + hz0), hx1 - hx0, thickness, hz0 - z0, uv_scale)
        # Front strip (hz1..z1) between hx0..hx1
        if z1 > hz1 + 0.02:
            self.add_box(mat, 0.5 * (hx0 + hx1), yc, 0.5 * (hz1 + z1), hx1 - hx0, thickness, z1 - hz1, uv_scale)

    def add_walkable_staircase(self, tread_mat, rail_mat, cx, y0, z_start, width, total_rise, total_run, steps=16, go_neg_z=True):
        """Ergonomic 1:1 walkable staircase rising along Z with treads, stringers, and handrails."""
        step_h = total_rise / float(steps)
        step_d = total_run / float(steps)
        sgn = -1.0 if go_neg_z else 1.0
        for i in range(steps):
            sy = y0 + (i + 0.5) * step_h
            sz = z_start + sgn * (i + 0.5) * step_d
            # Solid step riser + tread
            self.add_box(tread_mat, cx, sy, sz, width, step_h, step_d + 0.04, 0.5)
            # Subtle tread nosing
            self.add_box("bronze_trim", cx, y0 + (i + 1) * step_h + 0.01, sz - sgn * step_d * 0.45, width, 0.02, 0.04, 0.8)
        # Side stringer beams & sloped handrails
        z_end = z_start + sgn * total_run
        for side in (-1.0, 1.0):
            rx = cx + side * (width * 0.5 + 0.04)
            self.add_beam(rail_mat, (rx, y0 + 0.12, z_start), (rx, y0 + total_rise + 0.12, z_end), 0.07, 0.22)
            self.add_beam(rail_mat, (rx, y0 + 0.96, z_start), (rx, y0 + total_rise + 0.96, z_end), 0.06, 0.06)
            for pi in range(0, steps + 1, 3):
                t = pi / float(steps)
                py = y0 + t * total_rise
                pz = z_start + sgn * t * total_run
                self.add_box(rail_mat, rx, py + 0.52, pz, 0.04, 0.92, 0.04, 0.8)

    def add_hip_roof(self, roof_mat, soffit_mat, fascia_mat, cx, y0, cz, sx, sz, ridge_h, overhang=0.80, ridge_inset=None, fascia_h=0.22, uv_scale=0.30):
        """Full 3D hipped roof with soffit underside, fascia boards, outward-facing slopes, and ridge/hip caps."""
        wx = sx + 2.0 * overhang
        wz = sz + 2.0 * overhang
        hx, hz = wx * 0.5, wz * 0.5
        if ridge_inset is None:
            ridge_inset = min(hx, hz) * 0.85
        e_fl = (cx - hx, y0 + fascia_h, cz + hz)
        e_fr = (cx + hx, y0 + fascia_h, cz + hz)
        e_br = (cx + hx, y0 + fascia_h, cz - hz)
        e_bl = (cx - hx, y0 + fascia_h, cz - hz)
        if wx >= wz:
            rx = max(0.05, hx - ridge_inset)
            r0 = (cx - rx, y0 + fascia_h + ridge_h, cz)
            r1 = (cx + rx, y0 + fascia_h + ridge_h, cz)
            self.add_quad(roof_mat, e_fl, e_fr, r1, r0, uv_scale)
            self.add_quad(roof_mat, e_br, e_bl, r0, r1, uv_scale)
            self.add_tri(roof_mat, e_fr, e_br, r1, uv_scale)
            self.add_tri(roof_mat, e_bl, e_fl, r0, uv_scale)
            self.add_beam(fascia_mat, r0, r1, 0.22, 0.16, 0.5)
            for corner, rpt in ((e_fl, r0), (e_bl, r0), (e_fr, r1), (e_br, r1)):
                self.add_beam(fascia_mat, corner, rpt, 0.15, 0.14, 0.5)
        else:
            rz = max(0.05, hz - ridge_inset)
            r0 = (cx, y0 + fascia_h + ridge_h, cz - rz)
            r1 = (cx, y0 + fascia_h + ridge_h, cz + rz)
            self.add_quad(roof_mat, e_fr, e_br, r0, r1, uv_scale)
            self.add_quad(roof_mat, e_bl, e_fl, r1, r0, uv_scale)
            self.add_tri(roof_mat, e_fl, e_fr, r1, uv_scale)
            self.add_tri(roof_mat, e_br, e_bl, r0, uv_scale)
            self.add_beam(fascia_mat, r0, r1, 0.22, 0.16, 0.5)
            for corner, rpt in ((e_fl, r1), (e_fr, r1), (e_bl, r0), (e_br, r0)):
                self.add_beam(fascia_mat, corner, rpt, 0.15, 0.14, 0.5)
        # Soffit & perimeter fascia
        self.add_box(soffit_mat, cx, y0 + fascia_h * 0.5, cz, wx - 0.06, fascia_h * 0.85, wz - 0.06, 0.4)
        self.add_box(fascia_mat, cx, y0 + fascia_h * 0.5, cz + hz, wx + 0.04, fascia_h, 0.08, 0.4)
        self.add_box(fascia_mat, cx, y0 + fascia_h * 0.5, cz - hz, wx + 0.04, fascia_h, 0.08, 0.4)
        self.add_box(fascia_mat, cx + hx, y0 + fascia_h * 0.5, cz, 0.08, fascia_h, wz + 0.04, 0.4)
        self.add_box(fascia_mat, cx - hx, y0 + fascia_h * 0.5, cz, 0.08, fascia_h, wz + 0.04, 0.4)

    def add_railing(self, mat, p0, p1, height=1.02, post_spacing=1.8, baluster_spacing=0.22):
        a = np.array(p0, dtype=float)
        b = np.array(p1, dtype=float)
        d = b - a
        length = np.linalg.norm(d)
        if length < 0.15:
            return
        self.add_beam(mat, a + [0, height, 0], b + [0, height, 0], 0.07, 0.06, 0.6)
        self.add_beam(mat, a + [0, 0.10, 0], b + [0, 0.10, 0], 0.05, 0.05, 0.6)
        n_posts = max(2, int(math.ceil(length / post_spacing)) + 1)
        for i in range(n_posts):
            pt = a + d * (i / float(n_posts - 1))
            self.add_box(mat, pt[0], pt[1] + height * 0.5, pt[2], 0.08, height + 0.04, 0.08, 0.6)
        n_bal = max(1, int(length / baluster_spacing) - 1)
        for i in range(1, n_bal + 1):
            pt = a + d * (i / float(n_bal + 1))
            self.add_box(mat, pt[0], pt[1] + 0.10 + (height - 0.10) * 0.5, pt[2], 0.026, height - 0.12, 0.026, 0.8)

    def add_planter_box(self, wall_mat, cx, y0, cz, sx, sy, sz, bush_count=3):
        self.add_box(wall_mat, cx, y0 + sy * 0.5, cz, sx, sy, sz, 0.35)
        self.add_box("sunlit_concrete", cx, y0 + sy + 0.04, cz, sx + 0.10, 0.08, sz + 0.10, 0.4)
        long_x = sx >= sz
        span = (sx if long_x else sz) - 0.6
        for i in range(bush_count):
            t = 0.0 if bush_count == 1 else (i / float(bush_count - 1) - 0.5)
            bx = cx + (t * span if long_x else 0.0)
            bz = cz + (0.0 if long_x else t * span)
            r = min(sx, sz) * 0.34
            self.add_cylinder("lush_foliage", bx, y0 + sy + 0.02, bz, r * 0.86, r * 0.60, r * 1.0, 10, 0.5)
            self.add_cylinder("lush_foliage", bx + r * 0.22, y0 + sy + r * 0.32, bz - r * 0.16, r * 0.62, r * 0.40, r * 0.72, 10, 0.5)

    def add_bollard_light(self, cx, y0, cz, height=0.92):
        self.add_cylinder("bronze_trim", cx, y0, cz, 0.10, 0.09, height * 0.72, 10)
        self.add_cylinder("warm_light", cx, y0 + height * 0.72, cz, 0.085, 0.085, height * 0.18, 10)
        self.add_cylinder("bronze_trim", cx, y0 + height * 0.90, cz, 0.11, 0.09, height * 0.10, 10)

    def add_sunlit_streetlamp(self, cx, y0, cz, height=4.8):
        self.add_cylinder("bronze_trim", cx, y0, cz, 0.20, 0.14, 0.85, 10)
        self.add_cylinder("bronze_trim", cx, y0 + 0.85, cz, 0.09, 0.065, height - 1.15, 10)
        self.add_box("bronze_trim", cx, y0 + height - 0.22, cz, 1.0, 0.09, 0.09, 0.5)
        for ox in (-0.44, 0.44):
            self.add_cylinder("warm_light", cx + ox, y0 + height - 0.16, cz, 0.13, 0.18, 0.32, 10)
            self.add_cylinder("bronze_trim", cx + ox, y0 + height + 0.16, cz, 0.20, 0.04, 0.14, 10)

    def add_sunlit_bench(self, cx, y0, cz, rot_90=False):
        sx, sz = (0.62, 1.9) if rot_90 else (1.9, 0.62)
        self.add_box("parquet_wood", cx, y0 + 0.46, cz, sx, 0.08, sz, 0.5)
        if rot_90:
            self.add_box("parquet_wood", cx - 0.26, y0 + 0.80, cz, 0.07, 0.40, sz, 0.5)
            for oz in (-0.75, 0.75):
                self.add_box("bronze_trim", cx, y0 + 0.23, cz + oz, 0.52, 0.46, 0.07, 0.6)
        else:
            self.add_box("parquet_wood", cx, y0 + 0.80, cz - 0.26, sx, 0.40, 0.07, 0.5)
            for ox in (-0.75, 0.75):
                self.add_box("bronze_trim", cx + ox, y0 + 0.23, cz, 0.07, 0.46, 0.52, 0.6)

    def add_cafe_table_set(self, cx, y0, cz, chairs=4):
        self.add_cylinder("bronze_trim", cx, y0, cz, 0.30, 0.24, 0.05, 10)
        self.add_cylinder("bronze_trim", cx, y0 + 0.05, cz, 0.045, 0.04, 0.70, 8)
        self.add_cylinder("parquet_wood", cx, y0 + 0.75, cz, 0.56, 0.56, 0.05, 12)
        angles = (0, 90, 180, 270) if chairs == 4 else (0, 180)
        for a_deg in angles:
            ang = math.radians(a_deg)
            chx = cx + math.cos(ang) * 0.84
            chz = cz + math.sin(ang) * 0.84
            self.add_box("parquet_wood", chx, y0 + 0.45, chz, 0.44, 0.05, 0.44, 0.6)
            for lx in (-0.17, 0.17):
                for lz in (-0.17, 0.17):
                    self.add_box("bronze_trim", chx + lx, y0 + 0.225, chz + lz, 0.035, 0.45, 0.035, 0.8)
            bx = chx + math.cos(ang) * 0.19
            bz = chz + math.sin(ang) * 0.19
            bsx, bsz = (0.05, 0.44) if abs(math.cos(ang)) > 0.5 else (0.44, 0.05)
            self.add_box("parquet_wood", bx, y0 + 0.70, bz, bsx, 0.40, bsz, 0.6)

    def add_rich_jacaranda(self, cx, y0, cz, scale=1.0, seed=0):
        rng = np.random.default_rng(700 + seed * 31)
        self.add_cylinder("parquet_wood", cx, y0, cz, 0.34 * scale, 0.22 * scale, 1.0 * scale, 10)
        self.add_cylinder("parquet_wood", cx, y0 + 1.0 * scale, cz, 0.22 * scale, 0.16 * scale, 1.9 * scale, 10)
        top_trunk = (cx, y0 + 2.75 * scale, cz)
        for dx, dy, dz in ((1.05, 1.25, 0.75), (-1.05, 1.20, 0.70), (0.80, 1.30, -1.00), (-0.90, 1.18, -0.90)):
            self.add_beam("parquet_wood", top_trunk, (cx + dx * scale, y0 + (2.75 + dy) * scale, cz + dz * scale), 0.13 * scale, 0.13 * scale, 0.4)
        clusters = [
            (0.0, 4.3, 0.0, 2.25, 1.30),
            (-1.40, 3.80, 0.90, 1.60, 1.05),
            (1.45, 3.90, -0.80, 1.65, 1.10),
            (0.90, 4.00, 1.30, 1.50, 1.00),
            (-1.10, 4.05, -1.20, 1.55, 1.00),
            (0.0, 5.15, 0.0, 1.60, 0.95),
            (1.55, 3.60, 0.50, 1.30, 0.88),
            (-1.50, 3.65, -0.30, 1.28, 0.88),
        ]
        for ox, oy, oz, rx, ry in clusters:
            jx = float(rng.uniform(-0.15, 0.15))
            jz = float(rng.uniform(-0.15, 0.15))
            self.add_cylinder(
                "jacaranda_canopy",
                cx + (ox + jx) * scale,
                y0 + (oy - ry * 0.5) * scale,
                cz + (oz + jz) * scale,
                rx * 0.88 * scale,
                rx * 0.62 * scale,
                ry * scale,
                12,
                0.42,
            )

    def add_sofa(self, cx, y0, cz, length=2.4, depth=0.92, facing="+z"):
        if facing in ("+z", "-z"):
            sgn = 1.0 if facing == "+z" else -1.0
            self.add_box("parquet_wood", cx, y0 + 0.14, cz, length, 0.12, depth, 0.6)
            self.add_box("linen_fabric", cx, y0 + 0.36, cz + sgn * 0.06, length - 0.24, 0.32, depth - 0.16, 0.5)
            self.add_box("linen_fabric", cx, y0 + 0.66, cz - sgn * (depth * 0.5 - 0.12), length, 0.58, 0.24, 0.5)
            for sx in (-1.0, 1.0):
                self.add_box("linen_fabric", cx + sx * (length * 0.5 - 0.11), y0 + 0.50, cz, 0.22, 0.42, depth, 0.5)
        else:
            sgn = 1.0 if facing == "+x" else -1.0
            self.add_box("parquet_wood", cx, y0 + 0.14, cz, depth, 0.12, length, 0.6)
            self.add_box("linen_fabric", cx + sgn * 0.06, y0 + 0.36, cz, depth - 0.16, 0.32, length - 0.24, 0.5)
            self.add_box("linen_fabric", cx - sgn * (depth * 0.5 - 0.12), y0 + 0.66, cz, 0.24, 0.58, length, 0.5)
            for sz in (-1.0, 1.0):
                self.add_box("linen_fabric", cx, y0 + 0.50, cz + sz * (length * 0.5 - 0.11), depth, 0.42, 0.22, 0.5)

    def add_bed(self, cx, y0, cz, w=1.8, d=2.1):
        self.add_box("parquet_wood", cx, y0 + 0.22, cz, w + 0.12, 0.26, d + 0.12, 0.5)
        self.add_box("linen_fabric", cx, y0 + 0.48, cz, w, 0.28, d, 0.5)
        self.add_box("parquet_wood", cx, y0 + 0.72, cz - d * 0.5 - 0.04, w + 0.16, 1.10, 0.10, 0.5)
        for ox in (-w * 0.25, w * 0.25):
            self.add_box("interior_plaster", cx + ox, y0 + 0.68, cz - d * 0.34, 0.62, 0.14, 0.38, 0.6)

    def add_desk_with_monitors(self, cx, y0, cz, w=1.8, d=0.82, rot_90=False):
        sx, sz = (d, w) if rot_90 else (w, d)
        self.add_box("parquet_wood", cx, y0 + 0.74, cz, sx, 0.06, sz, 0.5)
        for ox in (-sx * 0.44, sx * 0.44):
            for oz in (-sz * 0.40, sz * 0.40):
                self.add_box("bronze_trim", cx + ox, y0 + 0.37, cz + oz, 0.05, 0.74, 0.05, 0.8)
        # Dual monitors
        for mo in (-0.34, 0.34):
            mx = cx + (0.0 if rot_90 else mo)
            mz = cz + (mo if rot_90 else 0.0)
            msx, msz = (0.06, 0.54) if rot_90 else (0.54, 0.06)
            self.add_box("bronze_trim", mx, y0 + 1.04, mz, msx, 0.34, msz, 0.7)
            self.add_box("warm_light", mx, y0 + 1.04, mz, msx + 0.01, 0.28, msz + 0.01, 0.7)

    def add_shelf_rack(self, cx, y0, cz, w=1.8, d=0.52, h=2.0, levels=4, rot_90=False):
        sx, sz = (d, w) if rot_90 else (w, d)
        for ox in (-sx * 0.46, sx * 0.46):
            for oz in (-sz * 0.46, sz * 0.46):
                self.add_box("bronze_trim", cx + ox, y0 + h * 0.5, cz + oz, 0.05, h, 0.05, 0.8)
        for li in range(levels):
            ly = y0 + 0.22 + li * ((h - 0.32) / max(1, levels - 1))
            self.add_box("parquet_wood", cx, ly, cz, sx, 0.04, sz, 0.6)
            # Supply crates / gear boxes on shelves
            if li < levels - 1:
                for bo in (-0.42, 0.0, 0.42):
                    bx = cx + (0.0 if rot_90 else bo)
                    bz = cz + (bo if rot_90 else 0.0)
                    mat_b = "harare_brick" if (li + int(bo * 10)) % 2 == 0 else "satin_steel"
                    self.add_box(mat_b, bx, ly + 0.16, bz, 0.30, 0.26, 0.30, 0.6)


def _register_mats(b: WalkableArchitecturalBuilder, sunlit: dict):
    for k, v in sunlit.items():
        b.register_custom_material(k, v)


# ===========================================================================
# 1. RIDGEWAY NORTH ESTATE VILLA — CREW SAFEHOUSE (1:1 Fully Walkable 2-Story)
# ===========================================================================

def build_ridgeway_north_estate_villa(mat_lib: dict, sunlit: dict):
    """Real Harare northern-suburbs double-story plastered villa (Crew Safehouse):
    terracotta hipped roof, verandah pillars, perimeter security wall + OPEN driveway gate,
    and FULLY WALKABLE 1:1 interior (open front & back doors, living room, kitchen,
    safehouse planning/armory room, walkable staircase up to 2nd-floor bedrooms & balcony,
    all with 2.4m+ open doorways and bright sunlit materials)."""
    b = WalkableArchitecturalBuilder()
    _register_mats(b, sunlit)
    b.register_custom_material("safehouse_map_board", make_safehouse_map_board())

    # 1. Bright Sunlit Estate Compound: Manicured Lawn + Warm Travertine Driveway & Pool Patio
    b.add_box("sunlit_lawn", 0.0, -0.06, 0.0, 32.0, 0.12, 28.0, 0.20)
    # Sunlit travertine driveway from OPEN front gate (+Z) to carport & front verandah
    b.add_box("travertine_paving", -5.4, 0.015, 7.6, 10.6, 0.05, 13.0, 0.28)
    b.add_box("travertine_paving", 0.0, 0.015, 4.6, 18.0, 0.05, 4.6, 0.28)
    # Rear sunlit pool patio deck (-Z)
    b.add_box("travertine_paving", 0.0, 0.025, -9.8, 22.0, 0.06, 6.2, 0.28)

    # 2. Harare Northern-Suburbs Plastered & Brick-Pier Perimeter Security Wall + OPEN Gate
    wall_h = 2.25
    fz, bz, sx_w = 13.6, -13.6, 15.6
    # Front wall leaves a wide 5.2m OPEN driveway entrance (-8.2 to -3.0) + 1.4m OPEN pedestrian gate (1.2 to 2.6)
    for x0, x1 in ((-15.6, -8.2), (-3.0, 1.2), (2.6, 15.6)):
        mx = 0.5 * (x0 + x1)
        b.add_box("sunlit_plaster", mx, wall_h * 0.5, fz, x1 - x0, wall_h, 0.30, 0.30)
        b.add_box("harare_brick", mx, 0.24, fz, x1 - x0, 0.48, 0.34, 0.35)
        b.add_box("sunlit_concrete", mx, wall_h + 0.07, fz, x1 - x0 + 0.08, 0.14, 0.42, 0.4)
        b.add_railing("bronze_trim", (x0 + 0.3, wall_h + 0.14, fz), (x1 - 0.3, wall_h + 0.14, fz), height=0.52, post_spacing=2.4, baluster_spacing=0.35)
    for px in (-15.6, -8.2, -3.0, 1.2, 2.6, 9.2, 15.6):
        b.add_box("harare_brick", px, (wall_h + 0.30) * 0.5, fz, 0.58, wall_h + 0.30, 0.58, 0.40)
        b.add_box("sunlit_concrete", px, wall_h + 0.36, fz, 0.72, 0.14, 0.72, 0.45)
        if px in (-8.2, -3.0, 1.2, 2.6):
            b.add_box("warm_light", px, wall_h + 0.56, fz, 0.24, 0.26, 0.24, 0.6)
    # Sliding steel driveway gate RETRACTED OPEN behind the left wall (-13.6 to -8.4) so lane is 100% OPEN!
    b.add_box("bronze_trim", -11.0, 1.08, fz - 0.34, 5.2, 2.08, 0.08, 0.45)
    for si in range(11):
        b.add_box("satin_steel", -11.0, 0.22 + si * 0.16, fz - 0.34, 5.0, 0.04, 0.10, 0.6)
    # Side & rear perimeter compound walls
    for side in (-1.0, 1.0):
        b.add_box("sunlit_plaster", side * sx_w, wall_h * 0.5, 0.0, 0.28, wall_h, 27.4, 0.28)
        b.add_box("sunlit_concrete", side * sx_w, wall_h + 0.07, 0.0, 0.40, 0.14, 27.4, 0.35)
        b.add_railing("bronze_trim", (side * sx_w, wall_h + 0.14, -13.2), (side * sx_w, wall_h + 0.14, 13.2), height=0.50, post_spacing=2.8, baluster_spacing=0.42)
    b.add_box("sunlit_plaster", 0.0, wall_h * 0.5, bz, 31.4, wall_h, 0.28, 0.28)
    b.add_box("sunlit_concrete", 0.0, wall_h + 0.07, bz, 31.4, 0.14, 0.40, 0.35)

    # 3. GROUND FLOOR (Y = 0.24 to 3.44 m, 1:1 Hollow Walkable Rooms)
    # House footprint: X in [-7.6, +7.6] (15.2m wide), Z in [-6.2, +4.2] (10.4m deep)
    y1 = 0.24
    h1 = 3.20
    # Ground floor polished cream interior tile slab + front & rear verandah decks
    b.add_box("interior_tile", 0.0, y1 * 0.5, -1.0, 15.2, y1, 10.4, 0.35)
    # Front pillared entrance verandah (Z: +4.2 to +6.6)
    b.add_box("travertine_paving", 0.0, y1 * 0.5, 5.4, 15.6, y1, 2.6, 0.35)
    b.add_box("sunlit_concrete", 0.0, 0.06, 6.85, 3.8, 0.12, 0.55, 0.4)  # gentle entry step
    # Rear pool-facing verandah (Z: -8.2 to -6.2)
    b.add_box("travertine_paving", 0.0, y1 * 0.5, -7.2, 15.6, y1, 2.2, 0.35)

    # Exterior Ground-Floor Walls with 2.45m OPEN Front & Back Doorways + Sunlit Windows
    # Front Wall (Z = +4.2): 2.2m wide OPEN front entrance at X = 0.0
    b.add_wall_x(
        "sunlit_plaster", -7.6, 7.6, 4.2, y1, h1, 0.26,
        openings=[
            {"cx": -4.6, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
            {"cx": 0.0, "w": 2.2, "y_bot": 0.0, "y_top": 2.50, "kind": "door", "open_leaf": True},
            {"cx": 4.6, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
        ],
    )
    # Rear Wall (Z = -6.2): 2.2m wide OPEN rear garden/pool doorway at X = 2.6
    b.add_wall_x(
        "sunlit_plaster", -7.6, 7.6, -6.2, y1, h1, 0.26,
        openings=[
            {"cx": -4.6, "w": 2.2, "y_bot": 0.95, "y_top": 2.35, "kind": "window"},
            {"cx": 2.6, "w": 2.2, "y_bot": 0.0, "y_top": 2.50, "kind": "door", "open_leaf": True},
            {"cx": 5.8, "w": 1.8, "y_bot": 0.95, "y_top": 2.35, "kind": "window"},
        ],
    )
    # West Wall (X = -7.6) & East Wall (X = +7.6)
    b.add_wall_z(
        "sunlit_plaster", -6.2, 4.2, -7.6, y1, h1, 0.26,
        openings=[
            {"cz": -3.2, "w": 2.0, "y_bot": 0.95, "y_top": 2.35, "kind": "window"},
            {"cz": 1.2, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
        ],
    )
    b.add_wall_z(
        "sunlit_plaster", -6.2, 4.2, 7.6, y1, h1, 0.26,
        openings=[
            {"cz": -3.2, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
            {"cz": 1.2, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
        ],
    )

    # Interior Ground-Floor Partition Walls (Creating 3 Distinct Walkable Rooms + Stair Hall):
    # - Living Room: X in [-7.6, +1.6], Z in [-0.6, +4.2] (entry foyer & lounge)
    # - Safehouse Planning / Armory Room: X in [-7.6, -0.8], Z in [-6.2, -0.6]
    # - Kitchen & Dining: X in [+1.6, +7.6], Z in [-6.2, +4.2]
    # Partition separating Living Room from Safehouse Planning/Armory Room (Z = -0.6, X = -7.6..-0.8) with 1.6m OPEN doorway
    b.add_wall_x(
        "interior_plaster", -7.5, -0.8, -0.6, y1, h1, 0.18,
        openings=[{"cx": -2.4, "w": 1.6, "y_bot": 0.0, "y_top": 2.45, "kind": "door"}],
    )
    # Partition separating Armory from Central Hall/Stairs (X = -0.8, Z = -6.2..-0.6)
    b.add_wall_z("interior_plaster", -6.1, -0.6, -0.8, y1, h1, 0.18)
    # Partition separating Living Room/Stair Hall from Kitchen/Dining (X = +1.6, Z = -6.2..+4.2) with wide 2.6m OPEN archway
    b.add_wall_z(
        "interior_plaster", -6.1, 4.1, 1.6, y1, h1, 0.18,
        openings=[
            {"cz": 1.6, "w": 2.6, "y_bot": 0.0, "y_top": 2.50, "kind": "door"},
            {"cz": -3.4, "w": 1.8, "y_bot": 0.0, "y_top": 2.45, "kind": "door"},
        ],
    )

    # Ground-Floor Interior Furnishings (Leaving Clear Walkways Through Every Doorway!):
    # A. Living Room (SW): L-sofa, coffee table, sunlit rug, wall credenza
    b.add_sofa(-5.2, y1, 1.8, length=2.5, depth=0.92, facing="+x")
    b.add_sofa(-3.6, y1, 0.2, length=2.2, depth=0.90, facing="+z")
    b.add_box("parquet_wood", -3.6, y1 + 0.42, 1.9, 1.35, 0.08, 0.82, 0.5)
    b.add_box("linen_fabric", -4.1, y1 + 0.02, 1.8, 3.2, 0.03, 2.4, 0.5)
    # B. Kitchen & Dining (East): L-shaped fitted kitchen counters, island, dining table
    b.add_box("sunlit_concrete", 6.8, y1 + 0.45, 0.2, 0.90, 0.90, 5.2, 0.4)  # East counter
    b.add_box("parquet_wood", 6.8, y1 + 0.92, 0.2, 0.96, 0.06, 5.28, 0.5)
    b.add_box("sunlit_concrete", 5.2, y1 + 0.45, 3.5, 3.6, 0.90, 0.88, 0.4)  # Front counter
    b.add_box("satin_steel", 6.8, y1 + 1.05, 3.3, 0.85, 2.05, 0.85, 0.5)     # Double fridge
    b.add_box("parquet_wood", 4.4, y1 + 0.45, 0.4, 1.15, 0.90, 2.35, 0.5)     # Kitchen island
    b.add_cafe_table_set(4.5, y1, -3.5, chairs=4)                            # Dining set
    # C. Safehouse Planning / Armory Room (NW): Tactical map table, Harare wall map, gear racks, comms desk
    b.add_box("parquet_wood", -4.4, y1 + 0.78, -3.4, 2.4, 0.08, 1.35, 0.5)   # Ops planning table
    for ox in (-1.0, 1.0):
        for oz in (-0.52, 0.52):
            b.add_box("bronze_trim", -4.4 + ox, y1 + 0.39, -3.4 + oz, 0.07, 0.78, 0.07, 0.7)
    # Tactical Harare Map Board mounted on Armory east interior wall (facing -X into room)
    b.add_box("bronze_trim", -0.94, y1 + 1.65, -3.4, 0.06, 1.48, 2.36, 0.5)
    b.add_uv_quad(
        "safehouse_map_board",
        (-0.98, y1 + 0.95, -2.28),
        (-0.98, y1 + 0.95, -4.52),
        (-0.98, y1 + 2.35, -4.52),
        (-0.98, y1 + 2.35, -2.28),
    )
    b.add_shelf_rack(-6.9, y1, -3.6, w=2.2, d=0.52, h=2.1, levels=4, rot_90=True)   # Armory gear rack
    b.add_desk_with_monitors(-4.4, y1, -5.5, w=2.0, d=0.78, rot_90=False)           # Comms console
    # Ceiling warm light panels in all ground-floor rooms
    for lx, lz in ((-4.2, 1.8), (4.6, 0.8), (4.5, -3.4), (-4.4, -3.4)):
        b.add_box("warm_light", lx, y1 + h1 - 0.05, lz, 1.2, 0.06, 1.2, 0.5)

    # 4. WALKABLE STAIRCASE UP TO 2ND FLOOR (X = +0.4, Z = +0.8 -> -3.8)
    y2 = y1 + h1 + 0.24  # 3.68m
    b.add_walkable_staircase("parquet_wood", "bronze_trim", cx=0.35, y0=y1, z_start=0.8, width=1.45, total_rise=y2 - y1, total_run=4.6, steps=18, go_neg_z=True)

    # 5. SECOND FLOOR SLAB WITH OPEN STAIRWELL CUTOUT + UPPER VERANDAH BALCONY
    # Hole leaves X in [-0.55, +1.25], Z in [-4.0, +0.9] completely open!
    b.add_slab_with_hole("interior_tile", -7.6, 7.6, -6.2, 4.2, y1 + h1, 0.24, hole=(-0.55, 1.25, -4.0, 0.9))
    # Front Upper Balcony Slab over ground verandah (Z: +4.2 to +6.6)
    b.add_box("travertine_paving", 0.0, y1 + h1 + 0.12, 5.4, 15.6, 0.24, 2.6, 0.35)
    # Stairwell upper safety railings (leaving Z = -4.0 landing exit open!)
    b.add_railing("bronze_trim", (-0.55, y2, -4.0), (-0.55, y2, 0.9), height=1.0, post_spacing=1.6, baluster_spacing=0.22)
    b.add_railing("bronze_trim", (1.25, y2, -4.0), (1.25, y2, 0.9), height=1.0, post_spacing=1.6, baluster_spacing=0.22)
    b.add_railing("bronze_trim", (-0.55, y2, 0.9), (1.25, y2, 0.9), height=1.0, post_spacing=1.6, baluster_spacing=0.22)

    # 6. SECOND FLOOR ROOMS (Y = 3.68 to 6.78 m, Master Bedroom, Crew Bedroom, Open Balcony Door)
    h2 = 3.10
    # Front 2nd-floor wall with 2.0m wide OPEN doorway out onto Upper Balcony!
    b.add_wall_x(
        "sunlit_plaster", -7.6, 7.6, 4.2, y2, h2, 0.26,
        openings=[
            {"cx": -4.6, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
            {"cx": 0.0, "w": 2.0, "y_bot": 0.0, "y_top": 2.45, "kind": "door", "open_leaf": True},
            {"cx": 4.6, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
        ],
    )
    b.add_wall_x(
        "sunlit_plaster", -7.6, 7.6, -6.2, y2, h2, 0.26,
        openings=[
            {"cx": -4.6, "w": 2.0, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
            {"cx": 0.35, "w": 1.8, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
            {"cx": 4.6, "w": 2.0, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
        ],
    )
    b.add_wall_z("sunlit_plaster", -6.2, 4.2, -7.6, y2, h2, 0.26, openings=[{"cz": -1.0, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"}])
    b.add_wall_z("sunlit_plaster", -6.2, 4.2, 7.6, y2, h2, 0.26, openings=[{"cz": -1.0, "w": 2.2, "y_bot": 0.90, "y_top": 2.35, "kind": "window"}])

    # Interior 2nd-floor partitions separating West Bedroom & East Master Suite with 1.4m OPEN doorways
    b.add_wall_z("interior_plaster", -6.1, 4.1, -1.6, y2, h2, 0.18, openings=[{"cz": -4.6, "w": 1.5, "y_bot": 0.0, "y_top": 2.45, "kind": "door"}])
    b.add_wall_z("interior_plaster", -6.1, 4.1, 2.0, y2, h2, 0.18, openings=[{"cz": -4.6, "w": 1.5, "y_bot": 0.0, "y_top": 2.45, "kind": "door"}])
    # Bedroom Furniture (West Crew Bedroom & East Master Suite)
    b.add_bed(-5.0, y2, -1.8, w=1.9, d=2.1)
    b.add_desk_with_monitors(-4.6, y2, 2.8, w=1.8, d=0.76, rot_90=False)
    b.add_bed(5.0, y2, -1.8, w=2.1, d=2.2)
    b.add_sofa(5.0, y2, 2.6, length=2.0, depth=0.86, facing="-z")

    # 7. Verandah Pillars (Ground & Upper) + Bronze Upper Balcony Railings
    for px in (-7.4, -4.4, -1.8, 1.8, 4.4, 7.4):
        # Ground verandah square plastered pillar with brick base
        b.add_box("harare_brick", px, y1 + 0.38, 6.45, 0.48, 0.76, 0.48, 0.45)
        b.add_box("sunlit_plaster", px, y1 + 1.98, 6.45, 0.36, 2.48, 0.36, 0.40)
        # Upper balcony pillar supporting overhanging roof
        b.add_box("sunlit_plaster", px, y2 + h2 * 0.5, 6.45, 0.32, h2, 0.32, 0.40)
    # Bronze Upper Balcony Railings
    b.add_railing("bronze_trim", (-7.4, y2, 6.45), (7.4, y2, 6.45), height=1.04, post_spacing=1.8, baluster_spacing=0.20)
    b.add_railing("bronze_trim", (-7.4, y2, 4.2), (-7.4, y2, 6.45), height=1.04, post_spacing=1.5, baluster_spacing=0.20)
    b.add_railing("bronze_trim", (7.4, y2, 4.2), (7.4, y2, 6.45), height=1.04, post_spacing=1.5, baluster_spacing=0.20)
    # Rear Verandah Pillars
    for px in (-7.4, -3.7, 0.0, 3.7, 7.4):
        b.add_box("harare_brick", px, y1 + 0.38, -8.0, 0.44, 0.76, 0.44, 0.45)
        b.add_box("sunlit_plaster", px, y1 + 1.98, -8.0, 0.34, 2.48, 0.34, 0.40)
    b.add_box("sunlit_plaster", 0.0, y1 + h1 + 0.10, -8.0, 15.2, 0.28, 0.34, 0.40)

    # 8. Terracotta Tiled Hipped Roof with Overhang, Exposed Rafter Tails & Solar Geyser
    roof_y = y2 + h2
    b.add_hip_roof("terracotta_tile", "parquet_wood", "sunlit_plaster", 0.0, roof_y, 0.1, 15.6, 13.0, ridge_h=3.4, overhang=0.90, ridge_inset=4.2)
    for rx in range(-8, 9, 1):
        b.add_box("parquet_wood", rx * 0.95, roof_y - 0.06, 7.15, 0.09, 0.14, 0.85, 0.5)
        b.add_box("parquet_wood", rx * 0.95, roof_y - 0.06, -6.95, 0.09, 0.14, 0.85, 0.5)
    # Solar water heater panel & horizontal storage tank on sunlit front roof slope
    b.add_beam("bronze_trim", (3.2, roof_y + 1.20, 3.1), (3.2, roof_y + 1.92, 1.7), 2.0, 0.10)
    b.add_beam("sky_glass", (3.2, roof_y + 1.26, 3.05), (3.2, roof_y + 1.97, 1.75), 1.84, 0.06)
    b.add_beam("satin_steel", (2.3, roof_y + 2.18, 1.55), (4.1, roof_y + 2.18, 1.55), 0.44, 0.44)

    # 9. Attached Open Double Carport (West), Swimming Pool (Rear), Planters & Jacarandas
    cp_x, cp_z = -11.0, 0.8
    for px in (-13.8, -8.2):
        for pz in (-2.4, 4.0):
            b.add_box("harare_brick", px, 0.45, pz, 0.46, 0.90, 0.46, 0.45)
            b.add_box("bronze_trim", px, 1.95, pz, 0.18, 2.10, 0.18, 0.5)
    b.add_box("bronze_trim", cp_x, 3.08, cp_z, 6.0, 0.24, 6.8, 0.4)
    for ci in range(11):
        b.add_box("parquet_wood", cp_x, 3.04, -2.2 + ci * 0.60, 5.6, 0.12, 0.12, 0.5)

    # Sunlit Turquoise Swimming Pool & Poolside Loungers on Rear Patio
    pool_x, pool_z = -2.2, -10.2
    b.add_box("sunlit_concrete", pool_x, 0.12, pool_z + 2.1, 8.6, 0.16, 0.42, 0.4)
    b.add_box("sunlit_concrete", pool_x, 0.12, pool_z - 2.1, 8.6, 0.16, 0.42, 0.4)
    b.add_box("sunlit_concrete", pool_x - 4.1, 0.12, pool_z, 0.42, 0.16, 3.8, 0.4)
    b.add_box("sunlit_concrete", pool_x + 4.1, 0.12, pool_z, 0.42, 0.16, 3.8, 0.4)
    b.add_box("water_pool", pool_x, 0.08, pool_z, 7.8, 0.08, 3.8, 0.35)
    b.add_sunlit_bench(5.2, 0.06, -9.8, rot_90=False)
    b.add_cafe_table_set(6.2, 0.06, -11.4, chairs=4)

    # Leafy Harare Northern-Suburbs Jacarandas, Planters & Bollard Lights
    for bz in (6.8, 9.6, 12.2):
        b.add_bollard_light(-9.2, 0.04, bz)
        b.add_bollard_light(-2.4, 0.04, bz)
    b.add_planter_box("harare_brick", 7.8, 0.0, 10.6, 5.2, 0.55, 1.3, bush_count=4)
    b.add_rich_jacaranda(-12.6, 0.0, 9.6, scale=1.18, seed=1)
    b.add_rich_jacaranda(12.2, 0.0, 9.8, scale=1.15, seed=2)
    b.add_rich_jacaranda(12.5, 0.0, -9.5, scale=1.12, seed=3)
    b.add_rich_jacaranda(-12.4, 0.0, -9.8, scale=1.10, seed=4)

    out_path = os.path.join(RIDGEWAY_OUT_DIR, "ridgeway_north_estate_villa.glb")
    tris, nbytes, ntex = b.export_glb(out_path, "RidgewayNorthEstateVilla", mat_lib)
    print(f"[OK] {out_path} -> {tris:,} tris | {nbytes:,} bytes | {ntex} PBR textures")
    return out_path, tris, nbytes, ntex


# ===========================================================================
# 2. RIDGEWAY CORNER VERANDA — Walkable Harare Colonial Veranda House / Café
# ===========================================================================

def build_ridgeway_corner_veranda(mat_lib: dict, sunlit: dict):
    """Authentic Harare colonial-revival corner veranda house/café: open wrap-around
    veranda, hollow enterable front shop/lounge, back office, and storage room
    with 2.4m+ open doorways and bright sunlit materials."""
    b = WalkableArchitecturalBuilder()
    _register_mats(b, sunlit)
    b.register_custom_material(
        "sign_ridgeway",
        make_highres_sign_material("RIDGEWAY VERANDA", "CAFE  •  BOUTIQUE  •  HARARE", bg_rgb=(36, 54, 46)),
    )

    # 1. Sunlit Corner Forecourt Paving, Lawn & Low Colonial Brick-Pier Wall (wide open corner)
    b.add_box("travertine_paving", 0.0, -0.06, 0.5, 25.0, 0.12, 22.0, 0.25)
    b.add_box("sunlit_lawn", -9.2, 0.01, -7.2, 6.2, 0.04, 6.4, 0.30)
    b.add_box("sunlit_lawn", 9.2, 0.01, -7.2, 6.2, 0.04, 6.4, 0.30)

    wall_z = 10.6
    for wx in (-11.0, -7.2, -3.4, 3.4, 7.2, 11.0):
        b.add_box("harare_brick", wx, 0.58, wall_z, 0.56, 1.16, 0.56, 0.42)
        b.add_box("sunlit_concrete", wx, 1.20, wall_z, 0.68, 0.12, 0.68, 0.45)
    for x0, x1 in ((-11.0, -7.2), (-7.2, -3.4), (3.4, 7.2), (7.2, 11.0)):
        mx = 0.5 * (x0 + x1)
        b.add_box("harare_brick", mx, 0.36, wall_z, (x1 - x0) - 0.50, 0.72, 0.26, 0.40)
        b.add_railing("bronze_trim", (x0 + 0.32, 0.74, wall_z), (x1 - 0.32, 0.74, wall_z), height=0.42, post_spacing=1.8, baluster_spacing=0.22)

    # 2. Raised Open Wrap-Around Veranda Deck (Y = 0.42 m) & Wide Entry Steps
    y0 = 0.42
    b.add_box("harare_brick", 0.0, y0 * 0.5, 0.4, 19.6, y0, 15.2, 0.35)
    b.add_box("travertine_paving", 0.0, y0 + 0.02, 0.4, 19.3, 0.05, 14.9, 0.35)
    # Front & East open entry steps
    for si in range(3):
        b.add_box("sunlit_concrete", 0.0, 0.07 + si * 0.14, 8.70 - si * 0.36, 4.2, 0.14, 0.40, 0.4)
        b.add_box("sunlit_concrete", 10.50 - si * 0.36, 0.07 + si * 0.14, 2.2, 0.40, 0.14, 3.2, 0.4)

    # 3. HOLLOW ENTERABLE INTERIOR (X in [-6.8, +6.8], Z in [-5.2, +4.8], h = 3.40 m)
    # Interior warm parquet wood floor
    h_wall = 3.40
    b.add_box("parquet_wood", 0.0, y0 + 0.03, -0.2, 13.6, 0.06, 10.0, 0.38)
    # Front Wall (Z = +4.8): 2.2m wide OPEN double doorway into Front Shop/Lounge
    b.add_wall_x(
        "sunlit_plaster", -6.8, 6.8, 4.8, y0, h_wall, 0.26,
        openings=[
            {"cx": -4.2, "w": 2.1, "y_bot": 0.85, "y_top": 2.35, "kind": "window"},
            {"cx": 0.0, "w": 2.2, "y_bot": 0.0, "y_top": 2.50, "kind": "door", "open_leaf": True},
            {"cx": 4.2, "w": 2.1, "y_bot": 0.85, "y_top": 2.35, "kind": "window"},
        ],
    )
    # East Wall (X = +6.8): 1.6m OPEN side veranda doorway into Shop/Lounge
    b.add_wall_z(
        "sunlit_plaster", -5.2, 4.8, 6.8, y0, h_wall, 0.26,
        openings=[
            {"cz": 2.2, "w": 1.6, "y_bot": 0.0, "y_top": 2.48, "kind": "door"},
            {"cz": -2.6, "w": 1.8, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
        ],
    )
    # West Wall (X = -6.8)
    b.add_wall_z(
        "sunlit_plaster", -5.2, 4.8, -6.8, y0, h_wall, 0.26,
        openings=[
            {"cz": 2.0, "w": 2.0, "y_bot": 0.85, "y_top": 2.35, "kind": "window"},
            {"cz": -2.6, "w": 1.8, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
        ],
    )
    # Rear Wall (Z = -5.2): 1.4m OPEN service doorway into Storage Room
    b.add_wall_x(
        "sunlit_plaster", -6.8, 6.8, -5.2, y0, h_wall, 0.26,
        openings=[
            {"cx": -3.4, "w": 1.8, "y_bot": 0.90, "y_top": 2.35, "kind": "window"},
            {"cx": 3.4, "w": 1.4, "y_bot": 0.0, "y_top": 2.45, "kind": "door"},
        ],
    )

    # Interior Partition Walls:
    # - Front Shop / Café Lounge: Z in [-0.6, +4.8] (13.6m × 5.4m)
    # - Back Office (West rear): X in [-6.8, 0.0], Z in [-5.2, -0.6] (6.8m × 4.6m)
    # - Storage Room (East rear): X in [0.0, +6.8], Z in [-5.2, -0.6] (6.8m × 4.6m)
    b.add_wall_x(
        "interior_plaster", -6.7, 6.7, -0.6, y0, h_wall, 0.18,
        openings=[
            {"cx": -2.6, "w": 1.5, "y_bot": 0.0, "y_top": 2.45, "kind": "door"},
            {"cx": 2.6, "w": 1.5, "y_bot": 0.0, "y_top": 2.45, "kind": "door"},
        ],
    )
    b.add_wall_z("interior_plaster", -5.1, -0.6, 0.0, y0, h_wall, 0.18)

    # Interior Furnishings (Front Café/Shop, Back Office, Storage Room):
    # A. Front Shop / Café Lounge
    b.add_box("parquet_wood", -4.4, y0 + 0.52, 0.6, 3.6, 1.00, 0.78, 0.5)    # Espresso & pastry counter
    b.add_box("sky_glass", -3.4, y0 + 1.24, 0.6, 1.4, 0.45, 0.65, 0.5)       # Glass pastry display
    b.add_shelf_rack(-5.8, y0, 2.2, w=2.0, d=0.46, h=2.0, levels=4, rot_90=True)
    b.add_cafe_table_set(2.4, y0 + 0.04, 2.6, chairs=4)
    b.add_cafe_table_set(-1.6, y0 + 0.04, 2.8, chairs=2)
    b.add_sofa(5.4, y0 + 0.04, 0.6, length=2.0, depth=0.84, facing="-x")
    # B. Back Office (West rear)
    b.add_desk_with_monitors(-3.8, y0 + 0.04, -3.4, w=2.0, d=0.82, rot_90=False)
    b.add_shelf_rack(-6.1, y0 + 0.04, -2.8, w=2.4, d=0.48, h=2.1, levels=4, rot_90=True)
    # C. Storage Room (East rear)
    b.add_shelf_rack(5.9, y0 + 0.04, -2.8, w=2.8, d=0.54, h=2.2, levels=4, rot_90=True)
    b.add_shelf_rack(1.2, y0 + 0.04, -3.2, w=2.2, d=0.54, h=2.2, levels=4, rot_90=True)
    # Interior warm ceiling light panels
    for lx, lz in ((-3.2, 2.2), (3.2, 2.2), (-3.4, -2.8), (3.4, -2.8)):
        b.add_box("warm_light", lx, y0 + h_wall - 0.06, lz, 1.1, 0.06, 1.1, 0.5)

    # 4. Wrap-Around Columned Veranda + Balustrades + Lean-to Veranda Roof + Hipped Main Roof
    ver_z, ver_x = 7.65, 9.50
    col_h = 3.20

    def add_ver_col(cx, cz):
        b.add_box("harare_brick", cx, y0 + 0.45, cz, 0.54, 0.90, 0.54, 0.45)
        b.add_box("sunlit_concrete", cx, y0 + 0.94, cz, 0.64, 0.09, 0.64, 0.5)
        b.add_cylinder("sunlit_plaster", cx, y0 + 0.98, cz, 0.19, 0.16, col_h - 1.16, 12, 0.4)
        b.add_box("sunlit_plaster", cx, y0 + col_h - 0.10, cz, 0.48, 0.16, 0.48, 0.5)

    front_cols = [-9.5, -6.4, -3.4, -1.9, 1.9, 3.4, 6.4, 9.5]
    side_cols = [4.4, 0.4, -3.2, -6.6]
    for cx in front_cols:
        add_ver_col(cx, ver_z)
    for cz in side_cols:
        add_ver_col(ver_x, cz)
        add_ver_col(-ver_x, cz)

    b.add_box("sunlit_plaster", 0.0, y0 + col_h + 0.12, ver_z, 19.4, 0.30, 0.34, 0.35)
    for sx in (-1.0, 1.0):
        b.add_box("sunlit_plaster", sx * ver_x, y0 + col_h + 0.12, 0.5, 0.34, 0.30, 14.6, 0.35)
    # Veranda railings (open at front entry -1.9..+1.9 and east entry 0.4..4.4)
    for x0, x1 in ((-9.5, -6.4), (-6.4, -3.4), (-3.4, -1.9), (1.9, 3.4), (3.4, 6.4), (6.4, 9.5)):
        b.add_railing("sunlit_plaster", (x0 + 0.30, y0 + 0.04, ver_z), (x1 - 0.30, y0 + 0.04, ver_z), height=0.94, post_spacing=1.5, baluster_spacing=0.20)
    for z0, z1 in ((ver_z, 4.4), (0.4, -3.2), (-3.2, -6.6)):
        b.add_railing("sunlit_plaster", (ver_x, y0 + 0.04, z0 - 0.30), (ver_x, y0 + 0.04, z1 + 0.30), height=0.94, post_spacing=1.6, baluster_spacing=0.20)
    for z0, z1 in ((ver_z, 4.4), (4.4, 0.4), (0.4, -3.2), (-3.2, -6.6)):
        b.add_railing("sunlit_plaster", (-ver_x, y0 + 0.04, z0 - 0.30), (-ver_x, y0 + 0.04, z1 + 0.30), height=0.94, post_spacing=1.6, baluster_spacing=0.20)

    # Pitched Corrugated Wrap-Around Veranda Skirt + Terracotta Hipped Main Roof
    vr0, vr1 = y0 + col_h + 0.24, y0 + h_wall + 0.25
    b.add_quad("sunlit_corrugated", (-10.1, vr0, 8.2), (10.1, vr0, 8.2), (6.8, vr1, 4.8), (-6.8, vr1, 4.8), 0.35)
    b.add_quad("sunlit_corrugated", (10.1, vr0, 8.2), (10.1, vr0, -7.1), (6.8, vr1, -5.2), (6.8, vr1, 4.8), 0.35)
    b.add_quad("sunlit_corrugated", (-10.1, vr0, -7.1), (-10.1, vr0, 8.2), (-6.8, vr1, 4.8), (-6.8, vr1, -5.2), 0.35)
    b.add_hip_roof("terracotta_tile", "parquet_wood", "sunlit_plaster", 0.0, y0 + h_wall, -0.2, 13.6, 10.0, ridge_h=3.2, overhang=0.65, ridge_inset=3.6)
    # Gabled entry pediment + RIDGEWAY VERANDA heritage sign
    b.add_tri("sunlit_plaster", (-2.2, vr0 + 0.02, ver_z + 0.20), (2.2, vr0 + 0.02, ver_z + 0.20), (0.0, vr0 + 1.35, ver_z + 0.20), 0.35)
    b.add_beam("parquet_wood", (-2.4, vr0 - 0.04, ver_z + 0.26), (0.0, vr0 + 1.42, ver_z + 0.26), 0.14, 0.16)
    b.add_beam("parquet_wood", (2.4, vr0 - 0.04, ver_z + 0.26), (0.0, vr0 + 1.42, ver_z + 0.26), 0.14, 0.16)
    b.add_box("bronze_trim", 0.0, vr0 + 0.40, ver_z + 0.28, 3.45, 0.62, 0.08, 0.5)
    b.add_uv_quad("sign_ridgeway", (-1.66, vr0 + 0.12, ver_z + 0.34), (1.66, vr0 + 0.12, ver_z + 0.34), (1.66, vr0 + 0.68, ver_z + 0.34), (-1.66, vr0 + 0.68, ver_z + 0.34))
    # Exposed veranda timber eave rafter tails cleanly beneath roof overhang
    for rx in range(-9, 10, 1):
        b.add_box("parquet_wood", rx, vr0 - 0.14, 7.95, 0.09, 0.12, 0.65, 0.5)
    for rz in range(-6, 7, 1):
        b.add_box("parquet_wood", 9.85, vr0 - 0.14, rz, 0.65, 0.12, 0.09, 0.5)
        b.add_box("parquet_wood", -9.85, vr0 - 0.14, rz, 0.65, 0.12, 0.09, 0.5)
    # Additional heritage veranda café table sets & exterior planters
    b.add_cafe_table_set(-5.2, y0 + 0.04, 6.1, chairs=2)
    b.add_cafe_table_set(5.2, y0 + 0.04, 6.1, chairs=2)
    b.add_planter_box("harare_brick", -8.2, 0.0, 9.4, 2.2, 0.52, 1.0, bush_count=3)
    b.add_planter_box("harare_brick", 8.2, 0.0, 9.4, 2.2, 0.52, 1.0, bush_count=3)
    # Brick chimney
    b.add_box("harare_brick", -4.2, y0 + h_wall + 2.3, -2.0, 0.96, 2.8, 0.96, 0.42)
    b.add_box("sunlit_concrete", -4.2, y0 + h_wall + 3.75, -2.0, 1.12, 0.16, 1.12, 0.45)

    # 5. Veranda Seating, Planters, Streetlamps & Flanking Jacarandas
    b.add_sunlit_bench(-5.2, y0 + 0.04, 6.2, rot_90=False)
    b.add_sunlit_bench(5.2, y0 + 0.04, 6.2, rot_90=False)
    b.add_cafe_table_set(8.1, y0 + 0.04, -1.4, chairs=2)
    b.add_cafe_table_set(-8.1, y0 + 0.04, 1.4, chairs=2)
    b.add_planter_box("harare_brick", -4.4, 0.0, 9.4, 2.4, 0.52, 1.0, bush_count=3)
    b.add_planter_box("harare_brick", 4.4, 0.0, 9.4, 2.4, 0.52, 1.0, bush_count=3)
    b.add_sunlit_streetlamp(-3.0, 0.0, 11.2, height=4.5)
    b.add_sunlit_streetlamp(3.0, 0.0, 11.2, height=4.5)
    b.add_rich_jacaranda(-10.8, 0.0, 7.6, scale=1.15, seed=11)
    b.add_rich_jacaranda(11.4, 0.0, -5.2, scale=1.12, seed=12)
    b.add_rich_jacaranda(-10.2, 0.0, -7.8, scale=1.08, seed=13)

    out_path = os.path.join(RIDGEWAY_OUT_DIR, "ridgeway_corner_veranda.glb")
    tris, nbytes, ntex = b.export_glb(out_path, "RidgewayCornerVeranda", mat_lib)
    print(f"[OK] {out_path} -> {tris:,} tris | {nbytes:,} bytes | {ntex} PBR textures")
    return out_path, tris, nbytes, ntex


# ===========================================================================
# 3. HIGHLANDS PARK MALL PAVILION — Walkable Corridor + 3 Enterable Shops
# ===========================================================================

def build_highlands_park_mall_pavilion(mat_lib: dict, sunlit: dict):
    """Bright sunlit Harare modern retail pavilion (Highlands Park): open glass
    entrances, walkable central mall corridor, and 3 enterable shop units with
    interior counters/shelves/seating, timber pergola overhangs, planters & jacarandas."""
    b = WalkableArchitecturalBuilder()
    _register_mats(b, sunlit)
    b.register_custom_material(
        "sign_mall_pavilion",
        make_highres_sign_material("HIGHLANDS PARK PAVILION", "OPEN-AIR RETAIL  •  CAFE  •  MARKET", bg_rgb=(44, 38, 34)),
    )

    # 1. Sunlit Travertine Promenade & Raised Pavilion Floor Slab (Y = 0.16 m)
    b.add_box("travertine_paving", 0.0, -0.06, 1.8, 34.0, 0.12, 23.0, 0.24)
    y0 = 0.16
    b.add_box("interior_tile", 0.0, y0 * 0.5, -1.6, 26.0, y0, 12.6, 0.32)
    # Outdoor sunlit timber dining deck (+Z)
    b.add_box("parquet_wood", 0.0, 0.10, 6.8, 22.0, 0.12, 4.4, 0.35)

    # 2. HOLLOW WALKABLE PAVILION SHELL (X in [-12.6, +12.6], Z in [-7.6, +4.4], h = 4.20 m)
    # Central Walkable Mall Corridor: X in [-2.4, +2.4], Z in [-7.6, +4.4] (4.8m wide!)
    # Shop 1 (West Front — Café & Bakery): X in [-12.6, -2.4], Z in [-1.6, +4.4]
    # Shop 2 (East Front — Lifestyle Boutique): X in [+2.4, +12.6], Z in [-1.6, +4.4]
    # Shop 3 (Rear Market & Deli, West+East wings or Full West Rear):
    #   Let's make 3 clearly distinct enterable shop units:
    #   - Shop 1 (West): X in [-12.6, -2.4], Z in [-1.4, +4.4] (Café & Bakery)
    #   - Shop 2 (East): X in [+2.4, +12.6], Z in [-1.4, +4.4] (Boutique)
    #   - Shop 3 (North-West Rear Market): X in [-12.6, -2.4], Z in [-7.6, -1.4] + East Rear Deli X in [+2.4, +12.6], Z in [-7.6, -1.4]
    #   (We keep Shop 1, Shop 2, and Shop 3 cleanly partitioned with 2.4m+ OPEN doorways off the corridor AND front!)
    h1 = 4.20
    # Front Facade Wall (Z = +4.4): Wide 4.4m OPEN Central Mall Entrance + 2.4m OPEN Shopfront Entrances!
    b.add_wall_x(
        "sunlit_concrete", -12.6, 12.6, 4.4, y0, h1, 0.26,
        openings=[
            {"cx": -9.8, "w": 3.2, "y_bot": 0.45, "y_top": 3.20, "kind": "window"},
            {"cx": -5.8, "w": 2.4, "y_bot": 0.0, "y_top": 2.75, "kind": "door"},   # Shop 1 Front Open Door
            {"cx": 0.0, "w": 4.4, "y_bot": 0.0, "y_top": 3.30, "kind": "door"},    # Central Mall Corridor Open Entrance
            {"cx": 5.8, "w": 2.4, "y_bot": 0.0, "y_top": 2.75, "kind": "door"},    # Shop 2 Front Open Door
            {"cx": 9.8, "w": 3.2, "y_bot": 0.45, "y_top": 3.20, "kind": "window"},
        ],
        frame_mat="bronze_trim",
    )
    # Rear Facade Wall (Z = -7.6): Wide 4.0m OPEN Rear Mall Entrance + sunlit windows
    b.add_wall_x(
        "harare_brick", -12.6, 12.6, -7.6, y0, h1, 0.26,
        openings=[
            {"cx": -7.6, "w": 3.2, "y_bot": 0.80, "y_top": 3.10, "kind": "window"},
            {"cx": 0.0, "w": 4.0, "y_bot": 0.0, "y_top": 3.20, "kind": "door"},    # Rear Open Corridor Entrance
            {"cx": 7.6, "w": 3.2, "y_bot": 0.80, "y_top": 3.10, "kind": "window"},
        ],
        frame_mat="bronze_trim",
    )
    # West & East Exterior Brick Walls with sunlit display windows
    for sx in (-1.0, 1.0):
        b.add_wall_z(
            "harare_brick", -7.6, 4.4, sx * 12.6, y0, h1, 0.26,
            openings=[
                {"cz": 1.4, "w": 3.0, "y_bot": 0.55, "y_top": 3.10, "kind": "window"},
                {"cz": -4.6, "w": 3.0, "y_bot": 0.80, "y_top": 3.10, "kind": "window"},
            ],
            frame_mat="bronze_trim",
        )

    # Interior Corridor Walls (X = -2.4 and X = +2.4) with 2.4m OPEN Doorways into all Shop Units!
    b.add_wall_z(
        "interior_plaster", -7.5, 4.3, -2.4, y0, h1, 0.20,
        openings=[
            {"cz": 1.4, "w": 2.4, "y_bot": 0.0, "y_top": 2.65, "kind": "door"},   # Shop 1 Corridor Entrance
            {"cz": -4.6, "w": 2.6, "y_bot": 0.0, "y_top": 2.65, "kind": "door"},  # Shop 3 Corridor Entrance
        ],
        frame_mat="bronze_trim",
    )
    b.add_wall_z(
        "interior_plaster", -7.5, 4.3, 2.4, y0, h1, 0.20,
        openings=[
            {"cz": 1.4, "w": 2.4, "y_bot": 0.0, "y_top": 2.65, "kind": "door"},   # Shop 2 Corridor Entrance
            {"cz": -4.6, "w": 2.4, "y_bot": 0.0, "y_top": 2.65, "kind": "door"},  # East Lounge/Market Annex
        ],
        frame_mat="bronze_trim",
    )
    # Dividing wall between Front Shops & Rear Shops (Z = -1.6)
    b.add_wall_x("interior_plaster", -12.5, -2.4, -1.6, y0, h1, 0.20)
    b.add_wall_x("interior_plaster", 2.4, 12.5, -1.6, y0, h1, 0.20)

    # Interior Furnishings for Central Corridor & 3 Enterable Shop Units:
    # Central Mall Corridor: sunlit planters & timber benches along edges (leaving 3.0m clear walk aisle)
    b.add_planter_box("sunlit_concrete", -1.65, y0, -1.6, 0.72, 0.52, 1.6, bush_count=2)
    b.add_planter_box("sunlit_concrete", 1.65, y0, -1.6, 0.72, 0.52, 1.6, bush_count=2)
    # Shop 1 (West Front — Highlands Café): counter, pastry case, 2 café tables
    b.add_box("parquet_wood", -10.8, y0 + 0.52, 1.2, 1.0, 1.04, 4.2, 0.5)
    b.add_box("sky_glass", -10.8, y0 + 1.26, 2.0, 0.75, 0.44, 1.6, 0.5)
    b.add_cafe_table_set(-7.6, y0, 1.8, chairs=4)
    b.add_cafe_table_set(-5.2, y0, -0.2, chairs=2)
    # Shop 2 (East Front — Lifestyle Boutique): display shelves, central display table, checkout
    b.add_shelf_rack(11.8, y0, 1.4, w=4.0, d=0.52, h=2.1, levels=4, rot_90=True)
    b.add_box("parquet_wood", 7.4, y0 + 0.44, 1.4, 2.4, 0.88, 1.2, 0.5)
    b.add_box("sunlit_concrete", 4.6, y0 + 0.50, -0.6, 2.2, 1.00, 0.75, 0.45)
    # Shop 3 (West Rear — Market & Deli): twin grocery aisles + checkout counter
    b.add_shelf_rack(-10.2, y0, -4.6, w=3.8, d=0.56, h=2.1, levels=4, rot_90=True)
    b.add_shelf_rack(-7.2, y0, -4.6, w=3.8, d=0.56, h=2.1, levels=4, rot_90=True)
    b.add_box("sunlit_concrete", -4.6, y0 + 0.50, -6.2, 2.4, 1.00, 0.78, 0.45)
    # East Rear Annex (Artisan Roastery Lounge): seating & shelving
    b.add_shelf_rack(11.8, y0, -4.6, w=3.6, d=0.52, h=2.1, levels=4, rot_90=True)
    b.add_cafe_table_set(7.4, y0, -4.6, chairs=4)

    # 3. Sunlit Roof Slab (with Skylight Clerestory over Central Corridor!), Colonnade & Pergola
    roof_y = y0 + h1
    # Ceiling/Roof slab with skylight opening above central corridor (X: -1.6..+1.6, Z: -5.5..+2.5)
    b.add_slab_with_hole("sunlit_concrete", -13.0, 13.0, -8.0, 4.8, roof_y, 0.36, hole=(-1.6, 1.6, -5.5, 2.5))
    # Glazed raised skylight monitor over central mall corridor (floods corridor with daylight!)
    b.add_box("bronze_trim", 0.0, roof_y + 0.72, -1.5, 3.6, 0.75, 8.4, 0.4)
    b.add_box("sky_glass", 0.0, roof_y + 1.12, -1.5, 3.4, 0.08, 8.2, 0.35)
    # Upper architectural parapet & terracotta brick frieze band
    b.add_box("harare_brick", 0.0, roof_y + 1.05, 4.8, 26.4, 1.45, 0.32, 0.32)
    b.add_box("harare_brick", 0.0, roof_y + 1.05, -8.0, 26.4, 1.45, 0.32, 0.32)
    for sx in (-1.0, 1.0):
        b.add_box("harare_brick", sx * 13.0, roof_y + 1.05, -1.6, 0.32, 1.45, 13.0, 0.32)
    b.add_box("bronze_trim", 0.0, roof_y + 1.80, 4.8, 26.6, 0.14, 0.44, 0.4)
    # Illuminated HIGHLANDS PARK PAVILION Sign centered on front parapet
    b.add_box("bronze_trim", 0.0, roof_y + 1.05, 5.05, 11.4, 1.42, 0.24, 0.4)
    b.add_uv_quad("sign_mall_pavilion", (-5.5, roof_y + 0.42, 5.20), (5.5, roof_y + 0.42, 5.20), (5.5, roof_y + 1.68, 5.20), (-5.5, roof_y + 1.68, 5.20))

    # Front Colonnade Piers, Split Left/Right Timber Dining Pergolas & Central Glazed Entry Canopy
    pier_xs = [-12.6, -8.4, -4.2, 4.2, 8.4, 12.6]
    perg_y = roof_y - 0.10
    for px in pier_xs:
        b.add_box("harare_brick", px, y0 + h1 * 0.5, 5.0, 0.68, h1, 0.68, 0.38)
        b.add_box("bronze_trim", px, perg_y, 7.0, 0.20, 0.26, 4.2, 0.4)
        b.add_box("bronze_trim", px, y0 + (perg_y - y0) * 0.5, 8.95, 0.18, perg_y - y0, 0.18, 0.5)
    # Left & right pergola header beams + dense timber rafters (leaving central entrance open!)
    for sx in (-1.0, 1.0):
        b.add_box("bronze_trim", sx * 8.4, perg_y, 8.95, 8.8, 0.24, 0.20, 0.4)
        for ri in range(13):
            rz = 5.25 + ri * 0.30
            b.add_box("parquet_wood", sx * 8.4, perg_y + 0.16, rz, 8.6, 0.14, 0.09, 0.45)
        # Vertical timber sun-shading fins on upper front parapet
        for fi in range(10):
            b.add_box("parquet_wood", sx * (6.2 + fi * 0.66), roof_y + 1.05, 5.02, 0.08, 1.35, 0.24, 0.5)
    # Central cantilevered architectural glass-and-steel mall entrance canopy
    b.add_box("bronze_trim", 0.0, perg_y + 0.35, 6.8, 7.8, 0.20, 4.0, 0.4)
    b.add_box("sky_glass", 0.0, perg_y + 0.46, 6.8, 7.2, 0.06, 3.5, 0.4)
    for lx in (-2.4, 0.0, 2.4):
        b.add_cylinder("warm_light", lx, perg_y + 0.22, 6.8, 0.16, 0.16, 0.05, 10)
    # Rooftop HVAC units behind parapet + terrace parasols & bollard lights
    b.add_hvac_unit(-7.2, roof_y + 0.38, -2.2, scale=0.95)
    b.add_hvac_unit(7.2, roof_y + 0.38, -2.2, scale=0.95)
    for tx in (-9.6, 9.6):
        b.add_cylinder("bronze_trim", tx, 0.16 + 0.78, 6.8, 0.04, 0.035, 1.85, 8)
        b.add_cylinder("sunlit_plaster", tx, 0.16 + 2.45, 6.8, 1.45, 0.14, 0.46, 12, 0.4)
    for bx in (-10.6, -7.2, -3.6, 3.6, 7.2, 10.6):
        b.add_bollard_light(bx, 0.0, 11.4, height=0.88)

    # 4. Outdoor Dining Terrace Furniture, Planters, Streetlamps & Flanking Jacarandas
    for tx in (-9.6, -5.6, 5.6, 9.6):
        b.add_cafe_table_set(tx, 0.16, 6.8, chairs=4)
    for bx in (-8.2, -3.8, 3.8, 8.2):
        b.add_sunlit_bench(bx, 0.0, 10.6, rot_90=False)
    for px in (-11.6, -6.2, 6.2, 11.6):
        b.add_planter_box("harare_brick", px, 0.0, 9.6, 2.2, 0.56, 1.0, bush_count=3)
    for sx in (-1.0, 1.0):
        b.add_sunlit_streetlamp(sx * 13.6, 0.0, 10.8, height=4.8)
        b.add_rich_jacaranda(sx * 15.2, 0.0, 8.2, scale=1.15, seed=int(sx + 20))
        b.add_rich_jacaranda(sx * 15.2, 0.0, -5.5, scale=1.10, seed=int(sx + 24))

    out_path = os.path.join(HIGHLANDS_OUT_DIR, "highlands_park_mall_pavilion.glb")
    tris, nbytes, ntex = b.export_glb(out_path, "HighlandsParkMallPavilion", mat_lib)
    print(f"[OK] {out_path} -> {tris:,} tris | {nbytes:,} bytes | {ntex} PBR textures")
    return out_path, tris, nbytes, ntex


# ===========================================================================
# 4. HIGHLANDS ENTERPRISE GATE — Walkable Guard Booth + Open Vehicle Lanes
# ===========================================================================

def build_highlands_enterprise_gate(mat_lib: dict, sunlit: dict):
    """Realistic Harare suburban estate / commercial security gatehouse:
    bright concrete & brick finishes (ZERO dark ground slabs), open vehicle lanes
    with raised booms, cantilevered canopy with HIGHLANDS PARK sign, and an
    ENTERABLE hollow guard booth interior (2.4m open doorway, desk, monitors, windows)."""
    b = WalkableArchitecturalBuilder()
    _register_mats(b, sunlit)
    b.register_custom_material(
        "sign_highlands_park",
        make_highres_sign_material("HIGHLANDS PARK", "ENTERPRISE ROAD  •  HARARE", bg_rgb=(36, 42, 50)),
    )

    # 1. Bright Sunlit Paved Vehicle Lanes & Raised Sidewalks (ZERO black/dark slabs, ZERO z-fighting!)
    b.add_box("travertine_paving", 0.0, -0.06, 0.0, 23.0, 0.12, 6.6, 0.26)
    b.add_box("sunlit_concrete", 0.0, -0.06, 5.4, 23.0, 0.12, 4.2, 0.22)
    b.add_box("sunlit_concrete", 0.0, -0.06, -5.4, 23.0, 0.12, 4.2, 0.22)
    for sx in (-1.0, 1.0):
        b.add_box("travertine_paving", sx * 13.4, 0.08, 0.0, 4.2, 0.16, 14.8, 0.28)
        b.add_box("sunlit_concrete", sx * 11.2, 0.10, 0.0, 0.26, 0.20, 14.8, 0.35)
    # Central raised concrete & travertine guard island
    b.add_box("sunlit_concrete", 0.0, 0.10, 0.0, 4.0, 0.20, 10.6, 0.30)
    b.add_box("travertine_paving", 0.0, 0.21, 0.0, 3.6, 0.03, 10.0, 0.35)

    # 2. Bright Concrete & Harare Face-Brick Double Portal Pylons
    for sx in (-1.0, 1.0):
        px = sx * 11.8
        b.add_box("harare_brick", px, 3.15, 0.0, 2.3, 6.3, 3.4, 0.34)
        b.add_box("sunlit_concrete", px, 0.42, 0.0, 2.65, 0.84, 3.75, 0.32)
        b.add_box("sunlit_concrete", px - sx * 1.0, 3.40, 0.0, 0.50, 6.0, 3.65, 0.32)
        b.add_box("sunlit_concrete", px, 6.42, 0.0, 2.55, 0.22, 3.65, 0.35)
        # Flanking brick wing wall with vertical bronze louver screen
        b.add_box("harare_brick", px + sx * 2.6, 1.55, -0.30, 3.2, 3.1, 0.85, 0.35)
        b.add_box("sunlit_concrete", px + sx * 2.6, 3.18, -0.30, 3.4, 0.16, 1.05, 0.35)
        for fi in range(10):
            b.add_box("bronze_trim", px + sx * (1.4 + fi * 0.34), 2.0, -0.30, 0.07, 3.2, 0.24, 0.5)
        # Structural steel V-struts carrying canopy
        for cz in (-1.1, 1.1):
            b.add_beam("bronze_trim", (px - sx * 0.4, 5.1, cz), (px - sx * 2.6, 6.55, cz), 0.20, 0.22)
            b.add_beam("bronze_trim", (px + sx * 0.4, 5.3, cz), (px + sx * 2.2, 6.55, cz), 0.18, 0.20)

    # 3. Cantilevered Modernist Concrete/Steel & Timber Canopy + HIGHLANDS PARK Sign
    canopy_w, canopy_d, canopy_y = 30.4, 5.8, 6.65
    b.add_box("sunlit_concrete", 0.0, canopy_y + 0.38, canopy_d * 0.5, canopy_w, 0.78, 0.32, 0.30)
    b.add_box("sunlit_concrete", 0.0, canopy_y + 0.38, -canopy_d * 0.5, canopy_w, 0.78, 0.32, 0.30)
    for sx in (-1.0, 1.0):
        b.add_box("sunlit_concrete", sx * canopy_w * 0.5, canopy_y + 0.38, 0.0, 0.32, 0.78, canopy_d + 0.32, 0.30)
    b.add_box("satin_steel", 0.0, canopy_y + 0.80, 0.0, canopy_w + 0.24, 0.14, canopy_d + 0.24, 0.28)
    # Warm timber soffit slats & recessed downlights
    for i in range(30):
        b.add_box("parquet_wood", -14.2 + i * 0.98, canopy_y + 0.05, 0.0, 0.30, 0.10, canopy_d - 0.40, 0.45)
    for lx in (-8.5, -5.5, -2.5, 2.5, 5.5, 8.5):
        for lz in (-1.4, 1.4):
            b.add_cylinder("warm_light", lx, canopy_y - 0.03, lz, 0.18, 0.18, 0.05, 10)
    # Overhead steel Warren truss spine
    for i in range(13):
        x0 = -13.0 + i * 2.0
        for tz in (-1.2, 1.2):
            b.add_beam("satin_steel", (x0, canopy_y + 0.88, tz), (x0 + 1.0, canopy_y + 1.68, tz), 0.07, 0.07)
            b.add_beam("satin_steel", (x0 + 1.0, canopy_y + 1.68, tz), (x0 + 2.0, canopy_y + 0.88, tz), 0.07, 0.07)
            b.add_beam("bronze_trim", (x0, canopy_y + 1.68, tz), (x0 + 2.0, canopy_y + 1.68, tz), 0.10, 0.10)

    # Double-sided Illuminated HIGHLANDS PARK Sign
    sign_w, sign_h, sign_y = 10.8, 1.95, canopy_y + 0.96
    for sz in (1.0, -1.0):
        fz = sz * (canopy_d * 0.5 + 0.22)
        b.add_box("bronze_trim", 0.0, sign_y, fz - sz * 0.14, sign_w + 0.32, sign_h + 0.24, 0.28, 0.4)
        if sz > 0:
            b.add_uv_quad("sign_highlands_park", (-sign_w * 0.5, sign_y - sign_h * 0.5, fz + 0.02), (sign_w * 0.5, sign_y - sign_h * 0.5, fz + 0.02), (sign_w * 0.5, sign_y + sign_h * 0.5, fz + 0.02), (-sign_w * 0.5, sign_y + sign_h * 0.5, fz + 0.02))
        else:
            b.add_uv_quad("sign_highlands_park", (sign_w * 0.5, sign_y - sign_h * 0.5, fz - 0.02), (-sign_w * 0.5, sign_y - sign_h * 0.5, fz - 0.02), (-sign_w * 0.5, sign_y + sign_h * 0.5, fz - 0.02), (sign_w * 0.5, sign_y + sign_h * 0.5, fz - 0.02))

    # 4. HOLLOW ENTERABLE GUARD BOOTH INTERIOR (X in [-1.55, +1.55], Z in [-2.2, +2.2], h = 2.95 m)
    gy0, gh = 0.22, 2.95
    b.add_box("interior_tile", 0.0, gy0 + 0.02, 0.0, 3.1, 0.05, 4.4, 0.4)
    # Rear Wall (Z = -2.2): 1.25m wide × 2.40m tall OPEN doorway so player walks right into the guard booth!
    b.add_wall_x("sunlit_plaster", -1.55, 1.55, -2.2, gy0, gh, 0.22, openings=[{"cx": 0.0, "w": 1.25, "y_bot": 0.0, "y_top": 2.40, "kind": "door", "open_leaf": True}], frame_mat="bronze_trim")
    # Front Wall (Z = +2.2): Wide security observation window
    b.add_wall_x("harare_brick", -1.55, 1.55, 2.2, gy0, gh, 0.22, openings=[{"cx": 0.0, "w": 2.2, "y_bot": 1.05, "y_top": 2.45, "kind": "window"}], frame_mat="bronze_trim")
    # Left & Right Lane-Facing Walls (X = -1.55 and +1.55): Wide security windows facing vehicle lanes
    for sx in (-1.0, 1.0):
        b.add_wall_z("harare_brick", -2.2, 2.2, sx * 1.55, gy0, gh, 0.22, openings=[{"cz": 0.2, "w": 2.8, "y_bot": 1.05, "y_top": 2.45, "kind": "window"}], frame_mat="bronze_trim")
    # Guard booth cantilevered roof overhang & interior ceiling light
    b.add_box("sunlit_concrete", 0.0, gy0 + gh + 0.14, 0.0, 4.2, 0.28, 5.4, 0.35)
    b.add_box("warm_light", 0.0, gy0 + gh - 0.04, 0.0, 1.0, 0.05, 1.8, 0.5)
    # Interior Guard Desk, Dual CCTV Monitors & Swivel Chair (positioned at front +Z so walkway from rear door is wide open!)
    b.add_desk_with_monitors(0.0, gy0 + 0.04, 1.35, w=2.2, d=0.72, rot_90=False)
    b.add_cylinder("bronze_trim", 0.0, gy0 + 0.04, 0.45, 0.26, 0.26, 0.06, 10)
    b.add_cylinder("bronze_trim", 0.0, gy0 + 0.10, 0.45, 0.04, 0.04, 0.38, 8)
    b.add_box("linen_fabric", 0.0, gy0 + 0.50, 0.45, 0.48, 0.08, 0.48, 0.6)
    b.add_box("linen_fabric", 0.0, gy0 + 0.80, 0.24, 0.46, 0.52, 0.08, 0.6)

    # 5. Open Security Boom Barriers (Raised Open at 72° so Vehicle Lanes are 100% Passable!)
    for sx in (-1.0, 1.0):
        bx, bz = sx * 1.95, sx * 1.8
        b.add_box("bronze_trim", bx, gy0 + 0.52, bz, 0.40, 1.04, 0.40, 0.5)
        b.add_box("satin_steel", bx, gy0 + 1.06, bz, 0.44, 0.07, 0.44, 0.5)
        # Striped raised open boom arm (68 deg) clearly visible while keeping vehicle lane 100% open
        for seg in range(6):
            t0, t1 = seg / 6.0, (seg + 1) / 6.0
            p0 = (bx + sx * (1.45 * t0), gy0 + 0.96 + 3.45 * t0, bz)
            p1 = (bx + sx * (1.45 * t1), gy0 + 0.96 + 3.45 * t1, bz)
            b.add_beam("harare_brick" if seg % 2 == 0 else "sunlit_plaster", p0, p1, 0.09, 0.09)
        # Keypad bollard
        b.add_box("sunlit_concrete", sx * 1.85, gy0 + 0.65, bz + sx * 2.0, 0.26, 1.30, 0.26, 0.5)
        b.add_box("warm_light", sx * 1.99, gy0 + 1.06, bz + sx * 2.0, 0.04, 0.20, 0.16, 0.6)

    # 6. Landscaped Brick Planters, Pedestrian Railings, Streetlamps & Flanking Jacarandas
    for sx in (-1.0, 1.0):
        b.add_planter_box("harare_brick", sx * 15.0, 0.0, 2.8, 3.4, 0.64, 2.0, bush_count=3)
        b.add_planter_box("harare_brick", sx * 15.0, 0.0, -2.8, 3.4, 0.64, 2.0, bush_count=3)
        b.add_railing("bronze_trim", (sx * 11.2, 0.20, 2.2), (sx * 11.2, 0.20, 7.0), height=0.96, post_spacing=1.6, baluster_spacing=0.22)
        b.add_railing("bronze_trim", (sx * 11.2, 0.20, -7.0), (sx * 11.2, 0.20, -2.2), height=0.96, post_spacing=1.6, baluster_spacing=0.22)
        for bz_l in (-4.8, -2.2, 2.2, 4.8):
            b.add_bollard_light(sx * 11.55, 0.16, bz_l)
        b.add_sunlit_streetlamp(sx * 14.0, 0.16, 6.2, height=4.8)
        b.add_sunlit_streetlamp(sx * 14.0, 0.16, -6.2, height=4.8)
        b.add_rich_jacaranda(sx * 17.6, 0.0, 4.4, scale=1.15, seed=int(sx + 30))
        b.add_rich_jacaranda(sx * 17.6, 0.0, -4.4, scale=1.10, seed=int(sx + 34))
    b.add_planter_box("sunlit_concrete", 0.0, 0.21, 4.15, 2.4, 0.45, 1.4, bush_count=2)
    b.add_planter_box("sunlit_concrete", 0.0, 0.21, -4.15, 2.4, 0.45, 1.4, bush_count=2)

    # Additional roadside benches, pedestrian outer railings & flanking Jacarandas
    for sx in (-1.0, 1.0):
        b.add_railing("bronze_trim", (sx * 15.2, 0.16, 4.0), (sx * 15.2, 0.16, 7.0), height=0.94, post_spacing=1.5, baluster_spacing=0.22)
        b.add_railing("bronze_trim", (sx * 15.2, 0.16, -7.0), (sx * 15.2, 0.16, -4.0), height=0.94, post_spacing=1.5, baluster_spacing=0.22)
        b.add_sunlit_bench(sx * 13.4, 0.16, 4.4, rot_90=True)
        b.add_sunlit_bench(sx * 13.4, 0.16, -4.4, rot_90=True)
        b.add_rich_jacaranda(sx * 20.0, 0.0, 0.0, scale=1.10, seed=int(sx + 38))
    # Rear guardhouse step & entrance handrail
    b.add_box("sunlit_concrete", 0.0, 0.11, -2.55, 1.6, 0.22, 0.55, 0.4)
    out_path = os.path.join(HIGHLANDS_OUT_DIR, "highlands_enterprise_gate.glb")
    tris, nbytes, ntex = b.export_glb(out_path, "HighlandsEnterpriseGate", mat_lib)
    print(f"[OK] {out_path} -> {tris:,} tris | {nbytes:,} bytes | {ntex} PBR textures")
    return out_path, tris, nbytes, ntex


# ===========================================================================
# Verification + Exterior & Cutaway Interior Preview Renderer
# ===========================================================================

def load_glb_for_render(path: str):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, total_len = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67 and version == 2 and total_len == len(data)
    jlen = struct.unpack("<I", data[12:16])[0]
    g = json.loads(data[20:20 + jlen].decode("utf-8"))
    bin_data = data[20 + jlen + 8:]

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
    inverted_count = 0
    for mesh in g.get("meshes", []):
        for prim in mesh["primitives"]:
            pos = read_acc(prim["attributes"]["POSITION"])
            nrm = read_acc(prim["attributes"]["NORMAL"])
            uvs = read_acc(prim["attributes"]["TEXCOORD_0"])
            idx = read_acc(prim["indices"])
            all_pts.append(pos)
            mat = mats[prim["material"]]
            pbr = mat.get("pbrMetallicRoughness", {})
            tex = None
            if "baseColorTexture" in pbr:
                src = g["textures"][pbr["baseColorTexture"]["index"]]["source"]
                tex = tex_imgs[src]
            for k in range(0, len(idx) - 2, 3):
                i0, i1, i2 = int(idx[k]), int(idx[k + 1]), int(idx[k + 2])
                v0, v1, v2 = pos[i0], pos[i1], pos[i2]
                gn = np.cross(v1 - v0, v2 - v0)
                ln = np.linalg.norm(gn)
                if ln < 1e-8:
                    continue
                gn /= ln
                if float(np.dot(gn, nrm[i0])) < 0.0:
                    inverted_count += 1
                tris.append((v0, v1, v2, gn, tex, uvs[i0], uvs[i1], uvs[i2]))
    pts = np.vstack(all_pts)
    return tris, pts.min(axis=0), pts.max(axis=0), len(g["materials"]), len(g["textures"]), len(data), inverted_count


def render_view(tris, bmin, bmax, cam_pos, target, width=640, height=420, y_cut=None):
    fwd = target - cam_pos
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0], dtype=np.float32))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    yy = np.linspace(0.0, 1.0, height)[:, None]
    img = np.zeros((height, width, 3), dtype=np.float32)
    img[:, :, 0] = 0.56 + 0.30 * yy
    img[:, :, 1] = 0.74 + 0.16 * yy
    img[:, :, 2] = 0.92 - 0.10 * yy
    img[int(height * 0.68):, :, :] = np.array([0.52, 0.56, 0.48])
    zbuf = np.full((height, width), 1e9, dtype=np.float32)

    sun = np.array([0.48, 0.78, 0.42], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    f_len = width * 0.90

    for v0, v1, v2, n, tex, u0, u1, u2 in tris:
        if y_cut is not None and (v0[1] > y_cut and v1[1] > y_cut and v2[1] > y_cut):
            continue
        if np.dot(n, cam_pos - v0) <= 0.0:
            continue
        vs = np.stack([v0, v1, v2]) - cam_pos
        cz = vs @ fwd
        if np.any(cz <= 0.10):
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
        shade = 0.42 + 0.16 * max(0.0, float(n[1])) + 0.58 * ndotl
        th, tw, _ = tex.shape
        uu = ((w0 * u0[0] + w1 * u1[0] + w2 * u2[0]) % 1.0) * (tw - 1)
        vv = ((w0 * u0[1] + w1 * u1[1] + w2 * u2[1]) % 1.0) * (th - 1)
        tx = np.clip(uu[hit].astype(np.int32), 0, tw - 1)
        ty = np.clip(vv[hit].astype(np.int32), 0, th - 1)
        sub_img = img[miny:maxy + 1, minx:maxx + 1]
        sub_img[hit] = np.clip(tex[ty, tx] * shade, 0.0, 1.0)

    return np.clip(img * 255.0, 0, 255).astype(np.uint8)


def render_previews(outputs):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    cut_heights = {
        "ridgeway_north_estate_villa.glb": 2.95,
        "ridgeway_corner_veranda.glb": 3.05,
        "highlands_park_mall_pavilion.glb": 3.40,
        "highlands_enterprise_gate.glb": 2.80,
    }
    sheet_w, sheet_h = 1320, 920
    # 2x2 grid per sheet: Exterior sheet + Cutaway Interior sheet
    ext_canvas = Image.new("RGB", (sheet_w, sheet_h), (28, 32, 38))
    cut_canvas = Image.new("RGB", (sheet_w, sheet_h), (28, 32, 38))
    edraw, cdraw = ImageDraw.Draw(ext_canvas), ImageDraw.Draw(cut_canvas)
    f_hdr = _load_font(22)
    f_lbl = _load_font(16)
    edraw.text((16, 12), "HIGHLANDS & RIDGEWAY — EXTERIOR PREVIEWS (SUNLIT 1:1 HARARE)", fill=(245, 248, 252), font=f_hdr)
    cdraw.text((16, 12), "HIGHLANDS & RIDGEWAY — CUTAWAY WALKABLE INTERIOR PREVIEWS", fill=(245, 248, 252), font=f_hdr)

    stats = []
    for i, (path, _, _, _) in enumerate(outputs):
        name = os.path.basename(path)
        tris, bmin, bmax, nmats, ntex, nbytes, inv = load_glb_for_render(path)
        center = (bmin + bmax) * 0.5
        extent = max(float(np.linalg.norm(bmax - bmin)), 1.0)
        ext_cam = center + np.array([extent * 0.52, extent * 0.34, extent * 0.78], dtype=np.float32)
        cut_cam = np.array([center[0] + extent * 0.24, extent * 0.62, center[2] + extent * 0.42], dtype=np.float32)
        cut_tgt = np.array([center[0], 1.2, center[2] - 0.5], dtype=np.float32)

        ext_img = render_view(tris, bmin, bmax, ext_cam, center, 630, 390, y_cut=None)
        cut_img = render_view(tris, bmin, bmax, cut_cam, cut_tgt, 630, 390, y_cut=cut_heights[name])

        r, c = divmod(i, 2)
        px = 18 + c * 648
        py = 50 + r * 430
        ext_canvas.paste(Image.fromarray(ext_img), (px, py))
        cut_canvas.paste(Image.fromarray(cut_img), (px, py))
        lbl = f"{name} | {len(tris):,} tris | {nmats} mats / {ntex} tex | inv={inv}"
        edraw.text((px + 6, py + 396), lbl, fill=(195, 242, 205), font=f_lbl)
        cdraw.text((px + 6, py + 396), f"{name} (cutaway Y <= {cut_heights[name]}m)", fill=(252, 226, 155), font=f_lbl)
        dims = [round(float(d), 2) for d in (bmax - bmin)]
        stats.append((name, len(tris), nmats, ntex, nbytes, dims, inv))

    ext_path = os.path.join(PREVIEW_DIR, "highlands_ridgeway_exterior.png")
    cut_path = os.path.join(PREVIEW_DIR, "highlands_ridgeway_interior_cutaway.png")
    ext_canvas.save(ext_path, optimize=True)
    cut_canvas.save(cut_path, optimize=True)
    print(f"\nSaved previews:\n  {ext_path}\n  {cut_path}")
    return stats


def main():
    os.makedirs(HIGHLANDS_OUT_DIR, exist_ok=True)
    os.makedirs(RIDGEWAY_OUT_DIR, exist_ok=True)
    mat_lib = make_material_library(512)
    sunlit = make_sunlit_harare_materials(512)

    outputs = [
        build_ridgeway_north_estate_villa(mat_lib, sunlit),
        build_ridgeway_corner_veranda(mat_lib, sunlit),
        build_highlands_park_mall_pavilion(mat_lib, sunlit),
        build_highlands_enterprise_gate(mat_lib, sunlit),
    ]
    stats = render_previews(outputs)
    print("\n=== VERIFICATION SUMMARY ===")
    for name, tris, nmats, ntex, nbytes, dims, inv in stats:
        print(f"  {name}: {tris:,} tris | {nmats} mats / {ntex} PBR tex | {nbytes/(1024*1024):.2f} MB | dims {dims} m | inverted_normals={inv}")


if __name__ == "__main__":
    main()
