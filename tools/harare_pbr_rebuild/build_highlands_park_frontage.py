#!/usr/bin/env python3
"""
PR #44 Fix — Highland Park Shopping Centre (Harare) Phase 1 / Phase 2
Contemporary Retail Frontage PBR GLB Builder

Explicitly represents:
  Highland Park Shopping Centre (Phase 1 / Phase 2), Corner ED Mnangagwa
  (Enterprise) Road & Arcturus Road, Highlands, Harare, Zimbabwe —
  specifically the Pick n Pay / Cafe Nush / Enterprise Rd contemporary
  double-height retail frontage block.

Target dimensions: ~32 m (W) x 16 m (D) x 8.5 m (H) (strict 1:1 meters).
Output: Pure-core glTF 2.0 (extensionsRequired: [], extensionsUsed: []),
ACES Filmic calibrated PBR textures, walkable open entrances, zero static
vehicles.
"""

import io
import json
import math
import os
import struct
import sys
import numpy as np
from PIL import Image, ImageDraw, ImageFont

STAGING_DIR = "/working_dir/c_3751b31ea6c1fd78/rebuild_staging"
if STAGING_DIR not in sys.path:
    sys.path.insert(0, STAGING_DIR)

from harare_pbr_kit import ArchitecturalBuilder, height_to_normal, png_bytes

FONT_PATHS = [
    "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf",
    "/usr/share/fonts/truetype/dejavu/DejaVuSans-Bold.ttf",
    "/usr/share/texmf/fonts/opentype/public/tex-gyre/texgyreheros-bold.otf",
]


def _load_font(size: int):
    for fp in FONT_PATHS:
        if os.path.exists(fp):
            try:
                return ImageFont.truetype(fp, size)
            except Exception:
                pass
    return ImageFont.load_default()


def _pack_pbr(albedo: np.ndarray, height: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.2):
    h_px, w_px = height.shape
    alb_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(height, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full((h_px, w_px), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(alb_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_highland_park_materials(size: int = 512):
    """ACES-calibrated contemporary Harare retail PBR materials."""
    rng = np.random.default_rng(4401)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Textured Light-Grey / Harare Sandstone Ashlar Cladding (feature piers & planters)
    rows, cols = 8, 4
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    joint = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.026, (rows, cols))[ri % rows, ci % cols]
    grain = rng.normal(0.0, 0.018, (size, size)) + 0.014 * np.sin(x * 0.06 + y * 0.03)
    base_s = np.where(joint, 0.38, 0.62 + bvar + grain)
    alb = np.stack([base_s * 1.02, base_s * 1.00, base_s * 0.95], axis=-1)
    h = np.where(joint, 0.22, 0.78 + grain * 1.8 + bvar * 0.4)
    mats["harare_sandstone"] = _pack_pbr(alb, h, np.where(joint, 0.94, np.clip(0.84 + grain, 0.72, 0.94)), np.zeros((size, size)), 2.8)

    # 2. Dark Charcoal-Anodized Aluminum / Structural Steel (mullions, columns, frames)
    br = rng.normal(0.0, 0.008, (size, 1)) + rng.normal(0.0, 0.005, (size, size))
    alb = np.stack([0.13 + br, 0.14 + br, 0.155 + br], axis=-1)
    mats["charcoal_metal"] = _pack_pbr(alb, 0.5 + br * 1.5, np.clip(0.32 + br, 0.22, 0.44), np.full((size, size), 0.84), 1.3)

    # 3. Clean Dark-Grey Standing-Seam Parapet & Canopy Fascia Cladding
    seam_period = 64
    seam = (x % seam_period) < 4
    seam_hi = ((x % seam_period) >= 4) & ((x % seam_period) < 7)
    pan_var = rng.normal(0.0, 0.008, (size, size))
    sb = np.where(seam, 0.11, np.where(seam_hi, 0.22, 0.165 + pan_var))
    alb = np.stack([sb * 0.98, sb * 1.00, sb * 1.04], axis=-1)
    h = np.where(seam, 0.92, np.where(seam_hi, 0.68, 0.45 + pan_var * 1.2))
    mats["charcoal_standing_seam"] = _pack_pbr(alb, h, np.where(seam, 0.30, 0.40 + pan_var), np.full((size, size), 0.76), 2.4)

    # 4. Recessed Smoked Architectural Glazing (curtain-wall glass with subtle reflection & warm interior depth)
    px = (x % 128) < 3
    py = (y % 128) < 3
    frame = px | py
    sky_grad = 0.11 * (1.0 - (y % 256) / 256.0)
    warm_int = 0.045 * (0.5 + 0.5 * np.sin(x * 0.045)) * ((y % 256) / 256.0)
    r = np.where(frame, 0.12, 0.065 + sky_grad * 0.32 + warm_int * 1.1)
    g = np.where(frame, 0.13, 0.095 + sky_grad * 0.42 + warm_int * 0.85)
    b = np.where(frame, 0.145, 0.125 + sky_grad * 0.54 + warm_int * 0.45)
    alb = np.stack([r, g, b], axis=-1)
    h = np.where(frame, 0.88, 0.46)
    rough = np.where(frame, 0.34, 0.07)
    metal = np.where(frame, 0.84, 0.24)
    mats["smoked_glass"] = _pack_pbr(alb, h, rough, metal, 1.8)

    # 5. Warm Slatted Timber Soffit & Architectural Wood (Mukwa / Cedar linear slats)
    slat_gap = (y % 32) < 4
    slat_idx = (y // 32) % 16
    svar = rng.normal(0.0, 0.028, (16,))[slat_idx]
    wgrain = 0.024 * np.sin(x * 0.07 + rng.normal(0.0, 0.014, (size, size)))
    alb = np.stack([
        np.where(slat_gap, 0.16, 0.66 + svar + wgrain),
        np.where(slat_gap, 0.11, 0.46 + svar * 0.75 + wgrain * 0.7),
        np.where(slat_gap, 0.06, 0.26 + svar * 0.55 + wgrain * 0.45),
    ], axis=-1)
    h = np.where(slat_gap, 0.12, 0.82 + wgrain * 1.5)
    mats["slatted_timber"] = _pack_pbr(alb, h, np.where(slat_gap, 0.95, 0.56), np.zeros((size, size)), 2.8)

    # 6. Wide Paved Pedestrian Deck / Apron (Contemporary light-grey/warm granite paving)
    pm = (x % 64 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.020, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    gr = rng.normal(0.0, 0.014, (size, size))
    pb = np.where(pm, 0.30, 0.52 + pv + gr)
    alb = np.stack([pb * 1.01, pb * 1.00, pb * 0.97], axis=-1)
    mats["promenade_paving"] = _pack_pbr(alb, np.where(pm, 0.25, 0.80 + gr), np.where(pm, 0.94, 0.80), np.zeros((size, size)), 2.2)

    # 7. Interior Porcelain Retail Floor Tile
    tm = (x % 64 < 2) | (y % 64 < 2)
    tv = rng.normal(0.0, 0.012, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    tb = np.where(tm, 0.44, 0.64 + tv)
    alb = np.stack([tb * 1.01, tb * 0.99, tb * 0.95], axis=-1)
    mats["interior_tile"] = _pack_pbr(alb, np.where(tm, 0.35, 0.84), np.where(tm, 0.85, 0.34), np.zeros((size, size)), 1.5)

    # 8. Clean Warm-White Contemporary Interior Plaster / Soffit Trim
    n_int = rng.normal(0.0, 0.008, (size, size))
    alb = np.stack([0.74 + n_int, 0.72 + n_int, 0.68 + n_int], axis=-1)
    mats["interior_plaster"] = _pack_pbr(alb, 0.60 + n_int * 1.2, np.full((size, size), 0.82), np.zeros((size, size)), 1.1)

    # 9. Natural Subtropical Courtyard Foliage (planters & accent trees)
    leaf = rng.normal(0.0, 0.045, (size, size)) + 0.03 * np.sin(x * 0.16) * np.cos(y * 0.16)
    alb = np.stack([0.11 + leaf * 0.35, 0.28 + leaf * 0.80, 0.10 + leaf * 0.30], axis=-1)
    mats["lush_foliage"] = _pack_pbr(alb, 0.50 + leaf * 2.5, np.full((size, size), 0.84), np.zeros((size, size)), 2.4)

    # 10. Warm Recessed Architectural LED Downlight Diffuser
    alb = np.stack([np.full((size, size), 0.96), np.full((size, size), 0.86), np.full((size, size), 0.66)], axis=-1)
    mats["warm_light"] = _pack_pbr(alb, np.full((size, size), 0.5), np.full((size, size), 0.18), np.full((size, size), 0.02), 0.5)

    return mats


def make_fascia_sign(
    title: str,
    subtitle: str = "",
    bg_rgb=(32, 35, 40),
    fg_rgb=(242, 240, 234),
    sub_rgb=(196, 178, 134),
    accent_rgb=(196, 164, 96),
    w: int = 1024,
    h: int = 256,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    # Clean contemporary top & bottom thin architectural trim lines
    draw.rectangle([20, 18, w - 21, 24], fill=accent_rgb)
    draw.rectangle([20, h - 25, w - 21, h - 19], fill=accent_rgb)
    f_title = _load_font(86 if len(title) <= 14 else 68)
    f_sub = _load_font(30)
    tb = draw.textbbox((0, 0), title, font=f_title)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]
    tx = (w - tw) // 2
    ty = (h - th) // 2 - (22 if subtitle else 6)
    draw.text((tx, ty), title, fill=fg_rgb, font=f_title)
    if subtitle:
        sb = draw.textbbox((0, 0), subtitle, font=f_sub)
        sw = sb[2] - sb[0]
        draw.text(((w - sw) // 2, ty + th + 18), subtitle, fill=sub_rgb, font=f_sub)
    arr = np.array(img, dtype=np.uint8)
    luma = arr.mean(axis=-1).astype(np.float32) / 255.0
    nrm = height_to_normal(0.5 + 0.25 * luma, 1.5)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 76, np.uint8), np.full((h, w), 95, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


class HighlandParkBuilder(ArchitecturalBuilder):
    """Pure-core glTF 2.0 architectural builder with emissive light support and outward-facing helpers."""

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

    def add_ellipsoid_out(self, mat, cx, cy, cz, rx, ry, rz, rings=5, segs=8, uv_scale=0.45):
        for r in range(rings):
            phi0 = -math.pi * 0.5 + math.pi * r / rings
            phi1 = -math.pi * 0.5 + math.pi * (r + 1) / rings
            y0_e, c0 = cy + ry * math.sin(phi0), math.cos(phi0)
            y1_e, c1 = cy + ry * math.sin(phi1), math.cos(phi1)
            for s in range(segs):
                a0 = 2.0 * math.pi * s / segs
                a1 = 2.0 * math.pi * (s + 1) / segs
                p00 = (cx + rx * c0 * math.cos(a0), y0_e, cz + rz * c0 * math.sin(a0))
                p10 = (cx + rx * c0 * math.cos(a1), y0_e, cz + rz * c0 * math.sin(a1))
                p11 = (cx + rx * c1 * math.cos(a1), y1_e, cz + rz * c1 * math.sin(a1))
                p01 = (cx + rx * c1 * math.cos(a0), y1_e, cz + rz * c1 * math.sin(a0))
                if r == 0:
                    self.add_tri(mat, p00, p01, p11, uv_scale)
                elif r == rings - 1:
                    self.add_tri(mat, p00, p01, p10, uv_scale)
                else:
                    self.add_quad(mat, p00, p01, p11, p10, uv_scale)

    def add_stone_planter(self, cx, y0, cz, sx, sy, sz, clusters=4, seed=0):
        # Low Harare sandstone architectural planter box with charcoal coping rim
        self.add_box("harare_sandstone", cx, y0 + sy * 0.5, cz, sx, sy, sz, 0.38)
        self.add_box("charcoal_metal", cx, y0 + sy + 0.03, cz, sx + 0.08, 0.06, sz + 0.08, 0.45)
        # Organic multi-cluster subtropical foliage
        for i in range(clusters):
            t = (i + 0.5) / max(clusters, 1) - 0.5
            ox = t * (sx * 0.72)
            oz = math.sin(seed * 2.1 + i * 1.9) * (sz * 0.14)
            rx = min(0.55, sx / (clusters * 1.45)) * (0.95 + 0.18 * math.cos(seed + i))
            ry = 0.36 + 0.14 * ((i + seed) % 3) * 0.5
            rz = min(0.48, sz * 0.46)
            self.add_ellipsoid_out("lush_foliage", cx + ox, y0 + sy + ry * 0.62, cz + oz, rx, ry, rz, rings=4, segs=8, uv_scale=0.55)
            # Secondary overlapping sub-cluster for natural organic silhouette
            self.add_ellipsoid_out(
                "lush_foliage",
                cx + ox + 0.16 * math.cos(i + seed),
                y0 + sy + ry * 0.92,
                cz + oz + 0.12 * math.sin(i * 1.7 + seed),
                rx * 0.72,
                ry * 0.68,
                rz * 0.72,
                rings=4,
                segs=7,
                uv_scale=0.55,
            )

    def add_courtyard_tree(self, cx, y0, cz, scale=1.0, seed=0):
        # Sleek landscaped courtyard accent tree in low sandstone tree-pit
        self.add_box("harare_sandstone", cx, y0 + 0.22, cz, 1.55, 0.44, 1.55, 0.4)
        self.add_box("charcoal_metal", cx, y0 + 0.46, cz, 1.62, 0.05, 1.62, 0.4)
        self.add_cylinder("slatted_timber", cx, y0 + 0.35, cz, 0.14 * scale, 0.09 * scale, 2.55 * scale, 10)
        for bx, bz in ((0.35, 0.25), (-0.32, 0.22), (0.05, -0.34)):
            self.add_cylinder("slatted_timber", cx + bx * scale, y0 + 2.4 * scale, cz + bz * scale, 0.07 * scale, 0.04 * scale, 0.95 * scale, 7)
        clusters = [
            (0.0, 3.65, 0.0, 1.45, 0.92, 1.40),
            (-0.85, 3.30, 0.55, 1.05, 0.72, 1.00),
            (0.90, 3.35, -0.45, 1.10, 0.75, 1.02),
            (0.45, 3.45, 0.82, 0.95, 0.68, 0.92),
            (-0.65, 3.50, -0.75, 1.00, 0.70, 0.95),
            (0.10, 4.25, -0.05, 1.05, 0.65, 1.00),
        ]
        ang = seed * 0.85
        ca, sa = math.cos(ang), math.sin(ang)
        for ox, oy, oz, rx, ry, rz in clusters:
            rx_o = ox * ca - oz * sa
            rz_o = ox * sa + oz * ca
            self.add_ellipsoid_out(
                "lush_foliage",
                cx + rx_o * scale,
                y0 + oy * scale,
                cz + rz_o * scale,
                rx * scale,
                ry * scale,
                rz * scale,
                rings=4,
                segs=8,
                uv_scale=0.5,
            )

    def add_modern_dining_set(self, cx, y0, cz):
        # Contemporary Cafe Nush dark-steel pedestal + warm timber tabletop + 4 sleek chairs
        self.add_box("charcoal_metal", cx, y0 + 0.03, cz, 0.54, 0.06, 0.54, 0.5)
        self.add_cylinder("charcoal_metal", cx, y0 + 0.06, cz, 0.055, 0.05, 0.68, 10)
        self.add_box("slatted_timber", cx, y0 + 0.76, cz, 1.05, 0.06, 1.05, 0.5)
        for dx, dz in ((-0.74, 0.0), (0.74, 0.0), (0.0, -0.74), (0.0, 0.74)):
            self.add_box("slatted_timber", cx + dx, y0 + 0.46, cz + dz, 0.44, 0.05, 0.44, 0.5)
            # Chair legs
            for lx in (-0.18, 0.18):
                for lz in (-0.18, 0.18):
                    self.add_box("charcoal_metal", cx + dx + lx, y0 + 0.23, cz + dz + lz, 0.035, 0.46, 0.035, 0.5)
            # Backrest facing outward from table
            bx = cx + dx + (0.20 if dx > 0 else (-0.20 if dx < 0 else 0.0))
            bz = cz + dz + (0.20 if dz > 0 else (-0.20 if dz < 0 else 0.0))
            if abs(dx) > 0:
                self.add_box("charcoal_metal", bx, y0 + 0.68, bz, 0.04, 0.42, 0.44, 0.5)
            else:
                self.add_box("charcoal_metal", bx, y0 + 0.68, bz, 0.44, 0.42, 0.04, 0.5)

    def add_modern_bench(self, cx, y0, cz):
        self.add_box("slatted_timber", cx, y0 + 0.46, cz, 2.20, 0.09, 0.58, 0.5)
        for ox in (-0.85, 0.85):
            self.add_box("charcoal_metal", cx + ox, y0 + 0.22, cz, 0.09, 0.44, 0.54, 0.5)

    def add_bollard_light(self, cx, y0, cz, height=0.88):
        self.add_cylinder("charcoal_metal", cx, y0, cz, 0.09, 0.085, height - 0.16, 10)
        self.add_cylinder("warm_light", cx, y0 + height - 0.16, cz, 0.082, 0.082, 0.11, 10)
        self.add_cylinder("charcoal_metal", cx, y0 + height - 0.05, cz, 0.09, 0.085, 0.05, 10)

    def add_curtain_wall_bay(self, x0, x1, z_glass, y_bot, y_top, cols=4, rows=3, mullion_d=0.14):
        """Recessed smoked glass curtain-wall bay with dark charcoal-anodized aluminum mullions."""
        w = x1 - x0
        h = y_top - y_bot
        cx = 0.5 * (x0 + x1)
        cy = 0.5 * (y_bot + y_top)
        # Recessed smoked glass plane
        self.add_box("smoked_glass", cx, cy, z_glass, w - 0.04, h - 0.04, 0.06, 0.28)
        # Perimeter charcoal aluminum frame projecting forward of glass
        z_m = z_glass + mullion_d * 0.45
        self.add_box("charcoal_metal", cx, y_bot + 0.06, z_m, w, 0.12, mullion_d, 0.4)
        self.add_box("charcoal_metal", cx, y_top - 0.06, z_m, w, 0.12, mullion_d, 0.4)
        for i in range(cols + 1):
            mx = x0 + (w * i) / cols
            mw = 0.10 if i in (0, cols) else 0.075
            self.add_box("charcoal_metal", mx, cy, z_m, mw, h, mullion_d, 0.4)
        for j in range(1, rows):
            my = y_bot + (h * j) / rows
            self.add_box("charcoal_metal", cx, my, z_m, w, 0.08, mullion_d * 0.9, 0.4)

    def export_glb(self, out_path: str, scene_name: str, mat_lib: dict):
        """Pure-core glTF 2.0 exporter with warm_light emissiveFactor (zero extensions)."""
        os.makedirs(os.path.dirname(out_path), exist_ok=True)
        bin_chunks = bytearray()
        buffer_views, accessors, images, glb_textures, materials = [], [], [], [], []

        def append_bytes(raw: bytes, target=None):
            while len(bin_chunks) % 4 != 0:
                bin_chunks.append(0)
            off = len(bin_chunks)
            bin_chunks.extend(raw)
            bv = {"buffer": 0, "byteOffset": off, "byteLength": len(raw)}
            if target is not None:
                bv["target"] = target
            buffer_views.append(bv)
            return len(buffer_views) - 1

        mat_map = {}
        for mname in self.buckets.keys():
            alb_p, nrm_p, mr_p = self.custom_mats[mname] if mname in self.custom_mats else mat_lib[mname]
            tids = []
            for raw_png in (alb_p, nrm_p, mr_p):
                bvi = append_bytes(raw_png)
                ii = len(images)
                images.append({"bufferView": bvi, "mimeType": "image/png"})
                ti = len(glb_textures)
                glb_textures.append({"sampler": 0, "source": ii})
                tids.append(ti)
            mat_map[mname] = len(materials)
            mat_def = {
                "name": f"mat_{mname}",
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": tids[0]},
                    "metallicRoughnessTexture": {"index": tids[2]},
                    "metallicFactor": 1.0,
                    "roughnessFactor": 1.0,
                },
                "normalTexture": {"index": tids[1], "scale": 1.0},
                "doubleSided": "glass" in mname or "foliage" in mname,
            }
            if mname == "warm_light":
                mat_def["emissiveFactor"] = [0.95, 0.78, 0.48]
            materials.append(mat_def)

        primitives = []
        total_tris = 0
        for mname, (pos_l, nrm_l, uv_l, idx_l) in self.buckets.items():
            pos_a = np.asarray(pos_l, dtype=np.float32)
            nrm_a = np.asarray(nrm_l, dtype=np.float32)
            uv_a = np.asarray(uv_l, dtype=np.float32)
            idx_a = np.asarray(idx_l, dtype=np.uint32)
            total_tris += len(idx_a) // 3
            bp = append_bytes(pos_a.tobytes(), 34962)
            bn = append_bytes(nrm_a.tobytes(), 34962)
            bu = append_bytes(uv_a.tobytes(), 34962)
            bi = append_bytes(idx_a.tobytes(), 34963)
            ap = len(accessors)
            accessors.append({
                "bufferView": bp,
                "componentType": 5126,
                "count": len(pos_a),
                "type": "VEC3",
                "min": pos_a.min(axis=0).tolist(),
                "max": pos_a.max(axis=0).tolist(),
            })
            an = len(accessors)
            accessors.append({"bufferView": bn, "componentType": 5126, "count": len(nrm_a), "type": "VEC3"})
            au = len(accessors)
            accessors.append({"bufferView": bu, "componentType": 5126, "count": len(uv_a), "type": "VEC2"})
            ai = len(accessors)
            accessors.append({"bufferView": bi, "componentType": 5125, "count": len(idx_a), "type": "SCALAR"})
            primitives.append({
                "attributes": {"POSITION": ap, "NORMAL": an, "TEXCOORD_0": au},
                "indices": ai,
                "material": mat_map[mname],
            })

        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        gltf = {
            "asset": {"version": "2.0", "generator": "NoWayHome Highland Park Phase 1/2 PBR Builder"},
            "scene": 0,
            "scenes": [{"name": scene_name, "nodes": [0]}],
            "nodes": [{"name": scene_name, "mesh": 0}],
            "meshes": [{"name": f"{scene_name}_Mesh", "primitives": primitives}],
            "materials": materials,
            "textures": glb_textures,
            "images": images,
            "samplers": [{"magFilter": 9729, "minFilter": 9987, "wrapS": 10497, "wrapT": 10497}],
            "accessors": accessors,
            "bufferViews": buffer_views,
            "buffers": [{"byteLength": len(bin_chunks)}],
        }
        jbytes = json.dumps(gltf, separators=(",", ":")).encode("utf-8")
        while len(jbytes) % 4 != 0:
            jbytes += b" "
        total_len = 12 + 8 + len(jbytes) + 8 + len(bin_chunks)
        with open(out_path, "wb") as f:
            f.write(struct.pack("<III", 0x46546C67, 2, total_len))
            f.write(struct.pack("<II", len(jbytes), 0x4E4F534A))
            f.write(jbytes)
            f.write(struct.pack("<II", len(bin_chunks), 0x004E4942))
            f.write(bin_chunks)
        return total_tris, os.path.getsize(out_path), len(glb_textures)


def build_highland_park_frontage(out_path: str):
    """Build Highland Park Shopping Centre (Harare) Phase 1 / Phase 2
    contemporary double-height retail frontage (~32 m x 16 m x 8.5 m)."""
    mats = make_highland_park_materials(512)
    b = HighlandParkBuilder()
    for k, v in mats.items():
        b.register_custom_material(k, v)

    # Contemporary crisp fascia signage bands
    b.register_custom_material(
        "sign_main_parapet",
        make_fascia_sign("HIGHLANDS PARK", "ED MNANGAGWA RD  •  HARARE", bg_rgb=(28, 31, 36), fg_rgb=(246, 244, 238), sub_rgb=(204, 184, 132), accent_rgb=(198, 166, 98)),
    )
    b.register_custom_material(
        "sign_pnp",
        make_fascia_sign("PICK n PAY", "FRESH MARKET  •  COURT", bg_rgb=(26, 30, 38), fg_rgb=(245, 247, 250), sub_rgb=(162, 198, 232), accent_rgb=(74, 134, 196)),
    )
    b.register_custom_material(
        "sign_nush",
        make_fascia_sign("CAFE NUSH", "TERRACE  •  ROASTERY  •  DINING", bg_rgb=(30, 28, 26), fg_rgb=(244, 234, 210), sub_rgb=(208, 178, 122), accent_rgb=(196, 152, 84)),
    )
    b.register_custom_material(
        "sign_canopy_center",
        make_fascia_sign("HIGHLANDS PARK", "SHOPPING CENTRE", bg_rgb=(30, 33, 38), fg_rgb=(248, 246, 240), sub_rgb=(210, 190, 138), accent_rgb=(202, 170, 100)),
    )

    # =========================================================================
    # 1. WIDE PAVED PEDESTRIAN DECK / APRON WITH STEPPED CURB
    #    Footprint: X in [-16.6, +16.6] (33.2 m), Z in [-7.8, +8.4] (16.2 m)
    # =========================================================================
    # Lower stepped curb apron (Y = 0.00 to 0.08 m)
    b.add_box("harare_sandstone", 0.0, 0.04, 0.3, 33.2, 0.08, 16.2, 0.25)
    # Main wide paved pedestrian deck (Y = 0.08 to 0.18 m), stepped inward on +Z front edge
    b.add_box("promenade_paving", 0.0, 0.13, 0.05, 32.6, 0.10, 15.5, 0.24)
    # Subtle dark charcoal tactile curb trim strip along the front step
    b.add_box("charcoal_metal", 0.0, 0.185, 7.76, 32.6, 0.015, 0.14, 0.4)
    # Raised interior porcelain retail floor slab (Y = 0.18 to 0.26 m)
    y0 = 0.26
    b.add_box("interior_tile", 0.0, 0.22, -3.0, 31.6, 0.08, 9.2, 0.30)

    # =========================================================================
    # 2. TEXTURED LIGHT-GREY / HARARE SANDSTONE ARCHITECTURAL FEATURE PIERS
    #    Framing the Main Entrance Court (X = +/-5.2) & Anchoring Corners (X = +/-15.4)
    # =========================================================================
    # Two bold monolithic sandstone piers framing the central entrance court
    for sx in (-1.0, 1.0):
        px = sx * 5.20
        b.add_box("harare_sandstone", px, 4.30, 1.45, 1.50, 8.24, 1.15, 0.32)
        # Charcoal vertical reveal trim on inner & outer faces
        b.add_box("charcoal_metal", px - sx * 0.78, 4.30, 1.45, 0.08, 8.24, 1.18, 0.4)
        b.add_box("charcoal_metal", px + sx * 0.78, 4.30, 1.45, 0.08, 8.24, 1.18, 0.4)
        # Crisp sandstone cap coping
        b.add_box("charcoal_metal", px, 8.46, 1.45, 1.62, 0.10, 1.26, 0.4)

    # Flanking end architectural sandstone piers at West & East corners (X = +/-15.4)
    for sx in (-1.0, 1.0):
        px = sx * 15.45
        b.add_box("harare_sandstone", px, 4.20, 1.35, 1.30, 8.04, 1.10, 0.32)
        b.add_box("charcoal_metal", px, 8.28, 1.35, 1.40, 0.10, 1.20, 0.4)

    # Mid-wing sandstone pilasters (X = +/-10.4) for authentic rhythmic retail bays
    for sx in (-1.0, 1.0):
        px = sx * 10.40
        b.add_box("harare_sandstone", px, 3.85, 1.45, 0.72, 7.34, 0.78, 0.34)

    # =========================================================================
    # 3. BROAD DOUBLE-HEIGHT GLAZED RETAIL FRONTAGE (Z = +1.35, Y = 0.26..7.35 m)
    #    Dark charcoal-anodized aluminum curtain-wall mullions + recessed smoked glass
    #    Walkable open doorways into Pick n Pay (West), Main Court (Center), Cafe Nush (East)
    # =========================================================================
    # --- Central Main Entrance Court (X in [-4.45, +4.45]) ---
    # Open 4.5m wide central mall doorway (X in [-2.25, +2.25], Y = 0.26..3.60)
    # Flanking smoked glass sidelights
    b.add_curtain_wall_bay(-4.45, -2.25, 1.18, y0, 3.60, cols=2, rows=2)
    b.add_curtain_wall_bay(2.25, 4.45, 1.18, y0, 3.60, cols=2, rows=2)
    # Doorway charcoal portal frame + recessed overhead transom
    b.add_box("charcoal_metal", -2.25, 1.93, 1.25, 0.14, 3.34, 0.24, 0.4)
    b.add_box("charcoal_metal", 2.25, 1.93, 1.25, 0.14, 3.34, 0.24, 0.4)
    b.add_box("charcoal_metal", 0.0, 3.62, 1.25, 8.90, 0.16, 0.28, 0.4)
    # Double-height smoked glass clerestory curtain-wall above central court (Y = 3.70..7.35)
    b.add_curtain_wall_bay(-4.45, 4.45, 1.22, 3.70, 7.35, cols=6, rows=2)

    # --- West Wing: Pick n Pay Court (X in [-14.80, -5.95]) ---
    # Outer West bay (X in [-14.80, -10.76]): Full double-height recessed smoked glass storefront
    b.add_curtain_wall_bay(-14.80, -10.76, 1.22, y0, 4.55, cols=3, rows=2)
    b.add_curtain_wall_bay(-14.80, -10.76, 1.22, 4.65, 7.30, cols=3, rows=2)
    # Inner West bay (X in [-10.04, -5.95]): 2.8m OPEN Pick n Pay doorway + sidelights + upper glazing
    b.add_curtain_wall_bay(-10.04, -9.40, 1.22, y0, 3.35, cols=1, rows=2)
    b.add_curtain_wall_bay(-6.60, -5.95, 1.22, y0, 3.35, cols=1, rows=2)
    b.add_box("charcoal_metal", -9.40, 1.80, 1.26, 0.12, 3.10, 0.22, 0.4)
    b.add_box("charcoal_metal", -6.60, 1.80, 1.26, 0.12, 3.10, 0.22, 0.4)
    b.add_box("charcoal_metal", -8.00, 3.38, 1.26, 4.10, 0.14, 0.24, 0.4)
    b.add_curtain_wall_bay(-10.04, -5.95, 1.22, 3.45, 4.55, cols=3, rows=1)
    b.add_curtain_wall_bay(-10.04, -5.95, 1.22, 4.65, 7.30, cols=3, rows=2)

    # --- East Wing: Cafe Nush / Design Quarter (X in [+5.95, +14.80]) ---
    # Inner East bay (X in [+5.95, +10.04]): 2.8m OPEN Cafe Nush folding-door terrace entrance + upper glazing
    b.add_curtain_wall_bay(5.95, 6.60, 1.22, y0, 3.35, cols=1, rows=2)
    b.add_curtain_wall_bay(9.40, 10.04, 1.22, y0, 3.35, cols=1, rows=2)
    b.add_box("charcoal_metal", 6.60, 1.80, 1.26, 0.12, 3.10, 0.22, 0.4)
    b.add_box("charcoal_metal", 9.40, 1.80, 1.26, 0.12, 3.10, 0.22, 0.4)
    b.add_box("charcoal_metal", 8.00, 3.38, 1.26, 4.10, 0.14, 0.24, 0.4)
    b.add_curtain_wall_bay(5.95, 10.04, 1.22, 3.45, 4.55, cols=3, rows=1)
    b.add_curtain_wall_bay(5.95, 10.04, 1.22, 4.65, 7.30, cols=3, rows=2)
    # Outer East bay (X in [+10.76, +14.80]): Full double-height recessed smoked glass storefront
    b.add_curtain_wall_bay(10.76, 14.80, 1.22, y0, 4.55, cols=3, rows=2)
    b.add_curtain_wall_bay(10.76, 14.80, 1.22, 4.65, 7.30, cols=3, rows=2)

    # Subtle vertical architectural timber sun-louvre accents on upper wings (between Y = 5.35..7.25)
    for sx in (-1.0, 1.0):
        for fi in range(7):
            fx = sx * (11.2 + fi * 0.54)
            b.add_box("slatted_timber", fx, 6.30, 1.48, 0.08, 1.85, 0.28, 0.5)

    # =========================================================================
    # 4. CLEAN DARK-GREY STANDING-SEAM / PARAPET FASCIA & ROOF VOLUME
    #    Roofline reaches Y = 8.45 m (~8.5 m total height)
    # =========================================================================
    # Main structural roof deck (Y = 7.30..7.55)
    b.add_box("interior_plaster", 0.0, 7.36, -3.1, 31.8, 0.16, 9.2, 0.25)
    b.add_box("charcoal_standing_seam", 0.0, 7.50, -3.1, 32.0, 0.14, 9.4, 0.22)

    # Full-width dark-grey standing-seam upper parapet fascia (Y = 7.30..8.30 on wings, 7.30..8.50 center)
    # West & East parapet wings
    for sx in (-1.0, 1.0):
        b.add_box("charcoal_standing_seam", sx * 10.7, 7.80, 1.55, 10.4, 1.00, 0.34, 0.24)
        b.add_box("charcoal_metal", sx * 10.7, 8.34, 1.55, 10.6, 0.10, 0.42, 0.4)
    # Raised central signature parapet fascia block (X in [-5.8, +5.8], Y = 7.25..8.50)
    b.add_box("charcoal_standing_seam", 0.0, 7.88, 1.62, 11.6, 1.25, 0.38, 0.24)
    b.add_box("charcoal_metal", 0.0, 8.53, 1.62, 11.8, 0.08, 0.46, 0.4)

    # Side & Rear standing-seam parapet walls + solid modern architectural shell
    # Rear wall (Z = -7.5)
    b.add_box("harare_sandstone", 0.0, 3.80, -7.50, 31.8, 7.10, 0.34, 0.26)
    b.add_box("charcoal_standing_seam", 0.0, 7.80, -7.50, 32.0, 1.00, 0.36, 0.24)
    # Rear architectural vertical pilasters & service louvers
    for rx in (-14.8, -9.8, -4.8, 0.0, 4.8, 9.8, 14.8):
        b.add_box("charcoal_metal", rx, 3.80, -7.68, 0.28, 7.10, 0.14, 0.4)
    # West & East side walls (X = +/-15.85) with glazed front return bays + sandstone + standing-seam parapet
    for sx in (-1.0, 1.0):
        wx = sx * 15.85
        # Solid rear half of side elevation in sandstone
        b.add_box("harare_sandstone", wx, 3.80, -4.30, 0.34, 7.10, 6.40, 0.28)
        # Front return glazed showcase bay (Z in [-1.1, +0.9])
        b.add_box("smoked_glass", wx, 3.80, -0.10, 0.08, 7.00, 2.00, 0.30)
        b.add_box("charcoal_metal", wx + sx * 0.08, 3.80, -1.10, 0.14, 7.05, 0.12, 0.4)
        b.add_box("charcoal_metal", wx + sx * 0.08, 3.80, 0.90, 0.14, 7.05, 0.12, 0.4)
        b.add_box("charcoal_metal", wx + sx * 0.08, 4.65, -0.10, 0.14, 0.14, 2.10, 0.4)
        # Side parapet fascia
        b.add_box("charcoal_standing_seam", wx, 7.80, -3.00, 0.36, 1.00, 9.20, 0.24)
        b.add_box("charcoal_metal", wx, 8.34, -3.00, 0.44, 0.10, 9.30, 0.4)

    # Rooftop mechanical screens (concealed behind parapet for clean 3/4 overview)
    for mx in (-8.5, 8.5):
        b.add_box("charcoal_standing_seam", mx, 7.85, -3.8, 4.4, 0.65, 2.6, 0.35)

    # =========================================================================
    # 5. SIGNATURE BOLD CANTILEVERED STEEL-AND-TIMBER CANOPY
    #    Full pedestrian frontage (X in [-16.2, +16.2], Z in [+1.45, +5.55])
    #    Sleek dark charcoal steel portal columns + warm slatted timber soffits
    #    + clean dark-grey parapet fascia + recessed warm LED downlights
    # =========================================================================
    canopy_y_bot = 4.62
    canopy_y_top = 5.26
    canopy_z0 = 1.40
    canopy_z1 = 5.55
    canopy_zc = 0.5 * (canopy_z0 + canopy_z1)
    canopy_d = canopy_z1 - canopy_z0

    # Top dark-grey standing-seam canopy roof deck
    b.add_box("charcoal_standing_seam", 0.0, canopy_y_top - 0.12, canopy_zc, 32.4, 0.24, canopy_d, 0.24)
    # Crisp dark-grey cantilevered canopy fascia band along front & sides
    b.add_box("charcoal_standing_seam", 0.0, 4.94, canopy_z1 + 0.06, 32.6, 0.64, 0.14, 0.26)
    b.add_box("charcoal_metal", 0.0, 5.28, canopy_z1 + 0.07, 32.7, 0.07, 0.18, 0.4)
    b.add_box("charcoal_metal", 0.0, 4.61, canopy_z1 + 0.07, 32.7, 0.06, 0.18, 0.4)
    for sx in (-1.0, 1.0):
        b.add_box("charcoal_standing_seam", sx * 16.24, 4.94, canopy_zc, 0.16, 0.64, canopy_d + 0.20, 0.26)

    # Warm slatted timber soffit spanning the entire underside of the canopy + visible warm timber reveal lip!
    b.add_box("slatted_timber", 0.0, canopy_y_bot + 0.04, canopy_zc, 32.2, 0.12, canopy_d - 0.08, 0.36)
    b.add_box("slatted_timber", 0.0, canopy_y_bot - 0.02, canopy_z1 + 0.02, 32.4, 0.08, 0.12, 0.40)
    # Explicit dark steel structural cross-ribs beneath the soffit for architectural depth
    col_xs = [-15.45, -10.40, -5.20, 5.20, 10.40, 15.45]
    for cx_p in col_xs:
        b.add_box("charcoal_metal", cx_p, canopy_y_bot - 0.06, canopy_zc - 0.05, 0.22, 0.18, canopy_d - 0.15, 0.4)
        # Sleek dark charcoal steel portal columns supporting the cantilevered canopy (at Z = +5.15)
        b.add_box("charcoal_metal", cx_p, 2.40, 5.15, 0.24, 4.44, 0.24, 0.45)
        # Column flanges (H-section architectural profile)
        b.add_box("charcoal_metal", cx_p, 2.40, 5.27, 0.28, 4.44, 0.04, 0.45)
        b.add_box("charcoal_metal", cx_p, 2.40, 5.03, 0.28, 4.44, 0.04, 0.45)
        # Stone column base plinth
        b.add_box("harare_sandstone", cx_p, 0.33, 5.15, 0.44, 0.30, 0.44, 0.4)

    # Longitudinal front steel portal header beam tying the columns together
    b.add_box("charcoal_metal", 0.0, canopy_y_bot - 0.08, 5.15, 31.2, 0.20, 0.22, 0.4)

    # Recessed warm LED downlights in a clean architectural grid along the slatted timber soffit
    for lx in (-13.0, -10.4, -7.8, -4.0, -1.4, 1.4, 4.0, 7.8, 10.4, 13.0):
        for lz in (2.55, 4.35):
            b.add_cylinder("charcoal_metal", lx, canopy_y_bot - 0.03, lz, 0.19, 0.19, 0.03, 12)
            b.add_cylinder("warm_light", lx, canopy_y_bot - 0.048, lz, 0.15, 0.15, 0.025, 12)

    # =========================================================================
    # 6. CRISP CONTEMPORARY FASCIA SIGNAGE BANDS
    # =========================================================================
    # Primary HIGHLANDS PARK sign on upper central parapet fascia (natural 5:1 aspect)
    b.add_box("charcoal_metal", 0.0, 7.88, 1.84, 6.4, 1.18, 0.10, 0.4)
    b.add_uv_quad(
        "sign_main_parapet",
        (-3.10, 7.33, 1.91),
        (3.10, 7.33, 1.91),
        (3.10, 8.43, 1.91),
        (-3.10, 8.43, 1.91),
    )
    # Canopy front fascia signage bands mounted cleanly in front of fascia (Z = +5.72)
    # Center canopy: HIGHLANDS PARK
    b.add_box("charcoal_metal", 0.0, 4.94, 5.69, 3.60, 0.56, 0.04, 0.4)
    b.add_uv_quad(
        "sign_canopy_center",
        (-1.74, 4.69, 5.72),
        (1.74, 4.69, 5.72),
        (1.74, 5.19, 5.72),
        (-1.74, 5.19, 5.72),
    )
    # West wing canopy: PICK n PAY
    b.add_box("charcoal_metal", -10.40, 4.94, 5.69, 3.40, 0.56, 0.04, 0.4)
    b.add_uv_quad(
        "sign_pnp",
        (-12.04, 4.69, 5.72),
        (-8.76, 4.69, 5.72),
        (-8.76, 5.19, 5.72),
        (-12.04, 5.19, 5.72),
    )
    # East wing canopy: CAFE NUSH
    b.add_box("charcoal_metal", 10.40, 4.94, 5.69, 3.40, 0.56, 0.04, 0.4)
    b.add_uv_quad(
        "sign_nush",
        (8.76, 4.69, 5.72),
        (12.04, 4.69, 5.72),
        (12.04, 5.19, 5.72),
        (8.76, 5.19, 5.72),
    )

    # =========================================================================
    # 7. WALKABLE INTERIOR RETAIL SPACES (Visible through open doors & glazing!)
    # =========================================================================
    # Interior partition walls separating West (Pick n Pay), Center Lobby, East (Cafe Nush)
    for sx in (-1.0, 1.0):
        # Partition wall with wide 2.8m internal archway
        b.add_box("interior_plaster", sx * 5.20, 3.80, -5.20, 0.24, 7.00, 4.20, 0.3)
        b.add_box("interior_plaster", sx * 5.20, 5.55, -1.00, 0.24, 3.50, 4.20, 0.3)
    # Warm backlit interior ceiling light coves (gives inviting glow through glass in low-light!)
    for ix in (-10.4, 0.0, 10.4):
        b.add_box("warm_light", ix, 7.18, -2.5, 6.2, 0.08, 1.2, 0.4)
        b.add_box("warm_light", ix, 7.18, -5.4, 6.2, 0.08, 1.2, 0.4)
    # Central Lobby: sleek reception / directory island + twin interior planters
    b.add_box("harare_sandstone", 0.0, y0 + 0.50, -3.6, 2.8, 1.00, 0.90, 0.4)
    b.add_box("slatted_timber", 0.0, y0 + 1.04, -3.6, 2.95, 0.08, 1.00, 0.4)
    b.add_stone_planter(-3.2, y0, -4.6, 1.4, 0.50, 0.85, clusters=2, seed=11)
    b.add_stone_planter(3.2, y0, -4.6, 1.4, 0.50, 0.85, clusters=2, seed=12)
    # West Wing (Pick n Pay interior): crisp grocery display gondolas & checkout counter
    for gx in (-13.2, -10.8):
        b.add_box("charcoal_metal", gx, y0 + 0.95, -4.2, 0.65, 1.90, 4.6, 0.4)
        b.add_box("interior_plaster", gx, y0 + 0.95, -4.2, 0.72, 0.08, 4.5, 0.4)
    b.add_box("harare_sandstone", -7.8, y0 + 0.48, -5.4, 3.2, 0.96, 0.80, 0.4)
    # East Wing (Cafe Nush interior): timber coffee bar & espresso counter
    b.add_box("slatted_timber", 11.4, y0 + 0.52, -4.6, 5.2, 1.04, 0.95, 0.45)
    b.add_box("charcoal_metal", 11.4, y0 + 1.07, -4.6, 5.3, 0.06, 1.02, 0.45)
    b.add_modern_dining_set(8.2, y0, -2.2)

    # =========================================================================
    # 8. MODERN OUTDOOR DINING / COURTYARD SEATING, LOW STONE PLANTERS & BOLLARDS
    #    ZERO static vehicles!
    # =========================================================================
    # Cafe Nush covered outdoor terrace dining sets (East canopy zone)
    for dx in (7.4, 10.0, 12.6, 14.6):
        b.add_modern_dining_set(dx, 0.18, 3.45)
    # Sleek architectural benches on West Pick n Pay promenade & central court
    for bx in (-13.0, -7.8):
        b.add_modern_bench(bx, 0.18, 3.60)
    b.add_modern_bench(-3.2, 0.18, 6.25)
    b.add_modern_bench(3.2, 0.18, 6.25)

    # Low Harare sandstone planters with organic multi-cluster foliage along pedestrian apron
    b.add_stone_planter(-12.8, 0.18, 6.85, 3.2, 0.56, 1.05, clusters=4, seed=1)
    b.add_stone_planter(-7.4, 0.18, 6.85, 2.8, 0.56, 1.05, clusters=3, seed=2)
    b.add_stone_planter(7.4, 0.18, 6.85, 2.8, 0.56, 1.05, clusters=3, seed=3)
    b.add_stone_planter(12.8, 0.18, 6.85, 3.2, 0.56, 1.05, clusters=4, seed=4)

    # Flanking landscaped courtyard accent trees at outer apron corners (keeping frontage clear)
    b.add_courtyard_tree(-15.5, 0.18, 6.85, scale=0.95, seed=7)
    b.add_courtyard_tree(15.5, 0.18, 6.85, scale=0.95, seed=13)

    # Architectural pedestrian bollard lights framing the main entrance court & apron
    for bx in (-10.2, -4.6, -2.4, 2.4, 4.6, 10.2):
        b.add_bollard_light(bx, 0.18, 7.35, height=0.86)

    tris, nbytes, ntex = b.export_glb(out_path, "HighlandsParkMallPavilion", mats)
    print(f"[BUILD OK] {out_path} -> {tris:,} tris | {nbytes:,} bytes | {ntex} PBR textures")
    return out_path, tris, nbytes, ntex


if __name__ == "__main__":
    raw_out = sys.argv[1] if len(sys.argv) > 1 else "/tmp/fix_pr44/raw_highlands_park_mall_pavilion.glb"
    build_highland_park_frontage(raw_out)
