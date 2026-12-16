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

SCRIPT_DIR = os.path.dirname(os.path.abspath(__file__))
OUT_DIR = os.path.join(SCRIPT_DIR, "assets", "blender", "belvedere_warren_park")
STADIUM_GLB = os.path.join(OUT_DIR, "national_sports_stadium_bowl.glb")
LONGCHENG_GLB = os.path.join(OUT_DIR, "longcheng_plaza_arch.glb")


def pack_pbr(albedo: np.ndarray, h: np.ndarray, rough: np.ndarray, metal: np.ndarray, strength: float = 2.4):
    albedo_u8 = np.clip(albedo * 255.0, 0, 255).astype(np.uint8)
    nrm_u8 = height_to_normal(h, strength)
    r_u8 = np.clip(rough * 255.0, 0, 255).astype(np.uint8)
    m_u8 = np.clip(metal * 255.0, 0, 255).astype(np.uint8)
    mr_u8 = np.stack([np.full(h.shape, 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(albedo_u8), png_bytes(nrm_u8), png_bytes(mr_u8))


def make_hd_sign_material(
    text: str,
    bg_rgb=(18, 62, 38),
    fg_rgb=(252, 222, 112),
    border_rgb=(230, 190, 82),
    font_path="/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf",
    font_size=58,
    w=1024,
    h=192,
    metallic=0.32,
    roughness=0.24,
):
    img = Image.new("RGB", (w, h), bg_rgb)
    draw = ImageDraw.Draw(img)
    draw.rectangle([8, 8, w - 9, h - 9], outline=border_rgb, width=6)
    draw.rectangle([20, 20, w - 21, h - 21], outline=border_rgb, width=3)
    for cx in (36, w - 36):
        for cy in (36, h - 36):
            draw.ellipse([cx - 8, cy - 8, cx + 8, cy + 8], fill=border_rgb)
    try:
        font = ImageFont.truetype(font_path, font_size)
    except Exception:
        font = ImageFont.load_default()
    bbox = draw.textbbox((0, 0), text, font=font)
    tw, th = bbox[2] - bbox[0], bbox[3] - bbox[1]
    tx = (w - tw) // 2 - bbox[0]
    ty = (h - th) // 2 - bbox[1]
    draw.text((tx + 4, ty + 4), text, fill=(14, 10, 10), font=font)
    draw.text((tx, ty), text, fill=fg_rgb, font=font)

    img = img.transpose(Image.FLIP_TOP_BOTTOM)
    arr = np.array(img, dtype=np.uint8)
    lum = arr.mean(axis=-1) / 255.0
    nrm = height_to_normal(lum.astype(np.float32), 2.2)
    r_u8 = np.full((h, w), int(roughness * 255), np.uint8)
    m_u8 = np.where(lum > 0.45, int(min(0.90, metallic + 0.48) * 255), int(metallic * 255)).astype(np.uint8)
    mr = np.stack([np.full((h, w), 255, np.uint8), r_u8, m_u8], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_scoreboard_material(w=1024, h=384):
    img = Image.new("RGB", (w, h), (16, 22, 32))
    draw = ImageDraw.Draw(img)
    draw.rectangle([10, 10, w - 11, h - 11], outline=(235, 195, 78), width=6)
    draw.rectangle([20, 20, w - 21, 96], fill=(18, 78, 44))
    draw.rectangle([24, 112, w - 25, h - 24], fill=(12, 18, 28), outline=(55, 72, 92), width=3)

    try:
        f_hdr = ImageFont.truetype("/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf", 40)
        f_team = ImageFont.truetype("/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf", 52)
        f_score = ImageFont.truetype("/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf", 96)
        f_clk = ImageFont.truetype("/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf", 44)
    except Exception:
        f_hdr = f_team = f_score = f_clk = ImageFont.load_default()

    def draw_centered(txt, y_mid, font, fill, x_mid=w // 2):
        bb = draw.textbbox((0, 0), txt, font=font)
        tw, th = bb[2] - bb[0], bb[3] - bb[1]
        draw.text((x_mid - tw // 2 - bb[0], y_mid - th // 2 - bb[1]), txt, fill=fill, font=font)

    draw_centered("NATIONAL SPORTS STADIUM  •  HARARE", 58, f_hdr, (250, 222, 110))
    draw_centered("ZIMBABWE", 185, f_team, (110, 245, 155), x_mid=230)
    draw_centered("VISITORS", 185, f_team, (255, 195, 110), x_mid=w - 230)
    draw_centered("2  -  0", 205, f_score, (255, 224, 92), x_mid=w // 2)
    draw_centered("78 : 42   2ND HALF", 315, f_clk, (125, 225, 255), x_mid=w // 2)

    img = img.transpose(Image.FLIP_TOP_BOTTOM)
    arr = np.array(img, dtype=np.uint8)
    nrm = height_to_normal(np.full((h, w), 0.5, dtype=np.float32), 1.0)
    mr = np.stack([np.full((h, w), 255, np.uint8), np.full((h, w), 40, np.uint8), np.full((h, w), 35, np.uint8)], axis=-1)
    return (png_bytes(arr), png_bytes(nrm), png_bytes(mr))


def make_stadium_custom_materials(size: int = 512):
    rng = np.random.default_rng(2026)
    y, x = np.mgrid[0:size, 0:size]
    out = {}

    # 1. Bright Sunlit Harare Architectural Concrete (warm cream-white matching real NSS aerial)
    n1 = rng.normal(0.0, 0.020, (size, size))
    sy = ((y % 128) < 2).astype(np.float32)
    sx = ((x % 128) < 2).astype(np.float32)
    ties = (((y % 128) - 64) ** 2 + ((x % 128) - 64) ** 2) < 8
    base = 0.90 + n1 - 0.06 * sy - 0.05 * sx - 0.09 * ties - 0.025 * (y / float(size))
    alb = np.stack([base * 1.01, base * 0.99, base * 0.95], axis=-1)
    h = 0.72 + n1 * 1.6 - 0.30 * sy - 0.22 * sx - 0.38 * ties
    out["sunlit_concrete"] = pack_pbr(alb, h, np.clip(0.70 + n1, 0.56, 0.86), np.zeros((size, size)), 2.2)

    # 2. Bright Sunlit Outer Plaza Paving (warm light buff-granite, zero black ground slab)
    p_m = (x % 32 < 2) | (y % 64 < 2)
    pv = rng.normal(0.0, 0.024, (16, 8))[(x // 32) % 16, (y // 64) % 8]
    gr = rng.normal(0.0, 0.016, (size, size))
    alb = np.stack([
        np.where(p_m, 0.58, 0.84 + pv + gr),
        np.where(p_m, 0.56, 0.81 + pv + gr),
        np.where(p_m, 0.52, 0.75 + pv + gr),
    ], axis=-1)
    out["sunlit_paving"] = pack_pbr(alb, np.where(p_m, 0.25, 0.80 + gr), np.where(p_m, 0.88, 0.72), np.zeros((size, size)), 2.4)

    # 3. Interior Concourse & Locker Room Ceramic Tile Floor
    t_m = (x % 64 < 3) | (y % 64 < 3)
    tv = rng.normal(0.0, 0.018, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    tb = np.where(t_m, 0.62, 0.86 + tv)
    out["interior_tile"] = pack_pbr(
        np.stack([tb * 0.98, tb * 0.99, tb * 1.01], axis=-1),
        np.where(t_m, 0.35, 0.80),
        np.where(t_m, 0.82, 0.28),
        np.full((size, size), 0.06),
        2.0,
    )

    # 4. Interior Tunnel & Changing Room Painted Plaster Wall (warm cream with green dado stripe)
    dado = y > int(size * 0.68)
    stripe_m = (y >= int(size * 0.65)) & (y <= int(size * 0.69))
    wn = rng.normal(0.0, 0.012, (size, size))
    wr = np.where(stripe_m, 0.88, np.where(dado, 0.16, 0.91)) + wn
    wg = np.where(stripe_m, 0.72, np.where(dado, 0.48, 0.90)) + wn
    wb = np.where(stripe_m, 0.18, np.where(dado, 0.28, 0.85)) + wn
    out["interior_wall"] = pack_pbr(np.stack([wr, wg, wb], axis=-1), 0.6 + wn * 2.0, np.full((size, size), 0.62), np.zeros((size, size)), 1.6)

    # 5. Crisp 1:1 FIFA-Lined Emerald Football Pitch (105m x 68m proportions)
    pw, ph = 1024, 664
    py_g, px_g = np.mgrid[0:ph, 0:pw]
    stripe = ((px_g // 48) % 2).astype(np.float32)
    blade = rng.normal(0.0, 0.022, (ph, pw))
    r_p = 0.11 + 0.035 * stripe + blade * 0.4
    g_p = 0.54 + 0.095 * stripe + blade
    b_p = 0.16 + 0.025 * stripe + blade * 0.4
    pitch_img = Image.fromarray(np.clip(np.stack([r_p, g_p, b_p], axis=-1) * 255, 0, 255).astype(np.uint8))
    d = ImageDraw.Draw(pitch_img)
    wcol = (248, 250, 246)
    lw = 6
    d.rectangle([24, 22, pw - 25, ph - 23], outline=wcol, width=lw)
    d.line([(pw // 2, 22), (pw // 2, ph - 23)], fill=wcol, width=lw)
    d.ellipse([pw // 2 - 84, ph // 2 - 84, pw // 2 + 84, ph // 2 + 84], outline=wcol, width=lw)
    d.ellipse([pw // 2 - 8, ph // 2 - 8, pw // 2 + 8, ph // 2 + 8], fill=wcol)
    # 18-yard & 6-yard penalty areas
    d.rectangle([24, ph // 2 - 180, 178, ph // 2 + 180], outline=wcol, width=lw)
    d.rectangle([24, ph // 2 - 82, 80, ph // 2 + 82], outline=wcol, width=lw)
    d.ellipse([122, ph // 2 - 6, 134, ph // 2 + 6], fill=wcol)
    d.arc([78, ph // 2 - 72, 212, ph // 2 + 72], start=305, end=55, fill=wcol, width=lw)

    d.rectangle([pw - 179, ph // 2 - 180, pw - 25, ph // 2 + 180], outline=wcol, width=lw)
    d.rectangle([pw - 81, ph // 2 - 82, pw - 25, ph // 2 + 82], outline=wcol, width=lw)
    d.ellipse([pw - 135, ph // 2 - 6, pw - 123, ph // 2 + 6], fill=wcol)
    d.arc([pw - 213, ph // 2 - 72, pw - 79, ph // 2 + 72], start=125, end=235, fill=wcol, width=lw)

    pitch_arr = np.array(pitch_img, dtype=np.float32) / 255.0
    out["pitch_turf"] = pack_pbr(pitch_arr, np.full((ph, pw), 0.5, dtype=np.float32) + blade * 1.5, np.full((ph, pw), 0.85), np.zeros((ph, pw)), 1.8)

    # 6. Lush Emerald Infield Grass Apron
    ig_blade = rng.normal(0.0, 0.022, (size, size))
    ig_alb = np.stack([0.13 + ig_blade * 0.4, 0.55 + ig_blade, 0.17 + ig_blade * 0.4], axis=-1)
    out["infield_grass"] = pack_pbr(ig_alb, 0.50 + ig_blade * 2.0, np.full((size, size), 0.86), np.zeros((size, size)), 1.8)

    # 7. Crisp Red-Terracotta 8-Lane Athletics Running Track
    lane_h = size // 8
    lane = ((y % lane_h) < 5) | (y < 6) | (y > size - 7)
    gran = rng.normal(0.0, 0.024, (size, size))
    alb = np.stack([
        np.where(lane, 0.97, 0.78 + gran),
        np.where(lane, 0.97, 0.23 + gran * 0.5),
        np.where(lane, 0.95, 0.17 + gran * 0.4),
    ], axis=-1)
    out["athletics_track"] = pack_pbr(alb, np.where(lane, 0.68, 0.50 + gran * 2.0), np.full((size, size), 0.76), np.zeros((size, size)), 2.2)

    # 8. Stadium Tiered Seating (matches real NSS cyan-blue VIP bay + bright concrete/emerald/gold/crimson bowls)
    def make_seat_mat(base_rgb, accent_rgb):
        srow = y // 16
        scol = x // 12
        in_seat = ((y % 16) >= 3) & ((y % 16) <= 13) & ((x % 12) >= 2) & ((x % 12) <= 9)
        is_acc = (srow % 6) == 3
        svar = rng.normal(0.0, 0.026, (size // 16 + 1, size // 12 + 1))[srow, scol]
        cr = np.where(is_acc, accent_rgb[0], base_rgb[0]) + svar
        cg = np.where(is_acc, accent_rgb[1], base_rgb[1]) + svar
        cb = np.where(is_acc, accent_rgb[2], base_rgb[2]) + svar
        r = np.where(in_seat, cr, 0.80)
        g = np.where(in_seat, cg, 0.79)
        b = np.where(in_seat, cb, 0.76)
        return pack_pbr(np.stack([r, g, b], axis=-1), np.where(in_seat, 0.84, 0.35), np.where(in_seat, 0.38, 0.78), np.zeros((size, size)), 2.8)

    out["seats_cyan_vip"] = make_seat_mat((0.12, 0.62, 0.84), (0.94, 0.80, 0.22))
    out["seats_emerald"] = make_seat_mat((0.14, 0.58, 0.28), (0.92, 0.76, 0.18))
    out["seats_gold"] = make_seat_mat((0.90, 0.72, 0.16), (0.14, 0.56, 0.28))
    out["seats_concrete_terrace"] = make_seat_mat((0.76, 0.77, 0.75), (0.14, 0.56, 0.78))

    # 9. Bright White Architectural VIP Canopy Roof Membrane
    rib = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 20.0))
    alb = np.stack([0.88 + 0.09 * rib, 0.90 + 0.08 * rib, 0.92 + 0.07 * rib], axis=-1)
    out["canopy_roof_white"] = pack_pbr(alb, 0.35 + 0.50 * rib, np.full((size, size), 0.32), np.full((size, size), 0.38), 2.6)

    # 10. Bright Galvanized Structural Steel
    br = rng.normal(0.0, 0.015, (size, 1)) + rng.normal(0.0, 0.008, (size, size))
    alb = np.stack([0.80 + br, 0.82 + br, 0.85 + br], axis=-1)
    out["galvanized_steel"] = pack_pbr(alb, 0.5 + br * 2.0, np.clip(0.26 + br, 0.16, 0.40), np.full((size, size), 0.88), 1.5)

    # 11. Floodlight Lamp Array
    cx = (x % 32) - 16
    cy = (y % 32) - 16
    cell = (cx * cx + cy * cy) < 150
    frame = (x % 32 < 3) | (y % 32 < 3)
    alb = np.stack([
        np.where(frame, 0.34, np.where(cell, 1.00, 0.86)),
        np.where(frame, 0.35, np.where(cell, 0.99, 0.86)),
        np.where(frame, 0.38, np.where(cell, 0.92, 0.84)),
    ], axis=-1)
    out["floodlight_lamp"] = pack_pbr(alb, np.where(frame, 0.85, np.where(cell, 0.65, 0.45)), np.where(frame, 0.40, 0.08), np.where(frame, 0.72, 0.20), 2.2)

    # 12. NATIONAL SPORTS STADIUM entrance fascia signboard
    out["stadium_sign"] = make_hd_sign_material(
        "NATIONAL SPORTS STADIUM",
        bg_rgb=(16, 68, 40),
        fg_rgb=(252, 224, 114),
        border_rgb=(228, 188, 82),
        font_path="/usr/share/fonts/truetype/remy-style-packs/ArchivoBlack-Regular.ttf",
        font_size=50,
    )

    # 13. Giant Digital Scoreboard
    out["stadium_scoreboard"] = make_scoreboard_material()
    return out


def make_longcheng_custom_materials(size: int = 512):
    rng = np.random.default_rng(888)
    y, x = np.mgrid[0:size, 0:size]
    out = {}

    # 1. Bright Sunlit Granite Courtyard Paving (warm buff-ivory granite, NO black ground slab!)
    p_m = (x % 64 < 3) | (y % 64 < 3)
    pv = rng.normal(0.0, 0.022, (8, 8))[(x // 64) % 8, (y // 64) % 8]
    speck = rng.normal(0.0, 0.016, (size, size))
    base = np.where(p_m, 0.66, 0.86 + pv + speck)
    alb = np.stack([base * 1.01, base * 0.99, base * 0.94], axis=-1)
    out["sunlit_granite_paving"] = pack_pbr(alb, np.where(p_m, 0.30, 0.82 + speck), np.where(p_m, 0.84, 0.40), np.full((size, size), 0.05), 2.4)

    # 2. Bright Sunlit Carved White-Granite Plinth & Lion Stone
    border = (x % 128 < 8) | (x % 128 > 120) | (y % 128 < 8) | (y % 128 > 120)
    motif = (np.abs(np.sin(x * 0.15) * np.sin(y * 0.15)) > 0.55) & (~border)
    gb = np.where(border, 0.86, np.where(motif, 0.92, 0.80)) + speck
    alb = np.stack([gb * 1.00, gb * 0.99, gb * 0.96], axis=-1)
    out["sunlit_carved_granite"] = pack_pbr(alb, np.where(border, 0.84, np.where(motif, 0.74, 0.48)) + speck * 1.4, np.clip(0.45 + speck, 0.32, 0.66), np.full((size, size), 0.06), 3.0)

    # 3. Pavilion Cream Stucco Exterior & Interior Wall
    wn = rng.normal(0.0, 0.015, (size, size))
    alb = np.stack([0.92 + wn, 0.89 + wn, 0.82 + wn], axis=-1)
    out["pavilion_plaster"] = pack_pbr(alb, 0.55 + wn * 2.0, np.full((size, size), 0.72), np.zeros((size, size)), 1.8)

    # 4. Imperial Vermilion-Crimson Lacquer (columns & woodwork)
    grain = 0.016 * np.sin(y * 0.14) + rng.normal(0.0, 0.010, (size, size))
    band = ((y % 128) < 4).astype(np.float32) * 0.05
    alb = np.stack([0.74 + grain - band, 0.13 + grain * 0.3 - band * 0.4, 0.11 + grain * 0.3 - band * 0.4], axis=-1)
    out["crimson_lacquer"] = pack_pbr(alb, 0.65 + grain * 2.0 - band * 2.5, np.clip(0.24 + grain, 0.16, 0.38), np.full((size, size), 0.14), 1.8)

    # 5. Luminous Imperial Golden-Glazed Ceramic Roof Tiles
    flute = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 22.0))
    course = ((y % 36) < 4).astype(np.float32)
    tvar = rng.normal(0.0, 0.022, (size // 36 + 1, size // 22 + 1))[y // 36, x // 22]
    alb = np.stack([
        0.87 + 0.10 * flute + tvar - 0.16 * course,
        0.62 + 0.10 * flute + tvar * 0.8 - 0.13 * course,
        0.15 + 0.05 * flute + tvar * 0.4 - 0.05 * course,
    ], axis=-1)
    out["glazed_roof_tile"] = pack_pbr(alb, 0.35 + 0.56 * flute - 0.30 * course, np.clip(0.15 + 0.10 * (1.0 - flute) + 0.22 * course, 0.10, 0.58), np.full((size, size), 0.22), 3.8)

    # 6. Burnished Imperial Gold Ornaments
    br = rng.normal(0.0, 0.014, (size, size)) + 0.02 * np.sin(x * 0.12 + y * 0.08)
    alb = np.stack([0.94 + br, 0.75 + br * 0.85, 0.24 + br * 0.5], axis=-1)
    out["gold_ornament"] = pack_pbr(alb, 0.60 + br * 2.2, np.clip(0.20 + br, 0.12, 0.32), np.full((size, size), 0.92), 1.8)

    # 7. Ornate Painted Dougong Bracket & Transom Relief Panels (inspired by real Longcheng frieze + emerald/gold)
    px = (x % 64)
    py = (y % 64)
    gold_line = (px < 5) | (px > 59) | (py < 5) | (py > 59) | (np.abs(px - 32) < 3) | (np.abs(py - 32) < 3)
    teal_inner = (px > 12) & (px < 52) & (py > 12) & (py < 52)
    r = np.where(gold_line, 0.92, np.where(teal_inner, 0.12, 0.70))
    g = np.where(gold_line, 0.74, np.where(teal_inner, 0.48, 0.14))
    b = np.where(gold_line, 0.20, np.where(teal_inner, 0.46, 0.13))
    out["paifang_ornament"] = pack_pbr(np.stack([r, g, b], axis=-1), np.where(gold_line, 0.86, np.where(teal_inner, 0.45, 0.64)), np.where(gold_line, 0.24, 0.38), np.where(gold_line, 0.82, 0.12), 2.8)

    # 8. Glowing Silk Imperial Lantern
    rib_l = 0.5 + 0.5 * np.sin(x * (2.0 * math.pi / 32.0))
    glow = 0.25 * np.sin(y * math.pi / float(size))
    alb = np.stack([0.92 + 0.07 * glow, 0.22 + 0.34 * glow + 0.08 * rib_l, 0.10 + 0.14 * glow], axis=-1)
    out["imperial_lantern"] = pack_pbr(alb, 0.45 + 0.40 * rib_l, np.full((size, size), 0.30), np.full((size, size), 0.10), 2.6)

    # 9. Vibrant Blooming Harare Jacaranda Blossom Foliage
    leaf = rng.normal(0.0, 0.07, (size, size))
    blossom = (rng.random((size, size)) > 0.20).astype(np.float32)
    alb = np.stack([
        np.where(blossom > 0.5, 0.60 + leaf, 0.24 + leaf * 0.4),
        np.where(blossom > 0.5, 0.38 + leaf * 0.6, 0.46 + leaf * 0.5),
        np.where(blossom > 0.5, 0.86 + leaf, 0.22 + leaf * 0.4),
    ], axis=-1)
    out["jacaranda_bloom"] = pack_pbr(alb, 0.5 + leaf * 2.5, np.full((size, size), 0.82), np.zeros((size, size)), 2.5)

    # 10. Crisp Right-Side-Up LONGCHENG PLAZA Golden Calligraphy Plaque
    out["longcheng_sign"] = make_hd_sign_material(
        "LONGCHENG PLAZA",
        bg_rgb=(156, 18, 20),
        fg_rgb=(255, 224, 102),
        border_rgb=(245, 202, 78),
        font_path="/usr/share/fonts/truetype/remy-style-packs/Cinzel-Bold.ttf",
        font_size=72,
        metallic=0.34,
        roughness=0.20,
    )

    # 11. Security / Information Pavilion Sign
    out["pavilion_sign"] = make_hd_sign_material(
        "SECURITY & INFO",
        bg_rgb=(138, 20, 22),
        fg_rgb=(252, 224, 112),
        border_rgb=(235, 192, 74),
        font_path="/usr/share/fonts/truetype/remy-style-packs/Cinzel-Bold.ttf",
        font_size=62,
        w=512,
        h=128,
    )
    return out


class ExtendedBuilder(ArchitecturalBuilder):
    def add_beam(self, mat, p0, p1, w, h, uv_scale=0.3):
        a = np.array(p0, dtype=float)
        b = np.array(p1, dtype=float)
        d = b - a
        L = np.linalg.norm(d)
        if L < 1e-6:
            return
        z_ax = d / L
        up = np.array([0.0, 1.0, 0.0]) if abs(z_ax[1]) < 0.92 else np.array([1.0, 0.0, 0.0])
        x_ax = np.cross(up, z_ax)
        x_ax /= np.linalg.norm(x_ax)
        y_ax = np.cross(z_ax, x_ax)
        hw, hh = w * 0.5, h * 0.5

        c00 = a - x_ax * hw - y_ax * hh
        c10 = a + x_ax * hw - y_ax * hh
        c11 = a + x_ax * hw + y_ax * hh
        c01 = a - x_ax * hw + y_ax * hh

        d00 = b - x_ax * hw - y_ax * hh
        d10 = b + x_ax * hw - y_ax * hh
        d11 = b + x_ax * hw + y_ax * hh
        d01 = b - x_ax * hw + y_ax * hh

        self.add_quad(mat, c00, c10, d10, d00, uv_scale)
        self.add_quad(mat, c10, c11, d11, d10, uv_scale)
        self.add_quad(mat, c11, c01, d01, d11, uv_scale)
        self.add_quad(mat, c01, c00, d00, d01, uv_scale)
        self.add_quad(mat, c01, c11, c10, c00, uv_scale)
        self.add_quad(mat, d00, d10, d11, d01, uv_scale)

    def add_rot_box(self, mat, cx, cy, cz, sx, sy, sz, yaw, uv_scale=0.25):
        ca, sa = math.cos(yaw), math.sin(yaw)
        hx, hy, hz = sx * 0.5, sy * 0.5, sz * 0.5

        def pt(lx, ly, lz):
            return (cx + lx * ca - lz * sa, cy + ly, cz + lx * sa + lz * ca)

        v000 = pt(-hx, -hy, -hz)
        v100 = pt(hx, -hy, -hz)
        v110 = pt(hx, hy, -hz)
        v010 = pt(-hx, hy, -hz)
        v001 = pt(-hx, -hy, hz)
        v101 = pt(hx, -hy, hz)
        v111 = pt(hx, hy, hz)
        v011 = pt(-hx, hy, hz)

        self.add_quad(mat, v001, v101, v111, v011, uv_scale)
        self.add_quad(mat, v100, v000, v010, v110, uv_scale)
        self.add_quad(mat, v101, v100, v110, v111, uv_scale)
        self.add_quad(mat, v000, v001, v011, v010, uv_scale)
        self.add_quad(mat, v011, v111, v110, v010, uv_scale)
        self.add_quad(mat, v000, v100, v101, v001, uv_scale)

    def add_sphere_cluster(self, mat, cx, cy, cz, rx, ry, rz, segs=10, rings=6, uv_scale=0.35):
        for r in range(rings):
            phi0 = -0.5 * math.pi + math.pi * r / rings
            phi1 = -0.5 * math.pi + math.pi * (r + 1) / rings
            y0, y1 = cy + ry * math.sin(phi0), cy + ry * math.sin(phi1)
            c0, c1 = math.cos(phi0), math.cos(phi1)
            for s in range(segs):
                a0 = 2.0 * math.pi * s / segs
                a1 = 2.0 * math.pi * (s + 1) / segs
                p00 = (cx + rx * c0 * math.cos(a0), y0, cz + rz * c0 * math.sin(a0))
                p10 = (cx + rx * c0 * math.cos(a1), y0, cz + rz * c0 * math.sin(a1))
                p11 = (cx + rx * c1 * math.cos(a1), y1, cz + rz * c1 * math.sin(a1))
                p01 = (cx + rx * c1 * math.cos(a0), y1, cz + rz * c1 * math.sin(a0))
                if r == 0:
                    self.add_tri(mat, p10, p01, p11, uv_scale)
                elif r == rings - 1:
                    self.add_tri(mat, p10, p00, p01, uv_scale)
                else:
                    self.add_quad(mat, p10, p00, p01, p11, uv_scale)

    def add_stair_flight(self, mat, p_start, p_end, width, num_steps):
        """Walkable solid concrete stair flight from p_start (x,y,z) to p_end (x,y,z)."""
        a = np.array(p_start, dtype=float)
        b_pt = np.array(p_end, dtype=float)
        dxz = np.array([b_pt[0] - a[0], 0.0, b_pt[2] - a[2]])
        run_len = np.linalg.norm(dxz)
        if run_len < 1e-4:
            return
        fwd = dxz / run_len
        right = np.array([-fwd[2], 0.0, fwd[0]])
        yaw = math.atan2(-fwd[2], fwd[0])
        step_dx = run_len / num_steps
        step_dy = (b_pt[1] - a[1]) / num_steps
        for s in range(num_steps):
            cx_s = a[0] + fwd[0] * (s + 0.5) * step_dx
            cz_s = a[2] + fwd[2] * (s + 0.5) * step_dx
            cy_top = a[1] + (s + 1) * step_dy
            # Step tread + solid riser down to previous step
            self.add_rot_box(mat, cx_s, cy_top - step_dy * 0.5, cz_s, step_dx * 1.04, step_dy * 1.15, width, yaw, 0.35)
        # Side handrails
        for sgn in (-1.0, 1.0):
            off = right * (sgn * (width * 0.48))
            self.add_beam("galvanized_steel", a + off + [0, 1.05, 0], b_pt + off + [0, 1.05, 0], 0.08, 0.08)


# ==============================================================================
# 1. REAL 1:1 HARARE NATIONAL SPORTS STADIUM BOWL + WALKABLE INTERIORS
#    Scale: 1 unit = 1 meter
#    Real FIFA pitch: 105m x 68m | Outer bowl: ~236m x 176m | Floodlights: 54m
# ==============================================================================
def build_national_sports_stadium(mat_lib: dict):
    b = ExtendedBuilder()
    for k, v in make_stadium_custom_materials().items():
        b.register_custom_material(k, v)

    N = 80  # Smooth sweeping 1:1 elliptical bowl

    def ell(rx, rz, a):
        return (rx * math.cos(a), rz * math.sin(a))

    def rim_undulation(a):
        # Real NSS has a graceful continuous oval rim, rising slightly over West VIP stand
        c = math.cos(a)
        return 2.4 * max(0.0, -c) ** 1.6 + 1.2 * max(0.0, c) ** 1.6

    def seat_mat_for_segment(i, tier_is_upper):
        ang_deg = (360.0 * i / N) % 360.0
        # Real NSS aerial shows prominent cyan-blue VIP central bay on the main stand + bright terrace/emerald/gold bands
        if 155.0 <= ang_deg <= 205.0:
            return "seats_cyan_vip"
        if ang_deg <= 25.0 or ang_deg >= 335.0:
            return "seats_cyan_vip" if not tier_is_upper else "seats_gold"
        if (i // 6) % 2 == 0:
            return "seats_concrete_terrace" if tier_is_upper else "seats_emerald"
        return "seats_gold" if tier_is_upper else "seats_concrete_terrace"

    # ------------------------------------------------------------------
    # A. 1:1 Sunlit Outer Plaza Apron (rx_out=122m, rz_out=92m, UPWARD +Y)
    # ------------------------------------------------------------------
    for i in range(N):
        a0 = 2.0 * math.pi * i / N
        a1 = 2.0 * math.pi * (i + 1) / N
        ix0, iz0 = ell(83.5, 51.5, a0)
        ix1, iz1 = ell(83.5, 51.5, a1)
        ox0, oz0 = ell(122.0, 92.0, a0)
        ox1, oz1 = ell(122.0, 92.0, a1)
        b.add_quad("sunlit_paving", (ix0, 0.04, iz0), (ix1, 0.04, iz1), (ox1, 0.04, oz1), (ox0, 0.04, oz0), 0.10)
        b.add_quad("sunlit_concrete", (ox1, 0.0, oz1), (ox0, 0.0, oz0), (ox0, 0.55, oz0), (ox1, 0.55, oz1), 0.22)

    # ------------------------------------------------------------------
    # B. 1:1 Red-Terracotta 8-Lane Athletics Track & 105m x 68m FIFA Football Pitch
    # ------------------------------------------------------------------
    # Athletics track ring: rx=66..84m, rz=38..52m (real 8-lane ~10-14m wide track!)
    for i in range(N):
        a0 = 2.0 * math.pi * i / N
        a1 = 2.0 * math.pi * (i + 1) / N
        ix0, iz0 = ell(66.0, 38.0, a0)
        ix1, iz1 = ell(66.0, 38.0, a1)
        ox0, oz0 = ell(84.0, 52.0, a0)
        ox1, oz1 = ell(84.0, 52.0, a1)
        b.add_quad("athletics_track", (ix0, 0.12, iz0), (ix1, 0.12, iz1), (ox1, 0.12, oz1), (ox0, 0.12, oz0), stretch_uv=True)

        # Leave an OPEN 4.8m walkable Player Tunnel Mouth on the West centerline (around a = pi, i in 39..40)!
        if i not in (39, 40):
            b.add_quad("sunlit_concrete", (ox0, 0.12, oz0), (ox1, 0.12, oz1), (ox1, 1.65, oz1), (ox0, 1.65, oz0), 0.24)
            cx0, cz0 = ell(84.8, 52.8, a0)
            cx1, cz1 = ell(84.8, 52.8, a1)
            b.add_quad("sunlit_concrete", (ox0, 1.65, oz0), (ox1, 1.65, oz1), (cx1, 1.65, cz1), (cx0, 1.65, cz0), 0.28)

    # Lush emerald infield ellipse at y=0.09
    for i in range(N):
        a0 = 2.0 * math.pi * i / N
        a1 = 2.0 * math.pi * (i + 1) / N
        p0 = (66.4 * math.cos(a0), 0.09, 38.4 * math.sin(a0))
        p1 = (66.4 * math.cos(a1), 0.09, 38.4 * math.sin(a1))
        b.add_tri("infield_grass", (0.0, 0.09, 0.0), p1, p0, 0.06)

    # True 1:1 105m x 68m FIFA football pitch (8x6 subdivided grid at y=0.26, zero z-fighting!)
    gx_n, gz_n = 8, 6
    px_min, px_max = -52.5, 52.5
    pz_min, pz_max = -34.0, 34.0
    pos_b, nrm_b, uv_b, idx_b = b._b("pitch_turf")
    for ix in range(gx_n):
        u0, u1 = ix / gx_n, (ix + 1) / gx_n
        x0 = px_min + (px_max - px_min) * u0
        x1 = px_min + (px_max - px_min) * u1
        for iz in range(gz_n):
            v0, v1 = iz / gz_n, (iz + 1) / gz_n
            z0 = pz_max - (pz_max - pz_min) * v0
            z1 = pz_max - (pz_max - pz_min) * v1
            base_i = len(pos_b)
            pos_b.extend([
                np.array([x0, 0.26, z0]),
                np.array([x1, 0.26, z0]),
                np.array([x1, 0.26, z1]),
                np.array([x0, 0.26, z1]),
            ])
            nrm_b.extend([np.array([0.0, 1.0, 0.0])] * 4)
            uv_b.extend([(u0, v0), (u1, v0), (u1, v1), (u0, v1)])
            idx_b.extend([base_i, base_i + 1, base_i + 2, base_i, base_i + 2, base_i + 3])

    # True 1:1 Regulation FIFA Goalposts (7.32m wide x 2.44m tall)
    for sx in (-50.2, 50.2):
        sign = 1.0 if sx < 0 else -1.0
        b.add_cylinder("canopy_roof_white", sx, 0.26, -3.66, 0.10, 0.10, 2.44, 10)
        b.add_cylinder("canopy_roof_white", sx, 0.26, 3.66, 0.10, 0.10, 2.44, 10)
        b.add_beam("canopy_roof_white", (sx, 2.70, -3.66), (sx, 2.70, 3.66), 0.16, 0.16)
        bx = sx - sign * 2.2
        b.add_beam("canopy_roof_white", (sx, 2.70, -3.66), (bx, 2.20, -3.66), 0.09, 0.09)
        b.add_beam("canopy_roof_white", (sx, 2.70, 3.66), (bx, 2.20, 3.66), 0.09, 0.09)
        b.add_beam("canopy_roof_white", (bx, 2.20, -3.66), (bx, 0.26, -3.66), 0.09, 0.09)
        b.add_beam("canopy_roof_white", (bx, 2.20, 3.66), (bx, 0.26, 3.66), 0.09, 0.09)
        b.add_beam("canopy_roof_white", (bx, 0.26, -3.66), (bx, 0.26, 3.66), 0.09, 0.09)
        b.add_beam("canopy_roof_white", (bx, 2.20, -3.66), (bx, 2.20, 3.66), 0.08, 0.08)

    # Technical Dugouts on West Touchline
    for dz in (-12.0, 12.0):
        b.add_box("dark_bronze_metal", -57.5, 1.35, dz, 2.2, 2.3, 8.5, 0.4)
        b.add_box("curtain_glass_blue", -56.35, 1.45, dz, 0.12, 2.0, 8.0, 0.4)

    # ------------------------------------------------------------------
    # C. 1:1 Multi-Tiered Oval Concrete Bowl & Seating Decks
    # ------------------------------------------------------------------
    # Lower Bowl: 8 stepped tiers (rx=84.4..98.4m, rz=52.4..66.4m, y=1.65..10.45m)
    lower_tiers = 8
    for t in range(lower_tiers):
        f0 = t / lower_tiers
        f1 = (t + 1) / lower_tiers
        rx0, rz0 = 84.4 + 14.0 * f0, 52.4 + 14.0 * f0
        rx1, rz1 = 84.4 + 14.0 * f1, 52.4 + 14.0 * f1
        y0 = 1.65 + 8.8 * f0
        y1 = 1.65 + 8.8 * f1
        for i in range(N):
            # Keep lower 3 tiers open at West Player Tunnel mouth (i in 39..40, t < 3)
            if i in (39, 40) and t < 3:
                continue
            a0 = 2.0 * math.pi * i / N
            a1 = 2.0 * math.pi * (i + 1) / N
            smat = seat_mat_for_segment(i, False)
            b.add_quad(
                "sunlit_concrete",
                (rx0 * math.cos(a0), y0, rz0 * math.sin(a0)),
                (rx0 * math.cos(a1), y0, rz0 * math.sin(a1)),
                (rx0 * math.cos(a1), y1, rz0 * math.sin(a1)),
                (rx0 * math.cos(a0), y1, rz0 * math.sin(a0)),
                0.24,
            )
            b.add_quad(
                smat,
                (rx0 * math.cos(a0), y1, rz0 * math.sin(a0)),
                (rx0 * math.cos(a1), y1, rz0 * math.sin(a1)),
                (rx1 * math.cos(a1), y1, rz1 * math.sin(a1)),
                (rx1 * math.cos(a0), y1, rz1 * math.sin(a0)),
                0.18,
            )

    # Mid-level Concourse Promenade (y=10.45m) & Front Fascia Wall
    for i in range(N):
        a0 = 2.0 * math.pi * i / N
        a1 = 2.0 * math.pi * (i + 1) / N
        ix0, iz0 = ell(98.4, 66.4, a0)
        ix1, iz1 = ell(98.4, 66.4, a1)
        ox0, oz0 = ell(101.6, 69.6, a0)
        ox1, oz1 = ell(101.6, 69.6, a1)
        b.add_quad("sunlit_concrete", (ix0, 10.45, iz0), (ix1, 10.45, iz1), (ox1, 10.45, oz1), (ox0, 10.45, oz0), 0.22)
        b.add_quad("sunlit_concrete", (ox0, 10.45, oz0), (ox1, 10.45, oz1), (ox1, 12.2, oz1), (ox0, 12.2, oz0), 0.22)

    # Upper Bowl: 10 stepped tiers (rx=101.6..116.6m, rz=69.6..84.6m, y=12.2..24.8m + undulation)
    upper_tiers = 10
    for t in range(upper_tiers):
        f0 = t / upper_tiers
        f1 = (t + 1) / upper_tiers
        rx0, rz0 = 101.6 + 15.0 * f0, 69.6 + 15.0 * f0
        rx1, rz1 = 101.6 + 15.0 * f1, 69.6 + 15.0 * f1
        for i in range(N):
            a0 = 2.0 * math.pi * i / N
            a1 = 2.0 * math.pi * (i + 1) / N
            smat = seat_mat_for_segment(i, True)
            u0, u1 = rim_undulation(a0), rim_undulation(a1)
            y0_a = 12.2 + (12.6 + u0) * f0
            y1_a = 12.2 + (12.6 + u0) * f1
            y0_b = 12.2 + (12.6 + u1) * f0
            y1_b = 12.2 + (12.6 + u1) * f1
            b.add_quad(
                "sunlit_concrete",
                (rx0 * math.cos(a0), y0_a, rz0 * math.sin(a0)),
                (rx0 * math.cos(a1), y0_b, rz0 * math.sin(a1)),
                (rx0 * math.cos(a1), y1_b, rz0 * math.sin(a1)),
                (rx0 * math.cos(a0), y1_a, rz0 * math.sin(a0)),
                0.24,
            )
            b.add_quad(
                smat,
                (rx0 * math.cos(a0), y1_a, rz0 * math.sin(a0)),
                (rx0 * math.cos(a1), y1_b, rz0 * math.sin(a1)),
                (rx1 * math.cos(a1), y1_b, rz1 * math.sin(a1)),
                (rx1 * math.cos(a0), y1_a, rz1 * math.sin(a0)),
                0.18,
            )

    # 20 Radial Concrete Stair Aisles & Vomitory Portals
    for k in range(20):
        a = 2.0 * math.pi * k / 20.0
        ca, sa = math.cos(a), math.sin(a)
        if k != 10:  # k=10 is West player tunnel axis
            b.add_beam("sunlit_concrete", (84.8 * ca, 1.8, 52.8 * sa), (98.3 * ca, 10.5, 66.3 * sa), 1.6, 0.40)
        u = rim_undulation(a)
        b.add_beam("sunlit_concrete", (101.8 * ca, 12.3, 69.8 * sa), (116.4 * ca, 24.8 + u, 84.4 * sa), 1.6, 0.40)
        vx, vz = 100.4 * ca, 68.4 * sa
        b.add_rot_box("dark_bronze_metal", vx, 11.7, vz, 0.6, 2.6, 3.4, -a)
        b.add_rot_box("sunlit_concrete", vx, 13.15, vz, 1.0, 0.5, 3.8, -a)

    # ------------------------------------------------------------------
    # D. 1:1 HOLLOW WALKABLE INTERIORS (WEST MAIN STAND UNDER-BOWL)
    #    1. Ground-level Main Entrance Concourse (x = -114 .. -100, z = -22 .. +22, y = 0.08..4.8m)
    #    2. Ground-level Player Tunnel (x = -100 .. -83.5, z = -2.4 .. +2.4, y = 0.12..3.6m)
    #    3. Home & Away Changing Rooms flanking tunnel (x = -99 .. -87, z = ±2.8 .. ±12.8)
    #    4. Walkable Concrete Staircases climbing from concourse (y=0.1) to mid-concourse (y=10.45) & upper tiers!
    # ------------------------------------------------------------------
    # 1. Main Entrance Concourse Floor, Ceiling & Structural Columns (open 6.5m West portal at x=-114, z=-3.2..3.2)
    b.add_box("interior_tile", -107.0, 0.11, 0.0, 14.5, 0.22, 44.0, 0.25)
    b.add_box("sunlit_concrete", -107.0, 4.95, 0.0, 14.5, 0.35, 44.0, 0.22)
    # Concourse end walls (North z=-22, South z=+22)
    for zs in (-22.0, 22.0):
        b.add_box("interior_wall", -107.0, 2.5, zs, 14.5, 4.8, 0.35, 0.25)
    # Concourse interior colonnade piers & ticket/hospitality counters
    for cz in (-15.0, -7.5, 7.5, 15.0):
        b.add_cylinder("sunlit_concrete", -107.0, 0.16, cz, 0.45, 0.45, 4.65, 12)
    # Ticket/Reception Counter along North & South concourse wings
    for cz in (-13.5, 13.5):
        b.add_box("granite_cladding", -103.5, 0.65, cz, 1.2, 1.1, 6.0, 0.35)
        b.add_box("warm_wood", -103.5, 1.24, cz, 1.4, 0.08, 6.2, 0.4)

    # 2. 1:1 Walkable Player Tunnel (x = -100.0 .. -83.5, clear 4.6m wide x 3.5m high -> opens straight onto athletics track!)
    b.add_box("interior_tile", -91.75, 0.12, 0.0, 16.8, 0.24, 5.2, 0.28)
    b.add_box("sunlit_concrete", -91.75, 3.75, 0.0, 16.8, 0.35, 5.4, 0.25)
    # Tunnel side walls with OPEN 2.6m-wide doorways into Home (z<0) & Away (z>0) Changing Rooms at x = -94.0..-91.4!
    for z_side in (-2.55, 2.55):
        # West segment (-100.0 .. -94.2)
        b.add_box("interior_wall", -97.1, 1.9, z_side, 5.8, 3.5, 0.32, 0.25)
        # East segment (-91.4 .. -83.8)
        b.add_box("interior_wall", -87.6, 1.9, z_side, 7.6, 3.5, 0.32, 0.25)
        # Header lintel above 2.6m doorway (y = 2.65..3.65)
        b.add_box("interior_wall", -92.8, 3.15, z_side, 2.8, 1.0, 0.32, 0.25)
    # Ceremonial Pitch-Side Player Tunnel Arch Portal at x = -83.8
    b.add_box("sunlit_concrete", -83.8, 3.85, 0.0, 1.4, 0.65, 6.2, 0.25)
    for zs in (-2.75, 2.75):
        b.add_box("sunlit_concrete", -83.8, 1.95, zs, 1.4, 3.8, 0.65, 0.25)

    # 3. 1:1 Hollow Walkable Home & Away Changing Rooms (12m x 9.6m x 3.5m each!)
    for side_z in (-1.0, 1.0):
        zc = side_z * 7.6  # spans z = ±2.8 .. ±12.4
        # Tiled floor & ceiling slab
        b.add_box("interior_tile", -93.0, 0.12, zc, 12.4, 0.24, 9.6, 0.28)
        b.add_box("sunlit_concrete", -93.0, 3.75, zc, 12.4, 0.32, 9.6, 0.25)
        # Outer walls (East x=-86.8, West x=-99.2, Outer Z = ±12.4)
        b.add_box("interior_wall", -86.8, 1.9, zc, 0.32, 3.5, 9.6, 0.25)
        b.add_box("interior_wall", -99.2, 1.9, zc, 0.32, 3.5, 9.6, 0.25)
        b.add_box("interior_wall", -93.0, 1.9, side_z * 12.4, 12.4, 3.5, 0.32, 0.25)
        # Built-in Team Locker Units & Wooden Changing Benches along outer wall
        z_wall_in = side_z * 11.75
        b.add_box("dark_bronze_metal", -93.0, 1.15, z_wall_in, 10.6, 2.1, 0.65, 0.35)
        for lx in (-97.2, -95.1, -93.0, -90.9, -88.8):
            b.add_box("warm_wood", lx, 1.15, z_wall_in - side_z * 0.34, 0.10, 2.0, 0.12, 0.4)
        b.add_box("warm_wood", -93.0, 0.52, side_z * 9.8, 9.6, 0.10, 0.65, 0.4)
        for bx_l in (-97.0, -93.0, -89.0):
            b.add_box("dark_bronze_metal", bx_l, 0.28, side_z * 9.8, 0.14, 0.42, 0.55, 0.4)
        # Central tactical briefing table
        b.add_box("warm_wood", -93.0, 0.85, side_z * 6.5, 3.2, 0.12, 1.4, 0.4)
        b.add_box("dark_bronze_metal", -93.0, 0.42, side_z * 6.5, 2.6, 0.78, 1.0, 0.4)

    # 4. Walkable Concrete Staircases Climbing from Ground Concourse (y=0.16) up to Mid-Concourse (y=10.45) & Upper Tiers
    for side_z in (-1.0, 1.0):
        # Lower flight: Ground Concourse (-104, 0.16, ±17.5) -> Mid-Landing (-104, 5.3, ±26.5)
        b.add_stair_flight("sunlit_concrete", (-104.0, 0.16, side_z * 17.5), (-104.0, 5.3, side_z * 26.5), 3.4, 16)
        b.add_box("sunlit_concrete", -101.8, 5.2, side_z * 28.2, 7.6, 0.35, 3.6, 0.25)
        # Upper flight returning into mid-concourse vomitory: (-99.8, 5.3, ±26.5) -> (-99.8, 10.45, ±17.5)
        b.add_stair_flight("sunlit_concrete", (-99.8, 5.3, side_z * 26.5), (-99.8, 10.45, side_z * 17.5), 3.4, 16)
        # Upper-tier access stair flight from mid-concourse (y=10.45) to upper bowl gallery (y=16.5)
        b.add_stair_flight("sunlit_concrete", (-108.5, 10.45, side_z * 21.0), (-113.5, 16.5, side_z * 29.0), 3.0, 18)

    # ------------------------------------------------------------------
    # E. Giant Digital Scoreboards on North (-Z) & South (+Z) Upper Rims
    # ------------------------------------------------------------------
    for sz_sign in (-1.0, 1.0):
        sz = sz_sign * 85.8
        b.add_box("dark_bronze_metal", 0.0, 30.8, sz, 24.0, 9.2, 1.4, 0.3)
        b.add_box("galvanized_steel", 0.0, 35.6, sz, 24.6, 0.42, 1.6, 0.3)
        zf = sz - sz_sign * 0.76
        if sz_sign > 0:
            b.add_quad("stadium_scoreboard", (11.2, 26.6, zf), (-11.2, 26.6, zf), (-11.2, 34.9, zf), (11.2, 34.9, zf), stretch_uv=True)
        else:
            b.add_quad("stadium_scoreboard", (-11.2, 26.6, zf), (11.2, 26.6, zf), (11.2, 34.9, zf), (-11.2, 34.9, zf), stretch_uv=True)
        for ox in (-9.0, 0.0, 9.0):
            b.add_beam("galvanized_steel", (ox, 24.8, sz), (ox, 26.8, sz), 0.65, 0.65)

    # ------------------------------------------------------------------
    # F. Sunlit Exterior Bowl Shell, Iconic Vertical Buttress Colonnade & Cornice
    # ------------------------------------------------------------------
    for i in range(N):
        a0 = 2.0 * math.pi * i / N
        a1 = 2.0 * math.pi * (i + 1) / N
        u0, u1 = rim_undulation(a0), rim_undulation(a1)
        top0, top1 = 24.8 + u0, 24.8 + u1

        ix0, iz0 = ell(116.6, 84.6, a0)
        ix1, iz1 = ell(116.6, 84.6, a1)
        ox0, oz0 = ell(118.8, 86.8, a0)
        ox1, oz1 = ell(118.8, 86.8, a1)
        # Inner rim parapet (inward)
        b.add_quad("sunlit_concrete", (ix0, top0, iz0), (ix1, top1, iz1), (ix1, top1 + 1.8, iz1), (ix0, top0 + 1.8, iz0), 0.22)
        # Top coping cap (upward +Y)
        b.add_quad("sunlit_concrete", (ix0, top0 + 1.8, iz0), (ix1, top1 + 1.8, iz1), (ox1, top1 + 1.8, oz1), (ox0, top0 + 1.8, oz0), 0.22)
        # Smooth continuous outer upper cornice band (outward)
        b.add_quad("sunlit_concrete", (ox1, top1 - 4.2, oz1), (ox0, top0 - 4.2, oz0), (ox0, top0 + 1.8, oz0), (ox1, top1 + 1.8, oz1), 0.18)
        # Sloped outer concrete under-bowl shell
        mx0, mz0 = ell(106.5, 75.5, a0)
        mx1, mz1 = ell(106.5, 75.5, a1)
        b.add_quad("sunlit_concrete", (mx1, 10.6, mz1), (mx0, 10.6, mz0), (ox0, top0 - 4.2, oz0), (ox1, top1 - 4.2, oz1), 0.16)

        # Mid-concourse gallery deck (+Y) & outer balustrade
        gx0, gz0 = ell(113.5, 81.5, a0)
        gx1, gz1 = ell(113.5, 81.5, a1)
        b.add_quad("sunlit_concrete", (mx0, 10.2, mz0), (mx1, 10.2, mz1), (gx1, 10.2, gz1), (gx0, 10.2, gz0), 0.20)
        b.add_quad("sunlit_concrete", (gx1, 9.6, gz1), (gx0, 9.6, gz0), (gx0, 11.4, gz0), (gx1, 11.4, gz1), 0.22)

        # Ground-level recessed concourse core wall — LEAVE OPEN AT WEST MAIN CONCOURSE ENTRANCE (i in 36..44)!
        if not (36 <= i <= 44):
            bx0, bz0 = ell(104.0, 73.0, a0)
            bx1, bz1 = ell(104.0, 73.0, a1)
            b.add_quad("terracotta_brick", (bx1, 0.0, bz1), (bx0, 0.0, bz0), (bx0, 10.2, bz0), (bx1, 10.2, bz1), 0.18)

    # 48 Iconic Sunlit Vertical Concrete Buttress Ribs & Colonnade Piers (matches real NSS rhythm!)
    num_ribs = 48
    for k in range(num_ribs):
        a = 2.0 * math.pi * k / num_ribs
        ca, sa = math.cos(a), math.sin(a)
        u = rim_undulation(a)
        top_y = 24.8 + u

        # Leave open 6.5m ceremonial entrance archway at exact West axis (k == 24)
        if k != 24:
            px, pz = 113.8 * ca, 81.8 * sa
            b.add_rot_box("sunlit_concrete", px, 5.1, pz, 1.85, 10.2, 1.25, -a)
            b.add_rot_box("granite_cladding", px, 0.75, pz, 2.25, 1.5, 1.60, -a)
        # Sweeping precast sunlit concrete raker buttress rib rising to upper cornice
        p_bot = (113.4 * ca, 10.0, 81.4 * sa)
        p_top = (118.8 * ca, top_y + 0.8, 86.8 * sa)
        b.add_beam("sunlit_concrete", p_bot, p_top, 1.15, 1.95)

        a_next = 2.0 * math.pi * (k + 1) / num_ribs
        b.add_beam(
            "sunlit_concrete",
            (113.8 * ca, 10.1, 81.8 * sa),
            (113.8 * math.cos(a_next), 10.1, 81.8 * math.sin(a_next)),
            0.90, 1.05,
        )
        b.add_beam(
            "galvanized_steel",
            (117.6 * ca, top_y + 2.2, 85.6 * sa),
            (117.6 * math.cos(a_next), 24.8 + rim_undulation(a_next) + 2.2, 85.6 * math.sin(a_next)),
            0.18, 0.18,
        )

    # ------------------------------------------------------------------
    # G. Iconic Sweeping Arched VIP Main-Stand Roof Canopy (West Grandstand)
    #    Matches real NSS aerial: broad gleaming white arched canopy over ~1/3 of oval!
    # ------------------------------------------------------------------
    canopy_segs = 26
    a_start = math.radians(122.0)
    a_end = math.radians(238.0)

    def canopy_pts(a):
        ca, sa = math.cos(a), math.sin(a)
        u = rim_undulation(a)
        # Graceful arched profile peaking at mid-span over the West VIP stand
        arch_t = (a - a_start) / (a_end - a_start)
        arch_lift = 3.2 * math.sin(math.pi * arch_t)
        rear = np.array([120.2 * ca, 27.2 + u + arch_lift * 0.4, 88.2 * sa])
        mid = np.array([103.5 * ca, 31.8 + u * 0.8 + arch_lift, 75.5 * sa])
        front = np.array([86.5 * ca, 32.6 + u * 0.5 + arch_lift * 0.85, 62.5 * sa])
        return rear, mid, front

    for s in range(canopy_segs):
        a0 = a_start + (a_end - a_start) * s / canopy_segs
        a1 = a_start + (a_end - a_start) * (s + 1) / canopy_segs
        r0, m0, f0 = canopy_pts(a0)
        r1, m1, f1 = canopy_pts(a1)

        # Upward (+Y) gleaming white arched canopy roof deck
        b.add_quad("canopy_roof_white", m0 + [0, 0.65, 0], m1 + [0, 0.65, 0], r1 + [0, 0.65, 0], r0 + [0, 0.65, 0], 0.12)
        b.add_quad("canopy_roof_white", f0 + [0, 0.65, 0], f1 + [0, 0.65, 0], m1 + [0, 0.65, 0], m0 + [0, 0.65, 0], 0.12)
        # Underside soffit
        b.add_quad("sunlit_concrete", r0 - [0, 0.18, 0], r1 - [0, 0.18, 0], m1 - [0, 0.18, 0], m0 - [0, 0.18, 0], 0.14)
        b.add_quad("sunlit_concrete", m0 - [0, 0.18, 0], m1 - [0, 0.18, 0], f1 - [0, 0.18, 0], f0 - [0, 0.18, 0], 0.14)
        # Bold curved leading-edge white-steel fascia beam
        b.add_beam("canopy_roof_white", f0 + [0, 0.25, 0], f1 + [0, 0.25, 0], 0.65, 1.15)
        for frac in (0.25, 0.55, 0.85):
            p0_l = r0 * (1 - frac) + f0 * frac
            p1_l = r1 * (1 - frac) + f1 * frac
            b.add_beam("galvanized_steel", p0_l - [0, 0.55, 0], p1_l - [0, 0.55, 0], 0.26, 0.28)

    # 12 Cantilevered Steel Space-Frame Trusses & Rear Anchor Pylons
    for t in range(12):
        a = a_start + (a_end - a_start) * t / 11.0
        ca, sa = math.cos(a), math.sin(a)
        r_pt, m_pt, f_pt = canopy_pts(a)
        anchor_base = np.array([119.0 * ca, 10.2, 87.0 * sa])
        anchor_top = r_pt + np.array([0.0, 3.6, 0.0])
        b.add_beam("sunlit_concrete", anchor_base, r_pt, 1.35, 1.35)
        b.add_beam("galvanized_steel", r_pt, anchor_top, 0.78, 0.78)
        low_r = r_pt - np.array([0.0, 2.8, 0.0])
        low_m = m_pt - np.array([0.0, 2.2, 0.0])
        low_f = f_pt - np.array([0.0, 0.65, 0.0])
        b.add_beam("galvanized_steel", r_pt, m_pt, 0.42, 0.42)
        b.add_beam("galvanized_steel", m_pt, f_pt, 0.36, 0.36)
        b.add_beam("dark_bronze_metal", low_r, low_m, 0.34, 0.34)
        b.add_beam("dark_bronze_metal", low_m, low_f, 0.30, 0.30)
        b.add_beam("galvanized_steel", anchor_top, m_pt + [0, 0.55, 0], 0.20, 0.20)
        b.add_beam("galvanized_steel", anchor_top, f_pt + [0, 0.55, 0], 0.18, 0.18)
        for j in range(5):
            u0, u1 = j / 5.0, (j + 1) / 5.0
            top0 = r_pt * (1 - u0) + f_pt * u0
            top1 = r_pt * (1 - u1) + f_pt * u1
            bot0 = low_r * (1 - u0) + low_f * u0
            b.add_beam("dark_bronze_metal", top0, bot0, 0.18, 0.18)
            b.add_beam("galvanized_steel", bot0, top1, 0.16, 0.16)

    # Glass-Fronted Presidential & Media Suite (Upper West VIP Stand)
    va0, va1 = math.radians(150.0), math.radians(210.0)
    for s in range(10):
        a0 = va0 + (va1 - va0) * s / 10
        a1 = va0 + (va1 - va0) * (s + 1) / 10
        y_base, y_top = 22.8, 27.2
        fx0, fz0 = ell(109.5, 78.5, a0)
        fx1, fz1 = ell(109.5, 78.5, a1)
        bx0, bz0 = ell(116.2, 84.2, a0)
        bx1, bz1 = ell(116.2, 84.2, a1)
        glass_mat = "curtain_glass_gold" if 3 <= s <= 6 else "curtain_glass_blue"
        b.add_quad(glass_mat, (fx0, y_base, fz0), (fx1, y_base, fz1), (fx1, y_top, fz1), (fx0, y_top, fz0), 0.22)
        b.add_quad("sunlit_concrete", (fx0, y_top, fz0), (fx1, y_top, fz1), (bx1, y_top, bz1), (bx0, y_top, bz0), 0.20)
        b.add_quad("sunlit_paving", (fx0, y_base, fz0), (fx1, y_base, fz1), (bx1, y_base, bz1), (bx0, y_base, bz0), 0.20)
        b.add_beam("dark_bronze_metal", (fx0, y_base, fz0), (fx0, y_top, fz0), 0.24, 0.26)

    # ------------------------------------------------------------------
    # H. NATIONAL SPORTS STADIUM Grand Entrance Porticos (OPEN WALKABLE WEST ENTRANCE!)
    # ------------------------------------------------------------------
    for side in (-1.0, 1.0):
        px = side * 114.2
        # Low walkable threshold slab
        b.add_box("sunlit_paving", px + side * 3.8, 0.08, 0.0, 8.2, 0.16, 28.0, 0.18)
        for cz in (-11.0, -6.6, -3.4, 3.4, 6.6, 11.0):
            b.add_cylinder("sunlit_concrete", px + side * 4.5, 0.16, cz, 0.68, 0.60, 9.8, 12)
            b.add_box("dark_bronze_metal", px + side * 4.5, 10.1, cz, 1.55, 0.40, 1.55, 0.4)
        b.add_box("sunlit_concrete", px + side * 2.2, 11.1, 0.0, 8.6, 1.65, 28.5, 0.20)
        b.add_box("dark_bronze_metal", px + side * 6.6, 12.1, 0.0, 0.45, 2.9, 25.0, 0.3)
        sx_face = px + side * 6.88
        if side < 0:
            b.add_quad("stadium_sign", (sx_face, 10.8, -12.0), (sx_face, 10.8, 12.0), (sx_face, 13.4, 12.0), (sx_face, 13.4, -12.0), stretch_uv=True)
        else:
            b.add_quad("stadium_sign", (sx_face, 10.8, 12.0), (sx_face, 10.8, -12.0), (sx_face, 13.4, -12.0), (sx_face, 13.4, 12.0), stretch_uv=True)
        # Note: West (-1.0) portal is completely OPEN into the walkable concourse! East (+1.0) has glazed lobby facade
        if side > 0:
            b.add_box("curtain_glass_blue", px - side * 1.2, 5.2, 0.0, 0.4, 9.4, 22.0, 0.20)

    # ------------------------------------------------------------------
    # I. 4 Iconic 1:1 Tall Corner Floodlight Towers (~54m tall!)
    # ------------------------------------------------------------------
    tower_coords = [(92.0, 74.0), (-92.0, 74.0), (92.0, -74.0), (-92.0, -74.0)]
    for tx, tz in tower_coords:
        yaw = math.atan2(-tz, -tx)
        b.add_octagonal_prism("sunlit_concrete", tx, 0.0, tz, 3.6, 3.6, 6.0, 0.28, 0.20)
        b.add_octagonal_prism("granite_cladding", tx, 6.0, tz, 3.1, 3.1, 1.0, 0.28, 0.22)

        levels = 11
        y_bot, y_top = 7.0, 46.5
        w_bot, w_top = 2.4, 0.92

        def corner_pt(lvl, cx_s, cz_s):
            f = lvl / levels
            y = y_bot + (y_top - y_bot) * f
            w = w_bot + (w_top - w_bot) * f
            lx, lz = cx_s * w, cz_s * w
            ca, sa = math.cos(yaw), math.sin(yaw)
            return (tx + lx * ca - lz * sa, y, tz + lx * sa + lz * ca)

        signs = [(-1, -1), (1, -1), (1, 1), (-1, 1)]
        for lvl in range(levels):
            pts0 = [corner_pt(lvl, sx, sz) for sx, sz in signs]
            pts1 = [corner_pt(lvl + 1, sx, sz) for sx, sz in signs]
            for c_i in range(4):
                c_j = (c_i + 1) % 4
                b.add_beam("galvanized_steel", pts0[c_i], pts1[c_i], 0.32, 0.32)
                b.add_beam("galvanized_steel", pts1[c_i], pts1[c_j], 0.18, 0.18)
                b.add_beam("dark_bronze_metal", pts0[c_i], pts1[c_j], 0.14, 0.14)

        b.add_rot_box("galvanized_steel", tx, 46.5, tz, 4.4, 0.45, 10.6, yaw)
        ca, sa = math.cos(yaw), math.sin(yaw)
        hx = tx + 1.1 * ca
        hz = tz + 1.1 * sa
        b.add_rot_box("dark_bronze_metal", hx, 50.4, hz, 1.05, 7.2, 11.4, yaw)
        for oz in (-4.2, 0.0, 4.2):
            b.add_beam("galvanized_steel", (tx - oz * sa, 46.5, tz + oz * ca), (hx - oz * sa, 50.4, hz + oz * ca), 0.30, 0.30)
        fx = hx + 0.58 * ca
        fz = hz + 0.58 * sa
        half_w, half_h = 5.3, 3.25
        p0 = (fx + half_w * (-sa), 50.4 - half_h, fz + half_w * ca)
        p1 = (fx - half_w * (-sa), 50.4 - half_h, fz - half_w * ca)
        p2 = (fx - half_w * (-sa), 50.4 + half_h, fz - half_w * ca)
        p3 = (fx + half_w * (-sa), 50.4 + half_h, fz + half_w * ca)
        b.add_quad("floodlight_lamp", p0, p1, p2, p3, 0.28)
        b.add_rot_box("galvanized_steel", hx + 0.85 * ca, 54.1, hz + 0.85 * sa, 1.8, 0.24, 11.4, yaw)

    return b.export_glb(STADIUM_GLB, "NationalSportsStadiumBowl", mat_lib)


# ==============================================================================
# 2. REAL 1:1 LONGCHENG PLAZA CEREMONIAL GATE ARCH + ENTERABLE PAVILIONS
#    Scale: 1 unit = 1 meter
#    Triple-bay ceremonial gateway (~27m wide, 18.6m tall) + 2 hollow enterable
#    Security/Info Pavilions (open 2.4m doorways) on sunlit granite courtyard
# ==============================================================================
def build_longcheng_plaza_arch(mat_lib: dict):
    b = ExtendedBuilder()
    for k, v in make_longcheng_custom_materials().items():
        b.register_custom_material(k, v)

    def add_paifang_roof(cx, y_eave, cz, half_x, half_z, ridge_h, eave_lift=0.82, segs_x=16, segs_z=7):
        ridge_hx = max(0.35, half_x - half_z * 0.72)

        def roof_y(u, v):
            vc = max(0.0, min(1.0, v))
            slope = (1.0 - vc) ** 1.55
            y = y_eave + ridge_h * slope
            corner = (abs(u) ** 2.6) * (vc ** 2.2)
            y += eave_lift * corner
            return y

        def roof_pt(u, v, z_sign):
            x_span = ridge_hx + (half_x - ridge_hx) * v
            x = cx + u * x_span
            z = cz + z_sign * half_z * v
            y = roof_y(u, v)
            return (x, y, z)

        for z_sign in (1.0, -1.0):
            for ix in range(segs_x):
                u0 = -1.0 + 2.0 * ix / segs_x
                u1 = -1.0 + 2.0 * (ix + 1) / segs_x
                for iz in range(segs_z):
                    v0 = iz / segs_z
                    v1 = (iz + 1) / segs_z
                    p00 = roof_pt(u0, v0, z_sign)
                    p10 = roof_pt(u1, v0, z_sign)
                    p11 = roof_pt(u1, v1, z_sign)
                    p01 = roof_pt(u0, v1, z_sign)
                    if z_sign > 0:
                        b.add_quad("glazed_roof_tile", p01, p11, p10, p00, 0.35)
                        s00 = (p00[0], p00[1] - 0.22, p00[2])
                        s10 = (p10[0], p10[1] - 0.22, p10[2])
                        s11 = (p11[0], p11[1] - 0.22, p11[2])
                        s01 = (p01[0], p01[1] - 0.22, p01[2])
                        b.add_quad("paifang_ornament", s00, s10, s11, s01, 0.35)
                    else:
                        b.add_quad("glazed_roof_tile", p11, p01, p00, p10, 0.35)
                        s00 = (p00[0], p00[1] - 0.22, p00[2])
                        s10 = (p10[0], p10[1] - 0.22, p10[2])
                        s11 = (p11[0], p11[1] - 0.22, p11[2])
                        s01 = (p01[0], p01[1] - 0.22, p01[2])
                        b.add_quad("paifang_ornament", s10, s00, s01, s11, 0.35)

        for x_sign in (-1.0, 1.0):
            for iz in range(segs_z):
                v0 = iz / segs_z
                v1 = (iz + 1) / segs_z
                for j in range(5):
                    t0 = -1.0 + 2.0 * j / 5.0
                    t1 = -1.0 + 2.0 * (j + 1) / 5.0

                    def side_pt(v, t):
                        x_pos = cx + x_sign * (ridge_hx + (half_x - ridge_hx) * v)
                        z_pos = cz + t * half_z * v
                        y_pos = roof_y(x_sign, v)
                        return (x_pos, y_pos, z_pos)

                    q00 = side_pt(v0, t0)
                    q10 = side_pt(v1, t0)
                    q11 = side_pt(v1, t1)
                    q01 = side_pt(v0, t1)
                    if x_sign > 0:
                        b.add_quad("glazed_roof_tile", q10, q11, q01, q00, 0.35)
                    else:
                        b.add_quad("glazed_roof_tile", q11, q10, q00, q01, 0.35)

        num_rafters = max(10, int(half_x * 2.5))
        for r_i in range(num_rafters):
            u = -0.95 + 1.90 * r_i / (num_rafters - 1)
            for z_sign in (-1.0, 1.0):
                p_in = roof_pt(u, 0.65, z_sign)
                p_out = roof_pt(u, 1.00, z_sign)
                b.add_beam("crimson_lacquer", (p_in[0], p_in[1] - 0.24, p_in[2]), (p_out[0], p_out[1] - 0.24, p_out[2]), 0.10, 0.12)
                b.add_cylinder("gold_ornament", p_out[0], p_out[1] - 0.14, p_out[2], 0.08, 0.08, 0.15, 8)

        y_ridge = y_eave + ridge_h + 0.14
        b.add_box("gold_ornament", cx, y_ridge, cz, ridge_hx * 2.0 + 0.35, 0.34, 0.34, 0.4)
        b.add_cylinder("gold_ornament", cx, y_ridge + 0.16, cz, 0.28, 0.16, 0.40, 12)
        b.add_cylinder("gold_ornament", cx, y_ridge + 0.56, cz, 0.22, 0.04, 0.44, 12)

        for x_sign in (-1.0, 1.0):
            ex = cx + x_sign * ridge_hx
            b.add_box("gold_ornament", ex, y_ridge + 0.32, cz, 0.40, 0.62, 0.34, 0.5)
            b.add_beam("gold_ornament", (ex, y_ridge + 0.54, cz), (ex + x_sign * 0.36, y_ridge + 1.02, cz), 0.22, 0.28)
            for z_sign in (-1.0, 1.0):
                pts_hip = [roof_pt(x_sign, k / 5.0, z_sign) for k in range(6)]
                for k in range(5):
                    p_a = (pts_hip[k][0], pts_hip[k][1] + 0.12, pts_hip[k][2])
                    p_b = (pts_hip[k + 1][0], pts_hip[k + 1][1] + 0.12, pts_hip[k + 1][2])
                    b.add_beam("gold_ornament", p_a, p_b, 0.20, 0.22)
                tip = pts_hip[-1]
                b.add_beam("gold_ornament", (tip[0], tip[1] + 0.10, tip[2]),
                           (tip[0] + x_sign * 0.34, tip[1] + 0.66, tip[2] + z_sign * 0.34), 0.16, 0.18)

    def add_dougong_capital(cx, y_base, cz, scale=1.0):
        b.add_box("gold_ornament", cx, y_base + 0.14 * scale, cz, 1.18 * scale, 0.26 * scale, 1.18 * scale, 0.5)
        for tier in range(4):
            ty = y_base + (0.34 + tier * 0.26) * scale
            span = (1.38 + tier * 0.44) * scale
            b.add_box("paifang_ornament", cx, ty, cz, span, 0.18 * scale, 0.44 * scale, 0.5)
            b.add_box("paifang_ornament", cx, ty, cz, 0.44 * scale, 0.18 * scale, span, 0.5)
            for sgn in (-1.0, 1.0):
                b.add_box("gold_ornament", cx + sgn * (span * 0.46), ty + 0.12 * scale, cz, 0.22 * scale, 0.14 * scale, 0.24 * scale, 0.5)
                b.add_box("gold_ornament", cx, ty + 0.12 * scale, cz + sgn * (span * 0.46), 0.24 * scale, 0.14 * scale, 0.22 * scale, 0.5)

    def add_hanging_lantern(cx, y_top, cz, scale=1.0):
        b.add_cylinder("gold_ornament", cx, y_top - 0.55 * scale, cz, 0.04 * scale, 0.04 * scale, 0.55 * scale, 8)
        b.add_cylinder("gold_ornament", cx, y_top - 0.68 * scale, cz, 0.34 * scale, 0.22 * scale, 0.16 * scale, 12)
        b.add_sphere_cluster("imperial_lantern", cx, y_top - 1.08 * scale, cz, 0.46 * scale, 0.44 * scale, 0.46 * scale, segs=10, rings=5)
        b.add_cylinder("gold_ornament", cx, y_top - 1.56 * scale, cz, 0.22 * scale, 0.32 * scale, 0.14 * scale, 12)
        b.add_cylinder("crimson_lacquer", cx, y_top - 2.10 * scale, cz, 0.11 * scale, 0.06 * scale, 0.54 * scale, 8)

    def add_guardian_stone_lion(cx, y0, cz, facing_z=1.0):
        b.add_box("sunlit_granite_paving", cx, y0 + 0.16, cz, 1.65, 0.32, 2.05, 0.3)
        b.add_box("sunlit_carved_granite", cx, y0 + 0.72, cz, 1.38, 0.82, 1.72, 0.35)
        b.add_box("sunlit_granite_paving", cx, y0 + 1.22, cz, 1.52, 0.20, 1.88, 0.3)
        y_l = y0 + 1.32
        b.add_sphere_cluster("sunlit_carved_granite", cx, y_l + 0.45, cz - 0.22 * facing_z, 0.42, 0.46, 0.48, segs=10, rings=5)
        b.add_sphere_cluster("sunlit_carved_granite", cx, y_l + 0.78, cz + 0.12 * facing_z, 0.44, 0.46, 0.44, segs=10, rings=5)
        for ox in (-0.26, 0.26):
            b.add_cylinder("sunlit_carved_granite", cx + ox, y_l, cz + 0.34 * facing_z, 0.13, 0.14, 0.72, 10)
        b.add_sphere_cluster("gold_ornament", cx + 0.26, y_l + 0.18, cz + 0.48 * facing_z, 0.17, 0.17, 0.17, segs=8, rings=4)
        b.add_sphere_cluster("sunlit_carved_granite", cx, y_l + 1.25, cz + 0.18 * facing_z, 0.40, 0.38, 0.38, segs=10, rings=5)
        b.add_sphere_cluster("sunlit_carved_granite", cx, y_l + 1.30, cz + 0.36 * facing_z, 0.26, 0.24, 0.28, segs=8, rings=4)
        b.add_beam("sunlit_carved_granite", (cx, y_l + 0.35, cz - 0.58 * facing_z), (cx, y_l + 0.95, cz - 0.48 * facing_z), 0.16, 0.18)

    def add_blooming_jacaranda(cx, y0, cz, scale=1.0):
        b.add_cylinder("warm_wood", cx, y0, cz, 0.30 * scale, 0.18 * scale, 2.9 * scale, 10)
        clusters = [
            (0.0, 4.1, 0.0, 2.1, 1.35, 2.0),
            (-1.3, 3.6, 0.8, 1.5, 1.05, 1.45),
            (1.4, 3.7, -0.7, 1.6, 1.10, 1.50),
            (0.7, 3.8, 1.2, 1.4, 1.00, 1.40),
            (-1.0, 3.9, -1.1, 1.45, 1.05, 1.45),
        ]
        for ox, oy, oz, rx, ry, rz in clusters:
            b.add_sphere_cluster("jacaranda_bloom", cx + ox * scale, y0 + oy * scale, cz + oz * scale,
                                 rx * scale, ry * scale, rz * scale, segs=8, rings=4, uv_scale=0.35)

    def add_enterable_pavilion(cx, cz, door_dir_x):
        """
        1:1 Hollow Walkable Security / Info Pavilion (6.2m x 5.4m, wall height 3.6m)
        with OPEN 2.4m-wide x 2.65m-tall doorway on front (+Z) AND courtyard side (door_dir_x),
        glazed lookout windows, furnished reception counter, and upturned golden Chinese roof!
        """
        pw, pd, ph = 6.2, 5.4, 3.65
        wt = 0.28
        y0 = 0.20

        # Raised sunlit granite floor slab (flush step up from courtyard)
        b.add_box("sunlit_carved_granite", cx, y0 + 0.08, cz, pw + 0.6, 0.16, pd + 0.6, 0.28)
        y_fl = y0 + 0.16

        # 4 Corner crimson structural columns
        for sx in (-pw * 0.48, pw * 0.48):
            for sz in (-pd * 0.48, pd * 0.48):
                b.add_cylinder("crimson_lacquer", cx + sx, y_fl, cz + sz, 0.22, 0.20, ph, 14)
                b.add_cylinder("gold_ornament", cx + sx, y_fl, cz + sz, 0.26, 0.24, 0.22, 12)
                b.add_box("gold_ornament", cx + sx, y_fl + ph, cz + sz, 0.56, 0.24, 0.56, 0.5)

        # Front (+Z) wall with OPEN 2.4m-wide x 2.65m-tall walkable doorway!
        fz = cz + pd * 0.5 - wt * 0.5
        side_w = (pw - 2.4) * 0.5  # 1.9m each side
        b.add_box("pavilion_plaster", cx - (1.2 + side_w * 0.5), y_fl + ph * 0.5, fz, side_w, ph, wt, 0.3)
        b.add_box("pavilion_plaster", cx + (1.2 + side_w * 0.5), y_fl + ph * 0.5, fz, side_w, ph, wt, 0.3)
        # Doorway header lintel above 2.65m clear opening (y_fl+2.65 .. y_fl+ph)
        b.add_box("pavilion_plaster", cx, y_fl + 2.65 + (ph - 2.65) * 0.5, fz, 2.4, ph - 2.65, wt, 0.3)
        # Ornate crimson & gold door frame trim around the 2.4m opening
        b.add_box("crimson_lacquer", cx - 1.24, y_fl + 1.32, fz, 0.14, 2.68, wt + 0.10, 0.4)
        b.add_box("crimson_lacquer", cx + 1.24, y_fl + 1.32, fz, 0.14, 2.68, wt + 0.10, 0.4)
        b.add_box("crimson_lacquer", cx, y_fl + 2.70, fz, 2.68, 0.16, wt + 0.10, 0.4)
        # SECURITY & INFO plaque above doorway
        b.add_quad("pavilion_sign", (cx - 1.3, y_fl + 2.90, fz + wt * 0.5 + 0.04),
                   (cx + 1.3, y_fl + 2.90, fz + wt * 0.5 + 0.04),
                   (cx + 1.3, y_fl + 3.45, fz + wt * 0.5 + 0.04),
                   (cx - 1.3, y_fl + 3.45, fz + wt * 0.5 + 0.04), stretch_uv=True)

        # Back (-Z) wall with wide glazed observation window (y = 1.05..2.55)
        bz = cz - pd * 0.5 + wt * 0.5
        b.add_box("pavilion_plaster", cx, y_fl + 0.52, bz, pw, 1.05, wt, 0.3)
        b.add_box("pavilion_plaster", cx, y_fl + 2.55 + (ph - 2.55) * 0.5, bz, pw, ph - 2.55, wt, 0.3)
        b.add_box("pavilion_plaster", cx - 2.45, y_fl + 1.80, bz, 1.3, 1.50, wt, 0.3)
        b.add_box("pavilion_plaster", cx + 2.45, y_fl + 1.80, bz, 1.3, 1.50, wt, 0.3)
        b.add_box("curtain_glass_blue", cx, y_fl + 1.80, bz, 3.6, 1.46, 0.08, 0.35)

        # Left (-X) & Right (+X) walls: courtyard-facing side gets glazed security window; outer side gets window
        for sx_sgn in (-1.0, 1.0):
            wx = cx + sx_sgn * (pw * 0.5 - wt * 0.5)
            b.add_box("pavilion_plaster", wx, y_fl + 0.52, cz, wt, 1.05, pd - 2 * wt, 0.3)
            b.add_box("pavilion_plaster", wx, y_fl + 2.55 + (ph - 2.55) * 0.5, cz, wt, ph - 2.55, pd - 2 * wt, 0.3)
            b.add_box("pavilion_plaster", wx, y_fl + 1.80, cz - 1.85, wt, 1.50, 1.2, 0.3)
            b.add_box("pavilion_plaster", wx, y_fl + 1.80, cz + 1.85, wt, 1.50, 1.2, 0.3)
            b.add_box("curtain_glass_blue", wx, y_fl + 1.80, cz, 0.08, 1.46, 2.5, 0.35)
            # Crimson window sill & frame
            b.add_box("crimson_lacquer", wx, y_fl + 1.06, cz, wt + 0.08, 0.08, 2.65, 0.4)

        # Walkable Interior Furnishings (Reception / Security Desk, Chair & Ceiling Beams)
        # Desk positioned cleanly toward back half (-Z) leaving clear 2.4m walk-in lobby!
        b.add_box("warm_wood", cx, y_fl + 0.52, cz - 0.95, 3.0, 1.04, 0.85, 0.4)
        b.add_box("sunlit_carved_granite", cx, y_fl + 1.06, cz - 0.95, 3.16, 0.08, 0.98, 0.35)
        # Security monitor on counter
        b.add_box("dark_bronze_metal", cx - 0.5, y_fl + 1.38, cz - 0.95, 0.65, 0.45, 0.08, 0.4)
        b.add_box("curtain_glass_blue", cx - 0.5, y_fl + 1.38, cz - 0.90, 0.58, 0.38, 0.03, 0.4)
        # Guard chair behind desk
        b.add_box("dark_bronze_metal", cx, y_fl + 0.45, cz - 1.75, 0.55, 0.08, 0.55, 0.4)
        b.add_box("dark_bronze_metal", cx, y_fl + 0.80, cz - 2.00, 0.55, 0.68, 0.08, 0.4)
        b.add_cylinder("dark_bronze_metal", cx, y_fl, cz - 1.75, 0.06, 0.06, 0.45, 8)
        # Interior ceiling fascia & exposed crimson rafters
        b.add_box("crimson_lacquer", cx, y_fl + ph + 0.14, cz, pw + 0.4, 0.28, pd + 0.4, 0.3)

        # Matching Golden-Glazed Upturned Chinese Pavilion Roof
        add_paifang_roof(cx, y_fl + ph + 0.28, cz, half_x=pw * 0.64, half_z=pd * 0.66, ridge_h=1.85, eave_lift=0.62, segs_x=12, segs_z=6)

    # ------------------------------------------------------------------
    # A. Bright Sunlit Granite Courtyard Paving (44m x 18m — NO black ground slab!)
    # ------------------------------------------------------------------
    b.add_box("sunlit_granite_paving", 0.0, 0.10, 0.0, 44.0, 0.20, 18.0, 0.16)
    for sz in (-8.9, 8.9):
        b.add_box("sunlit_carved_granite", 0.0, 0.22, sz, 44.4, 0.28, 0.48, 0.3)
    for sx in (-22.0, 22.0):
        b.add_box("sunlit_carved_granite", sx, 0.22, 0.0, 0.48, 0.28, 18.2, 0.3)
    # Bright inlaid ceremonial granite axial runner + terracotta border bands
    b.add_box("sunlit_carved_granite", 0.0, 0.23, 0.0, 9.2, 0.06, 17.2, 0.20)
    b.add_box("terracotta_brick", -4.85, 0.235, 0.0, 0.50, 0.07, 17.2, 0.3)
    b.add_box("terracotta_brick", 4.85, 0.235, 0.0, 0.50, 0.07, 17.2, 0.3)
    b.add_cylinder("gold_ornament", 0.0, 0.26, 0.0, 2.45, 2.45, 0.04, 24)
    b.add_cylinder("sunlit_carved_granite", 0.0, 0.28, 0.0, 2.02, 2.02, 0.04, 24)
    for sx in (-8.4, 8.4):
        b.add_box("sunlit_carved_granite", sx, 0.23, 0.0, 4.4, 0.06, 17.2, 0.22)

    # ------------------------------------------------------------------
    # B. Carved Stone Plinths & Tall Red-Lacquer Columns (4 Main Piers, 1:1 Scale)
    # ------------------------------------------------------------------
    pier_xs = [-11.5, -5.2, 5.2, 11.5]
    pier_heights = [9.8, 12.6, 12.6, 9.8]
    pier_radii = [0.56, 0.68, 0.68, 0.56]

    for px, ph, pr in zip(pier_xs, pier_heights, pier_radii):
        b.add_box("sunlit_granite_paving", px, 0.40, 0.0, 2.75, 0.44, 3.7, 0.28)
        b.add_box("sunlit_carved_granite", px, 1.12, 0.0, 2.32, 1.06, 3.2, 0.32)
        b.add_box("sunlit_granite_paving", px, 1.78, 0.0, 2.52, 0.30, 3.4, 0.28)
        for sz in (-1.32, 1.32):
            b.add_octagonal_prism("sunlit_carved_granite", px, 1.92, sz, 0.52, 0.42, 1.25, 0.28, 0.35)
            b.add_cylinder("gold_ornament", px, 3.17, sz, 0.28, 0.12, 0.24, 12)
        b.add_octagonal_prism("sunlit_carved_granite", px, 1.92, 0.0, pr * 1.48, pr * 1.48, 0.62, 0.30, 0.35)
        b.add_cylinder("gold_ornament", px, 2.54, 0.0, pr * 1.18, pr * 1.08, 0.26, 20)

        col_h = ph - 2.80
        b.add_cylinder("crimson_lacquer", px, 2.80, 0.0, pr, pr * 0.94, col_h, 24, 0.30)
        for fy in (0.35, 0.72, 0.96):
            by = 2.80 + col_h * fy
            b.add_cylinder("gold_ornament", px, by, 0.0, pr * 1.05, pr * 1.05, 0.18, 20)

        for sz in (-1.32, 1.32):
            b.add_cylinder("crimson_lacquer", px, 3.3, sz, pr * 0.32, pr * 0.28, ph - 5.3, 12)
            b.add_beam("gold_ornament", (px, ph - 2.2, sz), (px, ph - 1.5, 0.0), 0.22, 0.28)

        add_dougong_capital(px, ph, 0.0, scale=1.14 if abs(px) < 7.0 else 0.96)

    # ------------------------------------------------------------------
    # C. Horizontal Lintels, Ornate Fretwork Transoms & Hanging Imperial Lanterns
    # ------------------------------------------------------------------
    b.add_box("crimson_lacquer", 0.0, 9.85, 0.0, 10.6, 0.72, 0.88, 0.28)
    b.add_box("gold_ornament", 0.0, 9.45, 0.0, 10.6, 0.16, 0.96, 0.4)
    b.add_box("crimson_lacquer", 0.0, 12.15, 0.0, 10.8, 0.68, 0.92, 0.28)
    b.add_box("paifang_ornament", 0.0, 11.0, 0.0, 9.6, 1.60, 0.56, 0.32)

    for mx in (-3.6, -1.8, 0.0, 1.8, 3.6):
        b.add_box("gold_ornament", mx, 11.0, 0.0, 0.22, 1.65, 0.68, 0.5)
        add_dougong_capital(mx, 12.48, 0.0, scale=0.68)

    for lx_h in (-2.9, 0.0, 2.9):
        add_hanging_lantern(lx_h, 9.40, 0.0, scale=1.08 if lx_h == 0.0 else 0.92)

    for sgn in (-1.0, 1.0):
        px = sgn * 4.55
        b.add_beam("gold_ornament", (px, 8.1, 0.0), (px - sgn * 1.45, 9.55, 0.0), 0.34, 0.38)
        b.add_box("paifang_ornament", px - sgn * 0.55, 9.15, 0.0, 1.15, 0.62, 0.42, 0.5)

    for cx_bay in (-8.35, 8.35):
        b.add_box("crimson_lacquer", cx_bay, 7.65, 0.0, 6.4, 0.58, 0.74, 0.28)
        b.add_box("gold_ornament", cx_bay, 7.32, 0.0, 6.4, 0.14, 0.82, 0.4)
        b.add_box("crimson_lacquer", cx_bay, 9.45, 0.0, 6.5, 0.54, 0.78, 0.28)
        b.add_box("paifang_ornament", cx_bay, 8.55, 0.0, 5.7, 1.24, 0.48, 0.35)
        for mx in (cx_bay - 1.6, cx_bay, cx_bay + 1.6):
            b.add_box("gold_ornament", mx, 8.55, 0.0, 0.18, 1.28, 0.58, 0.5)
            add_dougong_capital(mx, 9.72, 0.0, scale=0.58)
        for sgn in (-1.0, 1.0):
            b.add_beam("gold_ornament", (cx_bay + sgn * 2.5, 6.35, 0.0), (cx_bay + sgn * 1.35, 7.45, 0.0), 0.26, 0.30)
        add_hanging_lantern(cx_bay, 7.25, 0.0, scale=0.88)

    # ------------------------------------------------------------------
    # D. Golden Upturned Multi-Tier Tiled Roofs
    # ------------------------------------------------------------------
    add_paifang_roof(0.0, 13.45, 0.0, half_x=7.30, half_z=3.10, ridge_h=2.05, eave_lift=0.78, segs_x=16, segs_z=7)

    b.add_box("crimson_lacquer", 0.0, 15.15, 0.0, 9.2, 1.15, 2.0, 0.3)
    b.add_box("paifang_ornament", 0.0, 15.15, 0.0, 8.4, 0.82, 2.12, 0.38)
    for mx in (-3.6, -1.8, 0.0, 1.8, 3.6):
        add_dougong_capital(mx, 15.55, 0.0, scale=0.62)

    add_paifang_roof(0.0, 16.25, 0.0, half_x=6.50, half_z=2.80, ridge_h=2.20, eave_lift=0.88, segs_x=16, segs_z=7)
    add_paifang_roof(-8.65, 10.65, 0.0, half_x=4.70, half_z=2.60, ridge_h=1.88, eave_lift=0.74, segs_x=12, segs_z=6)
    add_paifang_roof(8.65, 10.65, 0.0, half_x=4.70, half_z=2.60, ridge_h=1.88, eave_lift=0.74, segs_x=12, segs_z=6)

    # ------------------------------------------------------------------
    # E. Crisp Right-Side-Up LONGCHENG PLAZA Golden Calligraphy Plaque
    # ------------------------------------------------------------------
    for z_sign in (1.0, -1.0):
        sz = z_sign * 0.72
        b.add_box("gold_ornament", 0.0, 11.15, sz, 7.4, 1.72, 0.24, 0.4)
        b.add_box("crimson_lacquer", 0.0, 11.15, sz + z_sign * 0.04, 7.0, 1.48, 0.18, 0.4)
        for cx_c in (-3.6, 3.6):
            for cy_c in (10.38, 11.92):
                b.add_box("gold_ornament", cx_c, cy_c, sz + z_sign * 0.12, 0.38, 0.38, 0.16, 0.5)
        zf = sz + z_sign * 0.16
        if z_sign > 0:
            b.add_quad("longcheng_sign", (-3.42, 10.48, zf), (3.42, 10.48, zf), (3.42, 11.82, zf), (-3.42, 11.82, zf), stretch_uv=True)
        else:
            b.add_quad("longcheng_sign", (3.42, 10.48, zf), (-3.42, 10.48, zf), (-3.42, 11.82, zf), (3.42, 11.82, zf), stretch_uv=True)

    # ------------------------------------------------------------------
    # F. Flanking Enterable Security / Info Pavilions (Open 2.4m Doorways!)
    # ------------------------------------------------------------------
    add_enterable_pavilion(-17.4, 0.0, door_dir_x=1.0)
    add_enterable_pavilion(17.4, 0.0, door_dir_x=-1.0)

    # ------------------------------------------------------------------
    # G. Guardian Stone Lions, Bollards, Lantern Streetlamps & Jacarandas
    # ------------------------------------------------------------------
    for lx_s in (-3.85, 3.85):
        add_guardian_stone_lion(lx_s, 0.20, 3.8, facing_z=1.0)
        add_guardian_stone_lion(lx_s, 0.20, -3.8, facing_z=-1.0)

    bollard_xs = [-11.5, -5.2, 5.2, 11.5]
    for z_row in (-7.4, 7.4):
        for bx in bollard_xs:
            b.add_cylinder("sunlit_granite_paving", bx, 0.20, z_row, 0.26, 0.22, 0.18, 12)
            b.add_cylinder("sunlit_carved_granite", bx, 0.38, z_row, 0.19, 0.17, 0.72, 12)
            b.add_cylinder("gold_ornament", bx, 1.10, z_row, 0.20, 0.20, 0.08, 12)
            b.add_cylinder("sunlit_carved_granite", bx, 1.18, z_row, 0.18, 0.04, 0.18, 12)

    lamp_coords = [(-13.8, 7.2), (13.8, 7.2), (-13.8, -7.2), (13.8, -7.2)]
    for lx, lz in lamp_coords:
        b.add_octagonal_prism("sunlit_carved_granite", lx, 0.20, lz, 0.45, 0.45, 0.78, 0.28, 0.4)
        b.add_cylinder("dark_bronze_metal", lx, 0.98, lz, 0.16, 0.10, 4.4, 12)
        b.add_cylinder("gold_ornament", lx, 1.05, lz, 0.20, 0.18, 0.16, 12)
        b.add_cylinder("gold_ornament", lx, 5.02, lz, 0.15, 0.15, 0.14, 12)
        b.add_box("dark_bronze_metal", lx, 5.22, lz, 1.60, 0.12, 0.12, 0.5)
        for ox in (-0.70, 0.70):
            b.add_beam("gold_ornament", (lx, 4.62, lz), (lx + ox, 5.18, lz), 0.08, 0.08)
            b.add_cylinder("imperial_lantern", lx + ox, 4.72, lz, 0.20, 0.24, 0.44, 10)
            b.add_cylinder("crimson_lacquer", lx + ox, 5.16, lz, 0.30, 0.05, 0.22, 10)
            b.add_cylinder("gold_ornament", lx + ox, 5.38, lz, 0.06, 0.02, 0.12, 10)

    # Blooming Harare Jacarandas flanking outer courtyard corners
    for px_t in (-20.2, 20.2):
        for pz_t in (-6.8, 6.8):
            b.add_octagonal_prism("sunlit_carved_granite", px_t, 0.20, pz_t, 1.35, 1.35, 0.65, 0.28, 0.35)
            add_blooming_jacaranda(px_t, 0.80, pz_t, scale=0.85)

    return b.export_glb(LONGCHENG_GLB, "LongchengPlazaArch", mat_lib)


def main():
    os.makedirs(OUT_DIR, exist_ok=True)
    print("Generating shared Harare PBR material library...")
    mat_lib = make_material_library(size=512)

    print("Building 1:1 Reference-Locked National Sports Stadium Bowl + Walkable Interiors...")
    s_tris, s_bytes, s_tex = build_national_sports_stadium(mat_lib)
    print(f"  -> {STADIUM_GLB}: {s_tris:,} tris, {s_bytes:,} bytes, {s_tex} PBR textures")

    print("Building 1:1 Reference-Locked Longcheng Plaza Arch + Enterable Pavilions...")
    l_tris, l_bytes, l_tex = build_longcheng_plaza_arch(mat_lib)
    print(f"  -> {LONGCHENG_GLB}: {l_tris:,} tris, {l_bytes:,} bytes, {l_tex} PBR textures")


if __name__ == "__main__":
    main()
