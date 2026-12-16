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

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BASE_OUT = os.path.join(SCRIPT_DIR, "assets", "blender")
BUDIRIRO_GLB = os.path.join(BASE_OUT, "budiriro_glen_view", "budiriro_civic_hall.glb")
GLEN_VIEW_GLB = os.path.join(BASE_OUT, "budiriro_glen_view", "glen_view_complex_hall.glb")
DZIVARASEKWA_GLB = os.path.join(BASE_OUT, "kuwadzana_dzivarasekwa", "dzivarasekwa_clock_plaza.glb")
KUWADZANA_GLB = os.path.join(BASE_OUT, "kuwadzana_dzivarasekwa", "kuwadzana_terminus_canopy.glb")


# ---------------------------------------------------------------------------
# Bright Sunlit West Harare PBR Material Library (Zero Black Ground Slabs)
# ---------------------------------------------------------------------------

def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h.astype(np.float32), strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def load_bold_font(size: int):
    candidates = [
        "/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
        "/usr/share/fonts/truetype/freefont/FreeSansBold.ttf",
    ]
    for path in candidates:
        if os.path.exists(path):
            try:
                return ImageFont.truetype(path, size)
            except Exception:
                pass
    return ImageFont.load_default()


def make_hd_sign_material(
    text: str,
    bg_rgb=(24, 62, 46),
    fg_rgb=(252, 224, 132),
    border_rgb=(228, 194, 96),
    font_size=56,
    w=1024,
    h=192,
    metallic=0.25,
    roughness=0.30,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=5)
    draw.rectangle([18, 18, w - 19, h - 19], outline=border_rgb, width=2)
    for cx in (32, w - 32):
        for cy in (32, h - 32):
            draw.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=border_rgb)
    font = load_bold_font(font_size)
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1]
    draw.text((tx + 3, ty + 3), text, fill=(14, 14, 14), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.0)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.where(lum > 0.45, int(min(0.82, metallic + 0.40) * 255), int(metallic * 255)).astype(np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_clock_dial_material(size: int = 512):
    img = Image.new("RGB", (size, size), (64, 52, 42))
    draw = ImageDraw.Draw(img)
    c = size // 2
    r_outer = int(size * 0.48)
    r_face = int(size * 0.43)
    draw.ellipse([c - r_outer, c - r_outer, c + r_outer, c + r_outer], fill=(92, 72, 46), outline=(198, 162, 86), width=6)
    draw.ellipse([c - r_face, c - r_face, c + r_face, c + r_face], fill=(248, 243, 228), outline=(52, 42, 32), width=5)
    r_inner = int(size * 0.30)
    draw.ellipse([c - r_inner, c - r_inner, c + r_inner, c + r_inner], outline=(182, 146, 74), width=3)

    for i in range(60):
        ang = math.radians(i * 6 - 90)
        ca, sa = math.cos(ang), math.sin(ang)
        is_hr = (i % 5 == 0)
        r0 = int(size * (0.35 if is_hr else 0.39))
        r1 = int(size * 0.415)
        draw.line(
            [(c + r0 * ca, c + r0 * sa), (c + r1 * ca, c + r1 * sa)],
            fill=(24, 22, 20) if is_hr else (76, 70, 62),
            width=7 if is_hr else 2,
        )

    numerals = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
    font = load_bold_font(26)
    r_num = int(size * 0.24)
    for idx, num in enumerate(numerals):
        ang = math.radians(idx * 30 - 90)
        nx = c + r_num * math.cos(ang)
        ny = c + r_num * math.sin(ang)
        bb = draw.textbbox((0, 0), num, font=font)
        tw, th = bb[2] - bb[0], bb[3] - bb[1]
        draw.text((nx - tw / 2 - bb[0], ny - th / 2 - bb[1]), num, fill=(28, 24, 20), font=font)

    for deg, length, width in [(210, 0.22, 10), (330, 0.33, 7)]:
        ang = math.radians(deg - 90)
        draw.line([(c, c), (c + size * length * math.cos(ang), c + size * length * math.sin(ang))], fill=(26, 22, 18), width=width)
    draw.ellipse([c - 14, c - 14, c + 14, c + 14], fill=(192, 154, 72), outline=(38, 30, 22), width=3)

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal((1.0 - lum).astype(np.float32), 2.0)
    rough = np.where(lum > 0.75, 48, 95).astype(np.uint8)
    metal = np.where(lum < 0.35, 190, 25).astype(np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_sunlit_harare_materials(size: int = 512):
    """Bright sunlit Harare materials — warm terracotta, sunlit sandstone, light grey asphalt, crisp yellow lines."""
    rng = np.random.default_rng(707)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Sunlit Harare Terracotta Face Brick (warm bright clay red-ochre + light sandy mortar)
    rows, cols = 16, 8
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.045, (rows, cols))[ri % rows, ci % cols]
    gr = rng.normal(0.0, 0.02, (size, size))
    alb = np.stack([
        np.where(mortar, 0.72, 0.76 + bvar + gr),
        np.where(mortar, 0.68, 0.43 + bvar * 0.65 + gr),
        np.where(mortar, 0.61, 0.29 + bvar * 0.45 + gr),
    ], axis=-1)
    h = np.where(mortar, 0.25, 0.78 + gr * 1.3 + bvar * 0.3)
    mats["terracotta_brick"] = pack_pbr(alb, h, np.where(mortar, 0.92, 0.78 + gr), np.zeros((size, size)), 2.8)

    # 2. Bright Sunlit Cream-Ochre Municipal Plaster (Exterior & Interior walls)
    grain = rng.normal(0.0, 0.018, (size, size))
    alb = np.stack([0.92 + grain, 0.88 + grain, 0.79 + grain], axis=-1)
    mats["municipal_plaster"] = pack_pbr(alb, 0.55 + grain * 2.5, np.clip(0.82 + grain, 0.72, 0.92), np.zeros((size, size)), 2.0)

    # 3. Sunlit Board-Formed Light Concrete (Columns, slabs, trims)
    n1 = rng.normal(0.0, 0.022, (size, size))
    sy = ((y % 128) < 2).astype(np.float32)
    sx = ((x % 128) < 2).astype(np.float32)
    base = 0.80 + n1 - 0.06 * sy - 0.05 * sx
    alb = np.stack([base * 1.01, base * 0.99, base * 0.95], axis=-1)
    mats["board_concrete"] = pack_pbr(alb, 0.72 + n1 * 1.6 - 0.28 * sy - 0.22 * sx, np.clip(0.75 + n1, 0.60, 0.90), np.zeros((size, size)), 2.2)

    # 4. Sunlit Zimbabwean Sandstone Courtyard Paving (Warm golden-buff stone tiles)
    tx_m = (x % 64 < 3) | (y % 64 < 3)
    tv = rng.normal(0.0, 0.032, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    alb = np.stack([
        np.where(tx_m, 0.58, 0.82 + tv + gr),
        np.where(tx_m, 0.54, 0.75 + tv + gr),
        np.where(tx_m, 0.46, 0.61 + tv + gr),
    ], axis=-1)
    mats["sandstone_paving"] = pack_pbr(alb, np.where(tx_m, 0.25, 0.80 + gr), np.where(tx_m, 0.92, 0.80), np.zeros((size, size)), 2.6)

    # 5. Sunlit Interlocking Paving Stone (Warm grey-tan blocks)
    p_m = (x % 32 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.032, (16, 8))[(x // 32) % 16, (y // 64) % 8]
    alb = np.stack([
        np.where(p_m, 0.48, 0.73 + pv + gr),
        np.where(p_m, 0.46, 0.68 + pv + gr),
        np.where(p_m, 0.42, 0.60 + pv + gr),
    ], axis=-1)
    mats["paving_stone"] = pack_pbr(alb, np.where(p_m, 0.25, 0.80 + gr), np.where(p_m, 0.92, 0.80), np.zeros((size, size)), 2.6)

    # 6. Lighter Weathered Grey Asphalt (Sunlit Harare roadway — NEVER black!)
    asp = rng.normal(0.0, 0.032, (size, size))
    aggr = (rng.random((size, size)) > 0.90).astype(np.float32) * 0.07
    alb = np.stack([0.46 + asp + aggr, 0.47 + asp + aggr, 0.49 + asp + aggr], axis=-1)
    mats["weathered_asphalt"] = pack_pbr(alb, 0.52 + asp * 2.5 + aggr, np.clip(0.84 + asp, 0.72, 0.95), np.zeros((size, size)), 2.4)

    # 7. Crisp Traffic-Yellow Bay Marking Paint
    yn = rng.normal(0.0, 0.015, (size, size))
    alb = np.stack([0.96 + yn, 0.80 + yn, 0.14 + yn], axis=-1)
    mats["yellow_marking"] = pack_pbr(alb, 0.60 + yn, np.full((size, size), 0.55), np.zeros((size, size)), 1.4)

    # 8. Yellow/Black Safety Hazard Curb Concrete
    diag = (((x + y) // 48) % 2).astype(np.float32)
    alb = np.stack([
        np.where(diag > 0.5, 0.94 + gr, 0.22 + gr),
        np.where(diag > 0.5, 0.78 + gr, 0.22 + gr),
        np.where(diag > 0.5, 0.12 + gr, 0.23 + gr),
    ], axis=-1)
    mats["safety_curb_concrete"] = pack_pbr(alb, 0.55 + gr * 2.2, np.clip(0.78 + gr, 0.65, 0.92), np.zeros((size, size)), 2.2)

    # 9. Light Interior Terrazzo Tile Floor (Bright clean walkable interior floor)
    tj = (x % 64 < 2) | (y % 64 < 2)
    sp = (rng.random((size, size)) > 0.92).astype(np.float32) * -0.10
    alb = np.stack([
        np.where(tj, 0.64, 0.86 + sp + gr * 0.5),
        np.where(tj, 0.62, 0.83 + sp + gr * 0.5),
        np.where(tj, 0.58, 0.76 + sp + gr * 0.5),
    ], axis=-1)
    mats["interior_terrazzo"] = pack_pbr(alb, np.where(tj, 0.30, 0.78), np.where(tj, 0.85, 0.36), np.zeros((size, size)), 1.8)

    # 10. Light Industrial Workshop Concrete Floor
    ej = (x % 128 < 2) | (y % 128 < 2)
    alb = np.stack([
        np.where(ej, 0.54, 0.74 + gr),
        np.where(ej, 0.53, 0.73 + gr),
        np.where(ej, 0.51, 0.70 + gr),
    ], axis=-1)
    mats["workshop_floor"] = pack_pbr(alb, np.where(ej, 0.30, 0.72 + gr), np.full((size, size), 0.66), np.zeros((size, size)), 2.0)

    # 11. Sunlit Light Granite Cladding (Steps, plinths, trim)
    gj = (x % 128 < 3) | (y % 64 < 3)
    pv2 = rng.normal(0.0, 0.028, (8, 4))[(y // 64) % 8, (x // 128) % 4]
    gb = np.where(gj, 0.42, 0.64 + pv2 + gr)
    alb = np.stack([gb * 1.01, gb * 1.00, gb * 0.97], axis=-1)
    mats["granite_cladding"] = pack_pbr(alb, np.where(gj, 0.25, 0.80 + gr), np.where(gj, 0.86, 0.42), np.where(gj, 0.0, 0.06), 2.4)

    # 12. Heritage Oxide-Red Corrugated IBR Roof
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    wear = np.clip(rng.normal(0.0, 0.025, (size, size)), -0.04, 0.08)
    alb = np.stack([0.62 + 0.12 * rib + wear, 0.24 + 0.06 * rib + wear * 0.5, 0.19 + 0.05 * rib + wear * 0.4], axis=-1)
    mats["corrugated_red_roof"] = pack_pbr(alb, 0.30 + 0.55 * rib, np.clip(0.42 + wear, 0.28, 0.65), np.clip(0.52 - wear, 0.28, 0.68), 3.0)

    # 13. Bright Galvanized Corrugated Roof
    alb = np.stack([0.62 + 0.14 * rib, 0.65 + 0.14 * rib, 0.68 + 0.14 * rib], axis=-1)
    mats["corrugated_roof"] = pack_pbr(alb, 0.30 + 0.55 * rib, np.full((size, size), 0.38), np.full((size, size), 0.72), 3.0)

    # 14. Transit Blue-Teal Corrugated Roof
    alb = np.stack([0.18 + 0.08 * rib, 0.44 + 0.11 * rib, 0.62 + 0.12 * rib], axis=-1)
    mats["corrugated_blue_roof"] = pack_pbr(alb, 0.30 + 0.55 * rib, np.full((size, size), 0.38), np.full((size, size), 0.60), 3.0)

    # 15. Warm Sunlit Timber / Furniture Wood
    plank = (y % 64) < 3
    gw = 0.03 * np.sin(x * 0.08 + gr)
    alb = np.stack([
        np.where(plank, 0.32, 0.60 + gw),
        np.where(plank, 0.22, 0.42 + gw * 0.7),
        np.where(plank, 0.14, 0.24 + gw * 0.5),
    ], axis=-1)
    mats["warm_wood"] = pack_pbr(alb, np.where(plank, 0.25, 0.76 + gw * 2.0), np.full((size, size), 0.64), np.zeros((size, size)), 2.2)

    # 16. Market Woven Canvas Tarps
    for tname, (cr, cg, cb, seed) in {
        "tarp_blue": (0.18, 0.44, 0.76, 11),
        "tarp_ochre": (0.86, 0.60, 0.18, 12),
        "tarp_emerald": (0.16, 0.56, 0.34, 13),
        "tarp_terracotta": (0.78, 0.32, 0.22, 14),
    }.items():
        trng = np.random.default_rng(seed)
        weave = 0.025 * np.sin(x * (2.0 * math.pi / 8.0)) + 0.025 * np.sin(y * (2.0 * math.pi / 8.0))
        stripe = (((x // 32) % 2) * 0.14)
        tn = trng.normal(0.0, 0.015, (size, size))
        alb = np.stack([
            np.clip(cr + stripe + weave + tn, 0.06, 0.97),
            np.clip(cg + stripe * 0.95 + weave + tn, 0.06, 0.97),
            np.clip(cb + stripe * 0.85 + weave + tn, 0.06, 0.97),
        ], axis=-1)
        mats[tname] = pack_pbr(alb, 0.5 + weave * 2.5, np.full((size, size), 0.84), np.zeros((size, size)), 1.8)

    # 17. Clock Dial
    mats["clock_dial"] = make_clock_dial_material(512)

    return mats


# ---------------------------------------------------------------------------
# Outward-Normal-Verified Geometry Helpers (ZERO Inverted Normals!)
# ---------------------------------------------------------------------------

def add_quad_out(b: ArchitecturalBuilder, mat: str, p0, p1, p2, p3, expected_normal, uv_scale: float = 0.25, stretch_uv: bool = False):
    """Add a quad whose winding is guaranteed to align with expected_normal."""
    v0, v1, v3 = np.array(p0, float), np.array(p1, float), np.array(p3, float)
    n = np.cross(v1 - v0, v3 - v0)
    if np.dot(n, np.array(expected_normal, float)) < 0.0:
        b.add_quad(mat, p0, p3, p2, p1, uv_scale=uv_scale, stretch_uv=stretch_uv)
    else:
        b.add_quad(mat, p0, p1, p2, p3, uv_scale=uv_scale, stretch_uv=stretch_uv)


def add_tri_out(b: ArchitecturalBuilder, mat: str, p0, p1, p2, expected_normal, uv_scale: float = 0.25):
    v0, v1, v2 = np.array(p0, float), np.array(p1, float), np.array(p2, float)
    n = np.cross(v1 - v0, v2 - v0)
    if np.dot(n, np.array(expected_normal, float)) < 0.0:
        b.add_tri(mat, p0, p2, p1, uv_scale=uv_scale)
    else:
        b.add_tri(mat, p0, p1, p2, uv_scale=uv_scale)


def add_cylinder_out(b: ArchitecturalBuilder, mat: str, cx, y0, cz, r_bot, r_top, height, segs=14, uv_scale=0.35, cap_top=True):
    """Cylinder with verified OUTWARD-pointing side and top-cap normals."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        am = 0.5 * (a0 + a1)
        p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
        p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
        p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
        p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
        add_quad_out(b, mat, p0, p1, p2, p3, (math.cos(am), 0.0, math.sin(am)), uv_scale)
    if cap_top and r_top > 1e-4:
        center = (cx, y1, cz)
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
            p1 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
            add_tri_out(b, mat, center, p1, p0, (0.0, 1.0, 0.0), uv_scale)


def add_ring_out(b: ArchitecturalBuilder, mat: str, cx, y0, cz, r_in, r_out, height, segs=16, uv_scale=0.35):
    """Hollow cylindrical ring with verified outward normals on outer wall, inner wall, and top rim."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        am = 0.5 * (a0 + a1)
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        cm, sm = math.cos(am), math.sin(am)
        add_quad_out(b, mat, (cx + r_out * c0, y0, cz + r_out * s0), (cx + r_out * c1, y0, cz + r_out * s1),
                     (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_out * c0, y1, cz + r_out * s0), (cm, 0.0, sm), uv_scale)
        add_quad_out(b, mat, (cx + r_in * c1, y0, cz + r_in * s1), (cx + r_in * c0, y0, cz + r_in * s0),
                     (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_in * c1, y1, cz + r_in * s1), (-cm, 0.0, -sm), uv_scale)
        add_quad_out(b, mat, (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_out * c0, y1, cz + r_out * s0),
                     (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_in * c1, y1, cz + r_in * s1), (0.0, 1.0, 0.0), uv_scale)


def add_beam(b: ArchitecturalBuilder, mat: str, p0, p1, w: float, h: float, uv_scale: float = 0.35):
    """Oriented 3D rectangular prism beam with verified outward normals on all 6 faces."""
    a = np.array(p0, dtype=float)
    c = np.array(p1, dtype=float)
    d = c - a
    length = np.linalg.norm(d)
    if length < 1e-6:
        return
    u = d / length
    ref = np.array([0.0, 1.0, 0.0]) if abs(u[1]) < 0.95 else np.array([1.0, 0.0, 0.0])
    side = np.cross(u, ref)
    side /= np.linalg.norm(side)
    up = np.cross(side, u)
    up /= np.linalg.norm(up)

    s = side * (w * 0.5)
    t = up * (h * 0.5)

    a0, a1, a2, a3 = a - s - t, a + s - t, a + s + t, a - s + t
    b0, b1, b2, b3 = c - s - t, c + s - t, c + s + t, c - s + t

    add_quad_out(b, mat, a0, a1, b1, b0, -up, uv_scale)
    add_quad_out(b, mat, a1, a2, b2, b1, side, uv_scale)
    add_quad_out(b, mat, a2, a3, b3, b2, up, uv_scale)
    add_quad_out(b, mat, a3, a0, b0, b3, -side, uv_scale)
    add_quad_out(b, mat, a0, a3, a2, a1, -u, uv_scale)
    add_quad_out(b, mat, b0, b1, b2, b3, u, uv_scale)


def add_streetlamp_out(b: ArchitecturalBuilder, cx, y0, cz, height=5.2):
    add_cylinder_out(b, "dark_bronze_metal", cx, y0, cz, 0.20, 0.15, 0.85, 10)
    add_cylinder_out(b, "dark_bronze_metal", cx, y0 + 0.85, cz, 0.09, 0.065, height - 1.15, 10)
    b.add_box("dark_bronze_metal", cx, y0 + height - 0.25, cz, 1.05, 0.10, 0.10, 0.5)
    for ox in (-0.46, 0.46):
        add_cylinder_out(b, "curtain_glass_gold", cx + ox, y0 + height - 0.18, cz, 0.13, 0.19, 0.34, 10)
        add_cylinder_out(b, "dark_bronze_metal", cx + ox, y0 + height + 0.16, cz, 0.21, 0.04, 0.15, 10)


def add_jacaranda_out(b: ArchitecturalBuilder, cx, y0, cz, scale=1.0):
    add_cylinder_out(b, "warm_wood", cx, y0, cz, 0.26 * scale, 0.16 * scale, 2.7 * scale, 10)
    clusters = [
        (0.0, 3.5, 0.0, 2.1, 1.25),
        (-1.15, 3.15, 0.75, 1.45, 0.95),
        (1.20, 3.25, -0.65, 1.55, 1.05),
        (0.55, 3.35, 1.15, 1.35, 0.92),
        (-0.85, 3.40, -1.05, 1.40, 0.96),
        (0.0, 4.40, 0.0, 1.45, 0.88),
    ]
    for ox, oy, oz, rx, ry in clusters:
        add_cylinder_out(
            b, "jacaranda_canopy",
            cx + ox * scale, y0 + (oy - ry * 0.5) * scale, cz + oz * scale,
            rx * 0.85 * scale, rx * 0.62 * scale, ry * scale, 10, 0.4,
        )


def add_wall_x(b: ArchitecturalBuilder, mat: str, x0: float, x1: float, y0: float, height: float, cz: float, thick: float, openings=None):
    """
    Axis-aligned wall along X from x0..x1 at z=cz with true hollow openings (doorways/windows).
    openings: list of (cx, width, sill_rel_y, head_rel_y) sorted or unsorted.
    """
    if not openings:
        b.add_box(mat, (x0 + x1) * 0.5, y0 + height * 0.5, cz, x1 - x0, height, thick, 0.25)
        return
    ops = sorted(openings, key=lambda o: o[0])
    cur_x = x0
    for ocx, ow, sy, hy in ops:
        ox0 = max(x0, ocx - ow * 0.5)
        ox1 = min(x1, ocx + ow * 0.5)
        if ox0 > cur_x + 1e-3:
            b.add_box(mat, (cur_x + ox0) * 0.5, y0 + height * 0.5, cz, ox0 - cur_x, height, thick, 0.25)
        # Sill spandrel below opening
        if sy > 1e-3:
            b.add_box(mat, (ox0 + ox1) * 0.5, y0 + sy * 0.5, cz, ox1 - ox0, sy, thick, 0.25)
        # Header lintel above opening
        if hy < height - 1e-3:
            top_h = height - hy
            b.add_box(mat, (ox0 + ox1) * 0.5, y0 + hy + top_h * 0.5, cz, ox1 - ox0, top_h, thick, 0.25)
        cur_x = max(cur_x, ox1)
    if cur_x < x1 - 1e-3:
        b.add_box(mat, (cur_x + x1) * 0.5, y0 + height * 0.5, cz, x1 - cur_x, height, thick, 0.25)


def add_wall_z(b: ArchitecturalBuilder, mat: str, z0: float, z1: float, y0: float, height: float, cx: float, thick: float, openings=None):
    """
    Axis-aligned wall along Z from z0..z1 at x=cx with true hollow openings (doorways/windows).
    openings: list of (cz, width, sill_rel_y, head_rel_y).
    """
    if not openings:
        b.add_box(mat, cx, y0 + height * 0.5, (z0 + z1) * 0.5, thick, height, z1 - z0, 0.25)
        return
    ops = sorted(openings, key=lambda o: o[0])
    cur_z = z0
    for ocz, ow, sy, hy in ops:
        oz0 = max(z0, ocz - ow * 0.5)
        oz1 = min(z1, ocz + ow * 0.5)
        if oz0 > cur_z + 1e-3:
            b.add_box(mat, cx, y0 + height * 0.5, (cur_z + oz0) * 0.5, thick, height, oz0 - cur_z, 0.25)
        if sy > 1e-3:
            b.add_box(mat, cx, y0 + sy * 0.5, (oz0 + oz1) * 0.5, thick, sy, oz1 - oz0, 0.25)
        if hy < height - 1e-3:
            top_h = height - hy
            b.add_box(mat, cx, y0 + hy + top_h * 0.5, (oz0 + oz1) * 0.5, thick, top_h, oz1 - oz0, 0.25)
        cur_z = max(cur_z, oz1)
    if cur_z < z1 - 1e-3:
        b.add_box(mat, cx, y0 + height * 0.5, (cur_z + z1) * 0.5, thick, height, z1 - cur_z, 0.25)


def add_door_frame(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, width: float, height: float, axis: str = "x", thick: float = 0.34, open_doors: bool = False):
    """Architectural doorway frame (jambs + header) around an OPEN walkable portal. Optionally adds swung-open door leaves."""
    jw = 0.09
    if axis == "x":
        b.add_box("dark_bronze_metal", cx - width * 0.5 + jw * 0.5, y0 + height * 0.5, cz, jw, height, thick + 0.06, 0.5)
        b.add_box("dark_bronze_metal", cx + width * 0.5 - jw * 0.5, y0 + height * 0.5, cz, jw, height, thick + 0.06, 0.5)
        b.add_box("dark_bronze_metal", cx, y0 + height - jw * 0.5, cz, width, jw, thick + 0.08, 0.5)
        b.add_box("board_concrete", cx, y0 + height + 0.10, cz, width + 0.30, 0.18, thick + 0.12, 0.4)
        if open_doors:
            leaf_w = width * 0.44
            # Two door leaves swung 90 degrees inward (-Z) so the portal stays 100% open & walkable
            for side in (-1, 1):
                lx = cx + side * (width * 0.5 - 0.14)
                b.add_box("warm_wood", lx, y0 + height * 0.49, cz - leaf_w * 0.5 - 0.16, 0.08, height - 0.08, leaf_w, 0.45)
                b.add_box("curtain_glass_gold", lx, y0 + height * 0.62, cz - leaf_w * 0.5 - 0.16, 0.10, height * 0.36, leaf_w * 0.62, 0.5)
    else:
        b.add_box("dark_bronze_metal", cx, y0 + height * 0.5, cz - width * 0.5 + jw * 0.5, thick + 0.06, height, jw, 0.5)
        b.add_box("dark_bronze_metal", cx, y0 + height * 0.5, cz + width * 0.5 - jw * 0.5, thick + 0.06, height, jw, 0.5)
        b.add_box("dark_bronze_metal", cx, y0 + height - jw * 0.5, cz, thick + 0.08, jw, width, 0.5)
        b.add_box("board_concrete", cx, y0 + height + 0.10, cz, thick + 0.12, 0.18, width + 0.30, 0.4)


def add_window_frame_in_opening(b: ArchitecturalBuilder, cx: float, cy: float, cz: float, w: float, h: float, axis: str = "x", panes_x: int = 3, panes_y: int = 3, glass_mat: str = "curtain_glass_blue"):
    """Multipane glazed window fitted cleanly inside a real wall opening (visible from both exterior & interior)."""
    if axis == "x":
        b.add_box(glass_mat, cx, cy, cz, w - 0.12, h - 0.12, 0.04, 0.5)
        b.add_box("dark_bronze_metal", cx - w * 0.5 + 0.04, cy, cz, 0.08, h, 0.24, 0.5)
        b.add_box("dark_bronze_metal", cx + w * 0.5 - 0.04, cy, cz, 0.08, h, 0.24, 0.5)
        b.add_box("dark_bronze_metal", cx, cy + h * 0.5 - 0.04, cz, w, 0.08, 0.24, 0.5)
        b.add_box("dark_bronze_metal", cx, cy - h * 0.5 + 0.04, cz, w, 0.08, 0.24, 0.5)
        for i in range(1, panes_x):
            b.add_box("dark_bronze_metal", cx - w * 0.5 + w * (i / panes_x), cy, cz, 0.04, h - 0.10, 0.10, 0.5)
        for j in range(1, panes_y):
            b.add_box("dark_bronze_metal", cx, cy - h * 0.5 + h * (j / panes_y), cz, w - 0.10, 0.04, 0.10, 0.5)
        b.add_box("board_concrete", cx, cy - h * 0.5 - 0.07, cz, w + 0.24, 0.14, 0.42, 0.4)
        b.add_box("board_concrete", cx, cy + h * 0.5 + 0.08, cz, w + 0.26, 0.16, 0.38, 0.4)
    else:
        b.add_box(glass_mat, cx, cy, cz, 0.04, h - 0.12, w - 0.12, 0.5)
        b.add_box("dark_bronze_metal", cx, cy, cz - w * 0.5 + 0.04, 0.24, h, 0.08, 0.5)
        b.add_box("dark_bronze_metal", cx, cy, cz + w * 0.5 - 0.04, 0.24, h, 0.08, 0.5)
        b.add_box("dark_bronze_metal", cx, cy + h * 0.5 - 0.04, cz, 0.24, 0.08, w, 0.5)
        b.add_box("dark_bronze_metal", cx, cy - h * 0.5 + 0.04, cz, 0.24, 0.08, w, 0.5)
        for i in range(1, panes_x):
            b.add_box("dark_bronze_metal", cx, cy, cz - w * 0.5 + w * (i / panes_x), 0.10, h - 0.10, 0.04, 0.5)
        for j in range(1, panes_y):
            b.add_box("dark_bronze_metal", cx, cy - h * 0.5 + h * (j / panes_y), cz, 0.10, 0.04, w - 0.10, 0.5)
        b.add_box("board_concrete", cx, cy - h * 0.5 - 0.07, cz, 0.42, 0.14, w + 0.24, 0.4)
        b.add_box("board_concrete", cx, cy + h * 0.5 + 0.08, cz, 0.38, 0.16, w + 0.26, 0.4)


def add_pitched_gable_roof(
    b: ArchitecturalBuilder,
    roof_mat: str,
    gable_mat: str,
    fascia_mat: str,
    cx: float,
    y_eave: float,
    cz: float,
    len_x: float,
    span_z: float,
    rise_y: float,
    overhang_x: float = 0.65,
    overhang_z: float = 0.70,
    ridge_along_x: bool = True,
    add_ribs: bool = True,
    rib_spacing: float = 0.85,
):
    if ridge_along_x:
        x0 = cx - len_x * 0.5 - overhang_x
        x1 = cx + len_x * 0.5 + overhang_x
        gx0 = cx - len_x * 0.5
        gx1 = cx + len_x * 0.5
        z_half = span_z * 0.5 + overhang_z
        gz_half = span_z * 0.5
        y_ridge = y_eave + rise_y
        th = 0.12

        add_quad_out(b, roof_mat, (x0, y_eave + th, cz + z_half), (x1, y_eave + th, cz + z_half),
                     (x1, y_ridge + th, cz), (x0, y_ridge + th, cz), (0.0, z_half, rise_y), 0.30)
        add_quad_out(b, fascia_mat, (x0, y_ridge, cz), (x1, y_ridge, cz),
                     (x1, y_eave, cz + z_half), (x0, y_eave, cz + z_half), (0.0, -z_half, -rise_y), 0.30)
        add_quad_out(b, roof_mat, (x0, y_ridge + th, cz), (x1, y_ridge + th, cz),
                     (x1, y_eave + th, cz - z_half), (x0, y_eave + th, cz - z_half), (0.0, z_half, -rise_y), 0.30)
        add_quad_out(b, fascia_mat, (x0, y_eave, cz - z_half), (x1, y_eave, cz - z_half),
                     (x1, y_ridge, cz), (x0, y_ridge, cz), (0.0, -z_half, rise_y), 0.30)

        b.add_box(fascia_mat, cx, y_eave + 0.04, cz + z_half, x1 - x0, 0.22, 0.09, 0.4)
        b.add_box(fascia_mat, cx, y_eave + 0.04, cz - z_half, x1 - x0, 0.22, 0.09, 0.4)
        b.add_box(fascia_mat, cx, y_ridge + th + 0.07, cz, x1 - x0 + 0.06, 0.15, 0.32, 0.4)

        for gx in (x0, x1):
            add_beam(b, fascia_mat, (gx, y_eave + 0.04, cz + z_half), (gx, y_ridge + th, cz), 0.10, 0.20)
            add_beam(b, fascia_mat, (gx, y_eave + 0.04, cz - z_half), (gx, y_ridge + th, cz), 0.10, 0.20)

        if gable_mat:
            # Double-sided gable walls with outward + inward thickness via two offset tris
            add_tri_out(b, gable_mat, (gx1, y_eave, cz + gz_half), (gx1, y_eave, cz - gz_half), (gx1, y_ridge, cz), (1.0, 0.0, 0.0), 0.25)
            add_tri_out(b, gable_mat, (gx1 - 0.18, y_eave, cz - gz_half), (gx1 - 0.18, y_eave, cz + gz_half), (gx1 - 0.18, y_ridge, cz), (-1.0, 0.0, 0.0), 0.25)
            add_tri_out(b, gable_mat, (gx0, y_eave, cz - gz_half), (gx0, y_eave, cz + gz_half), (gx0, y_ridge, cz), (-1.0, 0.0, 0.0), 0.25)
            add_tri_out(b, gable_mat, (gx0 + 0.18, y_eave, cz + gz_half), (gx0 + 0.18, y_eave, cz - gz_half), (gx0 + 0.18, y_ridge, cz), (1.0, 0.0, 0.0), 0.25)

        if add_ribs:
            n_ribs = max(4, int((x1 - x0) / rib_spacing))
            for i in range(n_ribs + 1):
                rx = x0 + 0.15 + (x1 - x0 - 0.30) * (i / n_ribs)
                add_beam(b, roof_mat, (rx, y_eave + th + 0.03, cz + z_half - 0.04), (rx, y_ridge + th + 0.03, cz), 0.055, 0.055, 0.4)
                add_beam(b, roof_mat, (rx, y_eave + th + 0.03, cz - z_half + 0.04), (rx, y_ridge + th + 0.03, cz), 0.055, 0.055, 0.4)
    else:
        z0 = cz - span_z * 0.5 - overhang_z
        z1 = cz + span_z * 0.5 + overhang_z
        gz0 = cz - span_z * 0.5
        gz1 = cz + span_z * 0.5
        x_half = len_x * 0.5 + overhang_x
        gx_half = len_x * 0.5
        y_ridge = y_eave + rise_y
        th = 0.11

        add_quad_out(b, roof_mat, (cx + x_half, y_eave + th, z1), (cx + x_half, y_eave + th, z0),
                     (cx, y_ridge + th, z0), (cx, y_ridge + th, z1), (rise_y, x_half, 0.0), 0.30)
        add_quad_out(b, fascia_mat, (cx, y_ridge, z0), (cx + x_half, y_eave, z0),
                     (cx + x_half, y_eave, z1), (cx, y_ridge, z1), (-rise_y, -x_half, 0.0), 0.30)
        add_quad_out(b, roof_mat, (cx - x_half, y_eave + th, z0), (cx - x_half, y_eave + th, z1),
                     (cx, y_ridge + th, z1), (cx, y_ridge + th, z0), (-rise_y, x_half, 0.0), 0.30)
        add_quad_out(b, fascia_mat, (cx, y_ridge, z1), (cx - x_half, y_eave, z1),
                     (cx - x_half, y_eave, z0), (cx, y_ridge, z0), (rise_y, -x_half, 0.0), 0.30)

        b.add_box(fascia_mat, cx + x_half, y_eave + 0.04, cz, 0.09, 0.22, z1 - z0, 0.4)
        b.add_box(fascia_mat, cx - x_half, y_eave + 0.04, cz, 0.09, 0.22, z1 - z0, 0.4)
        b.add_box(fascia_mat, cx, y_ridge + th + 0.07, cz, 0.28, 0.14, z1 - z0 + 0.06, 0.4)

        for gz in (z0, z1):
            add_beam(b, fascia_mat, (cx + x_half, y_eave + 0.04, gz), (cx, y_ridge + th, gz), 0.10, 0.20)
            add_beam(b, fascia_mat, (cx - x_half, y_eave + 0.04, gz), (cx, y_ridge + th, gz), 0.10, 0.20)

        if gable_mat:
            add_tri_out(b, gable_mat, (cx - gx_half, y_eave, gz1), (cx + gx_half, y_eave, gz1), (cx, y_ridge, gz1), (0.0, 0.0, 1.0), 0.25)
            add_tri_out(b, gable_mat, (cx + gx_half, y_eave, gz0), (cx - gx_half, y_eave, gz0), (cx, y_ridge, gz0), (0.0, 0.0, -1.0), 0.25)

        if add_ribs:
            n_ribs = max(4, int((z1 - z0) / rib_spacing))
            for i in range(n_ribs + 1):
                rz = z0 + 0.12 + (z1 - z0 - 0.24) * (i / n_ribs)
                add_beam(b, roof_mat, (cx + x_half - 0.04, y_eave + th + 0.03, rz), (cx, y_ridge + th + 0.03, rz), 0.05, 0.05, 0.4)
                add_beam(b, roof_mat, (cx - x_half + 0.04, y_eave + th + 0.03, rz), (cx, y_ridge + th + 0.03, rz), 0.05, 0.05, 0.4)


def add_sign_board(b: ArchitecturalBuilder, sign_mat: str, frame_mat: str, cx: float, cy: float, cz: float, w: float, h: float, facing: str = "+z"):
    thick = 0.14
    if facing == "+z":
        b.add_box(frame_mat, cx, cy, cz, w + 0.16, h + 0.16, thick, 0.5)
        zf = cz + thick * 0.5 + 0.015
        add_quad_out(b, sign_mat, (cx - w * 0.5, cy - h * 0.5, zf), (cx + w * 0.5, cy - h * 0.5, zf),
                     (cx + w * 0.5, cy + h * 0.5, zf), (cx - w * 0.5, cy + h * 0.5, zf), (0.0, 0.0, 1.0), stretch_uv=True)
    elif facing == "-z":
        b.add_box(frame_mat, cx, cy, cz, w + 0.16, h + 0.16, thick, 0.5)
        zf = cz - thick * 0.5 - 0.015
        add_quad_out(b, sign_mat, (cx + w * 0.5, cy - h * 0.5, zf), (cx - w * 0.5, cy - h * 0.5, zf),
                     (cx - w * 0.5, cy + h * 0.5, zf), (cx + w * 0.5, cy + h * 0.5, zf), (0.0, 0.0, -1.0), stretch_uv=True)
    elif facing == "+x":
        b.add_box(frame_mat, cx, cy, cz, thick, h + 0.16, w + 0.16, 0.5)
        xf = cx + thick * 0.5 + 0.015
        add_quad_out(b, sign_mat, (xf, cy - h * 0.5, cz + w * 0.5), (xf, cy - h * 0.5, cz - w * 0.5),
                     (xf, cy + h * 0.5, cz - w * 0.5), (xf, cy + h * 0.5, cz + w * 0.5), (1.0, 0.0, 0.0), stretch_uv=True)
    elif facing == "-x":
        b.add_box(frame_mat, cx, cy, cz, thick, h + 0.16, w + 0.16, 0.5)
        xf = cx - thick * 0.5 - 0.015
        add_quad_out(b, sign_mat, (xf, cy - h * 0.5, cz - w * 0.5), (xf, cy - h * 0.5, cz + w * 0.5),
                     (xf, cy + h * 0.5, cz + w * 0.5), (xf, cy + h * 0.5, cz - w * 0.5), (-1.0, 0.0, 0.0), stretch_uv=True)


def add_steel_truss(b: ArchitecturalBuilder, mat: str, x: float, y_bot: float, z0: float, z1: float, rise_y: float, panels: int = 8, chord_sz: float = 0.14):
    z_mid = (z0 + z1) * 0.5
    y_top = y_bot + rise_y
    add_beam(b, mat, (x, y_bot, z0), (x, y_bot, z1), chord_sz, chord_sz)
    add_beam(b, mat, (x, y_bot, z0), (x, y_top, z_mid), chord_sz, chord_sz)
    add_beam(b, mat, (x, y_bot, z1), (x, y_top, z_mid), chord_sz, chord_sz)
    half = panels // 2
    for side in (-1, 1):
        z_end = z0 if side == -1 else z1
        for i in range(1, half):
            t = i / half
            zb = z_end + (z_mid - z_end) * t
            yt = y_bot + rise_y * t
            add_beam(b, mat, (x, y_bot, zb), (x, yt, zb), chord_sz * 0.65, chord_sz * 0.65)
            t_prev = (i - 1) / half
            zb_prev = z_end + (z_mid - z_end) * t_prev
            add_beam(b, mat, (x, y_bot, zb_prev), (x, yt, zb), chord_sz * 0.6, chord_sz * 0.6)
    add_beam(b, mat, (x, y_bot, z_mid), (x, y_top, z_mid), chord_sz * 0.75, chord_sz * 0.75)


def add_office_desk(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, rot_90: bool = False):
    """Interior timber desk + office chair."""
    sx, sz = (0.85, 1.65) if rot_90 else (1.65, 0.85)
    b.add_box("warm_wood", cx, y0 + 0.74, cz, sx, 0.07, sz, 0.5)
    for dx in (-sx * 0.44, sx * 0.44):
        for dz in (-sz * 0.42, sz * 0.42):
            b.add_box("dark_bronze_metal", cx + dx, y0 + 0.37, cz + dz, 0.06, 0.74, 0.06, 0.5)
    # Drawer pedestal
    b.add_box("warm_wood", cx + (0.0 if rot_90 else 0.50), y0 + 0.36, cz + (0.50 if rot_90 else 0.0), 0.48, 0.66, 0.54, 0.5)
    # Chair beside desk
    ch_x, ch_z = (cx - 0.75, cz) if rot_90 else (cx, cz - 0.75)
    b.add_box("dark_bronze_metal", ch_x, y0 + 0.46, ch_z, 0.48, 0.07, 0.48, 0.5)
    b.add_box("dark_bronze_metal", ch_x, y0 + 0.76, ch_z + (0.0 if rot_90 else -0.22), 0.46, 0.48, 0.06, 0.5)
    add_cylinder_out(b, "brushed_steel", ch_x, y0, ch_z, 0.04, 0.04, 0.46, 8)


def add_shelving_rack(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, length: float = 2.2, depth: float = 0.48, height: float = 1.95, along_z: bool = False):
    sx, sz = (depth, length) if along_z else (length, depth)
    for hy in (0.35, 0.90, 1.45, 1.92):
        b.add_box("warm_wood", cx, y0 + hy, cz, sx, 0.05, sz, 0.5)
    for dx in (-sx * 0.46, sx * 0.46):
        for dz in (-sz * 0.46, sz * 0.46):
            b.add_box("dark_bronze_metal", cx + dx, y0 + height * 0.5, cz + dz, 0.05, height, 0.05, 0.5)



def add_shelf_goods(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, length: float = 2.4, along_z: bool = True, mats=("tarp_blue", "tarp_ochre", "tarp_emerald", "tarp_terracotta")):
    """Populate shelving rack tiers with colorful retail/pharmacy boxes & crates."""
    n = max(3, int(length / 0.52))
    for tier_y in (0.48, 1.03, 1.58):
        for i in range(n):
            off = -length * 0.40 + (length * 0.80) * (i / max(1, n - 1))
            m = mats[(i + int(tier_y * 3)) % len(mats)]
            if along_z:
                b.add_box(m, cx, y0 + tier_y, cz + off, 0.28, 0.22, 0.34, 0.5)
            else:
                b.add_box(m, cx + off, y0 + tier_y, cz, 0.34, 0.22, 0.28, 0.5)


def add_cafe_table_set(b: ArchitecturalBuilder, cx: float, y0: float, cz: float):
    """Small interior cafe/showroom round-feel table with 2 timber chairs."""
    b.add_box("warm_wood", cx, y0 + 0.74, cz, 0.90, 0.06, 0.90, 0.5)
    add_cylinder_out(b, "dark_bronze_metal", cx, y0, cz, 0.05, 0.05, 0.72, 8)
    b.add_box("dark_bronze_metal", cx, y0 + 0.04, cz, 0.45, 0.06, 0.45, 0.5)
    for dz in (-0.68, 0.68):
        b.add_box("warm_wood", cx, y0 + 0.45, cz + dz, 0.42, 0.06, 0.42, 0.5)
        b.add_box("warm_wood", cx, y0 + 0.72, cz + dz + (0.18 if dz > 0 else -0.18), 0.42, 0.46, 0.05, 0.5)
        for ox in (-0.17, 0.17):
            b.add_box("dark_bronze_metal", cx + ox, y0 + 0.22, cz + dz, 0.04, 0.44, 0.04, 0.5)


def add_planter(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, sx: float = 2.2, sz: float = 1.15, h: float = 0.58):
    b.add_box("terracotta_brick", cx, y0 + h * 0.5, cz, sx, h, sz, 0.35)
    b.add_box("board_concrete", cx, y0 + h + 0.05, cz, sx + 0.14, 0.10, sz + 0.14, 0.4)
    for ox in np.linspace(-sx * 0.30, sx * 0.30, 3):
        add_cylinder_out(b, "jacaranda_canopy", cx + float(ox), y0 + h + 0.06, cz, 0.34, 0.22, 0.46, 8, 0.5)


# ---------------------------------------------------------------------------
# 1. BUDIRIRO COMMUNITY & CIVIC HALL (WALKABLE INTERIOR: FOYER + HALL + STAGE + 2 OFFICES)
# ---------------------------------------------------------------------------

def build_budiriro_civic_hall(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material(
        "sign_budiriro",
        make_hd_sign_material(
            "BUDIRIRO CIVIC HALL",
            bg_rgb=(20, 58, 42),
            fg_rgb=(252, 224, 128),
            border_rgb=(224, 190, 92),
            font_size=58,
        ),
    )

    # 1. Sunlit Sandstone Forecourt & Accessible Raised Plinth (y0 = 0.75m)
    b.add_box("sandstone_paving", 0.0, 0.08, 2.0, 38.0, 0.16, 28.0, 0.22)
    b.add_box("granite_cladding", 0.0, 0.14, 16.0, 38.4, 0.28, 0.34, 0.3)
    b.add_box("granite_cladding", 0.0, 0.14, -12.0, 38.4, 0.28, 0.34, 0.3)

    y0 = 0.75
    # Main building & wing foundation slab (floor surface at y0 = 0.75m)
    b.add_box("granite_cladding", 0.0, y0 * 0.5, -1.6, 33.6, y0, 15.2, 0.25)
    b.add_box("interior_terrazzo", 0.0, y0 + 0.01, -1.6, 32.8, 0.02, 14.4, 0.35)
    # Front portico terrace
    b.add_box("granite_cladding", 0.0, y0 * 0.5, 8.2, 14.4, y0, 4.4, 0.25)
    b.add_box("sandstone_paving", 0.0, y0 + 0.01, 8.2, 14.0, 0.02, 4.0, 0.30)

    # 5-step ceremonial front staircase (walkable 0.15m rise per step)
    for i in range(5):
        sh = y0 * ((5 - i) / 5.0)
        sz = 10.55 + i * 0.38
        b.add_box("granite_cladding", 0.0, sh * 0.5, sz, 10.8, sh, 0.40, 0.35)
    for sx in (-5.7, 5.7):
        b.add_box("terracotta_brick", sx, 0.52, 11.3, 0.58, 1.04, 2.1, 0.35)
        b.add_box("board_concrete", sx, 1.08, 11.3, 0.68, 0.10, 2.2, 0.4)
        add_cylinder_out(b, "curtain_glass_gold", sx, 1.13, 12.15, 0.16, 0.20, 0.30, 10)
        add_cylinder_out(b, "dark_bronze_metal", sx, 1.43, 12.15, 0.22, 0.04, 0.14, 10)
    # Accessible east ramp up to portico terrace
    add_quad_out(b, "board_concrete", (7.2, y0, 7.2), (12.8, 0.16, 7.2), (12.8, 0.16, 9.0), (7.2, y0, 9.0), (0.0, 1.0, 0.0), 0.3)
    b.add_box("granite_cladding", 10.0, 0.38, 8.1, 5.6, 0.48, 1.76, 0.3)

    # 2. HOLLOW Main Civic Auditorium & Foyer Shell (x: -10.2..+10.2, z: -8.8..+5.6, h = 7.2m)
    wt = 0.36
    hall_h = 7.2
    xL, xR = -10.2, 10.2
    zB, zF = -8.8, 5.6

    # Front wall (+Z = 5.6): wide 2.8m x 2.6m OPEN portico doorway + flanking multipane windows
    front_ops = [
        (-6.8, 2.2, 1.0, 3.8),
        (0.0, 2.8, 0.0, 2.65),  # Walkable main entrance portal
        (6.8, 2.2, 1.0, 3.8),
    ]
    add_wall_x(b, "terracotta_brick", xL, xR, y0, 5.2, zF, wt, front_ops)
    add_wall_x(b, "municipal_plaster", xL, xR, y0 + 5.2, 2.0, zF, wt, [(-6.8, 2.2, 0.4, 1.4), (0.0, 3.2, 0.4, 1.4), (6.8, 2.2, 0.4, 1.4)])
    add_door_frame(b, 0.0, y0, zF, 2.8, 2.65, axis="x", thick=wt, open_doors=True)
    for wx in (-6.8, 6.8):
        add_window_frame_in_opening(b, wx, y0 + 2.4, zF, 2.2, 2.8, axis="x", panes_x=3, panes_y=4)
        add_window_frame_in_opening(b, wx, y0 + 6.1, zF, 2.2, 1.0, axis="x", panes_x=3, panes_y=2)
    add_window_frame_in_opening(b, 0.0, y0 + 6.1, zF, 3.2, 1.0, axis="x", panes_x=4, panes_y=2, glass_mat="curtain_glass_gold")

    # Rear wall (-Z = -8.8): sunlit high stage clerestory windows + rear fire-exit 2.4m doorway
    rear_ops = [(-7.2, 2.2, 1.2, 3.8), (7.2, 2.2, 1.2, 3.8), (0.0, 2.4, 3.2, 4.8)]
    add_wall_x(b, "terracotta_brick", xL, xR, y0, 5.2, zB, wt, rear_ops)
    add_wall_x(b, "municipal_plaster", xL, xR, y0 + 5.2, 2.0, zB, wt, [(-7.2, 2.2, 0.4, 1.4), (0.0, 3.2, 0.4, 1.4), (7.2, 2.2, 0.4, 1.4)])
    for wx in (-7.2, 7.2):
        add_window_frame_in_opening(b, wx, y0 + 2.5, zB, 2.2, 2.6, axis="x", panes_x=3, panes_y=3)
        add_window_frame_in_opening(b, wx, y0 + 6.1, zB, 2.2, 1.0, axis="x", panes_x=3, panes_y=2)

    # Left & Right Main Hall Walls (x = -10.2, +10.2): 2.4m OPEN interior doorways into East & West Administrative Offices!
    side_lower_ops = [
        (3.2, 1.8, 0.0, 2.45),   # Walkable 2.45m open doorway from foyer into Admin Office!
        (-2.2, 1.8, 0.0, 2.45),  # Second 2.45m open doorway from assembly hall into Admin Office!
    ]
    side_upper_ops = [(-5.6, 2.2, 0.4, 1.4), (-1.8, 2.2, 0.4, 1.4), (2.0, 2.2, 0.4, 1.4)]
    for sx in (xL, xR):
        add_wall_z(b, "terracotta_brick", zB, zF, y0, 5.2, sx, wt, side_lower_ops)
        add_wall_z(b, "municipal_plaster", zB, zF, y0 + 5.2, 2.0, sx, wt, side_upper_ops)
        add_door_frame(b, sx, y0, 3.2, 1.8, 2.45, axis="z", thick=wt)
        add_door_frame(b, sx, y0, -2.2, 1.8, 2.45, axis="z", thick=wt)
        for wz in (-5.6, -1.8, 2.0):
            add_window_frame_in_opening(b, sx, y0 + 6.1, wz, 2.2, 1.0, axis="z", panes_x=3, panes_y=2)

    # Interior Foyer Partition Wall (at z = +1.4) separating Foyer (z: +1.4..+5.6) from Assembly Hall (z: -8.8..+1.4)
    # Features a grand 3.4m wide x 2.8m tall OPEN central archway!
    add_wall_x(b, "municipal_plaster", xL + wt, xR - wt, y0, 4.4, 1.4, 0.28, [(0.0, 3.4, 0.0, 2.8)])
    add_door_frame(b, 0.0, y0, 1.4, 3.4, 2.8, axis="x", thick=0.28)

    # Foyer interior reception counter (west side, leaving center wide open)
    b.add_box("warm_wood", -5.2, y0 + 0.52, 3.6, 2.8, 1.04, 0.72, 0.5)
    b.add_box("board_concrete", -5.2, y0 + 1.06, 3.6, 2.9, 0.08, 0.84, 0.4)
    b.add_bench(5.4, y0, 4.5, rot_90=False)

    # Assembly Hall Raised Community Stage (z: -8.5..-5.2, x: -6.8..+6.8, height = 0.65m)
    stg_h = 0.65
    b.add_box("warm_wood", 0.0, y0 + stg_h * 0.5, -6.85, 13.6, stg_h, 3.3, 0.35)
    b.add_box("board_concrete", 0.0, y0 + stg_h - 0.04, -5.20, 13.8, 0.10, 0.14, 0.4)
    # Stage access steps on left & right ends
    for sx in (-5.6, 5.6):
        for si in range(3):
            sh = stg_h * ((3 - si) / 3.0)
            b.add_box("warm_wood", sx, y0 + sh * 0.5, -5.0 + si * 0.30, 1.6, sh, 0.32, 0.45)
    # Speaker's podium at stage center
    b.add_box("warm_wood", 0.0, y0 + stg_h + 0.58, -5.85, 0.78, 1.16, 0.56, 0.5)
    b.add_box("dark_bronze_metal", 0.0, y0 + stg_h + 1.18, -5.85, 0.86, 0.06, 0.62, 0.5)

    # Assembly Hall Seating Rows (5 rows on left & right, leaving 3.2m clear walkable center aisle!)
    for rz in (-3.6, -2.5, -1.4, -0.3, 0.5):
        for sx in (-6.2, -3.4, 3.4, 6.2):
            b.add_bench(sx, y0, rz, rot_90=False)

    # 3. TWO HOLLOW WALKABLE SIDE ADMINISTRATIVE OFFICE ROOMS (East & West Wings)
    wing_w, wing_h = 6.2, 4.4
    wz0, wz1 = -5.6, 4.4
    for side in (-1, 1):
        wx_inner = side * 10.2
        wx_outer = side * (10.2 + wing_w)
        x_lo, x_hi = min(wx_inner, wx_outer), max(wx_inner, wx_outer)
        wcx = (x_lo + x_hi) * 0.5
        # Front wall (+Z = 4.4): 2.4m exterior doorway + multipane window
        w_front_ops = [
            (wcx - side * 1.4, 1.6, 0.0, 2.42),   # Exterior walkable 2.4m office doorway
            (wcx + side * 1.4, 1.9, 1.0, 2.8),    # Office window
        ]
        add_wall_x(b, "terracotta_brick", x_lo, x_hi, y0, 3.4, wz1, wt, w_front_ops)
        add_wall_x(b, "municipal_plaster", x_lo, x_hi, y0 + 3.4, 1.0, wz1, wt)
        add_door_frame(b, wcx - side * 1.4, y0, wz1, 1.6, 2.42, axis="x", thick=wt)
        add_window_frame_in_opening(b, wcx + side * 1.4, y0 + 1.9, wz1, 1.9, 1.8, axis="x", panes_x=3, panes_y=3)
        # Wing exterior entry steps down to forecourt
        for si in range(5):
            sh = y0 * ((5 - si) / 5.0)
            b.add_box("granite_cladding", wcx - side * 1.4, sh * 0.5, wz1 + 0.35 + si * 0.34, 2.0, sh, 0.36, 0.35)

        # Rear wall (-Z = -5.6) with 2 windows
        add_wall_x(b, "terracotta_brick", x_lo, x_hi, y0, 3.4, wz0, wt, [(wcx - 1.4, 1.8, 1.0, 2.8), (wcx + 1.4, 1.8, 1.0, 2.8)])
        add_wall_x(b, "municipal_plaster", x_lo, x_hi, y0 + 3.4, 1.0, wz0, wt)
        add_window_frame_in_opening(b, wcx - 1.4, y0 + 1.9, wz0, 1.8, 1.8, axis="x", panes_x=3, panes_y=3)
        add_window_frame_in_opening(b, wcx + 1.4, y0 + 1.9, wz0, 1.8, 1.8, axis="x", panes_x=3, panes_y=3)

        # Outer end wall with 2 windows
        add_wall_z(b, "terracotta_brick", wz0, wz1, y0, 3.4, wx_outer, wt, [(-2.6, 2.0, 1.0, 2.8), (1.4, 2.0, 1.0, 2.8)])
        add_wall_z(b, "municipal_plaster", wz0, wz1, y0 + 3.4, 1.0, wx_outer, wt)
        add_window_frame_in_opening(b, wx_outer, y0 + 1.9, -2.6, 2.0, 1.8, axis="z", panes_x=3, panes_y=3)
        add_window_frame_in_opening(b, wx_outer, y0 + 1.9, 1.4, 2.0, 1.8, axis="z", panes_x=3, panes_y=3)

        # Interior Office Furniture (desk + chair + filing shelves, clear walkable space)
        add_office_desk(b, wcx + side * 0.8, y0, -2.5, rot_90=False)
        add_office_desk(b, wcx + side * 0.8, y0, 1.2, rot_90=False)
        add_shelving_rack(b, wx_outer - side * 0.55, y0, -0.6, length=2.4, along_z=True)

        # Pitched corrugated roof over wing
        add_pitched_gable_roof(
            b, "corrugated_red_roof", "municipal_plaster", "board_concrete",
            cx=wcx, y_eave=y0 + wing_h, cz=(wz0 + wz1) * 0.5,
            len_x=wing_w, span_z=(wz1 - wz0), rise_y=1.65, overhang_x=0.55, overhang_z=0.55,
            ridge_along_x=True, add_ribs=True, rib_spacing=0.80,
        )

    # 4. Main Hall Pitched Corrugated Roof + Ridge Ventilator Monitor
    b.add_box("board_concrete", 0.0, y0 + hall_h + 0.10, (zB + zF) * 0.5, (xR - xL) + 0.5, 0.22, (zF - zB) + 0.5, 0.3)
    add_pitched_gable_roof(
        b, "corrugated_red_roof", "municipal_plaster", "board_concrete",
        cx=0.0, y_eave=y0 + hall_h + 0.18, cz=(zB + zF) * 0.5,
        len_x=(xR - xL), span_z=(zF - zB), rise_y=3.45, overhang_x=0.80, overhang_z=0.85,
        ridge_along_x=True, add_ribs=True, rib_spacing=0.70,
    )
    # Ridge clerestory vent monitor
    y_mon = y0 + hall_h + 3.45
    b.add_box("board_concrete", 0.0, y_mon + 0.42, (zB + zF) * 0.5, 13.4, 0.84, 2.0, 0.35)
    add_pitched_gable_roof(
        b, "corrugated_roof", "dark_bronze_metal", "dark_bronze_metal",
        cx=0.0, y_eave=y_mon + 0.84, cz=(zB + zF) * 0.5,
        len_x=13.6, span_z=2.2, rise_y=0.60, overhang_x=0.32, overhang_z=0.32,
        ridge_along_x=True, add_ribs=True, rib_spacing=1.0,
    )

    # 5. Columned Entrance Portico + BUDIRIRO CIVIC HALL Sign
    pz_front = 10.0
    col_h = 5.1
    for cx in (-6.0, -3.6, -1.2, 1.2, 3.6, 6.0):
        b.add_box("terracotta_brick", cx, y0 + 0.50, pz_front, 0.72, 1.00, 0.72, 0.35)
        b.add_box("board_concrete", cx, y0 + 1.06, pz_front, 0.82, 0.12, 0.82, 0.4)
        add_cylinder_out(b, "municipal_plaster", cx, y0 + 1.12, pz_front, 0.28, 0.25, col_h - 1.35, 16)
        b.add_box("board_concrete", cx, y0 + col_h - 0.10, pz_front, 0.82, 0.18, 0.82, 0.4)
    port_cz = (pz_front + zF) * 0.5
    port_d = pz_front - zF
    b.add_box("board_concrete", 0.0, y0 + col_h + 0.54, port_cz, 13.4, 1.08, port_d + 0.7, 0.3)
    add_pitched_gable_roof(
        b, "corrugated_red_roof", "municipal_plaster", "board_concrete",
        cx=0.0, y_eave=y0 + col_h + 1.10, cz=port_cz,
        len_x=13.2, span_z=port_d + 0.4, rise_y=2.20, overhang_x=0.50, overhang_z=0.50,
        ridge_along_x=False, add_ribs=True, rib_spacing=0.72,
    )
    add_sign_board(b, "sign_budiriro", "dark_bronze_metal", 0.0, y0 + col_h + 0.54, pz_front + 0.42, 8.4, 1.00, "+z")

    # 6. Forecourt Benches, Streetlamps, Planters, Flagpole
    for bx in (-11.2, -8.2, 8.2, 11.2):
        b.add_bench(bx, 0.16, 13.4, rot_90=False)
    for lx, lz in [(-16.2, 14.8), (-7.4, 14.8), (7.4, 14.8), (16.2, 14.8), (-17.2, 5.5), (17.2, 5.5)]:
        add_streetlamp_out(b, lx, 0.16, lz, height=5.2)
    for px, pz in [(-9.4, 10.4), (9.4, 10.4), (-14.0, 14.2), (14.0, 14.2)]:
        add_planter(b, px, 0.16, pz, 2.4, 1.15, 0.58)
    b.add_octagonal_prism("granite_cladding", -12.8, 0.16, 10.2, 0.80, 0.80, 0.65)
    add_cylinder_out(b, "brushed_steel", -12.8, 0.81, 10.2, 0.08, 0.04, 9.2, 12)

    # Exterior door sun-hoods on both wing offices + interior stage backdrop & ceiling tie-beams
    for side in (-1, 1):
        wcx = side * 13.3
        b.add_box("board_concrete", wcx - side * 1.4, y0 + 2.62, 4.78, 2.2, 0.14, 0.85, 0.4)
        add_shelf_goods(b, side * 15.85, y0, -0.6, length=2.2, along_z=True, mats=("board_concrete", "warm_wood", "tarp_blue"))
    for bx in (-6.0, -2.0, 2.0, 6.0):
        b.add_box("board_concrete", bx, y0 + stg_h + 2.2, -8.52, 0.45, 4.4, 0.24, 0.35)
    for tz in (-7.2, -4.2, -1.2, 1.8, 4.4):
        add_beam(b, "warm_wood", (-10.0, y0 + 6.8, tz), (10.0, y0 + 6.8, tz), 0.18, 0.28)
    for rx in np.linspace(-10.8, 10.8, 18):
        add_beam(b, "board_concrete", (float(rx), y0 + hall_h + 0.10, zF + 0.05), (float(rx), y0 + hall_h + 0.02, zF + 0.82), 0.08, 0.14)
        add_beam(b, "board_concrete", (float(rx), y0 + hall_h + 0.10, zB - 0.05), (float(rx), y0 + hall_h + 0.02, zB - 0.82), 0.08, 0.14)

    return b.export_glb(BUDIRIRO_GLB, "BudiriroCivicHall", mat_lib)


# ---------------------------------------------------------------------------
# 2. GLEN VIEW HOME INDUSTRY & MARKET COMPLEX (OPEN BAYS + HOLLOW WORKSHOP + MANAGER OFFICE)
# ---------------------------------------------------------------------------

def build_glen_view_complex(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material(
        "sign_glen_view",
        make_hd_sign_material(
            "GLEN VIEW COMPLEX",
            bg_rgb=(38, 30, 24),
            fg_rgb=(252, 214, 92),
            border_rgb=(220, 168, 62),
            font_size=58,
        ),
    )
    b.register_custom_material(
        "sign_office",
        make_hd_sign_material(
            "MANAGER OFFICE",
            bg_rgb=(24, 54, 42),
            fg_rgb=(248, 232, 168),
            border_rgb=(210, 180, 88),
            font_size=62,
        ),
    )

    # 1. Bright Sunlit Weathered Grey Asphalt Yard + Crisp Yellow Loading Markings
    b.add_box("weathered_asphalt", 0.0, 0.06, 2.5, 42.0, 0.12, 30.0, 0.18)
    # Crisp yellow loading bay markings on front apron
    for mx in (-14.0, -9.5, -5.0, -0.5):
        b.add_box("yellow_marking", mx, 0.125, 11.8, 0.16, 0.015, 4.6, 0.5)
    b.add_box("yellow_marking", -7.25, 0.125, 14.1, 13.7, 0.015, 0.16, 0.5)

    # Low walkable sunlit concrete showroom/workshop slab (y0 = 0.28m)
    y0 = 0.28
    b.add_box("board_concrete", 0.0, y0 * 0.5 + 0.06, -2.5, 35.4, y0, 18.8, 0.22)
    b.add_box("workshop_floor", 0.0, y0 + 0.07, -2.5, 34.8, 0.02, 18.2, 0.28)
    y_flr = y0 + 0.08

    # Accessible front concrete loading bay apron with yellow-black safety curb & ramp
    b.add_box("board_concrete", -8.5, 0.20, 7.6, 15.0, 0.28, 2.6, 0.25)
    b.add_box("safety_curb_concrete", -8.5, 0.24, 8.95, 15.0, 0.20, 0.16, 0.5)
    # Walkable concrete ramp from asphalt up onto front slab
    add_quad_out(b, "board_concrete", (-1.0, y_flr, 6.9), (4.0, y_flr, 6.9), (4.0, 0.12, 9.2), (-1.0, 0.12, 9.2), (0.0, 1.0, 0.0), 0.3)
    for bx in (-15.0, -11.0, -7.0, -3.0):
        add_cylinder_out(b, "safety_curb_concrete", bx, 0.12, 9.4, 0.10, 0.10, 0.85, 10)

    # 2. HOLLOW Multi-Bay Brick & Steel Workshop / Showroom Shell (x: -15.6..+15.6, z: -10.4..+4.8, h = 6.0m)
    xL, xR = -15.6, 15.6
    zB, zF = -10.4, 4.8
    hall_h = 6.0
    wt = 0.34

    # Front facade (+Z = 4.8): 6 WIDE OPEN ROLL-UP BAYS (each 3.6m wide x 3.4m tall clear walkable opening!)
    bay_centers = [-12.6, -7.6, -2.6, 2.6, 7.6, 12.6]
    front_ops = [(cx, 3.6, 0.0, 3.45) for cx in bay_centers]
    add_wall_x(b, "terracotta_brick", xL, xR, y_flr, 4.4, zF, wt, front_ops)
    add_wall_x(b, "municipal_plaster", xL, xR, y_flr + 4.4, 1.6, zF, wt, [(cx, 3.4, 0.35, 1.35) for cx in bay_centers])
    for cx in bay_centers:
        # Rolled-up corrugated shutter drum cleanly tucked ABOVE the 3.45m open doorway!
        add_cylinder_out(b, "corrugated_roof", cx, y_flr + 3.65, zF - 0.10, 0.18, 0.18, 0.05, 8)
        b.add_box("corrugated_roof", cx, y_flr + 3.62, zF, 3.62, 0.34, 0.38, 0.5)
        b.add_box("dark_bronze_metal", cx - 1.80, y_flr + 1.72, zF, 0.10, 3.45, 0.40, 0.5)
        b.add_box("dark_bronze_metal", cx + 1.80, y_flr + 1.72, zF, 0.10, 3.45, 0.40, 0.5)
        add_window_frame_in_opening(b, cx, y_flr + 5.25, zF, 3.4, 1.0, axis="x", panes_x=4, panes_y=2)

    # Rear wall (-Z = -10.4): brick wall with clerestory windows + wide rear delivery doorway (3.0m x 3.0m)
    rear_ops = [(-10.0, 2.8, 1.4, 3.2), (-2.6, 3.0, 0.0, 3.0), (5.0, 2.8, 1.4, 3.2)]
    add_wall_x(b, "terracotta_brick", xL, xR, y_flr, 4.4, zB, wt, rear_ops)
    add_wall_x(b, "municipal_plaster", xL, xR, y_flr + 4.4, 1.6, zB, wt, [(cx, 3.4, 0.35, 1.35) for cx in bay_centers])
    add_door_frame(b, -2.6, y_flr, zB, 3.0, 3.0, axis="x", thick=wt)
    for wx in (-10.0, 5.0):
        add_window_frame_in_opening(b, wx, y_flr + 2.3, zB, 2.8, 1.8, axis="x", panes_x=4, panes_y=2)
    for cx in bay_centers:
        add_window_frame_in_opening(b, cx, y_flr + 5.25, zB, 3.4, 1.0, axis="x", panes_x=4, panes_y=2)

    # West & East gable end walls: West has open 3.2m delivery portal, East has windows for Manager Office
    add_wall_z(b, "terracotta_brick", zB, zF, y_flr, 4.4, xL, wt, [(-2.8, 3.2, 0.0, 3.2), (1.8, 2.4, 1.2, 3.0)])
    add_wall_z(b, "municipal_plaster", zB, zF, y_flr + 4.4, 1.6, xL, wt)
    add_door_frame(b, xL, y_flr, -2.8, 3.2, 3.2, axis="z", thick=wt)
    add_window_frame_in_opening(b, xL, y_flr + 2.1, 1.8, 2.4, 1.8, axis="z", panes_x=3, panes_y=2)

    add_wall_z(b, "terracotta_brick", zB, zF, y_flr, 4.4, xR, wt, [(-6.8, 2.4, 1.1, 2.8), (-1.2, 2.4, 1.1, 2.8), (2.2, 1.8, 0.0, 2.45)])
    add_wall_z(b, "municipal_plaster", zB, zF, y_flr + 4.4, 1.6, xR, wt)
    add_door_frame(b, xR, y_flr, 2.2, 1.8, 2.45, axis="z", thick=wt)
    add_window_frame_in_opening(b, xR, y_flr + 1.95, -6.8, 2.4, 1.7, axis="z", panes_x=3, panes_y=2)
    add_window_frame_in_opening(b, xR, y_flr + 1.95, -1.2, 2.4, 1.7, axis="z", panes_x=3, panes_y=2)

    # 3. ENTERABLE MANAGER OFFICE ROOM (SE/NE Interior Corner: x: +9.4..+15.4, z: -10.2..-4.2)
    off_x0, off_z1 = 9.4, -4.2
    off_h = 3.2
    # Distinct bright terrazzo tile floor inside manager office
    b.add_box("interior_terrazzo", 12.4, y_flr + 0.015, -7.2, 5.8, 0.03, 5.8, 0.35)
    # West interior office wall (x = 9.4) with 2.45m OPEN doorway + workshop observation window!
    add_wall_z(b, "municipal_plaster", -10.2, off_z1, y_flr, off_h, off_x0, 0.24, [(-5.4, 1.6, 0.0, 2.45), (-8.2, 2.2, 1.0, 2.4)])
    add_door_frame(b, off_x0, y_flr, -5.4, 1.6, 2.45, axis="z", thick=0.24)
    add_window_frame_in_opening(b, off_x0, y_flr + 1.7, -8.2, 2.2, 1.4, axis="z", panes_x=3, panes_y=2, glass_mat="curtain_glass_gold")
    # Front interior office wall (z = -4.2) with observation window & MANAGER OFFICE sign
    add_wall_x(b, "municipal_plaster", off_x0, xR - 0.2, y_flr, off_h, off_z1, 0.24, [(12.4, 2.6, 1.0, 2.4)])
    add_window_frame_in_opening(b, 12.4, y_flr + 1.7, off_z1, 2.6, 1.4, axis="x", panes_x=3, panes_y=2, glass_mat="curtain_glass_gold")
    add_sign_board(b, "sign_office", "dark_bronze_metal", 12.4, y_flr + 2.82, off_z1 + 0.16, 2.4, 0.44, "+z")
    # Manager Office interior furniture (desk, chair, shelving rack)
    add_office_desk(b, 13.2, y_flr + 0.02, -7.4, rot_90=True)
    add_shelving_rack(b, 12.4, y_flr + 0.02, -9.8, length=3.2, along_z=False)

    # 4. Walkable Hollow Workshop & Furniture Showroom Interior
    # Timber workbenches & handcrafted furniture display tables with wide 2.8m+ clear aisles
    for bx, bz in [(-11.8, -7.2), (-6.8, -7.2), (1.8, -7.2), (-11.8, -0.8), (-6.8, -0.8), (1.8, -0.8), (6.4, -0.8)]:
        # Heavy carpentry workbench
        b.add_box("warm_wood", bx, y_flr + 0.88, bz, 2.6, 0.10, 1.05, 0.5)
        b.add_box("warm_wood", bx, y_flr + 0.34, bz, 2.4, 0.07, 0.90, 0.5)
        for lx in (-1.15, 1.15):
            for lz in (-0.42, 0.42):
                b.add_box("dark_bronze_metal", bx + lx, y_flr + 0.44, bz + lz, 0.08, 0.88, 0.08, 0.5)
        # Handcrafted timber goods / frames on bench
        b.add_box("warm_wood", bx - 0.55, y_flr + 1.12, bz, 0.80, 0.38, 0.55, 0.5)
        b.add_box("brushed_steel", bx + 0.65, y_flr + 1.06, bz, 0.52, 0.26, 0.36, 0.5)
    # Interior lumber/furniture display racks along rear wall
    for rx in (-12.4, -7.4, 2.2, 6.2):
        add_shelving_rack(b, rx, y_flr, -9.6, length=2.8, depth=0.60, height=2.1, along_z=False)

    # 5. Exposed Steel Pratt Roof Trusses & Sunlit Galvanized Pitched Roof
    truss_xs = np.linspace(xL, xR, 7)
    for tx in truss_xs:
        b.add_box("dark_bronze_metal", float(tx), y_flr + hall_h * 0.5, zF, 0.24, hall_h, 0.24, 0.4)
        b.add_box("dark_bronze_metal", float(tx), y_flr + hall_h * 0.5, zB, 0.24, hall_h, 0.24, 0.4)
        add_steel_truss(b, "dark_bronze_metal", float(tx), y_flr + hall_h - 0.08, zB, zF, 2.80, panels=8, chord_sz=0.14)

    add_pitched_gable_roof(
        b, "corrugated_roof", "corrugated_roof", "dark_bronze_metal",
        cx=0.0, y_eave=y_flr + hall_h, cz=(zB + zF) * 0.5,
        len_x=(xR - xL), span_z=(zF - zB), rise_y=2.90, overhang_x=0.80, overhang_z=0.90,
        ridge_along_x=True, add_ribs=True, rib_spacing=0.72,
    )
    # Ridge ventilator monitor
    y_rv = y_flr + hall_h + 2.90
    add_pitched_gable_roof(
        b, "corrugated_roof", "", "dark_bronze_metal",
        cx=0.0, y_eave=y_rv + 0.52, cz=(zB + zF) * 0.5,
        len_x=26.0, span_z=2.0, rise_y=0.50, overhang_x=0.35, overhang_z=0.35,
        ridge_along_x=True, add_ribs=True, rib_spacing=1.2,
    )

    # 6. Front-East Open Timber & Metal Artisan Stalls + GLEN VIEW COMPLEX Gantry Sign
    for idx, tmat in enumerate(["tarp_blue", "tarp_ochre", "tarp_blue"]):
        sx = 6.2 + idx * 3.8
        sz = zF + 4.4
        for ox in (-1.6, 1.6):
            b.add_box("warm_wood", sx + ox, y_flr + 1.45, sz - 1.4, 0.11, 2.9, 0.11, 0.5)
            b.add_box("dark_bronze_metal", sx + ox, y_flr + 1.28, sz + 1.4, 0.10, 2.56, 0.10, 0.5)
        add_quad_out(b, tmat, (sx - 1.75, y_flr + 2.58, sz + 1.65), (sx + 1.75, y_flr + 2.58, sz + 1.65),
                     (sx + 1.75, y_flr + 2.98, sz - 1.50), (sx - 1.75, y_flr + 2.98, sz - 1.50), (0.0, 1.0, 0.2), 0.35)
        b.add_box("warm_wood", sx, y_flr + 0.88, sz + 0.5, 2.8, 0.09, 0.85, 0.5)
        for lx in (-1.2, 1.2):
            b.add_box("dark_bronze_metal", sx + lx, y_flr + 0.44, sz + 0.5, 0.07, 0.88, 0.72, 0.5)

    # GLEN VIEW COMPLEX Sign mounted above front fascia
    sign_y = y_flr + hall_h + 1.15
    sign_z = zF + 0.92
    for sx in (-4.2, -1.4, 1.4, 4.2):
        b.add_box("dark_bronze_metal", sx, y_flr + hall_h + 0.40, sign_z - 0.12, 0.13, 2.1, 0.13, 0.5)
    add_sign_board(b, "sign_glen_view", "dark_bronze_metal", 0.0, sign_y, sign_z, 9.6, 1.32, "+z")

    for lx, lz in [(-18.5, 14.2), (-6.5, 15.0), (5.5, 15.0), (18.5, 14.2), (-18.5, -10.2), (18.5, -10.2)]:
        add_streetlamp_out(b, lx, 0.12, lz, height=5.6)

    # Additional handcrafted showroom furniture sets + shelf stock + longitudinal roof purlins
    for tx, tz in [(-11.8, -4.0), (-6.8, -4.0), (-1.8, -4.0), (3.2, -4.0)]:
        add_cafe_table_set(b, tx, y_flr, tz)
    for rx in (-12.4, -7.4, 2.2, 6.2):
        add_shelf_goods(b, rx, y_flr, -9.6, length=2.6, along_z=False, mats=("warm_wood", "tarp_ochre", "tarp_blue"))
    add_shelf_goods(b, 12.4, y_flr + 0.02, -9.8, length=2.8, along_z=False, mats=("board_concrete", "warm_wood", "tarp_emerald"))
    for t in (-0.85, -0.50, -0.18, 0.18, 0.50, 0.85):
        pz = (zB + zF) * 0.5 + t * ((zF - zB) * 0.5)
        py = y_flr + hall_h + (1.0 - abs(t)) * 2.85 - 0.04
        b.add_box("brushed_steel", 0.0, py, pz, (xR - xL) + 1.2, 0.10, 0.10, 0.4)
    for dx in (-15.4, -5.2, 5.2, 15.4):
        add_cylinder_out(b, "brushed_steel", dx, y_flr, zB - 0.24, 0.06, 0.06, hall_h, 8)
        add_cylinder_out(b, "brushed_steel", dx, y_flr, zF + 0.24, 0.06, 0.06, hall_h, 8)

    return b.export_glb(GLEN_VIEW_GLB, "GlenViewComplexHall", mat_lib)


# ---------------------------------------------------------------------------
# 3. KUWADZANA BUS & KOMBI TERMINUS (LIGHT ASPHALT + YELLOW BAYS + ENTERABLE DISPATCHER & WAITING SHELTER)
# ---------------------------------------------------------------------------

def add_floodlight_mast(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, height: float = 11.8, aim_x: float = 0.0, aim_z: float = 0.0):
    b.add_octagonal_prism("board_concrete", cx, y0, cz, 0.52, 0.52, 1.00)
    b.add_octagonal_prism("safety_curb_concrete", cx, y0 + 1.00, cz, 0.56, 0.56, 0.22)
    add_cylinder_out(b, "brushed_steel", cx, y0 + 1.22, cz, 0.21, 0.11, height - 1.22, 12)
    dx, dz = aim_x - cx, aim_z - cz
    ang = math.atan2(dz, dx)
    tx, tz = -math.sin(ang), math.cos(ang)
    fx, fz = math.cos(ang), math.sin(ang)
    yt = y0 + height
    add_beam(b, "dark_bronze_metal", (cx - tx * 1.10, yt, cz - tz * 1.10), (cx + tx * 1.10, yt, cz + tz * 1.10), 0.12, 0.12)
    for t in (-0.80, -0.26, 0.26, 0.80):
        lx, lz = cx + tx * t + fx * 0.15, cz + tz * t + fz * 0.15
        b.add_box("dark_bronze_metal", lx, yt + 0.18, lz, 0.34, 0.26, 0.34, 0.5)
        b.add_box("curtain_glass_gold", lx + fx * 0.18, yt + 0.14, lz + fz * 0.18, 0.24, 0.18, 0.24, 0.5)


def add_cantilevered_canopy(b: ArchitecturalBuilder, cz: float, y_plat: float, canopy_len: float = 26.0, canopy_span: float = 6.0):
    col_xs = np.linspace(-canopy_len * 0.42, canopy_len * 0.42, 6)
    col_h = 4.4
    y_eave = y_plat + col_h
    for cx in col_xs:
        cx = float(cx)
        b.add_box("board_concrete", cx, y_plat + 0.38, cz, 0.68, 0.76, 0.68, 0.35)
        b.add_box("dark_bronze_metal", cx, y_plat + 2.30, cz, 0.26, 3.05, 0.26, 0.4)
        add_beam(b, "dark_bronze_metal", (cx, y_plat + 3.0, cz), (cx, y_eave + 0.08, cz + canopy_span * 0.32), 0.16, 0.16)
        add_beam(b, "dark_bronze_metal", (cx, y_plat + 3.0, cz), (cx, y_eave + 0.08, cz - canopy_span * 0.32), 0.16, 0.16)
        z0, z1 = cz - canopy_span * 0.5, cz + canopy_span * 0.5
        y_peak = y_eave + 1.00
        add_beam(b, "dark_bronze_metal", (cx, y_eave, z0), (cx, y_eave, z1), 0.12, 0.12)
        add_beam(b, "dark_bronze_metal", (cx, y_eave + 0.22, z0), (cx, y_peak, cz), 0.13, 0.13)
        add_beam(b, "dark_bronze_metal", (cx, y_eave + 0.22, z1), (cx, y_peak, cz), 0.13, 0.13)
        for side in (-1, 1):
            for k in (1, 2):
                t = k / 2.5
                zk = cz + side * (canopy_span * 0.5) * t
                yk = y_peak - (y_peak - (y_eave + 0.22)) * t
                add_beam(b, "brushed_steel", (cx, y_eave, zk), (cx, yk, zk), 0.065, 0.065)

    for t in (-0.88, -0.45, 0.45, 0.88):
        pz = cz + t * (canopy_span * 0.5)
        py = y_eave + 1.00 - abs(t) * 0.78
        b.add_box("brushed_steel", 2.0, py, pz, canopy_len + 0.4, 0.09, 0.09, 0.4)

    add_pitched_gable_roof(
        b, "corrugated_blue_roof", "", "dark_bronze_metal",
        cx=2.0, y_eave=y_eave + 0.20, cz=cz,
        len_x=canopy_len, span_z=canopy_span, rise_y=0.88,
        overhang_x=0.55, overhang_z=0.35, ridge_along_x=True, add_ribs=True, rib_spacing=0.78,
    )


def add_queue_rail(b: ArchitecturalBuilder, x0: float, x1: float, y0: float, z: float, n_posts: int = 5):
    b.add_box("brushed_steel", (x0 + x1) * 0.5, y0 + 0.96, z, abs(x1 - x0), 0.05, 0.05, 0.5)
    b.add_box("brushed_steel", (x0 + x1) * 0.5, y0 + 0.52, z, abs(x1 - x0), 0.04, 0.04, 0.5)
    for px in np.linspace(x0, x1, n_posts):
        add_cylinder_out(b, "dark_bronze_metal", float(px), y0, z, 0.03, 0.03, 1.00, 8)


def build_kuwadzana_terminus(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material(
        "sign_kuwadzana",
        make_hd_sign_material(
            "KUWADZANA TERMINUS",
            bg_rgb=(18, 52, 82),
            fg_rgb=(252, 220, 96),
            border_rgb=(224, 188, 82),
            font_size=52,
        ),
    )
    b.register_custom_material(
        "sign_tickets",
        make_hd_sign_material(
            "DISPATCH & TICKETS",
            bg_rgb=(24, 54, 42),
            fg_rgb=(252, 224, 118),
            border_rgb=(218, 184, 82),
            font_size=54,
        ),
    )
    b.register_custom_material(
        "sign_shelter",
        make_hd_sign_material(
            "WAITING SHELTER",
            bg_rgb=(18, 52, 82),
            fg_rgb=(252, 224, 118),
            border_rgb=(218, 184, 82),
            font_size=56,
        ),
    )

    # 1. Lighter Weathered Grey Asphalt Yard (44m x 28m) + Crisp Yellow Kombi Bay Markings
    b.add_box("weathered_asphalt", 0.0, 0.06, 0.0, 44.0, 0.12, 28.0, 0.18)
    # Crisp yellow center dashed carriageway line + kombi parking bay stalls along both islands
    for lx in np.linspace(-10.0, 16.0, 8):
        b.add_box("yellow_marking", float(lx), 0.126, 0.0, 2.2, 0.015, 0.18, 0.5)
    for bz in (-10.8, 10.8):
        b.add_box("yellow_marking", 2.0, 0.126, bz, 26.0, 0.015, 0.16, 0.5)
        for bx in np.linspace(-10.0, 14.0, 6):
            b.add_box("yellow_marking", float(bx), 0.126, bz + (1.4 if bz < 0 else -1.4), 0.16, 0.015, 2.8, 0.5)
    # Pedestrian zebra crossing between dispatcher/shelter and loading islands (x = -12.8)
    for cz in np.linspace(-7.5, 7.5, 11):
        b.add_box("yellow_marking", -12.8, 0.126, float(cz), 2.2, 0.015, 0.55, 0.5)

    # 2. Dual Sunlit Concrete Loading Islands + Cantilevered Steel Canopies (shifted x=+2.0m to give west buildings space)
    plat_h = 0.24
    y_plat = 0.12 + plat_h
    for iz in (-6.2, 6.2):
        b.add_box("board_concrete", 2.0, 0.12 + plat_h * 0.5, iz, 27.6, plat_h, 4.4, 0.25)
        b.add_box("sandstone_paving", 2.0, y_plat + 0.012, iz, 27.0, 0.024, 3.8, 0.25)
        b.add_box("safety_curb_concrete", 2.0, 0.12 + plat_h * 0.5, iz + 2.22, 27.6, plat_h, 0.16, 0.5)
        b.add_box("safety_curb_concrete", 2.0, 0.12 + plat_h * 0.5, iz - 2.22, 27.6, plat_h, 0.16, 0.5)
        # Accessible end ramps
        for sx, sgn in [(-11.8, -1.0), (15.8, 1.0)]:
            add_quad_out(b, "board_concrete", (sx, y_plat, iz - 1.6), (sx + sgn * 1.2, 0.12, iz - 1.6),
                         (sx + sgn * 1.2, 0.12, iz + 1.6), (sx, y_plat, iz + 1.6), (0.0, 1.0, 0.0), 0.3)

        # Cantilevered canopy (columns centered around x = +2.0m)
        col_xs = np.linspace(-9.0, 13.0, 6)
        col_h = 4.4
        y_eave = y_plat + col_h
        for cx in col_xs:
            cx = float(cx)
            b.add_box("board_concrete", cx, y_plat + 0.38, iz, 0.68, 0.76, 0.68, 0.35)
            b.add_box("dark_bronze_metal", cx, y_plat + 2.30, iz, 0.26, 3.05, 0.26, 0.4)
            add_beam(b, "dark_bronze_metal", (cx, y_plat + 3.0, iz), (cx, y_eave + 0.08, iz + 1.95), 0.16, 0.16)
            add_beam(b, "dark_bronze_metal", (cx, y_plat + 3.0, iz), (cx, y_eave + 0.08, iz - 1.95), 0.16, 0.16)
            add_beam(b, "dark_bronze_metal", (cx, y_eave, iz - 3.0), (cx, y_eave, iz + 3.0), 0.12, 0.12)
            add_beam(b, "dark_bronze_metal", (cx, y_eave + 0.22, iz - 3.0), (cx, y_eave + 1.00, iz), 0.13, 0.13)
            add_beam(b, "dark_bronze_metal", (cx, y_eave + 0.22, iz + 3.0), (cx, y_eave + 1.00, iz), 0.13, 0.13)
        add_pitched_gable_roof(
            b, "corrugated_blue_roof", "", "dark_bronze_metal",
            cx=2.0, y_eave=y_eave + 0.20, cz=iz,
            len_x=26.0, span_z=6.0, rise_y=0.88, overhang_x=0.55, overhang_z=0.35,
            ridge_along_x=True, add_ribs=True, rib_spacing=0.80,
        )

        # Steel queue rails & commuter benches
        for qx0, qx1 in [(-9.5, -5.0), (-2.8, 1.8), (4.0, 8.6), (10.6, 14.4)]:
            add_queue_rail(b, qx0, qx1, y_plat + 0.02, iz + 1.62, n_posts=4)
            add_queue_rail(b, qx0, qx1, y_plat + 0.02, iz - 1.62, n_posts=4)
        for bx in (-6.5, -0.5, 5.5, 11.5):
            b.add_bench(bx, y_plat + 0.02, iz, rot_90=False)

    # 3. ENTERABLE BRICK DISPATCHER / TICKET BOOTH (x: -20.2..-14.8, z: -7.8..-1.2)
    dx0, dx1, dz0, dz1 = -20.2, -14.8, -7.8, -1.2
    dcx, dcz = (dx0 + dx1) * 0.5, (dz0 + dz1) * 0.5
    dk_h = 3.3
    wt = 0.28
    b.add_box("board_concrete", dcx, 0.12 + plat_h * 0.5, dcz, (dx1 - dx0) + 1.2, plat_h, (dz1 - dz0) + 1.2, 0.25)
    b.add_box("interior_terrazzo", dcx, y_plat + 0.015, dcz, (dx1 - dx0) - 0.2, 0.03, (dz1 - dz0) - 0.2, 0.35)
    # East wall (+X = -14.8, facing terminus): 2 ticket windows + counter ledges
    add_wall_z(b, "terracotta_brick", dz0, dz1, y_plat, dk_h, dx1, wt, [(-6.0, 1.6, 1.05, 2.35), (-3.0, 1.6, 1.05, 2.35)])
    for wz in (-6.0, -3.0):
        add_window_frame_in_opening(b, dx1, y_plat + 1.70, wz, 1.6, 1.3, axis="z", panes_x=2, panes_y=2, glass_mat="curtain_glass_gold")
        b.add_box("brushed_steel", dx1 + 0.26, y_plat + 1.02, wz, 0.44, 0.08, 1.75, 0.5)
    # South wall (+Z = -1.2): OPEN 2.4m x 1.6m walkable doorway straight into Dispatcher Booth!
    add_wall_x(b, "terracotta_brick", dx0, dx1, y_plat, dk_h, dz1, wt, [(dcx, 1.6, 0.0, 2.42)])
    add_door_frame(b, dcx, y_plat, dz1, 1.6, 2.42, axis="x", thick=wt)
    # North & West walls with ventilation windows
    add_wall_x(b, "terracotta_brick", dx0, dx1, y_plat, dk_h, dz0, wt, [(dcx, 2.0, 1.1, 2.35)])
    add_window_frame_in_opening(b, dcx, y_plat + 1.72, dz0, 2.0, 1.25, axis="x", panes_x=3, panes_y=2)
    add_wall_z(b, "terracotta_brick", dz0, dz1, y_plat, dk_h, dx0, wt, [(dcz, 2.2, 1.1, 2.35)])
    add_window_frame_in_opening(b, dx0, y_plat + 1.72, dcz, 2.2, 1.25, axis="z", panes_x=3, panes_y=2)
    # Dispatcher interior furniture (ticket desk along east windows + stool + shelving)
    b.add_box("warm_wood", dx1 - 0.58, y_plat + 0.88, dcz, 0.72, 0.08, 4.8, 0.5)
    for bz in (-6.4, -4.5, -2.6):
        b.add_box("dark_bronze_metal", dx1 - 0.58, y_plat + 0.44, bz, 0.62, 0.88, 0.08, 0.5)
    add_shelving_rack(b, dx0 + 0.52, y_plat + 0.02, -5.6, length=2.4, along_z=True)
    # Sun-hood + pitched roof + DISPATCH & TICKETS sign
    b.add_box("board_concrete", dx1 + 0.62, y_plat + 2.65, dcz, 1.30, 0.15, (dz1 - dz0) + 0.5, 0.3)
    add_sign_board(b, "sign_tickets", "dark_bronze_metal", dx1 + 0.24, y_plat + dk_h + 0.05, dcz, 4.8, 0.72, "+x")
    add_pitched_gable_roof(
        b, "corrugated_roof", "terracotta_brick", "dark_bronze_metal",
        cx=dcx, y_eave=y_plat + dk_h + 0.16, cz=dcz,
        len_x=(dx1 - dx0) + 0.2, span_z=(dz1 - dz0) + 0.2, rise_y=1.15,
        overhang_x=0.50, overhang_z=0.50, ridge_along_x=False, add_ribs=True, rib_spacing=0.85,
    )

    # 4. ENTERABLE COMMUTER WAITING SHELTER (x: -20.2..-14.8, z: +1.2..+8.4)
    sx0, sx1, sz0, sz1 = -20.2, -14.8, 1.2, 8.4
    scx, scz = (sx0 + sx1) * 0.5, (sz0 + sz1) * 0.5
    sh_h = 3.3
    b.add_box("board_concrete", scx, 0.12 + plat_h * 0.5, scz, (sx1 - sx0) + 1.2, plat_h, (sz1 - sz0) + 1.2, 0.25)
    b.add_box("interior_terrazzo", scx, y_plat + 0.015, scz, (sx1 - sx0) - 0.2, 0.03, (sz1 - sz0) - 0.2, 0.35)
    # East wall facing platforms: TWO wide open 2.45m walkable commuter archways!
    add_wall_z(b, "terracotta_brick", sz0, sz1, y_plat, sh_h, sx1, wt, [(3.0, 2.2, 0.0, 2.48), (6.6, 2.2, 0.0, 2.48)])
    add_door_frame(b, sx1, y_plat, 3.0, 2.2, 2.48, axis="z", thick=wt)
    add_door_frame(b, sx1, y_plat, 6.6, 2.2, 2.48, axis="z", thick=wt)
    # North wall (+Z = 1.2): open 2.0m x 2.45m passage facing Dispatcher Booth
    add_wall_x(b, "terracotta_brick", sx0, sx1, y_plat, sh_h, sz0, wt, [(scx, 2.0, 0.0, 2.45)])
    add_door_frame(b, scx, y_plat, sz0, 2.0, 2.45, axis="x", thick=wt)
    # South & West walls with sunlit commuter windows
    add_wall_x(b, "terracotta_brick", sx0, sx1, y_plat, sh_h, sz1, wt, [(scx, 2.6, 1.0, 2.4)])
    add_window_frame_in_opening(b, scx, y_plat + 1.7, sz1, 2.6, 1.4, axis="x", panes_x=3, panes_y=2)
    add_wall_z(b, "terracotta_brick", sz0, sz1, y_plat, sh_h, sx0, wt, [(3.2, 2.0, 1.0, 2.4), (6.4, 2.0, 1.0, 2.4)])
    add_window_frame_in_opening(b, sx0, y_plat + 1.7, 3.2, 2.0, 1.4, axis="z", panes_x=3, panes_y=2)
    add_window_frame_in_opening(b, sx0, y_plat + 1.7, 6.4, 2.0, 1.4, axis="z", panes_x=3, panes_y=2)
    # Interior commuter benches along west wall
    b.add_bench(sx0 + 0.85, y_plat + 0.02, 3.2, rot_90=True)
    b.add_bench(sx0 + 0.85, y_plat + 0.02, 6.4, rot_90=True)
    add_sign_board(b, "sign_shelter", "dark_bronze_metal", sx1 + 0.24, y_plat + sh_h + 0.05, scz, 4.8, 0.72, "+x")
    add_pitched_gable_roof(
        b, "corrugated_blue_roof", "terracotta_brick", "dark_bronze_metal",
        cx=scx, y_eave=y_plat + sh_h + 0.16, cz=scz,
        len_x=(sx1 - sx0) + 0.2, span_z=(sz1 - sz0) + 0.2, rise_y=1.15,
        overhang_x=0.50, overhang_z=0.50, ridge_along_x=False, add_ribs=True, rib_spacing=0.85,
    )

    # 5. Overhead Steel Portal Gantry Sign (KUWADZANA TERMINUS) & 4 High-Mast Floodlights
    gx, g_h = 17.6, 6.0
    for gz in (-6.4, 6.4):
        b.add_box("board_concrete", gx, 0.50, gz, 0.85, 0.85, 0.85, 0.35)
        b.add_box("dark_bronze_metal", gx, g_h * 0.5 + 0.4, gz, 0.30, g_h, 0.30, 0.4)
    b.add_box("dark_bronze_metal", gx, g_h + 0.30, 0.0, 0.28, 0.20, 13.2, 0.4)
    b.add_box("dark_bronze_metal", gx, g_h - 0.52, 0.0, 0.24, 0.16, 13.2, 0.4)
    add_sign_board(b, "sign_kuwadzana", "dark_bronze_metal", gx + 0.20, g_h - 0.05, 0.0, 9.2, 1.24, "+x")
    add_sign_board(b, "sign_kuwadzana", "dark_bronze_metal", gx - 0.20, g_h - 0.05, 0.0, 9.2, 1.24, "-x")

    for fx, fz in [(-20.4, -12.0), (-20.4, 12.0), (20.4, -12.0), (20.4, 12.0)]:
        add_floodlight_mast(b, fx, 0.12, fz, height=11.8, aim_x=0.0, aim_z=0.0)

    # Under-canopy linear LED luminaire bars + longitudinal purlins + ladder rungs on 4 floodlight masts + dispatcher stock
    for iz in (-6.2, 6.2):
        y_eave = y_plat + 4.4
        for t in (-0.88, -0.50, -0.18, 0.18, 0.50, 0.88):
            pz = iz + t * 3.0
            py = y_eave + 1.00 - abs(t) * 0.78
            b.add_box("brushed_steel", 2.0, py, pz, 26.4, 0.09, 0.09, 0.4)
        for lx in np.linspace(-8.5, 12.5, 8):
            b.add_box("dark_bronze_metal", float(lx), y_eave - 0.08, iz, 1.7, 0.07, 0.20, 0.5)
            b.add_box("curtain_glass_gold", float(lx), y_eave - 0.14, iz, 1.56, 0.04, 0.14, 0.5)
        for qx in (-9.5, -2.8, 4.0, 10.6):
            for dz in (1.10, -1.10):
                b.add_box("brushed_steel", qx, y_plat + 0.96, iz + dz, 0.05, 0.05, 1.05, 0.5)
                add_cylinder_out(b, "dark_bronze_metal", qx, y_plat + 0.02, iz + dz * 0.55, 0.03, 0.03, 1.00, 8)
            add_cylinder_out(b, "dark_bronze_metal", qx + 2.2, y_plat + 0.02, iz, 0.04, 0.04, 2.75, 8)
            b.add_box("corrugated_blue_roof", qx + 2.2, y_plat + 2.60, iz, 0.85, 0.38, 0.08, 0.5)
    for fx, fz in [(-20.4, -12.0), (-20.4, 12.0), (20.4, -12.0), (20.4, 12.0)]:
        for ry in np.linspace(1.8, 10.8, 12):
            b.add_box("dark_bronze_metal", fx, float(ry), fz + 0.22, 0.32, 0.03, 0.03, 0.5)
    add_shelf_goods(b, dx0 + 0.52, y_plat + 0.02, -5.6, length=2.2, along_z=True, mats=("board_concrete", "tarp_blue", "tarp_ochre"))
    add_cafe_table_set(b, scx + 0.45, y_plat + 0.02, 4.8)

    return b.export_glb(KUWADZANA_GLB, "KuwadzanaTerminusCanopy", mat_lib)


# ---------------------------------------------------------------------------
# 4. DZIVARASEKWA CIVIC CLOCK PLAZA (SUNLIT SANDSTONE + WALKABLE TOWER + ENTERABLE SHOP/PHARMACY ROOMS)
# ---------------------------------------------------------------------------

def add_retail_arcade_with_rooms(
    b: ArchitecturalBuilder,
    cx: float,
    y0: float,
    cz: float,
    facing_sign: int,
    tarp_mats,
    south_sign_mat: str,
    north_sign_mat: str,
):
    """
    Flanking retail plaza building with sunlit arched colonnade walkway AND 2 fully hollow
    walkable shop/pharmacy rooms behind (each with a clear 2.45m-tall open doorway, tiled floor,
    retail counter, and shelving racks).
    """
    # facing_sign = +1 => West building facing +X toward plaza; -1 => East building facing -X
    total_z = 18.0
    z0, z1 = cz - total_z * 0.5, cz + total_z * 0.5
    room_depth = 4.4
    colonnade_w = 2.0
    full_w = room_depth + colonnade_w
    col_h = 3.8
    wt = 0.28

    # Raised sunlit sandstone plinth (walkable 0.24m step)
    b.add_box("granite_cladding", cx, y0 + 0.12, cz, full_w + 0.4, 0.24, total_z + 0.5, 0.3)
    ya = y0 + 0.24

    # X coordinates of back wall, shopfront wall, and colonnade columns
    back_x = cx - facing_sign * (full_w * 0.5 - 0.14)
    shop_x = back_x + facing_sign * room_depth
    col_x = shop_x + facing_sign * colonnade_w
    room_cx = (back_x + shop_x) * 0.5

    # Bright interior terrazzo tile floor inside the two retail rooms
    b.add_box("interior_terrazzo", room_cx, ya + 0.015, cz, room_depth - 0.2, 0.03, total_z - 0.3, 0.35)
    # Sandstone colonnade walkway floor
    b.add_box("sandstone_paving", (shop_x + col_x) * 0.5, ya + 0.012, cz, colonnade_w, 0.024, total_z, 0.30)

    # Back wall, North/South end walls, and central dividing partition between the 2 rooms
    add_wall_z(b, "terracotta_brick", z0, z1, ya, col_h, back_x, wt, [(-4.5, 2.2, 1.1, 2.6), (4.5, 2.2, 1.1, 2.6)])
    add_window_frame_in_opening(b, back_x, ya + 1.85, -4.5, 2.2, 1.5, axis="z", panes_x=3, panes_y=2)
    add_window_frame_in_opening(b, back_x, ya + 1.85, 4.5, 2.2, 1.5, axis="z", panes_x=3, panes_y=2)

    x_lo, x_hi = min(back_x, shop_x), max(back_x, shop_x)
    # South corner wall (+Z = z1): corner display window!
    add_wall_x(b, "terracotta_brick", x_lo, x_hi, ya, col_h, z1, wt, [(room_cx, 2.2, 0.9, 2.5)])
    add_window_frame_in_opening(b, room_cx, ya + 1.7, z1, 2.2, 1.6, axis="x", panes_x=3, panes_y=2, glass_mat="curtain_glass_gold")
    # North corner wall (-Z = z0): corner display window!
    add_wall_x(b, "terracotta_brick", x_lo, x_hi, ya, col_h, z0, wt, [(room_cx, 2.2, 0.9, 2.5)])
    add_window_frame_in_opening(b, room_cx, ya + 1.7, z0, 2.2, 1.6, axis="x", panes_x=3, panes_y=2, glass_mat="curtain_glass_gold")
    # Center dividing wall (z = cz) between South Room & North Room (solid wall)
    add_wall_x(b, "municipal_plaster", x_lo + 0.1, x_hi - 0.1, ya, col_h, cz, 0.24)

    # Shopfront wall (x = shop_x): TWO clear 2.45m-tall x 1.8m-wide OPEN doorways + large shopfront display windows!
    shop_ops = [
        (cz - 6.0, 2.4, 0.85, 2.55),  # North shop display window
        (cz - 2.6, 1.8, 0.0, 2.45),   # North shop OPEN 2.45m doorway
        (cz + 2.6, 1.8, 0.0, 2.45),   # South shop/pharmacy OPEN 2.45m doorway
        (cz + 6.0, 2.4, 0.85, 2.55),  # South shop/pharmacy display window
    ]
    add_wall_z(b, "municipal_plaster", z0, z1, ya, col_h, shop_x, wt, shop_ops)
    add_door_frame(b, shop_x, ya, cz - 2.6, 1.8, 2.45, axis="z", thick=wt)
    add_door_frame(b, shop_x, ya, cz + 2.6, 1.8, 2.45, axis="z", thick=wt)
    add_window_frame_in_opening(b, shop_x, ya + 1.70, cz - 6.0, 2.4, 1.7, axis="z", panes_x=3, panes_y=2, glass_mat="curtain_glass_gold")
    add_window_frame_in_opening(b, shop_x, ya + 1.70, cz + 6.0, 2.4, 1.7, axis="z", panes_x=3, panes_y=2, glass_mat="curtain_glass_gold")

    # Shop signage mounted above each doorway on the shopfront fascia
    sign_facing = "+x" if facing_sign == 1 else "-x"
    add_sign_board(b, south_sign_mat, "dark_bronze_metal", shop_x + facing_sign * 0.20, ya + 3.15, cz + 4.5, 3.6, 0.56, sign_facing)
    add_sign_board(b, north_sign_mat, "dark_bronze_metal", shop_x + facing_sign * 0.20, ya + 3.15, cz - 4.5, 3.6, 0.56, sign_facing)

    # Interior Shop / Pharmacy Furnishings (walkable space in front of counters!)
    for room_z in (cz - 4.5, cz + 4.5):
        # L-shaped retail / pharmacy service counter
        b.add_box("warm_wood", room_cx - facing_sign * 0.45, ya + 0.52, room_z, 0.72, 1.00, 3.6, 0.5)
        b.add_box("board_concrete", room_cx - facing_sign * 0.45, ya + 1.05, room_z, 0.82, 0.08, 3.7, 0.4)
        # Back-wall merchandise / medicine shelving rack
        add_shelving_rack(b, back_x + facing_sign * 0.45, ya + 0.02, room_z, length=5.2, depth=0.45, height=2.1, along_z=True)
        add_shelf_goods(b, back_x + facing_sign * 0.45, ya + 0.02, room_z, length=4.8, along_z=True)
        if facing_sign == -1 and room_z > cz:
            add_cafe_table_set(b, room_cx + 0.85, ya + 0.02, room_z + 1.6)

    # Sunlit Colonnade Columns, Arched Voussoirs & Canvas Awnings
    n_bays = 5
    bay_z = total_z / n_bays
    for i in range(n_bays + 1):
        pz = z0 + i * bay_z
        b.add_box("granite_cladding", col_x, ya + 0.42, pz, 0.50, 0.84, 0.50, 0.35)
        add_cylinder_out(b, "municipal_plaster", col_x, ya + 0.84, pz, 0.19, 0.17, col_h - 1.12, 12)
        b.add_box("board_concrete", col_x, ya + col_h - 0.18, pz, 0.54, 0.20, 0.54, 0.4)
    for i in range(n_bays):
        bz = z0 + (i + 0.5) * bay_z
        b.add_box("board_concrete", col_x, ya + col_h + 0.12, bz, 0.46, 0.30, bay_z, 0.35)
        arch_r = bay_z * 0.42
        for s in range(5):
            am = math.pi * ((s + 0.5) / 5.0)
            b.add_box("board_concrete" if s == 2 else "terracotta_brick", col_x, ya + col_h - 0.72 + arch_r * 0.42 * math.sin(am), bz - arch_r * math.cos(am), 0.38, 0.28, 0.46, 0.4)
        tmat = tarp_mats[i % len(tarp_mats)]
        ax0 = col_x + facing_sign * 0.20
        ax1 = col_x + facing_sign * 1.30
        add_quad_out(b, tmat, (ax1, ya + 2.65, bz + 1.45), (ax1, ya + 2.65, bz - 1.45),
                     (ax0, ya + 3.20, bz - 1.45), (ax0, ya + 3.20, bz + 1.45), (facing_sign * 0.35, 1.0, 0.0), 0.4)

    # Pitched Heritage Red Corrugated Roof over entire arcade + rooms
    add_pitched_gable_roof(
        b, "corrugated_red_roof", "terracotta_brick", "board_concrete",
        cx=cx, y_eave=ya + col_h + 0.26, cz=cz,
        len_x=full_w + 0.3, span_z=total_z + 0.2, rise_y=1.65,
        overhang_x=0.55, overhang_z=0.45, ridge_along_x=False, add_ribs=True, rib_spacing=0.88,
    )


def build_dzivarasekwa_clock_plaza(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material(
        "sign_dzivarasekwa",
        make_hd_sign_material(
            "DZIVARASEKWA PLAZA",
            bg_rgb=(62, 28, 20),
            fg_rgb=(252, 224, 132),
            border_rgb=(224, 188, 92),
            font_size=50,
        ),
    )
    b.register_custom_material(
        "sign_pharmacy",
        make_hd_sign_material(
            "DZIVARASEKWA PHARMACY",
            bg_rgb=(18, 72, 48),
            fg_rgb=(252, 252, 245),
            border_rgb=(180, 232, 198),
            font_size=46,
        ),
    )
    b.register_custom_material(
        "sign_mart",
        make_hd_sign_material(
            "PLAZA CORNER SHOP",
            bg_rgb=(28, 46, 78),
            fg_rgb=(252, 222, 118),
            border_rgb=(218, 184, 88),
            font_size=52,
        ),
    )
    b.register_custom_material(
        "sign_cafe",
        make_hd_sign_material(
            "HARARE BAKERY & CAFE",
            bg_rgb=(82, 42, 22),
            fg_rgb=(252, 226, 138),
            border_rgb=(224, 184, 92),
            font_size=48,
        ),
    )

    # 1. Sunlit Sandstone Courtyard Paving (32m x 28m) + 3-Tiered Stepped Octagonal Plaza
    b.add_box("sandstone_paving", 0.0, 0.12, 0.0, 32.0, 0.24, 28.0, 0.22)
    b.add_box("granite_cladding", 0.0, 0.14, 14.1, 32.4, 0.28, 0.28, 0.3)
    b.add_box("granite_cladding", 0.0, 0.14, -14.1, 32.4, 0.28, 0.28, 0.3)

    b.add_octagonal_prism("granite_cladding", 0.0, 0.24, 0.0, 6.8, 6.8, 0.22, chamfer=0.28)
    b.add_octagonal_prism("sandstone_paving", 0.0, 0.46, 0.0, 6.1, 6.1, 0.22, chamfer=0.28)
    b.add_octagonal_prism("granite_cladding", 0.0, 0.68, 0.0, 5.4, 5.4, 0.22, chamfer=0.28)
    y_plaza = 0.90
    b.add_box("interior_terrazzo", 0.0, y_plaza + 0.01, 0.0, 4.6, 0.02, 4.6, 0.35)

    # Cardinal sandstone steps onto octagonal plaza
    for step_i in range(3):
        sh = 0.22 * (3 - step_i)
        dist = 6.5 + step_i * 0.40
        b.add_box("sandstone_paving", 0.0, 0.24 + sh * 0.5, dist, 4.0, sh, 0.42, 0.35)
        b.add_box("sandstone_paving", 0.0, 0.24 + sh * 0.5, -dist, 4.0, sh, 0.42, 0.35)
        b.add_box("sandstone_paving", dist, 0.24 + sh * 0.5, 0.0, 0.42, sh, 4.0, 0.35)
        b.add_box("sandstone_paving", -dist, 0.24 + sh * 0.5, 0.0, 0.42, sh, 4.0, 0.35)

    # 2. Sunlit Terracotta & Concrete Civic Clock Tower with HOLLOW WALKABLE Ground Pass-Through!
    # Ground level (y_plaza .. y_plaza + 3.6): 4 solid corner piers leaving 2.2m wide x 2.6m tall OPEN portals on all 4 sides!
    yt = y_plaza
    podium_h = 3.6
    for sx in (-1.75, 1.75):
        for sz in (-1.75, 1.75):
            b.add_box("terracotta_brick", sx, yt + podium_h * 0.5, sz, 1.10, podium_h, 1.10, 0.28)
            b.add_box("board_concrete", sx, yt + 0.42, sz, 1.22, 0.84, 1.22, 0.35)
    # Upper podium entablature/ceiling slab closing above 2.65m walkable portals
    b.add_box("terracotta_brick", 0.0, yt + 3.12, 0.0, 4.6, 0.96, 4.6, 0.28)
    b.add_box("board_concrete", 0.0, yt + podium_h + 0.16, 0.0, 5.0, 0.32, 5.0, 0.3)
    add_sign_board(b, "sign_dzivarasekwa", "dark_bronze_metal", 0.0, yt + 3.16, 2.38, 3.4, 0.62, "+z")

    # Mid terracotta brick shaft with sunlit cream quoins & louvered openings
    ym = yt + podium_h + 0.32
    shaft_h = 6.8
    b.add_box("terracotta_brick", 0.0, ym + shaft_h * 0.5, 0.0, 3.55, shaft_h, 3.55, 0.25)
    for sx in (-1.74, 1.74):
        for sz in (-1.74, 1.74):
            b.add_box("board_concrete", sx, ym + shaft_h * 0.5, sz, 0.36, shaft_h, 0.36, 0.35)
    for ly in (ym + 2.0, ym + 4.8):
        for ax, (dx, dz) in [("x", (0.0, 1.78)), ("x", (0.0, -1.78)), ("z", (1.78, 0.0)), ("z", (-1.78, 0.0))]:
            add_window_frame_in_opening(b, dx, ly, dz, 0.90, 1.75, axis=ax, panes_x=2, panes_y=3)

    # Cantilevered observation balcony + bronze balustrade
    yb = ym + shaft_h
    b.add_box("board_concrete", 0.0, yb + 0.24, 0.0, 4.90, 0.48, 4.90, 0.3)
    bal_r = 2.32
    for sgn in (-1, 1):
        b.add_box("dark_bronze_metal", 0.0, yb + 1.24, sgn * bal_r, bal_r * 2 + 0.1, 0.08, 0.08, 0.5)
        b.add_box("dark_bronze_metal", sgn * bal_r, yb + 1.24, 0.0, 0.08, 0.08, bal_r * 2 + 0.1, 0.5)
        for p in np.linspace(-bal_r, bal_r, 8):
            b.add_box("dark_bronze_metal", float(p), yb + 0.86, sgn * bal_r, 0.06, 0.78, 0.06, 0.5)
            b.add_box("dark_bronze_metal", sgn * bal_r, yb + 0.86, float(p), 0.06, 0.78, 0.06, 0.5)

    # Upper Clock Chamber with 4 Crisp Clock Dial Faces (+Z, -Z, +X, -X)
    yc = yb + 0.48
    clk_h = 3.40
    b.add_box("municipal_plaster", 0.0, yc + clk_h * 0.5, 0.0, 3.68, clk_h, 3.68, 0.28)
    for sx in (-1.80, 1.80):
        for sz in (-1.80, 1.80):
            b.add_box("terracotta_brick", sx, yc + clk_h * 0.5, sz, 0.40, clk_h, 0.40, 0.35)

    dial_y = yc + clk_h * 0.52
    half_d = 1.16
    off = 1.92
    # +Z, -Z, +X, -X clock faces with outward normals & 3D bronze hands
    b.add_box("dark_bronze_metal", 0.0, dial_y, off - 0.06, 2.52, 2.52, 0.14, 0.5)
    add_quad_out(b, "clock_dial", (-half_d, dial_y - half_d, off + 0.02), (half_d, dial_y - half_d, off + 0.02),
                 (half_d, dial_y + half_d, off + 0.02), (-half_d, dial_y + half_d, off + 0.02), (0.0, 0.0, 1.0), stretch_uv=True)
    add_beam(b, "dark_bronze_metal", (0.0, dial_y, off + 0.07), (-0.46, dial_y + 0.32, off + 0.07), 0.07, 0.05)
    add_beam(b, "dark_bronze_metal", (0.0, dial_y, off + 0.09), (0.60, dial_y + 0.50, off + 0.09), 0.055, 0.04)

    b.add_box("dark_bronze_metal", 0.0, dial_y, -(off - 0.06), 2.52, 2.52, 0.14, 0.5)
    add_quad_out(b, "clock_dial", (half_d, dial_y - half_d, -(off + 0.02)), (-half_d, dial_y - half_d, -(off + 0.02)),
                 (-half_d, dial_y + half_d, -(off + 0.02)), (half_d, dial_y + half_d, -(off + 0.02)), (0.0, 0.0, -1.0), stretch_uv=True)

    b.add_box("dark_bronze_metal", off - 0.06, dial_y, 0.0, 0.14, 2.52, 2.52, 0.5)
    add_quad_out(b, "clock_dial", (off + 0.02, dial_y - half_d, half_d), (off + 0.02, dial_y - half_d, -half_d),
                 (off + 0.02, dial_y + half_d, -half_d), (off + 0.02, dial_y + half_d, half_d), (1.0, 0.0, 0.0), stretch_uv=True)
    add_beam(b, "dark_bronze_metal", (off + 0.07, dial_y, 0.0), (off + 0.07, dial_y + 0.32, 0.46), 0.07, 0.05)
    add_beam(b, "dark_bronze_metal", (off + 0.09, dial_y, 0.0), (off + 0.09, dial_y + 0.50, -0.60), 0.055, 0.04)

    b.add_box("dark_bronze_metal", -(off - 0.06), dial_y, 0.0, 0.14, 2.52, 2.52, 0.5)
    add_quad_out(b, "clock_dial", (-(off + 0.02), dial_y - half_d, -half_d), (-(off + 0.02), dial_y - half_d, half_d),
                 (-(off + 0.02), dial_y + half_d, half_d), (-(off + 0.02), dial_y + half_d, -half_d), (-1.0, 0.0, 0.0), stretch_uv=True)

    # Crown cornice & pyramidal red corrugated spire with bronze finial
    ys = yc + clk_h
    b.add_box("board_concrete", 0.0, ys + 0.18, 0.0, 4.30, 0.36, 4.30, 0.3)
    b.add_octagonal_prism("terracotta_brick", 0.0, ys + 0.36, 0.0, 1.62, 1.62, 1.25, chamfer=0.30)
    add_cylinder_out(b, "corrugated_red_roof", 0.0, ys + 1.61, 0.0, 2.20, 0.14, 3.05, 8, 0.35)
    add_cylinder_out(b, "dark_bronze_metal", 0.0, ys + 4.66, 0.0, 0.15, 0.03, 1.35, 10)

    # 3. Flanking Retail Plaza Arcades with 4 Open Enterable Corner Shop / Pharmacy Rooms
    add_retail_arcade_with_rooms(
        b, cx=-12.2, y0=0.24, cz=0.0, facing_sign=1,
        tarp_mats=["tarp_emerald", "tarp_terracotta", "tarp_ochre"],
        south_sign_mat="sign_pharmacy", north_sign_mat="sign_mart",
    )
    add_retail_arcade_with_rooms(
        b, cx=12.2, y0=0.24, cz=0.0, facing_sign=-1,
        tarp_mats=["tarp_terracotta", "tarp_emerald", "tarp_ochre"],
        south_sign_mat="sign_cafe", north_sign_mat="sign_mart",
    )

    # 4. Benches, Streetlamps & Harare Jacarandas in Brick Planters
    for bx, bz, rot in [(-4.8, 9.2, False), (4.8, 9.2, False), (-4.8, -9.2, False), (4.8, -9.2, False), (-7.2, 4.2, True), (7.2, -4.2, True)]:
        b.add_bench(bx, 0.24, bz, rot_90=rot)
    for lx, lz in [(-6.8, 11.8), (6.8, 11.8), (-6.8, -11.8), (6.8, -11.8), (-5.6, 5.6), (5.6, 5.6)]:
        add_streetlamp_out(b, lx, 0.24, lz, height=5.0)
    for jx, jz, sc in [(-11.8, 11.8, 1.0), (11.8, 11.8, 1.0), (-11.8, -11.8, 1.0), (11.8, -11.8, 1.0), (-3.8, 11.8, 0.85), (3.8, -11.8, 0.85)]:
        add_ring_out(b, "terracotta_brick", jx, 0.24, jz, 0.90, 1.20, 0.54, 14)
        add_ring_out(b, "granite_cladding", jx, 0.78, jz, 0.85, 1.26, 0.10, 14)
        add_jacaranda_out(b, jx, 0.36, jz, scale=sc)

    return b.export_glb(DZIVARASEKWA_GLB, "DzivarasekwaClockPlaza", mat_lib)


# ---------------------------------------------------------------------------
# Verification & Entrypoint
# ---------------------------------------------------------------------------

def verify_glb(path: str):
    assert os.path.exists(path), f"Missing GLB: {path}"
    raw = open(path, "rb").read()
    magic, version, length = struct.unpack_from("<III", raw, 0)
    assert magic == 0x46546C67 and version == 2 and length == len(raw), f"Invalid GLB header in {path}"
    jlen, jtype = struct.unpack_from("<II", raw, 12)
    assert jtype == 0x4E4F534A
    gltf = json.loads(raw[20 : 20 + jlen].decode("utf-8"))
    b_off = 20 + jlen
    blen, btype = struct.unpack_from("<II", raw, b_off)
    assert btype == 0x004E4942
    bin_data = raw[b_off + 8 : b_off + 8 + blen]

    def read_acc(idx):
        acc = gltf["accessors"][idx]
        bv = gltf["bufferViews"][acc["bufferView"]]
        off = bv.get("byteOffset", 0) + acc.get("byteOffset", 0)
        ctype = {5126: np.float32, 5125: np.uint32, 5123: np.uint16}[acc["componentType"]]
        nc = {"SCALAR": 1, "VEC2": 2, "VEC3": 3}[acc["type"]]
        arr = np.frombuffer(bin_data, dtype=ctype, count=acc["count"] * nc, offset=off)
        return arr.reshape((-1, nc)) if nc > 1 else arr

    tris = 0
    verts = 0
    inverted_nrm = 0
    bmin = np.array([1e9, 1e9, 1e9])
    bmax = np.array([-1e9, -1e9, -1e9])
    for prim in gltf["meshes"][0]["primitives"]:
        pos = read_acc(prim["attributes"]["POSITION"])
        nrm = read_acc(prim["attributes"]["NORMAL"])
        idx = read_acc(prim["indices"])
        tris += len(idx) // 3
        verts += len(pos)
        bmin = np.minimum(bmin, pos.min(axis=0))
        bmax = np.maximum(bmax, pos.max(axis=0))
        # Verify geometric winding matches stored vertex normals
        v0 = pos[idx[0::3]]
        v1 = pos[idx[1::3]]
        v2 = pos[idx[2::3]]
        gn = np.cross(v1 - v0, v2 - v0)
        sn = nrm[idx[0::3]]
        dots = np.sum(gn * sn, axis=1)
        inverted_nrm += int(np.sum(dots < -1e-6))

    assert inverted_nrm == 0, f"{os.path.basename(path)} has {inverted_nrm} inverted normals!"
    n_tex = len(gltf.get("textures", []))
    n_mat = len(gltf.get("materials", []))
    assert n_tex >= 12, f"{os.path.basename(path)} textures={n_tex} < 12"
    return {
        "file": os.path.basename(path),
        "tris": tris,
        "verts": verts,
        "materials": n_mat,
        "textures": n_tex,
        "size_kb": round(len(raw) / 1024.0, 1),
        "bounds_m": [round(float(v), 2) for v in (bmax - bmin)],
        "min_y": round(float(bmin[1]), 3),
        "inverted_normals": inverted_nrm,
    }


def main():
    mat_lib = make_material_library(size=512)
    mat_lib.update(make_sunlit_harare_materials(size=512))

    builders = [
        ("budiriro_civic_hall", build_budiriro_civic_hall, BUDIRIRO_GLB),
        ("glen_view_complex_hall", build_glen_view_complex, GLEN_VIEW_GLB),
        ("kuwadzana_terminus_canopy", build_kuwadzana_terminus, KUWADZANA_GLB),
        ("dzivarasekwa_clock_plaza", build_dzivarasekwa_clock_plaza, DZIVARASEKWA_GLB),
    ]

    results = []
    for name, fn, path in builders:
        tris, size_b, n_tex = fn(mat_lib)
        info = verify_glb(path)
        results.append(info)
        print(
            f"[OK] {info['file']}: {info['tris']:,} tris | {info['verts']:,} verts | "
            f"{info['materials']} mats ({info['textures']} PBR textures) | "
            f"{info['size_kb']} KB | dims(m)={info['bounds_m']} | min_y={info['min_y']} | inv_nrm={info['inverted_normals']}"
        )


if __name__ == "__main__":
    main()
