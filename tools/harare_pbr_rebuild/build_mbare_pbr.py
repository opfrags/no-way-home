import math
import os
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

FONT_BOLD = "/usr/share/fonts/truetype/liberation/LiberationSans-Bold.ttf"


def make_bold_sign_material(
    title: str,
    subtitle: str = "",
    bg_rgb=(18, 66, 40),
    fg_rgb=(252, 220, 74),
    sub_rgb=(244, 246, 250),
    border_rgb=(228, 64, 42),
    w=1024,
    h=256,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=8)
    draw.rectangle([22, 22, w - 23, h - 23], outline=fg_rgb, width=3)

    def load_font(sz):
        if os.path.exists(FONT_BOLD):
            return ImageFont.truetype(FONT_BOLD, sz)
        return ImageFont.load_default()

    t_sz = 92 if not subtitle else 78
    while t_sz > 28:
        f_title = load_font(t_sz)
        bbox = draw.textbbox((0, 0), title, font=f_title)
        if (bbox[2] - bbox[0]) <= w - 96:
            break
        t_sz -= 4

    f_sub = load_font(38) if subtitle else None
    tb = draw.textbbox((0, 0), title, font=f_title)
    tw, th = tb[2] - tb[0], tb[3] - tb[1]

    if subtitle:
        sb = draw.textbbox((0, 0), subtitle, font=f_sub)
        sw, sh = sb[2] - sb[0], sb[3] - sb[1]
        total_h = th + sh + 22
        ty = (h - total_h) // 2 - tb[1]
        sy = ty + th + 22 - sb[1] + tb[1]
        draw.text(((w - tw) // 2 + 3, ty + 3), title, fill=(10, 14, 20), font=f_title)
        draw.text(((w - tw) // 2, ty), title, fill=fg_rgb, font=f_title)
        draw.text(((w - sw) // 2 + 2, sy + 2), subtitle, fill=(10, 14, 20), font=f_sub)
        draw.text(((w - sw) // 2, sy), subtitle, fill=sub_rgb, font=f_sub)
    else:
        ty = (h - th) // 2 - tb[1]
        draw.text(((w - tw) // 2 + 3, ty + 3), title, fill=(10, 14, 20), font=f_title)
        draw.text(((w - tw) // 2, ty), title, fill=fg_rgb, font=f_title)

    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack(
        [np.full((h, w), 255, np.uint8), np.full((h, w), 110, np.uint8), np.full((h, w), 30, np.uint8)],
        axis=-1,
    )
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_sunlit_corrugated_material(rust_amount=0.18, seed=101, size=512):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 16.0))
    seam = ((y % 170) < 3).astype(np.float32)
    noise = rng.normal(0.0, 0.03, (size, size))

    sheet_id = (x // 64) + (y // 170) * 8
    sheet_rust = rng.uniform(0.15, 0.95, 64)[sheet_id % 64]
    streak = 0.5 + 0.30 * np.sin(x * (2.0 * math.pi / 512.0) * 3.0 + 0.7) * np.cos(y * (2.0 * math.pi / 512.0) * 2.0)
    seam_bleed = np.exp(-((y % 170) / 28.0)) * 0.45
    rust_raw = 0.55 * sheet_rust + 0.30 * streak + seam_bleed + rng.normal(0.0, 0.05, (size, size))
    rust_mask = np.clip((rust_raw - (0.62 - rust_amount * 0.55)) * 2.1, 0.0, 1.0) * min(1.0, rust_amount * 1.9)
    rust_mask = np.clip(rust_mask, 0.0, 0.78)

    g_r = 0.67 + 0.16 * rib + noise - 0.10 * seam
    g_g = 0.70 + 0.15 * rib + noise - 0.10 * seam
    g_b = 0.73 + 0.14 * rib + noise - 0.10 * seam

    r_r = 0.68 + 0.10 * rib + noise
    r_g = 0.37 + 0.07 * rib + noise
    r_b = 0.22 + 0.05 * rib + noise

    r = np.clip(g_r * (1.0 - rust_mask) + r_r * rust_mask, 0.05, 0.98)
    g = np.clip(g_g * (1.0 - rust_mask) + r_g * rust_mask, 0.05, 0.98)
    b = np.clip(g_b * (1.0 - rust_mask) + r_b * rust_mask, 0.05, 0.98)

    alb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    h = 0.28 + 0.58 * rib - 0.20 * seam + noise
    nrm = height_to_normal(h, 3.0)
    rough = np.clip((0.36 + 0.42 * rust_mask + noise) * 255.0, 65, 235).astype(np.uint8)
    metal = np.clip((0.72 - 0.58 * rust_mask) * 255.0, 20, 210).astype(np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_sunbaked_paving_material(size=512):
    """Bright sun-baked Harare concrete paving with warm ochre dust — zero dark/black tones."""
    rng = np.random.default_rng(202)
    y, x = np.mgrid[0:size, 0:size]
    grit = rng.normal(0.0, 0.028, (size, size))
    joint = ((x % 128) < 2) | ((y % 128) < 2)
    dust = 0.05 * (np.sin(x * 0.022) * np.cos(y * 0.019) * 0.5 + 0.5)
    base = np.where(joint, 0.56, 0.72 + grit)
    r = np.clip(base * 1.04 + dust * 1.1, 0.45, 0.92)
    g = np.clip(base * 0.99 + dust * 0.7, 0.42, 0.88)
    b = np.clip(base * 0.91 + dust * 0.2, 0.38, 0.82)
    alb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(np.where(joint, 0.35, 0.72 + grit * 2.0), 2.2)
    rough = np.full((size, size), 220, dtype=np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_sunlit_concrete_material(size=512):
    rng = np.random.default_rng(205)
    y, x = np.mgrid[0:size, 0:size]
    gr = rng.normal(0.0, 0.022, (size, size))
    joint = ((x % 128) < 2) | ((y % 128) < 2)
    base = np.where(joint, 0.64, 0.82 + gr)
    alb = np.clip(np.stack([base * 1.01, base * 0.99, base * 0.94], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(np.where(joint, 0.35, 0.72 + gr * 1.6), 2.0)
    rough = np.full((size, size), 205, dtype=np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_interior_plaster_material(rgb=(0.90, 0.87, 0.80), size=256):
    """Warm cream/off-white plastered interior walls for walkable rooms & tunnels."""
    rng = np.random.default_rng(303)
    gr = rng.normal(0.0, 0.018, (size, size))
    alb = np.clip(np.stack([rgb[0] + gr, rgb[1] + gr, rgb[2] + gr], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(0.5 + gr * 2.0, 1.4)
    rough = np.full((size, size), 215, dtype=np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_interior_tile_material(size=256):
    """Clean light-terracotta/cream ceramic floor tiles for changing room & ticket office."""
    rng = np.random.default_rng(308)
    y, x = np.mgrid[0:size, 0:size]
    grout = ((x % 32) < 2) | ((y % 32) < 2)
    checker = (((x // 32) + (y // 32)) % 2) * 0.05
    gr = rng.normal(0.0, 0.015, (size, size))
    r = np.where(grout, 0.55, np.clip(0.80 - checker + gr, 0.4, 0.95))
    g = np.where(grout, 0.53, np.clip(0.77 - checker + gr, 0.4, 0.92))
    b = np.where(grout, 0.50, np.clip(0.70 - checker + gr, 0.35, 0.88))
    alb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(np.where(grout, 0.3, 0.78 + gr), 2.0)
    rough = np.where(grout, 230, 110).astype(np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_striped_tarp_material(rgb_a, rgb_b, seed=1, size=256):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    stripe = ((x // 32) % 2).astype(np.float32)
    weave = 0.028 * np.sin(x * (2.0 * math.pi / 6.0)) + 0.028 * np.sin(y * (2.0 * math.pi / 6.0))
    fold = 0.035 * np.sin(y * (2.0 * math.pi / 64.0))
    noise = rng.normal(0.0, 0.016, (size, size))
    r = np.clip(rgb_a[0] * (1.0 - stripe) + rgb_b[0] * stripe + weave + fold + noise, 0.04, 0.98)
    g = np.clip(rgb_a[1] * (1.0 - stripe) + rgb_b[1] * stripe + weave + fold + noise, 0.04, 0.98)
    b = np.clip(rgb_a[2] * (1.0 - stripe) + rgb_b[2] * stripe + weave + fold + noise, 0.04, 0.98)
    alb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(0.5 + weave * 2.2 + fold * 1.6, 2.0)
    rough = np.full((size, size), 218, dtype=np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_produce_material(rgb_main, rgb_hi, cell=24, seed=40, size=256):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    cx = (x % cell) - cell * 0.5
    cy = (y % cell) - cell * 0.5
    dist = np.sqrt(cx * cx + cy * cy) / (cell * 0.52)
    bump = np.clip(1.0 - dist * dist, 0.0, 1.0)
    var = rng.normal(0.0, 0.04, (size // cell + 2, size // cell + 2))[y // cell, x // cell]
    r = np.clip(rgb_main[0] * (0.65 + 0.35 * bump) + rgb_hi[0] * (bump ** 3) * 0.35 + var, 0.03, 0.99)
    g = np.clip(rgb_main[1] * (0.65 + 0.35 * bump) + rgb_hi[1] * (bump ** 3) * 0.35 + var, 0.03, 0.99)
    b = np.clip(rgb_main[2] * (0.65 + 0.35 * bump) + rgb_hi[2] * (bump ** 3) * 0.35 + var, 0.03, 0.99)
    alb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(bump, 3.2)
    rough = np.clip((0.55 - 0.25 * bump) * 255.0, 50, 200).astype(np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_burlap_material(size=256):
    rng = np.random.default_rng(55)
    y, x = np.mgrid[0:size, 0:size]
    w = 0.05 * np.sin(x * 0.9) * np.cos(y * 0.9) + rng.normal(0.0, 0.025, (size, size))
    r = np.clip(0.74 + w, 0.48, 0.92)
    g = np.clip(0.60 + w * 0.85, 0.38, 0.80)
    b = np.clip(0.40 + w * 0.65, 0.22, 0.60)
    alb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(0.5 + w * 3.0, 2.5)
    rough = np.full((size, size), 236, dtype=np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_steel_material(rgb=(0.44, 0.47, 0.50), rough_val=0.36, metal_val=0.80, seed=60, size=256):
    rng = np.random.default_rng(seed)
    gr = rng.normal(0.0, 0.018, (size, size))
    alb = np.clip(np.stack([rgb[0] + gr, rgb[1] + gr, rgb[2] + gr], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(0.5 + gr * 2.0, 1.4)
    rough = np.full((size, size), int(rough_val * 255), dtype=np.uint8)
    metal = np.full((size, size), int(metal_val * 255), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_painted_seat_material(rgb, seed=10, size=256):
    rng = np.random.default_rng(seed)
    y, x = np.mgrid[0:size, 0:size]
    gr = rng.normal(0.0, 0.016, (size, size))
    rib = 0.024 * np.sin(x * (2.0 * math.pi / 20.0))
    alb = np.clip(
        np.stack([rgb[0] + gr + rib, rgb[1] + gr + rib, rgb[2] + gr + rib], axis=-1) * 255.0,
        0,
        255,
    ).astype(np.uint8)
    nrm = height_to_normal(0.5 + rib * 2.0 + gr, 1.6)
    rough = np.clip((0.36 + gr * 1.5) * 255.0, 60, 140).astype(np.uint8)
    metal = np.full((size, size), 22, dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_emerald_pitch_material(size=512):
    rng = np.random.default_rng(77)
    y, x = np.mgrid[0:size, 0:size]
    stripe = ((x // 64) % 2) * 0.085
    blade = rng.normal(0.0, 0.036, (size, size))
    r = np.clip(0.18 + stripe * 0.55 + blade * 0.5, 0.08, 0.45)
    g = np.clip(0.58 + stripe + blade, 0.36, 0.86)
    b = np.clip(0.16 + stripe * 0.35 + blade * 0.4, 0.06, 0.38)
    alb = np.clip(np.stack([r, g, b], axis=-1) * 255.0, 0, 255).astype(np.uint8)
    nrm = height_to_normal(0.5 + blade * 2.6, 2.2)
    rough = np.full((size, size), 224, dtype=np.uint8)
    metal = np.zeros((size, size), dtype=np.uint8)
    mr = np.stack([np.full((size, size), 255, np.uint8), rough, metal], axis=-1)
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def make_solid_bright_material(rgb=(0.96, 0.97, 0.95), rough_val=0.72, size=64):
    alb = np.full((size, size, 3), np.clip(np.array(rgb) * 255.0, 0, 255).astype(np.uint8), dtype=np.uint8)
    nrm = height_to_normal(np.full((size, size), 0.5, dtype=np.float32), 1.0)
    mr = np.stack(
        [np.full((size, size), 255, np.uint8), np.full((size, size), int(rough_val * 255), np.uint8), np.zeros((size, size), np.uint8)],
        axis=-1,
    )
    return (png_bytes(alb), png_bytes(nrm), png_bytes(mr))


def add_sign_quad(b: ArchitecturalBuilder, mat: str, bl, br, tr, tl):
    pos, norm, uv, idx = b._b(mat)
    v0, v1, v2, v3 = np.array(bl, float), np.array(br, float), np.array(tr, float), np.array(tl, float)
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


def add_beam(b: ArchitecturalBuilder, mat: str, p0, p1, w: float, h: float, uv_scale: float = 0.35):
    a = np.array(p0, dtype=float)
    c = np.array(p1, dtype=float)
    d = c - a
    length = np.linalg.norm(d)
    if length < 1e-6:
        return
    u = d / length
    ref = np.array([0.0, 1.0, 0.0]) if abs(u[1]) < 0.95 else np.array([1.0, 0.0, 0.0])
    side = np.cross(ref, u)
    side /= np.linalg.norm(side)
    up = np.cross(u, side)
    up /= np.linalg.norm(up)

    s = side * (w * 0.5)
    t = up * (h * 0.5)

    a0, a1, a2, a3 = a - s - t, a + s - t, a + s + t, a - s + t
    b0, b1, b2, b3 = c - s - t, c + s - t, c + s + t, c - s + t

    b.add_quad(mat, a0, a1, b1, b0, uv_scale)
    b.add_quad(mat, a1, a2, b2, b1, uv_scale)
    b.add_quad(mat, a2, a3, b3, b2, uv_scale)
    b.add_quad(mat, a3, a0, b0, b3, uv_scale)
    b.add_quad(mat, a0, a3, a2, a1, uv_scale)
    b.add_quad(mat, b0, b1, b2, b3, uv_scale)


def add_sloped_roof_sheet(
    b: ArchitecturalBuilder,
    mat: str,
    x0: float,
    x1: float,
    z0: float,
    z1: float,
    y_z0: float,
    y_z1: float,
    thickness: float = 0.10,
    uv_scale: float = 0.35,
):
    dz = z1 - z0
    dy = y_z1 - y_z0
    ln = math.hypot(dz, dy)
    ny = dz / ln
    nz = -dy / ln
    ty = ny * thickness
    tz = nz * thickness

    t00, t10, t11, t01 = (x0, y_z0, z0), (x1, y_z0, z0), (x1, y_z1, z1), (x0, y_z1, z1)
    b00, b10, b11, b01 = (x0, y_z0 - ty, z0 - tz), (x1, y_z0 - ty, z0 - tz), (x1, y_z1 - ty, z1 - tz), (x0, y_z1 - ty, z1 - tz)

    b.add_quad(mat, t01, t11, t10, t00, uv_scale)
    b.add_quad(mat, b00, b10, b11, b01, uv_scale)
    b.add_quad(mat, b01, b11, t11, t01, uv_scale)
    b.add_quad(mat, b10, b00, t00, t10, uv_scale)
    b.add_quad(mat, b00, b01, t01, t00, uv_scale)
    b.add_quad(mat, b11, b10, t10, t11, uv_scale)


def add_wall_with_doorway(
    b: ArchitecturalBuilder,
    mat: str,
    x0: float,
    x1: float,
    z_center: float,
    y0: float,
    y1: float,
    thick: float,
    door_x0: float,
    door_x1: float,
    door_h: float,
    along_x: bool = True,
    uv_scale: float = 0.32,
):
    """Build a solid wall with a true open walk-through doorway (left pier, right pier, header lintel)."""
    def put(u0, u1, ya, yb):
        if u1 - u0 < 0.05 or yb - ya < 0.05:
            return
        cu = 0.5 * (u0 + u1)
        cy = 0.5 * (ya + yb)
        if along_x:
            b.add_box(mat, cu, cy, z_center, u1 - u0, yb - ya, thick, uv_scale)
        else:
            b.add_box(mat, z_center, cy, cu, thick, yb - ya, u1 - u0, uv_scale)

    put(x0, door_x0, y0, y1)  # Left wall
    put(door_x1, x1, y0, y1)  # Right wall
    put(door_x0, door_x1, y0 + door_h, y1)  # Lintel above doorway

    # Timber door frame jambs + open wooden door leaf swung inside
    for du in (door_x0 + 0.05, door_x1 - 0.05):
        if along_x:
            b.add_box("warm_wood", du, y0 + door_h * 0.5, z_center, 0.10, door_h, thick + 0.06, 0.5)
        else:
            b.add_box("warm_wood", z_center, y0 + door_h * 0.5, du, thick + 0.06, door_h, 0.10, 0.5)
    if along_x:
        b.add_box("warm_wood", 0.5 * (door_x0 + door_x1), y0 + door_h - 0.05, z_center, door_x1 - door_x0, 0.10, thick + 0.06, 0.5)
    else:
        b.add_box("warm_wood", z_center, y0 + door_h - 0.05, 0.5 * (door_x0 + door_x1), thick + 0.06, 0.10, door_x1 - door_x0, 0.5)


def add_wall_with_window(
    b: ArchitecturalBuilder,
    mat: str,
    u0: float,
    u1: float,
    v_center: float,
    y0: float,
    y1: float,
    thick: float,
    win_u0: float,
    win_u1: float,
    win_y0: float,
    win_y1: float,
    along_x: bool = True,
    uv_scale: float = 0.32,
):
    """Build a wall with an open service window (sill, header, left/right jambs)."""
    def put(a, c, ya, yb):
        if c - a < 0.05 or yb - ya < 0.05:
            return
        cu, cy = 0.5 * (a + c), 0.5 * (ya + yb)
        if along_x:
            b.add_box(mat, cu, cy, v_center, c - a, yb - ya, thick, uv_scale)
        else:
            b.add_box(mat, v_center, cy, cu, thick, yb - ya, c - a, uv_scale)

    put(u0, win_u0, y0, y1)
    put(win_u1, u1, y0, y1)
    put(win_u0, win_u1, y0, win_y0)
    put(win_u0, win_u1, win_y1, y1)
    # Concrete window sill
    cu = 0.5 * (win_u0 + win_u1)
    if along_x:
        b.add_box("sunlit_concrete", cu, win_y0, v_center, win_u1 - win_u0 + 0.16, 0.10, thick + 0.14, 0.4)
    else:
        b.add_box("sunlit_concrete", v_center, win_y0, cu, thick + 0.14, 0.10, win_u1 - win_u0 + 0.16, 0.4)


def add_vendor_stall(b: ArchitecturalBuilder, cx: float, y0: float, cz: float, tarp_mat: str, variant: int = 0, face_sign: float = 1.0):
    """1:1 scale Mbare Musika wooden vendor stall (3.6m × 2.1m) with striped tarp, produce crates & burlap sacks."""
    w, d = 3.6, 2.1
    hw, hd = w * 0.5, d * 0.5
    h_front, h_back = 2.48, 2.12
    f = face_sign  # +1 faces +Z, -1 faces -Z

    for sx in (-hw + 0.08, hw - 0.08):
        b.add_box("warm_wood", cx + sx, y0 + h_front * 0.5, cz + f * (hd - 0.08), 0.11, h_front, 0.11, 0.5)
        b.add_box("warm_wood", cx + sx, y0 + h_back * 0.5, cz - f * (hd - 0.08), 0.11, h_back, 0.11, 0.5)
    b.add_box("warm_wood", cx, y0 + h_front - 0.08, cz + f * (hd - 0.08), w, 0.09, 0.09, 0.5)
    b.add_box("warm_wood", cx, y0 + h_back - 0.08, cz - f * (hd - 0.08), w, 0.09, 0.09, 0.5)
    for sx in (-hw + 0.08, 0.0, hw - 0.08):
        add_beam(
            b,
            "warm_wood",
            (cx + sx, y0 + h_back - 0.05, cz - f * (hd - 0.08)),
            (cx + sx, y0 + h_front - 0.05, cz + f * (hd - 0.08)),
            0.08,
            0.09,
            0.5,
        )

    # Front timber counter (height 0.92m — realistic 1:1 counter height)
    b.add_box("warm_wood", cx, y0 + 0.45, cz + f * (hd - 0.40), w - 0.18, 0.90, 0.70, 0.5)
    b.add_box("warm_wood", cx, y0 + 0.93, cz + f * (hd - 0.34), w + 0.06, 0.07, 0.90, 0.5)

    # Rear 2-tier shelving + backboard
    for sh_y in (0.55, 1.25):
        b.add_box("warm_wood", cx, y0 + sh_y, cz - f * (hd - 0.30), w - 0.24, 0.06, 0.48, 0.5)
    b.add_box("warm_wood", cx, y0 + 0.92, cz - f * (hd - 0.06), w - 0.20, 1.72, 0.05, 0.45)

    # 4 front counter crates brimming with tomatoes, golden maize, avocados, and sweet potatoes
    produce_cycle = ["produce_tomatoes", "produce_maize", "produce_avocados", "produce_sweet_potato"]
    for idx_c, ox in enumerate((-1.20, -0.40, 0.40, 1.20)):
        prod_mat = produce_cycle[(variant + idx_c) % 4]
        oz = f * (hd - 0.34)
        b.add_box("warm_wood", cx + ox, y0 + 1.10, cz + oz, 0.64, 0.28, 0.46, 0.65)
        b.add_box(prod_mat, cx + ox, y0 + 1.31, cz + oz, 0.56, 0.16, 0.38, 0.9)
        b.add_box(prod_mat, cx + ox, y0 + 1.40, cz + oz, 0.42, 0.10, 0.28, 0.9)

    # Rear shelf crates + burlap sacks tucked neatly inside stall footprint (zero aisle obstruction!)
    for ox, prod_mat in ((-0.85, produce_cycle[(variant + 1) % 4]), (0.85, produce_cycle[(variant + 2) % 4])):
        b.add_box("warm_wood", cx + ox, y0 + 1.42, cz - f * (hd - 0.30), 0.56, 0.28, 0.38, 0.65)
        b.add_box(prod_mat, cx + ox, y0 + 1.60, cz - f * (hd - 0.30), 0.48, 0.10, 0.30, 0.9)

    b.add_cylinder("burlap_sack", cx - 1.28, y0, cz + f * (hd - 0.10), 0.24, 0.19, 0.58, 8, 0.7)
    b.add_cylinder("burlap_sack", cx + 1.28, y0, cz + f * (hd - 0.10), 0.23, 0.18, 0.52, 8, 0.7)

    # Striped sun tarp canopy
    z0, z1 = cz - hd - 0.16, cz + hd + 0.24
    y_z0, y_z1 = (y0 + h_back + 0.04, y0 + h_front + 0.06) if f > 0 else (y0 + h_front + 0.06, y0 + h_back + 0.04)
    add_sloped_roof_sheet(b, tarp_mat, cx - hw - 0.18, cx + hw + 0.18, z0, z1, y_z0, y_z1, thickness=0.05, uv_scale=0.55)
    b.add_box(tarp_mat, cx, y0 + h_front - 0.13, cz + f * (hd + 0.22), w + 0.36, 0.26, 0.04, 0.55)


def build_mbare_musika_market_shed(mat_lib: dict, out_path: str):
    """
    Reference-locked 1:1 real-life meter scale Mbare Musika open-sided steel-truss market hall:
    - Open-sided sunlit weathered corrugated iron canopy on steel trusses (5.2m eave, 7.6m ridge)
    - Sun-baked concrete paving (zero black ground pads!)
    - Wide 3.0m+ unobstructed walkable pedestrian aisles between wooden vendor stall rows
    - Enterable hollow brick market office & storage room with 2.4m-tall open doorway & interior furniture
    """
    b = ArchitecturalBuilder()

    b.register_custom_material("sunlit_corrugated_galv", make_sunlit_corrugated_material(rust_amount=0.14, seed=101))
    b.register_custom_material("sunlit_corrugated_rust", make_sunlit_corrugated_material(rust_amount=0.42, seed=107))
    b.register_custom_material("sunbaked_paving", make_sunbaked_paving_material())
    b.register_custom_material("sunlit_concrete", make_sunlit_concrete_material())
    b.register_custom_material("interior_plaster", make_interior_plaster_material((0.92, 0.89, 0.82)))
    b.register_custom_material("interior_tile", make_interior_tile_material())
    b.register_custom_material("steel_truss_grey", make_steel_material((0.36, 0.39, 0.42), 0.38, 0.78, seed=61))
    b.register_custom_material("clerestory_louver", make_steel_material((0.86, 0.90, 0.92), 0.28, 0.15, seed=62))
    b.register_custom_material("lamp_glow", make_solid_bright_material((0.98, 0.93, 0.72), 0.20))

    b.register_custom_material("tarp_red_stripe", make_striped_tarp_material((0.84, 0.16, 0.14), (0.96, 0.93, 0.86), seed=21))
    b.register_custom_material("tarp_blue_stripe", make_striped_tarp_material((0.12, 0.38, 0.78), (0.95, 0.78, 0.16), seed=22))
    b.register_custom_material("tarp_green_stripe", make_striped_tarp_material((0.14, 0.56, 0.26), (0.95, 0.94, 0.88), seed=23))
    b.register_custom_material("tarp_ochre_stripe", make_striped_tarp_material((0.90, 0.46, 0.12), (0.96, 0.82, 0.26), seed=24))

    b.register_custom_material("produce_tomatoes", make_produce_material((0.86, 0.14, 0.10), (1.0, 0.45, 0.35), cell=24, seed=41))
    b.register_custom_material("produce_maize", make_produce_material((0.92, 0.74, 0.14), (1.0, 0.94, 0.52), cell=22, seed=42))
    b.register_custom_material("produce_avocados", make_produce_material((0.18, 0.52, 0.18), (0.50, 0.78, 0.32), cell=26, seed=43))
    b.register_custom_material("produce_sweet_potato", make_produce_material((0.76, 0.42, 0.32), (0.92, 0.68, 0.52), cell=26, seed=44))
    b.register_custom_material("burlap_sack", make_burlap_material())

    b.register_custom_material(
        "sign_mbare_musika",
        make_bold_sign_material(
            "MBARE MUSIKA",
            "HARARE CENTRAL PRODUCE MARKET",
            bg_rgb=(16, 74, 42),
            fg_rgb=(252, 220, 68),
            sub_rgb=(248, 248, 242),
            border_rgb=(220, 54, 38),
        ),
    )
    b.register_custom_material(
        "sign_market_office",
        make_bold_sign_material(
            "MARKET OFFICE",
            "STORAGE & ADMINISTRATION",
            bg_rgb=(142, 46, 28),
            fg_rgb=(255, 248, 220),
            sub_rgb=(252, 214, 90),
            border_rgb=(252, 214, 90),
            w=512,
            h=128,
        ),
    )

    # 1. Bright sun-baked concrete paving apron + raised walkable market floor (ZERO black pads!)
    b.add_box("sunbaked_paving", 0.0, 0.04, 0.0, 52.0, 0.08, 36.0, 0.16)
    b.add_box("paving_stone", 0.0, 0.10, 0.0, 47.0, 0.06, 31.5, 0.22)
    # Raised market floor slab (y = 0.0 to 0.24)
    b.add_box("sunlit_concrete", 0.0, 0.12, 0.0, 44.0, 0.24, 28.0, 0.18)
    # Highlighted 3.2m wide central pedestrian walkways
    b.add_box("paving_stone", 0.0, 0.245, 0.0, 43.6, 0.02, 3.2, 0.28)
    b.add_box("paving_stone", 0.0, 0.245, 0.0, 4.0, 0.02, 27.6, 0.28)
    # Gentle walk-on access ramps on all 4 open sides
    for sz in (-14.5, 14.5):
        b.add_box("sunlit_concrete", 0.0, 0.13, sz, 10.0, 0.12, 1.1, 0.3)
    for sx in (-22.5, 22.5):
        b.add_box("sunlit_concrete", sx, 0.13, 0.0, 1.1, 0.12, 6.0, 0.3)

    # Low concrete perimeter curb & safety bollards (keeping all 4 sides OPEN-SIDED like real Mbare Musika!)
    for bx in range(-20, 21, 5):
        if abs(bx) < 3:
            continue
        for bz in (-14.3, 14.3):
            b.add_cylinder("sunlit_concrete", float(bx), 0.12, bz, 0.14, 0.12, 0.78, 8)
            b.add_cylinder("steel_truss_grey", float(bx), 0.88, bz, 0.13, 0.13, 0.07, 8)

    # 2. Open-sided steel-truss sawtooth market canopy (8 column lines × 3 bays)
    col_xs = [-21.0, -15.0, -9.0, -3.4, 3.4, 9.0, 15.0, 21.0]
    bay_zs = [(-12.6, -4.2), (-4.2, 4.2), (4.2, 12.6)]
    col_zs = [-12.6, -4.2, 4.2, 12.6]
    eave_y = 5.30
    ridge_y = 7.60

    for cx_c in col_xs:
        for cz_c in col_zs:
            b.add_box("sunlit_concrete", cx_c, 0.56, cz_c, 0.52, 0.64, 0.52, 0.35)
            b.add_box("steel_truss_grey", cx_c, 0.24 + eave_y * 0.5, cz_c, 0.24, eave_y - 0.24, 0.24, 0.4)

    for cz_c in col_zs:
        b.add_box("steel_truss_grey", 0.0, eave_y, cz_c, 44.4, 0.28, 0.24, 0.4)
        b.add_box("brushed_steel", 0.0, eave_y - 0.14, cz_c + 0.22, 44.6, 0.16, 0.20, 0.4)
        for cx_d in (-21.0, 21.0):
            b.add_cylinder("brushed_steel", cx_d, 0.24, cz_c + 0.26, 0.07, 0.07, eave_y - 0.38, 8)

    # 24 full steel roof trusses with outward-facing beams
    for cx_c in col_xs:
        for z_a, z_b in bay_zs:
            z_peak = z_a + 1.15
            add_beam(b, "steel_truss_grey", (cx_c, eave_y, z_a), (cx_c, eave_y, z_b), 0.14, 0.18)
            add_beam(b, "steel_truss_grey", (cx_c, eave_y, z_a), (cx_c, ridge_y, z_peak), 0.14, 0.18)
            add_beam(b, "steel_truss_grey", (cx_c, ridge_y, z_peak), (cx_c, eave_y, z_b), 0.14, 0.18)
            n_sub = 4
            for k in range(1, n_sub):
                t = k / n_sub
                zk = z_peak + t * (z_b - z_peak)
                yk_top = ridge_y + t * (eave_y - ridge_y)
                add_beam(b, "steel_truss_grey", (cx_c, eave_y, zk), (cx_c, yk_top, zk), 0.09, 0.09)
                z_prev = z_peak + ((k - 1) / n_sub) * (z_b - z_peak)
                add_beam(b, "steel_truss_grey", (cx_c, eave_y, z_prev), (cx_c, yk_top, zk), 0.08, 0.08)
            add_beam(b, "steel_truss_grey", (cx_c, eave_y, z_peak), (cx_c, ridge_y, z_peak), 0.10, 0.10)

    # Weathered sunlit corrugated iron roof bays (mixed galvanized & terracotta-rust patina)
    bay_roof_segments = [(-22.4, -7.5), (-7.5, 7.5), (7.5, 22.4)]
    for b_idx, (z_a, z_b) in enumerate(bay_zs):
        z_peak = z_a + 1.15
        for s_idx, (rx0, rx1) in enumerate(bay_roof_segments):
            roof_mat = "sunlit_corrugated_rust" if ((b_idx + s_idx) % 2 == 1) else "sunlit_corrugated_galv"
            add_sloped_roof_sheet(
                b,
                roof_mat,
                rx0,
                rx1,
                z_peak - 0.12,
                z_b + 0.24,
                ridge_y + 0.18,
                eave_y + 0.16,
                thickness=0.11,
                uv_scale=0.35,
            )
        b.add_box("brushed_steel", 0.0, ridge_y + 0.24, z_peak, 45.0, 0.12, 0.34, 0.4)
        for t in (0.2, 0.45, 0.7, 0.92):
            zp = z_peak + t * (z_b - z_peak)
            yp = ridge_y + t * (eave_y - ridge_y)
            b.add_box("steel_truss_grey", 0.0, yp + 0.02, zp, 44.4, 0.12, 0.10, 0.4)
        add_sloped_roof_sheet(
            b,
            "clerestory_louver",
            -21.6,
            21.6,
            z_a,
            z_peak,
            eave_y + 0.15,
            ridge_y,
            thickness=0.06,
            uv_scale=0.45,
        )
        for mx in range(-21, 22, 3):
            add_beam(b, "steel_truss_grey", (float(mx), eave_y + 0.15, z_a), (float(mx), ridge_y + 0.04, z_peak), 0.08, 0.10)

    # 3. Bold MBARE MUSIKA fascia signboard on front (+Z) eave & hanging central aisle banner
    for z_sign, z_dir in ((12.95, 1.0), (-12.95, -1.0)):
        sign_w, sign_h = 9.6, 2.05
        sy = eave_y + 0.35
        b.add_box("steel_truss_grey", 0.0, sy, z_sign - z_dir * 0.14, sign_w + 0.30, sign_h + 0.24, 0.22, 0.4)
        hx, hy = sign_w * 0.5, sign_h * 0.5
        if z_dir > 0:
            add_sign_quad(b, "sign_mbare_musika", (-hx, sy - hy, z_sign), (hx, sy - hy, z_sign), (hx, sy + hy, z_sign), (-hx, sy + hy, z_sign))
        else:
            add_sign_quad(b, "sign_mbare_musika", (hx, sy - hy, z_sign), (-hx, sy - hy, z_sign), (-hx, sy + hy, z_sign), (hx, sy + hy, z_sign))
        for lx in (-3.2, -1.1, 1.1, 3.2):
            b.add_box("steel_truss_grey", lx, sy + hy + 0.12, z_sign + z_dir * 0.25, 0.07, 0.07, 0.55, 0.5)
            b.add_cylinder("lamp_glow", lx, sy + hy - 0.06, z_sign + z_dir * 0.50, 0.14, 0.07, 0.18, 8)

    # Hanging interior MBARE MUSIKA banner over central cross-aisle (Z = +4.2)
    hb_w, hb_h, hb_y = 5.4, 1.25, 4.35
    b.add_box("steel_truss_grey", 0.0, hb_y, 4.2, hb_w + 0.16, hb_h + 0.14, 0.10, 0.4)
    for sx in (-2.2, 2.2):
        b.add_box("brushed_steel", sx, 5.05, 4.2, 0.05, 0.70, 0.05, 0.5)
    add_sign_quad(b, "sign_mbare_musika", (-hb_w * 0.5, hb_y - hb_h * 0.5, 4.26), (hb_w * 0.5, hb_y - hb_h * 0.5, 4.26), (hb_w * 0.5, hb_y + hb_h * 0.5, 4.26), (-hb_w * 0.5, hb_y + hb_h * 0.5, 4.26))

    # 4. ENTERABLE BRICK MARKET OFFICE & STORAGE ROOM (back-right bay: X=[11.5, 20.5], Z=[-12.0, -5.8], H=3.6m)
    # Hollow walls with a 2.4m-tall × 2.0m-wide OPEN doorway facing the central aisle (+Z = -5.8)
    ox0, ox1 = 11.5, 20.5
    oz0, oz1 = -12.0, -5.8
    oy0, oy1 = 0.24, 3.84
    wt = 0.30

    # Smooth tiled walkable interior floor
    b.add_box("interior_tile", 0.5 * (ox0 + ox1), oy0 + 0.02, 0.5 * (oz0 + oz1), ox1 - ox0 - 0.2, 0.04, oz1 - oz0 - 0.2, 0.45)
    # Back wall (solid brick exterior + plaster interior lining)
    b.add_box("terracotta_brick", 0.5 * (ox0 + ox1), 0.5 * (oy0 + oy1), oz0, ox1 - ox0, oy1 - oy0, wt, 0.32)
    b.add_box("interior_plaster", 0.5 * (ox0 + ox1), 0.5 * (oy0 + oy1), oz0 + wt * 0.5 + 0.02, ox1 - ox0 - wt, oy1 - oy0 - 0.1, 0.04, 0.35)
    # Right wall (solid brick + interior plaster)
    b.add_box("terracotta_brick", ox1, 0.5 * (oy0 + oy1), 0.5 * (oz0 + oz1), wt, oy1 - oy0, oz1 - oz0, 0.32)
    b.add_box("interior_plaster", ox1 - wt * 0.5 - 0.02, 0.5 * (oy0 + oy1), 0.5 * (oz0 + oz1), 0.04, oy1 - oy0 - 0.1, oz1 - oz0 - wt, 0.35)
    # Left wall with open clerk service window facing the market hall (-X = 11.5)
    add_wall_with_window(b, "terracotta_brick", oz0, oz1, ox0, oy0, oy1, wt, -10.0, -7.8, oy0 + 1.15, oy0 + 2.25, along_x=False)
    # Front wall (+Z = -5.8) with wide 2.4m-tall × 2.0m-wide OPEN walk-through doorway (X = 15.0 to 17.0)
    add_wall_with_doorway(b, "terracotta_brick", ox0, ox1, oz1, oy0, oy1, wt, 15.0, 17.0, 2.40, along_x=True)
    # Open wooden door leaf swung inward against interior wall
    b.add_box("warm_wood", 15.10, oy0 + 1.18, oz1 - 0.65, 0.07, 2.34, 1.05, 0.5)
    # Office flat concrete ceiling/roof slab (sits cleanly beneath the 5.3m market canopy)
    b.add_box("sunlit_concrete", 0.5 * (ox0 + ox1), oy1 + 0.10, 0.5 * (oz0 + oz1), ox1 - ox0 + 0.4, 0.20, oz1 - oz0 + 0.4, 0.3)
    # MARKET OFFICE signboard mounted right above the 2.4m open doorway
    add_sign_quad(b, "sign_market_office", (14.2, oy0 + 2.65, oz1 + 0.18), (17.8, oy0 + 2.65, oz1 + 0.18), (17.8, oy0 + 3.45, oz1 + 0.18), (14.2, oy0 + 3.45, oz1 + 0.18))

    # Walkable furnished interior of the brick market office & storage room:
    # 1) Market master's timber desk & bench near the left service window (X = 12.1 to 13.8, Z = -9.6 to -7.8)
    b.add_box("warm_wood", 12.9, oy0 + 0.76, -8.8, 1.5, 0.08, 0.90, 0.5)
    for dx in (-0.65, 0.65):
        b.add_box("warm_wood", 12.9 + dx, oy0 + 0.38, -8.8, 0.10, 0.76, 0.80, 0.5)
    b.add_box("warm_wood", 13.8, oy0 + 0.45, -8.8, 0.45, 0.08, 0.45, 0.5)
    b.add_box("steel_truss_grey", 13.8, oy0 + 0.22, -8.8, 0.38, 0.44, 0.38, 0.5)
    # 2) Heavy timber storage racks along back wall (Z = -11.3) loaded with crates & burlap grain sacks
    for sx in (13.4, 16.0, 18.6):
        for sh_y in (0.65, 1.45, 2.25):
            b.add_box("warm_wood", sx, oy0 + sh_y, -11.35, 2.2, 0.07, 0.75, 0.5)
        for px in (-1.05, 1.05):
            b.add_box("steel_truss_grey", sx + px, oy0 + 1.35, -11.35, 0.08, 2.70, 0.70, 0.5)
        # Crates & produce stored on shelves
        b.add_box("warm_wood", sx - 0.45, oy0 + 0.85, -11.35, 0.65, 0.32, 0.50, 0.6)
        b.add_box("produce_maize", sx - 0.45, oy0 + 1.05, -11.35, 0.55, 0.10, 0.40, 0.9)
        b.add_box("warm_wood", sx + 0.45, oy0 + 1.65, -11.35, 0.65, 0.32, 0.50, 0.6)
        b.add_box("produce_tomatoes", sx + 0.45, oy0 + 1.85, -11.35, 0.55, 0.10, 0.40, 0.9)
    # Stacked burlap grain sacks in right corner of storage room (X = 19.2, Z = -9.0)
    for sz in (-9.6, -8.9, -8.2):
        b.add_cylinder("burlap_sack", 19.4, oy0, sz, 0.28, 0.22, 0.65, 8, 0.7)
        b.add_cylinder("burlap_sack", 18.8, oy0, sz, 0.26, 0.20, 0.58, 8, 0.7)

    # 5. 18 wooden vendor stalls arranged with guaranteed >= 3.0m wide open pedestrian aisles!
    # Row Z positions: -9.5 (faces +Z), -3.5 (faces +Z), +3.5 (faces -Z), +9.5 (faces -Z)
    # Wait: gap between -3.5 (extends to -2.45) and +3.5 (extends to +2.45) = 4.9m central aisle!
    # Gap between -9.5 (extends to -8.45) and -3.5 (extends to -4.55) = 3.9m wide north aisle!
    # Gap between +3.5 (extends to +4.55) and +9.5 (extends to +8.45) = 3.9m wide south aisle!
    # X columns: -17.5, -11.8, -6.0, +6.0, +11.8, +17.5 -> 8.4m central X cross-aisle (clear >= 4.0m)!
    # Skip back-right stalls overlapping the brick Market Office (X >= 10, Z <= -5)
    stall_xs = [-17.6, -11.8, -6.0, 6.0, 11.8, 17.6]
    stall_rows = [(-9.5, 1.0), (-3.5, 1.0), (3.5, -1.0), (9.5, -1.0)]
    tarp_cycle = ["tarp_red_stripe", "tarp_blue_stripe", "tarp_ochre_stripe", "tarp_green_stripe"]
    stall_idx = 0
    for r_idx, (sz, face_s) in enumerate(stall_rows):
        for c_idx, sx in enumerate(stall_xs):
            # Leave space for the enterable Brick Market Office & a wide open 4m doorway apron
            if (sx > 9.5 and sz < -5.0) or (sx > 14.0 and sz < -2.0):
                continue
            tarp = tarp_cycle[(r_idx * 3 + c_idx) % len(tarp_cycle)]
            add_vendor_stall(b, sx, 0.24, sz, tarp, variant=stall_idx, face_sign=face_s)
            stall_idx += 1

    # 6. Perimeter light poles & benches
    lamp_coords = [
        (-19.5, 15.2), (-8.5, 15.2), (8.5, 15.2), (19.5, 15.2),
        (-19.5, -15.2), (19.5, -15.2), (-23.8, 6.5), (23.8, 6.5),
    ]
    for lx, lz in lamp_coords:
        b.add_cylinder("steel_truss_grey", lx, 0.12, lz, 0.22, 0.16, 0.9, 10)
        b.add_cylinder("steel_truss_grey", lx, 1.02, lz, 0.10, 0.07, 4.5, 10)
        b.add_box("steel_truss_grey", lx, 5.42, lz, 1.15, 0.10, 0.10, 0.5)
        for ox in (-0.48, 0.48):
            b.add_cylinder("lamp_glow", lx + ox, 5.48, lz, 0.15, 0.21, 0.36, 10)
            b.add_cylinder("steel_truss_grey", lx + ox, 5.84, lz, 0.23, 0.04, 0.16, 10)

    for bx in (-6.5, 6.5):
        b.add_bench(bx, 0.12, 15.6, rot_90=False)

    return b.export_glb(out_path, "MbareMusikaMarketShed", mat_lib)


def add_floodlight_pylon(b: ArchitecturalBuilder, cx: float, cz: float):
    b.add_box("sunlit_concrete", cx, 0.45, cz, 3.4, 0.90, 3.4, 0.3)
    b.add_box("sunlit_concrete", cx, 2.05, cz, 2.6, 2.30, 2.6, 0.3)
    b.add_box("steel_truss_grey", cx, 3.26, cz, 2.75, 0.14, 2.75, 0.4)

    n_bays = 8
    y_bot, y_top = 3.3, 26.5
    r_bot, r_top = 1.15, 0.52

    def corner_pt(level_idx, sx, sz):
        t = level_idx / n_bays
        y = y_bot + t * (y_top - y_bot)
        r = r_bot + t * (r_top - r_bot)
        return (cx + sx * r, y, cz + sz * r)

    corners = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
    for i in range(n_bays):
        for c_i in range(4):
            sx0, sz0 = corners[c_i]
            sx1, sz1 = corners[(c_i + 1) % 4]
            p00, p01 = corner_pt(i, sx0, sz0), corner_pt(i + 1, sx0, sz0)
            p10, p11 = corner_pt(i, sx1, sz1), corner_pt(i + 1, sx1, sz1)
            add_beam(b, "steel_truss_grey", p00, p01, 0.18, 0.18, 0.4)
            add_beam(b, "steel_truss_grey", p01, p11, 0.11, 0.11, 0.4)
            add_beam(b, "brushed_steel", p00, p11, 0.08, 0.08, 0.4)
            add_beam(b, "brushed_steel", p10, p01, 0.08, 0.08, 0.4)

    for py, pr in ((15.0, 1.35), (26.5, 1.55)):
        b.add_box("steel_truss_grey", cx, py, cz, pr * 2.0, 0.14, pr * 2.0, 0.4)
        for side in (-pr, pr):
            b.add_box("brushed_steel", cx, py + 0.95, cz + side, pr * 2.0, 0.06, 0.06, 0.5)
            b.add_box("brushed_steel", cx + side, py + 0.95, cz, 0.06, 0.06, pr * 2.0, 0.5)
        for sx, sz in corners:
            b.add_box("brushed_steel", cx + sx * pr, py + 0.50, cz + sz * pr, 0.07, 1.0, 0.07, 0.5)

    head_y0, head_y1 = 27.0, 31.2
    head_w = 5.6
    row_ys = [27.3, 28.5, 29.7, 30.9]
    for ry in row_ys:
        tilt_z = (ry - head_y0) * 0.24
        b.add_box("steel_truss_grey", cx, ry, cz + tilt_z, head_w, 0.18, 0.22, 0.4)
    for ox in (-head_w * 0.46, 0.0, head_w * 0.46):
        add_beam(
            b,
            "steel_truss_grey",
            (cx + ox, head_y0 - 0.3, cz),
            (cx + ox, head_y1, cz + (head_y1 - head_y0) * 0.24),
            0.18,
            0.20,
            0.4,
        )
    for ox in (-1.4, 1.4):
        add_beam(b, "steel_truss_grey", (cx + ox, 26.5, cz - 1.1), (cx + ox, 30.5, cz + 0.8), 0.14, 0.14, 0.4)

    col_xs = [-2.25, -1.35, -0.45, 0.45, 1.35, 2.25]
    for ry in row_ys:
        tilt_z = (ry - head_y0) * 0.24
        for ox in col_xs:
            lx = cx + ox
            lz = cz + tilt_z + 0.22
            b.add_box("brushed_steel", lx, ry, lz, 0.64, 0.54, 0.34, 0.6)
            b.add_box("lamp_glow", lx, ry, lz + 0.18, 0.56, 0.46, 0.06, 0.6)


def add_walkable_staircase(
    b: ArchitecturalBuilder,
    cx: float,
    width: float,
    z_start: float,
    y_start: float,
    z_end: float,
    y_end: float,
    n_steps: int,
):
    """Build a true walkable concrete staircase with individual risers/treads and steel handrails."""
    dz = (z_end - z_start) / n_steps
    dy = (y_end - y_start) / n_steps
    for i in range(n_steps):
        zc = z_start + (i + 0.5) * dz
        yt = y_start + (i + 1) * dy
        b.add_box("sunlit_concrete", cx, yt - abs(dy) * 0.5, zc, width, abs(dy) + 0.12, abs(dz) + 0.06, 0.3)
    # Side stringer handrails
    for side in (-width * 0.48, width * 0.48):
        add_beam(b, "brushed_steel", (cx + side, y_start + 0.95, z_start), (cx + side, y_end + 0.95, z_end), 0.07, 0.07, 0.5)
        for k in range(0, n_steps + 1, max(1, n_steps // 4)):
            t = k / n_steps
            zk = z_start + t * (z_end - z_start)
            yk = y_start + t * (y_end - y_start)
            b.add_box("steel_truss_grey", cx + side, yk + 0.48, zk, 0.06, 0.96, 0.06, 0.5)


def build_rufaro_stadium_stand(mat_lib: dict, out_path: str):
    """
    Reference-locked 1:1 real-life meter scale Rufaro Stadium Main Grandstand (Mbare, Harare):
    - Hollow walkable ground-level concourse & full walk-through central player tunnel straight onto pitch
    - Enterable ground-level Changing Room (with benches & lockers) and Ticket Office (with counter) via 2.4m open doorways
    - Two walkable concrete staircases leading from ground concourse up to tiered seating and upper VIP Press Box
    - Walkable upper VIP Press & Commentary Box with open rear doorway, broadcast desk & tinted glazing
    - Reference-accurate Rufaro overhanging corrugated roof with slender support columns, steel trusses,
      terracotta mid-tier wall, pitch-side ad boards & fence, corner floodlights, and bright emerald lined pitch
    """
    b = ArchitecturalBuilder()

    b.register_custom_material("sunlit_corrugated_galv", make_sunlit_corrugated_material(rust_amount=0.10, seed=111))
    b.register_custom_material("sunbaked_paving", make_sunbaked_paving_material())
    b.register_custom_material("sunlit_concrete", make_sunlit_concrete_material())
    b.register_custom_material("interior_plaster", make_interior_plaster_material((0.92, 0.90, 0.84)))
    b.register_custom_material("interior_tile", make_interior_tile_material())
    b.register_custom_material("steel_truss_grey", make_steel_material((0.38, 0.42, 0.46), 0.36, 0.78, seed=65))
    b.register_custom_material("rail_sky_blue", make_steel_material((0.48, 0.68, 0.80), 0.32, 0.65, seed=66))
    b.register_custom_material("emerald_pitch", make_emerald_pitch_material())
    b.register_custom_material("pitch_white", make_solid_bright_material((0.97, 0.98, 0.97), 0.75))
    b.register_custom_material("lamp_glow", make_solid_bright_material((0.99, 0.96, 0.82), 0.18))

    b.register_custom_material("seat_dynamos_blue", make_painted_seat_material((0.10, 0.34, 0.78), seed=31))
    b.register_custom_material("seat_gold", make_painted_seat_material((0.94, 0.74, 0.14), seed=32))
    b.register_custom_material("seat_emerald", make_painted_seat_material((0.12, 0.58, 0.28), seed=33))
    b.register_custom_material("seat_crimson", make_painted_seat_material((0.82, 0.16, 0.18), seed=34))

    b.register_custom_material(
        "sign_dynamos_rufaro",
        make_bold_sign_material(
            "RUFARO STADIUM",
            "DYNAMOS FC  •  MBARE, HARARE",
            bg_rgb=(12, 42, 98),
            fg_rgb=(252, 222, 66),
            sub_rgb=(245, 248, 255),
            border_rgb=(245, 248, 255),
        ),
    )
    b.register_custom_material(
        "sign_rufaro_tunnel",
        make_bold_sign_material(
            "RUFARO STADIUM",
            "PLAYERS TUNNEL",
            bg_rgb=(14, 52, 108),
            fg_rgb=(255, 255, 255),
            sub_rgb=(252, 222, 66),
            border_rgb=(252, 222, 66),
            w=512,
            h=128,
        ),
    )
    b.register_custom_material(
        "sign_changing_room",
        make_bold_sign_material("CHANGING ROOM", "HOME & AWAY TEAMS", bg_rgb=(16, 62, 118), fg_rgb=(255, 255, 255), sub_rgb=(252, 222, 66), border_rgb=(252, 222, 66), w=512, h=128),
    )
    b.register_custom_material(
        "sign_ticket_office",
        make_bold_sign_material("TICKET OFFICE", "MATCHDAY ENTRY", bg_rgb=(156, 36, 32), fg_rgb=(255, 255, 255), sub_rgb=(252, 222, 66), border_rgb=(252, 222, 66), w=512, h=128),
    )
    b.register_custom_material(
        "ad_board_red",
        make_bold_sign_material("HARARE FOOTBALL", "RUFARO STADIUM • MBARE", bg_rgb=(188, 28, 30), fg_rgb=(255, 255, 255), sub_rgb=(252, 220, 72), border_rgb=(255, 255, 255), w=512, h=128),
    )

    stand_w = 56.0
    hw = stand_w * 0.5
    fl_y = 0.16  # Walkable ground floor level

    # 1. Sun-baked concourse paving, pitch perimeter apron & bright emerald lined football pitch (ZERO black pads!)
    b.add_box("sunbaked_paving", 0.0, 0.04, -3.5, 68.0, 0.08, 29.0, 0.16)
    b.add_box("sunlit_concrete", 0.0, 0.11, -3.5, 58.0, 0.10, 22.0, 0.20)  # Ground-level walkable concourse floor!
    b.add_box("paving_stone", 0.0, 0.10, -14.2, 62.0, 0.08, 6.4, 0.22)
    b.add_box("paving_stone", 0.0, 0.10, 9.6, 66.0, 0.08, 3.0, 0.22)

    # Bright emerald mowed football pitch (Z = +10.8 to +24.0)
    b.add_box("emerald_pitch", 0.0, 0.11, 17.4, 68.0, 0.08, 13.2, 0.12)
    ly = 0.165
    b.add_box("pitch_white", 0.0, ly, 11.4, 66.5, 0.025, 0.22, 0.5)
    b.add_box("pitch_white", 0.0, ly, 21.6, 32.22, 0.025, 0.22, 0.5)
    b.add_box("pitch_white", -16.0, ly, 16.5, 0.22, 0.025, 10.2, 0.5)
    b.add_box("pitch_white", 16.0, ly, 16.5, 0.22, 0.025, 10.2, 0.5)
    b.add_box("pitch_white", 0.0, ly, 15.6, 15.22, 0.025, 0.20, 0.5)
    b.add_box("pitch_white", -7.5, ly, 13.5, 0.20, 0.025, 4.2, 0.5)
    b.add_box("pitch_white", 7.5, ly, 13.5, 0.20, 0.025, 4.2, 0.5)
    b.add_cylinder("pitch_white", 0.0, 0.15, 18.6, 0.26, 0.26, 0.03, 12)
    arc_r = 5.2
    for i in range(10):
        a0, a1 = math.radians(-52 + i * 10.4), math.radians(-52 + (i + 1) * 10.4)
        add_beam(b, "pitch_white", (arc_r * math.sin(a0), ly, 18.6 + arc_r * math.cos(a0)), (arc_r * math.sin(a1), ly, 18.6 + arc_r * math.cos(a1)), 0.20, 0.03, 0.5)

    # 2. WALKABLE GROUND-LEVEL CONCOURSE, OPEN REAR PORTALS, CHANGING ROOM & TICKET OFFICE (y = 0.16 to 4.1m)
    # Rear facade wall at Z = -10.6: OPEN ground-level entry portals at X=[-24,-20], X=[-4,+4], X=[+20,+24]!
    # Upper rear facade wall (y = 4.1 to 10.6) spans continuously above the concourse portals
    b.add_box("sunlit_concrete", 0.0, 7.35, -10.6, stand_w, 6.5, 0.55, 0.22)
    for i in range(8):
        bx = -24.5 + i * 7.0
        b.add_box("terracotta_brick", bx, 7.35, -10.92, 5.8, 5.8, 0.22, 0.28)
        for ly_f in (6.8, 7.8, 8.8):
            b.add_box("sunlit_concrete", bx, ly_f, -11.12, 4.6, 0.14, 0.30, 0.4)
        b.add_box("sunlit_concrete", bx - 3.5, 5.4, -10.95, 0.80, 10.8, 0.80, 0.25)
    b.add_box("sunlit_concrete", hw, 5.4, -10.95, 0.80, 10.8, 0.80, 0.25)

    # Ground-level rear wall sections between open portals (leaving wide open concourse entrances!)
    # Left end wall X=[-28, -24.5] solid; X=[-24.5, -19.5] OPEN stair/concourse entry
    b.add_box("terracotta_brick", -26.25, 2.1, -10.6, 3.5, 4.0, 0.48, 0.3)
    b.add_box("terracotta_brick", 26.25, 2.1, -10.6, 3.5, 4.0, 0.48, 0.3)
    # Rear canopy hood over central open concourse entrance (X=[-5.5, +5.5])
    b.add_box("sunlit_concrete", 0.0, 4.35, -11.6, 12.6, 0.40, 2.0, 0.3)

    # --- ENTERABLE ROOM A: HOME/AWAY CHANGING ROOM (X = -19.0 to -6.5, Z = -10.6 to -3.2, y = 0.16 to 3.9) ---
    cr_x0, cr_x1 = -19.0, -6.5
    cr_z0, cr_z1 = -10.6, -3.2
    cr_y1 = 3.90
    b.add_box("interior_tile", 0.5 * (cr_x0 + cr_x1), fl_y + 0.02, 0.5 * (cr_z0 + cr_z1), cr_x1 - cr_x0 - 0.3, 0.04, cr_z1 - cr_z0 - 0.3, 0.45)
    # Rear wall (-Z = -10.6) with 2.4m-tall × 2.0m-wide OPEN doorway from rear plaza (X = -14.0 to -12.0)
    add_wall_with_doorway(b, "terracotta_brick", cr_x0, cr_x1, cr_z0, fl_y, cr_y1, 0.34, -14.0, -12.0, 2.40, along_x=True)
    # Front interior wall (+Z = -3.2) solid plaster/concrete separating from under-tier zone
    b.add_box("interior_plaster", 0.5 * (cr_x0 + cr_x1), 0.5 * (fl_y + cr_y1), cr_z1, cr_x1 - cr_x0, cr_y1 - fl_y, 0.26, 0.35)
    # Outer left wall (-X = -19.0) solid
    b.add_box("interior_plaster", cr_x0, 0.5 * (fl_y + cr_y1), 0.5 * (cr_z0 + cr_z1), 0.26, cr_y1 - fl_y, cr_z1 - cr_z0, 0.35)
    # Inner right wall (+X = -6.5) with 2.4m-tall × 2.2m-wide OPEN doorway leading straight to the Central Player Tunnel!
    add_wall_with_doorway(b, "interior_plaster", cr_z0, cr_z1, cr_x1, fl_y, cr_y1, 0.28, -7.8, -5.6, 2.40, along_x=False)
    # Ceiling slab over Changing Room
    b.add_box("sunlit_concrete", 0.5 * (cr_x0 + cr_x1), cr_y1 + 0.12, 0.5 * (cr_z0 + cr_z1), cr_x1 - cr_x0 + 0.2, 0.24, cr_z1 - cr_z0 + 0.2, 0.3)
    # Signboard above Changing Room tunnel-side doorway
    add_sign_quad(b, "sign_changing_room", (cr_x1 + 0.18, fl_y + 2.55, -5.2), (cr_x1 + 0.18, fl_y + 2.55, -8.2), (cr_x1 + 0.18, fl_y + 3.25, -8.2), (cr_x1 + 0.18, fl_y + 3.25, -5.2))
    # Interior Changing Room furnishings: perimeter wooden player benches, team lockers, central kit table
    b.add_box("warm_wood", -12.8, fl_y + 0.48, cr_z1 - 0.65, 9.6, 0.08, 0.55, 0.5)
    for lx in (-17.0, -14.0, -11.0, -8.4):
        b.add_box("steel_truss_grey", lx, fl_y + 0.24, cr_z1 - 0.65, 0.08, 0.48, 0.45, 0.5)
    for lk_x in (-17.5, -16.3, -15.1, -10.5, -9.3, -8.1):
        b.add_box("seat_dynamos_blue", lk_x, fl_y + 1.05, cr_z0 + 0.52, 0.95, 2.05, 0.52, 0.5)
    b.add_box("warm_wood", -12.8, fl_y + 0.80, -6.8, 2.8, 0.08, 1.1, 0.5)
    for lx in (-13.9, -11.7):
        b.add_box("steel_truss_grey", lx, fl_y + 0.40, -6.8, 0.08, 0.80, 0.90, 0.5)

    # --- ENTERABLE ROOM B: TICKET & MATCH OFFICE (X = +6.5 to +19.0, Z = -10.6 to -3.2, y = 0.16 to 3.9) ---
    to_x0, to_x1 = 6.5, 19.0
    to_z0, to_z1 = -10.6, -3.2
    b.add_box("interior_tile", 0.5 * (to_x0 + to_x1), fl_y + 0.02, 0.5 * (to_z0 + to_z1), to_x1 - to_x0 - 0.3, 0.04, to_z1 - to_z0 - 0.3, 0.45)
    # Rear wall (-Z = -10.6) with 2.4m-tall × 2.0m-wide OPEN doorway (X = +12.0 to +14.0)
    add_wall_with_doorway(b, "terracotta_brick", to_x0, to_x1, to_z0, fl_y, cr_y1, 0.34, 12.0, 14.0, 2.40, along_x=True)
    # Front interior wall (+Z = -3.2) solid
    b.add_box("interior_plaster", 0.5 * (to_x0 + to_x1), 0.5 * (fl_y + cr_y1), to_z1, to_x1 - to_x0, cr_y1 - fl_y, 0.26, 0.35)
    # Outer right wall (+X = +19.0) solid
    b.add_box("interior_plaster", to_x1, 0.5 * (fl_y + cr_y1), 0.5 * (to_z0 + to_z1), 0.26, cr_y1 - fl_y, to_z1 - to_z0, 0.35)
    # Inner left wall (-X = +6.5) with 2.4m-tall × 2.2m-wide OPEN doorway to Central Concourse!
    add_wall_with_doorway(b, "interior_plaster", to_z0, to_z1, to_x0, fl_y, cr_y1, 0.28, -7.8, -5.6, 2.40, along_x=False)
    b.add_box("sunlit_concrete", 0.5 * (to_x0 + to_x1), cr_y1 + 0.12, 0.5 * (to_z0 + to_z1), to_x1 - to_x0 + 0.2, 0.24, to_z1 - to_z0 + 0.2, 0.3)
    add_sign_quad(b, "sign_ticket_office", (to_x0 - 0.18, fl_y + 2.55, -8.2), (to_x0 - 0.18, fl_y + 2.55, -5.2), (to_x0 - 0.18, fl_y + 3.25, -5.2), (to_x0 - 0.18, fl_y + 3.25, -8.2))
    # Interior Ticket Office furnishings: long ticket sales counter + rear shelving
    b.add_box("warm_wood", 12.8, fl_y + 0.52, -7.2, 7.6, 1.04, 0.80, 0.5)
    b.add_box("sunlit_concrete", 12.8, fl_y + 1.07, -7.2, 7.8, 0.08, 0.96, 0.4)
    for sh_y in (0.70, 1.50):
        b.add_box("warm_wood", 12.8, fl_y + sh_y, to_z1 - 0.55, 8.4, 0.07, 0.55, 0.5)

    # --- WALKABLE FULL-DEPTH CENTRAL PLAYER TUNNEL (X = -3.0 to +3.0, Z = -10.6 straight out to +10.2!) ---
    # Completely open walk-through from rear concourse straight onto the emerald pitch!
    for side in (-1.0, 1.0):
        b.add_box("sunlit_concrete", side * 3.15, 2.05, 3.2, 0.50, 3.9, 11.4, 0.25)
        b.add_box("interior_plaster", side * 2.86, 1.95, 3.2, 0.08, 3.6, 11.0, 0.35)
    # Tunnel ceiling slab (supports upper tiers above it cleanly while leaving 3.7m headroom!)
    b.add_box("sunlit_concrete", 0.0, 4.10, 3.4, 7.0, 0.45, 12.0, 0.25)
    add_sign_quad(b, "sign_rufaro_tunnel", (-3.2, 3.85, 9.44), (3.2, 3.85, 9.44), (3.2, 4.40, 9.44), (-3.2, 4.40, 9.44))
    # Retractable Dynamos blue pitch-side tunnel hood
    for tz in (8.6, 9.4, 10.2):
        b.add_box("brushed_steel", -2.3, 1.45, tz, 0.09, 2.7, 0.09, 0.5)
        b.add_box("brushed_steel", 2.3, 1.45, tz, 0.09, 2.7, 0.09, 0.5)
        b.add_box("brushed_steel", 0.0, 2.82, tz, 4.7, 0.09, 0.09, 0.5)
    b.add_box("seat_dynamos_blue", 0.0, 2.88, 9.4, 4.65, 0.07, 1.75, 0.4)

    # --- TWO WALKABLE CONCRETE STAIRCASES (Left X=-22.5, Right X=+22.5) ---
    # Flight 1: Ground concourse (y=0.16, Z=-9.8) up to mid-level landing (y=4.8, Z=-2.8)
    # Flight 2: Mid-level landing (y=4.8, Z=-2.8) turning back up to Upper Terrace & Press Box deck (y=9.45, Z=-8.8)
    for sx in (-22.2, 22.2):
        add_walkable_staircase(b, sx, 2.4, -9.6, fl_y, -3.2, 4.85, n_steps=16)
        b.add_box("sunlit_concrete", sx, 4.72, -2.1, 5.2, 0.26, 2.4, 0.3)  # Mid-level landing
        s_off = -2.4 if sx < 0 else 2.4
        add_walkable_staircase(b, sx + s_off, 2.2, -2.6, 4.85, -8.4, 9.48, n_steps=15)

    # Stepped side gable walls (hollow concrete frame + terracotta brick)
    for sx in (-hw, hw):
        b.add_box("sunlit_concrete", sx, 5.1, -7.8, 0.65, 10.2, 5.6, 0.22)
        b.add_box("terracotta_brick", sx + (0.20 if sx > 0 else -0.20), 4.9, -7.8, 0.35, 8.8, 4.8, 0.28)
        b.add_box("sunlit_concrete", sx, 3.3, -0.5, 0.65, 6.6, 9.2, 0.22)
        b.add_box("terracotta_brick", sx + (0.20 if sx > 0 else -0.20), 3.1, -0.5, 0.35, 5.6, 8.2, 0.28)
        b.add_box("sunlit_concrete", sx, 1.6, 6.2, 0.65, 3.2, 4.4, 0.22)

    # 3. Reference-Locked Rufaro Tiered Concrete Seating Bowl, Mid-Tier Brick Wall, Step Aisles & Pitch Ad Boards
    for x0, x1 in ((-hw, -3.4), (3.4, hw)):
        cx_w, w_seg = 0.5 * (x0 + x1), x1 - x0
        b.add_box("sunlit_concrete", cx_w, 0.85, 8.2, w_seg, 1.70, 0.42, 0.25)
        # Pitch-side advertising boards (authentic Rufaro red/white boards along front wall!)
        for ad_i in range(3):
            ax0 = x0 + 0.6 + ad_i * ((w_seg - 1.2) / 3.0)
            ax1 = ax0 + ((w_seg - 1.2) / 3.0) - 0.3
            add_sign_quad(b, "ad_board_red", (ax0, 0.20, 8.44), (ax1, 0.20, 8.44), (ax1, 1.25, 8.44), (ax0, 1.25, 8.44))
        # Iconic Rufaro light-blue/galvanized front safety railing
        b.add_box("rail_sky_blue", cx_w, 2.25, 8.22, w_seg - 0.2, 0.07, 0.07, 0.5)
        b.add_box("rail_sky_blue", cx_w, 1.95, 8.22, w_seg - 0.2, 0.05, 0.05, 0.5)
        n_posts = max(3, int(w_seg / 2.6))
        for k in range(n_posts + 1):
            px = x0 + 0.3 + k * ((w_seg - 0.6) / n_posts)
            b.add_box("rail_sky_blue", px, 1.98, 8.22, 0.07, 0.62, 0.07, 0.5)

    n_tiers = 14
    z_front = 7.6
    tier_depth = 0.96
    tier_rise = 0.56
    base_y = 1.65
    aisle_xs = [-21.0, -10.5, 0.0, 10.5, 21.0]
    aisle_w = 1.60

    def pick_seat_color(tier_idx, block_cx):
        if tier_idx in (4, 5, 11, 12):
            return "seat_gold"
        if abs(block_cx) > 21.5:
            return "seat_crimson" if (tier_idx % 2 == 0) else "seat_gold"
        if abs(block_cx) > 10.5:
            return "seat_emerald" if (tier_idx >= 7) else "seat_dynamos_blue"
        return "seat_dynamos_blue"

    for t in range(n_tiers):
        yt = base_y + t * tier_rise
        zt = z_front - t * tier_depth
        spans = [(-hw + 0.35, -3.4), (3.4, hw - 0.35)] if t < 5 else [(-hw + 0.35, hw - 0.35)]
        for x0, x1 in spans:
            b.add_box("sunlit_concrete", 0.5 * (x0 + x1), yt - tier_rise * 0.5, zt, x1 - x0, tier_rise + 0.14, tier_depth + 0.06, 0.22)

        if t == 6:
            # Iconic Rufaro mid-level terracotta-brick retaining band + sky-blue crush barriers
            b.add_box("terracotta_brick", 0.0, yt + 0.42, zt + 0.42, stand_w - 1.2, 0.78, 0.18, 0.3)
            barrier_spans = [(-26.5, -22.2), (-19.6, -11.8), (-9.2, -1.2), (1.2, 9.2), (11.8, 19.6), (22.2, 26.5)]
            for bx0, bx1 in barrier_spans:
                bcx, bw = 0.5 * (bx0 + bx1), bx1 - bx0
                b.add_box("rail_sky_blue", bcx, yt + 1.05, zt + 0.40, bw, 0.07, 0.07, 0.5)
                for p_i in range(3):
                    px = bx0 + p_i * (bw * 0.5)
                    b.add_box("rail_sky_blue", px, yt + 0.72, zt + 0.40, 0.07, 0.70, 0.07, 0.5)
            continue

        cuts = []
        for ax in aisle_xs:
            if t < 5 and abs(ax) < 0.1:
                continue
            cuts.append((ax - aisle_w * 0.5, ax + aisle_w * 0.5))
        if t < 5:
            cuts.append((-3.6, 3.6))
        cuts.sort()

        cur_x = -hw + 0.6
        seat_spans = []
        for c0, c1 in cuts:
            if c0 > cur_x + 0.4:
                seat_spans.append((cur_x, c0))
            cur_x = max(cur_x, c1)
        if hw - 0.6 > cur_x + 0.4:
            seat_spans.append((cur_x, hw - 0.6))

        for sx0, sx1 in seat_spans:
            scx, sw = 0.5 * (sx0 + sx1), sx1 - sx0
            seat_mat = pick_seat_color(t, scx)
            b.add_box(seat_mat, scx, yt + 0.36, zt + 0.08, sw, 0.09, 0.42, 0.5)
            b.add_box(seat_mat, scx, yt + 0.64, zt - 0.14, sw, 0.40, 0.08, 0.5)
            n_br = max(2, int(sw / 2.2) + 1)
            for bi in range(n_br):
                bx = sx0 + 0.2 + bi * ((sw - 0.4) / max(1, n_br - 1))
                b.add_box("steel_truss_grey", bx, yt + 0.18, zt + 0.05, 0.07, 0.36, 0.34, 0.5)

    for ax in aisle_xs:
        start_t = 5 if abs(ax) < 0.1 else 0
        for t in range(start_t, n_tiers):
            yt = base_y + t * tier_rise
            zt = z_front - t * tier_depth
            b.add_box("sunlit_concrete", ax, yt - tier_rise * 0.25, zt + tier_depth * 0.25, aisle_w - 0.15, tier_rise * 0.5, tier_depth * 0.5, 0.3)
        y_a0, z_a0 = base_y + start_t * tier_rise + 0.92, z_front - start_t * tier_depth + 0.3
        y_a1, z_a1 = base_y + (n_tiers - 1) * tier_rise + 0.92, z_front - (n_tiers - 1) * tier_depth - 0.3
        add_beam(b, "rail_sky_blue", (ax, y_a0, z_a0), (ax, y_a1, z_a1), 0.07, 0.07, 0.5)
        for st_t in range(start_t, n_tiers, 3):
            b.add_box("rail_sky_blue", ax, base_y + st_t * tier_rise + 0.48, z_front - st_t * tier_depth, 0.07, 0.96, 0.07, 0.5)

    # Upper concourse walkway deck (y = 9.48) — leave clean staircase landing cutouts at X = ±24.6!
    top_deck_y = base_y + n_tiers * tier_rise
    b.add_box("sunlit_concrete", 0.0, top_deck_y - 0.22, -8.0, 44.0, 0.44, 4.8, 0.22)
    for bx in (-16.0, 16.0):
        b.add_box("rail_sky_blue", bx, top_deck_y + 0.95, -6.2, 8.0, 0.08, 0.08, 0.5)
        for ox in (-3.8, 0.0, 3.8):
            b.add_box("rail_sky_blue", bx + ox, top_deck_y + 0.48, -6.2, 0.08, 0.96, 0.08, 0.5)

    # Team dugouts flanking player tunnel
    for dx, d_seat in ((-10.5, "seat_dynamos_blue"), (10.5, "seat_emerald")):
        b.add_box("sunlit_concrete", dx, 0.20, 9.4, 5.6, 0.12, 1.4, 0.4)
        b.add_box(d_seat, dx, 0.62, 9.15, 5.0, 0.10, 0.46, 0.5)
        b.add_box(d_seat, dx, 0.92, 8.95, 5.0, 0.42, 0.08, 0.5)
        for px in (-2.6, 0.0, 2.6):
            b.add_box("brushed_steel", dx + px, 1.15, 8.82, 0.08, 1.9, 0.08, 0.5)
        add_sloped_roof_sheet(b, "curtain_glass_blue", dx - 2.75, dx + 2.75, 8.75, 10.15, 2.08, 2.26, thickness=0.06, uv_scale=0.5)

    # 4. WALKABLE UPPER VIP PRESS & COMMENTARY BOX (hollow interior + open 2.4m rear doorway + broadcast desk!)
    vip_w = 20.0
    vip_y0 = top_deck_y
    vip_h = 3.35
    b.add_box("interior_tile", 0.0, vip_y0 + 0.03, -7.8, vip_w - 0.6, 0.06, 4.4, 0.45)
    # Rear wall (-Z = -10.1) with OPEN 2.4m-tall × 2.0m-wide entry doorway (X = -1.0 to +1.0)
    add_wall_with_doorway(b, "sunlit_concrete", -vip_w * 0.5, vip_w * 0.5, -10.0, vip_y0, vip_y0 + vip_h, 0.34, -1.0, 1.0, 2.40, along_x=True)
    # Side walls with open side doorways to flanking upper walkways
    for sx in (-vip_w * 0.5 + 0.18, vip_w * 0.5 - 0.18):
        b.add_box("granite_cladding", sx, vip_y0 + vip_h * 0.5, -7.8, 0.36, vip_h, 4.6, 0.3)
    # Front low knee wall + panoramic tinted glazing facing the pitch (+Z = -5.44)
    b.add_box("granite_cladding", 0.0, vip_y0 + 0.52, -5.50, vip_w - 0.4, 1.04, 0.28, 0.3)
    b.add_box("curtain_glass_blue", 0.0, vip_y0 + 1.95, -5.44, vip_w - 0.8, 1.85, 0.10, 0.35)
    for mx in range(-10, 11, 2):
        b.add_box("steel_truss_grey", float(mx), vip_y0 + 1.95, -5.38, 0.12, 1.92, 0.16, 0.5)
    b.add_box("steel_truss_grey", 0.0, vip_y0 + 2.88, -5.38, vip_w - 0.4, 0.16, 0.20, 0.5)
    # Interior commentary broadcast desk & chairs inside the walkable press box!
    b.add_box("warm_wood", 0.0, vip_y0 + 0.84, -6.15, 16.0, 0.09, 0.85, 0.5)
    for cx_d in (-6.0, -2.0, 2.0, 6.0):
        b.add_box("steel_truss_grey", cx_d, vip_y0 + 0.42, -6.15, 0.08, 0.84, 0.72, 0.5)
        b.add_box("seat_dynamos_blue", cx_d, vip_y0 + 0.52, -7.10, 0.52, 0.10, 0.52, 0.5)
        b.add_box("seat_dynamos_blue", cx_d, vip_y0 + 0.88, -7.35, 0.52, 0.62, 0.09, 0.5)
    # VIP Box roof slab & front balcony
    b.add_box("sunlit_concrete", 0.0, vip_y0 + vip_h + 0.15, -7.5, vip_w + 1.2, 0.32, 5.6, 0.25)
    b.add_box("sunlit_concrete", 0.0, vip_y0 + 0.15, -4.75, vip_w + 0.6, 0.28, 1.35, 0.3)
    b.add_box("brushed_steel", 0.0, vip_y0 + 1.05, -4.14, vip_w + 0.4, 0.07, 0.07, 0.5)
    b.add_box("curtain_glass_blue", 0.0, vip_y0 + 0.62, -4.16, vip_w + 0.2, 0.72, 0.06, 0.4)

    # 5. Reference-Locked Cantilevered Steel Truss Canopy + Slender Front Support Columns + Sunlit Corrugated Roof
    truss_xs = [-26.0, -19.5, -13.0, -6.5, 0.0, 6.5, 13.0, 19.5, 26.0]
    z_rear, z_pivot, z_tip = -10.8, -6.0, 7.4
    y_rear_bot, y_rear_top = 11.2, 14.0
    y_pivot_bot, y_pivot_top = 13.0, 14.62
    y_tip = 16.4

    for tx in truss_xs:
        b.add_box("steel_truss_grey", tx, 12.2, z_rear, 0.42, 4.4, 0.42, 0.4)
        add_beam(b, "steel_truss_grey", (tx, 9.6, z_rear - 0.6), (tx, y_rear_top, z_rear), 0.20, 0.20)
        if abs(tx) > 10.5:
            b.add_box("steel_truss_grey", tx, 11.3, z_pivot, 0.32, 3.8, 0.32, 0.4)
        # Signature Rufaro slender tubular mid-terrace steel roof columns!
        if abs(tx) in (13.0, 26.0):
            b.add_cylinder("brushed_steel", tx, 5.2, 1.8, 0.16, 0.14, 9.9, 10)
        add_beam(b, "steel_truss_grey", (tx, y_rear_bot, z_rear), (tx, y_pivot_bot, z_pivot), 0.22, 0.26)
        add_beam(b, "steel_truss_grey", (tx, y_pivot_bot, z_pivot), (tx, y_tip - 0.35, z_tip), 0.20, 0.24)
        add_beam(b, "steel_truss_grey", (tx, y_rear_top, z_rear), (tx, y_pivot_top, z_pivot), 0.22, 0.26)
        add_beam(b, "steel_truss_grey", (tx, y_pivot_top, z_pivot), (tx, y_tip, z_tip), 0.20, 0.24)

        n_pan = 6
        for k in range(n_pan):
            tk, tk2 = k / n_pan, (k + 1) / n_pan
            zk, zk2 = z_rear + tk * (z_tip - z_rear), z_rear + tk2 * (z_tip - z_rear)

            def chord_ys(z_val):
                if z_val <= z_pivot:
                    u = (z_val - z_rear) / (z_pivot - z_rear)
                    return y_rear_bot + u * (y_pivot_bot - y_rear_bot), y_rear_top + u * (y_pivot_top - y_rear_top)
                u = (z_val - z_pivot) / (z_tip - z_pivot)
                return y_pivot_bot + u * ((y_tip - 0.35) - y_pivot_bot), y_pivot_top + u * (y_tip - y_pivot_top)

            yb, yt = chord_ys(zk)
            _, yt2 = chord_ys(zk2)
            add_beam(b, "brushed_steel", (tx, yb, zk), (tx, yt, zk), 0.12, 0.12)
            add_beam(b, "brushed_steel", (tx, yb, zk), (tx, yt2, zk2), 0.11, 0.11)

    add_sloped_roof_sheet(
        b,
        "sunlit_corrugated_galv",
        -29.0,
        29.0,
        z_rear - 0.4,
        z_tip + 0.5,
        y_rear_top + 0.48,
        y_tip + 0.42,
        thickness=0.14,
        uv_scale=0.30,
    )
    for p_i in range(6):
        tp = p_i / 5.0
        zp = z_rear + tp * (z_tip - z_rear)
        yp = (y_rear_top + 0.26) + tp * ((y_tip + 0.20) - (y_rear_top + 0.26))
        b.add_box("brushed_steel", 0.0, yp, zp, 57.6, 0.14, 0.14, 0.4)

    b.add_box("seat_dynamos_blue", 0.0, y_tip + 0.12, z_tip + 0.54, 58.2, 0.62, 0.20, 0.35)
    b.add_box("brushed_steel", 0.0, y_rear_top + 0.10, z_rear - 0.52, 58.2, 0.28, 0.28, 0.4)

    # 6. Bold RUFARO STADIUM / DYNAMOS FC canopy fascia signboard + rear concourse signboard
    s_w, s_h = 18.0, 2.35
    sy_f, sz_f = y_tip + 1.55, z_tip + 0.68
    b.add_box("steel_truss_grey", 0.0, sy_f, sz_f - 0.16, s_w + 0.42, s_h + 0.30, 0.26, 0.4)
    for sx in (-7.5, -2.5, 2.5, 7.5):
        b.add_box("steel_truss_grey", sx, y_tip + 0.72, sz_f - 0.22, 0.20, 1.35, 0.20, 0.4)
    add_sign_quad(b, "sign_dynamos_rufaro", (-s_w * 0.5, sy_f - s_h * 0.5, sz_f), (s_w * 0.5, sy_f - s_h * 0.5, sz_f), (s_w * 0.5, sy_f + s_h * 0.5, sz_f), (-s_w * 0.5, sy_f + s_h * 0.5, sz_f))

    sr_w, sr_h = 11.4, 1.85
    sy_r, sz_r = 6.25, -11.42
    b.add_box("steel_truss_grey", 0.0, sy_r, sz_r + 0.14, sr_w + 0.30, sr_h + 0.24, 0.22, 0.4)
    add_sign_quad(b, "sign_dynamos_rufaro", (sr_w * 0.5, sy_r - sr_h * 0.5, sz_r), (-sr_w * 0.5, sy_r - sr_h * 0.5, sz_r), (-sr_w * 0.5, sy_r + sr_h * 0.5, sz_r), (sr_w * 0.5, sy_r + sr_h * 0.5, sz_r))

    # 7. Two towering corner lattice floodlight pylons + rear concourse light poles
    add_floodlight_pylon(b, -30.5, 8.8)
    add_floodlight_pylon(b, 30.5, 8.8)

    for lx in (-22.0, -10.0, 10.0, 22.0):
        b.add_cylinder("steel_truss_grey", lx, 0.14, -14.8, 0.22, 0.16, 0.9, 10)
        b.add_cylinder("steel_truss_grey", lx, 1.04, -14.8, 0.10, 0.07, 4.4, 10)
        b.add_box("steel_truss_grey", lx, 5.34, -14.8, 1.1, 0.10, 0.10, 0.5)
        for ox in (-0.46, 0.46):
            b.add_cylinder("lamp_glow", lx + ox, 5.40, -14.8, 0.14, 0.20, 0.34, 10)

    return b.export_glb(out_path, "RufaroStadiumStand", mat_lib)


def main():
    base_dir = os.path.dirname(os.path.abspath(__file__))
    out_dir = os.path.join(base_dir, "assets", "blender", "mbare")
    os.makedirs(out_dir, exist_ok=True)

    print("Generating Harare PBR material library (512x512)...")
    mat_lib = make_material_library(size=512)

    m_path = os.path.join(out_dir, "mbare_musika_market_shed.glb")
    m_tris, m_bytes, m_tex = build_mbare_musika_market_shed(mat_lib, m_path)
    print(f"[OK] {m_path}: {m_tris:,} tris | {m_bytes:,} bytes | {m_tex} PBR textures")

    r_path = os.path.join(out_dir, "rufaro_stadium_stand.glb")
    r_tris, r_bytes, r_tex = build_rufaro_stadium_stand(mat_lib, r_path)
    print(f"[OK] {r_path}: {r_tris:,} tris | {r_bytes:,} bytes | {r_tex} PBR textures")


if __name__ == "__main__":
    main()
