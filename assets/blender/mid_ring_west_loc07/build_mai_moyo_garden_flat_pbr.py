"""
LOC-07: Mai Moyo's Garden Flat Interior & Red-Brick Harare Cottage (v2 Photoreal)
Exports: assets/models/mid_ring_west_loc07/mai_moyo_garden_flat.glb (<= 2.4 MB)
Preview: 02_mai_moyo_interior.png (1280x720 Cycles AgX, 48 samples denoised)

Real-Reference Harare Interior & Walkability Upgrades (v2):
  - ZERO outdoor pavers indoors! Warm glossy 512px Rhodesian Teak 45-deg herringbone parquet
    in lounge/entry/dining + warm glazed cream ceramic floor tiles in kitchen with brass strip.
  - Seamless warm cream plastered interior walls (zero black corner gaps), exposed Harare red
    face-brick accent wall around West lounge window, Mukwa hardwood skirting boards, stepped
    white ceiling crown molding (cornice), and interior timber window sills/architraves.
  - Sculpted sage/emerald woven linen 3-seater sofa & armchair with Mukwa tapered legs, plump
    individually beveled seat/backrest cushions, rolled armrests, and ochre/terracotta pillows.
  - Patterned woven Zimbabwean geometric area rug (exact 0..1 planar UVs + woven fringe).
  - Detailed Mukwa coffee table (slatted shelf, rounded ceramic teapot w/ spout & handle, mugs
    on saucers, serving tray, Harare Herald newspaper) + Mukwa TV credenza (cubbies, books,
    cabinet doors w/ brass pulls, DSTV decoder, slim TV, potted indoor plant).
  - Fitted kitchen: Shaker-panel wood cabinets w/ brushed stainless handles, Zimbabwean Nero
    granite counters, breakfast bar w/ 2 stools, glazed running-bond ceramic splashback,
    recessed stainless steel sink cavity & curved gooseneck chrome tap, stove, 2-door fridge.
  - Hero 5kVA Sunsynk/Deye Hybrid Solar Inverter (cooling fins, status LEDs, crisp backlit LCD)
    + rack-mounted 5.12kWh LiFePO4 battery bank + white PVC trunking + AC/DC DB breaker box.
  - Classic Harare steel-framed casement windows w/ burglar bars, crystal-clear glass (Alpha=0.08),
    brass curtain rails, and pleated translucent sheer curtains.
  - Preserves exact 1.70m wide open walkable doorway (X in [-0.85, +0.85], Y = -3.4) for solo
    and 2-player co-op Godot physics walkthrough!
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loc07_pbr_lib as lib


def _add_pleated_curtain_panel(bm, x_center, y_wall, z_top, width, height, axis="X", inward_sign=-1.0, pleats=7):
    """Builds a softly undulating multi-pleat sheer curtain drape."""
    segs_x = pleats * 3
    segs_z = 5
    grid = []
    for iz in range(segs_z + 1):
        vz = iz / float(segs_z)
        z = z_top - vz * height
        # Gentle bottom flare
        flare = 1.0 + 0.06 * vz
        row = []
        for ix in range(segs_x + 1):
            ux = ix / float(segs_x)
            along = (ux - 0.5) * width * flare
            wave = math.sin(ux * pleats * math.tau) * (0.032 + 0.014 * vz)
            off = inward_sign * (0.055 + wave)
            if axis == "X":
                pt = (x_center + along, y_wall + off, z)
            else:
                pt = (y_wall + off, x_center + along, z)
            row.append(bm.verts.new(pt))
        grid.append(row)

    for iz in range(segs_z):
        for ix in range(segs_x):
            v00 = grid[iz][ix]
            v10 = grid[iz][ix + 1]
            v11 = grid[iz + 1][ix + 1]
            v01 = grid[iz + 1][ix]
            bm.faces.new((v00, v10, v11, v01))


def build_mai_moyo_garden_flat():
    col = lib.reset_scene()

    # Core Photoreal Harare Interior & Exterior PBR Materials
    mat_brick = lib.make_repo_pbr_material(
        "moyo_red_brick", "facades/brick_terracotta", tint=(0.90, 0.78, 0.72), normal_strength=0.92
    )
    mat_terracotta_roof = lib.make_terracotta_tile_pbr("moyo_terracotta_tiles", seed=29)
    mat_ridge_clay = lib.make_pbr_solid("moyo_ridge_clay", (0.36, 0.12, 0.06), roughness=0.66)
    mat_galv = lib.make_pbr_solid("moyo_galv_gutter", (0.58, 0.61, 0.64), roughness=0.34, metallic=0.84)

    # Interior Flooring: Rhodesian Teak Herringbone Parquet + Glazed Ceramic Kitchen Tiles!
    mat_parquet = lib.make_rhodesian_teak_parquet_pbr("moyo_rhodesian_teak_parquet", seed=31)
    mat_kitchen_tile = lib.make_ceramic_kitchen_tile_pbr(
        "moyo_kitchen_ceramic_tile", tiles_per_side=4, base_rgb=(0.88, 0.83, 0.74), base_rough=0.20, seed=41
    )
    mat_veranda_tile = lib.make_ceramic_kitchen_tile_pbr(
        "moyo_veranda_terracotta_tile",
        tiles_per_side=4,
        base_rgb=(0.64, 0.36, 0.24),
        grout_rgb=(0.36, 0.31, 0.27),
        base_rough=0.58,
        seed=49,
    )
    mat_backsplash = lib.make_backsplash_tile_pbr("moyo_kitchen_backsplash", seed=47)

    # Interior Walls, Plaster, Trim, Wood & Counters
    mat_plaster = lib.make_repo_pbr_material(
        "moyo_warm_cream_plaster",
        "facades/modern_concrete",
        tint=(0.98, 0.94, 0.86),
        rough_mult=1.18,
        normal_strength=0.16,
        max_dim=256,
    )
    mat_ceiling = lib.make_pbr_solid("moyo_ceiling_cornice_white", (0.95, 0.94, 0.91), roughness=0.82)
    mat_mukwa = lib.make_mukwa_wood_pbr("moyo_mukwa_hardwood", base_rgb=(0.24, 0.115, 0.052), roughness=0.34, seed=67)
    mat_cabinet_wood = lib.make_mukwa_wood_pbr("moyo_kitchen_oak", base_rgb=(0.46, 0.28, 0.14), roughness=0.38, seed=73)
    mat_granite = lib.make_granite_pbr("moyo_zimbabwe_nero_granite", seed=71)

    # Upholstery, Woven Rug & Sheer Curtains
    mat_sofa_fab = lib.make_fabric_pbr("moyo_sofa_sage_linen", (0.14, 0.30, 0.22), roughness=0.88, seed=61)
    mat_pillow_ochre = lib.make_fabric_pbr("moyo_pillow_ochre", (0.82, 0.54, 0.16), roughness=0.86, seed=63)
    mat_pillow_terra = lib.make_fabric_pbr("moyo_pillow_terracotta", (0.58, 0.18, 0.12), roughness=0.86, seed=65)
    mat_rug = lib.make_zimbabwean_rug_pbr("moyo_zimbabwean_rug", seed=53)
    mat_rug_fringe = lib.make_pbr_solid("moyo_rug_fringe_cream", (0.86, 0.80, 0.68), roughness=0.92)
    mat_sheer = lib.make_sheer_curtain_material("moyo_sheer_curtains", tint=(0.97, 0.95, 0.90), alpha=0.50)

    # Metals, Appliances, Ceramics, Glass & Plants
    mat_casement_bronze = lib.make_pbr_solid("moyo_casement_steel", (0.12, 0.11, 0.10), roughness=0.36, metallic=0.80)
    mat_casement_white = lib.make_pbr_solid("moyo_casement_sash_white", (0.92, 0.91, 0.88), roughness=0.38, metallic=0.18)
    mat_chrome = lib.make_pbr_solid("moyo_chrome_steel", (0.82, 0.84, 0.86), roughness=0.15, metallic=0.94)
    mat_brass = lib.make_pbr_solid("moyo_brushed_brass", (0.78, 0.58, 0.22), roughness=0.24, metallic=0.90)
    mat_appliance = lib.make_pbr_solid("moyo_white_enamel", (0.93, 0.94, 0.95), roughness=0.20, metallic=0.06)
    mat_oven_glass = lib.make_pbr_solid("moyo_oven_dark_glass", (0.04, 0.04, 0.05), roughness=0.08, metallic=0.15)
    mat_tv_bezel = lib.make_pbr_solid("moyo_tv_charcoal", (0.05, 0.05, 0.06), roughness=0.28, metallic=0.35)
    mat_tv_screen = lib.make_pbr_solid("moyo_tv_screen", (0.025, 0.032, 0.045), roughness=0.06, metallic=0.10)
    mat_ceramic_cream = lib.make_pbr_solid("moyo_ceramic_tea", (0.94, 0.90, 0.82), roughness=0.14)
    mat_ceramic_terra = lib.make_pbr_solid("moyo_pot_terracotta", (0.58, 0.24, 0.13), roughness=0.68)
    mat_orange_fruit = lib.make_pbr_solid("moyo_kitchen_oranges", (0.90, 0.42, 0.06), roughness=0.42)
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.86, 0.94, 0.97), alpha=0.08)

    # Solar Inverter, LiFePO4 Battery, Electrical Trunking & Breaker Box
    mat_inv_white = lib.make_pbr_solid("moyo_sunsynk_chassis", (0.91, 0.92, 0.93), roughness=0.28, metallic=0.22)
    mat_inv_heatsink = lib.make_pbr_solid("moyo_sunsynk_fins", (0.20, 0.22, 0.24), roughness=0.40, metallic=0.78)
    mat_battery_rack = lib.make_pbr_solid("moyo_lifepo4_cabinet", (0.12, 0.16, 0.22), roughness=0.36, metallic=0.58)
    mat_db_box = lib.make_pbr_solid("moyo_db_breaker_grey", (0.74, 0.76, 0.78), roughness=0.42, metallic=0.15)
    mat_pvc_trunk = lib.make_pbr_solid("moyo_pvc_conduit", (0.94, 0.94, 0.92), roughness=0.36)
    mat_cable_red = lib.make_pbr_solid("moyo_dc_red", (0.78, 0.10, 0.08), roughness=0.44)
    mat_cable_blk = lib.make_pbr_solid("moyo_dc_black", (0.06, 0.06, 0.07), roughness=0.46)
    mat_led_green = lib.make_pbr_solid("moyo_led_green", (0.14, 0.95, 0.36), roughness=0.15, emission=(0.14, 0.96, 0.38), emission_strength=4.0)
    mat_led_blue = lib.make_pbr_solid("moyo_led_blue", (0.16, 0.68, 1.0), roughness=0.15, emission=(0.18, 0.72, 1.0), emission_strength=3.6)
    mat_iso_yellow = lib.make_pbr_solid("moyo_isolator_yellow", (0.94, 0.78, 0.08), roughness=0.38)
    mat_em_lamp = lib.make_pbr_solid(
        "moyo_emergency_led", (0.96, 0.98, 1.0), roughness=0.18, emission=(0.88, 0.96, 1.0), emission_strength=3.2
    )
    mat_warm_shade = lib.make_pbr_solid(
        "moyo_lamp_shade", (0.98, 0.90, 0.72), roughness=0.58, emission=(1.0, 0.84, 0.54), emission_strength=2.2
    )

    # Books, Art, Newspaper, Inverter LCD & Foliage
    mat_book_a = lib.make_pbr_solid("moyo_book_crimson", (0.52, 0.12, 0.10), roughness=0.65)
    mat_book_b = lib.make_pbr_solid("moyo_book_navy", (0.10, 0.18, 0.36), roughness=0.65)
    mat_book_c = lib.make_pbr_solid("moyo_book_ochre", (0.74, 0.54, 0.16), roughness=0.65)
    mat_news = lib.make_newspaper_material("moyo_harare_newspaper")
    mat_inverter_lcd = lib.make_sunsynk_inverter_lcd_pbr("moyo_sunsynk_lcd")
    mat_art_jac = lib.make_framed_art_material("moyo_art_jacaranda", style="jacaranda")
    mat_art_gz = lib.make_framed_art_material("moyo_art_great_zimbabwe", style="great_zimbabwe")
    mat_art_fam = lib.make_framed_art_material("moyo_art_family", style="family")
    mat_flat_plaque = lib.make_sign_material(
        "moyo_cottage_plaque",
        ["FLAT 2A", "MAI MOYO"],
        bg_rgb=(0.16, 0.12, 0.08),
        fg_rgb=(0.96, 0.84, 0.42),
        accent_rgb=(0.82, 0.66, 0.24),
        width=256,
        height=128,
        emit_from_albedo=0.10,
    )
    mat_boug = lib.make_leaf_card_material(
        "moyo_bougainvillea", base_rgb=(0.74, 0.10, 0.40), tip_rgb=(0.94, 0.24, 0.56), seed=51, style="blossom"
    )
    mat_fern = lib.make_leaf_card_material(
        "moyo_garden_ferns", base_rgb=(0.14, 0.38, 0.16), tip_rgb=(0.30, 0.56, 0.24), seed=57, style="bipinnate"
    )

    # -------------------------------------------------------------------------
    # 1. Floor Slabs: Rhodesian Teak Herringbone Parquet (Lounge) + Ceramic Tile (Kitchen) + Veranda
    # -------------------------------------------------------------------------
    bm_ver = bmesh.new()
    lib.add_box(bm_ver, (0.0, -4.65, 0.025), (11.6, 2.55, 0.05))
    lib.add_box(bm_ver, (0.0, -6.08, 0.015), (3.2, 0.42, 0.03))
    lib.finalize_bmesh(bm_ver, "MaiMoyo_Veranda_Floor", mat_veranda_tile, col, uv_scale=0.55)

    # Interior Lounge + Dining + Entry: Glossy Rhodesian Teak Herringbone Parquet (Z top = 0.08m)
    bm_parq = bmesh.new()
    lib.add_box(bm_parq, (-1.875, 0.35, 0.04), (7.15, 7.6, 0.08))  # West lounge & center X in [-5.45, 1.70]
    lib.add_box(bm_parq, (3.575, -1.45, 0.04), (3.75, 4.0, 0.08))  # SE dining & entry X in [1.70, 5.45], Y in [-3.45, 0.55]
    lib.finalize_bmesh(bm_parq, "MaiMoyo_RhodesianTeak_Parquet_Floor", mat_parquet, col, uv_scale=0.38)

    # Open-Plan Kitchen Floor: Warm Glazed Cream Ceramic Tiles (X in [1.70, 5.45], Y in [0.55, 4.15])
    bm_ktile = bmesh.new()
    lib.add_box(bm_ktile, (3.575, 2.35, 0.0405), (3.75, 3.60, 0.08))
    lib.finalize_bmesh(bm_ktile, "MaiMoyo_Kitchen_Ceramic_Floor", mat_kitchen_tile, col, uv_scale=0.55)

    # Brass threshold transition strip between Teak Parquet and Kitchen Ceramic Tiles
    bm_brass = bmesh.new()
    lib.add_box(bm_brass, (1.70, 2.35, 0.083), (0.045, 3.58, 0.008))
    lib.add_box(bm_brass, (3.575, 0.55, 0.083), (3.72, 0.045, 0.008))
    lib.add_box(bm_brass, (0.0, -3.40, 0.083), (1.70, 0.06, 0.008))  # Front doorway brass threshold

    # -------------------------------------------------------------------------
    # 2. Red-Brick Exterior Shell + Exposed West Accent Brick Wall (exact 1.70m open doorway!)
    # -------------------------------------------------------------------------
    bm_brick = bmesh.new()
    # South front wall (wide open doorway X in [-0.85, +0.85], Z in [0.08, 2.43])
    lib.add_box(bm_brick, (-4.8, -3.4, 1.64), (1.6, 0.26, 3.22))
    lib.add_box(bm_brick, (-1.425, -3.4, 1.64), (1.15, 0.26, 3.22))
    lib.add_box(bm_brick, (-3.0, -3.4, 0.52), (2.0, 0.26, 0.98))
    lib.add_box(bm_brick, (-3.0, -3.4, 2.80), (2.0, 0.26, 0.90))
    lib.add_box(bm_brick, (0.0, -3.4, 2.84), (1.72, 0.26, 0.82))
    lib.add_box(bm_brick, (1.425, -3.4, 1.64), (1.15, 0.26, 3.22))
    lib.add_box(bm_brick, (4.8, -3.4, 1.64), (1.6, 0.26, 3.22))
    lib.add_box(bm_brick, (3.0, -3.4, 0.54), (2.0, 0.26, 1.02))
    lib.add_box(bm_brick, (3.0, -3.4, 2.80), (2.0, 0.26, 0.90))

    # North rear wall (rear garden casement window at X in [-1.2, +1.2], Z in [1.10, 2.35])
    lib.add_box(bm_brick, (-3.4, 4.1, 1.64), (4.4, 0.26, 3.22))
    lib.add_box(bm_brick, (3.4, 4.1, 1.64), (4.4, 0.26, 3.22))
    lib.add_box(bm_brick, (0.0, 4.1, 0.56), (2.4, 0.26, 1.08))
    lib.add_box(bm_brick, (0.0, 4.1, 2.80), (2.4, 0.26, 0.90))

    # West wall (exposed Harare red face-brick accent wall visible behind the lounge sofa & around window!)
    lib.add_box(bm_brick, (-5.5, -2.0, 1.64), (0.26, 2.8, 3.22))
    lib.add_box(bm_brick, (-5.5, 2.65, 1.64), (0.26, 2.9, 3.22))
    lib.add_box(bm_brick, (-5.5, 0.3, 0.54), (0.26, 1.8, 1.02))
    lib.add_box(bm_brick, (-5.5, 0.3, 2.80), (0.26, 1.8, 0.90))
    # Proud red face-brick feature chimney-breast / accent panel framing the West sofa bay (Y in [-0.95, 1.75])
    lib.add_box(bm_brick, (-5.35, -0.78, 1.64), (0.08, 0.38, 3.10))
    lib.add_box(bm_brick, (-5.35, 1.48, 1.64), (0.08, 0.58, 3.10))
    lib.add_box(bm_brick, (-5.35, 0.3, 0.54), (0.08, 1.84, 1.02))
    lib.add_box(bm_brick, (-5.35, 0.3, 2.78), (0.08, 1.84, 0.86))

    # East wall
    lib.add_box(bm_brick, (5.5, 0.35, 1.64), (0.26, 7.6, 3.22))

    # Front veranda brick piers, dwarf walls & garden flowerbeds (center X in [-1.85, +1.85] WIDE OPEN!)
    for px in (-5.45, -1.95, 1.95, 5.45):
        lib.add_box(bm_brick, (px, -5.65, 1.56), (0.38, 0.38, 3.08))
    lib.add_box(bm_brick, (-3.70, -5.65, 0.42), (3.15, 0.24, 0.78))
    lib.add_box(bm_brick, (3.70, -5.65, 0.42), (3.15, 0.24, 0.78))
    lib.add_box(bm_brick, (-3.70, -6.18, 0.24), (3.4, 0.72, 0.44))
    lib.add_box(bm_brick, (3.70, -6.18, 0.24), (3.4, 0.72, 0.44))
    lib.finalize_bmesh(bm_brick, "MaiMoyo_RedBrick_Walls", mat_brick, col, uv_scale=0.52, bevel_width=0.01)

    # -------------------------------------------------------------------------
    # 3. Seamless Warm Cream Plastered Interior Walls, Crown Molding & Skirting Boards!
    # -------------------------------------------------------------------------
    bm_pl = bmesh.new()
    # Continuous North interior plaster wall (ZERO black vertical seams — clean coplanar overlap!)
    lib.add_box(bm_pl, (-3.32, 3.94, 1.62), (4.26, 0.08, 3.12))  # X in [-5.45, -1.19]
    lib.add_box(bm_pl, (3.32, 3.94, 1.62), (4.26, 0.08, 3.12))   # X in [1.19, 5.45]
    lib.add_box(bm_pl, (0.0, 3.94, 0.58), (2.42, 0.08, 1.04))    # Below rear window Z in [0.06, 1.10]
    lib.add_box(bm_pl, (0.0, 3.94, 2.77), (2.42, 0.08, 0.84))    # Above rear window Z in [2.35, 3.19]
    # Clean plaster reveals inside North rear window recess
    lib.add_box(bm_pl, (-1.18, 4.02, 1.725), (0.05, 0.24, 1.28))
    lib.add_box(bm_pl, (1.18, 4.02, 1.725), (0.05, 0.24, 1.28))
    lib.add_box(bm_pl, (0.0, 4.02, 2.34), (2.40, 0.24, 0.05))

    # East wall plaster + South interior plaster (leaving open doorway X in [-0.85, +0.85] & front windows)
    lib.add_box(bm_pl, (5.34, 0.35, 1.62), (0.08, 7.30, 3.12))
    # West wall plaster flanking the exposed red-brick accent feature (South & North ends)
    lib.add_box(bm_pl, (-5.34, -2.18, 1.62), (0.08, 2.48, 3.12))
    lib.add_box(bm_pl, (-5.34, 2.86, 1.62), (0.08, 2.26, 3.12))
    # South interior wall plaster lining
    lib.add_box(bm_pl, (-4.75, -3.24, 1.62), (1.42, 0.08, 3.12))
    lib.add_box(bm_pl, (-1.42, -3.24, 1.62), (1.14, 0.08, 3.12))
    lib.add_box(bm_pl, (-3.0, -3.24, 0.54), (2.06, 0.08, 0.98))
    lib.add_box(bm_pl, (-3.0, -3.24, 2.78), (2.06, 0.08, 0.84))
    lib.add_box(bm_pl, (0.0, -3.24, 2.82), (1.74, 0.08, 0.78))
    lib.add_box(bm_pl, (1.42, -3.24, 1.62), (1.14, 0.08, 3.12))
    lib.add_box(bm_pl, (4.75, -3.24, 1.62), (1.42, 0.08, 3.12))
    lib.add_box(bm_pl, (3.0, -3.24, 0.54), (2.06, 0.08, 1.00))
    lib.add_box(bm_pl, (3.0, -3.24, 2.78), (2.06, 0.08, 0.84))

    # Breakfast-bar peninsula wing wall at X = 1.65, Y in [1.35, 3.92]
    lib.add_box(bm_pl, (1.65, 2.64, 0.59), (0.20, 2.58, 1.02))
    lib.finalize_bmesh(bm_pl, "MaiMoyo_Interior_Plaster", mat_plaster, col, uv_scale=0.45)

    # Glazed ceramic running-bond kitchen tiled splashback (North & East kitchen walls Z in [0.95, 1.82])
    bm_spl = bmesh.new()
    lib.add_box(bm_spl, (3.55, 3.89, 1.38), (3.58, 0.025, 0.88))
    lib.add_box(bm_spl, (5.29, 2.25, 1.38), (0.025, 3.25, 0.88))
    lib.finalize_bmesh(bm_spl, "MaiMoyo_Kitchen_Backsplash", mat_backsplash, col, uv_scale=1.15)

    # Ceiling + Stepped White Crown Molding (Cornice) around entire room perimeter!
    bm_ceil = bmesh.new()
    lib.add_box(bm_ceil, (0.0, 0.35, 3.18), (11.1, 7.45, 0.08))
    lib.add_box(bm_ceil, (0.0, -4.65, 3.08), (11.5, 2.45, 0.08))
    # Two-stepped crown cornice along North, South, West, East ceiling edges
    for step_w, step_h, step_z in ((0.09, 0.06, 3.12), (0.055, 0.055, 3.07)):
        lib.add_box(bm_ceil, (0.0, 3.90 - step_w * 0.5, step_z), (10.76, step_w, step_h))
        lib.add_box(bm_ceil, (0.0, -3.20 + step_w * 0.5, step_z), (10.76, step_w, step_h))
        lib.add_box(bm_ceil, (-5.30 + step_w * 0.5, 0.35, step_z), (step_w, 7.15, step_h))
        lib.add_box(bm_ceil, (5.30 - step_w * 0.5, 0.35, step_z), (step_w, 7.15, step_h))
    lib.finalize_bmesh(bm_ceil, "MaiMoyo_Ceiling_CrownMolding", mat_ceiling, col)

    # -------------------------------------------------------------------------
    # 4. Ribbed Spanish Terracotta Tiled Pitched Roof + Ridge Caps + Rain Gutters
    # -------------------------------------------------------------------------
    bm_roof = bmesh.new()
    bm_ridge = bmesh.new()
    lib.add_pitched_roof_hip_uv(
        bm_roof, 0.0, -0.75, 3.16, 11.4, 10.2, 2.25, overhang=0.58, uv_scale=0.55, ridge_bm=bm_ridge
    )
    lib.finalize_bmesh(bm_roof, "MaiMoyo_Terracotta_Roof", mat_terracotta_roof, col, preserve_uvs=True)
    lib.finalize_bmesh(bm_ridge, "MaiMoyo_Roof_Ridge_Caps", mat_ridge_clay, col, smooth=True)

    bm_gut = bmesh.new()
    lib.add_cylinder(bm_gut, (0.0, -6.46, 3.10), 0.065, 12.6, segments=10, rot_euler=(0.0, math.pi * 0.5, 0.0))
    lib.add_cylinder(bm_gut, (0.0, 4.96, 3.10), 0.065, 12.6, segments=10, rot_euler=(0.0, math.pi * 0.5, 0.0))
    for dx in (-5.65, 5.65):
        lib.add_cylinder(bm_gut, (dx, -5.65, 1.56), 0.042, 3.05, segments=8)
    lib.finalize_bmesh(bm_gut, "MaiMoyo_Roof_Gutters", mat_galv, col, smooth=True)

    # -------------------------------------------------------------------------
    # 5. Harare Steel-Framed Casement Windows, Burglar Bars, Glass & Sheer Curtains
    # -------------------------------------------------------------------------
    bm_iron = bmesh.new()
    bm_sash = bmesh.new()
    bm_glass = bmesh.new()

    for wx, wy, ww in ((-3.0, -3.4, 2.0), (3.0, -3.4, 2.0), (0.0, 4.1, 2.4)):
        # Outer dark bronze steel perimeter frame
        lib.add_box(bm_iron, (wx - ww * 0.5, wy, 1.72), (0.055, 0.10, 1.32))
        lib.add_box(bm_iron, (wx + ww * 0.5, wy, 1.72), (0.055, 0.10, 1.32))
        lib.add_box(bm_iron, (wx, wy, 1.08), (ww + 0.04, 0.10, 0.05))
        lib.add_box(bm_iron, (wx, wy, 2.35), (ww + 0.04, 0.10, 0.05))
        # Classic Harare white steel cottage-pane casement mullions
        for dx in (-ww * 0.17, ww * 0.17):
            lib.add_box(bm_sash, (wx + dx, wy, 1.72), (0.036, 0.065, 1.24))
        for dz in (1.50, 1.94):
            lib.add_box(bm_sash, (wx, wy, dz), (ww - 0.04, 0.065, 0.032))
        # Exterior horizontal steel burglar bars
        by_off = wy - 0.12 if wy < 0 else wy + 0.12
        for bz in (1.29, 1.72, 2.14):
            lib.add_cylinder(bm_iron, (wx, by_off, bz), 0.011, ww - 0.04, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0))
        lib.add_box(bm_glass, (wx, wy, 1.72), (ww - 0.06, 0.018, 1.24))

    # West lounge casement window (X = -5.5, Y = 0.3)
    lib.add_box(bm_iron, (-5.5, -0.6, 1.70), (0.10, 0.055, 1.32))
    lib.add_box(bm_iron, (-5.5, 1.2, 1.70), (0.10, 0.055, 1.32))
    lib.add_box(bm_iron, (-5.5, 0.3, 1.06), (0.10, 1.84, 0.05))
    lib.add_box(bm_iron, (-5.5, 0.3, 2.34), (0.10, 1.84, 0.05))
    for dy in (-0.3, 0.3):
        lib.add_box(bm_sash, (-5.5, 0.3 + dy, 1.70), (0.065, 0.036, 1.24))
    for dz in (1.48, 1.92):
        lib.add_box(bm_sash, (-5.5, 0.3, dz), (0.065, 1.76, 0.032))
    for bz in (1.28, 1.70, 2.12):
        lib.add_cylinder(bm_iron, (-5.62, 0.3, bz), 0.011, 1.74, segments=6, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    lib.add_box(bm_glass, (-5.5, 0.3, 1.70), (0.018, 1.74, 1.24))

    # Veranda wrought-iron security grille panels on left & right bays ONLY (center wide open!)
    for side in (-1.0, 1.0):
        cx = side * 3.70
        for b_i in range(9):
            bx = cx - 1.4 + b_i * 0.35
            lib.add_cylinder(bm_iron, (bx, -5.65, 1.92), 0.014, 2.18, segments=6)
        for hz in (0.85, 1.92, 2.98):
            lib.add_box(bm_iron, (cx, -5.65, hz), (3.12, 0.035, 0.035))
    lib.add_box(bm_iron, (1.35, -3.56, 1.65), (0.34, 0.16, 0.44))
    lib.finalize_bmesh(bm_iron, "MaiMoyo_BurglarBars_Grille", mat_casement_bronze, col)
    lib.finalize_bmesh(bm_sash, "MaiMoyo_Casement_Sashes", mat_casement_white, col)
    lib.finalize_bmesh(bm_glass, "MaiMoyo_Window_Glass", mat_glass, col)

    # Brass Curtain Rods + Pleated Translucent Sheer Curtains on North & West Windows!
    # North rear window curtain rod (X in [-1.62, +1.62], Y = 3.84, Z = 2.50)
    lib.add_cylinder(bm_brass, (0.0, 3.84, 2.50), 0.014, 3.30, segments=10, rot_euler=(0.0, math.pi * 0.5, 0.0))
    for fx in (-1.66, 1.66):
        lib.add_uv_sphere(bm_brass, (fx, 3.84, 2.50), scale_xyz=(0.032, 0.032, 0.032), u_segs=8, v_segs=6)
        lib.add_box(bm_brass, (fx * 0.92, 3.88, 2.50), (0.025, 0.09, 0.025))
    # West lounge window curtain rod (Y in [-0.92, +1.52], X = -5.24, Z = 2.48)
    lib.add_cylinder(bm_brass, (-5.24, 0.30, 2.48), 0.014, 2.52, segments=10, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    for fy in (-0.96, 1.56):
        lib.add_uv_sphere(bm_brass, (-5.24, fy, 2.48), scale_xyz=(0.032, 0.032, 0.032), u_segs=8, v_segs=6)

    bm_curt = bmesh.new()
    # North window left & right draped sheer curtain panels (leaving center garden view airy & clear!)
    _add_pleated_curtain_panel(bm_curt, -1.20, 3.88, 2.48, width=0.82, height=2.24, axis="X", inward_sign=-1.0, pleats=6)
    _add_pleated_curtain_panel(bm_curt, 1.20, 3.88, 2.48, width=0.82, height=2.24, axis="X", inward_sign=-1.0, pleats=6)
    # West window draped sheer curtain panels
    _add_pleated_curtain_panel(bm_curt, -0.62, -5.28, 2.46, width=0.62, height=1.75, axis="Y", inward_sign=1.0, pleats=5)
    _add_pleated_curtain_panel(bm_curt, 1.22, -5.28, 2.46, width=0.62, height=1.75, axis="Y", inward_sign=1.0, pleats=5)
    lib.finalize_bmesh(bm_curt, "MaiMoyo_Sheer_Curtains", mat_sheer, col, smooth=True)

    # -------------------------------------------------------------------------
    # 6. Mukwa Skirting Boards, Window Sills, Door Frame, Coffee Table, TV Credenza & Dining
    # -------------------------------------------------------------------------
    bm_wood = bmesh.new()
    # Mukwa hardwood skirting boards around every interior wall base (Z = 0.08..0.19)
    lib.add_box(bm_wood, (-1.85, 3.89, 0.135), (7.15, 0.028, 0.11))  # North lounge wall
    lib.add_box(bm_wood, (3.55, 3.89, 0.135), (3.58, 0.028, 0.11))   # North kitchen wall
    lib.add_box(bm_wood, (-5.30, 0.35, 0.135), (0.028, 7.10, 0.11))  # West wall
    lib.add_box(bm_wood, (5.30, -1.35, 0.135), (0.028, 3.80, 0.11))  # East dining wall
    lib.add_box(bm_wood, (-3.12, -3.19, 0.135), (4.42, 0.028, 0.11)) # South-West wall (stops at door!)
    lib.add_box(bm_wood, (3.12, -3.19, 0.135), (4.42, 0.028, 0.11))  # South-East wall
    # Peninsula base skirting
    lib.add_box(bm_wood, (1.54, 2.64, 0.135), (0.025, 2.60, 0.11))
    lib.add_box(bm_wood, (1.65, 1.34, 0.135), (0.24, 0.025, 0.11))

    # Interior Mukwa window sills & lower aprons
    lib.add_box(bm_wood, (0.0, 3.92, 1.07), (2.52, 0.24, 0.045))     # North rear window sill
    lib.add_box(bm_wood, (-5.32, 0.30, 1.05), (0.24, 1.92, 0.045))   # West window sill
    lib.add_box(bm_wood, (-3.0, -3.26, 1.04), (2.12, 0.22, 0.045))   # SW window sill
    lib.add_box(bm_wood, (3.0, -3.26, 1.04), (2.12, 0.22, 0.045))    # SE window sill

    # Open Timber Front Door Frame + Swung-Open Paneled Door Leaf (walkway X in [-0.85, +0.85] CLEAR!)
    lib.add_box(bm_wood, (-0.85, -3.4, 1.26), (0.09, 0.28, 2.38))
    lib.add_box(bm_wood, (0.85, -3.4, 1.26), (0.09, 0.28, 2.38))
    lib.add_box(bm_wood, (0.0, -3.4, 2.42), (1.78, 0.28, 0.09))
    lib.add_box(bm_wood, (-1.05, -2.55, 1.24), (0.06, 1.05, 2.28), rot_euler=(0.0, 0.0, -0.22))

    # Detailed Mukwa Coffee Table at (-2.65, 0.55) w/ beveled top, apron, tapered legs & slatted magazine shelf
    lib.add_box(bm_wood, (-2.65, 0.55, 0.50), (1.28, 0.72, 0.048))
    lib.add_box(bm_wood, (-2.65, 0.55, 0.445), (1.14, 0.60, 0.065))
    for lx in (-0.54, 0.54):
        for ly in (-0.28, 0.28):
            lib.add_cone(bm_wood, (-2.65 + lx, 0.55 + ly, 0.275), 0.024, 0.036, 0.39, segments=8)
    for sy in (-0.20, -0.07, 0.07, 0.20):
        lib.add_box(bm_wood, (-2.65, 0.55 + sy, 0.22), (1.06, 0.065, 0.022))
    # Wooden serving tray on coffee table
    lib.add_box(bm_wood, (-2.78, 0.58, 0.535), (0.50, 0.34, 0.018))
    lib.add_box(bm_wood, (-2.78, 0.74, 0.555), (0.50, 0.02, 0.035))
    lib.add_box(bm_wood, (-2.78, 0.42, 0.555), (0.50, 0.02, 0.035))

    # Detailed Mukwa Media TV Credenza at (-2.70, 3.55) w/ tapered legs, open cubby shelves & side doors!
    # Top, bottom deck, side walls, inner cubby dividers, center shelf
    lib.add_box(bm_wood, (-2.70, 3.55, 0.78), (1.92, 0.48, 0.042))
    lib.add_box(bm_wood, (-2.70, 3.55, 0.22), (1.88, 0.46, 0.04))
    lib.add_box(bm_wood, (-2.70, 3.77, 0.50), (1.88, 0.03, 0.56))  # Back panel
    for dx in (-0.92, -0.34, 0.34, 0.92):
        lib.add_box(bm_wood, (-2.70 + dx, 3.55, 0.50), (0.038, 0.45, 0.54))
    lib.add_box(bm_wood, (-2.70, 3.53, 0.50), (0.66, 0.42, 0.03))  # Center cubby shelf
    # Left & right recessed cabinet door panels facing South
    lib.add_box(bm_wood, (-3.33, 3.32, 0.50), (0.54, 0.028, 0.50))
    lib.add_box(bm_wood, (-2.07, 3.32, 0.50), (0.54, 0.028, 0.50))
    # 4 tapered credenza legs
    for lx in (-0.82, 0.82):
        for ly in (-0.18, 0.18):
            lib.add_cone(bm_wood, (-2.70 + lx, 3.55 + ly, 0.145), 0.018, 0.028, 0.13, segments=8)
    # Brushed brass handles on credenza doors
    lib.add_cylinder(bm_brass, (-3.12, 3.29, 0.50), 0.008, 0.14, segments=8)
    lib.add_cylinder(bm_brass, (-2.28, 3.29, 0.50), 0.008, 0.14, segments=8)

    # Sofa & Armchair Tapered Mukwa Legs + Base Trim Rail
    for sy in (-0.42, 1.52):
        for sx in (-4.14, -4.96):
            lib.add_cone(bm_wood, (sx, sy, 0.15), 0.020, 0.032, 0.14, segments=8)
    lib.add_box(bm_wood, (-4.55, 0.55, 0.22), (0.90, 2.24, 0.055))
    for ax in (-3.12, -2.38):
        for ay in (-1.92, -1.18):
            lib.add_cone(bm_wood, (ax, ay, 0.15), 0.020, 0.030, 0.14, segments=8)

    # Dining Table + 2 Chairs in South-East dining nook at (3.65, -1.55)
    lib.add_box(bm_wood, (3.65, -1.55, 0.80), (1.35, 0.90, 0.05))
    for lx in (-0.56, 0.56):
        for ly in (-0.34, 0.34):
            lib.add_cone(bm_wood, (3.65 + lx, -1.55 + ly, 0.43), 0.024, 0.036, 0.70, segments=8)
    for cy_off, sgn in ((-0.70, -1.0), (0.70, 1.0)):
        lib.add_box(bm_wood, (3.65, -1.55 + cy_off, 0.50), (0.46, 0.44, 0.05))
        lib.add_box(bm_wood, (3.65, -1.55 + cy_off + sgn * 0.20, 0.80), (0.46, 0.045, 0.54))
        for clx in (-0.18, 0.18):
            for cly in (-0.17, 0.17):
                lib.add_cone(bm_wood, (3.65 + clx, -1.55 + cy_off + cly, 0.28), 0.016, 0.022, 0.40, segments=6)

    # 2 Breakfast Bar Stools tucked along West face of kitchen peninsula (X = 1.24, Y = 1.95 & 2.95)
    for by_st in (1.95, 2.95):
        lib.add_cylinder(bm_wood, (1.24, by_st, 0.78), 0.18, 0.048, segments=14)
        for ang_i in range(4):
            ang = ang_i * math.pi * 0.5 + math.pi * 0.25
            p_top = Vector((1.24 + math.cos(ang) * 0.11, by_st + math.sin(ang) * 0.11, 0.76))
            p_bot = Vector((1.24 + math.cos(ang) * 0.17, by_st + math.sin(ang) * 0.17, 0.08))
            lib.add_beam_between(bm_wood, p_bot, p_top, 0.016, 0.020, segments=6)

    # Veranda wooden porch chair + wooden chopping board on kitchen counter
    lib.add_box(bm_wood, (-3.6, -4.5, 0.48), (0.64, 0.60, 0.06))
    lib.add_box(bm_wood, (-3.6, -4.22, 0.82), (0.64, 0.06, 0.64))
    lib.add_box(bm_wood, (-3.6, -4.5, 0.26), (0.56, 0.52, 0.40))
    lib.add_box(bm_wood, (4.86, 1.55, 0.98), (0.32, 0.42, 0.025))
    lib.finalize_bmesh(bm_wood, "MaiMoyo_Mukwa_Furniture_Trim", mat_mukwa, col, uv_scale=0.65, bevel_width=0.006)

    # -------------------------------------------------------------------------
    # 7. Sculpted Upholstered Sage/Emerald Sofa, Armchair, Throw Pillows & Woven Rug!
    # -------------------------------------------------------------------------
    bm_sofa = bmesh.new()
    # 3-seater sofa along West brick accent wall at (-4.55, 0.55) facing East
    # Lower upholstered seat deck
    lib.add_rounded_box(bm_sofa, (-4.55, 0.55, 0.31), (0.88, 2.22, 0.16), bevel=0.035, segments=2)
    # 3 individual plump beveled seat cushions!
    for cy in (-0.13, 0.55, 1.23):
        lib.add_rounded_box(bm_sofa, (-4.49, cy, 0.46), (0.78, 0.66, 0.17), bevel=0.055, segments=3)
    # Solid upholstered backrest shell + 3 individual plush reclined backrest cushions!
    lib.add_rounded_box(bm_sofa, (-4.92, 0.55, 0.72), (0.20, 2.24, 0.68), bevel=0.04, segments=2)
    for cy in (-0.13, 0.55, 1.23):
        lib.add_rounded_box(
            bm_sofa, (-4.75, cy, 0.76), (0.22, 0.65, 0.44), bevel=0.065, segments=3, rot_euler=(0.0, -0.15, 0.0)
        )
    # Rounded padded armrests w/ subtle rolled bolster tops
    for ay in (-0.49, 1.59):
        lib.add_rounded_box(bm_sofa, (-4.55, ay, 0.52), (0.88, 0.18, 0.42), bevel=0.045, segments=3)
        lib.add_cylinder(bm_sofa, (-4.55, ay, 0.72), 0.095, 0.86, segments=12, rot_euler=(0.0, math.pi * 0.5, 0.0))

    # Matching upholstered armchair at (-2.75, -1.55) facing North toward coffee table & TV
    lib.add_rounded_box(bm_sofa, (-2.75, -1.55, 0.31), (0.86, 0.84, 0.16), bevel=0.035, segments=2)
    lib.add_rounded_box(bm_sofa, (-2.75, -1.49, 0.46), (0.66, 0.74, 0.17), bevel=0.055, segments=3)
    lib.add_rounded_box(bm_sofa, (-2.75, -1.89, 0.72), (0.86, 0.20, 0.66), bevel=0.04, segments=2)
    lib.add_rounded_box(
        bm_sofa, (-2.75, -1.73, 0.76), (0.64, 0.22, 0.44), bevel=0.065, segments=3, rot_euler=(0.15, 0.0, 0.0)
    )
    for ax in (-3.15, -2.35):
        lib.add_rounded_box(bm_sofa, (ax, -1.55, 0.52), (0.16, 0.84, 0.40), bevel=0.045, segments=3)
    lib.finalize_bmesh(bm_sofa, "MaiMoyo_Lounge_Sofa_Armchair", mat_sofa_fab, col, uv_scale=0.85, smooth=True)

    # Plump decorative ochre & terracotta woven throw pillows nestled naturally in sofa corners!
    bm_po = bmesh.new()
    lib.add_rounded_box(bm_po, (-4.60, -0.26, 0.68), (0.16, 0.36, 0.34), bevel=0.06, segments=3, rot_euler=(0.24, 0.18, 0.32))
    lib.add_rounded_box(bm_po, (-4.60, 1.36, 0.68), (0.16, 0.36, 0.34), bevel=0.06, segments=3, rot_euler=(-0.22, 0.18, -0.28))
    lib.add_rounded_box(bm_po, (-2.75, -1.58, 0.68), (0.36, 0.15, 0.32), bevel=0.06, segments=3, rot_euler=(-0.20, 0.06, 0.08))
    lib.finalize_bmesh(bm_po, "MaiMoyo_ThrowPillows_Ochre", mat_pillow_ochre, col, uv_scale=1.2, smooth=True)

    bm_pt = bmesh.new()
    lib.add_rounded_box(bm_pt, (-4.56, 0.05, 0.65), (0.14, 0.32, 0.30), bevel=0.055, segments=3, rot_euler=(0.12, 0.22, 0.15))
    lib.add_rounded_box(bm_pt, (-4.56, 1.05, 0.65), (0.14, 0.32, 0.30), bevel=0.055, segments=3, rot_euler=(-0.10, 0.22, -0.18))
    lib.finalize_bmesh(bm_pt, "MaiMoyo_ThrowPillows_Terracotta", mat_pillow_terra, col, uv_scale=1.2, smooth=True)

    # Woven Zimbabwean Geometric Area Rug with EXACT 0..1 planar UVs + delicate cream fringe tassels!
    bm_rug = bmesh.new()
    rx0, rx1, ry0, ry1 = -4.18, -1.18, -0.78, 1.88
    lib.add_rounded_box(bm_rug, ((rx0 + rx1) * 0.5, (ry0 + ry1) * 0.5, 0.090), (rx1 - rx0, ry1 - ry0, 0.020), bevel=0.008, segments=2)
    lib.set_planar_top_uvs(bm_rug, rx0, rx1, ry0, ry1)
    lib.finalize_bmesh(bm_rug, "MaiMoyo_Zimbabwean_Woven_Rug", mat_rug, col, preserve_uvs=True)

    bm_fr = bmesh.new()
    for i in range(24):
        fy = ry0 + 0.06 + i * ((ry1 - ry0 - 0.12) / 23.0)
        lib.add_box(bm_fr, (rx0 - 0.045, fy, 0.084), (0.09, 0.022, 0.007))
        lib.add_box(bm_fr, (rx1 + 0.045, fy, 0.084), (0.09, 0.022, 0.007))
    lib.finalize_bmesh(bm_fr, "MaiMoyo_Rug_Fringe", mat_rug_fringe, col)

    # -------------------------------------------------------------------------
    # 8. Slim TV, Decoder, Books, Ceramic Tea Set, Newspaper, Potted Plant & Lamps
    # -------------------------------------------------------------------------
    bm_tvb = bmesh.new()
    # Slim TV housing + pedestal + DSTV decoder in open cubby
    lib.add_box(bm_tvb, (-2.70, 3.55, 1.25), (1.16, 0.045, 0.68))
    lib.add_box(bm_tvb, (-2.70, 3.55, 0.87), (0.08, 0.06, 0.14))
    lib.add_box(bm_tvb, (-2.70, 3.55, 0.81), (0.46, 0.22, 0.025))
    lib.add_box(bm_tvb, (-2.70, 3.48, 0.56), (0.36, 0.22, 0.055))  # DSTV decoder in upper cubby
    lib.finalize_bmesh(bm_tvb, "MaiMoyo_TV_Bezel_Decoder", mat_tv_bezel, col, bevel_width=0.005)

    bm_tvs = bmesh.new()
    lib.add_box(bm_tvs, (-2.70, 3.524, 1.25), (1.10, 0.012, 0.62))
    lib.finalize_bmesh(bm_tvs, "MaiMoyo_TV_Glass_Screen", mat_tv_screen, col)

    # Books stacked in TV credenza open lower shelf!
    bm_ba, bm_bb, bm_bc = bmesh.new(), bmesh.new(), bmesh.new()
    lib.add_box(bm_ba, (-2.88, 3.48, 0.34), (0.04, 0.18, 0.21))
    lib.add_box(bm_bb, (-2.83, 3.48, 0.33), (0.045, 0.18, 0.19))
    lib.add_box(bm_bc, (-2.78, 3.48, 0.345), (0.038, 0.18, 0.22))
    lib.add_box(bm_ba, (-2.72, 3.48, 0.335), (0.042, 0.18, 0.20), rot_euler=(0.0, 0.14, 0.0))
    # Horizontal stacked art books on lower shelf right
    lib.add_box(bm_bb, (-2.52, 3.48, 0.26), (0.24, 0.18, 0.035))
    lib.add_box(bm_bc, (-2.52, 3.48, 0.295), (0.21, 0.16, 0.032))
    lib.finalize_bmesh(bm_ba, "MaiMoyo_Books_Crimson", mat_book_a, col)
    lib.finalize_bmesh(bm_bb, "MaiMoyo_Books_Navy", mat_book_b, col)
    lib.finalize_bmesh(bm_bc, "MaiMoyo_Books_Ochre", mat_book_c, col)

    # Sculpted Ceramic Teapot (body, lid, knob, curved spout, handle) & 2 Tea Mugs on Saucers!
    bm_tea = bmesh.new()
    tx, ty, tz = -2.82, 0.58, 0.62
    lib.add_uv_sphere(bm_tea, (tx, ty, tz), scale_xyz=(0.095, 0.095, 0.082), u_segs=14, v_segs=10)
    lib.add_cylinder(bm_tea, (tx, ty, tz + 0.072), 0.056, 0.022, segments=12)
    lib.add_uv_sphere(bm_tea, (tx, ty, tz + 0.096), scale_xyz=(0.022, 0.022, 0.020), u_segs=8, v_segs=6)
    # Teapot pouring spout & looped handle
    lib.add_beam_between(bm_tea, (tx + 0.08, ty, tz - 0.01), (tx + 0.145, ty, tz + 0.065), 0.024, 0.012, segments=8)
    lib.add_beam_between(bm_tea, (tx - 0.085, ty, tz + 0.045), (tx - 0.135, ty, tz + 0.01), 0.012, 0.012, segments=6)
    lib.add_beam_between(bm_tea, (tx - 0.135, ty, tz + 0.01), (tx - 0.085, ty, tz - 0.045), 0.012, 0.012, segments=6)
    # 2 Ceramic mugs + saucers
    for mx, my in ((-2.56, 0.48), (-2.60, 0.68)):
        lib.add_cylinder(bm_tea, (mx, my, 0.552), 0.068, 0.012, segments=12)
        lib.add_cylinder(bm_tea, (mx, my, 0.598), 0.038, 0.082, segments=12)
        lib.add_beam_between(bm_tea, (mx + 0.036, my, 0.62), (mx + 0.058, my, 0.595), 0.008, 0.008, segments=6)
        lib.add_beam_between(bm_tea, (mx + 0.058, my, 0.595), (mx + 0.036, my, 0.575), 0.008, 0.008, segments=6)
    # Ceramic fruit bowl on breakfast bar
    lib.add_cone(bm_tea, (1.65, 2.20, 1.22), 0.09, 0.17, 0.09, segments=14)
    lib.finalize_bmesh(bm_tea, "MaiMoyo_Ceramic_Tea_Service", mat_ceramic_cream, col, smooth=True)

    # Fresh oranges inside breakfast-bar ceramic fruit bowl
    bm_frt = bmesh.new()
    for ox, oy, oz in ((1.61, 2.16, 1.27), (1.69, 2.23, 1.27), (1.63, 2.25, 1.27), (1.66, 2.19, 1.32)):
        lib.add_uv_sphere(bm_frt, (ox, oy, oz), scale_xyz=(0.042, 0.042, 0.040), u_segs=10, v_segs=8)
    lib.finalize_bmesh(bm_frt, "MaiMoyo_Fruit_Bowl_Oranges", mat_orange_fruit, col, smooth=True)

    # Folded Harare Herald newspaper on coffee table!
    bm_np = bmesh.new()
    nx0, nx1, ny0, ny1 = -2.42, -2.10, 0.40, 0.68
    lib.add_box(bm_np, ((nx0 + nx1) * 0.5, (ny0 + ny1) * 0.5, 0.532), (nx1 - nx0, ny1 - ny0, 0.012))
    lib.set_planar_top_uvs(bm_np, nx0, nx1, ny0, ny1)
    lib.finalize_bmesh(bm_np, "MaiMoyo_Harare_Newspaper", mat_news, col, preserve_uvs=True)

    # Potted Indoor Parlor Palm beside TV credenza at (-4.12, 3.45)
    bm_pot = bmesh.new()
    lib.add_cone(bm_pot, (-4.12, 3.45, 0.26), 0.13, 0.19, 0.36, segments=14)
    lib.add_cylinder(bm_pot, (-4.12, 3.45, 0.44), 0.20, 0.045, segments=14)
    lib.finalize_bmesh(bm_pot, "MaiMoyo_Indoor_Plant_Pot", mat_ceramic_terra, col, smooth=True)

    # Brushed Brass Standing Floor Lamp & Central Ceiling Pendant Hardware
    lib.add_cylinder(bm_brass, (-4.72, 2.95, 0.90), 0.018, 1.64, segments=10)
    lib.add_cylinder(bm_brass, (-4.72, 2.95, 0.10), 0.19, 0.036, segments=14)
    # Ceiling pendant canopy & drop rod at (-2.0, 0.55)
    lib.add_cylinder(bm_brass, (-2.0, 0.55, 3.13), 0.08, 0.04, segments=12)
    lib.add_cylinder(bm_brass, (-2.0, 0.55, 2.96), 0.012, 0.30, segments=8)
    lib.finalize_bmesh(bm_brass, "MaiMoyo_Brass_Accents_Rods", mat_brass, col, smooth=True)

    bm_shade = bmesh.new()
    lib.add_cone(bm_shade, (-4.72, 2.95, 1.74), 0.25, 0.15, 0.32, segments=16, cap_ends=False)
    lib.add_cone(bm_shade, (-2.0, 0.55, 2.78), 0.30, 0.14, 0.22, segments=16, cap_ends=False)
    lib.finalize_bmesh(bm_shade, "MaiMoyo_Lampshades", mat_warm_shade, col, smooth=True)

    # -------------------------------------------------------------------------
    # 9. Fitted Open-Plan Kitchen: Shaker Cabinets, Nero Granite, Recessed Sink & Gooseneck Tap!
    # -------------------------------------------------------------------------
    bm_cab = bmesh.new()
    # Base cabinet carcass along East wall (X=4.94, Y in [0.70, 3.85]) & North wall (X in [2.52, 4.62], Y=3.56)
    lib.add_box(bm_cab, (4.94, 2.28, 0.50), (0.64, 3.12, 0.80))
    lib.add_box(bm_cab, (3.57, 3.58, 0.50), (2.12, 0.62, 0.80))
    # Shaker-style raised door panels on base cabinets (North facing -Y, East facing -X)
    for dy in (1.06, 1.68, 2.30, 2.92, 3.48):
        lib.add_box(bm_cab, (4.60, dy, 0.52), (0.032, 0.56, 0.68))
    for dx in (2.86, 3.52, 4.18):
        lib.add_box(bm_cab, (dx, 3.25, 0.52), (0.58, 0.032, 0.68))
    # Upper wall cupboards along East wall (X = 5.06, Y in [0.85, 3.70], Z = 2.20) w/ Shaker doors!
    lib.add_box(bm_cab, (5.08, 2.25, 2.22), (0.38, 2.84, 0.78))
    for dy in (1.16, 1.72, 2.28, 2.84, 3.38):
        lib.add_box(bm_cab, (4.87, dy, 2.22), (0.028, 0.50, 0.72))
    # Toe-kick recessed plinth under base cabinets
    lib.add_box(bm_cab, (4.98, 2.28, 0.11), (0.52, 3.08, 0.08))
    lib.add_box(bm_cab, (3.57, 3.62, 0.11), (2.08, 0.52, 0.08))
    lib.finalize_bmesh(bm_cab, "MaiMoyo_Kitchen_Shaker_Cabinets", mat_cabinet_wood, col, uv_scale=0.65, bevel_width=0.005)

    # Zimbabwean Nero Speckled Black Granite Countertops (with cutout around recessed sink!)
    bm_gran = bmesh.new()
    # East counter split around recessed sink at Y in [2.10, 2.74]
    lib.add_box(bm_gran, (4.92, 1.38, 0.935), (0.72, 1.44, 0.065))  # South of sink
    lib.add_box(bm_gran, (4.92, 3.30, 0.935), (0.72, 1.12, 0.065))  # North of sink
    lib.add_box(bm_gran, (4.62, 2.42, 0.935), (0.12, 0.64, 0.065))  # Front lip of sink
    lib.add_box(bm_gran, (5.20, 2.42, 0.935), (0.16, 0.64, 0.065))  # Back lip of sink
    # North counter
    lib.add_box(bm_gran, (3.56, 3.55, 0.935), (2.18, 0.72, 0.065))
    # Breakfast bar granite slab (generous overhang for stools)
    lib.add_box(bm_gran, (1.60, 2.64, 1.14), (0.54, 2.66, 0.065))
    lib.finalize_bmesh(bm_gran, "MaiMoyo_Nero_Granite_Counters", mat_granite, col, uv_scale=0.85, bevel_width=0.008)

    # Kitchen Appliances: 2-Door Refrigerator + 4-Plate Freestanding Stove
    bm_app = bmesh.new()
    # 2-door white enamel refrigerator at (4.90, 0.22)
    lib.add_rounded_box(bm_app, (4.90, 0.22, 0.64), (0.68, 0.72, 1.08), bevel=0.018, segments=2)  # Lower fridge door
    lib.add_rounded_box(bm_app, (4.90, 0.22, 1.54), (0.68, 0.72, 0.64), bevel=0.018, segments=2)  # Upper freezer door
    # Freestanding 4-plate stove at (2.15, 3.55)
    lib.add_rounded_box(bm_app, (2.15, 3.55, 0.51), (0.66, 0.66, 0.86), bevel=0.012, segments=2)
    lib.finalize_bmesh(bm_app, "MaiMoyo_Kitchen_Appliances", mat_appliance, col, smooth=True)

    bm_ov = bmesh.new()
    # Stove dark oven glass window + black hotplate burners + control panel strip
    lib.add_box(bm_ov, (2.15, 3.21, 0.48), (0.48, 0.02, 0.34))
    lib.add_box(bm_ov, (2.15, 3.21, 0.85), (0.62, 0.025, 0.11))
    for px in (-0.15, 0.15):
        for py in (-0.14, 0.14):
            lib.add_cylinder(bm_ov, (2.15 + px, 3.55 + py, 0.952), 0.088, 0.024, segments=12)
    lib.finalize_bmesh(bm_ov, "MaiMoyo_Stove_Oven_Hotplates", mat_oven_glass, col)

    # Brushed Stainless / Chrome: Recessed Sink Basin, Curved Gooseneck Tap, Handles & Kettle!
    bm_ss = bmesh.new()
    # Recessed stainless steel sink rim + 4 inner walls + recessed basin bottom + drain + drainer board
    lib.add_box(bm_ss, (4.90, 2.42, 0.972), (0.50, 0.66, 0.012))  # Outer rim flange (covered by basin cavity visually? No, make 4 rim strips!)
    # Replace solid rim with true open 4-bar rim + recessed inner basin!
    bm_ss.free()
    bm_ss = bmesh.new()
    sx_c, sy_c = 4.90, 2.42
    # 4 perimeter rim lips around recessed cavity
    lib.add_box(bm_ss, (sx_c - 0.22, sy_c, 0.972), (0.06, 0.64, 0.014))
    lib.add_box(bm_ss, (sx_c + 0.22, sy_c, 0.972), (0.06, 0.64, 0.014))
    lib.add_box(bm_ss, (sx_c, sy_c - 0.29, 0.972), (0.48, 0.06, 0.014))
    lib.add_box(bm_ss, (sx_c, sy_c + 0.29, 0.972), (0.48, 0.06, 0.014))
    # Recessed inner sink cavity walls & floor (depth 0.16m below counter!)
    lib.add_box(bm_ss, (sx_c, sy_c, 0.81), (0.40, 0.54, 0.018))
    lib.add_box(bm_ss, (sx_c - 0.195, sy_c, 0.89), (0.016, 0.54, 0.16))
    lib.add_box(bm_ss, (sx_c + 0.195, sy_c, 0.89), (0.016, 0.54, 0.16))
    lib.add_box(bm_ss, (sx_c, sy_c - 0.265, 0.89), (0.40, 0.016, 0.16))
    lib.add_box(bm_ss, (sx_c, sy_c + 0.265, 0.89), (0.40, 0.016, 0.16))
    # Grooved stainless drainer pad North of sink
    lib.add_box(bm_ss, (sx_c, 2.96, 0.972), (0.46, 0.44, 0.012))
    # Curved Gooseneck Chrome Tap!
    tap_x, tap_y = 5.15, 2.42
    lib.add_cylinder(bm_ss, (tap_x, tap_y, 0.99), 0.028, 0.04, segments=10)
    lib.add_cylinder(bm_ss, (tap_x, tap_y, 1.12), 0.015, 0.24, segments=10)
    # 5-segment curved gooseneck arch reaching over sink basin
    arch_pts = [
        (tap_x, tap_y, 1.24),
        (tap_x - 0.03, tap_y, 1.30),
        (tap_x - 0.10, tap_y, 1.33),
        (tap_x - 0.17, tap_y, 1.30),
        (tap_x - 0.20, tap_y, 1.24),
        (tap_x - 0.20, tap_y, 1.19),
    ]
    for k in range(len(arch_pts) - 1):
        lib.add_beam_between(bm_ss, arch_pts[k], arch_pts[k + 1], 0.013, 0.012, segments=8)
    # Mixer lever handle on side of tap
    lib.add_beam_between(bm_ss, (tap_x, tap_y - 0.015, 1.04), (tap_x - 0.03, tap_y - 0.085, 1.07), 0.008, 0.006, segments=6)

    # Brushed stainless cabinet handles (base + upper cupboards + fridge + oven handle + kettle!)
    for dy in (1.06, 1.68, 2.30, 2.92, 3.48):
        lib.add_cylinder(bm_ss, (4.56, dy, 0.72), 0.008, 0.14, segments=6, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    for dx in (2.86, 3.52, 4.18):
        lib.add_cylinder(bm_ss, (dx, 3.21, 0.72), 0.008, 0.14, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0))
    for dy in (1.16, 1.72, 2.28, 2.84, 3.38):
        lib.add_cylinder(bm_ss, (4.83, dy, 1.98), 0.008, 0.14, segments=6)
    # Fridge vertical handles + stove oven bar handle + stove knobs + stainless electric kettle
    lib.add_cylinder(bm_ss, (4.53, 0.46, 0.88), 0.012, 0.34, segments=8)
    lib.add_cylinder(bm_ss, (4.53, 0.46, 1.44), 0.012, 0.28, segments=8)
    lib.add_cylinder(bm_ss, (2.15, 3.17, 0.69), 0.010, 0.46, segments=8, rot_euler=(0.0, math.pi * 0.5, 0.0))
    for kx in (-0.22, -0.08, 0.08, 0.22):
        lib.add_cylinder(bm_ss, (2.15 + kx, 3.19, 0.85), 0.016, 0.025, segments=8, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    lib.add_cone(bm_ss, (4.82, 1.10, 1.09), 0.088, 0.068, 0.23, segments=12)
    lib.finalize_bmesh(bm_ss, "MaiMoyo_Sink_Tap_Handles_Steel", mat_chrome, col, smooth=True)

    # -------------------------------------------------------------------------
    # 10. Hero 5kVA Sunsynk/Deye Hybrid Solar Inverter + 5.12kWh LiFePO4 Battery + DB Breaker Box!
    # -------------------------------------------------------------------------
    inv_x, inv_y, inv_z = 2.88, 3.80, 1.88
    # White Sunsynk Inverter main beveled chassis + lower wiring gland plate
    bm_inv = bmesh.new()
    lib.add_rounded_box(bm_inv, (inv_x, inv_y, inv_z), (0.50, 0.18, 0.62), bevel=0.016, segments=2)
    lib.add_box(bm_inv, (inv_x, inv_y + 0.01, inv_z - 0.33), (0.44, 0.14, 0.05))
    lib.finalize_bmesh(bm_inv, "MaiMoyo_Sunsynk_Inverter_Chassis", mat_inv_white, col, smooth=True)

    # Dark aluminum side cooling fins + screen surround bezel on inverter
    bm_fin = bmesh.new()
    for side in (-1.0, 1.0):
        for fz_i in range(8):
            lib.add_box(bm_fin, (inv_x + side * 0.26, inv_y + 0.02, inv_z - 0.22 + fz_i * 0.062), (0.032, 0.12, 0.018))
    # Dark bezel framing the backlit LCD display
    lib.add_box(bm_fin, (inv_x, inv_y - 0.092, inv_z + 0.06), (0.38, 0.018, 0.25))
    # Rotary black DC isolator knob on battery front + breaker switches
    lib.add_box(bm_fin, (inv_x + 0.19, 3.55, 1.24), (0.055, 0.03, 0.085))
    lib.add_box(bm_fin, (3.62, 3.74, 1.88), (0.20, 0.022, 0.11))  # DB breaker DIN window
    lib.finalize_bmesh(bm_fin, "MaiMoyo_Inverter_CoolingFins_Bezel", mat_inv_heatsink, col)

    # Crisp Backlit Sunsynk 5kVA Telemetry LCD Display facing South (-Y) toward doorway & lounge!
    lib.add_sign_panel(
        col,
        "MaiMoyo_Sunsynk_LCD",
        (inv_x, inv_y - 0.098, inv_z + 0.06),
        0.34,
        0.21,
        mat_inverter_lcd,
        yaw_rad=0.0,
        thickness=0.012,
    )

    # Rack-mounted 5.12kWh LiFePO4 Battery Bank below inverter (sitting above counter at Z = 1.22)
    bm_bat = bmesh.new()
    lib.add_rounded_box(bm_bat, (inv_x, 3.72, 1.22), (0.58, 0.30, 0.44), bevel=0.012, segments=2)
    # Front rack-mount steel side ears & grab handles
    for sx in (-0.30, 0.30):
        lib.add_box(bm_bat, (inv_x + sx, 3.58, 1.22), (0.035, 0.022, 0.40))
    for hx in (-0.23, 0.23):
        lib.add_box(bm_bat, (inv_x + hx, 3.55, 1.22), (0.018, 0.045, 0.16))
    lib.finalize_bmesh(bm_bat, "MaiMoyo_LiFePO4_Battery_Bank", mat_battery_rack, col, smooth=True)

    # Wall-mounted AC/DC DB Breaker Box right next to inverter at (3.62, 3.82, 1.88) + rotary isolator!
    bm_db = bmesh.new()
    lib.add_rounded_box(bm_db, (3.62, 3.82, 1.88), (0.28, 0.13, 0.34), bevel=0.010, segments=2)
    lib.finalize_bmesh(bm_db, "MaiMoyo_ACDC_Breaker_Box", mat_db_box, col, smooth=True)

    # White PVC Conduit Trunking neatly routing solar/AC/DC cabling!
    bm_pvc = bmesh.new()
    lib.add_box(bm_pvc, (3.24, 3.88, 1.88), (0.34, 0.045, 0.065))  # Horizontal trunking inverter <-> DB box
    lib.add_box(bm_pvc, (3.62, 3.88, 2.54), (0.065, 0.045, 1.06))  # Vertical trunking DB box -> ceiling solar PV
    lib.add_box(bm_pvc, (2.88, 3.88, 2.54), (0.065, 0.045, 0.72))  # Vertical PV trunking above inverter
    lib.add_box(bm_pvc, (3.24, 3.88, 1.56), (0.86, 0.045, 0.065))  # Lower trunking busway
    lib.finalize_bmesh(bm_pvc, "MaiMoyo_Electrical_Trunking", mat_pvc_trunk, col)

    # Heavy Red (+) and Black (-) DC Battery Cables + Red/Yellow AC Rotary Isolator Switch!
    bm_cr = bmesh.new()
    lib.add_cylinder(bm_cr, (inv_x - 0.11, 3.74, 1.50), 0.014, 0.24, segments=8)
    lib.add_box(bm_cr, (3.62, 3.735, 1.76), (0.045, 0.025, 0.018))  # Red isolator toggle bar
    lib.finalize_bmesh(bm_cr, "MaiMoyo_DC_Cable_Red_Isolator", mat_cable_red, col, smooth=True)

    bm_cb = bmesh.new()
    lib.add_cylinder(bm_cb, (inv_x - 0.03, 3.74, 1.50), 0.014, 0.24, segments=8)
    lib.finalize_bmesh(bm_cb, "MaiMoyo_DC_Cable_Black", mat_cable_blk, col, smooth=True)

    bm_iy = bmesh.new()
    lib.add_box(bm_iy, (3.62, 3.75, 1.76), (0.075, 0.016, 0.075))  # Yellow rotary isolator backing plate
    lib.finalize_bmesh(bm_iy, "MaiMoyo_Isolator_Plate", mat_iso_yellow, col)

    # Glowing Status LEDs on Inverter, Battery SOC bar, & DSTV decoder
    bm_lg = bmesh.new()
    lib.add_uv_sphere(bm_lg, (inv_x - 0.14, inv_y - 0.095, inv_z - 0.14), scale_xyz=(0.011, 0.011, 0.011), u_segs=8, v_segs=6)
    for bi in range(4):
        lib.add_uv_sphere(bm_lg, (inv_x - 0.14 + bi * 0.032, 3.565, 1.32), scale_xyz=(0.008, 0.008, 0.008), u_segs=6, v_segs=6)
    lib.add_uv_sphere(bm_lg, (-2.57, 3.368, 0.56), scale_xyz=(0.007, 0.007, 0.007), u_segs=6, v_segs=6)  # DSTV green LED
    lib.finalize_bmesh(bm_lg, "MaiMoyo_Status_LEDs_Green", mat_led_green, col)

    bm_lb = bmesh.new()
    lib.add_uv_sphere(bm_lb, (inv_x - 0.09, inv_y - 0.095, inv_z - 0.14), scale_xyz=(0.011, 0.011, 0.011), u_segs=8, v_segs=6)
    lib.finalize_bmesh(bm_lb, "MaiMoyo_Status_LEDs_Blue", mat_led_blue, col)

    # Wall-mounted Emergency LED backup battens (above inverter & rear window)
    bm_em = bmesh.new()
    lib.add_box(bm_em, (2.88, 3.88, 2.74), (0.76, 0.08, 0.065))
    lib.add_box(bm_em, (0.0, 3.88, 2.74), (0.85, 0.08, 0.065))
    lib.finalize_bmesh(bm_em, "MaiMoyo_Emergency_LED_Lamps", mat_em_lamp, col)

    # -------------------------------------------------------------------------
    # 11. Framed Harare Gallery Art Prints + Exterior Flat 2A Brass Plaque
    # -------------------------------------------------------------------------
    lib.add_sign_panel(
        col, "MaiMoyo_Art_FamilyWest", (-5.28, 2.38, 1.76), 0.62, 0.48, mat_art_fam, yaw_rad=math.pi * 0.5, thickness=0.032, frame_mat=mat_mukwa
    )
    lib.add_sign_panel(
        col, "MaiMoyo_Art_JacarandaNorth", (-3.55, 3.88, 1.84), 0.72, 0.54, mat_art_jac, yaw_rad=0.0, thickness=0.032, frame_mat=mat_mukwa
    )
    lib.add_sign_panel(
        col, "MaiMoyo_Art_GreatZimbabwe", (-1.85, 3.88, 1.84), 0.64, 0.48, mat_art_gz, yaw_rad=0.0, thickness=0.032, frame_mat=mat_mukwa
    )
    lib.add_sign_panel(
        col, "MaiMoyo_DoorPlaque", (1.25, -3.55, 2.15), 0.46, 0.24, mat_flat_plaque, yaw_rad=0.0, thickness=0.025, frame_mat=mat_mukwa
    )

    # -------------------------------------------------------------------------
    # 12. Indoor Potted Parlor Palm + Front Garden Planter Foliage (Bougainvillea & Ferns)
    # -------------------------------------------------------------------------
    bm_bg = bmesh.new()
    bm_fn = bmesh.new()
    # Indoor potted palm lush green fronds at (-4.12, 3.45, Z = 0.55..1.18)
    lib.add_leaf_card_cluster(bm_fn, (-4.12, 3.45, 0.86), radius=0.40, card_count=14, card_size=0.48, seed=141, flatten_z=0.95)
    # Front veranda garden planter boxes
    for sx in (-4.4, -3.0, 3.0, 4.4):
        lib.add_leaf_card_cluster(bm_bg, (sx, -6.15, 0.95), radius=0.65, card_count=9, card_size=0.58, seed=71 + int(abs(sx) * 10))
        lib.add_leaf_card_cluster(bm_fn, (sx, -6.15, 0.65), radius=0.58, card_count=8, card_size=0.52, seed=91 + int(abs(sx) * 10))
    for bm_c, nm, mt in ((bm_bg, "MaiMoyo_Garden_Bougainvillea", mat_boug), (bm_fn, "MaiMoyo_Indoor_And_Garden_Ferns", mat_fern)):
        m = bpy.data.meshes.new(nm)
        bm_c.to_mesh(m)
        bm_c.free()
        o = bpy.data.objects.new(nm, m)
        o.data.materials.append(mt)
        lib.link_obj(o, col)

    # Export compact photoreal PBR GLB (strictly <= 2.4 MB)
    out_glb = os.path.join(lib.OUT_MODEL_DIR, "mai_moyo_garden_flat.glb")
    lib.export_glb(out_glb, max_mb=2.4)

    # Ground exterior garden surround (trees & garden wall visible through windows!) AFTER export
    lib.add_harare_preview_site(col, mode="garden")

    # Render 1280x720 Cycles AgX Interior Preview (48 samples, denoised, 2 threads, warm architectural light!)
    out_png = os.path.join(lib.PREVIEW_DIR, "02_mai_moyo_interior.png")
    lib.render_cycles_agx_preview(
        out_png,
        cam_loc=(1.05, -2.95, 1.54),
        cam_target=(-0.82, 1.65, 1.12),
        lens=18.5,
        samples=48,
        res_x=1280,
        res_y=720,
        sun_elev_deg=26.0,
        sun_azim_deg=148.0,
        exposure=-0.10,
        sky_strength=0.45,
        interior_lights=[
            {"type": "AREA", "loc": (-2.0, 0.55, 2.66), "rot": (0.0, 0.0, 0.0), "size": 1.6, "size_y": 1.6, "energy": 360.0, "color": (1.0, 0.87, 0.68)},
            {"type": "AREA", "loc": (3.1, 1.85, 2.74), "rot": (0.0, 0.0, 0.0), "size": 1.8, "size_y": 1.6, "energy": 310.0, "color": (0.98, 0.94, 0.86)},
            {"type": "POINT", "loc": (-4.72, 2.95, 1.68), "energy": 140.0, "color": (1.0, 0.80, 0.48), "radius": 0.22},
            {"type": "AREA", "loc": (2.95, 3.05, 2.42), "rot": (0.35, 0.0, 0.0), "size": 1.2, "size_y": 0.4, "energy": 145.0, "color": (0.86, 0.96, 1.0)},
            {"type": "AREA", "loc": (0.2, -2.4, 2.2), "rot": (-0.6, 0.0, 0.0), "size": 2.4, "size_y": 1.4, "energy": 190.0, "color": (1.0, 0.95, 0.86)},
        ],
    )


if __name__ == "__main__":
    build_mai_moyo_garden_flat()
