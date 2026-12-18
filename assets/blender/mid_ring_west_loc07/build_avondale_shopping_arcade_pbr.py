"""
LOC-07: Avondale Shopping Centre Arcade, Rooftop Flea Market & Clock Pavilion Plaza
Exports: assets/models/mid_ring_west_loc07/avondale_shopping_arcade.glb (<= 2.5 MB)
Preview: 01_avondale_arcade.png (960x540 Cycles AgX, 24 samples denoised)

Architectural details (real Harare Avondale Shopping Centre — King George Rd & Bath Rd):
  - Two-level open-air brick & sandstone retail arcade with terracotta pitched hipped roofs,
    exposed fascia beams, brick colonnade piers with beveled plinth caps.
  - 4 ground-floor crystal-clear multi-pane shopfront_glass bays with furnished visible
    interiors (deli shelves, pharmacy counters, cafe tables, curio racks) & crisp backlit
    Harare shop signs (emit_from_albedo).
  - Upper rooftop flea market deck with colorful striped canvas craft stalls, Shona stone
    sculptures, woven baskets, and timber perimeter balustrade.
  - Shaded patio timber pergola with cafe seating and climbing magenta Bougainvillea leaf-cards.
  - Iconic Avondale Clock Pavilion gazebo on a stepped plaza plinth + 2 forked Jacaranda trees
    with violet blossom leaf-card canopies (ZERO sphere/cone trees, ZERO static vehicles).
"""

import math
import os
import sys
import bpy
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loc07_pbr_lib as lib


def build_avondale_shopping_arcade():
    col = lib.reset_scene()

    # Materials (repo Harare PBR + procedural architectural + crisp bitmap signage)
    mat_brick = lib.make_repo_pbr_material(
        "avondale_brick", "facades/brick_terracotta", tint=(0.94, 0.86, 0.80), normal_strength=0.85
    )
    mat_sandstone = lib.make_repo_pbr_material(
        "avondale_sandstone", "facades/sandstone", tint=(1.0, 0.96, 0.90), normal_strength=0.65
    )
    mat_plaza = lib.make_repo_pbr_material(
        "avondale_plaza_slabs",
        "harare_sidewalk_slabs",
        albedo_file="plaza_albedo.jpg",
        normal_file="plaza_normal.jpg",
        roughness_file="plaza_roughness.jpg",
        tint=(0.96, 0.93, 0.88),
        normal_strength=0.55,
    )
    mat_kerb = lib.make_repo_pbr_material(
        "avondale_kerb", "kerb_stone", tint=(0.92, 0.90, 0.86), normal_strength=0.6
    )
    mat_roof_tile = lib.make_pbr_solid("avondale_terracotta_roof", (0.34, 0.09, 0.05), roughness=0.72)
    mat_roof_ridge = lib.make_pbr_solid("avondale_roof_ridge", (0.24, 0.06, 0.03), roughness=0.68)
    mat_dark_trim = lib.make_pbr_solid("avondale_charcoal_steel", (0.10, 0.11, 0.13), roughness=0.42, metallic=0.72)
    mat_timber = lib.make_pbr_solid("avondale_mukwa_timber", (0.20, 0.10, 0.05), roughness=0.62)
    mat_plaster_int = lib.make_pbr_solid("avondale_interior_plaster", (0.91, 0.88, 0.82), roughness=0.78)
    mat_tile_floor = lib.make_pbr_solid("avondale_shop_floor", (0.76, 0.72, 0.65), roughness=0.35)
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.80, 0.91, 0.95), alpha=0.20)
    mat_warm_pendant = lib.make_pbr_solid(
        "avondale_warm_pendant", (1.0, 0.86, 0.58), roughness=0.2, emission=(1.0, 0.82, 0.48), emission_strength=2.6
    )
    mat_clock_face = lib.make_pbr_solid(
        "avondale_clock_face", (0.96, 0.94, 0.88), roughness=0.25, emission=(0.95, 0.90, 0.75), emission_strength=0.55
    )
    mat_brass = lib.make_pbr_solid("avondale_brass", (0.76, 0.58, 0.22), roughness=0.28, metallic=0.88)

    # Flea market canopies & wares
    mat_canopy_green = lib.make_pbr_solid("flea_canopy_green", (0.11, 0.44, 0.24), roughness=0.80)
    mat_canopy_gold = lib.make_pbr_solid("flea_canopy_gold", (0.86, 0.63, 0.14), roughness=0.78)
    mat_canopy_crimson = lib.make_pbr_solid("flea_canopy_crimson", (0.68, 0.15, 0.14), roughness=0.80)
    mat_canopy_cobalt = lib.make_pbr_solid("flea_canopy_cobalt", (0.14, 0.30, 0.62), roughness=0.78)
    mat_soapstone = lib.make_pbr_solid("shona_soapstone", (0.16, 0.18, 0.17), roughness=0.28, metallic=0.05)
    mat_goods_a = lib.make_pbr_solid("shop_goods_produce", (0.78, 0.34, 0.14), roughness=0.65)
    mat_goods_b = lib.make_pbr_solid("shop_goods_teal", (0.16, 0.52, 0.56), roughness=0.55)
    mat_goods_c = lib.make_pbr_solid("shop_goods_cream", (0.88, 0.82, 0.66), roughness=0.60)
    mat_boug = lib.make_leaf_card_material(
        "avondale_bougainvillea_cards", base_rgb=(0.76, 0.10, 0.42), tip_rgb=(0.95, 0.26, 0.58), seed=31
    )
    mat_foliage = lib.make_leaf_card_material(
        "avondale_green_foliage_cards", base_rgb=(0.14, 0.36, 0.15), tip_rgb=(0.28, 0.52, 0.22), seed=37
    )

    # 1. Ground Plaza & Kerb-Stone Stepped Walkway (32m x 22m)
    bm_plaza = bmesh.new()
    lib.add_box(bm_plaza, (0.0, 0.0, 0.09), (32.0, 22.0, 0.18))
    # Raised arcade colonnade veranda deck along north building (y in [0.5, 9.5])
    lib.add_box(bm_plaza, (0.0, 5.2, 0.24), (29.2, 8.8, 0.14))
    lib.finalize_bmesh(bm_plaza, "Avondale_Plaza_Paving", mat_plaza, col, uv_scale=0.25)

    bm_kerb = bmesh.new()
    # Plaza kerb perimeter borders
    lib.add_box(bm_kerb, (0.0, -10.85, 0.14), (32.2, 0.32, 0.28))
    lib.add_box(bm_kerb, (-15.85, 0.0, 0.14), (0.32, 22.0, 0.28))
    lib.add_box(bm_kerb, (15.85, 0.0, 0.14), (0.32, 22.0, 0.28))
    # Clock Pavilion octagonal two-step plinth centered at (-4.5, -4.8)
    pav_x, pav_y = -4.5, -4.8
    lib.add_cylinder(bm_kerb, (pav_x, pav_y, 0.26), 3.7, 0.18, segments=8)
    lib.add_cylinder(bm_kerb, (pav_x, pav_y, 0.42), 3.15, 0.16, segments=8)
    # Tree planter kerb rings
    for tx, ty in ((-12.2, -6.5), (12.4, -6.0)):
        lib.add_cylinder(bm_kerb, (tx, ty, 0.34), 1.45, 0.36, segments=10)
    lib.finalize_bmesh(bm_kerb, "Avondale_Kerb_Plinths", mat_kerb, col, uv_scale=0.5, bevel_width=0.025)

    # 2. Main Avondale Retail Arcade Building (4 bays, x in [-14.0, 14.0], y in [3.4, 9.4])
    # Colonnade walkway sits in front at y in [0.8, 3.4]
    bm_brick = bmesh.new()
    # Rear wall & side walls & bay divider walls (hollow interiors so shopfronts are genuinely deep!)
    lib.add_box(bm_brick, (0.0, 9.25, 2.25), (28.0, 0.34, 4.1))
    for div_x in (-13.85, -7.0, 0.0, 7.0, 13.85):
        lib.add_box(bm_brick, (div_x, 6.4, 2.25), (0.34, 6.0, 4.1))
    # Low brick stall-risers under shopfront windows (4 bays, each leaving 1.5m doorway on right)
    bay_centers = [-10.5, -3.5, 3.5, 10.5]
    for bx in bay_centers:
        # Left window knee wall (width 4.4m)
        lib.add_box(bm_brick, (bx - 0.95, 3.55, 0.72), (4.4, 0.28, 0.85))
        # Pier between window & door
        lib.add_box(bm_brick, (bx + 1.4, 3.55, 1.95), (0.32, 0.30, 3.3))
        # Fascia lintel brick frieze above ground-floor shopfronts
        lib.add_box(bm_brick, (bx, 3.55, 3.92), (6.8, 0.36, 0.82))

    # Front brick colonnade piers along y = 1.05 (creating shaded pedestrian arcade)
    for px in (-13.8, -10.35, -6.9, -3.45, 0.0, 3.45, 6.9, 10.35, 13.8):
        # Pier plinth base + brick shaft + capital
        lib.add_box(bm_brick, (px, 1.05, 0.55), (0.64, 0.64, 0.52))
        lib.add_box(bm_brick, (px, 1.05, 2.15), (0.50, 0.50, 2.75))
        lib.add_box(bm_brick, (px, 1.05, 3.68), (0.66, 0.66, 0.32))

    # Upper level masonry parapet & rear flea-market pavilion walls (z in [4.2, 7.1])
    lib.add_box(bm_brick, (0.0, 9.15, 5.6), (27.8, 0.32, 2.8))
    lib.add_box(bm_brick, (-13.75, 6.3, 5.6), (0.32, 5.8, 2.8))
    lib.add_box(bm_brick, (13.75, 6.3, 5.6), (0.32, 5.8, 2.8))
    # Low parapet along the upper rooftop flea market terrace (y = 1.05)
    lib.add_box(bm_brick, (0.0, 1.05, 4.65), (28.2, 0.28, 0.88))
    # Clock pavilion brick pier bases
    for i in range(6):
        ang = (i / 6.0) * math.tau + math.pi / 6.0
        cx = pav_x + math.cos(ang) * 2.45
        cy = pav_y + math.sin(ang) * 2.45
        lib.add_box(bm_brick, (cx, cy, 1.05), (0.48, 0.48, 1.15))
    lib.finalize_bmesh(bm_brick, "Avondale_Brick_Masonry", mat_brick, col, uv_scale=0.45, bevel_width=0.015)

    # 3. Sandstone Cornice Beams, Upper Slab, & Clock Pavilion Drum
    bm_sand = bmesh.new()
    # Arcade front lintel beam & soffit slab supporting rooftop flea market
    lib.add_box(bm_sand, (0.0, 5.2, 4.22), (28.6, 8.6, 0.28))
    lib.add_box(bm_sand, (0.0, 1.02, 4.08), (28.8, 0.72, 0.36))
    # Decorative coping along parapet
    lib.add_box(bm_sand, (0.0, 1.05, 5.14), (28.4, 0.38, 0.12))
    # Clock Pavilion upper columns, entablature ring, and clock drum
    for i in range(6):
        ang = (i / 6.0) * math.tau + math.pi / 6.0
        cx = pav_x + math.cos(ang) * 2.45
        cy = pav_y + math.sin(ang) * 2.45
        lib.add_cylinder(bm_sand, (cx, cy, 2.55), 0.16, 1.95, segments=10)
    lib.add_cylinder(bm_sand, (pav_x, pav_y, 3.65), 2.75, 0.36, segments=8)
    lib.add_box(bm_sand, (pav_x, pav_y, 5.05), (1.75, 1.75, 1.55))
    lib.finalize_bmesh(bm_sand, "Avondale_Sandstone_Trim", mat_sandstone, col, uv_scale=0.35, bevel_width=0.02)

    # 4. Terracotta Pitched Tiled Roofs (Arcade + Clock Pavilion Lantern)
    bm_roof = bmesh.new()
    # Rear upper gallery pitched hip roof
    lib.add_pitched_roof_hip(bm_roof, 0.0, 7.6, 6.95, 28.0, 3.6, 1.85, overhang=0.55)
    # Front arcade skirt awning roof (pitched terracotta eaves over colonnade)
    lib.add_box(
        bm_roof,
        (0.0, 0.42, 4.18),
        (29.0, 1.65, 0.16),
        rot_euler=(math.radians(24.0), 0.0, 0.0),
    )
    # Clock Pavilion pitched octagonal canopy + lantern turret roof
    lib.add_cone(bm_roof, (pav_x, pav_y, 4.35), 3.35, 1.25, 1.15, segments=8)
    lib.add_cone(bm_roof, (pav_x, pav_y, 6.38), 1.45, 0.06, 1.25, segments=8)
    lib.finalize_bmesh(bm_roof, "Avondale_Terracotta_Roofs", mat_roof_tile, col, uv_scale=0.5)

    # Roof ridge trim & corrugated rib lines
    bm_ridge = bmesh.new()
    for rx in range(-14, 15, 2):
        lib.add_box(
            bm_ridge,
            (float(rx), 0.42, 4.26),
            (0.08, 1.68, 0.06),
            rot_euler=(math.radians(24.0), 0.0, 0.0),
        )
    lib.add_box(bm_ridge, (0.0, 7.6, 8.82), (24.5, 0.24, 0.14))
    lib.finalize_bmesh(bm_ridge, "Avondale_Roof_Ridges", mat_roof_ridge, col, uv_scale=0.6)

    # 5. Clock Pavilion 4-Sided Faces & Brass Finial
    bm_clock = bmesh.new()
    for dx, dy, rot_e in (
        (0.0, -0.90, (math.pi * 0.5, 0.0, 0.0)),
        (0.0, 0.90, (math.pi * 0.5, 0.0, 0.0)),
        (-0.90, 0.0, (0.0, math.pi * 0.5, 0.0)),
        (0.90, 0.0, (0.0, math.pi * 0.5, 0.0)),
    ):
        lib.add_cylinder(bm_clock, (pav_x + dx, pav_y + dy, 5.05), 0.56, 0.06, segments=16, rot_euler=rot_e)
    lib.finalize_bmesh(bm_clock, "Avondale_Clock_Faces", mat_clock_face, col, smooth=True)

    bm_brass = bmesh.new()
    lib.add_cylinder(bm_brass, (pav_x, pav_y, 7.25), 0.05, 0.72, segments=8)
    lib.add_cone(bm_brass, (pav_x, pav_y, 7.68), 0.16, 0.01, 0.25, segments=8)
    # Clock hands
    for dx, dy in ((0.0, -0.94), (0.0, 0.94)):
        lib.add_box(bm_brass, (pav_x + dx, pav_y + dy, 5.18), (0.04, 0.04, 0.34))
        lib.add_box(bm_brass, (pav_x + dx + 0.14, pav_y + dy, 5.05), (0.28, 0.04, 0.04))
    lib.finalize_bmesh(bm_brass, "Avondale_Clock_Brass", mat_brass, col)

    # 6. Crystal-Clear Multi-Pane Shopfronts (`shopfront_glass`) + Aluminum Mullions
    bm_mull = bmesh.new()
    bm_glass = bmesh.new()
    for bx in bay_centers:
        # Window frame & vertical/horizontal mullions across x in [bx - 3.15, bx + 1.25], z in [1.15, 3.45]
        wx0, wx1 = bx - 3.15, bx + 1.25
        for mx in (wx0, wx0 + 1.46, wx0 + 2.92, wx1):
            lib.add_box(bm_mull, (mx, 3.55, 2.30), (0.07, 0.12, 2.34))
        for mz in (1.16, 2.65, 3.45):
            lib.add_box(bm_mull, ((wx0 + wx1) * 0.5, 3.55, mz), (wx1 - wx0 + 0.06, 0.12, 0.07))
        # Glass pane
        lib.add_box(bm_glass, ((wx0 + wx1) * 0.5, 3.55, 2.30), (wx1 - wx0 - 0.06, 0.03, 2.26))
        # Doorframe & transom on right of bay (x in [bx + 1.56, bx + 3.15])
        dx0, dx1 = bx + 1.56, bx + 3.15
        lib.add_box(bm_mull, (dx0, 3.55, 1.90), (0.07, 0.14, 3.14))
        lib.add_box(bm_mull, (dx1, 3.55, 1.90), (0.07, 0.14, 3.14))
        lib.add_box(bm_mull, ((dx0 + dx1) * 0.5, 3.55, 2.55), (dx1 - dx0, 0.14, 0.08))
        lib.add_box(bm_mull, ((dx0 + dx1) * 0.5, 3.55, 3.45), (dx1 - dx0, 0.14, 0.08))
        # Glass door leaf slightly ajar + transom glass
        lib.add_box(bm_glass, ((dx0 + dx1) * 0.5, 3.55, 3.00), (dx1 - dx0 - 0.08, 0.03, 0.84))
        lib.add_box(bm_glass, (dx0 + 0.45, 3.85, 1.44), (0.84, 0.03, 2.18), rot_euler=(0.0, 0.0, 0.45))

    # Upper balustrade iron railings along rooftop flea market terrace
    for rx in range(-13, 14, 2):
        lib.add_box(bm_mull, (float(rx), 1.05, 5.38), (0.05, 0.05, 0.46))
    lib.add_box(bm_mull, (0.0, 1.05, 5.58), (28.0, 0.06, 0.05))
    lib.finalize_bmesh(bm_mull, "Avondale_Mullions_Railings", mat_dark_trim, col, uv_scale=0.8)
    lib.finalize_bmesh(bm_glass, "Avondale_Shopfront_Glass", mat_glass, col, uv_scale=0.5)

    # 7. Furnished Visible Shop Interiors (floors, plaster lining, shelves, counters, pendants)
    bm_int_f = bmesh.new()
    bm_int_w = bmesh.new()
    bm_shelf = bmesh.new()
    bm_g1, bm_g2, bm_g3 = bmesh.new(), bmesh.new(), bmesh.new()
    bm_pend = bmesh.new()
    for idx, bx in enumerate(bay_centers):
        lib.add_box(bm_int_f, (bx, 6.4, 0.34), (6.5, 5.4, 0.08))
        lib.add_box(bm_int_w, (bx, 9.02, 2.15), (6.4, 0.08, 3.5))
        # Backwall retail shelving units (3 tiers)
        for sx in (bx - 2.1, bx, bx + 2.1):
            lib.add_box(bm_shelf, (sx, 8.65, 1.45), (1.75, 0.48, 2.2))
            for sz in (0.95, 1.55, 2.15):
                target_g = [bm_g1, bm_g2, bm_g3][(idx + int(sz * 3)) % 3]
                lib.add_box(target_g, (sx - 0.42, 8.50, sz), (0.62, 0.32, 0.34))
                lib.add_box(target_g, (sx + 0.42, 8.50, sz), (0.58, 0.32, 0.30))
        # Mid-shop display counter / island visible right behind crystal-clear glass
        lib.add_box(bm_shelf, (bx - 0.9, 5.25, 0.78), (3.6, 0.85, 0.88))
        lib.add_box(bm_g2 if idx % 2 == 0 else bm_g1, (bx - 1.5, 5.25, 1.38), (0.95, 0.48, 0.32))
        lib.add_box(bm_g3, (bx - 0.2, 5.25, 1.35), (0.85, 0.44, 0.26))
        # Warm glowing interior pendant globes
        for px in (bx - 1.5, bx + 0.6):
            lib.add_cylinder(bm_pend, (px, 5.2, 3.15), 0.16, 0.24, segments=10)
            lib.add_cylinder(bm_pend, (px, 7.2, 3.15), 0.16, 0.24, segments=10)

    lib.finalize_bmesh(bm_int_f, "Avondale_Interior_Floors", mat_tile_floor, col)
    lib.finalize_bmesh(bm_int_w, "Avondale_Interior_Walls", mat_plaster_int, col)
    lib.finalize_bmesh(bm_shelf, "Avondale_Shop_Fixtures", mat_timber, col)
    lib.finalize_bmesh(bm_g1, "Avondale_Shop_Goods_A", mat_goods_a, col)
    lib.finalize_bmesh(bm_g2, "Avondale_Shop_Goods_B", mat_goods_b, col)
    lib.finalize_bmesh(bm_g3, "Avondale_Shop_Goods_C", mat_goods_c, col)
    lib.finalize_bmesh(bm_pend, "Avondale_Interior_Pendants", mat_warm_pendant, col, smooth=True)

    # 8. Crisp Backlit Harare Retail Fascia Signs (`emit_from_albedo`)
    sign_specs = [
        ("Sign_FreshMart", -10.5, ["AVONDALE FRESH MART", "GROCERIES & DELI"], (0.07, 0.28, 0.14), (0.98, 0.95, 0.84), (0.90, 0.68, 0.15)),
        ("Sign_Pharmacy", -3.5, ["KING GEORGE PHARMACY", "DISPENSARY & CLINIC"], (0.08, 0.22, 0.44), (0.98, 0.98, 1.0), (0.24, 0.82, 0.56)),
        ("Sign_CafeNush", 3.5, ["CAFE NUSH TERRACE", "ESPRESSO & BAKERY"], (0.24, 0.12, 0.08), (0.98, 0.91, 0.74), (0.86, 0.56, 0.22)),
        ("Sign_CurioCrafts", 10.5, ["AVONDALE FLEA & CURIO", "SHONA SCULPTURE DECK"], (0.42, 0.12, 0.10), (0.98, 0.92, 0.72), (0.92, 0.72, 0.18)),
    ]
    for sname, sx, lines, bg, fg, acc in sign_specs:
        smat = lib.make_sign_material(sname, lines, bg_rgb=bg, fg_rgb=fg, accent_rgb=acc, emit_from_albedo=0.45)
        lib.add_sign_panel(col, sname, (sx, 0.62, 4.72), 5.8, 1.05, smat, yaw_rad=0.0, frame_mat=mat_dark_trim)

    # 9. Rooftop Flea Market Craft Stalls (5 colorful stalls on upper deck y in [2.6, 5.2], z = 4.36)
    canopy_mats = [mat_canopy_green, mat_canopy_gold, mat_canopy_crimson, mat_canopy_cobalt, mat_canopy_gold]
    bm_stall_frames = bmesh.new()
    bm_sculpt = bmesh.new()
    for i, sx in enumerate([-10.5, -5.2, 0.0, 5.2, 10.5]):
        # Stall poles & display table
        for px in (-1.55, 1.55):
            for py in (-1.05, 1.05):
                lib.add_cylinder(bm_stall_frames, (sx + px, 3.8 + py, 5.55), 0.035, 2.35, segments=6)
        lib.add_box(bm_stall_frames, (sx, 3.8, 5.12), (2.9, 1.15, 0.10))
        lib.add_box(bm_stall_frames, (sx - 1.2, 3.8, 4.72), (0.12, 1.0, 0.75))
        lib.add_box(bm_stall_frames, (sx + 1.2, 3.8, 4.72), (0.12, 1.0, 0.75))
        # Shona stone sculpture busts & carved wares on tables
        for wx in (-0.85, 0.0, 0.85):
            lib.add_cone(bm_sculpt, (sx + wx, 3.8, 5.42), 0.14, 0.09, 0.48, segments=8)
            lib.add_cylinder(bm_sculpt, (sx + wx, 3.8, 5.72), 0.10, 0.18, segments=8)
        # Pitched striped market tent canopy
        bm_c = bmesh.new()
        lib.add_pitched_roof_hip(bm_c, sx, 3.8, 6.62, 3.35, 2.35, 0.78, overhang=0.18)
        lib.finalize_bmesh(bm_c, f"FleaMarket_Canopy_{i}", canopy_mats[i], col, uv_scale=0.5)
    lib.finalize_bmesh(bm_stall_frames, "FleaMarket_Tables_Poles", mat_timber, col)
    lib.finalize_bmesh(bm_sculpt, "FleaMarket_Shona_Sculptures", mat_soapstone, col, smooth=True)

    # 10. Shaded Patio Timber Pergola & Cafe Seating (East plaza: x in [3.0, 11.2], y in [-7.5, -2.5])
    bm_perg = bmesh.new()
    px0, px1, py0, py1 = 3.2, 11.0, -7.2, -2.6
    for cx in (px0, 7.1, px1):
        for cy in (py0, py1):
            lib.add_box(bm_perg, (cx, cy, 1.65), (0.22, 0.22, 2.95))
    # Main longitudinal beams
    for cy in (py0, py1):
        lib.add_box(bm_perg, (7.1, cy, 3.16), (8.4, 0.20, 0.24))
    # Cross shade rafters
    for rx in range(0, 11):
        fx = px0 - 0.2 + rx * 0.82
        lib.add_box(bm_perg, (fx, (py0 + py1) * 0.5, 3.36), (0.09, 5.2, 0.16))
    # 3 Patio cafe tables + benches + 2 civic plaza benches near clock pavilion
    for tx in (4.8, 7.1, 9.4):
        lib.add_cylinder(bm_perg, (tx, -4.9, 0.94), 0.52, 0.07, segments=12)
        lib.add_cylinder(bm_perg, (tx, -4.9, 0.56), 0.08, 0.74, segments=8)
        for off in (-0.85, 0.85):
            lib.add_box(bm_perg, (tx, -4.9 + off, 0.62), (0.65, 0.36, 0.08))
            lib.add_box(bm_perg, (tx, -4.9 + off, 0.40), (0.55, 0.28, 0.38))
    # Civic benches facing clock pavilion
    for bx, by, yaw in ((-4.5, -9.2, 0.0), (-9.2, -4.8, math.pi * 0.5)):
        lib.add_box(bm_perg, (bx, by, 0.62), (1.8, 0.48, 0.09), rot_euler=(0.0, 0.0, yaw))
        lib.add_box(bm_perg, (bx, by, 0.39), (1.6, 0.38, 0.40), rot_euler=(0.0, 0.0, yaw))
    lib.finalize_bmesh(bm_perg, "Avondale_Pergola_Seating", mat_timber, col, uv_scale=0.5, bevel_width=0.01)

    # Climbing Bougainvillea & Green Leaf-Card Vines draped over pergola
    bm_boug = bmesh.new()
    bm_fol = bmesh.new()
    for i, vx in enumerate([3.6, 5.5, 7.4, 9.2, 10.8]):
        lib.add_leaf_card_cluster(bm_boug, (vx, -2.6, 3.45), radius=1.15, card_count=10, card_size=0.85, seed=101 + i)
        lib.add_leaf_card_cluster(bm_fol, (vx, -7.2, 3.45), radius=1.10, card_count=9, card_size=0.85, seed=201 + i)
    for bmesh_c, bname, bmat in ((bm_boug, "Avondale_Pergola_Bougainvillea", mat_boug), (bm_fol, "Avondale_Pergola_Greenery", mat_foliage)):
        m = bpy.data.meshes.new(bname)
        bmesh_c.to_mesh(m)
        bmesh_c.free()
        o = bpy.data.objects.new(bname, m)
        o.data.materials.append(bmat)
        lib.link_obj(o, col)

    # 11. Two Forked-Trunk Harare Jacaranda Trees (Leaf-Card Blossom Canopies)
    lib.build_jacaranda_tree(col, "Avondale_Jacaranda_West", (-12.2, -6.5), height=6.8, crown_r=3.3, seed=17)
    lib.build_jacaranda_tree(col, "Avondale_Jacaranda_East", (12.4, -6.0), height=6.4, crown_r=3.1, seed=29)

    # Export compact PBR GLB (strictly <= 2.5 MB)
    out_glb = os.path.join(lib.OUT_MODEL_DIR, "avondale_shopping_arcade.glb")
    lib.export_glb(out_glb)

    # Render 960x540 Cycles AgX preview PNG
    out_png = os.path.join(lib.PREVIEW_DIR, "01_avondale_arcade.png")
    lib.render_cycles_agx_preview(
        out_png,
        cam_loc=(-14.5, -18.5, 6.2),
        cam_target=(0.5, 2.2, 2.8),
        lens=28.0,
        samples=24,
        sun_elev_deg=34.0,
        sun_azim_deg=142.0,
        interior_lights=[
            {"loc": (-10.5, 5.5, 3.1), "energy": 220.0, "color": (1.0, 0.88, 0.68)},
            {"loc": (-3.5, 5.5, 3.1), "energy": 220.0, "color": (1.0, 0.90, 0.72)},
            {"loc": (3.5, 5.5, 3.1), "energy": 240.0, "color": (1.0, 0.84, 0.60)},
            {"loc": (10.5, 5.5, 3.1), "energy": 220.0, "color": (1.0, 0.88, 0.68)},
        ],
    )


if __name__ == "__main__":
    build_avondale_shopping_arcade()
