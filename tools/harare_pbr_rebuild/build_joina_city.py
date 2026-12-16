#!/usr/bin/env python3
"""
Reference-Locked + 1:1 Walkable Interior Rebuild for Joina City (Harare, Zimbabwe).

Exact real-world Joina City Harare silhouette + true 1:1 walkable hollow interiors:
- 3-story light grey/cream concrete shopping mall podium (56m x 38m x 14.0m)
  with HOLLOW, 1:1 WALKABLE ground floor:
  - Ceiling slab strictly at Y >= 5.20m (5.20m..5.52m) so Y = 0.0m..4.5m has NO low solid slab
    blocking walkways or Z-buffered cutaway views.
  - Wide open central atrium skylight void (20m x 19m) rising through Y = 12m (0.0m..13.6m)
    rimmed by Level 2 (Y = 5.52m) and Level 3 (Y = 9.82m) glass-balustrade gallery decks.
  - Open 4.0m-wide street entrances on Jason Moyo Ave (+Z) and Julius Nyerere Way (+X).
  - Clearly visible walkable interior corridors, Pick n Pay supermarket bays (stocked aisles,
    chillers, checkout lanes), East-wing retail shop stalls with counters/shelves, cafe bay,
    reception/security desk, 6-bay elevator lobby, central grand staircase & twin stepped
    escalators, and sunlit tiled atrium floor with corridor inlays.
- Reference-locked exterior tower (Floors 4-19):
  - West wing: crisp warm cream/beige horizontal precast spandrel slabs with projecting ledges,
    punched rectangular office windows, and signature dark-blue corporate billboard panel.
  - East / curved-corner wing: sweeping 24-segment curved teal-blue curtain-wall glass bands
    with crisp vertical brushed-aluminum mullions and projecting cream spandrel slabs.
- Iconic Crown (Floors 20-24): distinct 36-segment cylindrical upper drum with alternating
  cream precast spandrel bands and teal-blue curtain glass bands + vertical aluminum mullions,
  topped by the signature elevated circular concrete ring / halo crown supported on 16 crisp
  vertical architectural columns (NO gothic spire).
- Bright sunlit Harare streetscape: warm sunlit interlocking paving stone and clean sunlit
  gray tarmac roads (NO black ground slabs), crosswalks, curbs, bollards, streetlamps, benches,
  and Jacaranda trees.

All cylindrical & ring geometry uses strictly verified outward-facing normals.
Exports strictly locally to:
  /working_dir/c_3751b31ea6c1fd78/rebuild_staging/assets/blender/central_harare/joina_city_tower.glb
"""

import math
import os
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

STAGING_DIR = "/working_dir/c_3751b31ea6c1fd78/rebuild_staging"
if STAGING_DIR not in sys.path:
    sys.path.insert(0, STAGING_DIR)

from harare_pbr_kit import (
    ArchitecturalBuilder,
    height_to_normal,
    make_material_library,
    make_sign_material,
    png_bytes,
)

OUT_GLB = os.path.join(
    STAGING_DIR, "assets", "blender", "central_harare", "joina_city_tower.glb"
)
FONT_BOLD = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"


def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    sh, sw = h.shape
    alb_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full((sh, sw), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(alb_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_joina_reference_materials(size: int = 512):
    """Sunlit Harare reference-matched PBR material set for Joina City."""
    rng = np.random.default_rng(404)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Crisp Warm Cream/Beige Precast Facade (Spandrel Slabs, West Wing & Crown Drum)
    n1 = rng.normal(0.0, 0.014, (size, size))
    jx = ((x % 128) < 2).astype(np.float32)
    jy = ((y % 64) < 2).astype(np.float32)
    joint = np.clip(jx + jy, 0.0, 1.0)
    base = 0.91 + n1 - 0.10 * joint
    alb = np.stack([base * 1.01, base * 0.96, base * 0.86], axis=-1)
    h = 0.80 + n1 * 1.4 - 0.40 * joint
    mats["cream_precast"] = pack_pbr(alb, h, np.clip(0.66 + n1, 0.50, 0.84), np.zeros((size, size)), 2.4)

    # 2. Crisp Light Grey/Cream Architectural Concrete (Podium, Spandrel Ledges & Elevated Halo Ring)
    n2 = rng.normal(0.0, 0.016, (size, size))
    sx = ((x % 128) < 2).astype(np.float32)
    sy = ((y % 128) < 2).astype(np.float32)
    b2 = 0.84 + n2 - 0.07 * sx - 0.07 * sy
    alb = np.stack([b2 * 1.00, b2 * 1.00, b2 * 0.97], axis=-1)
    h = 0.76 + n2 * 1.5 - 0.30 * sx - 0.30 * sy
    mats["light_grey_concrete"] = pack_pbr(alb, h, np.clip(0.72 + n2, 0.56, 0.88), np.zeros((size, size)), 2.2)

    # 3. Iconic Teal-Blue Reflective Curtain-Wall Glass (Sharpened Harare Sky Reflection)
    px = (x % 64) < 3
    py = (y % 128) < 4
    frame = px | py
    blinds = 0.024 * np.sin(y * 0.55)
    sky = 0.25 * (1.0 - (y % 128) / 128.0)
    sheen = 0.16 * np.clip(np.sin((x + y * 0.75) * 0.022), 0.0, 1.0)
    lit = (((x // 64) * 5 + (y // 128) * 11) % 4 == 0).astype(np.float32) * 0.07
    r = np.where(frame, 0.56, 0.12 + sky * 0.52 + sheen * 0.72 + lit * 0.75 + blinds)
    g = np.where(frame, 0.60, 0.45 + sky * 0.94 + sheen * 0.95 + lit * 0.65 + blinds)
    b = np.where(frame, 0.64, 0.62 + sky * 1.08 + sheen * 1.00 + lit * 0.35 + blinds)
    alb = np.stack([r, g, b], axis=-1)
    h = np.where(frame, 0.90, 0.45 + blinds * 0.2)
    rough = np.where(frame, 0.30, 0.05)
    metal = np.where(frame, 0.82, 0.38)
    mats["curtain_glass_teal"] = pack_pbr(alb, h, rough, metal, 2.2)

    # 4. Dark-Blue Upper Facade Billboard / Corporate Panel
    img_bb = Image.new("RGB", (512, 256), (16, 48, 114))
    draw_bb = ImageDraw.Draw(img_bb)
    draw_bb.rectangle([6, 6, 505, 249], outline=(222, 230, 242), width=5)
    draw_bb.rectangle([16, 16, 495, 239], outline=(62, 112, 192), width=2)
    try:
        f_bb = ImageFont.truetype(FONT_BOLD, 68)
        f_sub = ImageFont.truetype(FONT_BOLD, 28)
    except Exception:
        f_bb = f_sub = ImageFont.load_default()
    draw_bb.text((54, 64), "JOINA CITY", fill=(248, 250, 254), font=f_bb)
    draw_bb.text((132, 156), "HARARE CBD", fill=(184, 214, 250), font=f_sub)
    arr_bb = np.array(img_bb, dtype=np.uint8)
    nrm_bb = height_to_normal(np.full((256, 512), 0.5, dtype=np.float32), 1.0)
    mr_bb = np.stack([np.full((256, 512), 255, np.uint8), np.full((256, 512), 82, np.uint8), np.full((256, 512), 40, np.uint8)], axis=-1)
    mats["billboard_blue"] = (png_bytes(arr_bb), png_bytes(nrm_bb), png_bytes(mr_bb))

    # 5. Polished Mall Atrium Floor Tile (Bright Warm Ivory Porcelain Grid)
    tg = (x % 64 < 2) | (y % 64 < 2)
    tvar = rng.normal(0.0, 0.015, (8, 8))[(y // 64) % 8, (x // 64) % 8]
    tb = np.where(tg, 0.66, 0.92 + tvar)
    alb = np.stack([tb * 1.01, tb * 0.99, tb * 0.93], axis=-1)
    mats["polished_tile"] = pack_pbr(alb, np.where(tg, 0.34, 0.84), np.where(tg, 0.76, 0.14), np.zeros((size, size)), 1.8)

    # 5b. Atrium Corridor Accent Tile (Warm Sandstone/Terracotta Inlay Border)
    ag = (x % 64 < 2) | (y % 64 < 2)
    av = rng.normal(0.0, 0.015, (8, 8))[(y // 64) % 8, (x // 64) % 8]
    alb = np.stack([
        np.where(ag, 0.56, 0.78 + av),
        np.where(ag, 0.48, 0.68 + av),
        np.where(ag, 0.40, 0.56 + av),
    ], axis=-1)
    mats["atrium_tile_accent"] = pack_pbr(alb, np.where(ag, 0.34, 0.82), np.where(ag, 0.78, 0.20), np.zeros((size, size)), 1.8)

    # 6. Clean Interior Partition Wall (Warm Off-White Architectural Plaster)
    w_n = rng.normal(0.0, 0.012, (size, size))
    alb = np.stack([0.88 + w_n, 0.86 + w_n, 0.81 + w_n], axis=-1)
    mats["interior_wall"] = pack_pbr(alb, 0.65 + w_n * 1.5, np.full((size, size), 0.76), np.zeros((size, size)), 1.4)

    # 7. Brushed Silver-Aluminum Mullions & Escalator Trim
    br = rng.normal(0.0, 0.014, (size, 1)) + rng.normal(0.0, 0.008, (size, size))
    alb = np.stack([0.78 + br, 0.80 + br, 0.83 + br], axis=-1)
    mats["brushed_steel"] = pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.22 + br, 0.12, 0.38), np.full((size, size), 0.88), 1.4)

    # 8. Architectural Slate-Grey Frame Accent (Medium-Slate, Never Black)
    alb = np.stack([0.40 + br, 0.42 + br, 0.45 + br], axis=-1)
    mats["dark_frame_metal"] = pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.32 + br, 0.20, 0.48), np.full((size, size), 0.80), 1.4)

    # 9. Bright Sunlit Harare Plaza Interlocking Paving Stone (NO dark/black ground)
    gr = rng.normal(0.0, 0.018, (size, size))
    pm = (x % 32 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.032, (16, 8))[(x // 32) % 16, (y // 64) % 8]
    alb = np.stack([
        np.where(pm, 0.60, 0.83 + pv + gr),
        np.where(pm, 0.57, 0.78 + pv + gr),
        np.where(pm, 0.52, 0.70 + pv + gr),
    ], axis=-1)
    mats["paving_stone"] = pack_pbr(alb, np.where(pm, 0.28, 0.82 + gr), np.where(pm, 0.88, 0.76), np.zeros((size, size)), 2.4)

    # 10. Clean Sunlit Gray Tarmac Roads (NO black ground slabs)
    asp = rng.normal(0.0, 0.022, (size, size))
    alb = np.stack([0.50 + asp, 0.51 + asp, 0.53 + asp], axis=-1)
    mats["asphalt"] = pack_pbr(alb, 0.5 + asp * 2.4, np.clip(0.84 + asp, 0.72, 0.94), np.zeros((size, size)), 2.1)

    # 11. Crisp White Road Crosswalk Markings
    alb = np.stack([np.full((size, size), 0.95), np.full((size, size), 0.95), np.full((size, size), 0.93)], axis=-1)
    mats["road_marking_white"] = pack_pbr(alb, np.full((size, size), 0.6), np.full((size, size), 0.74), np.zeros((size, size)), 1.2)

    # 12. Vibrant Sunlit Jacaranda Blossom Canopy
    leaf = rng.normal(0.0, 0.068, (size, size))
    purple = (rng.random((size, size)) > 0.22).astype(np.float32)
    alb = np.stack([
        np.where(purple > 0.5, 0.62 + leaf, 0.30 + leaf * 0.5),
        np.where(purple > 0.5, 0.44 + leaf * 0.7, 0.50 + leaf * 0.6),
        np.where(purple > 0.5, 0.86 + leaf, 0.26 + leaf * 0.4),
    ], axis=-1)
    mats["jacaranda_canopy"] = pack_pbr(alb, 0.5 + leaf * 2.4, np.full((size, size), 0.80), np.zeros((size, size)), 2.4)

    # 13. Warm Wood (Retail Counters, Reception Desk, Cafe Tables, Benches)
    plank = (y % 64) < 3
    gw = 0.024 * np.sin(x * 0.08 + rng.normal(0.0, 0.015, (size, size)))
    alb = np.stack([
        np.where(plank, 0.38, 0.66 + gw),
        np.where(plank, 0.28, 0.48 + gw * 0.7),
        np.where(plank, 0.19, 0.32 + gw * 0.5),
    ], axis=-1)
    mats["warm_wood"] = pack_pbr(alb, np.where(plank, 0.25, 0.76 + gw * 2.0), np.full((size, size), 0.58), np.zeros((size, size)), 2.0)

    # 14. Retail Supermarket & Shop Shelf Goods Accent
    shelf_row = (y % 64) < 8
    col_id = (x // 64 + (y // 64) * 3) % 4
    r = np.where(shelf_row, 0.80, np.where(col_id == 0, 0.86, np.where(col_id == 1, 0.24, np.where(col_id == 2, 0.90, 0.30))))
    g = np.where(shelf_row, 0.80, np.where(col_id == 0, 0.28, np.where(col_id == 1, 0.58, np.where(col_id == 2, 0.74, 0.68))))
    b = np.where(shelf_row, 0.82, np.where(col_id == 0, 0.24, np.where(col_id == 1, 0.82, np.where(col_id == 2, 0.24, 0.36))))
    alb = np.stack([r, g, b], axis=-1)
    mats["retail_goods"] = pack_pbr(alb, np.where(shelf_row, 0.85, 0.55), np.full((size, size), 0.54), np.zeros((size, size)), 1.8)

    return mats


def make_crisp_sign(
    text: str,
    bg_rgb=(18, 42, 92),
    fg_rgb=(250, 250, 252),
    border_rgb=(220, 196, 120),
    w: int = 1024,
    h: int = 256,
    font_size: int = 118,
):
    _ = make_sign_material(text, bg_rgb=bg_rgb, fg_rgb=fg_rgb, border_rgb=border_rgb)
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=6)
    try:
        font = ImageFont.truetype(FONT_BOLD, font_size)
    except Exception:
        font = ImageFont.load_default()
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1]
    draw.text((tx + 3, ty + 3), text, fill=(8, 12, 20), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)
    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 78, np.uint8), np.full((h, w), 60, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def add_oriented_box(b: ArchitecturalBuilder, mat: str, center, u_vec, v_vec, w_vec, su: float, sv: float, sw: float, uv_scale: float = 0.3):
    c = np.asarray(center, dtype=float)
    u = np.asarray(u_vec, dtype=float)
    v = np.asarray(v_vec, dtype=float)
    w = np.asarray(w_vec, dtype=float)
    hu, hv, hw = u * (su * 0.5), v * (sv * 0.5), w * (sw * 0.5)
    p000 = c - hu - hv - hw
    p100 = c + hu - hv - hw
    p110 = c + hu + hv - hw
    p010 = c - hu + hv - hw
    p001 = c - hu - hv + hw
    p101 = c + hu - hv + hw
    p111 = c + hu + hv + hw
    p011 = c - hu + hv + hw
    b.add_quad(mat, p001, p101, p111, p011, uv_scale)
    b.add_quad(mat, p100, p000, p010, p110, uv_scale)
    b.add_quad(mat, p101, p100, p110, p111, uv_scale)
    b.add_quad(mat, p000, p001, p011, p010, uv_scale)
    b.add_quad(mat, p011, p111, p110, p010, uv_scale)
    b.add_quad(mat, p000, p100, p101, p001, uv_scale)


def add_outward_cylinder(
    b: ArchitecturalBuilder,
    mat: str,
    cx: float,
    y0: float,
    cz: float,
    r_bot: float,
    r_top: float,
    height: float,
    segs: int = 24,
    uv_scale: float = 0.25,
    cap_top: bool = True,
):
    """Cylinder with strictly OUTWARD-facing side & top normals in Y-up glTF."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * (i + 1) / segs
        a1 = 2.0 * math.pi * i / segs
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


def add_outward_ring(
    b: ArchitecturalBuilder,
    mat: str,
    cx: float,
    y0: float,
    cz: float,
    r_in: float,
    r_out: float,
    height: float,
    segs: int = 36,
    uv_scale: float = 0.25,
    cap_bottom: bool = True,
):
    """Hollow circular ring with strictly outward outer wall, inward inner wall, +Y top, and -Y bottom."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * (i + 1) / segs
        a1 = 2.0 * math.pi * i / segs
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        b.add_quad(mat, (cx + r_out * c0, y0, cz + r_out * s0), (cx + r_out * c1, y0, cz + r_out * s1),
                   (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_out * c0, y1, cz + r_out * s0), uv_scale)
        b.add_quad(mat, (cx + r_in * c1, y0, cz + r_in * s1), (cx + r_in * c0, y0, cz + r_in * s0),
                   (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_in * c1, y1, cz + r_in * s1), uv_scale)
        b.add_quad(mat, (cx + r_out * c0, y1, cz + r_out * s0), (cx + r_out * c1, y1, cz + r_out * s1),
                   (cx + r_in * c1, y1, cz + r_in * s1), (cx + r_in * c0, y1, cz + r_in * s0), uv_scale)
        if cap_bottom:
            b.add_quad(mat, (cx + r_in * c0, y0, cz + r_in * s0), (cx + r_in * c1, y0, cz + r_in * s1),
                       (cx + r_out * c1, y0, cz + r_out * s1), (cx + r_out * c0, y0, cz + r_out * s0), uv_scale)


def add_sign_quad_front(b: ArchitecturalBuilder, mat: str, x0: float, x1: float, y0: float, y1: float, z: float):
    pos, norm, uv, idx = b._b(mat)
    base = len(pos)
    n = np.array([0.0, 0.0, 1.0], dtype=float)
    pos.extend([np.array([x0, y0, z]), np.array([x1, y0, z]), np.array([x1, y1, z]), np.array([x0, y1, z])])
    norm.extend([n, n, n, n])
    uv.extend([(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)])
    idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])


def add_sign_quad_right(b: ArchitecturalBuilder, mat: str, z0: float, z1: float, y0: float, y1: float, x: float):
    pos, norm, uv, idx = b._b(mat)
    base = len(pos)
    n = np.array([1.0, 0.0, 0.0], dtype=float)
    pos.extend([np.array([x, y0, z1]), np.array([x, y0, z0]), np.array([x, y1, z0]), np.array([x, y1, z1])])
    norm.extend([n, n, n, n])
    uv.extend([(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)])
    idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])


def add_wall_with_doorway(
    b: ArchitecturalBuilder,
    mat: str,
    x0: float,
    z0: float,
    x1: float,
    z1: float,
    y_bot: float,
    y_top: float,
    thickness: float,
    door_center_t: float,
    door_width: float,
    door_height: float,
    uv_scale: float = 0.25,
):
    """Build a solid wall split cleanly at door_height so cutaway views show solid walls + true open doorways."""
    p0 = np.array([x0, 0.0, z0], dtype=float)
    p1 = np.array([x1, 0.0, z1], dtype=float)
    dv = p1 - p0
    total_len = float(np.linalg.norm(dv))
    u = dv / total_len
    v = np.array([0.0, 1.0, 0.0])
    w = np.cross(u, v)

    dc = door_center_t * total_len
    d_start = max(0.0, dc - door_width * 0.5)
    d_end = min(total_len, dc + door_width * 0.5)
    y_mid = y_bot + door_height

    # Lower solid wall piers (y_bot .. y_mid) + baseboard trim
    if d_start > 0.05:
        mid = p0 + u * (d_start * 0.5)
        add_oriented_box(b, mat, (mid[0], y_bot + door_height * 0.5, mid[2]), u, v, w, d_start, door_height, thickness, uv_scale)
        add_oriented_box(b, "light_grey_concrete", (mid[0], y_bot + 0.12, mid[2]), u, v, w, d_start, 0.24, thickness + 0.04, 0.4)
    if total_len - d_end > 0.05:
        rlen = total_len - d_end
        mid = p0 + u * (d_end + rlen * 0.5)
        add_oriented_box(b, mat, (mid[0], y_bot + door_height * 0.5, mid[2]), u, v, w, rlen, door_height, thickness, uv_scale)
        add_oriented_box(b, "light_grey_concrete", (mid[0], y_bot + 0.12, mid[2]), u, v, w, rlen, 0.24, thickness + 0.04, 0.4)

    # Full-span upper lintel header wall (y_mid .. y_top)
    lintel_h = y_top - y_mid
    if lintel_h > 0.05:
        mid_all = p0 + u * (total_len * 0.5)
        add_oriented_box(b, mat, (mid_all[0], y_mid + lintel_h * 0.5, mid_all[2]), u, v, w, total_len, lintel_h, thickness, uv_scale)

    # Brushed-aluminum doorway jambs & header frame
    for edge_pos in (d_start, d_end):
        mp = p0 + u * edge_pos
        add_oriented_box(b, "brushed_steel", (mp[0], y_bot + door_height * 0.5, mp[2]), u, v, w, 0.10, door_height, thickness + 0.06, 0.5)
    mid_d = p0 + u * ((d_start + d_end) * 0.5)
    add_oriented_box(b, "brushed_steel", (mid_d[0], y_mid, mid_d[2]), u, v, w, d_end - d_start + 0.12, 0.10, thickness + 0.06, 0.5)


def add_curved_arc_wall(
    b: ArchitecturalBuilder,
    mat: str,
    cx: float,
    cz: float,
    radius: float,
    a_start_deg: float,
    a_end_deg: float,
    y0: float,
    y1: float,
    segs: int = 24,
    uv_scale: float = 0.22,
):
    """Outward-facing vertical curved arc surface (sweeping from a_start_deg down to a_end_deg)."""
    for i in range(segs):
        a0 = math.radians(a_start_deg + (a_end_deg - a_start_deg) * (i / segs))
        a1 = math.radians(a_start_deg + (a_end_deg - a_start_deg) * ((i + 1) / segs))
        x0, z0 = cx + radius * math.cos(a0), cz + radius * math.sin(a0)
        x1, z1 = cx + radius * math.cos(a1), cz + radius * math.sin(a1)
        b.add_quad(mat, (x0, y0, z0), (x1, y0, z1), (x1, y1, z1), (x0, y1, z0), uv_scale)


def add_curved_arc_ledge(
    b: ArchitecturalBuilder,
    mat: str,
    cx: float,
    cz: float,
    r_in: float,
    r_out: float,
    a_start_deg: float,
    a_end_deg: float,
    y0: float,
    y1: float,
    segs: int = 24,
    uv_scale: float = 0.30,
):
    """Projecting curved horizontal spandrel drip-edge ledge with outward wall + top & bottom faces."""
    for i in range(segs):
        a0 = math.radians(a_start_deg + (a_end_deg - a_start_deg) * (i / segs))
        a1 = math.radians(a_start_deg + (a_end_deg - a_start_deg) * ((i + 1) / segs))
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        # Outer rim
        b.add_quad(mat, (cx + r_out * c0, y0, cz + r_out * s0), (cx + r_out * c1, y0, cz + r_out * s1),
                   (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_out * c0, y1, cz + r_out * s0), uv_scale)
        # Top (+Y)
        b.add_quad(mat, (cx + r_out * c0, y1, cz + r_out * s0), (cx + r_out * c1, y1, cz + r_out * s1),
                   (cx + r_in * c1, y1, cz + r_in * s1), (cx + r_in * c0, y1, cz + r_in * s0), uv_scale)
        # Bottom (-Y)
        b.add_quad(mat, (cx + r_in * c0, y0, cz + r_in * s0), (cx + r_in * c1, y0, cz + r_in * s1),
                   (cx + r_out * c1, y0, cz + r_out * s1), (cx + r_out * c0, y0, cz + r_out * s0), uv_scale)


def add_lush_jacaranda(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, scale: float = 1.0):
    add_outward_cylinder(b, "warm_wood", cx, y0, cz, 0.26 * scale, 0.18 * scale, 2.5 * scale, segs=8)
    clusters = [
        (0.0, 3.7, 0.0, 2.35, 1.15),
        (-1.35, 3.25, 0.75, 1.60, 0.98),
        (1.40, 3.30, -0.65, 1.65, 1.02),
        (0.75, 3.40, 1.25, 1.50, 0.92),
        (-1.00, 3.45, -1.10, 1.55, 0.95),
        (0.0, 4.55, 0.15, 1.60, 0.88),
    ]
    for ox, oy, oz, rx, ry in clusters:
        add_outward_cylinder(b, "jacaranda_canopy", cx + ox * scale, y0 + (oy - ry * 0.5) * scale, cz + oz * scale,
                             rx * 0.86 * scale, rx * 0.62 * scale, ry * scale, segs=8, uv_scale=0.45)


def build_streetscape(b: ArchitecturalBuilder):
    """Bright sunlit Harare plaza paving stone + clean gray tarmac roads (Jason Moyo Ave & Julius Nyerere Way)."""
    # Sunlit Harare interlocking paving stone apron (top at y = -0.04m)
    b.add_box("paving_stone", 0.0, -0.24, 1.5, 76.0, 0.40, 58.0, uv_scale=0.22)

    # Clean sunlit gray tarmac roads (Jason Moyo Ave on +Z, Julius Nyerere Way on +X) — NO black slabs
    b.add_box("asphalt", 0.0, -0.28, 34.0, 86.0, 0.28, 7.2, uv_scale=0.18)
    b.add_box("asphalt", 41.5, -0.28, 1.5, 7.0, 0.28, 65.0, uv_scale=0.18)

    # Crisp light-grey concrete curbs
    b.add_box("light_grey_concrete", 0.0, -0.05, 30.35, 76.0, 0.20, 0.42, 0.4)
    b.add_box("light_grey_concrete", 37.85, -0.05, 1.5, 0.42, 0.20, 58.0, 0.4)

    # Crisp white crosswalks & lane dashes aligned with the 4.0m entrances
    for cx in np.linspace(-3.0, 3.0, 7):
        b.add_box("road_marking_white", float(cx), -0.125, 34.0, 0.52, 0.03, 4.6, 0.5)
    for cx in (-26.0, -18.0, -10.0, 10.0, 18.0, 26.0):
        b.add_box("road_marking_white", cx, -0.125, 34.0, 3.6, 0.03, 0.22, 0.5)
    for cz in np.linspace(-3.0, 3.0, 7):
        b.add_box("road_marking_white", 41.5, -0.125, float(cz), 4.6, 0.03, 0.52, 0.5)
    for cz in (-20.0, -12.0, 12.0, 20.0):
        b.add_box("road_marking_white", 41.5, -0.125, float(cz), 0.22, 0.03, 3.6, 0.5)

    # Jacaranda planters along Jason Moyo Ave
    for tx, tz, sc in ((-21.0, 24.8, 1.08), (-11.5, 25.5, 1.00), (11.5, 25.5, 1.02), (21.0, 24.8, 1.06)):
        b.add_octagonal_prism("light_grey_concrete", tx, -0.04, tz, 2.2, 2.2, 0.52, 0.30, 0.4)
        add_lush_jacaranda(b, tx, 0.46, tz, scale=sc)

    # Streetlamps (split at y=2.6m so lower posts stay clean in cutaways)
    for lx, lz in ((-28.0, 28.8), (-15.5, 28.8), (-6.0, 28.8), (6.0, 28.8), (15.5, 28.8), (28.0, 28.8), (35.8, 14.0), (35.8, -14.0)):
        add_outward_cylinder(b, "dark_frame_metal", lx, -0.04, lz, 0.15, 0.12, 2.6, segs=8)
        add_outward_cylinder(b, "dark_frame_metal", lx, 2.56, lz, 0.12, 0.09, 2.6, segs=8)
        b.add_box("dark_frame_metal", lx, 5.15, lz, 1.0, 0.09, 0.09, 0.5)
        b.add_box("polished_tile", lx - 0.42, 5.05, lz, 0.26, 0.12, 0.20, 0.5)
        b.add_box("polished_tile", lx + 0.42, 5.05, lz, 0.26, 0.12, 0.20, 0.5)

    # Pedestrian bollards leaving 4.0m+ clear approaches to both street entrances
    for bx in np.linspace(-33.0, 33.0, 15):
        if abs(bx) < 4.2:
            continue
        add_outward_cylinder(b, "dark_frame_metal", float(bx), -0.04, 29.6, 0.12, 0.11, 0.88, segs=6)
    for bz in np.linspace(-20.0, 22.0, 9):
        if abs(bz) < 4.2:
            continue
        add_outward_cylinder(b, "dark_frame_metal", 36.8, -0.04, float(bz), 0.12, 0.11, 0.88, segs=6)

    for bx in (-16.0, 16.0):
        b.add_bench(bx, -0.04, 26.8, rot_90=False)


def build_escalator_flight(
    b: ArchitecturalBuilder,
    sx: float,
    y_bot: float,
    y_top: float,
    z_start: float,
    z_end: float,
    n_treads: int = 16,
):
    """Segmented escalator flight with visible stepped treads & glass balustrades (cutaway-safe)."""
    # Split inclined truss & balustrades into lower and upper halves so Y<=4.5m cutaway shows lower half cleanly
    y_mid = 0.5 * (y_bot + y_top)
    z_mid = 0.5 * (z_start + z_end)
    for (ya, za, yb, zb) in ((y_bot, z_start, y_mid, z_mid), (y_mid, z_mid, y_top, z_end)):
        p0 = np.array([sx, ya + 0.18, za])
        p1 = np.array([sx, yb + 0.18, zb])
        dv = p1 - p0
        ln = float(np.linalg.norm(dv))
        u = dv / ln
        v = np.array([1.0, 0.0, 0.0])
        w = np.cross(u, v)
        add_oriented_box(b, "dark_frame_metal", 0.5 * (p0 + p1), u, v, w, ln, 1.32, 0.36, 0.45)
        for ox in (-0.64, 0.64):
            # Brushed steel handrail + glass balustrade cheek
            add_oriented_box(b, "curtain_glass_teal", 0.5 * (p0 + p1) + np.array([ox, 0.52, 0.0]), u, v, w, ln, 0.06, 0.68, 0.45)
            add_oriented_box(b, "brushed_steel", 0.5 * (p0 + p1) + np.array([ox, 0.90, 0.0]), u, v, w, ln, 0.10, 0.10, 0.50)

    # Individual visible stepped escalator treads
    dy = (y_top - y_bot) / n_treads
    dz = (z_end - z_start) / n_treads
    for i in range(n_treads):
        ty = y_bot + (i + 0.65) * dy
        tz = z_start + (i + 0.5) * dz
        b.add_box("brushed_steel", sx, ty, tz, 1.12, 0.08, abs(dz) * 0.88, 0.5)


def build_walkable_podium_and_interior(b: ArchitecturalBuilder):
    """3-story hollow, 1:1 walkable shopping mall podium (56m x 38m x 14.0m) with ceiling >= 5.20m & skylight void through Y=12m."""
    pw, pd = 56.0, 38.0
    hx, hz = pw * 0.5, pd * 0.5  # 28.0m, 19.0m
    # Ground-floor ceiling slab bottom is strictly at Y = 5.20m (slab: 5.20m .. 5.52m)!
    y1_bot, y1 = 5.20, 5.52
    y2_bot, y2 = 9.50, 9.82
    y3 = 14.00
    split_y = 3.00  # Clean cutaway split height for lower walls/columns

    # 1. Ground-floor walkable tiled atrium & corridor floor (y = 0.0)
    b.add_box("polished_tile", 0.0, -0.02, 0.0, pw - 0.2, 0.04, pd - 0.2, uv_scale=0.35)
    # Decorative atrium corridor inlay strips guiding from Jason Moyo Ave (+Z) & Julius Nyerere Way (+X)
    b.add_box("atrium_tile_accent", 0.0, 0.005, 13.8, 4.0, 0.01, 10.2, uv_scale=0.35)
    b.add_box("atrium_tile_accent", 18.8, 0.005, 0.0, 18.2, 0.01, 3.8, uv_scale=0.35)
    # Central atrium floor decorative border framing the open atrium core
    for sx in (-9.6, 9.6):
        b.add_box("atrium_tile_accent", sx, 0.005, 1.0, 0.75, 0.01, 19.0, uv_scale=0.35)
    for sz in (-8.2, 10.2):
        b.add_box("atrium_tile_accent", 0.0, 0.005, sz, 19.95, 0.01, 0.75, uv_scale=0.35)

    # 2. Hollow Ground-Floor Exterior Shell (y = 0.0 .. 5.20m) with OPEN 4.0m-wide street entrances
    wall_t = 0.45
    # A. Front (+Z, Jason Moyo Ave) OPEN 4.0m-wide Entrance (x in [-2.0, +2.0], y in [0.0, 3.60m] completely clear)
    for sx in (-2.08, 2.08):
        b.add_box("brushed_steel", sx, 1.50, hz, 0.16, 3.00, 0.36, 0.5)
        b.add_box("brushed_steel", sx, 3.30, hz, 0.16, 0.60, 0.36, 0.5)
    b.add_box("brushed_steel", 0.0, 3.68, hz, 4.32, 0.16, 0.38, 0.5)
    b.add_quad("curtain_glass_teal", (-2.0, 3.76, hz), (2.0, 3.76, hz), (2.0, y1_bot, hz), (-2.0, y1_bot, hz), 0.24)

    for side in (-1.0, 1.0):
        for px in (2.55, 10.6, 18.8, 27.6):
            b.add_box("light_grey_concrete", side * px, split_y * 0.5, hz, 0.85, split_y, 0.65, 0.28)
            b.add_box("light_grey_concrete", side * px, split_y + (y1_bot - split_y) * 0.5, hz, 0.85, y1_bot - split_y, 0.65, 0.28)
        for bx0, bx1 in ((3.00, 10.15), (11.05, 18.35), (19.25, 27.15)):
            x_lo, x_hi = (side * bx0, side * bx1) if side > 0 else (side * bx1, side * bx0)
            # Split glass shopfront at split_y so cutaway shows lower storefront glazing cleanly
            b.add_quad("curtain_glass_teal", (x_lo, 0.44, hz - 0.12), (x_hi, 0.44, hz - 0.12),
                       (x_hi, split_y, hz - 0.12), (x_lo, split_y, hz - 0.12), 0.24)
            b.add_quad("curtain_glass_teal", (x_lo, split_y, hz - 0.12), (x_hi, split_y, hz - 0.12),
                       (x_hi, y1_bot - 0.18, hz - 0.12), (x_lo, y1_bot - 0.18, hz - 0.12), 0.24)
            b.add_box("light_grey_concrete", 0.5 * (x_lo + x_hi), 0.22, hz - 0.10, abs(x_hi - x_lo), 0.44, 0.32, 0.3)
            b.add_box("brushed_steel", 0.5 * (x_lo + x_hi), y1_bot - 0.10, hz - 0.10, abs(x_hi - x_lo), 0.20, 0.26, 0.5)
            b.add_box("brushed_steel", 0.5 * (x_lo + x_hi), split_y * 0.5, hz - 0.08, 0.12, split_y, 0.22, 0.5)

    # B. East (+X, Julius Nyerere Way) OPEN 4.0m-wide Side Entrance (z in [-2.0, +2.0], y in [0.0, 3.60m] completely clear)
    for sz in (-2.08, 2.08):
        b.add_box("brushed_steel", hx, 1.50, sz, 0.36, 3.00, 0.16, 0.5)
        b.add_box("brushed_steel", hx, 3.30, sz, 0.36, 0.60, 0.16, 0.5)
    b.add_box("brushed_steel", hx, 3.68, 0.0, 0.38, 0.16, 4.32, 0.5)
    b.add_quad("curtain_glass_teal", (hx, 3.76, 2.0), (hx, 3.76, -2.0), (hx, y1_bot, -2.0), (hx, y1_bot, 2.0), 0.24)

    for side in (-1.0, 1.0):
        for pz in (2.55, 10.6, 18.6):
            b.add_box("light_grey_concrete", hx, split_y * 0.5, side * pz, 0.65, split_y, 0.85, 0.28)
            b.add_box("light_grey_concrete", hx, split_y + (y1_bot - split_y) * 0.5, side * pz, 0.65, y1_bot - split_y, 0.85, 0.28)
        for bz0, bz1 in ((3.00, 10.15), (11.05, 18.15)):
            z_lo, z_hi = (side * bz0, side * bz1) if side > 0 else (side * bz1, side * bz0)
            b.add_quad("curtain_glass_teal", (hx - 0.12, 0.44, z_hi), (hx - 0.12, 0.44, z_lo),
                       (hx - 0.12, split_y, z_lo), (hx - 0.12, split_y, z_hi), 0.24)
            b.add_quad("curtain_glass_teal", (hx - 0.12, split_y, z_hi), (hx - 0.12, split_y, z_lo),
                       (hx - 0.12, y1_bot - 0.18, z_lo), (hx - 0.12, y1_bot - 0.18, z_hi), 0.24)
            b.add_box("light_grey_concrete", hx - 0.10, 0.22, 0.5 * (z_lo + z_hi), 0.32, 0.44, abs(z_hi - z_lo), 0.3)
            b.add_box("brushed_steel", hx - 0.10, y1_bot - 0.10, 0.5 * (z_lo + z_hi), 0.26, 0.20, abs(z_hi - z_lo), 0.5)

    # C. West (-X) & Rear (-Z) Solid Exterior Walls (split at split_y = 3.0m)
    b.add_box("light_grey_concrete", -hx, split_y * 0.5, 0.0, wall_t, split_y, pd, 0.24)
    b.add_box("light_grey_concrete", -hx, split_y + (y1_bot - split_y) * 0.5, 0.0, wall_t, y1_bot - split_y, pd, 0.24)
    b.add_box("light_grey_concrete", 0.0, split_y * 0.5, -hz, pw, split_y, wall_t, 0.24)
    b.add_box("light_grey_concrete", 0.0, split_y + (y1_bot - split_y) * 0.5, -hz, pw, y1_bot - split_y, wall_t, 0.24)

    # 3. Walkable Ground-Floor Interior Corridors, Pick n Pay Supermarket Bays & Retail Shop Stalls
    part_t = 0.28
    # A. Pick n Pay Supermarket Bays (West Wing, x in [-27.5, -11.5], z in [-14.0, +18.5])
    add_wall_with_doorway(b, "interior_wall", -11.5, 18.6, -11.5, 2.0, 0.0, y1_bot, part_t, 0.50, 4.0, 2.95)
    add_wall_with_doorway(b, "interior_wall", -11.5, 2.0, -11.5, -14.0, 0.0, y1_bot, part_t, 0.45, 3.4, 2.95)
    b.add_box("interior_wall", -19.6, split_y * 0.5, -14.0, 16.2, split_y, part_t, 0.25)
    b.add_box("interior_wall", -19.6, split_y + (y1_bot - split_y) * 0.5, -14.0, 16.2, y1_bot - split_y, part_t, 0.25)

    # 4 Stocked Pick n Pay Supermarket Gondola Aisles + West Wall Chiller Bay
    for ax in (-24.6, -21.0, -17.4, -14.0):
        b.add_box("retail_goods", ax, 1.05, -2.5, 1.10, 2.10, 13.0, 0.45)
        b.add_box("brushed_steel", ax, 2.13, -2.5, 1.16, 0.06, 13.1, 0.5)
        # Endcap promotional displays
        b.add_box("warm_wood", ax, 0.65, 4.35, 1.10, 1.30, 0.55, 0.45)
    # Refrigerated wall display units along West exterior wall
    b.add_box("brushed_steel", -27.2, 1.15, -2.5, 0.90, 2.30, 16.0, 0.4)
    b.add_box("retail_goods", -26.72, 1.15, -2.5, 0.12, 1.95, 15.2, 0.45)
    # 4 Checkout Lanes near front entrance of Pick n Pay
    for cx in (-24.5, -21.0, -17.5, -14.2):
        b.add_box("warm_wood", cx, 0.50, 11.8, 1.25, 1.00, 2.40, 0.4)
        b.add_box("brushed_steel", cx, 1.03, 11.8, 1.30, 0.06, 2.44, 0.5)
        b.add_box("dark_frame_metal", cx + 0.35, 1.24, 12.6, 0.32, 0.36, 0.32, 0.5)

    # B. East-Front Retail Shop Stall 1 (Boutique / Electronics, x in [11.5, 27.5], z in [10.0, 18.6])
    add_wall_with_doorway(b, "interior_wall", 11.5, 18.6, 11.5, 10.0, 0.0, y1_bot, part_t, 0.50, 3.6, 2.95)
    b.add_box("interior_wall", 19.5, split_y * 0.5, 10.0, 16.0, split_y, part_t, 0.25)
    b.add_box("interior_wall", 19.5, split_y + (y1_bot - split_y) * 0.5, 10.0, 16.0, y1_bot - split_y, part_t, 0.25)
    # Stall 1 sales counter, back shelves & central display tables
    b.add_box("warm_wood", 23.6, 0.55, 14.3, 1.15, 1.10, 5.4, 0.4)
    b.add_box("light_grey_concrete", 23.6, 1.14, 14.3, 1.28, 0.08, 5.5, 0.4)
    b.add_box("retail_goods", 19.5, 1.05, 10.55, 10.5, 2.10, 0.72, 0.45)
    b.add_box("brushed_steel", 19.5, 2.13, 10.55, 10.6, 0.06, 0.76, 0.5)
    for tx in (15.8, 19.6):
        b.add_box("warm_wood", tx, 0.45, 14.8, 2.2, 0.90, 1.35, 0.4)
        b.add_box("retail_goods", tx, 1.08, 14.8, 1.8, 0.36, 0.95, 0.5)

    # C. East-Mid-Front Retail Shop Stall 2 (Joina Mall Cafe & Bakery, x in [11.5, 27.5], z in [2.8, 10.0])
    # Leaves wide 5.6m East-West corridor (z in [-2.8, +2.8]) straight from Julius Nyerere Way entrance!
    add_wall_with_doorway(b, "interior_wall", 11.5, 10.0, 11.5, 2.8, 0.0, y1_bot, part_t, 0.50, 3.6, 2.95)
    add_wall_with_doorway(b, "interior_wall", 11.5, 2.8, 27.5, 2.8, 0.0, y1_bot, part_t, 0.35, 3.2, 2.95)
    b.add_box("warm_wood", 24.0, 0.55, 6.4, 1.20, 1.10, 4.8, 0.4)
    b.add_box("light_grey_concrete", 24.0, 1.14, 6.4, 1.32, 0.08, 4.9, 0.4)
    b.add_box("retail_goods", 26.2, 1.05, 6.4, 0.65, 2.10, 5.2, 0.45)
    for tx, tz in ((15.5, 7.6), (19.8, 7.6), (15.5, 4.8), (19.8, 4.8)):
        add_outward_cylinder(b, "dark_frame_metal", tx, 0.0, tz, 0.07, 0.07, 0.75, segs=6)
        add_outward_cylinder(b, "warm_wood", tx, 0.75, tz, 0.56, 0.56, 0.06, segs=10)
        for ox in (-0.82, 0.82):
            add_outward_cylinder(b, "warm_wood", tx + ox, 0.0, tz, 0.22, 0.22, 0.48, segs=8)

    # D. East-Mid-Rear Retail Shop Stall 3 (Pharmacy / General Retail, x in [11.5, 27.5], z in [-10.8, -2.8])
    add_wall_with_doorway(b, "interior_wall", 11.5, -2.8, 27.5, -2.8, 0.0, y1_bot, part_t, 0.38, 3.4, 2.95)
    add_wall_with_doorway(b, "interior_wall", 11.5, -2.8, 11.5, -10.8, 0.0, y1_bot, part_t, 0.50, 3.4, 2.95)
    b.add_box("interior_wall", 19.5, split_y * 0.5, -10.8, 16.0, split_y, part_t, 0.25)
    b.add_box("interior_wall", 19.5, split_y + (y1_bot - split_y) * 0.5, -10.8, 16.0, y1_bot - split_y, part_t, 0.25)
    # Stall 3 sales counter + 3 stocked merchandise shelving bays
    b.add_box("warm_wood", 15.8, 0.55, -8.8, 4.6, 1.10, 1.00, 0.4)
    b.add_box("light_grey_concrete", 15.8, 1.14, -8.8, 4.8, 0.08, 1.12, 0.4)
    for rx in (20.4, 23.4, 26.2):
        b.add_box("retail_goods", rx, 1.05, -6.8, 0.90, 2.10, 5.8, 0.45)
        b.add_box("brushed_steel", rx, 2.13, -6.8, 0.96, 0.06, 5.9, 0.5)

    # E. East-Rear Reception / Security Desk Room (x in [11.5, 27.5], z in [-18.4, -10.8])
    add_wall_with_doorway(b, "interior_wall", 11.5, -10.8, 11.5, -18.4, 0.0, y1_bot, part_t, 0.50, 3.0, 2.95)
    b.add_box("warm_wood", 20.5, 0.58, -14.8, 4.8, 1.16, 1.05, 0.4)
    b.add_box("light_grey_concrete", 20.5, 1.19, -14.8, 5.0, 0.08, 1.18, 0.4)
    b.add_bench(15.5, 0.0, -13.2, rot_90=False)

    # F. Rear-Center 6-Bay Elevator Lobby Corridor (x in [-11.5, +11.5], z in [-18.5, -10.8])
    add_wall_with_doorway(b, "interior_wall", -11.5, -10.8, 0.0, -10.8, 0.0, y1_bot, part_t, 0.45, 3.6, 2.95)
    add_wall_with_doorway(b, "interior_wall", 0.0, -10.8, 11.5, -10.8, 0.0, y1_bot, part_t, 0.55, 3.6, 2.95)
    for ex in (-8.0, -4.8, -1.6, 1.6, 4.8, 8.0):
        b.add_box("dark_frame_metal", ex, 1.35, -18.45, 1.85, 2.70, 0.18, 0.5)
        b.add_box("brushed_steel", ex - 0.40, 1.30, -18.35, 0.76, 2.55, 0.08, 0.5)
        b.add_box("brushed_steel", ex + 0.40, 1.30, -18.35, 0.76, 2.55, 0.08, 0.5)

    # G. Central Atrium Information Kiosk (low waist-height octagonal counter in front-center atrium)
    b.add_octagonal_prism("warm_wood", 0.0, 0.0, 6.2, 2.4, 2.4, 1.06, 0.40, 0.4)
    b.add_octagonal_prism("light_grey_concrete", 0.0, 1.06, 6.2, 2.58, 2.58, 0.08, 0.42, 0.4)

    # H. Central Atrium Structural Columns (rising full 3-story atrium height 0.0..13.6m, split at split_y=3.0m)
    for cx in (-9.8, 9.8):
        for cz in (-8.0, 1.0, 10.0):
            add_outward_cylinder(b, "cream_precast", cx, 0.0, cz, 0.44, 0.44, split_y, segs=12, uv_scale=0.35)
            add_outward_cylinder(b, "cream_precast", cx, split_y, cz, 0.44, 0.44, y3 - 0.4 - split_y, segs=12, uv_scale=0.35)

    # 4. Central Grand Staircase (22 steps) & Twin Stepped Escalators (Ground y=0 -> Level 2 y1=5.52m)
    n_steps = 22
    step_rise = y1 / n_steps
    step_run = 0.34
    stair_w = 4.0
    z_start = 0.2
    z_end = z_start - n_steps * step_run
    for i in range(n_steps):
        sy_top = (i + 1) * step_rise
        sz = z_start - (i + 0.5) * step_run
        b.add_box("polished_tile", 0.0, sy_top - step_rise * 0.5, sz, stair_w, step_rise, step_run, 0.45)
        b.add_box("brushed_steel", 0.0, sy_top + 0.01, sz + step_run * 0.45, stair_w, 0.02, 0.04, 0.5)
    # Split staircase glass balustrades (lower + upper halves)
    y_st_mid = 0.5 * y1
    z_st_mid = 0.5 * (z_start + z_end)
    for sx in (-stair_w * 0.5 - 0.08, stair_w * 0.5 + 0.08):
        b.add_quad("curtain_glass_teal", (sx, 0.12, z_start), (sx, y_st_mid + 0.12, z_st_mid),
                   (sx, y_st_mid + 1.08, z_st_mid), (sx, 1.08, z_start), 0.35)
        b.add_quad("curtain_glass_teal", (sx, y_st_mid + 0.12, z_st_mid), (sx, y1 + 0.12, z_end),
                   (sx, y1 + 1.08, z_end), (sx, y_st_mid + 1.08, z_st_mid), 0.35)

    # Twin Stepped Escalators flanking the Grand Staircase
    for sx in (-3.6, 3.6):
        build_escalator_flight(b, sx, 0.0, y1, z_start + 0.2, z_end, n_treads=18)

    # Level 2 -> Level 3 Rear Escalator (rising y1=5.52m -> y2=9.82m along the north atrium edge)
    build_escalator_flight(b, -6.2, y1, y2, -7.8, -0.8, n_treads=14)
    build_escalator_flight(b, 6.2, y1, y2, -7.8, -0.8, n_treads=14)

    # 5. Level 2 (Y = 5.20..5.52m) & Level 3 (Y = 9.50..9.82m) Mezzanine Gallery Decks
    #    Framing the WIDE OPEN CENTRAL ATRIUM SKYLIGHT VOID (x in [-9.6, +9.6], z in [-8.0, +10.0])
    #    rising cleanly through Y = 12m!
    slab_t = 0.32
    bal_h = 1.08
    for deck_bot, deck_top in ((y1_bot, y1), (y2_bot, y2)):
        cy_slab = 0.5 * (deck_bot + deck_top)
        # West & East gallery slabs (outside x in [-9.6, +9.6])
        b.add_box("polished_tile", -18.7, cy_slab, 0.0, 18.2, slab_t, pd - 0.4, 0.3)
        b.add_box("polished_tile", 18.7, cy_slab, 0.0, 18.2, slab_t, pd - 0.4, 0.3)
        # South (+Z) & North (-Z) gallery bridges (outside z in [-8.0, +10.0])
        b.add_box("polished_tile", 0.0, cy_slab, 14.4, 19.2, slab_t, 8.8, 0.3)
        b.add_box("polished_tile", 0.0, cy_slab, -13.4, 19.2, slab_t, 10.8, 0.3)

        # Brushed-steel handrail & teal glass balustrades around the wide open atrium void
        for sx in (-9.55, 9.55):
            b.add_box("brushed_steel", sx, deck_top + bal_h, 1.0, 0.08, 0.08, 18.0, 0.5)
            b.add_quad("curtain_glass_teal", (sx, deck_top + 0.06, -8.0), (sx, deck_top + 0.06, 10.0),
                       (sx, deck_top + bal_h - 0.04, 10.0), (sx, deck_top + bal_h - 0.04, -8.0), 0.35)
        b.add_box("brushed_steel", 0.0, deck_top + bal_h, 9.95, 19.2, 0.08, 0.08, 0.5)
        b.add_quad("curtain_glass_teal", (-9.6, deck_top + 0.06, 9.95), (9.6, deck_top + 0.06, 9.95),
                   (9.6, deck_top + bal_h - 0.04, 9.95), (-9.6, deck_top + bal_h - 0.04, 9.95), 0.35)
        # Rear (-Z) atrium balustrade with stair/escalator landing opening
        for side in (-1.0, 1.0):
            b.add_box("brushed_steel", side * 7.2, deck_top + bal_h, -7.95, 4.8, 0.08, 0.08, 0.5)
            b.add_quad("curtain_glass_teal", (side * 9.6, deck_top + 0.06, -7.95), (side * 4.8, deck_top + 0.06, -7.95),
                       (side * 4.8, deck_top + bal_h - 0.04, -7.95), (side * 9.6, deck_top + bal_h - 0.04, -7.95), 0.35)

    # 6. Podium Upper Exterior Facades (Levels 2 & 3, y = 5.20 .. 14.0m) & Roof Terrace
    for ly, lh, out in ((y1_bot + 0.16, 0.52, 0.48), (y2_bot + 0.16, 0.52, 0.52), (y3 - 0.20, 0.58, 0.68)):
        b.add_box("cream_precast", 0.0, ly, hz + out * 0.5, pw + out * 2.0, lh, 0.55 + out, 0.24)
        b.add_box("cream_precast", 0.0, ly, -hz - out * 0.5, pw + out * 2.0, lh, 0.55 + out, 0.24)
        for side in (-1.0, 1.0):
            b.add_box("cream_precast", side * (hx + out * 0.5), ly, 0.0, 0.55 + out, lh, pd + out * 2.0, 0.24)

    for fy0, fy1 in ((y1 + 0.10, y2_bot - 0.10), (y2 + 0.10, y3 - 0.45)):
        fh = fy1 - fy0
        fym = 0.5 * (fy0 + fy1)
        b.add_quad("curtain_glass_teal", (-hx + 0.5, fy0, hz - 0.16), (hx - 0.5, fy0, hz - 0.16),
                   (hx - 0.5, fy1, hz - 0.16), (-hx + 0.5, fy1, hz - 0.16), 0.20)
        b.add_quad("curtain_glass_teal", (hx - 0.5, fy0, -hz + 0.16), (-hx + 0.5, fy0, -hz + 0.16),
                   (-hx + 0.5, fy1, -hz + 0.16), (hx - 0.5, fy1, -hz + 0.16), 0.20)
        for px in np.linspace(-27.4, 27.4, 11):
            b.add_box("cream_precast", float(px), fym, hz + 0.06, 0.85, fh + 0.1, 0.52, 0.28)
            b.add_box("cream_precast", float(px), fym, -hz - 0.06, 0.85, fh + 0.1, 0.52, 0.28)
        b.add_quad("curtain_glass_teal", (hx - 0.16, fy0, hz - 0.5), (hx - 0.16, fy0, -hz + 0.5),
                   (hx - 0.16, fy1, -hz + 0.5), (hx - 0.16, fy1, hz - 0.5), 0.20)
        b.add_quad("curtain_glass_teal", (-hx + 0.16, fy0, -hz + 0.5), (-hx + 0.16, fy0, hz - 0.5),
                   (-hx + 0.16, fy1, hz - 0.5), (-hx + 0.16, fy1, -hz + 0.5), 0.20)
        for pz in np.linspace(-18.4, 18.4, 8):
            b.add_box("cream_precast", hx + 0.06, fym, float(pz), 0.52, fh + 0.1, 0.85, 0.28)
            b.add_box("cream_precast", -hx - 0.06, fym, float(pz), 0.52, fh + 0.1, 0.85, 0.28)

    # Podium roof deck (open central skylight frame at y=13.7..14.0m so atrium void rises unobstructed past Y=12m)
    b.add_box("light_grey_concrete", -18.8, y3 - 0.15, 0.0, 18.6, 0.30, pd + 0.2, 0.22)
    b.add_box("light_grey_concrete", 18.8, y3 - 0.15, 0.0, 18.6, 0.30, pd + 0.2, 0.22)
    b.add_box("light_grey_concrete", 0.0, y3 - 0.15, 14.5, 19.2, 0.30, 9.2, 0.22)
    b.add_box("light_grey_concrete", 0.0, y3 - 0.15, -13.5, 19.2, 0.30, 11.2, 0.22)
    # Skylight structural mullions spanning the top of the atrium well (y = 13.85m)
    for sx in (-6.4, -3.2, 0.0, 3.2, 6.4):
        b.add_box("brushed_steel", sx, y3 - 0.10, 1.0, 0.18, 0.24, 18.0, 0.5)
    for sz in (-4.0, 1.0, 6.0):
        b.add_box("brushed_steel", 0.0, y3 - 0.10, sz, 19.2, 0.24, 0.18, 0.5)

    # Podium parapet + brushed-steel terrace railing
    par_h = 0.74
    b.add_box("cream_precast", 0.0, y3 + par_h * 0.5, hz + 0.12, pw + 0.6, par_h, 0.45, 0.28)
    b.add_box("cream_precast", 0.0, y3 + par_h * 0.5, -hz - 0.12, pw + 0.6, par_h, 0.45, 0.28)
    for side in (-1.0, 1.0):
        b.add_box("cream_precast", side * (hx + 0.12), y3 + par_h * 0.5, 0.0, 0.45, par_h, pd + 0.6, 0.28)
    ry = y3 + par_h + 0.48
    b.add_box("brushed_steel", 0.0, ry, hz + 0.12, pw + 0.6, 0.07, 0.08, 0.5)
    b.add_box("brushed_steel", 0.0, ry, -hz - 0.12, pw + 0.6, 0.07, 0.08, 0.5)
    for side in (-1.0, 1.0):
        b.add_box("brushed_steel", side * (hx + 0.12), ry, 0.0, 0.08, 0.07, pd + 0.6, 0.5)
    for px in np.linspace(-27.5, 27.5, 13):
        for zs in (-1.0, 1.0):
            b.add_box("brushed_steel", float(px), y3 + par_h + 0.24, zs * (hz + 0.12), 0.07, 0.48, 0.07, 0.5)
    for tx in (-22.0, -14.0, 18.0, 24.0):
        b.add_box("light_grey_concrete", tx, y3 + 0.36, 15.8, 3.4, 0.72, 1.35, 0.35)
        add_outward_cylinder(b, "jacaranda_canopy", tx, y3 + 0.70, 15.8, 0.72, 0.50, 0.65, segs=8)

    # 7. Entrance Canopies (strictly at Y >= 5.20m) & Crisp "JOINA CITY" + "PICK N PAY" + "CAFE" Signage
    b.add_box("brushed_steel", 0.0, 5.38, hz + 2.2, 13.6, 0.34, 4.4, 0.4)
    b.add_box("curtain_glass_teal", 0.0, 5.58, hz + 2.2, 12.8, 0.08, 3.8, 0.3)
    b.add_box("dark_frame_metal", 0.0, 6.55, hz + 4.25, 10.6, 2.05, 0.34, 0.4)
    add_sign_quad_front(b, "joina_city_sign", -5.1, 5.1, 5.62, 7.48, hz + 4.44)

    b.add_box("brushed_steel", hx + 1.8, 5.38, 0.0, 3.6, 0.34, 10.2, 0.4)
    b.add_box("dark_frame_metal", hx + 3.45, 6.45, 0.0, 0.32, 1.85, 8.6, 0.4)
    add_sign_quad_right(b, "joina_city_sign", -4.15, 4.15, 5.62, 7.28, hx + 3.63)

    b.add_box("dark_frame_metal", -18.8, 5.68, hz + 0.52, 8.2, 1.25, 0.24, 0.4)
    add_sign_quad_front(b, "picknpay_sign", -22.7, -14.9, 5.12, 6.24, hz + 0.66)

    b.add_box("dark_frame_metal", 18.8, 5.68, hz + 0.52, 7.6, 1.15, 0.24, 0.4)
    add_sign_quad_front(b, "cafe_sign", 15.2, 22.4, 5.18, 6.18, hz + 0.66)


def build_asymmetric_tower_and_halo_crown(b: ArchitecturalBuilder):
    """Sharpened reference-locked Joina City Harare exterior:
    crisp cream/beige horizontal precast spandrels, curved teal-blue curtain glass with
    vertical aluminum mullions, distinct cylindrical upper drum, and elevated circular
    concrete ring/halo crown on 16 architectural columns."""
    y_base = 14.00
    n_slab_floors = 16  # Floors 4..19
    fh = 3.90
    y_slab_top = y_base + n_slab_floors * fh  # 76.40m

    # --- PART A: WEST WING — WARM CREAM/BEIGE PRECAST SLAB WITH CRISP HORIZONTAL SPANDRELS ---
    wx0, wx1 = -19.5, 2.0
    wz0, wz1 = -11.0, 10.2
    w_cx, w_cz = 0.5 * (wx0 + wx1), 0.5 * (wz0 + wz1)
    w_sx, w_sz = wx1 - wx0, wz1 - wz0

    b.add_box("curtain_glass_teal", w_cx, y_base + (y_slab_top - y_base) * 0.5, w_cz, w_sx - 0.55, y_slab_top - y_base - 0.2, w_sz - 0.55, 0.20)

    for fi in range(n_slab_floors):
        fy0 = y_base + fi * fh
        fy1 = fy0 + fh
        sp_h = 1.46
        # Crisp cream/beige precast horizontal spandrel slab
        b.add_box("cream_precast", w_cx, fy0 + sp_h * 0.5, w_cz, w_sx, sp_h, w_sz, 0.22)
        b.add_box("cream_precast", w_cx, fy1 - 0.18, w_cz, w_sx, 0.36, w_sz, 0.22)
        # Projecting architectural drip-edge sill ledges on front, rear & west
        b.add_box("light_grey_concrete", w_cx, fy0 + sp_h + 0.06, wz1 + 0.12, w_sx + 0.20, 0.12, 0.28, 0.3)
        b.add_box("light_grey_concrete", w_cx, fy0 + sp_h + 0.06, wz0 - 0.12, w_sx + 0.20, 0.12, 0.28, 0.3)
        b.add_box("light_grey_concrete", wx0 - 0.12, fy0 + sp_h + 0.06, w_cz, 0.28, 0.12, w_sz + 0.20, 0.3)

        win_y0, win_y1 = fy0 + sp_h, fy1 - 0.36
        win_h = win_y1 - win_y0
        win_ym = 0.5 * (win_y0 + win_y1)
        px_list = np.linspace(wx0 + 0.55, wx1 - 0.55, 7)
        for px in px_list:
            b.add_box("cream_precast", float(px), win_ym, wz1 - 0.22, 0.95, win_h + 0.04, 0.44, 0.25)
            b.add_box("cream_precast", float(px), win_ym, wz0 + 0.22, 0.95, win_h + 0.04, 0.44, 0.25)
        for k in range(len(px_list) - 1):
            mx = 0.5 * (float(px_list[k]) + float(px_list[k + 1]))
            b.add_box("brushed_steel", mx, win_ym, wz1 - 0.22, 0.09, win_h, 0.14, 0.5)
        for pz in np.linspace(wz0 + 0.55, wz1 - 0.55, 6):
            b.add_box("cream_precast", wx0 + 0.22, win_ym, float(pz), 0.44, win_h + 0.04, 0.95, 0.25)

    b.add_box("light_grey_concrete", w_cx, y_slab_top + 0.25, w_cz, w_sx + 0.24, 0.50, w_sz + 0.24, 0.24)
    b.add_box("cream_precast", w_cx, y_slab_top + 0.85, wz1 - 0.20, w_sx, 0.78, 0.42, 0.26)
    b.add_box("cream_precast", w_cx, y_slab_top + 0.85, wz0 + 0.20, w_sx, 0.78, 0.42, 0.26)
    b.add_box("cream_precast", wx0 + 0.20, y_slab_top + 0.85, w_cz, 0.42, 0.78, w_sz, 0.26)

    # Signature Dark-Blue Rectangular Billboard Panel on Upper Cream Wall (Floors 16-19)
    bb_x0, bb_x1 = -17.6, -3.2
    bb_y0, bb_y1 = y_base + 12.2 * fh, y_base + 15.6 * fh
    b.add_box("dark_frame_metal", 0.5 * (bb_x0 + bb_x1), 0.5 * (bb_y0 + bb_y1), wz1 + 0.24, (bb_x1 - bb_x0) + 0.4, (bb_y1 - bb_y0) + 0.4, 0.36, 0.4)
    add_sign_quad_front(b, "billboard_blue", bb_x0, bb_x1, bb_y0, bb_y1, wz1 + 0.44)

    # --- PART B: EAST / CURVED-CORNER WING — CRISP SPANDRELS + CURVED TEAL GLASS + VERTICAL ALUMINUM MULLIONS ---
    cx_arc, cz_arc = 7.4, 0.6
    r_glass, r_spandrel = 10.35, 10.85
    arc_segs = 24

    for fi in range(n_slab_floors):
        fy0 = y_base + fi * fh
        sp_h = 1.18
        gl_y0, gl_y1 = fy0 + sp_h, fy0 + fh

        # Crisp cream/beige curved horizontal precast spandrel band + projecting top sill ledge
        add_curved_arc_wall(b, "cream_precast", cx_arc, cz_arc, r_spandrel, 95.0, -95.0, fy0, gl_y0, segs=arc_segs, uv_scale=0.22)
        add_curved_arc_ledge(b, "light_grey_concrete", cx_arc, cz_arc, r_glass, r_spandrel + 0.14, 95.0, -95.0, gl_y0 - 0.12, gl_y0, segs=arc_segs, uv_scale=0.35)
        b.add_box("cream_precast", 4.4, fy0 + sp_h * 0.5, cz_arc + r_spandrel - 0.35, 6.2, sp_h, 0.72, 0.22)
        b.add_box("cream_precast", 4.4, fy0 + sp_h * 0.5, cz_arc - r_spandrel + 0.35, 6.2, sp_h, 0.72, 0.22)

        # Curved teal-blue curtain-wall glass band
        add_curved_arc_wall(b, "curtain_glass_teal", cx_arc, cz_arc, r_glass, 95.0, -95.0, gl_y0, gl_y1, segs=arc_segs, uv_scale=0.18)
        b.add_quad("curtain_glass_teal", (1.5, gl_y0, cz_arc + r_glass), (cx_arc, gl_y0, cz_arc + r_glass),
                   (cx_arc, gl_y1, cz_arc + r_glass), (1.5, gl_y1, cz_arc + r_glass), 0.18)
        b.add_quad("curtain_glass_teal", (cx_arc, gl_y0, cz_arc - r_glass), (1.5, gl_y0, cz_arc - r_glass),
                   (1.5, gl_y1, cz_arc - r_glass), (cx_arc, gl_y1, cz_arc - r_glass), 0.18)

        # Crisp vertical brushed-aluminum mullions around entire curved teal-blue glass band
        for mi in range(arc_segs + 1):
            ang = math.radians(95.0 - 190.0 * (mi / arc_segs))
            mx = cx_arc + (r_glass + 0.10) * math.cos(ang)
            mz = cz_arc + (r_glass + 0.10) * math.sin(ang)
            w_ax = np.array([math.cos(ang), 0.0, math.sin(ang)])
            v_ax = np.array([0.0, 1.0, 0.0])
            u_ax = np.cross(v_ax, w_ax)
            add_oriented_box(b, "brushed_steel", (mx, 0.5 * (gl_y0 + gl_y1), mz), u_ax, v_ax, w_ax, 0.12, gl_y1 - gl_y0, 0.22, 0.5)
        # Straight connector mullions between West wing and curved arc
        for sx_m in (3.0, 5.2):
            b.add_box("brushed_steel", sx_m, 0.5 * (gl_y0 + gl_y1), cz_arc + r_glass + 0.08, 0.12, gl_y1 - gl_y0, 0.20, 0.5)
            b.add_box("brushed_steel", sx_m, 0.5 * (gl_y0 + gl_y1), cz_arc - r_glass - 0.08, 0.12, gl_y1 - gl_y0, 0.20, 0.5)

    add_outward_cylinder(b, "light_grey_concrete", cx_arc, y_slab_top - 0.10, cz_arc, r_spandrel + 0.10, r_spandrel + 0.10, 0.60, segs=32, uv_scale=0.22, cap_top=True)
    b.add_box("light_grey_concrete", 4.4, y_slab_top + 0.20, cz_arc, 6.2, 0.60, (r_spandrel + 0.10) * 2.0, 0.22)

    # --- PART C: DISTINCT CYLINDRICAL UPPER DRUM (Floors 20-24, STRICTLY OUTWARD NORMALS!) ---
    drum_cx, drum_cz = 1.8, 0.4
    r_drum_glass, r_drum_spandrel = 10.15, 10.68
    drum_segs = 36
    n_drum_floors = 5  # Floors 20..24

    # Crisp architectural setback plinth collar at base of cylindrical upper drum
    add_outward_cylinder(b, "light_grey_concrete", drum_cx, y_slab_top + 0.45, drum_cz, r_drum_spandrel + 0.55, r_drum_spandrel + 0.45, 0.85, segs=drum_segs, uv_scale=0.24, cap_top=True)
    y_drum_start = y_slab_top + 1.30

    for di in range(n_drum_floors):
        dy0 = y_drum_start + di * fh
        sp_h = 1.26
        gl_y0, gl_y1 = dy0 + sp_h, dy0 + fh

        # Alternating crisp cream/beige horizontal precast spandrel band + teal-blue curtain glass band
        add_outward_cylinder(b, "cream_precast", drum_cx, dy0, drum_cz, r_drum_spandrel, r_drum_spandrel, sp_h, segs=drum_segs, uv_scale=0.22, cap_top=False)
        add_outward_cylinder(b, "curtain_glass_teal", drum_cx, gl_y0, drum_cz, r_drum_glass, r_drum_glass, gl_y1 - gl_y0, segs=drum_segs, uv_scale=0.18, cap_top=False)
        # Projecting horizontal concrete sill lip ring
        add_outward_ring(b, "light_grey_concrete", drum_cx, gl_y0 - 0.14, drum_cz, r_drum_glass, r_drum_spandrel + 0.14, 0.14, segs=drum_segs, uv_scale=0.35, cap_bottom=True)

        # Crisp vertical aluminum mullions all around the cylindrical drum glass band
        for mi in range(0, drum_segs, 2):
            ang = 2.0 * math.pi * mi / drum_segs
            mx = drum_cx + (r_drum_glass + 0.10) * math.cos(ang)
            mz = drum_cz + (r_drum_glass + 0.10) * math.sin(ang)
            w_ax = np.array([math.cos(ang), 0.0, math.sin(ang)])
            v_ax = np.array([0.0, 1.0, 0.0])
            u_ax = np.cross(v_ax, w_ax)
            add_oriented_box(b, "brushed_steel", (mx, 0.5 * (gl_y0 + gl_y1), mz), u_ax, v_ax, w_ax, 0.13, gl_y1 - gl_y0, 0.22, 0.5)

    y_drum_top = y_drum_start + n_drum_floors * fh  # 97.20m
    add_outward_cylinder(b, "cream_precast", drum_cx, y_drum_top, drum_cz, r_drum_spandrel + 0.20, r_drum_spandrel + 0.20, 1.05, segs=drum_segs, uv_scale=0.22, cap_top=True)
    # Recessed low mechanical core neatly centered inside drum roof
    add_outward_cylinder(b, "light_grey_concrete", drum_cx, y_drum_top + 1.05, drum_cz, 5.0, 4.8, 2.2, segs=18, uv_scale=0.25, cap_top=True)
    b.add_hvac_unit(drum_cx - 2.1, y_drum_top + 3.25, drum_cz, scale=0.85)
    b.add_hvac_unit(drum_cx + 2.1, y_drum_top + 3.25, drum_cz, scale=0.85)

    # --- PART D: ELEVATED CIRCULAR CONCRETE RING / HALO CROWN ON 16 ARCHITECTURAL COLUMNS ---
    halo_y0 = y_drum_top + 4.35   # 101.55m (clear open sky band between columns!)
    halo_h = 2.65                 # Top at 104.20m (NO gothic spire!)
    r_halo_in, r_halo_out = 9.00, 12.25

    n_cols = 16
    col_h = halo_y0 - (y_drum_top + 1.05) + 0.15
    for fi in range(n_cols):
        ang = 2.0 * math.pi * fi / n_cols
        col_r = 10.60
        cx_c = drum_cx + col_r * math.cos(ang)
        cz_c = drum_cz + col_r * math.sin(ang)
        # Distinct cylindrical precast concrete crown columns + capital & base collar
        add_outward_cylinder(b, "cream_precast", cx_c, y_drum_top + 1.00, cz_c, 0.46, 0.42, col_h, segs=10, uv_scale=0.35, cap_top=False)
        add_outward_cylinder(b, "light_grey_concrete", cx_c, y_drum_top + 1.00, cz_c, 0.58, 0.52, 0.35, segs=10, uv_scale=0.40, cap_top=True)
        # Inner brushed-steel structural bracing strut
        w_ax = np.array([math.cos(ang), 0.0, math.sin(ang)])
        v_ax = np.array([0.0, 1.0, 0.0])
        u_ax = np.cross(v_ax, w_ax)
        add_oriented_box(b, "brushed_steel", (drum_cx + 9.45 * math.cos(ang), y_drum_top + 1.05 + col_h * 0.5, drum_cz + 9.45 * math.sin(ang)), u_ax, v_ax, w_ax, 0.18, col_h - 0.1, 0.28, 0.5)

    # Strictly outward-normal elevated circular concrete halo ring + soffit reveal + brushed-steel coping
    add_outward_ring(b, "cream_precast", drum_cx, halo_y0, drum_cz, r_halo_in, r_halo_out, halo_h, segs=36, uv_scale=0.22, cap_bottom=True)
    add_outward_ring(b, "light_grey_concrete", drum_cx, halo_y0 - 0.16, drum_cz, r_halo_in + 0.25, r_halo_out - 0.25, 0.16, segs=36, uv_scale=0.35, cap_bottom=True)
    add_outward_ring(b, "brushed_steel", drum_cx, halo_y0 + halo_h, drum_cz, r_halo_in - 0.08, r_halo_out + 0.10, 0.18, segs=36, uv_scale=0.40, cap_bottom=True)


def main():
    print("Generating Joina City Harare reference-locked PBR materials...")
    mat_lib = make_material_library(size=512)
    ref_mats = make_joina_reference_materials(size=512)

    builder = ArchitecturalBuilder()
    for mname, pbr_tuple in ref_mats.items():
        builder.register_custom_material(mname, pbr_tuple)

    builder.register_custom_material(
        "joina_city_sign",
        make_crisp_sign("JOINA CITY", bg_rgb=(18, 42, 92), fg_rgb=(252, 250, 242), border_rgb=(218, 192, 112), font_size=126),
    )
    builder.register_custom_material(
        "picknpay_sign",
        make_crisp_sign("PICK N PAY", bg_rgb=(18, 46, 102), fg_rgb=(252, 252, 254), border_rgb=(220, 44, 48), w=512, h=128, font_size=64),
    )
    builder.register_custom_material(
        "cafe_sign",
        make_crisp_sign("JOINA MALL CAFE", bg_rgb=(42, 32, 26), fg_rgb=(248, 226, 174), border_rgb=(210, 172, 98), w=512, h=128, font_size=46),
    )

    print("Building bright sunlit Harare streetscape (Jason Moyo Ave & Julius Nyerere Way)...")
    build_streetscape(builder)

    print("Building 1:1 walkable hollow 3-story mall podium (Y>=5.2m ceiling, skylight void through Y=12m, 4.0m entrances, Pick n Pay & retail stalls)...")
    build_walkable_podium_and_interior(builder)

    print("Building sharpened asymmetric curved-corner tower, cylindrical upper drum, and column-supported halo crown...")
    build_asymmetric_tower_and_halo_crown(builder)

    tris, byte_size, tex_count = builder.export_glb(OUT_GLB, "JoinaCityTower", mat_lib)
    print(f"\nExported: {OUT_GLB}")
    print(f"Materials used: {len(builder.buckets)} ({', '.join(sorted(builder.buckets.keys()))})")
    print(f"Triangles: {tris:,}")
    print(f"Byte size: {byte_size:,} bytes ({byte_size / (1024 * 1024):.2f} MB)")
    print(f"Embedded PBR textures: {tex_count}")

    all_pts = np.vstack([np.asarray(v[0], dtype=np.float32) for v in builder.buckets.values()])
    bmin, bmax = all_pts.min(axis=0), all_pts.max(axis=0)
    dims = bmax - bmin
    print(f"Overall dimensions (W x H x D): {dims[0]:.2f}m x {dims[1]:.2f}m x {dims[2]:.2f}m")


if __name__ == "__main__":
    main()
