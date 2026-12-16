import io
import json
import math
import os
import struct
import numpy as np
from PIL import Image, ImageDraw, ImageFont

OUT_GLB = "/working_dir/c_3751b31ea6c1fd78/v5_staging/landmarks/joina_city_tower.glb"


def height_to_normal(height: np.ndarray, strength: float = 2.2) -> np.ndarray:
    height = np.round(height * 48.0) / 48.0
    gx = (np.roll(height, -1, axis=1) - np.roll(height, 1, axis=1)) * strength
    gy = (np.roll(height, -1, axis=0) - np.roll(height, 1, axis=0)) * strength
    nx, ny, nz = -gx, -gy, np.ones_like(height)
    ln = np.sqrt(nx * nx + ny * ny + nz * nz) + 1e-8
    rgb = np.stack([(nx / ln * 0.5 + 0.5), (ny / ln * 0.5 + 0.5), (nz / ln * 0.5 + 0.5)], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def png_bytes(arr: np.ndarray) -> bytes:
    buf = io.BytesIO()
    Image.fromarray(arr).save(buf, format="PNG", optimize=True, compress_level=9)
    return buf.getvalue()


def pack_pbr(albedo, h, rough, metal, strength=2.2, emissive=None):
    size_y, size_x = h.shape
    albedo_u8 = np.clip(np.round(albedo * 64.0) / 64.0 * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(np.round(rough * 32.0) / 32.0 * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(np.round(metal * 32.0) / 32.0 * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full((size_y, size_x), 255, np.uint8), r_u8, m_u8], axis=-1)
    em_p = png_bytes(np.clip(emissive * 255.0, 0, 255).astype(np.uint8)) if emissive is not None else None
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8), em_p)


def make_joina_materials():
    rng = np.random.default_rng(404)
    mats = {}

    # 1. Blue-Green / Silver Reflective Curtain-Wall Glass (256x256)
    s = 256
    y, x = np.mgrid[0:s, 0:s]
    px = (x % 32) < 2
    py = (y % 64) < 2
    spandrel = (y % 64) > 49
    frame = px | py
    blinds = 0.03 * np.sin(y * 0.65)
    lit = (((x // 32) * 7 + (y // 64) * 13) % 6 == 0).astype(np.float32) * 0.12
    sky = 0.22 * (1.0 - (y % 64) / 64.0)
    r = np.where(frame, 0.09, np.where(spandrel, 0.06, 0.08 + sky * 0.30 + lit * 0.55 + blinds * 0.4))
    g = np.where(frame, 0.10, np.where(spandrel, 0.09, 0.16 + sky * 0.44 + lit * 0.48 + blinds * 0.4))
    b = np.where(frame, 0.11, np.where(spandrel, 0.12, 0.22 + sky * 0.55 + lit * 0.25 + blinds * 0.4))
    alb = np.stack([r, g, b], axis=-1)
    h = np.where(frame, 0.90, np.where(spandrel, 0.62, 0.45 + blinds * 0.15))
    rough = np.where(frame, 0.36, np.where(spandrel, 0.20, 0.07))
    metal = np.where(frame, 0.85, np.where(spandrel, 0.40, 0.38))
    mats["curtain_glass_blue"] = pack_pbr(alb, h, rough, metal, 2.0)

    # 2. Cream / Light-Concrete Precast Cladding (256x256)
    s = 256
    y, x = np.mgrid[0:s, 0:s]
    jx = (x % 64) < 2
    jy = (y % 64) < 2
    joint = jx | jy
    n1 = rng.normal(0.0, 0.005, (s, s))
    pvar = rng.normal(0.0, 0.02, (4, 4))[(y // 64) % 4, (x // 64) % 4]
    base = np.where(joint, 0.42, 0.72 + n1 + pvar)
    alb = np.stack([base * 1.02, base * 0.99, base * 0.93], axis=-1)
    h = np.where(joint, 0.25, 0.78 + n1 * 1.5)
    mats["cream_precast"] = pack_pbr(alb, h, np.where(joint, 0.90, 0.72 + n1), np.zeros((s, s)), 2.2)

    # 3. Honed Zimbabwean Granite Cladding (256x256)
    gx_j = (x % 64) < 2
    gy_j = (y % 32) < 2
    joint = gx_j | gy_j
    speck = rng.normal(0.0, 0.006, (s, s))
    gb = np.where(joint, 0.16, 0.36 + speck + pvar)
    alb = np.stack([gb * 0.98, gb * 1.00, gb * 1.04], axis=-1)
    h = np.where(joint, 0.25, 0.80 + speck)
    mats["granite_cladding"] = pack_pbr(alb, h, np.where(joint, 0.86, 0.36), np.where(joint, 0.0, 0.08), 2.4)

    # 4. Dark Anodized Metal / Mullions / Lattice Mast (32x32)
    s = 32
    br = np.broadcast_to(rng.normal(0.0, 0.008, (s, 1)), (s, s))
    alb = np.stack([0.13 + br, 0.14 + br, 0.16 + br], axis=-1)
    mats["dark_anodized_metal"] = pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.32 + br, 0.18, 0.48), np.full((s, s), 0.88), 1.3)

    # 5. Brushed Steel / Silver Aluminum (256x256)
    alb = np.stack([0.68 + br, 0.70 + br, 0.73 + br], axis=-1)
    mats["brushed_steel"] = pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.26 + br, 0.16, 0.40), np.full((s, s), 0.92), 1.3)

    # 6. Dark Bronze Metal (256x256)
    alb = np.stack([0.24 + br, 0.19 + br, 0.15 + br], axis=-1)
    mats["dark_bronze_metal"] = pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.30 + br, 0.18, 0.44), np.full((s, s), 0.86), 1.3)

    # 7. Harare Interlocking Paving Stone (256x256)
    s = 256
    y, x = np.mgrid[0:s, 0:s]
    p_m = (x % 16 < 1) | (y % 32 < 1)
    pv = rng.normal(0.0, 0.035, (16, 8))[(x // 16) % 16, (y // 32) % 8]
    gr = np.zeros((s, s))
    alb = np.stack([
        np.where(p_m, 0.20, 0.42 + pv + gr),
        np.where(p_m, 0.19, 0.39 + pv + gr),
        np.where(p_m, 0.18, 0.36 + pv + gr),
    ], axis=-1)
    mats["paving_stone"] = pack_pbr(alb, np.where(p_m, 0.20, 0.80 + gr), np.where(p_m, 0.94, 0.80), np.zeros((s, s)), 2.6)

    # 8. Dark Asphalt Border (128x128)
    s = 128
    asp = rng.normal(0.0, 0.015, (s, s))
    alb = np.stack([0.18 + asp, 0.18 + asp, 0.19 + asp], axis=-1)
    mats["asphalt_road"] = pack_pbr(alb, 0.5 + asp * 2.5, np.clip(0.86 + asp, 0.72, 0.96), np.zeros((s, s)), 2.4)

    # 9. Podium Shopfront Glazing (256x256)
    s = 256
    y, x = np.mgrid[0:s, 0:s]
    sf_frame = (x % 64 < 3) | (y % 128 < 4)
    warm = 0.18 * (1.0 - (y % 64) / 64.0) + 0.08 * np.sin(x * 0.12)
    alb = np.stack([
        np.where(sf_frame, 0.16, 0.24 + warm * 0.9),
        np.where(sf_frame, 0.14, 0.22 + warm * 0.7),
        np.where(sf_frame, 0.12, 0.18 + warm * 0.4),
    ], axis=-1)
    mats["podium_glass_shopfront"] = pack_pbr(
        alb, np.where(sf_frame, 0.85, 0.45),
        np.where(sf_frame, 0.32, 0.09),
        np.where(sf_frame, 0.82, 0.28), 1.8
    )

    # 10. Joina Crown LED Drum ("JOINA" in bold yellow-orange on dark cabinet, 1024x192)
    w, h_px = 1024, 192
    img = Image.new("RGB", (w, h_px), (14, 15, 18))
    em_img = Image.new("RGB", (w, h_px), (0, 0, 0))
    draw = ImageDraw.Draw(img)
    em_draw = ImageDraw.Draw(em_img)
    font_path = "/usr/share/fonts/truetype/remy-style-packs/BebasNeue-Regular.ttf"
    if not os.path.exists(font_path):
        font_path = "/usr/share/fonts/truetype/remy-style-packs/Anton-Regular.ttf"
    font = ImageFont.truetype(font_path, 158) if os.path.exists(font_path) else ImageFont.load_default()
    # Draw "JOINA" centered on front (x=256) and back (x=768) of the cylindrical wrap
    for cx in (256, 768):
        bbox = draw.textbbox((0, 0), "JOINA", font=font)
        tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
        tx = cx - tw // 2 - bbox[0]
        ty = (h_px - th) // 2 - bbox[1]
        draw.text((tx, ty), "JOINA", font=font, fill=(248, 168, 28))
        em_draw.text((tx, ty), "JOINA", font=font, fill=(235, 145, 20))
    arr = np.array(img, dtype=np.float32) / 255.0
    em_arr = np.array(em_img, dtype=np.float32) / 255.0
    # Subtle LED cabinet grid lines
    yy, xx = np.mgrid[0:h_px, 0:w]
    grid = ((xx % 4 == 0) | (yy % 4 == 0)).astype(np.float32) * 0.12
    arr = np.clip(arr * (1.0 - grid[..., None]), 0.0, 1.0)
    em_arr = np.clip(em_arr * (1.0 - grid[..., None] * 1.5), 0.0, 1.0)
    mats["joina_crown_led"] = pack_pbr(
        arr, np.full((h_px, w), 0.5, dtype=np.float32),
        np.full((h_px, w), 0.28, dtype=np.float32),
        np.full((h_px, w), 0.15, dtype=np.float32),
        1.2, emissive=em_arr
    )

    # 11. Helipad Concrete Deck with "H" Marking (256x256)
    s = 256
    img = Image.new("RGB", (s, s), (156, 158, 154))
    draw = ImageDraw.Draw(img)
    draw.ellipse([28, 28, s - 28, s - 28], outline=(232, 188, 42), width=8)
    draw.ellipse([41, 41, s - 41, s - 41], outline=(230, 230, 225), width=3)
    # Crisp H
    draw.rectangle([88, 74, 106, 182], fill=(235, 235, 230))
    draw.rectangle([150, 74, 168, 182], fill=(235, 235, 230))
    draw.rectangle([88, 119, 168, 137], fill=(235, 235, 230))
    arr = np.array(img, dtype=np.float32) / 255.0
    noise = rng.normal(0.0, 0.008, (s, s, 1))
    arr = np.clip(arr + noise, 0.0, 1.0)
    mats["helipad_concrete"] = pack_pbr(arr, 0.55 + noise[..., 0] * 2.0, np.full((s, s), 0.78), np.zeros((s, s)), 2.0)

    # 12. Podium Entrance Signage ("JOINA CITY", 512x128)
    w, h_px = 512, 128
    img = Image.new("RGB", (w, h_px), (22, 24, 28))
    em_img = Image.new("RGB", (w, h_px), (0, 0, 0))
    draw = ImageDraw.Draw(img)
    em_draw = ImageDraw.Draw(em_img)
    draw.rectangle([4, 4, w - 5, h_px - 5], outline=(225, 165, 55), width=4)
    f_pod = ImageFont.truetype(font_path, 74) if os.path.exists(font_path) else ImageFont.load_default()
    bbox = draw.textbbox((0, 0), "JOINA CITY", font=f_pod)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h_px - th) // 2 - bbox[1]
    draw.text((tx, ty), "JOINA CITY", font=f_pod, fill=(246, 185, 65))
    em_draw.text((tx, ty), "JOINA CITY", font=f_pod, fill=(180, 125, 35))
    arr = np.array(img, dtype=np.float32) / 255.0
    em_arr = np.array(em_img, dtype=np.float32) / 255.0
    mats["podium_signage"] = pack_pbr(
        arr, np.full((h_px, w), 0.5, dtype=np.float32),
        np.full((h_px, w), 0.25, dtype=np.float32),
        np.full((h_px, w), 0.45, dtype=np.float32),
        1.2, emissive=em_arr
    )

    return mats


class MeshBuilder:
    def __init__(self):
        self.buckets = {}

    def _b(self, mat: str):
        if mat not in self.buckets:
            self.buckets[mat] = ([], [], [], [])
        return self.buckets[mat]

    def add_quad(self, mat, p0, p1, p2, p3, uv_scale=0.25, stretch_uv=False, custom_uvs=None):
        pos, norm, uv, idx = self._b(mat)
        v0, v1, v2, v3 = np.array(p0, float), np.array(p1, float), np.array(p2, float), np.array(p3, float)
        e1, e2 = v1 - v0, v3 - v0
        n = np.cross(e1, e2)
        ln = np.linalg.norm(n)
        if ln < 1e-8:
            return
        n /= ln
        base = len(pos)
        pos.extend([v0, v1, v2, v3])
        norm.extend([n, n, n, n])
        if custom_uvs is not None:
            uv.extend(custom_uvs)
        elif stretch_uv:
            uv.extend([(0.0, 0.0), (1.0, 0.0), (1.0, 1.0), (0.0, 1.0)])
        else:
            w = np.linalg.norm(e1) * uv_scale
            h = np.linalg.norm(e2) * uv_scale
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

    def add_beam(self, mat, p0, p1, radius=0.08, segs=6, uv_scale=0.4):
        a = np.array(p0, float)
        b = np.array(p1, float)
        d = b - a
        ln = np.linalg.norm(d)
        if ln < 1e-6:
            return
        d /= ln
        ref = np.array([1.0, 0.0, 0.0]) if abs(d[0]) < 0.8 else np.array([0.0, 0.0, 1.0])
        u = np.cross(d, ref)
        u /= np.linalg.norm(u)
        v = np.cross(d, u)
        for i in range(segs):
            t0 = 2.0 * math.pi * i / segs
            t1 = 2.0 * math.pi * (i + 1) / segs
            o0 = (u * math.cos(t0) + v * math.sin(t0)) * radius
            o1 = (u * math.cos(t1) + v * math.sin(t1)) * radius
            self.add_quad(mat, a + o0, a + o1, b + o1, b + o0, uv_scale)

    def add_oval_cylinder(self, mat, cx, y0, cz, rx_b, rz_b, rx_t, rz_t, height, segs=32,
                          uv_scale=0.25, cap_top=False, cap_bot=False, wrap_uv=False,
                          a_start=0.0, a_end=2.0 * math.pi):
        y1 = y0 + height
        for i in range(segs):
            t0 = i / segs
            t1 = (i + 1) / segs
            a0 = a_start + (a_end - a_start) * t0
            a1 = a_start + (a_end - a_start) * t1
            p0 = (cx + rx_b * math.cos(a0), y0, cz + rz_b * math.sin(a0))
            p1 = (cx + rx_b * math.cos(a1), y0, cz + rz_b * math.sin(a1))
            p2 = (cx + rx_t * math.cos(a1), y1, cz + rz_t * math.sin(a1))
            p3 = (cx + rx_t * math.cos(a0), y1, cz + rz_t * math.sin(a0))
            if wrap_uv:
                u0, u1 = 1.0 - t0, 1.0 - t1
                self.add_quad(mat, p1, p0, p3, p2, custom_uvs=[(u1, 1.0), (u0, 1.0), (u0, 0.0), (u1, 0.0)])
            else:
                self.add_quad(mat, p1, p0, p3, p2, uv_scale)

        if cap_top and rx_t > 1e-4:
            pos, norm, uv, idx = self._b(mat)
            c_idx = len(pos)
            pos.append(np.array([cx, y1, cz]))
            norm.append(np.array([0.0, 1.0, 0.0]))
            uv.append((0.5, 0.5))
            for i in range(segs):
                a = a_start + (a_end - a_start) * i / segs
                pos.append(np.array([cx + rx_t * math.cos(a), y1, cz + rz_t * math.sin(a)]))
                norm.append(np.array([0.0, 1.0, 0.0]))
                uv.append((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
            for i in range(segs):
                idx.extend([c_idx, c_idx + 1 + i, c_idx + 1 + (i + 1) % segs])

        if cap_bot and rx_b > 1e-4:
            pos, norm, uv, idx = self._b(mat)
            c_idx = len(pos)
            pos.append(np.array([cx, y0, cz]))
            norm.append(np.array([0.0, -1.0, 0.0]))
            uv.append((0.5, 0.5))
            for i in range(segs):
                a = a_start + (a_end - a_start) * i / segs
                pos.append(np.array([cx + rx_b * math.cos(a), y0, cz + rz_b * math.sin(a)]))
                norm.append(np.array([0.0, -1.0, 0.0]))
                uv.append((0.5 + 0.5 * math.cos(a), 0.5 + 0.5 * math.sin(a)))
            for i in range(segs):
                idx.extend([c_idx, c_idx + 1 + (i + 1) % segs, c_idx + 1 + i])

    def add_hvac_unit(self, cx, y0, cz, scale=1.0):
        self.add_box("brushed_steel", cx, y0 + 0.55 * scale, cz, 2.2 * scale, 1.1 * scale, 1.4 * scale, 0.5)
        self.add_box("dark_bronze_metal", cx, y0 + 1.16 * scale, cz, 1.9 * scale, 0.14 * scale, 1.15 * scale, 0.6)
        self.add_oval_cylinder("dark_anodized_metal", cx - 0.45 * scale, y0 + 1.15 * scale, cz,
                               0.36 * scale, 0.36 * scale, 0.36 * scale, 0.36 * scale, 0.25 * scale, 12, cap_top=True)
        self.add_oval_cylinder("dark_anodized_metal", cx + 0.45 * scale, y0 + 1.15 * scale, cz,
                               0.36 * scale, 0.36 * scale, 0.36 * scale, 0.36 * scale, 0.25 * scale, 12, cap_top=True)

    def add_streetlamp(self, cx, y0, cz, height=5.2):
        self.add_oval_cylinder("dark_anodized_metal", cx, y0, cz, 0.22, 0.22, 0.15, 0.15, 0.85, 10)
        self.add_oval_cylinder("dark_anodized_metal", cx, y0 + 0.85, cz, 0.10, 0.10, 0.07, 0.07, height - 1.1, 10)
        self.add_box("dark_anodized_metal", cx, y0 + height - 0.22, cz, 1.15, 0.10, 0.10, 0.5)
        for ox in (-0.48, 0.48):
            self.add_oval_cylinder("podium_glass_shopfront", cx + ox, y0 + height - 0.18, cz, 0.14, 0.14, 0.20, 0.20, 0.32, 10)
            self.add_oval_cylinder("dark_anodized_metal", cx + ox, y0 + height + 0.14, cz, 0.22, 0.22, 0.04, 0.04, 0.16, 10, cap_top=True)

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

        def add_tex(raw_png):
            bvi = append_bytes(raw_png)
            ii = len(images)
            images.append({"bufferView": bvi, "mimeType": "image/png"})
            ti = len(glb_textures)
            glb_textures.append({"sampler": 0, "source": ii})
            return ti

        mat_map = {}
        for mname in self.buckets.keys():
            alb_p, nrm_p, mr_p, em_p = mat_lib[mname]
            t_alb = add_tex(alb_p)
            t_nrm = add_tex(nrm_p)
            t_mr = add_tex(mr_p)
            mat_def = {
                "name": f"mat_{mname}",
                "pbrMetallicRoughness": {
                    "baseColorTexture": {"index": t_alb},
                    "metallicRoughnessTexture": {"index": t_mr},
                    "metallicFactor": 1.0,
                    "roughnessFactor": 1.0,
                },
                "normalTexture": {"index": t_nrm, "scale": 1.0},
                "doubleSided": "glass" in mname or "shopfront" in mname,
            }
            if em_p is not None:
                t_em = add_tex(em_p)
                mat_def["emissiveTexture"] = {"index": t_em}
                mat_def["emissiveFactor"] = [1.0, 1.0, 1.0]
            mat_map[mname] = len(materials)
            materials.append(mat_def)

        primitives = []
        total_tris = 0
        for mname, (pos_l, nrm_l, uv_l, idx_l) in self.buckets.items():
            pos_a = np.asarray(pos_l, dtype=np.float32)
            nrm_a = np.asarray(nrm_l, dtype=np.float32)
            uv_a = np.asarray(uv_l, dtype=np.float32)
            use_u16 = len(pos_a) < 65535
            idx_a = np.asarray(idx_l, dtype=np.uint16 if use_u16 else np.uint32)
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
            accessors.append({"bufferView": bi, "componentType": 5123 if use_u16 else 5125, "count": len(idx_a), "type": "SCALAR"})
            primitives.append({"attributes": {"POSITION": ap, "NORMAL": an, "TEXCOORD_0": au}, "indices": ai, "material": mat_map[mname]})

        while len(bin_chunks) % 4 != 0:
            bin_chunks.append(0)
        gltf = {
            "asset": {"version": "2.0", "generator": "NoWayHome Harare Joina City V5 Replica"},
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


def build_joina_city():
    mb = MeshBuilder()

    # =========================================================================
    # 1. PAVED PLAZA APRON (NO GRASS!) — 86m x 66m
    # =========================================================================
    mb.add_box("asphalt_road", 0.0, -0.22, 0.0, 88.0, 0.28, 68.0, 0.15)
    mb.add_box("paving_stone", 0.0, -0.05, 0.0, 83.0, 0.10, 63.0, 0.22)
    # Stepped granite entrance terrace on +Z front
    mb.add_box("granite_cladding", 0.0, 0.12, 23.5, 42.0, 0.24, 9.0, 0.25)
    mb.add_box("granite_cladding", 0.0, 0.28, 22.0, 34.0, 0.16, 6.0, 0.25)

    # Perimeter granite bollards & streetlamps along plaza apron
    for bx in range(-36, 37, 4):
        if abs(bx) > 8:
            mb.add_oval_cylinder("granite_cladding", bx, 0.0, 29.8, 0.18, 0.18, 0.16, 0.16, 0.95, 10, cap_top=True)
            mb.add_oval_cylinder("brushed_steel", bx, 0.95, 29.8, 0.16, 0.16, 0.14, 0.14, 0.08, 10, cap_top=True)
    for lx in (-34.0, -18.0, 18.0, 34.0):
        mb.add_streetlamp(lx, 0.0, 29.0, 5.4)
        mb.add_streetlamp(lx, 0.0, -29.0, 5.4)
    for lz in (-16.0, 0.0, 16.0):
        mb.add_streetlamp(-39.5, 0.0, lz, 5.4)
        mb.add_streetlamp(39.5, 0.0, lz, 5.4)

    # =========================================================================
    # 2. BROAD 3-STORY SHOPPING MALL PODIUM (y = 0.0 to 14.5m, 68m x 50m)
    # =========================================================================
    # Core podium mass (recessed at front for double-height arcade)
    mb.add_box("cream_precast", 0.0, 7.25, -2.5, 68.0, 14.5, 45.0, 0.18)
    # Upper 3rd floor overhang over front arcade (y = 9.0 to 14.5m, z = +18 to +25)
    mb.add_box("cream_precast", 0.0, 11.75, 21.5, 68.0, 5.5, 7.0, 0.18)
    # Horizontal podium cornice ledges
    mb.add_box("granite_cladding", 0.0, 9.0, 0.0, 68.8, 0.55, 50.8, 0.25)
    mb.add_box("cream_precast", 0.0, 14.35, 0.0, 69.0, 0.70, 51.0, 0.25)

    # Double-height front colonnade piers (z = +24.4)
    for px in (-32.0, -24.0, -16.0, -8.0, 8.0, 16.0, 24.0, 32.0):
        mb.add_box("granite_cladding", px, 4.5, 24.2, 1.35, 9.0, 1.35, 0.25)
        mb.add_box("brushed_steel", px, 0.35, 24.2, 1.50, 0.70, 1.50, 0.4)
        mb.add_box("brushed_steel", px, 8.65, 24.2, 1.50, 0.40, 1.50, 0.4)

    # Recessed bronze/silver shopfronts along front arcade (z = +20.0) & sides
    for sx in range(-28, 29, 8):
        # Ground & mezzanine glazed shopfront
        mb.add_box("podium_glass_shopfront", sx, 4.3, 20.1, 7.4, 8.2, 0.25, 0.28)
        mb.add_box("dark_bronze_metal", sx, 4.4, 20.25, 7.6, 0.22, 0.32, 0.4)
        mb.add_box("brushed_steel", sx, 0.25, 20.25, 7.6, 0.50, 0.35, 0.4)
        # Vertical mullions
        for mx in (-3.6, -1.2, 1.2, 3.6):
            mb.add_box("dark_bronze_metal", sx + mx, 4.3, 20.25, 0.16, 8.2, 0.32, 0.4)

    # Side & rear podium shopfronts + 3rd floor ribbon windows
    for side_z, sign_z in ((-25.05, -1.0),):
        for sx in range(-28, 29, 8):
            mb.add_box("podium_glass_shopfront", sx, 4.3, side_z, 6.8, 7.4, 0.25, 0.28)
            mb.add_box("dark_bronze_metal", sx, 4.3, side_z + 0.15 * sign_z, 0.18, 7.4, 0.25, 0.4)
    for side_x, sign_x in ((-34.05, -1.0), (34.05, 1.0)):
        for sz in range(-20, 21, 8):
            mb.add_box("podium_glass_shopfront", side_x, 4.3, sz, 0.25, 7.4, 6.8, 0.28)
            mb.add_box("dark_bronze_metal", side_x + 0.15 * sign_x, 4.3, sz, 0.25, 7.4, 0.18, 0.4)

    # 3rd-floor podium ribbon windows (y = 9.8 to 13.4m)
    for sx in range(-28, 29, 8):
        mb.add_box("curtain_glass_blue", sx, 11.6, 25.05, 6.6, 3.2, 0.25, 0.25)
        mb.add_box("curtain_glass_blue", sx, 11.6, -25.05, 6.6, 3.2, 0.25, 0.25)
        for mx in (-2.2, 0.0, 2.2):
            mb.add_box("dark_anodized_metal", sx + mx, 11.6, 25.15, 0.14, 3.2, 0.25, 0.4)
            mb.add_box("dark_anodized_metal", sx + mx, 11.6, -25.15, 0.14, 3.2, 0.25, 0.4)
    for sz in range(-20, 21, 8):
        mb.add_box("curtain_glass_blue", -34.05, 11.6, sz, 0.25, 3.2, 6.6, 0.25)
        mb.add_box("curtain_glass_blue", 34.05, 11.6, sz, 0.25, 3.2, 6.6, 0.25)

    # Cantilevered main entrance canopy + "JOINA CITY" signage (z = +24.5 to +29.0)
    mb.add_box("brushed_steel", 0.0, 7.8, 26.8, 17.0, 0.55, 5.2, 0.3)
    mb.add_box("dark_bronze_metal", 0.0, 8.15, 29.2, 16.4, 0.90, 0.30, 0.4)
    mb.add_quad("podium_signage", (-7.6, 7.75, 29.38), (7.6, 7.75, 29.38),
                (7.6, 8.55, 29.38), (-7.6, 8.55, 29.38), custom_uvs=[(0.0, 1.0), (1.0, 1.0), (1.0, 0.0), (0.0, 0.0)])
    # Main entrance revolving glass doors & vestibule framing
    for rx in (-3.2, 3.2):
        mb.add_oval_cylinder("curtain_glass_blue", rx, 0.4, 20.4, 1.65, 1.65, 1.65, 1.65, 3.2, segs=24)
        mb.add_oval_cylinder("brushed_steel", rx, 3.6, 20.4, 1.72, 1.72, 1.72, 1.72, 0.25, segs=24, cap_top=True)
        for v_ang in (0, 90, 180, 270):
            a = math.radians(v_ang)
            mb.add_box("dark_bronze_metal", rx + 1.65 * math.cos(a), 2.0, 20.4 + 1.65 * math.sin(a), 0.10, 3.2, 0.10, 0.4)
    # Canopy structural underside ribs
    for cx_r in range(-8, 9, 2):
        mb.add_box("dark_anodized_metal", cx_r, 7.45, 26.8, 0.16, 0.22, 4.8, 0.4)
    # Canopy tie-rods
    for rx in (-6.5, 6.5):
        mb.add_beam("brushed_steel", (rx, 8.0, 28.6), (rx, 10.8, 25.0), radius=0.07, segs=6)

    # Podium roof parapet & rooftop HVAC units (y = 14.5m)
    mb.add_box("granite_cladding", 0.0, 15.05, 24.9, 68.4, 0.9, 0.45, 0.3)
    mb.add_box("granite_cladding", 0.0, 15.05, -24.9, 68.4, 0.9, 0.45, 0.3)
    mb.add_box("granite_cladding", -34.0, 15.05, 0.0, 0.45, 0.9, 49.4, 0.3)
    mb.add_box("granite_cladding", 34.0, 15.05, 0.0, 0.45, 0.9, 49.4, 0.3)
    for hx, hz in ((-24.0, -16.0), (-20.0, -16.0), (24.0, -16.0), (20.0, -16.0), (-24.0, 15.0), (24.0, 15.0)):
        mb.add_hvac_unit(hx, 14.7, hz, scale=1.15)

    # =========================================================================
    # 3. MAIN TOWER SHAFT (Floors 4-18, y = 14.5m to 67.0m, 15 stories @ 3.5m)
    # =========================================================================
    # 3A. Rectilinear Core & Side Wings (x in [-16, +16], z in [-16, +6], y in [14.5, 67.0])
    # Solid inner structural core
    mb.add_box("cream_precast", 0.0, 40.75, -5.0, 31.0, 52.5, 21.0, 0.16)
    # 4 prominent light-concrete/granite corner & flanking piers
    for px, pz in ((-15.2, 4.8), (15.2, 4.8), (-15.2, -14.8), (15.2, -14.8)):
        mb.add_box("cream_precast", px, 40.75, pz, 3.2, 52.5, 3.2, 0.20)
    # Flanking recessed window bays on East, West, North faces per floor
    for fl in range(15):
        fy = 14.5 + fl * 3.5
        # Continuous horizontal spandrel band
        mb.add_box("cream_precast", 0.0, fy + 0.45, -5.0, 33.4, 0.95, 23.2, 0.20)
        # East & West glass bays
        for side_x, nx in ((-15.7, -1.0), (15.7, 1.0)):
            for bz in (-9.5, -4.5, 0.5):
                mb.add_box("curtain_glass_blue", side_x, fy + 2.15, bz, 0.35, 2.45, 4.2, 0.28)
                mb.add_box("dark_anodized_metal", side_x + 0.15 * nx, fy + 2.15, bz - 1.4, 0.16, 2.45, 0.14, 0.4)
                mb.add_box("dark_anodized_metal", side_x + 0.15 * nx, fy + 2.15, bz, 0.16, 2.45, 0.14, 0.4)
                mb.add_box("dark_anodized_metal", side_x + 0.15 * nx, fy + 2.15, bz + 1.4, 0.16, 2.45, 0.14, 0.4)
                mb.add_box("dark_anodized_metal", side_x + 0.15 * nx, fy + 2.15, bz, 0.18, 0.12, 4.2, 0.4)
        # North rear glass bays
        for bx in (-9.5, -3.5, 3.5, 9.5):
            mb.add_box("curtain_glass_blue", bx, fy + 2.15, -15.7, 5.2, 2.45, 0.35, 0.28)
            mb.add_box("dark_anodized_metal", bx, fy + 2.15, -15.85, 0.14, 2.45, 0.16, 0.4)

    # Upper East wall flush dark LED billboard (visible in reference photo!)
    mb.add_box("dark_anodized_metal", 16.0, 54.0, -5.0, 0.45, 11.0, 7.6, 0.3)
    # Main tower roof slab & parapet at y = 67.0m
    mb.add_box("cream_precast", 0.0, 67.3, -5.0, 33.8, 0.7, 23.6, 0.20)

    # 3B. Sweeping Curved Blue-Green Glass Curtain-Wall Bow (front +Z)
    # Centered at (0.0, y, 2.0), radius 14.5m, sweeping across front arc from 15 deg to 165 deg
    bow_cx, bow_cz, bow_r = 0.0, 2.0, 14.6
    arc_segs = 52
    a_start = math.radians(12.0)
    a_end = math.radians(168.0)

    # Glass curtain-wall arc + horizontal cream spandrel bands for all 15 stories
    for fl in range(15):
        fy = 14.5 + fl * 3.5
        # Spandrel band (0.95m tall, projecting 0.28m proud)
        mb.add_oval_cylinder("cream_precast", bow_cx, fy, bow_cz,
                             bow_r + 0.28, bow_r + 0.28, bow_r + 0.28, bow_r + 0.28,
                             0.95, segs=arc_segs, uv_scale=0.22, a_start=a_start, a_end=a_end)
        # Spandrel top/bottom lip
        mb.add_oval_cylinder("cream_precast", bow_cx, fy + 0.95, bow_cz,
                             bow_r + 0.28, bow_r + 0.28, bow_r, bow_r,
                             0.08, segs=arc_segs, uv_scale=0.22, a_start=a_start, a_end=a_end)
        # Reflective blue-green glass band (2.55m tall) + mid-floor transom ring
        mb.add_oval_cylinder("curtain_glass_blue", bow_cx, fy + 0.95, bow_cz,
                             bow_r, bow_r, bow_r, bow_r,
                             2.55, segs=arc_segs, uv_scale=0.25, a_start=a_start, a_end=a_end)
        mb.add_oval_cylinder("dark_anodized_metal", bow_cx, fy + 2.25, bow_cz,
                             bow_r + 0.14, bow_r + 0.14, bow_r + 0.14, bow_r + 0.14,
                             0.12, segs=arc_segs, uv_scale=0.35, a_start=a_start, a_end=a_end)

    # Top spandrel cornice of curved bow at y = 67.0m
    mb.add_oval_cylinder("cream_precast", bow_cx, 67.0, bow_cz,
                         bow_r + 0.35, bow_r + 0.35, bow_r + 0.35, bow_r + 0.35,
                         0.85, segs=arc_segs, uv_scale=0.22, cap_top=True, a_start=a_start, a_end=a_end)

    # Continuous vertical dark anodized mullion fins along the curved bow
    for i in range(arc_segs + 1):
        ang = a_start + (a_end - a_start) * i / arc_segs
        mx = bow_cx + (bow_r + 0.12) * math.cos(ang)
        mz = bow_cz + (bow_r + 0.12) * math.sin(ang)
        mb.add_box("dark_anodized_metal", mx, 40.75, mz, 0.20, 52.5, 0.26, 0.4)

    # =========================================================================
    # 4. UPPER STEPPED CYLINDRICAL DRUM (Floors 19-23, y = 67.0m to 84.5m)
    # =========================================================================
    drum_cx, drum_cz, drum_r = 0.0, 0.5, 11.8
    drum_segs = 60
    for fl in range(5):
        fy = 67.0 + fl * 3.5
        mb.add_oval_cylinder("cream_precast", drum_cx, fy, drum_cz,
                             drum_r + 0.26, drum_r + 0.26, drum_r + 0.26, drum_r + 0.26,
                             0.95, segs=drum_segs, uv_scale=0.22)
        mb.add_oval_cylinder("curtain_glass_blue", drum_cx, fy + 0.95, drum_cz,
                             drum_r, drum_r, drum_r, drum_r,
                             2.55, segs=drum_segs, uv_scale=0.25)
        mb.add_oval_cylinder("dark_anodized_metal", drum_cx, fy + 2.25, drum_cz,
                             drum_r + 0.12, drum_r + 0.12, drum_r + 0.12, drum_r + 0.12,
                             0.12, segs=drum_segs, uv_scale=0.35)

    # Vertical mullions around upper cylindrical drum
    for i in range(drum_segs):
        ang = 2.0 * math.pi * i / drum_segs
        mx = drum_cx + (drum_r + 0.10) * math.cos(ang)
        mz = drum_cz + (drum_r + 0.10) * math.sin(ang)
        mb.add_box("dark_anodized_metal", mx, 75.75, mz, 0.18, 17.5, 0.22, 0.4)

    # Top cornice deck of upper drum (y = 84.5m) + perimeter safety railing
    mb.add_oval_cylinder("cream_precast", drum_cx, 84.5, drum_cz,
                         drum_r + 0.35, drum_r + 0.35, drum_r + 0.35, drum_r + 0.35,
                         0.75, segs=drum_segs, uv_scale=0.22, cap_top=True)
    # Perimeter railing posts + top rail at y = 85.25m
    rail_r = drum_r + 0.10
    for i in range(drum_segs):
        a0 = 2.0 * math.pi * i / drum_segs
        a1 = 2.0 * math.pi * (i + 1) / drum_segs
        p0 = (drum_cx + rail_r * math.cos(a0), 86.25, drum_cz + rail_r * math.sin(a0))
        p1 = (drum_cx + rail_r * math.cos(a1), 86.25, drum_cz + rail_r * math.sin(a1))
        mb.add_beam("brushed_steel", p0, p1, radius=0.05, segs=6)
        mb.add_beam("brushed_steel",
                    (drum_cx + rail_r * math.cos(a0), 85.25, drum_cz + rail_r * math.sin(a0)),
                    p0, radius=0.04, segs=6)

    # =========================================================================
    # 5. DARK LED CROWN DRUM ("JOINA") (y = 85.25m to 92.2m)
    # =========================================================================
    # Recessed plinth collar
    mb.add_oval_cylinder("dark_anodized_metal", drum_cx, 85.25, drum_cz,
                         8.5, 8.5, 8.5, 8.5, 0.85, segs=36, cap_top=True)
    # Main dark LED drum (48 segments, smooth cylindrical wrap for "JOINA" lettering)
    mb.add_oval_cylinder("joina_crown_led", drum_cx, 86.1, drum_cz,
                         9.3, 9.3, 9.3, 9.3, 5.6, segs=64, wrap_uv=True, cap_top=True, cap_bot=True)
    # Upper & lower dark bezel trim rings
    mb.add_oval_cylinder("dark_anodized_metal", drum_cx, 85.95, drum_cz,
                         9.45, 9.45, 9.45, 9.45, 0.20, segs=64)
    mb.add_oval_cylinder("dark_anodized_metal", drum_cx, 91.65, drum_cz,
                         9.45, 9.45, 9.45, 9.45, 0.35, segs=64, cap_top=True)

    # =========================================================================
    # 6. SLATTED CORE & CANTILEVERED HELIPAD DISC CANOPY (y = 92.0m to 98.4m)
    # =========================================================================
    # Inner dark core
    mb.add_oval_cylinder("dark_anodized_metal", drum_cx, 92.0, drum_cz,
                         4.8, 4.8, 4.8, 4.8, 3.8, segs=24)
    # 24 vertical cream-concrete support ribs/slats around the core
    for i in range(24):
        ang = 2.0 * math.pi * i / 24
        rx = drum_cx + 5.35 * math.cos(ang)
        rz = drum_cz + 5.35 * math.sin(ang)
        mb.add_box("cream_precast", rx, 93.9, rz, 0.34, 3.8, 0.55, 0.35)

    # Cantilevered oval/disc concrete helipad roof canopy (rx = 12.6m, rz = 11.2m)
    # 24 radial soffit ribs under cantilevered helipad canopy
    for i in range(24):
        ang = 2.0 * math.pi * i / 24
        mb.add_beam("cream_precast", (drum_cx + 5.4 * math.cos(ang), 95.6, drum_cz + 5.4 * math.sin(ang)),
                    (drum_cx + 12.1 * math.cos(ang), 96.75, drum_cz + 10.7 * math.sin(ang)), radius=0.14, segs=6)
    # Stepped beveled underside flare
    mb.add_oval_cylinder("cream_precast", drum_cx, 95.6, drum_cz,
                         6.2, 5.8, 12.2, 10.8, 1.15, segs=64, cap_bot=True)
    # Thick chamfered outer concrete rim
    mb.add_oval_cylinder("cream_precast", drum_cx, 96.75, drum_cz,
                         12.2, 10.8, 12.6, 11.2, 0.85, segs=64)
    mb.add_oval_cylinder("cream_precast", drum_cx, 97.60, drum_cz,
                         12.6, 11.2, 12.3, 10.9, 0.55, segs=64)
    # Top helipad concrete deck with "H" marking
    pos, norm, uv, idx = mb._b("helipad_concrete")
    c_idx = len(pos)
    y_top = 98.16
    pos.append(np.array([drum_cx, y_top, drum_cz]))
    norm.append(np.array([0.0, 1.0, 0.0]))
    uv.append((0.5, 0.5))
    for i in range(64):
        a = 2.0 * math.pi * i / 48
        pos.append(np.array([drum_cx + 12.2 * math.cos(a), y_top, drum_cz + 10.8 * math.sin(a)]))
        norm.append(np.array([0.0, 1.0, 0.0]))
        uv.append((0.5 + 0.48 * math.cos(a), 0.5 + 0.48 * math.sin(a)))
    for i in range(64):
        idx.extend([c_idx, c_idx + 1 + (i + 1) % 64, c_idx + 1 + i])

    # Helipad perimeter safety railing (y = 98.16m to 99.16m)
    for i in range(48):
        a0 = 2.0 * math.pi * i / 48
        a1 = 2.0 * math.pi * (i + 1) / 48
        p0 = (drum_cx + 12.0 * math.cos(a0), 99.15, drum_cz + 10.6 * math.sin(a0))
        p1 = (drum_cx + 12.0 * math.cos(a1), 99.15, drum_cz + 10.6 * math.sin(a1))
        mb.add_beam("brushed_steel", p0, p1, radius=0.05, segs=6)
        mb.add_beam("brushed_steel",
                    (drum_cx + 12.0 * math.cos(a0), 98.16, drum_cz + 10.6 * math.sin(a0)),
                    p0, radius=0.04, segs=6)

    # =========================================================================
    # 7. LATTICE STEEL COMMUNICATIONS MAST / SPIRE (y = 98.16m to 114.5m)
    # =========================================================================
    # Mast base plinth
    mb.add_box("cream_precast", drum_cx, 98.75, drum_cz, 2.4, 1.2, 2.4, 0.35)
    # 4-legged tapered lattice mast (y = 99.35m to 111.5m, 10 tiers)
    tiers = 14
    y_bot, y_top_m = 99.35, 111.55
    r_bot, r_top_m = 0.85, 0.28
    for t in range(tiers):
        f0 = t / tiers
        f1 = (t + 1) / tiers
        y0_t = y_bot + (y_top_m - y_bot) * f0
        y1_t = y_bot + (y_top_m - y_bot) * f1
        r0_t = r_bot + (r_top_m - r_bot) * f0
        r1_t = r_bot + (r_top_m - r_bot) * f1
        c0 = [
            (drum_cx - r0_t, y0_t, drum_cz - r0_t),
            (drum_cx + r0_t, y0_t, drum_cz - r0_t),
            (drum_cx + r0_t, y0_t, drum_cz + r0_t),
            (drum_cx - r0_t, y0_t, drum_cz + r0_t),
        ]
        c1 = [
            (drum_cx - r1_t, y1_t, drum_cz - r1_t),
            (drum_cx + r1_t, y1_t, drum_cz - r1_t),
            (drum_cx + r1_t, y1_t, drum_cz + r1_t),
            (drum_cx - r1_t, y1_t, drum_cz + r1_t),
        ]
        for k in range(4):
            nk = (k + 1) % 4
            # Corner leg
            mb.add_beam("brushed_steel", c0[k], c1[k], radius=0.055, segs=6)
            # Horizontal girt
            mb.add_beam("brushed_steel", c1[k], c1[nk], radius=0.035, segs=5)
            # X-bracing on face
            mb.add_beam("dark_anodized_metal", c0[k], c1[nk], radius=0.025, segs=4)
            mb.add_beam("dark_anodized_metal", c0[nk], c1[k], radius=0.025, segs=4)

    # Antenna dish platforms & microwave pods
    for py, pr in ((103.0, 1.05), (107.0, 0.85), (110.5, 0.65)):
        mb.add_oval_cylinder("dark_anodized_metal", drum_cx, py, drum_cz, pr, pr, pr, pr, 0.14, segs=16, cap_top=True, cap_bot=True)
        mb.add_oval_cylinder("brushed_steel", drum_cx + pr * 0.75, py + 0.14, drum_cz, 0.22, 0.22, 0.22, 0.22, 0.55, segs=10, cap_top=True)
        mb.add_oval_cylinder("brushed_steel", drum_cx - pr * 0.75, py + 0.14, drum_cz, 0.22, 0.22, 0.22, 0.22, 0.55, segs=10, cap_top=True)

    # Top lightning-rod finial
    mb.add_oval_cylinder("brushed_steel", drum_cx, 111.55, drum_cz, 0.10, 0.10, 0.02, 0.02, 3.2, segs=8, cap_top=True)

    mat_lib = make_joina_materials()
    tris, size_bytes, tex_count = mb.export_glb(OUT_GLB, "JoinaCityTower", mat_lib)
    print(f"Exported {OUT_GLB}: {tris:,} tris, {size_bytes / (1024*1024):.2f} MB ({size_bytes:,} bytes), {tex_count} textures")


if __name__ == "__main__":
    build_joina_city()
