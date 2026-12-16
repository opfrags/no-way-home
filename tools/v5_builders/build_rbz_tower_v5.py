#!/usr/bin/env python3
"""
V5 True Replica PBR Builder for the Reserve Bank of Zimbabwe (RBZ) Tower
(Samora Machel Ave, Harare — 28 stories, ~120m + stepped crown & spire).

Reference-locked features:
  - Tall octagonal/chamfered blue-mirror glass tower framed by bold vertical
    light-granite/concrete structural piers/fins on all elevations, with
    horizontal floor spandrel bands and dark-tinted glazing mullions.
  - Raised open-air colonnade podium with tall perimeter granite columns,
    recessed dark vestibule/entrance, and a clean blue/white
    "RESERVE BANK OF ZIMBABWE" signage band above the recessed podium void.
  - Stepped octagonal dark crown with 3D rooftop mechanical louvers and spire,
    sitting on a paved granite forecourt plaza (NO grass).

Target triangle budget: 30,000 - 55,000 triangles.
Output: /working_dir/c_3751b31ea6c1fd78/v5_staging/landmarks/rbz_tower.glb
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
    png_bytes,
)

OUT_GLB = "/working_dir/c_3751b31ea6c1fd78/v5_staging/landmarks/rbz_tower.glb"
CINZEL_BOLD = "/usr/share/fonts/truetype/remy-style-packs/Cinzel-Bold.ttf"
DEJAVU_BOLD = "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf"


def pack_pbr(
    albedo: np.ndarray,
    height: np.ndarray,
    rough: np.ndarray,
    metal: np.ndarray,
    strength: float = 2.4,
):
    h, w = height.shape
    alb_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(height, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(alb_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def register_rbz_v5_materials(b: ArchitecturalBuilder, size: int = 512):
    rng = np.random.default_rng(504)
    y, x = np.mgrid[0:size, 0:size]

    # 1. Light-Granite / Architectural Precast Concrete (bold vertical piers, fins, columns, spandrel bands)
    sy = ((y % 64) < 3).astype(np.float32)
    sx = ((x % 128) < 3).astype(np.float32)
    joint = np.clip(sx + sy, 0.0, 1.0)
    pvar = rng.normal(0.0, 0.022, (8, 4))[(y // 64) % 8, (x // 128) % 4]
    speck = rng.normal(0.0, 0.020, (size, size))
    fine_grain = 0.012 * np.sin(x * 0.25) * np.cos(y * 0.25)
    c_base = np.where(joint > 0.5, 0.28, 0.48 + pvar + speck + fine_grain)
    alb = np.stack([c_base * 1.00, c_base * 0.99, c_base * 0.96], axis=-1)
    h = np.where(joint > 0.5, 0.22, 0.80 + speck * 1.3)
    rough = np.where(joint > 0.5, 0.86, np.clip(0.50 + speck * 1.5, 0.38, 0.66))
    metal = np.where(joint > 0.5, 0.0, 0.04)
    b.register_custom_material("light_granite", pack_pbr(alb, h, rough, metal, 2.5))

    # 2. Blue-Mirror Curtain Glass (reflective cobalt/sky-blue glass with subtle spandrel & blind depth)
    px = (x % 64) < 3
    py = (y % 128) < 4
    spandrel = (y % 128) > 96
    frame = px | py
    sky = 0.20 * (1.0 - (y % 128) / 128.0)
    cloud = 0.025 * np.sin(x * 0.024 + y * 0.016) * np.cos(x * 0.015 - y * 0.020)
    blinds = 0.018 * np.sin(y * 0.52)
    lit = (((x // 64) * 7 + (y // 128) * 13) % 7 == 0).astype(np.float32) * 0.05
    r = np.where(frame, 0.05, np.where(spandrel, 0.04, 0.08 + sky * 0.32 + lit * 0.40 + cloud + blinds))
    g = np.where(frame, 0.06, np.where(spandrel, 0.08, 0.22 + sky * 0.52 + lit * 0.35 + cloud + blinds))
    b_ch = np.where(frame, 0.08, np.where(spandrel, 0.16, 0.44 + sky * 0.72 + lit * 0.18 + cloud + blinds))
    alb = np.stack([r, g, b_ch], axis=-1)
    h = np.where(frame, 0.90, np.where(spandrel, 0.64, 0.45))
    rough = np.where(frame, 0.32, np.where(spandrel, 0.14, 0.05))
    metal = np.where(frame, 0.80, np.where(spandrel, 0.42, 0.44))
    b.register_custom_material("blue_mirror_glass", pack_pbr(alb, h, rough, metal, 2.0))

    # 3. Dark-Tinted Glazing Mullions & Anodized Curtain Frames
    br = rng.normal(0.0, 0.010, (size, 1)) + rng.normal(0.0, 0.006, (size, size))
    alb = np.stack([0.08 + br, 0.09 + br, 0.11 + br], axis=-1)
    b.register_custom_material(
        "dark_mullion",
        pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.32 + br, 0.20, 0.45), np.full((size, size), 0.82), 1.4),
    )

    # 4. Recessed Dark Vestibule Glass (deep dark charcoal-blue tinted lobby glazing)
    r_v = np.where(frame, 0.05, 0.03 + sky * 0.12 + cloud * 0.5)
    g_v = np.where(frame, 0.05, 0.05 + sky * 0.16 + cloud * 0.5)
    b_v = np.where(frame, 0.06, 0.09 + sky * 0.24 + cloud * 0.5)
    alb_v = np.stack([r_v, g_v, b_v], axis=-1)
    b.register_custom_material(
        "vestibule_dark_glass",
        pack_pbr(alb_v, h, np.where(frame, 0.32, 0.06), np.where(frame, 0.82, 0.32), 1.6),
    )

    # 5. Stepped Octagonal Dark Crown Cladding & Louver Metal (deep slate-charcoal)
    seam_x = (x % 64) < 2
    seam_y = (y % 64) < 2
    s_j = seam_x | seam_y
    n2 = rng.normal(0.0, 0.012, (size, size))
    cb = np.where(s_j, 0.07, 0.14 + n2)
    alb = np.stack([cb * 0.94, cb * 0.97, cb * 1.06], axis=-1)
    b.register_custom_material(
        "crown_dark_metal",
        pack_pbr(alb, np.where(s_j, 0.26, 0.78 + n2), np.where(s_j, 0.65, 0.34), np.where(s_j, 0.45, 0.78), 2.2),
    )

    # 6. Paved Granite Forecourt Plaza (multi-tone light & medium grey honed granite pavers, NO grass)
    p_j = (x % 64 < 3) | (y % 64 < 3)
    pv = rng.normal(0.0, 0.030, (8, 8))[(y // 64) % 8, (x // 64) % 8]
    gr = rng.normal(0.0, 0.016, (size, size))
    pb = np.where(p_j, 0.20, 0.36 + pv + gr)
    alb = np.stack([pb * 1.00, pb * 0.99, pb * 0.97], axis=-1)
    b.register_custom_material(
        "plaza_granite",
        pack_pbr(alb, np.where(p_j, 0.20, 0.80 + gr), np.where(p_j, 0.90, 0.72), np.zeros((size, size)), 2.6),
    )

    # 7. Darker Granite Accent Paver Band (forecourt approach borders & step risers)
    pb2 = np.where(p_j, 0.14, 0.25 + pv * 0.8 + gr)
    alb2 = np.stack([pb2 * 0.98, pb2 * 0.99, pb2 * 1.02], axis=-1)
    b.register_custom_material(
        "plaza_granite_dark",
        pack_pbr(alb2, np.where(p_j, 0.20, 0.78 + gr), np.where(p_j, 0.90, 0.68), np.zeros((size, size)), 2.5),
    )

    # 8. Clean Blue/White "RESERVE BANK OF ZIMBABWE" Signage Band (1024x256)
    sw, sh_img = 1024, 256
    s_img = Image.new("RGB", (sw, sh_img), (16, 54, 118))  # Clean RBZ royal-navy blue
    sdraw = ImageDraw.Draw(s_img)
    # Subtle top/bottom white architectural accent stripes
    sdraw.rectangle([0, 0, sw, 10], fill=(240, 244, 250))
    sdraw.rectangle([0, sh_img - 10, sw, sh_img], fill=(240, 244, 250))
    sdraw.rectangle([12, 16, sw - 13, sh_img - 17], outline=(215, 226, 242), width=3)

    font = None
    for fpath in (DEJAVU_BOLD, CINZEL_BOLD):
        if os.path.exists(fpath):
            try:
                font = ImageFont.truetype(fpath, 50)
                break
            except Exception:
                pass
    if font is None:
        font = ImageFont.load_default()

    title = "RESERVE BANK OF ZIMBABWE"
    tb = sdraw.textbbox((0, 0), title, font=font)
    tx = (sw - (tb[2] - tb[0])) // 2
    ty = (sh_img - (tb[3] - tb[1])) // 2 - 4
    sdraw.text((tx, ty), title, fill=(252, 253, 255), font=font)

    mask = Image.new("L", (sw, sh_img), 0)
    mdraw = ImageDraw.Draw(mask)
    mdraw.rectangle([12, 16, sw - 13, sh_img - 17], outline=200, width=3)
    mdraw.text((tx, ty), title, fill=255, font=font)
    m_arr = np.array(mask, dtype=np.float32) / 255.0

    b.register_custom_material(
        "rbz_sign_blue_white",
        pack_pbr(
            np.array(s_img, dtype=np.float32) / 255.0,
            0.50 + 0.40 * m_arr,
            np.clip(0.36 - 0.16 * m_arr, 0.15, 0.50),
            np.full((sh_img, sw), 0.12),
            2.4,
        ),
    )

    # 9. Ceremonial Zimbabwe Flag (512x256)
    fw, fh = 512, 256
    f_img = Image.new("RGB", (fw, fh), (255, 255, 255))
    fdraw = ImageDraw.Draw(f_img)
    stripes = [
        (36, 128, 62), (246, 200, 32), (206, 36, 40), (26, 28, 32),
        (206, 36, 40), (246, 200, 32), (36, 128, 62),
    ]
    sh = fh / 7.0
    for i, scol in enumerate(stripes):
        fdraw.rectangle([0, int(i * sh), fw, int((i + 1) * sh) + 1], fill=scol)
    tri_x = int(fw * 0.34)
    fdraw.polygon([(0, 0), (tri_x + 10, fh // 2), (0, fh)], fill=(20, 22, 26))
    fdraw.polygon([(0, 12), (tri_x - 8, fh // 2), (0, fh - 12)], fill=(248, 248, 248))
    cx_s, cy_s = int(tri_x * 0.36), fh // 2
    star_pts = [
        (cx_s + (34 if k % 2 == 0 else 14) * math.cos(math.radians(-90 + k * 36)),
         cy_s + (34 if k % 2 == 0 else 14) * math.sin(math.radians(-90 + k * 36)))
        for k in range(10)
    ]
    fdraw.polygon(star_pts, fill=(210, 34, 38))
    fdraw.ellipse([cx_s - 12, cy_s - 14, cx_s + 12, cy_s + 14], fill=(244, 198, 42))
    f_arr = np.array(f_img, dtype=np.float32) / 255.0
    fx_g = np.linspace(0, 1, fw)[None, :]
    f_arr = np.clip(f_arr + 0.08 * np.sin(fx_g * 14.0)[:, :, None], 0.0, 1.0)
    f_h = np.broadcast_to(0.5 + 0.3 * np.sin(fx_g * 14.0), (fh, fw)).copy()
    b.register_custom_material("zimbabwe_flag", pack_pbr(f_arr, f_h, np.full((fh, fw), 0.72), np.zeros((fh, fw)), 1.8))


def add_upright_uv_quad(b: ArchitecturalBuilder, mat: str, p0, p1, p2, p3, u0=0.0, u1=1.0, v0=1.0, v1=0.0):
    pos, norm, uv, idx = b._b(mat)
    a, c0, c1, d = np.array(p0, float), np.array(p1, float), np.array(p2, float), np.array(p3, float)
    n = np.cross(c0 - a, d - a)
    ln = np.linalg.norm(n)
    if ln < 1e-8:
        return
    n /= ln
    base = len(pos)
    pos.extend([a, c0, c1, d])
    norm.extend([n, n, n, n])
    uv.extend([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
    idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])


def add_oriented_box(
    b: ArchitecturalBuilder,
    mat: str,
    cx: float, cy: float, cz: float,
    sx: float, sy: float, sz: float,
    yaw_rad: float,
    uv_scale: float = 0.25,
):
    """Adds a box rotated around the Y axis by yaw_rad."""
    hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
    c, s = math.cos(yaw_rad), math.sin(yaw_rad)

    def xform(lx, ly, lz):
        return (cx + lx * c - lz * s, cy + ly, cz + lx * s + lz * c)

    p000 = xform(-hx, -hy, -hz)
    p100 = xform(+hx, -hy, -hz)
    p101 = xform(+hx, -hy, +hz)
    p001 = xform(-hx, -hy, +hz)
    p010 = xform(-hx, +hy, -hz)
    p110 = xform(+hx, +hy, -hz)
    p111 = xform(+hx, +hy, +hz)
    p011 = xform(-hx, +hy, +hz)

    b.add_quad(mat, p001, p101, p111, p011, uv_scale)
    b.add_quad(mat, p100, p000, p010, p110, uv_scale)
    b.add_quad(mat, p101, p100, p110, p111, uv_scale)
    b.add_quad(mat, p000, p001, p011, p010, uv_scale)
    b.add_quad(mat, p011, p111, p110, p010, uv_scale)
    b.add_quad(mat, p000, p100, p101, p001, uv_scale)


def add_tapered_octagonal_frustum(
    b: ArchitecturalBuilder, mat: str, cx: float, y0: float, cz: float,
    rx0: float, rz0: float, rx1: float, rz1: float, height: float,
    chamfer: float = 0.28, uv_scale: float = 0.20, cap_top: bool = True,
):
    y1 = y0 + height

    def oct_pts(rx, rz):
        dx, dz = rx * (1.0 - chamfer), rz * (1.0 - chamfer)
        return [
            (cx - dx, cz + rz), (cx + dx, cz + rz), (cx + rx, cz + dz), (cx + rx, cz - dz),
            (cx + dx, cz - rz), (cx - dx, cz - rz), (cx - rx, cz - dz), (cx - rx, cz + dz),
        ]

    p_bot, p_top = oct_pts(rx0, rz0), oct_pts(rx1, rz1)
    for i in range(8):
        j = (i + 1) % 8
        b.add_quad(mat, (p_bot[i][0], y0, p_bot[i][1]), (p_bot[j][0], y0, p_bot[j][1]),
                   (p_top[j][0], y1, p_top[j][1]), (p_top[i][0], y1, p_top[i][1]), uv_scale)
    if cap_top and rx1 > 1e-4 and rz1 > 1e-4:
        pos, norm, uv, idx = b._b(mat)
        c_idx = len(pos)
        pos.append(np.array([cx, y1, cz], dtype=float))
        norm.append(np.array([0.0, 1.0, 0.0], dtype=float))
        uv.append((0.5, 0.5))
        for px, pz in p_top:
            pos.append(np.array([px, y1, pz], dtype=float))
            norm.append(np.array([0.0, 1.0, 0.0], dtype=float))
            uv.append(((px - cx) * uv_scale, (pz - cz) * uv_scale))
        for i in range(8):
            idx.extend([c_idx, c_idx + 1 + i, c_idx + 1 + (i + 1) % 8])


def add_octagonal_parapet(
    b: ArchitecturalBuilder, mat: str, cx: float, y0: float, cz: float,
    rx: float, rz: float, thickness: float, height: float, chamfer: float = 0.28, uv_scale: float = 0.24,
):
    y1 = y0 + height

    def oct_pts(r_x, r_z):
        dx, dz = r_x * (1.0 - chamfer), r_z * (1.0 - chamfer)
        return [
            (cx - dx, cz + r_z), (cx + dx, cz + r_z), (cx + r_x, cz + dz), (cx + r_x, cz - dz),
            (cx + dx, cz - r_z), (cx - dx, cz - r_z), (cx - r_x, cz - dz), (cx - r_x, cz + dz),
        ]

    outer, inner = oct_pts(rx, rz), oct_pts(rx - thickness, rz - thickness)
    for i in range(8):
        j = (i + 1) % 8
        b.add_quad(mat, (outer[i][0], y0, outer[i][1]), (outer[j][0], y0, outer[j][1]),
                   (outer[j][0], y1, outer[j][1]), (outer[i][0], y1, outer[i][1]), uv_scale)
        b.add_quad(mat, (inner[j][0], y0, inner[j][1]), (inner[i][0], y0, inner[i][1]),
                   (inner[i][0], y1, inner[i][1]), (inner[j][0], y1, inner[j][1]), uv_scale)
        b.add_quad(mat, (outer[i][0], y1, outer[i][1]), (outer[j][0], y1, outer[j][1]),
                   (inner[j][0], y1, inner[j][1]), (inner[i][0], y1, inner[i][1]), uv_scale)


def add_waving_flag(b: ArchitecturalBuilder, mat: str, fx: float, y_top: float, fz: float, width: float = 2.4, height: float = 1.32):
    segs = 5
    y_bot = y_top - height
    for s in range(segs):
        t0, t1 = s / float(segs), (s + 1) / float(segs)
        x0, x1 = fx + 0.08 + t0 * width, fx + 0.08 + t1 * width
        z0, z1 = fz + 0.14 * math.sin(t0 * math.pi * 1.8), fz + 0.14 * math.sin(t1 * math.pi * 1.8)
        add_upright_uv_quad(b, mat, (x0, y_bot, z0), (x1, y_bot, z1), (x1, y_top, z1), (x0, y_top, z0), u0=t0, u1=t1)
        add_upright_uv_quad(b, mat, (x1, y_bot, z1 - 0.025), (x0, y_bot, z0 - 0.025), (x0, y_top, z0 - 0.025), (x1, y_top, z1 - 0.025), u0=t1, u1=t0)


def build_forecourt_plaza(b: ArchitecturalBuilder):
    """Paved granite forecourt plaza (NO grass), approach steps, bollards, flagpoles, civic lamps."""
    # Samora Machel Ave asphalt apron & granite curb
    b.add_box("asphalt", 0.0, 0.02, 31.5, 76.0, 0.04, 10.0, 0.12)
    b.add_box("plaza_granite_dark", 0.0, 0.12, 26.3, 74.0, 0.24, 0.55, 0.28)

    # Lower forecourt granite terrace (y=0.0..0.30)
    b.add_box("plaza_granite", 0.0, 0.15, 0.0, 70.0, 0.30, 52.0, 0.16)

    # 4-step ceremonial granite approach stairs along +Z (Samora Machel Ave)
    for si in range(4):
        sy_top = 0.30 + (si + 1) * 0.0375
        sz_step = 22.8 - si * 0.55
        b.add_box("plaza_granite_dark", 0.0, sy_top - 0.015, sz_step, 38.0 - si * 1.2, 0.03, 0.52, 0.24)
        b.add_box("light_granite", 0.0, sy_top, sz_step + 0.24, 38.0 - si * 1.2, 0.012, 0.06, 0.30)
    b.add_box("plaza_granite", 0.0, 0.375, 0.0, 58.0, 0.15, 42.0, 0.18)

    # Geometric granite paving inlay bands around the colonnade footprint
    b.add_box("plaza_granite_dark", 0.0, 0.46, 17.5, 36.0, 0.02, 0.75, 0.25)
    b.add_box("plaza_granite_dark", 0.0, 0.46, -17.5, 36.0, 0.02, 0.75, 0.25)
    b.add_box("plaza_granite_dark", -19.5, 0.46, 0.0, 0.75, 0.02, 35.0, 0.25)
    b.add_box("plaza_granite_dark", 19.5, 0.46, 0.0, 0.75, 0.02, 35.0, 0.25)
    # Central ceremonial granite walkway to vestibule
    b.add_box("plaza_granite_dark", 0.0, 0.46, 16.5, 9.6, 0.02, 12.0, 0.22)
    for wz in np.linspace(11.5, 21.5, 6):
        b.add_box("light_granite", 0.0, 0.475, wz, 9.8, 0.02, 0.25, 0.30)

    # 6 ceremonial Zimbabwe flagpoles flanking Samora Machel Ave approach
    for fx, h_pole in ((-15.5, 11.5), (-12.8, 12.5), (-10.1, 13.5), (10.1, 13.5), (12.8, 12.5), (15.5, 11.5)):
        fz = 23.6
        b.add_cylinder("light_granite", fx, 0.30, fz, 0.58, 0.46, 0.45, 16)
        b.add_cylinder("brushed_steel", fx, 0.75, fz, 0.11, 0.055, h_pole, 12)
        b.add_cylinder("curtain_glass_gold", fx, 0.75 + h_pole, fz, 0.14, 0.04, 0.24, 12)
        add_waving_flag(b, "zimbabwe_flag", fx, 0.75 + h_pole - 0.15, fz, width=2.4, height=1.32)

    # Security granite-and-steel bollards lining Samora Machel Ave frontage
    for bx in np.linspace(-31.0, 31.0, 25):
        if abs(bx) < 4.2:
            continue
        b.add_cylinder("light_granite", bx, 0.30, 25.4, 0.16, 0.14, 0.85, 12)
        b.add_cylinder("dark_mullion", bx, 1.15, 25.4, 0.16, 0.11, 0.12, 12)

    # Paved granite seating/planter plinths (pure granite architectural blocks, NO grass)
    for tx, tz in ((-26.0, 18.0), (26.0, 18.0), (-26.0, 2.0), (26.0, 2.0)):
        b.add_box("plaza_granite_dark", tx, 0.55, tz, 4.6, 0.50, 4.6, 0.24)
        b.add_box("light_granite", tx, 0.82, tz, 4.8, 0.10, 4.8, 0.26)

    # 8 Harare civic streetlamps around the granite plaza
    for lx, lz in ((-30.0, 24.4), (-19.0, 24.4), (19.0, 24.4), (30.0, 24.4), (-30.0, -10.0), (30.0, -10.0), (-30.0, 7.0), (30.0, 7.0)):
        b.add_streetlamp(lx, 0.30, lz, height=5.8)


def build_raised_colonnade_podium(b: ArchitecturalBuilder):
    """
    Raised open-air colonnade podium (y=0.45..13.8m):
      - Tall perimeter light-granite columns on all elevations
      - Recessed dark vestibule/entrance with dark-tinted glass & dark mullions
      - Clean blue/white "RESERVE BANK OF ZIMBABWE" signage band above the recessed podium void
    """
    y0 = 0.45
    y_soffit = 11.20
    y_deck_top = 14.00
    rx, rz = 16.0, 14.0
    chamfer = 0.28
    dx, dz = rx * (1.0 - chamfer), rz * (1.0 - chamfer)

    # 1. Recessed Dark Vestibule Volume (x=-11.2..+11.2, z=-9.2..+9.2, y=0.45..9.8m)
    vx, vz = 11.2, 9.2
    vy_top = 9.80
    # Dark interior lobby core behind glass so vestibule reads deeply recessed & dark
    b.add_box("crown_dark_metal", 0.0, 0.5 * (y0 + vy_top), 0.0, vx * 2.0 - 0.5, vy_top - y0 - 0.2, vz * 2.0 - 0.5, 0.25)
    # Recessed dark vestibule glass curtain envelope
    b.add_box("vestibule_dark_glass", 0.0, 0.5 * (y0 + vy_top), 0.0, vx * 2.0, vy_top - y0, vz * 2.0, 0.20)
    # Dark-tinted vertical & horizontal mullions around the recessed vestibule
    for mx in np.linspace(-vx, vx, 11):
        b.add_box("dark_mullion", mx, 0.5 * (y0 + vy_top), vz + 0.08, 0.14, vy_top - y0, 0.18, 0.4)
        b.add_box("dark_mullion", mx, 0.5 * (y0 + vy_top), -vz - 0.08, 0.14, vy_top - y0, 0.18, 0.4)
    for mz in np.linspace(-vz, vz, 9):
        b.add_box("dark_mullion", vx + 0.08, 0.5 * (y0 + vy_top), mz, 0.18, vy_top - y0, 0.14, 0.4)
        b.add_box("dark_mullion", -vx - 0.08, 0.5 * (y0 + vy_top), mz, 0.18, vy_top - y0, 0.14, 0.4)
    for my in (y0 + 3.4, y0 + 6.4, vy_top - 0.15):
        b.add_box("dark_mullion", 0.0, my, vz + 0.08, vx * 2.0 + 0.18, 0.16, 0.18, 0.4)
        b.add_box("dark_mullion", 0.0, my, -vz - 0.08, vx * 2.0 + 0.18, 0.16, 0.18, 0.4)
        b.add_box("dark_mullion", vx + 0.08, my, 0.0, 0.18, 0.16, vz * 2.0 + 0.18, 0.4)
        b.add_box("dark_mullion", -vx - 0.08, my, 0.0, 0.18, 0.16, vz * 2.0 + 0.18, 0.4)

    # Recessed monumental dark-metal entrance portal & projecting canopy on +Z
    b.add_box("dark_mullion", 0.0, y0 + 1.85, vz + 0.35, 6.2, 3.7, 0.70, 0.35)
    b.add_box("vestibule_dark_glass", 0.0, y0 + 1.65, vz + 0.72, 4.8, 3.2, 0.08, 0.3)
    b.add_box("dark_mullion", 0.0, y0 + 1.65, vz + 0.75, 0.16, 3.2, 0.12, 0.4)
    # Entrance canopy
    b.add_box("dark_mullion", 0.0, y0 + 4.10, vz + 2.2, 10.6, 0.48, 4.4, 0.30)
    b.add_box("light_granite", 0.0, y0 + 4.42, vz + 2.2, 10.8, 0.18, 4.6, 0.30)

    # 2. Tall Perimeter Light-Granite Colonnade Columns (y=0.45..11.20m)
    col_positions = [
        # Front (+Z) colonnade flanking entrance
        (-6.2, rz), (6.2, rz),
        # Back (-Z) colonnade
        (-6.2, -rz), (0.0, -rz), (6.2, -rz),
        # East (+X) colonnade
        (rx, -4.5), (rx, 4.5),
        # West (-X) colonnade
        (-rx, -4.5), (-rx, 4.5),
    ]
    col_h = y_soffit - y0
    for cx, cz in col_positions:
        # Stepped granite base plinth
        b.add_octagonal_prism("plaza_granite_dark", cx, y0, cz, 1.05, 1.05, 0.75, chamfer=0.28, uv_scale=0.25)
        b.add_octagonal_prism("light_granite", cx, y0 + 0.75, cz, 0.90, 0.90, 0.45, chamfer=0.28, uv_scale=0.25)
        # Tall fluted/octagonal granite column shaft + 8 vertical architectural ribs
        b.add_cylinder("light_granite", cx, y0 + 1.20, cz, 0.78, 0.72, col_h - 2.00, segs=16, uv_scale=0.22)
        for fi in range(8):
            fa = fi * math.pi / 4.0
            add_oriented_box(
                b, "light_granite",
                cx + 0.76 * math.cos(fa), y0 + 1.20 + (col_h - 2.00) * 0.5, cz + 0.76 * math.sin(fa),
                0.14, col_h - 2.10, 0.14, yaw_rad=-fa, uv_scale=0.25,
            )
        # Column capital haunch + necking ring
        b.add_octagonal_prism("dark_mullion", cx, y_soffit - 0.92, cz, 0.92, 0.92, 0.12, chamfer=0.28, uv_scale=0.30)
        b.add_octagonal_prism("light_granite", cx, y_soffit - 0.80, cz, 0.98, 0.98, 0.80, chamfer=0.28, uv_scale=0.25)

    # Coffered granite beam grid on the colonnade soffit underside
    for bx in (-11.2, -6.2, 0.0, 6.2, 11.2):
        b.add_box("light_granite", bx, y_soffit - 0.14, 0.0, 0.55, 0.28, 27.2, 0.22)
    for bz in (-9.2, -4.5, 4.5, 9.2):
        b.add_box("light_granite", 0.0, y_soffit - 0.14, bz, 31.2, 0.28, 0.55, 0.22)

    # 3. Structural Transfer Deck / Open-Air Colonnade Soffit (y=11.20..14.00m)
    b.add_octagonal_prism("light_granite", 0.0, y_soffit, 0.0, rx - 0.05, rz - 0.05, y_deck_top - y_soffit, chamfer, 0.20)
    # Recessed dark-mullion shadow reveal & perimeter cornice band on transfer deck
    b.add_octagonal_prism("dark_mullion", 0.0, y_soffit + 0.35, 0.0, rx + 0.06, rz + 0.06, 0.26, chamfer, 0.30)
    b.add_octagonal_prism("dark_mullion", 0.0, y_deck_top - 0.42, 0.0, rx + 0.08, rz + 0.08, 0.34, chamfer, 0.30)

    # 4. Clean Blue/White "RESERVE BANK OF ZIMBABWE" Signage Band above the recessed podium void (+Z)
    # Mounted cleanly across the front transfer fascia (y=11.55..13.45, z=rz + 0.22)
    sign_w = 18.4
    sign_h = 2.05
    sign_y0 = y_soffit + 0.45
    sign_y1 = sign_y0 + sign_h
    sign_z = rz + 0.26
    # Beveled dark-metal architectural sign backing box
    b.add_box("dark_mullion", 0.0, 0.5 * (sign_y0 + sign_y1), sign_z - 0.12, sign_w + 0.36, sign_h + 0.24, 0.24, 0.3)
    add_upright_uv_quad(
        b, "rbz_sign_blue_white",
        (-sign_w * 0.5, sign_y0, sign_z + 0.02),
        (sign_w * 0.5, sign_y0, sign_z + 0.02),
        (sign_w * 0.5, sign_y1, sign_z + 0.02),
        (-sign_w * 0.5, sign_y1, sign_z + 0.02),
    )


def build_octagonal_tower_shaft(b: ArchitecturalBuilder):
    """
    28-story octagonal/chamfered blue-mirror glass tower (y=14.0..114.8m):
      - 8 bold vertical light-granite corner mega-piers rising unbroken from y=0.45..115.4m
      - Intermediate vertical light-granite structural fins on all 4 main elevations
      - Blue-mirror glass curtain wall with horizontal floor spandrel bands & dark-tinted mullions
        on ALL 8 faces (including all 4 diagonal chamfer faces!)
    """
    rx, rz = 16.0, 14.0
    chamfer = 0.28
    dx, dz = rx * (1.0 - chamfer), rz * (1.0 - chamfer)  # 11.52, 10.08

    y_plaza = 0.45
    y_soffit = 11.20
    y_shaft_bot = 14.00
    num_floors = 28
    floor_h = 3.60
    shaft_h = num_floors * floor_h  # 100.80m
    y_shaft_top = y_shaft_bot + shaft_h  # 114.80m

    # 1. Eight Monumental Unbroken Vertical Light-Granite Corner Mega-Piers (y=0.45..115.4m)
    pier_pts = [
        (-dx, rz), (dx, rz),
        (rx, dz), (rx, -dz),
        (dx, -rz), (-dx, -rz),
        (-rx, -dz), (-rx, dz),
    ]
    pier_h = (y_shaft_top + 0.60) - y_plaza
    for px, pz in pier_pts:
        # Base plinth
        b.add_octagonal_prism("plaza_granite_dark", px, y_plaza, pz, 1.55, 1.55, 0.90, chamfer=0.30, uv_scale=0.22)
        b.add_octagonal_prism("light_granite", px, y_plaza + 0.90, pz, 1.40, 1.40, 0.70, chamfer=0.30, uv_scale=0.22)
        # Main unbroken vertical mega-pier shaft
        b.add_octagonal_prism("light_granite", px, y_plaza + 1.60, pz, 1.24, 1.24, pier_h - 1.60, chamfer=0.30, uv_scale=0.18)
        # Outer vertical architectural fin projection along radial angle
        ang = math.atan2(pz, px)
        add_oriented_box(
            b, "light_granite",
            px + 0.48 * math.cos(ang),
            y_plaza + 1.60 + (pier_h - 1.60) * 0.5,
            pz + 0.48 * math.sin(ang),
            0.88, pier_h - 1.80, 0.88,
            yaw_rad=-ang, uv_scale=0.20,
        )
        # Transfer haunch collar at soffit
        b.add_octagonal_prism("light_granite", px, y_soffit - 0.85, pz, 1.52, 1.52, 0.85, chamfer=0.30, uv_scale=0.22)

    # 2. Bold Vertical Light-Granite Structural Fins on Cardinal Elevations (y=14.0..115.2m)
    # 2 intermediate bold granite fins on N/S faces and 2 on E/W faces
    for fx in (-3.84, 3.84):
        for sign in (-1.0, 1.0):
            b.add_box("light_granite", fx, y_shaft_bot + shaft_h * 0.5, sign * (rz - 0.05), 0.92, shaft_h + 0.40, 1.10, 0.20)
            b.add_box("dark_mullion", fx, y_shaft_bot + shaft_h * 0.5, sign * (rz + 0.52), 0.22, shaft_h + 0.40, 0.14, 0.30)
    for fz in (-3.36, 3.36):
        for sign in (-1.0, 1.0):
            b.add_box("light_granite", sign * (rx - 0.05), y_shaft_bot + shaft_h * 0.5, fz, 1.10, shaft_h + 0.40, 0.92, 0.20)
            b.add_box("dark_mullion", sign * (rx + 0.52), y_shaft_bot + shaft_h * 0.5, fz, 0.14, shaft_h + 0.40, 0.22, 0.30)

    # 3. Continuous 28-Story Blue-Mirror Glass Curtain Shaft
    b.add_octagonal_prism("blue_mirror_glass", 0.0, y_shaft_bot, 0.0, rx - 0.46, rz - 0.46, shaft_h, chamfer, 0.14)

    # 4. 28 Horizontal Floor Spandrel Bands (light granite + dark-tinted reveal) + Mechanical Louver Floors
    for f in range(num_floors + 1):
        fy = y_shaft_bot + f * floor_h
        if f < num_floors:
            if f in (13, 26):
                # Flush mechanical louver floors with dark recessed core & angled dark-metal louver rings
                b.add_octagonal_prism("crown_dark_metal", 0.0, fy + 0.12, 0.0, rx - 0.32, rz - 0.32, floor_h - 0.24, chamfer, 0.30)
                for lb in range(6):
                    b.add_octagonal_prism("dark_mullion", 0.0, fy + 0.32 + lb * 0.52, 0.0, rx - 0.14, rz - 0.14, 0.16, chamfer, 0.35)
            else:
                # Light-granite horizontal floor spandrel band + dark-tinted spandrel shadow line
                b.add_octagonal_prism("light_granite", 0.0, fy, 0.0, rx - 0.22, rz - 0.22, 0.52, chamfer, 0.26)
                b.add_octagonal_prism("dark_mullion", 0.0, fy + 0.52, 0.0, rx - 0.30, rz - 0.30, 0.18, chamfer, 0.30)

    # 5. Dark-Tinted Vertical Mullions & Per-Floor Horizontal Transoms on ALL 8 Elevations
    ns_mxs = np.linspace(-dx + 1.2, dx - 1.2, 13)
    ew_mzs = np.linspace(-dz + 1.2, dz - 1.2, 11)
    for mx in ns_mxs:
        if abs(abs(mx) - 3.84) < 0.45:
            continue
        for sign in (-1.0, 1.0):
            b.add_box("dark_mullion", mx, y_shaft_bot + shaft_h * 0.5, sign * (rz - 0.32), 0.14, shaft_h - 0.10, 0.28, 0.35)
    for mz in ew_mzs:
        if abs(abs(mz) - 3.36) < 0.45:
            continue
        for sign in (-1.0, 1.0):
            b.add_box("dark_mullion", sign * (rx - 0.32), y_shaft_bot + shaft_h * 0.5, mz, 0.28, shaft_h - 0.10, 0.14, 0.35)

    # Diagonal chamfer face vertical mullions (3 per diagonal face)
    diag_faces = [
        ((-dx, rz), (-rx, dz)),
        ((dx, rz), (rx, dz)),
        ((dx, -rz), (rx, -dz)),
        ((-dx, -rz), (-rx, -dz)),
    ]
    for (x0, z0), (x1, z1) in diag_faces:
        face_ang = math.atan2(z1 - z0, x1 - x0)
        for t in (0.28, 0.50, 0.72):
            mx = (x0 + (x1 - x0) * t) * 0.972
            mz = (z0 + (z1 - z0) * t) * 0.972
            add_oriented_box(
                b, "dark_mullion",
                mx, y_shaft_bot + shaft_h * 0.5, mz,
                0.16, shaft_h - 0.10, 0.26,
                yaw_rad=face_ang, uv_scale=0.35,
            )

    # Per-floor horizontal dark-tinted glazing transoms on all 28 stories (N/S, E/W, and 4 diagonal faces)
    for f in range(num_floors):
        if f in (13, 26):
            continue
        fy = y_shaft_bot + f * floor_h
        # N/S dual transoms (vision sill + upper transom)
        for ty_off in (1.35, 2.55):
            for i in range(len(ns_mxs) - 1):
                mid_x = 0.5 * (ns_mxs[i] + ns_mxs[i + 1])
                span_x = (ns_mxs[i + 1] - ns_mxs[i]) - 0.16
                for sign in (-1.0, 1.0):
                    b.add_box("dark_mullion", mid_x, fy + ty_off, sign * (rz - 0.34), span_x, 0.10, 0.22, 0.4)
            # E/W dual transoms
            for i in range(len(ew_mzs) - 1):
                mid_z = 0.5 * (ew_mzs[i] + ew_mzs[i + 1])
                span_z = (ew_mzs[i + 1] - ew_mzs[i]) - 0.16
                for sign in (-1.0, 1.0):
                    b.add_box("dark_mullion", sign * (rx - 0.34), fy + ty_off, mid_z, 0.22, 0.10, span_z, 0.4)
            # Diagonal chamfer dual transoms
            for (x0, z0), (x1, z1) in diag_faces:
                face_ang = math.atan2(z1 - z0, x1 - x0)
                face_len = math.hypot(x1 - x0, z1 - z0) * 0.70
                mx = 0.5 * (x0 + x1) * 0.972
                mz = 0.5 * (z0 + z1) * 0.972
                add_oriented_box(
                    b, "dark_mullion",
                    mx, fy + ty_off, mz,
                    face_len, 0.10, 0.22,
                    yaw_rad=face_ang, uv_scale=0.4,
                )


def build_stepped_octagonal_crown_and_spire(b: ArchitecturalBuilder):
    """
    Stepped octagonal dark crown with rooftop mechanical louvers and spire (y=114.8..136.0m):
      - Granite crown ring beam (y=114.8..115.9m)
      - Tier 1 stepped octagonal dark crown drum with 3D mechanical louver fins (y=115.9..120.2m)
      - Tier 2 stepped-in octagonal dark crown drum with 3D mechanical louver fins (y=120.2..123.4m)
      - Tier 3 penthouse cap + rooftop HVAC chillers + parapet (y=123.4..125.2m)
      - Tapered architectural spire with flanged rings & lightning mast (y=125.2..136.5m)
    """
    rx, rz = 16.0, 14.0
    chamfer = 0.28
    y_top = 114.80

    # Granite crown ring beam tying the 8 unbroken piers together
    b.add_octagonal_prism("light_granite", 0.0, y_top, 0.0, rx + 0.28, rz + 0.28, 1.10, chamfer, 0.22)
    b.add_octagonal_prism("dark_mullion", 0.0, y_top + 1.10, 0.0, rx + 0.12, rz + 0.12, 0.22, chamfer, 0.30)

    # Tier 1: Lower Stepped Octagonal Dark Crown Drum (y=116.12..120.32m)
    y_t1 = y_top + 1.32
    t1_rx0, t1_rz0 = rx - 0.15, rz - 0.15
    t1_rx1, t1_rz1 = rx - 1.60, rz - 1.40
    add_tapered_octagonal_frustum(
        b, "crown_dark_metal", 0.0, y_t1, 0.0,
        t1_rx0, t1_rz0, t1_rx1, t1_rz1,
        height=4.20, chamfer=chamfer, uv_scale=0.22, cap_top=True,
    )
    # 3D recessed mechanical louver bands + vertical louver divider ribs on Tier 1
    for k in range(5):
        frac = (k + 0.5) / 5.5
        lrx = t1_rx0 + (t1_rx1 - t1_rx0) * frac + 0.14
        lrz = t1_rz0 + (t1_rz1 - t1_rz0) * frac + 0.14
        b.add_octagonal_prism("dark_mullion", 0.0, y_t1 + 0.55 + k * 0.68, 0.0, lrx, lrz, 0.22, chamfer, 0.35)
    for lx_r in np.linspace(-t1_rx1 * 0.62, t1_rx1 * 0.62, 7):
        for sign in (-1.0, 1.0):
            b.add_box("dark_mullion", lx_r, y_t1 + 2.10, sign * (t1_rz0 - 0.55), 0.16, 3.80, 0.36, 0.35)
    for lz_r in np.linspace(-t1_rz1 * 0.62, t1_rz1 * 0.62, 5):
        for sign in (-1.0, 1.0):
            b.add_box("dark_mullion", sign * (t1_rx0 - 0.55), y_t1 + 2.10, lz_r, 0.36, 3.80, 0.16, 0.35)

    # Tier 1 cornice rim
    y_t2 = y_t1 + 4.20
    b.add_octagonal_prism("light_granite", 0.0, y_t2, 0.0, t1_rx1 + 0.18, t1_rz1 + 0.18, 0.38, chamfer, 0.26)

    # Tier 2: Upper Stepped-In Octagonal Dark Crown Drum (y=120.70..124.10m)
    y_t2_drum = y_t2 + 0.38
    t2_rx0, t2_rz0 = t1_rx1 - 1.60, t1_rz1 - 1.40
    t2_rx1, t2_rz1 = t1_rx1 - 2.80, t1_rz1 - 2.45
    add_tapered_octagonal_frustum(
        b, "crown_dark_metal", 0.0, y_t2_drum, 0.0,
        t2_rx0, t2_rz0, t2_rx1, t2_rz1,
        height=3.40, chamfer=chamfer, uv_scale=0.24, cap_top=True,
    )
    for k in range(4):
        frac = (k + 0.5) / 4.5
        lrx = t2_rx0 + (t2_rx1 - t2_rx0) * frac + 0.12
        lrz = t2_rz0 + (t2_rz1 - t2_rz0) * frac + 0.12
        b.add_octagonal_prism("dark_mullion", 0.0, y_t2_drum + 0.45 + k * 0.66, 0.0, lrx, lrz, 0.20, chamfer, 0.35)

    # Tier 2 parapet & rooftop HVAC chillers
    y_roof = y_t2_drum + 3.40
    add_octagonal_parapet(b, "crown_dark_metal", 0.0, y_roof, 0.0, t2_rx1, t2_rz1, 0.42, 0.72, chamfer, 0.25)
    b.add_hvac_unit(-4.5, y_roof, -2.6, scale=1.15)
    b.add_hvac_unit(4.5, y_roof, -2.6, scale=1.15)
    b.add_hvac_unit(-4.5, y_roof, 2.8, scale=1.05)
    b.add_hvac_unit(4.5, y_roof, 2.8, scale=1.05)

    # Tier 3: Central Octagonal Spire Plinth & Sleek Architectural Spire (y=124.10..136.5m)
    add_tapered_octagonal_frustum(
        b, "crown_dark_metal", 0.0, y_roof, 0.0,
        3.4, 3.0, 2.0, 1.8,
        height=1.80, chamfer=chamfer, uv_scale=0.25, cap_top=True,
    )
    y_spire_base = y_roof + 1.80
    # Lower flanged steel spire base
    b.add_cylinder("dark_mullion", 0.0, y_spire_base, 0.0, 0.95, 0.62, 2.40, segs=16, uv_scale=0.35)
    b.add_cylinder("brushed_steel", 0.0, y_spire_base + 2.40, 0.0, 0.78, 0.78, 0.24, segs=16, uv_scale=0.35)
    # Mid tapered spire shaft
    b.add_cylinder("brushed_steel", 0.0, y_spire_base + 2.64, 0.0, 0.52, 0.24, 5.20, segs=16, uv_scale=0.35)
    b.add_cylinder("dark_mullion", 0.0, y_spire_base + 5.20, 0.0, 0.46, 0.46, 0.18, segs=16, uv_scale=0.35)
    # Upper lightning mast needle
    b.add_cylinder("brushed_steel", 0.0, y_spire_base + 7.84, 0.0, 0.18, 0.04, 3.60, segs=12, uv_scale=0.35)


def build_rbz_tower_v5():
    b = ArchitecturalBuilder()
    mat_lib = make_material_library(size=512)
    register_rbz_v5_materials(b, size=512)

    build_forecourt_plaza(b)
    build_raised_colonnade_podium(b)
    build_octagonal_tower_shaft(b)
    build_stepped_octagonal_crown_and_spire(b)

    os.makedirs(os.path.dirname(OUT_GLB), exist_ok=True)
    tris, nbytes, ntex = b.export_glb(OUT_GLB, "Reserve_Bank_of_Zimbabwe_Tower_V5", mat_lib)
    print(f"Exported: {OUT_GLB}")
    print(f"Triangles: {tris:,}")
    print(f"Byte size: {nbytes:,} bytes ({nbytes / (1024 * 1024):.2f} MB)")
    print(f"Embedded PBR textures: {ntex} ({ntex // 3} materials x 3 maps)")
    print(f"Materials used: {', '.join(b.buckets.keys())}")


if __name__ == "__main__":
    build_rbz_tower_v5()
