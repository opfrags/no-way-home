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

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
HATFIELD_OUT = os.path.join(BASE_DIR, "assets", "blender", "hatfield_cranborne")
HIGHFIELD_OUT = os.path.join(BASE_DIR, "assets", "blender", "highfield_glen_norah")


# ---------------------------------------------------------------------------
# Custom Bright Sunlit Harare South PBR Material Generators
# ---------------------------------------------------------------------------

def _pack_pbr(albedo_f: np.ndarray, height_f: np.ndarray, rough_f: np.ndarray, metal_f: np.ndarray, strength: float = 2.0):
    alb_u8 = np.clip(albedo_f * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(height_f, strength)
    r_u8 = np.clip(rough_f * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal_f * 255.0, 0, 255).astype(np.uint8)
    h, w = height_f.shape
    mr_u8 = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(alb_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_sandstone_paving_material(size: int = 512):
    """Bright sunlit Zimbabwean buff/cream sandstone plaza paving (NO dark pad)."""
    rng = np.random.default_rng(501)
    y, x = np.mgrid[0:size, 0:size]
    row = y // 64
    xs = (x + (row % 2) * 32) % size
    joint = (y % 64 < 3) | (xs % 64 < 3)
    tile_var = rng.normal(0.0, 0.028, (8, 8))[row % 8, (xs // 64) % 8]
    grain = rng.normal(0.0, 0.018, (size, size))
    r = np.where(joint, 0.62, 0.84 + tile_var + grain)
    g = np.where(joint, 0.58, 0.78 + tile_var * 0.9 + grain)
    b = np.where(joint, 0.51, 0.67 + tile_var * 0.8 + grain)
    alb = np.stack([r, g, b], axis=-1)
    h = np.where(joint, 0.25, 0.80 + grain * 1.6)
    rough = np.where(joint, 0.92, np.clip(0.76 + grain, 0.62, 0.88))
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 2.4)


def make_light_concrete_material(size: int = 512):
    """Bright sunlit pale stone-concrete for curbs, columns, concourses, and stairs."""
    rng = np.random.default_rng(502)
    y, x = np.mgrid[0:size, 0:size]
    gr = rng.normal(0.0, 0.022, (size, size))
    seam = ((y % 128 < 2) | (x % 128 < 2)).astype(np.float32) * 0.07
    base = 0.80 + gr - seam
    alb = np.stack([base * 1.01, base * 0.99, base * 0.95], axis=-1)
    h = 0.70 + gr * 1.8 - seam * 3.0
    rough = np.clip(0.74 + gr * 1.2, 0.58, 0.88)
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 2.0)


def make_light_granite_material(size: int = 512):
    """Bright dressed silver-buff Zimbabwean granite for plinths, steps, and trim."""
    rng = np.random.default_rng(503)
    y, x = np.mgrid[0:size, 0:size]
    joint = (x % 128 < 3) | (y % 64 < 3)
    pvar = rng.normal(0.0, 0.025, (8, 4))[(y // 64) % 8, (x // 128) % 4]
    speck = rng.normal(0.0, 0.02, (size, size))
    gb = np.where(joint, 0.50, 0.72 + pvar + speck)
    alb = np.stack([gb * 1.01, gb * 1.00, gb * 0.97], axis=-1)
    h = np.where(joint, 0.30, 0.82 + speck * 1.2)
    rough = np.where(joint, 0.86, np.clip(0.42 + speck, 0.28, 0.58))
    metal = np.where(joint, 0.0, 0.05)
    return _pack_pbr(alb, h, rough, metal, 2.2)


def make_ceramic_tile_material(rgb=(0.89, 0.86, 0.80), seed: int = 504, size: int = 256):
    """Bright interior ceramic floor tile for walkable rooms."""
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    grout = (x % 32 < 2) | (y % 32 < 2)
    tvar = rng.normal(0.0, 0.015, (8, 8))[(y // 32) % 8, (x // 32) % 8]
    r = np.where(grout, 0.65, rgb[0] + tvar)
    g = np.where(grout, 0.63, rgb[1] + tvar)
    b = np.where(grout, 0.59, rgb[2] + tvar)
    alb = np.stack([r, g, b], axis=-1)
    h = np.where(grout, 0.28, 0.82)
    rough = np.where(grout, 0.88, 0.28)
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 2.0)


def make_sunlit_brick_material(size: int = 512):
    """Bright sunlit Harare red-terracotta face brick with pale mortar."""
    rng = np.random.default_rng(505)
    y, x = np.mgrid[0:size, 0:size]
    rows, cols = 16, 8
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.045, (rows, cols))[ri % rows, ci % cols]
    gr = rng.normal(0.0, 0.02, (size, size))
    alb = np.stack([
        np.where(mortar, 0.72, 0.74 + bvar + gr),
        np.where(mortar, 0.69, 0.42 + bvar * 0.6 + gr),
        np.where(mortar, 0.64, 0.28 + bvar * 0.4 + gr),
    ], axis=-1)
    h = np.where(mortar, 0.26, 0.80 + gr * 1.3 + bvar * 0.3)
    rough = np.where(mortar, 0.92, 0.78 + gr)
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 2.8)


def make_bright_corrugated_material(size: int = 512):
    """Sunlit galvanized silver-grey corrugated roof sheeting."""
    rng = np.random.default_rng(506)
    y, x = np.mgrid[0:size, 0:size]
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    gr = rng.normal(0.0, 0.02, (size, size))
    alb = np.stack([0.62 + 0.14 * rib + gr, 0.65 + 0.14 * rib + gr, 0.69 + 0.14 * rib + gr], axis=-1)
    h = 0.3 + 0.55 * rib
    rough = np.clip(0.36 + gr, 0.24, 0.55)
    metal = np.full((size, size), 0.78, dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 3.0)


def make_patina_bronze_material(size: int = 256):
    rng = np.random.default_rng(401)
    y, x = np.mgrid[0:size, 0:size]
    streak = 0.5 + 0.5 * np.sin(x * 0.14 + 0.6 * np.sin(y * 0.05))
    patina = np.clip((y / float(size)) * 0.45 + streak * 0.35 + rng.normal(0.0, 0.07, (size, size)), 0.0, 1.0)
    fine = rng.normal(0.0, 0.02, (size, size))
    r = 0.32 * (1.0 - patina) + 0.28 * patina + fine
    g = 0.26 * (1.0 - patina) + 0.54 * patina + fine
    b = 0.18 * (1.0 - patina) + 0.44 * patina + fine
    alb = np.stack([r, g, b], axis=-1)
    h = 0.5 + fine * 2.5 + 0.08 * streak
    rough = np.clip(0.30 + 0.38 * patina + fine, 0.18, 0.80)
    metal = np.clip(0.86 - 0.50 * patina, 0.20, 0.90)
    return _pack_pbr(alb, h, rough, metal, 2.0)


def make_painted_steel_material(rgb, seed: int = 20, size: int = 256):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    gr = rng.normal(0.0, 0.015, (size, size))
    seam = ((y % 64) < 2).astype(np.float32) * 0.05
    alb = np.stack([rgb[0] + gr - seam, rgb[1] + gr - seam, rgb[2] + gr - seam], axis=-1)
    h = 0.55 + gr * 2.0 - seam * 3.0
    rough = np.clip(0.36 + gr * 2.0, 0.22, 0.58)
    metal = np.full((size, size), 0.68, dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 1.8)


def make_canvas_tarp_material(rgb, seed: int = 30, size: int = 256):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    weave = 0.025 * np.sin(x * (2.0 * math.pi / 8.0)) + 0.025 * np.sin(y * (2.0 * math.pi / 8.0))
    fold = 0.035 * np.sin(x * (2.0 * math.pi / 64.0) + 0.3 * np.sin(y * 0.06))
    noise = rng.normal(0.0, 0.018, (size, size))
    stripe = ((x // 32) % 2) * 0.14
    alb = np.stack([
        rgb[0] + weave + fold + noise + stripe * (0.98 - rgb[0]),
        rgb[1] + weave + fold + noise + stripe * (0.98 - rgb[1]),
        rgb[2] + weave + fold + noise + stripe * (0.98 - rgb[2]),
    ], axis=-1)
    h = 0.5 + weave * 2.2 + fold * 1.6 + noise
    rough = np.clip(0.84 + noise * 1.5, 0.70, 0.95)
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 2.0)


def make_plaster_wall_material(rgb=(0.91, 0.87, 0.79), seed: int = 40, size: int = 256):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    gr = rng.normal(0.0, 0.02, (size, size))
    wash = 0.03 * np.sin(x * 0.05) * np.cos(y * 0.04)
    alb = np.stack([rgb[0] + gr + wash, rgb[1] + gr + wash, rgb[2] + gr + wash], axis=-1)
    h = 0.5 + gr * 2.4 + wash
    rough = np.clip(0.82 + gr * 1.4, 0.68, 0.94)
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 2.0)


def make_emerald_pitch_material(size: int = 512):
    """Bright sunlit emerald stadium pitch with mowed stripes and crisp white chalk lines."""
    rng = np.random.default_rng(77)
    y, x = np.mgrid[0:size, 0:size]
    stripe = ((x // 48) % 2) * 0.075
    blade = rng.normal(0.0, 0.035, (size, size))
    r = np.clip(0.14 + stripe * 0.45 + blade * 0.4, 0.06, 0.40)
    g = np.clip(0.56 + stripe + blade, 0.32, 0.82)
    b = np.clip(0.18 + stripe * 0.35 + blade * 0.35, 0.08, 0.42)
    alb = np.stack([r, g, b], axis=-1)
    h = 0.5 + blade * 2.6
    rough = np.full((size, size), 0.88, dtype=np.float32)
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 2.2)


def make_chalk_white_material(size: int = 128):
    """Crisp white stadium pitch lines and bright interior trim."""
    alb = np.full((size, size, 3), 0.96, dtype=np.float32)
    h = np.full((size, size), 0.55, dtype=np.float32)
    rough = np.full((size, size), 0.78, dtype=np.float32)
    metal = np.zeros((size, size), dtype=np.float32)
    return _pack_pbr(alb, h, rough, metal, 1.0)


def make_floodlight_lens_material(size: int = 256):
    y, x = np.mgrid[0:size, 0:size]
    gx, gy = (x % 64), (y % 64)
    frame = (gx < 5) | (gx > 59) | (gy < 5) | (gy > 59)
    dist = np.sqrt(((gx - 32.0) / 28.0) ** 2 + ((gy - 32.0) / 28.0) ** 2)
    glow = np.clip(1.0 - dist * 0.45, 0.55, 1.0)
    alb = np.stack([
        np.where(frame, 0.22, 0.99 * glow),
        np.where(frame, 0.23, 0.97 * glow),
        np.where(frame, 0.25, 0.90 * glow),
    ], axis=-1)
    h = np.where(frame, 0.85, 0.45 + 0.25 * glow)
    rough = np.where(frame, 0.42, 0.08)
    metal = np.where(frame, 0.80, 0.25)
    return _pack_pbr(alb, h, rough, metal, 1.8)


def make_clock_face_material(size: int = 512):
    img = Image.new("RGB", (size, size), (46, 38, 30))
    draw = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2
    r_outer = int(size * 0.47)
    r_dial = int(size * 0.42)
    r_inner = int(size * 0.35)
    draw.ellipse([cx - r_outer, cy - r_outer, cx + r_outer, cy + r_outer], fill=(64, 52, 40), outline=(196, 162, 92), width=8)
    draw.ellipse([cx - r_dial, cy - r_dial, cx + r_dial, cy + r_dial], fill=(248, 244, 232), outline=(42, 36, 30), width=5)
    draw.ellipse([cx - r_inner, cy - r_inner, cx + r_inner, cy + r_inner], outline=(168, 150, 118), width=3)

    for i in range(60):
        ang = math.radians(i * 6.0 - 90.0)
        ca, sa = math.cos(ang), math.sin(ang)
        is_hour = (i % 5 == 0)
        r0 = r_dial - (28 if is_hour else 14)
        r1 = r_dial - 4
        draw.line([(cx + r0 * ca, cy + r0 * sa), (cx + r1 * ca, cy + r1 * sa)], fill=(30, 26, 22), width=7 if is_hour else 2)

    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf", 34)
    except Exception:
        font = ImageFont.load_default()
    numerals = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
    r_num = int(size * 0.305)
    for idx, num in enumerate(numerals):
        ang = math.radians(idx * 30.0 - 90.0)
        nx, ny = cx + r_num * math.cos(ang), cy + r_num * math.sin(ang)
        bbox = draw.textbbox((0, 0), num, font=font)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        draw.text((nx - tw * 0.5, ny - th * 0.55), num, fill=(28, 24, 20), font=font)

    for ang_deg, length, width in [(-150.0, r_dial * 0.54, 12), (-30.0, r_dial * 0.76, 8)]:
        ang = math.radians(ang_deg)
        draw.line(
            [(cx - length * 0.18 * math.cos(ang), cy - length * 0.18 * math.sin(ang)),
             (cx + length * math.cos(ang), cy + length * math.sin(ang))],
            fill=(26, 22, 18),
            width=width,
        )
    draw.ellipse([cx - 16, cy - 16, cx + 16, cy + 16], fill=(178, 144, 72), outline=(32, 26, 20), width=3)

    arr = np.array(img, dtype=np.float32) / 255.0
    yy, xx = np.mgrid[0:size, 0:size]
    bezel = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2) > r_dial
    return _pack_pbr(arr, np.where(bezel, 0.82, 0.48), np.where(bezel, 0.34, 0.16), np.where(bezel, 0.82, 0.08), 2.0)


def make_bold_sign_material(text: str, bg_rgb=(22, 56, 38), fg_rgb=(250, 224, 118), border_rgb=(222, 186, 88)):
    w, h = 512, 128
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([5, 5, w - 6, h - 6], outline=border_rgb, width=5)
    draw.rectangle([13, 13, w - 14, h - 14], outline=border_rgb, width=2)
    font_size = 44 if len(text) <= 12 else 34
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", font_size)
    except Exception:
        font = ImageFont.load_default()
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) * 0.5 - bbox[0]
    ty = (h - th) * 0.5 - bbox[1]
    draw.text((tx + 2, ty + 2), text, fill=(10, 14, 12), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)
    arr = np.array(img, dtype=np.float32) / 255.0
    return _pack_pbr(arr, np.full((h, w), 0.5, dtype=np.float32), np.full((h, w), 0.28, dtype=np.float32), np.full((h, w), 0.42, dtype=np.float32), 1.2)


# ---------------------------------------------------------------------------
# Guaranteed Outward-Normal Architectural Geometry Helpers
# ---------------------------------------------------------------------------

def add_cyl(b: ArchitecturalBuilder, mat: str, cx: float, y0: float, cz: float, r_bot: float, r_top: float, height: float, segs: int = 16, uv_scale: float = 0.35, cap_top: bool = True, cap_bot: bool = False):
    """Cylinder/frustum with STRICTLY OUTWARD normals (fixes harare_pbr_kit's inverted side winding)."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
        p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
        p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
        p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
        # Winding p1 -> p0 -> p3 -> p2 produces strictly outward radial normal!
        b.add_quad(mat, p1, p0, p3, p2, uv_scale)
    if cap_top and r_top > 1e-4:
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            b.add_tri(
                mat,
                (cx, y1, cz),
                (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1)),
                (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0)),
                uv_scale,
            )
    if cap_bot and r_bot > 1e-4:
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            b.add_tri(
                mat,
                (cx, y0, cz),
                (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0)),
                (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1)),
                uv_scale,
            )


def add_ring_outward(b: ArchitecturalBuilder, mat: str, cx: float, y0: float, cz: float, r_in: float, r_out: float, height: float, segs: int = 24, uv_scale: float = 0.35):
    """Hollow cylindrical ring with strictly outward normals on outer, inner, top, and bottom faces."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        # Outer wall (outward)
        b.add_quad(mat, (cx + r_out * c1, y0, cz + r_out * s1), (cx + r_out * c0, y0, cz + r_out * s0),
                   (cx + r_out * c0, y1, cz + r_out * s0), (cx + r_out * c1, y1, cz + r_out * s1), uv_scale)
        # Inner wall (facing center)
        b.add_quad(mat, (cx + r_in * c0, y0, cz + r_in * s0), (cx + r_in * c1, y0, cz + r_in * s1),
                   (cx + r_in * c1, y1, cz + r_in * s1), (cx + r_in * c0, y1, cz + r_in * s0), uv_scale)
        # Top rim (+Y)
        b.add_quad(mat, (cx + r_in * c1, y1, cz + r_in * s1), (cx + r_out * c1, y1, cz + r_out * s1),
                   (cx + r_out * c0, y1, cz + r_out * s0), (cx + r_in * c0, y1, cz + r_in * s0), uv_scale)


def add_beam(b: ArchitecturalBuilder, mat: str, p0, p1, w: float, h: float, uv_scale: float = 0.35):
    """Oriented structural beam with strictly outward normals on all 6 faces."""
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

    b.add_quad(mat, a0, a1, b1, b0, uv_scale)  # bottom (-up)
    b.add_quad(mat, a1, a2, b2, b1, uv_scale)  # right (+side)
    b.add_quad(mat, a2, a3, b3, b2, uv_scale)  # top (+up)
    b.add_quad(mat, a3, a0, b0, b3, uv_scale)  # left (-side)
    b.add_quad(mat, a0, a1, a2, a3, uv_scale)  # start cap (-u)
    b.add_quad(mat, b3, b2, b1, b0, uv_scale)  # end cap (+u)


def add_sloped_slab(
    b: ArchitecturalBuilder,
    mat: str,
    x0: float,
    x1: float,
    z0: float,
    z1: float,
    y_z0: float,
    y_z1: float,
    thickness: float = 0.12,
    uv_scale: float = 0.35,
):
    t = thickness
    b.add_quad(mat, (x0, y_z0, z0), (x0, y_z1, z1), (x1, y_z1, z1), (x1, y_z0, z0), uv_scale)
    b.add_quad(mat, (x1, y_z0 - t, z0), (x1, y_z1 - t, z1), (x0, y_z1 - t, z1), (x0, y_z0 - t, z0), uv_scale)
    b.add_quad(mat, (x0, y_z1 - t, z1), (x1, y_z1 - t, z1), (x1, y_z1, z1), (x0, y_z1, z1), uv_scale)
    b.add_quad(mat, (x1, y_z0 - t, z0), (x0, y_z0 - t, z0), (x0, y_z0, z0), (x1, y_z0, z0), uv_scale)
    b.add_quad(mat, (x0, y_z0 - t, z0), (x0, y_z1 - t, z1), (x0, y_z1, z1), (x0, y_z0, z0), uv_scale)
    b.add_quad(mat, (x1, y_z1 - t, z1), (x1, y_z0 - t, z0), (x1, y_z0, z0), (x1, y_z1, z1), uv_scale)


def add_corrugated_ribs(b: ArchitecturalBuilder, mat: str, x0: float, x1: float, z0: float, z1: float, y_z0: float, y_z1: float, rib_spacing: float = 0.50, rib_w: float = 0.08, rib_h: float = 0.06):
    n = max(2, int((x1 - x0) / rib_spacing))
    for i in range(n + 1):
        rx = x0 + (x1 - x0) * (i / float(n))
        add_beam(b, mat, (rx, y_z0 + rib_h * 0.5, z0), (rx, y_z1 + rib_h * 0.5, z1), rib_w, rib_h, 0.5)


def add_streetlamp_clean(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, height: float = 5.0):
    add_cyl(b, "dark_bronze_metal", cx, y0, cz, 0.20, 0.14, 0.85, 10)
    add_cyl(b, "dark_bronze_metal", cx, y0 + 0.85, cz, 0.09, 0.065, height - 1.15, 10)
    b.add_box("dark_bronze_metal", cx, y0 + height - 0.25, cz, 1.1, 0.10, 0.10, 0.5)
    for ox in (-0.48, 0.48):
        add_cyl(b, "curtain_glass_gold", cx + ox, y0 + height - 0.18, cz, 0.13, 0.19, 0.34, 10)
        add_cyl(b, "dark_bronze_metal", cx + ox, y0 + height + 0.16, cz, 0.22, 0.04, 0.15, 10)


def add_jacaranda_clean(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, scale: float = 1.0):
    add_cyl(b, "warm_wood", cx, y0, cz, 0.26 * scale, 0.16 * scale, 2.8 * scale, 10)
    clusters = [
        (0.0, 3.6, 0.0, 2.2, 1.3),
        (-1.2, 3.2, 0.8, 1.5, 1.0),
        (1.3, 3.3, -0.7, 1.6, 1.1),
        (0.6, 3.4, 1.2, 1.4, 0.95),
        (-0.9, 3.5, -1.1, 1.45, 1.0),
        (0.0, 4.5, 0.0, 1.5, 0.9),
    ]
    for ox, oy, oz, rx, ry in clusters:
        add_cyl(b, "jacaranda_canopy", cx + ox * scale, y0 + (oy - ry * 0.5) * scale, cz + oz * scale,
                rx * 0.85 * scale, rx * 0.65 * scale, ry * scale, 10, 0.4, cap_top=True, cap_bot=True)


def add_bollard(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, height: float = 0.90):
    add_cyl(b, "light_granite", cx, y0, cz, 0.15, 0.13, 0.18, 12)
    add_cyl(b, "dark_bronze_metal", cx, y0 + 0.18, cz, 0.095, 0.085, height - 0.30, 12)
    add_cyl(b, "brushed_steel", cx, y0 + height - 0.24, cz, 0.10, 0.10, 0.06, 12)
    add_cyl(b, "dark_bronze_metal", cx, y0 + height - 0.12, cz, 0.105, 0.03, 0.12, 12)


def add_chain_swag(b: ArchitecturalBuilder, p0, p1, sag: float = 0.18, segs: int = 6):
    a = np.array(p0, dtype=float)
    c = np.array(p1, dtype=float)
    for i in range(segs):
        t0, t1 = i / float(segs), (i + 1) / float(segs)
        q0 = a * (1.0 - t0) + c * t0
        q1 = a * (1.0 - t1) + c * t1
        q0[1] -= sag * 4.0 * t0 * (1.0 - t0)
        q1[1] -= sag * 4.0 * t1 * (1.0 - t1)
        add_beam(b, "dark_bronze_metal", q0, q1, 0.035, 0.035)


def add_wall_x_with_door(
    b: ArchitecturalBuilder,
    mat: str,
    x0: float,
    x1: float,
    y0: float,
    z: float,
    h: float,
    thick: float,
    door_cx: float,
    door_w: float = 1.9,
    door_h: float = 2.5,
):
    """Wall running along X with a genuine open walkable doorway (door_h >= 2.4m) + door jambs/lintel."""
    dx0 = door_cx - door_w * 0.5
    dx1 = door_cx + door_w * 0.5
    if dx0 > x0 + 0.05:
        b.add_box(mat, (x0 + dx0) * 0.5, y0 + h * 0.5, z, dx0 - x0, h, thick, 0.35)
    if x1 > dx1 + 0.05:
        b.add_box(mat, (dx1 + x1) * 0.5, y0 + h * 0.5, z, x1 - dx1, h, thick, 0.35)
    if h > door_h + 0.05:
        b.add_box(mat, door_cx, y0 + door_h + (h - door_h) * 0.5, z, door_w + 0.04, h - door_h, thick, 0.35)
    # Crisp timber/bronze door frame jambs and lintel (leaving opening 100% passable!)
    b.add_box("dark_bronze_metal", dx0 + 0.04, y0 + door_h * 0.5, z, 0.08, door_h, thick + 0.06, 0.5)
    b.add_box("dark_bronze_metal", dx1 - 0.04, y0 + door_h * 0.5, z, 0.08, door_h, thick + 0.06, 0.5)
    b.add_box("light_concrete", door_cx, y0 + door_h + 0.09, z, door_w + 0.32, 0.18, thick + 0.08, 0.4)


def add_wall_z_with_door(
    b: ArchitecturalBuilder,
    mat: str,
    z0: float,
    z1: float,
    y0: float,
    x: float,
    h: float,
    thick: float,
    door_cz: float,
    door_w: float = 1.9,
    door_h: float = 2.5,
):
    """Wall running along Z with a genuine open walkable doorway."""
    dz0 = door_cz - door_w * 0.5
    dz1 = door_cz + door_w * 0.5
    if dz0 > z0 + 0.05:
        b.add_box(mat, x, y0 + h * 0.5, (z0 + dz0) * 0.5, thick, h, dz0 - z0, 0.35)
    if z1 > dz1 + 0.05:
        b.add_box(mat, x, y0 + h * 0.5, (dz1 + z1) * 0.5, thick, h, z1 - dz1, 0.35)
    if h > door_h + 0.05:
        b.add_box(mat, x, y0 + door_h + (h - door_h) * 0.5, door_cz, thick, h - door_h, door_w + 0.04, 0.35)
    b.add_box("dark_bronze_metal", x, y0 + door_h * 0.5, dz0 + 0.04, thick + 0.06, door_h, 0.08, 0.5)
    b.add_box("dark_bronze_metal", x, y0 + door_h * 0.5, dz1 - 0.04, thick + 0.06, door_h, 0.08, 0.5)
    b.add_box("light_concrete", x, y0 + door_h + 0.09, door_cz, thick + 0.08, 0.18, door_w + 0.32, 0.4)


def add_vendor_stall(
    b: ArchitecturalBuilder,
    cx: float,
    y0: float,
    cz: float,
    w: float = 2.8,
    d: float = 1.6,
    awning_mat: str = "tarp_red",
    frame_mat: str = "dark_bronze_metal",
    facing_pos_z: bool = True,
    with_awning: bool = True,
):
    """Colorful Harare wooden market vendor stall with produce crates."""
    hw, hd = w * 0.5, d * 0.5
    h_front = 2.35 if facing_pos_z else 2.08
    h_back = 2.08 if facing_pos_z else 2.35

    if with_awning:
        for ox in (-hw + 0.06, hw - 0.06):
            add_cyl(b, frame_mat, cx + ox, y0, cz + hd - 0.06, 0.04, 0.04, h_front, 8)
            add_cyl(b, frame_mat, cx + ox, y0, cz - hd + 0.06, 0.04, 0.04, h_back, 8)
            add_beam(b, frame_mat, (cx + ox, y0 + h_back, cz - hd), (cx + ox, y0 + h_front, cz + hd), 0.055, 0.055)
        b.add_box(frame_mat, cx, y0 + h_front - 0.04, cz + hd - 0.06, w, 0.06, 0.06, 0.5)
        b.add_box(frame_mat, cx, y0 + h_back - 0.04, cz - hd + 0.06, w, 0.06, 0.06, 0.5)
        add_sloped_slab(
            b, awning_mat, cx - hw - 0.10, cx + hw + 0.10, cz - hd - 0.10, cz + hd + 0.14,
            y0 + h_back + 0.05, y0 + h_front + 0.05, thickness=0.05, uv_scale=0.6,
        )
        vz = cz + hd + 0.13 if facing_pos_z else cz - hd - 0.09
        vy = y0 + (h_front if facing_pos_z else h_back) - 0.10
        b.add_box(awning_mat, cx, vy, vz, w + 0.20, 0.22, 0.04, 0.6)
    else:
        # Interior market table legs
        for ox in (-hw + 0.10, hw - 0.10):
            for oz in (-hd + 0.10, hd - 0.10):
                b.add_box("warm_wood", cx + ox, y0 + 0.42, cz + oz, 0.08, 0.84, 0.08, 0.5)

    # Slatted wooden counter top & colorful apron
    b.add_box("warm_wood", cx, y0 + 0.85, cz, w - 0.10, 0.08, d - 0.18, 0.6)
    b.add_box(awning_mat, cx, y0 + 0.44, cz + (hd - 0.14 if facing_pos_z else -hd + 0.14), w - 0.14, 0.72, 0.06, 0.6)
    b.add_box("warm_wood", cx, y0 + 1.04, cz + (-hd * 0.42 if facing_pos_z else hd * 0.42), w - 0.18, 0.06, 0.40, 0.6)

    # Stacked produce crates
    for idx, ox in enumerate((-w * 0.30, 0.0, w * 0.30)):
        b.add_box("warm_wood", cx + ox, y0 + 1.02, cz + (0.12 if facing_pos_z else -0.12), 0.58, 0.26, 0.42, 0.8)
        goods_mat = "tarp_red" if idx == 0 else ("tarp_green" if idx == 1 else "tarp_ochre")
        b.add_box(goods_mat, cx + ox, y0 + 1.18, cz + (0.12 if facing_pos_z else -0.12), 0.48, 0.11, 0.34, 0.8)
        b.add_box("warm_wood", cx + ox, y0 + 0.20, cz - (0.14 if facing_pos_z else -0.14), 0.54, 0.38, 0.40, 0.8)


def add_walkable_staircase(
    b: ArchitecturalBuilder,
    mat: str,
    rail_mat: str,
    cx: float,
    y0: float,
    y1: float,
    z0: float,
    z1: float,
    width: float = 2.0,
    num_steps: int = 12,
):
    """True walkable staircase ascending from (z0, y0) to (z1, y1) with side handrails."""
    dz = (z1 - z0) / float(num_steps)
    dy = (y1 - y0) / float(num_steps)
    for i in range(num_steps):
        sz = z0 + (i + 0.5) * dz
        sy = y0 + (i + 1) * dy
        # Individual step block (clean underside thickness 0.32m so space below stays open)
        b.add_box(mat, cx, sy - 0.16, sz, width, 0.32, abs(dz) + 0.04, 0.4)
    # Twin side stringer beams & tubular steel handrails
    for sx in (-width * 0.5 - 0.05, width * 0.5 + 0.05):
        add_beam(b, mat, (cx + sx, y0, z0), (cx + sx, y1 - 0.15, z1), 0.12, 0.28)
        add_beam(b, rail_mat, (cx + sx, y0 + 0.96, z0), (cx + sx, y1 + 0.96, z1), 0.055, 0.055)
        for frac in (0.0, 0.33, 0.66, 1.0):
            pz = z0 + (z1 - z0) * frac
            py = y0 + (y1 - y0) * frac
            add_cyl(b, rail_mat, cx + sx, py, pz, 0.028, 0.028, 0.96, 8)


# ---------------------------------------------------------------------------
# 1. Machipisa Shopping & Market Hall (Highfield — Walkable Hall + Office/Storage)
# ---------------------------------------------------------------------------

def build_machipisa_market_hall(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material("sandstone_paving", make_sandstone_paving_material(512))
    b.register_custom_material("light_concrete", make_light_concrete_material(512))
    b.register_custom_material("light_granite", make_light_granite_material(512))
    b.register_custom_material("sunlit_brick", make_sunlit_brick_material(512))
    b.register_custom_material("bright_corrugated", make_bright_corrugated_material(512))
    b.register_custom_material("ceramic_tile", make_ceramic_tile_material((0.90, 0.87, 0.81), seed=601))
    b.register_custom_material("market_teal", make_painted_steel_material((0.12, 0.42, 0.46), seed=401))
    b.register_custom_material("plaster_sunlit", make_plaster_wall_material((0.92, 0.87, 0.77), seed=402))
    b.register_custom_material("tarp_red", make_canvas_tarp_material((0.76, 0.22, 0.16), seed=403))
    b.register_custom_material("tarp_ochre", make_canvas_tarp_material((0.86, 0.60, 0.14), seed=404))
    b.register_custom_material("tarp_blue", make_canvas_tarp_material((0.18, 0.42, 0.70), seed=405))
    b.register_custom_material("tarp_green", make_canvas_tarp_material((0.16, 0.52, 0.28), seed=406))
    b.register_custom_material("sign_machipisa", make_bold_sign_material("MACHIPISA", bg_rgb=(20, 56, 62), fg_rgb=(250, 220, 108)))
    b.register_custom_material("sign_office", make_bold_sign_material("MARKET OFFICE", bg_rgb=(28, 48, 38), fg_rgb=(250, 232, 162)))
    b.register_custom_material("sign_storage", make_bold_sign_material("STORAGE", bg_rgb=(54, 42, 28), fg_rgb=(250, 232, 162)))

    # 1. Bright Sunlit Sandstone Forecourt (36m x 24m, NO black slab!)
    b.add_box("sandstone_paving", 0.0, 0.07, 1.0, 36.0, 0.14, 24.0, 0.25)
    b.add_box("light_granite", 0.0, 0.10, 12.9, 36.0, 0.20, 0.28, 0.35)
    # Market Hall smooth tiled interior floor slab (y = 0.0 to 0.22, gentle 8cm curb step)
    y0 = 0.22
    b.add_box("ceramic_tile", 0.0, 0.11, -1.6, 28.6, 0.22, 15.6, 0.45)

    # 2. Hollow Walkable Market Hall Perimeter Walls (28m x 14m, z = -9.0 to +5.0, eave = 6.2m)
    hall_w = 28.0
    z_back = -9.0
    z_front = 5.0
    z_mid = (z_back + z_front) * 0.5
    wall_h = 5.95
    eave_y = y0 + wall_h

    # Front Hall Facade (z = +5.0) — 5 WIDE OPEN WALK-THROUGH PORTALS (3.4m wide x 3.4m tall, ZERO blocking walls!)
    for px in [-13.4, -7.6, -2.6, 2.6, 7.6, 13.4]:
        b.add_box("sunlit_brick", px, y0 + wall_h * 0.5, z_front, 1.25, wall_h, 0.44, 0.35)
        b.add_box("light_granite", px, y0 + 0.45, z_front + 0.04, 1.38, 0.90, 0.52, 0.4)
    # Upper spandrel wall above the 3.4m open portals
    b.add_box("sunlit_brick", 0.0, y0 + 4.70, z_front, hall_w, 2.50, 0.44, 0.35)
    b.add_box("light_concrete", 0.0, y0 + 3.48, z_front + 0.06, hall_w + 0.3, 0.26, 0.56, 0.35)
    for px in [-10.5, -5.1, 0.0, 5.1, 10.5]:
        b.add_box("light_granite", px, y0 + 3.62, z_front + 0.24, 0.42, 0.40, 0.20, 0.4)

    # Rear Hall Wall (z = -9.0) — Open central 3.6m x 3.2m rear walk-through exit + high glazed windows
    add_wall_x_with_door(b, "sunlit_brick", -14.0, 14.0, y0, z_back, wall_h, 0.40, door_cx=0.0, door_w=3.6, door_h=3.2)
    for px in np.linspace(-13.6, 13.6, 8):
        b.add_box("light_concrete", float(px), y0 + wall_h * 0.5, z_back - 0.22, 0.46, wall_h, 0.32, 0.35)

    # East & West Side Walls (x = +-14.0) — Open 2.8m x 3.0m side pedestrian entrances + high clerestory windows
    for sx in (-14.0, 14.0):
        add_wall_z_with_door(b, "sunlit_brick", z_back, z_front, y0, sx, wall_h, 0.40, door_cz=0.5, door_w=2.8, door_h=3.0)
        for wz in np.linspace(z_back + 1.0, z_front - 1.0, 5):
            b.add_box("light_concrete", sx + (0.22 if sx > 0 else -0.22), y0 + wall_h * 0.5, float(wz), 0.32, wall_h, 0.44, 0.35)
        for wz in (-6.5, -3.5, 3.2):
            b.add_box("curtain_glass_blue", sx + (0.20 if sx > 0 else -0.20), y0 + 4.35, wz, 0.10, 1.45, 2.0, 0.4)
            b.add_box("light_concrete", sx + (0.24 if sx > 0 else -0.24), y0 + 3.56, wz, 0.18, 0.14, 2.2, 0.4)

    # 3. ENTERABLE Brick Market Office & Storage Room (NW Interior Corner: x=-13.6..-4.8, z=-8.6..-3.0, h=3.4m)
    room_h = 3.4
    # Room ceiling slab (leaves room completely hollow from y0 to y0+3.4!)
    b.add_box("light_concrete", -9.2, y0 + room_h + 0.10, -5.8, 8.9, 0.20, 5.7, 0.35)
    # Front wall of Market Office & Storage Room (z = -3.0) with TWO wide 2.0m x 2.5m OPEN doorways
    # Office section: x = -13.6 to -9.2 (door at x=-11.4), Storage section: x = -9.2 to -4.8 (door at x=-7.0)
    add_wall_x_with_door(b, "sunlit_brick", -13.6, -9.2, y0, -3.0, room_h, 0.28, door_cx=-11.4, door_w=2.0, door_h=2.55)
    add_wall_x_with_door(b, "sunlit_brick", -9.2, -4.8, y0, -3.0, room_h, 0.28, door_cx=-7.0, door_w=2.0, door_h=2.55)
    # Divider wall between Office & Storage (x = -9.2) with internal open connecting doorway (1.5m x 2.45m)
    add_wall_z_with_door(b, "plaster_sunlit", -8.6, -3.0, y0, -9.2, room_h, 0.24, door_cz=-5.8, door_w=1.5, door_h=2.45)
    # East exterior wall of Storage Room (x = -4.8) facing the central market aisle
    b.add_box("sunlit_brick", -4.8, y0 + room_h * 0.5, -5.8, 0.28, room_h, 5.6, 0.35)

    # Room Signage above the 2.55m open doorways
    b.add_quad("sign_office", (-12.5, y0 + 2.75, -2.84), (-10.3, y0 + 2.75, -2.84),
               (-10.3, y0 + 3.25, -2.84), (-12.5, y0 + 3.25, -2.84), stretch_uv=True)
    b.add_quad("sign_storage", (-8.1, y0 + 2.75, -2.84), (-5.9, y0 + 2.75, -2.84),
               (-5.9, y0 + 3.25, -2.84), (-8.1, y0 + 3.25, -2.84), stretch_uv=True)

    # Interior Market Office Furnishings (counter, desk, wall shelves — wide walkable center!)
    b.add_box("warm_wood", -11.4, y0 + 0.52, -7.2, 2.8, 1.04, 0.72, 0.5)
    b.add_box("light_granite", -11.4, y0 + 1.06, -7.2, 2.9, 0.06, 0.80, 0.5)
    b.add_box("warm_wood", -13.1, y0 + 1.15, -5.8, 0.45, 2.1, 2.6, 0.5)
    for sy in (0.6, 1.2, 1.8):
        b.add_box("light_concrete", -13.0, y0 + sy, -5.8, 0.48, 0.06, 2.5, 0.5)

    # Interior Storage Room Furnishings (wooden racking & stacked produce crates along back/east wall)
    for cz in (-7.9, -6.7, -5.5):
        b.add_box("warm_wood", -5.55, y0 + 0.35, cz, 0.85, 0.70, 0.85, 0.7)
        b.add_box("tarp_ochre", -5.55, y0 + 0.85, cz, 0.72, 0.32, 0.72, 0.7)
    b.add_box("warm_wood", -7.0, y0 + 0.40, -8.0, 2.6, 0.80, 0.75, 0.6)
    b.add_box("tarp_red", -7.4, y0 + 0.96, -8.0, 0.75, 0.32, 0.62, 0.7)
    b.add_box("tarp_green", -6.4, y0 + 0.96, -8.0, 0.75, 0.32, 0.62, 0.7)

    # 4. Walkable Interior Market Hall Aisles + Colorful Wooden Vendor Stalls (East & South Interior)
    tarps = ["tarp_red", "tarp_ochre", "tarp_blue", "tarp_green"]
    # Interior east-wing vendor stalls (leaving 4.2m central aisle x = -2.2 to +2.2 completely open!)
    for idx, sx in enumerate([4.8, 8.8, 12.2]):
        add_vendor_stall(b, sx, y0, -6.2, w=2.8, d=1.55, awning_mat=tarps[idx % 4], facing_pos_z=True, with_awning=False)
        add_vendor_stall(b, sx, y0, -1.8, w=2.8, d=1.55, awning_mat=tarps[(idx + 2) % 4], facing_pos_z=False, with_awning=False)
    # Interior west-south stalls (south of the office/storage room, leaving wide 3.0m cross-aisle)
    for idx, sx in enumerate([-10.8, -6.6]):
        add_vendor_stall(b, sx, y0, 1.8, w=2.8, d=1.55, awning_mat=tarps[(idx + 1) % 4], facing_pos_z=False, with_awning=False)
    for idx, sx in enumerate([5.0, 9.2]):
        add_vendor_stall(b, sx, y0, 2.0, w=2.8, d=1.55, awning_mat=tarps[(idx + 3) % 4], facing_pos_z=False, with_awning=False)

    # 5. Grand Front Colonnade Entrance (z = +5.0 to +8.0, 9 brick columns + central MACHIPISA portico)
    col_z = 8.0
    col_xs = [float(x) for x in np.linspace(-13.4, 13.4, 9)]
    col_h = 4.45
    for idx, cx in enumerate(col_xs):
        b.add_box("light_granite", cx, y0 + 0.42, col_z, 0.82, 0.84, 0.82, 0.4)
        b.add_box("sunlit_brick", cx, y0 + 2.42, col_z, 0.62, 3.20, 0.62, 0.38)
        b.add_box("light_concrete", cx, y0 + col_h - 0.14, col_z, 0.84, 0.26, 0.84, 0.4)
        b.add_box("light_concrete", cx, y0 + col_h + 0.08, (z_front + col_z) * 0.5, 0.36, 0.32, col_z - z_front, 0.35)
        add_cyl(b, "brushed_steel", cx + 0.34, y0, col_z, 0.04, 0.04, col_h, 8)
        if idx < len(col_xs) - 1:
            mid_x = (cx + col_xs[idx + 1]) * 0.5
            add_cyl(b, "dark_bronze_metal", mid_x, y0 + col_h - 0.55, (z_front + col_z) * 0.5, 0.025, 0.025, 0.55, 8)
            add_cyl(b, "curtain_glass_gold", mid_x, y0 + col_h - 0.72, (z_front + col_z) * 0.5, 0.14, 0.16, 0.22, 10)

    b.add_box("light_concrete", 0.0, y0 + col_h + 0.16, col_z, 28.2, 0.42, 0.72, 0.3)
    b.add_box("market_teal", 0.0, y0 + col_h + 0.42, col_z + 0.36, 28.4, 0.24, 0.12, 0.4)
    add_sloped_slab(b, "bright_corrugated", -14.2, 14.2, z_front, col_z + 0.55, y0 + col_h + 1.05, y0 + col_h + 0.45, thickness=0.10, uv_scale=0.35)
    add_corrugated_ribs(b, "bright_corrugated", -14.0, 14.0, z_front + 0.05, col_z + 0.52, y0 + col_h + 1.06, y0 + col_h + 0.46, rib_spacing=0.52)

    # Central Raised Entrance Pediment & Bold MACHIPISA Signboard
    b.add_box("sunlit_brick", 0.0, y0 + col_h + 1.28, col_z + 0.05, 9.6, 1.85, 0.56, 0.35)
    b.add_box("light_concrete", 0.0, y0 + col_h + 2.28, col_z + 0.08, 10.1, 0.24, 0.68, 0.35)
    b.add_box("dark_bronze_metal", 0.0, y0 + col_h + 1.24, col_z + 0.38, 8.2, 1.32, 0.14, 0.4)
    b.add_quad("sign_machipisa", (-3.95, y0 + col_h + 0.66, col_z + 0.48), (3.95, y0 + col_h + 0.66, col_z + 0.48),
               (3.95, y0 + col_h + 1.82, col_z + 0.48), (-3.95, y0 + col_h + 1.82, col_z + 0.48), stretch_uv=True)

    # 6. Clerestory Corrugated Roof System (Steel Trusses + Glazed Monitor)
    cl_half_d = 2.7
    y_cl_base = 8.05
    y_cl_eave = 9.45
    y_cl_ridge = 10.65

    for tx in np.linspace(-13.6, 13.6, 7):
        tx = float(tx)
        add_beam(b, "market_teal", (tx, eave_y, z_back - 0.5), (tx, y_cl_base, z_mid - cl_half_d), 0.16, 0.18)
        add_beam(b, "market_teal", (tx, eave_y, z_front + 0.5), (tx, y_cl_base, z_mid + cl_half_d), 0.16, 0.18)
        add_beam(b, "market_teal", (tx, eave_y, z_back), (tx, eave_y, z_front), 0.14, 0.14)
        add_beam(b, "market_teal", (tx, y_cl_base, z_mid - cl_half_d), (tx, y_cl_eave, z_mid - cl_half_d), 0.14, 0.14)
        add_beam(b, "market_teal", (tx, y_cl_base, z_mid + cl_half_d), (tx, y_cl_eave, z_mid + cl_half_d), 0.14, 0.14)
        add_beam(b, "market_teal", (tx, y_cl_eave, z_mid - cl_half_d - 0.3), (tx, y_cl_ridge, z_mid), 0.14, 0.16)
        add_beam(b, "market_teal", (tx, y_cl_eave, z_mid + cl_half_d + 0.3), (tx, y_cl_ridge, z_mid), 0.14, 0.16)
        add_beam(b, "market_teal", (tx, y_cl_eave, z_mid - cl_half_d), (tx, y_cl_eave, z_mid + cl_half_d), 0.12, 0.12)
        add_beam(b, "market_teal", (tx, y_cl_eave, z_mid), (tx, y_cl_ridge, z_mid), 0.10, 0.10)

    add_sloped_slab(b, "bright_corrugated", -14.6, 14.6, z_back - 0.6, z_mid - cl_half_d, eave_y + 0.12, y_cl_base + 0.12, thickness=0.10, uv_scale=0.3)
    add_sloped_slab(b, "bright_corrugated", -14.6, 14.6, z_mid + cl_half_d, z_front + 0.6, y_cl_base + 0.12, eave_y + 0.12, thickness=0.10, uv_scale=0.3)
    add_corrugated_ribs(b, "bright_corrugated", -14.4, 14.4, z_back - 0.55, z_mid - cl_half_d, eave_y + 0.13, y_cl_base + 0.13, rib_spacing=0.52)
    add_corrugated_ribs(b, "bright_corrugated", -14.4, 14.4, z_mid + cl_half_d, z_front + 0.55, y_cl_base + 0.13, eave_y + 0.13, rib_spacing=0.52)

    for sz in (z_mid - cl_half_d, z_mid + cl_half_d):
        b.add_box("curtain_glass_blue", 0.0, (y_cl_base + y_cl_eave) * 0.5, sz, 27.6, y_cl_eave - y_cl_base - 0.10, 0.10, 0.4)
        for mx in np.linspace(-13.6, 13.6, 19):
            b.add_box("dark_bronze_metal", float(mx), (y_cl_base + y_cl_eave) * 0.5, sz, 0.08, y_cl_eave - y_cl_base, 0.16, 0.5)
    for ex in (-14.0, 14.0):
        b.add_box("plaster_sunlit", ex, (y_cl_base + y_cl_eave) * 0.5, z_mid, 0.28, y_cl_eave - y_cl_base, cl_half_d * 2.0, 0.35)
        b.add_tri("plaster_sunlit", (ex, y_cl_eave, z_mid - cl_half_d), (ex, y_cl_eave, z_mid + cl_half_d), (ex, y_cl_ridge, z_mid), 0.35)

    add_sloped_slab(b, "bright_corrugated", -14.6, 14.6, z_mid - cl_half_d - 0.45, z_mid, y_cl_eave + 0.08, y_cl_ridge + 0.08, thickness=0.09, uv_scale=0.35)
    add_sloped_slab(b, "bright_corrugated", -14.6, 14.6, z_mid, z_mid + cl_half_d + 0.45, y_cl_ridge + 0.08, y_cl_eave + 0.08, thickness=0.09, uv_scale=0.35)
    add_corrugated_ribs(b, "bright_corrugated", -14.4, 14.4, z_mid - cl_half_d - 0.40, z_mid, y_cl_eave + 0.09, y_cl_ridge + 0.09, rib_spacing=0.52)
    add_corrugated_ribs(b, "bright_corrugated", -14.4, 14.4, z_mid, z_mid + cl_half_d + 0.40, y_cl_ridge + 0.09, y_cl_eave + 0.09, rib_spacing=0.52)
    b.add_box("brushed_steel", 0.0, y_cl_ridge + 0.16, z_mid, 29.4, 0.16, 0.32, 0.4)

    for vx in (-10.0, -5.0, 0.0, 5.0, 10.0):
        add_cyl(b, "brushed_steel", vx, y_cl_ridge + 0.16, z_mid, 0.24, 0.24, 0.35, 12)
        add_cyl(b, "brushed_steel", vx, y_cl_ridge + 0.51, z_mid, 0.34, 0.26, 0.32, 12)

    # 7. Exterior Forecourt Vendor Stalls (flanking wide central plaza approach)
    for idx, sx in enumerate([-12.8, -8.8, 8.8, 12.8]):
        add_vendor_stall(b, sx, 0.14, 10.2, w=3.0, d=1.7, awning_mat=tarps[idx % 4], facing_pos_z=True, with_awning=True)

    # 8. Streetlamps, Benches, Bollards & Jacaranda Planters
    for lx in (-16.2, -10.8, -4.2, 4.2, 10.8, 16.2):
        add_streetlamp_clean(b, lx, 0.14, 11.8, height=5.0)
    for bx in (-4.8, 4.8):
        b.add_bench(bx, 0.14, 9.8, rot_90=False)
    for bx in np.linspace(-15.5, 15.5, 14):
        if abs(bx) > 2.4:
            add_bollard(b, float(bx), 0.14, 12.3)
    for sx in (-16.0, 16.0):
        b.add_box("sunlit_brick", sx, 0.46, 7.6, 2.3, 0.64, 2.3, 0.4)
        add_jacaranda_clean(b, sx, 0.72, 7.6, scale=0.80)

    out_path = os.path.join(HIGHFIELD_OUT, "machipisa_market_hall.glb")
    return b.export_glb(out_path, "Machipisa_Market_Hall", mat_lib), out_path


# ---------------------------------------------------------------------------
# 2. Kilwinning Shopping / Market Canopy (Hatfield — Walk-Through + Corner Shops)
# ---------------------------------------------------------------------------

def build_kilwinning_market_canopy(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material("sandstone_paving", make_sandstone_paving_material(512))
    b.register_custom_material("light_concrete", make_light_concrete_material(512))
    b.register_custom_material("light_granite", make_light_granite_material(512))
    b.register_custom_material("sunlit_brick", make_sunlit_brick_material(512))
    b.register_custom_material("bright_corrugated", make_bright_corrugated_material(512))
    b.register_custom_material("ceramic_tile", make_ceramic_tile_material((0.92, 0.90, 0.85), seed=602))
    b.register_custom_material("butchery_tile", make_ceramic_tile_material((0.94, 0.96, 0.97), seed=603))
    b.register_custom_material("painted_green", make_painted_steel_material((0.12, 0.40, 0.26), seed=201))
    b.register_custom_material("plaster_cream", make_plaster_wall_material((0.93, 0.89, 0.80), seed=202))
    b.register_custom_material("tarp_red", make_canvas_tarp_material((0.76, 0.22, 0.16), seed=203))
    b.register_custom_material("tarp_blue", make_canvas_tarp_material((0.18, 0.42, 0.70), seed=204))
    b.register_custom_material("tarp_ochre", make_canvas_tarp_material((0.86, 0.60, 0.14), seed=205))
    b.register_custom_material("tarp_green", make_canvas_tarp_material((0.16, 0.52, 0.28), seed=206))
    b.register_custom_material("sign_kilwinning", make_bold_sign_material("KILWINNING", bg_rgb=(20, 62, 42), fg_rgb=(250, 226, 122)))
    b.register_custom_material("sign_tuckshop", make_bold_sign_material("TUCKSHOP", bg_rgb=(142, 36, 28), fg_rgb=(252, 234, 152)))
    b.register_custom_material("sign_butchery", make_bold_sign_material("BUTCHERY", bg_rgb=(22, 54, 96), fg_rgb=(250, 246, 238)))

    # 1. Bright Sunlit Sandstone Paving Plaza & Walkway (34m x 20m, ZERO black pad!)
    b.add_box("sandstone_paving", 0.0, 0.07, 0.5, 34.0, 0.14, 20.0, 0.25)
    b.add_box("light_granite", 0.0, 0.10, 10.4, 34.0, 0.20, 0.28, 0.35)
    y0 = 0.14
    for gx in np.linspace(-15.5, 15.5, 34):
        b.add_box("brushed_steel", float(gx), 0.145, 5.95, 0.76, 0.02, 0.24, 0.6)

    # 2. Rear Shop Row (z = -8.4 to -3.0, h = 4.6m):
    #    - West Enterable TUCKSHOP room (x = -15.2 to -7.6)
    #    - Center OPEN Walk-Through Arcade (x = -7.6 to +7.6)
    #    - East Enterable BUTCHERY room (x = +7.6 to +15.2)
    shop_h = 4.6
    z_sback = -8.4
    z_sfront = -3.0

    # --- WEST CORNER TUCKSHOP (Walkable Hollow Room, 2.0m x 2.55m Open Doorway) ---
    b.add_box("ceramic_tile", -11.4, y0 + 0.04, -5.7, 7.6, 0.08, 5.4, 0.5)
    b.add_box("sunlit_brick", -11.4, y0 + shop_h * 0.5, z_sback, 7.6, shop_h, 0.34, 0.35)
    b.add_box("sunlit_brick", -15.2, y0 + shop_h * 0.5, -5.7, 0.34, shop_h, 5.4, 0.35)
    b.add_box("sunlit_brick", -7.6, y0 + shop_h * 0.5, -5.7, 0.34, shop_h, 5.4, 0.35)
    # Front wall of Tuckshop with 2.0m x 2.55m OPEN doorway at x = -9.6 + display window on left
    add_wall_x_with_door(b, "sunlit_brick", -15.2, -7.6, y0, z_sfront, shop_h, 0.34, door_cx=-9.6, door_w=2.0, door_h=2.55)
    # Display window on left side of tuckshop front wall (x = -13.0)
    b.add_box("curtain_glass_blue", -13.0, y0 + 1.85, z_sfront + 0.14, 2.4, 1.55, 0.06, 0.4)
    b.add_box("brushed_steel", -13.0, y0 + 1.85, z_sfront + 0.16, 0.06, 1.60, 0.10, 0.5)
    b.add_box("light_granite", -13.0, y0 + 1.04, z_sfront + 0.18, 2.5, 0.10, 0.20, 0.4)
    # Tuckshop roof slab & signage
    b.add_box("light_concrete", -11.4, y0 + shop_h + 0.10, -5.7, 7.8, 0.20, 5.6, 0.35)
    b.add_box("dark_bronze_metal", -11.4, y0 + 3.65, z_sfront + 0.24, 5.2, 0.86, 0.10, 0.5)
    b.add_quad("sign_tuckshop", (-13.85, y0 + 3.28, z_sfront + 0.31), (-8.95, y0 + 3.28, z_sfront + 0.31),
               (-8.95, y0 + 4.02, z_sfront + 0.31), (-13.85, y0 + 4.02, z_sfront + 0.31), stretch_uv=True)
    # Tuckshop Interior Furnishings (service counter, stocked shelves, fridge)
    b.add_box("warm_wood", -12.4, y0 + 0.52, -6.3, 3.6, 0.96, 0.68, 0.5)
    b.add_box("light_granite", -12.4, y0 + 1.02, -6.3, 3.7, 0.06, 0.76, 0.5)
    b.add_box("warm_wood", -11.8, y0 + 1.25, -7.95, 5.8, 2.3, 0.42, 0.5)
    for sy in (0.7, 1.3, 1.9):
        b.add_box("plaster_cream", -11.8, y0 + sy, -7.85, 5.6, 0.06, 0.44, 0.5)
    for idx, ox in enumerate([-13.8, -12.4, -11.0, -9.6]):
        b.add_box(["tarp_red", "tarp_ochre", "tarp_blue", "tarp_green"][idx], ox, y0 + 1.48, -7.85, 0.9, 0.28, 0.32, 0.7)
        b.add_box(["tarp_blue", "tarp_green", "tarp_red", "tarp_ochre"][idx], ox, y0 + 2.08, -7.85, 0.85, 0.26, 0.30, 0.7)
    # Tuckshop beverage cooler & stacked crates on west wall
    b.add_box("brushed_steel", -14.55, y0 + 1.05, -5.8, 0.78, 2.05, 1.35, 0.5)
    b.add_box("curtain_glass_blue", -14.14, y0 + 1.15, -5.8, 0.06, 1.65, 1.18, 0.5)
    b.add_box("dark_bronze_metal", -11.6, y0 + 1.16, -6.3, 0.42, 0.24, 0.36, 0.6)

    # --- EAST CORNER BUTCHERY (Walkable Hollow Room, 2.0m x 2.55m Open Doorway) ---
    b.add_box("butchery_tile", 11.4, y0 + 0.04, -5.7, 7.6, 0.08, 5.4, 0.5)
    b.add_box("sunlit_brick", 11.4, y0 + shop_h * 0.5, z_sback, 7.6, shop_h, 0.34, 0.35)
    b.add_box("sunlit_brick", 15.2, y0 + shop_h * 0.5, -5.7, 0.34, shop_h, 5.4, 0.35)
    b.add_box("sunlit_brick", 7.6, y0 + shop_h * 0.5, -5.7, 0.34, shop_h, 5.4, 0.35)
    add_wall_x_with_door(b, "sunlit_brick", 7.6, 15.2, y0, z_sfront, shop_h, 0.34, door_cx=9.6, door_w=2.0, door_h=2.55)
    b.add_box("curtain_glass_blue", 13.0, y0 + 1.85, z_sfront + 0.14, 2.4, 1.55, 0.06, 0.4)
    b.add_box("brushed_steel", 13.0, y0 + 1.85, z_sfront + 0.16, 0.06, 1.60, 0.10, 0.5)
    b.add_box("light_granite", 13.0, y0 + 1.04, z_sfront + 0.18, 2.5, 0.10, 0.20, 0.4)
    b.add_box("light_concrete", 11.4, y0 + shop_h + 0.10, -5.7, 7.8, 0.20, 5.6, 0.35)
    b.add_box("dark_bronze_metal", 11.4, y0 + 3.65, z_sfront + 0.24, 5.2, 0.86, 0.10, 0.5)
    b.add_quad("sign_butchery", (8.95, y0 + 3.28, z_sfront + 0.31), (13.85, y0 + 3.28, z_sfront + 0.31),
               (13.85, y0 + 4.02, z_sfront + 0.31), (8.95, y0 + 4.02, z_sfront + 0.31), stretch_uv=True)
    # Butchery Interior Furnishings (stainless refrigerated glass counter, rear butcher block, wall tile)
    b.add_box("brushed_steel", 12.2, y0 + 0.48, -6.1, 3.8, 0.88, 0.84, 0.5)
    b.add_box("curtain_glass_blue", 12.2, y0 + 1.12, -5.8, 3.7, 0.46, 0.60, 0.5)
    b.add_box("warm_wood", 12.2, y0 + 0.48, -7.75, 4.4, 0.90, 0.72, 0.5)
    b.add_box("butchery_tile", 11.4, y0 + 1.4, -8.18, 7.1, 2.6, 0.08, 0.5)
    # Butchery cold-room cabinet & overhead steel rail
    b.add_box("brushed_steel", 14.45, y0 + 1.10, -5.6, 0.85, 2.15, 1.50, 0.5)
    b.add_box("dark_bronze_metal", 12.2, y0 + 2.35, -7.4, 4.2, 0.06, 0.06, 0.5)

    # --- CENTER OPEN WALK-THROUGH ARCADE (x = -7.6 to +7.6, z = -8.4 to -3.0) ---
    # Open piers & overhead canopy slab so players walk right through the center!
    for px in (-3.8, 3.8):
        b.add_box("sunlit_brick", px, y0 + shop_h * 0.5, z_sfront, 0.62, shop_h, 0.62, 0.38)
        b.add_box("sunlit_brick", px, y0 + shop_h * 0.5, z_sback, 0.62, shop_h, 0.62, 0.38)
    b.add_box("light_concrete", 0.0, y0 + shop_h + 0.10, -5.7, 15.2, 0.22, 5.6, 0.35)
    b.add_box("light_concrete", 0.0, y0 + 4.15, z_sfront, 15.2, 0.85, 0.38, 0.35)
    # Central raised parapet pediment with KILWINNING signboard
    b.add_box("sunlit_brick", 0.0, y0 + 5.45, z_sfront, 8.6, 1.35, 0.44, 0.35)
    b.add_box("light_concrete", 0.0, y0 + 6.18, z_sfront, 9.0, 0.18, 0.54, 0.35)
    b.add_box("dark_bronze_metal", 0.0, y0 + 5.45, z_sfront + 0.25, 7.6, 1.12, 0.10, 0.5)
    b.add_quad("sign_kilwinning", (-3.65, y0 + 4.95, z_sfront + 0.32), (3.65, y0 + 4.95, z_sfront + 0.32),
               (3.65, y0 + 5.95, z_sfront + 0.32), (-3.65, y0 + 5.95, z_sfront + 0.32), stretch_uv=True)

    # 3. Brick Piers & Steel-Truss Pitched Corrugated Canopy (z = -2.8 to +5.4)
    pier_xs = [float(x) for x in np.linspace(-14.4, 14.4, 7)]
    z_rear = -2.75
    z_front = 5.25
    eave_y = 4.45
    ridge_y = 6.25
    z_mid = (z_rear + z_front) * 0.5

    for idx, px in enumerate(pier_xs):
        b.add_box("light_granite", px, y0 + 0.44, z_front, 0.72, 0.88, 0.72, 0.4)
        b.add_box("sunlit_brick", px, y0 + 2.42, z_front, 0.56, 3.10, 0.56, 0.38)
        b.add_box("light_concrete", px, eave_y - 0.16, z_front, 0.74, 0.24, 0.74, 0.4)
        b.add_box("dark_bronze_metal", px, eave_y, z_front, 0.46, 0.10, 0.46, 0.5)
        add_cyl(b, "brushed_steel", px + 0.33, y0, z_front, 0.042, 0.042, eave_y - y0, 8)

        # Triangular Steel Truss spanning z_rear -> z_front
        add_beam(b, "painted_green", (px, eave_y + 0.10, z_rear), (px, eave_y + 0.10, z_front), 0.16, 0.18)
        add_beam(b, "painted_green", (px, eave_y + 0.10, z_rear - 0.35), (px, ridge_y, z_mid), 0.16, 0.18)
        add_beam(b, "painted_green", (px, eave_y + 0.10, z_front + 0.45), (px, ridge_y, z_mid), 0.16, 0.18)
        add_beam(b, "painted_green", (px, eave_y + 0.10, z_mid), (px, ridge_y, z_mid), 0.12, 0.12)
        for sign in (-1.0, 1.0):
            z_q = z_mid + sign * (z_front - z_mid) * 0.5
            y_q = eave_y + 0.10 + (ridge_y - (eave_y + 0.10)) * 0.5
            add_beam(b, "painted_green", (px, eave_y + 0.10, z_q), (px, y_q, z_q), 0.09, 0.09)
            add_beam(b, "painted_green", (px, eave_y + 0.10, z_mid), (px, y_q, z_q), 0.09, 0.09)
        for dx in (-0.95, 0.95):
            if -14.8 <= px + dx <= 14.8:
                add_beam(b, "painted_green", (px, eave_y - 0.95, z_front), (px + dx, eave_y + 0.06, z_front), 0.10, 0.10)

        if idx < len(pier_xs) - 1:
            px2 = pier_xs[idx + 1]
            add_beam(b, "brushed_steel", (px, eave_y + 0.12, z_mid), (px2, eave_y + 0.12, z_front - 0.8), 0.055, 0.055)
            add_beam(b, "brushed_steel", (px2, eave_y + 0.12, z_mid), (px, eave_y + 0.12, z_front - 0.8), 0.055, 0.055)
            mid_x = (px + px2) * 0.5
            add_cyl(b, "dark_bronze_metal", mid_x, eave_y - 0.45, z_mid, 0.025, 0.025, 0.55, 8)
            add_cyl(b, "dark_bronze_metal", mid_x, eave_y - 0.55, z_mid, 0.25, 0.08, 0.14, 12)
            add_cyl(b, "curtain_glass_gold", mid_x, eave_y - 0.65, z_mid, 0.11, 0.11, 0.12, 10)

    b.add_box("painted_green", 0.0, eave_y + 0.08, z_front, 30.6, 0.22, 0.18, 0.4)
    b.add_box("painted_green", 0.0, ridge_y - 0.06, z_mid, 30.8, 0.22, 0.18, 0.4)
    for frac in (0.25, 0.50, 0.75):
        yp = eave_y + 0.14 + (ridge_y - (eave_y + 0.10)) * frac
        zf = z_front - (z_front - z_mid) * frac
        zr = z_rear + (z_mid - z_rear) * frac
        b.add_box("brushed_steel", 0.0, yp, zf, 30.6, 0.10, 0.10, 0.5)
        b.add_box("brushed_steel", 0.0, yp, zr, 30.6, 0.10, 0.10, 0.5)

    add_sloped_slab(b, "bright_corrugated", -15.5, 15.5, z_mid, z_front + 0.65, ridge_y + 0.14, eave_y + 0.18, thickness=0.10, uv_scale=0.32)
    add_sloped_slab(b, "bright_corrugated", -15.5, 15.5, z_rear - 0.55, z_mid, eave_y + 0.18, ridge_y + 0.14, thickness=0.10, uv_scale=0.32)
    add_corrugated_ribs(b, "bright_corrugated", -15.3, 15.3, z_mid, z_front + 0.62, ridge_y + 0.15, eave_y + 0.19, rib_spacing=0.28)
    add_corrugated_ribs(b, "bright_corrugated", -15.3, 15.3, z_rear - 0.52, z_mid, eave_y + 0.19, ridge_y + 0.15, rib_spacing=0.28)
    b.add_box("brushed_steel", 0.0, ridge_y + 0.20, z_mid, 31.1, 0.16, 0.34, 0.4)
    b.add_box("painted_green", 0.0, eave_y + 0.16, z_front + 0.68, 31.1, 0.30, 0.10, 0.4)

    # Prominent Front Canopy KILWINNING Signboard
    b.add_box("dark_bronze_metal", 0.0, eave_y + 0.62, z_front + 0.74, 8.2, 1.18, 0.14, 0.5)
    b.add_quad("sign_kilwinning", (-3.95, eave_y + 0.10, z_front + 0.83), (3.95, eave_y + 0.10, z_front + 0.83),
               (3.95, eave_y + 1.14, z_front + 0.83), (-3.95, eave_y + 1.14, z_front + 0.83), stretch_uv=True)

    # 4. Colorful Vendor Stalls arranged with WIDE open walk-through bays (central 5.0m aisle + side aisles!)
    tarp_cycle = ["tarp_red", "tarp_ochre", "tarp_blue", "tarp_green"]
    for idx, sx in enumerate([-12.4, -7.2, 7.2, 12.4]):
        add_vendor_stall(b, sx, y0, 2.5, w=3.0, d=1.7, awning_mat=tarp_cycle[idx % 4], facing_pos_z=True, with_awning=True)
    for idx, sx in enumerate([-12.4, -5.4, 5.4, 12.4]):
        add_vendor_stall(b, sx, y0, -0.6, w=2.8, d=1.55, awning_mat=tarp_cycle[(idx + 2) % 4], facing_pos_z=False, with_awning=False)

    # 5. Streetlamps, Benches, Bollards & Flanking Jacaranda Trees
    for lx in (-15.2, -9.2, -3.4, 3.4, 9.2, 15.2):
        add_streetlamp_clean(b, lx, y0, 8.8, height=5.0)
    for bx in (-6.2, 6.2):
        b.add_bench(bx, y0, 7.4, rot_90=False)
    for bx in np.linspace(-14.5, 14.5, 12):
        if abs(bx) > 2.6:
            add_bollard(b, float(bx), y0, 9.6)
    for sx in (-15.8, 15.8):
        b.add_box("sunlit_brick", sx, 0.46, 5.0, 2.2, 0.64, 2.2, 0.4)
        add_jacaranda_clean(b, sx, 0.72, 5.0, scale=0.78)

    out_path = os.path.join(HATFIELD_OUT, "kilwinning_market_canopy.glb")
    return b.export_glb(out_path, "Kilwinning_Market_Canopy", mat_lib), out_path


# ---------------------------------------------------------------------------
# 3. Historic Gwanzura Stadium Grandstand (Highfield — Emerald Pitch + Hollow Concourse + Rooms + Stairs)
# ---------------------------------------------------------------------------

def build_gwanzura_stadium_grandstand(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material("sandstone_paving", make_sandstone_paving_material(512))
    b.register_custom_material("light_concrete", make_light_concrete_material(512))
    b.register_custom_material("light_granite", make_light_granite_material(512))
    b.register_custom_material("sunlit_brick", make_sunlit_brick_material(512))
    b.register_custom_material("bright_corrugated", make_bright_corrugated_material(512))
    b.register_custom_material("ceramic_tile", make_ceramic_tile_material((0.91, 0.89, 0.84), seed=604))
    b.register_custom_material("stadium_green", make_painted_steel_material((0.10, 0.42, 0.22), seed=301))
    b.register_custom_material("seat_gold", make_painted_steel_material((0.86, 0.64, 0.14), seed=302))
    b.register_custom_material("seat_red", make_painted_steel_material((0.74, 0.18, 0.15), seed=303))
    b.register_custom_material("emerald_pitch", make_emerald_pitch_material(512))
    b.register_custom_material("chalk_white", make_chalk_white_material(128))
    b.register_custom_material("floodlight_lens", make_floodlight_lens_material(256))
    b.register_custom_material("plaster_light", make_plaster_wall_material((0.92, 0.90, 0.85), seed=304))
    b.register_custom_material("sign_gwanzura", make_bold_sign_material("GWANZURA STADIUM", bg_rgb=(16, 54, 28), fg_rgb=(250, 218, 92), border_rgb=(218, 48, 42)))
    b.register_custom_material("sign_tickets", make_bold_sign_material("TICKETS", bg_rgb=(24, 52, 86), fg_rgb=(250, 232, 138)))
    b.register_custom_material("sign_changing", make_bold_sign_material("CHANGING ROOM", bg_rgb=(18, 56, 34), fg_rgb=(250, 232, 138)))

    # 1. Bright Emerald Lined Football Pitch (front) + Light Sandstone Concourse & Rear Apron (ZERO black pad!)
    b.add_box("emerald_pitch", 0.0, 0.06, 12.2, 44.0, 0.12, 10.4, 0.20)
    # Crisp white football pitch markings (touchline, halfway line, center circle arc, penalty box edge)
    b.add_box("chalk_white", 0.0, 0.125, 8.2, 42.4, 0.016, 0.16, 0.5)   # Touchline
    b.add_box("chalk_white", 0.0, 0.125, 12.8, 0.16, 0.016, 9.2, 0.5)   # Halfway line
    b.add_box("chalk_white", -14.0, 0.125, 11.4, 0.16, 0.016, 6.4, 0.5) # West 18-yd box side
    b.add_box("chalk_white", 14.0, 0.125, 11.4, 0.16, 0.016, 6.4, 0.5)  # East 18-yd box side
    b.add_box("chalk_white", -17.5, 0.125, 14.6, 7.2, 0.016, 0.16, 0.5)
    b.add_box("chalk_white", 17.5, 0.125, 14.6, 7.2, 0.016, 0.16, 0.5)
    # Center circle arc on pitch
    for i in range(18):
        a0 = math.pi * i / 18.0
        a1 = math.pi * (i + 1) / 18.0
        r_c = 4.2
        add_beam(b, "chalk_white", (r_c * math.cos(a0), 0.128, 17.0 - r_c * math.sin(a0)),
                 (r_c * math.cos(a1), 0.128, 17.0 - r_c * math.sin(a1)), 0.14, 0.016)

    # Light sunlit sandstone concourse slab under stand & rear plaza (y0 = 0.16m)
    y0 = 0.16
    b.add_box("sandstone_paving", 0.0, 0.08, -2.5, 44.0, 0.16, 19.0, 0.25)
    b.add_box("ceramic_tile", 0.0, 0.165, -2.2, 36.2, 0.03, 13.6, 0.45)

    # Pitch-side low concrete perimeter wall & tubular steel crowd barrier
    b.add_box("light_concrete", 0.0, 0.58, 6.95, 36.8, 0.88, 0.26, 0.3)
    b.add_box("stadium_green", 0.0, 1.18, 6.95, 36.8, 0.065, 0.065, 0.5)
    for rx in np.linspace(-18.0, 18.0, 21):
        add_cyl(b, "stadium_green", float(rx), 1.02, 6.95, 0.028, 0.028, 0.34, 8)
    for idx, ax in enumerate(np.linspace(-15.0, 15.0, 7)):
        amat = "stadium_green" if idx % 3 == 0 else ("seat_gold" if idx % 3 == 1 else "seat_red")
        b.add_box(amat, float(ax), 0.56, 7.12, 4.4, 0.72, 0.06, 0.5)

    # 2. HOLLOW WALKABLE GROUND-FLOOR CONCOURSE + RAKER-BEAM TIERED SEATING (12 tiers)
    stand_w = 36.0
    num_tiers = 12
    tier_d = 0.90
    tier_h = 0.48
    z_front = 6.0
    y_tier0 = 0.82

    # Structural concrete columns supporting the tiered seating raker beams (leaving ground floor HOLLOW!)
    raker_xs = [-17.8, -12.0, -7.2, -3.6, 0.0, 3.6, 7.2, 12.0, 17.8]
    for rx in raker_xs:
        # Rear & mid concourse support columns (leaving wide open walkways!)
        b.add_box("light_concrete", rx, y0 + 2.9, -4.6, 0.44, 5.8, 0.44, 0.35)
        b.add_box("light_concrete", rx, y0 + 1.5, 0.2, 0.40, 3.0, 0.40, 0.35)
        # Sloped concrete raker beam under the seating tiers
        add_beam(b, "light_concrete", (rx, y_tier0 - 0.15, z_front), (rx, y_tier0 + num_tiers * tier_h - 0.15, z_front - num_tiers * tier_d), 0.36, 0.48)

    # Thin stepped concrete tier slabs (0.24m thick each — NOT solid to ground, so space underneath is 100% HOLLOW!)
    aisle_xs = [-12.0, -4.0, 4.0, 12.0]
    aisle_w = 1.4
    seat_segments = [(-17.8, -12.7), (-11.3, -4.7), (-3.3, 3.3), (4.7, 11.3), (12.7, 17.8)]
    seat_mats = ["stadium_green", "seat_gold", "seat_red"]

    for t in range(num_tiers):
        tz = z_front - (t + 0.5) * tier_d
        ty = y_tier0 + t * tier_h
        # Horizontal tread slab + vertical riser slab (hollow underneath!)
        b.add_box("light_concrete", 0.0, ty + tier_h - 0.11, tz, stand_w, 0.22, tier_d + 0.06, 0.25)
        b.add_box("light_concrete", 0.0, ty + tier_h * 0.5, tz + tier_d * 0.46, stand_w, tier_h + 0.08, 0.16, 0.25)

        smat = seat_mats[(t // 4) % 3]
        for x0, x1 in seat_segments:
            seg_w = x1 - x0
            cx = (x0 + x1) * 0.5
            b.add_box(smat, cx, ty + tier_h + 0.22, tz - 0.14, seg_w - 0.12, 0.08, 0.36, 0.5)
            b.add_box(smat, cx, ty + tier_h + 0.44, tz - 0.32, seg_w - 0.12, 0.34, 0.07, 0.5)
            for bx in np.linspace(x0 + 0.35, x1 - 0.35, max(3, int(seg_w / 1.1))):
                b.add_box("dark_bronze_metal", float(bx), ty + tier_h + 0.10, tz - 0.16, 0.055, 0.20, 0.28, 0.5)
        for ax in aisle_xs:
            b.add_box("light_granite", ax, ty + tier_h * 0.25, tz + tier_d * 0.25, aisle_w, tier_h * 0.22, tier_d * 0.5, 0.4)

    z_top_tier = z_front - num_tiers * tier_d  # -4.8
    y_top_tier = y_tier0 + num_tiers * tier_h  # 6.58
    for ax in aisle_xs:
        add_beam(b, "brushed_steel", (ax, y_tier0 + 0.95, z_front - 0.15), (ax, y_top_tier + 0.95, z_top_tier + 0.2), 0.055, 0.055)
        for st in range(0, num_tiers, 2):
            pz = z_front - (st + 0.5) * tier_d
            py = y_tier0 + (st + 1) * tier_h
            add_cyl(b, "brushed_steel", ax, py, pz, 0.028, 0.028, 0.95, 8)

    # Upper concourse walkway slab behind top tier (z = -4.8 to -8.6, leaving ground floor open below!)
    # Open stairwells cut cleanly at x = -5.5 and x = +5.5!
    b.add_box("light_concrete", -12.6, y_top_tier - 0.14, -6.7, 10.8, 0.28, 3.8, 0.3)
    b.add_box("light_concrete", 0.0, y_top_tier - 0.14, -6.7, 8.6, 0.28, 3.8, 0.3)
    b.add_box("light_concrete", 12.6, y_top_tier - 0.14, -6.7, 10.8, 0.28, 3.8, 0.3)

    # 3. WALKABLE STAIRS FROM GROUND-FLOOR CONCOURSE UP TO TIERED SEATING (x = -5.6 and +5.6)
    for sx in (-5.6, 5.6):
        # Lower flight rising from ground concourse (z=-2.2, y=0.16) to mid landing (z=-7.2, y=3.35)
        add_walkable_staircase(b, "light_concrete", "brushed_steel", sx, y0, 3.35, -1.8, -7.2, width=2.2, num_steps=14)
        b.add_box("light_concrete", sx, 3.22, -7.9, 2.4, 0.26, 1.4, 0.35)
        # Upper flight rising from mid landing (z=-7.2, y=3.35) up to upper seating concourse (z=-4.8, y=y_top_tier)
        add_walkable_staircase(b, "light_concrete", "brushed_steel", sx, 3.35, y_top_tier, -7.2, -4.6, width=2.2, num_steps=12)

    # 4. ENTERABLE GROUND-FLOOR TICKET ROOM (West Concourse: x=-17.4..-10.6, z=-8.6..-4.0, h=3.2m)
    rm_h = 3.2
    b.add_box("light_concrete", -14.0, y0 + rm_h + 0.10, -6.3, 7.0, 0.20, 4.7, 0.35)
    b.add_box("sunlit_brick", -17.4, y0 + rm_h * 0.5, -6.3, 0.30, rm_h, 4.6, 0.35)
    b.add_box("sunlit_brick", -10.6, y0 + rm_h * 0.5, -6.3, 0.30, rm_h, 4.6, 0.35)
    # Front wall facing concourse (z = -4.0) with 2.0m x 2.5m OPEN doorway
    add_wall_x_with_door(b, "sunlit_brick", -17.4, -10.6, y0, -4.0, rm_h, 0.28, door_cx=-12.6, door_w=2.0, door_h=2.55)
    b.add_quad("sign_tickets", (-13.6, y0 + 2.72, -3.84), (-11.6, y0 + 2.72, -3.84),
               (-11.6, y0 + 3.16, -3.84), (-13.6, y0 + 3.16, -3.84), stretch_uv=True)
    # Interior Ticket Counter & Booth Window
    b.add_box("warm_wood", -15.2, y0 + 0.52, -6.6, 3.4, 1.04, 0.72, 0.5)
    b.add_box("light_granite", -15.2, y0 + 1.06, -6.6, 3.5, 0.06, 0.80, 0.5)
    b.add_box("curtain_glass_blue", -15.2, y0 + 1.85, -6.6, 3.2, 1.45, 0.06, 0.5)

    # 5. ENTERABLE PLAYERS' CHANGING ROOM (East Concourse: x=+10.6..+17.4, z=-8.6..-4.0, h=3.2m)
    b.add_box("light_concrete", 14.0, y0 + rm_h + 0.10, -6.3, 7.0, 0.20, 4.7, 0.35)
    b.add_box("sunlit_brick", 17.4, y0 + rm_h * 0.5, -6.3, 0.30, rm_h, 4.6, 0.35)
    b.add_box("sunlit_brick", 10.6, y0 + rm_h * 0.5, -6.3, 0.30, rm_h, 4.6, 0.35)
    add_wall_x_with_door(b, "sunlit_brick", 10.6, 17.4, y0, -4.0, rm_h, 0.28, door_cx=12.6, door_w=2.0, door_h=2.55)
    b.add_quad("sign_changing", (11.3, y0 + 2.72, -3.84), (13.9, y0 + 2.72, -3.84),
               (13.9, y0 + 3.16, -3.84), (11.3, y0 + 3.16, -3.84), stretch_uv=True)
    # Changing Room Interior: Team lockers along rear wall + perimeter wooden benches
    for idx, lx in enumerate(np.linspace(11.6, 16.4, 6)):
        b.add_box("stadium_green", float(lx), y0 + 0.98, -8.1, 0.72, 1.96, 0.50, 0.5)
        b.add_box("brushed_steel", float(lx), y0 + 1.05, -7.83, 0.05, 0.28, 0.04, 0.5)
    b.add_box("warm_wood", 14.0, y0 + 0.45, -6.5, 4.8, 0.08, 0.50, 0.5)
    b.add_box("warm_wood", 16.6, y0 + 0.45, -5.6, 0.50, 0.08, 2.6, 0.5)
    for ox in (12.0, 14.0, 16.0):
        b.add_box("dark_bronze_metal", ox, y0 + 0.22, -6.5, 0.08, 0.44, 0.44, 0.5)

    # 6. Brick Rear Facade (z = -8.8, h = 9.4m) with WIDE OPEN CONCOURSE PORTALS!
    rear_h = 9.4
    # Three wide 3.4m x 3.2m open ground-floor portals at x = -8.0, 0.0, +8.0
    b.add_box("sunlit_brick", -14.0, y0 + 1.6, -8.8, 8.6, 3.2, 0.42, 0.32)
    b.add_box("sunlit_brick", -4.0, y0 + 1.6, -8.8, 4.6, 3.2, 0.42, 0.32)
    b.add_box("sunlit_brick", 4.0, y0 + 1.6, -8.8, 4.6, 3.2, 0.42, 0.32)
    b.add_box("sunlit_brick", 14.0, y0 + 1.6, -8.8, 8.6, 3.2, 0.42, 0.32)
    # Upper rear facade above 3.2m concourse portals
    b.add_box("sunlit_brick", 0.0, y0 + 6.3, -8.8, stand_w + 0.6, 6.2, 0.42, 0.32)
    for px in np.linspace(-18.0, 18.0, 10):
        b.add_box("light_concrete", float(px), y0 + rear_h * 0.5, -9.04, 0.54, rear_h, 0.38, 0.32)
    for by in (3.4, 6.6, 9.45):
        b.add_box("light_concrete", 0.0, by, -9.02, stand_w + 0.8, 0.30, 0.36, 0.32)

    # 7. Elevated Press Box / Commentary Suite with Glazing
    pb_w = 14.0
    pb_y0 = y_top_tier + 0.05
    pb_h = 2.65
    pb_z_back = -8.6
    pb_z_front = -4.6
    for sx in (-pb_w * 0.5, pb_w * 0.5):
        b.add_box("plaster_light", sx, pb_y0 + pb_h * 0.5, (pb_z_back + pb_z_front) * 0.5, 0.34, pb_h, 4.0, 0.35)
    b.add_box("light_concrete", 0.0, pb_y0 + pb_h + 0.14, (pb_z_back + pb_z_front) * 0.5 + 0.35, pb_w + 0.8, 0.28, 4.8, 0.3)
    b.add_box("plaster_light", 0.0, pb_y0 + 0.48, pb_z_front, pb_w, 0.96, 0.24, 0.35)
    b.add_box("curtain_glass_blue", 0.0, pb_y0 + 1.72, pb_z_front + 0.04, pb_w - 0.5, 1.52, 0.08, 0.35)
    for mx in np.linspace(-pb_w * 0.5 + 0.25, pb_w * 0.5 - 0.25, 11):
        b.add_box("brushed_steel", float(mx), pb_y0 + 1.72, pb_z_front + 0.08, 0.09, 1.58, 0.14, 0.5)
    b.add_box("warm_wood", 0.0, pb_y0 + 0.92, pb_z_front - 0.45, pb_w - 0.8, 0.08, 0.72, 0.5)

    # 8. Cantilevered Steel Truss Canopy & Bright Corrugated Roof
    truss_xs = [float(x) for x in np.linspace(-17.6, 17.6, 9)]
    z_truss_back = -8.8
    z_truss_front = 5.8
    y_back_bot, y_back_top = 9.55, 11.20
    y_front_bot, y_front_top = 11.40, 12.25

    for idx, tx in enumerate(truss_xs):
        b.add_box("stadium_green", tx, 10.4, z_truss_back, 0.34, 2.1, 0.34, 0.4)
        add_beam(b, "stadium_green", (tx, y_back_top, z_truss_back), (tx, y_front_top, z_truss_front), 0.20, 0.22)
        add_beam(b, "stadium_green", (tx, y_back_bot, z_truss_back), (tx, y_front_bot, z_truss_front), 0.18, 0.20)
        add_beam(b, "stadium_green", (tx, y_back_top, z_truss_back), (tx, 6.8, z_truss_back - 0.2), 0.16, 0.16)
        for j in range(7):
            f0, f1 = j / 7.0, (j + 1) / 7.0
            z0 = z_truss_back + (z_truss_front - z_truss_back) * f0
            z1 = z_truss_back + (z_truss_front - z_truss_back) * f1
            yb0 = y_back_bot + (y_front_bot - y_back_bot) * f0
            yt0 = y_back_top + (y_front_top - y_back_top) * f0
            yt1 = y_back_top + (y_front_top - y_back_top) * f1
            add_beam(b, "stadium_green", (tx, yb0, z0), (tx, yt0, z0), 0.10, 0.10)
            add_beam(b, "stadium_green", (tx, yb0, z0), (tx, yt1, z1), 0.10, 0.10)
        add_beam(b, "stadium_green", (tx, y_front_bot, z_truss_front), (tx, y_front_top, z_truss_front), 0.14, 0.14)

    for frac in np.linspace(0.0, 1.0, 8):
        pz = z_truss_back + (z_truss_front - z_truss_back) * float(frac)
        py = y_back_top + (y_front_top - y_back_top) * float(frac) + 0.10
        b.add_box("brushed_steel", 0.0, py, pz, 36.8, 0.14, 0.12, 0.4)

    add_sloped_slab(b, "bright_corrugated", -18.5, 18.5, z_truss_back - 0.5, z_truss_front + 0.4, y_back_top + 0.24, y_front_top + 0.24, thickness=0.12, uv_scale=0.28)
    add_corrugated_ribs(b, "bright_corrugated", -18.3, 18.3, z_truss_back - 0.45, z_truss_front + 0.35, y_back_top + 0.25, y_front_top + 0.25, rib_spacing=0.55)
    b.add_box("stadium_green", 0.0, y_front_bot + 0.45, z_truss_front + 0.38, 37.1, 1.05, 0.14, 0.35)

    # Bold GWANZURA STADIUM Signboard
    b.add_box("dark_bronze_metal", 0.0, y_front_top + 0.92, z_truss_front + 0.32, 13.4, 1.65, 0.18, 0.4)
    b.add_quad("sign_gwanzura", (-6.5, y_front_top + 0.18, z_truss_front + 0.43), (6.5, y_front_top + 0.18, z_truss_front + 0.43),
               (6.5, y_front_top + 1.66, z_truss_front + 0.43), (-6.5, y_front_top + 1.66, z_truss_front + 0.43), stretch_uv=True)
    for sx in (-5.5, -2.0, 2.0, 5.5):
        add_beam(b, "stadium_green", (sx, y_front_top + 1.4, z_truss_front + 0.24), (sx, y_front_top + 0.12, z_truss_front - 1.2), 0.10, 0.10)

    # 9. Twin Lattice Steel Floodlight Towers (x = +-20.8, z = +3.2, h = 21.2m)
    for side in (-1.0, 1.0):
        fx = side * 20.8
        fz = 3.2
        b.add_box("light_concrete", fx, 0.56, fz, 2.4, 0.96, 2.4, 0.35)
        b.add_box("light_granite", fx, 1.08, fz, 2.55, 0.12, 2.55, 0.4)
        mast_y0, mast_h, n_seg = 1.14, 17.1, 9
        r_bot, r_top = 0.82, 0.36
        for i in range(n_seg):
            t0, t1 = i / float(n_seg), (i + 1) / float(n_seg)
            y0_m, y1_m = mast_y0 + mast_h * t0, mast_y0 + mast_h * t1
            r0, r1 = r_bot + (r_top - r_bot) * t0, r_bot + (r_top - r_bot) * t1
            c0 = [(fx - r0, y0_m, fz - r0), (fx + r0, y0_m, fz - r0), (fx + r0, y0_m, fz + r0), (fx - r0, y0_m, fz + r0)]
            c1 = [(fx - r1, y1_m, fz - r1), (fx + r1, y1_m, fz - r1), (fx + r1, y1_m, fz + r1), (fx - r1, y1_m, fz + r1)]
            for k in range(4):
                kn = (k + 1) % 4
                add_beam(b, "brushed_steel", c0[k], c1[k], 0.11, 0.11)
                add_beam(b, "brushed_steel", c1[k], c1[kn], 0.07, 0.07)
                add_beam(b, "brushed_steel", c0[k], c1[kn], 0.055, 0.055)
                add_beam(b, "brushed_steel", c0[kn], c1[k], 0.055, 0.055)

        b.add_box("dark_bronze_metal", fx, 18.32, fz, 2.2, 0.12, 1.5, 0.5)
        head_y = 19.9
        b.add_box("dark_bronze_metal", fx, head_y, fz + 0.18, 3.8, 2.6, 0.24, 0.4)
        for r_idx in range(3):
            ly = head_y - 0.80 + r_idx * 0.80
            for c_idx in range(4):
                lx = fx - 1.35 + c_idx * 0.90
                b.add_box("brushed_steel", lx, ly, fz + 0.40, 0.68, 0.54, 0.30, 0.5)
                b.add_quad("floodlight_lens", (lx - 0.30, ly - 0.22, fz + 0.57), (lx + 0.30, ly - 0.22, fz + 0.57),
                           (lx + 0.30, ly + 0.22, fz + 0.57), (lx - 0.30, ly + 0.22, fz + 0.57), stretch_uv=True)

    out_path = os.path.join(HIGHFIELD_OUT, "gwanzura_stadium_grandstand.glb")
    return b.export_glb(out_path, "Gwanzura_Stadium_Grandstand", mat_lib), out_path


# ---------------------------------------------------------------------------
# 4. Cranborne Civic Clock Monument (Sunlit Sandstone Plaza + Walkable Memorial Vestibule)
# ---------------------------------------------------------------------------

def build_cranborne_clock_monument(mat_lib: dict):
    b = ArchitecturalBuilder()
    b.register_custom_material("sandstone_paving", make_sandstone_paving_material(512))
    b.register_custom_material("light_concrete", make_light_concrete_material(512))
    b.register_custom_material("light_granite", make_light_granite_material(512))
    b.register_custom_material("sunlit_brick", make_sunlit_brick_material(512))
    b.register_custom_material("ceramic_tile", make_ceramic_tile_material((0.92, 0.89, 0.81), seed=605))
    b.register_custom_material("clock_face", make_clock_face_material(512))
    b.register_custom_material("patina_bronze", make_patina_bronze_material(256))
    b.register_custom_material("plaster_warm", make_plaster_wall_material((0.92, 0.88, 0.80), seed=101))
    b.register_custom_material("sign_cranborne", make_bold_sign_material("CRANBORNE", bg_rgb=(42, 34, 28), fg_rgb=(248, 214, 118)))

    # 1. Bright Sunlit Sandstone Civic Plaza (22m x 22m, ZERO dark pad!)
    b.add_box("sandstone_paving", 0.0, 0.08, 0.0, 22.0, 0.16, 22.0, 0.25)
    for side in (-11.15, 11.15):
        b.add_box("light_granite", 0.0, 0.13, side, 22.6, 0.26, 0.32, 0.35)
        b.add_box("light_granite", side, 0.13, 0.0, 0.32, 0.26, 22.0, 0.35)
    b.add_box("light_granite", 0.0, 0.165, 0.0, 2.8, 0.03, 21.6, 0.3)
    b.add_box("light_granite", 0.0, 0.165, 0.0, 21.6, 0.03, 2.8, 0.3)
    b.add_octagonal_prism("light_granite", 0.0, 0.16, 0.0, 6.2, 6.2, 0.10, chamfer=0.29, uv_scale=0.3)

    # 2. Stepped Light Granite Base (3 walkable tiers, y = 0.26 to 1.40) + Cardinal Steps
    tiers = [(5.4, 0.38), (4.6, 0.38), (3.8, 0.38)]
    y = 0.26
    for rad, th in tiers:
        b.add_octagonal_prism("light_granite", 0.0, y, 0.0, rad, rad, th, chamfer=0.28, uv_scale=0.32)
        b.add_octagonal_prism("light_concrete", 0.0, y + th - 0.05, 0.0, rad + 0.06, rad + 0.06, 0.06, chamfer=0.28, uv_scale=0.4)
        y += th
    y_vest = y  # 1.40m walkable vestibule floor

    # Cardinal ceremonial stone steps ascending smoothly from plaza (0.16m) to vestibule floor (1.40m)
    for step_i in range(5):
        sy = 0.16 + step_i * 0.25
        sd = 5.65 - step_i * 0.40
        sw = 2.6 - step_i * 0.08
        for s in (-1.0, 1.0):
            b.add_box("light_granite", 0.0, sy + 0.125, s * sd, sw, 0.25, 0.44, 0.4)
            b.add_box("light_granite", s * sd, sy + 0.125, 0.0, 0.44, 0.25, sw, 0.4)

    # 4 corner stone pedestal blocks with patina-bronze urns
    for sx in (-2.65, 2.65):
        for sz in (-2.65, 2.65):
            b.add_box("light_granite", sx, y_vest + 0.58, sz, 0.86, 1.16, 0.86, 0.4)
            b.add_box("light_concrete", sx, y_vest + 1.22, sz, 0.96, 0.12, 0.96, 0.4)
            add_cyl(b, "patina_bronze", sx, y_vest + 1.28, sz, 0.20, 0.28, 0.34, 14)
            add_cyl(b, "patina_bronze", sx, y_vest + 1.62, sz, 0.28, 0.09, 0.20, 14)

    # 3. HOLLOW WALKABLE LOWER MEMORIAL VESTIBULE (y = 1.40 to 5.40, 4 open 1.9m x 2.65m portals!)
    # Interior tiled floor
    b.add_box("ceramic_tile", 0.0, y_vest + 0.02, 0.0, 3.8, 0.04, 3.8, 0.5)
    # 4 massive corner brick-and-concrete piers forming the hollow pass-through base
    for sx in (-1.70, 1.70):
        for sz in (-1.70, 1.70):
            b.add_box("sunlit_brick", sx, y_vest + 2.0, sz, 1.18, 4.0, 1.18, 0.35)
            b.add_box("light_concrete", sx * 1.08, y_vest + 2.0, sz * 1.08, 0.56, 4.05, 0.56, 0.35)
            for ry in (2.0, 2.7, 3.4, 4.1, 4.8):
                b.add_box("light_granite", sx * 1.08, ry, sz * 1.08, 0.62, 0.10, 0.62, 0.4)

    # Upper spandrel lintels above the 4 open 2.65m tall walkable portals (y = 4.05 to 5.40)
    for s in (-1.0, 1.0):
        b.add_box("sunlit_brick", 0.0, y_vest + 3.32, s * 1.92, 2.4, 1.35, 0.68, 0.35)
        b.add_box("light_concrete", 0.0, y_vest + 2.68, s * 1.98, 2.5, 0.20, 0.78, 0.4)
        b.add_box("sunlit_brick", s * 1.92, y_vest + 3.32, 0.0, 0.68, 1.35, 2.4, 0.35)
        b.add_box("light_concrete", s * 1.98, y_vest + 2.68, 0.0, 0.78, 0.20, 2.5, 0.4)

    # 4 Bronze CRANBORNE plaques mounted above the 4 open portals
    pz = 2.30
    b.add_quad("sign_cranborne", (-0.85, y_vest + 3.05, pz), (0.85, y_vest + 3.05, pz),
               (0.85, y_vest + 3.60, pz), (-0.85, y_vest + 3.60, pz), stretch_uv=True)
    b.add_quad("sign_cranborne", (0.85, y_vest + 3.05, -pz), (-0.85, y_vest + 3.05, -pz),
               (-0.85, y_vest + 3.60, -pz), (0.85, y_vest + 3.60, -pz), stretch_uv=True)
    b.add_quad("sign_cranborne", (pz, y_vest + 3.05, 0.85), (pz, y_vest + 3.05, -0.85),
               (pz, y_vest + 3.60, -0.85), (pz, y_vest + 3.60, 0.85), stretch_uv=True)
    b.add_quad("sign_cranborne", (-pz, y_vest + 3.05, -0.85), (-pz, y_vest + 3.05, 0.85),
               (-pz, y_vest + 3.60, 0.85), (-pz, y_vest + 3.60, -0.85), stretch_uv=True)

    # Central octagonal granite memorial pedestal inside the walkable vestibule
    b.add_octagonal_prism("light_granite", 0.0, y_vest + 0.04, 0.0, 0.56, 0.56, 0.96, chamfer=0.28, uv_scale=0.5)
    add_cyl(b, "patina_bronze", 0.0, y_vest + 1.00, 0.0, 0.34, 0.26, 0.14, 16)

    # Heavy intermediate cornice at y = 5.40
    b.add_box("light_concrete", 0.0, 5.56, 0.0, 4.65, 0.34, 4.65, 0.3)
    b.add_box("light_granite", 0.0, 5.80, 0.0, 4.24, 0.16, 4.24, 0.35)

    # 4. Main Brick-and-Concrete Memorial Clock Shaft (y = 5.88 to 12.60)
    b.add_box("sunlit_brick", 0.0, 9.24, 0.0, 3.30, 6.72, 3.30, 0.35)
    for sx in (-1.56, 1.56):
        for sz in (-1.56, 1.56):
            b.add_box("light_concrete", sx, 9.24, sz, 0.50, 6.72, 0.50, 0.35)
            for qy in np.linspace(6.2, 12.2, 13):
                b.add_box("light_granite", sx, float(qy), sz, 0.58, 0.16, 0.58, 0.45)

    for sign in (-1.0, 1.0):
        b.add_box("light_concrete", 0.0, 9.24, sign * 1.66, 0.96, 5.20, 0.14, 0.4)
        b.add_box("curtain_glass_blue", 0.0, 9.24, sign * 1.68, 0.62, 4.78, 0.08, 0.4)
        for ly in np.linspace(7.0, 11.5, 16):
            b.add_box("dark_bronze_metal", 0.0, float(ly), sign * 1.72, 0.68, 0.06, 0.08, 0.5)

        b.add_box("light_concrete", sign * 1.66, 9.24, 0.0, 0.14, 5.20, 0.96, 0.4)
        b.add_box("curtain_glass_blue", sign * 1.68, 9.24, 0.0, 0.08, 4.78, 0.62, 0.4)
        for ly in np.linspace(7.0, 11.5, 16):
            b.add_box("dark_bronze_metal", sign * 1.72, float(ly), 0.0, 0.08, 0.06, 0.68, 0.5)

    b.add_box("light_concrete", 0.0, 12.78, 0.0, 3.88, 0.32, 3.88, 0.3)
    for di in np.linspace(-1.7, 1.7, 13):
        for s in (-1.94, 1.94):
            b.add_box("light_granite", float(di), 12.56, s, 0.14, 0.18, 0.14, 0.5)
            b.add_box("light_granite", s, 12.56, float(di), 0.14, 0.18, 0.14, 0.5)

    # 5. Clock Belfry Chamber with 4 Illuminated Clock Faces (y = 12.94 to 16.54)
    b.add_box("sunlit_brick", 0.0, 14.74, 0.0, 3.55, 3.60, 3.55, 0.35)
    for sx in (-1.68, 1.68):
        for sz in (-1.68, 1.68):
            b.add_box("light_concrete", sx, 14.74, sz, 0.54, 3.60, 0.54, 0.35)
            b.add_box("light_granite", sx, 16.40, sz, 0.64, 0.24, 0.64, 0.4)

    clock_y, clock_r, face_off = 14.74, 1.18, 1.82
    b.add_quad("clock_face", (-clock_r, clock_y - clock_r, face_off), (clock_r, clock_y - clock_r, face_off),
               (clock_r, clock_y + clock_r, face_off), (-clock_r, clock_y + clock_r, face_off), stretch_uv=True)
    b.add_quad("clock_face", (clock_r, clock_y - clock_r, -face_off), (-clock_r, clock_y - clock_r, -face_off),
               (-clock_r, clock_y + clock_r, -face_off), (clock_r, clock_y + clock_r, -face_off), stretch_uv=True)
    b.add_quad("clock_face", (face_off, clock_y - clock_r, clock_r), (face_off, clock_y - clock_r, -clock_r),
               (face_off, clock_y + clock_r, -clock_r), (face_off, clock_y + clock_r, clock_r), stretch_uv=True)
    b.add_quad("clock_face", (-face_off, clock_y - clock_r, -clock_r), (-face_off, clock_y - clock_r, clock_r),
               (-face_off, clock_y + clock_r, clock_r), (-face_off, clock_y + clock_r, -clock_r), stretch_uv=True)

    bezel_segs = 32
    for i in range(bezel_segs):
        a0, a1 = 2.0 * math.pi * i / bezel_segs, 2.0 * math.pi * (i + 1) / bezel_segs
        c0, s0 = math.cos(a0) * (clock_r + 0.04), math.sin(a0) * (clock_r + 0.04)
        c1, s1 = math.cos(a1) * (clock_r + 0.04), math.sin(a1) * (clock_r + 0.04)
        for sign in (-1.0, 1.0):
            add_beam(b, "dark_bronze_metal", (c0, clock_y + s0, sign * (face_off + 0.04)),
                     (c1, clock_y + s1, sign * (face_off + 0.04)), 0.14, 0.14)
            add_beam(b, "dark_bronze_metal", (sign * (face_off + 0.04), clock_y + s0, c0),
                     (sign * (face_off + 0.04), clock_y + s1, c1), 0.14, 0.14)

    b.add_box("light_concrete", 0.0, 16.72, 0.0, 4.35, 0.36, 4.35, 0.3)
    b.add_box("light_granite", 0.0, 16.96, 0.0, 4.55, 0.14, 4.55, 0.35)
    for sx in (-1.92, 1.92):
        for sz in (-1.92, 1.92):
            b.add_box("light_granite", sx, 17.28, sz, 0.44, 0.50, 0.44, 0.4)
            add_cyl(b, "patina_bronze", sx, 17.53, sz, 0.16, 0.22, 0.28, 12)
            add_cyl(b, "patina_bronze", sx, 17.81, sz, 0.22, 0.05, 0.18, 12)

    # 6. Open Octagonal Lantern Drum & Ribbed Patina-Bronze Cupola (y = 17.03 to 23.6)
    b.add_octagonal_prism("light_granite", 0.0, 17.03, 0.0, 1.85, 1.85, 0.45, chamfer=0.29, uv_scale=0.35)
    lantern_r = 1.48
    for i in range(8):
        ang = 2.0 * math.pi * i / 8.0 + math.pi / 8.0
        lx, lz = lantern_r * math.cos(ang), lantern_r * math.sin(ang)
        add_cyl(b, "patina_bronze", lx, 17.48, lz, 0.13, 0.10, 2.05, 12)
        b.add_box("dark_bronze_metal", lx, 17.56, lz, 0.30, 0.16, 0.30, 0.5)
        b.add_box("dark_bronze_metal", lx, 19.48, lz, 0.30, 0.16, 0.30, 0.5)
        ang2 = 2.0 * math.pi * ((i + 1) % 8) / 8.0 + math.pi / 8.0
        lx2, lz2 = lantern_r * math.cos(ang2), lantern_r * math.sin(ang2)
        add_beam(b, "dark_bronze_metal", (lx, 18.18, lz), (lx2, 18.18, lz2), 0.09, 0.09)
        add_beam(b, "dark_bronze_metal", (lx, 17.64, lz), (lx2, 17.64, lz2), 0.08, 0.08)
        for frac in (0.25, 0.50, 0.75):
            add_cyl(b, "dark_bronze_metal", lx + (lx2 - lx) * frac, 17.64, lz + (lz2 - lz) * frac, 0.035, 0.035, 0.54, 8)

    add_cyl(b, "dark_bronze_metal", 0.0, 18.25, 0.0, 0.55, 0.32, 0.55, 16)
    add_cyl(b, "dark_bronze_metal", 0.0, 18.80, 0.0, 0.32, 0.18, 0.28, 16)
    add_cyl(b, "dark_bronze_metal", 0.0, 19.08, 0.0, 0.08, 0.08, 0.50, 10)
    add_ring_outward(b, "patina_bronze", 0.0, 19.52, 0.0, 1.15, 1.72, 0.32, segs=24)

    dome_y0, dome_h, dome_r, lat_steps = 19.84, 2.15, 1.62, 12
    for i in range(lat_steps):
        t0, t1 = i / float(lat_steps), (i + 1) / float(lat_steps)
        r0 = dome_r * math.cos(t0 * math.pi * 0.48)
        r1 = dome_r * math.cos(t1 * math.pi * 0.48)
        y0_d = dome_y0 + dome_h * math.sin(t0 * math.pi * 0.5)
        y1_d = dome_y0 + dome_h * math.sin(t1 * math.pi * 0.5)
        add_cyl(b, "patina_bronze", 0.0, y0_d, 0.0, r0, r1, y1_d - y0_d, segs=24, cap_top=(i == lat_steps - 1))

    for rib_i in range(8):
        ang = 2.0 * math.pi * rib_i / 8.0
        ca, sa = math.cos(ang), math.sin(ang)
        for i in range(8):
            t0, t1 = i / 8.0, (i + 1) / 8.0
            r0 = (dome_r + 0.04) * math.cos(t0 * math.pi * 0.48)
            r1 = (dome_r + 0.04) * math.cos(t1 * math.pi * 0.48)
            y0_d = dome_y0 + dome_h * math.sin(t0 * math.pi * 0.5)
            y1_d = dome_y0 + dome_h * math.sin(t1 * math.pi * 0.5)
            add_beam(b, "dark_bronze_metal", (r0 * ca, y0_d, r0 * sa), (r1 * ca, y1_d, r1 * sa), 0.07, 0.07)

    add_cyl(b, "dark_bronze_metal", 0.0, 21.95, 0.0, 0.28, 0.14, 0.35, 14)
    add_cyl(b, "patina_bronze", 0.0, 22.30, 0.0, 0.16, 0.24, 0.18, 14)
    add_cyl(b, "patina_bronze", 0.0, 22.48, 0.0, 0.24, 0.08, 0.18, 14)
    add_cyl(b, "brushed_steel", 0.0, 22.66, 0.0, 0.045, 0.012, 0.95, 10)

    # 7. Bollards + Chains, Benches, Streetlamps & Corner Jacaranda Trees
    inner_bollards = [
        (-6.8, -6.8), (-4.6, -6.8), (-2.4, -6.8), (2.4, -6.8), (4.6, -6.8), (6.8, -6.8),
        (6.8, -4.6), (6.8, -2.4), (6.8, 2.4), (6.8, 4.6), (6.8, 6.8),
        (4.6, 6.8), (2.4, 6.8), (-2.4, 6.8), (-4.6, 6.8), (-6.8, 6.8),
        (-6.8, 4.6), (-6.8, 2.4), (-6.8, -2.4), (-6.8, -4.6),
    ]
    for bx, bz in inner_bollards:
        add_bollard(b, bx, 0.16, bz)
    chain_pairs = [
        ((-6.8, -6.8), (-4.6, -6.8)), ((-4.6, -6.8), (-2.4, -6.8)),
        ((2.4, -6.8), (4.6, -6.8)), ((4.6, -6.8), (6.8, -6.8)),
        ((6.8, -6.8), (6.8, -4.6)), ((6.8, -4.6), (6.8, -2.4)),
        ((6.8, 2.4), (6.8, 4.6)), ((6.8, 4.6), (6.8, 6.8)),
        ((6.8, 6.8), (4.6, 6.8)), ((4.6, 6.8), (2.4, 6.8)),
        ((-2.4, 6.8), (-4.6, 6.8)), ((-4.6, 6.8), (-6.8, 6.8)),
        ((-6.8, 6.8), (-6.8, 4.6)), ((-6.8, 4.6), (-6.8, 2.4)),
        ((-6.8, -2.4), (-6.8, -4.6)), ((-6.8, -4.6), (-6.8, -6.8)),
    ]
    for (x0, z0), (x1, z1) in chain_pairs:
        add_chain_swag(b, (x0, 0.86, z0), (x1, 0.86, z1), sag=0.18, segs=6)

    for bx in (-4.8, 4.8):
        b.add_bench(bx, 0.16, 8.6, rot_90=False)
        b.add_bench(bx, 0.16, -8.6, rot_90=False)
    for bz in (-4.8, 4.8):
        b.add_bench(8.6, 0.16, bz, rot_90=True)
        b.add_bench(-8.6, 0.16, bz, rot_90=True)

    for lx, lz in [(-9.4, -5.2), (-9.4, 5.2), (9.4, -5.2), (9.4, 5.2),
                   (-5.2, -9.4), (5.2, -9.4), (-5.2, 9.4), (5.2, 9.4)]:
        add_streetlamp_clean(b, lx, 0.16, lz, height=5.0)

    for sx in (-8.4, 8.4):
        for sz in (-8.4, 8.4):
            b.add_box("sunlit_brick", sx, 0.46, sz, 3.0, 0.60, 3.0, 0.4)
            b.add_box("light_granite", sx, 0.78, sz, 3.16, 0.08, 3.16, 0.4)
            add_jacaranda_clean(b, sx, 0.72, sz, scale=0.82)

    out_path = os.path.join(HATFIELD_OUT, "cranborne_clock_monument.glb")
    return b.export_glb(out_path, "Cranborne_Clock_Monument", mat_lib), out_path


# ---------------------------------------------------------------------------
# Verification & Main Entrypoint
# ---------------------------------------------------------------------------

def verify_glb(path: str):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, length = struct.unpack_from("<III", data, 0)
    assert magic == 0x46546C67 and version == 2 and length == len(data), f"Invalid GLB header in {path}"
    jlen, jtype = struct.unpack_from("<II", data, 12)
    assert jtype == 0x4E4F534A, "Missing JSON chunk"
    gltf = json.loads(data[20 : 20 + jlen].decode("utf-8"))
    bin_off = 20 + jlen
    blen, btype = struct.unpack_from("<II", data, bin_off)
    assert btype == 0x004E4942, "Missing BIN chunk"
    bin_data = data[bin_off + 8 : bin_off + 8 + blen]

    total_tris = 0
    vmin = np.array([1e9, 1e9, 1e9], dtype=np.float64)
    vmax = np.array([-1e9, -1e9, -1e9], dtype=np.float64)
    for prim in gltf["meshes"][0]["primitives"]:
        acc_i = gltf["accessors"][prim["indices"]]
        total_tris += acc_i["count"] // 3
        acc_p = gltf["accessors"][prim["attributes"]["POSITION"]]
        bv_p = gltf["bufferViews"][acc_p["bufferView"]]
        arr = np.frombuffer(bin_data, dtype=np.float32, count=acc_p["count"] * 3, offset=bv_p["byteOffset"])
        assert np.all(np.isfinite(arr)), f"Non-finite vertex detected in {path}"
        vmin = np.minimum(vmin, acc_p["min"])
        vmax = np.maximum(vmax, acc_p["max"])

    return {
        "file": path,
        "bytes": len(data),
        "tris": total_tris,
        "materials": len(gltf["materials"]),
        "textures": len(gltf["textures"]),
        "dims_m": [round(float(x), 2) for x in (vmax - vmin)],
        "y_min": round(float(vmin[1]), 3),
    }


def main():
    mat_lib = make_material_library(512)
    builders = [
        ("Machipisa Market Hall", build_machipisa_market_hall),
        ("Kilwinning Market Canopy", build_kilwinning_market_canopy),
        ("Gwanzura Stadium Grandstand", build_gwanzura_stadium_grandstand),
        ("Cranborne Clock Monument", build_cranborne_clock_monument),
    ]
    for label, fn in builders:
        (tris, fsize, ntex), out_path = fn(mat_lib)
        info = verify_glb(out_path)
        print(
            f"[PASS] {label}: {info['tris']:,} tris | {info['materials']} mats / {info['textures']} PBR textures | "
            f"{info['bytes'] / (1024 * 1024):.2f} MB | dims={info['dims_m']}m | y_min={info['y_min']}"
        )


if __name__ == "__main__":
    main()
