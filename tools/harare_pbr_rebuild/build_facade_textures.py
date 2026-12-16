#!/usr/bin/env python3
"""
No Way Home — Harare Procedural 1024x1024 PBR Facade Texture Generator (Pass 3)
-------------------------------------------------------------------------------
Generates 4 crisp, 1024x1024 seamless PBR facade texture sets (each with
_albedo.png, _normal.png, _roughness.png, and _metallic.png) representing
Harare's core street-building architectural typologies:
  1. cbd_office         — Warm CBD modernist concrete + recessed reflective glass + blinds + balcony/brise-soleil + AC louver
  2. cbd_retail         — Mbare / CBD terracotta brick + ground-floor shopfront arcade + corrugated awning + signage fascia
  3. residential_suburb — Borrowdale cream stucco + slate/terracotta trim + recessed mullioned windows + Juliet balcony
  4. industrial_msasa   — Msasa industrial brick dado + 64-rib galvanized corrugated steel + sawtooth/clerestory ribbon windows

Each 1024x1024 tile maps to 4.0 m horizontally (1 bay) x 3.2 m vertically (1 floor),
matching BuildingMass.BAY_WIDTH and BuildingMass.FLOOR_HEIGHT in Godot 4.3.
Writes to assets/textures/facades/ and mirrors to assets/textures/harare_facades/.
"""

from __future__ import annotations

from pathlib import Path
import numpy as np
from PIL import Image


SIZE = 1024
BASE_DIR = Path("/working_dir/c_3751b31ea6c1fd78/rebuild_staging/assets/textures")
OUT_DIRS = [
    BASE_DIR / "facades",
    BASE_DIR / "harare_facades",
]


def tileable_noise(rng: np.random.Generator, size: int, grid: int) -> np.ndarray:
    """Bilinearly upsampled periodic value noise in [0, 1], guaranteed seamless."""
    base = rng.random((grid, grid), dtype=np.float32)
    y = np.linspace(0, grid, size, endpoint=False, dtype=np.float32)
    x = np.linspace(0, grid, size, endpoint=False, dtype=np.float32)
    yi = np.floor(y).astype(np.int32)
    xi = np.floor(x).astype(np.int32)
    yf = (y - yi)[:, None]
    xf = (x - xi)[None, :]
    yf = yf * yf * (3.0 - 2.0 * yf)
    xf = xf * xf * (3.0 - 2.0 * xf)

    y0 = yi[:, None] % grid
    y1 = (yi[:, None] + 1) % grid
    x0 = xi[None, :] % grid
    x1 = (xi[None, :] + 1) % grid

    top = base[y0, x0] * (1.0 - xf) + base[y0, x1] * xf
    bot = base[y1, x0] * (1.0 - xf) + base[y1, x1] * xf
    return top * (1.0 - yf) + bot * yf


def fbm_tileable(
    rng: np.random.Generator,
    size: int,
    octaves: tuple[int, ...] = (8, 16, 32, 64, 128),
) -> np.ndarray:
    """Multi-octave tileable fractal noise normalized to [-1, 1]."""
    acc = np.zeros((size, size), dtype=np.float32)
    amp = 1.0
    total = 0.0
    for g in octaves:
        acc += tileable_noise(rng, size, g) * amp
        total += amp
        amp *= 0.5
    return (acc / total) * 2.0 - 1.0


def box_blur_periodic(arr: np.ndarray, radius: int = 2) -> np.ndarray:
    """Fast separable periodic box blur (wraps seamlessly across tile borders)."""
    out = arr.astype(np.float32)
    k = float(2 * radius + 1)
    tmp = np.zeros_like(out)
    for d in range(-radius, radius + 1):
        tmp += np.roll(out, d, axis=1)
    tmp /= k
    res = np.zeros_like(out)
    for d in range(-radius, radius + 1):
        res += np.roll(tmp, d, axis=0)
    res /= k
    return res


def height_to_normal(height: np.ndarray, strength: float = 4.2) -> np.ndarray:
    """Sobel-filtered seamless tangent-space normal map (OpenGL Y+ convention for Godot 4)."""
    h = height.astype(np.float32)
    tl = np.roll(np.roll(h, 1, axis=0), 1, axis=1)
    t  = np.roll(h, 1, axis=0)
    tr = np.roll(np.roll(h, 1, axis=0), -1, axis=1)
    l  = np.roll(h, 1, axis=1)
    r  = np.roll(h, -1, axis=1)
    bl = np.roll(np.roll(h, -1, axis=0), 1, axis=1)
    b  = np.roll(h, -1, axis=0)
    br = np.roll(np.roll(h, -1, axis=0), -1, axis=1)

    gx = ((tr + 2.0 * r + br) - (tl + 2.0 * l + bl)) * (0.25 * strength)
    gy = ((bl + 2.0 * b + br) - (tl + 2.0 * t + tr)) * (0.25 * strength)

    nx = -gx
    ny = -gy
    nz = np.ones_like(h)
    inv_len = 1.0 / np.sqrt(nx * nx + ny * ny + nz * nz + 1e-8)
    rgb = np.stack([
        (nx * inv_len) * 0.5 + 0.5,
        (ny * inv_len) * 0.5 + 0.5,
        (nz * inv_len) * 0.5 + 0.5,
    ], axis=-1)
    return np.clip(rgb * 255.0, 0, 255).astype(np.uint8)


def add_drip_streaks(
    y: np.ndarray,
    x: np.ndarray,
    start_y: int,
    length: int,
    rng: np.random.Generator,
    intensity: float = 0.14,
) -> np.ndarray:
    """Seamless downward rainwater/dust streaks starting below a horizontal sill or ledge."""
    col_noise = tileable_noise(rng, SIZE, 64)[0, :] * 0.65 + tileable_noise(rng, SIZE, 128)[0, :] * 0.35
    col_mask = np.clip((col_noise - 0.44) * 2.6, 0.0, 1.0)
    dy = (y - start_y) % SIZE
    falloff = np.where((dy >= 0) & (dy < length), np.maximum(1.0 - dy / float(length), 0.0) ** 1.65, 0.0)
    return (falloff * col_mask[None, :] * intensity).astype(np.float32)


def add_cast_shadow(
    albedo: np.ndarray,
    y: np.ndarray,
    x: np.ndarray,
    x0: int,
    x1: int,
    y_start: int,
    depth: int,
    strength: float = 0.38,
) -> None:
    """Soft directional highveld-sun downward shadow beneath a projecting lintel/balcony/awning."""
    dy = y - y_start
    mask = (x >= x0) & (x < x1) & (dy >= 0) & (dy < depth)
    fade = np.where(mask, 1.0 - strength * (np.maximum(1.0 - dy / float(depth), 0.0) ** 1.35), 1.0)
    albedo *= fade[:, :, None]


def save_pbr_set(
    name: str,
    albedo: np.ndarray,
    height: np.ndarray,
    roughness: np.ndarray,
    metallic: np.ndarray,
    normal_strength: float = 4.2,
) -> None:
    """Save 1024x1024 _albedo.png, _normal.png, _roughness.png, and _metallic.png."""
    alb_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(height, strength=normal_strength)
    rgh_u8 = np.clip(roughness * 255.0, 0, 255).astype(np.uint8)
    met_u8 = np.clip(metallic * 255.0, 0, 255).astype(np.uint8)

    img_alb = Image.fromarray(alb_u8, mode="RGB")
    img_nrm = Image.fromarray(nrm_u8, mode="RGB")
    img_rgh = Image.fromarray(rgh_u8, mode="L")
    img_met = Image.fromarray(met_u8, mode="L")

    for out_dir in OUT_DIRS:
        out_dir.mkdir(parents=True, exist_ok=True)
        img_alb.save(out_dir / f"{name}_albedo.png", optimize=True)
        img_nrm.save(out_dir / f"{name}_normal.png", optimize=True)
        img_rgh.save(out_dir / f"{name}_roughness.png", optimize=True)
        img_met.save(out_dir / f"{name}_metallic.png", optimize=True)


def generate_cbd_office() -> None:
    """
    Warm Harare CBD modernist concrete & glass office tower bay (4.0m x 3.2m @ 1024px):
    - Sunlit warm precast concrete pilasters & fluted horizontal spandrel bands
    - Deep concrete brise-soleil brow lintel + projecting Juliet balcony slab & anodized rail
    - 3-bay recessed blue-green/bronze reflective glass with sky-horizon reflection, venetian blinds,
      and warm interior office depth
    - Recessed AC louver housing + realistic rainwater/highveld-dust weathering
    """
    rng = np.random.default_rng(501)
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    fbm = fbm_tileable(rng, SIZE, (8, 16, 32, 64, 128))
    micro = fbm_tileable(rng, SIZE, (32, 64, 128, 256))
    fine = rng.normal(0.0, 0.018, (SIZE, SIZE)).astype(np.float32)

    # Sunlit warm sandstone-concrete base
    conc = 0.72 + fbm * 0.055 + micro * 0.025 + fine
    # Precast architectural panel seams & tie-rod dimples
    seam_h = (y < 4) | (y >= 1020) | ((y >= 220) & (y < 224)) | ((y >= 808) & (y < 812))
    seam_v = (x < 3) | (x >= 1021) | ((x >= 84) & (x < 88)) | ((x >= 936) & (x < 940))
    tie_holes = (
        (((y - 110) ** 2 + (x - 44) ** 2) < 28)
        | (((y - 110) ** 2 + (x - 980) ** 2) < 28)
        | (((y - 916) ** 2 + (x - 44) ** 2) < 28)
        | (((y - 916) ** 2 + (x - 980) ** 2) < 28)
    )
    conc -= np.where(seam_h | seam_v, 0.09, 0.0)
    conc -= np.where(tie_holes, 0.16, 0.0)

    albedo = np.stack([conc * 1.04, conc * 0.98, conc * 0.89], axis=-1)
    height = 0.78 + micro * 0.035 + fine * 0.7 - np.where(seam_h | seam_v, 0.18, 0.0) - np.where(tie_holes, 0.28, 0.0)
    rough = np.clip(0.82 + fbm * 0.06 + fine * 1.1, 0.65, 0.96)
    metal = np.zeros((SIZE, SIZE), dtype=np.float32)

    # Horizontal fluted concrete spandrel bands (top 0..176, bottom 832..1024 -> seamless across floors)
    spandrel = (y < 176) | (y >= 832)
    flute_grooves = spandrel & (((y % 28) < 4) & (y >= 32) & (y < 152) | ((y % 28) < 4) & (y >= 864) & (y < 992))
    albedo[spandrel] *= np.array([0.94, 0.93, 0.91], dtype=np.float32)
    albedo[flute_grooves] *= 0.82
    height[spandrel] = 0.84 + micro[spandrel] * 0.025 + fine[spandrel] * 0.5
    height[flute_grooves] -= 0.14

    # Projecting concrete brise-soleil lintel brow above window (y = 176..226)
    lintel = (y >= 176) & (y < 226) & (x >= 72) & (x < 952)
    lintel_lip = (y >= 176) & (y < 186) & (x >= 72) & (x < 952)
    albedo[lintel] = np.array([0.79, 0.74, 0.66], dtype=np.float32) + micro[lintel, None] * 0.025 + fine[lintel, None]
    albedo[lintel_lip] *= 1.07
    height[lintel] = 0.97 + fine[lintel] * 0.4
    rough[lintel] = 0.76

    # Deep recessed window opening (x = 92..932, y = 228..772)
    win_outer = (x >= 92) & (x < 932) & (y >= 228) & (y < 772)
    win_reveal = win_outer & ~((x >= 116) & (x < 908) & (y >= 252) & (y < 748))
    win_inner = (x >= 116) & (x < 908) & (y >= 252) & (y < 748)

    # Shaded concrete window reveal (stronger shade on top & left for sunlit depth)
    reveal_shade = np.where((y < 256) | (x < 120), 0.52, 0.68)
    albedo[win_reveal] *= reveal_shade[win_reveal, None]
    height[win_reveal] = 0.46
    rough[win_reveal] = 0.88

    # Anodized dark bronze aluminum perimeter frame + 3-pane mullions + upper transom
    frame_outer = win_inner & ~((x >= 138) & (x < 886) & (y >= 274) & (y < 726))
    mullion_v = win_inner & (((x >= 376) & (x < 396)) | ((x >= 628) & (x < 648)))
    transom_h = win_inner & ((y >= 398) & (y < 416))
    sub_mullion = win_inner & (y >= 416) & ((y >= 612) & (y < 622))
    metal_frame = frame_outer | mullion_v | transom_h | sub_mullion
    glass = win_inner & ~metal_frame

    # Rich Harare office glass: sky reflection + horizon bounce + venetian blinds + warm interior
    pane_col = np.clip((x - 138) // 250, 0, 2)
    ny_g = (y - 274) / 452.0
    nx_g = (x - 138) / 748.0
    # Diagonal sunlit sky sheen & cloud reflection
    sky_sheen = np.clip(0.55 * (1.0 - ny_g) + 0.25 * np.sin((nx_g * 2.2 - ny_g * 1.4) * np.pi), 0.0, 1.0)
    horizon_band = np.exp(-((ny_g - 0.62) ** 2) / 0.015) * 0.14
    # Venetian blinds at staggered heights across the 3 panes
    blind_cut = np.where(pane_col == 0, 0.48, np.where(pane_col == 1, 0.28, 0.66))
    in_blinds = (ny_g < blind_cut) & (y >= 416)
    blind_slats = np.where(in_blinds, 0.14 + 0.07 * np.sin(y * 0.58), 0.0)
    # Warm sunlit desk/ceiling glow in middle pane
    warm_room = np.where((pane_col == 1) & (ny_g > 0.30), 0.11 * (1.0 - np.abs(nx_g - 0.5) * 2.5), 0.0)
    warm_room = np.maximum(warm_room, 0.0)

    gr = np.clip(0.08 + sky_sheen * 0.14 + horizon_band * 1.2 + blind_slats * 0.95 + warm_room * 1.5 + fbm * 0.02, 0.03, 0.72)
    gg = np.clip(0.15 + sky_sheen * 0.22 + horizon_band * 1.0 + blind_slats * 0.92 + warm_room * 1.1 + fbm * 0.02, 0.05, 0.75)
    gb = np.clip(0.20 + sky_sheen * 0.28 + horizon_band * 0.6 + blind_slats * 0.80 + warm_room * 0.5 + fbm * 0.02, 0.07, 0.80)

    albedo[glass, 0] = gr[glass]
    albedo[glass, 1] = gg[glass]
    albedo[glass, 2] = gb[glass]
    height[glass] = 0.12
    rough[glass] = np.clip(0.09 + np.abs(fbm[glass]) * 0.05, 0.06, 0.18)
    metal[glass] = 0.12  # subtle reflective glazing response

    # Anodized bronze-charcoal frames (metallic)
    albedo[metal_frame] = np.array([0.19, 0.18, 0.17], dtype=np.float32) + fine[metal_frame, None] * 0.4
    height[metal_frame] = 0.36
    rough[metal_frame] = 0.32
    metal[metal_frame] = 0.78

    # Projecting Juliet balcony / concrete sill slab (y = 772..814) + sleek horizontal handrail
    balc_slab = (y >= 772) & (y < 814) & (x >= 76) & (x < 948)
    balc_rail_top = (y >= 648) & (y < 660) & (x >= 96) & (x < 928)
    balc_rail_mid = (y >= 706) & (y < 714) & (x >= 96) & (x < 928)
    balc_posts = (y >= 654) & (y < 774) & (
        ((x >= 104) & (x < 114))
        | ((x >= 380) & (x < 390))
        | ((x >= 634) & (x < 644))
        | ((x >= 910) & (x < 920))
    )
    balc_metal = balc_rail_top | balc_rail_mid | balc_posts

    albedo[balc_slab] = np.array([0.74, 0.70, 0.63], dtype=np.float32) + micro[balc_slab, None] * 0.02 + fine[balc_slab, None]
    height[balc_slab] = 0.96
    rough[balc_slab] = 0.78

    albedo[balc_metal] = np.array([0.26, 0.27, 0.28], dtype=np.float32) + fine[balc_metal, None] * 0.3
    height[balc_metal] = 0.92
    rough[balc_metal] = 0.28
    metal[balc_metal] = 0.85

    # Recessed AC louver unit in lower right spandrel (x = 700..908, y = 858..988)
    ac_box = (x >= 700) & (x < 908) & (y >= 858) & (y < 988)
    ac_frame = ac_box & ~((x >= 712) & (x < 896) & (y >= 870) & (y < 976))
    ac_slats = ac_box & ~ac_frame & (((y - 870) % 14) < 6)
    albedo[ac_box] = np.array([0.20, 0.21, 0.21], dtype=np.float32)
    albedo[ac_frame] = np.array([0.42, 0.42, 0.40], dtype=np.float32)
    albedo[ac_slats] = np.array([0.52, 0.51, 0.49], dtype=np.float32)
    height[ac_box] = 0.48
    height[ac_frame] = 0.88
    height[ac_slats] = 0.76
    rough[ac_box] = 0.42
    metal[ac_box] = 0.65

    # Crisp sunlit shadows under brise-soleil lintel, balcony rail, and balcony slab
    add_cast_shadow(albedo, y, x, 72, 952, 226, 68, strength=0.42)
    add_cast_shadow(albedo, y, x, 96, 928, 660, 26, strength=0.28)
    add_cast_shadow(albedo, y, x, 76, 948, 814, 52, strength=0.34)

    # Seamless rainwater/dust grime streaks under balcony slab & lintel
    grime = (
        add_drip_streaks(y, x, 812, 160, rng, intensity=0.14)
        + add_drip_streaks(y, x, 174, 60, rng, intensity=0.07)
    )
    mask = (~glass).astype(np.float32)
    albedo -= (grime * mask)[:, :, None] * np.array([0.92, 0.86, 0.74], dtype=np.float32)
    rough = np.clip(rough + grime * mask * 0.35, 0.06, 0.98)

    height = box_blur_periodic(height, radius=1)
    save_pbr_set("cbd_office", albedo, height, rough, metal, normal_strength=4.4)


def generate_cbd_retail() -> None:
    """
    Mbare / Harare CBD terracotta brick & shopfront arcade frontage (4.0m x 3.2m @ 1024px):
    - Warm Harare terracotta brickwork with deep mortar courses & cream plastered pilasters
    - Projecting corrugated iron veranda canopy / awning band with crisp rib relief & shadow
    - Heritage Harare signage fascia frieze (deep green + ochre gold stripe + cream cornice molding)
    - Wide recessed shopfront arcade glazing with timber/steel mullions, transom panes, and warm lit depth
    """
    rng = np.random.default_rng(502)
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    fbm = fbm_tileable(rng, SIZE, (8, 16, 32, 64, 128))
    micro = fbm_tileable(rng, SIZE, (32, 64, 128, 256))
    fine = rng.normal(0.0, 0.020, (SIZE, SIZE)).astype(np.float32)

    # Harare terracotta brickwork (48 rows x 24 cols -> crisp 1024px mortar joints)
    rows, cols = 48, 24
    rh, cw = SIZE // rows, SIZE // cols
    ri = (y // rh) % rows
    xs = (x + (ri % 2) * (cw // 2)) % SIZE
    ci = (xs // cw) % cols
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.055, (rows, cols)).astype(np.float32)[ri, ci]

    br = np.where(mortar, 0.58 + fine, 0.66 + bvar + fbm * 0.045 + fine)
    bg = np.where(mortar, 0.54 + fine, 0.34 + bvar * 0.55 + fbm * 0.03 + fine)
    bb = np.where(mortar, 0.48 + fine, 0.22 + bvar * 0.38 + fbm * 0.025 + fine)
    albedo = np.stack([br, bg, bb], axis=-1)
    height = np.where(mortar, 0.34, 0.78 + micro * 0.04 + fine * 0.8 + bvar * 0.25).astype(np.float32)
    rough = np.where(mortar, 0.94, np.clip(0.84 + fbm * 0.05 + fine, 0.70, 0.96)).astype(np.float32)
    metal = np.zeros((SIZE, SIZE), dtype=np.float32)

    # Cream plastered arcade side columns / pilasters with quoin grooves (x < 96 or x >= 928)
    pilaster = (x < 96) | (x >= 928)
    quoin = pilaster & ((y % 128) < 5)
    pl = 0.84 + fbm * 0.04 + micro * 0.02 + fine * 0.7
    albedo[pilaster, 0] = pl[pilaster] * 1.00
    albedo[pilaster, 1] = pl[pilaster] * 0.94
    albedo[pilaster, 2] = pl[pilaster] * 0.81
    albedo[quoin] *= 0.80
    height[pilaster] = 0.88 + micro[pilaster] * 0.02
    height[quoin] = 0.62
    rough[pilaster] = 0.80

    # Upper molded cornice (y = 0..42) & heritage signage fascia band (y = 42..184)
    cornice = y < 42
    fascia = (y >= 42) & (y < 184)
    fascia_trim = ((y >= 42) & (y < 58)) | ((y >= 168) & (y < 184))
    fascia_panel = (y >= 68) & (y < 158) & (x >= 108) & (x < 916)
    fascia_stripe_top = (y >= 84) & (y < 94) & (x >= 128) & (x < 896)
    fascia_stripe_mid = (y >= 112) & (y < 130) & (x >= 164) & (x < 860)

    albedo[cornice] = np.array([0.87, 0.81, 0.69], dtype=np.float32) + fine[cornice, None]
    height[cornice] = 0.96
    rough[cornice] = 0.76

    albedo[fascia] = np.array([0.14, 0.30, 0.23], dtype=np.float32) + fbm[fascia, None] * 0.025 + fine[fascia, None] * 0.4
    albedo[fascia_panel] = np.array([0.11, 0.25, 0.19], dtype=np.float32) + fine[fascia_panel, None] * 0.3
    albedo[fascia_stripe_top] = np.array([0.85, 0.64, 0.24], dtype=np.float32)
    albedo[fascia_stripe_mid] = np.array([0.90, 0.84, 0.68], dtype=np.float32)
    albedo[fascia_trim] = np.array([0.88, 0.82, 0.70], dtype=np.float32) + fine[fascia_trim, None] * 0.4
    height[fascia] = 0.85
    height[fascia_panel] = 0.81
    height[fascia_trim] = 0.94
    rough[fascia] = 0.46
    rough[fascia_trim] = 0.72

    # Corrugated veranda canopy / shopfront awning lip (y = 184..258) — iconic Harare / Mbare street arcade!
    awning = (y >= 184) & (y < 258) & (x >= 84) & (x < 940)
    awning_ribs = 0.5 + 0.5 * np.sin((2.0 * np.pi * 48.0 / float(SIZE)) * x)
    awning_fade = 0.86 + 0.14 * (1.0 - (y - 184) / 74.0)
    # Sun-weathered red-oxide / galvanized corrugated iron awning
    rust_aw = np.clip((fbm + 0.25) * 0.9, 0.0, 1.0)
    albedo[awning, 0] = np.clip((0.52 + 0.12 * awning_ribs[awning]) * awning_fade[awning] + 0.08 * rust_aw[awning], 0.15, 0.85)
    albedo[awning, 1] = np.clip((0.28 + 0.08 * awning_ribs[awning]) * awning_fade[awning] + 0.03 * rust_aw[awning], 0.10, 0.70)
    albedo[awning, 2] = np.clip((0.21 + 0.06 * awning_ribs[awning]) * awning_fade[awning], 0.08, 0.65)
    height[awning] = 0.84 + 0.14 * awning_ribs[awning]
    rough[awning] = np.clip(0.46 + 0.24 * rust_aw[awning], 0.34, 0.82)
    metal[awning] = np.clip(0.62 - 0.35 * rust_aw[awning], 0.15, 0.72)

    # Wide recessed shopfront arcade glazing (x = 112..912, y = 276..864)
    win_outer = (x >= 112) & (x < 912) & (y >= 276) & (y < 864)
    win_reveal = win_outer & ~((x >= 134) & (x < 890) & (y >= 296) & (y < 844))
    win_inner = (x >= 134) & (x < 890) & (y >= 296) & (y < 844)

    albedo[win_reveal] *= 0.60
    height[win_reveal] = 0.44
    rough[win_reveal] = 0.86

    # Shopfront frames: 3 tall display bays + fanlight transom + recessed arcade entry door center
    frame_border = win_inner & ~((x >= 156) & (x < 868) & (y >= 316) & (y < 824))
    mullion_v = win_inner & (((x >= 384) & (x < 404)) | ((x >= 620) & (x < 640)))
    transom_h = win_inner & ((y >= 412) & (y < 430))
    transom_bars = win_inner & (y < 412) & (
        ((x >= 264) & (x < 276)) | ((x >= 506) & (x < 518)) | ((x >= 748) & (x < 760))
    )
    door_kickplate = (x >= 404) & (x < 620) & (y >= 742) & (y < 844)
    shop_frame = frame_border | mullion_v | transom_h | transom_bars
    glass = win_inner & ~shop_frame & ~door_kickplate

    # Warm sunlit retail interior depth + glass sky reflection
    nx_s = (x - 156) / 712.0
    ny_s = (y - 316) / 508.0
    center_warm = np.clip(1.0 - np.abs(nx_s - 0.5) * 1.9, 0.0, 1.0) * 0.18
    shelf_bands = 0.04 * np.sin(ny_s * 24.0) * (ny_s > 0.35)
    sky_ref = np.clip(0.32 * (1.0 - ny_s) + 0.12 * np.sin((nx_s * 3.0 + ny_s) * np.pi), 0.0, 0.5)
    albedo[glass, 0] = np.clip(0.14 + center_warm[glass] * 1.5 + shelf_bands[glass] + sky_ref[glass] * 0.45 + fbm[glass] * 0.025, 0.05, 0.65)
    albedo[glass, 1] = np.clip(0.16 + center_warm[glass] * 1.1 + shelf_bands[glass] * 0.8 + sky_ref[glass] * 0.55 + fbm[glass] * 0.025, 0.06, 0.60)
    albedo[glass, 2] = np.clip(0.18 + center_warm[glass] * 0.45 + sky_ref[glass] * 0.72 + fbm[glass] * 0.025, 0.07, 0.62)
    height[glass] = 0.14
    rough[glass] = np.clip(0.10 + np.abs(fbm[glass]) * 0.05, 0.07, 0.18)
    metal[glass] = 0.10

    # Painted dark bronze/timber shopfront joinery & brushed steel door kickplate
    albedo[shop_frame] = np.array([0.22, 0.17, 0.13], dtype=np.float32) + fine[shop_frame, None] * 0.4
    height[shop_frame] = 0.42
    rough[shop_frame] = 0.44
    metal[shop_frame] = 0.35

    albedo[door_kickplate] = np.array([0.46, 0.47, 0.45], dtype=np.float32) + fine[door_kickplate, None] * 0.5
    height[door_kickplate] = 0.48
    rough[door_kickplate] = 0.34
    metal[door_kickplate] = 0.82

    # Terrazzo stallriser apron beneath side shop windows (y = 864..1024)
    apron = (y >= 864) & (((x >= 96) & (x < 394)) | ((x >= 630) & (x < 928)))
    sill = (y >= 852) & (y < 878) & (((x >= 104) & (x < 400)) | ((x >= 624) & (x < 920)))
    terrazzo = rng.normal(0.0, 0.045, (SIZE, SIZE)).astype(np.float32)
    albedo[apron, 0] = 0.56 + fbm[apron] * 0.04 + terrazzo[apron]
    albedo[apron, 1] = 0.51 + fbm[apron] * 0.04 + terrazzo[apron]
    albedo[apron, 2] = 0.44 + fbm[apron] * 0.04 + terrazzo[apron]
    height[apron] = 0.82 + fine[apron] * 0.6
    rough[apron] = 0.68

    albedo[sill] = np.array([0.82, 0.76, 0.65], dtype=np.float32) + fine[sill, None]
    height[sill] = 0.94
    rough[sill] = 0.74

    # Deep sunlit shadow beneath the corrugated veranda awning + under sills
    add_cast_shadow(albedo, y, x, 84, 940, 258, 96, strength=0.46)
    add_cast_shadow(albedo, y, x, 104, 920, 878, 40, strength=0.28)

    grime = (
        add_drip_streaks(y, x, 256, 110, rng, intensity=0.11)
        + add_drip_streaks(y, x, 876, 130, rng, intensity=0.13)
    )
    mask = (~glass).astype(np.float32)
    albedo -= (grime * mask)[:, :, None] * 0.85
    rough = np.clip(rough + grime * mask * 0.3, 0.07, 0.98)

    height = box_blur_periodic(height, radius=1)
    save_pbr_set("cbd_retail", albedo, height, rough, metal, normal_strength=4.2)


def generate_residential_suburb() -> None:
    """
    Borrowdale / Harare leafy suburb residential facade (4.0m x 3.2m @ 1024px):
    - Sun-warmed cream / soft ochre hand-troweled stucco walls
    - Dark Zimbabwean slate & warm terracotta horizontal stringcourse trim bands
    - Two recessed upper-floor casement windows with crisp white mullions, curtains,
      concrete lintel hoods, terracotta sills, and wrought-iron Juliet balcony balustrade
    """
    rng = np.random.default_rng(503)
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    fbm = fbm_tileable(rng, SIZE, (8, 16, 32, 64, 128))
    stucco = fbm_tileable(rng, SIZE, (24, 48, 96, 192))
    fine = rng.normal(0.0, 0.016, (SIZE, SIZE)).astype(np.float32)

    # Sunlit Borrowdale cream-ochre stucco
    base = 0.86 + fbm * 0.042 + stucco * 0.028 + fine
    albedo = np.stack([base * 1.01, base * 0.95, base * 0.82], axis=-1)
    height = 0.76 + stucco * 0.05 + fine * 0.6
    rough = np.clip(0.86 + stucco * 0.05 + fine, 0.74, 0.96)
    metal = np.zeros((SIZE, SIZE), dtype=np.float32)

    # Dark Zimbabwean slate floor-line trim band + terracotta accent fillet (wraps seamlessly)
    slate_band = (y < 46) | (y >= 972)
    slate_joint = (y == 46) | (y == 47) | (y == 970) | (y == 971) | (slate_band & ((x % 128) < 3))
    terra_fillet = ((y >= 48) & (y < 64)) | ((y >= 954) & (y < 970))

    albedo[slate_band, 0] = 0.28 + fbm[slate_band] * 0.03 + fine[slate_band]
    albedo[slate_band, 1] = 0.30 + fbm[slate_band] * 0.03 + fine[slate_band]
    albedo[slate_band, 2] = 0.32 + fbm[slate_band] * 0.03 + fine[slate_band]
    albedo[slate_joint] *= 0.65
    height[slate_band] = 0.88 + micro_detail(stucco, slate_band)
    height[slate_joint] = 0.58
    rough[slate_band] = 0.64

    albedo[terra_fillet, 0] = 0.68 + fbm[terra_fillet] * 0.035 + fine[terra_fillet]
    albedo[terra_fillet, 1] = 0.38 + fbm[terra_fillet] * 0.025 + fine[terra_fillet]
    albedo[terra_fillet, 2] = 0.25 + fbm[terra_fillet] * 0.02 + fine[terra_fillet]
    height[terra_fillet] = 0.90
    rough[terra_fillet] = 0.76

    # Two recessed residential casement windows (left & right) with Juliet balcony on right window
    win_boxes = [(104, 432, 224, 712), (592, 920, 224, 712)]
    glass_total = np.zeros((SIZE, SIZE), dtype=bool)

    for idx, (x0, x1, y0, y1) in enumerate(win_boxes):
        outer = (x >= x0) & (x < x1) & (y >= y0) & (y < y1)
        reveal = outer & ~((x >= x0 + 22) & (x < x1 - 22) & (y >= y0 + 22) & (y < y1 - 22))
        inner = (x >= x0 + 22) & (x < x1 - 22) & (y >= y0 + 22) & (y < y1 - 22)

        reveal_shade = np.where((y < y0 + 26) | (x < x0 + 26), 0.56, 0.74)
        albedo[reveal] *= reveal_shade[reveal, None]
        height[reveal] = 0.46
        rough[reveal] = 0.88

        # Crisp white residential frames + casement mullions
        xm = (x0 + x1) // 2
        ym1 = y0 + 162
        ym2 = y0 + 324
        frame = inner & ~((x >= x0 + 38) & (x < x1 - 38) & (y >= y0 + 38) & (y < y1 - 38))
        mv = inner & (x >= xm - 8) & (x < xm + 8)
        mh = inner & (((y >= ym1 - 6) & (y < ym1 + 6)) | ((y >= ym2 - 6) & (y < ym2 + 6)))
        mullions = frame | mv | mh
        glass = inner & ~mullions
        glass_total |= glass

        # Sky reflection + soft pleated sheer curtains + warm interior
        ny_w = (y - y0) / float(y1 - y0)
        curtain = (0.09 + 0.06 * np.sin((x - x0) * 0.16 + idx * 1.2)) * np.clip(1.0 - np.abs((x - xm) / 140.0) * 0.5, 0.3, 1.0)
        sky_g = 0.20 * (1.0 - ny_w)
        warm = 0.09 if idx == 0 else 0.04
        albedo[glass, 0] = np.clip(0.15 + warm + sky_g[glass] * 0.75 + curtain[glass] * 0.85 + fbm[glass] * 0.02, 0.06, 0.62)
        albedo[glass, 1] = np.clip(0.19 + warm * 0.85 + sky_g[glass] * 0.95 + curtain[glass] * 0.85 + fbm[glass] * 0.02, 0.08, 0.65)
        albedo[glass, 2] = np.clip(0.24 + sky_g[glass] * 1.15 + curtain[glass] * 0.75 + fbm[glass] * 0.02, 0.10, 0.70)
        height[glass] = 0.14
        rough[glass] = 0.11
        metal[glass] = 0.10

        albedo[mullions] = np.array([0.94, 0.92, 0.88], dtype=np.float32) + fine[mullions, None] * 0.3
        height[mullions] = 0.42
        rough[mullions] = 0.38

        # Molded concrete lintel hood above each window
        lintel = (x >= x0 - 20) & (x < x1 + 20) & (y >= y0 - 30) & (y < y0)
        albedo[lintel] = np.array([0.82, 0.76, 0.66], dtype=np.float32) + fine[lintel, None]
        height[lintel] = 0.94
        rough[lintel] = 0.80

        # Projecting terracotta/slate window sill
        sill = (x >= x0 - 22) & (x < x1 + 22) & (y >= y1) & (y < y1 + 32)
        albedo[sill] = np.array([0.64, 0.36, 0.24], dtype=np.float32) + fine[sill, None]
        height[sill] = 0.95
        rough[sill] = 0.74

        # Wrought-iron Juliet balcony balustrade across lower third of each window
        balc_top = (x >= x0 - 10) & (x < x1 + 10) & (y >= y1 - 156) & (y < y1 - 144)
        balc_bot = (x >= x0 - 10) & (x < x1 + 10) & (y >= y1 - 24) & (y < y1 - 14)
        balc_bars = (x >= x0 - 6) & (x < x1 + 6) & (y >= y1 - 150) & (y < y1 - 14) & (((x - x0) % 34) < 7)
        iron = balc_top | balc_bot | balc_bars
        albedo[iron] = np.array([0.14, 0.15, 0.16], dtype=np.float32)
        height[iron] = 0.92
        rough[iron] = 0.32
        metal[iron] = 0.86

        add_cast_shadow(albedo, y, x, x0 - 20, x1 + 20, y0, 38, strength=0.34)
        add_cast_shadow(albedo, y, x, x0 - 22, x1 + 22, y1 + 32, 42, strength=0.28)

    # Subtle weathering drips below sills & upper slate band
    grime = (
        add_drip_streaks(y, x, 742, 140, rng, intensity=0.08)
        + add_drip_streaks(y, x, 64, 72, rng, intensity=0.06)
    )
    mask = (~glass_total).astype(np.float32)
    albedo -= (grime * mask)[:, :, None] * np.array([0.85, 0.78, 0.65], dtype=np.float32)
    rough = np.clip(rough + grime * mask * 0.25, 0.09, 0.98)

    height = box_blur_periodic(height, radius=1)
    save_pbr_set("residential_suburb", albedo, height, rough, metal, normal_strength=3.8)


def micro_detail(stucco: np.ndarray, mask: np.ndarray) -> np.ndarray:
    return stucco[mask] * 0.03


def generate_industrial_msasa() -> None:
    """
    Msasa Industrial District warehouse/factory facade (4.0m x 3.2m @ 1024px):
    - Upper 64-rib galvanized corrugated steel cladding with metallic sheen, horizontal lap seams,
      bolt rivets, and weathered iron-oxide rust streaks
    - High sawtooth/clerestory industrial ribbon windows with steel hood lintel & dusty wire-glass
    - Concrete coping band + lower weathered Msasa brownish-red brick dado with mortar relief
    """
    rng = np.random.default_rng(504)
    y, x = np.mgrid[0:SIZE, 0:SIZE]
    fbm = fbm_tileable(rng, SIZE, (8, 16, 32, 64, 128))
    micro = fbm_tileable(rng, SIZE, (32, 64, 128, 256))
    fine = rng.normal(0.0, 0.020, (SIZE, SIZE)).astype(np.float32)

    # 64 seamless vertical sinusoidal corrugations across 1024px (16px pitch)
    rib_phase = (2.0 * np.pi * 64.0 / float(SIZE)) * x
    corrugation = 0.5 + 0.5 * np.sin(rib_phase)
    lap_seam = (y < 4) | (y >= 1020) | ((y >= 384) & (y < 390))
    rivets = ((y >= 374) & (y < 380)) & (((x + 4) % 32) < 5)

    steel = 0.56 + 0.09 * corrugation + fbm * 0.055 + fine * 0.6 - np.where(lap_seam, 0.14, 0.0)
    rust = np.clip((fbm + 0.40 * tileable_noise(rng, SIZE, 24) - 0.56) * 3.0, 0.0, 1.0)

    albedo = np.stack([
        steel * 0.96 * (1.0 - rust) + 0.46 * rust,
        steel * 0.98 * (1.0 - rust) + 0.25 * rust,
        steel * 1.02 * (1.0 - rust) + 0.16 * rust,
    ], axis=-1)
    albedo[rivets] *= 0.68
    height = (0.56 + 0.30 * corrugation + fine * 0.35 - np.where(lap_seam, 0.22, 0.0) + np.where(rivets, 0.14, 0.0)).astype(np.float32)
    rough = np.clip(0.38 + 0.46 * rust + fbm * 0.07 + fine, 0.26, 0.94)
    metal = np.clip(0.84 * (1.0 - rust) + 0.08 * rust, 0.08, 0.90)

    # High clerestory / sawtooth industrial ribbon windows (x = 48..976, y = 124..340)
    clere_outer = (x >= 48) & (x < 976) & (y >= 124) & (y < 340)
    clere_frame = clere_outer & ~((x >= 68) & (x < 956) & (y >= 144) & (y < 320))
    pane_w = (956.0 - 68.0) / 8.0
    rel_x = (x - 68.0) % pane_w
    mv = clere_outer & ((rel_x < 9.0) | (rel_x > pane_w - 3.0))
    mh = clere_outer & ((y >= 228) & (y < 238))
    steel_bars = clere_frame | mv | mh
    glass = clere_outer & ~steel_bars

    dust = np.clip(0.10 + fbm * 0.06 + micro * 0.04, 0.02, 0.26)
    sky_c = 0.16 * (1.0 - (y - 144) / 176.0)
    albedo[glass, 0] = np.clip(0.20 + sky_c[glass] * 0.7 + dust[glass] * 0.85, 0.08, 0.58)
    albedo[glass, 1] = np.clip(0.24 + sky_c[glass] * 0.9 + dust[glass] * 0.80, 0.10, 0.62)
    albedo[glass, 2] = np.clip(0.27 + sky_c[glass] * 1.1 + dust[glass] * 0.70, 0.12, 0.66)
    height[glass] = 0.14
    rough[glass] = np.clip(0.22 + dust[glass] * 0.85, 0.16, 0.46)
    metal[glass] = 0.10

    albedo[steel_bars] = np.array([0.19, 0.21, 0.22], dtype=np.float32) + fine[steel_bars, None] * 0.4
    height[steel_bars] = 0.46
    rough[steel_bars] = 0.46
    metal[steel_bars] = 0.76

    # Projecting steel rain-hood lintel above clerestory (y = 98..124)
    hood = (x >= 38) & (x < 986) & (y >= 98) & (y < 124)
    albedo[hood] = np.array([0.34, 0.36, 0.38], dtype=np.float32) + fine[hood, None] * 0.4
    height[hood] = 0.95
    rough[hood] = 0.42
    metal[hood] = 0.78

    # Concrete coping band separating corrugated cladding & brick dado (y = 584..624)
    coping = (y >= 584) & (y < 624)
    albedo[coping] = np.array([0.64, 0.61, 0.56], dtype=np.float32) + fbm[coping, None] * 0.04 + fine[coping, None]
    height[coping] = 0.94 + fine[coping] * 0.4
    rough[coping] = 0.84
    metal[coping] = 0.0

    # Lower weathered Msasa industrial brick dado (y >= 624)
    dado = y >= 624
    rows, cols = 48, 24
    rh, cw = SIZE // rows, SIZE // cols
    ri = (y // rh) % rows
    xs = (x + (ri % 2) * (cw // 2)) % SIZE
    ci = (xs // cw) % cols
    mortar = (y % rh < 3) | (xs % cw < 3)
    bvar = rng.normal(0.0, 0.055, (rows, cols)).astype(np.float32)[ri, ci]

    br = np.where(mortar, 0.48 + fine, 0.54 + bvar + fbm * 0.045 + fine)
    bg = np.where(mortar, 0.45 + fine, 0.30 + bvar * 0.55 + fbm * 0.035 + fine)
    bb = np.where(mortar, 0.40 + fine, 0.22 + bvar * 0.38 + fbm * 0.025 + fine)
    albedo[dado, 0] = br[dado]
    albedo[dado, 1] = bg[dado]
    albedo[dado, 2] = bb[dado]
    height[dado] = np.where(mortar[dado], 0.34, 0.78 + micro[dado] * 0.04 + fine[dado] * 0.8 + bvar[dado] * 0.25)
    rough[dado] = np.where(mortar[dado], 0.95, np.clip(0.86 + fbm[dado] * 0.05 + fine[dado], 0.74, 0.96))
    metal[dado] = 0.0

    add_cast_shadow(albedo, y, x, 38, 986, 124, 48, strength=0.38)
    add_cast_shadow(albedo, y, x, 0, SIZE, 624, 44, strength=0.30)

    grime = (
        add_drip_streaks(y, x, 622, 180, rng, intensity=0.14)
        + add_drip_streaks(y, x, 340, 110, rng, intensity=0.10)
    )
    mask = (~glass).astype(np.float32)
    albedo -= (grime * mask)[:, :, None] * np.array([0.86, 0.80, 0.72], dtype=np.float32)
    rough = np.clip(rough + grime * mask * 0.3, 0.14, 0.98)

    height = box_blur_periodic(height, radius=1)
    save_pbr_set("industrial_msasa", albedo, height, rough, metal, normal_strength=4.5)


def main() -> None:
    generators = [
        ("cbd_office", generate_cbd_office),
        ("cbd_retail", generate_cbd_retail),
        ("residential_suburb", generate_residential_suburb),
        ("industrial_msasa", generate_industrial_msasa),
    ]
    for name, fn in generators:
        fn()
        print(f"[OK] Generated {name} 1024x1024 PBR set (albedo/normal/roughness/metallic)")
    print("Synced to:", ", ".join(str(d) for d in OUT_DIRS))


if __name__ == "__main__":
    main()
