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
OUT_DIR = os.path.join(SCRIPT_DIR, "assets", "blender", "avondale_mount_pleasant")
PREVIEW_DIR = os.path.join(SCRIPT_DIR, "previews")
AVONDALE_GLB = os.path.join(OUT_DIR, "avondale_clock_pavilion.glb")
UZ_HALL_GLB = os.path.join(OUT_DIR, "uz_great_hall.glb")

FONT_SANS = "/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf"
FONT_SERIF = "/usr/share/fonts/truetype/dejavu/DejaVuSerif-Bold.ttf"


# ---------------------------------------------------------------------------
# PBR Material Helpers (Sunlit Harare Palette — ZERO dark/black ground pads!)
# ---------------------------------------------------------------------------

def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_hd_sign_material(
    text: str,
    subtitle: str = "",
    bg_rgb=(238, 232, 216),
    fg_rgb=(36, 30, 24),
    border_rgb=(170, 134, 62),
    font_path=FONT_SANS,
    font_size=68,
    sub_size=24,
    w=1024,
    h=192,
    metallic=0.20,
    roughness=0.35,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    if border_rgb is not None:
        draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=5)
        draw.rectangle([18, 18, w - 19, h - 19], outline=border_rgb, width=2)
    try:
        font = ImageFont.truetype(font_path, font_size)
    except Exception:
        font = ImageFont.load_default()
    try:
        sfont = ImageFont.truetype(FONT_SERIF, sub_size)
    except Exception:
        sfont = ImageFont.load_default()

    bb = draw.textbbox((0, 0), text, font=font)
    tw, th = bb[2] - bb[0], bb[3] - bb[1]
    tx = (w - tw) // 2 - bb[0]
    ty = (int(h * 0.36 - th * 0.5) if subtitle else (h - th) // 2) - bb[1]
    draw.text((tx + 2, ty + 2), text, fill=(60, 52, 42), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)

    if subtitle:
        sb = draw.textbbox((0, 0), subtitle, font=sfont)
        sw, sh = sb[2] - sb[0], sb[3] - sb[1]
        sx = (w - sw) // 2 - sb[0]
        sy = int(h * 0.75 - sh * 0.5) - sb[1]
        draw.text((sx, sy), subtitle, fill=border_rgb if border_rgb else fg_rgb, font=sfont)

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.0)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.full((h, w), int(metallic * 255), np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_clock_face_material(size: int = 512):
    yy, xx = np.mgrid[0:size, 0:size]
    cx, cy = size // 2, size // 2
    dist = np.hypot(xx - cx, yy - cy) / (size * 0.5)
    glow = np.clip(1.0 - 0.16 * (dist ** 1.5), 0.78, 1.0)
    bg = np.stack([
        np.clip(253 * glow, 0, 255),
        np.clip(245 * glow, 0, 255),
        np.clip(220 * glow, 0, 255),
    ], axis=-1).astype(np.uint8)
    img = Image.fromarray(bg)
    draw = ImageDraw.Draw(img)

    draw.ellipse([10, 10, size - 11, size - 11], outline=(46, 36, 26), width=14)
    draw.ellipse([26, 26, size - 27, size - 27], outline=(182, 146, 66), width=6)
    draw.ellipse([50, 50, size - 51, size - 51], outline=(38, 34, 28), width=3)
    draw.ellipse([118, 118, size - 119, size - 119], outline=(182, 146, 66), width=4)

    for m in range(60):
        ang = math.radians(m * 6.0 - 90.0)
        r0 = size * (0.402 if m % 5 == 0 else 0.426)
        r1 = size * 0.452
        draw.line(
            [(cx + r0 * math.cos(ang), cy + r0 * math.sin(ang)),
             (cx + r1 * math.cos(ang), cy + r1 * math.sin(ang))],
            fill=(26, 24, 22),
            width=(5 if m % 5 == 0 else 2),
        )

    numerals = ["XII", "I", "II", "III", "IV", "V", "VI", "VII", "VIII", "IX", "X", "XI"]
    try:
        font = ImageFont.truetype(FONT_SERIF, 34)
    except Exception:
        font = ImageFont.load_default()
    r_num = size * 0.326
    for i, num in enumerate(numerals):
        ang = math.radians(i * 30.0 - 90.0)
        nx, ny = cx + r_num * math.cos(ang), cy + r_num * math.sin(ang)
        bb = draw.textbbox((0, 0), num, font=font)
        tw, th = bb[2] - bb[0], bb[3] - bb[1]
        draw.text((nx - tw / 2 - bb[0], ny - th / 2 - bb[1]), num, fill=(22, 20, 18), font=font)

    ang_h = math.radians(305.0 - 90.0)
    ang_m = math.radians(60.0 - 90.0)
    draw.line([(cx, cy), (cx + 106 * math.cos(ang_h), cy + 106 * math.sin(ang_h))], fill=(24, 22, 20), width=12)
    draw.line([(cx, cy), (cx + 150 * math.cos(ang_m), cy + 150 * math.sin(ang_m))], fill=(24, 22, 20), width=8)
    draw.ellipse([cx - 15, cy - 15, cx + 15, cy + 15], fill=(42, 34, 24))

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal((1.0 - lum).astype(np.float32), 1.5)
    mr = np.stack([
        np.full((size, size), 255, np.uint8),
        np.full((size, size), 48, np.uint8),
        np.where(lum < 0.45, 180, 24).astype(np.uint8),
    ], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_custom_pbr_materials(size: int = 512):
    rng = np.random.default_rng(808)
    y, x = np.mgrid[0:size, 0:size]
    out = {}

    # 1. Sunlit Harare Colonial Face Brick (bright warm terracotta-red with light cream mortar)
    rows, cols = 16, 8
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.045, (rows, cols))[ri % rows, ci % cols]
    gr = rng.normal(0.0, 0.018, (size, size))
    alb = np.stack([
        np.where(mortar, 0.80, 0.80 + bvar + gr),
        np.where(mortar, 0.77, 0.45 + bvar * 0.65 + gr),
        np.where(mortar, 0.71, 0.31 + bvar * 0.45 + gr),
    ], axis=-1)
    h = np.where(mortar, 0.25, 0.80 + gr * 1.3 + bvar * 0.3)
    out["colonial_brick_bright"] = pack_pbr(alb, h, np.where(mortar, 0.92, 0.78 + gr), np.zeros((size, size)), 2.8)

    # 2. Bright Warm Cream Painted Modernist Concrete (UZ Great Hall portico & Avondale trim)
    n1 = rng.normal(0.0, 0.015, (size, size))
    seam = ((y % 128) < 2) | ((x % 128) < 2)
    base = np.where(seam, 0.80, 0.90 + n1)
    alb = np.stack([base * 1.00, base * 0.97, base * 0.90], axis=-1)
    h = np.where(seam, 0.40, 0.75 + n1 * 1.4)
    out["cream_concrete_bright"] = pack_pbr(alb, h, np.clip(0.68 + n1, 0.56, 0.82), np.zeros((size, size)), 1.8)

    # 3. Real UZ Great Hall Iconic Crimson-Red Ribbed Standing-Seam Metal Roof
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    seam_r = (x % 32) < 3
    gr_r = rng.normal(0.0, 0.015, (size, size))
    alb = np.stack([
        np.where(seam_r, 0.54, 0.68 + 0.10 * rib + gr_r),
        np.where(seam_r, 0.14, 0.18 + 0.04 * rib + gr_r * 0.5),
        np.where(seam_r, 0.17, 0.22 + 0.04 * rib + gr_r * 0.5),
    ], axis=-1)
    h = np.where(seam_r, 0.92, 0.35 + 0.48 * rib)
    out["uz_crimson_roof"] = pack_pbr(alb, h, np.clip(0.38 + gr_r, 0.26, 0.52), np.full((size, size), 0.62), 3.0)

    # 4. Sunlit Harare Interlocking Brick Courtyard Paving (terracotta + warm grey mix)
    pw, ph = 32, 64
    p_m = (x % pw < 2) | (y % ph < 2)
    pi_x, pi_y = (x // pw) % 16, (y // ph) % 8
    is_red = ((pi_x + pi_y) % 2 == 0)
    pv = rng.normal(0.0, 0.028, (16, 8))[pi_x, pi_y]
    alb = np.stack([
        np.where(p_m, 0.54, np.where(is_red, 0.75 + pv, 0.70 + pv)),
        np.where(p_m, 0.52, np.where(is_red, 0.50 + pv * 0.7, 0.67 + pv)),
        np.where(p_m, 0.49, np.where(is_red, 0.42 + pv * 0.6, 0.64 + pv)),
    ], axis=-1)
    out["sunlit_paving"] = pack_pbr(alb, np.where(p_m, 0.25, 0.80 + gr), np.where(p_m, 0.92, 0.78), np.zeros((size, size)), 2.6)

    # 5. Warm Light Travertine / Sandstone Steps & Plinth
    row_h, col_w = 64, 128
    ri_s = y // row_h
    xs_s = (x + (ri_s % 2) * (col_w // 2)) % size
    ci_s = xs_s // col_w
    joint = (y % row_h < 2) | (xs_s % col_w < 2)
    sv = rng.normal(0.0, 0.022, (size // row_h + 1, size // col_w + 1))[ri_s, ci_s]
    sb = np.where(joint, 0.58, 0.81 + sv + gr)
    alb = np.stack([sb * 1.02, sb * 0.97, sb * 0.88], axis=-1)
    out["travertine_stone"] = pack_pbr(alb, np.where(joint, 0.28, 0.80 + gr * 1.5), np.where(joint, 0.90, 0.74), np.zeros((size, size)), 2.4)

    # 6. Interior Café / Shop Ceramic Floor Tile
    grout = (x % 64 < 3) | (y % 64 < 3)
    chk = (((x // 64) + (y // 64)) % 2 == 0)
    tv = rng.normal(0.0, 0.014, (size, size))
    alb = np.stack([
        np.where(grout, 0.64, np.where(chk, 0.90 + tv, 0.82 + tv)),
        np.where(grout, 0.60, np.where(chk, 0.85 + tv, 0.73 + tv)),
        np.where(grout, 0.54, np.where(chk, 0.76 + tv, 0.62 + tv)),
    ], axis=-1)
    out["interior_tile"] = pack_pbr(alb, np.where(grout, 0.30, 0.82), np.where(grout, 0.85, 0.28), np.zeros((size, size)), 2.0)

    # 7. Interior Warm Cream Plaster Wall
    pl = rng.normal(0.0, 0.012, (size, size))
    alb = np.stack([0.93 + pl, 0.90 + pl, 0.83 + pl], axis=-1)
    out["interior_plaster"] = pack_pbr(alb, 0.5 + pl * 1.8, np.full((size, size), 0.76), np.zeros((size, size)), 1.4)

    # 8. Polished Auditorium Parquet / Timber Floor
    plank = (y % 32 < 2) | (x % 128 < 2)
    wg = 0.03 * np.sin(x * 0.09 + rng.normal(0.0, 0.015, (size, size)))
    alb = np.stack([
        np.where(plank, 0.44, 0.76 + wg),
        np.where(plank, 0.32, 0.57 + wg * 0.8),
        np.where(plank, 0.20, 0.36 + wg * 0.6),
    ], axis=-1)
    out["auditorium_wood_floor"] = pack_pbr(alb, np.where(plank, 0.30, 0.78), np.full((size, size), 0.34), np.zeros((size, size)), 2.0)

    # 9. Patinated Verdigris Copper Roof (Avondale cupola & hipped roofs)
    seam_c = (x % 64) < 3
    patina = np.clip(0.55 + 0.22 * np.sin(x * 0.03 + y * 0.02) + rng.normal(0.0, 0.06, (size, size)), 0.0, 1.0)
    alb = np.stack([
        np.where(seam_c, 0.28, 0.30 * patina + 0.52 * (1.0 - patina)),
        np.where(seam_c, 0.36, 0.62 * patina + 0.38 * (1.0 - patina)),
        np.where(seam_c, 0.34, 0.54 * patina + 0.28 * (1.0 - patina)),
    ], axis=-1)
    out["copper_patina"] = pack_pbr(alb, np.where(seam_c, 0.90, 0.52 + patina * 0.16), np.clip(0.32 + 0.34 * patina, 0.24, 0.72), np.clip(0.84 - 0.28 * patina, 0.45, 0.88), 2.4)

    # 10. Bright Sunlit Campus Lawn / Planter Shrubs
    leaf = rng.normal(0.0, 0.05, (size, size))
    alb = np.stack([0.24 + leaf * 0.6, 0.54 + leaf, 0.21 + leaf * 0.5], axis=-1)
    out["campus_lawn"] = pack_pbr(alb, 0.5 + leaf * 2.5, np.full((size, size), 0.86), np.zeros((size, size)), 2.4)

    # 11. Warm Backlit Lantern / Interior Ceiling Light
    grid = (x % 64 < 3) | (y % 64 < 3)
    alb = np.stack([
        np.where(grid, 0.32, 0.97),
        np.where(grid, 0.30, 0.90),
        np.where(grid, 0.26, 0.68),
    ], axis=-1)
    out["warm_lantern_glass"] = pack_pbr(alb, np.where(grid, 0.85, 0.48), np.where(grid, 0.35, 0.12), np.where(grid, 0.80, 0.08), 1.6)

    # 12. Clock Face & Signage
    out["clock_face"] = make_clock_face_material(512)
    out["sign_avondale"] = make_hd_sign_material(
        "AVONDALE",
        subtitle="SHOPPING CENTRE  •  HARARE",
        bg_rgb=(24, 54, 40),
        fg_rgb=(248, 220, 130),
        border_rgb=(218, 182, 92),
        font_path=FONT_SANS,
        font_size=72,
        sub_size=24,
    )
    out["sign_uz_great_hall"] = make_hd_sign_material(
        "GREAT HALL",
        subtitle="UNIVERSITY OF ZIMBABWE",
        bg_rgb=(234, 228, 212),
        fg_rgb=(44, 38, 30),
        border_rgb=(176, 146, 76),
        font_path=FONT_SERIF,
        font_size=74,
        sub_size=24,
        metallic=0.18,
        roughness=0.45,
    )
    out["sign_uz_campus"] = make_hd_sign_material(
        "UNIVERSITY OF ZIMBABWE",
        subtitle="MOUNT PLEASANT  •  GREAT HALL",
        bg_rgb=(22, 34, 62),
        fg_rgb=(248, 220, 128),
        border_rgb=(216, 180, 88),
        font_path=FONT_SERIF,
        font_size=54,
        sub_size=24,
    )
    return out


# ---------------------------------------------------------------------------
# Normal-Safe Architectural Builder (Verified Outward Winding + glTF Sign UVs)
# ---------------------------------------------------------------------------

class SafeArchBuilder(ArchitecturalBuilder):
    """ArchitecturalBuilder with 100% outward-facing normal winding and upright glTF sign UVs."""

    def add_sign_quad(self, mat, p0, p1, p2, p3):
        """Upright glTF 2.0 UV quad: p0=bottom-left, p1=bottom-right, p2=top-right, p3=top-left.
        In glTF 2.0 PNG coordinates, v=0 is image top and v=1 is image bottom!"""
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

    def add_cylinder(self, mat, cx, y0, cz, r_bot, r_top, height, segs=16, uv_scale=0.35, cap_top=True, cap_bot=False):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
            p1 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
            p2 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
            p3 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
            self.add_quad(mat, p0, p1, p2, p3, uv_scale)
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

    def add_ring(self, mat, cx, y0, cz, r_in, r_out, height, segs=24, uv_scale=0.35):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
            self.add_quad(
                mat,
                (cx + r_out * c1, y0, cz + r_out * s1),
                (cx + r_out * c0, y0, cz + r_out * s0),
                (cx + r_out * c0, y1, cz + r_out * s0),
                (cx + r_out * c1, y1, cz + r_out * s1),
                uv_scale,
            )
            self.add_quad(
                mat,
                (cx + r_in * c0, y0, cz + r_in * s0),
                (cx + r_in * c1, y0, cz + r_in * s1),
                (cx + r_in * c1, y1, cz + r_in * s1),
                (cx + r_in * c0, y1, cz + r_in * s0),
                uv_scale,
            )
            self.add_quad(
                mat,
                (cx + r_in * c1, y1, cz + r_in * s1),
                (cx + r_out * c1, y1, cz + r_out * s1),
                (cx + r_out * c0, y1, cz + r_out * s0),
                (cx + r_in * c0, y1, cz + r_in * s0),
                uv_scale,
            )

    def add_octagonal_prism(self, mat, cx, y0, cz, rx, rz, height, chamfer=0.29, uv_scale=0.22):
        y1 = y0 + height
        dx, dz = rx * (1.0 - chamfer), rz * (1.0 - chamfer)
        pts = [
            (cx - dx, cz + rz), (cx + dx, cz + rz),
            (cx + rx, cz + dz), (cx + rx, cz - dz),
            (cx + dx, cz - rz), (cx - dx, cz - rz),
            (cx - rx, cz - dz), (cx - rx, cz + dz),
        ]
        for i in range(8):
            x0, z0 = pts[i]
            x1, z1 = pts[(i + 1) % 8]
            self.add_quad(mat, (x0, y0, z0), (x1, y0, z1), (x1, y1, z1), (x0, y1, z0), uv_scale)
        pos, norm, uv, idx = self._b(mat)
        c_idx = len(pos)
        pos.append(np.array([cx, y1, cz]))
        norm.append(np.array([0.0, 1.0, 0.0]))
        uv.append((0.5, 0.5))
        for px, pz in pts:
            pos.append(np.array([px, y1, pz]))
            norm.append(np.array([0.0, 1.0, 0.0]))
            uv.append(((px - cx) * uv_scale, (pz - cz) * uv_scale))
        for i in range(8):
            idx.extend([c_idx, c_idx + 1 + i, c_idx + 1 + (i + 1) % 8])

    def add_hipped_roof(self, mat, cx, y0, cz, w, d, height, ridge_inset=2.2, uv_scale=0.24):
        """Clean sloped hipped roof (zero stair-stepping!) with outward normals."""
        hw, hd = w * 0.5, d * 0.5
        rw = max(0.2, hw - ridge_inset)
        rd = max(0.2, hd - ridge_inset)
        y1 = y0 + height
        b0 = (cx - hw, y0, cz + hd)
        b1 = (cx + hw, y0, cz + hd)
        b2 = (cx + hw, y0, cz - hd)
        b3 = (cx - hw, y0, cz - hd)
        t0 = (cx - rw, y1, cz + rd)
        t1 = (cx + rw, y1, cz + rd)
        t2 = (cx + rw, y1, cz - rd)
        t3 = (cx - rw, y1, cz - rd)
        self.add_quad(mat, b0, b1, t1, t0, uv_scale)  # Front slope (+Z)
        self.add_quad(mat, b1, b2, t2, t1, uv_scale)  # East slope (+X)
        self.add_quad(mat, b2, b3, t3, t2, uv_scale)  # Rear slope (-Z)
        self.add_quad(mat, b3, b0, t0, t3, uv_scale)  # West slope (-X)
        self.add_quad(mat, t0, t1, t2, t3, uv_scale)  # Flat ridge cap (+Y)

    def add_beam_between(self, mat, p0, p1, radius=0.09, segs=6, uv_scale=0.4):
        """Exact vertex-to-vertex 3D structural rib/beam between p0 and p1 (never misaligned!)."""
        a = np.array(p0, float)
        b_pt = np.array(p1, float)
        d = b_pt - a
        ln = np.linalg.norm(d)
        if ln < 1e-5:
            return
        d /= ln
        up_ref = np.array([0.0, 1.0, 0.0]) if abs(d[1]) < 0.92 else np.array([1.0, 0.0, 0.0])
        u = np.cross(up_ref, d)
        u /= np.linalg.norm(u)
        v = np.cross(d, u)
        ring_a, ring_b = [], []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            off = radius * (math.cos(ang) * u + math.sin(ang) * v)
            ring_a.append(a + off)
            ring_b.append(b_pt + off)
        for i in range(segs):
            j = (i + 1) % segs
            self.add_quad(mat, ring_a[i], ring_a[j], ring_b[j], ring_b[i], uv_scale)

    def add_frustum_octagonal(self, mat, cx, y0, cz, rx0, rz0, rx1, rz1, height, chamfer=0.29, uv_scale=0.22, cap_top=False, add_ribs=False):
        y1 = y0 + height
        def oct_pts(rx, rz):
            dx, dz = rx * (1.0 - chamfer), rz * (1.0 - chamfer)
            return [
                (cx - dx, cz + rz), (cx + dx, cz + rz),
                (cx + rx, cz + dz), (cx + rx, cz - dz),
                (cx + dx, cz - rz), (cx - dx, cz - rz),
                (cx - rx, cz - dz), (cx - rx, cz + dz),
            ]
        p_bot = oct_pts(rx0, rz0)
        p_top = oct_pts(rx1, rz1)
        for i in range(8):
            j = (i + 1) % 8
            self.add_quad(
                mat,
                (p_bot[i][0], y0, p_bot[i][1]),
                (p_bot[j][0], y0, p_bot[j][1]),
                (p_top[j][0], y1, p_top[j][1]),
                (p_top[i][0], y1, p_top[i][1]),
                uv_scale,
            )
            # Underside ceiling face visible from hollow auditorium below
            self.add_quad(
                "cream_concrete_bright",
                (p_bot[j][0], y0 - 0.14, p_bot[j][1]),
                (p_bot[i][0], y0 - 0.14, p_bot[i][1]),
                (p_top[i][0], y1 - 0.14, p_top[i][1]),
                (p_top[j][0], y1 - 0.14, p_top[j][1]),
                uv_scale,
            )
            if add_ribs:
                # Exact vertex-to-vertex hip rib resting flush on the roof corner!
                self.add_beam_between(
                    "dark_bronze_metal",
                    (p_bot[i][0], y0 + 0.05, p_bot[i][1]),
                    (p_top[i][0], y1 + 0.05, p_top[i][1]),
                    radius=0.11,
                    segs=6,
                )
        if cap_top and rx1 > 0.05 and rz1 > 0.05:
            pos, norm, uv, idx = self._b(mat)
            c_idx = len(pos)
            pos.append(np.array([cx, y1, cz]))
            norm.append(np.array([0.0, 1.0, 0.0]))
            uv.append((0.5, 0.5))
            for px, pz in p_top:
                pos.append(np.array([px, y1, pz]))
                norm.append(np.array([0.0, 1.0, 0.0]))
                uv.append(((px - cx) * uv_scale, (pz - cz) * uv_scale))
            for i in range(8):
                idx.extend([c_idx, c_idx + 1 + i, c_idx + 1 + (i + 1) % 8])

    def add_rotated_box(self, mat, cx, cy, cz, sx, sy, sz, yaw=0.0, pitch=0.0, uv_scale=0.25):
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        corners = [
            (-hx, -hy, -hz), (hx, -hy, -hz), (hx, hy, -hz), (-hx, hy, -hz),
            (-hx, -hy, hz), (hx, -hy, hz), (hx, hy, hz), (-hx, hy, hz),
        ]
        cp, sp = math.cos(pitch), math.sin(pitch)
        cyw, syw = math.cos(yaw), math.sin(yaw)
        pts = []
        for x, y, z in corners:
            y1 = y * cp - z * sp
            z1 = y * sp + z * cp
            x2 = x * cyw + z1 * syw
            z2 = -x * syw + z1 * cyw
            pts.append((cx + x2, cy + y1, cz + z2))
        faces = [
            (4, 5, 6, 7), (1, 0, 3, 2), (5, 1, 2, 6),
            (0, 4, 7, 3), (7, 6, 2, 3), (0, 1, 5, 4),
        ]
        for f0, f1, f2, f3 in faces:
            self.add_quad(mat, pts[f0], pts[f1], pts[f2], pts[f3], uv_scale)

    def add_wall_with_openings(
        self,
        mat: str,
        axis: str,
        fixed_coord: float,
        u_start: float,
        u_end: float,
        y0: float,
        height: float,
        thickness: float,
        openings: list,
        frame_mat: str = "dark_bronze_metal",
        uv_scale: float = 0.28,
    ):
        def place_box(u0, u1, yb, yt, t=thickness, m=mat):
            if u1 - u0 < 0.02 or yt - yb < 0.02:
                return
            um = (u0 + u1) * 0.5
            ym = (yb + yt) * 0.5
            ul = u1 - u0
            yh = yt - yb
            if axis == "x":
                self.add_box(m, um, ym, fixed_coord, ul, yh, t, uv_scale)
            else:
                self.add_box(m, fixed_coord, ym, um, t, yh, ul, uv_scale)

        sorted_ops = sorted(openings, key=lambda o: o[0])
        cur = u_start
        for uc, ow, sill_h, oh in sorted_ops:
            oa = max(u_start, uc - ow * 0.5)
            ob = min(u_end, uc + ow * 0.5)
            place_box(cur, oa, y0, y0 + height)
            if sill_h > 0.02:
                place_box(oa, ob, y0, y0 + sill_h)
            if sill_h + oh < height - 0.02:
                place_box(oa, ob, y0 + sill_h + oh, y0 + height)
            if frame_mat:
                ft = thickness + 0.06
                place_box(oa, oa + 0.09, y0 + sill_h, y0 + sill_h + oh, t=ft, m=frame_mat)
                place_box(ob - 0.09, ob, y0 + sill_h, y0 + sill_h + oh, t=ft, m=frame_mat)
                place_box(oa, ob, y0 + sill_h + oh - 0.09, y0 + sill_h + oh + 0.05, t=ft, m=frame_mat)
                if sill_h > 0.02:
                    place_box(oa - 0.06, ob + 0.06, y0 + sill_h - 0.06, y0 + sill_h + 0.04, t=ft + 0.06, m="travertine_stone")
            cur = ob
        place_box(cur, u_end, y0, y0 + height)

    def add_arch_bay(
        self,
        wall_mat: str,
        trim_mat: str,
        cx: float,
        y_spring: float,
        cz: float,
        span_w: float,
        depth: float,
        arch_r: float,
        spandrel_top: float,
        axis: str = "x",
        segs: int = 18,
    ):
        half_span = span_w * 0.5
        half_d = depth * 0.5

        def pt(u, y, v):
            return (cx + u, y, cz + v) if axis == "x" else (cx + v, y, cz + u)

        for i in range(segs):
            a0 = math.pi * i / segs
            a1 = math.pi * (i + 1) / segs
            u0, y0_a = -arch_r * math.cos(a0), y_spring + arch_r * math.sin(a0)
            u1, y1_a = -arch_r * math.cos(a1), y_spring + arch_r * math.sin(a1)
            if axis == "x":
                self.add_quad(wall_mat, pt(u0, y0_a, -half_d), pt(u0, y0_a, half_d), pt(u1, y1_a, half_d), pt(u1, y1_a, -half_d), 0.35)
                self.add_quad(wall_mat, pt(u0, y0_a, half_d), pt(u1, y1_a, half_d), pt(u1, spandrel_top, half_d), pt(u0, spandrel_top, half_d), 0.28)
                self.add_quad(wall_mat, pt(u1, y1_a, -half_d), pt(u0, y0_a, -half_d), pt(u0, spandrel_top, -half_d), pt(u1, spandrel_top, -half_d), 0.28)
            else:
                self.add_quad(wall_mat, pt(u0, y0_a, half_d), pt(u0, y0_a, -half_d), pt(u1, y1_a, -half_d), pt(u1, y1_a, half_d), 0.35)
                self.add_quad(wall_mat, pt(u1, y1_a, half_d), pt(u0, y0_a, half_d), pt(u0, spandrel_top, half_d), pt(u1, spandrel_top, half_d), 0.28)
                self.add_quad(wall_mat, pt(u0, y0_a, -half_d), pt(u1, y1_a, -half_d), pt(u1, spandrel_top, -half_d), pt(u0, spandrel_top, -half_d), 0.28)
            r_out = arch_r + 0.22
            ou0, oy0 = -r_out * math.cos(a0), y_spring + r_out * math.sin(a0)
            ou1, oy1 = -r_out * math.cos(a1), y_spring + r_out * math.sin(a1)
            for sgn in (1.0, -1.0):
                vf = sgn * (half_d + 0.06)
                flip = (axis == "x" and sgn > 0) or (axis == "z" and sgn < 0)
                if flip:
                    self.add_quad(trim_mat, pt(u0, y0_a, vf), pt(u1, y1_a, vf), pt(ou1, oy1, vf), pt(ou0, oy0, vf), 0.4)
                else:
                    self.add_quad(trim_mat, pt(u1, y1_a, vf), pt(u0, y0_a, vf), pt(ou0, oy0, vf), pt(ou1, oy1, vf), 0.4)

        if half_span > arch_r + 0.02:
            for side in (-1.0, 1.0):
                ua, ub = (side * half_span, side * arch_r) if side < 0 else (side * arch_r, side * half_span)
                if axis == "x":
                    self.add_quad(wall_mat, pt(ua, y_spring, half_d), pt(ub, y_spring, half_d), pt(ub, spandrel_top, half_d), pt(ua, spandrel_top, half_d), 0.28)
                    self.add_quad(wall_mat, pt(ub, y_spring, -half_d), pt(ua, y_spring, -half_d), pt(ua, spandrel_top, -half_d), pt(ub, spandrel_top, -half_d), 0.28)
                else:
                    self.add_quad(wall_mat, pt(ub, y_spring, half_d), pt(ua, y_spring, half_d), pt(ua, spandrel_top, half_d), pt(ub, spandrel_top, half_d), 0.28)
                    self.add_quad(wall_mat, pt(ua, y_spring, -half_d), pt(ub, y_spring, -half_d), pt(ub, spandrel_top, -half_d), pt(ua, spandrel_top, -half_d), 0.28)

        ky = y_spring + arch_r + 0.14
        if axis == "x":
            self.add_box(trim_mat, cx, ky, cz, 0.32, 0.46, depth + 0.22, 0.4)
        else:
            self.add_box(trim_mat, cx, ky, cz, depth + 0.22, 0.46, 0.32, 0.4)


def add_detailed_jacaranda(b: SafeArchBuilder, cx: float, y0: float, cz: float, scale: float = 1.0):
    b.add_ring("travertine_stone", cx, y0, cz, 0.92 * scale, 1.18 * scale, 0.42 * scale, segs=14, uv_scale=0.35)
    b.add_cylinder("campus_lawn", cx, y0 + 0.02, cz, 0.91 * scale, 0.91 * scale, 0.32 * scale, segs=14, uv_scale=0.4)
    b.add_cylinder("warm_wood", cx, y0, cz, 0.30 * scale, 0.20 * scale, 2.4 * scale, segs=12, uv_scale=0.45)
    for ox, oy, oz, yaw_b, pitch_b in (
        (0.48, 2.6, 0.38, 0.35, -0.45),
        (-0.46, 2.7, 0.35, -0.38, -0.42),
        (0.38, 2.65, -0.45, 0.40, 0.44),
        (-0.42, 2.7, -0.42, -0.36, 0.40),
    ):
        b.add_rotated_box("warm_wood", cx + ox * scale, y0 + oy * scale, cz + oz * scale, 0.14 * scale, 1.5 * scale, 0.14 * scale, yaw=yaw_b, pitch=pitch_b, uv_scale=0.5)
    clusters = [
        (0.0, 3.9, 0.0, 2.25, 1.25),
        (-1.35, 3.45, 0.85, 1.55, 1.05),
        (1.40, 3.55, -0.80, 1.65, 1.10),
        (0.80, 3.60, 1.30, 1.45, 1.0),
        (-1.05, 3.70, -1.15, 1.50, 1.05),
        (0.10, 4.95, -0.10, 1.60, 0.95),
        (-0.75, 4.55, 0.60, 1.25, 0.85),
        (0.85, 4.50, 0.50, 1.20, 0.85),
    ]
    for ox, oy, oz, rx, ry in clusters:
        b.add_cylinder("jacaranda_canopy", cx + ox * scale, y0 + (oy - ry * 0.5) * scale, cz + oz * scale, rx * 0.86 * scale, rx * 0.60 * scale, ry * scale, segs=12, uv_scale=0.38)


def add_detailed_bench(b: SafeArchBuilder, cx: float, y0: float, cz: float, rot_90: bool = False):
    length = 2.0
    if not rot_90:
        for i in range(4):
            b.add_box("warm_wood", cx, y0 + 0.46, cz - 0.21 + i * 0.14, length, 0.05, 0.10, 0.5)
        for j in range(3):
            b.add_box("warm_wood", cx, y0 + 0.64 + j * 0.14, cz - 0.29, length, 0.10, 0.05, 0.5)
        for ox in (-0.80, 0.0, 0.80):
            b.add_box("dark_bronze_metal", cx + ox, y0 + 0.23, cz, 0.07, 0.46, 0.56, 0.5)
            b.add_box("dark_bronze_metal", cx + ox, y0 + 0.70, cz - 0.30, 0.06, 0.50, 0.06, 0.5)
    else:
        for i in range(4):
            b.add_box("warm_wood", cx - 0.21 + i * 0.14, y0 + 0.46, cz, 0.10, 0.05, length, 0.5)
        for j in range(3):
            b.add_box("warm_wood", cx - 0.29, y0 + 0.64 + j * 0.14, cz, 0.05, 0.10, length, 0.5)
        for oz in (-0.80, 0.0, 0.80):
            b.add_box("dark_bronze_metal", cx, y0 + 0.23, cz + oz, 0.56, 0.46, 0.07, 0.5)
            b.add_box("dark_bronze_metal", cx - 0.30, y0 + 0.70, cz + oz, 0.06, 0.50, 0.06, 0.5)


def add_heritage_streetlamp(b: SafeArchBuilder, cx: float, y0: float, cz: float, height: float = 5.2, rot_90: bool = False):
    b.add_cylinder("travertine_stone", cx, y0, cz, 0.28, 0.24, 0.30, segs=12)
    b.add_cylinder("dark_bronze_metal", cx, y0 + 0.30, cz, 0.20, 0.12, 0.80, segs=12)
    b.add_cylinder("dark_bronze_metal", cx, y0 + 1.10, cz, 0.09, 0.065, height - 1.35, segs=12)
    if not rot_90:
        b.add_box("dark_bronze_metal", cx, y0 + height - 0.22, cz, 1.24, 0.08, 0.08, 0.5)
        offsets = [(-0.52, 0.0), (0.52, 0.0)]
    else:
        b.add_box("dark_bronze_metal", cx, y0 + height - 0.22, cz, 0.08, 0.08, 1.24, 0.5)
        offsets = [(0.0, -0.52), (0.0, 0.52)]
    for ox, oz in offsets:
        b.add_cylinder("warm_lantern_glass", cx + ox, y0 + height - 0.15, cz + oz, 0.14, 0.20, 0.38, segs=12)
        b.add_cylinder("dark_bronze_metal", cx + ox, y0 + height + 0.23, cz + oz, 0.24, 0.04, 0.18, segs=12)


def add_modernist_lamp(b: SafeArchBuilder, cx: float, y0: float, cz: float, height: float = 4.4):
    b.add_cylinder("dark_bronze_metal", cx, y0, cz, 0.14, 0.09, 0.35, segs=12)
    b.add_cylinder("dark_bronze_metal", cx, y0 + 0.35, cz, 0.075, 0.06, height - 0.65, segs=12)
    b.add_cylinder("warm_lantern_glass", cx, y0 + height - 0.30, cz, 0.18, 0.28, 0.28, segs=14)
    b.add_cylinder("dark_bronze_metal", cx, y0 + height - 0.02, cz, 0.38, 0.16, 0.12, segs=14)


# ===========================================================================
# LANDMARK 1: AVONDALE SHOPPING CENTRE COLONIAL-BRICK PAVILION & CLOCK FACADE
# ===========================================================================

def build_avondale_clock_pavilion(mat_lib: dict, custom_mats: dict):
    b = SafeArchBuilder()
    for name in (
        "colonial_brick_bright", "cream_concrete_bright", "sunlit_paving",
        "travertine_stone", "interior_tile", "interior_plaster",
        "copper_patina", "campus_lawn", "warm_lantern_glass",
        "clock_face", "sign_avondale",
    ):
        b.register_custom_material(name, custom_mats[name])

    # 1. Sunlit Interlocking Paved Courtyard & Lawn Borders (ZERO dark/black pads)
    b.add_box("sunlit_paving", 0.0, -0.10, 1.0, 32.0, 0.20, 28.0, uv_scale=0.22)
    b.add_box("travertine_stone", 0.0, 0.01, 1.0, 4.4, 0.02, 27.6, uv_scale=0.25)
    b.add_box("travertine_stone", 0.0, 0.01, 6.2, 31.6, 0.02, 3.6, uv_scale=0.25)
    for sx in (-1.0, 1.0):
        b.add_box("travertine_stone", sx * 14.8, 0.12, 1.0, 2.2, 0.24, 24.0, uv_scale=0.3)
        b.add_box("campus_lawn", sx * 14.8, 0.25, 1.0, 1.8, 0.06, 23.4, uv_scale=0.35)

    # Low 2-step travertine plinth (0.30m total rise -> 1.8m player walks straight in)
    b.add_box("travertine_stone", 0.0, 0.075, -1.5, 24.6, 0.15, 14.2, uv_scale=0.25)
    b.add_box("travertine_stone", 0.0, 0.225, -1.5, 24.0, 0.15, 13.6, uv_scale=0.25)
    floor_y = 0.30

    # 2. Open Walkable Ground-Floor Colonial-Brick Arcade & Central Passage
    b.add_box("interior_tile", 0.0, floor_y + 0.015, -1.5, 23.6, 0.03, 13.2, uv_scale=0.32)
    arcade_z = 4.90
    pier_xs = [-11.0, -6.6, -2.2, 2.2, 6.6, 11.0]
    pier_h = 2.90
    y_spring = floor_y + pier_h
    arch_r = 1.55
    entab_y = y_spring + arch_r + 0.55  # 5.30m

    for px in pier_xs:
        b.add_box("travertine_stone", px, floor_y + 0.35, arcade_z, 0.96, 0.70, 0.96, uv_scale=0.35)
        b.add_box("colonial_brick_bright", px, floor_y + 0.70 + (pier_h - 0.95) * 0.5, arcade_z, 0.80, pier_h - 0.95, 0.80, uv_scale=0.32)
        b.add_box("cream_concrete_bright", px, y_spring - 0.12, arcade_z, 0.98, 0.24, 0.98, uv_scale=0.35)

    for i in range(len(pier_xs) - 1):
        bc = (pier_xs[i] + pier_xs[i + 1]) * 0.5
        b.add_arch_bay("colonial_brick_bright", "cream_concrete_bright", bc, y_spring, arcade_z, 4.0, 0.72, arch_r, entab_y, axis="x", segs=18)

    for sx in (-1.0, 1.0):
        b.add_arch_bay("colonial_brick_bright", "cream_concrete_bright", sx * 11.0, y_spring, 3.2, 3.0, 0.72, 1.25, entab_y, axis="z", segs=16)
        b.add_box("travertine_stone", sx * 11.0, floor_y + 0.35, 1.50, 0.92, 0.70, 0.92, uv_scale=0.35)
        b.add_box("colonial_brick_bright", sx * 11.0, floor_y + 0.70 + (pier_h - 0.95) * 0.5, 1.50, 0.78, pier_h - 0.95, 0.78, uv_scale=0.32)

    # Rear open courtyard archway on central passage
    for px in (-2.2, 2.2):
        b.add_box("travertine_stone", px, floor_y + 0.35, -7.8, 0.92, 0.70, 0.92, uv_scale=0.35)
        b.add_box("colonial_brick_bright", px, floor_y + 0.70 + (pier_h - 0.95) * 0.5, -7.8, 0.78, pier_h - 0.95, 0.78, uv_scale=0.32)
        b.add_box("cream_concrete_bright", px, y_spring - 0.12, -7.8, 0.94, 0.24, 0.94, uv_scale=0.35)
    b.add_arch_bay("colonial_brick_bright", "cream_concrete_bright", 0.0, y_spring, -7.8, 4.0, 0.72, arch_r, entab_y, axis="x", segs=18)

    # 3. HOLLOW WALKABLE CAFÉ (West Wing) & BOOK/CRAFT SHOP (East Wing) — 2.4m open doorways!
    room_h = entab_y - floor_y
    wall_t = 0.32

    # --- WEST WING: AVONDALE CORNER CAFÉ ---
    b.add_wall_with_openings(
        "colonial_brick_bright", "x", 1.50, -11.0, -2.2, floor_y, room_h, wall_t,
        openings=[
            (-9.2, 1.8, 0.95, 1.85),
            (-6.6, 2.2, 0.0, 2.40),    # 2.4m OPEN WALKABLE CAFÉ DOORWAY
            (-4.0, 1.8, 0.95, 1.85),
        ],
    )
    b.add_wall_with_openings(
        "colonial_brick_bright", "z", -2.2, -7.8, 1.50, floor_y, room_h, wall_t,
        openings=[(-3.2, 2.0, 0.0, 2.40), (-6.0, 1.6, 1.0, 1.75)],
    )
    b.add_wall_with_openings(
        "colonial_brick_bright", "z", -11.0, -7.8, 1.50, floor_y, room_h, wall_t,
        openings=[(-1.2, 2.0, 0.95, 1.85), (-5.0, 2.0, 0.95, 1.85)],
    )
    b.add_wall_with_openings(
        "colonial_brick_bright", "x", -7.8, -11.0, -2.2, floor_y, room_h, wall_t,
        openings=[(-8.8, 1.8, 0.95, 1.85), (-5.4, 2.0, 0.0, 2.40)],
    )
    # Café L-counter, espresso bar, pastry vitrine & bistro tables
    b.add_box("warm_wood", -8.6, floor_y + 0.52, -5.6, 3.4, 1.04, 0.80, uv_scale=0.45)
    b.add_box("travertine_stone", -8.6, floor_y + 1.07, -5.6, 3.55, 0.08, 0.92, uv_scale=0.45)
    b.add_box("warm_wood", -10.1, floor_y + 0.52, -3.8, 0.78, 1.04, 3.0, uv_scale=0.45)
    b.add_box("travertine_stone", -10.1, floor_y + 1.07, -3.8, 0.90, 0.08, 3.1, uv_scale=0.45)
    b.add_box("dark_bronze_metal", -9.2, floor_y + 1.34, -5.6, 0.85, 0.46, 0.52, uv_scale=0.5)
    b.add_box("curtain_glass_blue", -7.6, floor_y + 1.34, -5.6, 1.15, 0.48, 0.55, uv_scale=0.5)
    for tx, tz in ((-4.6, -0.6), (-8.4, -0.8), (-4.6, -4.8)):
        b.add_cylinder("dark_bronze_metal", tx, floor_y, tz, 0.24, 0.06, 0.74, segs=12)
        b.add_cylinder("warm_wood", tx, floor_y + 0.74, tz, 0.56, 0.56, 0.06, segs=16)
        for sx_c in (-0.75, 0.75):
            b.add_cylinder("dark_bronze_metal", tx + sx_c, floor_y, tz, 0.16, 0.05, 0.45, segs=10)
            b.add_cylinder("warm_wood", tx + sx_c, floor_y + 0.45, tz, 0.22, 0.22, 0.05, segs=12)

    # --- EAST WING: AVONDALE BOOK & CRAFT SHOP ---
    b.add_wall_with_openings(
        "colonial_brick_bright", "x", 1.50, 2.2, 11.0, floor_y, room_h, wall_t,
        openings=[
            (4.0, 1.8, 0.95, 1.85),
            (6.6, 2.2, 0.0, 2.40),     # 2.4m OPEN WALKABLE SHOP DOORWAY
            (9.2, 1.8, 0.95, 1.85),
        ],
    )
    b.add_wall_with_openings(
        "colonial_brick_bright", "z", 2.2, -7.8, 1.50, floor_y, room_h, wall_t,
        openings=[(-3.2, 2.0, 0.0, 2.40), (-6.0, 1.6, 1.0, 1.75)],
    )
    b.add_wall_with_openings(
        "colonial_brick_bright", "z", 11.0, -7.8, 1.50, floor_y, room_h, wall_t,
        openings=[(-1.2, 2.0, 0.95, 1.85), (-5.0, 2.0, 0.95, 1.85)],
    )
    b.add_wall_with_openings(
        "colonial_brick_bright", "x", -7.8, 2.2, 11.0, floor_y, room_h, wall_t,
        openings=[(5.4, 2.0, 0.0, 2.40), (8.8, 1.8, 0.95, 1.85)],
    )
    # Shop checkout counter, display shelving, central craft island & stools
    b.add_box("warm_wood", 8.4, floor_y + 0.50, -5.6, 3.2, 1.00, 0.78, uv_scale=0.45)
    b.add_box("travertine_stone", 8.4, floor_y + 1.03, -5.6, 3.35, 0.07, 0.88, uv_scale=0.45)
    for sy in (0.65, 1.25, 1.85):
        b.add_box("warm_wood", 10.45, floor_y + sy, -3.1, 0.42, 0.06, 2.0, uv_scale=0.5)
    b.add_box("warm_wood", 6.2, floor_y + 0.42, -2.6, 2.2, 0.84, 1.15, uv_scale=0.45)
    b.add_box("travertine_stone", 6.2, floor_y + 0.88, -2.6, 2.32, 0.07, 1.26, uv_scale=0.45)

    # Interior pendant lanterns across arcade, passage, café & shop
    for lx in (-6.6, 0.0, 6.6):
        for lz in (3.2, -1.6, -5.4):
            b.add_cylinder("dark_bronze_metal", lx, entab_y - 0.85, lz, 0.03, 0.03, 0.80, segs=8)
            b.add_cylinder("warm_lantern_glass", lx, entab_y - 1.15, lz, 0.16, 0.22, 0.30, segs=12)

    # 4. Main Entablature, Dentils, Clean Sloped Hipped Copper Wing Roofs & Clock Tower
    b.add_box("cream_concrete_bright", 0.0, entab_y + 0.24, -1.4, 23.4, 0.48, 13.8, uv_scale=0.22)
    b.add_box("colonial_brick_bright", 0.0, entab_y + 0.62, -1.4, 23.2, 0.36, 13.6, uv_scale=0.28)
    b.add_box("travertine_stone", 0.0, entab_y + 0.88, -1.4, 23.9, 0.18, 14.3, uv_scale=0.26)
    # Crisp colonial cornice dentil blocks along front & rear eaves
    for dx in np.linspace(-11.4, 11.4, 33):
        b.add_box("cream_concrete_bright", dx, entab_y + 0.72, 5.56, 0.22, 0.14, 0.22, uv_scale=0.5)
        b.add_box("cream_concrete_bright", dx, entab_y + 0.72, -8.36, 0.22, 0.14, 0.22, uv_scale=0.5)

    roof_y = entab_y + 0.97  # 6.27m
    # Clean sloped hipped verdigris-copper wing roofs (zero stair-stepping!)
    for sx in (-1.0, 1.0):
        b.add_hipped_roof("copper_patina", sx * 6.8, roof_y, -1.4, 8.8, 13.2, 2.35, ridge_inset=2.6, uv_scale=0.24)
        b.add_box("dark_bronze_metal", sx * 6.8, roof_y + 2.39, -1.4, 3.7, 0.10, 8.1, uv_scale=0.4)

    # UPRIGHT `AVONDALE` Heritage Fascia Signage (clear of cornice dentils!)
    b.add_box("dark_bronze_metal", 0.0, entab_y + 0.40, 5.78, 6.4, 1.16, 0.20, uv_scale=0.4)
    b.add_sign_quad("sign_avondale", (-3.06, entab_y - 0.08, 5.89), (3.06, entab_y - 0.08, 5.89),
                    (3.06, entab_y + 0.88, 5.89), (-3.06, entab_y + 0.88, 5.89))

    # Central Colonial-Brick Clock Tower
    tc_z = 0.50
    t1_h = 4.60
    t1_w = 5.40
    b.add_box("colonial_brick_bright", 0.0, roof_y + t1_h * 0.5, tc_z, t1_w, t1_h, t1_w, uv_scale=0.28)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            for qi in range(6):
                qy = roof_y + 0.55 + qi * 0.68
                qw = 0.74 if qi % 2 == 0 else 0.58
                b.add_box("travertine_stone", sx * (t1_w * 0.5 - 0.10), qy, tc_z + sz * (t1_w * 0.5 - 0.10), qw, 0.36, qw, uv_scale=0.4)

    c_y0 = roof_y + t1_h
    b.add_box("cream_concrete_bright", 0.0, c_y0 + 0.18, tc_z, t1_w + 0.62, 0.36, t1_w + 0.62, uv_scale=0.3)

    c_base = c_y0 + 0.36
    c_h = 4.30
    c_w = 4.80
    b.add_box("colonial_brick_bright", 0.0, c_base + c_h * 0.5, tc_z, c_w, c_h, c_w, uv_scale=0.28)
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            b.add_box("cream_concrete_bright", sx * (c_w * 0.5 - 0.12), c_base + c_h * 0.5, tc_z + sz * (c_w * 0.5 - 0.12), 0.62, c_h, 0.62, uv_scale=0.35)

    # 4 UPRIGHT Illuminated Roman-Numeral Clock Faces
    clock_y = c_base + c_h * 0.52
    clock_r = 1.38
    half_cw = c_w * 0.5
    for axis, sgn in (("z", 1.0), ("z", -1.0), ("x", 1.0), ("x", -1.0)):
        segs = 24
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            u0, v0 = math.cos(a0), math.sin(a0)
            u1, v1 = math.cos(a1), math.sin(a1)
            r_in, r_out = clock_r * 0.96, clock_r * 1.12
            def cp(rv, uv, vv, doff):
                if axis == "z":
                    return (rv * uv, clock_y + rv * vv, tc_z + sgn * (half_cw + doff))
                return (sgn * (half_cw + doff), clock_y + rv * vv, tc_z + rv * uv)
            if (axis == "z" and sgn > 0) or (axis == "x" and sgn < 0):
                b.add_quad("dark_bronze_metal", cp(r_in, u0, v0, 0.18), cp(r_out, u0, v0, 0.18),
                           cp(r_out, u1, v1, 0.18), cp(r_in, u1, v1, 0.18), 0.5)
            else:
                b.add_quad("dark_bronze_metal", cp(r_in, u1, v1, 0.18), cp(r_out, u1, v1, 0.18),
                           cp(r_out, u0, v0, 0.18), cp(r_in, u0, v0, 0.18), 0.5)
        if axis == "z":
            dz = tc_z + sgn * (half_cw + 0.09)
            if sgn > 0:
                b.add_sign_quad("clock_face", (-clock_r, clock_y - clock_r, dz), (clock_r, clock_y - clock_r, dz),
                                (clock_r, clock_y + clock_r, dz), (-clock_r, clock_y + clock_r, dz))
            else:
                b.add_sign_quad("clock_face", (clock_r, clock_y - clock_r, dz), (-clock_r, clock_y - clock_r, dz),
                                (-clock_r, clock_y + clock_r, dz), (clock_r, clock_y + clock_r, dz))
            b.add_box("cream_concrete_bright", 0.0, clock_y + clock_r + 0.36, tc_z + sgn * (half_cw + 0.18), 3.3, 0.22, 0.40, 0.35)
        else:
            dx = sgn * (half_cw + 0.09)
            if sgn > 0:
                b.add_sign_quad("clock_face", (dx, clock_y - clock_r, tc_z + clock_r), (dx, clock_y - clock_r, tc_z - clock_r),
                                (dx, clock_y + clock_r, tc_z - clock_r), (dx, clock_y + clock_r, tc_z + clock_r))
            else:
                b.add_sign_quad("clock_face", (dx, clock_y - clock_r, tc_z - clock_r), (dx, clock_y - clock_r, tc_z + clock_r),
                                (dx, clock_y + clock_r, tc_z + clock_r), (dx, clock_y + clock_r, tc_z - clock_r))
            b.add_box("cream_concrete_bright", sgn * (half_cw + 0.18), clock_y + clock_r + 0.36, tc_z, 0.40, 0.22, 3.3, 0.35)

    # Belfry & Ribbed Copper Cupola
    belfry_y0 = c_base + c_h
    b.add_box("cream_concrete_bright", 0.0, belfry_y0 + 0.24, tc_z, c_w + 0.72, 0.48, c_w + 0.72, uv_scale=0.3)
    b.add_octagonal_prism("travertine_stone", 0.0, belfry_y0 + 0.48, tc_z, 2.05, 2.05, 0.42, chamfer=0.29, uv_scale=0.35)
    bf_y = belfry_y0 + 0.90
    for i in range(8):
        ang = math.radians(i * 45.0 + 22.5)
        cx_c, cz_c = 1.68 * math.cos(ang), tc_z + 1.68 * math.sin(ang)
        b.add_cylinder("cream_concrete_bright", cx_c, bf_y, cz_c, 0.15, 0.13, 2.10, segs=12)
        ang_n = math.radians(((i + 1) % 8) * 45.0 + 22.5)
        nx_c, nz_c = 1.68 * math.cos(ang_n), tc_z + 1.68 * math.sin(ang_n)
        b.add_beam_between("dark_bronze_metal", (cx_c, bf_y + 0.68, cz_c), (nx_c, bf_y + 0.68, nz_c), radius=0.045, segs=6)
    b.add_cylinder("dark_bronze_metal", 0.0, bf_y + 0.65, tc_z, 0.52, 0.30, 0.58, segs=16)

    dome_y0 = bf_y + 2.10
    b.add_octagonal_prism("cream_concrete_bright", 0.0, dome_y0, tc_z, 2.08, 2.08, 0.36, chamfer=0.29, uv_scale=0.35)
    tiers = 12
    dome_h = 2.75
    dome_r0 = 1.92
    for t in range(tiers):
        f0, f1 = t / float(tiers), (t + 1) / float(tiers)
        r0 = dome_r0 * math.cos(f0 * math.pi * 0.48)
        r1 = dome_r0 * math.cos(f1 * math.pi * 0.48)
        y0_t, y1_t = dome_y0 + 0.36 + f0 * dome_h, dome_y0 + 0.36 + f1 * dome_h
        b.add_cylinder("copper_patina", 0.0, y0_t, tc_z, r0, r1, y1_t - y0_t, segs=24, uv_scale=0.35, cap_top=(t == tiers - 1))
        for ri in range(8):
            ang = 2.0 * math.pi * ri / 8.0
            b.add_beam_between(
                "dark_bronze_metal",
                ((r0 + 0.04) * math.cos(ang), y0_t, tc_z + (r0 + 0.04) * math.sin(ang)),
                ((r1 + 0.04) * math.cos(ang), y1_t, tc_z + (r1 + 0.04) * math.sin(ang)),
                radius=0.045,
                segs=6,
            )
    sp_y = dome_y0 + 0.36 + dome_h
    b.add_cylinder("dark_bronze_metal", 0.0, sp_y, tc_z, 0.16, 0.02, 1.55, segs=12)
    b.add_box("dark_bronze_metal", 0.0, sp_y + 1.05, tc_z, 0.90, 0.05, 0.05, 0.5)

    # 5. Sunlit Courtyard Furniture: Benches, Streetlamps & Jacarandas
    for bx in (-6.6, 6.6):
        add_detailed_bench(b, bx, 0.0, 9.6, rot_90=False)
        add_detailed_bench(b, bx, 0.0, -10.8, rot_90=False)
    for lx, lz in ((-10.8, 10.6), (10.8, 10.6), (-3.6, 12.2), (3.6, 12.2), (-10.8, -10.6), (10.8, -10.6)):
        add_heritage_streetlamp(b, lx, 0.0, lz, height=5.0)
    for tx, tz, sc in ((-12.8, 11.4, 1.05), (12.8, 11.4, 1.08), (-12.8, -10.4, 1.02), (12.8, -10.4, 1.05), (-13.2, 0.5, 0.98), (13.2, 0.5, 0.98)):
        add_detailed_jacaranda(b, tx, 0.0, tz, scale=sc)

    return b.export_glb(AVONDALE_GLB, "AvondaleClockPavilion", mat_lib)


# ===========================================================================
# LANDMARK 2: UNIVERSITY OF ZIMBABWE GREAT HALL (MOUNT PLEASANT, HARARE)
# ===========================================================================

def build_uz_great_hall(mat_lib: dict, custom_mats: dict):
    b = SafeArchBuilder()
    for name in (
        "colonial_brick_bright", "cream_concrete_bright", "uz_crimson_roof",
        "sunlit_paving", "travertine_stone", "interior_tile", "interior_plaster",
        "auditorium_wood_floor", "campus_lawn", "warm_lantern_glass",
        "sign_uz_great_hall", "sign_uz_campus",
    ):
        b.register_custom_material(name, custom_mats[name])

    # 1. Sunlit Interlocking Brick Courtyard Plaza (ZERO dark/black pads!)
    b.add_box("sunlit_paving", 0.0, -0.10, -2.0, 50.0, 0.20, 54.0, uv_scale=0.22)
    for sx in (-1.0, 1.0):
        b.add_box("travertine_stone", sx * 23.8, 0.08, -2.0, 2.4, 0.16, 53.0, uv_scale=0.28)
        b.add_box("campus_lawn", sx * 23.8, 0.17, -2.0, 2.0, 0.06, 52.0, uv_scale=0.32)

    # 2. Wide Ceremonial Steps, Red-Brick Flanking Planters & Black Railings
    num_steps = 8
    step_h = 0.16
    step_d = 0.42
    podium_h = num_steps * step_h  # 1.28m
    podium_y = podium_h

    b.add_box("travertine_stone", 0.0, podium_h * 0.5, -4.85, 36.4, podium_h, 39.3, uv_scale=0.22)
    stair_w = 14.4
    stair_z_top = 14.80
    for i in range(num_steps):
        hc = (i + 1) * step_h
        zf = stair_z_top + (num_steps - i) * step_d
        zm = zf - step_d * 0.5
        b.add_box("travertine_stone", 0.0, hc * 0.5, zm, stair_w, hc, step_d + 0.04, uv_scale=0.28)

    for sx in (-1.0, 1.0):
        b.add_box("colonial_brick_bright", sx * 12.7, podium_h * 0.5, 16.4, 11.0, podium_h, 3.3, uv_scale=0.28)
        b.add_box("travertine_stone", sx * 12.7, podium_h + 0.06, 16.4, 11.2, 0.12, 3.5, uv_scale=0.3)
        rx0, rx1 = (sx * 7.4, sx * 18.0) if sx > 0 else (sx * 18.0, sx * 7.4)
        for ry in (podium_y + 0.45, podium_y + 0.92):
            b.add_box("dark_bronze_metal", (rx0 + rx1) * 0.5, ry, 17.85, abs(rx1 - rx0), 0.05, 0.05, 0.5)
        for rp in np.linspace(rx0, rx1, 14):
            b.add_box("dark_bronze_metal", rp, podium_y + 0.48, 17.85, 0.04, 0.92, 0.04, 0.5)
        add_modernist_lamp(b, sx * 8.2, podium_y, 17.2, height=4.4)
        add_modernist_lamp(b, sx * 16.6, podium_y, 17.2, height=4.4)

    # 3. Iconic Bright-Cream Modernist Concrete 6-Column Paired Portico (`GREAT HALL`)
    portico_z = 14.10
    col_h = 6.20
    col_xs = [-11.2, -9.5, -3.4, 3.4, 9.5, 11.2]
    for cx_p in col_xs:
        b.add_box("cream_concrete_bright", cx_p, podium_y + col_h * 0.5, portico_z, 0.72, col_h, 0.88, uv_scale=0.25)
        b.add_box("travertine_stone", cx_p, podium_y + 0.14, portico_z, 0.82, 0.28, 0.98, uv_scale=0.35)

    fascia_y = podium_y + col_h  # 7.48m
    b.add_box("cream_concrete_bright", 0.0, fascia_y + 0.72, 10.3, 24.4, 1.44, 8.8, uv_scale=0.22)
    b.add_box("travertine_stone", 0.0, fascia_y + 1.48, 10.3, 24.7, 0.14, 9.0, uv_scale=0.28)
    b.add_box("dark_bronze_metal", 0.0, fascia_y + 0.04, 14.68, 24.5, 0.08, 0.10, 0.4)
    # Ribbed modernist portico fascia fins on left & right of `GREAT HALL` plaque
    for fx in list(np.linspace(-11.8, -5.4, 13)) + list(np.linspace(5.4, 11.8, 13)):
        b.add_box("travertine_stone", fx, fascia_y + 0.72, 14.74, 0.12, 1.24, 0.10, uv_scale=0.5)

    # UPRIGHT `GREAT HALL` lettering centered on cream portico fascia!
    b.add_sign_quad("sign_uz_great_hall", (-4.8, fascia_y + 0.18, 14.73), (4.8, fascia_y + 0.18, 14.73),
                    (4.8, fascia_y + 1.32, 14.73), (-4.8, fascia_y + 1.32, 14.73))

    # UPRIGHT `UNIVERSITY OF ZIMBABWE` campus monument sign in forecourt
    b.add_box("colonial_brick_bright", -12.4, 0.58, 21.8, 4.8, 1.16, 0.72, uv_scale=0.3)
    b.add_box("travertine_stone", -12.4, 1.22, 21.8, 5.0, 0.12, 0.84, uv_scale=0.3)
    b.add_box("dark_bronze_metal", -12.4, 1.72, 21.8, 4.4, 0.90, 0.18, 0.4)
    b.add_sign_quad("sign_uz_campus", (-14.5, 1.32, 21.90), (-10.3, 1.32, 21.90),
                    (-10.3, 2.12, 21.90), (-14.5, 2.12, 21.90))

    # 4. FULLY HOLLOW WALKABLE GLASS FOYER (3 wide OPEN 2.8m doors + bright glazed curtain wall!)
    foyer_y = podium_y
    foyer_h = col_h
    b.add_box("interior_tile", 0.0, foyer_y + 0.02, 10.4, 24.0, 0.04, 8.6, uv_scale=0.3)

    # Glass curtain-wall foyer front (z = 11.2):
    # Open 2.8m doorways at x = -7.2 (w=2.6), x = 0.0 (w=3.6), x = +7.2 (w=2.6);
    # Reflective blue glass panels between doorways & above transoms with crisp slim bronze mullions!
    b.add_wall_with_openings(
        "curtain_glass_blue", "x", 11.2, -11.6, 11.6, foyer_y, foyer_h, 0.14,
        openings=[
            (-7.2, 2.6, 0.0, 2.80),    # Left 2.8m OPEN ENTRANCE DOORWAY
            (0.0, 3.6, 0.0, 2.80),     # Center 2.8m OPEN ENTRANCE DOORWAY
            (7.2, 2.6, 0.0, 2.80),     # Right 2.8m OPEN ENTRANCE DOORWAY
        ],
        frame_mat="dark_bronze_metal",
        uv_scale=0.3,
    )
    # Slim vertical bronze mullions & horizontal transom bars across the glass foyer
    for mx in (-11.5, -9.8, -4.5, -2.6, 2.6, 4.5, 9.8, 11.5):
        b.add_box("dark_bronze_metal", mx, foyer_y + foyer_h * 0.5, 11.2, 0.12, foyer_h, 0.24, uv_scale=0.4)
    for my in (foyer_y + 2.85, foyer_y + 4.55, foyer_y + foyer_h - 0.08):
        b.add_box("dark_bronze_metal", 0.0, my, 11.2, 23.2, 0.11, 0.24, uv_scale=0.4)

    for sx in (-1.0, 1.0):
        b.add_wall_with_openings(
            "colonial_brick_bright", "z", sx * 11.6, 6.2, 11.2, foyer_y, foyer_h, 0.34,
            openings=[(8.7, 2.4, 0.0, 2.80)],
        )
    # Foyer reception desk & warm ceiling lights
    b.add_box("warm_wood", -5.8, foyer_y + 0.52, 8.4, 2.6, 1.04, 0.85, uv_scale=0.45)
    b.add_box("travertine_stone", -5.8, foyer_y + 1.07, 8.4, 2.75, 0.08, 0.96, uv_scale=0.45)
    for lx in (-7.2, 0.0, 7.2):
        b.add_box("warm_lantern_glass", lx, foyer_y + foyer_h - 0.08, 8.8, 2.2, 0.08, 1.1, uv_scale=0.5)

    # 5. FULLY HOLLOW WALKABLE GRAND AUDITORIUM, SIDE CORRIDORS, STAGE & BACKSTAGE ROOMS
    hall_h = 8.40
    # Full-height wall (hall_h=8.4m -> seals cleanly to roof fascia!) between Foyer & Auditorium
    b.add_wall_with_openings(
        "colonial_brick_bright", "x", 6.2, -16.8, 16.8, foyer_y, hall_h, 0.38,
        openings=[
            (-13.8, 2.4, 0.0, 2.80),   # West side corridor 2.8m open doorway
            (-7.2, 2.4, 0.0, 2.80),    # Left auditorium 2.8m open doorway
            (0.0, 3.6, 0.0, 2.80),     # Center auditorium 2.8m open doorway
            (7.2, 2.4, 0.0, 2.80),     # Right auditorium 2.8m open doorway
            (13.8, 2.4, 0.0, 2.80),    # East side corridor 2.8m open doorway
        ],
    )
    b.add_box("auditorium_wood_floor", 0.0, foyer_y + 0.02, -8.8, 33.4, 0.04, 30.2, uv_scale=0.24)

    for sx in (-1.0, 1.0):
        b.add_wall_with_openings(
            "colonial_brick_bright", "z", sx * 16.8, -24.0, 6.2, foyer_y, hall_h, 0.38,
            openings=[
                (2.0, 2.4, 0.0, 2.80),
                (-4.0, 3.2, 4.2, 2.6),
                (-10.0, 3.2, 4.2, 2.6),
                (-15.5, 2.4, 0.0, 2.80),
                (-21.0, 2.6, 1.1, 1.8),
            ],
        )
        for pz in np.linspace(-23.0, 5.5, 8):
            b.add_box("cream_concrete_bright", sx * 17.15, foyer_y + hall_h * 0.5, pz, 0.52, hall_h, 0.62, uv_scale=0.28)
        b.add_wall_with_openings(
            "colonial_brick_bright", "z", sx * 12.6, -17.6, 6.2, foyer_y, 5.4, 0.28,
            openings=[(2.2, 2.6, 0.0, 2.80), (-4.8, 2.6, 0.0, 2.80), (-11.8, 2.6, 0.0, 2.80)],
        )

    b.add_wall_with_openings(
        "colonial_brick_bright", "x", -24.0, -16.8, 16.8, foyer_y, hall_h, 0.38,
        openings=[(-9.0, 2.6, 1.1, 1.8), (0.0, 2.8, 0.0, 2.80), (9.0, 2.6, 1.1, 1.8)],
    )

    # Raised Ceremonial Stage + Side Access Stairs + Podium
    stage_h = 1.05
    stage_y = foyer_y + stage_h
    b.add_box("warm_wood", 0.0, foyer_y + stage_h * 0.5, -14.7, 18.0, stage_h, 5.8, uv_scale=0.28)
    b.add_box("travertine_stone", 0.0, stage_y + 0.02, -11.82, 18.2, 0.05, 0.22, uv_scale=0.35)
    for sx in (-1.0, 1.0):
        for si in range(6):
            sh = (si + 1) * (stage_h / 6.0)
            b.add_box("warm_wood", sx * 8.1, foyer_y + sh * 0.5, -10.2 - si * 0.28, 2.2, sh, 0.30, uv_scale=0.4)
    b.add_box("warm_wood", 0.0, stage_y + 0.58, -12.6, 0.95, 1.16, 0.65, uv_scale=0.5)
    b.add_box("travertine_stone", 0.0, stage_y + 1.18, -12.6, 1.05, 0.06, 0.72, uv_scale=0.5)

    # Bright Cream Acoustic Stage Backdrop Wall + Open Backstage Doorways + High Clerestories
    b.add_wall_with_openings(
        "interior_plaster", "x", -17.6, -16.8, 16.8, foyer_y, hall_h, 0.32,
        openings=[
            (-14.6, 2.4, 0.0, 2.80),
            (-7.2, 2.2, stage_h, 2.80),
            (7.2, 2.2, stage_h, 2.80),
            (14.6, 2.4, 0.0, 2.80),
            (-3.2, 2.6, 5.2, 2.0),
            (3.2, 2.6, 5.2, 2.0),
        ],
        frame_mat="dark_bronze_metal",
    )

    # Backstage Rooms (Green Room, Robing Room, Central Backstage Hall)
    for bx in (-6.0, 6.0):
        b.add_wall_with_openings(
            "interior_plaster", "z", bx, -24.0, -17.6, foyer_y, 4.4, 0.24,
            openings=[(-20.8, 2.2, 0.0, 2.80)],
        )
    b.add_box("warm_wood", -11.4, foyer_y + 0.46, -23.2, 4.6, 0.92, 0.72, uv_scale=0.45)
    b.add_box("warm_wood", 11.4, foyer_y + 0.46, -23.2, 4.6, 0.92, 0.72, uv_scale=0.45)

    # Auditorium Seating Rows (8 rows with wide central & side walkable aisles)
    for r_idx in range(8):
        rz = 3.4 - r_idx * 1.65
        for sx in (-1.0, 1.0):
            bx_s = sx * 5.6
            b.add_box("warm_wood", bx_s, foyer_y + 0.44, rz, 7.2, 0.08, 0.48, uv_scale=0.45)
            b.add_box("warm_wood", bx_s, foyer_y + 0.74, rz + 0.22, 7.2, 0.36, 0.07, uv_scale=0.45)
            for leg_x in (sx * 2.4, sx * 4.5, sx * 6.7, sx * 8.8):
                b.add_box("dark_bronze_metal", leg_x, foyer_y + 0.22, rz, 0.08, 0.44, 0.44, 0.5)

    for sx in (-1.0, 1.0):
        for ti in range(3):
            tx = sx * (12.0 - ti * 0.55)
            th = 0.42 + ti * 0.42
            b.add_box("warm_wood", tx, foyer_y + th * 0.5, -3.0, 0.52, th, 15.0, uv_scale=0.35)

    # 6. ICONIC OCTAGONAL CRIMSON-RED RIBBED METAL ROOF + LANTERN CUPOLA (Flush hip ribs!)
    eave_y = foyer_y + hall_h  # 9.68m
    roof_cz = -8.80
    b.add_box("cream_concrete_bright", 0.0, eave_y + 0.45, roof_cz, 35.6, 0.90, 31.6, uv_scale=0.22)
    b.add_box("dark_bronze_metal", 0.0, eave_y + 0.94, roof_cz, 35.9, 0.14, 31.9, uv_scale=0.35)
    # Ribbed modernist concrete roof fascia fins wrapping East & West auditorium eaves
    for sx in (-1.0, 1.0):
        for rz in np.linspace(-23.8, 6.2, 25):
            b.add_box("travertine_stone", sx * 17.85, eave_y + 0.45, rz, 0.14, 0.82, 0.16, uv_scale=0.5)

    # Wide Octagonal Crimson-Red Hipped Roof with FLUSH vertex-to-vertex hip ribs!
    b.add_frustum_octagonal("uz_crimson_roof", 0.0, eave_y + 0.95, roof_cz, 18.2, 16.4, 6.8, 6.2, 5.10, chamfer=0.30, uv_scale=0.20, cap_top=False, add_ribs=True)

    # Protruding Front Crimson Roof Dormer over Foyer
    b.add_box("uz_crimson_roof", 0.0, eave_y + 0.85, 8.2, 7.6, 2.6, 5.2, uv_scale=0.24)
    b.add_box("dark_bronze_metal", 0.0, eave_y + 0.40, 10.82, 1.8, 1.7, 0.16, uv_scale=0.4)

    # Octagonal Crimson-Red Clerestory Lantern Cupola at apex
    cup_y0 = eave_y + 6.05
    b.add_frustum_octagonal("uz_crimson_roof", 0.0, cup_y0, roof_cz, 6.8, 6.2, 5.2, 4.8, 2.35, chamfer=0.30, uv_scale=0.25, cap_top=True, add_ribs=True)
    for sgn in (-1.0, 1.0):
        b.add_box("dark_bronze_metal", 0.0, cup_y0 + 1.05, roof_cz + sgn * 5.65, 5.4, 0.95, 0.22, uv_scale=0.4)
    b.add_frustum_octagonal("uz_crimson_roof", 0.0, cup_y0 + 2.35, roof_cz, 3.6, 3.3, 1.2, 1.1, 1.15, chamfer=0.30, uv_scale=0.3, cap_top=True)
    b.add_cylinder("dark_bronze_metal", 0.0, cup_y0 + 3.50, roof_cz, 0.07, 0.02, 1.25, segs=10)

    # Interior Auditorium Ceiling Light Rows
    for lx in (-7.5, 0.0, 7.5):
        for lz in (1.0, -5.0, -11.0):
            b.add_box("warm_lantern_glass", lx, eave_y - 0.12, lz, 2.6, 0.08, 0.90, uv_scale=0.5)

    # 7. Courtyard Benches, Streetlamps & Mount Pleasant Jacaranda Trees
    for bx in (-11.0, 11.0):
        add_detailed_bench(b, bx, 0.0, 21.4, rot_90=False)
    for bz in (10.0, 18.0):
        add_detailed_bench(b, -20.5, 0.0, bz, rot_90=True)
        add_detailed_bench(b, 20.5, 0.0, bz, rot_90=True)

    for lx, lz in ((-16.0, 22.8), (16.0, 22.8), (-20.8, 6.0), (20.8, 6.0)):
        add_modernist_lamp(b, lx, 0.0, lz, height=4.6)

    for tx, tz, sc in (
        (-20.8, 22.4, 1.15), (20.8, 22.4, 1.18),
        (-21.2, 12.6, 1.12), (21.2, 12.6, 1.14),
        (-21.4, -2.0, 1.10), (21.4, -2.0, 1.12),
        (-21.2, -16.0, 1.08), (21.2, -16.0, 1.10),
    ):
        add_detailed_jacaranda(b, tx, 0.0, tz, scale=sc)

    return b.export_glb(UZ_HALL_GLB, "UZGreatHall", mat_lib)


# ---------------------------------------------------------------------------
# Verification & High-Res Exterior + Cutaway Interior Preview Renderer
# ---------------------------------------------------------------------------

def load_glb_for_render(path: str):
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
        uvs = read_acc(prim["attributes"]["TEXCOORD_0"])
        idx = read_acc(prim["indices"])
        all_pts.append(pos)
        mi = prim.get("material", 0)
        mat = mats[mi]
        pbr = mat.get("pbrMetallicRoughness", {})
        src = g["textures"][pbr["baseColorTexture"]["index"]]["source"]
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
    return tris, pts.min(axis=0), pts.max(axis=0), len(g["textures"]), len(g["materials"])


def render_view(tris, cam, target, width=760, height=520, fov_scale=0.92, clip_y_max=None):
    cam = np.array(cam, dtype=np.float32)
    target = np.array(target, dtype=np.float32)
    fwd = target - cam
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0], dtype=np.float32))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    yy = np.linspace(0.0, 1.0, height)[:, None]
    img = np.zeros((height, width, 3), dtype=np.float32)
    img[:, :, 0] = 0.44 + 0.36 * yy
    img[:, :, 1] = 0.66 + 0.22 * yy
    img[:, :, 2] = 0.92 - 0.08 * yy
    zbuf = np.full((height, width), 1e9, dtype=np.float32)

    sun = np.array([0.52, 0.76, 0.40], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    f_len = width * fov_scale

    for v0, v1, v2, n, tex, u0, u1, u2 in tris:
        if clip_y_max is not None and (v0[1] > clip_y_max and v1[1] > clip_y_max and v2[1] > clip_y_max):
            continue
        if np.dot(n, cam - v0) <= 0.0:
            continue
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
        ndotl = max(0.0, float(np.dot(n, sun)))
        shade = 0.36 + 0.16 * max(0.0, float(n[1])) + 0.64 * ndotl
        th, tw, _ = tex.shape
        uu = ((w0 * u0[0] + w1 * u1[0] + w2 * u2[0]) % 1.0) * (tw - 1)
        vv = ((w0 * u0[1] + w1 * u1[1] + w2 * u2[1]) % 1.0) * (th - 1)
        tx = np.clip(uu[hit].astype(np.int32), 0, tw - 1)
        ty = np.clip(vv[hit].astype(np.int32), 0, th - 1)
        sub_img = img[miny:maxy + 1, minx:maxx + 1]
        sub_img[hit] = np.clip(tex[ty, tx] * shade, 0.0, 1.0)

    return np.clip(img * 255.0, 0, 255).astype(np.uint8)


def save_preview_pair(glb_path: str, name_prefix: str, ext_cam, ext_tgt, cut_cam, cut_tgt, clip_y: float):
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    tris, bmin, bmax, ntex, nmats = load_glb_for_render(glb_path)
    ext_img = render_view(tris, ext_cam, ext_tgt, width=720, height=480, fov_scale=0.84, clip_y_max=None)
    cut_img = render_view(tris, cut_cam, cut_tgt, width=720, height=480, fov_scale=0.84, clip_y_max=clip_y)
    ext_path = os.path.join(PREVIEW_DIR, f"{name_prefix}_exterior.png")
    cut_path = os.path.join(PREVIEW_DIR, f"{name_prefix}_interior_cutaway.png")
    Image.fromarray(ext_img).save(ext_path, optimize=True)
    Image.fromarray(cut_img).save(cut_path, optimize=True)
    dims = (bmax - bmin).tolist()
    return {
        "tris": len(tris),
        "bytes": os.path.getsize(glb_path),
        "textures": ntex,
        "materials": nmats,
        "dims": [round(d, 2) for d in dims],
        "ext_png": ext_path,
        "cut_png": cut_path,
    }


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    print("Building Harare sunlit PBR library (v2 refined)...")
    mat_lib = make_material_library(512)
    custom_mats = make_custom_pbr_materials(512)

    print("1/2 Exporting Avondale Clock Pavilion...")
    build_avondale_clock_pavilion(mat_lib, custom_mats)
    s1 = save_preview_pair(
        AVONDALE_GLB,
        "avondale_clock_pavilion",
        ext_cam=[18.5, 13.0, 30.5],
        ext_tgt=[0.0, 8.2, 0.0],
        cut_cam=[9.5, 16.5, 15.5],
        cut_tgt=[0.0, 0.8, -2.0],
        clip_y=4.8,
    )
    print(f"  AVONDALE: tris={s1['tris']} | bytes={s1['bytes']:,} | textures={s1['textures']} ({s1['materials']} mats) | dims={s1['dims']}")

    print("2/2 Exporting University of Zimbabwe Great Hall...")
    build_uz_great_hall(mat_lib, custom_mats)
    s2 = save_preview_pair(
        UZ_HALL_GLB,
        "uz_great_hall",
        ext_cam=[22.5, 15.0, 38.0],
        ext_tgt=[0.0, 6.8, 0.0],
        cut_cam=[14.5, 24.0, 22.0],
        cut_tgt=[0.0, 1.5, -5.0],
        clip_y=6.8,
    )
    print(f"  UZ HALL:  tris={s2['tris']} | bytes={s2['bytes']:,} | textures={s2['textures']} ({s2['materials']} mats) | dims={s2['dims']}")


if __name__ == "__main__":
    main()
