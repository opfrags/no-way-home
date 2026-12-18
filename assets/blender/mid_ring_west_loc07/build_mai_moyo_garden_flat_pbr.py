"""
LOC-07: Mai Moyo's Garden Flat Interior & Red-Brick Harare Cottage
Exports: assets/models/mid_ring_west_loc07/mai_moyo_garden_flat.glb (<= 2.5 MB)
Preview: 02_mai_moyo_interior.png (960x540 Cycles AgX, 24 samples denoised)

Architectural & Walkability Spec:
  - Authentic Avondale red-brick garden cottage (`11.2m x 7.6m` footprint + shaded front
    veranda/stoep at Y in [-5.8, -3.4], i.e. Godot Z in [+3.4, +5.8]).
  - WIDE OPEN FRONT DOORWAY at Blender Y = -3.4m, X in [-0.85, +0.85] (1.70m clear width,
    2.35m height; Godot Z = +3.4m) with timber front door leaf swung open inward at 105 deg
    so solo AND 2-player co-op CharacterBody3D actors walk straight in & out unimpeded!
  - Exterior: terracotta face-brick masonry, pitched terracotta corrugated roof with deep
    eaves over the front veranda, burglar-barred cottage-pane windows, decorative wrought-iron
    veranda security grille (wide open entrance bay), garden planter boxes with bougainvillea
    & green foliage leaf-cards, wall-mounted ZESA meter box.
  - Cozy Walkable Interior:
      * Glazed ceramic tiled floor + woven Zimbabwean lounge rug.
      * Living room (West): 3-seater linen sofa, matching armchair, mukwa coffee table with
        ceramic teapot & cups, wooden TV stand with television & decoder, framed family
        photos & art prints on cream plastered walls, standing floor lamp.
      * Open-plan Kitchen (East): hardwood lower & upper cabinets, speckled granite counter,
        stainless steel sink & faucet, 4-plate electric/gas stove, white fridge, electric
        kettle, dining table + 2 chairs.
      * ZESA Power Backup Corner (North-East): Wall-mounted 5kVA Hybrid Inverter box with
        crisp backlit status display (`5KVA INVERTER / BATTERY 98%`), heavy DC conduit to
        LiFePO4 floor battery bank, and dedicated wall-mounted Emergency LED Backup Lamp.
"""

import math
import os
import sys
import bpy
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loc07_pbr_lib as lib


def build_mai_moyo_garden_flat():
    col = lib.reset_scene()

    # Materials
    mat_brick = lib.make_repo_pbr_material(
        "moyo_red_brick", "facades/brick_terracotta", tint=(0.90, 0.78, 0.72), normal_strength=0.9
    )
    mat_veranda_tile = lib.make_repo_pbr_material(
        "moyo_veranda_slabs",
        "harare_sidewalk_slabs",
        albedo_file="plaza_albedo.jpg",
        normal_file="plaza_normal.jpg",
        tint=(0.86, 0.74, 0.64),
        normal_strength=0.45,
    )
    mat_roof = lib.make_pbr_solid("moyo_terracotta_roof", (0.34, 0.09, 0.05), roughness=0.70)
    mat_plaster = lib.make_pbr_solid("moyo_warm_plaster", (0.86, 0.81, 0.72), roughness=0.82)
    mat_ceiling = lib.make_pbr_solid("moyo_ceiling_white", (0.90, 0.89, 0.86), roughness=0.85)
    mat_floor_tile = lib.make_repo_pbr_material(
        "moyo_interior_tile",
        "harare_sidewalk_slabs",
        albedo_file="plaza_albedo.jpg",
        normal_file="plaza_normal.jpg",
        tint=(0.76, 0.65, 0.54),
        rough_mult=0.55,
        normal_strength=0.35,
    )
    mat_rug = lib.make_pbr_solid("moyo_woven_rug", (0.42, 0.12, 0.09), roughness=0.92)
    mat_rug_trim = lib.make_pbr_solid("moyo_rug_gold", (0.72, 0.48, 0.12), roughness=0.88)
    mat_mukwa = lib.make_pbr_solid("moyo_mukwa_wood", (0.18, 0.09, 0.04), roughness=0.45)
    mat_pine = lib.make_pbr_solid("moyo_cabinet_wood", (0.34, 0.19, 0.09), roughness=0.48)
    mat_granite = lib.make_pbr_solid("moyo_granite_counter", (0.12, 0.13, 0.14), roughness=0.22, metallic=0.10)
    mat_sofa = lib.make_pbr_solid("moyo_sofa_fabric", (0.13, 0.25, 0.19), roughness=0.88)
    mat_cushion = lib.make_pbr_solid("moyo_cushion_ochre", (0.82, 0.56, 0.18), roughness=0.85)
    mat_iron = lib.make_pbr_solid("moyo_burglar_iron", (0.10, 0.11, 0.12), roughness=0.40, metallic=0.78)
    mat_steel = lib.make_pbr_solid("moyo_stainless_steel", (0.76, 0.78, 0.80), roughness=0.22, metallic=0.90)
    mat_appliance = lib.make_pbr_solid("moyo_white_enamel", (0.90, 0.91, 0.92), roughness=0.25)
    mat_tv_screen = lib.make_pbr_solid("moyo_tv_screen", (0.04, 0.05, 0.07), roughness=0.10, metallic=0.15)
    mat_ceramic = lib.make_pbr_solid("moyo_ceramic_tea", (0.94, 0.92, 0.86), roughness=0.18)
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.82, 0.92, 0.95), alpha=0.18)
    mat_inverter_body = lib.make_pbr_solid("moyo_inverter_chassis", (0.88, 0.90, 0.92), roughness=0.35, metallic=0.30)
    mat_battery_body = lib.make_pbr_solid("moyo_lifepo4_bank", (0.14, 0.18, 0.24), roughness=0.45, metallic=0.40)
    mat_cable_red = lib.make_pbr_solid("moyo_dc_red", (0.78, 0.10, 0.08), roughness=0.50)
    mat_em_lamp = lib.make_pbr_solid(
        "moyo_emergency_led", (0.96, 0.98, 1.0), roughness=0.18, emission=(0.88, 0.96, 1.0), emission_strength=3.2
    )
    mat_warm_shade = lib.make_pbr_solid(
        "moyo_lamp_shade", (0.98, 0.88, 0.66), roughness=0.55, emission=(1.0, 0.82, 0.50), emission_strength=1.8
    )
    mat_boug = lib.make_leaf_card_material(
        "moyo_bougainvillea", base_rgb=(0.74, 0.10, 0.40), tip_rgb=(0.94, 0.24, 0.56), seed=51
    )
    mat_fern = lib.make_leaf_card_material(
        "moyo_garden_ferns", base_rgb=(0.14, 0.38, 0.16), tip_rgb=(0.30, 0.56, 0.24), seed=57
    )

    # Crisp signage/labels
    mat_inverter_lcd = lib.make_sign_material(
        "moyo_inverter_lcd",
        ["5KVA SOLAR", "BAT 98% OK"],
        bg_rgb=(0.04, 0.18, 0.26),
        fg_rgb=(0.35, 0.98, 0.65),
        accent_rgb=(0.20, 0.72, 0.92),
        width=256,
        height=128,
        emit_from_albedo=1.35,
    )
    mat_photo_1 = lib.make_sign_material(
        "moyo_family_photo",
        ["AVONDALE", "1994"],
        bg_rgb=(0.32, 0.24, 0.18),
        fg_rgb=(0.95, 0.88, 0.74),
        accent_rgb=(0.76, 0.58, 0.34),
        width=256,
        height=192,
        emit_from_albedo=0.0,
    )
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

    # 1. Floor Slabs (Interior floor top at Z=0.08m; Front veranda stoep at Y in [-5.8, -3.4], Z=0.05m)
    bm_ver = bmesh.new()
    lib.add_box(bm_ver, (0.0, -4.65, 0.025), (11.6, 2.55, 0.05))
    # Front approach step at Y = -6.05
    lib.add_box(bm_ver, (0.0, -6.08, 0.015), (3.2, 0.42, 0.03))
    lib.finalize_bmesh(bm_ver, "MaiMoyo_Veranda_Floor", mat_veranda_tile, col, uv_scale=0.4)

    bm_fl = bmesh.new()
    lib.add_box(bm_fl, (0.0, 0.4, 0.04), (11.2, 7.6, 0.08))
    lib.finalize_bmesh(bm_fl, "MaiMoyo_Interior_Tile_Floor", mat_floor_tile, col, uv_scale=0.6)

    # 2. Red-Brick Exterior Shell (with wide 1.70m OPEN doorway on South wall Y=-3.4, X in [-0.85, 0.85])
    # Interior bounds: X in [-5.4, +5.4], Y in [-3.3, +4.0], ceiling at Z = 3.15m
    bm_brick = bmesh.new()
    # South front wall (left segment X in [-5.6, -0.85], right segment X in [0.85, 5.6], lintel above door Z in [2.43, 3.25])
    # Left segment has cottage-pane window cutout at X in [-4.0, -2.0], Z in [1.0, 2.35]
    lib.add_box(bm_brick, (-4.8, -3.4, 1.64), (1.6, 0.26, 3.22))
    lib.add_box(bm_brick, (-1.425, -3.4, 1.64), (1.15, 0.26, 3.22))
    lib.add_box(bm_brick, (-3.0, -3.4, 0.52), (2.0, 0.26, 0.98))
    lib.add_box(bm_brick, (-3.0, -3.4, 2.80), (2.0, 0.26, 0.90))
    # Above open front doorway (X in [-0.85, 0.85], Z in [2.43, 3.25])
    lib.add_box(bm_brick, (0.0, -3.4, 2.84), (1.72, 0.26, 0.82))
    # Right segment has kitchen front window cutout at X in [2.0, 4.0], Z in [1.05, 2.35]
    lib.add_box(bm_brick, (1.425, -3.4, 1.64), (1.15, 0.26, 3.22))
    lib.add_box(bm_brick, (4.8, -3.4, 1.64), (1.6, 0.26, 3.22))
    lib.add_box(bm_brick, (3.0, -3.4, 0.54), (2.0, 0.26, 1.02))
    lib.add_box(bm_brick, (3.0, -3.4, 2.80), (2.0, 0.26, 0.90))

    # North rear wall (Y = +4.1, with rear garden window at X in [-1.2, 1.2], Z in [1.1, 2.35])
    lib.add_box(bm_brick, (-3.4, 4.1, 1.64), (4.4, 0.26, 3.22))
    lib.add_box(bm_brick, (3.4, 4.1, 1.64), (4.4, 0.26, 3.22))
    lib.add_box(bm_brick, (0.0, 4.1, 0.56), (2.4, 0.26, 1.08))
    lib.add_box(bm_brick, (0.0, 4.1, 2.80), (2.4, 0.26, 0.90))

    # West wall (X = -5.5, with side lounge window Y in [-0.6, 1.2], Z in [1.05, 2.35])
    lib.add_box(bm_brick, (-5.5, -2.0, 1.64), (0.26, 2.8, 3.22))
    lib.add_box(bm_brick, (-5.5, 2.65, 1.64), (0.26, 2.9, 3.22))
    lib.add_box(bm_brick, (-5.5, 0.3, 0.54), (0.26, 1.8, 1.02))
    lib.add_box(bm_brick, (-5.5, 0.3, 2.80), (0.26, 1.8, 0.90))

    # East wall (X = +5.5, solid face-brick)
    lib.add_box(bm_brick, (5.5, 0.35, 1.64), (0.26, 7.6, 3.22))

    # Front veranda brick corner piers & dwarf planter walls (leaving center entrance X in [-1.8, +1.8] WIDE OPEN!)
    for px in (-5.45, -1.95, 1.95, 5.45):
        lib.add_box(bm_brick, (px, -5.65, 1.56), (0.38, 0.38, 3.08))
    # Low dwarf walls on left/right veranda bays
    lib.add_box(bm_brick, (-3.70, -5.65, 0.42), (3.15, 0.24, 0.78))
    lib.add_box(bm_brick, (3.70, -5.65, 0.42), (3.15, 0.24, 0.78))
    # Front garden brick flowerbeds outside veranda
    lib.add_box(bm_brick, (-3.70, -6.18, 0.24), (3.4, 0.72, 0.44))
    lib.add_box(bm_brick, (3.70, -6.18, 0.24), (3.4, 0.72, 0.44))
    lib.finalize_bmesh(bm_brick, "MaiMoyo_RedBrick_Walls", mat_brick, col, uv_scale=0.5, bevel_width=0.012)

    # 3. Interior Warm Cream Plastered Lining + Partial Kitchen Divider Wing Wall + Ceiling
    bm_pl = bmesh.new()
    # Thin interior plaster skins (seamless around rear window)
    lib.add_box(bm_pl, (-3.3, 3.94, 1.62), (4.22, 0.05, 3.08))
    lib.add_box(bm_pl, (3.3, 3.94, 1.62), (4.22, 0.05, 3.08))
    lib.add_box(bm_pl, (0.0, 3.94, 0.56), (2.44, 0.05, 1.02))
    lib.add_box(bm_pl, (0.0, 3.94, 2.78), (2.44, 0.05, 0.80))
    lib.add_box(bm_pl, (5.34, 0.35, 1.62), (0.05, 7.2, 3.08))
    lib.add_box(bm_pl, (-5.34, -2.0, 1.62), (0.05, 2.6, 3.08))
    lib.add_box(bm_pl, (-5.34, 2.65, 1.62), (0.05, 2.7, 3.08))
    # Low breakfast-bar peninsula stub separating lounge & kitchen at X = 1.65, Y in [1.2, 3.9] (keeps Y in [-3.2, 1.1] wide open!)
    lib.add_box(bm_pl, (1.65, 2.65, 0.58), (0.20, 2.6, 1.04))
    lib.finalize_bmesh(bm_pl, "MaiMoyo_Interior_Plaster", mat_plaster, col, uv_scale=0.4)

    bm_ceil = bmesh.new()
    lib.add_box(bm_ceil, (0.0, 0.35, 3.18), (11.1, 7.4, 0.08))
    # Veranda eaves soffit
    lib.add_box(bm_ceil, (0.0, -4.65, 3.08), (11.5, 2.4, 0.08))
    lib.finalize_bmesh(bm_ceil, "MaiMoyo_Ceiling_Soffit", mat_ceiling, col)

    # 4. Pitched Terracotta Roof (covers both cottage & veranda seamlessly)
    bm_roof = bmesh.new()
    lib.add_pitched_roof_hip(bm_roof, 0.0, -0.75, 3.16, 11.4, 10.2, 2.25, overhang=0.55)
    lib.finalize_bmesh(bm_roof, "MaiMoyo_Pitched_Roof", mat_roof, col, uv_scale=0.55)

    # 5. Burglar Bars, Cottage-Pane Windows, Veranda Security Grille, Open Timber Door
    bm_iron = bmesh.new()
    bm_glass = bmesh.new()
    # Front South windows (X=-3.0 and X=+3.0) + North rear window (X=0.0, Y=4.1)
    for wx, wy, ww in ((-3.0, -3.4, 2.0), (3.0, -3.4, 2.0), (0.0, 4.1, 2.4)):
        # Frame + cottage mullions + burglar bars
        for dx in (-ww * 0.5, -ww * 0.17, ww * 0.17, ww * 0.5):
            lib.add_box(bm_iron, (wx + dx, wy, 1.68), (0.045, 0.08, 1.34))
        for dz in (1.03, 1.48, 1.92, 2.34):
            lib.add_box(bm_iron, (wx, wy, dz), (ww, 0.08, 0.04))
        # Exterior burglar bar horizontals (3 security bars)
        for bz in (1.26, 1.68, 2.10):
            lib.add_cylinder(bm_iron, (wx, wy - 0.11 if wy < 0 else wy + 0.11, bz), 0.012, ww - 0.06, segments=6, rot_euler=(0.0, math.pi * 0.5, 0.0))
        lib.add_box(bm_glass, (wx, wy, 1.68), (ww - 0.06, 0.02, 1.28))

    # West lounge window (X=-5.5, Y=0.3)
    for dy in (-0.9, -0.3, 0.3, 0.9):
        lib.add_box(bm_iron, (-5.5, 0.3 + dy, 1.68), (0.08, 0.045, 1.34))
    for dz in (1.03, 1.68, 2.34):
        lib.add_box(bm_iron, (-5.5, 0.3, dz), (0.08, 1.8, 0.04))
    lib.add_box(bm_glass, (-5.5, 0.3, 1.68), (0.02, 1.74, 1.28))

    # Veranda wrought-iron security grille panels on left & right bays ONLY (center X in [-1.85, +1.85] completely open!)
    for side in (-1.0, 1.0):
        cx = side * 3.70
        for b_i in range(9):
            bx = cx - 1.4 + b_i * 0.35
            lib.add_cylinder(bm_iron, (bx, -5.65, 1.92), 0.014, 2.18, segments=6)
        for hz in (0.85, 1.92, 2.98):
            lib.add_box(bm_iron, (cx, -5.65, hz), (3.12, 0.035, 0.035))
    # Exterior ZESA meter box on front veranda wall (X=1.35, Y=-3.56)
    lib.add_box(bm_iron, (1.35, -3.56, 1.65), (0.34, 0.16, 0.44))
    lib.finalize_bmesh(bm_iron, "MaiMoyo_BurglarBars_Grille", mat_iron, col)
    lib.finalize_bmesh(bm_glass, "MaiMoyo_Window_Glass", mat_glass, col)

    # Open Timber Front Door Frame + Swung-Open Door Leaf (hinged at X=-0.85, Y=-3.4, swung inward 105 deg!)
    bm_wood = bmesh.new()
    lib.add_box(bm_wood, (-0.85, -3.4, 1.26), (0.09, 0.28, 2.38))
    lib.add_box(bm_wood, (0.85, -3.4, 1.26), (0.09, 0.28, 2.38))
    lib.add_box(bm_wood, (0.0, -3.4, 2.42), (1.78, 0.28, 0.09))
    # Door leaf swung open against left interior wall (totally clear of walk-in path X in [-0.7, +0.7]!)
    lib.add_box(bm_wood, (-1.05, -2.55, 1.24), (0.06, 1.05, 2.28), rot_euler=(0.0, 0.0, -0.22))

    # Living Room Mukwa Furniture (West side: X in [-4.9, -0.8], Y in [-1.5, 3.2])
    # Coffee table at (-2.7, 0.6)
    lib.add_box(bm_wood, (-2.7, 0.6, 0.52), (1.28, 0.72, 0.06))
    for lx in (-0.54, 0.54):
        for ly in (-0.28, 0.28):
            lib.add_box(bm_wood, (-2.7 + lx, 0.6 + ly, 0.28), (0.07, 0.07, 0.44))
    # TV console cabinet along North-West wall at (-2.7, 3.55)
    lib.add_box(bm_wood, (-2.7, 3.55, 0.44), (1.85, 0.52, 0.72))
    # Dining table + 2 chairs in South-East dining nook at (3.6, -1.6)
    lib.add_box(bm_wood, (3.6, -1.5, 0.80), (1.35, 0.90, 0.06))
    for lx in (-0.56, 0.56):
        for ly in (-0.34, 0.34):
            lib.add_box(bm_wood, (3.6 + lx, -1.5 + ly, 0.42), (0.07, 0.07, 0.72))
    for cy_off, sgn in ((-0.72, -1.0), (0.72, 1.0)):
        lib.add_box(bm_wood, (3.6, -1.5 + cy_off, 0.50), (0.46, 0.44, 0.06))
        lib.add_box(bm_wood, (3.6, -1.5 + cy_off + sgn * 0.20, 0.78), (0.46, 0.06, 0.52))
        lib.add_box(bm_wood, (3.6, -1.5 + cy_off, 0.28), (0.40, 0.38, 0.40))
    # Veranda wooden porch chair (left side X=-3.6, Y=-4.5)
    lib.add_box(bm_wood, (-3.6, -4.5, 0.48), (0.64, 0.60, 0.08))
    lib.add_box(bm_wood, (-3.6, -4.22, 0.82), (0.64, 0.08, 0.64))
    lib.add_box(bm_wood, (-3.6, -4.5, 0.26), (0.56, 0.52, 0.40))
    # Standing lamp pole in NW corner (-4.6, 3.2)
    lib.add_cylinder(bm_wood, (-4.6, 3.2, 0.88), 0.03, 1.60, segments=8)
    lib.add_cylinder(bm_wood, (-4.6, 3.2, 0.11), 0.22, 0.06, segments=12)
    lib.finalize_bmesh(bm_wood, "MaiMoyo_Mukwa_Furniture", mat_mukwa, col, uv_scale=0.6, bevel_width=0.008)

    # 6. Cozy Sofa, Armchair, Cushions & Woven Rug
    bm_sofa = bmesh.new()
    # 3-seater sofa along West wall at (-4.55, 0.6) facing East
    lib.add_box(bm_sofa, (-4.55, 0.6, 0.36), (0.92, 2.25, 0.46))
    lib.add_box(bm_sofa, (-4.92, 0.6, 0.78), (0.24, 2.25, 0.62))
    lib.add_box(bm_sofa, (-4.55, -0.46, 0.58), (0.92, 0.20, 0.42))
    lib.add_box(bm_sofa, (-4.55, 1.66, 0.58), (0.92, 0.20, 0.42))
    # Armchair angled at (-2.7, -1.45) facing North
    lib.add_box(bm_sofa, (-2.7, -1.45, 0.36), (0.95, 0.88, 0.46))
    lib.add_box(bm_sofa, (-2.7, -1.80, 0.78), (0.95, 0.22, 0.60))
    lib.finalize_bmesh(bm_sofa, "MaiMoyo_Lounge_Sofa", mat_sofa, col, bevel_width=0.03)

    bm_cush = bmesh.new()
    for cy in (-0.05, 0.60, 1.25):
        lib.add_box(bm_cush, (-4.62, cy, 0.74), (0.22, 0.44, 0.38), rot_euler=(0.0, 0.18, 0.0))
    lib.add_box(bm_cush, (-2.7, -1.52, 0.74), (0.44, 0.22, 0.36), rot_euler=(-0.18, 0.0, 0.0))
    lib.finalize_bmesh(bm_cush, "MaiMoyo_Sofa_Cushions", mat_cushion, col, bevel_width=0.03)

    bm_rug = bmesh.new()
    lib.add_box(bm_rug, (-2.8, 0.6, 0.095), (2.9, 2.3, 0.025))
    lib.finalize_bmesh(bm_rug, "MaiMoyo_Lounge_Rug", mat_rug, col)
    bm_rt = bmesh.new()
    lib.add_box(bm_rt, (-2.8, 0.6, 0.092), (3.12, 2.52, 0.020))
    lib.finalize_bmesh(bm_rt, "MaiMoyo_Lounge_Rug_Border", mat_rug_trim, col)

    # 7. Television, Decoder, Teapot & Lampshade
    bm_tv = bmesh.new()
    lib.add_box(bm_tv, (-2.7, 3.55, 1.24), (1.12, 0.08, 0.66))
    lib.add_box(bm_tv, (-2.7, 3.55, 0.85), (0.38, 0.22, 0.08))
    lib.add_box(bm_tv, (-2.1, 3.42, 0.84), (0.32, 0.20, 0.06))  # DSTV decoder
    lib.finalize_bmesh(bm_tv, "MaiMoyo_TV_Decoder", mat_tv_screen, col)

    bm_tea = bmesh.new()
    lib.add_cylinder(bm_tea, (-2.7, 0.6, 0.66), 0.11, 0.20, segments=10)  # Teapot
    lib.add_cylinder(bm_tea, (-2.38, 0.45, 0.60), 0.05, 0.10, segments=8)  # Mug 1
    lib.add_cylinder(bm_tea, (-2.95, 0.72, 0.60), 0.05, 0.10, segments=8)  # Mug 2
    lib.finalize_bmesh(bm_tea, "MaiMoyo_Tea_Service", mat_ceramic, col, smooth=True)

    bm_shade = bmesh.new()
    lib.add_cone(bm_shade, (-4.6, 3.2, 1.72), 0.26, 0.16, 0.34, segments=14, cap_ends=False)
    # Central ceiling pendant bowl
    lib.add_cone(bm_shade, (-1.8, 0.6, 2.86), 0.28, 0.12, 0.22, segments=14)
    lib.finalize_bmesh(bm_shade, "MaiMoyo_Lampshades", mat_warm_shade, col, smooth=True)

    # 8. Open-Plan Kitchen (East side: X in [2.1, 5.2], Y in [0.6, 3.85])
    bm_cab = bmesh.new()
    # L-shaped base cabinets along East wall (X=4.95, Y in [0.7, 3.8]) & North kitchen wall (X in [2.2, 4.5], Y=3.55)
    lib.add_box(bm_cab, (4.92, 2.25, 0.48), (0.68, 3.1, 0.84))
    lib.add_box(bm_cab, (3.25, 3.56, 0.48), (2.2, 0.68, 0.84))
    # Upper wall cupboards along East wall
    lib.add_box(bm_cab, (5.05, 2.15, 2.18), (0.42, 2.6, 0.76))
    lib.finalize_bmesh(bm_cab, "MaiMoyo_Kitchen_Cabinets", mat_pine, col, bevel_width=0.008)

    bm_gran = bmesh.new()
    lib.add_box(bm_gran, (4.90, 2.25, 0.93), (0.74, 3.18, 0.07))
    lib.add_box(bm_gran, (3.25, 3.54, 0.93), (2.28, 0.74, 0.07))
    # Breakfast bar top
    lib.add_box(bm_gran, (1.65, 2.65, 1.13), (0.48, 2.68, 0.07))
    lib.finalize_bmesh(bm_gran, "MaiMoyo_Granite_Counters", mat_granite, col, bevel_width=0.008)

    bm_app = bmesh.new()
    # White refrigerator at (4.85, 0.20)
    lib.add_box(bm_app, (4.88, 0.20, 0.98), (0.72, 0.76, 1.80))
    # 4-plate freestanding stove at (2.15, 3.55)
    lib.add_box(bm_app, (2.20, 3.55, 0.52), (0.68, 0.68, 0.90))
    lib.finalize_bmesh(bm_app, "MaiMoyo_Kitchen_Appliances", mat_appliance, col, bevel_width=0.015)

    bm_ss = bmesh.new()
    # Stainless sink basin & faucet at (4.90, 2.40) + electric kettle at (4.82, 1.25)
    lib.add_box(bm_ss, (4.90, 2.40, 0.98), (0.52, 0.78, 0.04))
    lib.add_cylinder(bm_ss, (5.12, 2.40, 1.15), 0.02, 0.30, segments=8)
    lib.add_cylinder(bm_ss, (4.82, 1.25, 1.10), 0.10, 0.24, segments=10)
    # Stove hotplates
    for px in (-0.15, 0.15):
        for py in (-0.15, 0.15):
            lib.add_cylinder(bm_ss, (2.20 + px, 3.55 + py, 0.985), 0.09, 0.025, segments=10)
    lib.finalize_bmesh(bm_ss, "MaiMoyo_Sink_Kettle_Steel", mat_steel, col, smooth=True)

    # 9. ZESA Hybrid Solar/Battery Inverter Box + LiFePO4 Bank + Emergency LED Lamp
    # Mounted cleanly on North kitchen wall at (2.85, 3.84) — hero-visible from doorway & lounge!
    bm_inv = bmesh.new()
    lib.add_box(bm_inv, (2.85, 3.84, 1.82), (0.56, 0.20, 0.64))
    lib.finalize_bmesh(bm_inv, "MaiMoyo_Inverter_Box", mat_inverter_body, col, bevel_width=0.012)

    # Backlit inverter LCD panel facing South (-Y) toward doorway & lounge
    lib.add_sign_panel(col, "MaiMoyo_Inverter_LCD", (2.85, 3.73, 1.88), 0.40, 0.22, mat_inverter_lcd, yaw_rad=0.0, thickness=0.015)

    bm_bat = bmesh.new()
    lib.add_box(bm_bat, (2.85, 3.65, 1.18), (0.62, 0.34, 0.44))
    lib.finalize_bmesh(bm_bat, "MaiMoyo_LiFePO4_Battery", mat_battery_body, col, bevel_width=0.01)

    bm_cab_r = bmesh.new()
    lib.add_cylinder(bm_cab_r, (2.72, 3.82, 1.48), 0.016, 0.34, segments=6)
    lib.add_cylinder(bm_cab_r, (2.98, 3.82, 1.48), 0.016, 0.34, segments=6)
    lib.finalize_bmesh(bm_cab_r, "MaiMoyo_Inverter_Cables", mat_cable_red, col)

    bm_em = bmesh.new()
    # Wall-mounted Emergency LED backup batten above inverter + above rear window
    lib.add_box(bm_em, (2.85, 3.88, 2.58), (0.76, 0.10, 0.09))
    lib.add_box(bm_em, (0.0, 3.88, 2.62), (0.85, 0.10, 0.08))
    lib.finalize_bmesh(bm_em, "MaiMoyo_Emergency_LED_Lamps", mat_em_lamp, col)

    # 10. Framed Family Photos on Interior Wall + Exterior Flat 2A Brass Plaque
    lib.add_sign_panel(col, "MaiMoyo_FamilyPhoto_1", (-5.28, 2.35, 1.72), 0.56, 0.44, mat_photo_1, yaw_rad=math.pi * 0.5, thickness=0.03, frame_mat=mat_mukwa)
    lib.add_sign_panel(col, "MaiMoyo_FamilyPhoto_2", (-1.85, 3.88, 1.78), 0.52, 0.40, mat_photo_1, yaw_rad=0.0, thickness=0.03, frame_mat=mat_mukwa)
    lib.add_sign_panel(col, "MaiMoyo_DoorPlaque", (1.25, -3.55, 2.15), 0.46, 0.24, mat_flat_plaque, yaw_rad=0.0, thickness=0.025, frame_mat=mat_mukwa)

    # 11. Front Garden Planter Foliage (Bougainvillea & Ferns — leaf-cards)
    bm_bg = bmesh.new()
    bm_fn = bmesh.new()
    for sx in (-4.4, -3.0, 3.0, 4.4):
        lib.add_leaf_card_cluster(bm_bg, (sx, -6.15, 0.95), radius=0.65, card_count=9, card_size=0.58, seed=71 + int(abs(sx) * 10))
        lib.add_leaf_card_cluster(bm_fn, (sx, -6.15, 0.65), radius=0.58, card_count=8, card_size=0.52, seed=91 + int(abs(sx) * 10))
    for bm_c, nm, mt in ((bm_bg, "MaiMoyo_Garden_Bougainvillea", mat_boug), (bm_fn, "MaiMoyo_Garden_Ferns", mat_fern)):
        m = bpy.data.meshes.new(nm)
        bm_c.to_mesh(m)
        bm_c.free()
        o = bpy.data.objects.new(nm, m)
        o.data.materials.append(mt)
        lib.link_obj(o, col)

    # Export compact PBR GLB (strictly <= 2.5 MB)
    out_glb = os.path.join(lib.OUT_MODEL_DIR, "mai_moyo_garden_flat.glb")
    lib.export_glb(out_glb)

    # Render 960x540 Cycles AgX Interior Preview (wide framing of lounge sofa, TV, kitchen, & 5kVA solar inverter!)
    out_png = os.path.join(lib.PREVIEW_DIR, "02_mai_moyo_interior.png")
    lib.render_cycles_agx_preview(
        out_png,
        cam_loc=(1.15, -3.10, 1.56),
        cam_target=(-0.85, 1.55, 1.12),
        lens=17.5,
        samples=24,
        sun_elev_deg=26.0,
        sun_azim_deg=155.0,
        interior_lights=[
            {"loc": (-2.0, 0.6, 2.72), "energy": 300.0, "color": (1.0, 0.85, 0.62), "radius": 0.45},
            {"loc": (3.1, 1.5, 2.72), "energy": 250.0, "color": (0.98, 0.92, 0.82), "radius": 0.45},
            {"loc": (2.85, 3.2, 2.45), "energy": 140.0, "color": (0.82, 0.96, 1.0), "radius": 0.30},
            {"loc": (-4.5, 3.1, 1.65), "energy": 150.0, "color": (1.0, 0.80, 0.48), "radius": 0.25},
        ],
    )


if __name__ == "__main__":
    build_mai_moyo_garden_flat()
