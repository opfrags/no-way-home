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

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
BASE_OUT = os.path.join(SCRIPT_DIR, "assets", "blender")
PREVIEW_DIR = os.path.join(SCRIPT_DIR, "previews_north_suburbs")
os.makedirs(PREVIEW_DIR, exist_ok=True)

OUT_CHISIPITE = os.path.join(BASE_OUT, "chisipite_glen_lorne", "chisipite_courtyard_pavilion.glb")
OUT_GLEN_LORNE = os.path.join(BASE_OUT, "chisipite_glen_lorne", "glen_lorne_estate_gatehouse.glb")
OUT_POMONA = os.path.join(BASE_OUT, "vainona_pomona", "pomona_farmers_market.glb")
OUT_VAINONA = os.path.join(BASE_OUT, "vainona_pomona", "vainona_civic_rotunda.glb")


# ---------------------------------------------------------------------------
# Procedural Bright Sunlit Harare PBR Material Library (Zero Dark Ground Pads)
# ---------------------------------------------------------------------------

def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.4):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h.astype(np.float32), strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_hd_sign_material(
    text: str,
    bg_rgb=(54, 28, 22),
    fg_rgb=(252, 232, 162),
    border_rgb=(225, 190, 108),
    font_size=64,
    w=1024,
    h=192,
    metallic=0.28,
    roughness=0.30,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=5)
    draw.rectangle([18, 18, w - 19, h - 19], outline=border_rgb, width=2)
    for cx in (32, w - 32):
        for cy in (32, h - 32):
            draw.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=border_rgb)
    font = None
    for fpath in (
        "/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ):
        if os.path.exists(fpath):
            try:
                font = ImageFont.truetype(fpath, font_size)
                break
            except Exception:
                pass
    if font is None:
        font = ImageFont.load_default()
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1]
    draw.text((tx + 3, ty + 3), text, fill=(14, 12, 12), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.2)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.where(lum > 0.48, int(min(0.85, metallic + 0.42) * 255), int(metallic * 255)).astype(np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_north_suburbs_materials(size: int = 512):
    rng = np.random.default_rng(707)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Sunlit Harare Cream-Ochre Exterior Plaster
    n_fine = rng.normal(0.0, 0.015, (size, size))
    swirl = 0.018 * np.sin(x * 0.05 + np.cos(y * 0.04)) + 0.012 * np.cos(y * 0.07)
    r = 0.90 + swirl + n_fine
    g = 0.84 + swirl * 0.9 + n_fine
    b = 0.72 + swirl * 0.7 + n_fine
    mats["warm_plaster"] = pack_pbr(np.stack([r, g, b], axis=-1), 0.55 + swirl * 3.0 + n_fine * 3.0,
                                    np.clip(0.82 + n_fine * 2.0, 0.68, 0.95), np.zeros((size, size)), 2.0)

    # 2. Bright Ivory Interior Wall / Ceiling Plaster
    r = 0.94 + n_fine * 0.7
    g = 0.91 + n_fine * 0.7
    b = 0.85 + n_fine * 0.7
    mats["bright_interior_plaster"] = pack_pbr(np.stack([r, g, b], axis=-1), 0.52 + n_fine * 2.0,
                                               np.full((size, size), 0.84), np.zeros((size, size)), 1.6)

    # 3. Sunlit Terracotta & Buff Courtyard Tiles (Bright Daylight Ground)
    tw = 64
    grout = ((x % tw) < 3) | ((y % tw) < 3)
    ti = (x // tw)
    tj = (y // tw)
    checker = ((ti + tj) % 2) == 0
    tv = rng.normal(0.0, 0.025, (size // tw + 1, size // tw + 1))[tj, ti]
    gr = rng.normal(0.0, 0.015, (size, size))
    r = np.where(grout, 0.64, np.where(checker, 0.82 + tv + gr, 0.77 + tv + gr))
    g = np.where(grout, 0.59, np.where(checker, 0.68 + tv + gr, 0.57 + tv + gr))
    b = np.where(grout, 0.52, np.where(checker, 0.54 + tv + gr, 0.43 + tv + gr))
    mats["sunlit_courtyard_tile"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                             np.where(grout, 0.25, 0.78 + gr * 1.5),
                                             np.where(grout, 0.92, 0.72), np.zeros((size, size)), 2.4)

    # 4. Bright Interlocking Estate Driveway Pavers (Warm Sandstone / Buff — NO DARK ASPHALT)
    pw, ph = 32, 64
    xs_p = (x + ((y // ph) % 2) * (pw // 2)) % size
    pm = ((xs_p % pw) < 2) | ((y % ph) < 2)
    pv = rng.normal(0.0, 0.032, (size // ph + 1, size // pw + 2))[y // ph, xs_p // pw]
    r = np.where(pm, 0.56, 0.76 + pv + gr)
    g = np.where(pm, 0.53, 0.70 + pv + gr)
    b = np.where(pm, 0.48, 0.61 + pv + gr)
    mats["bright_cobble_drive"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                           np.where(pm, 0.22, 0.80 + gr * 1.6),
                                           np.where(pm, 0.92, 0.78), np.zeros((size, size)), 2.6)

    # 5. Bright Honed Daylight Granite / Travertine Civic Plaza Stone
    gw = 64
    gm = ((x % gw) < 2) | ((y % gw) < 2)
    gv = rng.normal(0.0, 0.022, (size // gw + 1, size // gw + 1))[y // gw, x // gw]
    base_pl = np.where(gm, 0.62, 0.83 + gv + gr)
    mats["sunlit_stone_plaza"] = pack_pbr(np.stack([base_pl * 1.01, base_pl * 0.98, base_pl * 0.92], axis=-1),
                                          np.where(gm, 0.30, 0.78 + gr * 1.4),
                                          np.where(gm, 0.88, 0.52), np.full((size, size), 0.04), 2.2)

    # 6. Warm Interior Terrazzo Floor Tile (Walkable Room Floors)
    zw = 64
    zm = ((x % zw) < 2) | ((y % zw) < 2)
    speck = (rng.random((size, size)) > 0.92).astype(np.float32) * 0.14
    r = np.where(zm, 0.68, 0.88 - speck * 0.4 + gr)
    g = np.where(zm, 0.65, 0.84 - speck * 0.7 + gr)
    b = np.where(zm, 0.60, 0.76 - speck * 0.9 + gr)
    mats["warm_terrazzo_floor"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                           np.where(zm, 0.35, 0.76 + gr),
                                           np.where(zm, 0.82, 0.34), np.full((size, size), 0.05), 1.8)

    # 7. Terracotta Clay Roof Tiles (Harare Barrel Courses)
    course_h, tile_w = 32, 32
    ri = y // course_h
    xs = (x + (ri % 2) * (tile_w // 2)) % size
    u_tile = (xs % tile_w) / float(tile_w)
    v_course = (y % course_h) / float(course_h)
    arch_prof = np.sin(u_tile * math.pi)
    overlap_shadow = (v_course < 0.14).astype(np.float32)
    tvar = rng.normal(0.0, 0.04, (size // course_h + 1, size // tile_w + 1))[ri, xs // tile_w]
    r = 0.74 + tvar + gr - 0.12 * overlap_shadow + 0.06 * arch_prof
    g = 0.35 + tvar * 0.6 + gr - 0.09 * overlap_shadow + 0.03 * arch_prof
    b = 0.22 + tvar * 0.4 + gr - 0.06 * overlap_shadow + 0.02 * arch_prof
    mats["clay_roof_tile"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                      0.25 + 0.58 * arch_prof + 0.15 * v_course - 0.32 * overlap_shadow,
                                      np.clip(0.72 + gr * 2.0, 0.55, 0.90), np.zeros((size, size)), 3.0)

    # 8. Glen Lorne Hillside Stacked Granite / Dolerite Stone (Sunlit Warm Grey-Ochre)
    rows_s = 12
    rh_s = size // rows_s
    r_idx = y // rh_s
    x_s = (x + ((r_idx * 73) % 97)) % size
    cw_s = 64
    c_idx = x_s // cw_s
    mortar_s = ((y % rh_s) < 4) | ((x_s % cw_s) < 4)
    sv = rng.normal(0.0, 0.06, (rows_s + 1, size // cw_s + 2))[r_idx, c_idx]
    wt = rng.normal(0.0, 0.03, (rows_s + 1, size // cw_s + 2))[r_idx, c_idx]
    gs = rng.normal(0.0, 0.024, (size, size))
    r = np.where(mortar_s, 0.48, 0.60 + sv + wt + gs)
    g = np.where(mortar_s, 0.46, 0.57 + sv + gs)
    b = np.where(mortar_s, 0.43, 0.52 + sv - wt * 0.5 + gs)
    mats["hillside_stone"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                      np.where(mortar_s, 0.18, 0.78 + sv * 0.8 + gs * 2.0),
                                      np.where(mortar_s, 0.92, np.clip(0.76 + gs, 0.60, 0.92)), np.zeros((size, size)), 3.2)

    # 9. Striped Market / Cafe Awning (Forest Green & Cream)
    stripe = ((x // 32) % 2) == 0
    weave = 0.015 * (np.sin(x * 0.9) * np.sin(y * 0.9)) + rng.normal(0.0, 0.010, (size, size))
    r = np.where(stripe, 0.16 + weave, 0.95 + weave)
    g = np.where(stripe, 0.48 + weave, 0.92 + weave)
    b = np.where(stripe, 0.26 + weave, 0.83 + weave)
    mats["market_awning_green"] = pack_pbr(np.stack([r, g, b], axis=-1), 0.50 + weave * 3.0,
                                           np.full((size, size), 0.84), np.zeros((size, size)), 1.8)

    # 10. Striped Market / Cafe Awning (Terracotta & Cream)
    r = np.where(stripe, 0.76 + weave, 0.96 + weave)
    g = np.where(stripe, 0.31 + weave, 0.92 + weave)
    b = np.where(stripe, 0.21 + weave, 0.83 + weave)
    mats["market_awning_terracotta"] = pack_pbr(np.stack([r, g, b], axis=-1), 0.50 + weave * 3.0,
                                                np.full((size, size), 0.84), np.zeros((size, size)), 1.8)

    # 11. Bright Produce & Craft Display Crates
    cell_x, cell_y = x // 64, y // 64
    border_c = ((x % 64) < 5) | ((x % 64) > 58) | ((y % 64) < 5) | ((y % 64) > 58)
    bump = np.sin((x % 16) * math.pi / 16.0) * np.sin((y % 16) * math.pi / 16.0)
    kind = (cell_x * 3 + cell_y * 5) % 4
    pr = np.where(kind == 0, 0.82, np.where(kind == 1, 0.24, np.where(kind == 2, 0.92, 0.86)))
    pg = np.where(kind == 0, 0.22, np.where(kind == 1, 0.62, np.where(kind == 2, 0.60, 0.74)))
    pb = np.where(kind == 0, 0.16, np.where(kind == 1, 0.22, np.where(kind == 2, 0.14, 0.20)))
    pn = rng.normal(0.0, 0.025, (size, size))
    r = np.where(border_c, 0.48 + pn, pr + 0.09 * bump + pn)
    g = np.where(border_c, 0.33 + pn, pg + 0.09 * bump + pn)
    b = np.where(border_c, 0.19 + pn, pb + 0.06 * bump + pn)
    mats["produce_crates"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                      np.where(border_c, 0.85, 0.35 + 0.45 * bump),
                                      np.where(border_c, 0.74, 0.46), np.zeros((size, size)), 2.6)

    # 12. Honed Cream-Ivory Civic Stone / Fluted Limestone (Vainona Rotunda)
    jj = ((x % 128) < 2) | ((y % 64) < 2)
    sp = rng.normal(0.0, 0.015, (size, size))
    b_fl = np.where(jj, 0.66, 0.88 + sp)
    mats["fluted_granite"] = pack_pbr(np.stack([b_fl * 1.01, b_fl * 0.98, b_fl * 0.92], axis=-1),
                                      np.where(jj, 0.32, 0.78 + sp * 1.4),
                                      np.where(jj, 0.84, 0.44 + sp), np.full((size, size), 0.04), 2.0)

    # 13. Sunlit Patinated Copper Standing-Seam Dome Cladding
    seam = (x % 32) < 3
    pat = 0.05 * np.sin(y * 0.04) * np.cos(x * 0.05) + rng.normal(0.0, 0.02, (size, size))
    r = np.where(seam, 0.24, 0.32 + pat * 0.7)
    g = np.where(seam, 0.48, 0.60 + pat)
    b = np.where(seam, 0.44, 0.54 + pat * 0.9)
    mats["copper_dome"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                   np.where(seam, 0.92, 0.48 + pat * 1.5),
                                   np.clip(0.36 + pat, 0.22, 0.56), np.full((size, size), 0.68), 2.6)

    # 14. Lush Garden Foliage
    fl = rng.normal(0.0, 0.055, (size, size))
    mats["garden_foliage"] = pack_pbr(np.stack([0.20 + fl * 0.6, 0.46 + fl, 0.19 + fl * 0.5], axis=-1),
                                      0.5 + fl * 3.0, np.full((size, size), 0.84), np.zeros((size, size)), 2.5)

    # 15. Bright Sky-Reflective Architectural Glass
    px = (x % 64) < 3
    py = (y % 128) < 4
    frame = px | py
    sky = 0.16 * (1.0 - (y % 128) / 128.0)
    r = np.where(frame, 0.26, 0.36 + sky * 0.5)
    g = np.where(frame, 0.27, 0.54 + sky * 0.7)
    b = np.where(frame, 0.28, 0.68 + sky * 0.9)
    mats["daylight_glass"] = pack_pbr(np.stack([r, g, b], axis=-1),
                                      np.where(frame, 0.88, 0.48),
                                      np.where(frame, 0.36, 0.10), np.where(frame, 0.78, 0.22), 1.8)

    # 16. HD Architectural Signs
    mats["sign_chisipite"] = make_hd_sign_material(
        "CHISIPITE COURTYARD", bg_rgb=(76, 34, 24), fg_rgb=(252, 232, 165), border_rgb=(228, 192, 110), font_size=54
    )
    mats["sign_glen_lorne"] = make_hd_sign_material(
        "GLEN LORNE ESTATE", bg_rgb=(42, 46, 48), fg_rgb=(245, 220, 148), border_rgb=(208, 180, 112), font_size=56
    )
    mats["sign_pomona"] = make_hd_sign_material(
        "POMONA MARKET", bg_rgb=(26, 68, 38), fg_rgb=(252, 238, 175), border_rgb=(226, 192, 108), font_size=64
    )
    mats["sign_vainona"] = make_hd_sign_material(
        "VAINONA CIVIC ROTUNDA", bg_rgb=(46, 38, 32), fg_rgb=(250, 224, 142), border_rgb=(218, 184, 104), font_size=48
    )

    return mats


# ---------------------------------------------------------------------------
# Verified Outward-Normal Geometry Helpers (Zero Inverted Normals!)
# ---------------------------------------------------------------------------

def _rot_y(pt, yaw, cx, cz):
    c, s = math.cos(yaw), math.sin(yaw)
    dx, dz = pt[0] - cx, pt[2] - cz
    return (cx + dx * c + dz * s, pt[1], cz - dx * s + dz * c)


def add_sign_quad(b: ArchitecturalBuilder, mat, p0, p1, p2, p3):
    """Upright glTF UV-mapped sign quad (p0=bottom-left, p1=bottom-right, p2=top-right, p3=top-left)."""
    pos, norm, uv, idx = b._b(mat)
    v0, v1, v2, v3 = np.array(p0, float), np.array(p1, float), np.array(p2, float), np.array(p3, float)
    n = np.cross(v1 - v0, v3 - v0)
    ln = np.linalg.norm(n)
    if ln < 1e-8:
        return
    n /= ln
    base = len(pos)
    pos.extend([v0, v1, v2, v3])
    norm.extend([n, n, n, n])
    # glTF UV origin (0,0) is top-left of image
    uv.extend([(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)])
    idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])


def add_rotated_box(b: ArchitecturalBuilder, mat, cx, cy, cz, sx, sy, sz, yaw, uv_scale=0.25):
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    corners = [
        (cx - hx, cy - hy, cz - hz),
        (cx + hx, cy - hy, cz - hz),
        (cx + hx, cy - hy, cz + hz),
        (cx - hx, cy - hy, cz + hz),
        (cx - hx, cy + hy, cz - hz),
        (cx + hx, cy + hy, cz - hz),
        (cx + hx, cy + hy, cz + hz),
        (cx - hx, cy + hy, cz + hz),
    ]
    p = [_rot_y(pt, yaw, cx, cz) for pt in corners]
    b.add_quad(mat, p[3], p[2], p[6], p[7], uv_scale)  # +z
    b.add_quad(mat, p[1], p[0], p[4], p[5], uv_scale)  # -z
    b.add_quad(mat, p[2], p[1], p[5], p[6], uv_scale)  # +x
    b.add_quad(mat, p[0], p[3], p[7], p[4], uv_scale)  # -x
    b.add_quad(mat, p[7], p[6], p[5], p[4], uv_scale)  # +y
    b.add_quad(mat, p[0], p[1], p[2], p[3], uv_scale)  # -y


def add_cyl_out(b: ArchitecturalBuilder, mat, cx, y0, cz, r_bot, r_top, height, segs=16, uv_scale=0.35, cap_top=True, cap_bot=False):
    """Outward-normal cylinder (fixes harare_pbr_kit.add_cylinder's inverted side winding)."""
    y1 = y0 + height
    for i in range(segs):
        # Decrease angle from a1 -> a0 so tangent x up points strictly OUTWARD in right-handed Y-up
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        p0 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
        p1 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
        p2 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
        p3 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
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


def add_ring_out(b: ArchitecturalBuilder, mat, cx, y0, cz, r_in, r_out, height, segs=32, uv_scale=0.35, cap_bot=True):
    """Outward-normal hollow ring (outer faces out, inner faces in, top faces +Y, bottom faces -Y)."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        # Outer wall (outward normal)
        b.add_quad(mat, (cx + r_out * c1, y0, cz + r_out * s1), (cx + r_out * c0, y0, cz + r_out * s0),
                   (cx + r_out * c0, y1, cz + r_out * s0), (cx + r_out * c1, y1, cz + r_out * s1), uv_scale)
        # Inner wall (inward normal toward center)
        b.add_quad(mat, (cx + r_in * c0, y0, cz + r_in * s0), (cx + r_in * c1, y0, cz + r_in * s1),
                   (cx + r_in * c1, y1, cz + r_in * s1), (cx + r_in * c0, y1, cz + r_in * s0), uv_scale)
        # Top rim (+Y normal)
        b.add_quad(mat, (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_out * c0, y1, cz + r_out * s0),
                   (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_in * c1, y1, cz + r_in * s1), uv_scale)
        if cap_bot:
            # Bottom soffit (-Y normal, visible when looking up from inside!)
            b.add_quad(mat, (cx + r_out * c0, y0, cz + r_out * s0), (cx + r_in * c0, y0, cz + r_in * s0),
                       (cx + r_in * c1, y0, cz + r_in * s1), (cx + r_out * c1, y0, cz + r_out * s1), uv_scale)


def add_wall_with_openings(
    b: ArchitecturalBuilder,
    ext_mat,
    int_mat,
    x0, x1, y0, y1, z_center, thickness,
    openings=None,
    axis="x",
    uv_scale=0.30,
):
    """
    Builds a true hollow architectural wall along 'x' (at z=z_center) or 'z' (at x=z_center)
    with explicit unobstructed doorways and window openings.
    openings: list of (u_start, u_end, v_bot, v_top) in local wall coords along [x0..x1] and [y0..y1].
    """
    openings = sorted(openings or [], key=lambda o: o[0])
    cur = x0
    segs = []
    for u0, u1, vb, vt in openings:
        if u0 > cur + 1e-3:
            segs.append((cur, u0, y0, y1))
        if vb > y0 + 1e-3:
            segs.append((u0, u1, y0, vb))  # sill wall below window
        if vt < y1 - 1e-3:
            segs.append((u0, u1, vt, y1))  # header lintel above doorway/window
        cur = max(cur, u1)
    if cur < x1 - 1e-3:
        segs.append((cur, x1, y0, y1))

    ht = thickness * 0.5
    for s0, s1, ya, yb in segs:
        sm = (s0 + s1) * 0.5
        sl = s1 - s0
        ym = (ya + yb) * 0.5
        sh = yb - ya
        if sl < 1e-3 or sh < 1e-3:
            continue
        if axis == "x":
            # Exterior half + interior half so inside rooms have bright plaster walls!
            b.add_box(ext_mat, sm, ym, z_center + ht * 0.5, sl, sh, ht, uv_scale)
            b.add_box(int_mat, sm, ym, z_center - ht * 0.5, sl, sh, ht, uv_scale)
        else:
            b.add_box(ext_mat, z_center + ht * 0.5, ym, sm, ht, sh, sl, uv_scale)
            b.add_box(int_mat, z_center - ht * 0.5, ym, sm, ht, sh, sl, uv_scale)


def add_hip_roof(b: ArchitecturalBuilder, roof_mat, trim_mat, cx, y_eave, cz, wx, lz, ridge_h, overhang=0.65, uv_scale=0.35):
    hx = wx * 0.5 + overhang
    hz = lz * 0.5 + overhang
    if wx >= lz:
        r_half = max(0.25, (wx - lz) * 0.5)
        r0 = (cx - r_half, y_eave + ridge_h, cz)
        r1 = (cx + r_half, y_eave + ridge_h, cz)
        c00 = (cx - hx, y_eave, cz - hz)
        c10 = (cx + hx, y_eave, cz - hz)
        c11 = (cx + hx, y_eave, cz + hz)
        c01 = (cx - hx, y_eave, cz + hz)
        b.add_quad(roof_mat, c01, c11, r1, r0, uv_scale)
        b.add_quad(roof_mat, c10, c00, r0, r1, uv_scale)
        b.add_tri(roof_mat, c11, c10, r1, uv_scale)
        b.add_tri(roof_mat, c00, c01, r0, uv_scale)
        b.add_box(trim_mat, cx, y_eave + ridge_h + 0.06, cz, r_half * 2.0 + 0.2, 0.16, 0.22, 0.5)
        for rx_end in (cx - r_half, cx + r_half):
            add_cyl_out(b, trim_mat, rx_end, y_eave + ridge_h + 0.12, cz, 0.10, 0.03, 0.28, 10)
    else:
        r_half = max(0.25, (lz - wx) * 0.5)
        r0 = (cx, y_eave + ridge_h, cz - r_half)
        r1 = (cx, y_eave + ridge_h, cz + r_half)
        c00 = (cx - hx, y_eave, cz - hz)
        c10 = (cx + hx, y_eave, cz - hz)
        c11 = (cx + hx, y_eave, cz + hz)
        c01 = (cx - hx, y_eave, cz + hz)
        b.add_quad(roof_mat, c11, c10, r0, r1, uv_scale)
        b.add_quad(roof_mat, c00, c01, r1, r0, uv_scale)
        b.add_tri(roof_mat, c01, c11, r1, uv_scale)
        b.add_tri(roof_mat, c10, c00, r0, uv_scale)
        b.add_box(trim_mat, cx, y_eave + ridge_h + 0.06, cz, 0.22, 0.16, r_half * 2.0 + 0.2, 0.5)
        for rz_end in (cz - r_half, cz + r_half):
            add_cyl_out(b, trim_mat, cx, y_eave + ridge_h + 0.12, rz_end, 0.10, 0.03, 0.28, 10)

    # Downward-facing soffit (-Y normal so player looking up sees clean soffit)
    b.add_quad(trim_mat, (cx - hx, y_eave, cz - hz), (cx + hx, y_eave, cz - hz),
               (cx + hx, y_eave, cz + hz), (cx - hx, y_eave, cz + hz), 0.3)
    b.add_box(trim_mat, cx, y_eave - 0.06, cz + hz, hx * 2.0 + 0.06, 0.18, 0.08, 0.4)
    b.add_box(trim_mat, cx, y_eave - 0.06, cz - hz, hx * 2.0 + 0.06, 0.18, 0.08, 0.4)
    b.add_box(trim_mat, cx + hx, y_eave - 0.06, cz, 0.08, 0.18, hz * 2.0 + 0.06, 0.4)
    b.add_box(trim_mat, cx - hx, y_eave - 0.06, cz, 0.08, 0.18, hz * 2.0 + 0.06, 0.4)


def add_rafter_tails(b: ArchitecturalBuilder, wood_mat, x0, x1, y_eave, z_pos, count=14, axis="x"):
    for i in range(count):
        t = (i + 0.5) / count
        if axis == "x":
            rx = x0 + (x1 - x0) * t
            b.add_box(wood_mat, rx, y_eave - 0.12, z_pos, 0.10, 0.14, 0.58, 0.5)
        else:
            rz = x0 + (x1 - x0) * t
            b.add_box(wood_mat, z_pos, y_eave - 0.12, rz, 0.58, 0.14, 0.10, 0.5)


def add_arched_arcade_bay(
    b: ArchitecturalBuilder,
    pier_mat,
    spandrel_mat,
    trim_mat,
    cx, y0, cz,
    bay_w, total_h,
    pier_w=0.52,
    depth=0.56,
    spring_h=2.75,
    segs=16,
    yaw=0.0,
):
    """Open walkable masonry archway bay with outward-verified intrados, spandrel & keystone."""
    open_w = bay_w - pier_w
    rad = open_w * 0.5
    hd = depth * 0.5

    def tp(lx, ly, lz):
        return _rot_y((cx + lx, y0 + ly, cz + lz), yaw, cx, cz)

    for side in (-1.0, 1.0):
        px = side * (bay_w * 0.5 - pier_w * 0.25)
        add_rotated_box(b, pier_mat, *tp(px, spring_h * 0.5, 0.0),
                        pier_w * 0.5, spring_h, depth, yaw, 0.35)
        add_rotated_box(b, trim_mat, *tp(px, 0.16, 0.0),
                        pier_w * 0.56, 0.32, depth + 0.10, yaw, 0.4)
        add_rotated_box(b, trim_mat, *tp(px, spring_h - 0.08, 0.0),
                        pier_w * 0.58, 0.16, depth + 0.12, yaw, 0.4)

    for i in range(segs):
        a0 = math.pi * (1.0 - i / segs)
        a1 = math.pi * (1.0 - (i + 1) / segs)
        x0_a, y0_a = rad * math.cos(a0), spring_h + rad * math.sin(a0)
        x1_a, y1_a = rad * math.cos(a1), spring_h + rad * math.sin(a1)

        # Intrados underside (points downward into the arch opening)
        b.add_quad(pier_mat, tp(x0_a, y0_a, -hd), tp(x1_a, y1_a, -hd),
                   tp(x1_a, y1_a, hd), tp(x0_a, y0_a, hd), 0.45)
        # Front spandrel (+z outward)
        b.add_quad(spandrel_mat, tp(x0_a, y0_a, hd), tp(x1_a, y1_a, hd),
                   tp(x1_a, total_h, hd), tp(x0_a, total_h, hd), 0.28)
        # Back spandrel (-z outward)
        b.add_quad(spandrel_mat, tp(x1_a, y1_a, -hd), tp(x0_a, y0_a, -hd),
                   tp(x0_a, total_h, -hd), tp(x1_a, total_h, -hd), 0.28)

        r_out = rad + 0.18
        xo0, yo0 = r_out * math.cos(a0), spring_h + r_out * math.sin(a0)
        xo1, yo1 = r_out * math.cos(a1), spring_h + r_out * math.sin(a1)
        b.add_quad(pier_mat, tp(x0_a, y0_a, hd + 0.04), tp(x1_a, y1_a, hd + 0.04),
                   tp(xo1, yo1, hd + 0.04), tp(xo0, yo0, hd + 0.04), 0.45)

    add_rotated_box(b, trim_mat, *tp(0.0, spring_h + rad + 0.14, hd + 0.05), 0.24, 0.34, 0.12, yaw, 0.45)

    for side in (-1.0, 1.0):
        px = side * (bay_w * 0.5 - pier_w * 0.25)
        add_rotated_box(b, spandrel_mat, *tp(px, (spring_h + total_h) * 0.5, 0.0),
                        pier_w * 0.5, total_h - spring_h, depth, yaw, 0.28)

    add_rotated_box(b, trim_mat, *tp(0.0, total_h - 0.12, 0.0),
                    bay_w + 0.02, 0.22, depth + 0.14, yaw, 0.35)
    for k in range(5):
        dx = -bay_w * 0.40 + k * (bay_w * 0.80 / 4.0)
        add_rotated_box(b, trim_mat, *tp(dx, total_h - 0.27, hd + 0.05), 0.12, 0.12, 0.10, yaw, 0.5)


def add_streetlamp_out(b: ArchitecturalBuilder, cx, y0, cz, height=4.8):
    add_cyl_out(b, "dark_bronze_metal", cx, y0, cz, 0.22, 0.16, 0.85, 10)
    add_cyl_out(b, "dark_bronze_metal", cx, y0 + 0.85, cz, 0.09, 0.065, height - 1.15, 10)
    b.add_box("dark_bronze_metal", cx, y0 + height - 0.25, cz, 1.05, 0.10, 0.10, 0.5)
    for ox in (-0.46, 0.46):
        add_cyl_out(b, "curtain_glass_gold", cx + ox, y0 + height - 0.18, cz, 0.14, 0.20, 0.36, 10)
        add_cyl_out(b, "dark_bronze_metal", cx + ox, y0 + height + 0.18, cz, 0.22, 0.04, 0.16, 10)


def add_jacaranda_out(b: ArchitecturalBuilder, cx, y0, cz, scale=1.0, segs=12):
    add_cyl_out(b, "warm_wood", cx, y0, cz, 0.34 * scale, 0.21 * scale, 1.1 * scale, 10)
    add_cyl_out(b, "warm_wood", cx, y0 + 1.0 * scale, cz, 0.21 * scale, 0.14 * scale, 1.8 * scale, 10)
    for ang, dx, dz in ((0.0, 0.65, 0.25), (2.1, -0.55, 0.45), (4.2, -0.15, -0.68)):
        add_rotated_box(b, "warm_wood", cx + dx * scale * 0.5, y0 + 2.9 * scale, cz + dz * scale * 0.5,
                        0.16 * scale, 1.1 * scale, 0.16 * scale, ang, 0.5)
    clusters = [
        (0.0, 3.85, 0.0, 2.35, 1.35),
        (-1.3, 3.35, 0.85, 1.55, 1.05),
        (1.35, 3.42, -0.75, 1.65, 1.10),
        (0.65, 3.50, 1.25, 1.45, 0.98),
        (-0.95, 3.60, -1.15, 1.50, 1.02),
        (0.0, 4.78, 0.0, 1.55, 0.92),
        (0.90, 4.22, 0.60, 1.25, 0.85),
        (-0.85, 4.25, -0.45, 1.25, 0.85),
    ]
    for ox, oy, oz, rx, ry in clusters:
        add_cyl_out(
            b, "jacaranda_canopy",
            cx + ox * scale, y0 + (oy - ry * 0.5) * scale, cz + oz * scale,
            rx * 0.86 * scale, rx * 0.60 * scale, ry * scale, segs, 0.4, cap_top=True, cap_bot=True,
        )


def add_potted_shrub_out(b: ArchitecturalBuilder, cx, y0, cz, scale=1.0):
    add_cyl_out(b, "terracotta_brick", cx, y0, cz, 0.28 * scale, 0.36 * scale, 0.50 * scale, 12, 0.5)
    add_ring_out(b, "terracotta_brick", cx, y0 + 0.44 * scale, cz, 0.30 * scale, 0.40 * scale, 0.08 * scale, 12, 0.5)
    add_cyl_out(b, "garden_foliage", cx, y0 + 0.48 * scale, cz, 0.38 * scale, 0.46 * scale, 0.40 * scale, 12, 0.5, True, True)
    add_cyl_out(b, "garden_foliage", cx, y0 + 0.84 * scale, cz, 0.42 * scale, 0.16 * scale, 0.34 * scale, 12, 0.5, True, False)


def add_bollard_out(b: ArchitecturalBuilder, cx, y0, cz, h=0.92):
    add_cyl_out(b, "fluted_granite", cx, y0, cz, 0.15, 0.13, h - 0.14, 12, 0.5)
    add_cyl_out(b, "dark_bronze_metal", cx, y0 + h - 0.16, cz, 0.138, 0.138, 0.06, 12, 0.5)
    add_cyl_out(b, "curtain_glass_gold", cx, y0 + h - 0.10, cz, 0.115, 0.115, 0.06, 12, 0.5)
    add_cyl_out(b, "dark_bronze_metal", cx, y0 + h - 0.04, cz, 0.135, 0.04, 0.07, 12, 0.5)


def add_cafe_table_set(b: ArchitecturalBuilder, cx, y0, cz, with_umbrella=True):
    add_cyl_out(b, "dark_bronze_metal", cx, y0, cz, 0.28, 0.06, 0.08, 12)
    add_cyl_out(b, "dark_bronze_metal", cx, y0 + 0.08, cz, 0.045, 0.045, 0.68, 10)
    add_cyl_out(b, "warm_wood", cx, y0 + 0.74, cz, 0.52, 0.52, 0.06, 14, cap_top=True, cap_bot=True)
    if with_umbrella:
        add_cyl_out(b, "warm_wood", cx, y0 + 0.78, cz, 0.030, 0.030, 1.92, 8)
        add_cyl_out(b, "market_awning_terracotta", cx, y0 + 2.38, cz, 1.28, 0.08, 0.42, 10, 0.5, True, True)
        add_cyl_out(b, "dark_bronze_metal", cx, y0 + 2.78, cz, 0.055, 0.02, 0.14, 8)
    for side in (-1.0, 1.0):
        kx = cx + side * 0.74
        b.add_box("warm_wood", kx, y0 + 0.46, cz, 0.42, 0.05, 0.42, 0.6)
        b.add_box("warm_wood", kx + side * 0.19, y0 + 0.72, cz, 0.05, 0.44, 0.40, 0.6)
        for dx in (-0.16, 0.16):
            for dz in (-0.16, 0.16):
                b.add_box("dark_bronze_metal", kx + dx, y0 + 0.23, cz + dz, 0.04, 0.46, 0.04, 0.6)


# ---------------------------------------------------------------------------
# LANDMARK 1: Chisipite Courtyard Pavilion (Hollow Walkable Shops & Café!)
# ---------------------------------------------------------------------------

def build_chisipite_courtyard_pavilion(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "warm_plaster", "bright_interior_plaster", "sunlit_courtyard_tile", "warm_terrazzo_floor",
        "clay_roof_tile", "market_awning_terracotta", "garden_foliage", "daylight_glass",
        "fluted_granite", "sign_chisipite",
    ):
        b.register_custom_material(k, custom_mats[k])

    # 1. Sunlit Tiled Brick Courtyard (34m x 26m, ZERO dark pads!)
    b.add_box("sunlit_courtyard_tile", 0.0, -0.08, 0.0, 34.0, 0.16, 26.0, 0.28)
    b.add_box("terracotta_brick", 0.0, 0.012, 12.2, 33.6, 0.04, 1.1, 0.35)
    b.add_box("terracotta_brick", 0.0, 0.012, -12.2, 33.6, 0.04, 1.1, 0.35)
    b.add_box("terracotta_brick", -16.2, 0.012, 0.0, 1.1, 0.04, 25.6, 0.35)
    b.add_box("terracotta_brick", 16.2, 0.012, 0.0, 1.1, 0.04, 25.6, 0.35)
    b.add_box("terracotta_brick", 0.0, 0.012, 2.0, 2.6, 0.03, 18.0, 0.35)
    b.add_box("terracotta_brick", 0.0, 0.012, 2.5, 22.0, 0.03, 2.2, 0.35)

    # 2. MAIN NORTH PAVILION — HOLLOW WALKABLE CAFÉ & BAKERY ROOMS (x: -11.8..11.8, z: -11.4..-6.2)
    # Raised walkable veranda & interior terrazzo floor (low 0.16m step so player walks right in!)
    b.add_box("sunlit_courtyard_tile", 0.0, 0.08, -5.2, 24.4, 0.16, 2.4, 0.30)  # shaded veranda
    b.add_box("warm_terrazzo_floor", 0.0, 0.08, -8.8, 23.8, 0.16, 5.4, 0.30)    # interior room floor

    y_fl = 0.16
    y_ceil = 4.46
    # Front wall (z = -6.2) with 3 UNOBSTRUCTED 2.4m-tall open doorways + café display windows
    # Doorways at x = [-8.6..-6.6], [-1.0..+1.0], [+6.6..+8.6] (2.0m wide x 2.45m tall!)
    front_openings = [
        (-10.8, -9.2, y_fl + 0.85, y_fl + 2.55),  # west café window
        (-8.6, -6.6, y_fl, y_fl + 2.45),          # WEST CAFÉ OPEN DOORWAY (2.45m)
        (-5.6, -2.2, y_fl + 0.85, y_fl + 2.55),  # center-west display window
        (-1.0, 1.0, y_fl, y_fl + 2.45),           # MAIN CENTER OPEN DOORWAY (2.45m)
        (2.2, 5.6, y_fl + 0.85, y_fl + 2.55),    # center-east display window
        (6.6, 8.6, y_fl, y_fl + 2.45),            # EAST BAKERY OPEN DOORWAY (2.45m)
        (9.2, 10.8, y_fl + 0.85, y_fl + 2.55),   # east window
    ]
    add_wall_with_openings(b, "warm_plaster", "bright_interior_plaster", -11.8, 11.8, y_fl, y_ceil, -6.2, 0.34, front_openings, axis="x")
    # Dark bronze window frames & glass ONLY in window openings (never in the 3 doorways!)
    for wx0, wx1 in ((-10.8, -9.2), (-5.6, -2.2), (2.2, 5.6), (9.2, 10.8)):
        wm, ww = (wx0 + wx1) * 0.5, wx1 - wx0
        b.add_box("daylight_glass", wm, y_fl + 1.70, -6.2, ww - 0.12, 1.60, 0.06, 0.45)
        b.add_box("dark_bronze_metal", wm, y_fl + 0.86, -6.2, ww, 0.08, 0.38, 0.5)
        b.add_box("dark_bronze_metal", wm, y_fl + 2.54, -6.2, ww, 0.08, 0.38, 0.5)
    # Timber doorframes (jambs + lintel only — completely open in the middle!)
    for dx0, dx1 in ((-8.6, -6.6), (-1.0, 1.0), (6.6, 8.6)):
        b.add_box("warm_wood", dx0 + 0.05, y_fl + 1.22, -6.2, 0.10, 2.45, 0.38, 0.5)
        b.add_box("warm_wood", dx1 - 0.05, y_fl + 1.22, -6.2, 0.10, 2.45, 0.38, 0.5)
        b.add_box("warm_wood", (dx0 + dx1) * 0.5, y_fl + 2.48, -6.2, (dx1 - dx0) + 0.10, 0.10, 0.40, 0.5)

    # Rear wall (z = -11.4) + East & West end walls (x = +/- 11.8)
    add_wall_with_openings(b, "bright_interior_plaster", "warm_plaster", -11.8, 11.8, y_fl, y_ceil, -11.4, 0.34,
                           [(-4.5, -2.0, y_fl + 1.1, y_fl + 2.6), (2.0, 4.5, y_fl + 1.1, y_fl + 2.6)], axis="x")
    add_wall_with_openings(b, "bright_interior_plaster", "warm_plaster", -11.4, -6.2, y_fl, y_ceil, -11.8, 0.34, [], axis="z")
    add_wall_with_openings(b, "warm_plaster", "bright_interior_plaster", -11.4, -6.2, y_fl, y_ceil, 11.8, 0.34, [], axis="z")
    # Interior dividing partition at x = 0.0? No — place partition at x = -2.0? Better: partitions at x = -3.8 & +3.8 with wide 2.2m open archways so player can walk seamlessly across all 3 rooms!
    for px in (-3.8, 3.8):
        add_wall_with_openings(b, "bright_interior_plaster", "bright_interior_plaster", -11.2, -6.4, y_fl, y_ceil, px, 0.24,
                               [(-9.4, -7.2, y_fl, y_fl + 2.50)], axis="z")

    # Walkable Interior Furnishings (along back wall so center is wide open!)
    # West Coffee House espresso bar & pastry counter
    b.add_box("warm_wood", -7.8, y_fl + 0.52, -10.5, 4.8, 1.04, 0.85, 0.45)
    b.add_box("fluted_granite", -7.8, y_fl + 1.07, -10.5, 5.0, 0.08, 0.96, 0.45)
    b.add_box("brushed_steel", -8.8, y_fl + 1.32, -10.5, 0.85, 0.44, 0.48, 0.5)  # espresso machine
    b.add_box("warm_wood", -7.8, y_fl + 2.25, -11.1, 4.6, 0.08, 0.34, 0.5)       # back wall shelf
    # Center Lounge Café indoor tables
    add_cafe_table_set(b, -1.6, y_fl, -9.2, with_umbrella=False)
    add_cafe_table_set(b, 1.6, y_fl, -9.2, with_umbrella=False)
    # East Bakery & Deli counter + display shelving
    b.add_box("warm_wood", 7.8, y_fl + 0.52, -10.5, 4.8, 1.04, 0.85, 0.45)
    b.add_box("fluted_granite", 7.8, y_fl + 1.07, -10.5, 5.0, 0.08, 0.96, 0.45)
    b.add_box("daylight_glass", 7.8, y_fl + 1.38, -10.3, 2.2, 0.55, 0.55, 0.5)   # pastry vitrine
    # Exposed interior timber ceiling beams
    for bx in (-9.6, -6.4, -3.2, 0.0, 3.2, 6.4, 9.6):
        b.add_box("warm_wood", bx, y_ceil - 0.14, -8.8, 0.18, 0.24, 5.0, 0.45)

    # Sloped terracotta café awnings over front veranda bays
    for gx in (-9.0, -3.9, 3.9, 9.0):
        b.add_quad("market_awning_terracotta",
                   (gx - 1.55, 2.95, -5.05), (gx + 1.55, 2.95, -5.05),
                   (gx + 1.55, 3.45, -6.05), (gx - 1.55, 3.45, -6.05), 0.5)

    # 7-Bay Open Terracotta & Plaster Arcade Fronting the North Pavilion (z = -4.0)
    bay_w = 3.4
    for i in range(7):
        bx = -10.2 + i * bay_w
        add_arched_arcade_bay(
            b, "terracotta_brick", "warm_plaster", "terracotta_brick",
            bx, y_fl, -4.0, bay_w, 4.35, pier_w=0.54, depth=0.56, spring_h=2.72, segs=16, yaw=0.0,
        )
        if i in (0, 2, 4, 6):
            add_potted_shrub_out(b, bx - 1.45, y_fl, -3.45, scale=0.92)

    # Upper Clerestory Attic & Pitched Terracotta Roof Overhang
    b.add_box("warm_plaster", 0.0, 5.15, -7.8, 14.0, 1.15, 5.4, 0.24)
    for cx_win in (-4.8, -2.4, 0.0, 2.4, 4.8):
        b.add_box("dark_bronze_metal", cx_win, 5.18, -5.06, 1.55, 0.72, 0.14, 0.5)
        b.add_box("daylight_glass", cx_win, 5.18, -5.02, 1.38, 0.56, 0.10, 0.5)
    add_hip_roof(b, "clay_roof_tile", "dark_bronze_metal", 0.0, 4.56, -7.8, 24.4, 8.2, 2.50, overhang=0.95)
    add_hip_roof(b, "clay_roof_tile", "dark_bronze_metal", 0.0, 5.72, -7.8, 14.2, 5.6, 1.60, overhang=0.65)
    add_rafter_tails(b, "warm_wood", -12.4, 12.4, 4.52, -3.00, count=24, axis="x")

    # Central Gable Pediment + Upright CHISIPITE Sign
    b.add_box("terracotta_brick", 0.0, 5.20, -3.75, 6.8, 1.40, 0.42, 0.30)
    add_sign_quad(b, "sign_chisipite",
                  (-3.05, 4.70, -3.50), (3.05, 4.70, -3.50),
                  (3.05, 5.66, -3.50), (-3.05, 5.66, -3.50))
    b.add_tri("terracotta_brick", (-3.55, 5.90, -3.54), (3.55, 5.90, -3.54), (0.0, 6.95, -3.54), 0.35)

    # 3. EAST & WEST FLANKING ARCADE WINGS — HOLLOW WALKABLE BOUTIQUE SHOPS!
    for side in (-1.0, 1.0):
        wx = side * 12.8
        b.add_box("sunlit_courtyard_tile", wx - side * 1.6, 0.08, 1.5, 3.0, 0.16, 11.2, 0.30)
        b.add_box("warm_terrazzo_floor", wx + side * 0.9, 0.08, 1.5, 4.4, 0.16, 10.6, 0.30)

        # Hollow shop walls (inner wall at x = wx - side * 0.95 with 2.45m open doorway at z = 0.5..2.5!)
        in_wall_x = wx - side * 0.95
        out_wall_x = wx + side * 2.95
        door_open = [
            (-2.6, -0.4, y_fl + 0.85, y_fl + 2.50),  # north display window
            (0.5, 2.5, y_fl, y_fl + 2.45),           # OPEN SHOP DOORWAY (2.0m x 2.45m!)
            (3.4, 5.6, y_fl + 0.85, y_fl + 2.50),    # south display window
        ]
        if side > 0:
            add_wall_with_openings(b, "bright_interior_plaster", "warm_plaster", -3.8, 6.8, y_fl, 4.28, in_wall_x, 0.32, door_open, axis="z")
            add_wall_with_openings(b, "warm_plaster", "bright_interior_plaster", -3.8, 6.8, y_fl, 4.28, out_wall_x, 0.32, [], axis="z")
        else:
            add_wall_with_openings(b, "warm_plaster", "bright_interior_plaster", -3.8, 6.8, y_fl, 4.28, in_wall_x, 0.32, door_open, axis="z")
            add_wall_with_openings(b, "bright_interior_plaster", "warm_plaster", -3.8, 6.8, y_fl, 4.28, out_wall_x, 0.32, [], axis="z")
        # End walls at z = -3.8 and z = 6.8
        x_lo, x_hi = min(in_wall_x, out_wall_x), max(in_wall_x, out_wall_x)
        add_wall_with_openings(b, "warm_plaster", "bright_interior_plaster", x_lo, x_hi, y_fl, 4.28, 6.8, 0.32, [], axis="x")
        add_wall_with_openings(b, "bright_interior_plaster", "warm_plaster", x_lo, x_hi, y_fl, 4.28, -3.8, 0.32, [], axis="x")
        # Glass in shop windows (doorway stays 100% open!)
        for wz0, wz1 in ((-2.6, -0.4), (3.4, 5.6)):
            b.add_box("daylight_glass", in_wall_x, y_fl + 1.68, (wz0 + wz1) * 0.5, 0.06, 1.58, (wz1 - wz0) - 0.12, 0.45)
        # Interior boutique counter & shelving along rear wall
        b.add_box("warm_wood", wx + side * 2.1, y_fl + 0.52, 1.5, 0.78, 1.04, 4.4, 0.45)
        b.add_box("warm_wood", wx + side * 2.55, y_fl + 1.85, -1.8, 0.42, 2.2, 2.2, 0.45)

        # 3 Open Arched Arcade Bays facing courtyard
        inner_x = wx - side * 2.55
        yaw = -math.pi * 0.5 if side > 0 else math.pi * 0.5
        for j in range(3):
            bz = -2.0 + j * 3.5
            add_arched_arcade_bay(
                b, "terracotta_brick", "warm_plaster", "terracotta_brick",
                inner_x, y_fl, bz, 3.5, 4.15, pier_w=0.52, depth=0.54, spring_h=2.55, segs=16, yaw=yaw,
            )
        add_hip_roof(b, "clay_roof_tile", "dark_bronze_metal", wx + side * 0.2, 4.35, 1.5, 6.8, 11.4, 2.05, overhang=0.85)
        add_rafter_tails(b, "warm_wood", -4.4, 7.4, 4.32, inner_x - side * 0.72, count=14, axis="z")

    # 4. Central Octagonal Brick Planter + Focal Blooming Jacaranda
    b.add_octagonal_prism("terracotta_brick", 0.0, 0.0, 2.5, 2.6, 2.6, 0.55, chamfer=0.29, uv_scale=0.35)
    b.add_octagonal_prism("fluted_granite", 0.0, 0.55, 2.5, 2.75, 2.75, 0.10, chamfer=0.29, uv_scale=0.35)
    add_jacaranda_out(b, 0.0, 0.62, 2.5, scale=1.08, segs=14)

    # 5. Courtyard Outdoor Umbrella Cafe Tables, Benches, Streetlamps & Blooming Jacarandas
    for tx, tz in ((-6.2, -1.0), (-3.0, -1.0), (3.0, -1.0), (6.2, -1.0), (-6.6, 4.4), (6.6, 4.4)):
        add_cafe_table_set(b, tx, 0.0, tz, with_umbrella=True)

    for bx, bz, r90 in ((-4.8, 8.2, False), (4.8, 8.2, False), (-8.2, 1.5, True), (8.2, 1.5, True)):
        b.add_bench(bx, 0.0, bz, rot_90=r90)

    for lx, lz in ((-9.2, -2.5), (9.2, -2.5), (-9.2, 7.8), (9.2, 7.8), (-4.2, 10.8), (4.2, 10.8)):
        add_streetlamp_out(b, lx, 0.0, lz, height=4.7)

    for jx, jz, sc in ((-13.8, 9.8, 1.05), (13.8, 9.8, 1.02), (-14.8, -9.8, 1.08), (14.8, -9.8, 1.06)):
        b.add_box("terracotta_brick", jx, 0.18, jz, 1.8, 0.36, 1.8, 0.4)
        add_jacaranda_out(b, jx, 0.30, jz, scale=sc, segs=12)

    # Freestanding Courtyard Entrance Monument Sign
    b.add_box("terracotta_brick", -5.2, 1.05, 11.4, 4.4, 2.1, 0.65, 0.35)
    b.add_box("fluted_granite", -5.2, 2.16, 11.4, 4.65, 0.16, 0.80, 0.35)
    add_sign_quad(b, "sign_chisipite",
                  (-7.0, 0.72, 11.75), (-3.4, 0.72, 11.75),
                  (-3.4, 1.62, 11.75), (-7.0, 1.62, 11.75))

    return b.export_glb(OUT_CHISIPITE, "Chisipite_Courtyard_Pavilion", mat_lib)


# ---------------------------------------------------------------------------
# LANDMARK 2: Glen Lorne Estate Gatehouse (Open Lanes + Enterable Guardhouse!)
# ---------------------------------------------------------------------------

def add_arched_steel_gate_leaf(b: ArchitecturalBuilder, cx, y0, cz, width, height, arch_rise=0.65, pickets=12, yaw=0.0):
    """Wrought-steel arched security gate leaf with outward-normal spears & scrollwork."""
    hw = width * 0.5

    def tp(lx, ly, lz):
        return _rot_y((cx + lx, y0 + ly, cz + lz), yaw, cx, cz)

    add_rotated_box(b, "dark_bronze_metal", *tp(0.0, 0.22, 0.0), width, 0.10, 0.08, yaw, 0.5)
    add_rotated_box(b, "dark_bronze_metal", *tp(0.0, 1.08, 0.0), width, 0.09, 0.08, yaw, 0.5)
    add_rotated_box(b, "dark_bronze_metal", *tp(0.0, 1.34, 0.0), width, 0.06, 0.06, yaw, 0.5)
    add_rotated_box(b, "dark_bronze_metal", *tp(-hw + 0.05, height * 0.5, 0.0), 0.10, height, 0.10, yaw, 0.5)
    add_rotated_box(b, "dark_bronze_metal", *tp(hw - 0.05, (height + arch_rise) * 0.5, 0.0), 0.10, height + arch_rise, 0.10, yaw, 0.5)

    for i in range(pickets):
        t = (i + 0.5) / pickets
        lx = -hw + width * t
        ph = height + arch_rise * math.sin(t * math.pi * 0.5)
        add_rotated_box(b, "dark_bronze_metal", *tp(lx, ph * 0.5 + 0.08, 0.0), 0.045, ph - 0.16, 0.045, yaw, 0.5)
        add_cyl_out(b, "dark_bronze_metal", *tp(lx, ph - 0.05, 0.0), 0.05, 0.05, 0.06, 8)
        add_cyl_out(b, "brushed_steel", *tp(lx, ph + 0.01, 0.0), 0.042, 0.006, 0.19, 8)
        add_cyl_out(b, "brushed_steel", *tp(lx, 1.15, 0.0), 0.07, 0.07, 0.12, 8)

    segs = 10
    for i in range(segs):
        t0, t1 = i / segs, (i + 1) / segs
        x0, x1 = -hw + width * t0, -hw + width * t1
        h0 = height + arch_rise * math.sin(t0 * math.pi * 0.5)
        h1 = height + arch_rise * math.sin(t1 * math.pi * 0.5)
        xm, hm = (x0 + x1) * 0.5, (h0 + h1) * 0.5
        seg_len = math.hypot(x1 - x0, h1 - h0) + 0.04
        add_rotated_box(b, "dark_bronze_metal", *tp(xm, hm - 0.06, 0.0), seg_len, 0.09, 0.08, yaw, 0.5)


def build_glen_lorne_estate_gatehouse(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "hillside_stone", "warm_plaster", "bright_interior_plaster", "clay_roof_tile",
        "bright_cobble_drive", "sunlit_stone_plaza", "warm_terrazzo_floor",
        "fluted_granite", "daylight_glass", "garden_foliage", "sign_glen_lorne",
    ):
        b.register_custom_material(k, custom_mats[k])

    # 1. BRIGHT PAVED ESTATE DRIVEWAY (ZERO black asphalt!)
    b.add_box("sunlit_stone_plaza", 0.0, -0.09, 0.0, 32.0, 0.18, 24.0, 0.24)
    # Warm sunlit interlocking cobbled driveway lanes (entry west, exit east)
    b.add_box("bright_cobble_drive", -5.4, 0.015, 0.0, 5.4, 0.05, 23.0, 0.30)
    b.add_box("bright_cobble_drive", 5.4, 0.015, 0.0, 5.4, 0.05, 23.0, 0.30)
    for kx in (-8.3, -2.55, 2.55, 8.3):
        b.add_box("fluted_granite", kx, 0.08, 0.0, 0.32, 0.16, 22.4, 0.35)
    # Central raised walkable median island (low 0.16m curb)
    b.add_box("fluted_granite", 0.0, 0.08, 0.0, 4.8, 0.16, 12.2, 0.30)
    add_cyl_out(b, "fluted_granite", 0.0, 0.0, 6.1, 2.4, 2.4, 0.16, 20)
    add_cyl_out(b, "fluted_granite", 0.0, 0.0, -6.1, 2.4, 2.4, 0.16, 20)

    # 2. STONE-CLAD TWIN HILLSIDE ENTRANCE WING WALLS & STATELY PILLARS
    for side in (-1.0, 1.0):
        px_in = side * 8.6
        b.add_box("hillside_stone", px_in, 1.95, 0.0, 1.35, 3.9, 1.35, 0.32)
        b.add_box("fluted_granite", px_in, 3.98, 0.0, 1.55, 0.18, 1.55, 0.35)
        b.add_box("fluted_granite", px_in, 0.18, 0.0, 1.52, 0.36, 1.52, 0.35)
        for qy in (0.95, 1.90, 2.85, 3.55):
            b.add_box("fluted_granite", px_in, qy, 0.0, 1.44, 0.14, 1.44, 0.4)
        add_cyl_out(b, "dark_bronze_metal", px_in, 4.07, 0.0, 0.28, 0.20, 0.18, 12)
        add_cyl_out(b, "curtain_glass_gold", px_in, 4.25, 0.0, 0.18, 0.22, 0.44, 12)
        add_cyl_out(b, "dark_bronze_metal", px_in, 4.69, 0.0, 0.28, 0.04, 0.22, 12)

        yaw_w = side * 0.22
        add_rotated_box(b, "hillside_stone", side * 11.6, 1.45, 0.65, 5.2, 2.9, 0.68, yaw_w, 0.30)
        add_rotated_box(b, "fluted_granite", side * 11.6, 2.96, 0.65, 5.35, 0.16, 0.84, yaw_w, 0.35)
        add_rotated_box(b, "warm_plaster", side * 11.6, 1.55, 0.98, 3.4, 1.35, 0.08, yaw_w, 0.35)

        px_mid = side * 14.3
        b.add_box("hillside_stone", px_mid, 1.75, 1.25, 1.15, 3.5, 1.15, 0.32)
        b.add_box("fluted_granite", px_mid, 3.58, 1.25, 1.35, 0.16, 1.35, 0.35)
        add_cyl_out(b, "curtain_glass_gold", px_mid, 3.66, 1.25, 0.16, 0.19, 0.36, 12)
        add_cyl_out(b, "dark_bronze_metal", px_mid, 4.02, 1.25, 0.24, 0.04, 0.18, 12)

        # Terraced stone planter beds with lush shrubs
        add_rotated_box(b, "hillside_stone", side * 11.7, 0.42, 2.15, 5.0, 0.84, 1.15, yaw_w, 0.35)
        add_rotated_box(b, "fluted_granite", side * 11.7, 0.88, 2.15, 5.15, 0.10, 1.28, yaw_w, 0.35)
        for sh_i in (-1.6, 0.0, 1.6):
            sx_p = side * 11.7 + sh_i * math.cos(yaw_w)
            sz_p = 2.15 - sh_i * math.sin(yaw_w)
            add_cyl_out(b, "garden_foliage", sx_p, 0.88, sz_p, 0.56, 0.44, 0.55, 12, 0.5, True, False)
            add_cyl_out(b, "garden_foliage", sx_p, 1.35, sz_p, 0.42, 0.16, 0.38, 12, 0.5, True, False)

    # GLEN LORNE ESTATE embossed plaque on west wing wall
    b.add_box("fluted_granite", -11.5, 1.58, 1.08, 3.2, 0.88, 0.12, 0.35)
    add_sign_quad(b, "sign_glen_lorne",
                  (-12.95, 1.20, 1.16), (-10.05, 1.20, 1.16),
                  (-10.05, 1.96, 1.16), (-12.95, 1.96, 1.16))

    # 3. OPEN VEHICLE LANES — ARCHED STEEL SECURITY GATES SWUNG WIDE OPEN (~80 deg)
    # West inbound lane (x: -7.9..-2.7) — gates swung inward/back so the full 5.2m lane is CLEAR!
    add_arched_steel_gate_leaf(b, -7.85, 0.08, -1.25, 2.45, 2.55, arch_rise=0.65, pickets=12, yaw=1.42)
    add_arched_steel_gate_leaf(b, -2.85, 0.08, -1.25, 2.45, 2.55, arch_rise=0.65, pickets=12, yaw=-1.42)
    # East outbound lane (x: +2.7..+7.9) — gates swung open & clear!
    add_arched_steel_gate_leaf(b, 2.85, 0.08, -1.25, 2.45, 2.55, arch_rise=0.65, pickets=12, yaw=1.42)
    add_arched_steel_gate_leaf(b, 7.85, 0.08, -1.25, 2.45, 2.55, arch_rise=0.65, pickets=12, yaw=-1.42)

    # Overhead decorative steel arch beams + raised boom barriers + intercom pedestals
    for lx in (-5.4, 5.4):
        b.add_box("dark_bronze_metal", lx, 3.85, 0.0, 5.8, 0.16, 0.18, 0.5)
        # Boom pedestal with arm raised upright (open vehicle lane!)
        px_b = lx * 0.48
        b.add_box("dark_bronze_metal", px_b, 0.65, -3.6, 0.42, 1.10, 0.42, 0.5)
        b.add_box("brushed_steel", px_b, 2.55, -3.6, 0.10, 2.90, 0.08, 0.5)
        ix = lx - math.copysign(2.65, lx)
        add_cyl_out(b, "dark_bronze_metal", ix, 0.0, 4.4, 0.07, 0.05, 1.22, 10)
        b.add_box("brushed_steel", ix, 1.25, 4.4, 0.24, 0.34, 0.14, 0.5)

    # 4. ENTERABLE HOLLOW GUARDHOUSE ROOM (x: -2.0..+2.0, z: -2.9..+2.9, height 3.7m)
    y_fl = 0.16
    y_ceil = 3.86
    b.add_box("warm_terrazzo_floor", 0.0, y_fl - 0.02, 0.0, 4.1, 0.06, 5.9, 0.35)

    # North rear wall (z = -2.9): UNOBSTRUCTED OPEN DOORWAY (1.50m wide x 2.42m tall!)
    add_wall_with_openings(b, "bright_interior_plaster", "warm_plaster", -2.0, 2.0, y_fl, y_ceil, -2.9, 0.30,
                           [(-0.75, 0.75, y_fl, y_fl + 2.42)], axis="x")
    # Timber doorframe on north doorway
    b.add_box("warm_wood", -0.72, y_fl + 1.21, -2.9, 0.08, 2.42, 0.34, 0.5)
    b.add_box("warm_wood", 0.72, y_fl + 1.21, -2.9, 0.08, 2.42, 0.34, 0.5)
    b.add_box("warm_wood", 0.0, y_fl + 2.46, -2.9, 1.56, 0.10, 0.36, 0.5)

    # South front wall (z = +2.9): Stone lower wainscot + wide observation window (sill 1.05m..2.50m)
    add_wall_with_openings(b, "warm_plaster", "bright_interior_plaster", -2.0, 2.0, y_fl, y_ceil, 2.9, 0.30,
                           [(-1.35, 1.35, y_fl + 1.05, y_fl + 2.50)], axis="x")
    b.add_box("hillside_stone", 0.0, y_fl + 0.50, 3.06, 4.15, 1.00, 0.12, 0.35)
    b.add_box("daylight_glass", 0.0, y_fl + 1.78, 2.9, 2.62, 1.38, 0.06, 0.45)

    # West & East side walls (x = +/- 2.0): Stone base + wide security windows overlooking both vehicle lanes!
    side_win = [(-1.85, 1.85, y_fl + 1.05, y_fl + 2.50)]
    add_wall_with_openings(b, "warm_plaster", "bright_interior_plaster", -2.9, 2.9, y_fl, y_ceil, 2.0, 0.30, side_win, axis="z")
    add_wall_with_openings(b, "bright_interior_plaster", "warm_plaster", -2.9, 2.9, y_fl, y_ceil, -2.0, 0.30, side_win, axis="z")
    for sx in (-2.0, 2.0):
        b.add_box("hillside_stone", sx + math.copysign(0.16, sx), y_fl + 0.50, 0.0, 0.12, 1.00, 5.95, 0.35)
        b.add_box("daylight_glass", sx, y_fl + 1.78, 0.0, 0.06, 1.38, 3.60, 0.45)
        for mz in (-1.2, 0.0, 1.2):
            b.add_box("dark_bronze_metal", sx, y_fl + 1.78, mz, 0.10, 1.44, 0.08, 0.5)

    # Walkable Guardhouse Interior: Security Desk, Dual CCTV Monitors, Chair & Wall Key Cabinet
    b.add_box("warm_wood", 0.0, y_fl + 0.42, 1.75, 2.75, 0.84, 0.78, 0.45)
    b.add_box("fluted_granite", 0.0, y_fl + 0.87, 1.75, 2.90, 0.07, 0.88, 0.45)
    # Dual CCTV security monitors on desk
    for mx in (-0.65, 0.65):
        b.add_box("dark_bronze_metal", mx, y_fl + 1.18, 1.95, 0.58, 0.38, 0.06, 0.5)
        b.add_box("daylight_glass", mx, y_fl + 1.18, 1.91, 0.50, 0.30, 0.03, 0.5)
        b.add_box("dark_bronze_metal", mx, y_fl + 0.96, 1.95, 0.10, 0.14, 0.12, 0.5)
    # Guard chair behind desk (offset to leave full walking aisle from north doorway!)
    add_cyl_out(b, "dark_bronze_metal", 0.0, y_fl, 0.82, 0.26, 0.05, 0.08, 10)
    add_cyl_out(b, "dark_bronze_metal", 0.0, y_fl + 0.08, 0.82, 0.04, 0.04, 0.38, 8)
    b.add_box("warm_wood", 0.0, y_fl + 0.48, 0.82, 0.48, 0.07, 0.48, 0.5)
    b.add_box("warm_wood", 0.0, y_fl + 0.78, 0.60, 0.46, 0.52, 0.07, 0.5)
    # Interior ceiling timber beams
    for bz in (-1.8, 0.0, 1.8):
        b.add_box("warm_wood", 0.0, y_ceil - 0.12, bz, 3.65, 0.18, 0.18, 0.5)

    # 5. PORTE-COCHÈRE COLUMNS & WARM TERRACOTTA TILED PITCHED HIP ROOF
    for sx in (-8.6, 8.6):
        for sz in (-2.4, 2.4):
            b.add_box("hillside_stone", sx, 0.85, sz, 0.74, 1.70, 0.74, 0.35)
            b.add_box("warm_plaster", sx, 2.75, sz, 0.56, 2.15, 0.56, 0.35)
            b.add_box("fluted_granite", sx, 3.88, sz, 0.70, 0.14, 0.70, 0.35)
            b.add_box("warm_wood", sx - math.copysign(0.55, sx), 3.55, sz, 1.05, 0.16, 0.16, 0.5)
    b.add_box("warm_plaster", 0.0, 4.14, 0.0, 18.0, 0.52, 5.8, 0.25)
    b.add_box("warm_wood", 0.0, 3.86, 0.0, 17.6, 0.08, 5.4, 0.35)

    add_hip_roof(b, "clay_roof_tile", "dark_bronze_metal", 0.0, 4.40, 0.0, 18.2, 6.0, 2.40, overhang=0.95)
    add_rafter_tails(b, "warm_wood", -9.4, 9.4, 4.36, 3.55, count=22, axis="x")
    add_rafter_tails(b, "warm_wood", -9.4, 9.4, 4.36, -3.55, count=22, axis="x")
    # Upper clerestory lantern tower
    b.add_box("warm_plaster", 0.0, 6.28, 0.0, 4.4, 1.05, 3.8, 0.30)
    b.add_box("daylight_glass", 0.0, 6.34, 0.0, 4.46, 0.45, 2.9, 0.4)
    b.add_box("daylight_glass", 0.0, 6.34, 0.0, 3.4, 0.45, 3.86, 0.4)
    add_hip_roof(b, "clay_roof_tile", "dark_bronze_metal", 0.0, 6.80, 0.0, 4.5, 3.9, 1.35, overhang=0.60)
    add_cyl_out(b, "brushed_steel", 0.0, 8.12, 0.0, 0.05, 0.02, 1.15, 10)

    # 6. Bollards, Estate Streetlamps & Blooming Hillside Jacarandas
    for bx, bz in (
        (-2.2, 6.8), (2.2, 6.8), (-2.2, -6.8), (2.2, -6.8),
        (-8.4, 5.2), (8.4, 5.2), (-8.4, -5.2), (8.4, -5.2),
        (-8.4, 8.8), (8.4, 8.8), (-8.4, -8.8), (8.4, -8.8),
    ):
        add_bollard_out(b, bx, 0.0, bz)

    for lx, lz in ((-10.0, 7.6), (10.0, 7.6), (-10.0, -7.6), (10.0, -7.6), (0.0, 7.6), (0.0, -7.6)):
        add_streetlamp_out(b, lx, 0.0, lz, height=4.8)

    for jx, jz, sc in (
        (-13.4, 6.8, 1.05), (13.4, 6.8, 1.08),
        (-12.8, -7.4, 1.12), (12.8, -7.4, 1.10),
        (-14.6, -1.8, 0.96), (14.6, -1.8, 0.98),
    ):
        add_jacaranda_out(b, jx, 0.0, jz, scale=sc, segs=12)

    return b.export_glb(OUT_GLEN_LORNE, "Glen_Lorne_Estate_Gatehouse", mat_lib)


# ---------------------------------------------------------------------------
# LANDMARK 3: Pomona Farmers Market Hall (Open Aisles + Enterable Brick Office!)
# ---------------------------------------------------------------------------

def add_timber_steel_truss(b: ArchitecturalBuilder, z_pos, span_x, y_eave, ridge_h):
    half = span_x * 0.5
    b.add_box("dark_bronze_metal", 0.0, y_eave + 0.08, z_pos, span_x, 0.14, 0.14, 0.5)
    slope_ang = math.atan2(ridge_h, half)
    for side in (-1.0, 1.0):
        x0, y0 = 0.0, y_eave + ridge_h
        x1, y1 = side * (half + 0.75), y_eave - 0.75 * (ridge_h / half)
        ny = math.cos(slope_ang) * 0.13
        hz = 0.11
        p0, p1 = (x0, y0 - ny, z_pos + hz), (x1, y1 - ny, z_pos + hz)
        p2, p3 = (x1, y1 + ny, z_pos + hz), (x0, y0 + ny, z_pos + hz)
        q0, q1 = (x0, y0 - ny, z_pos - hz), (x1, y1 - ny, z_pos - hz)
        q2, q3 = (x1, y1 + ny, z_pos - hz), (x0, y0 + ny, z_pos - hz)
        if side > 0:
            b.add_quad("warm_wood", p0, p1, p2, p3, 0.35)
            b.add_quad("warm_wood", q1, q0, q3, q2, 0.35)
            b.add_quad("warm_wood", p3, p2, q2, q3, 0.35)
            b.add_quad("warm_wood", q0, q1, p1, p0, 0.35)
        else:
            b.add_quad("warm_wood", p1, p0, p3, p2, 0.35)
            b.add_quad("warm_wood", q0, q1, q2, q3, 0.35)
            b.add_quad("warm_wood", p2, p3, q3, q2, 0.35)
            b.add_quad("warm_wood", q1, q0, p0, p1, 0.35)

    b.add_box("dark_bronze_metal", 0.0, y_eave + ridge_h * 0.5, z_pos, 0.12, ridge_h, 0.12, 0.5)
    b.add_box("dark_bronze_metal", 0.0, y_eave + 0.12, z_pos, 0.42, 0.34, 0.22, 0.5)
    b.add_box("dark_bronze_metal", 0.0, y_eave + ridge_h - 0.12, z_pos, 0.46, 0.34, 0.22, 0.5)
    for side in (-1.0, 1.0):
        qx = side * (half * 0.5)
        qh = ridge_h * 0.5
        b.add_box("warm_wood", qx, y_eave + qh * 0.5, z_pos, 0.14, qh, 0.14, 0.5)
        b.add_box("dark_bronze_metal", qx, y_eave + 0.12, z_pos, 0.30, 0.26, 0.20, 0.5)
        b.add_box("warm_wood", qx * 0.5, y_eave + qh * 0.5, z_pos, abs(qx) * 0.95, 0.11, 0.11, 0.5)


def add_market_vendor_stall(b: ArchitecturalBuilder, cx, y0, cz, facing_x, awning_mat):
    b.add_box("warm_wood", cx, y0 + 0.48, cz, 1.05, 0.96, 2.50, 0.45)
    b.add_box("warm_wood", cx + facing_x * 0.06, y0 + 0.99, cz, 1.24, 0.08, 2.66, 0.45)
    for bz_off in (-1.0, -0.5, 0.0, 0.5, 1.0):
        b.add_box("dark_bronze_metal", cx + facing_x * 0.55, y0 + 0.48, cz + bz_off, 0.04, 0.88, 0.06, 0.5)
    for dx in (-0.46, 0.46):
        for dz in (-1.20, 1.20):
            b.add_box("warm_wood", cx + dx, y0 + 1.38, cz + dz, 0.09, 2.76, 0.09, 0.5)
    b.add_box("dark_bronze_metal", cx + facing_x * 0.46, y0 + 2.66, cz, 0.08, 0.18, 2.54, 0.5)
    x_back = cx - facing_x * 0.54
    x_front = cx + facing_x * 0.94
    if facing_x > 0:
        b.add_quad(awning_mat,
                   (x_front, y0 + 2.42, cz - 1.30), (x_front, y0 + 2.42, cz + 1.30),
                   (x_back, y0 + 2.86, cz + 1.30), (x_back, y0 + 2.86, cz - 1.30), 0.55)
    else:
        b.add_quad(awning_mat,
                   (x_front, y0 + 2.42, cz + 1.30), (x_front, y0 + 2.42, cz - 1.30),
                   (x_back, y0 + 2.86, cz - 1.30), (x_back, y0 + 2.86, cz + 1.30), 0.55)
    for oz in (-0.80, 0.0, 0.80):
        b.add_box("produce_crates", cx + facing_x * 0.14, y0 + 1.18, cz + oz, 0.66, 0.30, 0.66, 0.65)
    for oz in (-0.42, 0.42):
        add_cyl_out(b, "warm_wood", cx + facing_x * 0.82, y0, cz + oz, 0.22, 0.27, 0.42, 10, 0.5)
        add_cyl_out(b, "produce_crates", cx + facing_x * 0.82, y0 + 0.38, cz + oz, 0.24, 0.16, 0.16, 10, 0.6)
    add_cyl_out(b, "dark_bronze_metal", cx + facing_x * 0.30, y0 + 2.25, cz, 0.018, 0.018, 0.42, 6)
    add_cyl_out(b, "brushed_steel", cx + facing_x * 0.30, y0 + 2.10, cz, 0.22, 0.06, 0.16, 10)
    add_cyl_out(b, "curtain_glass_gold", cx + facing_x * 0.30, y0 + 2.02, cz, 0.08, 0.08, 0.10, 8)
    b.add_box("warm_wood", cx - facing_x * 0.36, y0 + 1.55, cz, 0.32, 0.07, 2.40, 0.5)
    b.add_box("produce_crates", cx - facing_x * 0.34, y0 + 1.72, cz - 0.54, 0.30, 0.28, 0.82, 0.65)
    b.add_box("produce_crates", cx - facing_x * 0.34, y0 + 1.72, cz + 0.54, 0.30, 0.28, 0.82, 0.65)


def build_pomona_farmers_market(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "bright_cobble_drive", "sunlit_courtyard_tile", "warm_terrazzo_floor", "bright_interior_plaster",
        "market_awning_green", "market_awning_terracotta", "produce_crates", "daylight_glass",
        "fluted_granite", "sign_pomona",
    ):
        b.register_custom_material(k, custom_mats[k])

    # 1. BRIGHT SUNLIT PAVED MARKET APRON & FLOOR (ZERO dark/black asphalt!)
    b.add_box("bright_cobble_drive", 0.0, -0.09, 0.0, 26.0, 0.18, 36.0, 0.24)
    b.add_box("sunlit_courtyard_tile", 0.0, 0.03, 0.0, 20.4, 0.12, 31.6, 0.28)
    b.add_box("warm_terrazzo_floor", 0.0, 0.10, 0.0, 16.4, 0.10, 28.4, 0.26)

    y_fl = 0.15
    hall_w = 16.0
    hall_l = 28.0
    y_eave = 4.80
    ridge_h = 3.60

    # 2. 16 Timber Columns on Terracotta Brick Plinths
    for i in range(8):
        cz = -12.6 + i * 3.6
        for sx in (-7.8, 7.8):
            b.add_box("terracotta_brick", sx, 0.60, cz, 0.62, 0.90, 0.62, 0.40)
            b.add_box("dark_bronze_metal", sx, 1.10, cz, 0.44, 0.14, 0.44, 0.5)
            b.add_box("warm_wood", sx, 2.95, cz, 0.28, 3.68, 0.28, 0.45)
            b.add_box("dark_bronze_metal", sx, 4.74, cz, 0.42, 0.18, 0.42, 0.5)
            b.add_box("warm_wood", sx - math.copysign(0.55, sx), 4.35, cz, 1.10, 0.16, 0.14, 0.5)

    for sx in (-7.8, 7.8):
        b.add_box("warm_wood", sx, y_eave, 0.0, 0.26, 0.30, hall_l + 1.2, 0.35)
    for px in (-6.0, -4.0, -2.0, 2.0, 4.0, 6.0):
        py = y_eave + ridge_h * (1.0 - abs(px) / (hall_w * 0.5)) + 0.04
        b.add_box("warm_wood", px, py, 0.0, 0.14, 0.16, hall_l + 1.4, 0.35)

    # 3. 9 Open Timber-and-Steel Pitched Roof Trusses
    for i in range(9):
        add_timber_steel_truss(b, -14.0 + i * 3.5, hall_w, y_eave, ridge_h)

    # 4. Corrugated Roof Sheeting + Full-Length Louvered Clerestory Monitor
    over_x, over_z = 1.15, 0.95
    half_x = hall_w * 0.5
    slope = ridge_h / half_x
    c_half = 1.65
    y_cler_base = y_eave + ridge_h - c_half * slope
    y_outer = y_eave - over_x * slope
    z0, z1 = -(hall_l * 0.5 + over_z), (hall_l * 0.5 + over_z)

    # Top & underside roof faces
    # Subdivided into 8 roof bays cleanly above trusses & purlins (+0.34m top, +0.26m underside)
    n_rbays = 8
    for rb in range(n_rbays):
        za = z0 + (z1 - z0) * (rb / n_rbays)
        zb = z0 + (z1 - z0) * ((rb + 1) / n_rbays)
        b.add_quad("corrugated_roof", (half_x + over_x, y_outer + 0.34, zb), (half_x + over_x, y_outer + 0.34, za),
                   (c_half, y_cler_base + 0.34, za), (c_half, y_cler_base + 0.34, zb), 0.35)
        b.add_quad("corrugated_roof", (c_half, y_cler_base + 0.26, zb), (c_half, y_cler_base + 0.26, za),
                   (half_x + over_x, y_outer + 0.26, za), (half_x + over_x, y_outer + 0.26, zb), 0.35)
        b.add_quad("corrugated_roof", (-(half_x + over_x), y_outer + 0.34, za), (-(half_x + over_x), y_outer + 0.34, zb),
                   (-c_half, y_cler_base + 0.34, zb), (-c_half, y_cler_base + 0.34, za), 0.35)
        b.add_quad("corrugated_roof", (-c_half, y_cler_base + 0.26, za), (-c_half, y_cler_base + 0.26, zb),
                   (-(half_x + over_x), y_outer + 0.26, zb), (-(half_x + over_x), y_outer + 0.26, za), 0.35)

    for sx in (-(half_x + over_x), half_x + over_x):
        b.add_box("dark_bronze_metal", sx, y_outer + 0.08, 0.0, 0.18, 0.18, hall_l + over_z * 2.0, 0.5)

    cler_h = 1.15
    y_cler_top = y_cler_base + cler_h
    for sx in (-c_half, c_half):
        b.add_box("daylight_glass", sx, y_cler_base + 0.58, 0.0, 0.10, 0.92, hall_l - 0.4, 0.45)
        for ly in (0.26, 0.56, 0.86):
            b.add_box("dark_bronze_metal", sx + math.copysign(0.09, sx), y_cler_base + ly, 0.0, 0.16, 0.05, hall_l - 0.2, 0.5)
        for i in range(9):
            b.add_box("dark_bronze_metal", sx, y_cler_base + 0.58, -14.0 + i * 3.5, 0.14, 1.15, 0.14, 0.5)
    c_ridge = y_cler_top + 0.85
    b.add_quad("corrugated_roof", (c_half + 0.55, y_cler_top - 0.10, z1), (c_half + 0.55, y_cler_top - 0.10, z0),
               (0.0, c_ridge, z0), (0.0, c_ridge, z1), 0.40)
    b.add_quad("corrugated_roof", (-(c_half + 0.55), y_cler_top - 0.10, z0), (-(c_half + 0.55), y_cler_top - 0.10, z1),
               (0.0, c_ridge, z1), (0.0, c_ridge, z0), 0.40)
    b.add_box("dark_bronze_metal", 0.0, c_ridge + 0.05, 0.0, 0.22, 0.14, hall_l + over_z * 2.0, 0.5)

    # 5. ENTERABLE BRICK MARKET OFFICE & STORAGE ROOM (North-West Corner: x: -7.6..-1.4, z: -13.8..-8.4)
    # 6.2m wide x 5.4m deep hollow brick room with UNOBSTRUCTED 2.45m-tall x 1.9m-wide open doorway!
    y_off_top = 3.85
    # South wall facing the market aisle (z = -8.4) with 2.45m open doorway at x = [-4.0..-2.1] + office window [-6.8..-4.8]
    add_wall_with_openings(b, "terracotta_brick", "bright_interior_plaster", -7.6, -1.4, y_fl, y_off_top, -8.4, 0.34,
                           [(-6.8, -4.8, y_fl + 1.0, y_fl + 2.30), (-4.0, -2.1, y_fl, y_fl + 2.45)], axis="x")
    b.add_box("daylight_glass", -5.8, y_fl + 1.65, -8.4, 1.92, 1.22, 0.06, 0.45)
    b.add_box("warm_wood", -3.96, y_fl + 1.22, -8.4, 0.08, 2.45, 0.38, 0.5)
    b.add_box("warm_wood", -2.14, y_fl + 1.22, -8.4, 0.08, 2.45, 0.38, 0.5)
    b.add_box("warm_wood", -3.05, y_fl + 2.48, -8.4, 2.00, 0.10, 0.40, 0.5)
    # East wall facing the central market concourse (x = -1.4) with glazed service window
    add_wall_with_openings(b, "terracotta_brick", "bright_interior_plaster", -13.8, -8.4, y_fl, y_off_top, -1.4, 0.34,
                           [(-12.2, -9.8, y_fl + 1.0, y_fl + 2.30)], axis="z")
    b.add_box("daylight_glass", -1.4, y_fl + 1.65, -11.0, 0.06, 1.22, 2.30, 0.45)
    # North & West solid brick walls of the office/storage room
    add_wall_with_openings(b, "bright_interior_plaster", "terracotta_brick", -7.6, -1.4, y_fl, y_off_top, -13.8, 0.34, [], axis="x")
    add_wall_with_openings(b, "bright_interior_plaster", "terracotta_brick", -13.8, -8.4, y_fl, y_off_top, -7.6, 0.34, [], axis="z")
    # Flat wooden roof deck / loft slab over office room
    b.add_box("warm_wood", -4.5, y_off_top + 0.08, -11.1, 6.4, 0.16, 5.6, 0.35)

    # Walkable Office & Storage Interior Furnishings: Manager Desk + Storage Crate Racks
    b.add_box("warm_wood", -5.8, y_fl + 0.40, -10.8, 1.85, 0.80, 0.85, 0.45)
    b.add_box("fluted_granite", -5.8, y_fl + 0.83, -10.8, 1.95, 0.06, 0.92, 0.45)
    # Rear storage shelving rack stacked with produce crates (against north wall z = -13.2)
    for sx_r in (-6.0, -3.2):
        b.add_box("warm_wood", sx_r, y_fl + 0.90, -13.2, 2.2, 0.08, 0.72, 0.45)
        b.add_box("warm_wood", sx_r, y_fl + 1.75, -13.2, 2.2, 0.08, 0.72, 0.45)
        b.add_box("produce_crates", sx_r - 0.55, y_fl + 1.15, -13.2, 0.75, 0.40, 0.60, 0.65)
        b.add_box("produce_crates", sx_r + 0.55, y_fl + 1.15, -13.2, 0.75, 0.40, 0.60, 0.65)
        b.add_box("produce_crates", sx_r, y_fl + 2.00, -13.2, 0.95, 0.40, 0.60, 0.65)

    # 6. Brick End Walls (South Main Entrance Gable + North Gable Archway)
    for side_z in (-1.0, 1.0):
        ez = side_z * (hall_l * 0.5)
        if side_z > 0:
            # South main entrance: flanking brick walls leaving 6.4m wide unobstructed walkthrough!
            for side_x in (-1.0, 1.0):
                b.add_box("terracotta_brick", side_x * 5.6, 2.50, ez, 4.8, 4.70, 0.50, 0.30)
                b.add_box("terracotta_brick", side_x * 3.35, 2.50, ez + 0.18, 0.52, 4.85, 0.34, 0.35)
                b.add_box("dark_bronze_metal", side_x * 5.8, 2.65, ez, 1.65, 1.45, 0.56, 0.5)
                b.add_box("daylight_glass", side_x * 5.8, 2.65, ez, 1.45, 1.25, 0.60, 0.45)
            b.add_box("terracotta_brick", 0.0, 4.45, ez, 6.8, 0.95, 0.50, 0.32)
            b.add_box("fluted_granite", 0.0, 3.96, ez, 7.1, 0.18, 0.60, 0.35)
        else:
            # North gable: east flanking brick pier (west side is the enterable brick office!)
            b.add_box("terracotta_brick", 5.8, 2.50, ez, 4.4, 4.70, 0.50, 0.30)
            b.add_box("terracotta_brick", -1.4, 4.45, ez, 12.8, 0.95, 0.50, 0.32)
        # Gable triangles
        if side_z > 0:
            b.add_tri("terracotta_brick", (-half_x, y_eave, ez + 0.25), (half_x, y_eave, ez + 0.25), (0.0, y_eave + ridge_h, ez + 0.25), 0.30)
            b.add_tri("terracotta_brick", (half_x, y_eave, ez - 0.25), (-half_x, y_eave, ez - 0.25), (0.0, y_eave + ridge_h, ez - 0.25), 0.30)
        else:
            b.add_tri("terracotta_brick", (half_x, y_eave, ez - 0.25), (-half_x, y_eave, ez - 0.25), (0.0, y_eave + ridge_h, ez - 0.25), 0.30)
            b.add_tri("terracotta_brick", (-half_x, y_eave, ez + 0.25), (half_x, y_eave, ez + 0.25), (0.0, y_eave + ridge_h, ez + 0.25), 0.30)
        add_cyl_out(b, "dark_bronze_metal", 0.0, y_eave + 1.85, ez + side_z * 0.28, 0.70, 0.70, 0.14, 16)

    # 7. POMONA MARKET Upright Gable Signboards (South Front + North Rear)
    for side_z in (1.0, -1.0):
        sz = side_z * (hall_l * 0.5 + 0.42)
        b.add_box("dark_bronze_metal", 0.0, 5.15, sz, 7.6, 1.45, 0.18, 0.5)
        if side_z > 0:
            add_sign_quad(b, "sign_pomona",
                          (-3.65, 4.50, sz + 0.11), (3.65, 4.50, sz + 0.11),
                          (3.65, 5.80, sz + 0.11), (-3.65, 5.80, sz + 0.11))
        else:
            add_sign_quad(b, "sign_pomona",
                          (3.65, 4.50, sz - 0.11), (-3.65, 4.50, sz - 0.11),
                          (-3.65, 5.80, sz - 0.11), (3.65, 5.80, sz - 0.11))
        for lx in (-2.4, 0.0, 2.4):
            b.add_box("dark_bronze_metal", lx, 6.02, sz + side_z * 0.35, 0.08, 0.08, 0.65, 0.5)
            add_cyl_out(b, "brushed_steel", lx, 5.82, sz + side_z * 0.62, 0.18, 0.06, 0.18, 12)

    # 8. 14 Colorful Wooden Produce & Craft Stalls (6 West south of office + 8 East = wide 7.2m central aisle!)
    for i in range(8):
        sz = -11.55 + i * 3.30
        awn_e = "market_awning_terracotta" if i % 2 == 0 else "market_awning_green"
        add_market_vendor_stall(b, 5.65, y_fl, sz, facing_x=-1.0, awning_mat=awn_e)
        if i >= 2:  # Leave north-west corner clear for the enterable brick market office!
            awn_w = "market_awning_green" if i % 2 == 0 else "market_awning_terracotta"
            add_market_vendor_stall(b, -5.65, y_fl, sz, facing_x=1.0, awning_mat=awn_w)

    # 9. Exterior Apron Benches, Barrels, Streetlamps, Bollards & Jacarandas
    for bx, bz in ((-5.5, 16.0), (5.5, 16.0), (-5.5, -16.0), (5.5, -16.0)):
        b.add_bench(bx, 0.08, bz, rot_90=False)
    for px, pz in ((-4.2, 14.8), (4.2, 14.8), (-4.2, -14.8), (4.2, -14.8)):
        add_cyl_out(b, "warm_wood", px, 0.08, pz, 0.32, 0.34, 0.78, 12, 0.5)
        add_cyl_out(b, "dark_bronze_metal", px, 0.28, pz, 0.345, 0.345, 0.05, 12, 0.5)
        add_cyl_out(b, "dark_bronze_metal", px, 0.68, pz, 0.345, 0.345, 0.05, 12, 0.5)
    for lx, lz in ((-9.8, 15.8), (9.8, 15.8), (-9.8, -15.8), (9.8, -15.8), (-10.8, 0.0), (10.8, 0.0)):
        add_streetlamp_out(b, lx, 0.0, lz, height=4.9)
    for bx in (-3.2, -1.6, 1.6, 3.2):
        add_bollard_out(b, bx, 0.08, 15.2)
    for jx, jz, sc in ((-11.2, 14.5, 1.02), (11.2, 14.5, 1.05), (-11.2, -14.5, 1.08), (11.2, -14.5, 1.00)):
        add_jacaranda_out(b, jx, 0.0, jz, scale=sc, segs=12)

    return b.export_glb(OUT_POMONA, "Pomona_Farmers_Market", mat_lib)


# ---------------------------------------------------------------------------
# LANDMARK 4: Vainona Civic Rotunda (Open Arches + Hollow Interior + 32-Seg Dome!)
# ---------------------------------------------------------------------------

def add_fluted_column_out(b: ArchitecturalBuilder, mat, trim_mat, cx, y0, cz, radius=0.40, height=5.0, flutes=12):
    """Outward-normal classical fluted column with plinth, torus base, fluted shaft & capital."""
    b.add_box(trim_mat, cx, y0 + 0.14, cz, radius * 2.50, 0.28, radius * 2.50, 0.45)
    add_cyl_out(b, mat, cx, y0 + 0.28, cz, radius * 1.24, radius * 1.12, 0.16, 16, 0.45)
    add_cyl_out(b, mat, cx, y0 + 0.44, cz, radius * 1.10, radius * 1.02, 0.14, 16, 0.45)

    y_bot = y0 + 0.58
    y_top = y0 + height - 0.54
    r_bot, r_top = radius, radius * 0.88
    n_pts = flutes * 2
    for i in range(n_pts):
        # Decrease angle a1 -> a0 for verified OUTWARD normals!
        a0 = 2.0 * math.pi * i / n_pts
        a1 = 2.0 * math.pi * (i + 1) / n_pts
        f0 = 1.0 if (i % 2 == 0) else 0.88
        f1 = 1.0 if ((i + 1) % 2 == 0) else 0.88
        p0 = (cx + r_bot * f1 * math.cos(a1), y_bot, cz + r_bot * f1 * math.sin(a1))
        p1 = (cx + r_bot * f0 * math.cos(a0), y_bot, cz + r_bot * f0 * math.sin(a0))
        p2 = (cx + r_top * f0 * math.cos(a0), y_top, cz + r_top * f0 * math.sin(a0))
        p3 = (cx + r_top * f1 * math.cos(a1), y_top, cz + r_top * f1 * math.sin(a1))
        b.add_quad(mat, p0, p1, p2, p3, 0.45)

    add_cyl_out(b, trim_mat, cx, y_top, cz, r_top * 1.05, r_top * 1.05, 0.10, 16, 0.45)
    add_cyl_out(b, mat, cx, y_top + 0.10, cz, r_top * 1.02, r_top * 1.38, 0.24, 16, 0.45)
    b.add_box(trim_mat, cx, y_top + 0.44, cz, radius * 2.50, 0.20, radius * 2.50, 0.45)


def add_dome_32seg_double_shell(b: ArchitecturalBuilder, ext_mat, int_mat, rib_mat, cx, y0, cz, r_out, r_in, h_out, h_in, num_ribs=12, lon_segs=32, lat_segs=10):
    """32-segment exterior dome (outward normals) + 32-segment hollow interior domed ceiling (inward normals)."""
    for j in range(lat_segs):
        t0 = (j / lat_segs) * (math.pi * 0.44)
        t1 = ((j + 1) / lat_segs) * (math.pi * 0.44)
        # Exterior shell (outward normals: a1 -> a0)
        ro0, yo0 = r_out * math.cos(t0), y0 + h_out * math.sin(t0)
        ro1, yo1 = r_out * math.cos(t1), y0 + h_out * math.sin(t1)
        # Interior domed ceiling (inward normals: a0 -> a1 so visible from inside!)
        ri0, yi0 = r_in * math.cos(t0), y0 + h_in * math.sin(t0)
        ri1, yi1 = r_in * math.cos(t1), y0 + h_in * math.sin(t1)
        for i in range(lon_segs):
            a0 = 2.0 * math.pi * i / lon_segs
            a1 = 2.0 * math.pi * (i + 1) / lon_segs
            # Exterior
            b.add_quad(ext_mat,
                       (cx + ro0 * math.cos(a1), yo0, cz + ro0 * math.sin(a1)),
                       (cx + ro0 * math.cos(a0), yo0, cz + ro0 * math.sin(a0)),
                       (cx + ro1 * math.cos(a0), yo1, cz + ro1 * math.sin(a0)),
                       (cx + ro1 * math.cos(a1), yo1, cz + ro1 * math.sin(a1)), 0.40)
            # Interior vaulted ceiling
            b.add_quad(int_mat,
                       (cx + ri0 * math.cos(a0), yi0, cz + ri0 * math.sin(a0)),
                       (cx + ri0 * math.cos(a1), yi0, cz + ri0 * math.sin(a1)),
                       (cx + ri1 * math.cos(a1), yi1, cz + ri1 * math.sin(a1)),
                       (cx + ri1 * math.cos(a0), yi1, cz + ri1 * math.sin(a0)), 0.35)

    # 12 Raised external structural ribs (outward normals)
    for k in range(num_ribs):
        ang = 2.0 * math.pi * k / num_ribs
        da = 0.030
        for j in range(lat_segs):
            t0 = (j / lat_segs) * (math.pi * 0.44)
            t1 = ((j + 1) / lat_segs) * (math.pi * 0.44)
            r0 = r_out * math.cos(t0) + 0.14
            r1 = r_out * math.cos(t1) + 0.14
            yy0, yy1 = y0 + h_out * math.sin(t0), y0 + h_out * math.sin(t1)
            p0 = (cx + r0 * math.cos(ang + da), yy0, cz + r0 * math.sin(ang + da))
            p1 = (cx + r0 * math.cos(ang - da), yy0, cz + r0 * math.sin(ang - da))
            p2 = (cx + r1 * math.cos(ang - da), yy1, cz + r1 * math.sin(ang - da))
            p3 = (cx + r1 * math.cos(ang + da), yy1, cz + r1 * math.sin(ang + da))
            b.add_quad(rib_mat, p0, p1, p2, p3, 0.5)


def build_vainona_civic_rotunda(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "sunlit_stone_plaza", "fluted_granite", "bright_interior_plaster", "warm_terrazzo_floor",
        "copper_dome", "daylight_glass", "sign_vainona",
    ):
        b.register_custom_material(k, custom_mats[k])

    # 1. Bright Daylight Concentric Stone & Terracotta Brick Civic Plaza (31.6m diameter)
    add_cyl_out(b, "sunlit_stone_plaza", 0.0, -0.16, 0.0, 15.8, 15.8, 0.16, 48, 0.25)
    add_ring_out(b, "terracotta_brick", 0.0, 0.0, 0.0, 14.4, 15.5, 0.04, 48, 0.35, cap_bot=False)
    add_ring_out(b, "terracotta_brick", 0.0, 0.0, 0.0, 10.6, 11.8, 0.04, 48, 0.35, cap_bot=False)
    add_ring_out(b, "fluted_granite", 0.0, 0.0, 0.0, 15.5, 15.85, 0.12, 48, 0.35, cap_bot=False)
    for yaw in (0.0, math.pi * 0.5):
        add_rotated_box(b, "terracotta_brick", 0.0, 0.02, 0.0, 3.0, 0.04, 30.8, yaw, 0.35)

    # 2. Walkable 4-Step Circular Granite Plinth (gentle 0.22m steps = 0.88m total)
    for rad, y0, dh in ((9.2, 0.00, 0.22), (8.5, 0.22, 0.22), (7.8, 0.44, 0.22), (7.1, 0.66, 0.22)):
        add_cyl_out(b, "fluted_granite", 0.0, y0, 0.0, rad, rad, dh, 36, 0.30)
        add_ring_out(b, "sunlit_stone_plaza", 0.0, y0 + dh - 0.04, 0.0, rad - 0.14, rad + 0.05, 0.05, 36, 0.40, cap_bot=False)

    # 3. HOLLOW WALKABLE CIRCULAR INTERIOR HALL WITH CARVED STONE FLOOR MEDALLION
    y_fl = 0.88
    add_cyl_out(b, "warm_terrazzo_floor", 0.0, y_fl, 0.0, 5.75, 5.75, 0.03, 36, 0.32)
    add_ring_out(b, "terracotta_brick", 0.0, y_fl + 0.02, 0.0, 4.40, 4.95, 0.02, 36, 0.35, cap_bot=False)
    add_cyl_out(b, "fluted_granite", 0.0, y_fl + 0.025, 0.0, 2.25, 2.25, 0.025, 32, 0.35)
    # Flush carved 8-point radial stone floor compass inlay (100% walkable — no obstacle in center!)
    for k in range(4):
        add_rotated_box(b, "terracotta_brick", 0.0, y_fl + 0.035, 0.0, 0.24, 0.02, 4.2, k * math.pi / 4.0, 0.45)

    # 4. Ring of 12 Fluted Columns + 12 Open Semicircular Perimeter Arches!
    col_r = 6.15
    col_h = 4.65
    num_cols = 12
    for i in range(num_cols):
        ang = 2.0 * math.pi * i / num_cols + (math.pi / num_cols)
        add_fluted_column_out(b, "fluted_granite", "sunlit_stone_plaza",
                              col_r * math.cos(ang), y_fl, col_r * math.sin(ang), radius=0.38, height=col_h, flutes=12)

    # Smooth curved semicircular open perimeter arches & spandrels bridging cleanly into the entablature!
    y_spring = y_fl + col_h - 0.05
    y_ent = y_fl + col_h + 1.30
    for i in range(num_cols):
        a0 = 2.0 * math.pi * i / num_cols + (math.pi / num_cols)
        a1 = 2.0 * math.pi * (i + 1) / num_cols + (math.pi / num_cols)
        x0, z0 = col_r * math.cos(a0), col_r * math.sin(a0)
        x1, z1 = col_r * math.cos(a1), col_r * math.sin(a1)
        xm, zm = (x0 + x1) * 0.5, (z0 + z1) * 0.5
        span = math.hypot(x1 - x0, z1 - z0)
        yaw = -math.atan2(z1 - z0, x1 - x0)
        arch_r = (span - 0.56) * 0.5
        # Radial outward unit vector at bay midpoint (xm, zm)
        rn = math.hypot(xm, zm)
        ux, uz = xm / rn, zm / rn
        tx, tz = (x1 - x0) / span, (z1 - z0) / span
        hd = 0.29
        segs_a = 14
        for s in range(segs_a):
            ta0 = math.pi * (1.0 - s / segs_a)
            ta1 = math.pi * (1.0 - (s + 1) / segs_a)
            l0, h0 = arch_r * math.cos(ta0), y_spring + arch_r * math.sin(ta0)
            l1, h1 = arch_r * math.cos(ta1), y_spring + arch_r * math.sin(ta1)
            # Outer & inner arch curve points
            po0 = (xm + tx * l0 + ux * hd, h0, zm + tz * l0 + uz * hd)
            po1 = (xm + tx * l1 + ux * hd, h1, zm + tz * l1 + uz * hd)
            pi0 = (xm + tx * l0 - ux * hd, h0, zm + tz * l0 - uz * hd)
            pi1 = (xm + tx * l1 - ux * hd, h1, zm + tz * l1 - uz * hd)
            to0 = (xm + tx * l0 + ux * hd, y_ent, zm + tz * l0 + uz * hd)
            to1 = (xm + tx * l1 + ux * hd, y_ent, zm + tz * l1 + uz * hd)
            ti0 = (xm + tx * l0 - ux * hd, y_ent, zm + tz * l0 - uz * hd)
            ti1 = (xm + tx * l1 - ux * hd, y_ent, zm + tz * l1 - uz * hd)
            # Smooth curved arch intrados (faces downward into archway)
            b.add_quad("sunlit_stone_plaza", pi0, po0, po1, pi1, 0.45)
            # Outer spandrel (faces outward)
            b.add_quad("fluted_granite", po1, po0, to0, to1, 0.35)
            # Inner spandrel (faces inward toward rotunda center)
            b.add_quad("fluted_granite", pi0, pi1, ti1, ti0, 0.35)

        # Low bronze balustrade on ONLY 4 diagonal bays — leaving 8 wide open archways to walk straight in!
        amid = (a0 + a1) * 0.5
        is_diag = any(abs((amid - da + math.pi) % (2 * math.pi) - math.pi) < 0.20 for da in (math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75))
        if is_diag:
            seg_w = span - 0.85
            add_rotated_box(b, "dark_bronze_metal", xm, y_fl + 0.22, zm, seg_w, 0.08, 0.10, yaw, 0.5)
            add_rotated_box(b, "dark_bronze_metal", xm, y_fl + 0.96, zm, seg_w, 0.10, 0.14, yaw, 0.5)
            for k in range(5):
                t = (k + 1) / 6.0
                add_cyl_out(b, "dark_bronze_metal", x0 + (x1 - x0) * t, y_fl + 0.24, z0 + (z1 - z0) * t, 0.042, 0.042, 0.70, 6)

    # 5. Circular Entablature Frieze & Cornice (y = 6.65 to 8.15)
    add_ring_out(b, "fluted_granite", 0.0, y_ent, 0.0, 5.45, 6.70, 0.42, 36, 0.35)
    add_ring_out(b, "sunlit_stone_plaza", 0.0, y_ent + 0.42, 0.0, 5.55, 6.60, 0.62, 36, 0.35)
    for i in range(36):
        ang = 2.0 * math.pi * i / 36.0
        add_rotated_box(b, "fluted_granite", 6.64 * math.cos(ang), y_ent + 0.73, 6.64 * math.sin(ang),
                        0.28, 0.54, 0.14, -ang + math.pi * 0.5, 0.5)
    add_ring_out(b, "fluted_granite", 0.0, y_ent + 1.04, 0.0, 5.40, 7.05, 0.32, 36, 0.35)
    add_ring_out(b, "sunlit_stone_plaza", 0.0, y_ent + 1.36, 0.0, 5.50, 7.15, 0.18, 36, 0.35)

    # Upright VAINONA CIVIC ROTUNDA plaque on south entablature (+z)
    b.add_box("dark_bronze_metal", 0.0, y_ent + 0.73, 6.72, 3.85, 0.62, 0.10, 0.5)
    add_sign_quad(b, "sign_vainona",
                  (-1.82, y_ent + 0.46, 6.79), (1.82, y_ent + 0.46, 6.79),
                  (1.82, y_ent + 1.00, 6.79), (-1.82, y_ent + 1.00, 6.79))

    # 6. HOLLOW CLERESTORY DRUM + 32-SEGMENT DOMED CEILING & RIBBED COPPER DOME
    y_drum = y_ent + 1.54
    # Hollow drum ring (NOT a solid cylinder!) so the interior hall opens straight up into the domed ceiling!
    add_ring_out(b, "fluted_granite", 0.0, y_drum, 0.0, 5.45, 5.90, 1.35, 32, 0.35)
    add_ring_out(b, "sunlit_stone_plaza", 0.0, y_drum + 1.25, 0.0, 5.35, 6.10, 0.18, 32, 0.35)
    for i in range(12):
        ang = 2.0 * math.pi * i / 12.0
        wx, wz = 5.90 * math.cos(ang), 5.90 * math.sin(ang)
        add_rotated_box(b, "dark_bronze_metal", wx, y_drum + 0.66, wz, 1.05, 0.78, 0.16, -ang + math.pi * 0.5, 0.5)
        add_rotated_box(b, "daylight_glass", wx * 1.006, y_drum + 0.66, wz * 1.006, 0.85, 0.60, 0.12, -ang + math.pi * 0.5, 0.5)

    y_dome = y_drum + 1.40
    add_dome_32seg_double_shell(
        b, "copper_dome", "bright_interior_plaster", "dark_bronze_metal",
        0.0, y_dome, 0.0, r_out=5.72, r_in=5.32, h_out=4.65, h_in=4.35,
        num_ribs=12, lon_segs=32, lat_segs=10,
    )

    # Open Oculus Cupola Lantern at apex
    y_cup = y_dome + 4.65 * math.sin(0.44 * math.pi) - 0.10
    add_ring_out(b, "fluted_granite", 0.0, y_cup, 0.0, 1.05, 1.40, 0.38, 24, 0.4)
    add_ring_out(b, "daylight_glass", 0.0, y_cup + 0.38, 0.0, 0.96, 1.04, 1.25, 20, 0.4, cap_bot=False)
    for i in range(8):
        ang = 2.0 * math.pi * i / 8.0
        add_cyl_out(b, "fluted_granite", 1.18 * math.cos(ang), y_cup + 0.36, 1.18 * math.sin(ang), 0.10, 0.09, 1.28, 8)
    add_cyl_out(b, "sunlit_stone_plaza", 0.0, y_cup + 1.64, 0.0, 1.48, 1.48, 0.22, 24, 0.4, cap_top=True, cap_bot=True)
    add_dome_32seg_double_shell(
        b, "copper_dome", "bright_interior_plaster", "dark_bronze_metal",
        0.0, y_cup + 1.84, 0.0, r_out=1.26, r_in=1.12, h_out=1.22, h_in=1.10,
        num_ribs=8, lon_segs=24, lat_segs=5,
    )
    add_cyl_out(b, "brushed_steel", 0.0, y_cup + 2.98, 0.0, 0.22, 0.22, 0.18, 12)
    add_cyl_out(b, "brushed_steel", 0.0, y_cup + 3.16, 0.0, 0.08, 0.015, 1.45, 10)

    # 7. Concentric Plaza Benches, Streetlamps & Blooming Quadrant Jacarandas
    for i in range(8):
        ang = 2.0 * math.pi * i / 8.0 + math.pi / 8.0
        bx, bz = 12.6 * math.cos(ang), 12.6 * math.sin(ang)
        yaw_b = -ang + math.pi * 0.5
        add_rotated_box(b, "warm_wood", bx, 0.48, bz, 2.0, 0.09, 0.62, yaw_b, 0.5)
        add_rotated_box(b, "warm_wood", bx + 0.26 * math.cos(ang), 0.82, bz + 0.26 * math.sin(ang), 2.0, 0.40, 0.08, yaw_b, 0.5)
        for off in (-0.78, 0.78):
            add_rotated_box(b, "dark_bronze_metal", bx + off * math.cos(yaw_b), 0.24, bz - off * math.sin(yaw_b), 0.08, 0.48, 0.54, yaw_b, 0.5)
        add_streetlamp_out(b, 10.1 * math.cos(ang), 0.0, 10.1 * math.sin(ang), height=4.8)

    for ang in (math.pi * 0.25, math.pi * 0.75, math.pi * 1.25, math.pi * 1.75):
        jx, jz = 14.0 * math.cos(ang), 14.0 * math.sin(ang)
        add_cyl_out(b, "fluted_granite", jx, 0.0, jz, 1.15, 1.15, 0.40, 14, 0.4)
        add_jacaranda_out(b, jx, 0.35, jz, scale=1.00, segs=12)

    return b.export_glb(OUT_VAINONA, "Vainona_Civic_Rotunda", mat_lib)


# ---------------------------------------------------------------------------
# Exterior + Cutaway Interior Software Renderer & Verifier
# ---------------------------------------------------------------------------

def load_glb_tris(path: str):
    with open(path, "rb") as f:
        data = f.read()
    jlen = struct.unpack("<I", data[12:16])[0]
    g = json.loads(data[20:20 + jlen])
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
    for prim in g["meshes"][0]["primitives"]:
        pos = read_acc(prim["attributes"]["POSITION"])
        all_pts.append(pos)
        uvs = read_acc(prim["attributes"]["TEXCOORD_0"])
        idx = read_acc(prim["indices"])
        mat = mats[prim["material"]]
        pbr = mat["pbrMetallicRoughness"]
        src = g["textures"][pbr["baseColorTexture"]["index"]]["source"]
        tex = tex_imgs[src]
        ds = mat.get("doubleSided", False)
        for k in range(0, len(idx) - 2, 3):
            i0, i1, i2 = int(idx[k]), int(idx[k + 1]), int(idx[k + 2])
            v0, v1, v2 = pos[i0], pos[i1], pos[i2]
            n = np.cross(v1 - v0, v2 - v0)
            ln = np.linalg.norm(n)
            if ln < 1e-8:
                continue
            n /= ln
            tris.append((v0, v1, v2, n, tex, uvs[i0], uvs[i1], uvs[i2], ds))
    pts = np.vstack(all_pts)
    return tris, pts.min(axis=0), pts.max(axis=0), len(g["materials"]), len(g["textures"])


def render_view(tris, cam, target, width=640, height=440, clip_y=None, clip_z=None):
    fwd = target - cam
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0], dtype=np.float32))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    yy = np.linspace(0.0, 1.0, height)[:, None]
    img = np.zeros((height, width, 3), dtype=np.float32)
    # Bright Harare daylight sky gradient
    img[:, :, 0] = 0.56 + 0.30 * yy
    img[:, :, 1] = 0.74 + 0.16 * yy
    img[:, :, 2] = 0.94 - 0.08 * yy
    zbuf = np.full((height, width), 1e9, dtype=np.float32)

    sun = np.array([0.52, 0.76, 0.40], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    f_len = width * 0.88

    for v0, v1, v2, n, tex, u0, u1, u2, ds in tris:
        if clip_y is not None and ((v0[1] + v1[1] + v2[1]) / 3.0) > clip_y:
            continue
        if clip_z is not None and min(v0[2], v1[2], v2[2]) > clip_z:
            continue
        dot_view = float(np.dot(n, cam - v0))
        if dot_view <= 0.0:
            if not ds:
                continue
            n_use = -n
        else:
            n_use = n
        vs = np.stack([v0, v1, v2]) - cam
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
        ndotl = max(0.0, float(np.dot(n_use, sun)))
        shade = 0.40 + 0.14 * max(0.0, float(n_use[1])) + 0.62 * ndotl
        th, tw, _ = tex.shape
        uu = ((w0 * u0[0] + w1 * u1[0] + w2 * u2[0]) % 1.0) * (tw - 1)
        vv = ((w0 * u0[1] + w1 * u1[1] + w2 * u2[1]) % 1.0) * (th - 1)
        tx = np.clip(uu[hit].astype(np.int32), 0, tw - 1)
        ty = np.clip(vv[hit].astype(np.int32), 0, th - 1)
        img[miny:maxy + 1, minx:maxx + 1][hit] = np.clip(tex[ty, tx] * shade, 0.0, 1.0)
    return np.clip(img * 255.0, 0, 255).astype(np.uint8)


def render_landmark_sheet(glb_path: str, title: str, out_png: str, clip_y: float, cam_ext, tgt_ext, cam_int, tgt_int):
    tris, bmin, bmax, nmat, ntex = load_glb_tris(glb_path)
    img_ext = render_view(tris, np.array(cam_ext, np.float32), np.array(tgt_ext, np.float32), 640, 440)
    img_int = render_view(tris, np.array(cam_int, np.float32), np.array(tgt_int, np.float32), 640, 440, clip_y=clip_y)

    canvas = Image.new("RGB", (1310, 500), (24, 26, 30))
    canvas.paste(Image.fromarray(img_ext), (10, 48))
    canvas.paste(Image.fromarray(img_int), (660, 48))
    draw = ImageDraw.Draw(canvas)
    dims = bmax - bmin
    hdr = f"{title}  |  {len(tris):,} tris | {nmat} mats | {ntex} PBR textures | {dims[0]:.1f}x{dims[1]:.1f}x{dims[2]:.1f}m (1:1 scale)"
    draw.text((14, 14), hdr, fill=(242, 245, 250))
    draw.text((18, 54), "EXTERIOR DAYLIGHT VIEW", fill=(25, 25, 25))
    lbl_i = f"CUTAWAY WALKABLE INTERIOR (y <= {clip_y:.1f}m)" if clip_y is not None else "INTERIOR WALKABLE HALL & 32-SEG DOMED CEILING"
    draw.text((668, 54), lbl_i, fill=(25, 25, 25))
    canvas.save(out_png, optimize=True)
    return len(tris), nmat, ntex, os.path.getsize(glb_path) / 1024.0, dims.tolist()


def main():
    print("Building bright sunlit Harare North Suburbs PBR libraries...")
    mat_lib = make_material_library(512)
    custom_mats = make_north_suburbs_materials(512)

    specs = [
        ("Chisipite Courtyard Pavilion", build_chisipite_courtyard_pavilion, OUT_CHISIPITE,
         "chisipite_preview.png", 4.1, [24.0, 14.5, 26.5], [0.0, 2.5, -1.0], [10.0, 18.0, 12.0], [0.0, 1.0, -5.0]),
        ("Glen Lorne Estate Gatehouse", build_glen_lorne_estate_gatehouse, OUT_GLEN_LORNE,
         "glen_lorne_preview.png", 3.6, [21.0, 11.5, 23.0], [0.0, 2.5, 0.0], [-6.8, 10.5, -10.5], [0.0, 1.2, 0.0]),
        ("Pomona Farmers Market", build_pomona_farmers_market, OUT_POMONA,
         "pomona_preview.png", 3.5, [22.0, 13.0, 28.0], [0.0, 3.0, 0.0], [9.5, 17.5, 10.0], [-1.5, 1.0, -5.0]),
        ("Vainona Civic Rotunda", build_vainona_civic_rotunda, OUT_VAINONA,
         "vainona_preview.png", None, [21.5, 13.5, 23.0], [0.0, 5.5, 0.0], [0.0, 2.5, 5.2], [0.0, 9.5, -2.5]),
    ]

    for label, fn, out_glb, png_name, clip_y, ce, te, ci, ti in specs:
        fn(mat_lib, custom_mats)
        out_png = os.path.join(PREVIEW_DIR, png_name)
        ntris, nmat, ntex, kb, d = render_landmark_sheet(out_glb, label, out_png, clip_y, ce, te, ci, ti)
        print(f"[EXPORTED] {label}: {ntris:,} tris | {nmat} mats | {ntex} PBR textures | {kb:.1f} KB | bbox {d[0]:.1f}x{d[1]:.1f}x{d[2]:.1f}m | preview={out_png}")


if __name__ == "__main__":
    main()
