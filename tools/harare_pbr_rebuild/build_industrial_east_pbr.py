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
    make_sign_material,
    png_bytes,
)

BASE_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_GREENDALE = os.path.join(BASE_DIR, "assets", "blender", "greendale_msasa")
OUT_SOUTHERTON = os.path.join(BASE_DIR, "assets", "blender", "southerton_workington")


# =============================================================================
# Bright Sunlit Harare Daylight PBR Materials (NO black ground pads)
# =============================================================================


def make_crisp_sign_material(text: str, bg_rgb=(28, 78, 52), fg_rgb=(252, 232, 152), border_rgb=(232, 200, 108)):
    w, h = 512, 128
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([5, 5, w - 6, h - 6], outline=border_rgb, width=5)
    lines = text.split("\n")
    font_size = 38 if len(lines) == 1 else 32
    try:
        font = ImageFont.truetype("/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf", font_size)
    except Exception:
        font = ImageFont.load_default()
    total_h = len(lines) * (font_size + 8)
    y_start = max(10, (h - total_h) // 2)
    for idx, line in enumerate(lines):
        bbox = draw.textbbox((0, 0), line, font=font)
        tw = bbox[2] - bbox[0]
        tx = max(14, (w - tw) // 2)
        draw.text((tx, y_start + idx * (font_size + 8)), line, fill=fg_rgb, font=font)
    arr = np.array(img.transpose(Image.FLIP_TOP_BOTTOM), dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 92, np.uint8), np.full((h, w), 60, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    size, w = h.shape[0], h.shape[1]
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full((size, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_sunlit_materials(size: int = 512):
    rng = np.random.default_rng(409)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Sunlit Harare Concrete (bright warm highveld concrete)
    n1 = rng.normal(0.0, 0.022, (size, size))
    sy = ((y % 128) < 2).astype(np.float32)
    sx = ((x % 128) < 2).astype(np.float32)
    base = 0.81 + n1 - 0.06 * sy - 0.05 * sx
    alb = np.stack([base * 1.02, base * 0.99, base * 0.93], axis=-1)
    mats["sunlit_concrete"] = pack_pbr(alb, 0.72 + n1 * 1.8 - 0.25 * sy - 0.20 * sx,
                                       np.clip(0.76 + n1, 0.62, 0.92), np.zeros((size, size)), 2.2)

    # 2. Sunlit Dusty Harare Yard Tarmac (light sun-bleached warm grey, NEVER black)
    asp = rng.normal(0.0, 0.026, (size, size))
    dust = 0.03 * np.sin(x * 0.03) * np.cos(y * 0.03)
    alb = np.stack([0.52 + asp + dust, 0.50 + asp + dust * 0.8, 0.47 + asp + dust * 0.5], axis=-1)
    mats["sunlit_tarmac"] = pack_pbr(alb, 0.55 + asp * 2.5,
                                     np.clip(0.84 + asp, 0.72, 0.95), np.zeros((size, size)), 2.2)

    # 3. Sunlit Interlocking Paving Stone (warm buff-terracotta)
    pm = (x % 32 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.032, (16, 8))[(x // 32) % 16, (y // 64) % 8]
    gr = rng.normal(0.0, 0.018, (size, size))
    alb = np.stack([
        np.where(pm, 0.54, 0.80 + pv + gr),
        np.where(pm, 0.51, 0.71 + pv + gr),
        np.where(pm, 0.46, 0.60 + pv + gr),
    ], axis=-1)
    mats["sunlit_paving"] = pack_pbr(alb, np.where(pm, 0.25, 0.80 + gr),
                                     np.where(pm, 0.92, 0.78), np.zeros((size, size)), 2.5)

    # 4. Bright Sunlit Harare Terracotta Brick
    rows, cols = 16, 8
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.045, (rows, cols))[ri % rows, ci % cols]
    alb = np.stack([
        np.where(mortar, 0.74, 0.78 + bvar + gr),
        np.where(mortar, 0.71, 0.45 + bvar * 0.6 + gr),
        np.where(mortar, 0.65, 0.31 + bvar * 0.45 + gr),
    ], axis=-1)
    mats["sunlit_brick"] = pack_pbr(alb, np.where(mortar, 0.25, 0.80 + gr),
                                    np.where(mortar, 0.92, 0.78), np.zeros((size, size)), 2.8)

    # 5. Bright Weathered Industrial Foundry Brick (warm sunlit brick with light patina)
    patina = 0.06 * (np.sin(x * 0.05) * 0.5 + 0.5) * (1.0 - 0.3 * (y / float(size)))
    alb = np.stack([
        np.where(mortar, 0.68, 0.73 + bvar + gr - patina * 0.5),
        np.where(mortar, 0.65, 0.42 + bvar * 0.55 + gr - patina * 0.4),
        np.where(mortar, 0.60, 0.30 + bvar * 0.4 + gr - patina * 0.3),
    ], axis=-1)
    mats["foundry_brick"] = pack_pbr(alb, np.where(mortar, 0.24, 0.80 + gr),
                                     np.where(mortar, 0.92, 0.80), np.zeros((size, size)), 2.8)

    # 6. Warm Sunlit Cream Stucco Render
    st = rng.normal(0.0, 0.018, (size, size))
    alb = np.stack([0.92 + st, 0.88 + st, 0.79 + st], axis=-1)
    mats["cream_stucco"] = pack_pbr(alb, 0.65 + st * 2.0,
                                    np.clip(0.82 + st, 0.70, 0.94), np.zeros((size, size)), 2.0)

    # 7. Interior Ceramic Floor Tiles (bright clean retail/office floor)
    tg = (x % 64 < 2) | (y % 64 < 2)
    tv = rng.normal(0.0, 0.015, (8, 8))[(y // 64) % 8, (x // 64) % 8]
    alb = np.stack([
        np.where(tg, 0.64, 0.88 + tv + gr * 0.4),
        np.where(tg, 0.62, 0.85 + tv + gr * 0.4),
        np.where(tg, 0.58, 0.79 + tv + gr * 0.4),
    ], axis=-1)
    mats["interior_tile"] = pack_pbr(alb, np.where(tg, 0.35, 0.78),
                                     np.where(tg, 0.85, 0.32), np.zeros((size, size)), 1.8)

    # 8. Clean Interior Plaster Wall
    alb = np.stack([0.93 + st * 0.7, 0.91 + st * 0.7, 0.86 + st * 0.7], axis=-1)
    mats["interior_wall"] = pack_pbr(alb, 0.65 + st * 1.4,
                                     np.full((size, size), 0.82), np.zeros((size, size)), 1.4)

    # 9. Troweled Interior Industrial Concrete Floor
    alb = np.stack([0.75 + n1, 0.74 + n1, 0.70 + n1], axis=-1)
    mats["interior_concrete"] = pack_pbr(alb, 0.68 + n1 * 1.4,
                                         np.clip(0.62 + n1, 0.48, 0.80), np.zeros((size, size)), 1.6)

    # 10. Bright Galvanized Sunlit Corrugated Roof / Wall Steel
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    alb = np.stack([0.66 + 0.14 * rib + gr, 0.69 + 0.14 * rib + gr, 0.73 + 0.14 * rib + gr], axis=-1)
    mats["sunlit_corrugated"] = pack_pbr(alb, 0.3 + 0.55 * rib,
                                         np.full((size, size), 0.38), np.full((size, size), 0.48), 3.0)

    # 11. Vivid Sunlit Crane Yellow Painted Steel
    seam_y = ((y % 128) < 3).astype(np.float32)
    seam_x = ((x % 128) < 3).astype(np.float32)
    alb = np.stack([
        0.95 - 0.10 * seam_y - 0.08 * seam_x + gr,
        0.77 - 0.10 * seam_y - 0.08 * seam_x + gr,
        0.16 - 0.03 * seam_y - 0.02 * seam_x + gr * 0.5,
    ], axis=-1)
    mats["safety_yellow_steel"] = pack_pbr(alb, 0.68 - 0.22 * seam_y - 0.18 * seam_x,
                                           np.full((size, size), 0.36), np.full((size, size), 0.32), 2.0)

    # 12. Bright Sunlit Structural Steel Grey-Blue
    br = rng.normal(0.0, 0.014, (size, 1)) + rng.normal(0.0, 0.008, (size, size))
    alb = np.stack([0.56 + br, 0.61 + br, 0.66 + br], axis=-1)
    mats["sunlit_steel"] = pack_pbr(alb, 0.55 + br * 2.0,
                                    np.full((size, size), 0.36), np.full((size, size), 0.45), 1.6)

    # 13. Warm Sunlit Red-Oxide Structural Steel
    alb = np.stack([0.74 + gr - 0.08 * seam_y, 0.32 + gr * 0.7 - 0.05 * seam_y, 0.24 + gr * 0.5], axis=-1)
    mats["sunlit_red_steel"] = pack_pbr(alb, 0.62 - 0.2 * seam_y + gr,
                                        np.full((size, size), 0.44), np.full((size, size), 0.35), 2.0)

    # 14. Bright Slip-Formed GMB Grain Silo Concrete
    lift = ((y % 64) < 2).astype(np.float32)
    vj = ((x % 128) < 2).astype(np.float32)
    sb = 0.86 + n1 - 0.05 * lift - 0.04 * vj
    alb = np.stack([sb * 1.02, sb * 1.00, sb * 0.94], axis=-1)
    mats["silo_concrete"] = pack_pbr(alb, 0.74 + n1 * 1.5 - 0.24 * lift - 0.20 * vj,
                                     np.clip(0.78 + n1, 0.65, 0.92), np.zeros((size, size)), 2.2)

    # 15. Bright Galvanized Roll-Up Shutter Steel
    slat = 0.5 + 0.5 * np.sin(y * (2.0 * math.pi / 16.0))
    groove = ((y % 16) < 2).astype(np.float32)
    gb = 0.68 + 0.10 * slat - 0.14 * groove + gr
    alb = np.stack([gb * 0.98, gb * 1.00, gb * 1.03], axis=-1)
    mats["rollup_shutter"] = pack_pbr(alb, 0.4 + 0.45 * slat - 0.30 * groove,
                                      np.full((size, size), 0.38), np.full((size, size), 0.48), 3.0)

    # 16. Warm Sunlit Mukwa / Timber Wood
    plank = (y % 64) < 3
    gw = 0.03 * np.sin(x * 0.08 + gr)
    alb = np.stack([
        np.where(plank, 0.42, 0.68 + gw),
        np.where(plank, 0.28, 0.48 + gw * 0.7),
        np.where(plank, 0.18, 0.30 + gw * 0.5),
    ], axis=-1)
    mats["sunlit_wood"] = pack_pbr(alb, np.where(plank, 0.25, 0.76 + gw * 2.0),
                                   np.full((size, size), 0.62), np.zeros((size, size)), 2.0)

    # 17. Bright Daylight Architectural Glass
    px = (x % 64) < 3
    py = (y % 128) < 4
    frame = px | py
    sky = 0.14 * (1.0 - (y % 128) / 128.0)
    alb = np.stack([
        np.where(frame, 0.34, 0.46 + sky * 0.6),
        np.where(frame, 0.36, 0.66 + sky * 0.7),
        np.where(frame, 0.39, 0.80 + sky * 0.8),
    ], axis=-1)
    mats["daylight_glass"] = pack_pbr(alb, np.where(frame, 0.88, 0.50),
                                      np.where(frame, 0.40, 0.10), np.where(frame, 0.55, 0.15), 1.8)

    # 18. Heritage Retail Green Metal (Kamfinsa)
    rg = 0.03 * np.sin(x * (2.0 * math.pi / 32.0))
    alb = np.stack([0.18 + rg + gr * 0.5, 0.46 + rg + gr * 0.5, 0.30 + rg + gr * 0.5], axis=-1)
    mats["retail_green"] = pack_pbr(alb, 0.58 + rg * 2.5,
                                    np.full((size, size), 0.38), np.full((size, size), 0.35), 1.8)

    # 19. Bright Hazard Stripe Steel
    diag = (((x + y) // 32) % 2).astype(np.float32)
    alb = np.stack([
        np.where(diag > 0.5, 0.94 + gr, 0.22 + gr),
        np.where(diag > 0.5, 0.76 + gr, 0.22 + gr),
        np.where(diag > 0.5, 0.12 + gr, 0.24 + gr),
    ], axis=-1)
    mats["hazard_stripe"] = pack_pbr(alb, 0.55 + gr * 2.0,
                                     np.full((size, size), 0.42), np.full((size, size), 0.30), 1.6)

    # 20. Shipping Container Blue Corrugated Steel
    rc = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 20.0))
    alb = np.stack([0.20 + 0.08 * rc + gr, 0.44 + 0.10 * rc + gr, 0.68 + 0.10 * rc + gr], axis=-1)
    mats["container_blue"] = pack_pbr(alb, 0.3 + 0.55 * rc,
                                      np.full((size, size), 0.42), np.full((size, size), 0.40), 2.8)

    # 21. Molten Furnace Hearth Glow (Workington Foundry interior)
    glow = 0.08 * np.sin(x * 0.08) * np.cos(y * 0.08)
    alb = np.stack([0.98 + glow * 0.2, 0.58 + glow, 0.16 + glow * 0.5], axis=-1)
    mats["furnace_glow"] = pack_pbr(alb, 0.5 + glow * 2.0,
                                    np.full((size, size), 0.25), np.zeros((size, size)), 1.2)

    # 22. Industrial Control Console Panel
    btn_g = ((x % 64) > 10) & ((x % 64) < 22) & ((y % 64) > 16) & ((y % 64) < 28)
    btn_r = ((x % 64) > 34) & ((x % 64) < 46) & ((y % 64) > 16) & ((y % 64) < 28)
    alb = np.stack([
        np.where(btn_r, 0.88, np.where(btn_g, 0.24, 0.58 + gr)),
        np.where(btn_r, 0.26, np.where(btn_g, 0.80, 0.62 + gr)),
        np.where(btn_r, 0.20, np.where(btn_g, 0.30, 0.66 + gr)),
    ], axis=-1)
    mats["control_panel"] = pack_pbr(alb, np.where(btn_g | btn_r, 0.78, 0.52),
                                     np.full((size, size), 0.40), np.full((size, size), 0.30), 1.6)

    # 23. Sunlit Jacaranda Foliage
    leaf = rng.normal(0.0, 0.06, (size, size))
    purple = (rng.random((size, size)) > 0.30).astype(np.float32)
    alb = np.stack([
        np.where(purple > 0.5, 0.58 + leaf, 0.32 + leaf * 0.5),
        np.where(purple > 0.5, 0.42 + leaf * 0.7, 0.52 + leaf * 0.6),
        np.where(purple > 0.5, 0.80 + leaf, 0.28 + leaf * 0.4),
    ], axis=-1)
    mats["sunlit_jacaranda"] = pack_pbr(alb, 0.5 + leaf * 2.2,
                                        np.full((size, size), 0.82), np.zeros((size, size)), 2.2)

    # 24. Signage Materials
    mats["kamfinsa_sign"] = make_crisp_sign_material(
        "KAMFINSA\nSHOPPING CENTRE", bg_rgb=(28, 78, 52), fg_rgb=(252, 232, 152), border_rgb=(232, 200, 108)
    )
    mats["shop_pharmacy_sign"] = make_crisp_sign_material(
        "KAMFINSA PHARMACY", bg_rgb=(26, 98, 72), fg_rgb=(248, 252, 248), border_rgb=(210, 240, 224)
    )
    mats["shop_cafe_sign"] = make_crisp_sign_material(
        "GREENDALE CAFE", bg_rgb=(112, 62, 34), fg_rgb=(252, 236, 198), border_rgb=(230, 192, 130)
    )
    mats["shop_market_sign"] = make_crisp_sign_material(
        "FRESH GROCERY", bg_rgb=(36, 86, 128), fg_rgb=(250, 244, 210), border_rgb=(220, 210, 160)
    )
    mats["shop_hardware_sign"] = make_crisp_sign_material(
        "ARCADE HARDWARE", bg_rgb=(128, 52, 34), fg_rgb=(252, 238, 196), border_rgb=(235, 196, 120)
    )
    mats["msasa_crane_sign"] = make_crisp_sign_material(
        "MSASA RAIL YARD\nSWL 40 TONNES", bg_rgb=(44, 48, 54), fg_rgb=(252, 210, 56), border_rgb=(252, 210, 56)
    )
    mats["southerton_silo_sign"] = make_crisp_sign_material(
        "GMB SOUTHERTON\nGRAIN SILO DEPOT", bg_rgb=(36, 62, 88), fg_rgb=(248, 246, 238), border_rgb=(228, 196, 104)
    )
    mats["workington_foundry_sign"] = make_crisp_sign_material(
        "WORKINGTON FOUNDRY\nHEAVY ENGINEERING", bg_rgb=(96, 40, 32), fg_rgb=(252, 234, 184), border_rgb=(228, 180, 96)
    )

    return mats


# =============================================================================
# Guaranteed Outward-Normal Geometry Helpers (Fixes harare_pbr_kit cylinder bug!)
# =============================================================================

def add_quad_oriented(b: ArchitecturalBuilder, mat: str, p0, p1, p2, p3, outward_ref, uv_scale: float = 0.25, stretch_uv: bool = False):
    """Add a quad guaranteed to face in the direction of `outward_ref`."""
    v0, v1, v3 = np.array(p0, float), np.array(p1, float), np.array(p3, float)
    n = np.cross(v1 - v0, v3 - v0)
    if np.dot(n, np.array(outward_ref, float)) < 0.0:
        b.add_quad(mat, p1, p0, p3, p2, uv_scale=uv_scale, stretch_uv=stretch_uv)
    else:
        b.add_quad(mat, p0, p1, p2, p3, uv_scale=uv_scale, stretch_uv=stretch_uv)


def add_tri_oriented(b: ArchitecturalBuilder, mat: str, p0, p1, p2, outward_ref, uv_scale: float = 0.25):
    v0, v1, v2 = np.array(p0, float), np.array(p1, float), np.array(p2, float)
    n = np.cross(v1 - v0, v2 - v0)
    if np.dot(n, np.array(outward_ref, float)) < 0.0:
        b.add_tri(mat, p0, p2, p1, uv_scale=uv_scale)
    else:
        b.add_tri(mat, p0, p1, p2, uv_scale=uv_scale)


def add_cyl_outward(b: ArchitecturalBuilder, mat: str, cx: float, y0: float, cz: float,
                    r_bot: float, r_top: float, height: float, segs: int = 16, uv_scale: float = 0.30,
                    cap_top: bool = True, cap_bot: bool = False):
    """Vertical cylinder with GUARANTEED outward-facing side normals and +Y top cap."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        am = 0.5 * (a0 + a1)
        out_dir = (math.cos(am), 0.0, math.sin(am))
        p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
        p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
        p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
        p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
        add_quad_oriented(b, mat, p0, p1, p2, p3, out_dir, uv_scale=uv_scale)
    if cap_top and r_top > 1e-4:
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            add_tri_oriented(b, mat, (cx, y1, cz),
                             (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1)),
                             (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0)),
                             (0.0, 1.0, 0.0), uv_scale=uv_scale)
    if cap_bot and r_bot > 1e-4:
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            add_tri_oriented(b, mat, (cx, y0, cz),
                             (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0)),
                             (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1)),
                             (0.0, -1.0, 0.0), uv_scale=uv_scale)


def add_ring_outward(b: ArchitecturalBuilder, mat: str, cx: float, y0: float, cz: float,
                     r_in: float, r_out: float, height: float, segs: int = 24, uv_scale: float = 0.35):
    """Hollow ring with GUARANTEED outward outer wall, inward inner wall, and +Y/-Y rims."""
    y1 = y0 + height
    for i in range(segs):
        a0 = 2.0 * math.pi * i / segs
        a1 = 2.0 * math.pi * (i + 1) / segs
        am = 0.5 * (a0 + a1)
        out_r = (math.cos(am), 0.0, math.sin(am))
        in_r = (-math.cos(am), 0.0, -math.sin(am))
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        add_quad_oriented(b, mat, (cx + r_out * c0, y0, cz + r_out * s0), (cx + r_out * c1, y0, cz + r_out * s1),
                          (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_out * c0, y1, cz + r_out * s0), out_r, uv_scale)
        add_quad_oriented(b, mat, (cx + r_in * c1, y0, cz + r_in * s1), (cx + r_in * c0, y0, cz + r_in * s0),
                          (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_in * c1, y1, cz + r_in * s1), in_r, uv_scale)
        add_quad_oriented(b, mat, (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_out * c0, y1, cz + r_out * s0),
                          (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_in * c1, y1, cz + r_in * s1), (0, 1, 0), uv_scale)
        add_quad_oriented(b, mat, (cx + r_in * c0, y0, cz + r_in * s0), (cx + r_in * c1, y0, cz + r_in * s1),
                          (cx + r_out * c1, y0, cz + r_out * s1), (cx + r_out * c0, y0, cz + r_out * s0), (0, -1, 0), uv_scale)


def add_beam(b: ArchitecturalBuilder, mat: str, p0, p1, w: float, h: float, uv_scale: float = 0.35):
    """Oriented rectangular prism beam with GUARANTEED outward normals on all 6 faces."""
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
    c0, c1, c2, c3 = c - s - t, c + s - t, c + s + t, c - s + t

    add_quad_oriented(b, mat, a0, c0, c1, a1, -up, uv_scale)
    add_quad_oriented(b, mat, a1, c1, c2, a2, side, uv_scale)
    add_quad_oriented(b, mat, a2, c2, c3, a3, up, uv_scale)
    add_quad_oriented(b, mat, a3, c3, c0, a0, -side, uv_scale)
    add_quad_oriented(b, mat, a3, a2, a1, a0, -u, uv_scale)
    add_quad_oriented(b, mat, c0, c1, c2, c3, u, uv_scale)


def add_pipe(b: ArchitecturalBuilder, mat: str, p0, p1, radius: float, segs: int = 10, uv_scale: float = 0.4, caps: bool = False):
    """Oriented cylinder pipe with GUARANTEED outward normals."""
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

    ring_a, ring_c = [], []
    for i in range(segs):
        ang = 2.0 * math.pi * i / segs
        off = (side * math.cos(ang) + up * math.sin(ang)) * radius
        ring_a.append(a + off)
        ring_c.append(c + off)
    for i in range(segs):
        ni = (i + 1) % segs
        am = 2.0 * math.pi * (i + 0.5) / segs
        out_dir = side * math.cos(am) + up * math.sin(am)
        add_quad_oriented(b, mat, ring_a[i], ring_a[ni], ring_c[ni], ring_c[i], out_dir, uv_scale)
    if caps:
        for i in range(segs):
            ni = (i + 1) % segs
            add_tri_oriented(b, mat, a, ring_a[i], ring_a[ni], -u, uv_scale)
            add_tri_oriented(b, mat, c, ring_c[i], ring_c[ni], u, uv_scale)


def add_caged_ladder(b: ArchitecturalBuilder, mat: str, cx: float, y0: float, y1: float, cz: float,
                     facing: str = "z+", cage_start: float = 2.4):
    w = 0.48
    dx, dz = {"z+": (0.0, 1.0), "z-": (0.0, -1.0), "x+": (1.0, 0.0), "x-": (-1.0, 0.0)}[facing]
    px, pz = -dz * (w * 0.5), dx * (w * 0.5)
    for s in (-1.0, 1.0):
        b.add_box(mat, cx + s * px, (y0 + y1) * 0.5, cz + s * pz, 0.055, y1 - y0, 0.055, 0.5)
    y = y0 + 0.30
    while y < y1 - 0.1:
        add_beam(b, mat, (cx - px, y, cz - pz), (cx + px, y, cz + pz), 0.036, 0.036, 0.6)
        y += 0.35
    cage_y0 = y0 + cage_start
    if y1 > cage_y0 + 0.5:
        hoop_r = 0.40
        hc_x, hc_z = cx + dx * hoop_r, cz + dz * hoop_r
        hy = cage_y0
        hoop_segs = 8
        while hy <= y1:
            for i in range(hoop_segs):
                a0 = math.pi * i / hoop_segs
                a1 = math.pi * (i + 1) / hoop_segs
                if facing == "z+":
                    q0 = (hc_x + hoop_r * math.cos(a0), hy, cz + hoop_r * math.sin(a0))
                    q1 = (hc_x + hoop_r * math.cos(a1), hy, cz + hoop_r * math.sin(a1))
                elif facing == "z-":
                    q0 = (hc_x + hoop_r * math.cos(a0), hy, cz - hoop_r * math.sin(a0))
                    q1 = (hc_x + hoop_r * math.cos(a1), hy, cz - hoop_r * math.sin(a1))
                elif facing == "x+":
                    q0 = (cx + hoop_r * math.sin(a0), hy, hc_z + hoop_r * math.cos(a0))
                    q1 = (cx + hoop_r * math.sin(a1), hy, hc_z + hoop_r * math.cos(a1))
                else:
                    q0 = (cx - hoop_r * math.sin(a0), hy, hc_z + hoop_r * math.cos(a0))
                    q1 = (cx - hoop_r * math.sin(a1), hy, hc_z + hoop_r * math.cos(a1))
                add_beam(b, mat, q0, q1, 0.032, 0.044, 0.6)
            hy += 1.25
        for ang in (math.pi * 0.25, math.pi * 0.5, math.pi * 0.75):
            if facing == "z+":
                sx, sz = hc_x + hoop_r * math.cos(ang), cz + hoop_r * math.sin(ang)
            elif facing == "z-":
                sx, sz = hc_x + hoop_r * math.cos(ang), cz - hoop_r * math.sin(ang)
            elif facing == "x+":
                sx, sz = cx + hoop_r * math.sin(ang), hc_z + hoop_r * math.cos(ang)
            else:
                sx, sz = cx - hoop_r * math.sin(ang), hc_z + hoop_r * math.cos(ang)
            b.add_box(mat, sx, (cage_y0 + y1) * 0.5, sz, 0.032, y1 - cage_y0, 0.032, 0.6)


def add_railing_run(b: ArchitecturalBuilder, mat: str, p0, p1, height: float = 1.08, post_step: float = 1.6):
    a = np.array(p0, dtype=float)
    c = np.array(p1, dtype=float)
    d = c - a
    length = np.linalg.norm(d)
    if length < 0.2:
        return
    add_beam(b, mat, a + [0, height, 0], c + [0, height, 0], 0.05, 0.05, 0.5)
    add_beam(b, mat, a + [0, height * 0.52, 0], c + [0, height * 0.52, 0], 0.038, 0.038, 0.5)
    add_beam(b, mat, a + [0, 0.07, 0], c + [0, 0.07, 0], 0.025, 0.14, 0.5)
    n_posts = max(2, int(round(length / post_step)) + 1)
    for i in range(n_posts):
        t = i / (n_posts - 1)
        pt = a + d * t
        add_beam(b, mat, pt, pt + [0, height, 0], 0.045, 0.045, 0.5)


def add_sign_panel(b: ArchitecturalBuilder, sign_mat: str, frame_mat: str, cx: float, cy: float, cz: float,
                   w: float, h: float, depth: float = 0.20, facing: str = "z+"):
    if facing == "z+":
        b.add_box(frame_mat, cx, cy, cz - depth * 0.5, w + 0.18, h + 0.18, depth, 0.5)
        add_quad_oriented(b, sign_mat, (cx - w * 0.5, cy - h * 0.5, cz + 0.01),
                          (cx + w * 0.5, cy - h * 0.5, cz + 0.01),
                          (cx + w * 0.5, cy + h * 0.5, cz + 0.01),
                          (cx - w * 0.5, cy + h * 0.5, cz + 0.01), (0, 0, 1), stretch_uv=True)
    elif facing == "z-":
        b.add_box(frame_mat, cx, cy, cz + depth * 0.5, w + 0.18, h + 0.18, depth, 0.5)
        add_quad_oriented(b, sign_mat, (cx + w * 0.5, cy - h * 0.5, cz - 0.01),
                          (cx - w * 0.5, cy - h * 0.5, cz - 0.01),
                          (cx - w * 0.5, cy + h * 0.5, cz - 0.01),
                          (cx + w * 0.5, cy + h * 0.5, cz - 0.01), (0, 0, -1), stretch_uv=True)


def add_sunlit_streetlamp(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, height: float = 5.0):
    add_cyl_outward(b, "sunlit_steel", cx, y0, cz, 0.20, 0.14, 0.85, 12)
    add_cyl_outward(b, "sunlit_steel", cx, y0 + 0.85, cz, 0.09, 0.065, height - 1.15, 12)
    b.add_box("sunlit_steel", cx, y0 + height - 0.25, cz, 1.10, 0.10, 0.10, 0.5)
    for ox in (-0.48, 0.48):
        add_cyl_outward(b, "daylight_glass", cx + ox, y0 + height - 0.18, cz, 0.14, 0.20, 0.36, 12)
        add_cyl_outward(b, "sunlit_steel", cx + ox, y0 + height + 0.18, cz, 0.22, 0.04, 0.16, 12)


def add_sunlit_jacaranda(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, scale: float = 0.90):
    add_cyl_outward(b, "sunlit_wood", cx, y0, cz, 0.26 * scale, 0.16 * scale, 2.7 * scale, 12)
    clusters = [
        (0.0, 3.5, 0.0, 2.1, 1.25),
        (-1.1, 3.1, 0.7, 1.45, 0.95),
        (1.2, 3.2, -0.6, 1.55, 1.05),
        (0.5, 3.3, 1.1, 1.35, 0.90),
        (-0.8, 3.4, -1.0, 1.40, 0.95),
        (0.0, 4.3, 0.0, 1.45, 0.85),
    ]
    for ox, oy, oz, rx, ry in clusters:
        add_cyl_outward(b, "sunlit_jacaranda", cx + ox * scale, y0 + (oy - ry * 0.5) * scale, cz + oz * scale,
                        rx * 0.85 * scale, rx * 0.60 * scale, ry * scale, 12, 0.4, cap_top=True, cap_bot=True)


def add_sunlit_bench(b: ArchitecturalBuilder, cx: float, y0: float, cz: float):
    b.add_box("sunlit_wood", cx, y0 + 0.46, cz, 2.0, 0.09, 0.62, 0.5)
    b.add_box("sunlit_wood", cx, y0 + 0.80, cz - 0.27, 2.0, 0.40, 0.08, 0.5)
    for ox in (-0.82, 0.82):
        b.add_box("sunlit_steel", cx + ox, y0 + 0.23, cz, 0.08, 0.46, 0.54, 0.5)


def add_sunlit_hvac(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, scale: float = 0.95):
    b.add_box("sunlit_steel", cx, y0 + 0.55 * scale, cz, 2.2 * scale, 1.1 * scale, 1.4 * scale, 0.5)
    b.add_box("sunlit_corrugated", cx, y0 + 1.15 * scale, cz, 1.9 * scale, 0.14 * scale, 1.15 * scale, 0.6)
    add_cyl_outward(b, "sunlit_steel", cx - 0.45 * scale, y0 + 1.15 * scale, cz, 0.36 * scale, 0.36 * scale, 0.24 * scale, 12)
    add_cyl_outward(b, "sunlit_steel", cx + 0.45 * scale, y0 + 1.15 * scale, cz, 0.36 * scale, 0.36 * scale, 0.24 * scale, 12)


def add_wall_with_open_doorway(b: ArchitecturalBuilder, ext_mat: str, int_mat: str,
                               x0: float, x1: float, y0: float, y1: float, z_center: float,
                               thickness: float, door_cx: float, door_w: float, door_h: float,
                               win_spec=None):
    """Build a true hollow-opening wall along X (at z_center) with an open doorway and optional flanking windows."""
    d_l = door_cx - door_w * 0.5
    d_r = door_cx + door_w * 0.5
    d_top = y0 + door_h
    ht = thickness * 0.5

    # Header lintel above doorway
    if y1 > d_top + 0.05:
        b.add_box(ext_mat, door_cx, (d_top + y1) * 0.5, z_center, door_w, y1 - d_top, thickness, 0.28)
    # Doorway jamb trim (clear open passage!)
    b.add_box("sunlit_steel", d_l - 0.05, y0 + door_h * 0.5, z_center, 0.10, door_h, thickness + 0.06, 0.5)
    b.add_box("sunlit_steel", d_r + 0.05, y0 + door_h * 0.5, z_center, 0.10, door_h, thickness + 0.06, 0.5)
    b.add_box("sunlit_steel", door_cx, d_top + 0.05, z_center, door_w + 0.20, 0.10, thickness + 0.06, 0.5)

    # Left & right wall segments flanking the doorway
    for seg_l, seg_r in ((x0, d_l - 0.10), (d_r + 0.10, x1)):
        sw = seg_r - seg_l
        if sw < 0.15:
            continue
        scx = (seg_l + seg_r) * 0.5
        if win_spec is not None and sw >= 1.5:
            wy0, wy1 = y0 + win_spec[0], y0 + win_spec[1]
            # Stall riser below window
            b.add_box(ext_mat, scx, (y0 + wy0) * 0.5, z_center, sw, wy0 - y0, thickness, 0.28)
            # Wall above window
            if y1 > wy1 + 0.05:
                b.add_box(ext_mat, scx, (wy1 + y1) * 0.5, z_center, sw, y1 - wy1, thickness, 0.28)
            # Side piers of window
            pw = 0.26
            b.add_box(ext_mat, seg_l + pw * 0.5, (wy0 + wy1) * 0.5, z_center, pw, wy1 - wy0, thickness, 0.28)
            b.add_box(ext_mat, seg_r - pw * 0.5, (wy0 + wy1) * 0.5, z_center, pw, wy1 - wy0, thickness, 0.28)
            # Glazing + mullions
            gw = sw - 2 * pw
            b.add_box("daylight_glass", scx, (wy0 + wy1) * 0.5, z_center, gw, wy1 - wy0 - 0.10, 0.06, 0.35)
            b.add_box("sunlit_steel", scx, wy0 + 0.04, z_center, gw + 0.06, 0.08, thickness + 0.04, 0.5)
            b.add_box("sunlit_steel", scx, wy1 - 0.04, z_center, gw + 0.06, 0.08, thickness + 0.04, 0.5)
            b.add_box("sunlit_steel", scx, (wy0 + wy1) * 0.5, z_center, 0.07, wy1 - wy0, 0.12, 0.5)
        else:
            b.add_box(ext_mat, scx, (y0 + y1) * 0.5, z_center, sw, y1 - y0, thickness, 0.28)


# =============================================================================
# 1. Kamfinsa Shopping Centre Arcade (Walkable Colonnade + 4 Enterable Rooms)
# =============================================================================

def build_kamfinsa_arcade(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "sunlit_concrete", "sunlit_tarmac", "sunlit_paving", "sunlit_brick",
        "cream_stucco", "interior_tile", "interior_wall", "sunlit_corrugated",
        "sunlit_steel", "sunlit_wood", "daylight_glass", "retail_green",
        "sunlit_jacaranda", "kamfinsa_sign", "shop_pharmacy_sign",
        "shop_cafe_sign", "shop_market_sign", "shop_hardware_sign",
    ):
        b.register_custom_material(k, custom_mats[k])

    # 1:1 Scale: 36m wide (4 bays x 8.5m = 34m + side walls), Z: -6.5..+9.5
    n_rooms = 4
    room_w = 8.5
    total_w = n_rooms * room_w  # 34.0 m
    x_left = -total_w * 0.5     # -17.0 m
    z_back = -6.5
    z_store = 2.0               # Front wall of the 4 enterable rooms (8.5m x 8.5m each)
    z_pier = 5.0                # Open colonnade pier line (3.0m wide covered colonnade walkway!)
    y_floor = 0.16              # Walkable floor height
    y_g_top = 4.10              # Ground ceiling (3.94m clear height)
    y_u_top = 7.90              # Upper story height

    # Sunlit paved walkway promenade + bright concrete curb (NO black ground pad!)
    b.add_box("sunlit_paving", 0.0, 0.08, 4.8, 40.0, 0.16, 10.6, 0.25)
    b.add_box("sunlit_concrete", 0.0, 0.08, 10.2, 40.2, 0.16, 0.35, 0.35)
    # Gentle entry step aprons from street level
    for sx in (-12.0, 0.0, 12.0):
        b.add_box("sunlit_concrete", sx, 0.05, 10.6, 4.4, 0.10, 0.65, 0.35)
    # Rear concrete service apron
    b.add_box("sunlit_concrete", 0.0, 0.08, -7.8, 38.0, 0.16, 3.0, 0.22)

    # Bright ceramic tiled walkable floor slab spanning all 4 hollow rooms
    b.add_box("interior_tile", 0.0, 0.08, (z_back + z_store) * 0.5, total_w + 0.6, 0.16, z_store - z_back + 0.3, 0.35)

    # Rear wall split at y_cut=3.50 so cutaway interior view displays full room perimeter cleanly
    y_cut = 3.50
    for wy0, wy1 in ((y_floor, y_cut), (y_cut, y_g_top)):
        b.add_box("sunlit_brick", 0.0, (wy0 + wy1) * 0.5, z_back - 0.15, total_w + 0.8, wy1 - wy0, 0.30, 0.26)
        b.add_box("interior_wall", 0.0, (wy0 + wy1) * 0.5, z_back + 0.06, total_w + 0.2, wy1 - wy0, 0.12, 0.24)

    # 5 Dividing walls creating 4 truly HOLLOW enterable ground-floor rooms
    for i in range(n_rooms + 1):
        wx = x_left + i * room_w
        for wy0, wy1 in ((y_floor, y_cut), (y_cut, y_g_top)):
            if i in (0, n_rooms):
                sgn = 1.0 if i == n_rooms else -1.0
                b.add_box("sunlit_brick", wx + sgn * 0.16, (wy0 + wy1) * 0.5, (z_back + z_store) * 0.5,
                          0.32, wy1 - wy0, z_store - z_back + 0.2, 0.26)
                b.add_box("interior_wall", wx - sgn * 0.04, (wy0 + wy1) * 0.5, (z_back + z_store) * 0.5,
                          0.10, wy1 - wy0, z_store - z_back, 0.24)
            else:
                b.add_box("interior_wall", wx, (wy0 + wy1) * 0.5, (z_back + z_store) * 0.5,
                          0.26, wy1 - wy0, z_store - z_back, 0.24)
    # Recessed awning downlights & walkway drainage grates for architectural richness
    for i in range(n_rooms):
        rcx = x_left + (i + 0.5) * room_w
        for lx in (-2.6, 0.0, 2.6):
            add_cyl_outward(b, "sunlit_steel", rcx + lx, y_g_top - 0.06, 6.1, 0.16, 0.16, 0.06, 12)
            add_cyl_outward(b, "daylight_glass", rcx + lx, y_g_top - 0.08, 6.1, 0.12, 0.12, 0.04, 12)
        # Decorative colonnade wall sconce lanterns on front storefront piers
        add_cyl_outward(b, "daylight_glass", rcx - 1.55, 2.55, z_store + 0.24, 0.10, 0.12, 0.28, 10)
        add_cyl_outward(b, "daylight_glass", rcx + 1.55, 2.55, z_store + 0.24, 0.10, 0.12, 0.28, 10)
    for gx in range(-18, 19, 2):
        b.add_box("sunlit_steel", float(gx), 0.165, 7.65, 1.75, 0.03, 0.28, 0.5)
        for sx in (-0.6, -0.3, 0.0, 0.3, 0.6):
            b.add_box("sunlit_concrete", float(gx) + sx, 0.175, 7.65, 0.05, 0.02, 0.22, 0.6)

    # 4 Enterable Shop Fronts (each with a TRUE 2.4m wide x 2.6m tall OPEN doorway + flanking windows + interior fixtures)
    shop_signs = ["shop_pharmacy_sign", "shop_cafe_sign", "shop_market_sign", "shop_hardware_sign"]
    for i in range(n_rooms):
        rx0 = x_left + i * room_w + 0.14
        rx1 = x_left + (i + 1) * room_w - 0.14
        rcx = (rx0 + rx1) * 0.5

        # Front wall with 2.4m OPEN doorway & flanking daylight storefront windows
        add_wall_with_open_doorway(
            b, "sunlit_brick", "interior_wall",
            rx0, rx1, y_floor, y_g_top, z_store, 0.30,
            door_cx=rcx, door_w=2.40, door_h=2.60, win_spec=(0.65, 2.75),
        )
        # Shop sign above open doorway
        add_sign_panel(b, shop_signs[i], "sunlit_steel", rcx, y_g_top - 0.52, z_store + 0.22, 4.6, 0.68, 0.14, "z+")

        # Interior ceiling coffers & suspended light fixtures
        for lz in (-4.4, -1.6):
            b.add_box("sunlit_steel", rcx, y_g_top - 0.18, lz, 2.6, 0.08, 0.28, 0.5)
            b.add_box("daylight_glass", rcx, y_g_top - 0.24, lz, 2.4, 0.05, 0.22, 0.5)

        # Unique, rich walkable interior furnishings in each of the 4 rooms
        if i == 0:
            # Room 1: Kamfinsa Pharmacy (L-shaped dispensary counter + 3 wall shelving bays + waiting bench)
            b.add_box("sunlit_wood", rcx - 0.6, y_floor + 0.52, -4.0, 4.6, 1.04, 0.78, 0.4)
            b.add_box("sunlit_concrete", rcx - 0.6, y_floor + 1.07, -4.0, 4.75, 0.08, 0.88, 0.4)
            b.add_box("sunlit_wood", rcx - 2.6, y_floor + 0.52, -2.6, 0.78, 1.04, 2.2, 0.4)
            b.add_box("sunlit_concrete", rcx - 2.6, y_floor + 1.07, -2.6, 0.88, 0.08, 2.3, 0.4)
            for sx in (-2.4, 0.0, 2.4):
                b.add_box("sunlit_wood", rcx + sx, y_floor + 1.35, z_back + 0.42, 2.0, 2.50, 0.45, 0.4)
                for sy in (0.7, 1.25, 1.8, 2.3):
                    b.add_box("interior_wall", rcx + sx, y_floor + sy, z_back + 0.58, 1.85, 0.06, 0.36, 0.5)
            add_sunlit_bench(b, rcx + 2.4, y_floor, -0.4)
        elif i == 1:
            # Room 2: Greendale Café (espresso service counter + glass pastry case + 3 café tables with chairs)
            b.add_box("sunlit_wood", rcx, y_floor + 0.52, -4.3, 5.6, 1.04, 0.85, 0.4)
            b.add_box("sunlit_concrete", rcx, y_floor + 1.07, -4.3, 5.75, 0.08, 0.94, 0.4)
            # Glass pastry display case
            b.add_box("daylight_glass", rcx + 1.4, y_floor + 1.45, -4.2, 1.8, 0.68, 0.62, 0.4)
            b.add_box("sunlit_steel", rcx - 1.5, y_floor + 1.42, -4.35, 0.85, 0.62, 0.52, 0.5)
            # 3 Café tables with chairs
            for tx, tz in ((rcx - 2.3, -1.6), (rcx + 2.3, -1.6), (rcx + 2.3, 0.4)):
                add_cyl_outward(b, "sunlit_steel", tx, y_floor, tz, 0.28, 0.06, 0.74, 12)
                add_cyl_outward(b, "sunlit_wood", tx, y_floor + 0.74, tz, 0.55, 0.55, 0.06, 14)
                for cx_o in (-0.85, 0.85):
                    b.add_box("sunlit_wood", tx + cx_o, y_floor + 0.44, tz, 0.42, 0.06, 0.42, 0.5)
                    b.add_box("sunlit_steel", tx + cx_o, y_floor + 0.22, tz, 0.36, 0.44, 0.36, 0.5)
        elif i == 2:
            # Room 3: Fresh Grocery (checkout counter + 2 double-sided gondola display aisles + rear cooler)
            b.add_box("retail_green", rcx - 2.3, y_floor + 0.50, 0.2, 2.2, 1.00, 0.75, 0.4)
            b.add_box("sunlit_concrete", rcx - 2.3, y_floor + 1.03, 0.2, 2.3, 0.06, 0.82, 0.4)
            for gx in (rcx - 1.6, rcx + 1.6):
                b.add_box("interior_wall", gx, y_floor + 0.95, -2.5, 0.14, 1.85, 3.6, 0.45)
                for sy in (0.45, 0.95, 1.45, 1.85):
                    b.add_box("sunlit_wood", gx, y_floor + sy, -2.5, 0.92, 0.06, 3.5, 0.45)
            b.add_box("sunlit_steel", rcx, y_floor + 1.15, z_back + 0.55, 5.6, 2.20, 0.75, 0.4)
            b.add_box("daylight_glass", rcx, y_floor + 1.25, z_back + 0.94, 5.2, 1.75, 0.06, 0.4)
        else:
            # Room 4: Arcade Hardware / Bookshop (sales counter + display racks + central tool/book table)
            b.add_box("sunlit_wood", rcx + 0.8, y_floor + 0.52, -4.2, 4.8, 1.04, 0.82, 0.4)
            b.add_box("sunlit_concrete", rcx + 0.8, y_floor + 1.07, -4.2, 4.9, 0.08, 0.90, 0.4)
            for side_z in (-2.4, -0.2):
                b.add_box("sunlit_wood", rcx - 3.6, y_floor + 1.25, side_z, 0.55, 2.40, 1.9, 0.4)
                b.add_box("sunlit_wood", rcx + 3.6, y_floor + 1.25, side_z, 0.55, 2.40, 1.9, 0.4)
            b.add_box("sunlit_wood", rcx, y_floor + 0.46, -1.4, 2.4, 0.92, 1.2, 0.4)
            b.add_box("sunlit_concrete", rcx, y_floor + 0.95, -1.4, 2.5, 0.06, 1.3, 0.4)

    # Open Colonnade Brick Piers along Z = +5.0 (5 piers framing wide open shaded arcade walkway!)
    for i in range(n_rooms + 1):
        px = x_left + i * room_w
        b.add_box("sunlit_concrete", px, y_floor + 0.40, z_pier, 0.92, 0.80, 0.92, 0.35)
        b.add_box("sunlit_brick", px, y_floor + 2.35, z_pier, 0.76, 3.10, 0.76, 0.30)
        for qy in (1.45, 2.15, 2.85, 3.55):
            b.add_box("sunlit_brick", px, qy, z_pier, 0.84, 0.15, 0.84, 0.35)
        b.add_box("sunlit_concrete", px, y_g_top - 0.14, z_pier, 0.96, 0.26, 0.96, 0.35)
        # Overhead tie-beam connecting pier back to storefront wall (open colonnade underneath!)
        b.add_box("sunlit_concrete", px, y_g_top - 0.16, (z_store + z_pier) * 0.5, 0.42, 0.36, z_pier - z_store, 0.30)
        # Rainwater downpipe
        add_cyl_outward(b, "sunlit_steel", px + 0.42, y_floor, z_pier - 0.22, 0.06, 0.06, y_g_top - y_floor, 10)

    # Cantilevered Concrete Arcade Awning (covers colonnade from Z = 2.0 to Z = 7.4)
    z_can_front = 7.4
    z_can_mid = (z_store + z_can_front) * 0.5
    b.add_box("sunlit_concrete", 0.0, y_g_top + 0.14, z_can_mid, total_w + 1.8, 0.30, z_can_front - z_store, 0.24)
    b.add_box("retail_green", 0.0, y_g_top + 0.28, z_can_front + 0.08, total_w + 1.9, 0.64, 0.16, 0.35)
    b.add_box("sunlit_steel", 0.0, y_g_top + 0.62, z_can_front + 0.08, total_w + 1.96, 0.08, 0.20, 0.45)
    for i in range(n_rooms + 1):
        rx = x_left + i * room_w
        b.add_box("sunlit_concrete", rx, y_g_top - 0.12, z_pier + 1.1, 0.34, 0.28, 2.3, 0.30)
        add_beam(b, "sunlit_concrete", (rx, y_g_top - 0.50, z_pier + 0.25), (rx, y_g_top - 0.10, z_can_front - 0.25), 0.26, 0.20, 0.3)

    # Second Floor Slab + Upper Story Office/Clinic Facade (y = 4.10..7.90)
    b.add_box("sunlit_concrete", 0.0, y_g_top + 0.15, (z_back + z_store) * 0.5, total_w + 0.8, 0.30, z_store - z_back + 0.4, 0.22)
    b.add_box("sunlit_concrete", 0.0, y_u_top + 0.14, (z_back + z_store) * 0.5, total_w + 0.8, 0.28, z_store - z_back + 0.4, 0.22)
    # Upper perimeter walls (hollow shell)
    b.add_box("cream_stucco", 0.0, (y_g_top + 0.30 + y_u_top) * 0.5, z_back, total_w + 0.6, y_u_top - y_g_top - 0.30, 0.38, 0.22)
    b.add_box("cream_stucco", 0.0, (y_g_top + 0.30 + y_u_top) * 0.5, z_store, total_w + 0.6, y_u_top - y_g_top - 0.30, 0.38, 0.22)
    for sx in (x_left - 0.12, -x_left + 0.12):
        b.add_box("cream_stucco", sx, (y_g_top + 0.30 + y_u_top) * 0.5, (z_back + z_store) * 0.5, 0.38, y_u_top - y_g_top - 0.30, z_store - z_back, 0.22)

    # Upper story brick piers, 8 recessed 3-pane windows, Juliet balconies & brise-soleil fins
    for i in range(n_rooms + 1):
        px = x_left + i * room_w
        b.add_box("sunlit_brick", px, (y_g_top + y_u_top) * 0.5, z_store + 0.14, 0.72, y_u_top - y_g_top, 0.42, 0.30)
    for i in range(n_rooms * 2):
        wx = x_left + (i + 0.5) * (room_w * 0.5)
        b.add_box("sunlit_concrete", wx, y_g_top + 1.05, z_store + 0.24, 3.25, 0.16, 0.38, 0.35)
        b.add_box("sunlit_concrete", wx, y_g_top + 2.95, z_store + 0.28, 3.35, 0.16, 0.48, 0.35)
        b.add_box("daylight_glass", wx, y_g_top + 2.00, z_store + 0.18, 3.05, 1.78, 0.08, 0.35)
        for mx in (-1.52, -0.50, 0.50, 1.52):
            b.add_box("sunlit_steel", wx + mx, y_g_top + 2.00, z_store + 0.22, 0.08, 1.82, 0.12, 0.5)
        # Juliet guardrail
        b.add_box("sunlit_steel", wx, y_g_top + 1.82, z_store + 0.42, 3.15, 0.05, 0.05, 0.5)
        for bal_i in range(8):
            bx_bal = wx - 1.40 + bal_i * 0.40
            b.add_box("sunlit_steel", bx_bal, y_g_top + 1.46, z_store + 0.42, 0.035, 0.70, 0.035, 0.6)
        # Vertical Harare brise-soleil fins
        if i % 2 == 0:
            for fx in (-1.2, -0.8, 0.8, 1.2):
                b.add_box("cream_stucco", wx + fx, y_g_top + 2.00, z_store + 0.36, 0.08, 1.84, 0.32, 0.35)

    # Stepped Parapet, Dentil Cornice, Central KAMFINSA Pediment & Pitched Roof
    y_par = y_u_top + 0.28
    b.add_box("cream_stucco", 0.0, y_par + 0.52, z_store + 0.06, total_w + 0.9, 1.04, 0.38, 0.24)
    b.add_box("sunlit_brick", 0.0, y_par + 1.10, z_store + 0.06, total_w + 1.05, 0.18, 0.48, 0.32)
    for dx in range(-16, 17):
        b.add_box("sunlit_brick", float(dx), y_par + 0.90, z_store + 0.28, 0.34, 0.15, 0.15, 0.4)
    b.add_box("sunlit_brick", 0.0, y_par + 1.15, z_store + 0.14, 10.6, 2.30, 0.56, 0.28)
    b.add_box("cream_stucco", 0.0, y_par + 1.22, z_store + 0.26, 9.6, 1.88, 0.38, 0.25)
    b.add_box("sunlit_concrete", 0.0, y_par + 2.38, z_store + 0.18, 11.2, 0.22, 0.72, 0.35)
    add_sign_panel(b, "kamfinsa_sign", "sunlit_steel", 0.0, y_par + 1.22, z_store + 0.50, 8.2, 1.55, 0.20, "z+")
    add_sign_panel(b, "kamfinsa_sign", "sunlit_steel", 0.0, y_g_top + 0.84, z_can_front + 0.20, 6.4, 1.15, 0.18, "z+")

    # Pitched sunlit galvanized roof + 4 HVAC units
    add_quad_oriented(b, "sunlit_corrugated", (x_left, y_par + 0.15, z_store - 0.1), (-x_left, y_par + 0.15, z_store - 0.1),
                      (-x_left, y_par + 1.35, -2.2), (x_left, y_par + 1.35, -2.2), (0, 1, 0.3), 0.25)
    add_quad_oriented(b, "sunlit_corrugated", (-x_left, y_par + 0.15, z_back + 0.1), (x_left, y_par + 0.15, z_back + 0.1),
                      (x_left, y_par + 1.35, -2.2), (-x_left, y_par + 1.35, -2.2), (0, 1, -0.3), 0.25)
    for hx in (-12.5, -4.5, 4.5, 12.5):
        add_sunlit_hvac(b, hx, y_par + 0.18, -4.2, scale=0.90)

    # Promenade furniture: benches, streetlamps, Jacaranda planters & bollards
    for bx in (-13.5, -5.5, 5.5, 13.5):
        add_sunlit_bench(b, bx, 0.16, 8.2)
    for lx in (-16.5, -8.25, 0.0, 8.25, 16.5):
        add_sunlit_streetlamp(b, lx, 0.16, 9.4, height=4.8)
    for tx, tz in ((-18.6, 8.6), (18.6, 8.6), (-18.6, 3.2), (18.6, 3.2)):
        b.add_box("sunlit_brick", tx, 0.44, tz, 2.0, 0.56, 2.0, 0.35)
        b.add_box("sunlit_concrete", tx, 0.74, tz, 2.15, 0.08, 2.15, 0.40)
        add_sunlit_jacaranda(b, tx, 0.62, tz, scale=0.86)
    bol_xs = [float(x) for x in range(-18, 19, 2) if abs(x) not in (0, 12)]
    for bi, bol_x in enumerate(bol_xs):
        add_cyl_outward(b, "sunlit_steel", bol_x, 0.16, 9.9, 0.085, 0.085, 0.78, 12)
        add_cyl_outward(b, "retail_green", bol_x, 0.88, 9.9, 0.095, 0.095, 0.09, 12)
        if bi + 1 < len(bol_xs) and abs(bol_xs[bi + 1] - bol_x) <= 2.1:
            nx = bol_xs[bi + 1]
            add_pipe(b, "sunlit_steel", (bol_x, 0.82, 9.9), ((bol_x + nx) * 0.5, 0.64, 9.9), 0.022, 8)
            add_pipe(b, "sunlit_steel", ((bol_x + nx) * 0.5, 0.64, 9.9), (nx, 0.82, 9.9), 0.022, 8)
    for bin_x in (-15.0, -4.0, 4.0, 15.0):
        add_cyl_outward(b, "retail_green", bin_x, 0.16, 7.1, 0.25, 0.27, 0.84, 14)
        add_cyl_outward(b, "sunlit_steel", bin_x, 1.00, 7.1, 0.29, 0.20, 0.14, 14)

    return b


# =============================================================================
# 2. Workington Heavy Industrial Foundry Hall (Hollow Walkable Interior + Furnace + Foreman Office + Mezzanine)
# =============================================================================

def build_workington_foundry_hall(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "sunlit_concrete", "sunlit_tarmac", "foundry_brick", "sunlit_corrugated",
        "interior_concrete", "interior_wall", "interior_tile", "sunlit_steel",
        "sunlit_red_steel", "safety_yellow_steel", "hazard_stripe", "rollup_shutter",
        "daylight_glass", "sunlit_wood", "furnace_glow", "workington_foundry_sign",
    ):
        b.register_custom_material(k, custom_mats[k])

    # Sunlit yard apron (NO black pad!)
    b.add_box("sunlit_tarmac", 1.5, 0.06, 0.5, 50.0, 0.12, 30.0, 0.14)

    n_bays = 5
    bay_w = 7.2
    hall_w = n_bays * bay_w  # 36.0 m (X: -18..+18)
    x_left = -hall_w * 0.5
    z_back, z_front = -10.5, 9.5  # 20.0 m deep
    hall_d = z_front - z_back
    z_mid = (z_back + z_front) * 0.5

    y_floor = 0.16
    y_brick_top = 5.4
    y_eave = 9.2
    saw_peak = 12.6

    # Walkable troweled concrete factory floor slab (flush with drive-in apron)
    b.add_box("interior_concrete", 0.0, 0.08, z_mid, hall_w + 0.6, 0.16, hall_d + 0.6, 0.20)
    b.add_box("sunlit_concrete", 0.0, 0.08, z_front + 2.4, hall_w + 2.0, 0.16, 4.4, 0.22)
    # Yellow painted interior safety walkway border lines on factory floor
    b.add_box("safety_yellow_steel", 0.0, y_floor + 0.01, 4.8, 33.0, 0.02, 0.18, 0.5)
    b.add_box("safety_yellow_steel", 0.0, y_floor + 0.01, 2.2, 33.0, 0.02, 0.18, 0.5)

    # Back, West & East hollow perimeter walls (weathered brick lower + galvanized corrugated upper)
    wall_t = 0.44
    b.add_box("foundry_brick", 0.0, (y_floor + y_brick_top) * 0.5, z_back, hall_w, y_brick_top - y_floor, wall_t, 0.24)
    b.add_box("sunlit_concrete", 0.0, y_brick_top + 0.14, z_back, hall_w + 0.3, 0.28, wall_t + 0.14, 0.30)
    b.add_box("sunlit_corrugated", 0.0, (y_brick_top + 0.28 + y_eave) * 0.5, z_back, hall_w, y_eave - y_brick_top - 0.28, 0.30, 0.26)

    for sx, sgn in ((x_left, -1.0), (-x_left, 1.0)):
        b.add_box("foundry_brick", sx, (y_floor + y_brick_top) * 0.5, z_mid, wall_t, y_brick_top - y_floor, hall_d, 0.24)
        b.add_box("sunlit_concrete", sx, y_brick_top + 0.14, z_mid, wall_t + 0.14, 0.28, hall_d + 0.3, 0.30)
        b.add_box("sunlit_corrugated", sx, (y_brick_top + 0.28 + y_eave) * 0.5, z_mid, 0.30, y_eave - y_brick_top - 0.28, hall_d, 0.26)

    # Front Wall with TWO WIDE OPEN 4.5m x 4.4m Roller-Shutter Bay Doors (walkable straight inside!)
    # Bay centers at X = -7.2 and X = +3.6, plus closed service bay on far right (X = +13.5)
    open_bays = (-7.2, 3.6)
    door_w, door_h = 4.50, 4.40
    # Upper corrugated front wall above y_brick_top
    b.add_box("sunlit_concrete", 0.0, y_brick_top + 0.14, z_front, hall_w + 0.3, 0.28, wall_t + 0.14, 0.30)
    b.add_box("sunlit_corrugated", 0.0, (y_brick_top + 0.28 + y_eave) * 0.5, z_front, hall_w, y_eave - y_brick_top - 0.28, 0.30, 0.26)

    # Build lower front brick wall segments cleanly around the two 4.5m open bay doors
    front_segs = [
        (x_left, open_bays[0] - door_w * 0.5),
        (open_bays[0] + door_w * 0.5, open_bays[1] - door_w * 0.5),
        (open_bays[1] + door_w * 0.5, -x_left),
    ]
    for s0, s1 in front_segs:
        b.add_box("foundry_brick", (s0 + s1) * 0.5, (y_floor + y_brick_top) * 0.5, z_front, s1 - s0, y_brick_top - y_floor, wall_t, 0.24)
    for bx in open_bays:
        # Lintel wall above 4.4m open bay doorway
        b.add_box("foundry_brick", bx, (y_floor + door_h + y_brick_top) * 0.5, z_front, door_w, y_brick_top - (y_floor + door_h), wall_t, 0.24)
        # Heavy steel jamb frames & overhead rolled-up shutter coil (completely OPEN below 4.4m!)
        b.add_box("sunlit_red_steel", bx - door_w * 0.5 - 0.10, y_floor + door_h * 0.5, z_front, 0.20, door_h, wall_t + 0.16, 0.4)
        b.add_box("sunlit_red_steel", bx + door_w * 0.5 + 0.10, y_floor + door_h * 0.5, z_front, 0.20, door_h, wall_t + 0.16, 0.4)
        b.add_box("sunlit_red_steel", bx, y_floor + door_h + 0.10, z_front, door_w + 0.40, 0.20, wall_t + 0.16, 0.4)
        # Rolled-up shutter coil visible above the open doorway
        b.add_box("rollup_shutter", bx, y_floor + door_h - 0.22, z_front - 0.05, door_w - 0.10, 0.42, 0.36, 0.45)
        add_cyl_outward(b, "hazard_stripe", bx - door_w * 0.5 - 0.35, y_floor, z_front + 0.55, 0.12, 0.12, 1.10, 10)
        add_cyl_outward(b, "hazard_stripe", bx + door_w * 0.5 + 0.35, y_floor, z_front + 0.55, 0.12, 0.12, 1.10, 10)

    # Closed roll-up bay on far east front wall (X = +13.2) for visual contrast
    b.add_box("rollup_shutter", 13.2, y_floor + 2.0, z_front + 0.26, 3.8, 3.9, 0.10, 0.42)
    b.add_box("sunlit_red_steel", 13.2, y_floor + 4.02, z_front + 0.34, 4.1, 0.36, 0.36, 0.45)

    # Interior Structural Steel H-Columns + Overhead Gantry Bridge Crane inside Hall (y = 7.2 m)
    for i in range(n_bays + 1):
        px = x_left + i * bay_w
        for pz in (z_back + 0.45, z_front - 0.45):
            b.add_box("sunlit_red_steel", px, (y_floor + y_eave) * 0.5, pz, 0.34, y_eave - y_floor, 0.34, 0.35)
            # Crane runway corbel bracket at y = 6.9
            b.add_box("sunlit_red_steel", px, 6.85, pz + (0.45 if pz < 0 else -0.45), 0.32, 0.45, 0.72, 0.4)
        # Exterior brick pilaster
        for pz in (z_back - 0.20, z_front + 0.20):
            b.add_box("foundry_brick", px, (y_floor + y_brick_top) * 0.5, pz, 0.78, y_brick_top - y_floor, 0.42, 0.28)
            add_cyl_outward(b, "sunlit_steel", px + 0.46, y_floor, pz, 0.07, 0.07, y_eave - y_floor, 10)

    # Longitudinal overhead crane rails running the full 36 m interior length at y = 7.15
    for rz in (z_back + 0.95, z_front - 0.95):
        b.add_box("sunlit_red_steel", 0.0, 7.18, rz, hall_w - 0.6, 0.48, 0.26, 0.35)
        b.add_box("sunlit_steel", 0.0, 7.46, rz, hall_w - 0.6, 0.10, 0.12, 0.45)
    # Interior Overhead Yellow Steel Gantry Beam (at X = -2.0, spanning Z = -9.5..+8.5)
    gx = -2.0
    for gx_o in (-0.55, 0.55):
        b.add_box("safety_yellow_steel", gx + gx_o, 7.82, z_mid, 0.32, 0.76, hall_d - 1.6, 0.30)
    b.add_box("sunlit_red_steel", gx, 7.82, z_back + 1.0, 1.55, 0.65, 0.55, 0.4)
    b.add_box("sunlit_red_steel", gx, 7.82, z_front - 1.0, 1.55, 0.65, 0.55, 0.4)
    # Interior hoist trolley + cables + ladle hook hanging at Z = 0.0
    b.add_box("sunlit_steel", gx, 8.28, 0.0, 1.45, 0.42, 1.55, 0.4)
    add_pipe(b, "sunlit_steel", (gx - 0.2, 8.1, -0.2), (gx - 0.2, 4.4, -0.2), 0.03, 8)
    add_pipe(b, "sunlit_steel", (gx + 0.2, 8.1, 0.2), (gx + 0.2, 4.4, 0.2), 0.03, 8)
    b.add_box("hazard_stripe", gx, 4.25, 0.0, 0.62, 0.55, 0.42, 0.5)
    add_cyl_outward(b, "sunlit_steel", gx, 3.65, 0.0, 0.12, 0.10, 0.35, 10)

    # INTERIOR FOUNDRY FURNACE BAY (West-Rear: X = -15.5..-8.5, Z = -9.5..-3.5)
    fx, fz = -12.8, -6.5
    # Raised refractory brick furnace plinth
    b.add_box("sunlit_concrete", fx, y_floor + 0.22, fz, 5.8, 0.44, 5.2, 0.28)
    # Cylindrical smelting cupola furnace shell + brick base
    add_cyl_outward(b, "foundry_brick", fx, y_floor + 0.44, fz, 1.85, 1.75, 2.2, 20)
    add_cyl_outward(b, "sunlit_steel", fx, y_floor + 2.64, fz, 1.55, 1.45, 3.6, 20)
    add_ring_outward(b, "sunlit_red_steel", fx, y_floor + 2.60, fz, 1.50, 1.72, 0.24, 20)
    add_ring_outward(b, "sunlit_red_steel", fx, y_floor + 4.80, fz, 1.42, 1.62, 0.24, 20)
    # Glowing molten furnace hearth opening facing +Z
    b.add_box("sunlit_red_steel", fx, y_floor + 1.35, fz + 1.80, 1.45, 1.25, 0.24, 0.45)
    b.add_box("furnace_glow", fx, y_floor + 1.30, fz + 1.93, 1.10, 0.95, 0.08, 0.5)
    # Conical overhead fume hood + exhaust flue pipe rising to roof
    add_cyl_outward(b, "sunlit_steel", fx, y_floor + 6.24, fz, 2.10, 0.65, 1.45, 18)
    add_cyl_outward(b, "sunlit_steel", fx, y_floor + 7.69, fz, 0.58, 0.58, 2.8, 16)
    # Molten pouring ladle + steel ingot casting bed beside furnace
    add_cyl_outward(b, "sunlit_red_steel", fx + 3.8, y_floor + 0.35, fz + 1.2, 0.72, 0.86, 1.25, 16)
    add_cyl_outward(b, "furnace_glow", fx + 3.8, y_floor + 1.52, fz + 1.2, 0.72, 0.72, 0.06, 16)
    for row_i in range(4):
        b.add_box("sunlit_steel", fx + 3.8, y_floor + 0.26, fz - 1.8 + row_i * 0.65, 1.8, 0.24, 0.42, 0.45)

    # ENTERABLE FOREMAN OFFICE ROOM (East-Rear interior: X = +9.2..+17.2, Z = -10.0..-3.6, height 3.5m)
    ox0, ox1 = 9.2, 17.2
    oz0, oz1 = -10.0, -3.6
    oy_top = y_floor + 3.50  # 3.66 m
    # Bright tiled office floor
    b.add_box("interior_tile", (ox0 + ox1) * 0.5, y_floor + 0.04, (oz0 + oz1) * 0.5, ox1 - ox0, 0.08, oz1 - oz0, 0.35)
    # West office wall with large observation window overlooking the foundry floor
    b.add_box("interior_wall", ox0, y_floor + 0.55, (oz0 + oz1) * 0.5, 0.24, 1.10, oz1 - oz0, 0.3)
    b.add_box("interior_wall", ox0, oy_top - 0.42, (oz0 + oz1) * 0.5, 0.24, 0.84, oz1 - oz0, 0.3)
    b.add_box("daylight_glass", ox0, y_floor + 1.88, (oz0 + oz1) * 0.5, 0.06, 1.55, oz1 - oz0 - 0.8, 0.35)
    for wz in (-9.6, -7.8, -5.8, -4.0):
        b.add_box("sunlit_steel", ox0, y_floor + 1.88, wz, 0.14, 1.60, 0.10, 0.5)
    # Front (+Z) office wall with TRUE 2.4m wide x 2.5m tall OPEN doorway
    add_wall_with_open_doorway(
        b, "interior_wall", "interior_wall",
        ox0, ox1, y_floor, oy_top, oz1, 0.24,
        door_cx=12.6, door_w=2.40, door_h=2.50, win_spec=(1.05, 2.55),
    )
    # Foreman office roof slab (= Mezzanine East Deck at y = 3.66..3.88)
    b.add_box("sunlit_concrete", (ox0 + ox1) * 0.5, oy_top + 0.11, (oz0 + oz1) * 0.5, ox1 - ox0 + 0.3, 0.22, oz1 - oz0 + 0.3, 0.28)
    # Interior office furniture (desk, chair, filing cabinets, blueprint table)
    b.add_box("sunlit_wood", 14.8, y_floor + 0.40, -7.8, 2.2, 0.80, 1.0, 0.45)
    b.add_box("sunlit_steel", 14.8, y_floor + 0.35, -6.5, 0.58, 0.70, 0.58, 0.5)
    b.add_box("sunlit_steel", 16.4, y_floor + 0.75, -9.2, 0.75, 1.50, 0.55, 0.45)
    b.add_box("sunlit_wood", 11.2, y_floor + 0.45, -8.8, 2.0, 0.90, 1.1, 0.45)

    # WALKABLE STAIRCASE & MEZZANINE CATWALK (climbing from factory floor to y = 3.77 m)
    # Mezzanine catwalk extending from Foreman Office roof along rear wall (X = -6.0..+9.2, Z = -10.0..-6.6)
    mez_y = oy_top + 0.18  # 3.84 m
    b.add_box("sunlit_steel", 1.6, mez_y - 0.08, -8.3, 15.2, 0.16, 3.4, 0.35)
    # Support steel columns under mezzanine catwalk
    for mx in (-5.6, -1.8, 2.0, 5.6):
        b.add_box("sunlit_red_steel", mx, (y_floor + mez_y - 0.16) * 0.5, -6.75, 0.24, mez_y - y_floor - 0.16, 0.24, 0.4)
    # Safety guardrails around entire mezzanine catwalk + foreman office deck
    add_railing_run(b, "safety_yellow_steel", (-5.9, mez_y, -6.65), (9.1, mez_y, -6.65), 1.08, 1.6)
    add_railing_run(b, "safety_yellow_steel", (-5.9, mez_y, -9.9), (-5.9, mez_y, -6.65), 1.08, 1.5)
    add_railing_run(b, "safety_yellow_steel", (9.1, mez_y, -6.65), (9.1, mez_y, -3.55), 1.08, 1.5)
    add_railing_run(b, "safety_yellow_steel", (9.1, mez_y, -3.55), (17.1, mez_y, -3.55), 1.08, 1.6)

    # Walkable steel staircase climbing from X = 4.2, Z = -5.6 up to X = 9.0, Z = -5.6 (16 real treads!)
    n_steps = 16
    st_x0, st_x1 = 3.8, 9.0
    st_z = -5.6
    for s_i in range(n_steps):
        t0 = s_i / n_steps
        sx = st_x0 + (st_x1 - st_x0) * t0
        sy = y_floor + (mez_y - y_floor) * ((s_i + 1) / n_steps)
        b.add_box("sunlit_steel", sx + 0.16, sy - 0.04, st_z, 0.34, 0.08, 1.45, 0.5)
    # Inclined stringer beams & handrails on both sides of staircase
    for sz_o in (-0.75, 0.75):
        add_beam(b, "sunlit_red_steel", (st_x0, y_floor + 0.05, st_z + sz_o), (st_x1, mez_y - 0.05, st_z + sz_o), 0.10, 0.22, 0.4)
        add_railing_run(b, "safety_yellow_steel", (st_x0, y_floor + 0.10, st_z + sz_o), (st_x1, mez_y, st_z + sz_o), 1.02, 1.3)

    # Multi-pane factory steel-sash windows on back, west, and east walls
    for i in range(n_bays):
        bx = x_left + (i + 0.5) * bay_w
        b.add_box("daylight_glass", bx, 7.25, z_back - 0.18, 5.0, 2.25, 0.08, 0.35)
        for ty in (6.12, 7.25, 8.38):
            b.add_box("sunlit_steel", bx, ty, z_back - 0.21, 5.1, 0.09, 0.14, 0.5)
        for mx in (-2.5, -1.25, 0.0, 1.25, 2.5):
            b.add_box("sunlit_steel", bx + mx, 7.25, z_back - 0.21, 0.08, 2.32, 0.14, 0.5)
    for pz in (-5.5, -0.5, 4.5):
        for sx, sgn in ((x_left - 0.18, -1.0), (-x_left + 0.18, 1.0)):
            b.add_box("daylight_glass", sx, 7.25, pz, 0.08, 2.20, 3.0, 0.35)
            for mz in (-1.5, -0.5, 0.5, 1.5):
                b.add_box("sunlit_steel", sx + sgn * 0.03, 7.25, pz + mz, 0.14, 2.28, 0.08, 0.5)

    # 5 Sawtooth Roof Bays with High Clerestory Glazing + Exhaust Vent Stacks
    for i in range(n_bays):
        x0 = x_left + i * bay_w
        x1 = x0 + bay_w
        x_ridge = x0 + 1.30

        # Steep clerestory glazing
        add_quad_oriented(b, "daylight_glass", (x0, y_eave, z_front), (x0, y_eave, z_back),
                          (x_ridge, saw_peak, z_back), (x_ridge, saw_peak, z_front), (-1, 0.3, 0), 0.30)
        for m in range(11):
            mz = z_back + hall_d * (m / 10.0)
            add_beam(b, "sunlit_steel", (x0 - 0.04, y_eave, mz), (x_ridge - 0.04, saw_peak, mz), 0.08, 0.11, 0.5)
        xm = (x0 + x_ridge) * 0.5 - 0.04
        ym = (y_eave + saw_peak) * 0.5
        add_beam(b, "sunlit_steel", (xm, ym, z_back), (xm, ym, z_front), 0.07, 0.09, 0.5)

        # Sloped corrugated roof (top + underside soffit)
        add_quad_oriented(b, "sunlit_corrugated", (x_ridge, saw_peak, z_front + 0.30), (x_ridge, saw_peak, z_back - 0.30),
                          (x1, y_eave, z_back - 0.30), (x1, y_eave, z_front + 0.30), (0.5, 1.0, 0.0), 0.24)
        add_quad_oriented(b, "sunlit_steel", (x1, y_eave - 0.12, z_front + 0.30), (x1, y_eave - 0.12, z_back - 0.30),
                          (x_ridge, saw_peak - 0.12, z_back - 0.30), (x_ridge, saw_peak - 0.12, z_front + 0.30), (-0.5, -1.0, 0.0), 0.24)
        b.add_box("sunlit_red_steel", x_ridge, saw_peak + 0.06, z_mid, 0.30, 0.16, hall_d + 0.70, 0.4)
        b.add_box("sunlit_steel", x0, y_eave - 0.06, z_mid, 0.38, 0.22, hall_d + 0.60, 0.4)

        add_tri_oriented(b, "sunlit_corrugated", (x0, y_eave, z_front), (x1, y_eave, z_front), (x_ridge, saw_peak, z_front), (0, 0, 1), 0.28)
        add_tri_oriented(b, "sunlit_corrugated", (x1, y_eave, z_back), (x0, y_eave, z_back), (x_ridge, saw_peak, z_back), (0, 0, -1), 0.28)

        # Raised standing-seam roof purlins + rooftop rotary foundry exhaust stacks
        for seam_i in range(5):
            sz = z_back + 2.0 + seam_i * 4.0
            add_beam(b, "sunlit_red_steel", (x_ridge, saw_peak + 0.04, sz), (x1, y_eave + 0.04, sz), 0.08, 0.09, 0.45)
        for vz in (-3.8, 3.0):
            add_cyl_outward(b, "sunlit_steel", x_ridge + 0.65, saw_peak - 0.35, vz, 0.44, 0.44, 2.2, 18)
            add_cyl_outward(b, "sunlit_red_steel", x_ridge + 0.65, saw_peak + 1.85, vz, 0.72, 0.10, 0.42, 18)
            add_ring_outward(b, "sunlit_red_steel", x_ridge + 0.65, saw_peak + 0.70, vz, 0.42, 0.52, 0.16, 18)

    for hx in (-11.0, 2.0, 10.5):
        add_sunlit_hvac(b, hx, y_eave + 0.08, z_back + 2.0, scale=0.92)

    # Front cantilevered canopy over bay doors + WORKINGTON FOUNDRY sign
    can_y = 5.95
    add_quad_oriented(b, "sunlit_corrugated", (-16.5, can_y - 0.30, z_front + 3.2), (16.5, can_y - 0.30, z_front + 3.2),
                      (16.5, can_y + 0.22, z_front + 0.2), (-16.5, can_y + 0.22, z_front + 0.2), (0, 1, 0.2), 0.26)
    b.add_box("sunlit_red_steel", 0.0, can_y - 0.30, z_front + 3.22, 33.1, 0.28, 0.14, 0.35)
    for tx in (-14.4, -7.2, 0.0, 7.2, 14.4):
        add_pipe(b, "sunlit_steel", (tx, can_y - 0.18, z_front + 2.8), (tx, 8.5, z_front + 0.20), 0.05, 8)
    add_sign_panel(b, "workington_foundry_sign", "sunlit_steel", 0.0, 7.55, z_front + 0.34, 9.4, 1.75, 0.18, "z+")

    # Tall Tapered Sunlit Brick Smokestack Chimney on East Flank (X = 21.8, Z = -5.5, H = 26.2 m)
    cx, cz = 21.8, -5.5
    b.add_box("sunlit_concrete", cx, 0.56, cz, 4.6, 0.96, 4.6, 0.25)
    b.add_box("foundry_brick", cx, 3.04, cz, 4.0, 4.0, 4.0, 0.26)
    b.add_box("sunlit_concrete", cx, 5.18, cz, 4.3, 0.30, 4.3, 0.30)
    b.add_box("foundry_brick", 19.4, 2.30, cz, 2.8, 2.7, 2.2, 0.26)
    add_cyl_outward(b, "foundry_brick", cx, 5.33, cz, 1.62, 0.94, 19.8, segs=24, uv_scale=0.28, cap_top=False)
    add_ring_outward(b, "foundry_brick", cx, 24.6, cz, 0.72, 1.18, 0.65, segs=24, uv_scale=0.35)
    add_ring_outward(b, "sunlit_concrete", cx, 25.25, cz, 0.74, 1.24, 0.32, segs=24, uv_scale=0.35)
    for band_t in (0.14, 0.28, 0.42, 0.56, 0.70, 0.84):
        by = 5.33 + 19.8 * band_t
        br = 1.62 + (0.94 - 1.62) * band_t
        add_ring_outward(b, "sunlit_steel", cx, by, cz, br - 0.02, br + 0.07, 0.16, segs=24, uv_scale=0.4)
    add_caged_ladder(b, "sunlit_steel", cx, 1.1, 24.8, cz + 1.68, facing="z+", cage_start=3.0)

    # Exterior Dust-Collector Cyclone on East Flank
    add_cyl_outward(b, "sunlit_steel", 21.0, 3.0, 3.5, 1.12, 1.12, 3.3, 18)
    add_cyl_outward(b, "sunlit_steel", 21.0, 1.0, 3.5, 0.28, 1.12, 2.0, 18)
    for leg_a in (0.0, 1.57, 3.14, 4.71):
        b.add_box("sunlit_red_steel", 21.0 + 0.92 * math.cos(leg_a), 2.1, 3.5 + 0.92 * math.sin(leg_a), 0.14, 4.0, 0.14, 0.4)
    add_pipe(b, "sunlit_steel", (18.0, 6.2, 3.5), (21.0, 5.4, 3.5), 0.32, 12)
    add_pipe(b, "sunlit_steel", (21.0, 6.3, 3.5), (21.0, 9.8, 3.5), 0.26, 12)

    return b


# =============================================================================
# 3. Southerton Grain Silos (Sunlit GMB Battery + Enterable Ground-Floor Headhouse Control Room)
# =============================================================================

def build_southerton_grain_silos(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "sunlit_concrete", "sunlit_tarmac", "silo_concrete", "sunlit_corrugated",
        "sunlit_red_steel", "sunlit_steel", "safety_yellow_steel", "hazard_stripe",
        "daylight_glass", "interior_tile", "interior_wall", "control_panel",
        "sunlit_wood", "southerton_silo_sign",
    ):
        b.register_custom_material(k, custom_mats[k])

    # Bright sunlit yard apron (NO black pad!)
    b.add_box("sunlit_tarmac", 0.0, 0.06, 1.5, 46.0, 0.12, 28.0, 0.14)
    b.add_box("sunlit_concrete", 1.0, 0.36, -1.0, 30.8, 0.52, 16.0, 0.20)

    # Cluster of 8 tall cylindrical concrete grain silos (GUARANTEED outward normals!)
    silo_xs = (-10.4, -3.0, 4.4, 11.8)
    silo_zs = (-4.6, 2.6)
    silo_r = 3.50
    silo_y0 = 0.62
    silo_h = 23.0
    silo_y1 = silo_y0 + silo_h

    for sx in silo_xs:
        for sz in silo_zs:
            add_cyl_outward(b, "sunlit_concrete", sx, silo_y0, sz, silo_r + 0.16, silo_r + 0.08, 1.1, segs=24, uv_scale=0.25)
            add_cyl_outward(b, "silo_concrete", sx, silo_y0 + 1.1, sz, silo_r, silo_r, silo_h - 1.1, segs=24, uv_scale=0.22)
            add_cyl_outward(b, "sunlit_concrete", sx, silo_y1, sz, silo_r + 0.10, silo_r * 0.45, 0.90, segs=24, uv_scale=0.28)
            add_cyl_outward(b, "sunlit_steel", sx, silo_y1 + 0.90, sz, 0.52, 0.52, 0.52, segs=12, uv_scale=0.4)
            add_cyl_outward(b, "sunlit_red_steel", sx, silo_y1 + 1.42, sz, 0.66, 0.12, 0.34, segs=12, uv_scale=0.4)
            for r_i in range(8):
                ang = 2.0 * math.pi * r_i / 8.0 + math.pi / 8.0
                rx = sx + (silo_r + 0.05) * math.cos(ang)
                rz = sz + (silo_r + 0.05) * math.sin(ang)
                b.add_box("sunlit_concrete", rx, silo_y0 + silo_h * 0.5, rz, 0.26, silo_h - 0.6, 0.26, 0.30)
            for ry in (silo_y0 + 6.5, silo_y0 + 13.5, silo_y0 + 20.0):
                add_ring_outward(b, "sunlit_concrete", sx, ry, sz, silo_r - 0.04, silo_r + 0.15, 0.30, segs=24, uv_scale=0.35)

    for ix in (-6.7, 0.7, 8.1):
        b.add_box("silo_concrete", ix, silo_y0 + silo_h * 0.5, -1.0, 1.3, silo_h - 0.4, 2.4, 0.22)

    # Rooftop safety guardrails
    deck_y = silo_y1 + 0.10
    add_railing_run(b, "safety_yellow_steel", (-13.8, deck_y, 6.0), (15.2, deck_y, 6.0), 1.08, 2.4)
    add_railing_run(b, "safety_yellow_steel", (-13.8, deck_y, -8.0), (15.2, deck_y, -8.0), 1.08, 2.4)
    add_railing_run(b, "safety_yellow_steel", (15.2, deck_y, -8.0), (15.2, deck_y, 6.0), 1.08, 2.4)

    # Elevated Steel Conveyor Gallery
    gal_y0 = silo_y1 + 1.0
    gal_h = 3.2
    gal_mid_y = gal_y0 + gal_h * 0.5
    gal_z = -1.0
    gal_x0, gal_x1 = -13.6, 14.0
    gal_len = gal_x1 - gal_x0
    gal_cx = (gal_x0 + gal_x1) * 0.5

    for bx in silo_xs:
        for sz in (-2.4, 0.4):
            add_beam(b, "sunlit_red_steel", (bx, silo_y1, sz), (bx, gal_y0, gal_z + (sz - gal_z) * 0.72), 0.22, 0.22, 0.4)
        add_beam(b, "sunlit_red_steel", (bx, gal_y0, gal_z - 1.8), (bx, gal_y0, gal_z + 1.8), 0.24, 0.26, 0.4)

    b.add_box("sunlit_corrugated", gal_cx, gal_mid_y, gal_z, gal_len, gal_h, 3.2, 0.28)
    b.add_box("sunlit_red_steel", gal_cx, gal_y0 + 0.14, gal_z, gal_len + 0.3, 0.28, 3.5, 0.35)
    add_quad_oriented(b, "sunlit_corrugated", (gal_x0 - 0.2, gal_y0 + gal_h, gal_z + 1.8), (gal_x1 + 0.2, gal_y0 + gal_h, gal_z + 1.8),
                      (gal_x1 + 0.2, gal_y0 + gal_h + 0.85, gal_z), (gal_x0 - 0.2, gal_y0 + gal_h + 0.85, gal_z), (0, 1, 0.4), 0.3)
    add_quad_oriented(b, "sunlit_corrugated", (gal_x1 + 0.2, gal_y0 + gal_h, gal_z - 1.8), (gal_x0 - 0.2, gal_y0 + gal_h, gal_z - 1.8),
                      (gal_x0 - 0.2, gal_y0 + gal_h + 0.85, gal_z), (gal_x1 + 0.2, gal_y0 + gal_h + 0.85, gal_z), (0, 1, -0.4), 0.3)

    wx = gal_x0 + 1.6
    while wx < gal_x1 - 1.0:
        for sgn in (-1.0, 1.0):
            b.add_box("daylight_glass", wx, gal_mid_y + 0.2, gal_z + sgn * 1.62, 1.55, 0.95, 0.08, 0.4)
        wx += 3.2
    b.add_box("sunlit_steel", gal_cx, gal_y0 + 0.06, gal_z + 2.15, gal_len, 0.10, 1.0, 0.4)
    add_railing_run(b, "safety_yellow_steel", (gal_x0, gal_y0 + 0.10, gal_z + 2.62), (gal_x1, gal_y0 + 0.10, gal_z + 2.62), 1.05, 2.2)

    for sx in silo_xs:
        for sz in silo_zs:
            add_pipe(b, "sunlit_steel", (sx, gal_y0 + 0.4, gal_z), (sx, silo_y1 + 0.85, sz), 0.24, 10)

    # ENTERABLE GROUND-FLOOR HEADHOUSE CONTROL ROOM & WEIGHING OFFICE + UPPER TOWER
    hx, hz = -17.4, -1.0
    hw, hd = 7.4, 8.2
    hx0, hx1 = hx - hw * 0.5, hx + hw * 0.5  # -21.1 .. -13.7
    hz0, hz1 = hz - hd * 0.5, hz + hd * 0.5  # -5.1 .. +3.1
    y_gf = 0.16
    y_gf_top = 4.50   # 4.34 m tall enterable ground-floor control room!
    hh_top = 33.4

    # Walkable tiled floor slab & entry ramp at front (+Z) open doorway
    b.add_box("interior_tile", hx, 0.08, hz, hw + 0.4, 0.16, hd + 0.4, 0.35)
    b.add_box("sunlit_concrete", hx, 0.06, hz1 + 1.2, 5.2, 0.12, 2.2, 0.30)

    # Hollow Ground-Floor Control Room Walls (y = 0.16..4.50)
    # Back (-Z), West (-X), East (+X) walls with interior plaster lining
    b.add_box("silo_concrete", hx, (y_gf + y_gf_top) * 0.5, hz0, hw, y_gf_top - y_gf, 0.38, 0.24)
    b.add_box("interior_wall", hx, (y_gf + y_gf_top) * 0.5, hz0 + 0.22, hw - 0.4, y_gf_top - y_gf, 0.08, 0.24)
    b.add_box("silo_concrete", hx0, (y_gf + y_gf_top) * 0.5, hz, 0.38, y_gf_top - y_gf, hd, 0.24)
    b.add_box("interior_wall", hx0 + 0.22, (y_gf + y_gf_top) * 0.5, hz, 0.08, y_gf_top - y_gf, hd - 0.4, 0.24)
    b.add_box("silo_concrete", hx1, (y_gf + y_gf_top) * 0.5, hz, 0.38, y_gf_top - y_gf, hd, 0.24)
    b.add_box("interior_wall", hx1 - 0.22, (y_gf + y_gf_top) * 0.5, hz, 0.08, y_gf_top - y_gf, hd - 0.4, 0.24)

    # Front (+Z) Headhouse Wall with TRUE 2.4m wide x 2.6m tall OPEN Doorway + Weighing Office Window
    add_wall_with_open_doorway(
        b, "silo_concrete", "interior_wall",
        hx0, hx1, y_gf, y_gf_top, hz1, 0.38,
        door_cx=hx - 1.4, door_w=2.40, door_h=2.60, win_spec=(1.00, 2.65),
    )

    # Interior Control Room Furnishings:
    # 1) Main Grain Silo Control Console Desk (along east wall facing the control room)
    b.add_box("control_panel", hx1 - 1.1, y_gf + 0.52, -1.6, 1.15, 1.04, 4.4, 0.45)
    b.add_box("control_panel", hx1 - 0.72, y_gf + 1.32, -1.6, 0.42, 0.65, 4.2, 0.50)
    # 2) Weighing Office Desk right by the front (+Z) observation window
    b.add_box("sunlit_wood", hx + 1.6, y_gf + 0.42, hz1 - 1.25, 2.4, 0.84, 0.95, 0.45)
    b.add_box("control_panel", hx + 1.8, y_gf + 1.02, hz1 - 1.35, 0.85, 0.38, 0.42, 0.5)
    # 3) Operator swivel chairs
    for ch_x, ch_z in ((hx1 - 2.1, -0.8), (hx1 - 2.1, -2.5), (hx + 1.5, hz1 - 2.3)):
        b.add_box("sunlit_steel", ch_x, y_gf + 0.35, ch_z, 0.54, 0.70, 0.54, 0.5)
    # 4) Interior Steel Stairwell ascending in rear-west corner (X: -20.5..-17.6, Z: -4.6..-1.8)
    n_st = 14
    for s_i in range(n_st):
        sy = y_gf + (y_gf_top - y_gf - 0.25) * ((s_i + 1) / n_st)
        sz = -1.6 - (s_i / n_st) * 3.0
        b.add_box("sunlit_steel", hx0 + 1.15, sy - 0.04, sz, 1.35, 0.08, 0.26, 0.5)
    add_beam(b, "sunlit_red_steel", (hx0 + 1.82, y_gf + 0.1, -1.6), (hx0 + 1.82, y_gf_top - 0.2, -4.6), 0.10, 0.20, 0.4)
    add_railing_run(b, "safety_yellow_steel", (hx0 + 1.82, y_gf + 0.15, -1.6), (hx0 + 1.82, y_gf_top - 0.1, -4.6), 1.00, 1.1)

    # Upper Headhouse Elevator Tower above the hollow ground-floor control room (y = 4.50..33.4)
    b.add_box("sunlit_concrete", hx, y_gf_top + 0.14, hz, hw + 0.2, 0.28, hd + 0.2, 0.24)
    upper_h = hh_top - (y_gf_top + 0.28)
    b.add_box("silo_concrete", hx, y_gf_top + 0.28 + upper_h * 0.5, hz, hw, upper_h, hd, 0.20)
    for px in (-hw * 0.5, hw * 0.5):
        for pz in (-hd * 0.5, hd * 0.5):
            b.add_box("sunlit_concrete", hx + px, (y_gf + hh_top) * 0.5, hz + pz, 0.62, hh_top - y_gf, 0.62, 0.28)
    for wy in (9.0, 14.0, 19.0, 24.0, 29.0):
        b.add_box("sunlit_steel", hx, wy, hz1 + 0.04, 4.4, 1.65, 0.14, 0.45)
        b.add_box("daylight_glass", hx, wy, hz1 + 0.08, 4.15, 1.45, 0.08, 0.35)
        b.add_box("sunlit_steel", hx0 - 0.04, wy, hz, 0.14, 1.65, 4.6, 0.45)
        b.add_box("daylight_glass", hx0 - 0.08, wy, hz, 0.08, 1.45, 4.3, 0.35)
    b.add_box("sunlit_concrete", hx, hh_top + 0.45, hz, hw + 0.4, 0.90, hd + 0.4, 0.25)
    b.add_box("sunlit_corrugated", hx, hh_top + 2.2, hz, 4.5, 2.8, 4.8, 0.30)
    add_cyl_outward(b, "sunlit_steel", hx, hh_top + 3.6, hz, 0.10, 0.03, 4.0, 8)
    add_sign_panel(b, "southerton_silo_sign", "sunlit_steel", hx, 26.6, hz1 + 0.22, 5.8, 1.55, 0.18, "z+")

    # Truck Loading Bay Canopy & Weighbridge Deck
    can_x0, can_x1 = -12.5, 10.5
    can_cx = (can_x0 + can_x1) * 0.5
    can_w = can_x1 - can_x0
    can_z, can_y = 9.6, 6.4
    b.add_box("sunlit_concrete", can_cx, 0.18, can_z, can_w - 1.5, 0.16, 4.4, 0.25)
    b.add_box("sunlit_steel", can_cx, 0.27, can_z, 14.0, 0.04, 3.2, 0.4)
    for col_x in (-12.0, -6.5, -1.0, 4.5, 10.0):
        b.add_box("sunlit_concrete", col_x, 0.52, can_z + 2.6, 0.64, 0.80, 0.64, 0.35)
        b.add_box("sunlit_red_steel", col_x, 3.55, can_z + 2.6, 0.32, 5.7, 0.32, 0.4)
        add_beam(b, "sunlit_red_steel", (col_x, 4.6, can_z + 2.5), (col_x, can_y - 0.15, can_z + 0.6), 0.16, 0.16, 0.45)
        add_beam(b, "sunlit_red_steel", (col_x, can_y, can_z + 2.8), (col_x, can_y + 0.9, 6.0), 0.22, 0.26, 0.4)
        add_cyl_outward(b, "hazard_stripe", col_x, 0.12, can_z + 3.2, 0.14, 0.14, 1.15, 10)
    add_quad_oriented(b, "sunlit_corrugated", (can_x0 - 0.4, can_y + 0.26, can_z + 3.0), (can_x1 + 0.4, can_y + 0.26, can_z + 3.0),
                      (can_x1 + 0.4, can_y + 1.18, 5.9), (can_x0 - 0.4, can_y + 1.18, 5.9), (0, 1, 0.2), 0.25)
    b.add_box("sunlit_red_steel", can_cx, can_y + 0.18, can_z + 3.05, can_w + 0.9, 0.55, 0.18, 0.35)
    for sp_x in (-8.5, -1.0, 6.5):
        add_cyl_outward(b, "sunlit_steel", sp_x, 4.5, can_z - 0.6, 0.44, 1.12, 1.65, 14)
        add_cyl_outward(b, "sunlit_red_steel", sp_x, 3.2, can_z - 0.6, 0.30, 0.40, 1.35, 14)
        add_pipe(b, "sunlit_steel", (sp_x, 6.8, 5.9), (sp_x, 5.9, can_z - 0.6), 0.24, 10)

    # Inclined Intake Conveyor & Dust-Collector Cyclone on East End
    b.add_box("sunlit_concrete", 19.6, 0.72, gal_z, 3.6, 1.25, 3.6, 0.28)
    add_cyl_outward(b, "sunlit_steel", 19.6, 1.35, gal_z, 1.40, 0.45, 1.45, 14)
    add_pipe(b, "sunlit_steel", (19.6, 2.0, gal_z), (13.8, gal_mid_y, gal_z), 0.52, 12)
    for t in (0.33, 0.66):
        px = 19.6 + (13.8 - 19.6) * t
        py = 2.0 + (gal_mid_y - 2.0) * t
        add_beam(b, "sunlit_red_steel", (px, 0.12, gal_z - 1.25), (px, py - 0.4, gal_z - 0.4), 0.20, 0.20, 0.4)
        add_beam(b, "sunlit_red_steel", (px, 0.12, gal_z + 1.25), (px, py - 0.4, gal_z + 0.4), 0.20, 0.20, 0.4)
    add_cyl_outward(b, "sunlit_steel", 16.8, 3.2, 3.2, 1.12, 1.12, 3.3, 14)
    add_cyl_outward(b, "sunlit_steel", 16.8, 1.2, 3.2, 0.28, 1.12, 2.0, 14)
    add_pipe(b, "sunlit_steel", (16.8, 6.5, 3.2), (16.8, 24.4, 3.2), 0.26, 10)
    add_pipe(b, "sunlit_steel", (16.8, 24.4, 3.2), (14.0, 25.4, gal_z), 0.26, 10)
    add_caged_ladder(b, "sunlit_steel", 15.4, 0.6, silo_y1 + 0.2, 2.6, facing="x+", cage_start=2.5)

    return b


# =============================================================================
# 4. Msasa Heavy Rail/Yard Gantry Crane (Sunlit Yellow/Steel + Walkable Access + Hollow Operator Cab)
# =============================================================================

def build_msasa_gantry_crane(mat_lib: dict, custom_mats: dict):
    b = ArchitecturalBuilder()
    for k in (
        "sunlit_concrete", "sunlit_tarmac", "safety_yellow_steel", "sunlit_red_steel",
        "sunlit_steel", "hazard_stripe", "daylight_glass", "sunlit_corrugated",
        "container_blue", "sunlit_wood", "control_panel", "msasa_crane_sign",
    ):
        b.register_custom_material(k, custom_mats[k])

    # Bright sunlit industrial yard apron (NO black pad!)
    b.add_box("sunlit_tarmac", 0.0, 0.06, 0.0, 44.0, 0.12, 24.0, 0.15)
    b.add_box("sunlit_concrete", 0.0, 0.12, 0.0, 21.0, 0.06, 22.0, 0.18)

    # Parallel Concrete Crane Rail Runways
    rail_xs = (-11.5, 11.5)
    rail_len = 22.0
    for rx in rail_xs:
        b.add_box("sunlit_concrete", rx, 0.26, 0.0, 1.50, 0.32, rail_len, 0.25)
        b.add_box("sunlit_steel", rx, 0.45, 0.0, 0.32, 0.06, rail_len - 0.6, 0.4)
        b.add_box("sunlit_steel", rx, 0.54, 0.0, 0.10, 0.14, rail_len - 0.6, 0.4)
        b.add_box("sunlit_steel", rx, 0.64, 0.0, 0.16, 0.08, rail_len - 0.6, 0.4)
        z = -10.0
        while z <= 10.01:
            b.add_box("sunlit_steel", rx, 0.43, z, 0.56, 0.04, 0.26, 0.5)
            z += 1.0
        for ez in (-rail_len * 0.5 + 0.45, rail_len * 0.5 - 0.45):
            b.add_box("hazard_stripe", rx, 0.92, ez, 0.95, 0.98, 0.55, 0.45)
            add_beam(b, "sunlit_red_steel", (rx - 0.32, 0.45, ez - (0.9 if ez > 0 else -0.9)),
                     (rx - 0.32, 1.25, ez), 0.14, 0.14, 0.4)
            add_beam(b, "sunlit_red_steel", (rx + 0.32, 0.45, ez - (0.9 if ez > 0 else -0.9)),
                     (rx + 0.32, 1.25, ez), 0.14, 0.14, 0.4)

    # Rail Bogie Wheel Trucks & Sill Beams
    y_rail_top = 0.68
    y_sill = 1.72
    z_foot = 4.6
    for rx in rail_xs:
        out_dir = 1.0 if rx > 0 else -1.0
        b.add_box("safety_yellow_steel", rx, y_sill, 0.0, 1.05, 0.88, 12.2, 0.28)
        for sz in (-5.6, -4.2, -2.8, -1.4, 0.0, 1.4, 2.8, 4.2, 5.6):
            b.add_box("sunlit_red_steel", rx, y_sill, sz, 1.18, 0.80, 0.12, 0.4)
        for bz in (-6.28, 6.28):
            b.add_box("hazard_stripe", rx, y_sill - 0.12, bz, 1.12, 0.56, 0.36, 0.45)
        for bg_z in (-4.4, 4.4):
            b.add_box("sunlit_steel", rx, y_rail_top + 0.48, bg_z, 0.86, 0.46, 2.65, 0.4)
            for wz in (bg_z - 0.78, bg_z + 0.78):
                add_pipe(b, "sunlit_steel", (rx - 0.20, y_rail_top + 0.38, wz),
                         (rx + 0.20, y_rail_top + 0.38, wz), 0.38, segs=18, caps=True)
                add_pipe(b, "sunlit_red_steel", (rx - 0.25, y_rail_top + 0.38, wz),
                         (rx + 0.25, y_rail_top + 0.38, wz), 0.44, segs=18)
            add_pipe(b, "sunlit_red_steel", (rx + out_dir * 0.45, y_rail_top + 0.65, bg_z),
                     (rx + out_dir * 1.25, y_rail_top + 0.65, bg_z), 0.28, segs=14, caps=True)

    # Power Cable Reel Drum on Left Sill Beam
    add_pipe(b, "safety_yellow_steel", (-12.9, 2.4, -1.8), (-12.2, 2.4, -1.8), 0.95, segs=18, caps=True)
    add_pipe(b, "sunlit_steel", (-12.78, 2.4, -1.8), (-12.32, 2.4, -1.8), 0.72, segs=18)

    # Structural Steel A-Frame Lattice Legs (6 tiers)
    y_leg_bot, y_leg_top = 2.16, 14.0
    z_top_spread = 1.35
    n_tiers = 6
    for rx in rail_xs:
        leg_dx = 0.44
        for sx in (-leg_dx, leg_dx):
            add_beam(b, "safety_yellow_steel", (rx + sx, y_leg_bot, z_foot), (rx + sx, y_leg_top, z_top_spread), 0.32, 0.32, 0.35)
            add_beam(b, "safety_yellow_steel", (rx + sx, y_leg_bot, -z_foot), (rx + sx, y_leg_top, -z_top_spread), 0.32, 0.32, 0.35)
        for t in range(n_tiers):
            f0, f1 = t / n_tiers, (t + 1) / n_tiers
            y0 = y_leg_bot + (y_leg_top - y_leg_bot) * f0
            y1 = y_leg_bot + (y_leg_top - y_leg_bot) * f1
            z0 = z_foot + (z_top_spread - z_foot) * f0
            z1 = z_foot + (z_top_spread - z_foot) * f1
            for sx in (-leg_dx, leg_dx):
                add_beam(b, "safety_yellow_steel", (rx + sx, y1, -z1), (rx + sx, y1, z1), 0.22, 0.22, 0.4)
                add_beam(b, "sunlit_red_steel", (rx + sx, y0, -z0), (rx + sx, y1, z1), 0.14, 0.14, 0.45)
                add_beam(b, "sunlit_red_steel", (rx + sx, y0, z0), (rx + sx, y1, -z1), 0.14, 0.14, 0.45)
            for sgn_z in (-1.0, 1.0):
                add_beam(b, "safety_yellow_steel", (rx - leg_dx, y1, sgn_z * z1), (rx + leg_dx, y1, sgn_z * z1), 0.18, 0.18, 0.4)
                add_beam(b, "sunlit_steel", (rx - leg_dx, y0, sgn_z * z0), (rx + leg_dx, y1, sgn_z * z1), 0.11, 0.11, 0.45)
                add_beam(b, "sunlit_steel", (rx + leg_dx, y0, sgn_z * z0), (rx - leg_dx, y1, sgn_z * z1), 0.11, 0.11, 0.45)
                b.add_box("sunlit_red_steel", rx, y1, sgn_z * z1, 1.10, 0.44, 0.44, 0.4)
        b.add_box("safety_yellow_steel", rx, y_leg_top + 0.18, 0.0, 1.55, 0.72, 4.10, 0.30)

    # Walkable Access Ladder & 3 Grated Rest Platforms climbing left A-frame leg to Bridge Catwalk
    add_caged_ladder(b, "sunlit_steel", -12.35, 0.6, 16.25, 0.0, facing="x-", cage_start=2.4)
    for plat_y in (5.0, 9.2, 13.4):
        b.add_box("sunlit_steel", -12.35, plat_y, 0.0, 1.25, 0.10, 1.85, 0.45)
        add_railing_run(b, "safety_yellow_steel", (-12.95, plat_y, -0.90), (-12.95, plat_y, 0.90), 1.05, 0.8)
        add_railing_run(b, "safety_yellow_steel", (-12.95, plat_y, 0.90), (-11.75, plat_y, 0.90), 1.05, 0.8)
        add_railing_run(b, "safety_yellow_steel", (-12.95, plat_y, -0.90), (-11.75, plat_y, -0.90), 1.05, 0.8)

    # Overhead Twin Box-Girder Bridge (38 m span)
    bridge_len = 38.0
    y_girder_bot, y_girder_h = 14.35, 1.90
    y_girder_mid = y_girder_bot + y_girder_h * 0.5
    y_girder_top = y_girder_bot + y_girder_h
    for gz in (-z_top_spread, z_top_spread):
        b.add_box("safety_yellow_steel", 0.0, y_girder_mid, gz, bridge_len, y_girder_h, 0.78, 0.22)
        b.add_box("sunlit_red_steel", 0.0, y_girder_top + 0.05, gz, bridge_len + 0.15, 0.12, 0.96, 0.30)
        b.add_box("sunlit_red_steel", 0.0, y_girder_bot - 0.05, gz, bridge_len + 0.15, 0.12, 0.96, 0.30)
        b.add_box("sunlit_steel", 0.0, y_girder_top + 0.18, gz, bridge_len - 1.2, 0.14, 0.14, 0.45)
        x_rib = -18.05
        while x_rib <= 18.06:
            b.add_box("safety_yellow_steel", x_rib, y_girder_mid, gz, 0.12, y_girder_h - 0.10, 0.98, 0.40)
            x_rib += 1.50
        for ex in (-bridge_len * 0.5 + 0.45, bridge_len * 0.5 - 0.45):
            b.add_box("hazard_stripe", ex, y_girder_top + 0.42, gz, 0.45, 0.52, 0.56, 0.45)

    diag_xs = [-18.5 + i * 2.5 for i in range(16)]
    for i, dx in enumerate(diag_xs):
        b.add_box("sunlit_red_steel", dx, y_girder_mid, 0.0, 0.26, 1.35, z_top_spread * 2.0 - 0.75, 0.35)
        if i + 1 < len(diag_xs):
            nx = diag_xs[i + 1]
            add_beam(b, "sunlit_steel", (dx, y_girder_bot + 0.15, -z_top_spread + 0.4),
                     (nx, y_girder_bot + 0.15, z_top_spread - 0.4), 0.12, 0.10, 0.45)
            add_beam(b, "sunlit_steel", (dx, y_girder_bot + 0.15, z_top_spread - 0.4),
                     (nx, y_girder_bot + 0.15, -z_top_spread + 0.4), 0.12, 0.10, 0.45)

    for rx, cx in ((-11.5, -16.8), (11.5, 16.8)):
        for gz in (-z_top_spread, z_top_spread):
            add_beam(b, "safety_yellow_steel", (rx, 10.8, gz * 1.18), (cx, y_girder_bot, gz), 0.24, 0.24, 0.35)

    add_sign_panel(b, "msasa_crane_sign", "sunlit_steel", -4.0, y_girder_mid, z_top_spread + 0.46, 5.4, 1.25, 0.14, "z+")
    add_sign_panel(b, "msasa_crane_sign", "sunlit_steel", -4.0, y_girder_mid, -z_top_spread - 0.46, 5.4, 1.25, 0.14, "z-")

    # Walkable Full-Length Bridge Catwalks & Safety Railings
    catwalk_y = y_girder_top - 0.08
    for sgn in (-1.0, 1.0):
        cw_z = sgn * (z_top_spread + 0.96)
        b.add_box("sunlit_steel", 0.0, catwalk_y, cw_z, bridge_len, 0.10, 1.08, 0.40)
        bx = -18.0
        while bx <= 18.01:
            add_beam(b, "sunlit_steel", (bx, y_girder_mid - 0.4, sgn * (z_top_spread + 0.38)),
                     (bx, catwalk_y - 0.05, sgn * (z_top_spread + 1.42)), 0.10, 0.10, 0.45)
            bx += 2.0
        rail_z = sgn * (z_top_spread + 1.46)
        add_railing_run(b, "safety_yellow_steel", (-18.9, catwalk_y, rail_z), (18.9, catwalk_y, rail_z), 1.10, 1.6)
    for ex in (-18.55, 18.55):
        b.add_box("sunlit_steel", ex, catwalk_y, 0.0, 0.85, 0.10, (z_top_spread + 1.5) * 2.0, 0.4)
        add_railing_run(b, "safety_yellow_steel", (ex + (0.4 if ex > 0 else -0.4), catwalk_y, -(z_top_spread + 1.46)),
                        (ex + (0.4 if ex > 0 else -0.4), catwalk_y, z_top_spread + 1.46), 1.10, 1.2)

    # Trolley Winch Cab (at X = +3.0)
    tx, ty = 3.0, y_girder_top + 0.32
    b.add_box("sunlit_red_steel", tx, ty + 0.24, 0.0, 4.4, 0.42, z_top_spread * 2.0 + 0.7, 0.35)
    for wx in (tx - 1.55, tx + 1.55):
        for wz in (-z_top_spread, z_top_spread):
            add_pipe(b, "sunlit_steel", (wx, ty, wz - 0.14), (wx, ty, wz + 0.14), 0.26, 16, caps=True)
            b.add_box("sunlit_steel", wx, ty + 0.12, wz, 0.68, 0.34, 0.36, 0.45)
    b.add_box("safety_yellow_steel", tx, ty + 1.38, 0.0, 3.8, 1.90, 2.75, 0.30)
    b.add_box("sunlit_corrugated", tx, ty + 2.38, 0.0, 4.05, 0.16, 2.95, 0.35)
    for dz in (-0.55, 0.55):
        add_pipe(b, "sunlit_steel", (tx - 1.15, ty + 0.95, dz), (tx + 1.15, ty + 0.95, dz), 0.44, 18, caps=True)
    add_railing_run(b, "safety_yellow_steel", (tx - 1.95, ty + 2.45, -1.40), (tx + 1.95, ty + 2.45, -1.40), 1.0, 1.0)
    add_railing_run(b, "safety_yellow_steel", (tx - 1.95, ty + 2.45, 1.40), (tx + 1.95, ty + 2.45, 1.40), 1.0, 1.0)

    # HOLLOW ENTERABLE GLAZED OPERATOR CAB (suspended below trolley at X = 3.4, Y = 11.8..14.3, Z = 2.65)
    cab_x, cab_y0, cab_z = tx + 0.4, 11.75, z_top_spread + 1.35  # Z = 2.70
    cab_w, cab_h, cab_d = 2.80, 2.45, 2.30
    cab_y1 = cab_y0 + cab_h  # 14.20
    # Hanger struts from bridge to cab roof
    for ox in (-1.1, 1.1):
        add_beam(b, "sunlit_red_steel", (cab_x + ox, y_girder_top - 0.1, z_top_spread + 0.6),
                 (cab_x + ox, cab_y1, cab_z), 0.16, 0.16, 0.4)
    # Access ladder descending from bridge front catwalk down to cab rear entry platform
    b.add_box("sunlit_steel", cab_x - 1.95, cab_y0 + 0.05, cab_z, 1.15, 0.10, 1.60, 0.45)
    add_railing_run(b, "safety_yellow_steel", (cab_x - 2.50, cab_y0 + 0.10, cab_z - 0.78),
                    (cab_x - 2.50, cab_y0 + 0.10, cab_z + 0.78), 1.05, 0.8)
    add_caged_ladder(b, "sunlit_steel", cab_x - 2.1, cab_y0 + 0.10, catwalk_y + 0.10, cab_z - 0.78, facing="z-", cage_start=1.2)

    # True HOLLOW operator cab shell: floor, roof, lower skirt walls, corner mullions, panoramic glazing, OPEN left entry doorway!
    b.add_box("sunlit_steel", cab_x, cab_y0, cab_z, cab_w, 0.14, cab_d, 0.40)
    b.add_box("safety_yellow_steel", cab_x, cab_y1, cab_z, cab_w + 0.16, 0.16, cab_d + 0.16, 0.35)
    # Front (+Z), Back (-Z), Right (+X) lower solid yellow skirts (height 0.85 m) + glass above
    b.add_box("safety_yellow_steel", cab_x, cab_y0 + 0.46, cab_z + cab_d * 0.5 - 0.06, cab_w, 0.82, 0.12, 0.35)
    b.add_box("safety_yellow_steel", cab_x, cab_y0 + 0.46, cab_z - cab_d * 0.5 + 0.06, cab_w, 0.82, 0.12, 0.35)
    b.add_box("safety_yellow_steel", cab_x + cab_w * 0.5 - 0.06, cab_y0 + 0.46, cab_z, 0.12, 0.82, cab_d, 0.35)
    # Panoramic glass panes on Front, Back, Right (leaving Left -X side OPEN as a 1.1m walk-in cab doorway!)
    b.add_box("daylight_glass", cab_x, cab_y0 + 1.62, cab_z + cab_d * 0.5 - 0.04, cab_w - 0.24, 1.48, 0.05, 0.35)
    b.add_box("daylight_glass", cab_x, cab_y0 + 1.62, cab_z - cab_d * 0.5 + 0.04, cab_w - 0.24, 1.48, 0.05, 0.35)
    b.add_box("daylight_glass", cab_x + cab_w * 0.5 - 0.04, cab_y0 + 1.62, cab_z, 0.05, 1.48, cab_d - 0.24, 0.35)
    # Left (-X) cab wall flanking the 1.1m open doorway
    b.add_box("safety_yellow_steel", cab_x - cab_w * 0.5 + 0.06, cab_y0 + cab_h * 0.5, cab_z + 0.85, 0.12, cab_h, 0.60, 0.35)
    b.add_box("safety_yellow_steel", cab_x - cab_w * 0.5 + 0.06, cab_y0 + cab_h * 0.5, cab_z - 0.85, 0.12, cab_h, 0.60, 0.35)
    # Corner structural steel cab mullions
    for mx in (-cab_w * 0.5 + 0.06, cab_w * 0.5 - 0.06):
        for mz in (-cab_d * 0.5 + 0.06, cab_d * 0.5 - 0.06):
            b.add_box("sunlit_steel", cab_x + mx, cab_y0 + cab_h * 0.5, cab_z + mz, 0.12, cab_h, 0.12, 0.5)
    # Interior Operator Console, Twin Joysticks & Swivel Seat inside Hollow Cab
    b.add_box("control_panel", cab_x + 0.55, cab_y0 + 0.62, cab_z + 0.55, 1.35, 0.82, 0.55, 0.45)
    for jx in (cab_x + 0.25, cab_x + 0.85):
        add_cyl_outward(b, "sunlit_red_steel", jx, cab_y0 + 1.03, cab_z + 0.55, 0.03, 0.03, 0.26, 8)
    b.add_box("sunlit_steel", cab_x + 0.45, cab_y0 + 0.38, cab_z - 0.35, 0.56, 0.62, 0.52, 0.45)
    b.add_box("sunlit_red_steel", cab_x + 0.45, cab_y0 + 0.92, cab_z - 0.58, 0.54, 0.58, 0.12, 0.45)
    # Roof AC + amber warning beacon
    b.add_box("sunlit_steel", cab_x - 0.55, cab_y1 + 0.24, cab_z, 0.78, 0.34, 0.65, 0.5)
    add_cyl_outward(b, "safety_yellow_steel", cab_x + 0.75, cab_y1 + 0.08, cab_z, 0.12, 0.10, 0.24, 12)

    # Hoist Wire Ropes, Sheave Block, Curved Forged Hook & Spreader Bar
    hook_y = 6.2
    for rx_off in (-0.38, 0.38):
        for rz_off in (-0.42, 0.42):
            add_pipe(b, "sunlit_steel", (tx + rx_off, ty + 0.65, rz_off), (tx + rx_off, hook_y + 1.05, rz_off * 0.55), 0.032, 10)
    b.add_box("hazard_stripe", tx, hook_y + 0.62, 0.0, 1.18, 0.92, 0.62, 0.45)
    for sx in (-0.28, 0.28):
        add_pipe(b, "sunlit_steel", (tx + sx, hook_y + 0.68, -0.36), (tx + sx, hook_y + 0.68, 0.36), 0.30, 18, caps=True)
    add_cyl_outward(b, "sunlit_steel", tx, hook_y - 0.22, 0.0, 0.14, 0.16, 0.40, 14)
    hook_pts = [
        (tx, hook_y - 0.22, 0.0), (tx - 0.22, hook_y - 0.52, 0.0),
        (tx - 0.26, hook_y - 0.90, 0.0), (tx + 0.05, hook_y - 1.16, 0.0),
        (tx + 0.42, hook_y - 1.04, 0.0), (tx + 0.52, hook_y - 0.68, 0.0),
    ]
    for i in range(len(hook_pts) - 1):
        add_pipe(b, "sunlit_steel", hook_pts[i], hook_pts[i + 1], 0.12 - i * 0.01, 14)
    sp_y = hook_y - 2.35
    b.add_box("safety_yellow_steel", tx, sp_y, 0.0, 3.8, 0.28, 0.32, 0.4)
    for sx in (tx - 1.7, tx + 1.7):
        add_pipe(b, "sunlit_steel", (tx + 0.05, hook_y - 1.05, 0.0), (sx, sp_y + 0.15, 0.0), 0.036, 8)

    # Yard Cargo: Bright Blue 20ft Shipping Container + Timber-Dunnage Steel Beam Stack + Yard Floodlights
    cont_x, cont_z = 3.0, -4.4
    b.add_box("container_blue", cont_x, 1.44, cont_z, 6.05, 2.58, 2.44, 0.30)
    for cx_o in (-2.96, 2.96):
        for cz_o in (-1.16, 1.16):
            b.add_box("sunlit_steel", cont_x + cx_o, 1.44, cont_z + cz_o, 0.18, 2.62, 0.18, 0.5)
    for rib_i in range(13):
        rx_c = cont_x - 2.6 + rib_i * 0.433
        for sgn in (-1.0, 1.0):
            b.add_box("container_blue", rx_c, 1.44, cont_z + sgn * 1.24, 0.12, 2.35, 0.06, 0.4)
    for dz in (1.4, 4.2):
        b.add_box("sunlit_wood", -3.5, 0.24, dz, 3.8, 0.20, 0.24, 0.45)
    for row in range(2):
        for bx_off in (-1.2, -0.4, 0.4, 1.2):
            b.add_box("sunlit_red_steel", -3.5 + bx_off, 0.46 + row * 0.30, 2.8, 0.26, 0.26, 5.2, 0.4)
    for fx, fz in ((-17.5, 8.5), (17.5, -8.5)):
        b.add_box("sunlit_concrete", fx, 0.35, fz, 1.0, 0.50, 1.0, 0.35)
        add_cyl_outward(b, "sunlit_steel", fx, 0.60, fz, 0.16, 0.10, 10.5, 12)
        b.add_box("sunlit_steel", fx, 11.15, fz, 1.85, 0.24, 0.35, 0.45)
        for lx in (-0.6, 0.0, 0.6):
            b.add_box("daylight_glass", fx + lx, 11.15, fz + (0.20 if fz < 0 else -0.20), 0.38, 0.26, 0.10, 0.5)

    return b


# =============================================================================
# GLB Verification Helper
# =============================================================================

def verify_glb(path: str):
    with open(path, "rb") as f:
        header = f.read(12)
        magic, version, total_len = struct.unpack("<III", header)
        assert magic == 0x46546C67, f"Invalid GLB magic in {path}"
        assert version == 2, f"Unexpected glTF version {version}"
        assert total_len == os.path.getsize(path), f"GLB length mismatch in {path}"
        jlen, jtype = struct.unpack("<II", f.read(8))
        assert jtype == 0x4E4F534A, "Missing JSON chunk"
        gltf = json.loads(f.read(jlen).decode("utf-8"))

    accessors = gltf["accessors"]
    tris = 0
    mins = [float("inf")] * 3
    maxs = [float("-inf")] * 3
    for prim in gltf["meshes"][0]["primitives"]:
        idx_acc = accessors[prim["indices"]]
        tris += idx_acc["count"] // 3
        pos_acc = accessors[prim["attributes"]["POSITION"]]
        for i in range(3):
            mins[i] = min(mins[i], pos_acc["min"][i])
            maxs[i] = max(maxs[i], pos_acc["max"][i])
    return {
        "tris": tris,
        "textures": len(gltf.get("textures", [])),
        "materials": len(gltf.get("materials", [])),
        "size_kb": round(os.path.getsize(path) / 1024.0, 1),
        "dims_m": [round(maxs[i] - mins[i], 2) for i in range(3)],
        "min_y": round(mins[1], 3),
    }


def main():
    print("Generating bright sunlit Harare daylight PBR material library...")
    mat_lib = make_material_library(size=512)
    custom_mats = make_sunlit_materials(size=512)

    jobs = [
        ("KamfinsaArcade", os.path.join(OUT_GREENDALE, "kamfinsa_arcade.glb"), build_kamfinsa_arcade),
        ("WorkingtonFoundryHall", os.path.join(OUT_SOUTHERTON, "workington_foundry_hall.glb"), build_workington_foundry_hall),
        ("SouthertonGrainSilos", os.path.join(OUT_SOUTHERTON, "southerton_grain_silos.glb"), build_southerton_grain_silos),
        ("MsasaGantryCrane", os.path.join(OUT_GREENDALE, "msasa_gantry_crane.glb"), build_msasa_gantry_crane),
    ]

    for scene_name, out_path, builder_fn in jobs:
        b = builder_fn(mat_lib, custom_mats)
        b.export_glb(out_path, scene_name, mat_lib)
        info = verify_glb(out_path)
        print(
            f"[OK] {scene_name}: {info['tris']:,} tris | {info['textures']} PBR textures "
            f"({info['materials']} mats) | {info['size_kb']} KB | dims={info['dims_m']} m | min_y={info['min_y']} -> {out_path}"
        )


if __name__ == "__main__":
    main()
