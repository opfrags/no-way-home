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
OUT_DIR = os.path.join(SCRIPT_DIR, "assets", "blender", "waterfalls_airport_road")
TOWER_GLB = os.path.join(OUT_DIR, "rgm_airport_control_tower.glb")
ARCH_GLB = os.path.join(OUT_DIR, "airport_road_welcome_arch.glb")


def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.4):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_hd_sign_material(
    text: str,
    subtitle: str = "",
    bg_rgb=(18, 54, 34),
    fg_rgb=(252, 224, 122),
    border_rgb=(224, 184, 84),
    accent_rgb=(186, 78, 42),
    font_size=60,
    sub_font_size=24,
    w=1024,
    h=192,
    metallic=0.25,
    roughness=0.28,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)

    for yy in range(h):
        t = yy / float(max(1, h - 1))
        shade = 1.0 + 0.12 * (1.0 - abs(2.0 * t - 1.0))
        c = tuple(min(255, int(ch * shade)) for ch in bg_rgb)
        draw.line([(0, yy), (w - 1, yy)], fill=c)

    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=5)
    draw.rectangle([18, 18, w - 19, h - 19], outline=accent_rgb, width=3)
    draw.rectangle([24, 24, w - 25, h - 25], outline=border_rgb, width=2)

    for cx in (38, w - 38):
        for cy in (38, h - 38):
            draw.ellipse([cx - 7, cy - 7, cx + 7, cy + 7], fill=border_rgb)
            draw.ellipse([cx - 3, cy - 3, cx + 3, cy + 3], fill=accent_rgb)

    font_candidates = [
        "/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf",
        "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
        "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    ]
    font_main = None
    font_sub = None
    for fp in font_candidates:
        if os.path.exists(fp):
            try:
                font_main = ImageFont.truetype(fp, font_size)
                font_sub = ImageFont.truetype(fp, sub_font_size)
                break
            except Exception:
                pass
    if font_main is None:
        font_main = ImageFont.load_default()
        font_sub = ImageFont.load_default()

    bbox = draw.textbbox((0, 0), text, font=font_main)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1] - (18 if subtitle else 0)

    draw.text((tx + 3, ty + 3), text, fill=(10, 12, 14), font=font_main)
    draw.text((tx, ty), text, fill=fg_rgb, font=font_main)

    if subtitle:
        sb = draw.textbbox((0, 0), subtitle, font=font_sub)
        sw = sb[2] - sb[0]
        sx = (w - sw) // 2 - sb[0]
        sy = ty + th + 14 - sb[1]
        draw.text((sx + 2, sy + 2), subtitle, fill=(10, 12, 14), font=font_sub)
        draw.text((sx, sy), subtitle, fill=border_rgb, font=font_sub)

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.0)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.where(lum > 0.48, int(min(0.85, metallic + 0.35) * 255), int(metallic * 255)).astype(np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_custom_materials(size: int = 512):
    rng = np.random.default_rng(2026)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Bright Sunlit Cream/Ivory Harare Concrete (RGM Tower & Operations Building)
    n1 = rng.normal(0.0, 0.018, (size, size))
    sy = ((y % 128) < 2).astype(np.float32)
    sx = ((x % 128) < 2).astype(np.float32)
    base = 0.88 + n1 - 0.05 * sy - 0.04 * sx
    alb = np.stack([base * 1.00, base * 0.96, base * 0.88], axis=-1)
    h = 0.72 + n1 * 1.6 - 0.28 * sy - 0.20 * sx
    mats["sunlit_cream_concrete"] = pack_pbr(alb, h, np.clip(0.72 + n1, 0.58, 0.88), np.zeros((size, size)), 2.2)

    # 2. Architectural Warm-Grey Stone (Great Zimbabwe Chevron Bands & Trim)
    n2 = rng.normal(0.0, 0.024, (size, size))
    seam = ((y % 64) < 2) | ((x % 128) < 2)
    gb = np.where(seam, 0.40, 0.58 + n2)
    alb = np.stack([gb * 1.00, gb * 0.99, gb * 0.95], axis=-1)
    h = np.where(seam, 0.30, 0.78 + n2 * 1.6)
    mats["chevron_grey_stone"] = pack_pbr(alb, h, np.clip(0.68 + n2, 0.52, 0.88), np.full((size, size), 0.04), 2.5)

    # 3. Lighter Grey Sunlit Highway Asphalt (NEVER black!)
    ag = rng.normal(0.0, 0.028, (size, size))
    wear = 0.025 * np.sin(x * 0.05)
    ab = 0.45 + ag + wear
    alb = np.stack([ab * 1.00, ab * 1.01, ab * 1.03], axis=-1)
    mats["asphalt_light_grey"] = pack_pbr(alb, 0.55 + ag * 2.8, np.clip(0.84 + ag, 0.72, 0.95), np.zeros((size, size)), 2.4)

    # 4. Bright White Painted Road Markings
    gr = rng.normal(0.0, 0.018, (size, size))
    alb = np.stack([0.94 + gr, 0.94 + gr, 0.92 + gr], axis=-1)
    mats["road_marking_white"] = pack_pbr(alb, 0.62 + gr * 2.0, np.full((size, size), 0.70), np.zeros((size, size)), 1.8)

    # 5. Crisp Yellow Highway Edge / Median Road Markings
    alb = np.stack([0.96 + gr, 0.78 + gr, 0.14 + gr * 0.5], axis=-1)
    mats["road_marking_yellow"] = pack_pbr(alb, 0.62 + gr * 2.0, np.full((size, size), 0.68), np.zeros((size, size)), 1.8)

    # 6. Bright White Structural Steel (Pyramidal ATC Crown Space-Frame & Arch Trim)
    br = rng.normal(0.0, 0.012, (size, size))
    alb = np.stack([0.91 + br, 0.92 + br, 0.94 + br], axis=-1)
    mats["white_steel_frame"] = pack_pbr(alb, 0.55 + br * 1.8, np.clip(0.28 + br, 0.18, 0.42), np.full((size, size), 0.78), 1.4)

    # 7. Interior Terrazzo Floor Tiles (Walkable Lobby, Briefing Room, ATC Cab)
    tx = (x % 64) < 2
    ty = (y % 64) < 2
    grout = tx | ty
    speck = rng.normal(0.0, 0.03, (size, size))
    tb = np.where(grout, 0.52, 0.80 + speck)
    alb = np.stack([tb * 1.01, tb * 0.98, tb * 0.92], axis=-1)
    mats["terrazzo_floor"] = pack_pbr(alb, np.where(grout, 0.30, 0.80 + speck), np.where(grout, 0.85, 0.34), np.full((size, size), 0.06), 2.0)

    # 8. Bright Interior Plaster Partition Walls
    pw = rng.normal(0.0, 0.014, (size, size))
    alb = np.stack([0.86 + pw, 0.85 + pw, 0.82 + pw], axis=-1)
    mats["interior_plaster"] = pack_pbr(alb, 0.6 + pw * 1.5, np.full((size, size), 0.78), np.zeros((size, size)), 1.5)

    # 9. Illuminated ATC Radar & Flight-Strip Console Screens
    grid = ((x % 32) < 2) | ((y % 32) < 2)
    rad = np.sqrt(((x - size * 0.5) / (size * 0.42)) ** 2 + ((y - size * 0.5) / (size * 0.42)) ** 2)
    ring = (np.abs(rad - 0.35) < 0.02) | (np.abs(rad - 0.68) < 0.02) | (np.abs(rad - 0.95) < 0.02)
    blip = (((x - 180) ** 2 + (y - 190) ** 2) < 36) | (((x - 340) ** 2 + (y - 290) ** 2) < 36)
    alb = np.stack([
        np.where(blip, 0.98, np.where(ring, 0.25, np.where(grid, 0.10, 0.05))),
        np.where(blip, 0.92, np.where(ring, 0.88, np.where(grid, 0.42, 0.18))),
        np.where(blip, 0.40, np.where(ring, 0.76, np.where(grid, 0.48, 0.24))),
    ], axis=-1)
    mats["console_screen_glow"] = pack_pbr(alb, np.where(ring | blip, 0.85, 0.45), np.full((size, size), 0.12), np.full((size, size), 0.15), 1.8)

    # 10. Radome White Composite
    seam = ((x % 64) < 2) | ((y % 64) < 2)
    grain = rng.normal(0.0, 0.012, (size, size))
    rb = np.where(seam, 0.74, 0.93 + grain)
    alb = np.stack([rb, rb * 0.99, rb * 0.97], axis=-1)
    mats["radome_white"] = pack_pbr(alb, np.where(seam, 0.3, 0.8), np.full((size, size), 0.32), np.full((size, size), 0.06), 2.0)

    # 11. Aviation Red & White Striping
    band = ((y // 64) % 2) == 0
    noise = rng.normal(0.0, 0.014, (size, size))
    alb = np.stack([
        np.where(band, 0.86 + noise, 0.94 + noise),
        np.where(band, 0.14 + noise, 0.93 + noise),
        np.where(band, 0.11 + noise, 0.91 + noise),
    ], axis=-1)
    mats["aviation_red_white"] = pack_pbr(alb, 0.6 + noise * 2.0, np.full((size, size), 0.36), np.full((size, size), 0.22), 1.5)

    # 12. Aviation Red Beacon Glass
    glow = 0.06 * np.sin(y * 0.18) * np.cos(x * 0.18)
    alb = np.stack([0.96 + glow, 0.14 + glow * 0.4, 0.10 + glow * 0.3], axis=-1)
    mats["beacon_red"] = pack_pbr(alb, 0.7 + glow * 2.0, np.full((size, size), 0.10), np.full((size, size), 0.15), 1.6)

    # 13. Illuminated Gold LED Strip
    led_cell = ((x % 16) < 2) | ((y % 16) < 2)
    alb = np.stack([
        np.where(led_cell, 0.84, 0.99),
        np.where(led_cell, 0.70, 0.93),
        np.where(led_cell, 0.40, 0.68),
    ], axis=-1)
    mats["illuminated_gold_led"] = pack_pbr(alb, np.where(led_cell, 0.35, 0.88), np.full((size, size), 0.14), np.full((size, size), 0.20), 2.0)

    # 14. Garden Soil / Mulch
    clod = rng.normal(0.0, 0.045, (size, size))
    alb = np.stack([0.30 + clod, 0.22 + clod * 0.8, 0.15 + clod * 0.6], axis=-1)
    mats["garden_soil"] = pack_pbr(alb, 0.5 + clod * 3.0, np.full((size, size), 0.92), np.zeros((size, size)), 3.0)

    # 15. Bright Sunlit Harare Sandstone / Light Granite for Gateway Piers
    gx_j = (x % 128) < 3
    gy_j = (y % 64) < 3
    joint = gx_j | gy_j
    pvar = rng.normal(0.0, 0.03, (8, 4))[(y // 64) % 8, (x // 128) % 4]
    speck = rng.normal(0.0, 0.018, (size, size))
    sb = np.where(joint, 0.42, 0.68 + pvar + speck)
    alb = np.stack([sb * 1.02, sb * 1.00, sb * 0.95], axis=-1)
    mats["sunlit_granite"] = pack_pbr(alb, np.where(joint, 0.28, 0.80 + speck), np.where(joint, 0.86, 0.42), np.full((size, size), 0.06), 2.4)

    # 16. HD Signboards
    mats["sign_rgm_tower"] = make_hd_sign_material(
        "RGM INTL AIRPORT",
        subtitle="HARARE AIR TRAFFIC CONTROL",
        bg_rgb=(236, 229, 212),
        fg_rgb=(22, 34, 52),
        border_rgb=(78, 86, 98),
        accent_rgb=(176, 82, 46),
        font_size=56,
        sub_font_size=22,
        w=1024,
        h=192,
        metallic=0.15,
        roughness=0.38,
    )
    mats["sign_welcome_harare"] = make_hd_sign_material(
        "WELCOME TO HARARE",
        subtitle="THE SUNSHINE CITY",
        bg_rgb=(18, 66, 40),
        fg_rgb=(254, 226, 120),
        border_rgb=(228, 188, 86),
        accent_rgb=(194, 82, 44),
        font_size=60,
        sub_font_size=24,
        w=1024,
        h=192,
    )
    return mats


class CleanNormalBuilder(ArchitecturalBuilder):
    """ArchitecturalBuilder with guaranteed outward CCW normals, upright UVs, and organic Jacarandas."""

    def add_quad_outward(self, mat, p0, p1, p2, p3, ref_center, uv_scale=0.25, stretch_uv=False):
        v0, v1, v2, v3 = np.array(p0, float), np.array(p1, float), np.array(p2, float), np.array(p3, float)
        n = np.cross(v1 - v0, v3 - v0)
        mid = 0.25 * (v0 + v1 + v2 + v3)
        if np.dot(n, mid - np.array(ref_center, float)) < 0.0:
            p0, p1, p2, p3 = p1, p0, p3, p2
        self.add_quad(mat, p0, p1, p2, p3, uv_scale=uv_scale, stretch_uv=stretch_uv)

    def add_sign_quad(self, mat, p0, p1, p2, p3):
        """Upright glTF texture UV mapping: p0=BL(0,1), p1=BR(1,1), p2=TR(1,0), p3=TL(0,0)."""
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
        """Outward-normal cylinder/frustum."""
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

    def add_hollow_frustum(self, mat_out, mat_in, cx, y0, cz, r_bot_out, r_top_out, r_bot_in, r_top_in, height, segs=24, uv_scale=0.3, cap_top=True, cap_bot=True):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
            self.add_quad(
                mat_out,
                (cx + r_bot_out * c1, y0, cz + r_bot_out * s1),
                (cx + r_bot_out * c0, y0, cz + r_bot_out * s0),
                (cx + r_top_out * c0, y1, cz + r_top_out * s0),
                (cx + r_top_out * c1, y1, cz + r_top_out * s1),
                uv_scale,
            )
            self.add_quad(
                mat_in,
                (cx + r_bot_in * c0, y0, cz + r_bot_in * s0),
                (cx + r_bot_in * c1, y0, cz + r_bot_in * s1),
                (cx + r_top_in * c1, y1, cz + r_top_in * s1),
                (cx + r_top_in * c0, y1, cz + r_top_in * s0),
                uv_scale,
            )
            if cap_top:
                self.add_quad(
                    mat_out,
                    (cx + r_top_in * c1, y1, cz + r_top_in * s1),
                    (cx + r_top_out * c1, y1, cz + r_top_out * s1),
                    (cx + r_top_out * c0, y1, cz + r_top_out * s0),
                    (cx + r_top_in * c0, y1, cz + r_top_in * s0),
                    uv_scale,
                )
            if cap_bot:
                self.add_quad(
                    mat_out,
                    (cx + r_bot_in * c0, y0, cz + r_bot_in * s0),
                    (cx + r_bot_out * c0, y0, cz + r_bot_out * s0),
                    (cx + r_bot_out * c1, y0, cz + r_bot_out * s1),
                    (cx + r_bot_in * c1, y0, cz + r_bot_in * s1),
                    uv_scale,
                )

    def add_ring(self, mat, cx, y0, cz, r_in, r_out, height, segs=24, uv_scale=0.35):
        self.add_hollow_frustum(mat, mat, cx, y0, cz, r_out, r_out, r_in, r_in, height, segs=segs, uv_scale=uv_scale, cap_top=True, cap_bot=True)

    def add_rotated_box(self, mat, cx, cy, cz, sx, sy, sz, yaw_rad=0.0, uv_scale=0.25):
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        c, s = math.cos(yaw_rad), math.sin(yaw_rad)

        def xf(lx, ly, lz):
            return (cx + lx * c - lz * s, cy + ly, cz + lx * s + lz * c)

        p000, p100, p110, p010 = xf(-hx, -hy, -hz), xf(hx, -hy, -hz), xf(hx, hy, -hz), xf(-hx, hy, -hz)
        p001, p101, p111, p011 = xf(-hx, -hy, hz), xf(hx, -hy, hz), xf(hx, hy, hz), xf(-hx, hy, hz)

        self.add_quad(mat, p001, p101, p111, p011, uv_scale)
        self.add_quad(mat, p100, p000, p010, p110, uv_scale)
        self.add_quad(mat, p101, p100, p110, p111, uv_scale)
        self.add_quad(mat, p000, p001, p011, p010, uv_scale)
        self.add_quad(mat, p011, p111, p110, p010, uv_scale)
        self.add_quad(mat, p000, p100, p101, p001, uv_scale)

    def add_beam(self, mat, p0, p1, width, height=None, uv_scale=0.4):
        if height is None:
            height = width
        a = np.array(p0, dtype=float)
        b = np.array(p1, dtype=float)
        d = b - a
        ln = np.linalg.norm(d)
        if ln < 1e-6:
            return
        fwd = d / ln
        up_ref = np.array([0.0, 1.0, 0.0]) if abs(fwd[1]) < 0.94 else np.array([1.0, 0.0, 0.0])
        right = np.cross(fwd, up_ref)
        right /= np.linalg.norm(right)
        up = np.cross(right, fwd)
        rw = right * (width * 0.5)
        uh = up * (height * 0.5)
        center = 0.5 * (a + b)

        a0, a1, a2, a3 = a - rw - uh, a + rw - uh, a + rw + uh, a - rw + uh
        b0, b1, b2, b3 = b - rw - uh, b + rw - uh, b + rw + uh, b - rw + uh

        self.add_quad_outward(mat, a0, b0, b1, a1, center, uv_scale)
        self.add_quad_outward(mat, a1, b1, b2, a2, center, uv_scale)
        self.add_quad_outward(mat, a2, b2, b3, a3, center, uv_scale)
        self.add_quad_outward(mat, a3, b3, b0, a0, center, uv_scale)
        self.add_quad_outward(mat, a0, a1, a2, a3, center, uv_scale)
        self.add_quad_outward(mat, b1, b0, b3, b2, center, uv_scale)

    def add_tube(self, mat, p0, p1, r0, r1=None, segs=8, uv_scale=0.4, cap=True):
        if r1 is None:
            r1 = r0
        a = np.array(p0, dtype=float)
        b = np.array(p1, dtype=float)
        d = b - a
        ln = np.linalg.norm(d)
        if ln < 1e-6:
            return
        fwd = d / ln
        up_ref = np.array([0.0, 1.0, 0.0]) if abs(fwd[1]) < 0.94 else np.array([1.0, 0.0, 0.0])
        right = np.cross(fwd, up_ref)
        right /= np.linalg.norm(right)
        up = np.cross(right, fwd)
        center = 0.5 * (a + b)

        ring0, ring1 = [], []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            off = right * math.cos(ang) + up * math.sin(ang)
            ring0.append(a + off * r0)
            ring1.append(b + off * r1)

        for i in range(segs):
            j = (i + 1) % segs
            self.add_quad_outward(mat, ring0[i], ring0[j], ring1[j], ring1[i], center, uv_scale)

        if cap and r1 > 1e-4:
            for i in range(1, segs - 1):
                self.add_tri(mat, ring1[0], ring1[i], ring1[i + 1], uv_scale)

    def add_sphere_dome(self, mat, cx, cy, cz, rx, ry, rz, lat_segs=10, lon_segs=20, hemi=False, uv_scale=0.4):
        lat_start = 0 if hemi else -lat_segs // 2
        lat_end = lat_segs if hemi else lat_segs // 2
        total_lat = lat_end - lat_start
        rings = []
        for i in range(total_lat + 1):
            t = i / float(total_lat)
            phi = (0.5 * math.pi * t) if hemi else (-0.5 * math.pi + math.pi * t)
            cphi, sphi = math.cos(phi), math.sin(phi)
            ring = []
            for j in range(lon_segs):
                th = 2.0 * math.pi * j / lon_segs
                ring.append((cx + rx * cphi * math.cos(th), cy + ry * sphi, cz + rz * cphi * math.sin(th)))
            rings.append(ring)

        ref = (cx, cy, cz)
        for i in range(total_lat):
            for j in range(lon_segs):
                jn = (j + 1) % lon_segs
                self.add_quad_outward(mat, rings[i][j], rings[i][jn], rings[i + 1][jn], rings[i + 1][j], ref, uv_scale)

    def add_sign_panel(self, sign_mat, cx, cy, cz, width, height, depth=0.22, yaw_rad=0.0, double_sided=True):
        self.add_rotated_box("dark_bronze_metal", cx, cy, cz, width + 0.32, height + 0.32, depth, yaw_rad, 0.5)
        self.add_rotated_box("brushed_steel", cx, cy, cz, width + 0.14, height + 0.14, depth + 0.05, yaw_rad, 0.5)

        hx, hy = width * 0.5, height * 0.5
        hz = depth * 0.5 + 0.04
        c, s = math.cos(yaw_rad), math.sin(yaw_rad)

        def xf(lx, ly, lz):
            return (cx + lx * c - lz * s, cy + ly, cz + lx * s + lz * c)

        self.add_sign_quad(sign_mat, xf(-hx, -hy, hz), xf(hx, -hy, hz), xf(hx, hy, hz), xf(-hx, hy, hz))
        if double_sided:
            self.add_sign_quad(sign_mat, xf(hx, -hy, -hz), xf(-hx, -hy, -hz), xf(-hx, hy, -hz), xf(hx, hy, -hz))

    def add_organic_jacaranda(self, cx, y0, cz, scale=1.0):
        """Lush organic multi-branched blooming purple Harare Jacaranda (smooth rounded canopy, no blocky cylinders)."""
        self.add_cylinder("warm_wood", cx, y0, cz, 0.28 * scale, 0.17 * scale, 2.5 * scale, segs=10, cap_top=True)
        branches = [
            ((-1.05, 3.65, 0.65), 1.45, 0.95),
            ((1.10, 3.75, -0.55), 1.50, 0.98),
            ((0.55, 3.80, 1.05), 1.35, 0.90),
            ((-0.75, 3.70, -0.95), 1.40, 0.92),
        ]
        for (bx, by, bz), crx, cry in branches:
            self.add_tube(
                "warm_wood",
                (cx, y0 + 2.2 * scale, cz),
                (cx + bx * scale, y0 + by * scale, cz + bz * scale),
                0.13 * scale,
                0.07 * scale,
                segs=8,
            )
            self.add_sphere_dome(
                "jacaranda_canopy",
                cx + bx * scale,
                y0 + (by + 0.45) * scale,
                cz + bz * scale,
                crx * scale,
                cry * scale,
                crx * 0.95 * scale,
                lat_segs=8,
                lon_segs=14,
                hemi=False,
                uv_scale=0.45,
            )
        # Central crowning blossom cloud
        self.add_sphere_dome(
            "jacaranda_canopy",
            cx,
            y0 + 4.55 * scale,
            cz,
            1.75 * scale,
            1.10 * scale,
            1.75 * scale,
            lat_segs=10,
            lon_segs=16,
            hemi=False,
            uv_scale=0.45,
        )


# ==============================================================================
# 1. REAL RGM INTERNATIONAL AIRPORT CONTROL TOWER (1:1 SCALE + WALKABLE INTERIOR)
# ==============================================================================
def build_rgm_airport_control_tower(mat_lib: dict, custom_mats: dict):
    b = CleanNormalBuilder()
    for name, pbr in custom_mats.items():
        b.register_custom_material(name, pbr)

    # 1. Sunlit Ground Apron, Sidewalk & Flush Entry Ramp (y = 0.0 -> 0.16)
    b.add_box("asphalt_light_grey", 0.0, 0.06, 0.0, 36.0, 0.12, 30.0, 0.16)
    b.add_box("paving_stone", 0.0, 0.14, 0.0, 28.0, 0.16, 22.0, 0.24)
    for mx in (-16.2, 16.2):
        b.add_box("road_marking_yellow", mx, 0.13, 0.0, 0.22, 0.02, 26.0, 0.4)
    b.add_box("road_marking_yellow", 0.0, 0.13, 13.0, 32.6, 0.02, 0.22, 0.4)
    b.add_box("road_marking_yellow", 0.0, 0.13, -13.0, 32.6, 0.02, 0.22, 0.4)

    for bx in (-11.0, -8.5, -6.0, -3.5, 3.5, 6.0, 8.5, 11.0):
        b.add_cylinder("dark_bronze_metal", bx, 0.22, 10.4, 0.11, 0.10, 0.85, 10)
        b.add_cylinder("aviation_red_white", bx, 0.86, 10.4, 0.115, 0.115, 0.16, 10)
    for sx_l in (-12.5, 12.5):
        for sz_l in (-9.6, 9.6):
            b.add_streetlamp(sx_l, 0.22, sz_l, height=5.5)

    # 2. HOLLOW WALKABLE 1:1 GROUND-FLOOR ATC OPERATIONS BUILDING
    # Ground-floor roof slab raised to Y in [5.05, 5.55] (>= 5.0m) and perimeter/core walls split at Y=3.42m
    # so Z-buffered cutaways (<4.4m / <=4.75m) cleanly reveal the entire walkable ops ground floor.
    y_split = 3.42
    y_ceil = 5.05
    h_lo = y_split - 0.22
    cy_lo = 0.22 + h_lo * 0.5
    h_hi = y_ceil - y_split
    cy_hi = y_split + h_hi * 0.5

    b.add_box("terrazzo_floor", 0.0, 0.19, 0.0, 21.6, 0.12, 15.6, 0.35)

    # Front Wall (+Z = +7.8) with WIDE 3.2m TALL OPEN SLIDING GLASS DOORWAY (X in [-2.0, +2.0], Y in [0.22, 3.42])
    b.add_box("sunlit_cream_concrete", -6.5, cy_lo, 7.8, 9.0, h_lo, 0.42, 0.25)
    b.add_box("sunlit_cream_concrete", -6.5, cy_hi, 7.8, 9.0, h_hi, 0.42, 0.25)
    b.add_box("sunlit_cream_concrete", 6.5, cy_lo, 7.8, 9.0, h_lo, 0.42, 0.25)
    b.add_box("sunlit_cream_concrete", 6.5, cy_hi, 7.8, 9.0, h_hi, 0.42, 0.25)
    b.add_box("sunlit_cream_concrete", 0.0, cy_hi, 7.8, 4.0, h_hi, 0.42, 0.25)
    b.add_box("interior_plaster", -6.5, cy_lo, 7.56, 8.8, h_lo - 0.04, 0.08, 0.3)
    b.add_box("interior_plaster", -6.5, cy_hi, 7.56, 8.8, h_hi - 0.04, 0.08, 0.3)
    b.add_box("interior_plaster", 6.5, cy_lo, 7.56, 8.8, h_lo - 0.04, 0.08, 0.3)
    b.add_box("interior_plaster", 6.5, cy_hi, 7.56, 8.8, h_hi - 0.04, 0.08, 0.3)

    # 3.2m tall open sliding glass entrance doorway (gliding glass panels slid open flanking the 4.0m walkthrough)
    b.add_box("dark_bronze_metal", -2.05, cy_lo, 7.8, 0.12, h_lo, 0.46, 0.5)
    b.add_box("dark_bronze_metal", 2.05, cy_lo, 7.8, 0.12, h_lo, 0.46, 0.5)
    b.add_box("dark_bronze_metal", 0.0, y_split, 7.8, 4.24, 0.14, 0.48, 0.5)
    for dside in (-1, 1):
        # Sliding glass leaf retracted open along the bronze header rail
        b.add_box("dark_bronze_metal", dside * 2.85, cy_lo, 8.08, 1.48, h_lo - 0.12, 0.08, 0.5)
        b.add_box("curtain_glass_blue", dside * 2.85, cy_lo, 8.09, 1.28, h_lo - 0.34, 0.04, 0.4)

    # Back, West & East Hollow Perimeter Walls (split at y_split for crisp cutaway framing)
    b.add_box("sunlit_cream_concrete", 0.0, cy_lo, -7.8, 22.0, h_lo, 0.42, 0.25)
    b.add_box("sunlit_cream_concrete", 0.0, cy_hi, -7.8, 22.0, h_hi, 0.42, 0.25)
    b.add_box("interior_plaster", 0.0, cy_lo, -7.56, 21.4, h_lo - 0.04, 0.08, 0.3)
    b.add_box("interior_plaster", 0.0, cy_hi, -7.56, 21.4, h_hi - 0.04, 0.08, 0.3)
    for sx_w in (-1, 1):
        b.add_box("sunlit_cream_concrete", sx_w * 10.8, cy_lo, 0.0, 0.42, h_lo, 16.0, 0.25)
        b.add_box("sunlit_cream_concrete", sx_w * 10.8, cy_hi, 0.0, 0.42, h_hi, 16.0, 0.25)
        b.add_box("interior_plaster", sx_w * 10.56, cy_lo, 0.0, 0.08, h_lo - 0.04, 15.2, 0.3)
        b.add_box("interior_plaster", sx_w * 10.56, cy_hi, 0.0, 0.08, h_hi - 0.04, 15.2, 0.3)

    # Real RGM Airport signature twin cylindrical columns + flat overhanging entrance canopies (raised to match 5.05m ceiling)
    for cx_col in (-4.8, -3.1, 3.1, 4.8):
        b.add_cylinder("sunlit_cream_concrete", cx_col, 0.22, 9.2, 0.62, 0.62, h_lo, segs=24, uv_scale=0.3, cap_top=True)
        b.add_cylinder("sunlit_cream_concrete", cx_col, y_split, 9.2, 0.62, 0.62, 2.08, segs=24, uv_scale=0.3, cap_top=True)
    b.add_box("sunlit_cream_concrete", 0.0, 5.62, 9.1, 13.4, 0.36, 3.6, 0.25)
    b.add_box("chevron_grey_stone", 0.0, 5.84, 9.1, 13.6, 0.14, 3.76, 0.3)
    # Exterior dark horizontal ribbon windows with crisp cream mullions
    for wx in (-8.2, -5.2, 5.2, 8.2):
        b.add_box("curtain_glass_blue", wx, 2.35, 8.03, 2.4, 1.55, 0.08, 0.4)
        for m in (-0.8, 0.0, 0.8):
            b.add_box("sunlit_cream_concrete", wx + m, 2.35, 8.08, 0.14, 1.62, 0.10, 0.4)
    for wz in (-4.5, 0.0, 4.5):
        for side_x in (-1, 1):
            b.add_box("curtain_glass_blue", side_x * 11.03, 2.35, wz, 0.08, 1.55, 3.2, 0.4)
            for m in (-1.0, 0.0, 1.0):
                b.add_box("sunlit_cream_concrete", side_x * 11.08, 2.35, wz + m, 0.10, 1.62, 0.14, 0.4)

    # Operations Building Roof Slab raised to Y in [5.05, 5.55] (>= 5.0m, hollow around central tower stairwell core)
    b.add_box("sunlit_cream_concrete", -7.2, 5.30, 0.0, 7.6, 0.50, 16.0, 0.24)
    b.add_box("sunlit_cream_concrete", 7.2, 5.30, 0.0, 7.6, 0.50, 16.0, 0.24)
    b.add_box("sunlit_cream_concrete", 0.0, 5.30, 5.0, 7.2, 0.50, 6.2, 0.24)
    b.add_box("sunlit_cream_concrete", 0.0, 5.30, -6.4, 7.2, 0.50, 3.4, 0.24)
    b.add_box("sunlit_cream_concrete", 0.0, 5.82, 7.9, 22.2, 0.65, 0.36, 0.3)
    b.add_box("sunlit_cream_concrete", 0.0, 5.82, -7.9, 22.2, 0.65, 0.36, 0.3)
    b.add_box("sunlit_cream_concrete", -10.9, 5.82, 0.0, 0.36, 0.65, 16.0, 0.3)
    b.add_box("sunlit_cream_concrete", 10.9, 5.82, 0.0, 0.36, 0.65, 16.0, 0.3)

    # Rooftop HVAC units & ductwork on operations block roof (resting at Y = 5.55m)
    for hx, hz in [(-8.6, -4.5), (-8.6, 3.8), (8.6, -4.5), (8.6, 3.8)]:
        b.add_hvac_unit(hx, 5.55, hz, scale=0.95)
    for sx_d in (-1, 1):
        b.add_beam("brushed_steel", (sx_d * 8.0, 5.85, -4.5), (sx_d * 8.0, 5.85, 3.8), 0.45, 0.38)

    # --- WALKABLE INTERIOR ROOMS (1:1 SCALE) ---
    # A. Security Check-In Lobby
    b.add_box("warm_wood", -2.8, 0.72, 4.8, 2.8, 1.0, 0.85, 0.4)
    b.add_box("sunlit_granite", -2.8, 1.24, 4.8, 2.95, 0.08, 0.96, 0.4)
    b.add_box("console_screen_glow", -2.8, 1.56, 4.7, 0.75, 0.45, 0.08, 0.5)
    b.add_box("dark_bronze_metal", 0.6, 1.32, 5.2, 0.14, 2.2, 0.65, 0.5)
    b.add_box("dark_bronze_metal", 1.8, 1.32, 5.2, 0.14, 2.2, 0.65, 0.5)
    b.add_box("dark_bronze_metal", 1.2, 2.46, 5.2, 1.34, 0.16, 0.65, 0.5)
    b.add_box("brushed_steel", 2.8, 0.72, 5.2, 1.1, 1.0, 2.2, 0.5)
    b.add_bench(-7.6, 0.25, 5.6, rot_90=False)
    b.add_bench(-7.6, 0.25, 3.4, rot_90=False)

    # B. Radar Briefing Room (West Wing) — partitions split at y_split
    b.add_box("interior_plaster", -4.0, cy_lo, -4.0, 0.22, h_lo, 7.0, 0.3)
    b.add_box("interior_plaster", -4.0, cy_hi, -4.0, 0.22, h_hi, 7.0, 0.3)
    b.add_box("interior_plaster", -4.0, 3.05, 0.5, 0.22, 0.74, 2.2, 0.3)
    b.add_box("interior_plaster", -4.0, cy_hi, 0.5, 0.22, h_hi, 2.2, 0.3)
    b.add_box("interior_plaster", -4.0, cy_lo, 1.9, 0.22, h_lo, 0.8, 0.3)
    b.add_box("interior_plaster", -4.0, cy_hi, 1.9, 0.22, h_hi, 0.8, 0.3)
    b.add_box("interior_plaster", -7.25, 0.85, 2.2, 6.5, 1.26, 0.20, 0.3)
    b.add_box("curtain_glass_blue", -7.25, 2.35, 2.2, 6.2, 1.75, 0.08, 0.4)
    b.add_box("interior_plaster", -7.25, cy_hi, 2.2, 6.5, h_hi + 0.20, 0.20, 0.3)
    b.add_box("dark_bronze_metal", -7.2, 0.62, -2.6, 3.4, 0.80, 1.8, 0.4)
    b.add_box("console_screen_glow", -7.2, 1.04, -2.6, 3.0, 0.05, 1.45, 0.5)
    for cx_ch in (-8.2, -7.2, -6.2):
        for cz_ch in (-3.9, -1.3):
            b.add_box("dark_bronze_metal", cx_ch, 0.50, cz_ch, 0.52, 0.52, 0.52, 0.5)
            b.add_box("warm_wood", cx_ch, 0.92, cz_ch + (-0.22 if cz_ch < -2.6 else 0.22), 0.52, 0.48, 0.10, 0.5)
    b.add_box("dark_bronze_metal", -10.42, 2.15, -2.6, 0.14, 1.7, 4.2, 0.5)
    b.add_box("console_screen_glow", -10.33, 2.15, -2.6, 0.06, 1.45, 3.9, 0.5)

    # C. Crew Lockers & Telecom/Server Room (East Wing) — partitions split at y_split
    b.add_box("interior_plaster", 4.2, cy_lo, -3.25, 0.22, h_lo, 8.5, 0.3)
    b.add_box("interior_plaster", 4.2, cy_hi, -3.25, 0.22, h_hi, 8.5, 0.3)
    b.add_box("interior_plaster", 4.2, 3.05, 2.0, 0.22, 0.74, 2.2, 0.3)
    b.add_box("interior_plaster", 4.2, cy_hi, 2.0, 0.22, h_hi, 2.2, 0.3)
    b.add_box("interior_plaster", 4.2, cy_lo, 5.25, 0.22, h_lo, 4.5, 0.3)
    b.add_box("interior_plaster", 4.2, cy_hi, 5.25, 0.22, h_hi, 4.5, 0.3)
    # Crew Lockers Bank (west side of East Wing, facing aisle) + changing bench
    for li in range(6):
        lz = -5.4 + li * 1.15
        b.add_box("brushed_steel", 5.15, 1.18, lz, 0.68, 1.92, 1.02, 0.5)
        b.add_box("dark_bronze_metal", 5.51, 1.18, lz, 0.04, 1.78, 0.88, 0.5)
        b.add_box("brushed_steel", 5.54, 1.25, lz + 0.28, 0.04, 0.24, 0.05, 0.5)
    b.add_box("warm_wood", 6.65, 0.50, -2.5, 0.52, 0.08, 4.8, 0.45)
    for b_leg_z in (-4.4, -2.5, -0.6):
        b.add_box("dark_bronze_metal", 6.65, 0.36, b_leg_z, 0.42, 0.28, 0.08, 0.5)
    # Telecom / Radar Server Racks (east side of East Wing)
    for rz in (-5.0, -2.4, 0.2, 2.8):
        b.add_box("dark_bronze_metal", 9.0, 1.32, rz, 1.1, 2.2, 1.6, 0.5)
        b.add_box("console_screen_glow", 8.43, 1.65, rz, 0.04, 1.2, 0.22, 0.5)
        b.add_box("brushed_steel", 9.0, 2.46, rz, 1.12, 0.08, 1.62, 0.5)
    b.add_box("brushed_steel", 9.0, 3.25, -1.1, 0.75, 0.08, 10.2, 0.5)

    # 3. CONICAL GREAT-ZIMBABWE-INSPIRED SUNLIT CONCRETE SHAFT (centered at X=0, Z=-1.5)
    tcx, tcz = 0.0, -1.5
    core_segs = 32
    r_core_out, r_core_in = 3.55, 3.20
    for i in range(core_segs):
        a0 = 2.0 * math.pi * i / core_segs
        a1 = 2.0 * math.pi * (i + 1) / core_segs
        amid = 0.5 * (a0 + a1)
        y_bot = 3.0 if abs(amid - math.pi * 0.5) < 0.38 else 0.22
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        # Lower band (y_bot -> y_split) visible in cutaway
        b.add_quad("sunlit_cream_concrete", (tcx + r_core_out * c1, y_bot, tcz + r_core_out * s1), (tcx + r_core_out * c0, y_bot, tcz + r_core_out * s0),
                   (tcx + r_core_out * c0, y_split, tcz + r_core_out * s0), (tcx + r_core_out * c1, y_split, tcz + r_core_out * s1), 0.3)
        b.add_quad("interior_plaster", (tcx + r_core_in * c0, y_bot, tcz + r_core_in * s0), (tcx + r_core_in * c1, y_bot, tcz + r_core_in * s1),
                   (tcx + r_core_in * c1, y_split, tcz + r_core_in * s1), (tcx + r_core_in * c0, y_split, tcz + r_core_in * s0), 0.3)
        # Upper band (y_split -> y_ceil) cleanly sliced in cutaway, seamless in exterior
        b.add_quad("sunlit_cream_concrete", (tcx + r_core_out * c1, y_split, tcz + r_core_out * s1), (tcx + r_core_out * c0, y_split, tcz + r_core_out * s0),
                   (tcx + r_core_out * c0, y_ceil, tcz + r_core_out * s0), (tcx + r_core_out * c1, y_ceil, tcz + r_core_out * s1), 0.3)
        b.add_quad("interior_plaster", (tcx + r_core_in * c0, y_split, tcz + r_core_in * s0), (tcx + r_core_in * c1, y_split, tcz + r_core_in * s1),
                   (tcx + r_core_in * c1, y_ceil, tcz + r_core_in * s1), (tcx + r_core_in * c0, y_ceil, tcz + r_core_in * s0), 0.3)

    # Walkable Spiral Staircase inside hollow tower core climbing from y=0.25m to y=26.05m
    b.add_cylinder("brushed_steel", tcx, 0.22, tcz, 0.32, 0.32, h_lo, segs=16, cap_top=True)
    b.add_cylinder("brushed_steel", tcx, y_split, tcz, 0.32, 0.32, 23.6, segs=16, cap_top=True)
    n_steps = 120
    step_dy = (26.05 - 0.25) / n_steps
    for s_i in range(n_steps):
        sy = 0.25 + s_i * step_dy
        ang = s_i * (2.0 * math.pi / 22.0) + 0.6
        ca, sa = math.cos(ang), math.sin(ang)
        mx = tcx + 1.65 * ca
        mz = tcz + 1.65 * sa
        b.add_rotated_box("terrazzo_floor", mx, sy, mz, 2.55, 0.10, 0.42, yaw_rad=-ang, uv_scale=0.5)
        if s_i + 1 < n_steps:
            ang2 = (s_i + 1) * (2.0 * math.pi / 22.0) + 0.6
            p_h0 = (tcx + 2.85 * ca, sy + 1.0, tcz + 2.85 * sa)
            p_h1 = (tcx + 2.85 * math.cos(ang2), sy + step_dy + 1.0, tcz + 2.85 * math.sin(ang2))
            if s_i % 2 == 0:
                b.add_tube("dark_bronze_metal", (tcx + 2.85 * ca, sy, tcz + 2.85 * sa), p_h0, 0.03, 0.03, segs=6)
            b.add_tube("brushed_steel", p_h0, p_h1, 0.035, 0.035, segs=6)

    # Hollow Conical Sunlit Concrete Shaft (y = 5.0m -> 22.6m, tapering r=6.6m -> 4.55m)
    b.add_hollow_frustum(
        "sunlit_cream_concrete", "interior_plaster",
        tcx, 5.0, tcz,
        r_bot_out=6.60, r_top_out=4.55,
        r_bot_in=3.20, r_top_in=3.10,
        height=17.6, segs=36, uv_scale=0.25, cap_top=True, cap_bot=True,
    )
    b.add_cylinder("chevron_grey_stone", tcx, 5.45, tcz, 6.90, 6.62, 0.75, segs=36, uv_scale=0.3, cap_top=True)

    # ICONIC REAL RGM FEATURE: 4 Horizontal Bands of Grey Zig-Zag Chevrons + Recessed Triangular Windows
    chevron_bands = [(7.2, 10.0), (11.0, 13.8), (14.8, 17.6), (18.6, 21.4)]
    n_chevrons = 14
    for y_lo, y_hi in chevron_bands:
        t_lo = (y_lo - 5.0) / 17.6
        t_hi = (y_hi - 5.0) / 17.6
        r_lo = 6.60 + (4.55 - 6.60) * t_lo + 0.14
        r_hi = 6.60 + (4.55 - 6.60) * t_hi + 0.14

        for k in range(n_chevrons):
            a0 = 2.0 * math.pi * k / n_chevrons
            am = 2.0 * math.pi * (k + 0.5) / n_chevrons
            a1 = 2.0 * math.pi * (k + 1.0) / n_chevrons

            p_l = (tcx + r_lo * math.cos(a0), y_lo, tcz + r_lo * math.sin(a0))
            p_p = (tcx + r_hi * math.cos(am), y_hi, tcz + r_hi * math.sin(am))
            p_r = (tcx + r_lo * math.cos(a1), y_lo, tcz + r_lo * math.sin(a1))

            b.add_beam("chevron_grey_stone", p_l, p_p, 0.28, 0.34)
            b.add_beam("chevron_grey_stone", p_p, p_r, 0.28, 0.34)

            a_w0 = a0 + (a1 - a0) * 0.24
            a_w1 = a0 + (a1 - a0) * 0.76
            y_wb = y_lo + 0.35
            y_wt = y_hi - 0.55
            rw_b = r_lo - 0.04
            rw_t = r_hi - 0.04
            w0 = (tcx + rw_b * math.cos(a_w1), y_wb, tcz + rw_b * math.sin(a_w1))
            w1 = (tcx + rw_b * math.cos(a_w0), y_wb, tcz + rw_b * math.sin(a_w0))
            w2 = (tcx + rw_t * math.cos(am), y_wt, tcz + rw_t * math.sin(am))
            b.add_tri("curtain_glass_blue", w0, w1, w2, uv_scale=0.5)

    # Upper Smooth Drum Collar (y = 22.6m -> 26.0m) with FLUSH tangent windows & bold signage
    b.add_hollow_frustum(
        "sunlit_cream_concrete", "interior_plaster",
        tcx, 22.6, tcz,
        r_bot_out=4.55, r_top_out=4.35,
        r_bot_in=3.10, r_top_in=3.10,
        height=3.4, segs=32, uv_scale=0.28, cap_top=True, cap_bot=False,
    )
    b.add_cylinder("chevron_grey_stone", tcx, 22.55, tcz, 4.68, 4.68, 0.25, segs=32, cap_top=True)
    # Recessed rectangular collar windows — tangent yaw_rad = ang - pi/2 so thin Z aligns radially!
    for k in range(12):
        ang = 2.0 * math.pi * k / 12.0
        ca, sa = math.cos(ang), math.sin(ang)
        yaw_tan = ang - math.pi * 0.5
        b.add_rotated_box("curtain_glass_blue", tcx + ca * 4.44, 23.65, tcz + sa * 4.44, 1.35, 0.85, 0.14, yaw_rad=yaw_tan)
        b.add_rotated_box("dark_bronze_metal", tcx + ca * 4.48, 23.65, tcz + sa * 4.48, 0.10, 0.88, 0.16, yaw_rad=yaw_tan)

    b.add_sign_panel("sign_rgm_tower", tcx, 25.05, tcz + 4.55, 4.6, 0.92, depth=0.16, yaw_rad=0.0, double_sided=False)
    b.add_sign_panel("sign_rgm_tower", tcx, 25.05, tcz - 4.55, 4.6, 0.92, depth=0.16, yaw_rad=math.pi, double_sided=False)

    # 4. HOLLOW WALKABLE CANTILEVERED OCTAGONAL GLASS ATC CONTROL CAB (y = 26.0m -> 30.2m)
    b.add_hollow_frustum(
        "sunlit_cream_concrete", "terrazzo_floor",
        tcx, 25.85, tcz,
        r_bot_out=4.45, r_top_out=5.65,
        r_bot_in=2.75, r_top_in=2.75,
        height=0.45, segs=8, uv_scale=0.3, cap_top=True, cap_bot=True,
    )
    b.add_ring("terrazzo_floor", tcx, 26.28, tcz, 2.75, 5.10, 0.08, segs=8, uv_scale=0.4)
    for i in range(16):
        a0 = 2.0 * math.pi * i / 16.0
        a1 = 2.0 * math.pi * (i + 1) / 16.0
        if abs(a0 - 1.2) < 0.65:
            continue
        p0 = (tcx + 2.82 * math.cos(a0), 27.32, tcz + 2.82 * math.sin(a0))
        p1 = (tcx + 2.82 * math.cos(a1), 27.32, tcz + 2.82 * math.sin(a1))
        b.add_tube("brushed_steel", (p0[0], 26.35, p0[2]), p0, 0.03, 0.03, segs=6)
        b.add_tube("brushed_steel", p0, p1, 0.035, 0.035, segs=6)

    cat_r = 5.55
    for i in range(24):
        a0 = 2.0 * math.pi * i / 24.0
        a1 = 2.0 * math.pi * (i + 1) / 24.0
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        b.add_tube("dark_bronze_metal", (tcx + cat_r * c0, 26.30, tcz + cat_r * s0), (tcx + cat_r * c0, 27.35, tcz + cat_r * s0), 0.035, 0.035, segs=6)
        b.add_tube("brushed_steel", (tcx + cat_r * c0, 27.32, tcz + cat_r * s0), (tcx + cat_r * c1, 27.32, tcz + cat_r * s1), 0.03, 0.03, segs=6)
        b.add_tube("brushed_steel", (tcx + cat_r * c0, 26.85, tcz + cat_r * s0), (tcx + cat_r * c1, 26.85, tcz + cat_r * s1), 0.025, 0.025, segs=6)

    b.add_hollow_frustum(
        "chevron_grey_stone", "interior_plaster",
        tcx, 26.30, tcz,
        r_bot_out=4.85, r_top_out=5.02,
        r_bot_in=4.55, r_top_in=4.72,
        height=0.85, segs=8, uv_scale=0.35, cap_top=True, cap_bot=False,
    )

    cab_y0, cab_y1 = 27.15, 30.15
    cab_r0, cab_r1 = 5.00, 5.72
    for i in range(8):
        a0 = 2.0 * math.pi * i / 8.0 + math.pi / 8.0
        a1 = 2.0 * math.pi * (i + 1) / 8.0 + math.pi / 8.0
        c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
        p0 = (tcx + cab_r0 * c1, cab_y0, tcz + cab_r0 * s1)
        p1 = (tcx + cab_r0 * c0, cab_y0, tcz + cab_r0 * s0)
        p2 = (tcx + cab_r1 * c0, cab_y1, tcz + cab_r1 * s0)
        p3 = (tcx + cab_r1 * c1, cab_y1, tcz + cab_r1 * s1)
        b.add_quad("curtain_glass_blue", p0, p1, p2, p3, uv_scale=0.35)
        b.add_beam("dark_bronze_metal", p0, p3, 0.16, 0.20)
        pm0 = (0.5 * (p0[0] + p1[0]), cab_y0, 0.5 * (p0[2] + p1[2]))
        pm1 = (0.5 * (p2[0] + p3[0]), cab_y1, 0.5 * (p2[2] + p3[2]))
        b.add_beam("dark_bronze_metal", pm0, pm1, 0.09, 0.11)
        b.add_beam("dark_bronze_metal", p0, p1, 0.14, 0.14)
        b.add_beam("dark_bronze_metal", p3, p2, 0.14, 0.14)

    # Walkable ATC Cab Interior: 6 Radially-Aligned Operator Consoles + Chairs
    for i in range(6):
        ang = 2.0 * math.pi * i / 6.0 + 0.25
        ca, sa = math.cos(ang), math.sin(ang)
        yaw = ang - math.pi * 0.5  # tangent X, radial Z!
        cx_con = tcx + 4.10 * ca
        cz_con = tcz + 4.10 * sa
        b.add_rotated_box("dark_bronze_metal", cx_con, 26.78, cz_con, 1.85, 0.84, 0.72, yaw_rad=yaw, uv_scale=0.5)
        for ox in (-0.42, 0.42):
            mx = cx_con + ox * math.cos(yaw)
            mz = cz_con + ox * math.sin(yaw)
            b.add_rotated_box("console_screen_glow", mx, 27.45, mz, 0.62, 0.42, 0.08, yaw_rad=yaw, uv_scale=0.5)
        ch_x = tcx + 3.28 * ca
        ch_z = tcz + 3.28 * sa
        b.add_cylinder("brushed_steel", ch_x, 26.36, ch_z, 0.24, 0.06, 0.44, segs=10)
        b.add_rotated_box("dark_bronze_metal", ch_x, 26.86, ch_z, 0.52, 0.12, 0.52, yaw_rad=yaw)
        b.add_rotated_box("dark_bronze_metal", ch_x - 0.22 * ca, 27.22, ch_z - 0.22 * sa, 0.50, 0.62, 0.10, yaw_rad=yaw)

    # 5. ICONIC REAL RGM OCTAGONAL PYRAMIDAL WHITE SPACE-FRAME CROWN & RADAR/COMMS ARRAY
    b.add_hollow_frustum(
        "white_steel_frame", "white_steel_frame",
        tcx, 30.15, tcz,
        r_bot_out=5.75, r_top_out=5.45,
        r_bot_in=4.85, r_top_in=4.65,
        height=0.68, segs=8, uv_scale=0.35, cap_top=True, cap_bot=True,
    )
    pyr_y0, pyr_y1 = 30.80, 35.10
    pyr_r0 = 5.40
    apex = (tcx, pyr_y1, tcz)
    base_pts, mid_pts = [], []
    for i in range(8):
        a = 2.0 * math.pi * i / 8.0 + math.pi / 8.0
        base_pts.append((tcx + pyr_r0 * math.cos(a), pyr_y0, tcz + pyr_r0 * math.sin(a)))
        mid_pts.append((tcx + pyr_r0 * 0.52 * math.cos(a), 0.5 * (pyr_y0 + pyr_y1), tcz + pyr_r0 * 0.52 * math.sin(a)))

    for i in range(8):
        j = (i + 1) % 8
        b.add_tri("curtain_glass_blue", base_pts[j], base_pts[i], apex, uv_scale=0.35)
        b.add_beam("white_steel_frame", base_pts[i], apex, 0.24, 0.26)
        b.add_beam("white_steel_frame", mid_pts[i], mid_pts[j], 0.16, 0.16)
        bm = (0.5 * (base_pts[i][0] + base_pts[j][0]), pyr_y0, 0.5 * (base_pts[i][2] + base_pts[j][2]))
        b.add_beam("white_steel_frame", bm, mid_pts[i], 0.13, 0.13)
        b.add_beam("white_steel_frame", bm, mid_pts[j], 0.13, 0.13)
        b.add_beam("white_steel_frame", bm, apex, 0.12, 0.12)

    # Rooftop Radar Dome Cap, Aviation Mast & Comms Array (y = 35.0 -> 39.7m)
    b.add_cylinder("white_steel_frame", tcx, 34.95, tcz, 0.65, 0.45, 0.55, segs=16, cap_top=True)
    b.add_sphere_dome("radome_white", tcx, 36.15, tcz, 0.95, 0.95, 0.95, lat_segs=18, lon_segs=28, hemi=False)
    b.add_cylinder("aviation_red_white", tcx, 37.05, tcz, 0.11, 0.04, 2.4, segs=12, cap_top=True)
    b.add_sphere_dome("beacon_red", tcx, 39.55, tcz, 0.18, 0.18, 0.18, lat_segs=10, lon_segs=16, hemi=False)

    ax, az = tcx - 4.4, tcz - 2.6
    b.add_cylinder("aviation_red_white", ax, 30.80, az, 0.12, 0.05, 5.4, segs=12, cap_top=True)
    for dy_a in (33.5, 34.8):
        b.add_beam("brushed_steel", (ax - 0.9, dy_a, az), (ax + 0.9, dy_a, az), 0.05, 0.05)
        b.add_beam("brushed_steel", (ax, dy_a, az - 0.9), (ax, dy_a, az + 0.9), 0.05, 0.05)
    b.add_sphere_dome("beacon_red", ax, 36.32, az, 0.14, 0.14, 0.14, lat_segs=8, lon_segs=12, hemi=False)

    dx_r, dz_r = tcx + 4.4, tcz - 2.4
    b.add_cylinder("brushed_steel", dx_r, 30.80, dz_r, 0.14, 0.09, 2.8, segs=12, cap_top=True)
    b.add_sphere_dome("radome_white", dx_r + 0.25, 32.8, dz_r, 0.52, 0.52, 0.22, lat_segs=12, lon_segs=20, hemi=False)

    # Flanking lush Harare Jacarandas outside the apron corners
    b.add_organic_jacaranda(-14.5, 0.12, 11.2, scale=1.15)
    b.add_organic_jacaranda(14.5, 0.12, 11.2, scale=1.15)

    return b.export_glb(TOWER_GLB, "RGM_Airport_Control_Tower", mat_lib)


# ==============================================================================
# 2. BRIGHT SUNLIT HARARE AIRPORT ROAD WELCOME GATEWAY ARCH (1:1 SCALE)
# ==============================================================================
def build_airport_road_welcome_arch(mat_lib: dict, custom_mats: dict):
    b = CleanNormalBuilder()
    for name, pbr in custom_mats.items():
        b.register_custom_material(name, pbr)

    road_len = 28.0

    # 1. Lighter Grey Sunlit 4-Lane Asphalt Highway (NO black slabs!)
    b.add_box("asphalt_light_grey", -5.5, 0.06, 0.0, 7.4, 0.12, road_len, 0.16)
    b.add_box("asphalt_light_grey", 5.5, 0.06, 0.0, 7.4, 0.12, road_len, 0.16)

    for cx_r in (-5.5, 5.5):
        b.add_box("road_marking_yellow", cx_r - 3.35, 0.13, 0.0, 0.18, 0.02, road_len - 0.6, 0.4)
        b.add_box("road_marking_yellow", cx_r + 3.35, 0.13, 0.0, 0.18, 0.02, road_len - 0.6, 0.4)
        for dz in np.linspace(-11.4, 11.4, 8):
            b.add_box("road_marking_white", cx_r, 0.13, dz, 0.16, 0.02, 2.0, 0.4)

    for side in (-1, 1):
        b.add_box("paving_stone", side * 13.6, 0.14, 0.0, 8.8, 0.28, road_len, 0.24)
        b.add_box("sunlit_granite", side * 9.32, 0.18, 0.0, 0.30, 0.36, road_len, 0.35)
        for bz in np.linspace(-12.0, 12.0, 9):
            b.add_cylinder("dark_bronze_metal", side * 9.75, 0.28, bz, 0.10, 0.09, 0.85, 10)
            b.add_cylinder("illuminated_gold_led", side * 9.75, 0.96, bz, 0.105, 0.105, 0.10, 10)
        b.add_bench(side * 16.4, 0.28, -3.5, rot_90=True)
        b.add_bench(side * 16.4, 0.28, 3.5, rot_90=True)

    # 2. Twin Monumental Sunlit Harare Stone & Terracotta Masonry Piers
    for side in (-1, 1):
        px = side * 12.8
        b.add_box("sunlit_granite", px, 0.78, 0.0, 5.8, 1.0, 5.2, 0.22)
        b.add_box("sunlit_granite", px, 1.98, 0.0, 5.1, 1.4, 4.5, 0.22)
        b.add_box("dark_bronze_metal", px, 2.74, 0.0, 5.3, 0.16, 4.7, 0.4)
        b.add_box("terracotta_brick", px, 7.41, 0.0, 4.5, 9.18, 3.9, 0.26)

        for qx in (-1, 1):
            for qz in (-1, 1):
                b.add_box("sunlit_granite", px + qx * 2.10, 7.45, qz * 1.80, 0.80, 9.3, 0.80, 0.28)
                for qy in np.linspace(3.5, 11.3, 9):
                    b.add_box("sunlit_granite", px + qx * 2.22, qy, qz * 1.92, 0.68, 0.46, 0.68, 0.32)

        for fz in (-1, 1):
            b.add_box("sunlit_granite", px, 7.4, fz * 2.00, 2.9, 7.6, 0.22, 0.3)
            b.add_box("terracotta_brick", px, 7.4, fz * 2.04, 2.35, 6.9, 0.12, 0.32)
            for ry in np.linspace(4.6, 10.2, 8):
                b.add_beam("sunlit_cream_concrete", (px - 1.0, ry - 0.24, fz * 2.16), (px, ry + 0.24, fz * 2.16), 0.14, 0.14)
                b.add_beam("sunlit_cream_concrete", (px, ry + 0.24, fz * 2.16), (px + 1.0, ry - 0.24, fz * 2.16), 0.14, 0.14)
            b.add_box("illuminated_gold_led", px, 3.98, fz * 2.16, 2.2, 0.12, 0.14, 0.5)

        b.add_box("sunlit_cream_concrete", px, 12.45, 0.0, 5.1, 0.85, 4.5, 0.25)
        b.add_box("dark_bronze_metal", px, 13.00, 0.0, 5.3, 0.24, 4.7, 0.4)
        b.add_box("terracotta_brick", px, 13.70, 0.0, 4.0, 1.15, 3.4, 0.28)
        b.add_box("sunlit_cream_concrete", px, 14.48, 0.0, 4.4, 0.42, 3.8, 0.28)
        b.add_box("illuminated_gold_led", px, 14.80, 0.0, 3.4, 0.24, 2.8, 0.4)
        b.add_box("dark_bronze_metal", px, 15.10, 0.0, 3.6, 0.38, 3.0, 0.4)
        b.add_octagonal_prism("sunlit_granite", px, 15.29, 0.0, 1.25, 1.25, 0.80, chamfer=0.3, uv_scale=0.35)
        b.add_cylinder("dark_bronze_metal", px, 16.09, 0.0, 0.15, 0.05, 1.1, segs=12)

        inward = -side
        b.add_box("sunlit_granite", px + inward * 2.55, 7.2, 0.0, 1.0, 2.1, 3.5, 0.3)

    # 3. Wide Arched Bright-Steel & Bronze Truss Bridge
    n_bays = 16
    xs = np.linspace(-10.5, 10.5, n_bays + 1)

    def y_low(xv):
        t = xv / 10.5
        return 9.85 - 2.10 * (t * t)

    def y_high(xv):
        t = xv / 10.5
        return 12.35 - 2.45 * (t * t)

    def y_crown(xv):
        t = xv / 10.5
        return 13.80 - 3.50 * (t * t)

    truss_z = (-1.45, 1.45)
    for tz in truss_z:
        for i in range(n_bays):
            x0, x1 = xs[i], xs[i + 1]
            yl0, yl1 = y_low(x0), y_low(x1)
            yh0, yh1 = y_high(x0), y_high(x1)
            yc0, yc1 = y_crown(x0), y_crown(x1)

            b.add_beam("white_steel_frame", (x0, yl0, tz), (x1, yl1, tz), 0.32, 0.36)
            b.add_beam("white_steel_frame", (x0, yh0, tz), (x1, yh1, tz), 0.32, 0.36)
            b.add_tube("brushed_steel", (x0, yc0, tz * 0.85), (x1, yc1, tz * 0.85), 0.14, 0.14, segs=12)
            b.add_tube("brushed_steel", (x0, yh0, tz), (x0, yc0, tz * 0.85), 0.075, 0.075, segs=8)
            b.add_beam("dark_bronze_metal", (x0, yl0, tz), (x0, yh0, tz), 0.15, 0.15)
            if i % 2 == 0:
                b.add_beam("brushed_steel", (x0, yl0, tz), (x1, yh1, tz), 0.14, 0.14)
                b.add_beam("dark_bronze_metal", (x0, yh0, tz), (x1, yl1, tz), 0.09, 0.09)
            else:
                b.add_beam("brushed_steel", (x0, yh0, tz), (x1, yl1, tz), 0.14, 0.14)
                b.add_beam("dark_bronze_metal", (x0, yl0, tz), (x1, yh1, tz), 0.09, 0.09)
        b.add_beam("dark_bronze_metal", (xs[-1], y_low(xs[-1]), tz), (xs[-1], y_high(xs[-1]), tz), 0.15, 0.15)

    for i in range(n_bays + 1):
        xv = xs[i]
        yl, yh, yc = y_low(xv), y_high(xv), y_crown(xv)
        b.add_beam("white_steel_frame", (xv, yl, truss_z[0]), (xv, yl, truss_z[1]), 0.20, 0.20)
        b.add_beam("white_steel_frame", (xv, yh, truss_z[0]), (xv, yh, truss_z[1]), 0.20, 0.20)
        b.add_tube("brushed_steel", (xv, yc, truss_z[0] * 0.85), (xv, yc, truss_z[1] * 0.85), 0.09, 0.09, segs=8)
        if i < n_bays:
            xn = xs[i + 1]
            b.add_beam("brushed_steel", (xv, yl, truss_z[0]), (xn, y_low(xn), truss_z[1]), 0.09, 0.09)
            b.add_beam("brushed_steel", (xv, yh, truss_z[1]), (xn, y_high(xn), truss_z[0]), 0.09, 0.09)

    b.add_cylinder("dark_bronze_metal", 0.0, 13.75, 0.0, 0.88, 0.88, 0.32, segs=16)
    b.add_sphere_dome("illuminated_gold_led", 0.0, 14.30, 0.0, 0.60, 0.60, 0.30, lat_segs=10, lon_segs=16, hemi=False)
    for k in range(12):
        ang = 2.0 * math.pi * k / 12.0
        b.add_beam("illuminated_gold_led", (0.60 * math.cos(ang), 14.30 + 0.60 * math.sin(ang), 0.0),
                   (1.25 * math.cos(ang), 14.30 + 1.25 * math.sin(ang), 0.0), 0.08, 0.11)

    # 4. Double-Sided Illuminated "WELCOME TO HARARE" Signboard
    sign_y, sign_w, sign_h = 11.10, 12.8, 2.25
    for sz_s, yaw_s in [(1.68, 0.0), (-1.68, math.pi)]:
        b.add_sign_panel("sign_welcome_harare", 0.0, sign_y, sz_s, sign_w, sign_h, depth=0.24, yaw_rad=yaw_s, double_sided=False)
        out_dir = 1.0 if sz_s > 0 else -1.0
        b.add_box("illuminated_gold_led", 0.0, sign_y + sign_h * 0.5 + 0.22, sz_s + out_dir * 0.14, sign_w + 0.2, 0.11, 0.14, 0.5)
        b.add_box("illuminated_gold_led", 0.0, sign_y - sign_h * 0.5 - 0.22, sz_s + out_dir * 0.14, sign_w + 0.2, 0.11, 0.14, 0.5)
        for fx in np.linspace(-5.2, 5.2, 7):
            arm_z1 = sz_s + out_dir * 0.80
            fy = sign_y - sign_h * 0.5 - 0.34
            b.add_tube("dark_bronze_metal", (fx, fy, sz_s), (fx, fy - 0.10, arm_z1), 0.04, 0.04, segs=6)
            b.add_box("dark_bronze_metal", fx, fy - 0.02, arm_z1, 0.34, 0.18, 0.22, 0.5)
            b.add_box("illuminated_gold_led", fx, fy + 0.08, arm_z1 - out_dir * 0.06, 0.26, 0.06, 0.16, 0.5)

    # 5. Sunlit Concrete Median Planters & Sidewalk Planters
    b.add_box("paving_stone", 0.0, 0.16, 0.0, 3.6, 0.32, road_len - 0.6, 0.28)
    b.add_box("sunlit_granite", -1.78, 0.20, 0.0, 0.22, 0.40, road_len - 0.6, 0.35)
    b.add_box("sunlit_granite", 1.78, 0.20, 0.0, 0.22, 0.40, road_len - 0.6, 0.35)

    for pz_c, plen in [(-8.6, 6.4), (0.0, 7.2), (8.6, 6.4)]:
        b.add_box("sunlit_cream_concrete", 0.0, 0.66, pz_c, 2.6, 0.70, plen, 0.3)
        b.add_box("sunlit_granite", 0.0, 1.04, pz_c, 2.82, 0.14, plen + 0.20, 0.35)
        b.add_box("garden_soil", 0.0, 0.96, pz_c, 2.25, 0.16, plen - 0.34, 0.4)
        for oz in np.linspace(-plen * 0.36, plen * 0.36, 4):
            b.add_sphere_dome("jacaranda_canopy", 0.0, 1.02, pz_c + oz, 0.82, 0.44, 0.80, lat_segs=8, lon_segs=12, hemi=True, uv_scale=0.5)

    for side in (-1, 1):
        for pz_f in (-7.6, 7.6):
            px_f = side * 14.0
            b.add_box("sunlit_cream_concrete", px_f, 0.60, pz_f, 3.6, 0.66, 4.4, 0.3)
            b.add_box("sunlit_granite", px_f, 0.96, pz_f, 3.82, 0.12, 4.62, 0.35)
            b.add_box("garden_soil", px_f, 0.88, pz_f, 3.2, 0.14, 4.0, 0.4)

    # 6. Boulevard Streetlamps
    for lz in (-12.2, -4.4, 4.4, 12.2):
        b.add_cylinder("sunlit_granite", 0.0, 0.32, lz, 0.32, 0.26, 0.62, segs=12)
        b.add_cylinder("dark_bronze_metal", 0.0, 0.94, lz, 0.13, 0.08, 6.2, segs=12)
        for arm_s in (-1, 1):
            b.add_tube("dark_bronze_metal", (0.0, 6.9, lz), (arm_s * 1.40, 7.35, lz), 0.055, 0.045, segs=8)
            b.add_box("dark_bronze_metal", arm_s * 1.60, 7.36, lz, 0.58, 0.14, 0.28, 0.5)
            b.add_box("illuminated_gold_led", arm_s * 1.60, 7.27, lz, 0.48, 0.05, 0.20, 0.5)

    for side in (-1, 1):
        for lz in (-11.2, -4.0, 4.0, 11.2):
            b.add_streetlamp(side * 10.35, 0.28, lz, height=5.4)

    # 7. Lush Organic Blooming Purple Jacarandas (median + outer walkways)
    for jz in (-8.6, 8.6):
        b.add_organic_jacaranda(0.0, 0.98, jz, scale=1.08)

    for side in (-1, 1):
        for jz in (-7.6, 7.6):
            b.add_organic_jacaranda(side * 14.0, 0.90, jz, scale=1.32)

    return b.export_glb(ARCH_GLB, "Airport_Road_Welcome_Arch", mat_lib)


def verify_glb(path: str):
    assert os.path.exists(path), f"Missing GLB: {path}"
    size_bytes = os.path.getsize(path)
    with open(path, "rb") as f:
        magic, version, length = struct.unpack("<III", f.read(12))
        assert magic == 0x46546C67, "Invalid GLB magic"
        assert version == 2, f"Unexpected GLB version: {version}"
        assert length == size_bytes, f"Length mismatch: {length} != {size_bytes}"
        jlen, jtype = struct.unpack("<II", f.read(8))
        assert jtype == 0x4E4F534A, "Expected JSON chunk"
        gltf = json.loads(f.read(jlen).decode("utf-8"))
        blen, btype = struct.unpack("<II", f.read(8))
        assert btype == 0x004E4942, "Expected BIN chunk"

    tris = 0
    vmin = np.array([1e9, 1e9, 1e9])
    vmax = np.array([-1e9, -1e9, -1e9])
    for mesh in gltf.get("meshes", []):
        for prim in mesh.get("primitives", []):
            idx_acc = gltf["accessors"][prim["indices"]]
            tris += idx_acc["count"] // 3
            pos_acc = gltf["accessors"][prim["attributes"]["POSITION"]]
            vmin = np.minimum(vmin, np.array(pos_acc["min"]))
            vmax = np.maximum(vmax, np.array(pos_acc["max"]))

    return {
        "path": path,
        "tris": tris,
        "bytes": size_bytes,
        "materials": len(gltf.get("materials", [])),
        "textures": len(gltf.get("textures", [])),
        "bbox_min": [round(float(v), 2) for v in vmin],
        "bbox_max": [round(float(v), 2) for v in vmax],
        "dims": [round(float(v), 2) for v in (vmax - vmin)],
    }


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    print("Generating sunlit Harare PBR material library...")
    mat_lib = make_material_library(size=512)
    custom_mats = make_custom_materials(size=512)

    print("Building 1/2: Reference-locked Walkable RGM Airport Control Tower...")
    t_tris, t_bytes, t_tex = build_rgm_airport_control_tower(mat_lib, custom_mats)
    print(f"  Exported {TOWER_GLB}: {t_tris:,} tris, {t_bytes / 1024:.1f} KB, {t_tex} textures")

    print("Building 2/2: Sunlit 1:1 Airport Road Welcome Gateway Arch...")
    a_tris, a_bytes, a_tex = build_airport_road_welcome_arch(mat_lib, custom_mats)
    print(f"  Exported {ARCH_GLB}: {a_tris:,} tris, {a_bytes / 1024:.1f} KB, {a_tex} textures")

    print("\nVerifying exported GLBs:")
    for glb in (TOWER_GLB, ARCH_GLB):
        info = verify_glb(glb)
        print(
            f"  [PASS] {os.path.basename(glb)} | "
            f"tris={info['tris']:,} | mats={info['materials']} | tex={info['textures']} | "
            f"size={info['bytes'] / (1024*1024):.2f} MB | "
            f"dims={info['dims']} m (minY={info['bbox_min'][1]})"
        )


if __name__ == "__main__":
    main()
