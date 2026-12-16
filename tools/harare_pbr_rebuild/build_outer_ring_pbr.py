"""
Reference-locked, 1:1 meter-scale, walkable-interior architectural + embedded PBR GLB builder
for Harare's outer-ring hero landmarks (STRICTLY LOCAL):
  1. Chiremba Balancing Rocks (Epworth) — iconic banknote granite kopje + walkable timber boardwalk & stone stairs
  2. Stortford Parade Shopping Arcade (Mabelreign) — open colonnade + 4 hollow enterable retail/bakery/pharmacy rooms
  3. Mabvuku Community Hall (Mabvuku) — sunlit brick civic hall with open doors into hollow lobby, assembly hall w/ stage, & 2 side offices
  4. Marlborough Elevated Water Tower (Marlborough) — sunlit concrete/steel tower + enterable brick pump-house room & bright gravel/concrete yard

Zero dark/black ground pads. All primitives verified for outward-pointing CCW normals.
Exports 4 GLBs (12k–28k tris, 12+ PBR textures each) + exterior & cutaway interior preview PNGs.
"""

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
OUT_CHIREMBA = os.path.join(BASE_OUT, "mabvuku_tafara_epworth", "chiremba_balancing_rocks.glb")
OUT_STORTFORD = os.path.join(BASE_OUT, "mabelreign_marlborough", "stortford_parade_arcade.glb")
OUT_MABVUKU = os.path.join(BASE_OUT, "mabvuku_tafara_epworth", "mabvuku_community_hall.glb")
OUT_WATER_TOWER = os.path.join(BASE_OUT, "mabelreign_marlborough", "marlborough_water_tower.glb")

PREVIEW_DIR = os.path.join(SCRIPT_DIR, "previews_outer_ring")
FONT_DIR = "/usr/share/fonts/truetype/remy-style-packs"


def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.4):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h.astype(np.float32), strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def load_font(name: str, size: int):
    path = os.path.join(FONT_DIR, name)
    try:
        return ImageFont.truetype(path, size)
    except Exception:
        return ImageFont.load_default()


def make_hd_sign(
    text: str,
    subtitle: str = "",
    bg_rgb=(22, 54, 38),
    fg_rgb=(248, 224, 132),
    border_rgb=(218, 184, 92),
    font_name="ArchivoBlack-Regular.ttf",
    font_size=62,
    sub_size=24,
    w=1024,
    h=192,
    metallic=0.28,
    roughness=0.34,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=5)
    draw.rectangle([18, 18, w - 19, h - 19], outline=border_rgb, width=2)
    for cx in (32, w - 32):
        for cy in (32, h - 32):
            draw.ellipse([cx - 5, cy - 5, cx + 5, cy + 5], fill=border_rgb)

    font = load_font(font_name, font_size)
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1] - (18 if subtitle else 0)
    draw.text((tx + 3, ty + 3), text, fill=(14, 12, 12), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)

    if subtitle:
        sfont = load_font("Montserrat-Bold.ttf", sub_size)
        sb = draw.textbbox((0, 0), subtitle, font=sfont)
        stw, sth = sb[2] - sb[0], sb[3] - sb[1]
        stx = (w - stw) // 2 - sb[0]
        sty = ty + th + 14 - sb[1]
        draw.text((stx + 2, sty + 2), subtitle, fill=(14, 12, 12), font=sfont)
        draw.text((stx, sty), subtitle, fill=border_rgb, font=sfont)

    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.2)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.where(lum > 0.45, int(min(0.85, metallic + 0.35) * 255), int(metallic * 255)).astype(np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


class OuterRingBuilder(ArchitecturalBuilder):
    """Outward-normal-verified architectural & geological PBR mesh builder."""

    # --- OVERRIDE harare_pbr_kit.py add_cylinder & add_ring to FIX inverted normals! ---
    def add_cylinder(self, mat, cx, y0, cz, r_bot, r_top, height, segs=16, uv_scale=0.35, cap_top=True, cap_bot=False):
        y1 = y0 + height
        for i in range(segs):
            a0 = 2.0 * math.pi * i / segs
            a1 = 2.0 * math.pi * (i + 1) / segs
            p0 = (cx + r_bot * math.cos(a0), y0, cz + r_bot * math.sin(a0))
            p1 = (cx + r_bot * math.cos(a1), y0, cz + r_bot * math.sin(a1))
            p2 = (cx + r_top * math.cos(a1), y1, cz + r_top * math.sin(a1))
            p3 = (cx + r_top * math.cos(a0), y1, cz + r_top * math.sin(a0))
            # Outward winding: p1 -> p0 -> p3 -> p2 gives cross((p0-p1), (p2-p1)) = (+cos, 0, +sin)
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
            # Outer wall (outward normal)
            self.add_quad(
                mat,
                (cx + r_out * c1, y0, cz + r_out * s1),
                (cx + r_out * c0, y0, cz + r_out * s0),
                (cx + r_out * c0, y1, cz + r_out * s0),
                (cx + r_out * c1, y1, cz + r_out * s1),
                uv_scale,
            )
            # Inner wall (facing inward toward center)
            self.add_quad(
                mat,
                (cx + r_in * c0, y0, cz + r_in * s0),
                (cx + r_in * c1, y0, cz + r_in * s1),
                (cx + r_in * c1, y1, cz + r_in * s1),
                (cx + r_in * c0, y1, cz + r_in * s0),
                uv_scale,
            )
            # Top rim (+Y normal)
            self.add_quad(
                mat,
                (cx + r_in * c0, y1, cz + r_in * s0),
                (cx + r_in * c1, y1, cz + r_in * s1),
                (cx + r_out * c1, y1, cz + r_out * s1),
                (cx + r_out * c0, y1, cz + r_out * s0),
                uv_scale,
            )
            # Bottom rim (-Y normal)
            self.add_quad(
                mat,
                (cx + r_in * c0, y0, cz + r_in * s0),
                (cx + r_out * c0, y0, cz + r_out * s0),
                (cx + r_out * c1, y0, cz + r_out * s1),
                (cx + r_in * c1, y0, cz + r_in * s1),
                uv_scale,
            )

    def add_oriented_beam(self, mat, p0, p1, width, thickness, uv_scale=0.35):
        """3D beam with mathematically verified outward CCW winding on all 6 faces."""
        a = np.array(p0, dtype=float)
        b = np.array(p1, dtype=float)
        d = b - a
        length = np.linalg.norm(d)
        if length < 1e-6:
            return
        u = d / length
        ref = np.array([0.0, 1.0, 0.0]) if abs(u[1]) < 0.92 else np.array([1.0, 0.0, 0.0])
        side = np.cross(u, ref)
        side /= np.linalg.norm(side)
        up = np.cross(side, u)
        up /= np.linalg.norm(up)

        hw, ht = width * 0.5, thickness * 0.5
        a0 = a - side * hw - up * ht
        a1 = a + side * hw - up * ht
        a2 = a + side * hw + up * ht
        a3 = a - side * hw + up * ht

        b0 = b - side * hw - up * ht
        b1 = b + side * hw - up * ht
        b2 = b + side * hw + up * ht
        b3 = b - side * hw + up * ht

        # All 6 faces verified outward: (side, up, u) is right-handed
        self.add_quad(mat, a0, a1, b1, b0, uv_scale)  # -up
        self.add_quad(mat, a1, a2, b2, b1, uv_scale)  # +side
        self.add_quad(mat, a2, a3, b3, b2, uv_scale)  # +up
        self.add_quad(mat, a3, a0, b0, b3, uv_scale)  # -side
        self.add_quad(mat, a0, a3, a2, a1, uv_scale)  # -u cap
        self.add_quad(mat, b0, b1, b2, b3, uv_scale)  # +u cap

    def add_oriented_cylinder(self, mat, p0, p1, r0, r1, segs=10, uv_scale=0.35, cap_ends=False):
        a = np.array(p0, dtype=float)
        b = np.array(p1, dtype=float)
        d = b - a
        length = np.linalg.norm(d)
        if length < 1e-6:
            return
        u = d / length
        ref = np.array([0.0, 1.0, 0.0]) if abs(u[1]) < 0.92 else np.array([1.0, 0.0, 0.0])
        side = np.cross(u, ref)
        side /= np.linalg.norm(side)
        up = np.cross(side, u)
        up /= np.linalg.norm(up)

        ring0, ring1 = [], []
        for i in range(segs):
            ang = 2.0 * math.pi * i / segs
            radial = math.cos(ang) * side + math.sin(ang) * up
            ring0.append(a + radial * r0)
            ring1.append(b + radial * r1)

        for i in range(segs):
            j = (i + 1) % segs
            self.add_quad(mat, ring0[i], ring0[j], ring1[j], ring1[i], uv_scale)

        if cap_ends:
            for i in range(segs):
                j = (i + 1) % segs
                self.add_tri(mat, a, ring0[j], ring0[i], uv_scale)
                self.add_tri(mat, b, ring1[i], ring1[j], uv_scale)

    def add_torus_arc(
        self, mat, cx, cy, cz, major_r, minor_r, a_start=0.0, a_end=2.0 * math.pi, major_segs=14, minor_segs=6, uv_scale=0.5
    ):
        rings = []
        closed = abs((a_end - a_start) - 2.0 * math.pi) < 1e-4
        n_rings = major_segs if closed else major_segs + 1
        for i in range(n_rings):
            t = i / major_segs
            ang = a_start + (a_end - a_start) * t
            ca, sa = math.cos(ang), math.sin(ang)
            center = np.array([cx + major_r * ca, cy, cz + major_r * sa])
            rad_dir = np.array([ca, 0.0, sa])
            up_dir = np.array([0.0, 1.0, 0.0])
            ring = [center + minor_r * (math.cos(2.0 * math.pi * j / minor_segs) * rad_dir + math.sin(2.0 * math.pi * j / minor_segs) * up_dir) for j in range(minor_segs)]
            rings.append(ring)

        for i in range(major_segs):
            r_curr = rings[i]
            r_next = rings[(i + 1) % n_rings]
            for j in range(minor_segs):
                jn = (j + 1) % minor_segs
                self.add_quad(mat, r_curr[j], r_next[j], r_next[jn], r_curr[jn], uv_scale)

    def add_wall_with_openings(
        self,
        mat,
        axis: str,
        fixed_coord: float,
        span_start: float,
        span_end: float,
        y0: float,
        y1: float,
        thick: float = 0.26,
        openings=None,
        uv_scale=0.28,
    ):
        """
        Builds a real hollow architectural wall with true passable geometric openings (doorways & windows).
        axis='z': wall lies at z=fixed_coord, spanning x in [span_start, span_end].
        axis='x': wall lies at x=fixed_coord, spanning z in [span_start, span_end].
        openings: list of (s0, s1, oy0, oy1) in world coordinates along the span axis.
        """
        ops = sorted(openings or [], key=lambda o: o[0])
        cursor = span_start

        def emit_seg(a, b_end, ya, yb):
            if b_end - a < 1e-3 or yb - ya < 1e-3:
                return
            mid = 0.5 * (a + b_end)
            length = b_end - a
            ym = 0.5 * (ya + yb)
            yh = yb - ya
            if axis == "z":
                self.add_box(mat, mid, ym, fixed_coord, length, yh, thick, uv_scale)
            else:
                self.add_box(mat, fixed_coord, ym, mid, thick, yh, length, uv_scale)

        for s0, s1, oy0, oy1 in ops:
            s0c = max(cursor, s0)
            s1c = min(span_end, s1)
            if s0c > cursor:
                emit_seg(cursor, s0c, y0, y1)
            if s1c > s0c:
                # Sill below opening (if window)
                if oy0 > y0 + 1e-3:
                    emit_seg(s0c, s1c, y0, oy0)
                # Header / lintel above opening
                if oy1 < y1 - 1e-3:
                    emit_seg(s0c, s1c, oy1, y1)
                cursor = max(cursor, s1c)
        if span_end > cursor:
            emit_seg(cursor, span_end, y0, y1)

    def add_arch_opening(self, mat, cx, spring_y, cz, span, arch_h, wall_top_y, depth, segs=14, uv_scale=0.25):
        half_s = span * 0.5
        z0, z1 = cz - depth * 0.5, cz + depth * 0.5
        for i in range(segs):
            a0 = math.pi * i / segs
            a1 = math.pi * (i + 1) / segs
            x0, y0 = cx - half_s * math.cos(a0), spring_y + arch_h * math.sin(a0)
            x1, y1 = cx - half_s * math.cos(a1), spring_y + arch_h * math.sin(a1)
            self.add_quad(mat, (x0, y0, z1), (x1, y1, z1), (x1, wall_top_y, z1), (x0, wall_top_y, z1), uv_scale)
            self.add_quad(mat, (x1, y1, z0), (x0, y0, z0), (x0, wall_top_y, z0), (x1, wall_top_y, z0), uv_scale)
            self.add_quad(mat, (x0, y0, z0), (x1, y1, z0), (x1, y1, z1), (x0, y0, z1), uv_scale)
            self.add_quad(mat, (x0, wall_top_y, z1), (x1, wall_top_y, z1), (x1, wall_top_y, z0), (x0, wall_top_y, z0), uv_scale)

    def add_sign_board(self, mat, cx, cy, cz, w, h, facing="+z", frame_mat="dark_bronze_metal", thickness=0.12):
        if facing == "+z":
            self.add_box(frame_mat, cx, cy, cz - thickness * 0.5, w + 0.16, h + 0.16, thickness, 0.4)
            z = cz + 0.015
            self.add_quad(mat, (cx - w * 0.5, cy - h * 0.5, z), (cx + w * 0.5, cy - h * 0.5, z),
                          (cx + w * 0.5, cy + h * 0.5, z), (cx - w * 0.5, cy + h * 0.5, z), stretch_uv=True)
        elif facing == "-z":
            self.add_box(frame_mat, cx, cy, cz + thickness * 0.5, w + 0.16, h + 0.16, thickness, 0.4)
            z = cz - 0.015
            self.add_quad(mat, (cx + w * 0.5, cy - h * 0.5, z), (cx - w * 0.5, cy - h * 0.5, z),
                          (cx - w * 0.5, cy + h * 0.5, z), (cx + w * 0.5, cy + h * 0.5, z), stretch_uv=True)

    def add_organic_boulder(
        self,
        mat,
        cx,
        cy,
        cz,
        rx,
        ry,
        rz,
        seed=0,
        lat_segs=14,
        lon_segs=20,
        noise_amp=0.16,
        flat_top=0.0,
        flat_bot=0.0,
        tilt_x=0.0,
        tilt_z=0.0,
        strata=0.09,
        uv_scale=0.22,
    ):
        rng = np.random.default_rng(seed + 413)
        freqs = [(rng.uniform(1.5, 4.6), rng.uniform(1.4, 4.3), rng.uniform(1.5, 4.6), rng.uniform(0.0, 2.0 * math.pi), rng.uniform(0.25, 1.0)) for _ in range(7)]
        planes = []
        for _ in range(3):
            v = rng.normal(0.0, 1.0, 3)
            v /= np.linalg.norm(v) + 1e-8
            planes.append((v, rng.uniform(0.76, 0.94)))

        ct_x, st_x = math.cos(tilt_x), math.sin(tilt_x)
        ct_z, st_z = math.cos(tilt_z), math.sin(tilt_z)

        def eval_pt(theta, phi):
            st, ct = math.sin(theta), math.cos(theta)
            cp, sp = math.cos(phi), math.sin(phi)
            nx, ny, nz = st * cp, ct, st * sp
            disp = sum(amp * math.sin(nx * kx + ny * ky + nz * kz + ph) for kx, ky, kz, ph, amp in freqs)
            disp = (disp / 4.2) * noise_amp + strata * math.sin(ny * 7.2 + seed * 0.7) * (1.0 - abs(ny) * 0.55)
            r_mod = max(0.58, 1.0 + disp)
            ux, uy, uz = nx * r_mod, ny * r_mod, nz * r_mod

            if flat_top > 0.0 and uy > 1.0 - flat_top:
                uy = (1.0 - flat_top) + (uy - (1.0 - flat_top)) * 0.24
            if flat_bot > 0.0 and uy < -1.0 + flat_bot:
                uy = (-1.0 + flat_bot) + (uy - (-1.0 + flat_bot)) * 0.22

            u_vec = np.array([ux, uy, uz])
            for pv, d_cut in planes:
                proj = float(np.dot(u_vec, pv))
                if proj > d_cut:
                    u_vec = u_vec - pv * (proj - d_cut) * 0.62

            px, py, pz = u_vec[0] * rx, u_vec[1] * ry, u_vec[2] * rz
            x1, y1, z1 = px * ct_z - py * st_z, px * st_z + py * ct_z, pz
            x2, y2, z2 = x1, y1 * ct_x - z1 * st_x, y1 * st_x + z1 * ct_x
            return np.array([cx + x2, cy + y2, cz + z2])

        grid = []
        for i in range(lat_segs + 1):
            theta = math.pi * (0.015 + 0.97 * (i / lat_segs))
            grid.append([eval_pt(theta, 2.0 * math.pi * j / lon_segs) for j in range(lon_segs)])

        top_pole = eval_pt(0.0, 0.0)
        bot_pole = eval_pt(math.pi, 0.0)
        for j in range(lon_segs):
            jn = (j + 1) % lon_segs
            self.add_tri(mat, top_pole, grid[0][jn], grid[0][j], uv_scale)
        for i in range(lat_segs):
            for j in range(lon_segs):
                jn = (j + 1) % lon_segs
                self.add_quad(mat, grid[i][j], grid[i][jn], grid[i + 1][jn], grid[i + 1][j], uv_scale)
        for j in range(lon_segs):
            jn = (j + 1) % lon_segs
            self.add_tri(mat, bot_pole, grid[lat_segs][j], grid[lat_segs][jn], uv_scale)

    def add_bush_tree(self, bark_mat, leaf_mat, cx, y0, cz, scale=1.0, seed=0):
        rng = np.random.default_rng(seed + 91)
        p_base = (cx, y0, cz)
        p_mid = (cx + rng.uniform(-0.18, 0.18) * scale, y0 + 1.55 * scale, cz + rng.uniform(-0.18, 0.18) * scale)
        self.add_oriented_cylinder(bark_mat, p_base, p_mid, 0.22 * scale, 0.14 * scale, segs=8)
        for idx, (bx, by, bz) in enumerate(((0.95, 1.35, 0.55), (-0.85, 1.45, 0.60), (0.25, 1.60, -0.95), (-0.55, 1.25, -0.65))):
            tip = (p_mid[0] + bx * scale, p_mid[1] + by * scale, p_mid[2] + bz * scale)
            self.add_oriented_cylinder(bark_mat, p_mid, tip, 0.10 * scale, 0.05 * scale, segs=6)
            self.add_organic_boulder(
                leaf_mat, tip[0], tip[1] + 0.35 * scale, tip[2],
                rx=1.25 * scale, ry=0.72 * scale, rz=1.15 * scale,
                seed=seed * 13 + idx + 1, lat_segs=6, lon_segs=9, noise_amp=0.22, strata=0.0, uv_scale=0.45,
            )
        self.add_organic_boulder(
            leaf_mat, p_mid[0], p_mid[1] + 2.05 * scale, p_mid[2],
            rx=1.45 * scale, ry=0.75 * scale, rz=1.35 * scale,
            seed=seed * 17 + 5, lat_segs=6, lon_segs=10, noise_amp=0.22, strata=0.0, uv_scale=0.45,
        )

    def add_rich_jacaranda(self, cx, y0, cz, scale=1.0, seed=0):
        self.add_bush_tree("warm_wood", "jacaranda_canopy", cx, y0, cz, scale=scale * 1.12, seed=seed)

    def add_slatted_bench(self, cx, y0, cz, rot_90=False):
        if not rot_90:
            for i in range(4):
                self.add_box("warm_wood", cx, y0 + 0.46, cz - 0.22 + i * 0.145, 2.0, 0.045, 0.10, 0.5)
            for i in range(3):
                self.add_box("warm_wood", cx, y0 + 0.62 + i * 0.14, cz - 0.28 - i * 0.025, 2.0, 0.095, 0.045, 0.5)
            for ox in (-0.82, 0.0, 0.82):
                self.add_box("dark_bronze_metal", cx + ox, y0 + 0.23, cz + 0.22, 0.07, 0.46, 0.07, 0.5)
                self.add_box("dark_bronze_metal", cx + ox, y0 + 0.48, cz - 0.28, 0.07, 0.96, 0.07, 0.5)
                self.add_box("dark_bronze_metal", cx + ox, y0 + 0.44, cz, 0.07, 0.06, 0.58, 0.5)
        else:
            for i in range(4):
                self.add_box("warm_wood", cx - 0.22 + i * 0.145, y0 + 0.46, cz, 0.10, 0.045, 2.0, 0.5)
            for i in range(3):
                self.add_box("warm_wood", cx - 0.28 - i * 0.025, y0 + 0.62 + i * 0.14, cz, 0.045, 0.095, 2.0, 0.5)
            for oz in (-0.82, 0.0, 0.82):
                self.add_box("dark_bronze_metal", cx + 0.22, y0 + 0.23, cz + oz, 0.07, 0.46, 0.07, 0.5)
                self.add_box("dark_bronze_metal", cx - 0.28, y0 + 0.48, cz + oz, 0.07, 0.96, 0.07, 0.5)
                self.add_box("dark_bronze_metal", cx, y0 + 0.44, cz + oz, 0.58, 0.06, 0.07, 0.5)

    def add_pitched_gable_roof(self, roof_mat, trim_mat, cx, y_eave, cz, span_x, depth_z, ridge_h, overhang=0.55, thickness=0.14, uv_scale=0.32):
        hx = span_x * 0.5 + overhang
        hz = depth_z * 0.5 + overhang
        y_ridge = y_eave + ridge_h

        self.add_quad(roof_mat, (cx - hx, y_eave + thickness, cz + hz), (cx + hx, y_eave + thickness, cz + hz),
                      (cx + hx, y_ridge + thickness, cz), (cx - hx, y_ridge + thickness, cz), uv_scale)
        self.add_quad(trim_mat, (cx + hx, y_eave, cz + hz), (cx - hx, y_eave, cz + hz),
                      (cx - hx, y_ridge, cz), (cx + hx, y_ridge, cz), uv_scale)
        self.add_quad(trim_mat, (cx - hx, y_eave, cz + hz), (cx + hx, y_eave, cz + hz),
                      (cx + hx, y_eave + thickness, cz + hz), (cx - hx, y_eave + thickness, cz + hz), uv_scale)

        self.add_quad(roof_mat, (cx + hx, y_eave + thickness, cz - hz), (cx - hx, y_eave + thickness, cz - hz),
                      (cx - hx, y_ridge + thickness, cz), (cx + hx, y_ridge + thickness, cz), uv_scale)
        self.add_quad(trim_mat, (cx - hx, y_eave, cz - hz), (cx + hx, y_eave, cz - hz),
                      (cx + hx, y_ridge, cz), (cx - hx, y_ridge, cz), uv_scale)
        self.add_quad(trim_mat, (cx + hx, y_eave, cz - hz), (cx - hx, y_eave, cz - hz),
                      (cx - hx, y_eave + thickness, cz - hz), (cx + hx, y_eave + thickness, cz - hz), uv_scale)

        for sign_x in (-1.0, 1.0):
            ex = cx + sign_x * hx
            if sign_x > 0:
                self.add_quad(trim_mat, (ex, y_eave, cz + hz), (ex, y_eave + thickness, cz + hz),
                              (ex, y_ridge + thickness, cz), (ex, y_ridge, cz), uv_scale)
                self.add_quad(trim_mat, (ex, y_ridge, cz), (ex, y_ridge + thickness, cz),
                              (ex, y_eave + thickness, cz - hz), (ex, y_eave, cz - hz), uv_scale)
            else:
                self.add_quad(trim_mat, (ex, y_eave + thickness, cz + hz), (ex, y_eave, cz + hz),
                              (ex, y_ridge, cz), (ex, y_ridge + thickness, cz), uv_scale)
                self.add_quad(trim_mat, (ex, y_ridge + thickness, cz), (ex, y_ridge, cz),
                              (ex, y_eave, cz - hz), (ex, y_eave + thickness, cz - hz), uv_scale)

        self.add_box(trim_mat, cx, y_ridge + thickness + 0.08, cz, hx * 2.0 + 0.08, 0.16, 0.30, 0.5)

    def add_corrugated_ribs(self, mat, cx, y_eave, cz, span_x, depth_z, ridge_h, overhang=0.55, thickness=0.14, n_ribs=28):
        hx = span_x * 0.5 + overhang
        hz = depth_z * 0.5 + overhang
        y_ridge = y_eave + ridge_h + thickness + 0.025
        y_low = y_eave + thickness + 0.025
        for rx in np.linspace(cx - hx + 0.25, cx + hx - 0.25, n_ribs):
            self.add_oriented_beam(mat, (rx, y_low, cz + hz), (rx, y_ridge, cz), 0.055, 0.055, 0.5)
            self.add_oriented_beam(mat, (rx, y_low, cz - hz), (rx, y_ridge, cz), 0.055, 0.055, 0.5)


# ==============================================================================
# SUNLIT CUSTOM PBR MATERIALS (ZERO DARK/BLACK GROUND PADS!)
# ==============================================================================

def make_outer_ring_custom_materials(size: int = 512):
    rng = np.random.default_rng(774)
    y, x = np.mgrid[0:size, 0:size]
    mats = {}

    # 1. Sunlit Weathered Tower Concrete (bright warm light-grey concrete)
    n1 = rng.normal(0.0, 0.026, (size, size))
    lift = ((y % 64) < 2).astype(np.float32)
    streak = 0.06 * (np.sin(x * 0.11 + np.cos(x * 0.03) * 3.0) * 0.5 + 0.5) * (y / float(size))
    base = 0.80 + n1 - 0.07 * lift - streak
    alb = np.stack([base * 1.01, base * 0.99, base * 0.94], axis=-1)
    mats["tower_concrete"] = pack_pbr(alb, 0.72 + n1 * 1.8 - 0.32 * lift, np.clip(0.76 + n1, 0.60, 0.92), np.zeros((size, size)), 2.5)

    # 2. Bright Sunlit Gravel & Crushed Stone Yard (warm buff-grey, NO black pad!)
    gn = rng.normal(0.0, 0.055, (size, size))
    pebble = (rng.random((size, size)) > 0.72).astype(np.float32) * 0.08
    alb = np.stack([0.74 + gn + pebble, 0.70 + gn + pebble * 0.9, 0.62 + gn + pebble * 0.7], axis=-1)
    mats["bright_gravel"] = pack_pbr(alb, 0.55 + gn * 3.2 + pebble * 2.0, np.full((size, size), 0.90), np.zeros((size, size)), 2.8)

    # 3. Sunlit Pale Concrete Apron / Forecourt (bright warm concrete slabs)
    jn = ((x % 128) < 2) | ((y % 128) < 2)
    cn = rng.normal(0.0, 0.022, (size, size))
    cb = np.where(jn, 0.52, 0.76 + cn)
    alb = np.stack([cb * 1.02, cb * 0.99, cb * 0.93], axis=-1)
    mats["sunlit_concrete"] = pack_pbr(alb, np.where(jn, 0.30, 0.74 + cn * 1.8), np.full((size, size), 0.82), np.zeros((size, size)), 2.2)

    # 4. Dry Zimbabwean Savanna Grass & Golden-Ochre Kopje Ground (bright warm natural earth!)
    sn = rng.normal(0.0, 0.045, (size, size))
    swirl = 0.5 + 0.5 * np.sin(x * 0.025 + np.cos(y * 0.03) * 1.6)
    grass = (rng.random((size, size)) > 0.42).astype(np.float32) * (0.45 + 0.55 * swirl)
    r = 0.68 + sn - 0.14 * grass
    g = 0.60 + sn * 0.8 + 0.06 * grass
    b = 0.38 + sn * 0.5 - 0.10 * grass
    alb = np.stack([r, g, b], axis=-1)
    mats["savanna_ground"] = pack_pbr(alb, 0.52 + sn * 2.6 + grass * 0.22, np.full((size, size), 0.92), np.zeros((size, size)), 2.6)

    # 5. Warm Grey-Ochre Zimbabwean Granite (Chiremba Balancing Rocks primary rock)
    g1 = rng.normal(0.0, 0.042, (size, size))
    vein = 0.06 * np.sin(y * 0.055 + np.sin(x * 0.04) * 2.2)
    speck = (rng.random((size, size)) > 0.86).astype(np.float32) * -0.09
    crack = (np.abs(np.sin(y * 0.032 + x * 0.014 + np.cos(x * 0.045))) < 0.022).astype(np.float32)
    gb = 0.64 + g1 + vein * 0.45 + speck - 0.20 * crack
    alb = np.stack([gb * 1.07, gb * 1.01, gb * 0.90], axis=-1)
    mats["weathered_granite"] = pack_pbr(alb, 0.70 + g1 * 2.4 + vein - 0.50 * crack, np.clip(0.84 + g1, 0.68, 0.95), np.zeros((size, size)), 3.2)

    # 6. Lichen-Crusted Epworth Granite (Warm Ochre-Orange & Sage Lichen on Warm Granite)
    ln = rng.normal(0.0, 0.038, (size, size))
    blob1 = np.sin(x * 0.035 + 1.1) * np.cos(y * 0.042 - 0.4) + 0.5 * np.sin((x + y) * 0.06)
    blob2 = np.cos(x * 0.05 - 0.7) * np.sin(y * 0.038 + 0.9)
    orange_lichen = blob1 > 0.44
    sage_lichen = (blob2 > 0.52) & (~orange_lichen)
    base_g = 0.60 + ln
    r = np.where(orange_lichen, 0.78 + ln, np.where(sage_lichen, 0.56 + ln, base_g * 1.06))
    g = np.where(orange_lichen, 0.54 + ln, np.where(sage_lichen, 0.64 + ln, base_g * 1.00))
    b = np.where(orange_lichen, 0.24 + ln, np.where(sage_lichen, 0.46 + ln, base_g * 0.90))
    alb = np.stack([r, g, b], axis=-1)
    mats["lichen_granite"] = pack_pbr(alb, 0.68 + ln * 2.5 + np.where(orange_lichen | sage_lichen, 0.10, 0.0), np.full((size, size), 0.88), np.zeros((size, size)), 3.0)

    # 7. Sunlit Kopje Bedrock Granite (warm medium grey-buff dwala rock)
    dn = rng.normal(0.0, 0.036, (size, size))
    wash = 0.05 * np.sin(x * 0.06) * (y / float(size))
    db = 0.52 + dn - wash
    alb = np.stack([db * 1.05, db * 1.00, db * 0.92], axis=-1)
    mats["bedrock_granite"] = pack_pbr(alb, 0.66 + dn * 2.5, np.full((size, size), 0.86), np.zeros((size, size)), 3.0)

    # 8. Zimbabwean Msasa / Kopje Bush Foliage (sunlit olive-green + russet msasa tips)
    fn = rng.normal(0.0, 0.055, (size, size))
    msasa_tip = (rng.random((size, size)) > 0.78).astype(np.float32)
    r = 0.28 + fn * 0.7 + 0.24 * msasa_tip
    g = 0.46 + fn + 0.06 * msasa_tip
    b = 0.18 + fn * 0.5 - 0.02 * msasa_tip
    alb = np.stack([r, g, b], axis=-1)
    mats["bush_foliage"] = pack_pbr(alb, 0.55 + fn * 2.4, np.full((size, size), 0.84), np.zeros((size, size)), 2.5)

    # 9. Galvanized Chain-Link Fence Mesh
    d1 = np.abs(((x + y) % 24) - 12) < 2
    d2 = np.abs(((x - y) % 24) - 12) < 2
    wire = d1 | d2
    wn = rng.normal(0.0, 0.02, (size, size))
    alb = np.stack([
        np.where(wire, 0.70 + wn, 0.42),
        np.where(wire, 0.72 + wn, 0.44),
        np.where(wire, 0.74 + wn, 0.43),
    ], axis=-1)
    mats["fence_mesh"] = pack_pbr(alb, np.where(wire, 0.85, 0.25), np.where(wire, 0.34, 0.88), np.where(wire, 0.82, 0.05), 2.8)

    # 10. Safety Red/White Aviation & Pump Steel
    band = ((y // 64) % 2) == 0
    sn2 = rng.normal(0.0, 0.015, (size, size))
    alb = np.stack([
        np.where(band, 0.80 + sn2, 0.92 + sn2),
        np.where(band, 0.18 + sn2, 0.91 + sn2),
        np.where(band, 0.15 + sn2, 0.88 + sn2),
    ], axis=-1)
    mats["safety_steel"] = pack_pbr(alb, 0.55 + sn2 * 2.0, np.full((size, size), 0.34), np.full((size, size), 0.58), 1.6)

    # 11. Industrial Pump Blue-Teal Enamel Steel (for pump-house centrifugal pumps)
    pn = rng.normal(0.0, 0.018, (size, size))
    alb = np.stack([0.16 + pn, 0.42 + pn, 0.56 + pn], axis=-1)
    mats["pump_enamel"] = pack_pbr(alb, 0.55 + pn * 1.6, np.full((size, size), 0.28), np.full((size, size), 0.72), 1.6)

    # 12. Classic 1950s Harare Cream Stucco Plaster
    st = rng.normal(0.0, 0.020, (size, size))
    weath = 0.035 * (y / float(size)) * (0.5 + 0.5 * np.sin(x * 0.05))
    alb = np.stack([0.90 + st - weath, 0.85 + st - weath, 0.74 + st - weath], axis=-1)
    mats["cream_stucco"] = pack_pbr(alb, 0.60 + st * 2.2, np.clip(0.82 + st, 0.68, 0.94), np.zeros((size, size)), 1.9)

    # 13. 1950s Speckled Terrazzo Floor (Arcade & Retail Interiors)
    grid_t = (x % 128 < 2) | (y % 128 < 2)
    chip1 = rng.random((size, size)) > 0.90
    chip2 = rng.random((size, size)) > 0.92
    tn = rng.normal(0.0, 0.015, (size, size))
    r = np.where(grid_t, 0.66, np.where(chip1, 0.44, np.where(chip2, 0.74, 0.82 + tn)))
    g = np.where(grid_t, 0.60, np.where(chip1, 0.42, np.where(chip2, 0.60, 0.79 + tn)))
    b = np.where(grid_t, 0.44, np.where(chip1, 0.40, np.where(chip2, 0.48, 0.73 + tn)))
    alb = np.stack([r, g, b], axis=-1)
    mats["terrazzo_floor"] = pack_pbr(alb, np.where(grid_t, 0.35, 0.76 + tn), np.where(grid_t, 0.30, 0.28), np.where(grid_t, 0.70, 0.04), 1.6)

    # 14. Striped Retro Shop Awning (Forest Green & Cream)
    stripe = ((x // 32) % 2) == 0
    weave = rng.normal(0.0, 0.02, (size, size))
    alb = np.stack([
        np.where(stripe, 0.16 + weave, 0.90 + weave),
        np.where(stripe, 0.44 + weave, 0.86 + weave),
        np.where(stripe, 0.26 + weave, 0.74 + weave),
    ], axis=-1)
    mats["awning_stripe"] = pack_pbr(alb, 0.60 + weave * 2.2, np.full((size, size), 0.84), np.zeros((size, size)), 2.0)

    # 15. Oxide-Red Corrugated Iron Roof (Classic Harare Civic Hall)
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    rn = rng.normal(0.0, 0.022, (size, size))
    alb = np.stack([0.62 + 0.12 * rib + rn, 0.25 + 0.06 * rib + rn * 0.5, 0.20 + 0.05 * rib + rn * 0.4], axis=-1)
    mats["red_corrugated_roof"] = pack_pbr(alb, 0.30 + 0.55 * rib, np.clip(0.50 + rn, 0.35, 0.75), np.full((size, size), 0.40), 3.0)

    # 16. Terracotta Quarry Tile Veranda & Lobby Floor
    qt_m = (x % 64 < 3) | (y % 64 < 3)
    qv = rng.normal(0.0, 0.03, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    qn = rng.normal(0.0, 0.015, (size, size))
    alb = np.stack([
        np.where(qt_m, 0.42, 0.68 + qv + qn),
        np.where(qt_m, 0.40, 0.37 + qv * 0.6 + qn),
        np.where(qt_m, 0.36, 0.26 + qv * 0.4 + qn),
    ], axis=-1)
    mats["veranda_tile"] = pack_pbr(alb, np.where(qt_m, 0.25, 0.78 + qn), np.where(qt_m, 0.88, 0.50), np.zeros((size, size)), 2.4)

    # 17. Polished Hardwood Hall Floor (Mabvuku Assembly Hall & Stage)
    plank_y = (y % 32) < 2
    plank_x = ((x + ((y // 32) % 2) * 128) % 256) < 2
    seam = plank_y | plank_x
    gv = rng.normal(0.0, 0.025, (16, 4))[(y // 32) % 16, (x // 128) % 4]
    wg = 0.025 * np.sin(x * 0.09 + y * 0.02)
    alb = np.stack([
        np.where(seam, 0.28, 0.60 + gv + wg),
        np.where(seam, 0.20, 0.42 + gv * 0.7 + wg * 0.7),
        np.where(seam, 0.12, 0.24 + gv * 0.4 + wg * 0.4),
    ], axis=-1)
    mats["hall_parquet"] = pack_pbr(alb, np.where(seam, 0.30, 0.78 + wg), np.full((size, size), 0.38), np.zeros((size, size)), 2.0)

    # 18. Civic Noticeboard / Gauge Panel
    img = Image.new("RGB", (512, 256), (156, 114, 72))
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, 503, 247], outline=(62, 42, 26), width=10)
    for x0, y0, x1, y1, bg, hdr in [
        (30, 32, 130, 145, (242, 236, 214), (35, 96, 54)),
        (150, 28, 258, 132, (248, 224, 136), (156, 42, 34)),
        (276, 36, 378, 152, (230, 240, 248), (28, 68, 124)),
        (396, 30, 480, 136, (245, 240, 228), (48, 48, 52)),
        (44, 162, 182, 228, (238, 244, 224), (36, 92, 50)),
        (206, 154, 344, 226, (248, 234, 212), (146, 54, 30)),
        (366, 156, 476, 224, (234, 236, 242), (42, 56, 98)),
    ]:
        draw.rectangle([x0, y0, x1, y1], fill=bg, outline=(120, 110, 96), width=2)
        draw.rectangle([x0 + 6, y0 + 6, x1 - 6, y0 + 22], fill=hdr)
        for ly in range(y0 + 30, y1 - 8, 10):
            draw.line([(x0 + 8, ly), (x1 - 10, ly)], fill=(95, 95, 95), width=2)
    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal((arr.mean(axis=-1) / 255.0).astype(np.float32), 1.6)
    mr = np.stack([np.full((256, 512), 255, np.uint8), np.full((256, 512), 180, np.uint8), np.zeros((256, 512), np.uint8)], axis=-1)
    mats["notice_board"] = (png_bytes(arr), png_bytes(nrm), png_bytes(mr))

    return mats


# ==============================================================================
# 1. CHIREMBA BALANCING ROCKS (EPWORTH) — Iconic Banknote Kopje + Walkable Boardwalk
# ==============================================================================

def build_chiremba_balancing_rocks(base_mats, custom_mats):
    b = OuterRingBuilder()
    for k in ("weathered_granite", "lichen_granite", "bedrock_granite", "savanna_ground", "bush_foliage"):
        b.register_custom_material(k, custom_mats[k])
    b.register_custom_material(
        "chiremba_plaque",
        make_hd_sign(
            "CHIREMBA BALANCING ROCKS",
            subtitle="EPWORTH NATIONAL MONUMENT  •  ZIMBABWE",
            bg_rgb=(54, 40, 26),
            fg_rgb=(244, 206, 118),
            border_rgb=(218, 178, 88),
            font_name="Cinzel-Bold.ttf",
            font_size=48,
            sub_size=22,
            metallic=0.62,
            roughness=0.32,
        ),
    )

    # 1. Sunlit Golden-Ochre Savanna Grass & Granite Kopje Bedrock (NO dark/black pad!)
    b.add_box("savanna_ground", 0.0, 0.05, 0.5, 28.0, 0.10, 26.0, 0.14)
    # Natural undulating warm granite whaleback (dwala) bedrock dome
    base_domes = [
        ("bedrock_granite", 0.0, 0.52, -2.5, 11.2, 1.45, 8.6, 101, 12, 18, 0.12, 0.36, 0.52),
        ("weathered_granite", -6.5, 0.40, -1.0, 6.0, 1.10, 5.5, 102, 10, 16, 0.14, 0.32, 0.52),
        ("weathered_granite", 6.6, 0.44, -2.6, 5.8, 1.18, 5.4, 103, 10, 16, 0.14, 0.32, 0.52),
        ("bedrock_granite", 1.0, 0.28, 3.2, 7.6, 0.80, 4.6, 104, 10, 16, 0.12, 0.42, 0.52),
    ]
    for mat, cx, cy, cz, rx, ry, rz, sd, la, lo, na, ft, fb in base_domes:
        b.add_organic_boulder(mat, cx, cy, cz, rx, ry, rz, seed=sd, lat_segs=la, lon_segs=lo, noise_amp=na, flat_top=ft, flat_bot=fb)

    # 2. ICONIC BANKNOTE HERO BALANCING FORMATION (5-tier stacked Zimbabwean kopje silhouette)
    # Tier 1: Massive rounded-angular granite base boulder seated on bedrock
    b.add_organic_boulder(
        "weathered_granite", -0.5, 2.95, -3.2,
        rx=4.5, ry=2.30, rz=3.7,
        seed=201, lat_segs=16, lon_segs=22, noise_amp=0.16, flat_top=0.24, flat_bot=0.25, tilt_z=0.04, strata=0.10,
    )
    # Tier 2: Broad overhanging lichen-crusted slab boulder
    b.add_organic_boulder(
        "lichen_granite", -0.25, 5.55, -3.1,
        rx=3.45, ry=1.38, rz=2.70,
        seed=202, lat_segs=14, lon_segs=20, noise_amp=0.17, flat_top=0.28, flat_bot=0.24, tilt_z=-0.06, strata=0.11,
    )
    # Tier 3: Iconic pinched balancing neck stone (gravity-defying waist)
    b.add_organic_boulder(
        "bedrock_granite", -0.10, 7.15, -3.05,
        rx=1.50, ry=0.92, rz=1.38,
        seed=203, lat_segs=12, lon_segs=16, noise_amp=0.17, flat_top=0.22, flat_bot=0.22, tilt_x=0.05, strata=0.07,
    )
    # Tier 4: Massive horizontal cantilevered balancing capstone (classic banknote boulder!)
    b.add_organic_boulder(
        "lichen_granite", 0.30, 8.85, -3.0,
        rx=4.25, ry=1.50, rz=2.60,
        seed=204, lat_segs=16, lon_segs=22, noise_amp=0.16, flat_top=0.24, flat_bot=0.22, tilt_z=0.07, tilt_x=-0.04, strata=0.12,
    )
    # Tier 5: Perched crown boulder balanced atop the capstone
    b.add_organic_boulder(
        "weathered_granite", -0.40, 10.75, -2.95,
        rx=2.00, ry=1.20, rz=1.60,
        seed=205, lat_segs=14, lon_segs=18, noise_amp=0.18, flat_top=0.15, flat_bot=0.26, tilt_z=-0.10, strata=0.08,
    )

    # 3. Companion East 3-Tier Stack & West 2-Tier Outcrop
    b.add_organic_boulder("bedrock_granite", 6.3, 2.40, -3.6, 3.15, 1.88, 2.85, seed=301, lat_segs=14, lon_segs=18, noise_amp=0.17, flat_top=0.20, flat_bot=0.25, tilt_z=-0.05)
    b.add_organic_boulder("weathered_granite", 6.0, 4.72, -3.5, 2.40, 1.26, 2.18, seed=302, lat_segs=12, lon_segs=18, noise_amp=0.18, flat_top=0.24, flat_bot=0.22, tilt_z=0.08)
    b.add_organic_boulder("lichen_granite", 6.4, 6.62, -3.4, 2.90, 1.22, 1.98, seed=303, lat_segs=14, lon_segs=18, noise_amp=0.17, flat_top=0.18, flat_bot=0.24, tilt_z=-0.08)

    b.add_organic_boulder("weathered_granite", -7.1, 2.18, -2.2, 2.85, 1.68, 2.65, seed=401, lat_segs=12, lon_segs=18, noise_amp=0.17, flat_top=0.22, flat_bot=0.25)
    b.add_organic_boulder("lichen_granite", -6.6, 4.30, -2.1, 2.50, 1.24, 1.98, seed=402, lat_segs=12, lon_segs=18, noise_amp=0.18, flat_top=0.16, flat_bot=0.24, tilt_z=0.11)

    # 4. Natural Talus Boulders framing the kopje
    talus = [
        ("weathered_granite", -9.2, 1.15, 1.8, 1.85, 1.10, 1.65, 501),
        ("lichen_granite", -4.5, 1.05, 1.2, 1.45, 0.92, 1.35, 502),
        ("bedrock_granite", 3.8, 1.12, 0.8, 1.75, 1.05, 1.50, 503),
        ("weathered_granite", 8.9, 1.25, 0.6, 2.05, 1.18, 1.75, 504),
        ("lichen_granite", 9.6, 0.95, 4.2, 1.55, 0.88, 1.40, 505),
        ("bedrock_granite", -8.8, 0.90, 5.4, 1.65, 0.85, 1.45, 506),
        ("weathered_granite", 2.8, 1.65, -7.2, 2.65, 1.55, 2.15, 507),
        ("lichen_granite", -3.8, 1.80, -7.4, 2.85, 1.65, 2.25, 508),
    ]
    for mat, cx, cy, cz, rx, ry, rz, sd in talus:
        b.add_organic_boulder(mat, cx, cy, cz, rx, ry, rz, seed=sd, lat_segs=10, lon_segs=14, noise_amp=0.19, flat_bot=0.28)

    # 5. Walkable Stone Stairs (1:1 scale: 2.6m wide, 0.14m rise, 0.48m tread) leading onto Timber Boardwalk
    n_steps = 12
    for si in range(n_steps):
        t = si / (n_steps - 1)
        sx = -3.4 * (1.0 - t) + 0.0 * t + 0.55 * math.sin(t * math.pi)
        sz = 11.4 - t * 4.8
        sy = 0.12 + t * 1.52
        b.add_box("paving_stone", sx, sy, sz, 2.65, 0.22, 0.68, 0.45)
        b.add_box("bedrock_granite", sx - 1.42, sy + 0.08, sz, 0.24, 0.34, 0.70, 0.4)
        b.add_box("bedrock_granite", sx + 1.42, sy + 0.08, sz, 0.24, 0.34, 0.70, 0.4)
    b.add_box("paving_stone", -3.4, 0.12, 12.1, 4.4, 0.16, 1.9, 0.35)

    # 6. Walkable Elevated Timber Viewing Boardwalk (9.2m x 3.8m at y=1.68m, completely clear walkable deck!)
    ov_x, ov_y, ov_z = 0.0, 1.68, 4.75
    ov_w, ov_d = 9.2, 3.8
    for px in (-4.2, -1.4, 1.4, 4.2):
        for pz in (ov_z - 1.55, ov_z + 1.55):
            b.add_box("bedrock_granite", ov_x + px, (ov_y - 0.16) * 0.5, pz, 0.46, ov_y - 0.16, 0.46, 0.35)
        b.add_box("warm_wood", ov_x + px, ov_y - 0.12, ov_z, 0.18, 0.22, ov_d, 0.4)
    # Individual boardwalk planks
    for pi in range(16):
        pz = (ov_z - ov_d * 0.5 + 0.12) + pi * ((ov_d - 0.24) / 15.0)
        b.add_box("warm_wood", ov_x, ov_y + 0.04, pz, ov_w, 0.08, 0.21, 0.45)

    # Timber safety railings along rock-facing (-Z) edge and sides; open central entry at +Z for stairs
    rail_h = 1.08
    for px in np.linspace(ov_x - ov_w * 0.5 + 0.15, ov_x + ov_w * 0.5 - 0.15, 9):
        b.add_box("warm_wood", px, ov_y + rail_h * 0.5, ov_z - ov_d * 0.5 + 0.12, 0.13, rail_h, 0.13, 0.5)
        b.add_box("dark_bronze_metal", px, ov_y + rail_h + 0.03, ov_z - ov_d * 0.5 + 0.12, 0.16, 0.05, 0.16, 0.5)
    for ry in (0.52, rail_h - 0.04):
        b.add_box("warm_wood", ov_x, ov_y + ry, ov_z - ov_d * 0.5 + 0.12, ov_w - 0.15, 0.09, 0.11, 0.45)
    for sx in (ov_x - ov_w * 0.5 + 0.15, ov_x + ov_w * 0.5 - 0.15):
        for pz in (ov_z, ov_z + ov_d * 0.5 - 0.12):
            b.add_box("warm_wood", sx, ov_y + rail_h * 0.5, pz, 0.13, rail_h, 0.13, 0.5)
        for ry in (0.52, rail_h - 0.04):
            b.add_box("warm_wood", sx, ov_y + ry, ov_z, 0.11, 0.09, ov_d - 0.15, 0.45)
    for rx0, rx1 in ((-4.45, -1.45), (1.45, 4.45)):
        mx = (rx0 + rx1) * 0.5
        b.add_box("warm_wood", rx1 if rx1 < 0 else rx0, ov_y + rail_h * 0.5, ov_z + ov_d * 0.5 - 0.12, 0.13, rail_h, 0.13, 0.5)
        for ry in (0.52, rail_h - 0.04):
            b.add_box("warm_wood", mx, ov_y + ry, ov_z + ov_d * 0.5 - 0.12, abs(rx1 - rx0), 0.09, 0.11, 0.45)

    # Slatted benches on boardwalk flanks
    b.add_slatted_bench(-3.1, ov_y + 0.08, ov_z + 0.85, rot_90=False)
    b.add_slatted_bench(3.1, ov_y + 0.08, ov_z + 0.85, rot_90=False)

    # 7. Heritage Plaque Plinth (`CHIREMBA BALANCING ROCKS`)
    pl_x, pl_z = 3.5, 9.2
    b.add_box("bedrock_granite", pl_x, 0.22, pl_z, 3.4, 0.44, 1.35, 0.35)
    b.add_box("weathered_granite", pl_x, 1.05, pl_z, 2.95, 1.25, 0.85, 0.35)
    b.add_box("bedrock_granite", pl_x, 1.74, pl_z, 3.15, 0.14, 0.98, 0.35)
    b.add_sign_board("chiremba_plaque", pl_x, 1.15, pl_z + 0.45, 2.65, 0.62, facing="+z")

    # 8. Msasa Bush Trees & Blooming Jacarandas surrounding the kopje
    for tx, ty, tz, sc, sd in (
        (-10.0, 0.10, -1.2, 1.08, 11),
        (9.8, 0.10, -2.0, 1.12, 12),
        (-5.4, 0.35, -7.8, 1.15, 13),
        (5.5, 0.35, -7.5, 1.02, 14),
        (7.8, 0.10, 6.4, 0.94, 15),
    ):
        b.add_bush_tree("warm_wood", "bush_foliage", tx, ty, tz, scale=sc, seed=sd)
    b.add_rich_jacaranda(-8.4, 0.10, 9.6, scale=1.00, seed=21)
    b.add_rich_jacaranda(8.6, 0.10, 9.8, scale=0.95, seed=22)

    return b.export_glb(OUT_CHIREMBA, "ChirembaBalancingRocks", base_mats)


# ==============================================================================
# 2. STORTFORD PARADE SHOPPING ARCADE — Open Colonnade + 4 Hollow Enterable Shops
# ==============================================================================

def build_stortford_parade_arcade(base_mats, custom_mats):
    b = OuterRingBuilder()
    for k in ("cream_stucco", "terrazzo_floor", "awning_stripe", "sunlit_concrete", "savanna_ground"):
        b.register_custom_material(k, custom_mats[k])

    b.register_custom_material(
        "stortford_main_sign",
        make_hd_sign(
            "STORTFORD PARADE",
            subtitle="MABELREIGN  •  EST. 1953",
            bg_rgb=(24, 58, 42),
            fg_rgb=(248, 224, 148),
            border_rgb=(220, 188, 102),
            font_size=64,
            sub_size=26,
        ),
    )
    shop_specs = [
        ("shop_sign_1", "MABELREIGN PHARMACY", (18, 66, 82), (242, 246, 248)),
        ("shop_sign_2", "STORTFORD BAKERY", (112, 42, 28), (248, 228, 168)),
        ("shop_sign_3", "PARADE HARDWARE", (36, 46, 62), (246, 206, 82)),
        ("shop_sign_4", "SUBURBAN GROCERS", (32, 74, 38), (246, 238, 202)),
    ]
    for sname, stext, sbg, sfg in shop_specs:
        b.register_custom_material(sname, make_hd_sign(stext, bg_rgb=sbg, fg_rgb=sfg, border_rgb=sfg, font_size=46, w=768, h=144))

    # 1. Bright Sunlit Forecourt & Raised Interlocking Promenade (ZERO dark/black pads!)
    b.add_box("sunlit_concrete", 0.0, 0.04, 3.8, 38.0, 0.08, 20.0, 0.18)
    b.add_box("paving_stone", 0.0, 0.11, 2.2, 35.6, 0.14, 12.6, 0.28)
    b.add_box("board_concrete", 0.0, 0.12, 8.55, 35.8, 0.16, 0.26, 0.35)
    # Continuous walkable speckled terrazzo floor across colonnade AND all 4 interior shop rooms!
    b.add_box("terrazzo_floor", 0.0, 0.20, -1.6, 31.6, 0.08, 10.6, 0.35)

    # 2. HOLLOW GROUND-FLOOR SHELL: 4 Enterable Retail Rooms (each 7.6m wide x 6.8m deep x 3.6m high)
    # Interior Z runs from -6.6m (rear wall) to +0.2m (front shopfront wall), clear height y=0.24 to y=3.85
    shop_z_front = 0.20
    shop_z_back = -6.60
    gf_y0, gf_y1 = 0.24, 3.85
    room_w = 7.60
    room_xs = [-11.4, -3.8, 3.8, 11.4]  # 4 spacious 7.6m x 6.8m walkable rooms

    # Rear solid brick/plaster wall & outer left/right gable end walls (split lower/upper for crisp cutaways)
    for y_lo, y_hi in ((gf_y0, 2.55), (2.55, gf_y1)):
        ym, yh = 0.5 * (y_lo + y_hi), y_hi - y_lo
        b.add_box("terracotta_brick", 0.0, ym, shop_z_back, 30.6, yh, 0.30, 0.28)
        b.add_box("cream_stucco", 0.0, ym, shop_z_back + 0.18, 30.2, yh, 0.08, 0.28)
        for sx in (-15.2, 15.2):
            b.add_box("terracotta_brick", sx, ym, -3.2, 0.30, yh, 6.90, 0.28)
            b.add_box("cream_stucco", sx + (-0.18 if sx > 0 else 0.18), ym, -3.2, 0.08, yh, 6.60, 0.28)
        for px in (-7.6, 0.0, 7.6):
            b.add_box("cream_stucco", px, ym, -3.2, 0.24, yh, 6.75, 0.28)

    # Front shopfront wall WITH 2.4m WIDE x 2.5m TALL OPEN WALK-IN DOORWAYS + recessed display windows!
    front_openings = []
    for idx, rx in enumerate(room_xs):
        # 2.4m wide open walk-in doorway on right side of each shop: [rx + 0.8, rx + 3.2], y=[0.24, 2.74]
        front_openings.append((rx + 0.80, rx + 3.20, gf_y0, 2.74))
        # Large display window opening on left side of each shop: [rx - 3.3, rx + 0.3], y=[0.95, 3.15]
        front_openings.append((rx - 3.30, rx + 0.30, 0.95, 3.15))

    b.add_wall_with_openings("terracotta_brick", "z", shop_z_front, -15.2, 15.2, gf_y0, gf_y1, thick=0.28, openings=front_openings, uv_scale=0.30)

    # Shopfront window frames, open door frames, signs, striped awnings & WALKABLE ROOM INTERIORS!
    for idx, rx in enumerate(room_xs):
        # Display window frame & mullions (glass pane recessed slightly so you see the interior counters!)
        wx = rx - 1.50
        b.add_box("brushed_steel", wx, 0.96, shop_z_front + 0.02, 3.62, 0.08, 0.16, 0.5)
        b.add_box("brushed_steel", wx, 3.14, shop_z_front + 0.02, 3.62, 0.08, 0.16, 0.5)
        for mx in (-1.78, -0.60, 0.60, 1.78):
            b.add_box("brushed_steel", wx + mx, 2.05, shop_z_front + 0.02, 0.07, 2.20, 0.14, 0.5)

        # Open 2.4m doorway frame (completely clear walk-in path!) with swung-open door leaves on hinges
        dx = rx + 2.00
        b.add_box("dark_bronze_metal", dx, 2.76, shop_z_front, 2.48, 0.08, 0.32, 0.5)
        b.add_box("dark_bronze_metal", dx - 1.22, 1.49, shop_z_front, 0.08, 2.52, 0.32, 0.5)
        b.add_box("dark_bronze_metal", dx + 1.22, 1.49, shop_z_front, 0.08, 2.52, 0.32, 0.5)
        # Double glass doors swung open inward into the shop so doorway is 100% passable
        b.add_box("warm_wood", dx - 1.15, 1.46, shop_z_front - 0.58, 0.07, 2.40, 1.05, 0.45)
        b.add_box("warm_wood", dx + 1.15, 1.46, shop_z_front - 0.58, 0.07, 2.40, 1.05, 0.45)

        # Individual shop sign above bay + striped awning
        b.add_sign_board(shop_specs[idx][0], rx, 3.52, shop_z_front + 0.20, 4.4, 0.56, facing="+z")
        ax0, ax1 = rx - 3.35, rx + 0.40
        b.add_quad("awning_stripe", (ax0, 2.78, shop_z_front + 1.45), (ax1, 2.78, shop_z_front + 1.45),
                   (ax1, 3.40, shop_z_front + 0.16), (ax0, 3.40, shop_z_front + 0.16), 0.55)
        b.add_box("awning_stripe", 0.5 * (ax0 + ax1), 2.68, shop_z_front + 1.45, ax1 - ax0, 0.20, 0.05, 0.6)

        # --- WALKABLE INTERIOR FURNISHINGS (plenty of 2.5m+ clear floor space!) ---
        # Ceiling light strips inside each room
        b.add_box("curtain_glass_gold", rx, 3.74, -3.2, 3.4, 0.08, 0.35, 0.5)
        # Rear wall full-width shelving unit (against back wall z=-6.15)
        for sh_y in (0.95, 1.55, 2.15, 2.75):
            b.add_box("warm_wood", rx, sh_y, -6.12, 6.2, 0.06, 0.55, 0.45)
        for sx_p in (-3.0, -1.0, 1.0, 3.0):
            b.add_box("dark_bronze_metal", rx + sx_p, 1.60, -6.12, 0.07, 2.70, 0.52, 0.5)

        if idx == 0:
            # Room 1: Mabelreign Pharmacy — L-shaped dispensary counter + side medicine shelves
            b.add_box("cream_stucco", rx - 0.8, 0.72, -4.1, 4.6, 0.96, 0.75, 0.4)
            b.add_box("warm_wood", rx - 0.8, 1.24, -4.1, 4.75, 0.08, 0.88, 0.45)
            b.add_box("cream_stucco", rx - 2.9, 0.72, -2.5, 0.75, 0.96, 2.6, 0.4)
            b.add_box("warm_wood", rx - 2.9, 1.24, -2.5, 0.88, 0.08, 2.7, 0.45)
        elif idx == 1:
            # Room 2: Stortford Bakery & Café — bakery counter + 2 café tables & chairs
            b.add_box("terracotta_brick", rx - 0.5, 0.72, -4.4, 5.2, 0.96, 0.82, 0.35)
            b.add_box("warm_wood", rx - 0.5, 1.24, -4.4, 5.35, 0.08, 0.95, 0.45)
            b.add_box("curtain_glass_blue", rx - 1.2, 1.55, -4.15, 2.8, 0.55, 0.55, 0.5)
            for tx in (rx - 2.1, rx - 0.2):
                b.add_cylinder("warm_wood", tx, 0.94, -1.8, 0.52, 0.52, 0.06, segs=12)
                b.add_cylinder("dark_bronze_metal", tx, 0.24, -1.8, 0.06, 0.06, 0.70, segs=8)
                for cx_off in (-0.68, 0.68):
                    b.add_box("warm_wood", tx + cx_off, 0.68, -1.8, 0.38, 0.05, 0.38, 0.5)
                    b.add_box("dark_bronze_metal", tx + cx_off, 0.45, -1.8, 0.06, 0.44, 0.06, 0.5)
        elif idx == 2:
            # Room 3: Parade Hardware — rear service counter + central tool display island
            b.add_box("warm_wood", rx - 0.6, 0.74, -4.6, 4.8, 1.00, 0.80, 0.4)
            b.add_box("brushed_steel", rx - 0.6, 1.26, -4.6, 4.92, 0.06, 0.88, 0.5)
            b.add_box("dark_bronze_metal", rx - 1.4, 0.82, -2.2, 2.8, 1.15, 0.95, 0.45)
            for sh_y in (0.65, 1.05, 1.42):
                b.add_box("warm_wood", rx - 1.4, sh_y, -2.2, 2.92, 0.05, 1.02, 0.45)
        else:
            # Room 4: Suburban Grocers — checkout counter + twin grocery aisles
            b.add_box("cream_stucco", rx - 1.6, 0.70, -1.6, 2.2, 0.92, 0.72, 0.4)
            b.add_box("brushed_steel", rx - 1.6, 1.19, -1.6, 2.30, 0.06, 0.78, 0.5)
            for gz in (-3.6, -4.9):
                b.add_box("warm_wood", rx - 0.8, 0.92, gz, 4.2, 1.35, 0.68, 0.45)
        # Retail goods & shelving stock items + cash register inside each enterable shop
        for gi in range(6):
            gx_item = rx - 2.4 + gi * 0.95
            b.add_box("terracotta_brick" if gi % 2 == 0 else "curtain_glass_blue", gx_item, 1.16, -6.10, 0.32, 0.30, 0.28, 0.6)
            b.add_box("curtain_glass_gold" if gi % 2 == 0 else "awning_stripe", gx_item, 1.76, -6.10, 0.28, 0.28, 0.26, 0.6)
        # Cash register on counter + hanging pendant lights
        b.add_box("dark_bronze_metal", rx - 1.4, 1.42, -4.15 if idx < 3 else -1.6, 0.42, 0.28, 0.36, 0.6)
        for lx_i in (-1.6, 1.6):
            b.add_cylinder("dark_bronze_metal", rx + lx_i, 3.15, -3.2, 0.025, 0.025, 0.68, segs=6)
            b.add_cylinder("curtain_glass_gold", rx + lx_i, 2.95, -3.2, 0.20, 0.08, 0.22, segs=10)

    # 3. Ground-Floor Brick Colonnade (9 piers framing open walkable promenade at z=+3.40)
    bay_w = 3.80
    col_xs = [(-4 + i) * bay_w for i in range(9)]
    col_z = 3.40
    for cx in col_xs:
        b.add_box("board_concrete", cx, 0.44, col_z, 0.66, 0.48, 0.66, 0.35)
        b.add_box("terracotta_brick", cx, 2.18, col_z, 0.54, 3.05, 0.54, 0.32)
        b.add_box("board_concrete", cx, 3.76, col_z, 0.70, 0.20, 0.70, 0.35)

    # 4. Ground-Floor Ceiling Slab + Cantilevered 1950s Concrete Canopy (y = 3.96)
    b.add_box("board_concrete", 0.0, 3.98, -0.85, 31.8, 0.28, 11.8, 0.26)
    b.add_box("cream_stucco", 0.0, 4.22, 5.00, 31.9, 0.26, 0.16, 0.32)
    b.add_box("dark_bronze_metal", 0.0, 3.84, 5.06, 31.95, 0.07, 0.07, 0.5)
    for cx in col_xs:
        b.add_box("board_concrete", cx, 3.78, 2.65, 0.30, 0.16, 4.40, 0.35)
    for bi in range(8):
        bx = (-3.5 + bi) * bay_w
        b.add_cylinder("curtain_glass_gold", bx, 3.78, 2.40, 0.16, 0.16, 0.08, segs=10)
    # Prominent `STORTFORD PARADE` Sign Board
    b.add_sign_board("stortford_main_sign", 0.0, 4.96, 5.02, 10.6, 1.38, facing="+z")
    for sx in (-1.0, 1.0):
        for fy in (4.58, 4.82, 5.06):
            b.add_box("dark_bronze_metal", sx * 10.5, fy, 4.96, 9.2, 0.06, 0.12, 0.4)

    # 5. Upper-Level 1950s Cream-Stucco Storey (y = 4.12 to 8.35) + Parapet + Ribbed Roof
    b.add_box("cream_stucco", 0.0, 6.24, -1.9, 30.6, 4.24, 9.5, 0.24)
    b.add_box("cream_stucco", 0.0, 8.75, 2.68, 30.6, 0.82, 0.35, 0.28)
    b.add_box("terracotta_brick", 0.0, 9.35, 2.68, 11.8, 0.54, 0.42, 0.30)
    b.add_box("board_concrete", 0.0, 9.68, 2.68, 12.2, 0.14, 0.52, 0.35)
    b.add_pitched_gable_roof("corrugated_roof", "dark_bronze_metal", 0.0, 8.25, -1.9, 29.8, 8.8, 1.15, overhang=0.15)
    b.add_corrugated_ribs("corrugated_roof", 0.0, 8.25, -1.9, 29.8, 8.8, 1.15, overhang=0.15, n_ribs=32)

    up_z = 2.86
    for cx in col_xs:
        b.add_box("terracotta_brick", cx, 6.45, up_z + 0.06, 0.48, 4.55, 0.22, 0.30)
    b.add_box("board_concrete", 0.0, 7.62, up_z + 0.36, 30.8, 0.16, 0.78, 0.30)
    b.add_box("board_concrete", 0.0, 5.42, up_z + 0.14, 30.8, 0.14, 0.34, 0.30)
    for bi in range(8):
        bx = (-3.5 + bi) * bay_w
        for fx in (-1.45, 0.0, 1.45):
            b.add_box("board_concrete", bx + fx, 6.52, up_z + 0.20, 0.10, 2.18, 0.40, 0.4)
        for ox in (-0.78, 0.78):
            wx = bx + ox
            b.add_box("dark_bronze_metal", wx, 6.52, up_z - 0.02, 1.24, 1.72, 0.14, 0.5)
            b.add_box("curtain_glass_blue", wx, 6.52, up_z - 0.04, 1.12, 1.58, 0.08, 0.4)
            b.add_box("brushed_steel", wx, 6.52, up_z + 0.02, 0.05, 1.60, 0.06, 0.5)
            b.add_box("brushed_steel", wx, 6.82, up_z + 0.02, 1.14, 0.05, 0.06, 0.5)
            b.add_box("board_concrete", wx, 5.62, up_z + 0.12, 1.38, 0.12, 0.26, 0.4)

    # Rooftop HVAC & water tank
    for hx in (-9.5, 0.0, 9.5):
        b.add_hvac_unit(hx, 8.45, -3.5, scale=0.82)
    b.add_cylinder("brushed_steel", -12.4, 8.45, -4.5, 0.92, 0.92, 1.60, segs=14, uv_scale=0.4)

    # 6. Sunlit Promenade Streetscape: Slatted Benches, Streetlamps, Bollards & Blooming Jacarandas
    for bx in (-11.2, -3.8, 3.8, 11.2):
        b.add_slatted_bench(bx, 0.18, 6.65, rot_90=False)
    for lx in (-14.8, -5.8, 5.8, 14.8):
        b.add_streetlamp(lx, 0.18, 7.65, height=4.9)
    for idx, jx in enumerate((-15.8, -7.6, 7.6, 15.8)):
        b.add_box("terracotta_brick", jx, 0.32, 7.15, 2.2, 0.34, 2.2, 0.35)
        b.add_box("savanna_ground", jx, 0.36, 7.15, 1.75, 0.24, 1.75, 0.4)
        b.add_rich_jacaranda(jx, 0.32, 7.15, scale=0.88, seed=70 + idx)
    # Upper-level metal balustrade window guards + decorative breeze-block end stairwell grilles + side service stair
    for bi in range(8):
        bx = (-3.5 + bi) * bay_w
        for ox in (-0.78, 0.78):
            wx = bx + ox
            b.add_box("dark_bronze_metal", wx, 5.92, up_z + 0.22, 1.28, 0.04, 0.04, 0.5)
            for bbar in np.linspace(-0.56, 0.56, 7):
                b.add_box("dark_bronze_metal", wx + bbar, 5.78, up_z + 0.22, 0.03, 0.28, 0.03, 0.5)
    for sx in (-15.32, 15.32):
        b.add_box("board_concrete", sx, 6.24, 0.2, 0.18, 3.5, 2.2, 0.35)
        for gy in np.linspace(4.8, 7.6, 6):
            for gz in np.linspace(-0.6, 1.0, 4):
                b.add_box("dark_bronze_metal", sx + (0.08 if sx > 0 else -0.08), gy, gz, 0.06, 0.25, 0.25, 0.5)
    st_x = -15.85
    for si in range(14):
        sy, sz = 0.32 + si * 0.28, -1.0 - si * 0.36
        b.add_box("dark_bronze_metal", st_x, sy, sz, 1.05, 0.06, 0.30, 0.5)
        if si % 2 == 0:
            b.add_cylinder("dark_bronze_metal", st_x - 0.48, sy, sz, 0.025, 0.025, 1.02, segs=6)
    b.add_oriented_beam("dark_bronze_metal", (st_x - 0.48, 0.32, -1.0), (st_x - 0.48, 4.24, -6.0), 0.06, 0.14)
    b.add_oriented_beam("dark_bronze_metal", (st_x - 0.48, 1.32, -1.0), (st_x - 0.48, 5.24, -6.0), 0.05, 0.05)

    for bpx in np.linspace(-16.5, 16.5, 14):
        b.add_cylinder("board_concrete", bpx, 0.18, 8.25, 0.13, 0.11, 0.78, segs=8)
        b.add_cylinder("dark_bronze_metal", bpx, 0.96, 8.25, 0.12, 0.06, 0.09, segs=8)
    for tbx in (-9.2, 0.0, 9.2):
        b.add_cylinder("dark_bronze_metal", tbx, 0.18, 7.35, 0.26, 0.28, 0.88, segs=10)
        b.add_cylinder("brushed_steel", tbx, 1.04, 7.35, 0.29, 0.24, 0.12, segs=10)

    return b.export_glb(OUT_STORTFORD, "StortfordParadeArcade", base_mats)


# ==============================================================================
# 3. MABVUKU COMMUNITY HALL — Hollow Lobby, Assembly Hall w/ Stage, & 2 Side Offices
# ==============================================================================

def build_mabvuku_community_hall(base_mats, custom_mats):
    b = OuterRingBuilder()
    for k in ("cream_stucco", "red_corrugated_roof", "veranda_tile", "hall_parquet", "sunlit_concrete", "savanna_ground", "notice_board"):
        b.register_custom_material(k, custom_mats[k])
    b.register_custom_material(
        "mabvuku_sign",
        make_hd_sign(
            "MABVUKU HALL",
            subtitle="CITY OF HARARE  •  COMMUNITY CIVIC CENTRE",
            bg_rgb=(20, 64, 38),
            fg_rgb=(248, 220, 116),
            border_rgb=(220, 178, 72),
            font_size=70,
            sub_size=24,
        ),
    )

    # 1. Bright Sunlit Civic Grounds & Paved Forecourt (NO dark/black pad!)
    b.add_box("savanna_ground", 0.0, 0.04, 1.5, 34.0, 0.08, 27.0, 0.16)
    b.add_box("paving_stone", 0.0, 0.11, 5.4, 28.0, 0.14, 15.6, 0.28)
    b.add_box("veranda_tile", 0.0, 0.16, 8.8, 5.4, 0.08, 8.6, 0.35)
    for sx in (-2.85, 2.85):
        b.add_box("terracotta_brick", sx, 0.18, 8.8, 0.30, 0.12, 8.6, 0.35)

    # Perimeter low brick dwarf wall & wrought-iron fence with open central entrance
    for wx0, wx1 in ((-14.0, -3.4), (3.4, 14.0)):
        mx = (wx0 + wx1) * 0.5
        b.add_box("terracotta_brick", mx, 0.54, 13.0, abs(wx1 - wx0), 0.88, 0.34, 0.32)
        b.add_box("board_concrete", mx, 1.03, 13.0, abs(wx1 - wx0) + 0.1, 0.12, 0.44, 0.35)
        b.add_box("dark_bronze_metal", mx, 1.58, 13.0, abs(wx1 - wx0) - 0.3, 0.05, 0.05, 0.5)
        for p_x in np.linspace(wx0 + 0.25, wx1 - 0.25, 22):
            b.add_cylinder("dark_bronze_metal", p_x, 1.08, 13.0, 0.02, 0.02, 0.52, segs=5)
    for px in (-14.0, -8.8, -3.4, 3.4, 8.8, 14.0):
        b.add_box("terracotta_brick", px, 0.78, 13.0, 0.58, 1.36, 0.58, 0.35)
        b.add_box("board_concrete", px, 1.52, 13.0, 0.70, 0.14, 0.70, 0.38)

    # 2. HOLLOW WALKABLE CIVIC HALL SHELL (22.0m wide x 14.4m deep, z = -10.4 to +4.0, floor y = 0.52)
    hall_w = 22.0
    z_front = 4.00
    z_lobby_div = 0.00  # Lobby & 2 Side Offices occupy z = 0.0 to +4.0; Main Assembly Hall occupies z = -10.4 to 0.0
    z_back = -10.40
    z_mid = 0.5 * (z_front + z_back)
    hall_d = z_front - z_back  # 14.4m
    fl_y = 0.52
    eave_y = 5.78

    # Raised floor slabs: quarry tile in lobby/offices, polished hardwood parquet in assembly hall
    b.add_box("terracotta_brick", 0.0, 0.25, z_mid, hall_w + 0.30, 0.48, hall_d + 0.30, 0.30)
    b.add_box("veranda_tile", 0.0, fl_y, 2.0, hall_w - 0.2, 0.08, 4.1, 0.35)
    b.add_box("hall_parquet", 0.0, fl_y, -5.2, hall_w - 0.2, 0.08, 10.4, 0.32)

    # Front wall (z = +4.0) with WIDE 2.8m x 2.6m OPEN ENTRANCE DOORWAY + 4 office/lobby windows
    front_ops = [
        (-1.40, 1.40, fl_y, fl_y + 2.65),       # Main open entrance doorway
        (-9.0, -7.4, fl_y + 1.0, fl_y + 2.9),   # West Office window
        (-6.0, -4.4, fl_y + 1.0, fl_y + 2.9),   # West Lobby window
        (4.4, 6.0, fl_y + 1.0, fl_y + 2.9),     # East Lobby window
        (7.4, 9.0, fl_y + 1.0, fl_y + 2.9),     # East Office window
    ]
    b.add_wall_with_openings("cream_stucco", "z", z_front, -11.0, 11.0, fl_y, eave_y, thick=0.32, openings=front_ops, uv_scale=0.26)
    # Brick dado base strip along front wall
    b.add_wall_with_openings("terracotta_brick", "z", z_front + 0.04, -11.0, 11.0, fl_y, fl_y + 0.95, thick=0.28, openings=[(-1.40, 1.40, fl_y, fl_y + 1.0)], uv_scale=0.30)

    # Open double timber entrance doors swung wide open inward (95 deg) so player walks right in!
    b.add_box("dark_bronze_metal", 0.0, fl_y + 2.68, z_front, 2.92, 0.10, 0.38, 0.5)
    b.add_box("warm_wood", -1.34, fl_y + 1.30, z_front - 0.68, 0.09, 2.58, 1.30, 0.45)
    b.add_box("warm_wood", 1.34, fl_y + 1.30, z_front - 0.68, 0.09, 2.58, 1.30, 0.45)

    # Side walls (x = +/-11.0) with 5 recessed tall hall windows on each side
    side_win_zs = [-8.6, -6.2, -3.8, -1.4, 2.0]
    side_ops = [(wz - 0.78, wz + 0.78, fl_y + 1.15, fl_y + 3.25) for wz in side_win_zs]
    for sx in (-11.0, 11.0):
        b.add_wall_with_openings("cream_stucco", "x", sx, z_back, z_front, fl_y, eave_y, thick=0.32, openings=side_ops, uv_scale=0.26)
        # Exterior brick buttress piers between windows
        for pz in np.linspace(z_back + 0.3, z_front - 0.3, 6):
            b.add_box("terracotta_brick", sx + (0.20 if sx > 0 else -0.20), 3.10, pz, 0.38, 5.40, 0.50, 0.32)
            b.add_box("board_concrete", sx + (0.20 if sx > 0 else -0.20), 5.84, pz, 0.48, 0.14, 0.60, 0.35)
        # Window frames, sills & lintels (open glazed look with steel mullions)
        for wz in side_win_zs:
            b.add_box("board_concrete", sx + (0.14 if sx > 0 else -0.14), fl_y + 3.32, wz, 0.36, 0.14, 1.80, 0.38)
            b.add_box("board_concrete", sx + (0.14 if sx > 0 else -0.14), fl_y + 1.08, wz, 0.36, 0.14, 1.80, 0.38)
            b.add_box("dark_bronze_metal", sx, fl_y + 2.20, wz, 0.08, 2.10, 0.06, 0.5)
            b.add_box("dark_bronze_metal", sx, fl_y + 2.20, wz, 0.08, 0.06, 1.56, 0.5)

    # Rear wall (z = -10.4)
    b.add_box("cream_stucco", 0.0, 3.15, z_back, hall_w, eave_y - fl_y, 0.32, 0.26)
    # Gable triangular end walls at x = +/- 11.0
    for sx in (-1.0, 1.0):
        gx = sx * (hall_w * 0.5)
        if sx > 0:
            b.add_tri("cream_stucco", (gx, eave_y, z_front), (gx, eave_y, z_back), (gx, eave_y + 3.35, z_mid), 0.24)
            b.add_tri("cream_stucco", (gx - 0.16, eave_y, z_back), (gx - 0.16, eave_y, z_front), (gx - 0.16, eave_y + 3.35, z_mid), 0.24)
        else:
            b.add_tri("cream_stucco", (gx, eave_y, z_back), (gx, eave_y, z_front), (gx, eave_y + 3.35, z_mid), 0.24)
            b.add_tri("cream_stucco", (gx + 0.16, eave_y, z_front), (gx + 0.16, eave_y, z_back), (gx + 0.16, eave_y + 3.35, z_mid), 0.24)

    # 3. INTERIOR WALLS: Walkable Lobby + 2 Enterable Side Offices + Main Assembly Hall w/ Stage!
    # Lobby-to-Hall divider wall at z = 0.0 (split lower/upper for crisp cutaway visibility!)
    b.add_wall_with_openings("cream_stucco", "z", z_lobby_div, -10.8, 10.8, fl_y, 3.40, thick=0.24,
                             openings=[(-1.70, 1.70, fl_y, fl_y + 2.85)], uv_scale=0.28)
    b.add_box("cream_stucco", 0.0, 3.85, z_lobby_div, 21.6, 0.90, 0.24, 0.28)
    # 2 Side Office partition walls at x = -5.2 and x = +5.2 with 2.2m x 2.45m OPEN doorways from lobby!
    for ox in (-5.2, 5.2):
        b.add_wall_with_openings("cream_stucco", "x", ox, z_lobby_div, z_front - 0.16, fl_y, 3.40, thick=0.22,
                                 openings=[(0.90, 3.10, fl_y, fl_y + 2.45)], uv_scale=0.28)
        b.add_box("cream_stucco", ox, 3.85, 1.92, 0.22, 0.90, 3.84, 0.28)
    # Lobby & Office ceiling slab at y = 4.30 (leaves Assembly Hall full vaulted height!)
    b.add_box("board_concrete", 0.0, 4.36, 2.0, hall_w - 0.4, 0.14, 4.0, 0.30)

    # Lobby furnishings: reception desk & community noticeboards
    b.add_box("warm_wood", -3.4, fl_y + 0.52, 1.2, 2.2, 1.00, 0.72, 0.45)
    b.add_sign_board("notice_board", 3.2, fl_y + 1.65, z_front - 0.20, 1.85, 0.96, facing="-z", frame_mat="warm_wood", thickness=0.08)

    # 2 Enterable Side Office Rooms (West Office x=-8.1, East Office x=+8.1): desk, chair, filing cabinet
    for ox_c in (-8.1, 8.1):
        b.add_box("warm_wood", ox_c, fl_y + 0.74, 2.2, 1.85, 0.07, 0.90, 0.45)
        for lx in (-0.82, 0.82):
            b.add_box("dark_bronze_metal", ox_c + lx, fl_y + 0.36, 2.2, 0.07, 0.72, 0.78, 0.5)
        b.add_box("brushed_steel", ox_c + (-1.9 if ox_c < 0 else 1.9), fl_y + 0.68, 0.65, 0.55, 1.32, 0.62, 0.5)

    # Main Assembly Hall Interior: Elevated Timber Stage (z = -10.2 to -6.4, height = 0.95m above hall floor)
    st_y = fl_y + 0.95
    b.add_box("terracotta_brick", 0.0, fl_y + 0.46, -8.3, 12.4, 0.92, 3.8, 0.35)
    b.add_box("hall_parquet", 0.0, st_y, -8.3, 12.6, 0.08, 3.9, 0.35)
    # Stage access steps on both left & right sides
    for side_s in (-1.0, 1.0):
        for si in range(4):
            b.add_box("warm_wood", side_s * (6.75 + si * 0.28), fl_y + 0.12 + (3 - si) * 0.22, -7.2, 0.32, 0.22, 1.5, 0.45)
    # Speaker podium on stage + proscenium frame
    b.add_box("warm_wood", 0.0, st_y + 0.58, -6.9, 0.72, 1.12, 0.52, 0.45)
    for px in (-6.1, 6.1):
        b.add_box("terracotta_brick", px, fl_y + 2.65, -6.35, 0.55, 5.20, 0.55, 0.35)
    b.add_box("terracotta_brick", 0.0, fl_y + 4.95, -6.35, 12.8, 0.55, 0.55, 0.35)

    # Assembly Hall seating benches (2 neat banks flanking a wide 3.6m central walkway!)
    for row_z in (-5.0, -3.5, -2.0):
        for sx in (-6.2, -3.4, 3.4, 6.2):
            b.add_slatted_bench(sx, fl_y + 0.04, row_z, rot_90=False)

    # Exposed interior steel roof trusses across Assembly Hall ceiling
    for tz in (-7.8, -5.2, -2.6):
        b.add_oriented_beam("dark_bronze_metal", (-10.8, eave_y - 0.15, tz), (10.8, eave_y - 0.15, tz), 0.14, 0.18)
        b.add_oriented_beam("dark_bronze_metal", (-10.8, eave_y - 0.15, tz), (0.0, eave_y + 3.15, tz), 0.14, 0.16)
        b.add_oriented_beam("dark_bronze_metal", (10.8, eave_y - 0.15, tz), (0.0, eave_y + 3.15, tz), 0.14, 0.16)

    # 4. Pitched Oxide-Red 3D-Ribbed Corrugated Roof + Ridge Ventilators
    b.add_pitched_gable_roof("red_corrugated_roof", "dark_bronze_metal", 0.0, eave_y, z_mid, hall_w, hall_d, 3.35, overhang=0.65)
    b.add_corrugated_ribs("red_corrugated_roof", 0.0, eave_y, z_mid, hall_w, hall_d, 3.35, overhang=0.65, n_ribs=32)
    for vx in (-7.0, -2.3, 2.3, 7.0):
        b.add_cylinder("brushed_steel", vx, eave_y + 3.45, z_mid, 0.36, 0.36, 0.55, segs=12)
        b.add_cylinder("dark_bronze_metal", vx, eave_y + 3.98, z_mid, 0.52, 0.06, 0.28, segs=12)

    # 5. Arched Front Veranda (z = +4.0 to +7.45) with 7 Semicircular Arches & `MABVUKU HALL` Pediment
    ver_z_front = 7.40
    b.add_box("terracotta_brick", 0.0, 0.26, 5.75, 21.6, 0.44, 3.60, 0.30)
    b.add_box("veranda_tile", 0.0, 0.50, 5.75, 21.4, 0.08, 3.50, 0.35)
    # Wide central arrival steps with handrails
    for si in range(3):
        b.add_box("board_concrete", 0.0, 0.16 + si * 0.12, 8.30 - si * 0.32, 4.6 - si * 0.2, 0.14, 0.38, 0.35)
    for hx in (-2.15, 2.15):
        b.add_oriented_cylinder("brushed_steel", (hx, 1.05, 8.45), (hx, 1.48, 7.42), 0.035, 0.035, segs=6)
        b.add_cylinder("brushed_steel", hx, 0.16, 8.45, 0.035, 0.035, 0.90, segs=6)
        b.add_cylinder("brushed_steel", hx, 0.50, 7.42, 0.035, 0.035, 0.98, segs=6)

    n_arches = 7
    arch_pitch = 2.96
    pier_xs = [(-3.5 + i) * arch_pitch for i in range(n_arches + 1)]
    for px in pier_xs:
        b.add_box("terracotta_brick", px, 1.85, ver_z_front, 0.46, 2.66, 0.46, 0.32)
        b.add_box("board_concrete", px, 0.62, ver_z_front, 0.56, 0.18, 0.56, 0.35)
        b.add_box("board_concrete", px, 3.18, ver_z_front, 0.58, 0.16, 0.58, 0.35)
    for ai in range(n_arches):
        ax = (pier_xs[ai] + pier_xs[ai + 1]) * 0.5
        span = arch_pitch - 0.44
        b.add_arch_opening("cream_stucco", ax, 3.22, ver_z_front, span=span, arch_h=0.95, wall_top_y=4.48, depth=0.42, segs=16)
        for vi in range(9):
            va = math.pi * (vi + 0.5) / 9.0
            b.add_box("terracotta_brick", ax - (span * 0.5 + 0.08) * math.cos(va), 3.22 + (0.95 + 0.08) * math.sin(va), ver_z_front, 0.18, 0.18, 0.48, 0.4)
        b.add_box("terracotta_brick", ax, 4.25, ver_z_front, 0.26, 0.36, 0.52, 0.4)
        if ai != 3:
            b.add_box("terracotta_brick", ax, 0.72, ver_z_front, span, 0.34, 0.26, 0.35)
            b.add_box("board_concrete", ax, 1.36, ver_z_front, span + 0.08, 0.10, 0.32, 0.4)
            for sp_x in np.linspace(ax - span * 0.40, ax + span * 0.40, 6):
                b.add_cylinder("board_concrete", sp_x, 0.89, ver_z_front, 0.052, 0.044, 0.44, segs=8)
    b.add_box("board_concrete", 0.0, 4.54, ver_z_front, 21.6, 0.18, 0.60, 0.32)

    # Lean-to corrugated veranda roof with 3D ribs
    b.add_quad("red_corrugated_roof", (-10.9, 4.66, 7.80), (10.9, 4.66, 7.80), (10.9, 5.58, 3.98), (-10.9, 5.58, 3.98), 0.35)
    b.add_quad("warm_wood", (10.9, 4.56, 7.80), (-10.9, 4.56, 7.80), (-10.9, 5.48, 3.98), (10.9, 5.48, 3.98), 0.35)
    for vrx in np.linspace(-10.5, 10.5, 24):
        b.add_oriented_beam("red_corrugated_roof", (vrx, 4.68, 7.78), (vrx, 5.60, 4.00), 0.05, 0.05, 0.5)

    # Central Pediment + `MABVUKU HALL` Sign
    b.add_box("cream_stucco", 0.0, 5.25, ver_z_front + 0.04, 6.8, 1.35, 0.46, 0.28)
    b.add_tri("cream_stucco", (-3.55, 5.92, ver_z_front + 0.27), (3.55, 5.92, ver_z_front + 0.27), (0.0, 7.15, ver_z_front + 0.27), 0.28)
    b.add_tri("cream_stucco", (3.55, 5.92, ver_z_front - 0.18), (-3.55, 5.92, ver_z_front - 0.18), (0.0, 7.15, ver_z_front - 0.18), 0.28)
    b.add_oriented_beam("terracotta_brick", (-3.70, 5.90, ver_z_front + 0.05), (0.0, 7.22, ver_z_front + 0.05), 0.58, 0.24)
    b.add_oriented_beam("terracotta_brick", (3.70, 5.90, ver_z_front + 0.05), (0.0, 7.22, ver_z_front + 0.05), 0.58, 0.24)
    b.add_sign_board("mabvuku_sign", 0.0, 5.28, ver_z_front + 0.30, 6.1, 1.05, facing="+z")

    # 6. Civic Forecourt Streetlamps, Flagpole, Benches & Jacarandas
    for lx in (-11.5, -4.4, 4.4, 11.5):
        b.add_streetlamp(lx, 0.18, 10.8, height=4.9)
    for bx in (-8.2, 8.2):
        b.add_slatted_bench(bx, 0.18, 9.8, rot_90=False)
    b.add_cylinder("board_concrete", 9.6, 0.18, 11.4, 0.55, 0.45, 0.45, segs=10)
    b.add_cylinder("brushed_steel", 9.6, 0.63, 11.4, 0.08, 0.04, 8.2, segs=10)
    b.add_rich_jacaranda(-12.0, 0.18, 7.8, scale=0.95, seed=81)
    b.add_rich_jacaranda(12.0, 0.18, 7.8, scale=0.92, seed=82)

    return b.export_glb(OUT_MABVUKU, "MabvukuCommunityHall", base_mats)


# ==============================================================================
# 4. MARLBOROUGH ELEVATED WATER TOWER — Sunlit Tower + Enterable Pump-House + Bright Yard
# ==============================================================================

def build_marlborough_water_tower(base_mats, custom_mats):
    b = OuterRingBuilder()
    for k in ("tower_concrete", "fence_mesh", "safety_steel", "bright_gravel", "sunlit_concrete", "pump_enamel", "cream_stucco"):
        b.register_custom_material(k, custom_mats[k])
    b.register_custom_material(
        "tower_sign",
        make_hd_sign(
            "MARLBOROUGH WATER TOWER",
            subtitle="CITY OF HARARE WATER WORKS",
            bg_rgb=(20, 44, 68),
            fg_rgb=(244, 246, 250),
            border_rgb=(220, 184, 76),
            font_size=50,
            sub_size=24,
        ),
    )

    # 1. Bright Sunlit Gravel & Concrete Compound Yard (24m x 24m — ZERO dark/black pads!)
    b.add_box("bright_gravel", 0.0, 0.05, 0.0, 26.4, 0.10, 26.4, 0.18)
    b.add_box("board_concrete", 0.0, 0.16, 13.2, 26.8, 0.30, 0.35, 0.30)
    b.add_box("board_concrete", 0.0, 0.16, -13.2, 26.8, 0.30, 0.35, 0.30)
    b.add_box("board_concrete", 13.2, 0.16, 0.0, 0.35, 0.30, 26.4, 0.30)
    b.add_box("board_concrete", -13.2, 0.16, 0.0, 0.35, 0.30, 26.4, 0.30)
    # Bright sunlit concrete service driveway & central tower apron
    b.add_box("sunlit_concrete", 0.0, 0.13, 8.0, 5.4, 0.08, 8.2, 0.25)
    b.add_box("paving_stone", 0.0, 0.14, 0.0, 15.0, 0.12, 15.0, 0.25)
    # Octagonal stepped concrete foundation plinth
    b.add_octagonal_prism("board_concrete", 0.0, 0.18, 0.0, 7.2, 7.2, 0.60, chamfer=0.29, uv_scale=0.22)
    b.add_octagonal_prism("tower_concrete", 0.0, 0.78, 0.0, 6.5, 6.5, 0.42, chamfer=0.29, uv_scale=0.24)
    b.add_cylinder("board_concrete", 0.0, 1.18, 0.0, 1.60, 1.48, 0.52, segs=16, uv_scale=0.30)

    # 2. Perimeter Security Fence with WIDE OPEN DOUBLE GATE (walk straight into yard!)
    fence_y0, fence_h, half_c = 0.30, 2.30, 13.15

    def add_fence_seg(p0, p1):
        for ry in (0.15, fence_h * 0.52, fence_h - 0.05):
            b.add_oriented_cylinder("brushed_steel", (p0[0], fence_y0 + ry, p0[1]), (p1[0], fence_y0 + ry, p1[1]), 0.032, 0.032, segs=6)
        mx, mz = 0.5 * (p0[0] + p1[0]), 0.5 * (p0[1] + p1[1])
        dx, dz = p1[0] - p0[0], p1[1] - p0[1]
        seg_len = math.hypot(dx, dz)
        if abs(dx) > abs(dz):
            b.add_box("fence_mesh", mx, fence_y0 + fence_h * 0.5, mz, seg_len, fence_h - 0.12, 0.04, 0.65)
        else:
            b.add_box("fence_mesh", mx, fence_y0 + fence_h * 0.5, mz, 0.04, fence_h - 0.12, seg_len, 0.65)

    def add_fence_post(px, pz, odx, odz):
        b.add_cylinder("brushed_steel", px, fence_y0, pz, 0.055, 0.055, fence_h, segs=6)
        b.add_oriented_cylinder("brushed_steel", (px, fence_y0 + fence_h, pz), (px + odx * 0.35, fence_y0 + fence_h + 0.40, pz + odz * 0.35), 0.032, 0.028, segs=6)

    steps = np.linspace(-half_c, half_c, 9)
    for i in range(8):
        add_fence_seg((steps[i], -half_c), (steps[i + 1], -half_c))
        add_fence_seg((-half_c, steps[i]), (-half_c, steps[i + 1]))
        add_fence_seg((half_c, steps[i]), (half_c, steps[i + 1]))
    for s in steps:
        add_fence_post(s, -half_c, 0.0, -1.0)
        add_fence_post(-half_c, s, -1.0, 0.0)
        add_fence_post(half_c, s, 1.0, 0.0)
    fl = np.linspace(-half_c, -2.4, 4)
    fr = np.linspace(2.4, half_c, 4)
    for i in range(3):
        add_fence_seg((fl[i], half_c), (fl[i + 1], half_c))
        add_fence_seg((fr[i], half_c), (fr[i + 1], half_c))
    for s in list(fl) + list(fr):
        add_fence_post(s, half_c, 0.0, 1.0)
    # Gate piers + swung-open steel gate leaves (100% passable 4.4m entry!)
    for gx in (-2.4, 2.4):
        b.add_box("terracotta_brick", gx, 1.35, half_c, 0.56, 2.70, 0.56, 0.35)
        b.add_box("board_concrete", gx, 2.78, half_c, 0.68, 0.16, 0.68, 0.40)
        # Gate leaf swung inward 90 deg along Z
        b.add_box("fence_mesh", gx + (0.28 if gx < 0 else -0.28), 1.35, half_c - 1.15, 0.06, 1.95, 2.10, 0.65)
    b.add_sign_board("tower_sign", 5.2, 1.78, half_c + 0.16, 3.8, 0.74, facing="+z")

    # 3. ENTERABLE GROUND-FLOOR BRICK PUMP-HOUSE ROOM (6.0m x 5.0m x 3.2m high, 2.4m OPEN DOORWAY!)
    phx, phz = -8.6, 8.2
    ph_w, ph_d = 6.0, 5.0
    ph_y0, ph_y1 = 0.22, 3.35
    # Concrete floor pad extending to doorway
    b.add_box("sunlit_concrete", phx, 0.16, phz, ph_w + 0.5, 0.14, ph_d + 0.5, 0.30)
    # Front (+Z) wall with 2.4m wide x 2.5m tall OPEN walk-in doorway!
    b.add_wall_with_openings(
        "terracotta_brick", "z", phz + ph_d * 0.5, phx - ph_w * 0.5, phx + ph_w * 0.5, ph_y0, ph_y1, thick=0.28,
        openings=[(phx - 1.20, phx + 1.20, ph_y0, ph_y0 + 2.50)], uv_scale=0.30,
    )
    # Swung-open steel security door leaf at doorway hinge
    b.add_box("dark_bronze_metal", phx - 1.24, ph_y0 + 1.25, phz + ph_d * 0.5, 0.10, 2.52, 0.34, 0.5)
    b.add_box("dark_bronze_metal", phx + 1.24, ph_y0 + 1.25, phz + ph_d * 0.5, 0.10, 2.52, 0.34, 0.5)
    b.add_box("dark_bronze_metal", phx, ph_y0 + 2.54, phz + ph_d * 0.5, 2.58, 0.10, 0.34, 0.5)
    b.add_box("brushed_steel", phx - 1.15, ph_y0 + 1.22, phz + ph_d * 0.5 - 0.62, 0.08, 2.42, 1.15, 0.45)

    # Rear (-Z) and Side (+/-X) walls with open louvered window openings
    b.add_wall_with_openings("terracotta_brick", "z", phz - ph_d * 0.5, phx - ph_w * 0.5, phx + ph_w * 0.5, ph_y0, ph_y1, thick=0.28,
                             openings=[(phx - 0.8, phx + 0.8, ph_y0 + 1.2, ph_y0 + 2.2)], uv_scale=0.30)
    b.add_wall_with_openings("terracotta_brick", "x", phx - ph_w * 0.5, phz - ph_d * 0.5, phz + ph_d * 0.5, ph_y0, ph_y1, thick=0.28,
                             openings=[(phz - 0.8, phz + 0.8, ph_y0 + 1.2, ph_y0 + 2.2)], uv_scale=0.30)
    b.add_wall_with_openings("terracotta_brick", "x", phx + ph_w * 0.5, phz - ph_d * 0.5, phz + ph_d * 0.5, ph_y0, ph_y1, thick=0.28,
                             openings=[(phz - 0.8, phz + 0.8, ph_y0 + 1.2, ph_y0 + 2.2)], uv_scale=0.30)
    # Corrugated gable roof over pump-house
    b.add_pitched_gable_roof("corrugated_roof", "dark_bronze_metal", phx, ph_y1, phz, ph_w, ph_d, 1.15, overhang=0.38)

    # WALKABLE PUMP-HOUSE INTERIOR: Twin Centrifugal Water Pumps, Pressure Gauges, Switchgear & Manifold!
    for idx_p, pz_off in enumerate((-1.15, 0.25)):
        # Concrete pump plinth
        b.add_box("board_concrete", phx - 1.45, ph_y0 + 0.16, phz + pz_off, 1.65, 0.32, 0.82, 0.4)
        # Electric motor drum (blue enamel)
        b.add_oriented_cylinder("pump_enamel", (phx - 2.05, ph_y0 + 0.58, phz + pz_off), (phx - 1.15, ph_y0 + 0.58, phz + pz_off), 0.26, 0.26, segs=14, cap_ends=True)
        # Centrifugal volute pump casing + discharge pipe rising to manifold
        b.add_oriented_cylinder("brushed_steel", (phx - 1.15, ph_y0 + 0.58, phz + pz_off), (phx - 0.78, ph_y0 + 0.58, phz + pz_off), 0.32, 0.28, segs=14, cap_ends=True)
        b.add_cylinder("dark_bronze_metal", phx - 0.92, ph_y0 + 0.85, phz + pz_off, 0.11, 0.11, 1.25, segs=10)
        # Red pressure gauge dial atop each pump riser
        b.add_cylinder("safety_steel", phx - 0.92, ph_y0 + 2.10, phz + pz_off, 0.14, 0.14, 0.08, segs=10)
    # Overhead collector header pipe exiting pump house toward water tower riser
    b.add_oriented_cylinder("dark_bronze_metal", (phx - 0.92, ph_y0 + 1.95, phz - 1.3), (phx - 0.92, ph_y0 + 1.95, phz + 0.6), 0.14, 0.14, segs=10, cap_ends=True)
    b.add_oriented_cylinder("dark_bronze_metal", (phx - 0.92, ph_y0 + 1.95, phz - 0.45), (phx + 3.6, ph_y0 + 1.95, phz - 0.45), 0.14, 0.14, segs=10)
    # Electrical switchgear & telemetry gauge cabinet on right interior wall
    b.add_box("brushed_steel", phx + 2.35, ph_y0 + 1.05, phz - 0.85, 0.65, 2.05, 1.55, 0.45)
    for gy in (1.45, 1.75):
        for gz in (-1.20, -0.85, -0.50):
            b.add_cylinder("safety_steel", phx + 2.00, ph_y0 + gy, phz + gz, 0.07, 0.07, 0.05, segs=8)
    # Maintenance workbench on rear-right wall
    b.add_box("warm_wood", phx + 1.1, ph_y0 + 0.88, phz - 1.95, 1.80, 0.08, 0.72, 0.45)
    for lx in (-0.80, 0.80):
        b.add_box("dark_bronze_metal", phx + 1.1 + lx, ph_y0 + 0.44, phz - 1.95, 0.07, 0.88, 0.62, 0.5)

    # 4. Sunlit Reinforced Concrete Braced Legs & Cross-Beams (y = 1.20 to 18.60)
    y_bot, y_top = 1.20, 18.60
    r_out_b, r_out_t = 5.95, 5.20
    r_in_b, r_in_t = 2.45, 2.25
    n_out, n_in = 8, 4

    def outer_pt(i, y):
        t = (y - y_bot) / (y_top - y_bot)
        r = r_out_b + (r_out_t - r_out_b) * t
        ang = 2.0 * math.pi * i / n_out + math.pi / 8.0
        return (r * math.cos(ang), y, r * math.sin(ang))

    def inner_pt(i, y):
        t = (y - y_bot) / (y_top - y_bot)
        r = r_in_b + (r_in_t - r_in_b) * t
        ang = 2.0 * math.pi * i / n_in + math.pi / 4.0
        return (r * math.cos(ang), y, r * math.sin(ang))

    for i in range(n_out):
        p0, p1 = outer_pt(i, y_bot), outer_pt(i, y_top)
        b.add_cylinder("board_concrete", p0[0], 0.76, p0[2], 0.68, 0.56, 0.84, segs=8, uv_scale=0.35)
        b.add_oriented_cylinder("tower_concrete", p0, p1, 0.44, 0.36, segs=10, uv_scale=0.30)
        b.add_cylinder("board_concrete", p1[0], y_top - 0.65, p1[2], 0.42, 0.62, 0.85, segs=8, uv_scale=0.35)
    for i in range(n_in):
        p0, p1 = inner_pt(i, y_bot), inner_pt(i, y_top)
        b.add_cylinder("board_concrete", p0[0], 0.76, p0[2], 0.55, 0.45, 0.70, segs=8, uv_scale=0.35)
        b.add_oriented_cylinder("tower_concrete", p0, p1, 0.34, 0.30, segs=8, uv_scale=0.30)

    for ty in (5.2, 9.6, 14.0, 18.2):
        for i in range(n_out):
            b.add_oriented_beam("board_concrete", outer_pt(i, ty), outer_pt((i + 1) % n_out, ty), 0.34, 0.46, 0.32)
            b.add_oriented_beam("board_concrete", outer_pt(i, ty), inner_pt(i // 2, ty), 0.26, 0.36, 0.32)
        for i in range(n_in):
            b.add_oriented_beam("board_concrete", inner_pt(i, ty), inner_pt((i + 1) % n_in, ty), 0.28, 0.38, 0.32)

    bay_ys = [y_bot + 0.3, 5.2, 9.6, 14.0, 18.2]
    for bi in range(len(bay_ys) - 1):
        ya, yb = bay_ys[bi], bay_ys[bi + 1]
        for i in range(n_out):
            b.add_oriented_beam("tower_concrete", outer_pt(i, ya), outer_pt((i + 1) % n_out, yb), 0.20, 0.22, 0.35)
            b.add_oriented_beam("tower_concrete", outer_pt((i + 1) % n_out, ya), outer_pt(i, yb), 0.20, 0.22, 0.35)

    # 5. Central Riser Pipe, Gate Valve & Caged Access Ladder
    b.add_cylinder("dark_bronze_metal", 0.0, 1.45, 0.0, 0.56, 0.56, 17.6, segs=18, uv_scale=0.35)
    for fy in np.arange(2.2, 18.8, 2.0):
        b.add_cylinder("brushed_steel", 0.0, fy, 0.0, 0.72, 0.72, 0.16, segs=16, uv_scale=0.5)
    b.add_oriented_cylinder("dark_bronze_metal", (0.0, 2.15, 0.0), (0.0, 2.15, 2.2), 0.36, 0.36, segs=12)
    b.add_cylinder("dark_bronze_metal", 0.0, 1.15, 2.1, 0.36, 0.36, 1.1, segs=12)
    b.add_torus_arc("safety_steel", 0.0, 2.65, 1.35, 0.34, 0.045, major_segs=14, minor_segs=6)

    for px, pz, pr in ((-1.15, 0.35, 0.20), (1.15, -0.35, 0.17)):
        b.add_cylinder("brushed_steel", px, 1.20, pz, pr, pr, 17.8, segs=12, uv_scale=0.45)
        for cy in np.arange(3.0, 18.5, 2.6):
            b.add_oriented_beam("dark_bronze_metal", (0.0, cy + 0.06, 0.0), (px, cy + 0.06, pz), 0.10, 0.10)

    lad_x, lad_z, lad_w = 0.0, 5.75, 0.56
    for sx in (-lad_w * 0.5, lad_w * 0.5):
        b.add_oriented_cylinder("dark_bronze_metal", (lad_x + sx, 0.3, lad_z + 0.45), (lad_x + sx, 20.1, lad_z + 1.55), 0.04, 0.04, segs=6)
    for ry in np.arange(0.65, 19.8, 0.38):
        t = (ry - 0.3) / 19.8
        rz = lad_z + 0.45 + t * 1.10
        b.add_oriented_cylinder("brushed_steel", (lad_x - lad_w * 0.5, ry, rz), (lad_x + lad_w * 0.5, ry, rz), 0.024, 0.024, segs=6)
    for hy in np.arange(2.6, 19.8, 1.05):
        t = (hy - 0.3) / 19.8
        hz = lad_z + 0.45 + t * 1.10 + 0.36
        b.add_torus_arc("dark_bronze_metal", lad_x, hy, hz, 0.48, 0.026, a_start=-0.35, a_end=math.pi + 0.35, major_segs=10, minor_segs=5)

    # 6. Fluted Cylindrical Concrete Water Tank + Dual Catwalks + Conical Roof Cap
    b.add_cylinder("board_concrete", 0.0, 18.30, 0.0, 5.15, 6.85, 1.85, segs=32, uv_scale=0.25, cap_top=True, cap_bot=True)
    for i in range(16):
        ang = 2.0 * math.pi * i / 16.0
        ca, sa = math.cos(ang), math.sin(ang)
        b.add_oriented_beam("tower_concrete", (4.9 * ca, 18.1, 4.9 * sa), (6.75 * ca, 20.1, 6.75 * sa), 0.28, 0.42, 0.30)

    b.add_cylinder("tower_concrete", 0.0, 20.15, 0.0, 6.80, 6.80, 7.80, segs=36, uv_scale=0.22, cap_top=True)
    for i in range(32):
        ang = 2.0 * math.pi * i / 32.0
        b.add_cylinder("board_concrete", 6.88 * math.cos(ang), 20.25, 6.88 * math.sin(ang), 0.22, 0.20, 7.60, segs=6, uv_scale=0.35, cap_top=True)
    for by in (20.25, 22.8, 25.4, 27.65):
        b.add_ring("board_concrete", 0.0, by, 0.0, 6.76, 7.12, 0.34, segs=32, uv_scale=0.30)
    b.add_ring("safety_steel", 0.0, 26.6, 0.0, 6.82, 7.08, 0.72, segs=32, uv_scale=0.28)

    for cw_y, r_in, r_out in ((20.00, 6.75, 7.85), (27.75, 6.75, 7.60)):
        b.add_ring("brushed_steel", 0.0, cw_y, 0.0, r_in, r_out, 0.14, segs=32, uv_scale=0.40)
        for i in range(24):
            ang = 2.0 * math.pi * i / 24.0
            ca, sa = math.cos(ang), math.sin(ang)
            b.add_oriented_beam("dark_bronze_metal", ((r_in - 0.15) * ca, cw_y - 0.75, (r_in - 0.15) * sa),
                                ((r_out - 0.06) * ca, cw_y, (r_out - 0.06) * sa), 0.10, 0.12)
        r_rail = r_out - 0.06
        for i in range(32):
            ang = 2.0 * math.pi * i / 32.0
            b.add_cylinder("dark_bronze_metal", r_rail * math.cos(ang), cw_y + 0.14, r_rail * math.sin(ang), 0.032, 0.032, 1.12, segs=5)
        b.add_torus_arc("dark_bronze_metal", 0.0, cw_y + 1.24, 0.0, r_rail, 0.032, major_segs=32, minor_segs=5)
        b.add_torus_arc("dark_bronze_metal", 0.0, cw_y + 0.68, 0.0, r_rail, 0.025, major_segs=32, minor_segs=5)

    b.add_cylinder("board_concrete", 0.0, 27.95, 0.0, 7.05, 1.10, 3.65, segs=32, uv_scale=0.25, cap_top=True)
    for i in range(16):
        ang = 2.0 * math.pi * i / 16.0
        ca, sa = math.cos(ang), math.sin(ang)
        b.add_oriented_beam("dark_bronze_metal", (7.02 * ca, 28.0, 7.02 * sa), (1.12 * ca, 31.62, 1.12 * sa), 0.12, 0.14)
    b.add_cylinder("dark_bronze_metal", 0.0, 31.55, 0.0, 1.15, 1.15, 1.05, segs=16, uv_scale=0.45)
    b.add_cylinder("corrugated_roof", 0.0, 32.58, 0.0, 1.45, 0.08, 0.95, segs=16, uv_scale=0.40)
    b.add_cylinder("brushed_steel", 0.0, 33.45, 0.0, 0.07, 0.03, 2.2, segs=8)
    b.add_cylinder("safety_steel", 0.0, 35.45, 0.0, 0.14, 0.14, 0.28, segs=10)

    # 7. Compound Streetlamps & Jacarandas
    b.add_streetlamp(-3.8, 0.12, 10.6, height=4.8)
    b.add_streetlamp(3.8, 0.12, 10.6, height=4.8)
    b.add_rich_jacaranda(8.8, 0.12, 8.6, scale=0.95, seed=91)
    b.add_rich_jacaranda(8.6, 0.12, -8.6, scale=1.00, seed=92)

    return b.export_glb(OUT_WATER_TOWER, "MarlboroughWaterTower", base_mats)


# ==============================================================================
# GLB VERIFICATION + EXTERIOR & CUTAWAY INTERIOR PREVIEW RENDERER
# ==============================================================================

def load_glb_for_render(path: str):
    with open(path, "rb") as f:
        data = f.read()
    magic, version, _ = struct.unpack("<III", data[:12])
    assert magic == 0x46546C67 and version == 2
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
    for mesh in g["meshes"]:
        for prim in mesh["primitives"]:
            pos = read_acc(prim["attributes"]["POSITION"])
            all_pts.append(pos)
            uvs = read_acc(prim["attributes"]["TEXCOORD_0"]) if "TEXCOORD_0" in prim["attributes"] else None
            idx = read_acc(prim["indices"])
            mi = prim.get("material", 0)
            mat = mats[mi] if mi < len(mats) else {}
            pbr = mat.get("pbrMetallicRoughness", {})
            tex = None
            if "baseColorTexture" in pbr:
                src = g["textures"][pbr["baseColorTexture"]["index"]]["source"]
                tex = tex_imgs[src]
            col = np.array(pbr.get("baseColorFactor", [0.85, 0.85, 0.85, 1.0])[:3], dtype=np.float32)
            for k in range(0, len(idx) - 2, 3):
                i0, i1, i2 = int(idx[k]), int(idx[k + 1]), int(idx[k + 2])
                v0, v1, v2 = pos[i0], pos[i1], pos[i2]
                n = np.cross(v1 - v0, v2 - v0)
                ln = np.linalg.norm(n)
                if ln < 1e-8:
                    continue
                n /= ln
                u0 = uvs[i0] if uvs is not None else np.zeros(2)
                u1 = uvs[i1] if uvs is not None else np.zeros(2)
                u2 = uvs[i2] if uvs is not None else np.zeros(2)
                tris.append((v0, v1, v2, n, col, tex, u0, u1, u2))
    pts = np.vstack(all_pts)
    return tris, pts.min(axis=0), pts.max(axis=0), len(mats), len(g.get("textures", []))


def render_view(tris, cam, target, width=640, height=440, clip_y_max=None, title=""):
    cam = np.array(cam, dtype=np.float32)
    target = np.array(target, dtype=np.float32)
    fwd = target - cam
    fwd /= np.linalg.norm(fwd)
    right = np.cross(fwd, np.array([0.0, 1.0, 0.0], dtype=np.float32))
    right /= np.linalg.norm(right)
    up = np.cross(right, fwd)

    # Bright sunlit Harare sky gradient
    yy = np.linspace(0.0, 1.0, height)[:, None]
    img = np.zeros((height, width, 3), dtype=np.float32)
    img[:, :, 0] = 0.54 + 0.32 * yy
    img[:, :, 1] = 0.72 + 0.18 * yy
    img[:, :, 2] = 0.92 - 0.10 * yy
    zbuf = np.full((height, width), 1e9, dtype=np.float32)

    sun = np.array([0.48, 0.78, 0.40], dtype=np.float32)
    sun /= np.linalg.norm(sun)
    f_len = width * 0.88

    for v0, v1, v2, n, col, tex, u0, u1, u2 in tris:
        if clip_y_max is not None and max(v0[1], v1[1], v2[1]) > clip_y_max:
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
        upd = mask & (depth < sub_z)
        if not np.any(upd):
            continue
        sub_z[upd] = depth[upd]
        diff = max(0.0, float(np.dot(n, sun)))
        hemi = 0.5 + 0.5 * float(n[1])
        shade = 0.34 + 0.16 * hemi + 0.56 * diff
        if tex is not None:
            th, tw, _ = tex.shape
            uu = (w0[upd] * u0[0] + w1[upd] * u1[0] + w2[upd] * u2[0]) % 1.0
            vv = (w0[upd] * u0[1] + w1[upd] * u1[1] + w2[upd] * u2[1]) % 1.0
            tx = np.clip((uu * (tw - 1)).astype(np.int32), 0, tw - 1)
            ty = np.clip(((1.0 - vv) * (th - 1)).astype(np.int32), 0, th - 1)
            rgb = tex[ty, tx] * shade
        else:
            rgb = col * shade
        img[miny:maxy + 1, minx:maxx + 1][upd] = np.clip(rgb, 0.0, 1.0)

    pil = Image.fromarray(np.clip(img * 255.0, 0, 255).astype(np.uint8))
    if title:
        draw = ImageDraw.Draw(pil)
        draw.rectangle([0, 0, width, 28], fill=(24, 30, 36))
        draw.text((10, 6), title, fill=(246, 232, 180))
    return pil


def main():
    os.makedirs(PREVIEW_DIR, exist_ok=True)
    print("Generating sunlit base + custom Harare outer-ring PBR material libraries...")
    base_mats = make_material_library(size=512)
    custom_mats = make_outer_ring_custom_materials(size=512)

    specs = [
        (
            "Chiremba Balancing Rocks",
            build_chiremba_balancing_rocks,
            OUT_CHIREMBA,
            "chiremba_preview.png",
            # Exterior 3/4 view + Walkable boardwalk/stairs close-up cutaway view
            ([14.0, 8.5, 21.0], [0.0, 4.2, -1.0], None),
            ([-9.5, 9.0, 14.5], [0.0, 2.2, 4.5], 6.5),
        ),
        (
            "Stortford Parade Arcade",
            build_stortford_parade_arcade,
            OUT_STORTFORD,
            "stortford_preview.png",
            ([17.0, 9.0, 22.0], [0.0, 3.8, 0.0], None),
            ([0.0, 16.5, 14.5], [0.0, 1.0, -3.0], 3.20),
        ),
        (
            "Mabvuku Community Hall",
            build_mabvuku_community_hall,
            OUT_MABVUKU,
            "mabvuku_preview.png",
            ([16.5, 9.5, 22.5], [0.0, 3.5, 0.0], None),
            ([0.0, 17.5, 12.5], [0.0, 1.2, -2.5], 4.20),
        ),
        (
            "Marlborough Water Tower",
            build_marlborough_water_tower,
            OUT_WATER_TOWER,
            "marlborough_preview.png",
            ([27.5, 21.0, 34.0], [0.0, 16.5, 0.0], None),
            ([-8.6, 11.5, 16.5], [-8.6, 1.2, 8.0], 3.25),
        ),
    ]

    all_ok = True
    for label, fn, out_path, prev_name, ext_cam, int_cam in specs:
        tris_cnt, fsize, ntex = fn(base_mats, custom_mats)
        tris, bmin, bmax, n_mats, n_tex = load_glb_for_render(out_path)
        dims = tuple(round(float(x), 1) for x in (bmax - bmin))
        ok = (12000 <= tris_cnt <= 28000) and (n_tex >= 12)
        if not ok:
            all_ok = False
        print(
            f"[{'OK' if ok else 'CHECK'}] {label:26s} | tris={tris_cnt:6d} | mats={n_mats:2d} "
            f"| pbr_tex={n_tex:2d} | size={fsize / 1024.0:7.1f} KB | dims={dims} m"
        )
        # Render side-by-side Exterior + Cutaway Walkable Interior preview PNG
        img_ext = render_view(tris, ext_cam[0], ext_cam[1], 640, 440, clip_y_max=ext_cam[2], title=f"{label} — Exterior ({tris_cnt:,} tris, {n_tex} PBR tex)")
        img_int = render_view(tris, int_cam[0], int_cam[1], 640, 440, clip_y_max=int_cam[2], title=f"{label} — Walkable Interior / Cutaway (y <= {int_cam[2]}m)")
        combo = Image.new("RGB", (1280, 440))
        combo.paste(img_ext, (0, 0))
        combo.paste(img_int, (640, 0))
        combo.save(os.path.join(PREVIEW_DIR, prev_name))

    print(f"Rendered exterior + cutaway interior previews to {PREVIEW_DIR}")
    if not all_ok:
        sys.exit(2)


if __name__ == "__main__":
    main()
