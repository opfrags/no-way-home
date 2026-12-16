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
OUT_DIR = os.path.join(SCRIPT_DIR, "assets", "blender", "westgate")
PREVIEW_DIR = os.path.join(SCRIPT_DIR, "previews", "westgate")
MALL_GLB = os.path.join(OUT_DIR, "westgate_mall_fountain_court.glb")
MONUMENT_GLB = os.path.join(OUT_DIR, "westgate_traffic_circle_monument.glb")

FONT_BOLD = "/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf"


def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.4):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_hd_sign_material(
    text: str,
    bg_rgb=(112, 42, 28),
    fg_rgb=(255, 236, 176),
    border_rgb=(232, 198, 114),
    accent_rgb=(242, 232, 210),
    font_path=FONT_BOLD,
    font_size=64,
    w=1024,
    h=192,
    metallic=0.25,
    roughness=0.28,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([0, 0, w, 10], fill=accent_rgb)
    draw.rectangle([0, h - 10, w, h], fill=accent_rgb)
    draw.rectangle([12, 14, w - 13, h - 15], outline=border_rgb, width=4)
    draw.rectangle([22, 24, w - 23, h - 25], outline=border_rgb, width=2)
    for cx in (36, w - 36):
        for cy in (38, h - 38):
            draw.ellipse([cx - 6, cy - 6, cx + 6, cy + 6], fill=border_rgb)
    try:
        font = ImageFont.truetype(font_path, font_size)
    except Exception:
        font = ImageFont.load_default()
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1]
    draw.text((tx + 3, ty + 3), text, fill=(32, 14, 10), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.2)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.where(lum > 0.55, int(min(0.82, metallic + 0.40) * 255), int(metallic * 255)).astype(np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_westgate_custom_materials(size: int = 512):
    rng = np.random.default_rng(7077)
    y, x = np.mgrid[0:size, 0:size]
    out = {}

    # 1. Warm Colonial Cream Stucco / Plaster (Westgate arches, trims, interior walls)
    n_stucco = rng.normal(0.0, 0.018, (size, size))
    trowel = 0.014 * np.sin(x * 0.06 + y * 0.04) * np.cos(y * 0.05)
    alb = np.stack([0.93 + n_stucco + trowel, 0.88 + n_stucco + trowel, 0.77 + n_stucco + trowel], axis=-1)
    out["cream_stucco"] = pack_pbr(alb, 0.60 + n_stucco * 2.5 + trowel * 2.0, np.full((size, size), 0.78), np.zeros((size, size)), 1.8)

    # 2. Sunlit Warm Stone Courtyard Paving (bright sand/buff stone tiles — NO dark slabs)
    tile = 64
    joint = (x % tile < 3) | (y % tile < 3)
    tvar = rng.normal(0.0, 0.028, (size // tile, size // tile))[(y // tile) % (size // tile), (x // tile) % (size // tile)]
    gr = rng.normal(0.0, 0.016, (size, size))
    alb = np.stack([
        np.where(joint, 0.56, 0.84 + tvar + gr),
        np.where(joint, 0.51, 0.76 + tvar * 0.9 + gr),
        np.where(joint, 0.44, 0.63 + tvar * 0.8 + gr),
    ], axis=-1)
    out["sunlit_stone_paving"] = pack_pbr(alb, np.where(joint, 0.25, 0.78 + gr), np.where(joint, 0.92, 0.74), np.zeros((size, size)), 2.5)

    # 3. Interior Mall Polished Cream-Terracotta Terrazzo Floor
    t2 = 64
    j2 = (x % t2 < 2) | (y % t2 < 2)
    fleck = (rng.random((size, size)) > 0.94).astype(np.float32)
    alb = np.stack([
        np.where(j2, 0.60, np.where(fleck > 0.5, 0.72, 0.90 + gr * 0.6)),
        np.where(j2, 0.55, np.where(fleck > 0.5, 0.46, 0.85 + gr * 0.6)),
        np.where(j2, 0.48, np.where(fleck > 0.5, 0.34, 0.76 + gr * 0.6)),
    ], axis=-1)
    out["interior_terrazzo"] = pack_pbr(alb, np.where(j2, 0.35, 0.80), np.where(j2, 0.80, 0.26), np.zeros((size, size)), 1.6)

    # 4. Warm Zimbabwean Sandstone Ashlar Masonry (Monument plinth & arches)
    rw, cw = 48, 96
    ri = y // rw
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    m_j = (y % rw < 3) | (xs % cw < 3)
    svar = rng.normal(0.0, 0.032, (size // rw + 1, size // cw + 1))[ri % (size // rw + 1), ci % (size // cw + 1)]
    grain = rng.normal(0.0, 0.02, (size, size))
    alb = np.stack([
        np.where(m_j, 0.58, 0.82 + svar + grain),
        np.where(m_j, 0.50, 0.69 + svar * 0.85 + grain),
        np.where(m_j, 0.39, 0.50 + svar * 0.70 + grain),
    ], axis=-1)
    out["sandstone_masonry"] = pack_pbr(alb, np.where(m_j, 0.22, 0.80 + grain * 1.5), np.where(m_j, 0.92, 0.76), np.zeros((size, size)), 2.8)

    # 5. Vibrant Sunlit Emerald Landscaped Turf
    blade = rng.normal(0.0, 0.038, (size, size))
    mow = 0.035 * np.sin(x * 0.05)
    alb = np.stack([
        0.15 + blade * 0.4 + mow * 0.4,
        0.55 + blade + mow,
        0.19 + blade * 0.4 + mow * 0.3,
    ], axis=-1)
    out["emerald_turf"] = pack_pbr(alb, 0.55 + blade * 2.8, np.full((size, size), 0.86), np.zeros((size, size)), 2.4)

    # 6. Bright Sunlit Harare Road Tarmac (medium warm grey — NEVER black!)
    asp = rng.normal(0.0, 0.026, (size, size))
    alb = np.stack([0.44 + asp, 0.45 + asp, 0.47 + asp], axis=-1)
    out["sunlit_road_tarmac"] = pack_pbr(alb, 0.5 + asp * 2.5, np.clip(0.84 + asp, 0.70, 0.94), np.zeros((size, size)), 2.2)

    # 7. Crisp White Road Markings
    alb = np.stack([0.96 + asp * 0.3, 0.96 + asp * 0.3, 0.94 + asp * 0.3], axis=-1)
    out["road_marking_white"] = pack_pbr(alb, 0.65 + asp, np.full((size, size), 0.65), np.zeros((size, size)), 1.4)

    # 8. Terracotta Spanish/Mediterranean Barrel Roof Tiles
    col_w, row_h = 32, 48
    arch = np.sin(((x % col_w) / float(col_w)) * math.pi)
    lap = ((y % row_h) < 4).astype(np.float32)
    tvar2 = rng.normal(0.0, 0.035, (size // row_h + 1, size // col_w + 1))[y // row_h, x // col_w]
    alb = np.stack([
        np.where(lap > 0.5, 0.42, 0.72 + 0.10 * arch + tvar2 + grain),
        np.where(lap > 0.5, 0.22, 0.34 + 0.06 * arch + tvar2 * 0.6 + grain),
        np.where(lap > 0.5, 0.14, 0.20 + 0.04 * arch + tvar2 * 0.4 + grain),
    ], axis=-1)
    out["terracotta_roof_tile"] = pack_pbr(alb, np.where(lap > 0.5, 0.25, 0.40 + 0.55 * arch), np.full((size, size), 0.72), np.zeros((size, size)), 3.2)

    # 9. Striped Terracotta-and-Cream Mediterranean Awning
    stripe = ((x // 32) % 2).astype(np.float32)
    alb = np.stack([
        np.where(stripe > 0.5, 0.76 + grain, 0.94 + grain),
        np.where(stripe > 0.5, 0.30 + grain, 0.89 + grain),
        np.where(stripe > 0.5, 0.18 + grain, 0.78 + grain),
    ], axis=-1)
    out["mall_awning"] = pack_pbr(alb, 0.60 + 0.08 * stripe, np.full((size, size), 0.80), np.zeros((size, size)), 1.8)

    # 10. Vibrant Turquoise Fountain Mosaic Water
    wave = 0.045 * np.sin(x * 0.11 + y * 0.09) + 0.035 * np.cos(x * 0.07 - y * 0.13)
    alb = np.stack([0.12 + wave, 0.68 + wave * 1.4, 0.78 + wave * 1.2], axis=-1)
    out["turquoise_water"] = pack_pbr(alb, 0.55 + wave * 3.0, np.full((size, size), 0.08), np.full((size, size), 0.10), 1.8)

    # 11. Warm Emissive Architectural Light
    cx = (x - size * 0.5) / (size * 0.5)
    cy = (y - size * 0.5) / (size * 0.5)
    glow = np.clip(1.0 - 0.30 * (cx * cx + cy * cy), 0.62, 1.0)
    alb = np.stack([0.99 * glow, 0.92 * glow, 0.68 * glow], axis=-1)
    out["warm_emissive_lamp"] = pack_pbr(alb, 0.65 + 0.25 * glow, np.full((size, size), 0.14), np.full((size, size), 0.12), 1.4)

    # 12. Bronze Chevron Relief Panel
    px = (x % 64) / 64.0
    cy_ch = (y + np.abs(px - 0.5) * 96).astype(np.int32) % 64
    ridge = ((cy_ch < 14) | ((cy_ch >= 26) & (cy_ch < 36))).astype(np.float32)
    alb = np.stack([
        np.where(ridge > 0.5, 0.64 + grain, 0.28 + grain),
        np.where(ridge > 0.5, 0.50 + grain, 0.22 + grain),
        np.where(ridge > 0.5, 0.26 + grain, 0.16 + grain),
    ], axis=-1)
    out["bronze_chevron"] = pack_pbr(alb, np.where(ridge > 0.5, 0.85, 0.32), np.where(ridge > 0.5, 0.28, 0.44), np.where(ridge > 0.5, 0.88, 0.74), 2.8)

    # 13. Vibrant Blooming Jacaranda Canopy (rich Harare purple-lavender blossoms)
    leaf = rng.normal(0.0, 0.06, (size, size))
    purple = (rng.random((size, size)) > 0.20).astype(np.float32)
    alb = np.stack([
        np.where(purple > 0.5, 0.56 + leaf, 0.24 + leaf * 0.5),
        np.where(purple > 0.5, 0.36 + leaf * 0.6, 0.46 + leaf * 0.6),
        np.where(purple > 0.5, 0.82 + leaf, 0.22 + leaf * 0.4),
    ], axis=-1)
    out["jacaranda_bloom"] = pack_pbr(alb, 0.55 + leaf * 2.5, np.full((size, size), 0.82), np.zeros((size, size)), 2.4)

    # 14. Rich Garden Mulch
    n_m = rng.normal(0.0, 0.05, (size, size))
    alb = np.stack([0.36 + n_m, 0.25 + n_m * 0.8, 0.16 + n_m * 0.6], axis=-1)
    out["soil_mulch"] = pack_pbr(alb, 0.5 + n_m * 3.0, np.full((size, size), 0.92), np.zeros((size, size)), 3.0)

    # 15. Signage
    out["westgate_mall_sign"] = make_hd_sign_material(
        "WESTGATE MALL",
        bg_rgb=(124, 46, 30),
        fg_rgb=(255, 240, 186),
        border_rgb=(236, 198, 112),
        accent_rgb=(245, 234, 212),
        font_size=72,
    )
    out["westgate_harare_sign"] = make_hd_sign_material(
        "WESTGATE  \u2022  HARARE",
        bg_rgb=(32, 62, 54),
        fg_rgb=(255, 236, 168),
        border_rgb=(228, 192, 102),
        accent_rgb=(218, 186, 128),
        font_size=62,
    )
    out["shop_cafe_sign"] = make_hd_sign_material("WESTGATE CAFE", bg_rgb=(68, 42, 28), fg_rgb=(252, 232, 182), font_size=68)
    out["shop_boutique_sign"] = make_hd_sign_material("HARARE BOUTIQUE", bg_rgb=(42, 56, 78), fg_rgb=(248, 224, 152), font_size=60)
    out["shop_books_sign"] = make_hd_sign_material("ZIM BOOKS & TECH", bg_rgb=(36, 74, 58), fg_rgb=(250, 235, 178), font_size=58)
    out["shop_bistro_sign"] = make_hd_sign_material("COURTYARD BISTRO", bg_rgb=(112, 38, 32), fg_rgb=(252, 234, 176), font_size=56)
    out["shop_cinema_sign"] = make_hd_sign_material("WESTGATE CINEMA", bg_rgb=(92, 18, 28), fg_rgb=(255, 232, 148), border_rgb=(245, 204, 96), font_size=60)
    # 16. Plush Crimson Cinema Carpet
    n_c = rng.normal(0.0, 0.03, (size, size))
    alb_c = np.stack([0.58 + n_c, 0.11 + n_c * 0.5, 0.14 + n_c * 0.5], axis=-1)
    out["cinema_carpet"] = pack_pbr(alb_c, 0.5 + n_c * 2.0, np.full((size, size), 0.90), np.zeros((size, size)), 1.6)
    return out


class WestgateBuilder(ArchitecturalBuilder):
    """ArchitecturalBuilder with 100% verified outward/upward winding on all primitives."""

    def add_cylinder(self, mat, cx, y0, cz, r_bot, r_top, height, segs=16, uv_scale=0.35, cap_top=True, cap_bot=False):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
            p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
            p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
            p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
            # Outward winding: (p1 -> p0) x (p2 -> p1) points radially OUTWARD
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
                uv.append((0.5 + r_top * uv_scale * math.cos(a), 0.5 + r_top * uv_scale * math.sin(a)))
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
                uv.append((0.5 + r_bot * uv_scale * math.cos(a), 0.5 + r_bot * uv_scale * math.sin(a)))
            for i in range(segs):
                idx.extend([c_idx, c_idx + 1 + i, c_idx + 1 + (i + 1) % segs])

    def add_ring(self, mat, cx, y0, cz, r_in, r_out, height, segs=24, uv_scale=0.35):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
            # Outer wall (outward normal)
            self.add_quad(
                mat,
                (cx + r_out * c1, y0, cz + r_out * s1),
                (cx + r_out * c0, y0, cz + r_out * s0),
                (cx + r_out * c0, y1, cz + r_out * s0),
                (cx + r_out * c1, y1, cz + r_out * s1),
                uv_scale,
            )
            # Inner wall (inward normal toward hole)
            self.add_quad(
                mat,
                (cx + r_in * c0, y0, cz + r_in * s0),
                (cx + r_in * c1, y0, cz + r_in * s1),
                (cx + r_in * c1, y1, cz + r_in * s1),
                (cx + r_in * c0, y1, cz + r_in * s0),
                uv_scale,
            )
            # Top rim (+Y upward normal)
            self.add_quad(
                mat,
                (cx + r_in * c0, y1, cz + r_in * s0),
                (cx + r_in * c1, y1, cz + r_in * s1),
                (cx + r_out * c1, y1, cz + r_out * s1),
                (cx + r_out * c0, y1, cz + r_out * s0),
                uv_scale,
            )

    def add_sign_quad(self, mat, p0, p1, p2, p3):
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

    def _rot_pt(self, cx, cy, cz, lx, ly, lz, yaw):
        c, s = math.cos(yaw), math.sin(yaw)
        return (cx + lx * c + lz * s, cy + ly, cz - lx * s + lz * c)

    def add_rotated_box(self, mat, cx, cy, cz, sx, sy, sz, yaw, uv_scale=0.25):
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        def p(lx, ly, lz):
            return self._rot_pt(cx, cy, cz, lx, ly, lz, yaw)
        self.add_quad(mat, p(-hx, -hy, hz), p(hx, -hy, hz), p(hx, hy, hz), p(-hx, hy, hz), uv_scale)
        self.add_quad(mat, p(hx, -hy, -hz), p(-hx, -hy, -hz), p(-hx, hy, -hz), p(hx, hy, -hz), uv_scale)
        self.add_quad(mat, p(hx, -hy, hz), p(hx, -hy, -hz), p(hx, hy, -hz), p(hx, hy, hz), uv_scale)
        self.add_quad(mat, p(-hx, -hy, -hz), p(-hx, -hy, hz), p(-hx, hy, hz), p(-hx, hy, -hz), uv_scale)
        self.add_quad(mat, p(-hx, hy, hz), p(hx, hy, hz), p(hx, hy, -hz), p(-hx, hy, -hz), uv_scale)
        self.add_quad(mat, p(-hx, -hy, -hz), p(hx, -hy, -hz), p(hx, -hy, hz), p(-hx, -hy, hz), uv_scale)

    def add_rotated_sign_box(self, sign_mat, frame_mat, cx, cy, cz, width, height, depth, yaw, double_sided=False):
        self.add_rotated_box(frame_mat, cx, cy, cz, width + 0.16, height + 0.16, depth, yaw, 0.4)
        hw, hh, hd = width * 0.5, height * 0.5, depth * 0.5 + 0.025
        def p(lx, ly, lz):
            return self._rot_pt(cx, cy, cz, lx, ly, lz, yaw)
        self.add_sign_quad(sign_mat, p(-hw, -hh, hd), p(hw, -hh, hd), p(hw, hh, hd), p(-hw, hh, hd))
        if double_sided:
            self.add_sign_quad(sign_mat, p(hw, -hh, -hd), p(-hw, -hh, -hd), p(-hw, hh, -hd), p(hw, hh, -hd))

    def add_arc_wall(self, mat, cx, cz, r_in, r_out, y0, y1, a0, a1, segs=12, uv_scale=0.25, cap_ends=True):
        for i in range(segs):
            t0 = a0 + (a1 - a0) * i / segs
            t1 = a0 + (a1 - a0) * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(t0), math.sin(t0), math.cos(t1), math.sin(t1)
            oi0 = (cx + r_out * c0, y0, cz + r_out * s0)
            oi1 = (cx + r_out * c1, y0, cz + r_out * s1)
            ot1 = (cx + r_out * c1, y1, cz + r_out * s1)
            ot0 = (cx + r_out * c0, y1, cz + r_out * s0)
            ii0 = (cx + r_in * c0, y0, cz + r_in * s0)
            ii1 = (cx + r_in * c1, y0, cz + r_in * s1)
            it1 = (cx + r_in * c1, y1, cz + r_in * s1)
            it0 = (cx + r_in * c0, y1, cz + r_in * s0)
            self.add_quad(mat, oi1, oi0, ot0, ot1, uv_scale)
            self.add_quad(mat, ii0, ii1, it1, it0, uv_scale)
            self.add_quad(mat, it0, it1, ot1, ot0, uv_scale)
            self.add_quad(mat, oi0, oi1, ii1, ii0, uv_scale)
        if cap_ends:
            for ang, flip in ((a0, False), (a1, True)):
                ca, sa = math.cos(ang), math.sin(ang)
                p_in0 = (cx + r_in * ca, y0, cz + r_in * sa)
                p_out0 = (cx + r_out * ca, y0, cz + r_out * sa)
                p_out1 = (cx + r_out * ca, y1, cz + r_out * sa)
                p_in1 = (cx + r_in * ca, y1, cz + r_in * sa)
                if flip:
                    self.add_quad(mat, p_in0, p_out0, p_out1, p_in1, uv_scale)
                else:
                    self.add_quad(mat, p_out0, p_in0, p_in1, p_out1, uv_scale)

    def add_sloped_arc_roof(self, mat, cx, cz, r_in, r_out, y_in, y_out, thick, a0, a1, segs=24, uv_scale=0.28):
        """Builds a pitched curved Mediterranean barrel-tile roof slab."""
        for i in range(segs):
            t0 = a0 + (a1 - a0) * i / segs
            t1 = a0 + (a1 - a0) * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(t0), math.sin(t0), math.cos(t1), math.sin(t1)
            it0 = (cx + r_in * c0, y_in + thick, cz + r_in * s0)
            it1 = (cx + r_in * c1, y_in + thick, cz + r_in * s1)
            ot1 = (cx + r_out * c1, y_out + thick, cz + r_out * s1)
            ot0 = (cx + r_out * c0, y_out + thick, cz + r_out * s0)
            ib0 = (cx + r_in * c0, y_in, cz + r_in * s0)
            ib1 = (cx + r_in * c1, y_in, cz + r_in * s1)
            ob1 = (cx + r_out * c1, y_out, cz + r_out * s1)
            ob0 = (cx + r_out * c0, y_out, cz + r_out * s0)
            # Top sloped surface (+Y outward)
            self.add_quad(mat, it0, it1, ot1, ot0, uv_scale)
            # Underside soffit
            self.add_quad(mat, ob0, ob1, ib1, ib0, uv_scale)
            # Inner eave fascia
            self.add_quad(mat, ib0, ib1, it1, it0, uv_scale)
            # Outer ridge fascia
            self.add_quad(mat, ob1, ob0, ot0, ot1, uv_scale)

    def add_curved_railing(self, mat, cx, cz, radius, y_base, height, a0, a1, segs=16, balusters_per_seg=2):
        self.add_arc_wall(mat, cx, cz, radius - 0.04, radius + 0.04, y_base + height - 0.07, y_base + height, a0, a1, segs, 0.5, True)
        self.add_arc_wall(mat, cx, cz, radius - 0.025, radius + 0.025, y_base + height * 0.50, y_base + height * 0.55, a0, a1, segs, 0.5, True)
        self.add_arc_wall(mat, cx, cz, radius - 0.03, radius + 0.03, y_base + 0.06, y_base + 0.12, a0, a1, segs, 0.5, True)
        total_b = segs * balusters_per_seg
        for i in range(total_b + 1):
            ang = a0 + (a1 - a0) * i / total_b
            bx = cx + radius * math.cos(ang)
            bz = cz + radius * math.sin(ang)
            is_post = (i % (balusters_per_seg * 2) == 0)
            w = 0.08 if is_post else 0.035
            h = height + (0.06 if is_post else -0.02)
            self.add_rotated_box(mat, bx, y_base + h * 0.5, bz, w, h, w, -ang, 0.5)

    def add_arch_span(self, mat, trim_mat, cx, cz, yaw, half_span, y_spring, depth, thickness, segs=10, uv_scale=0.3):
        r_in = half_span
        r_out = half_span + thickness
        hd = depth * 0.5
        def p(lx, ly, lz):
            return self._rot_pt(cx, y_spring, cz, lx, ly, lz, yaw)
        for i in range(segs):
            a0 = math.pi * i / segs
            a1 = math.pi * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
            self.add_quad(mat, p(r_in * c0, r_in * s0, hd), p(r_out * c0, r_out * s0, hd),
                          p(r_out * c1, r_out * s1, hd), p(r_in * c1, r_in * s1, hd), uv_scale)
            self.add_quad(mat, p(r_out * c0, r_out * s0, -hd), p(r_in * c0, r_in * s0, -hd),
                          p(r_in * c1, r_in * s1, -hd), p(r_out * c1, r_out * s1, -hd), uv_scale)
            self.add_quad(mat, p(r_in * c0, r_in * s0, -hd), p(r_in * c0, r_in * s0, hd),
                          p(r_in * c1, r_in * s1, hd), p(r_in * c1, r_in * s1, -hd), uv_scale)
            self.add_quad(mat, p(r_out * c0, r_out * s0, hd), p(r_out * c0, r_out * s0, -hd),
                          p(r_out * c1, r_out * s1, -hd), p(r_out * c1, r_out * s1, hd), uv_scale)
            if trim_mat is not None:
                rt = r_in + 0.08
                for sgn in (1.0, -1.0):
                    zt = sgn * (hd + 0.04)
                    if sgn > 0:
                        self.add_quad(trim_mat, p(r_in * c0, r_in * s0, zt), p(rt * c0, rt * s0, zt),
                                      p(rt * c1, rt * s1, zt), p(r_in * c1, r_in * s1, zt), 0.5)
                    else:
                        self.add_quad(trim_mat, p(rt * c0, rt * s0, zt), p(r_in * c0, r_in * s0, zt),
                                      p(r_in * c1, r_in * s1, zt), p(rt * c1, rt * s1, zt), 0.5)
        self.add_rotated_box(trim_mat or mat, cx, y_spring + r_in + thickness * 0.52, cz,
                             0.38, thickness * 1.10, depth + 0.14, yaw, 0.4)

    def add_detailed_jacaranda(self, cx, y0, cz, scale=1.0, rot_offset=0.0):
        self.add_cylinder("warm_wood", cx, y0, cz, 0.34 * scale, 0.22 * scale, 1.45 * scale, 10, 0.4)
        self.add_cylinder("warm_wood", cx, y0 + 1.40 * scale, cz, 0.22 * scale, 0.16 * scale, 1.45 * scale, 10, 0.4)
        for k in range(3):
            ang = rot_offset + k * (2.0 * math.pi / 3.0)
            bx = cx + math.cos(ang) * 0.52 * scale
            bz = cz + math.sin(ang) * 0.52 * scale
            self.add_cylinder("warm_wood", bx, y0 + 2.4 * scale, bz, 0.13 * scale, 0.08 * scale, 1.05 * scale, 8, 0.4)
        clusters = [
            (0.0, 3.85, 0.0, 2.35, 1.35),
            (-1.35, 3.40, 0.85, 1.65, 1.05),
            (1.40, 3.45, -0.75, 1.70, 1.10),
            (0.65, 3.55, 1.30, 1.55, 1.00),
            (-0.95, 3.60, -1.20, 1.60, 1.05),
            (0.10, 4.80, 0.10, 1.65, 0.95),
            (-0.70, 4.40, 0.60, 1.25, 0.80),
            (0.75, 4.35, -0.55, 1.20, 0.80),
        ]
        c_rot, s_rot = math.cos(rot_offset), math.sin(rot_offset)
        for ox, oy, oz, rx, ry in clusters:
            rx_p = ox * c_rot - oz * s_rot
            rz_p = ox * s_rot + oz * c_rot
            self.add_cylinder(
                "jacaranda_bloom",
                cx + rx_p * scale,
                y0 + (oy - ry * 0.5) * scale,
                cz + rz_p * scale,
                rx * 0.88 * scale,
                rx * 0.62 * scale,
                ry * scale,
                10,
                0.38,
                cap_top=True,
                cap_bot=True,
            )

    def add_rotated_bench(self, cx, y0, cz, yaw):
        for dz in (-0.20, 0.0, 0.20):
            px, py, pz = self._rot_pt(cx, y0 + 0.48, cz, 0.0, 0.0, dz, yaw)
            self.add_rotated_box("warm_wood", px, py, pz, 2.1, 0.06, 0.15, yaw, 0.5)
        for dy in (0.72, 0.92):
            px, py, pz = self._rot_pt(cx, y0 + dy, cz, 0.0, 0.0, -0.30, yaw)
            self.add_rotated_box("warm_wood", px, py, pz, 2.1, 0.14, 0.05, yaw, 0.5)
        for dx in (-0.82, 0.0, 0.82):
            px, py, pz = self._rot_pt(cx, y0 + 0.24, cz, dx, 0.0, 0.0, yaw)
            self.add_rotated_box("dark_bronze_metal", px, py, pz, 0.08, 0.48, 0.56, yaw, 0.5)
            bx, by, bz = self._rot_pt(cx, y0 + 0.62, cz, dx, 0.0, -0.30, yaw)
            self.add_rotated_box("dark_bronze_metal", bx, by, bz, 0.07, 0.76, 0.07, yaw, 0.5)

    def add_bollard(self, cx, y0, cz):
        self.add_cylinder("sandstone_masonry", cx, y0, cz, 0.16, 0.14, 0.78, 10, 0.5)
        self.add_cylinder("dark_bronze_metal", cx, y0 + 0.78, cz, 0.15, 0.11, 0.14, 10, 0.5)
        self.add_cylinder("warm_emissive_lamp", cx, y0 + 0.68, cz, 0.155, 0.155, 0.07, 10, 0.5)

    def add_walkable_room(self, cx, y0, cz, width, depth, height, yaw, sign_mat, room_type="cafe"):
        """
        Builds a true hollow, enterable 1:1 meter ground-floor retail/cafe room
        centered at (cx, cz), facing +local_Z (toward the hollow mall corridor),
        with a 2.4m tall x 2.2m wide OPEN doorway, interior terrazzo floor,
        cream plaster walls, counter, shelving, and cafe tables/chairs.
        """
        hw, hd = width * 0.5, depth * 0.5
        wt = 0.26  # wall thickness
        door_w = 2.20
        door_h = 2.40

        def box(mat, lx, ly, lz, sx, sy, sz, uvs=0.35):
            px, py, pz = self._rot_pt(cx, y0 + ly, cz, lx, 0.0, lz, yaw)
            self.add_rotated_box(mat, px, py, pz, sx, sy, sz, yaw, uvs)

        # Interior terrazzo floor slab
        box("interior_terrazzo", 0.0, 0.04, 0.0, width, 0.08, depth, 0.30)
        # Rear exterior terracotta wall + interior cream liner (split at y=2.4m for clean interior cutaways)
        box("terracotta_brick", 0.0, 1.20, -hd + wt * 0.5, width, 2.40, wt, 0.28)
        box("terracotta_brick", 0.0, 2.40 + (height - 2.40) * 0.5, -hd + wt * 0.5, width, height - 2.40, wt, 0.28)
        box("cream_stucco", 0.0, 1.20, -hd + wt + 0.03, width - 2 * wt, 2.36, 0.06, 0.30)
        box("cream_stucco", 0.0, 2.40 + (height - 2.40) * 0.5, -hd + wt + 0.03, width - 2 * wt, height - 2.44, 0.06, 0.30)
        # Left & right partition walls (cream stucco, split at y=2.4m)
        for sgn in (-1.0, 1.0):
            wx = sgn * (hw - wt * 0.5)
            box("cream_stucco", wx, 1.20, 0.0, wt, 2.40, depth, 0.30)
            box("cream_stucco", wx, 2.40 + (height - 2.40) * 0.5, 0.0, wt, height - 2.40, depth, 0.30)

        # Front wall (+hd) with 2.4m x 2.2m OPEN doorway in center & shopfront display windows flanking
        side_w = (width - door_w) * 0.5
        for sgn in (-1.0, 1.0):
            sx_c = sgn * (door_w * 0.5 + side_w * 0.5)
            # Low terracotta & cream stall-riser wall below display window
            box("terracotta_brick", sx_c, 0.45, hd - wt * 0.5, side_w, 0.90, wt, 0.35)
            # Display window glass (recessed thin pane) & bronze frame
            box("curtain_glass_blue", sx_c, 1.85, hd - wt * 0.5, side_w - 0.24, 1.75, 0.06, 0.35)
            box("dark_bronze_metal", sx_c, 0.94, hd - wt * 0.5, side_w, 0.08, wt + 0.04, 0.5)
            box("dark_bronze_metal", sx_c, 2.75, hd - wt * 0.5, side_w, 0.08, wt + 0.04, 0.5)
            # Wall above display window
            box("cream_stucco", sx_c, 2.75 + (height - 2.75) * 0.5, hd - wt * 0.5, side_w, height - 2.75, wt, 0.30)

        # Open doorway header transom (y = 2.40m to height) — 2.4m clear open walkthrough!
        box("cream_stucco", 0.0, door_h + (height - door_h) * 0.5, hd - wt * 0.5, door_w, height - door_h, wt, 0.30)
        # Bronze doorway jambs & lintel framing the 2.4m x 2.2m opening
        box("dark_bronze_metal", -door_w * 0.5, door_h * 0.5, hd - wt * 0.5, 0.12, door_h, wt + 0.06, 0.5)
        box("dark_bronze_metal", door_w * 0.5, door_h * 0.5, hd - wt * 0.5, 0.12, door_h, wt + 0.06, 0.5)
        box("dark_bronze_metal", 0.0, door_h + 0.06, hd - wt * 0.5, door_w + 0.24, 0.12, wt + 0.08, 0.5)

        # Shopfront fascia sign above the open doorway
        sx, sy, sz = self._rot_pt(cx, y0 + 3.25, cz, 0.0, 0.0, hd + 0.14, yaw)
        self.add_rotated_sign_box(sign_mat, "dark_bronze_metal", sx, sy, sz, min(width - 0.6, 4.4), 0.78, 0.20, yaw, False)

        # Interior ceiling light strip
        box("warm_emissive_lamp", 0.0, height - 0.14, 0.0, width * 0.55, 0.08, 0.40, 0.5)

        # Interior Furnishings: Counters, Shelving, Cafe Tables/Chairs
        if room_type == "cafe":
            # L-shaped espresso / service counter along rear-left
            box("warm_wood", -0.65, 0.52, -hd + 1.45, width * 0.56, 0.96, 0.72, 0.45)
            box("sandstone_masonry", -0.65, 1.03, -hd + 1.45, width * 0.58, 0.08, 0.80, 0.45)
            # Espresso machine & pastry glass display case on counter
            box("brushed_steel", -1.45, 1.32, -hd + 1.40, 0.75, 0.50, 0.48, 0.5)
            box("curtain_glass_gold", 0.15, 1.30, -hd + 1.45, 1.05, 0.46, 0.52, 0.45)
            # Rear menu/shelf wall unit
            box("warm_wood", -0.5, 1.65, -hd + 0.42, width * 0.62, 1.85, 0.30, 0.45)
            # 2 Cafe seating tables with chairs in front seating zone
            for tx in (-1.55, 1.55):
                box("dark_bronze_metal", tx, 0.38, 0.85, 0.12, 0.74, 0.12, 0.5)
                box("warm_wood", tx, 0.77, 0.85, 0.92, 0.06, 0.92, 0.5)
                for cx_o in (-0.65, 0.65):
                    box("warm_wood", tx + cx_o, 0.45, 0.85, 0.40, 0.06, 0.40, 0.5)
                    box("dark_bronze_metal", tx + cx_o, 0.22, 0.85, 0.36, 0.44, 0.36, 0.5)
        elif room_type == "cinema":
            # Plush crimson carpet runner from open doorway into ticket lobby
            box("cinema_carpet", 0.0, 0.095, 0.45, 2.35, 0.03, depth - 1.4, 0.40)
            # Central Cinema Ticket Box Office Counter at rear-center
            box("warm_wood", 0.0, 0.54, -hd + 1.55, width * 0.62, 1.00, 0.82, 0.45)
            box("sandstone_masonry", 0.0, 1.07, -hd + 1.55, width * 0.65, 0.08, 0.90, 0.45)
            for kx in (-0.95, 0.0, 0.95):
                box("dark_bronze_metal", kx, 1.32, -hd + 1.55, 0.46, 0.42, 0.14, 0.5)
                box("warm_emissive_lamp", kx, 1.34, -hd + 1.63, 0.36, 0.28, 0.04, 0.5)
            # Glowing movie showtime marquee board on rear wall
            box("dark_bronze_metal", 0.0, 1.85, -hd + 0.36, width * 0.68, 1.15, 0.12, 0.5)
            box("warm_emissive_lamp", 0.0, 1.85, -hd + 0.43, width * 0.62, 0.92, 0.04, 0.5)
            # Concessions / popcorn glass showcase on west wall & queue stanchions
            box("warm_wood", -hw + 0.72, 0.52, 0.35, 0.72, 0.96, 2.2, 0.45)
            box("curtain_glass_gold", -hw + 0.72, 1.24, 0.35, 0.62, 0.48, 1.8, 0.45)
            for st_z in (0.2, 1.35):
                box("dark_bronze_metal", 1.25, 0.50, st_z, 0.14, 0.92, 0.14, 0.5)
                box("dark_bronze_metal", 1.95, 0.50, st_z, 0.14, 0.92, 0.14, 0.5)
        else:
            # Retail checkout counter at rear
            box("warm_wood", 0.0, 0.52, -hd + 1.35, width * 0.52, 0.96, 0.70, 0.45)
            box("sandstone_masonry", 0.0, 1.03, -hd + 1.35, width * 0.55, 0.08, 0.78, 0.45)
            box("dark_bronze_metal", 0.35, 1.24, -hd + 1.35, 0.45, 0.34, 0.36, 0.5)
            # Side wall display shelving units
            for sgn in (-1.0, 1.0):
                for sh_y in (0.55, 1.25, 1.95):
                    box("warm_wood", sgn * (hw - 0.55), sh_y, -0.35, 0.48, 0.07, depth * 0.56, 0.5)
                box("dark_bronze_metal", sgn * (hw - 0.55), 1.15, -0.35, 0.50, 2.25, 0.08, 0.5)
            # Center merchandise display island
            box("warm_wood", 0.0, 0.46, 0.55, 1.85, 0.84, 0.95, 0.45)
            box("sandstone_masonry", 0.0, 0.91, 0.55, 1.92, 0.07, 1.02, 0.45)

    def add_walkable_staircase(self, cx, y0, cz, yaw, width=2.2, steps=16, rise=0.26, tread=0.30):
        """Builds a true 1:1 walkable staircase with stone treads, risers, and bronze handrails."""
        total_h = steps * rise
        total_d = steps * tread
        for i in range(steps):
            sy = y0 + (i + 0.5) * rise
            sz = (i - steps * 0.5 + 0.5) * tread
            # Solid step block supporting the flight
            step_h = (i + 1) * rise
            px, py, pz = self._rot_pt(cx, y0 + step_h * 0.5, cz, 0.0, 0.0, sz, yaw)
            self.add_rotated_box("sandstone_masonry", px, py, pz, width, step_h, tread + 0.02, yaw, 0.35)
            # Bronze anti-slip nosing strip
            nx, ny, nz = self._rot_pt(cx, y0 + (i + 1) * rise, cz, 0.0, 0.0, sz - tread * 0.45, yaw)
            self.add_rotated_box("dark_bronze_metal", nx, ny, nz, width + 0.02, 0.03, 0.05, yaw, 0.5)
        # Side bronze stringer posts & handrail
        for sgn in (-1.0, 1.0):
            hx_l = sgn * (width * 0.5 + 0.06)
            for p_idx in (0, steps // 2, steps - 1):
                pz_l = (p_idx - steps * 0.5 + 0.5) * tread
                py_l = y0 + (p_idx + 1) * rise + 0.52
                px, py, pz = self._rot_pt(cx, py_l, cz, hx_l, 0.0, pz_l, yaw)
                self.add_rotated_box("dark_bronze_metal", px, py, pz, 0.07, 1.04, 0.07, yaw, 0.5)
        # Top landing slab
        lx, ly, lz = self._rot_pt(cx, y0 + total_h - 0.14, cz, 0.0, 0.0, total_d * 0.5 + 0.65, yaw)
        self.add_rotated_box("cream_stucco", lx, ly, lz, width + 0.2, 0.28, 1.35, yaw, 0.35)


def build_westgate_mall_fountain_court(mat_lib: dict, custom_mats: dict):
    b = WestgateBuilder()
    for k, v in custom_mats.items():
        b.register_custom_material(k, v)

    # 1. Sunlit Stone Courtyard Paving (NO BLACK GROUND SLAB!)
    # Raised sunlit sandstone curb border + bright warm stone courtyard plaza
    b.add_box("sandstone_masonry", 0.0, 0.09, 1.5, 58.0, 0.18, 48.0, 0.16)
    b.add_box("sunlit_stone_paving", 0.0, 0.22, 1.5, 56.4, 0.10, 46.4, 0.22)

    # Decorative circular & radial terracotta brick courtyard mosaic bands around fountain
    f_cx, f_cz = 0.0, 3.0
    b.add_ring("terracotta_brick", f_cx, 0.26, f_cz, 5.2, 6.1, 0.04, 36, 0.35)
    b.add_ring("sandstone_masonry", f_cx, 0.26, f_cz, 9.5, 10.3, 0.04, 40, 0.35)
    b.add_ring("terracotta_brick", f_cx, 0.26, f_cz, 13.4, 14.1, 0.04, 44, 0.35)
    for k in range(8):
        ang = k * math.pi / 4.0
        px = f_cx + math.cos(ang) * 9.8
        pz = f_cz + math.sin(ang) * 9.8
        b.add_rotated_box("terracotta_brick", px, 0.285, pz, 7.6, 0.03, 0.72, -ang, 0.35)

    # 2. Curved Red-Brick & Cream Colonial/Mediterranean Colonnade + Hollow Walkable Mall Corridor
    arc_cx, arc_cz = 0.0, 3.0
    r_col = 15.0       # Front colonnade archways radius
    r_corr_out = 19.2  # Outer wall of the 4.2m wide hollow walkable mall corridor
    r_shop_back = 25.0 # Rear perimeter of the enterable retail/cafe rooms
    y_g = 0.27         # Ground floor elevation
    y_l2 = 5.15        # Upper balcony floor elevation (ceiling slab underside at 4.83m >= 4.8m for clean <4.0m cutaway)
    y_roof = 9.15      # Upper eaves elevation

    a_start = math.radians(-192.0)
    a_end = math.radians(12.0)
    num_bays = 12
    d_ang = (a_end - a_start) / num_bays

    # Hollow walkable corridor terrazzo floor slab
    b.add_arc_wall("interior_terrazzo", arc_cx, arc_cz, r_col - 0.45, r_corr_out + 0.25, y_g - 0.02, y_g + 0.06, a_start, a_end, 28, 0.28)
    # Upper-level balcony floor / corridor ceiling slab (cream stucco, Y in [4.83, 5.15] >= 4.8m)
    b.add_arc_wall("cream_stucco", arc_cx, arc_cz, r_col - 0.55, r_shop_back + 0.25, y_l2 - 0.32, y_l2, a_start, a_end, 28, 0.24)
    # Terracotta cornice molding band at balcony edge
    b.add_arc_wall("terracotta_brick", arc_cx, arc_cz, r_col - 0.62, r_col - 0.42, y_l2 - 0.26, y_l2 - 0.04, a_start, a_end, 28, 0.35)
    # Upper roofline cream entablature & eaves
    b.add_arc_wall("cream_stucco", arc_cx, arc_cz, r_col - 0.60, r_shop_back + 0.35, y_roof - 0.30, y_roof + 0.12, a_start, a_end, 28, 0.24)
    # Pitched Mediterranean Spanish barrel-tile roof over the entire curved arcade
    b.add_sloped_arc_roof("terracotta_roof_tile", arc_cx, arc_cz, r_col - 0.85, (r_col + r_shop_back) * 0.5, y_roof + 0.08, y_roof + 2.35, 0.22, a_start, a_end, 28, 0.28)
    b.add_sloped_arc_roof("terracotta_roof_tile", arc_cx, arc_cz, (r_col + r_shop_back) * 0.5, r_shop_back + 0.70, y_roof + 2.35, y_roof + 0.15, 0.22, a_start, a_end, 28, 0.28)
    # Upper-level rear exterior terracotta wall
    b.add_arc_wall("terracotta_brick", arc_cx, arc_cz, r_shop_back - 0.35, r_shop_back, y_l2, y_roof - 0.25, a_start, a_end, 28, 0.24)

    # Continuous curved wrought-iron/bronze upper balcony railings
    b.add_curved_railing("dark_bronze_metal", arc_cx, arc_cz, r_col - 0.26, y_l2, 1.08, a_start + 0.02, a_end - 0.02, segs=28, balusters_per_seg=2)

    # Enterable ground-floor room bay indices (4 distinct hollow walkable rooms with 2.4m open doorways!)
    # Bays 2 (Cafe), 5 (Cinema Ticket Lobby), 7 (Retail Shop), 9 (Courtyard Bistro)
    enterable_rooms = {
        2: ("shop_cafe_sign", "cafe"),
        5: ("shop_cinema_sign", "cinema"),
        7: ("shop_books_sign", "retail"),
        9: ("shop_bistro_sign", "cafe"),
    }

    for i in range(num_bays):
        a0 = a_start + i * d_ang
        a1 = a0 + d_ang
        am = 0.5 * (a0 + a1)
        yaw_in = math.atan2(-math.cos(am), -math.sin(am))

        # --- GROUND FLOOR OPEN 3.2m COLONNADE ARCHWAY ---
        # Clear opening height = 3.20 m (spring at y_g + 1.82 m, arch radius = 1.38 m => crown at y_g + 3.20 m!)
        arch_x = arc_cx + r_col * math.cos(am)
        arch_z = arc_cz + r_col * math.sin(am)
        b.add_arch_span("cream_stucco", "terracotta_brick", arch_x, arch_z, yaw_in, 1.38, y_g + 1.82, 0.62, 0.42, segs=10, uv_scale=0.35)
        # Spandrel infill wall above arch up to raised 4.83m balcony slab (ymax=4.83 > 4.35, cleanly sliced in cutaway)
        sp_y0 = y_g + 3.45
        sp_y1 = y_l2 - 0.32
        b.add_rotated_box("terracotta_brick", arch_x, 0.5 * (sp_y0 + sp_y1), arch_z, r_col * d_ang * 0.88, sp_y1 - sp_y0, 0.48, yaw_in, 0.30)

        # Recessed warm ceiling downlight inside the hollow corridor (at 4.79m, cleanly sliced in cutaway)
        lx = arc_cx + ((r_col + r_corr_out) * 0.5) * math.cos(am)
        lz = arc_cz + ((r_col + r_corr_out) * 0.5) * math.sin(am)
        b.add_cylinder("warm_emissive_lamp", lx, y_l2 - 0.36, lz, 0.22, 0.22, 0.05, 8, 0.5)

        # --- GROUND FLOOR SHOPFRONT / ENTERABLE WALKABLE ROOM ---
        if i in enterable_rooms:
            s_mat, r_type = enterable_rooms[i]
            # Place hollow walkable room centered at r = 22.15 m (front wall aligns at r = 19.2 m corridor edge)
            r_mid = 22.15
            rx = arc_cx + r_mid * math.cos(am)
            rz = arc_cz + r_mid * math.sin(am)
            b.add_walkable_room(rx, y_g + 0.04, rz, width=5.6, depth=5.8, height=4.52, yaw=yaw_in, sign_mat=s_mat, room_type=r_type)
        else:
            # Closed decorative retail bay along corridor back wall (with striped awning & cream trim)
            sx = arc_cx + r_corr_out * math.cos(am)
            sz = arc_cz + r_corr_out * math.sin(am)
            bay_w = r_corr_out * d_ang * 0.96
            b.add_rotated_box("terracotta_brick", sx, y_g + 0.45, sz, bay_w, 0.90, 0.28, yaw_in, 0.30)
            b.add_rotated_box("curtain_glass_gold" if i % 2 == 0 else "curtain_glass_blue", sx, y_g + 2.05, sz, bay_w - 0.55, 2.35, 0.16, yaw_in, 0.32)
            # Upper stucco fascia stretching cleanly up to raised ceiling slab (sliced in cutaway)
            fa_y0 = y_g + 3.22
            fa_y1 = y_l2 - 0.30
            b.add_rotated_box("cream_stucco", sx, 0.5 * (fa_y0 + fa_y1), sz, bay_w, fa_y1 - fa_y0, 0.28, yaw_in, 0.30)
            # Striped terracotta-and-cream awning projecting into corridor
            ax_p, _, az_p = b._rot_pt(sx, 0.0, sz, 0.0, 0.0, 0.62, yaw_in)
            b.add_rotated_box("mall_awning", ax_p, y_g + 3.18, az_p, bay_w - 0.5, 0.20, 1.05, yaw_in, 0.45)
            # Rear exterior wall split at y_g + 2.40m for clean cutaway framing
            b.add_arc_wall("terracotta_brick", arc_cx, arc_cz, r_shop_back - 0.35, r_shop_back, y_g, y_g + 2.40, a0, a1, 3, 0.25, False)
            b.add_arc_wall("terracotta_brick", arc_cx, arc_cz, r_shop_back - 0.35, r_shop_back, y_g + 2.40, y_l2, a0, a1, 3, 0.25, False)

        # --- UPPER FLOOR COLONNADE ARCHES & RECESSED BOUTIQUE FRONTS ---
        b.add_arch_span("cream_stucco", "terracotta_brick", arch_x, arch_z, yaw_in, 1.38, y_l2 + 2.15, 0.54, 0.38, segs=10, uv_scale=0.35)
        ux = arc_cx + r_corr_out * math.cos(am)
        uz = arc_cz + r_corr_out * math.sin(am)
        ubay_w = r_corr_out * d_ang * 0.96
        b.add_rotated_box("cream_stucco", ux, y_l2 + 0.45, uz, ubay_w, 0.90, 0.24, yaw_in, 0.30)
        b.add_rotated_box("curtain_glass_blue" if i % 2 == 0 else "curtain_glass_gold", ux, y_l2 + 2.10, uz, ubay_w - 0.60, 2.45, 0.14, yaw_in, 0.32)
        b.add_rotated_box("terracotta_brick", ux, y_l2 + 3.60, uz, ubay_w, 0.72, 0.26, yaw_in, 0.30)

    # Structural Red-Brick & Cream Colonnade Piers (13 piers framing the 12 open 3.2m archways)
    for i in range(num_bays + 1):
        ang = a_start + i * d_ang
        yaw_in = math.atan2(-math.cos(ang), -math.sin(ang))
        px = arc_cx + r_col * math.cos(ang)
        pz = arc_cz + r_col * math.sin(ang)
        # Ground pier: sandstone plinth + split terracotta brick shaft (clean cutaway) + cream stucco capital
        b.add_rotated_box("sandstone_masonry", px, y_g + 0.42, pz, 0.88, 0.84, 0.88, yaw_in, 0.35)
        b.add_rotated_box("terracotta_brick", px, y_g + 2.16, pz, 0.74, 2.64, 0.74, yaw_in, 0.30)
        b.add_rotated_box("terracotta_brick", px, 4.21, pz, 0.74, 0.94, 0.74, yaw_in, 0.30)
        b.add_rotated_box("cream_stucco", px, y_l2 - 0.30, pz, 0.96, 0.34, 0.96, yaw_in, 0.35)
        # Upper pier: cream stucco column with terracotta trim + capital
        b.add_rotated_box("cream_stucco", px, y_l2 + 1.85, pz, 0.68, 3.70, 0.68, yaw_in, 0.30)
        b.add_rotated_box("terracotta_brick", px, y_roof - 0.25, pz, 0.88, 0.30, 0.88, yaw_in, 0.35)

    # 3. Wing End-Cap Architecture & Walkable Grand Staircases at SW and SE Ends of the Curved Arcade
    for end_ang, s_sign in ((a_start, -1.0), (a_end, 1.0)):
        # Close the back-wing end wall cleanly with terracotta brick (split at y_g+2.40m for cutaway; corridor stays open!)
        end_r_mid = (r_corr_out + r_shop_back) * 0.5
        ex = arc_cx + end_r_mid * math.cos(end_ang)
        ez = arc_cz + end_r_mid * math.sin(end_ang)
        eyaw = math.atan2(-math.sin(end_ang), math.cos(end_ang))
        b.add_rotated_box("terracotta_brick", ex, y_g + 1.20, ez, r_shop_back - r_corr_out, 2.40, 0.36, eyaw, 0.28)
        b.add_rotated_box("terracotta_brick", ex, 0.5 * (y_g + 2.40 + y_l2), ez, r_shop_back - r_corr_out, y_l2 - (y_g + 2.40), 0.36, eyaw, 0.28)
        # Upper-level full-width end-wall & triangular roof gable infill
        up_r_mid = (r_col + r_shop_back) * 0.5
        ux = arc_cx + up_r_mid * math.cos(end_ang)
        uz = arc_cz + up_r_mid * math.sin(end_ang)
        b.add_rotated_box("cream_stucco", ux, y_l2 + 2.00, uz, r_shop_back - r_col, 4.00, 0.36, eyaw, 0.28)
        b.add_rotated_box("terracotta_brick", ux, y_roof + 0.72, uz, (r_shop_back - r_col) * 0.65, 1.35, 0.34, eyaw, 0.30)
        b.add_rotated_box("terracotta_brick", ux, y_roof + 1.65, uz, (r_shop_back - r_col) * 0.30, 0.85, 0.34, eyaw, 0.30)

        # Open walkable staircase rising from ground plaza to raised upper balcony (5.15m)
        st_x = arc_cx + (r_col + 2.0) * math.cos(end_ang)
        st_z = arc_cz + (r_col + 2.0) * math.sin(end_ang) + 2.2
        b.add_walkable_staircase(st_x, y_g, st_z, yaw=math.pi, width=2.2, steps=18, rise=0.27, tread=0.30)

    # 4. Grand Central Mediterranean Pediment & `WESTGATE MALL` Signage (North Apex)
    ap_x, ap_z = arc_cx, arc_cz - r_col
    b.add_box("cream_stucco", ap_x, y_roof + 1.55, ap_z - 0.8, 10.6, 3.1, 2.8, 0.25)
    b.add_box("terracotta_brick", ap_x, y_roof + 3.22, ap_z - 0.8, 11.2, 0.38, 3.2, 0.30)
    b.add_box("curtain_glass_gold", ap_x, y_roof + 1.50, ap_z + 0.62, 4.0, 2.0, 0.16, 0.32)
    b.add_arch_span("terracotta_brick", "cream_stucco", ap_x, ap_z + 0.60, 0.0, 2.0, y_roof + 1.45, 0.50, 0.42, segs=12, uv_scale=0.32)
    for ox in (-4.4, 4.4):
        b.add_box("terracotta_brick", ap_x + ox, y_roof + 1.65, ap_z + 0.48, 1.10, 3.3, 0.72, 0.32)
        b.add_cylinder("dark_bronze_metal", ap_x + ox, y_roof + 3.35, ap_z + 0.48, 0.30, 0.06, 0.90, 10, 0.5)
    b.add_rotated_sign_box("westgate_mall_sign", "dark_bronze_metal", ap_x, y_roof - 0.18, ap_z + 0.82, 8.8, 1.60, 0.34, 0.0, False)

    # 5. Central Tiered Turquoise Water Fountain (`turquoise_water` + `sandstone_masonry`)
    b.add_cylinder("sandstone_masonry", f_cx, y_g, f_cz, 5.20, 5.10, 0.22, 32, 0.30)
    b.add_ring("sandstone_masonry", f_cx, y_g + 0.22, f_cz, 4.15, 4.90, 0.60, 32, 0.35)
    b.add_ring("cream_stucco", f_cx, y_g + 0.82, f_cz, 4.05, 5.02, 0.12, 32, 0.40)
    b.add_cylinder("turquoise_water", f_cx, y_g + 0.24, f_cz, 4.22, 4.22, 0.54, 32, 0.35)
    b.add_ring("warm_emissive_lamp", f_cx, y_g + 0.76, f_cz, 3.35, 3.52, 0.05, 24, 0.5)
    # Center pedestal + middle & upper turquoise tiers
    b.add_cylinder("sandstone_masonry", f_cx, y_g + 0.25, f_cz, 1.40, 1.05, 0.75, 20, 0.35)
    b.add_cylinder("sandstone_masonry", f_cx, y_g + 1.00, f_cz, 0.88, 0.68, 1.25, 20, 0.35)
    b.add_cylinder("sandstone_masonry", f_cx, y_g + 2.15, f_cz, 1.05, 2.45, 0.42, 24, 0.35)
    b.add_ring("cream_stucco", f_cx, y_g + 2.57, f_cz, 2.15, 2.48, 0.32, 24, 0.35)
    b.add_cylinder("turquoise_water", f_cx, y_g + 2.57, f_cz, 2.20, 2.20, 0.25, 24, 0.40)
    b.add_cylinder("sandstone_masonry", f_cx, y_g + 2.80, f_cz, 0.58, 0.42, 1.00, 16, 0.40)
    b.add_cylinder("sandstone_masonry", f_cx, y_g + 3.72, f_cz, 0.50, 1.25, 0.30, 20, 0.40)
    b.add_ring("cream_stucco", f_cx, y_g + 4.02, f_cz, 1.02, 1.28, 0.22, 20, 0.40)
    b.add_cylinder("turquoise_water", f_cx, y_g + 4.02, f_cz, 1.06, 1.06, 0.16, 20, 0.45)
    b.add_cylinder("dark_bronze_metal", f_cx, y_g + 4.16, f_cz, 0.28, 0.10, 0.82, 12, 0.5)
    b.add_cylinder("turquoise_water", f_cx, y_g + 4.95, f_cz, 0.10, 0.24, 0.92, 12, 0.5)
    for k in range(8):
        ang = k * math.pi / 4.0
        jx = f_cx + 2.85 * math.cos(ang)
        jz = f_cz + 2.85 * math.sin(ang)
        b.add_cylinder("turquoise_water", jx, y_g + 0.78, jz, 0.15, 0.08, 1.92, 8, 0.5)

    # 6. South Plaza Entrance Sign, Benches, Streetlamps, Jacaranda Planters & Bollards
    ent_z = 20.5
    b.add_box("sandstone_masonry", 0.0, y_g + 0.30, ent_z, 6.8, 0.60, 1.20, 0.30)
    b.add_box("terracotta_brick", 0.0, y_g + 1.10, ent_z, 6.1, 1.05, 0.88, 0.30)
    b.add_rotated_sign_box("westgate_mall_sign", "dark_bronze_metal", 0.0, y_g + 2.25, ent_z, 5.8, 1.12, 0.36, 0.0, True)
    for ox in (-3.35, 3.35):
        b.add_box("cream_stucco", ox, y_g + 1.50, ent_z, 0.72, 3.00, 1.02, 0.35)

    for k in range(8):
        ang = math.radians(-165.0 + k * 42.0)
        bx = f_cx + 8.0 * math.cos(ang)
        bz = f_cz + 8.0 * math.sin(ang)
        b.add_rotated_bench(bx, y_g, bz, math.atan2(-math.cos(ang), -math.sin(ang)))

    for lx, lz in [(-10.8, -4.5), (10.8, -4.5), (-11.6, 4.2), (11.6, 4.2), (-10.5, 13.0), (10.5, 13.0), (-6.0, 17.8), (6.0, 17.8)]:
        b.add_streetlamp(lx, y_g, lz, height=4.9)

    for tx, tz, tscale, trot in [
        (-11.4, -0.5, 1.05, 0.3), (11.4, -0.5, 1.08, 1.1),
        (-13.2, 11.2, 1.10, 2.2), (13.2, 11.2, 1.10, 0.8),
        (-18.2, 18.8, 1.16, 1.7), (18.2, 18.8, 1.14, 2.8),
    ]:
        b.add_ring("sandstone_masonry", tx, y_g, tz, 1.45, 1.85, 0.50, 16, 0.35)
        b.add_cylinder("soil_mulch", tx, y_g, tz, 1.50, 1.50, 0.42, 16, 0.40)
        b.add_detailed_jacaranda(tx, y_g + 0.40, tz, scale=tscale, rot_offset=trot)

    for bx in (-14.5, -11.5, -8.5, -5.5, 5.5, 8.5, 11.5, 14.5):
        b.add_bollard(bx, y_g, 21.6)

    return b.export_glb(MALL_GLB, "WestgateMallFountainCourt", mat_lib)


def build_westgate_traffic_circle_monument(mat_lib: dict, custom_mats: dict):
    b = WestgateBuilder()
    for k, v in custom_mats.items():
        b.register_custom_material(k, v)

    # 1. Bright Sunlit Roadway Apron with Crisp White Road Markings (NO BLACK INVERTED SLABS!)
    # Outer sunlit medium-grey tarmac roadway ring (r = 21.0 m)
    b.add_cylinder("sunlit_road_tarmac", 0.0, 0.0, 0.0, 21.0, 21.0, 0.10, 64, 0.10)
    # Crisp white outer edge line & dashed circular lane divider markings
    b.add_ring("road_marking_white", 0.0, 0.10, 0.0, 20.45, 20.72, 0.02, 64, 0.5)
    b.add_ring("road_marking_white", 0.0, 0.10, 0.0, 14.72, 14.96, 0.02, 64, 0.5)
    # 24 crisp dashed circular lane divider stripes at r = 17.75 m
    for k in range(24):
        a0 = k * (2.0 * math.pi / 24.0)
        a1 = a0 + (math.pi / 24.0) * 1.15
        b.add_arc_wall("road_marking_white", 0.0, 0.0, 17.64, 17.88, 0.10, 0.125, a0, a1, segs=3, uv_scale=0.5, cap_ends=False)
    # 4 cardinal white yield / give-way crosswalk bars on road approaches
    for k in range(4):
        ang = k * math.pi / 2.0
        yaw = math.atan2(math.cos(ang), math.sin(ang))
        for j in (-1.2, -0.4, 0.4, 1.2):
            rx, _, rz = b._rot_pt(math.cos(ang) * 19.3, 0.0, math.sin(ang) * 19.3, j, 0.0, 0.0, yaw)
            b.add_rotated_box("road_marking_white", rx, 0.115, rz, 0.42, 0.02, 1.10, yaw, 0.5)

    # 2. Bright Sandstone-Curbed Traffic Island & Lush Landscaped Emerald Turf
    # Warm sandstone retaining curb (r = 14.6 m, height 0.44 m) with cream coping
    b.add_ring("sandstone_masonry", 0.0, 0.10, 0.0, 13.85, 14.62, 0.42, 64, 0.30)
    b.add_ring("cream_stucco", 0.0, 0.52, 0.0, 13.78, 14.70, 0.08, 64, 0.35)

    # Bright emerald green manicured lawn turf across the island (r = 13.9 m, y = 0.50 m)
    y_isl = 0.50
    b.add_cylinder("emerald_turf", 0.0, 0.10, 0.0, 13.92, 13.92, y_isl - 0.10, 64, 0.22)

    # Sunlit stone perimeter promenade path & radial terracotta compass walkways
    b.add_ring("sunlit_stone_paving", 0.0, y_isl, 0.0, 7.75, 9.55, 0.05, 48, 0.28)
    b.add_ring("terracotta_brick", 0.0, y_isl, 0.0, 9.55, 9.95, 0.05, 48, 0.35)
    b.add_ring("terracotta_brick", 0.0, y_isl, 0.0, 13.15, 13.75, 0.05, 56, 0.35)
    for k in range(8):
        ang = k * math.pi / 4.0
        px = math.cos(ang) * 11.4
        pz = math.sin(ang) * 11.4
        w = 1.95 if (k % 2 == 0) else 0.90
        mat = "sunlit_stone_paving" if (k % 2 == 0) else "terracotta_brick"
        b.add_rotated_box(mat, px, y_isl + 0.03, pz, 4.2, 0.05, w, -ang, 0.30)

    # 3. Stepped Sandstone Masonry Plinth (5 concentric tiers, y_isl to y = 2.70 m)
    plinth_steps = [
        (7.75, 0.38, "sandstone_masonry"),
        (7.10, 0.42, "sandstone_masonry"),
        (6.45, 0.44, "cream_stucco"),
        (5.80, 0.46, "sandstone_masonry"),
        (5.15, 0.50, "sandstone_masonry"),
    ]
    y_cur = y_isl
    for rad, h_step, mat in plinth_steps:
        b.add_cylinder(mat, 0.0, y_cur, 0.0, rad, rad - 0.06, h_step, 48, 0.28)
        b.add_ring("dark_bronze_metal", 0.0, y_cur + h_step - 0.05, 0.0, rad - 0.13, rad - 0.02, 0.06, 48, 0.5)
        y_cur += h_step
    y_plinth_top = y_cur  # 2.70 m

    # Curved bronze balustrades around the 4 quadrants
    for q in range(4):
        qa0 = q * (math.pi / 2.0) + 0.28
        qa1 = (q + 1) * (math.pi / 2.0) - 0.28
        b.add_curved_railing("dark_bronze_metal", 0.0, 0.0, 4.92, y_plinth_top, 0.96, qa0, qa1, segs=12, balusters_per_seg=2)

    # 4 Cardinal Walkable Sandstone Staircases & Cheek Walls with Bronze Chevron Reliefs
    for k in range(4):
        ang = k * math.pi / 2.0
        yaw = math.atan2(math.cos(ang), math.sin(ang))
        for st in range(6):
            sr = 7.95 - st * 0.46
            sy = y_isl + st * 0.36
            sx_p, sz_p = math.cos(ang) * sr, math.sin(ang) * sr
            b.add_rotated_box("sandstone_masonry", sx_p, sy + 0.18, sz_p, 2.65, 0.36, 0.52, yaw, 0.35)
            nx_p, _, nz_p = b._rot_pt(sx_p, 0.0, sz_p, 0.0, 0.0, 0.25, yaw)
            b.add_rotated_box("dark_bronze_metal", nx_p, sy + 0.35, nz_p, 2.68, 0.04, 0.06, yaw, 0.5)
        for side in (-1.58, 1.58):
            bx, _, bz = b._rot_pt(math.cos(ang) * 6.55, 0.0, math.sin(ang) * 6.55, side, 0.0, 0.0, yaw)
            b.add_rotated_box("sandstone_masonry", bx, y_isl + 1.05, bz, 0.68, 2.10, 2.45, yaw, 0.30)
            b.add_rotated_box("cream_stucco", bx, y_isl + 2.16, bz, 0.80, 0.16, 2.58, yaw, 0.35)
            px, _, pz = b._rot_pt(bx, 0.0, bz, 0.0, 0.0, 1.25, yaw)
            b.add_rotated_box("bronze_chevron", px, y_isl + 1.05, pz, 0.52, 1.25, 0.08, yaw, 0.45)
            fx, _, fz = b._rot_pt(bx, 0.0, bz, 0.0, 0.0, 0.95, yaw)
            b.add_cylinder("dark_bronze_metal", fx, y_isl + 2.24, fz, 0.18, 0.12, 0.32, 10, 0.5)
            b.add_cylinder("warm_emissive_lamp", fx, y_isl + 2.56, fz, 0.14, 0.06, 0.26, 10, 0.5)

    # 4. Central Sculpted Sandstone & Cream 4-Way Civic Archway + Obelisk Spire
    # Central reflective turquoise water compass basin under the open 4-way archway
    b.add_ring("sandstone_masonry", 0.0, y_plinth_top, 0.0, 1.85, 2.35, 0.36, 28, 0.35)
    b.add_cylinder("turquoise_water", 0.0, y_plinth_top + 0.04, 0.0, 1.90, 1.90, 0.28, 28, 0.40)
    b.add_cylinder("dark_bronze_metal", 0.0, y_plinth_top + 0.30, 0.0, 0.72, 0.48, 0.55, 16, 0.5)
    b.add_cylinder("curtain_glass_gold", 0.0, y_plinth_top + 0.85, 0.0, 0.42, 0.12, 0.75, 14, 0.5)

    pier_off = 2.65
    y_spring = y_plinth_top + 3.45
    for sx in (-1.0, 1.0):
        for sz in (-1.0, 1.0):
            px, pz = sx * pier_off, sz * pier_off
            b.add_box("sandstone_masonry", px, y_plinth_top + 0.55, pz, 1.58, 1.10, 1.58, 0.30)
            b.add_octagonal_prism("cream_stucco", px, y_plinth_top + 1.10, pz, 0.72, 0.72, 4.45, chamfer=0.22, uv_scale=0.28)
            b.add_box("terracotta_brick", px + sx * 0.70, y_plinth_top + 3.25, pz, 0.12, 3.85, 0.52, 0.35)
            b.add_box("terracotta_brick", px, y_plinth_top + 3.25, pz + sz * 0.70, 0.52, 3.85, 0.12, 0.35)
            b.add_octagonal_prism("dark_bronze_metal", px, y_plinth_top + 3.35, pz, 0.79, 0.79, 0.22, chamfer=0.22, uv_scale=0.5)
            b.add_box("sandstone_masonry", px, y_plinth_top + 5.72, pz, 1.68, 0.38, 1.68, 0.35)

    for ax, az, ayaw in [(0.0, pier_off, 0.0), (0.0, -pier_off, math.pi), (pier_off, 0.0, math.pi * 0.5), (-pier_off, 0.0, -math.pi * 0.5)]:
        b.add_arch_span("sandstone_masonry", "dark_bronze_metal", ax, az, ayaw, 2.02, y_spring, 0.96, 0.56, segs=16, uv_scale=0.30)

    b.add_box("cream_stucco", 0.0, y_plinth_top + 5.72, 0.0, 5.2, 0.24, 5.2, 0.30)
    b.add_ring("dark_bronze_metal", 0.0, y_plinth_top + 5.42, 0.0, 1.45, 1.85, 0.22, 24, 0.5)
    b.add_ring("warm_emissive_lamp", 0.0, y_plinth_top + 5.48, 0.0, 1.25, 1.45, 0.12, 24, 0.5)

    y_ent = y_plinth_top + 5.90
    b.add_box("cream_stucco", 0.0, y_ent + 0.38, 0.0, 7.10, 0.76, 7.10, 0.25)
    b.add_box("bronze_chevron", 0.0, y_ent + 0.38, 0.0, 7.22, 0.42, 7.22, 0.35)
    b.add_box("sandstone_masonry", 0.0, y_ent + 0.92, 0.0, 7.55, 0.32, 7.55, 0.28)
    for sx in (-3.25, 3.25):
        for sz in (-3.25, 3.25):
            b.add_cylinder("dark_bronze_metal", sx, y_ent + 1.08, sz, 0.34, 0.22, 0.55, 10, 0.5)
            b.add_cylinder("warm_emissive_lamp", sx, y_ent + 1.63, sz, 0.18, 0.06, 0.35, 10, 0.5)

    b.add_rotated_sign_box("westgate_harare_sign", "dark_bronze_metal", 0.0, y_ent + 0.42, 3.62, 4.8, 0.72, 0.22, 0.0, False)
    b.add_rotated_sign_box("westgate_harare_sign", "dark_bronze_metal", 0.0, y_ent + 0.42, -3.62, 4.8, 0.72, 0.22, math.pi, False)

    # Tapered Sandstone & Bronze Obelisk Spire
    y_ob = y_ent + 1.08
    b.add_octagonal_prism("sandstone_masonry", 0.0, y_ob, 0.0, 2.35, 2.35, 0.65, chamfer=0.26, uv_scale=0.30)
    b.add_octagonal_prism("terracotta_brick", 0.0, y_ob + 0.65, 0.0, 1.85, 1.85, 0.55, chamfer=0.26, uv_scale=0.32)
    for ys, r0, r1, hs in [
        (y_ob + 1.20, 1.55, 1.38, 1.45),
        (y_ob + 2.65, 1.38, 1.18, 1.45),
        (y_ob + 4.10, 1.18, 0.96, 1.35),
        (y_ob + 5.45, 0.96, 0.74, 1.05),
    ]:
        b.add_cylinder("sandstone_masonry", 0.0, ys, 0.0, r0, r1, hs, 8, 0.30)
        b.add_cylinder("dark_bronze_metal", 0.0, ys, 0.0, r0 + 0.08, r0 + 0.08, 0.14, 8, 0.5)
    for k in range(4):
        ang = k * math.pi / 2.0
        yaw = math.atan2(math.cos(ang), math.sin(ang))
        for ys_r, rr, hr in [(y_ob + 1.92, 1.44, 1.35), (y_ob + 3.37, 1.26, 1.35), (y_ob + 4.77, 1.05, 1.25)]:
            b.add_rotated_box("dark_bronze_metal", math.cos(ang) * rr, ys_r, math.sin(ang) * rr, 0.30, hr, 0.14, yaw, 0.5)
            b.add_rotated_box("warm_emissive_lamp", math.cos(ang) * (rr + 0.05), ys_r, math.sin(ang) * (rr + 0.05), 0.10, hr - 0.14, 0.08, yaw, 0.5)
    y_crown = y_ob + 6.50
    b.add_cylinder("bronze_chevron", 0.0, y_crown - 0.35, 0.0, 0.92, 0.84, 0.50, 16, 0.45)
    b.add_ring("dark_bronze_metal", 0.0, y_crown - 0.15, 0.0, 0.95, 1.32, 0.14, 24, 0.5)
    b.add_ring("brushed_steel", 0.0, y_crown + 0.08, 0.0, 0.82, 1.08, 0.10, 24, 0.5)
    b.add_cylinder("curtain_glass_gold", 0.0, y_crown + 0.13, 0.0, 0.74, 0.05, 1.15, 16, 0.45)
    b.add_cylinder("dark_bronze_metal", 0.0, y_crown + 1.25, 0.0, 0.14, 0.02, 0.62, 12, 0.5)

    # 5. Four Illuminated `WESTGATE • HARARE` Civic Approach Sign Monuments
    for k in range(4):
        ang = k * math.pi / 2.0
        yaw = math.atan2(math.cos(ang), math.sin(ang))
        sx, sz = math.cos(ang) * 10.95, math.sin(ang) * 10.95
        b.add_rotated_box("sandstone_masonry", sx, y_isl + 0.25, sz, 4.95, 0.50, 1.15, yaw, 0.30)
        b.add_rotated_box("terracotta_brick", sx, y_isl + 0.80, sz, 4.45, 0.65, 0.82, yaw, 0.32)
        b.add_rotated_sign_box("westgate_harare_sign", "dark_bronze_metal", sx, y_isl + 1.62, sz, 4.35, 0.92, 0.34, yaw, True)
        b.add_rotated_box("dark_bronze_metal", sx, y_isl + 2.22, sz, 4.75, 0.12, 0.78, yaw, 0.45)
        ux, _, uz = b._rot_pt(sx, 0.0, sz, 0.0, 0.0, 0.26, yaw)
        b.add_rotated_box("warm_emissive_lamp", ux, y_isl + 2.13, uz, 4.15, 0.05, 0.12, yaw, 0.5)
        for ox in (-2.42, 2.42):
            px, _, pz = b._rot_pt(sx, 0.0, sz, ox, 0.0, 0.0, yaw)
            b.add_rotated_box("sandstone_masonry", px, y_isl + 1.15, pz, 0.45, 2.30, 0.92, yaw, 0.35)

    # 6. Blooming Jacarandas on Landscaped Emerald Turf, Streetlamps, Benches & Perimeter Bollards
    for k in range(8):
        a_mid = (k + 0.5) * (math.pi / 4.0)
        tx, tz = math.cos(a_mid) * 11.35, math.sin(a_mid) * 11.35
        b.add_ring("sandstone_masonry", tx, y_isl, tz, 1.15, 1.48, 0.36, 16, 0.35)
        b.add_cylinder("soil_mulch", tx, y_isl, tz, 1.20, 1.20, 0.30, 16, 0.40)
        b.add_detailed_jacaranda(tx, y_isl + 0.28, tz, scale=0.98 + 0.12 * (k % 3), rot_offset=a_mid)

    for k in range(8):
        ang = math.radians(22.5 + k * 45.0)
        b.add_streetlamp(math.cos(ang) * 8.85, y_isl, math.sin(ang) * 8.85, height=5.0)

    for k in range(4):
        ang = math.radians(45.0 + k * 90.0)
        b.add_rotated_bench(math.cos(ang) * 8.85, y_isl, math.sin(ang) * 8.85, math.atan2(-math.cos(ang), -math.sin(ang)))

    for k in range(24):
        ang = k * (2.0 * math.pi / 24.0)
        b.add_bollard(math.cos(ang) * 13.45, y_isl, math.sin(ang) * 13.45)

    return b.export_glb(MONUMENT_GLB, "WestgateTrafficCircleMonument", mat_lib)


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
    for node in g.get("nodes", []):
        if "mesh" not in node:
            continue
        mesh = g["meshes"][node["mesh"]]
        for prim in mesh["primitives"]:
            pos = read_acc(prim["attributes"]["POSITION"])
            all_pts.append(pos)
            uvs = read_acc(prim["attributes"]["TEXCOORD_0"])
            idx = read_acc(prim["indices"])
            mat = mats[prim["material"]]
            pbr = mat.get("pbrMetallicRoughness", {})
            tex = tex_imgs[g["textures"][pbr["baseColorTexture"]["index"]]["source"]]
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
    return tris, pts.min(axis=0), pts.max(axis=0)


def render_preview(glb_path: str, out_png: str, cam_pos, target_pos, title: str, y_clip_max=None, width=960, height=640):
    tris, bmin, bmax = load_glb_for_render(glb_path)
    cam = np.array(cam_pos, dtype=np.float32)
    target = np.array(target_pos, dtype=np.float32)
    fwd = target - cam
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0], dtype=np.float32))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    # Bright sunlit Harare blue sky gradient
    yy = np.linspace(0.0, 1.0, height)[:, None]
    img = np.zeros((height, width, 3), dtype=np.float32)
    img[:, :, 0] = 0.44 + 0.40 * yy
    img[:, :, 1] = 0.68 + 0.24 * yy
    img[:, :, 2] = 0.94 - 0.08 * yy
    zbuf = np.full((height, width), 1e9, dtype=np.float32)

    sun = np.array([0.48, 0.78, 0.40], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    f_len = width * 0.88

    for v0, v1, v2, n, tex, u0, u1, u2, ds in tris:
        if y_clip_max is not None and (v0[1] > y_clip_max or v1[1] > y_clip_max or v2[1] > y_clip_max):
            continue
        view_dot = float(np.dot(n, cam - v0))
        if view_dot <= 0.0:
            if not ds:
                continue
            n_use = -n
        else:
            n_use = n
        vs = np.stack([v0, v1, v2]) - cam
        cz = vs @ fwd
        if np.any(cz <= 0.1):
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
        shade = 0.36 + 0.14 * max(0.0, float(n_use[1])) + 0.66 * ndotl
        th, tw, _ = tex.shape
        uu = ((w0 * u0[0] + w1 * u1[0] + w2 * u2[0]) % 1.0) * (tw - 1)
        vv = ((w0 * u0[1] + w1 * u1[1] + w2 * u2[1]) % 1.0) * (th - 1)
        tx = np.clip(uu[hit].astype(np.int32), 0, tw - 1)
        ty = np.clip(vv[hit].astype(np.int32), 0, th - 1)
        sub_img = img[miny:maxy + 1, minx:maxx + 1]
        sub_img[hit] = np.clip(tex[ty, tx] * shade, 0.0, 1.0)

    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    pil_img = Image.fromarray(np.clip(img * 255.0, 0, 255).astype(np.uint8))
    draw = ImageDraw.Draw(pil_img)
    draw.rectangle([0, 0, width, 34], fill=(24, 28, 36))
    draw.text((14, 10), title, fill=(248, 240, 215))
    pil_img.save(out_png, optimize=True)
    print(f"  Rendered {out_png}")


def verify_glb(path: str):
    size_bytes = os.path.getsize(path)
    with open(path, "rb") as f:
        magic, version, total_len = struct.unpack("<III", f.read(12))
        assert magic == 0x46546C67 and version == 2 and total_len == size_bytes
        jlen, jtype = struct.unpack("<II", f.read(8))
        assert jtype == 0x4E4F534A
        gltf = json.loads(f.read(jlen).decode("utf-8"))
        blen, btype = struct.unpack("<II", f.read(8))
        assert btype == 0x004E4942
        bin_data = f.read(blen)

    total_tris = total_verts = 0
    vmin = np.array([1e9, 1e9, 1e9], dtype=np.float64)
    vmax = np.array([-1e9, -1e9, -1e9], dtype=np.float64)
    for mesh in gltf["meshes"]:
        for prim in mesh["primitives"]:
            ia = gltf["accessors"][prim["indices"]]
            pa = gltf["accessors"][prim["attributes"]["POSITION"]]
            total_tris += ia["count"] // 3
            total_verts += pa["count"]
            vmin = np.minimum(vmin, np.array(pa["min"], dtype=np.float64))
            vmax = np.maximum(vmax, np.array(pa["max"], dtype=np.float64))
            bv = gltf["bufferViews"][pa["bufferView"]]
            arr = np.frombuffer(bin_data, dtype=np.float32, count=pa["count"] * 3, offset=bv["byteOffset"])
            assert np.isfinite(arr).all(), f"Non-finite vertex in {path}"

    n_mats = len(gltf["materials"])
    n_tex = len(gltf["textures"])
    assert 15000 <= total_tris <= 35000, f"Tris {total_tris} out of 15k-35k for {path}"
    assert n_tex >= 12, f"Textures {n_tex} < 12 for {path}"
    dims = vmax - vmin
    return {
        "file": os.path.basename(path),
        "mb": round(size_bytes / (1024 * 1024), 2),
        "tris": total_tris,
        "verts": total_verts,
        "materials": n_mats,
        "textures": n_tex,
        "dims_xyz": [round(float(d), 2) for d in dims],
        "bbox_min": [round(float(v), 2) for v in vmin],
        "bbox_max": [round(float(v), 2) for v in vmax],
    }


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    print("Generating sunlit Harare & Westgate PBR materials (512x512)...")
    mat_lib = make_material_library(512)
    custom_mats = make_westgate_custom_materials(512)

    print("Building Westgate Mall Fountain Court (1:1 walkable interior + colonnade)...")
    build_westgate_mall_fountain_court(mat_lib, custom_mats)
    print("Building Westgate Traffic Circle Monument (bright sunlit roundabout)...")
    build_westgate_traffic_circle_monument(mat_lib, custom_mats)

    print("\nVerifying GLBs...")
    for p in (MALL_GLB, MONUMENT_GLB):
        info = verify_glb(p)
        print(f"  OK {info['file']}: {info['tris']:,} tris | {info['verts']:,} verts | "
              f"{info['materials']} mats | {info['textures']} PBR textures | {info['mb']} MB | "
              f"size {info['dims_xyz'][0]}x{info['dims_xyz'][1]}x{info['dims_xyz'][2]} m | "
              f"Y=[{info['bbox_min'][1]}, {info['bbox_max'][1]}]")

    print("\nRendering exterior & cutaway interior previews...")
    render_preview(
        MALL_GLB,
        os.path.join(PREVIEW_DIR, "westgate_mall_exterior.png"),
        cam_pos=[24.0, 16.0, 38.0],
        target_pos=[0.0, 4.2, -2.0],
        title="Westgate Mall Fountain Court — Exterior 3/4 View (Sunlit Colonnade & Turquoise Fountain)",
    )
    render_preview(
        MALL_GLB,
        os.path.join(PREVIEW_DIR, "westgate_mall_cutaway_interior.png"),
        cam_pos=[14.0, 26.0, 22.0],
        target_pos=[0.0, 1.5, -8.0],
        title="Westgate Mall Fountain Court — Walkable Interior Cutaway (Y <= 4.1m: Corridor, 4 Enterable Shops, Counters, Stairs)",
        y_clip_max=3.85,
    )
    render_preview(
        MONUMENT_GLB,
        os.path.join(PREVIEW_DIR, "westgate_monument_exterior.png"),
        cam_pos=[24.0, 14.5, 29.0],
        target_pos=[0.0, 5.2, 0.0],
        title="Westgate Traffic Circle Monument — Exterior 3/4 View (Emerald Turf, Sandstone Plinth, Clear Road Markings)",
    )
    render_preview(
        MONUMENT_GLB,
        os.path.join(PREVIEW_DIR, "westgate_monument_cutaway_top.png"),
        cam_pos=[12.0, 30.0, 24.0],
        target_pos=[0.0, 2.0, 0.0],
        title="Westgate Traffic Circle Monument — Elevated View (Sunlit Roadway, Markings, Turf & Plinth Check)",
    )
    print("ALL DONE.")


if __name__ == "__main__":
    main()
