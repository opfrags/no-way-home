import io
import json
import math
import os
import struct
import numpy as np
from PIL import Image, ImageDraw

def height_to_normal(height: np.ndarray, strength: float = 2.4) -> np.ndarray:
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    nx, ny, nz = -gx, -gy, np.ones_like(height)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    rgb = np.stack([(nx / ln * 0.5 + 0.5), (ny / ln * 0.5 + 0.5), (nz / ln * 0.5 + 0.5)], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)

def png_bytes(arr: np.ndarray) -> bytes:
    buf = io.BytesIO()
    Image.fromarray(arr).save(buf, format="PNG", optimize=True)
    return buf.getvalue()

def make_material_library(size: int = 512):
    rng = np.random.default_rng(108)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    def pack(albedo, h, rough, metal, strength=2.4):
        albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
        nrm_u8 = height_to_normal(h, strength)
        r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
        m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
        mr_u8 = np.stack([np.full((size, size), 255, np.uint8), r_u8, m_u8], axis=-1)
        return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))

    # 1. Harare Terracotta Brick
    rows, cols = 16, 8
    rh, cw = size // rows, size // cols
    ri = y // rh
    xs = (x + (ri % 2) * (cw // 2)) % size
    ci = xs // cw
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.055, (rows, cols))[ri % rows, ci % cols]
    gr = rng.normal(0.0, 0.025, (size, size))
    grime = 0.06 * (np.sin(x * 0.08) * 0.5 + 0.5) * (y / float(size))
    alb = np.stack([
        np.where(mortar, 0.32, 0.50 + bvar + gr - grime),
        np.where(mortar, 0.29, 0.29 + bvar * 0.65 + gr - grime),
        np.where(mortar, 0.26, 0.17 + bvar * 0.45 + gr - grime),
    ], axis=-1)
    h = np.where(mortar, 0.22, 0.78 + gr * 1.4 + bvar * 0.35)
    mats["terracotta_brick"] = pack(alb, h, np.where(mortar, 0.94, 0.80 + gr), np.zeros((size, size)), 3.0)

    # 2. Board-formed Weathered Concrete
    n1 = rng.normal(0.0, 0.03, (size, size))
    sy = ((y % 128) < 2).astype(np.float32)
    sx = ((x % 128) < 2).astype(np.float32)
    ties = (((y % 128) - 64) ** 2 + ((x % 128) - 64) ** 2) < 9
    base = 0.46 + n1 - 0.07 * sy - 0.05 * sx - 0.14 * ties - 0.07 * (y / float(size)) * (np.sin(x * 0.06) * 0.5 + 0.5)
    alb = np.stack([base * 1.02, base * 0.99, base * 0.93], axis=-1)
    h = 0.70 + n1 * 1.8 - 0.35 * sy - 0.25 * sx - 0.5 * ties
    mats["board_concrete"] = pack(alb, h, np.clip(0.76 + n1 * 1.4, 0.58, 0.94), np.zeros((size, size)), 2.5)

    # 3. Honed Zimbabwean Granite Cladding
    gx_j = (x % 128) < 3
    gy_j = (y % 64) < 3
    joint = gx_j | gy_j
    pvar = rng.normal(0.0, 0.035, (8, 4))[(y // 64) % 8, (x // 128) % 4]
    speck = rng.normal(0.0, 0.022, (size, size))
    gb = np.where(joint, 0.14, 0.28 + pvar + speck)
    alb = np.stack([gb * 0.98, gb * 1.00, gb * 1.04], axis=-1)
    h = np.where(joint, 0.25, 0.80 + speck * 1.2)
    mats["granite_cladding"] = pack(alb, h, np.where(joint, 0.88, 0.36 + speck), np.where(joint, 0.0, 0.08), 2.6)

    # 4. Curtain Wall Blue-Green Reflective Glass
    px = (x % 64) < 3
    py = (y % 128) < 4
    spandrel = (y % 128) > 94
    frame = px | py
    blinds = 0.035 * np.sin(y * 0.55)
    lit = (((x // 64) * 7 + (y // 128) * 13) % 5 == 0).astype(np.float32) * 0.11
    sky = 0.14 * (1.0 - (y % 128) / 128.0)
    r = np.where(frame, 0.09, np.where(spandrel, 0.05, 0.05 + sky * 0.22 + lit * 0.55 + blinds * 0.5))
    g = np.where(frame, 0.10, np.where(spandrel, 0.08, 0.11 + sky * 0.35 + lit * 0.48 + blinds * 0.5))
    b = np.where(frame, 0.11, np.where(spandrel, 0.11, 0.17 + sky * 0.48 + lit * 0.22 + blinds * 0.5))
    alb = np.stack([r, g, b], axis=-1)
    h = np.where(frame, 0.90, np.where(spandrel, 0.62, 0.45 + blinds * 0.2))
    rough = np.where(frame, 0.38, np.where(spandrel, 0.22, 0.08))
    metal = np.where(frame, 0.82, np.where(spandrel, 0.35, 0.28))
    mats["curtain_glass_blue"] = pack(alb, h, rough, metal, 2.0)

    # 5. Curtain Wall Gold-Bronze Reflective Glass (Joina City / CBD)
    r = np.where(frame, 0.10, np.where(spandrel, 0.09, 0.14 + sky * 0.28 + lit * 0.45 + blinds * 0.4))
    g = np.where(frame, 0.10, np.where(spandrel, 0.10, 0.15 + sky * 0.26 + lit * 0.38 + blinds * 0.4))
    b = np.where(frame, 0.09, np.where(spandrel, 0.08, 0.11 + sky * 0.18 + lit * 0.15 + blinds * 0.3))
    alb = np.stack([r, g, b], axis=-1)
    mats["curtain_glass_gold"] = pack(alb, h, rough, metal, 2.0)

    # 6. Dark Anodized Bronze / Structural Steel
    br = rng.normal(0.0, 0.015, (size, 1)) + rng.normal(0.0, 0.008, (size, size))
    alb = np.stack([0.20 + br, 0.17 + br, 0.15 + br], axis=-1)
    mats["dark_bronze_metal"] = pack(alb, 0.5 + br * 2.0, np.clip(0.32 + br, 0.18, 0.48), np.full((size, size), 0.86), 1.4)

    # 7. Brushed Steel / Aluminum
    alb = np.stack([0.66 + br, 0.68 + br, 0.71 + br], axis=-1)
    mats["brushed_steel"] = pack(alb, 0.5 + br * 2.0, np.clip(0.28 + br, 0.16, 0.44), np.full((size, size), 0.90), 1.4)

    # 8. Corrugated Roof Sheeting (weathered galvanized / Harare blue-grey)
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    rust = np.clip(rng.normal(0.0, 0.08, (size, size)) + 0.08 * np.sin(y * 0.04) * np.cos(x * 0.03), 0.0, 0.25)
    alb = np.stack([0.46 + 0.14 * rib + rust * 0.5, 0.49 + 0.14 * rib - rust * 0.1, 0.53 + 0.14 * rib - rust * 0.3], axis=-1)
    mats["corrugated_roof"] = pack(alb, 0.3 + 0.55 * rib, np.clip(0.42 + rust, 0.25, 0.85), np.clip(0.75 - rust * 2.0, 0.1, 0.85), 3.2)

    # 9. Harare Interlocking Paving Stone
    p_m = (x % 32 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.04, (16, 8))[(x // 32) % 16, (y // 64) % 8]
    alb = np.stack([
        np.where(p_m, 0.17, 0.36 + pv + gr),
        np.where(p_m, 0.16, 0.34 + pv + gr),
        np.where(p_m, 0.15, 0.31 + pv + gr),
    ], axis=-1)
    mats["paving_stone"] = pack(alb, np.where(p_m, 0.2, 0.8 + gr), np.where(p_m, 0.95, 0.82), np.zeros((size, size)), 2.8)

    # 10. Fountain Water & Turquoise Mosaic
    wave = 0.04 * np.sin(x * 0.12 + y * 0.09) + 0.03 * np.cos(x * 0.07 - y * 0.14)
    alb = np.stack([0.10 + wave, 0.46 + wave * 1.4, 0.58 + wave * 1.4], axis=-1)
    mats["water_tile"] = pack(alb, 0.5 + wave * 3.0, np.full((size, size), 0.06), np.full((size, size), 0.10), 1.8)

    # 11. Jacaranda Blossom Canopy (Harare purple-violet foliage)
    leaf = rng.normal(0.0, 0.08, (size, size))
    purple = (rng.random((size, size)) > 0.72).astype(np.float32)
    alb = np.stack([
        np.where(purple > 0.5, 0.34 + leaf * 0.6, 0.13 + leaf * 0.4),
        np.where(purple > 0.5, 0.24 + leaf * 0.5, 0.26 + leaf * 0.5),
        np.where(purple > 0.5, 0.46 + leaf * 0.6, 0.11 + leaf * 0.3),
    ], axis=-1)
    mats["jacaranda_canopy"] = pack(alb, 0.5 + leaf * 2.5, np.full((size, size), 0.85), np.zeros((size, size)), 2.5)

    # 12. Dark Asphalt Road / Apron
    asp = rng.normal(0.0, 0.035, (size, size))
    alb = np.stack([0.19 + asp, 0.19 + asp, 0.20 + asp], axis=-1)
    mats["asphalt"] = pack(alb, 0.5 + asp * 3.0, np.clip(0.86 + asp, 0.72, 0.96), np.zeros((size, size)), 2.6)

    # 13. Warm Wood / Park Bench Slats
    plank = (y % 64) < 3
    grain_w = 0.03 * np.sin(x * 0.08 + rng.normal(0.0, 0.02, (size, size)))
    alb = np.stack([
        np.where(plank, 0.18, 0.44 + grain_w),
        np.where(plank, 0.12, 0.28 + grain_w * 0.7),
        np.where(plank, 0.08, 0.16 + grain_w * 0.5),
    ], axis=-1)
    mats["warm_wood"] = pack(alb, np.where(plank, 0.2, 0.75 + grain_w * 2.0), np.full((size, size), 0.68), np.zeros((size, size)), 2.2)

    return mats

def make_sign_material(text: str, bg_rgb=(26, 32, 44), fg_rgb=(242, 206, 110), border_rgb=(210, 175, 90)):
    w, h = 512, 128
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([6, 6, w - 7, h - 7], outline=border_rgb, width=4)
    # Draw crisp scaled text centered
    lines = text.split("\n")
    y_start = (h - len(lines) * 26) // 2
    for idx, line in enumerate(lines):
        tw = len(line) * 6
        tx = max(16, (w - tw) // 2)
        draw.text((tx, y_start + idx * 26), line, fill=fg_rgb)
    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 72, np.uint8), np.full((h, w), 140, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


class ArchitecturalBuilder:
    def __init__(self):
        self.buckets = {}
        self.custom_mats = {}

    def register_custom_material(self, name: str, pbr_tuple):
        self.custom_mats[name] = pbr_tuple

    def _b(self, mat: str):
        if mat not in self.buckets:
            self.buckets[mat] = ([], [], [], [])
        return self.buckets[mat]

    def add_quad(self, mat, p0, p1, p2, p3, uv_scale=0.25, stretch_uv=False):
        pos, norm, uv, idx = self._b(mat)
        v0, v1, v2, v3 = np.array(p0, float), np.array(p1, float), np.array(p2, float), np.array(p3, float)
        e1, e2 = v1 - v0, v3 - v0
        n = np.cross(e1, e2)
        ln = np.linalg.norm(n)
        if ln < 1e-8:
            return
        n /= ln
        w = 1.0 if stretch_uv else np.linalg.norm(e1) * uv_scale
        h = 1.0 if stretch_uv else np.linalg.norm(e2) * uv_scale
        base = len(pos)
        pos.extend([v0, v1, v2, v3])
        norm.extend([n, n, n, n])
        uv.extend([(0.0, 0.0), (w, 0.0), (w, h), (0.0, h)])
        idx.extend([base, base + 1, base + 2, base, base + 2, base + 3])

    def add_tri(self, mat, p0, p1, p2, uv_scale=0.25):
        pos, norm, uv, idx = self._b(mat)
        v0, v1, v2 = np.array(p0, float), np.array(p1, float), np.array(p2, float)
        n = np.cross(v1 - v0, v2 - v0)
        ln = np.linalg.norm(n)
        if ln < 1e-8:
            return
        n /= ln
        base = len(pos)
        pos.extend([v0, v1, v2])
        norm.extend([n, n, n])
        uv.extend([(0.0, 0.0), (np.linalg.norm(v1 - v0) * uv_scale, 0.0), (0.0, np.linalg.norm(v2 - v0) * uv_scale)])
        idx.extend([base, base + 1, base + 2])

    def add_box(self, mat, cx, cy, cz, sx, sy, sz, uv_scale=0.25):
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5
        x0, x1, y0, y1, z0, z1 = cx - hx, cx + hx, cy - hy, cy + hy, cz - hz, cz + hz
        self.add_quad(mat, (x0, y0, z1), (x1, y0, z1), (x1, y1, z1), (x0, y1, z1), uv_scale)
        self.add_quad(mat, (x1, y0, z0), (x0, y0, z0), (x0, y1, z0), (x1, y1, z0), uv_scale)
        self.add_quad(mat, (x1, y0, z1), (x1, y0, z0), (x1, y1, z0), (x1, y1, z1), uv_scale)
        self.add_quad(mat, (x0, y0, z0), (x0, y0, z1), (x0, y1, z1), (x0, y1, z0), uv_scale)
        self.add_quad(mat, (x0, y1, z1), (x1, y1, z1), (x1, y1, z0), (x0, y1, z0), uv_scale)
        self.add_quad(mat, (x0, y0, z0), (x1, y0, z0), (x1, y0, z1), (x0, y0, z1), uv_scale)

    def add_cylinder(self, mat, cx, y0, cz, r_bot, r_top, height, segs=16, uv_scale=0.35, cap_top=True):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
            p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
            p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
            p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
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

    def add_ring(self, mat, cx, y0, cz, r_in, r_out, height, segs=24, uv_scale=0.35):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            c0, s0, c1, s1 = math.cos(a0), math.sin(a0), math.cos(a1), math.sin(a1)
            # Outer wall
            self.add_quad(mat, (cx + r_out * c0, y0, cz + r_out * s0), (cx + r_out * c1, y0, cz + r_out * s1),
                          (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_out * c0, y1, cz + r_out * s0), uv_scale)
            # Inner wall
            self.add_quad(mat, (cx + r_in * c1, y0, cz + r_in * s1), (cx + r_in * c0, y0, cz + r_in * s0),
                          (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_in * c1, y1, cz + r_in * s1), uv_scale)
            # Top rim
            self.add_quad(mat, (cx + r_in * c0, y1, cz + r_in * s0), (cx + r_out * c0, y1, cz + r_out * s0),
                          (cx + r_out * c1, y1, cz + r_out * s1), (cx + r_in * c1, y1, cz + r_in * s1), uv_scale)

    def add_octagonal_prism(self, mat, cx, y0, cz, rx, rz, height, chamfer=0.28, uv_scale=0.22):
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
        # Roof cap fan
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

    def add_hvac_unit(self, cx, y0, cz, scale=1.0):
        self.add_box("brushed_steel", cx, y0 + 0.55 * scale, cz, 2.2 * scale, 1.1 * scale, 1.4 * scale, 0.5)
        self.add_box("dark_bronze_metal", cx, y0 + 1.16 * scale, cz, 1.9 * scale, 0.14 * scale, 1.15 * scale, 0.6)
        self.add_cylinder("dark_bronze_metal", cx - 0.45 * scale, y0 + 1.15 * scale, cz, 0.36 * scale, 0.36 * scale, 0.25 * scale, 12)
        self.add_cylinder("dark_bronze_metal", cx + 0.45 * scale, y0 + 1.15 * scale, cz, 0.36 * scale, 0.36 * scale, 0.25 * scale, 12)

    def add_streetlamp(self, cx, y0, cz, height=5.2):
        self.add_cylinder("dark_bronze_metal", cx, y0, cz, 0.22, 0.16, 0.9, 10)
        self.add_cylinder("dark_bronze_metal", cx, y0 + 0.9, cz, 0.10, 0.07, height - 1.2, 10)
        self.add_box("dark_bronze_metal", cx, y0 + height - 0.25, cz, 1.1, 0.10, 0.10, 0.5)
        for ox in (-0.48, 0.48):
            self.add_cylinder("curtain_glass_gold", cx + ox, y0 + height - 0.18, cz, 0.14, 0.20, 0.36, 10)
            self.add_cylinder("dark_bronze_metal", cx + ox, y0 + height + 0.18, cz, 0.22, 0.04, 0.16, 10)

    def add_ellipsoid(self, mat, cx, cy, cz, rx, ry, rz, rings=5, segs=8, uv_scale=0.45):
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
                    self.add_tri(mat, p00, p11, p01, uv_scale)
                elif r == rings - 1:
                    self.add_tri(mat, p00, p10, p01, uv_scale)
                else:
                    self.add_quad(mat, p00, p10, p11, p01, uv_scale)

    def add_jacaranda_tree(self, cx, y0, cz, scale=1.0):
        # Tapered organic bark trunk + subtle root flare + forked boughs
        self.add_cylinder("warm_wood", cx, y0, cz, 0.34 * scale, 0.22 * scale, 0.7 * scale, 8)
        self.add_cylinder("warm_wood", cx, y0 + 0.65 * scale, cz, 0.22 * scale, 0.15 * scale, 2.35 * scale, 8)
        for bx, bz in ((0.45, 0.32), (-0.42, 0.35), (0.12, -0.48)):
            self.add_cylinder("warm_wood", cx + bx * scale, y0 + 2.5 * scale, cz + bz * scale,
                              0.11 * scale, 0.06 * scale, 1.15 * scale, 6)
        # Varied organic rounded foliage crown clusters (no faceted flat cylinders!)
        seed_off = math.sin(cx * 0.37 + cz * 0.53) * 0.45
        clusters = [
            (0.0, 4.35, 0.0, 2.35, 1.35, 2.15),
            (-1.35, 3.85, 0.85, 1.65, 1.05, 1.55),
            (1.45, 3.95, -0.75, 1.75, 1.15, 1.60),
            (0.75, 4.10, 1.30, 1.55, 1.00, 1.45),
            (-1.05, 4.15, -1.15, 1.60, 1.05, 1.50),
            (0.15, 5.15, -0.15, 1.55, 0.95, 1.45),
        ]
        c_rot, s_rot = math.cos(seed_off), math.sin(seed_off)
        for ox, oy, oz, rx, ry, rz in clusters:
            rx_o = ox * c_rot - oz * s_rot
            rz_o = ox * s_rot + oz * c_rot
            self.add_ellipsoid("jacaranda_canopy", cx + rx_o * scale, y0 + oy * scale, cz + rz_o * scale,
                               rx * scale, ry * scale, rz * scale, rings=4, segs=7, uv_scale=0.45)

    def add_bench(self, cx, y0, cz, rot_90=False):
        sx, sz = (0.65, 2.0) if rot_90 else (2.0, 0.65)
        self.add_box("warm_wood", cx, y0 + 0.48, cz, sx, 0.09, sz, 0.5)
        if rot_90:
            self.add_box("warm_wood", cx - 0.28, y0 + 0.82, cz, 0.08, 0.42, sz, 0.5)
            for oz in (-0.8, 0.8):
                self.add_box("dark_bronze_metal", cx, y0 + 0.24, cz + oz, 0.55, 0.48, 0.08, 0.5)
        else:
            self.add_box("warm_wood", cx, y0 + 0.82, cz - 0.28, sx, 0.42, 0.08, 0.5)
            for ox in (-0.8, 0.8):
                self.add_box("dark_bronze_metal", cx + ox, y0 + 0.24, cz, 0.08, 0.48, 0.55, 0.5)

    def export_glb(self, out_path: str, scene_name: str, mat_lib: dict):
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
            materials.append({
                "name": f"mat_{mname}",
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": tids[0]},
                    "metallicRoughnessTexture": {"index": tids[2]},
                    "metallicFactor": 1.0,
                    "roughnessFactor": 1.0,
                },
                "normalTexture": {"index": tids[1], "scale": 1.0},
                "doubleSided": "glass" in mname or "water" in mname or "canopy" in mname,
            })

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
            accessors.append({"bufferView": bp, "componentType": 5126, "count": len(pos_a), "type": "VEC3",
                              "min": pos_a.min(axis=0).tolist(), "max": pos_a.max(axis=0).tolist()})
            an = len(accessors)
            accessors.append({"bufferView": bn, "componentType": 5126, "count": len(nrm_a), "type": "VEC3"})
            au = len(accessors)
            accessors.append({"bufferView": bu, "componentType": 5126, "count": len(uv_a), "type": "VEC2"})
            ai = len(accessors)
            accessors.append({"bufferView": bi, "componentType": 5125, "count": len(idx_a), "type": "SCALAR"})
            primitives.append({"attributes": {"POSITION": ap, "NORMAL": an, "TEXCOORD_0": au}, "indices": ai, "material": mat_map[mname]})

        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        gltf = {
            "asset": {"version": "2.0", "generator": "NoWayHome Harare Architectural PBR Engine v2"},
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
