#!/usr/bin/env python3
"""
REFERENCE-LOCKED + WALKABLE 1:1 INTERIOR REBUILD FOR BORROWDALE'S 2 HERO LANDMARKS
(1 unit = 1 meter, strictly outward normals, zero black ground planes, zero GitHub pushes)

1. sam_levys_clock_tower.glb:
   Exact match to Sam Levy's Village, Borrowdale (Harare):
   - 2-story warm red-brick village shopping arcade (NOT a freestanding medieval tower)
   - Vertical cream plaster pilasters, dark-framed multipane upper windows flanking center bay
   - Wide dark-trimmed semicircular open archways on ground floor
   - Large round white-ringed Roman-numeral clock mounted directly on upper red-brick center wall
   - Dark sloped standing-seam roof
   - Stepped stone-rimmed turquoise courtyard fountain with multiple water jets running into central archway
   - Terracotta tile walkways & potted palms
   - 1:1 WALKABLE HOLLOW INTERIOR: open central archway & passage, 4 enterable hollow boutique shops
     (3.2m arch clearance, 2.4m doorways, tiled floors, counters, shelves, back rooms) + interior stairwell
     climbing to 2nd-floor balcony offices.

2. borrowdale_racecourse_grandstand.glb:
   Exact match to Borrowdale Park Racecourse Grandstand:
   - Bright sunlit striped turf track, white painted wooden running rails & paddock fencing
   - Tiered grandstand seating bowl with aisles, bronze handrails, Winner's Podium & Tote Scoreboard
   - Exposed structural steel roof trusses, corrugated deck & BORROWDALE PARK fascia sign
   - Twin lattice floodlight towers with 18-luminaire bank arrays
   - 1:1 WALKABLE HOLLOW INTERIOR: open arched ground-floor betting hall / concourse, Totalisator ticket
     counters, hollow Turf Club bar/lounge room, twin staircases climbing to mezzanine vomitories & hollow
     glass-fronted upper VIP hospitality boxes + Stewards' box.
"""

import math
import os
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

OUT_DIR = os.path.join(SCRIPT_DIR, "assets", "blender", "borrowdale")

FONT_PATHS = [
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "/usr/share/texmf/fonts/opentype/public/tex-gyre/texgyrebonum-bold.otf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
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
# Procedural Sunlit PBR Material Library (Reference-Matched)
# ---------------------------------------------------------------------------

def _pack_pbr(albedo: np.ndarray, height: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    sh, sw = height.shape
    alb_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(height, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full((sh, sw), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(alb_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_village_red_brick(size: int = 512):
    """Warm Harare red-brick face masonry matching Sam Levy's Village."""
    rng = np.random.default_rng(801)
    y, x = np.mgrid[0:size, 0:size]
    rows, cols = 16, 8
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.045, (rows, cols))[ri % rows, ci % cols]
    gr = rng.normal(0.0, 0.016, (size, size))
    alb = np.stack([
        np.where(mortar, 0.82, 0.78 + bvar + gr),
        np.where(mortar, 0.78, 0.35 + bvar * 0.55 + gr),
        np.where(mortar, 0.71, 0.24 + bvar * 0.40 + gr),
    ], axis=-1)
    h = np.where(mortar, 0.24, 0.82 + gr * 1.4 + bvar * 0.3)
    return _pack_pbr(alb, h, np.where(mortar, 0.92, 0.76 + gr), np.zeros((size, size)), 2.8)


def make_cream_plaster(size: int = 512):
    """Bright warm cream colonial plaster for pilasters, cornices & interior walls."""
    rng = np.random.default_rng(802)
    y, x = np.mgrid[0:size, 0:size]
    trowel = 0.015 * np.sin(x * 0.05 + np.cos(y * 0.04) * 2.0) + rng.normal(0.0, 0.011, (size, size))
    alb = np.stack([0.96 + trowel, 0.93 + trowel * 0.9, 0.85 + trowel * 0.8], axis=-1)
    return _pack_pbr(alb, 0.68 + trowel * 2.0, np.clip(0.80 + trowel, 0.68, 0.92), np.zeros((size, size)), 1.6)


def make_dark_standing_seam_roof(size: int = 512):
    """Dark charcoal-slate standing-seam pitched metal roof matching Sam Levy's Village."""
    rng = np.random.default_rng(803)
    y, x = np.mgrid[0:size, 0:size]
    seam = ((x % 32) < 4).astype(np.float32)
    gr = rng.normal(0.0, 0.014, (size, size))
    alb = np.stack([
        0.24 + 0.07 * seam + gr,
        0.26 + 0.07 * seam + gr,
        0.29 + 0.07 * seam + gr,
    ], axis=-1)
    h = 0.42 + 0.48 * seam + gr
    return _pack_pbr(alb, h, np.clip(0.38 - 0.08 * seam + gr, 0.24, 0.56), np.full((size, size), 0.72), 3.0)


def make_terracotta_floor_tile(size: int = 512):
    """Sunlit warm terracotta courtyard & arcade walkway tiles."""
    rng = np.random.default_rng(804)
    y, x = np.mgrid[0:size, 0:size]
    tw = 64
    grout = ((x % tw) < 3) | ((y % tw) < 3)
    tv = rng.normal(0.0, 0.035, (8, 8))[(y // tw) % 8, (x // tw) % 8]
    gr = rng.normal(0.0, 0.014, (size, size))
    alb = np.stack([
        np.where(grout, 0.60, 0.82 + tv + gr),
        np.where(grout, 0.55, 0.50 + tv * 0.75 + gr),
        np.where(grout, 0.49, 0.34 + tv * 0.55 + gr),
    ], axis=-1)
    return _pack_pbr(alb, np.where(grout, 0.25, 0.82 + gr), np.where(grout, 0.90, 0.64), np.zeros((size, size)), 2.5)


def make_sunlit_sandstone(size: int = 512):
    """Warm cream-buff carved sandstone for fountain steps, curbs & courtyard paving."""
    rng = np.random.default_rng(805)
    y, x = np.mgrid[0:size, 0:size]
    joint = ((x % 128) < 3) | ((y % 64) < 3)
    pv = rng.normal(0.0, 0.025, (8, 4))[(y // 64) % 8, (x // 128) % 4]
    sp = rng.normal(0.0, 0.016, (size, size))
    alb = np.stack([
        np.where(joint, 0.55, 0.84 + pv + sp),
        np.where(joint, 0.51, 0.78 + pv + sp),
        np.where(joint, 0.44, 0.67 + pv + sp),
    ], axis=-1)
    return _pack_pbr(alb, np.where(joint, 0.25, 0.80 + sp), np.where(joint, 0.88, 0.70), np.zeros((size, size)), 2.4)


def make_turquoise_fountain_water(size: int = 512):
    """Vibrant sunlit turquoise mosaic pool water with gentle ripples."""
    y, x = np.mgrid[0:size, 0:size]
    tile = ((x % 32) < 2) | ((y % 32) < 2)
    wave = 0.05 * np.sin(x * 0.14 + y * 0.10) + 0.04 * np.cos(x * 0.08 - y * 0.16)
    alb = np.stack([
        np.where(tile, 0.10, 0.14 + wave),
        np.where(tile, 0.54, 0.72 + wave * 1.3),
        np.where(tile, 0.64, 0.82 + wave * 1.3),
    ], axis=-1)
    return _pack_pbr(alb, 0.5 + wave * 3.0, np.full((size, size), 0.08), np.full((size, size), 0.12), 1.8)


def make_water_jet_foam(size: int = 128):
    """Bright sparkling white-cyan water jet stream."""
    rng = np.random.default_rng(806)
    n = rng.normal(0.0, 0.03, (size, size))
    alb = np.stack([0.84 + n, 0.96 + n * 0.5, 0.99 + n * 0.3], axis=-1)
    return _pack_pbr(alb, 0.6 + n * 2.0, np.full((size, size), 0.12), np.full((size, size), 0.05), 1.4)


def make_palm_frond_green(size: int = 256):
    """Vibrant sunlit tropical palm foliage green."""
    rng = np.random.default_rng(807)
    y, x = np.mgrid[0:size, 0:size]
    rib = 0.05 * np.sin(x * 0.35) + rng.normal(0.0, 0.03, (size, size))
    alb = np.stack([0.22 + rib * 0.6, 0.56 + rib, 0.20 + rib * 0.5], axis=-1)
    return _pack_pbr(alb, 0.5 + rib * 3.0, np.full((size, size), 0.68), np.zeros((size, size)), 2.2)


def make_dark_window_frame(size: int = 256):
    """Deep bronze-charcoal architectural window & archway trim."""
    rng = np.random.default_rng(808)
    n = rng.normal(0.0, 0.012, (size, size))
    alb = np.stack([0.22 + n, 0.21 + n, 0.21 + n], axis=-1)
    return _pack_pbr(alb, 0.55 + n * 2.0, np.full((size, size), 0.36), np.full((size, size), 0.82), 1.4)


def make_multipane_window_glass(size: int = 512):
    """Dark-framed 3x4 multipane colonial upper window with warm interior & sky reflection."""
    y, x = np.mgrid[0:size, 0:size]
    # Outer frame + 3 cols x 4 rows muntins
    frame = (x < 16) | (x >= size - 16) | (y < 16) | (y >= size - 16)
    muntin_x = ((x % (size // 3)) < 10)
    muntin_y = ((y % (size // 4)) < 10)
    bar = frame | muntin_x | muntin_y
    sky = 0.20 * (1.0 - y / float(size))
    r = np.where(bar, 0.20, 0.28 + sky * 0.65)
    g = np.where(bar, 0.19, 0.46 + sky * 0.78)
    b = np.where(bar, 0.19, 0.62 + sky * 0.85)
    alb = np.stack([r, g, b], axis=-1)
    h = np.where(bar, 0.90, 0.42)
    return _pack_pbr(alb, h, np.where(bar, 0.38, 0.08), np.where(bar, 0.80, 0.25), 2.2)


def make_interior_tile_floor(size: int = 512):
    """Clean warm cream-marble interior shop & concourse floor tiles."""
    rng = np.random.default_rng(809)
    y, x = np.mgrid[0:size, 0:size]
    grout = ((x % 64) < 2) | ((y % 64) < 2)
    tv = rng.normal(0.0, 0.02, (8, 8))[(y // 64) % 8, (x // 64) % 8]
    alb = np.stack([
        np.where(grout, 0.68, 0.90 + tv),
        np.where(grout, 0.65, 0.86 + tv),
        np.where(grout, 0.60, 0.78 + tv),
    ], axis=-1)
    return _pack_pbr(alb, np.where(grout, 0.35, 0.78), np.where(grout, 0.85, 0.38), np.zeros((size, size)), 1.6)


def make_sam_levys_wall_clock(size: int = 512):
    """
    Exact match to Sam Levy's Village upper red-brick wall clock:
    Large round pure-white-ringed Roman-numeral clock on matching red-brick surround
    so it mounts seamlessly onto the upper red-brick center wall!
    """
    # Match red-brick surround so any corner pixels outside the circle blend into the brick wall
    img = Image.new("RGB", (size, size), (196, 88, 60))
    draw = ImageDraw.Draw(img)
    cx, cy = size // 2, size // 2
    r_ring = int(size * 0.48)
    r_inner_ring = int(size * 0.425)
    r_face = int(size * 0.405)
    r_track = int(size * 0.255)

    # Crisp wide white outer ring (signature Sam Levy's clock silhouette!)
    draw.ellipse([cx - r_ring, cy - r_ring, cx + r_ring, cy + r_ring], fill=(252, 250, 244), outline=(70, 58, 48), width=5)
    draw.ellipse([cx - r_inner_ring, cy - r_inner_ring, cx + r_inner_ring, cy + r_inner_ring], fill=(32, 28, 26), outline=(210, 175, 88), width=3)
    draw.ellipse([cx - r_face, cy - r_face, cx + r_face, cy + r_face], fill=(255, 254, 248), outline=(22, 20, 18), width=4)
    draw.ellipse([cx - r_track, cy - r_track, cx + r_track, cy + r_track], outline=(165, 132, 62), width=3)

    for m in range(60):
        ang = math.radians(m * 6 - 90)
        r0 = r_face - (19 if m % 5 == 0 else 10)
        r1 = r_face - 3
        draw.line(
            [cx + r0 * math.cos(ang), cy + r0 * math.sin(ang), cx + r1 * math.cos(ang), cy + r1 * math.sin(ang)],
            fill=(16, 14, 14),
            width=5 if m % 5 == 0 else 2,
        )

    numerals = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
    font = _load_font(36)
    r_num = int(size * 0.322)
    for i, num in enumerate(numerals):
        ang = math.radians(i * 30 - 90)
        nx, ny = cx + r_num * math.cos(ang), cy + r_num * math.sin(ang)
        bb = draw.textbbox((0, 0), num, font=font)
        draw.text((nx - (bb[2] - bb[0]) / 2, ny - (bb[3] - bb[1]) / 2 - 2), num, fill=(14, 12, 12), font=font)

    # Bold high-contrast hands (10:10) with gold highlight
    ang_h, ang_m = math.radians(305 - 90), math.radians(60 - 90)
    draw.line([cx - 18 * math.cos(ang_h), cy - 18 * math.sin(ang_h), cx + 108 * math.cos(ang_h), cy + 108 * math.sin(ang_h)], fill=(16, 14, 14), width=16)
    draw.line([cx - 22 * math.cos(ang_m), cy - 22 * math.sin(ang_m), cx + 158 * math.cos(ang_m), cy + 158 * math.sin(ang_m)], fill=(16, 14, 14), width=11)
    draw.line([cx - 14 * math.cos(ang_h), cy - 14 * math.sin(ang_h), cx + 102 * math.cos(ang_h), cy + 102 * math.sin(ang_h)], fill=(224, 180, 68), width=6)
    draw.line([cx - 18 * math.cos(ang_m), cy - 18 * math.sin(ang_m), cx + 150 * math.cos(ang_m), cy + 150 * math.sin(ang_m)], fill=(232, 188, 76), width=4)
    draw.ellipse([cx - 16, cy - 16, cx + 16, cy + 16], fill=(228, 184, 72), outline=(22, 18, 14), width=3)

    arr = np.array(img, dtype=np.uint8)
    yy, xx = np.mgrid[0:size, 0:size]
    dist = np.sqrt((xx - cx) ** 2 + (yy - cy) ** 2)
    h = np.where(dist < r_ring, np.where(dist > r_face, 0.90, 0.50), 0.35).astype(np.float32)
    nrm = height_to_normal(h, 2.2)
    rough = np.where(dist < r_face, 42, 160).astype(np.uint8)
    metal = np.where(dist < r_ring, 35, 0).astype(np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_crisp_sign_material(
    title: str,
    subtitle: str = "",
    bg_rgb=(20, 56, 36),
    fg_rgb=(255, 228, 124),
    sub_rgb=(245, 246, 240),
    border_rgb=(228, 192, 92),
    w: int = 1024,
    h: int = 256,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=8)
    draw.rectangle([22, 22, w - 23, h - 23], outline=border_rgb, width=3)
    if subtitle:
        f1, f2 = _load_font(80), _load_font(38)
        b1 = draw.textbbox((0, 0), title, font=f1)
        b2 = draw.textbbox((0, 0), subtitle, font=f2)
        draw.text(((w - (b1[2] - b1[0])) / 2, h * 0.16), title, fill=fg_rgb, font=f1)
        draw.text(((w - (b2[2] - b2[0])) / 2, h * 0.64), subtitle, fill=sub_rgb, font=f2)
    else:
        f1 = _load_font(92)
        b1 = draw.textbbox((0, 0), title, font=f1)
        draw.text(((w - (b1[2] - b1[0])) / 2, (h - (b1[3] - b1[1])) / 2 - 6), title, fill=fg_rgb, font=f1)
    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 68, np.uint8), np.full((h, w), 110, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_tote_scoreboard_material(w: int = 1024, h: int = 512):
    img = Image.new("RGB", (w, h), (16, 48, 30))
    draw = ImageDraw.Draw(img)
    draw.rectangle([10, 10, w - 11, h - 11], outline=(235, 198, 92), width=8)
    draw.rectangle([26, 26, w - 27, 138], fill=(22, 70, 44), outline=(220, 186, 88), width=3)
    f_hdr, f_sub, f_row = _load_font(62), _load_font(30), _load_font(36)
    t1 = "BORROWDALE PARK"
    b1 = draw.textbbox((0, 0), t1, font=f_hdr)
    draw.text(((w - (b1[2] - b1[0])) / 2, 34), t1, fill=(255, 226, 118), font=f_hdr)
    t2 = "RACE 6  •  OK GRAND CHALLENGE  •  1800M TURF"
    b2 = draw.textbbox((0, 0), t2, font=f_sub)
    draw.text(((w - (b2[2] - b2[0])) / 2, 102), t2, fill=(235, 245, 236), font=f_sub)
    draw.rectangle([34, 156, w - 34, h - 32], fill=(14, 18, 22), outline=(140, 155, 145), width=3)
    rows = [
        ("1ST", "#07  HARARE GOLD", "2.40", (255, 220, 95)),
        ("2ND", "#03  JACARANDA STAR", "4.80", (220, 242, 226)),
        ("3RD", "#11  ZAMBEZI THUNDER", "6.50", (220, 242, 226)),
        ("4TH", "#05  BORROWDALE PRIDE", "9.20", (185, 215, 200)),
        ("WIN POOL", "$48,500", "OFFICIAL", (110, 245, 165)),
    ]
    for idx, (c1, c2, c3, col) in enumerate(rows):
        ry = 174 + idx * 60
        draw.text((58, ry), c1, fill=(255, 196, 72), font=f_row)
        draw.text((255, ry), c2, fill=col, font=f_row)
        draw.text((795, ry), c3, fill=(130, 248, 175), font=f_row)
    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 58, np.uint8), np.full((h, w), 95, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_lush_turf(size: int = 512):
    rng = np.random.default_rng(812)
    y, x = np.mgrid[0:size, 0:size]
    stripe = (((x // 64) % 2) * 0.085).astype(np.float32)
    blade = rng.normal(0.0, 0.036, (size, size))
    alb = np.stack([0.22 + stripe * 0.65 + blade * 0.5, 0.60 + stripe + blade * 0.8, 0.20 + stripe * 0.35 + blade * 0.4], axis=-1)
    return _pack_pbr(alb, 0.5 + blade * 2.8, np.clip(0.86 + blade, 0.74, 0.96), np.zeros((size, size)), 2.5)


def make_white_wood(size: int = 256):
    rng = np.random.default_rng(813)
    y, x = np.mgrid[0:size, 0:size]
    g = 0.014 * np.sin(x * 0.12) + rng.normal(0.0, 0.01, (size, size))
    alb = np.stack([0.96 + g, 0.96 + g, 0.94 + g], axis=-1)
    return _pack_pbr(alb, 0.6 + g * 2.0, np.full((size, size), 0.50), np.zeros((size, size)), 1.4)


def make_bright_roof(size: int = 512):
    rng = np.random.default_rng(814)
    y, x = np.mgrid[0:size, 0:size]
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    n = rng.normal(0.0, 0.016, (size, size))
    alb = np.stack([0.54 + 0.16 * rib + n, 0.57 + 0.16 * rib + n, 0.59 + 0.15 * rib + n], axis=-1)
    return _pack_pbr(alb, 0.3 + 0.58 * rib, np.clip(0.32 + n, 0.22, 0.48), np.full((size, size), 0.76), 3.0)


def make_stadium_seating(size: int = 512):
    rng = np.random.default_rng(815)
    y, x = np.mgrid[0:size, 0:size]
    slat = ((y % 32) < 3).astype(np.float32)
    n = rng.normal(0.0, 0.016, (size, size))
    alb = np.stack([0.13 + n - 0.05 * slat, 0.46 + n - 0.08 * slat, 0.27 + n - 0.05 * slat], axis=-1)
    return _pack_pbr(alb, 0.72 - 0.40 * slat + n, np.clip(0.42 + 0.14 * slat + n, 0.28, 0.72), np.full((size, size), 0.12), 2.2)


def make_vip_glass(size: int = 512):
    y, x = np.mgrid[0:size, 0:size]
    frame = ((x % 64) < 3) | ((y % 128) < 4)
    sky = 0.24 * (1.0 - (y % 128) / 128.0)
    warm = (((x // 64) * 5 + (y // 128) * 7) % 3 == 0).astype(np.float32) * 0.15
    alb = np.stack([
        np.where(frame, 0.84, 0.26 + sky * 0.55 + warm),
        np.where(frame, 0.86, 0.54 + sky * 0.75 + warm * 0.8),
        np.where(frame, 0.88, 0.74 + sky * 0.85 + warm * 0.25),
    ], axis=-1)
    return _pack_pbr(alb, np.where(frame, 0.88, 0.48), np.where(frame, 0.34, 0.08), np.where(frame, 0.78, 0.25), 2.0)


def make_gilded_gold(size: int = 256):
    rng = np.random.default_rng(816)
    br = rng.normal(0.0, 0.014, (size, 1)) + rng.normal(0.0, 0.010, (size, size))
    alb = np.stack([0.89 + br, 0.73 + br, 0.35 + br], axis=-1)
    return _pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.24 + br, 0.15, 0.38), np.full((size, size), 0.90), 1.4)


def make_floodlight_lens(size: int = 256):
    y, x = np.mgrid[0:size, 0:size]
    grid = ((x % 32) < 3) | ((y % 32) < 3)
    cx, cy = (x % 32) - 16, (y % 32) - 16
    glow = np.clip(1.0 - np.sqrt(cx * cx + cy * cy) / 18.0, 0.0, 1.0)
    alb = np.stack([
        np.where(grid, 0.32, 0.96 + 0.04 * glow),
        np.where(grid, 0.32, 0.95 + 0.05 * glow),
        np.where(grid, 0.34, 0.88 + 0.10 * glow),
    ], axis=-1)
    return _pack_pbr(alb, np.where(grid, 0.85, 0.48 + 0.25 * glow), np.where(grid, 0.38, 0.06), np.where(grid, 0.75, 0.12), 1.8)


def make_bright_jacaranda(size: int = 512):
    rng = np.random.default_rng(817)
    leaf = rng.normal(0.0, 0.06, (size, size))
    purple = (rng.random((size, size)) > 0.20).astype(np.float32)
    alb = np.stack([
        np.where(purple > 0.5, 0.62 + leaf, 0.30 + leaf * 0.5),
        np.where(purple > 0.5, 0.44 + leaf * 0.7, 0.54 + leaf * 0.6),
        np.where(purple > 0.5, 0.88 + leaf, 0.24 + leaf * 0.4),
    ], axis=-1)
    return _pack_pbr(alb, 0.5 + leaf * 2.4, np.full((size, size), 0.82), np.zeros((size, size)), 2.4)


def make_flower_bed(size: int = 256):
    rng = np.random.default_rng(818)
    n = rng.normal(0.0, 0.05, (size, size))
    rp = rng.random((size, size))
    pink, gold = rp > 0.76, (rp <= 0.76) & (rp > 0.64)
    alb = np.stack([
        np.where(pink, 0.88 + n, np.where(gold, 0.94 + n, 0.20 + n)),
        np.where(pink, 0.24 + n, np.where(gold, 0.72 + n, 0.52 + n)),
        np.where(pink, 0.52 + n, np.where(gold, 0.14 + n, 0.18 + n)),
    ], axis=-1)
    return _pack_pbr(alb, 0.5 + n * 3.0, np.full((size, size), 0.84), np.zeros((size, size)), 2.5)


# ---------------------------------------------------------------------------
# Strictly Outward-Normal Architectural Builder with Walkable Interior Helpers
# ---------------------------------------------------------------------------

class WalkableArchBuilder(ArchitecturalBuilder):
    """All geometry primitives guaranteed strictly outward-facing, plus walkable walls/stairs/palms."""

    def add_cylinder(self, mat, cx, y0, cz, r_bot, r_top, height, segs=16, uv_scale=0.35, cap_top=True):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0_b = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
            p1_b = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
            p1_t = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
            p0_t = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
            self.add_quad(mat, p1_b, p0_b, p0_t, p1_t, uv_scale)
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

    def add_ring(self, mat, cx, y0, cz, r_in, r_out, height, segs=24, uv_scale=0.35):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
            self.add_quad(mat, (cx + r_out * c1, y0, cz + r_out * s1), (cx + r_out * c0, y0, cz + r_out * s0),
                          (cx + r_out * c0, y1, cz + r_out * s0), (cx + r_out * c1, y1, cz + r_out * s1), uv_scale)
            self.add_quad(mat, (cx + r_in * c0, y0, cz + r_in * s0), (cx + r_in * c1, y0, cz + r_in * s1),
                          (cx + r_in * c1, y1, cz + r_in * s1), (cx + r_in * c0, y1, cz + r_in * s0), uv_scale)
            self.add_quad(mat, (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_in * c1, y1, cz + r_in * s1),
                          (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_out * c0, y1, cz + r_out * s0), uv_scale)

    def add_ellipsoid(self, mat, cx, cy, cz, rx, ry, rz, segs_u=10, segs_v=5, uv_scale=0.35):
        for j in range(segs_v):
            phi0 = -0.5 * math.pi + math.pi * j / segs_v
            phi1 = -0.5 * math.pi + math.pi * (j + 1) / segs_v
            c0, s0, c1, s1 = math.cos(phi0), math.sin(phi0), math.cos(phi1), math.sin(phi1)
            for i in range(segs_u):
                th0 = 2.0 * math.pi * i / segs_u
                th1 = 2.0 * math.pi * (i + 1) / segs_u
                p00 = (cx + rx * c0 * math.cos(th0), cy + ry * s0, cz + rz * c0 * math.sin(th0))
                p01 = (cx + rx * c0 * math.cos(th1), cy + ry * s0, cz + rz * c0 * math.sin(th1))
                p11 = (cx + rx * c1 * math.cos(th1), cy + ry * s1, cz + rz * c1 * math.sin(th1))
                p10 = (cx + rx * c1 * math.cos(th0), cy + ry * s1, cz + rz * c1 * math.sin(th0))
                if j == 0:
                    self.add_tri(mat, p00, p10, p11, uv_scale)
                elif j == segs_v - 1:
                    self.add_tri(mat, p01, p00, p10, uv_scale)
                else:
                    self.add_quad(mat, p01, p00, p10, p11, uv_scale)

    def add_uv_quad(self, mat, p0, p1, p2, p3):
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

    def add_beam(self, mat, p_start, p_end, width: float, height: float, uv_scale: float = 0.35):
        a, b = np.array(p_start, float), np.array(p_end, float)
        d = b - a
        length = np.linalg.norm(d)
        if length < 1e-5:
            return
        fwd = d / length
        up_ref = np.array([0.0, 1.0, 0.0]) if abs(fwd[1]) < 0.92 else np.array([1.0, 0.0, 0.0])
        right = np.cross(fwd, up_ref)
        right /= np.linalg.norm(right)
        up = np.cross(right, fwd)
        up /= np.linalg.norm(up)
        hw, hh = width * 0.5, height * 0.5
        offs = [-right * hw - up * hh, +right * hw - up * hh, +right * hw + up * hh, -right * hw + up * hh]
        s, e = [a + o for o in offs], [b + o for o in offs]
        self.add_quad(mat, s[0], e[0], e[1], s[1], uv_scale)
        self.add_quad(mat, s[1], e[1], e[2], s[2], uv_scale)
        self.add_quad(mat, s[2], e[2], e[3], s[3], uv_scale)
        self.add_quad(mat, s[3], e[3], e[0], s[0], uv_scale)
        self.add_quad(mat, s[0], s[1], s[2], s[3], uv_scale)
        self.add_quad(mat, e[3], e[2], e[1], e[0], uv_scale)

    def add_wall_with_doorway(self, mat_wall: str, mat_frame: str, cx: float, y0: float, cz: float,
                              wall_w: float, wall_h: float, thick: float, door_w: float, door_h: float,
                              axis: str = "z", door_offset: float = 0.0):
        """Walkable interior/exterior wall with a true open rectangular doorway (e.g. 1.6m x 2.4m)."""
        dl = door_offset - door_w * 0.5
        dr = door_offset + door_w * 0.5
        wl = -wall_w * 0.5
        wr = +wall_w * 0.5
        lw = dl - wl
        rw = wr - dr
        lintel_h = max(0.15, wall_h - door_h)

        if axis == "z":
            if lw > 0.05:
                self.add_box(mat_wall, cx + wl + lw * 0.5, y0 + wall_h * 0.5, cz, lw, wall_h, thick, 0.25)
            if rw > 0.05:
                self.add_box(mat_wall, cx + dr + rw * 0.5, y0 + wall_h * 0.5, cz, rw, wall_h, thick, 0.25)
            self.add_box(mat_wall, cx + door_offset, y0 + door_h + lintel_h * 0.5, cz, door_w, lintel_h, thick, 0.25)
            # Crisp door jambs & lintel trim
            self.add_box(mat_frame, cx + dl, y0 + door_h * 0.5, cz, 0.10, door_h, thick + 0.06, 0.4)
            self.add_box(mat_frame, cx + dr, y0 + door_h * 0.5, cz, 0.10, door_h, thick + 0.06, 0.4)
            self.add_box(mat_frame, cx + door_offset, y0 + door_h + 0.05, cz, door_w + 0.16, 0.10, thick + 0.06, 0.4)
        else:
            if lw > 0.05:
                self.add_box(mat_wall, cx, y0 + wall_h * 0.5, cz + wl + lw * 0.5, thick, wall_h, lw, 0.25)
            if rw > 0.05:
                self.add_box(mat_wall, cx, y0 + wall_h * 0.5, cz + dr + rw * 0.5, thick, wall_h, rw, 0.25)
            self.add_box(mat_wall, cx, y0 + door_h + lintel_h * 0.5, cz + door_offset, thick, lintel_h, door_w, 0.25)
            self.add_box(mat_frame, cx, y0 + door_h * 0.5, cz + dl, thick + 0.06, door_h, 0.10, 0.4)
            self.add_box(mat_frame, cx, y0 + door_h * 0.5, cz + dr, thick + 0.06, door_h, 0.10, 0.4)
            self.add_box(mat_frame, cx, y0 + door_h + 0.05, cz + door_offset, thick + 0.06, 0.10, door_w + 0.16, 0.4)

    def add_arch_bay(self, mat_wall: str, mat_trim: str, cx: float, y0: float, cz: float,
                     bay_w: float, bay_h: float, depth: float, arch_w: float, spring_h: float,
                     axis: str = "z", segs: int = 14):
        """True open walkable semicircular archway with dark/cream trim ring & spandrel masonry."""
        r = arch_w * 0.5
        pier_w = max(0.15, (bay_w - arch_w) * 0.5)
        y_top = y0 + bay_h
        y_spring = y0 + spring_h
        hd = depth * 0.5

        def pt(u, y, v):
            return (cx + u, y, cz + v) if axis == "z" else (cx + v, y, cz + u)

        for sign in (-1.0, 1.0):
            uc = sign * (r + pier_w * 0.5)
            if axis == "z":
                self.add_box(mat_wall, cx + uc, y0 + spring_h * 0.5, cz, pier_w, spring_h, depth, 0.25)
                self.add_box(mat_trim, cx + sign * (r + 0.06), y0 + spring_h * 0.5, cz, 0.12, spring_h, depth + 0.08, 0.4)
            else:
                self.add_box(mat_wall, cx, y0 + spring_h * 0.5, cz + uc, depth, spring_h, pier_w, 0.25)
                self.add_box(mat_trim, cx, y0 + spring_h * 0.5, cz + sign * (r + 0.06), depth + 0.08, spring_h, 0.12, 0.4)

        u_l, u_r = -bay_w * 0.5, +bay_w * 0.5
        for i in range(segs):
            a0 = math.pi * (1.0 - i / segs)
            a1 = math.pi * (1.0 - (i + 1) / segs)
            u0, ay0 = r * math.cos(a0), y_spring + r * math.sin(a0)
            u1, ay1 = r * math.cos(a1), y_spring + r * math.sin(a1)
            tu0 = u_l if i == 0 else u0
            tu1 = u_r if i == segs - 1 else u1

            if axis == "z":
                self.add_quad(mat_wall, pt(u0, ay0, +hd), pt(u1, ay1, +hd), pt(tu1, y_top, +hd), pt(tu0, y_top, +hd), 0.25)
                self.add_quad(mat_wall, pt(u1, ay1, -hd), pt(u0, ay0, -hd), pt(tu0, y_top, -hd), pt(tu1, y_top, -hd), 0.25)
                self.add_quad(mat_trim, pt(u0, ay0, -hd), pt(u1, ay1, -hd), pt(u1, ay1, +hd), pt(u0, ay0, +hd), 0.35)
            else:
                self.add_quad(mat_wall, pt(u1, ay1, +hd), pt(u0, ay0, +hd), pt(tu0, y_top, +hd), pt(tu1, y_top, +hd), 0.25)
                self.add_quad(mat_wall, pt(u0, ay0, -hd), pt(u1, ay1, -hd), pt(tu1, y_top, -hd), pt(tu0, y_top, -hd), 0.25)
                self.add_quad(mat_trim, pt(u1, ay1, -hd), pt(u0, ay0, -hd), pt(u0, ay0, +hd), pt(u1, ay1, +hd), 0.35)

            # Continuous dark-trimmed arch band along extrados
            self.add_beam(mat_trim, pt(u0, ay0, 0.0), pt(u1, ay1, 0.0), depth + 0.10, 0.14, 0.4)

        if axis == "z":
            self.add_box(mat_wall, cx - r - pier_w * 0.5, (y_spring + y_top) * 0.5, cz, pier_w, y_top - y_spring, depth, 0.25)
            self.add_box(mat_wall, cx + r + pier_w * 0.5, (y_spring + y_top) * 0.5, cz, pier_w, y_top - y_spring, depth, 0.25)
        else:
            self.add_box(mat_wall, cx, (y_spring + y_top) * 0.5, cz - r - pier_w * 0.5, depth, y_top - y_spring, pier_w, 0.25)
            self.add_box(mat_wall, cx, (y_spring + y_top) * 0.5, cz + r + pier_w * 0.5, depth, y_top - y_spring, pier_w, 0.25)

    def add_staircase(self, mat_step: str, mat_rail: str, x0: float, y0: float, z0: float,
                      width: float, total_rise: float, total_run: float, n_steps: int,
                      dir_z: float = -1.0):
        """Walkable 1:1 interior/exterior staircase with risers, treads, stringers & handrails."""
        step_h = total_rise / n_steps
        step_d = total_run / n_steps
        for i in range(n_steps):
            sy = y0 + (i + 0.5) * step_h
            sz = z0 + dir_z * (i + 0.5) * step_d
            self.add_box(mat_step, x0, sy, sz, width, step_h, step_d + 0.04, 0.35)
        # Twin side handrails
        z_end = z0 + dir_z * total_run
        for s in (-1.0, 1.0):
            rx = x0 + s * (width * 0.5 - 0.06)
            self.add_beam(mat_rail, (rx, y0 + 0.95, z0), (rx, y0 + total_rise + 0.95, z_end), 0.06, 0.06)
            for k in range(5):
                t = k / 4.0
                self.add_cylinder(mat_rail, rx, y0 + total_rise * t, z0 + dir_z * total_run * t, 0.03, 0.03, 0.95, 6)

    def add_potted_palm(self, cx: float, y0: float, cz: float, scale: float = 1.0, seed: int = 0):
        """Terracotta planter pot + sculpted tropical palm trunk & arched green fronds."""
        # Fluted terracotta pot + rim
        self.add_cylinder("village_red_brick", cx, y0, cz, 0.34 * scale, 0.48 * scale, 0.68 * scale, 12, 0.45)
        self.add_ring("village_red_brick", cx, y0 + 0.62 * scale, cz, 0.40 * scale, 0.53 * scale, 0.12 * scale, 12, 0.5)
        # Slender palm trunk
        self.add_cylinder("warm_wood", cx, y0 + 0.65 * scale, cz, 0.14 * scale, 0.10 * scale, 1.45 * scale, 8, 0.5)
        # 10 gracefully arching 3-segment palm fronds radiating outward
        top_y = y0 + 2.05 * scale
        for i in range(10):
            ang = 2.0 * math.pi * i / 10.0 + seed * 0.4
            ca, sa = math.cos(ang), math.sin(ang)
            lift = 0.58 if i % 2 == 0 else 0.36
            p0 = (cx, top_y, cz)
            p1 = (cx + 0.52 * scale * ca, top_y + lift * scale, cz + 0.52 * scale * sa)
            p2 = (cx + 1.05 * scale * ca, top_y + (lift - 0.16) * scale, cz + 1.05 * scale * sa)
            p3 = (cx + 1.48 * scale * ca, top_y + (lift - 0.58) * scale, cz + 1.48 * scale * sa)
            self.add_beam("palm_green", p0, p1, 0.22 * scale, 0.05 * scale, 0.5)
            self.add_beam("palm_green", p1, p2, 0.20 * scale, 0.045 * scale, 0.5)
            self.add_beam("palm_green", p2, p3, 0.13 * scale, 0.035 * scale, 0.5)

    def add_lush_jacaranda(self, cx: float, y0: float, cz: float, scale: float = 1.0, seed: int = 0):
        self.add_cylinder("warm_wood", cx, y0, cz, 0.34 * scale, 0.20 * scale, 2.2 * scale, 10, 0.4)
        top_t = (cx, y0 + 2.05 * scale, cz)
        for idx in range(5):
            ang = idx * (2.0 * math.pi / 5.0) + seed * 0.7
            dist = (1.3 + 0.2 * (idx % 2)) * scale
            end_p = (cx + dist * math.cos(ang), y0 + (3.2 + 0.25 * (idx % 2)) * scale, cz + dist * math.sin(ang))
            self.add_beam("warm_wood", top_t, end_p, 0.14 * scale, 0.14 * scale, 0.4)
            self.add_ellipsoid("bright_jacaranda", end_p[0], end_p[1] + 0.35 * scale, end_p[2],
                               1.5 * scale, 1.0 * scale, 1.5 * scale, 10, 5, 0.35)
        self.add_ellipsoid("bright_jacaranda", cx, y0 + 4.25 * scale, cz, 2.05 * scale, 1.3 * scale, 2.05 * scale, 12, 6, 0.35)


# ===========================================================================
# 1. SAM LEVY'S VILLAGE CLOCK ARCADE — EXACT PHOTO REFERENCE + WALKABLE 1:1 INTERIOR
# ===========================================================================

def build_sam_levys_clock_tower(mat_lib: dict):
    b = WalkableArchBuilder()

    b.register_custom_material("village_red_brick", make_village_red_brick(512))
    b.register_custom_material("cream_plaster", make_cream_plaster(512))
    b.register_custom_material("dark_roof", make_dark_standing_seam_roof(512))
    b.register_custom_material("terracotta_tile", make_terracotta_floor_tile(512))
    b.register_custom_material("sandstone", make_sunlit_sandstone(512))
    b.register_custom_material("turquoise_water", make_turquoise_fountain_water(512))
    b.register_custom_material("water_jet", make_water_jet_foam(128))
    b.register_custom_material("palm_green", make_palm_frond_green(256))
    b.register_custom_material("dark_frame", make_dark_window_frame(256))
    b.register_custom_material("multipane_glass", make_multipane_window_glass(512))
    b.register_custom_material("interior_tile", make_interior_tile_floor(512))
    b.register_custom_material("wall_clock", make_sam_levys_wall_clock(512))
    b.register_custom_material("gilded_gold", make_gilded_gold(256))
    b.register_custom_material("bright_jacaranda", make_bright_jacaranda(512))
    b.register_custom_material("flower_bed", make_flower_bed(256))
    b.register_custom_material(
        "sam_levys_sign",
        make_crisp_sign_material(
            "SAM LEVY'S VILLAGE",
            "BORROWDALE  •  HARARE",
            bg_rgb=(26, 36, 30),
            fg_rgb=(252, 224, 128),
            sub_rgb=(242, 238, 224),
            border_rgb=(220, 186, 92),
        ),
    )

    # 1:1 METER SCALE LAYOUT:
    # Arcade building: X in [-14.0, +14.0] (28m wide), Z in [-6.0, +6.0] (12m deep)
    #   Front arcade colonnade at Z = +5.8m (center bay projects to Z = +6.3m)
    #   Shopfront interior wall at Z = +3.2m (2.6m covered walkway)
    #   Rear building wall at Z = -5.8m
    #   Ground floor: Y = 0.0 to 4.1m | 2nd floor: Y = 4.1m to 8.2m | Sloped roof: Y = 8.2m to 11.8m
    # Front Courtyard + Fountain: Z in [+6.0, +19.5m], X in [-16.5, +16.5] (33m wide)

    # -----------------------------------------------------------------------
    # 1. Terracotta Tile Courtyard Walkways & Stepped Stone Turquoise Fountain
    # -----------------------------------------------------------------------
    # Main sunlit sandstone courtyard slab (ZERO black ground planes!)
    b.add_box("sandstone", 0.0, -0.15, 6.2, 34.0, 0.30, 29.0, 0.20)
    # Warm terracotta tile walkways flanking the fountain & running into the arcade
    b.add_box("terracotta_tile", -8.8, 0.015, 13.0, 11.4, 0.03, 14.5, 0.28)
    b.add_box("terracotta_tile", +8.8, 0.015, 13.0, 11.4, 0.03, 14.5, 0.28)
    b.add_box("terracotta_tile", 0.0, 0.015, 18.4, 32.0, 0.03, 3.6, 0.28)
    # Raised sandstone courtyard curbs
    for s in (-1.0, 1.0):
        b.add_box("sandstone", s * 16.8, 0.10, 6.2, 0.40, 0.24, 29.0, 0.3)

    # Stepped Stone-Rimmed Turquoise Courtyard Fountain running directly into the central archway!
    # Elongated stepped basin from Z = +7.2m to Z = +16.4m (width 5.4m)
    fz0, fz1 = 7.2, 16.4
    fc_z = 0.5 * (fz0 + fz1)  # 11.8m
    f_len = fz1 - fz0         # 9.2m
    # Outer stepped sandstone plinth base
    b.add_box("sandstone", 0.0, 0.14, fc_z, 6.2, 0.28, f_len + 0.8, 0.3)
    # 4 hollow basin perimeter walls (stone-rimmed, y=0.28 to 0.82)
    b.add_box("sandstone", -2.55, 0.56, fc_z, 0.45, 0.56, f_len, 0.35)
    b.add_box("sandstone", +2.55, 0.56, fc_z, 0.45, 0.56, f_len, 0.35)
    b.add_box("sandstone", 0.0, 0.56, fz0 + 0.22, 5.55, 0.56, 0.45, 0.35)
    b.add_box("sandstone", 0.0, 0.56, fz1 - 0.22, 5.55, 0.56, 0.45, 0.35)
    # Molded cream coping cap around basin rim
    b.add_box("cream_plaster", -2.55, 0.87, fc_z, 0.58, 0.09, f_len + 0.12, 0.4)
    b.add_box("cream_plaster", +2.55, 0.87, fc_z, 0.58, 0.09, f_len + 0.12, 0.4)
    b.add_box("cream_plaster", 0.0, 0.87, fz0 + 0.22, 5.68, 0.09, 0.58, 0.4)
    b.add_box("cream_plaster", 0.0, 0.87, fz1 - 0.22, 5.68, 0.09, 0.58, 0.4)
    # Sparkling turquoise water surface inside the stone basin
    b.add_box("turquoise_water", 0.0, 0.66, fc_z, 4.68, 0.08, f_len - 0.88, 0.35)

    # Stepped central stone cascade tiers & multiple arcing water jets running toward the archway!
    for idx, (tz, th) in enumerate([(8.8, 0.62), (11.8, 0.48), (14.6, 0.36)]):
        b.add_box("sandstone", 0.0, 0.68 + th * 0.5, tz, 1.35, th, 1.35, 0.4)
        b.add_cylinder("gilded_gold", 0.0, 0.68 + th, tz, 0.12, 0.06, 0.28, 10)
        # Vertical central fountain plume
        b.add_cylinder("water_jet", 0.0, 0.92 + th, tz, 0.08, 0.22, 1.35 - idx * 0.18, 10, 0.6)
        # 4 side arcing water jets from each nozzle splashing into the turquoise pool
        for sx in (-1.0, 1.0):
            p_nozzle = (0.0, 0.92 + th, tz)
            p_peak = (sx * 0.95, 1.82 + th * 0.6, tz)
            p_splash = (sx * 1.75, 0.72, tz)
            b.add_beam("water_jet", p_nozzle, p_peak, 0.07, 0.07)
            b.add_beam("water_jet", p_peak, p_splash, 0.07, 0.07)
            b.add_ring("water_jet", sx * 1.75, 0.68, tz, 0.12, 0.28, 0.05, 10)

    # Potted Palms lining both sides of the courtyard fountain & archway!
    for sx in (-1.0, 1.0):
        for pz, sd in [(7.6, 0), (11.4, 2), (15.2, 4), (17.6, 1)]:
            b.add_potted_palm(sx * 3.85, 0.0, pz, scale=1.08, seed=sd)
        # Additional potted palms flanking outer courtyard arcade bays
        b.add_potted_palm(sx * 12.2, 0.0, 8.2, scale=1.12, seed=3)
        b.add_potted_palm(sx * 14.2, 0.0, 14.8, scale=1.05, seed=5)
        # Courtyard benches, bistro tables & streetlamps
        b.add_bench(sx * 7.8, 0.0, 11.8, rot_90=True)
        b.add_bench(sx * 7.8, 0.0, 15.6, rot_90=False)
        b.add_streetlamp(sx * 10.6, 0.0, 14.2, height=4.6)
        b.add_streetlamp(sx * 6.2, 0.0, 18.0, height=4.6)
        # Raised sandstone flower planters flanking outer arcade
        b.add_box("sandstone", sx * 12.2, 0.30, 11.8, 2.4, 0.60, 2.4, 0.35)
        b.add_box("flower_bed", sx * 12.2, 0.65, 11.8, 2.1, 0.28, 2.1, 0.5)
        # Lush corner Jacarandas framing the village plaza
        b.add_lush_jacaranda(sx * 14.6, 0.0, 17.8, scale=1.10, seed=int(sx + 3))

    # -----------------------------------------------------------------------
    # 2. Ground Floor (Y = 0.0 to 4.1m): Open Arched Arcade & Hollow Shops
    # -----------------------------------------------------------------------
    y1_top = 4.10
    # Tiled ground-floor slab spanning entire arcade + shops (walkable!)
    b.add_box("terracotta_tile", 0.0, 0.02, 4.5, 28.2, 0.04, 3.8, 0.28)
    b.add_box("interior_tile", 0.0, 0.02, -1.3, 27.8, 0.04, 9.2, 0.28)

    # FRONT FACADE GROUND-FLOOR OPEN ARCHWAYS (5 bays: wide dark-trimmed semicircular arches!)
    # Center archway projects slightly forward to Z = +6.2m (3.8m wide x 3.45m crown height -> 3.2m+ clearance!)
    b.add_arch_bay("village_red_brick", "dark_frame", 0.0, 0.0, 6.20, 6.8, y1_top, 0.52, 3.8, 1.55, axis="z", segs=16)
    # Side returns connecting projecting center bay (Z=6.2) back to main arcade plane (Z=5.7)
    for sx in (-1.0, 1.0):
        b.add_box("village_red_brick", sx * 3.4, y1_top * 0.5, 5.95, 0.45, y1_top, 0.65, 0.25)

    # Flanking 2 open arched bays on each side (X = +/- 5.8m and +/- 10.8m, at Z = +5.7m)
    for ax in (-10.8, -5.8, +5.8, +10.8):
        b.add_arch_bay("village_red_brick", "dark_frame", ax, 0.0, 5.70, 5.0, y1_top, 0.48, 3.4, 1.65, axis="z", segs=14)

    # Open side-end archways on the East & West ends of the covered walkway (Z = 4.45m)
    for sx in (-1.0, 1.0):
        b.add_arch_bay("village_red_brick", "dark_frame", sx * 13.6, 0.0, 4.45, 2.7, y1_top, 0.44, 1.9, 2.2, axis="x", segs=10)

    # Heritage "SAM LEVY'S VILLAGE" sign mounted neatly above the central archway lintel
    b.add_box("dark_frame", 0.0, 3.82, 6.52, 4.4, 0.72, 0.14, 0.4)
    b.add_uv_quad("sam_levys_sign", (-2.12, 3.50, 6.60), (+2.12, 3.50, 6.60), (+2.12, 4.14, 6.60), (-2.12, 4.14, 6.60))

    # HOLLOW WALKABLE INTERIOR: Shopfront walls (Z = +3.1m), Central Passage, 4 Shops & Back Rooms!
    # Central walkable through-passage walls (X = -2.2m and +2.2m, Z = -5.8m to +3.1m) with open side shop doorways!
    b.add_wall_with_doorway("cream_plaster", "dark_frame", -2.2, 0.0, -1.35, 8.9, y1_top, 0.26, 1.6, 2.4, axis="x", door_offset=1.8)
    b.add_wall_with_doorway("cream_plaster", "dark_frame", +2.2, 0.0, -1.35, 8.9, y1_top, 0.26, 1.6, 2.4, axis="x", door_offset=1.8)

    # Front boutique shopfront walls along Z = +3.1m (2 shops left, 2 shops right) with 2.4m-tall open doorways!
    for sx_shop in (-10.8, -5.8, +5.8, +10.8):
        b.add_wall_with_doorway("cream_plaster", "dark_frame", sx_shop, 0.0, 3.10, 4.9, y1_top, 0.28, 1.6, 2.45, axis="z", door_offset=-0.8)
        # Large shopfront display window beside each open shop doorway
        b.add_box("multipane_glass", sx_shop + 1.15, 1.75, 3.12, 1.85, 2.2, 0.08, 0.4)
        # Interior back-room dividing wall at Z = -1.8m with open doorway into back stockroom
        if sx_shop != +5.8:  # Leave +5.8 rear bay open for the interior stairwell!
            b.add_wall_with_doorway("cream_plaster", "dark_frame", sx_shop, 0.0, -1.80, 4.8, y1_top, 0.22, 1.3, 2.35, axis="z", door_offset=0.6)
        # Interior Boutique Shop Counters & Wall Shelving (visible inside every hollow shop!)
        b.add_box("warm_wood", sx_shop + 0.85, 0.52, 0.45, 2.4, 1.04, 0.72, 0.45)
        b.add_box("sandstone", sx_shop + 0.85, 1.07, 0.45, 2.52, 0.07, 0.82, 0.45)
        b.add_box("warm_wood", sx_shop - 1.95, 1.35, 0.35, 0.42, 2.3, 2.8, 0.45)

    # Dividers between outer & inner shops (X = -8.3m, +8.3m) and outer E/W building walls (X = +/- 13.6m)
    for dx in (-8.3, +8.3):
        b.add_box("cream_plaster", dx, y1_top * 0.5, -1.35, 0.24, y1_top, 8.9, 0.25)
    for sx in (-1.0, 1.0):
        b.add_box("village_red_brick", sx * 13.6, y1_top * 0.5, -1.35, 0.42, y1_top, 8.9, 0.25)

    # Rear building wall at Z = -5.8m with open rear archway aligned with the central through-passage!
    b.add_arch_bay("village_red_brick", "dark_frame", 0.0, 0.0, -5.80, 6.8, y1_top, 0.44, 3.6, 1.60, axis="z", segs=14)
    for rx in (-10.8, -5.8, +5.8, +10.8):
        b.add_wall_with_doorway("village_red_brick", "dark_frame", rx, 0.0, -5.80, 5.0, y1_top, 0.40, 1.4, 2.35, axis="z", door_offset=0.0)

    # WALKABLE INTERIOR STAIRWELL (in bay X = +3.6 to +5.4, climbing from Z = +0.5 back to Z = -4.5, Y = 0.0 -> 4.1m)
    b.add_staircase("sandstone", "dark_frame", 4.4, 0.0, 0.4, width=1.65, total_rise=4.10, total_run=4.8, n_steps=16, dir_z=-1.0)

    # -----------------------------------------------------------------------
    # 3. Second Floor (Y = 4.1m to 8.2m): Red Brick, Cream Pilasters, Multipane Windows & Wall Clock
    # -----------------------------------------------------------------------
    y2_0 = 4.10
    y2_h = 4.10
    y2_1 = y2_0 + y2_h  # 8.20m

    # 2nd-floor slab WITH genuine stairwell cutout around X=[3.3, 5.5], Z=[-4.8, +0.6]!
    b.add_box("interior_tile", -5.2, y2_0 + 0.12, 0.2, 17.0, 0.24, 11.8, 0.25)  # Left + center slab
    b.add_box("interior_tile", +9.6, y2_0 + 0.12, 0.2, 8.2, 0.24, 11.8, 0.25)   # Right wing slab
    b.add_box("interior_tile", +4.4, y2_0 + 0.12, 3.3, 2.4, 0.24, 5.4, 0.25)    # Front of stairwell
    b.add_box("interior_tile", +4.4, y2_0 + 0.12, -5.3, 2.4, 0.24, 1.0, 0.25)   # Back landing of stairwell
    # Safety railing around open stairwell on 2nd floor
    b.add_beam("dark_frame", (3.4, y2_0 + 1.15, 0.6), (3.4, y2_0 + 1.15, -4.6), 0.07, 0.07)
    b.add_beam("dark_frame", (5.4, y2_0 + 1.15, 0.6), (5.4, y2_0 + 1.15, -4.6), 0.07, 0.07)

    # Cream horizontal string-course belt between Story 1 and Story 2
    b.add_box("cream_plaster", 0.0, y2_0 + 0.14, 6.02, 27.9, 0.28, 0.56, 0.3)
    b.add_box("cream_plaster", 0.0, y2_0 + 0.14, 6.38, 7.2, 0.28, 0.52, 0.3)

    # FRONT FACADE STORY 2:
    # Center Red-Brick Wall Bay (projecting to Z = +6.2m) holding the LARGE ROUND WHITE-RINGED CLOCK!
    b.add_box("village_red_brick", 0.0, y2_0 + y2_h * 0.5, 6.20, 6.8, y2_h, 0.48, 0.24)
    # Raised central red-brick clock gable pediment above eaves (up to Y = 9.9m)
    b.add_box("village_red_brick", 0.0, y2_1 + 0.72, 6.20, 6.6, 1.44, 0.46, 0.24)
    b.add_beam("cream_plaster", (-3.55, y2_1 + 1.42, 6.32), (0.0, y2_1 + 2.45, 6.32), 0.42, 0.24)
    b.add_beam("cream_plaster", (+3.55, y2_1 + 1.42, 6.32), (0.0, y2_1 + 2.45, 6.32), 0.42, 0.24)
    # Fill red-brick gable triangle under pediment
    b.add_tri("village_red_brick", (-3.3, y2_1 + 1.42, 6.42), (+3.3, y2_1 + 1.42, 6.42), (0.0, y2_1 + 2.38, 6.42), 0.25)

    # LARGE ROUND WHITE-RINGED ROMAN-NUMERAL CLOCK mounted directly on upper red-brick center wall!
    clk_y, clk_r, clk_z = 6.55, 1.52, 6.48
    b.add_uv_quad("wall_clock", (-clk_r, clk_y - clk_r, clk_z), (+clk_r, clk_y - clk_r, clk_z),
                  (+clk_r, clk_y + clk_r, clk_z), (-clk_r, clk_y + clk_r, clk_z))
    # 3D white molded circular ring frame proud of the brick wall
    for i in range(24):
        a0 = 2.0 * math.pi * i / 24.0
        a1 = 2.0 * math.pi * (i + 1) / 24.0
        p0 = (1.46 * math.cos(a0), clk_y + 1.46 * math.sin(a0), clk_z + 0.04)
        p1 = (1.46 * math.cos(a1), clk_y + 1.46 * math.sin(a1), clk_z + 0.04)
        b.add_beam("cream_plaster", p0, p1, 0.16, 0.16, 0.4)

    # Flanking 2nd-floor red-brick facade bays with LARGE DARK-FRAMED MULTIPANE UPPER WINDOWS!
    for wx in (-10.8, -5.8, +5.8, +10.8):
        # Upper red-brick spandrel wall framing each large multipane window
        b.add_box("village_red_brick", wx, y2_0 + 0.48, 5.70, 5.0, 0.96, 0.42, 0.24)
        b.add_box("village_red_brick", wx, y2_1 - 0.36, 5.70, 5.0, 0.72, 0.42, 0.24)
        for sx_w in (-1.0, 1.0):
            b.add_box("village_red_brick", wx + sx_w * 2.05, y2_0 + y2_h * 0.5, 5.70, 0.90, y2_h, 0.42, 0.24)
        # Cream stone window sill & lintel
        b.add_box("cream_plaster", wx, y2_0 + 0.98, 5.84, 3.45, 0.16, 0.32, 0.35)
        b.add_box("cream_plaster", wx, y2_1 - 0.72, 5.80, 3.45, 0.16, 0.26, 0.35)
        # Large dark-framed 3x4 multipane window (3.2m wide x 2.45m tall!)
        b.add_box("dark_frame", wx, y2_0 + 2.22, 5.72, 3.24, 2.46, 0.18, 0.4)
        b.add_uv_quad("multipane_glass", (wx - 1.54, y2_0 + 1.06, 5.83), (wx + 1.54, y2_0 + 1.06, 5.83),
                      (wx + 1.54, y2_0 + 3.38, 5.83), (wx - 1.54, y2_0 + 3.38, 5.83))

    # Signature FULL-HEIGHT VERTICAL CREAM PLASTER PILASTERS across the entire front facade!
    for px in (-13.45, -8.30, -3.45, +3.45, +8.30, +13.45):
        pz = 6.32 if abs(px) < 4.0 else 5.84
        # Base plinth + full-height cream pilaster shaft + molded capital
        b.add_box("sandstone", px, 0.45, pz, 0.78, 0.90, 0.46, 0.35)
        b.add_box("cream_plaster", px, 4.25, pz, 0.64, 7.60, 0.36, 0.30)
        b.add_box("cream_plaster", px, 8.12, pz, 0.84, 0.28, 0.48, 0.35)

    # 2nd-floor side & rear walls (hollow interior offices with desks & corridor!)
    for sx in (-1.0, 1.0):
        b.add_box("village_red_brick", sx * 13.6, y2_0 + y2_h * 0.5, -0.05, 0.42, y2_h, 11.7, 0.24)
    b.add_box("village_red_brick", 0.0, y2_0 + y2_h * 0.5, -5.80, 27.6, y2_h, 0.42, 0.24)
    # 2nd-floor interior office corridor partition wall at Z = +1.0m with open doorways into 3 office suites
    for ox in (-9.0, 0.0, +9.5):
        b.add_wall_with_doorway("cream_plaster", "dark_frame", ox, y2_0 + 0.24, 1.0, 8.2, y2_h - 0.24, 0.22, 1.4, 2.35, axis="z", door_offset=0.0)
        # Interior office desk visible in cutaway
        b.add_box("warm_wood", ox, y2_0 + 0.98, 3.6, 2.2, 0.08, 1.0, 0.4)
        for lx in (-0.95, 0.95):
            b.add_box("dark_frame", ox + lx, y2_0 + 0.60, 3.6, 0.08, 0.72, 0.85, 0.4)

    # -----------------------------------------------------------------------
    # 4. Dark Sloped Standing-Seam Roof & Cream Overhanging Eaves (Y = 8.2 to 11.8m)
    # -----------------------------------------------------------------------
    b.add_box("cream_plaster", 0.0, y2_1 + 0.16, 0.1, 28.6, 0.32, 13.0, 0.3)
    # Sloped hipped standing-seam roof planes (strictly outward upward normals!)
    rx0, rx1 = 14.4, 10.6
    rz_f, rz_b = 6.65, -6.45
    y_eave, y_ridge = y2_1 + 0.30, 11.85
    # Front roof slope (+Z)
    b.add_quad("dark_roof", (-rx0, y_eave, rz_f), (+rx0, y_eave, rz_f), (+rx1, y_ridge, 0.1), (-rx1, y_ridge, 0.1), 0.28)
    # Back roof slope (-Z)
    b.add_quad("dark_roof", (+rx0, y_eave, rz_b), (-rx0, y_eave, rz_b), (-rx1, y_ridge, 0.1), (+rx1, y_ridge, 0.1), 0.28)
    # Right hip (+X)
    b.add_tri("dark_roof", (+rx0, y_eave, rz_f), (+rx0, y_eave, rz_b), (+rx1, y_ridge, 0.1), 0.28)
    # Left hip (-X)
    b.add_tri("dark_roof", (-rx0, y_eave, rz_b), (-rx0, y_eave, rz_f), (-rx1, y_ridge, 0.1), 0.28)
    # Ridge cap & raised standing-seam ribs along front slope
    b.add_beam("dark_frame", (-rx1, y_ridge + 0.05, 0.1), (+rx1, y_ridge + 0.05, 0.1), 0.24, 0.20)
    for rx_rib in np.linspace(-10.2, 10.2, 17):
        b.add_beam("dark_frame", (rx_rib, y_eave + 0.06, rz_f - 0.1), (rx_rib, y_ridge + 0.04, 0.1), 0.07, 0.08)

    out_path = os.path.join(OUT_DIR, "sam_levys_clock_tower.glb")
    tris, nbytes, ntex = b.export_glb(out_path, "SamLevysVillageClockArcade", mat_lib)
    print(f"[OK] {out_path} -> {tris:,} tris | {nbytes:,} bytes | {ntex} PBR textures")
    return out_path, tris, nbytes, ntex


# ===========================================================================
# 2. BORROWDALE PARK RACECOURSE GRANDSTAND — REFERENCE + WALKABLE 1:1 INTERIOR
# ===========================================================================

def build_borrowdale_racecourse_grandstand(mat_lib: dict):
    b = WalkableArchBuilder()

    b.register_custom_material("lush_turf", make_lush_turf(512))
    b.register_custom_material("white_wood", make_white_wood(256))
    b.register_custom_material("sandstone", make_sunlit_sandstone(512))
    b.register_custom_material("terracotta_tile", make_terracotta_floor_tile(512))
    b.register_custom_material("interior_tile", make_interior_tile_floor(512))
    b.register_custom_material("village_red_brick", make_village_red_brick(512))
    b.register_custom_material("cream_plaster", make_cream_plaster(512))
    b.register_custom_material("bright_roof", make_bright_roof(512))
    b.register_custom_material("stadium_seating", make_stadium_seating(512))
    b.register_custom_material("vip_glass", make_vip_glass(512))
    b.register_custom_material("gilded_gold", make_gilded_gold(256))
    b.register_custom_material("floodlight_lens", make_floodlight_lens(256))
    b.register_custom_material("bright_jacaranda", make_bright_jacaranda(512))
    b.register_custom_material("flower_bed", make_flower_bed(256))
    b.register_custom_material("dark_frame", make_dark_window_frame(256))
    b.register_custom_material(
        "borrowdale_fascia_sign",
        make_crisp_sign_material(
            "BORROWDALE PARK",
            "MASHONALAND TURF CLUB  •  GRANDSTAND",
            bg_rgb=(18, 62, 38),
            fg_rgb=(255, 228, 122),
            sub_rgb=(245, 248, 242),
            border_rgb=(232, 196, 92),
        ),
    )
    b.register_custom_material("tote_scoreboard", make_tote_scoreboard_material(1024, 512))
    b.register_custom_material(
        "tote_hall_sign",
        make_crisp_sign_material(
            "TOTALISATOR  •  BETTING HALL",
            "WIN  •  PLACE  •  SWINGER  •  QUARTET",
            bg_rgb=(18, 52, 34),
            fg_rgb=(255, 224, 118),
            sub_rgb=(230, 244, 234),
            border_rgb=(218, 184, 88),
        ),
    )

    stand_w = 52.0
    half_w = stand_w * 0.5  # 26.0m

    # -----------------------------------------------------------------------
    # 1. Sunlit Turf Track, White Running Rails, Paddock Fencing (ZERO Black Ground!)
    # -----------------------------------------------------------------------
    b.add_box("lush_turf", 0.0, -0.10, 19.2, 78.0, 0.20, 12.6, 0.14)
    b.add_box("sandstone", 0.0, -0.07, 9.8, 74.0, 0.20, 6.8, 0.18)
    b.add_box("lush_turf", 0.0, -0.10, -14.5, 78.0, 0.20, 13.0, 0.16)
    b.add_box("sandstone", 0.0, -0.04, -12.8, 58.0, 0.14, 7.6, 0.20)
    for sx in (-1.0, 1.0):
        b.add_box("lush_turf", sx * 32.5, -0.10, -0.5, 13.0, 0.20, 15.0, 0.16)

    # White painted wooden running rails along track
    for z_rail in (13.1, 25.1):
        for rx in np.linspace(-37.5, 37.5, 39):
            b.add_box("white_wood", rx, 0.58, z_rail, 0.12, 1.16, 0.12, 0.5)
        b.add_beam("white_wood", (-37.5, 1.12, z_rail), (37.5, 1.12, z_rail), 0.14, 0.16)
        b.add_beam("white_wood", (-37.5, 0.62, z_rail), (37.5, 0.62, z_rail), 0.10, 0.12)

    # White paddock fencing
    for sx in (-1.0, 1.0):
        xo = sx * 37.5
        for rz in np.linspace(-20.0, 12.5, 14):
            b.add_box("white_wood", xo, 0.58, rz, 0.12, 1.16, 0.12, 0.5)
        b.add_beam("white_wood", (xo, 1.10, -20.0), (xo, 1.10, 12.5), 0.12, 0.14)
        b.add_beam("white_wood", (xo, 0.62, -20.0), (xo, 0.62, 12.5), 0.10, 0.10)

    # Winner's Podium (front-left) + Trackside Tote Scoreboard (front-right)
    wx, wz = -19.5, 10.6
    b.add_box("sandstone", wx, 0.16, wz, 6.2, 0.32, 3.2, 0.3)
    b.add_box("flower_bed", wx, 0.34, wz - 1.35, 5.8, 0.42, 0.45, 0.5)
    b.add_box("white_wood", wx, 0.68, wz + 0.15, 1.65, 0.72, 1.45, 0.4)
    b.add_box("gilded_gold", wx, 1.06, wz + 0.15, 1.72, 0.08, 1.52, 0.5)
    b.add_box("white_wood", wx - 1.72, 0.54, wz + 0.15, 1.55, 0.46, 1.40, 0.4)
    b.add_box("white_wood", wx + 1.72, 0.46, wz + 0.15, 1.55, 0.30, 1.40, 0.4)
    for ox in (-2.6, 2.6):
        b.add_box("white_wood", wx + ox, 1.65, wz - 1.1, 0.22, 2.8, 0.22, 0.4)
    b.add_box("white_wood", wx, 3.05, wz - 1.1, 5.6, 0.28, 0.30, 0.4)

    sbx, sbz = 18.8, 10.8
    b.add_box("sandstone", sbx, 0.35, sbz, 7.6, 0.70, 1.6, 0.3)
    for ox in (-2.9, 2.9):
        b.add_box("brushed_steel", sbx + ox, 2.55, sbz, 0.38, 4.1, 0.42, 0.35)
    b.add_box("dark_frame", sbx, 4.45, sbz, 7.8, 3.85, 0.42, 0.35)
    b.add_box("gilded_gold", sbx, 6.45, sbz, 8.0, 0.18, 0.48, 0.4)
    b.add_uv_quad("tote_scoreboard", (sbx - 3.75, 2.62, sbz + 0.23), (sbx + 3.75, 2.62, sbz + 0.23),
                  (sbx + 3.75, 6.28, sbz + 0.23), (sbx - 3.75, 6.28, sbz + 0.23))
    b.add_uv_quad("tote_scoreboard", (sbx + 3.75, 2.62, sbz - 0.23), (sbx - 3.75, 2.62, sbz - 0.23),
                  (sbx - 3.75, 6.28, sbz - 0.23), (sbx + 3.75, 6.28, sbz - 0.23))

    # -----------------------------------------------------------------------
    # 2. WALKABLE HOLLOW GROUND-FLOOR BETTING HALL, TICKET COUNTERS & BAR/LOUNGE
    # -----------------------------------------------------------------------
    # Ground-floor interior concourse tiled slab (X: -26 to +26, Z: -14.5 to +6.5 -> completely hollow!)
    b.add_box("interior_tile", 0.0, 0.02, -4.0, 52.0, 0.04, 21.0, 0.24)

    # Rear Arched Betting Hall Entrance Wall (Z = -14.4m): 8 wide open walkable arches (3.9m x 3.4m)!
    z_arc = -14.4
    num_arcades = 8
    arc_bay_w = stand_w / num_arcades
    for i in range(num_arcades):
        ax = -half_w + (i + 0.5) * arc_bay_w
        b.add_arch_bay("village_red_brick", "cream_plaster", ax, 0.0, z_arc, arc_bay_w, 4.4, 0.62, 3.9, 1.55, axis="z", segs=12)
        # Upper mezzanine arched windows
        b.add_arch_bay("cream_plaster", "village_red_brick", ax, 4.55, z_arc, arc_bay_w, 4.2, 0.50, 3.4, 1.85, axis="z", segs=10)
        b.add_box("vip_glass", ax, 6.2, z_arc + 0.30, 3.45, 3.0, 0.10, 0.35)

    # Rear TOTALISATOR • BETTING HALL signboard over center entrance
    b.add_box("dark_frame", 0.0, 4.62, z_arc - 0.44, 12.6, 1.45, 0.20, 0.4)
    b.add_uv_quad("tote_hall_sign", (6.15, 3.98, z_arc - 0.56), (-6.15, 3.98, z_arc - 0.56),
                  (-6.15, 5.26, z_arc - 0.56), (6.15, 5.26, z_arc - 0.56))

    # Ground-floor Interior Structural Columns supporting the raked seating bowl above
    for cx_col in np.linspace(-22.0, 22.0, 9):
        b.add_box("cream_plaster", cx_col, 2.2, -7.8, 0.55, 4.4, 0.55, 0.3)
        b.add_box("cream_plaster", cx_col, 2.2, -1.6, 0.55, 4.4, 0.55, 0.3)

    # TOTALISATOR TICKET & BETTING COUNTERS (Center & East Betting Hall, X = -6.0 to +22.0, Z = -8.6m)
    for bx_t in (-2.5, +11.5, +19.5):
        b.add_box("sandstone", bx_t, 0.56, -8.6, 6.4, 1.12, 0.95, 0.35)
        b.add_box("warm_wood", bx_t, 1.15, -8.6, 6.6, 0.08, 1.10, 0.4)
        # Teller partition screens
        for ox_t in (-2.4, -0.8, 0.8, 2.4):
            b.add_box("dark_frame", bx_t + ox_t, 1.85, -8.6, 0.08, 1.35, 0.85, 0.4)

    # HOLLOW WALKABLE TURF CLUB BAR & LOUNGE ROOM (West Wing: X = -25.5 to -11.5, Z = -12.8 to -3.5)
    # Partition wall with wide open 3.2m archway into the Bar/Lounge
    b.add_wall_with_doorway("cream_plaster", "dark_frame", -11.5, 0.0, -8.2, 9.2, 4.3, 0.26, 3.2, 3.1, axis="x", door_offset=0.0)
    # L-shaped warm-wood bar counter + brass footrail + 6 bar stools + 4 lounge tables
    b.add_box("warm_wood", -19.5, 0.58, -10.8, 8.2, 1.16, 0.82, 0.4)
    b.add_box("sandstone", -19.5, 1.19, -10.8, 8.4, 0.08, 0.96, 0.4)
    b.add_beam("gilded_gold", (-23.5, 0.25, -10.2), (-15.5, 0.25, -10.2), 0.06, 0.06)
    for sx_st in np.linspace(-22.8, -16.2, 6):
        b.add_cylinder("dark_frame", sx_st, 0.0, -9.85, 0.16, 0.05, 0.76, 8)
        b.add_cylinder("warm_wood", sx_st, 0.76, -9.85, 0.22, 0.22, 0.08, 8)
    for tx_l, tz_l in [(-22.0, -6.5), (-18.0, -6.5), (-14.5, -6.5), (-18.0, -4.6)]:
        b.add_cylinder("dark_frame", tx_l, 0.0, tz_l, 0.26, 0.06, 0.74, 8)
        b.add_cylinder("warm_wood", tx_l, 0.74, tz_l, 0.58, 0.58, 0.06, 10)

    # Front ground-level concourse facade under seating (Z = +6.6m) with 3 open walkable tunnel portals!
    for px_f in (-17.0, 0.0, +17.0):
        b.add_wall_with_doorway("cream_plaster", "dark_frame", px_f, 0.0, 6.65, 17.4, 2.0, 0.36, 3.2, 1.85, axis="z", door_offset=0.0)

    # TWIN WIDE WALKABLE INTERIOR STAIRCASES climbing Ground (Y=0) -> Mezzanine (Y=4.4) -> VIP Level (Y=8.8)
    for sx_st in (-8.2, +8.2):
        # Lower flight (Y=0.0 -> 4.4m, climbing from Z=-11.8 to Z=-6.4)
        b.add_staircase("sandstone", "gilded_gold", sx_st, 0.0, -11.8, width=2.4, total_rise=4.40, total_run=5.2, n_steps=16, dir_z=+1.0)
        # Upper flight (Y=4.4 -> 8.8m, climbing from Z=-6.4 back to Z=-11.8)
        b.add_staircase("sandstone", "gilded_gold", sx_st + (2.6 if sx_st < 0 else -2.6), 4.40, -6.4, width=2.2, total_rise=4.40, total_run=5.2, n_steps=16, dir_z=-1.0)

    # Mezzanine Floor Slab (Y = 4.4m, Z = -14.2 to -7.8) with cutouts around stairwells
    b.add_box("interior_tile", 0.0, 4.35, -11.0, 10.6, 0.24, 6.2, 0.25)
    b.add_box("interior_tile", -18.5, 4.35, -11.0, 14.8, 0.24, 6.2, 0.25)
    b.add_box("interior_tile", +18.5, 4.35, -11.0, 14.8, 0.24, 6.2, 0.25)

    # -----------------------------------------------------------------------
    # 3. Tiered Stadium Seating Bowl with Aisles, Handrails & Open Vomitories
    # -----------------------------------------------------------------------
    b.add_box("cream_plaster", 0.0, 1.85, 6.90, stand_w + 0.6, 0.85, 0.34, 0.28)
    b.add_beam("white_wood", (-half_w, 2.48, 6.90), (half_w, 2.48, 6.90), 0.10, 0.10)

    aisle_xs = [-18.0, -9.0, 0.0, 9.0, 18.0]
    aisle_w = 1.65
    edges = [-half_w + 0.6]
    for ax in aisle_xs:
        edges.extend([ax - aisle_w * 0.5, ax + aisle_w * 0.5])
    edges.append(half_w - 0.6)
    seat_spans = [(edges[i], edges[i + 1]) for i in range(0, len(edges), 2)]

    num_rows = 14
    row_depth = 0.82
    row_rise = 0.48
    z_curr, y_curr = 6.20, 1.80
    l_sz, l_sy = z_curr + 0.35, y_curr
    l_ez = l_ey = u_sz = u_sy = 0.0

    for r in range(num_rows):
        if r == 7:
            l_ez, l_ey = z_curr + 0.3, y_curr
            b.add_box("cream_plaster", 0.0, y_curr - 0.18, z_curr - 0.65, stand_w, 0.36, 1.75, 0.25)
            for x0, x1 in seat_spans:
                b.add_beam("gilded_gold", (x0, y_curr + 0.96, z_curr + 0.15), (x1, y_curr + 0.96, z_curr + 0.15), 0.08, 0.08)
                for sp in np.linspace(x0 + 0.3, x1 - 0.3, 4):
                    b.add_cylinder("dark_frame", sp, y_curr, z_curr + 0.15, 0.035, 0.035, 0.96, 6)
            z_curr -= 1.65
            y_curr += 0.25
            u_sz, u_sy = z_curr + 0.3, y_curr

        # Thin raked stepped concrete slab (hollow underneath for the betting hall!)
        b.add_box("cream_plaster", 0.0, y_curr - row_rise * 0.5, z_curr, stand_w, row_rise + 0.14, row_depth + 0.08, 0.22)
        for x0, x1 in seat_spans:
            cx_b, bw = 0.5 * (x0 + x1), x1 - x0 - 0.16
            b.add_box("stadium_seating", cx_b, y_curr + 0.36, z_curr - 0.05, bw, 0.08, 0.36, 0.45)
            b.add_box("stadium_seating", cx_b, y_curr + 0.68, z_curr - 0.24, bw, 0.28, 0.06, 0.45)
        for ax in aisle_xs:
            b.add_box("sandstone", ax, y_curr - row_rise * 0.72, z_curr + row_depth * 0.25, aisle_w - 0.12, row_rise * 0.5, row_depth * 0.5, 0.4)
        z_curr -= row_depth
        y_curr += row_rise

    u_ez, u_ey = z_curr + row_depth * 0.5, y_curr
    for ax in aisle_xs:
        b.add_beam("gilded_gold", (ax, l_sy + 0.96, l_sz), (ax, l_ey + 0.96, l_ez), 0.07, 0.07)
        b.add_beam("gilded_gold", (ax, u_sy + 0.96, u_sz), (ax, u_ey + 0.96, u_ez), 0.07, 0.07)

    # Side cheek walls enclosing left & right ends of seating bowl
    for sx in (-1.0, 1.0):
        wx_c = sx * (half_w + 0.22)
        b.add_box("cream_plaster", wx_c, 4.6, -4.0, 0.48, 9.2, 21.4, 0.22)
        b.add_box("village_red_brick", wx_c + sx * 0.08, 2.2, -4.0, 0.42, 4.4, 20.6, 0.24)
        b.add_beam("sandstone", (wx_c, 2.2, 6.9), (wx_c, y_curr + 0.85, z_curr), 0.72, 0.28)

    # -----------------------------------------------------------------------
    # 4. Hollow Walkable Upper VIP Hospitality Glass Boxes & Stewards' Box
    # -----------------------------------------------------------------------
    y_vip0 = y_curr - 0.10  # ~8.65m
    vip_h = 4.45
    y_vip1 = y_vip0 + vip_h
    z_vip_f = z_curr - 0.25  # ~ -7.1m
    z_vip_b = -14.2

    # VIP Terrace Floor Slab (hollow rooms above concourse!)
    b.add_box("interior_tile", 0.0, y_vip0 - 0.16, -10.5, stand_w + 0.8, 0.32, 7.6, 0.24)
    b.add_box("cream_plaster", 0.0, y_vip1 + 0.18, -10.6, stand_w + 1.0, 0.36, 7.4, 0.24)
    b.add_beam("gilded_gold", (-half_w, y_vip0 + 1.08, z_vip_f + 0.65), (half_w, y_vip0 + 1.08, z_vip_f + 0.65), 0.09, 0.09)

    # Rear VIP corridor wall + hollow interior suite dividers + open suite doorways + hospitality tables
    b.add_box("cream_plaster", 0.0, y_vip0 + vip_h * 0.5, z_vip_b, stand_w, vip_h, 0.36, 0.24)
    for sx in (-1.0, 1.0):
        b.add_box("village_red_brick", sx * half_w, y_vip0 + vip_h * 0.5, -10.6, 0.55, vip_h, 7.2, 0.25)
    for px_s in (-16.0, -7.2, +7.2, +16.0):
        b.add_wall_with_doorway("cream_plaster", "dark_frame", px_s, y_vip0, -10.5, 6.6, vip_h, 0.22, 1.4, 2.35, axis="x", door_offset=-2.0)
    # Interior hospitality tables visible inside the hollow VIP glass suites!
    for tx_v in (-20.5, -11.6, 0.0, +11.6, +20.5):
        b.add_cylinder("dark_frame", tx_v, y_vip0, z_vip_f - 2.0, 0.28, 0.07, 0.78, 8)
        b.add_cylinder("white_wood", tx_v, y_vip0 + 0.78, z_vip_f - 2.0, 0.82, 0.82, 0.07, 10)

    # Panoramic VIP glass curtain wall + white mullions
    b.add_box("vip_glass", 0.0, y_vip0 + vip_h * 0.52, z_vip_f - 0.10, stand_w - 1.2, vip_h - 0.45, 0.12, 0.28)
    for mx in np.linspace(-half_w + 1.2, half_w - 1.2, 23):
        b.add_box("white_wood", mx, y_vip0 + vip_h * 0.5, z_vip_f, 0.12, vip_h, 0.16, 0.4)

    # Projecting Central Stewards' Box
    stew_w, stew_z = 12.0, z_vip_f + 1.0
    b.add_box("cream_plaster", 0.0, y_vip0 + 0.50, stew_z, stew_w, 1.0, 1.50, 0.3)
    b.add_box("curtain_glass_gold", 0.0, y_vip0 + 2.55, stew_z + 0.68, stew_w - 0.4, 3.05, 0.12, 0.32)
    b.add_box("gilded_gold", 0.0, y_vip1 + 0.14, stew_z + 0.20, stew_w + 0.5, 0.36, 1.90, 0.35)
    for sx_m in np.linspace(-stew_w * 0.5 + 0.2, stew_w * 0.5 - 0.2, 7):
        b.add_box("white_wood", sx_m, y_vip0 + 2.55, stew_z + 0.74, 0.12, 3.15, 0.14, 0.4)

    # -----------------------------------------------------------------------
    # 5. Exposed Structural Steel Cantilever Roof Trusses + Bright Corrugated Deck
    # -----------------------------------------------------------------------
    z_rb, z_rf = z_arc - 0.4, 8.2
    y_rb, y_rf = y_vip1 + 1.35, y_vip1 + 4.95
    truss_xs = np.linspace(-half_w + 1.0, half_w - 1.0, 11)

    def r_deck_y(z):
        t = (z - z_rb) / (z_rf - z_rb)
        return y_rb + (y_rf - y_rb) * t

    def t_depth(z):
        t = (z - z_rb) / (z_rf - z_rb)
        return 1.45 + 0.80 * math.sin(min(1.0, t * 1.15) * math.pi * 0.7) - 0.60 * (t ** 1.4)

    n_panels = 9
    zs_p = np.linspace(z_rb, z_rf, n_panels + 1)
    for tx in truss_xs:
        for k in range(n_panels):
            za, zb = zs_p[k], zs_p[k + 1]
            yta, ytb = r_deck_y(za), r_deck_y(zb)
            yba, ybb = yta - t_depth(za), ytb - t_depth(zb)
            b.add_beam("white_wood", (tx, yta, za), (tx, ytb, zb), 0.22, 0.24)
            b.add_beam("brushed_steel", (tx, yba, za), (tx, ybb, zb), 0.20, 0.22)
            b.add_beam("white_wood", (tx, yba, za), (tx, yta, za), 0.15, 0.15)
            if k % 2 == 0:
                b.add_beam("white_wood", (tx, yba, za), (tx, ytb, zb), 0.13, 0.13)
            else:
                b.add_beam("white_wood", (tx, yta, za), (tx, ybb, zb), 0.13, 0.13)
            # Overhead arched steel truss spine rib
            ta, tb = k / float(n_panels), (k + 1) / float(n_panels)
            ya_r = r_deck_y(za) + 0.35 + 1.35 * math.sin(math.pi * ta)
            yb_r = r_deck_y(zb) + 0.35 + 1.35 * math.sin(math.pi * tb)
            b.add_beam("white_wood", (tx, ya_r, za), (tx, yb_r, zb), 0.20, 0.22)
            if k > 0:
                b.add_beam("brushed_steel", (tx, r_deck_y(za) + 0.26, za), (tx, ya_r, za), 0.13, 0.13)
        b.add_beam("brushed_steel", (tx, y_vip0, z_arc), (tx, r_deck_y(z_rb) - t_depth(z_rb), z_rb), 0.32, 0.32)

    roof_wh = half_w + 0.9
    x_strips = np.linspace(-roof_wh, roof_wh, 9)
    for xi in range(len(x_strips) - 1):
        xa, xb = x_strips[xi], x_strips[xi + 1]
        xc = 0.5 * (xa + xb)
        xw = xb - xa + 0.04
        for k in range(n_panels):
            za, zb = zs_p[k], zs_p[k + 1]
            ya, yb = r_deck_y(za) + 0.26, r_deck_y(zb) + 0.26
            b.add_beam("bright_roof", (xc, ya, za), (xc, yb, zb), xw, 0.24, 0.20)

    b.add_beam("stadium_seating", (-roof_wh, y_rf + 0.05, z_rf), (roof_wh, y_rf + 0.05, z_rf), 0.32, 1.05)
    f_sw, f_sh, f_sy, f_sz = 20.0, 2.35, y_rf + 1.05, z_rf + 0.25
    b.add_box("gilded_gold", 0.0, f_sy, f_sz - 0.12, f_sw + 0.44, f_sh + 0.30, 0.26, 0.35)
    b.add_uv_quad("borrowdale_fascia_sign", (-f_sw / 2, f_sy - f_sh / 2, f_sz + 0.04), (+f_sw / 2, f_sy - f_sh / 2, f_sz + 0.04),
                  (+f_sw / 2, f_sy + f_sh / 2, f_sz + 0.04), (-f_sw / 2, f_sy + f_sh / 2, f_sz + 0.04))

    # -----------------------------------------------------------------------
    # 6. Twin Trackside Lattice Floodlight Towers (18-Luminaire Bank Arrays)
    # -----------------------------------------------------------------------
    for sx in (-1.0, 1.0):
        tx, tz = sx * 31.4, 10.6
        b.add_box("sandstone", tx, 0.45, tz, 4.0, 0.90, 4.0, 0.28)
        b.add_box("cream_plaster", tx, 1.15, tz, 3.0, 0.55, 3.0, 0.3)
        n_bays, y_b, y_t, r_b, r_t = 10, 1.4, 25.8, 1.20, 0.50
        bys = np.linspace(y_b, y_t, n_bays + 1)

        def cpts(yv):
            t = (yv - y_b) / (y_t - y_b)
            r = r_b * (1.0 - t) + r_t * t
            return [(tx - r, yv, tz - r), (tx + r, yv, tz - r), (tx + r, yv, tz + r), (tx - r, yv, tz + r)]

        for k in range(n_bays):
            c0, c1 = cpts(bys[k]), cpts(bys[k + 1])
            for i in range(4):
                j = (i + 1) % 4
                b.add_beam("brushed_steel", c0[i], c1[i], 0.16, 0.16)
                b.add_beam("white_wood", c1[i], c1[j], 0.10, 0.10)
                b.add_beam("brushed_steel", c0[i], c1[j], 0.075, 0.075)
                b.add_beam("brushed_steel", c0[j], c1[i], 0.075, 0.075)

        b.add_box("brushed_steel", tx, y_t + 0.15, tz, 2.5, 0.20, 2.5, 0.4)
        ry0, rw, rh = y_t + 1.25, 6.6, 3.6
        for ry in (ry0, ry0 + rh * 0.5, ry0 + rh):
            zo = 0.25 + (ry - ry0) * 0.24
            b.add_beam("brushed_steel", (tx - rw * 0.5, ry, tz + zo), (tx + rw * 0.5, ry, tz + zo), 0.16, 0.16)
        for row_i in range(3):
            ly = ry0 + 0.52 + row_i * 1.28
            lz = tz + 0.38 + (ly - ry0) * 0.24
            for col_i in range(6):
                lx = tx - 2.65 + col_i * 1.06
                b.add_box("brushed_steel", lx, ly, lz - 0.20, 0.84, 0.74, 0.44, 0.5)
                b.add_uv_quad("floodlight_lens", (lx - 0.39, ly - 0.33, lz + 0.04), (lx + 0.39, ly - 0.33, lz + 0.04),
                              (lx + 0.39, ly + 0.33, lz + 0.04), (lx - 0.39, ly + 0.33, lz + 0.04))

    for sx in (-1.0, 1.0):
        b.add_streetlamp(sx * 11.0, 0.0, 11.4, height=4.8)
        b.add_bench(sx * 5.8, 0.0, 11.0, rot_90=False)
        b.add_lush_jacaranda(sx * 32.5, 0.0, -5.5, scale=1.20, seed=int(sx + 2))
        b.add_lush_jacaranda(sx * 32.5, 0.0, -14.8, scale=1.10, seed=int(sx + 5))

    out_path = os.path.join(OUT_DIR, "borrowdale_racecourse_grandstand.glb")
    tris, nbytes, ntex = b.export_glb(out_path, "BorrowdaleRacecourseGrandstand", mat_lib)
    print(f"[OK] {out_path} -> {tris:,} tris | {nbytes:,} bytes | {ntex} PBR textures")
    return out_path, tris, nbytes, ntex


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    print("Building Reference-Locked + Walkable 1:1 Interior Borrowdale Hero Landmarks...")
    mat_lib = make_material_library(512)
    res1 = build_sam_levys_clock_tower(mat_lib)
    res2 = build_borrowdale_racecourse_grandstand(mat_lib)
    print("\n=== REFERENCE-LOCKED WALKABLE BORROWDALE SUMMARY ===")
    for path, tris, nbytes, ntex in (res1, res2):
        print(f"  {os.path.basename(path)}: {tris:,} tris | {nbytes:,} bytes ({nbytes / (1024*1024):.2f} MB) | {ntex} embedded PBR textures")


if __name__ == "__main__":
    main()
