"""
LOC-07: Avondale Shopping Centre Arcade, Rooftop Flea Market & Clock Pavilion Plaza (v2 Real-Reference Photoreal)
Exports: assets/models/mid_ring_west_loc07/avondale_shopping_arcade.glb (<= 2.4 MB)
Preview: 01_avondale_arcade.png (1280x720 Cycles AgX, 48 samples denoised, grounded Harare site)

Real-Reference Harare Architectural Upgrades (matching SBM Architects Avondale Shopping Centre ref):
  - Authentic horizontal silver/white extruded aluminum louvered fascia cladding bands wrapping
    the upper parapet (front + side returns) with recessed dark gaps revealing red face-brick behind.
  - Square raw-concrete colonnade columns with chamfered corners & kick-bases paired with classic
    Harare red face-brick piers, stall-risers, and upper masonry.
  - Angled & vertical galvanized steel flagpoles mounted onto the louvered fascia flying gently
    waved 3D Zimbabwean & Avondale commercial flags.
  - Alternating black-and-white painted Harare kerbstone islands bordering the covered walkway
    and dusty highveld tarmac/paving forecourt.
  - Recessed crystal-clear (Alpha=0.08) multi-pane retail shopfronts with upper security transom
    grilles revealing warm LED-lit shelves, produce, pharmacy cross, espresso bar & Shona sculptures.
  - 512px ribbed Spanish terracotta clay tile PBR roofs (slope-aligned UVs + weathered roughness +
    normal) with half-barrel ridge/hip caps, charcoal fascia boards, galvanized gutters & downpipes.
  - Bell-cast octagonal Clock Pavilion with 4 Roman-numeral clock faces, 3D brass bezels & hands.
  - Crisp 3D extruded DejaVuSans-Bold.ttf corporate/retail signage proud on the silver louver fascia.
  - Crooked furrowed-bark Jacaranda trees with dense 3-tone violet/lilac/fern-green leaf cards.
"""

import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Euler

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loc07_pbr_lib as lib


def _add_clock_dial_disc(col, name, center, radius, mat, facing="S"):
    """Creates a clean UV-mapped circular clock face disc (0..1 front dial UVs)."""
    bm = bmesh.new()
    segs = 28
    uv_layer = bm.loops.layers.uv.verify()
    cx, cy, cz = center
    c_vert = bm.verts.new((0.0, 0.0, 0.0))
    ring = []
    for i in range(segs):
        ang = (i / float(segs)) * math.tau
        ring.append(bm.verts.new((math.cos(ang) * radius, 0.0, math.sin(ang) * radius)))
    for i in range(segs):
        v1 = ring[i]
        v2 = ring[(i + 1) % segs]
        f = bm.faces.new((c_vert, v1, v2))
        for loop in f.loops:
            co = loop.vert.co
            u = 0.5 + (co.x / (radius * 2.0))
            v = 0.5 + (co.z / (radius * 2.0))
            loop[uv_layer].uv = (u, v)

    yaw_map = {"S": 0.0, "E": math.pi * 0.5, "N": math.pi, "W": -math.pi * 0.5}
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.location = Vector((cx, cy, cz))
    obj.rotation_euler = Euler((0.0, 0.0, yaw_map[facing]), "XYZ")
    lib.link_obj(obj, col)
    return obj


def _add_waving_flag(col, name, hoist_top, width, height, yaw_rad, tilt_rad, mat, segs_u=8):
    """Adds a gently billowing 3D fabric flag with clean 0..1 UVs attached to a flagpole."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    rows = 3
    grid = []
    for r in range(rows + 1):
        v_norm = r / float(rows)
        row_v = []
        for c in range(segs_u + 1):
            u_norm = c / float(segs_u)
            lx = u_norm * width
            lz = -v_norm * height - 0.08 * (u_norm ** 1.4) * height
            ly = math.sin(u_norm * math.pi * 2.1 + v_norm * 0.7) * 0.09 * u_norm
            row_v.append(bm.verts.new((lx, ly, lz)))
        grid.append(row_v)

    for r in range(rows):
        for c in range(segs_u):
            v00 = grid[r][c]
            v10 = grid[r][c + 1]
            v11 = grid[r + 1][c + 1]
            v01 = grid[r + 1][c]
            f = bm.faces.new((v00, v10, v11, v01))
            u0, u1 = c / float(segs_u), (c + 1) / float(segs_u)
            v0, v1 = 1.0 - (r / float(rows)), 1.0 - ((r + 1) / float(rows))
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv

    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    obj.location = Vector(hoist_top)
    obj.rotation_euler = Euler((tilt_rad, 0.0, yaw_rad), "XYZ")
    lib.link_obj(obj, col)
    return obj


def build_avondale_shopping_arcade():
    col = lib.reset_scene()

    # Core Harare PBR Materials (compact 384-512px cached JPEGs -> GLB strictly <= 2.4 MB)
    mat_brick = lib.make_repo_pbr_material(
        "avondale_brick", "facades/brick_terracotta", tint=(0.90, 0.80, 0.73), normal_strength=0.92
    )
    mat_sandstone = lib.make_repo_pbr_material(
        "avondale_sandstone", "facades/sandstone", tint=(0.96, 0.91, 0.83), normal_strength=0.65
    )
    mat_concrete_col = lib.make_raw_concrete_column_pbr("avondale_raw_concrete_col", seed=89)
    mat_louver_alu = lib.make_louvered_aluminum_pbr("avondale_louver_aluminum", seed=93)
    mat_plaza = lib.make_repo_pbr_material(
        "avondale_plaza_slabs",
        "harare_sidewalk_slabs",
        albedo_file="plaza_albedo.jpg",
        normal_file="plaza_normal.jpg",
        roughness_file="plaza_roughness.jpg",
        tint=(0.94, 0.89, 0.81),
        normal_strength=0.55,
        include_roughness_map=True,
    )
    mat_dusty_tarmac = lib.make_repo_pbr_material(
        "avondale_dusty_asphalt",
        "asphalt_harare",
        tint=(0.98, 0.88, 0.74),
        rough_mult=1.18,
        normal_strength=0.65,
    )
    mat_kerb = lib.make_repo_pbr_material(
        "avondale_kerb", "kerb_stone", tint=(0.92, 0.89, 0.84), normal_strength=0.62
    )
    mat_kerb_white = lib.make_pbr_solid("avondale_kerb_paint_white", (0.88, 0.86, 0.80), roughness=0.72)
    mat_kerb_black = lib.make_pbr_solid("avondale_kerb_paint_black", (0.07, 0.07, 0.08), roughness=0.76)

    mat_terracotta = lib.make_terracotta_tile_pbr("avondale_terracotta_tiles", seed=17)
    mat_ridge_clay = lib.make_pbr_solid("avondale_ridge_terracotta", (0.36, 0.12, 0.06), roughness=0.66)
    mat_galv = lib.make_pbr_solid("avondale_galvanized_steel", (0.62, 0.65, 0.68), roughness=0.32, metallic=0.86)
    mat_dark_steel = lib.make_pbr_solid("avondale_charcoal_steel", (0.08, 0.09, 0.10), roughness=0.36, metallic=0.78)
    mat_timber = lib.make_mukwa_wood_pbr("avondale_mukwa_timber", base_rgb=(0.24, 0.12, 0.055), roughness=0.44)
    mat_plaster_int = lib.make_repo_pbr_material(
        "avondale_interior_plaster", "facades/modern_concrete", tint=(0.98, 0.95, 0.88), rough_mult=1.1, normal_strength=0.22, max_dim=256
    )
    mat_tile_floor = lib.make_ceramic_kitchen_tile_pbr(
        "avondale_shop_floor", tiles_per_side=4, base_rgb=(0.86, 0.82, 0.74), base_rough=0.26, seed=83
    )
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.86, 0.94, 0.97), alpha=0.08)

    # Lighting, Clock, Flags & Metallic accents
    mat_led_strip = lib.make_pbr_solid(
        "avondale_warm_led_strip", (1.0, 0.92, 0.76), roughness=0.18, emission=(1.0, 0.86, 0.60), emission_strength=4.8
    )
    mat_pharm_cross = lib.make_pbr_solid(
        "avondale_pharmacy_cross", (0.12, 0.86, 0.42), roughness=0.2, emission=(0.14, 0.92, 0.44), emission_strength=3.2
    )
    mat_clock_dial = lib.make_clock_face_pbr("avondale_roman_clock_face")
    mat_brass = lib.make_pbr_solid("avondale_antique_brass", (0.78, 0.58, 0.20), roughness=0.24, metallic=0.92)
    mat_clock_hand = lib.make_pbr_solid("avondale_clock_hands_black", (0.04, 0.04, 0.05), roughness=0.28, metallic=0.72)
    mat_flag_zim = lib.make_zimbabwe_flag_material("avondale_flag_zimbabwe", variant="zimbabwe")
    mat_flag_blue = lib.make_zimbabwe_flag_material("avondale_flag_commercial_blue", variant="harare_blue")
    mat_flag_green = lib.make_zimbabwe_flag_material("avondale_flag_commercial_green", variant="harare_green")

    # 3D Signage board & lettering materials (bold corporate/retail lightboxes mounted on louvers!)
    mat_sign_board_green = lib.make_pbr_solid("sign_board_freshmart", (0.04, 0.18, 0.10), roughness=0.34, metallic=0.12)
    mat_sign_board_blue = lib.make_pbr_solid("sign_board_pharmacy", (0.06, 0.14, 0.34), roughness=0.34, metallic=0.12)
    mat_sign_board_crimson = lib.make_pbr_solid("sign_board_cafenush", (0.28, 0.06, 0.06), roughness=0.34, metallic=0.12)
    mat_sign_board_charcoal = lib.make_pbr_solid("sign_board_curio", (0.08, 0.09, 0.11), roughness=0.34, metallic=0.15)
    mat_sign_case_white = lib.make_pbr_solid("sign_lightbox_casing", (0.90, 0.91, 0.92), roughness=0.32, metallic=0.35)
    mat_letter_cream = lib.make_pbr_solid(
        "sign_letter_cream", (0.98, 0.96, 0.90), roughness=0.22, metallic=0.06, emission=(0.98, 0.95, 0.88), emission_strength=0.38
    )
    mat_letter_gold = lib.make_pbr_solid(
        "sign_letter_gold", (0.96, 0.76, 0.16), roughness=0.24, metallic=0.55, emission=(0.96, 0.76, 0.16), emission_strength=0.32
    )
    mat_letter_mint = lib.make_pbr_solid(
        "sign_letter_mint", (0.28, 0.92, 0.62), roughness=0.24, metallic=0.08, emission=(0.24, 0.88, 0.58), emission_strength=0.36
    )

    # Shop interior wares & rooftop flea market woven canopies
    mat_canopy_green = lib.make_fabric_pbr("flea_canopy_green", (0.10, 0.40, 0.22), roughness=0.86, seed=11)
    mat_canopy_gold = lib.make_fabric_pbr("flea_canopy_gold", (0.82, 0.58, 0.14), roughness=0.86, seed=12)
    mat_canopy_crimson = lib.make_fabric_pbr("flea_canopy_crimson", (0.64, 0.14, 0.12), roughness=0.86, seed=13)
    mat_canopy_cobalt = lib.make_fabric_pbr("flea_canopy_cobalt", (0.12, 0.26, 0.56), roughness=0.86, seed=14)
    mat_soapstone = lib.make_pbr_solid("shona_soapstone", (0.12, 0.14, 0.13), roughness=0.22, metallic=0.06)
    mat_chrome = lib.make_pbr_solid("cafe_espresso_chrome", (0.80, 0.82, 0.84), roughness=0.16, metallic=0.94)
    mat_white_shelf = lib.make_pbr_solid("pharmacy_white_shelf", (0.94, 0.95, 0.96), roughness=0.34)
    mat_goods_a = lib.make_pbr_solid("shop_goods_orange", (0.86, 0.36, 0.10), roughness=0.58)
    mat_goods_b = lib.make_pbr_solid("shop_goods_teal", (0.14, 0.54, 0.58), roughness=0.50)
    mat_goods_c = lib.make_pbr_solid("shop_goods_cream", (0.90, 0.84, 0.66), roughness=0.55)
    mat_goods_green = lib.make_pbr_solid("shop_goods_produce_green", (0.18, 0.56, 0.20), roughness=0.60)
    mat_petal_scatter = lib.make_pbr_solid("jacaranda_fallen_petals", (0.48, 0.32, 0.78), roughness=0.82)

    mat_boug = lib.make_leaf_card_material(
        "avondale_bougainvillea_cards",
        base_rgb=(0.72, 0.08, 0.38),
        tip_rgb=(0.95, 0.26, 0.58),
        accent_rgb=(0.98, 0.48, 0.72),
        seed=31,
        style="blossom",
    )
    mat_foliage = lib.make_leaf_card_material(
        "avondale_green_foliage_cards",
        base_rgb=(0.12, 0.34, 0.13),
        tip_rgb=(0.28, 0.52, 0.20),
        seed=37,
        style="bipinnate",
    )

    # 1. Ground Forecourt: Dusty Highveld Asphalt Apron + Raised Paved Arcade Colonnade Walkway
    bm_fore = bmesh.new()
    lib.add_box(bm_fore, (0.0, -5.2, 0.08), (32.0, 11.6, 0.16))
    lib.finalize_bmesh(bm_fore, "Avondale_Forecourt_Asphalt", mat_dusty_tarmac, col, uv_scale=0.18)

    bm_plaza = bmesh.new()
    # Mid plaza pedestrian island around Clock Pavilion & pergola
    lib.add_box(bm_plaza, (0.0, -3.6, 0.11), (29.8, 8.8, 0.16))
    # Raised covered colonnade walkway slab (Y in [0.55, 9.6])
    lib.add_box(bm_plaza, (0.0, 5.1, 0.24), (29.2, 9.1, 0.16))
    lib.finalize_bmesh(bm_plaza, "Avondale_Plaza_Paving", mat_plaza, col, uv_scale=0.26)

    # 1B. Alternating Black-and-White Painted Harare Kerbstone Islands (iconic detail from ref photo!)
    bm_kw = bmesh.new()
    bm_kb = bmesh.new()
    seg_w = 0.72
    # Covered arcade walkway front kerb along Y = 0.52 (X in [-14.4, 14.4])
    n_arc = int(28.8 / seg_w)
    for i in range(n_arc):
        kx = -14.4 + (i + 0.5) * seg_w
        tgt = bm_kw if i % 2 == 0 else bm_kb
        lib.add_box(tgt, (kx, 0.52, 0.24), (seg_w - 0.015, 0.24, 0.20))
    # Return side kerbs on arcade apron
    for sx in (-14.52, 14.52):
        for j in range(12):
            ky = 0.85 + j * seg_w
            tgt = bm_kw if j % 2 == 0 else bm_kb
            lib.add_box(tgt, (sx, ky, 0.24), (0.24, seg_w - 0.015, 0.20))
    # Front plaza island black-and-white painted kerb along Y = -8.05 (separating pedestrian court from dusty forecourt)
    n_isl = int(29.6 / seg_w)
    for i in range(n_isl):
        kx = -14.8 + (i + 0.5) * seg_w
        tgt = bm_kb if i % 2 == 0 else bm_kw
        lib.add_box(tgt, (kx, -8.05, 0.15), (seg_w - 0.015, 0.26, 0.18))
    lib.finalize_bmesh(bm_kw, "Avondale_Harare_Kerbs_White", mat_kerb_white, col, bevel_width=0.0)
    lib.finalize_bmesh(bm_kb, "Avondale_Harare_Kerbs_Black", mat_kerb_black, col, bevel_width=0.0)

    # Stone plinths for Clock Pavilion (aligned to avondale_shopping_centre.tscn collider at (-4.5, -4.8)) & Tree Planters
    pav_x, pav_y = -4.5, -4.8
    bm_kerb = bmesh.new()
    lib.add_box(bm_kerb, (0.0, -10.85, 0.12), (32.2, 0.30, 0.24))
    lib.add_box(bm_kerb, (-15.85, 0.0, 0.12), (0.30, 22.0, 0.24))
    lib.add_box(bm_kerb, (15.85, 0.0, 0.12), (0.30, 22.0, 0.24))
    # Clock Pavilion octagonal 3-step monumental plinth
    lib.add_cylinder(bm_kerb, (pav_x, pav_y, 0.24), 3.72, 0.15, segments=8)
    lib.add_cylinder(bm_kerb, (pav_x, pav_y, 0.38), 3.28, 0.14, segments=8)
    lib.add_cylinder(bm_kerb, (pav_x, pav_y, 0.51), 2.88, 0.14, segments=8)
    # Molded tree planter kerb rings
    for tx, ty in ((-12.8, -5.8), (12.8, -5.6)):
        lib.add_cylinder(bm_kerb, (tx, ty, 0.32), 1.44, 0.32, segments=12)
        lib.add_cylinder(bm_kerb, (tx, ty, 0.49), 1.52, 0.08, segments=12)
    lib.finalize_bmesh(bm_kerb, "Avondale_Kerb_Plinths", mat_kerb, col, uv_scale=0.5, bevel_width=0.02)

    # 2. Main Avondale Retail Arcade Masonry (Classic Harare Red Face-Brick piers, shop walls & parapet backing)
    bm_brick = bmesh.new()
    lib.add_box(bm_brick, (0.0, 9.25, 2.25), (28.0, 0.34, 4.1))
    for div_x in (-13.85, -7.0, 0.0, 7.0, 13.85):
        lib.add_box(bm_brick, (div_x, 6.4, 2.25), (0.34, 6.0, 4.1))
    bay_centers = [-10.5, -3.5, 3.5, 10.5]
    for bx in bay_centers:
        # Brick stall-riser under wide display window + brick mullion pier + lintel
        lib.add_box(bm_brick, (bx - 0.95, 3.55, 0.62), (4.4, 0.28, 0.68))
        lib.add_box(bm_brick, (bx + 1.4, 3.55, 1.95), (0.34, 0.30, 3.3))
        lib.add_box(bm_brick, (bx, 3.55, 3.92), (6.8, 0.36, 0.82))

    # Red face-brick parapet backing directly behind the horizontal silver louvers (peeks through gaps!)
    lib.add_box(bm_brick, (0.0, 1.12, 4.68), (28.0, 0.26, 1.38))
    lib.add_box(bm_brick, (-13.88, 3.35, 4.68), (0.26, 4.7, 1.38))
    lib.add_box(bm_brick, (13.88, 3.35, 4.68), (0.26, 4.7, 1.38))
    # Upper level rear flea-market pavilion walls
    lib.add_box(bm_brick, (0.0, 9.15, 5.65), (27.8, 0.32, 2.9))
    lib.add_box(bm_brick, (-13.75, 7.25, 5.65), (0.32, 3.8, 2.9))
    lib.add_box(bm_brick, (13.75, 7.25, 5.65), (0.32, 3.8, 2.9))

    # Clock Pavilion 8 octagonal red-brick pier pedestals
    for i in range(8):
        ang = (i / 8.0) * math.tau + math.pi / 8.0
        cx = pav_x + math.cos(ang) * 2.40
        cy = pav_y + math.sin(ang) * 2.40
        lib.add_box(bm_brick, (cx, cy, 1.08), (0.42, 0.42, 1.05), rot_euler=(0.0, 0.0, ang))
    lib.finalize_bmesh(bm_brick, "Avondale_Brick_Masonry", mat_brick, col, uv_scale=0.45, bevel_width=0.015)

    # 2B. Square Raw-Concrete Colonnade Columns & Arcade Soffit (direct match to real Avondale Shopping Centre ref!)
    bm_conc = bmesh.new()
    pier_xs = (-13.8, -10.35, -6.9, -3.45, 0.0, 3.45, 6.9, 10.35, 13.8)
    for px in pier_xs:
        # Chamfered raw-concrete kick-base + square concrete colonnade shaft + top capital block
        lib.add_box(bm_conc, (px, 1.05, 0.52), (0.56, 0.56, 0.44))
        lib.add_box(bm_conc, (px, 1.05, 2.18), (0.44, 0.44, 2.92))
        lib.add_box(bm_conc, (px, 1.05, 3.74), (0.54, 0.54, 0.24))
    # Continuous raw-concrete colonnade lintel beam & recessed arcade soffit slab
    lib.add_box(bm_conc, (0.0, 1.05, 3.92), (28.3, 0.62, 0.28))
    lib.add_box(bm_conc, (0.0, 2.35, 4.02), (28.2, 2.85, 0.20))
    lib.add_box(bm_conc, (0.0, 5.2, 4.22), (28.4, 8.6, 0.26))
    lib.finalize_bmesh(bm_conc, "Avondale_RawConcrete_Colonnade", mat_concrete_col, col, uv_scale=0.42, bevel_width=0.018)

    # 2C. Iconic Horizontal Silver/White Louvered Aluminum Fascia Cladding Wrapping the Upper Parapet!
    # Matches loc07_sbm_ret_1.jpg: 11 crisp horizontal extruded aluminum bands with dark shadow gaps!
    bm_louv = bmesh.new()
    louver_z_start = 3.96
    louver_pitch = 0.132
    louver_count = 11
    for i in range(louver_count):
        lz = louver_z_start + i * louver_pitch
        # Front parapet full-width horizontal aluminum louver slat (slight outward overhang at Y = 0.86)
        lib.add_box(bm_louv, (0.0, 0.86, lz), (28.56, 0.09, 0.082))
        # Left & right return wrap louver bands along X = -14.24 and X = +14.24
        lib.add_box(bm_louv, (-14.24, 3.28, lz), (0.09, 4.88, 0.082))
        lib.add_box(bm_louv, (14.24, 3.28, lz), (0.09, 4.88, 0.082))
    # Top aluminum coping cap & underside drip flashing along the louvered fascia
    top_lz = louver_z_start + (louver_count - 1) * louver_pitch + 0.075
    lib.add_box(bm_louv, (0.0, 0.96, top_lz), (28.66, 0.34, 0.065))
    lib.add_box(bm_louv, (-14.16, 3.30, top_lz), (0.34, 4.96, 0.065))
    lib.add_box(bm_louv, (14.16, 3.30, top_lz), (0.34, 4.96, 0.065))
    lib.add_box(bm_louv, (0.0, 0.94, 3.84), (28.60, 0.24, 0.055))
    lib.finalize_bmesh(bm_louv, "Avondale_Louvered_Aluminum_Fascia", mat_louver_alu, col, uv_scale=0.55, bevel_width=0.008)

    # Vertical structural aluminum sub-battens behind louvers (dark charcoal shadow ribs)
    bm_lb = bmesh.new()
    for sx in (-14.22, -10.35, -6.9, -3.45, 0.0, 3.45, 6.9, 10.35, 14.22):
        lib.add_box(bm_lb, (sx, 0.94, 4.62), (0.06, 0.08, 1.48))
    lib.finalize_bmesh(bm_lb, "Avondale_Louver_SubBattens", mat_dark_steel, col)

    # 3. Sandstone Cornice Trim & Clock Pavilion Classical Drum
    bm_sand = bmesh.new()
    # Window sill stone ledges on ground-floor shopfronts
    for bx in bay_centers:
        lib.add_box(bm_sand, (bx - 0.95, 3.48, 0.99), (4.5, 0.36, 0.08))

    # Clock Pavilion molded pier caps, 8 smooth columns, classical entablature & octagonal clock drum
    for i in range(8):
        ang = (i / 8.0) * math.tau + math.pi / 8.0
        cx = pav_x + math.cos(ang) * 2.40
        cy = pav_y + math.sin(ang) * 2.40
        lib.add_box(bm_sand, (cx, cy, 1.65), (0.50, 0.50, 0.12), rot_euler=(0.0, 0.0, ang))
        lib.add_cylinder(bm_sand, (cx, cy, 2.66), 0.135, 1.92, segments=14)
        lib.add_box(bm_sand, (cx, cy, 3.64), (0.36, 0.36, 0.12), rot_euler=(0.0, 0.0, ang))
    lib.add_cylinder(bm_sand, (pav_x, pav_y, 3.84), 2.72, 0.34, segments=8)
    lib.add_cylinder(bm_sand, (pav_x, pav_y, 4.04), 2.84, 0.10, segments=8)
    # Clock drum with recessed molded cornice & base collar
    lib.add_box(bm_sand, (pav_x, pav_y, 5.38), (1.84, 1.84, 1.68))
    lib.add_box(bm_sand, (pav_x, pav_y, 6.26), (2.02, 2.02, 0.14))
    lib.add_box(bm_sand, (pav_x, pav_y, 4.54), (1.98, 1.98, 0.12))
    lib.finalize_bmesh(bm_sand, "Avondale_Sandstone_Trim", mat_sandstone, col, uv_scale=0.35, bevel_width=0.018)

    # 4. Ribbed Spanish Terracotta Tiled Roofs (Slope-Aligned UVs + Curved/Flared Pavilion + Ridge Caps)
    bm_roof = bmesh.new()
    bm_ridge = bmesh.new()
    # Rear upper gallery pitched hip roof with clay hip & ridge caps (proud & clearly visible above flea terrace!)
    lib.add_pitched_roof_hip_uv(
        bm_roof, 0.0, 7.6, 7.02, 28.0, 3.9, 2.15, overhang=0.65, uv_scale=0.52, ridge_bm=bm_ridge
    )
    # Clock Pavilion smooth CURVED/FLARED bell-cast tiled octagonal canopy roof (4 flared rings!)
    pav_lower_profile = [
        (3.38, 0.00),
        (2.74, 0.24),
        (2.04, 0.62),
        (1.48, 1.12),
        (1.18, 1.48),
    ]
    lib.add_flared_octagonal_roof_uv(
        bm_roof, pav_x, pav_y, 4.06, pav_lower_profile, sides=8, uv_scale=0.58, ridge_bm=bm_ridge
    )
    # Clock Pavilion upper lantern turret CURVED/FLARED octagonal spire roof!
    pav_upper_profile = [
        (1.64, 0.00),
        (1.22, 0.26),
        (0.82, 0.64),
        (0.40, 1.12),
        (0.02, 1.56),
    ]
    lib.add_flared_octagonal_roof_uv(
        bm_roof, pav_x, pav_y, 6.32, pav_upper_profile, sides=8, uv_scale=0.62, ridge_bm=bm_ridge
    )
    lib.finalize_bmesh(bm_roof, "Avondale_Terracotta_Tiled_Roofs", mat_terracotta, col, preserve_uvs=True)
    lib.finalize_bmesh(bm_ridge, "Avondale_Roof_Ridge_Caps", mat_ridge_clay, col, smooth=True)

    # 5. Charcoal Fascia Boards, Galvanized Half-Round Rain Gutters, Downpipes & Fascia Flagpoles!
    bm_fascia = bmesh.new()
    lib.add_box(bm_fascia, (0.0, 5.02, 6.96), (29.35, 0.08, 0.22))
    lib.add_cylinder(bm_fascia, (pav_x, pav_y, 4.02), 3.30, 0.12, segments=8, cap_ends=False)
    lib.finalize_bmesh(bm_fascia, "Avondale_Roof_Fascia_Boards", mat_dark_steel, col)

    bm_gut = bmesh.new()
    # Upper roof eave gutter (y = 4.94, z = 6.90)
    lib.add_cylinder(bm_gut, (0.0, 4.94, 6.90), 0.075, 29.3, segments=10, rot_euler=(0.0, math.pi * 0.5, 0.0))
    # Galvanized rainwater downpipes with strap brackets along colonnade rear faces
    for dx in (-13.54, -6.64, 0.26, 7.16, 13.54):
        lib.add_cylinder(bm_gut, (dx, 1.32, 2.02), 0.045, 3.65, segments=8)
        lib.add_beam_between(bm_gut, (dx, 1.32, 0.34), (dx, 1.10, 0.26), 0.048, 0.048, segments=8)
        for sz in (1.05, 2.15, 3.25):
            lib.add_box(bm_gut, (dx, 1.30, sz), (0.14, 0.06, 0.045))

    # Angled & Vertical Galvanized Flagpoles mounted onto the silver louvered fascia (like loc07_sbm_ret_1.jpg!)
    angled_poles = [
        (-7.05, 0.80, 4.30, -0.35, mat_flag_zim, "Avondale_Flag_Zim_W"),
        (0.0, 0.80, 4.30, -0.25, mat_flag_blue, "Avondale_Flag_Harare_C"),
        (7.05, 0.80, 4.30, -0.30, mat_flag_zim, "Avondale_Flag_Zim_E"),
    ]
    for fx, fy, fz, fyaw, fmat, fname in angled_poles:
        # Vertical mounting bracket post + 45-degree outrigger flagpole
        lib.add_cylinder(bm_gut, (fx, fy, fz - 0.55), 0.028, 1.85, segments=8)
        lib.add_box(bm_gut, (fx, fy + 0.06, fz - 0.15), (0.10, 0.14, 0.10))
        lib.add_box(bm_gut, (fx, fy + 0.06, fz - 0.95), (0.10, 0.14, 0.10))
        p_base = Vector((fx, fy, fz + 0.30))
        p_tip = Vector((fx - 0.65, fy - 1.55, fz + 2.25))
        lib.add_beam_between(bm_gut, p_base, p_tip, 0.026, 0.018, segments=8)
        lib.add_uv_sphere(bm_gut, p_tip, scale_xyz=(0.042, 0.042, 0.042), u_segs=8, v_segs=6)
        _add_waving_flag(col, fname, p_tip + Vector((0.02, 0.02, -0.06)), 1.32, 0.78, fyaw, 0.10, fmat)

    # Vertical rooftop parapet flagpoles on East flank (matching background flagpoles in ref photo!)
    for idx_v, (vx, fmat, fname) in enumerate([
        (11.4, mat_flag_green, "Avondale_RoofFlag_1"),
        (12.6, mat_flag_zim, "Avondale_RoofFlag_2"),
        (13.6, mat_flag_blue, "Avondale_RoofFlag_3"),
    ]):
        lib.add_cylinder(bm_gut, (vx, 1.25, 6.75), 0.032, 3.15, segments=8)
        lib.add_uv_sphere(bm_gut, (vx, 1.25, 8.34), scale_xyz=(0.048, 0.048, 0.048), u_segs=8, v_segs=6)
        _add_waving_flag(col, fname, (vx + 0.03, 1.25, 8.26), 1.38, 0.82, -0.42 + idx_v * 0.08, 0.0, fmat)

    lib.finalize_bmesh(bm_gut, "Avondale_Galvanized_Gutters_Flagpoles", mat_galv, col, smooth=True)

    # 6. Clock Pavilion 4 Roman-Numeral Clock Faces + 3D Brass Bezels, Hands & Ornate Finial
    clock_z = 5.40
    clock_r = 0.60
    for facing, dx, dy in (("S", 0.0, -0.94), ("N", 0.0, 0.94), ("W", -0.94, 0.0), ("E", 0.94, 0.0)):
        _add_clock_dial_disc(col, f"Avondale_Clock_Dial_{facing}", (pav_x + dx, pav_y + dy, clock_z), clock_r, mat_clock_dial, facing=facing)

    bm_brass = bmesh.new()
    bm_hands = bmesh.new()
    face_specs = [
        ((0.0, -0.945), (math.pi * 0.5, 0.0, 0.0), Vector((1, 0, 0)), Vector((0, 0, 1)), Vector((0, -1, 0))),
        ((0.0, 0.945), (math.pi * 0.5, 0.0, 0.0), Vector((-1, 0, 0)), Vector((0, 0, 1)), Vector((0, 1, 0))),
        ((-0.945, 0.0), (0.0, math.pi * 0.5, 0.0), Vector((0, -1, 0)), Vector((0, 0, 1)), Vector((-1, 0, 0))),
        ((0.945, 0.0), (0.0, math.pi * 0.5, 0.0), Vector((0, 1, 0)), Vector((0, 0, 1)), Vector((1, 0, 0))),
    ]
    for (ox, oy), rot_t, u_ax, v_ax, n_ax in face_specs:
        fc = Vector((pav_x + ox, pav_y + oy, clock_z))
        lib.add_torus_ring(bm_brass, fc, clock_r + 0.03, 0.046, major_segs=28, minor_segs=10, rot_euler=rot_t)
        lib.add_uv_sphere(bm_brass, fc + n_ax * 0.025, scale_xyz=(0.046, 0.046, 0.046), u_segs=10, v_segs=8)
        h_tip = fc + n_ax * 0.022 + (u_ax * 0.32 - v_ax * 0.08)
        h_tail = fc + n_ax * 0.022 - (u_ax * 0.07 - v_ax * 0.02)
        lib.add_beam_between(bm_hands, h_tail, h_tip, 0.026, 0.012, segments=6)
        m_tip = fc + n_ax * 0.034 + (-u_ax * 0.38 + v_ax * 0.23)
        m_tail = fc + n_ax * 0.034 - (-u_ax * 0.08 + v_ax * 0.05)
        lib.add_beam_between(bm_hands, m_tail, m_tip, 0.020, 0.009, segments=6)

    # Ornate multi-tier turned brass finial atop lantern turret (z = 7.88..9.05)
    lib.add_cylinder(bm_brass, (pav_x, pav_y, 7.96), 0.15, 0.18, segments=14)
    lib.add_uv_sphere(bm_brass, (pav_x, pav_y, 8.20), scale_xyz=(0.16, 0.16, 0.15), u_segs=14, v_segs=10)
    lib.add_cone(bm_brass, (pav_x, pav_y, 8.66), 0.055, 0.012, 0.78, segments=12)
    lib.add_uv_sphere(bm_brass, (pav_x, pav_y, 8.56), scale_xyz=(0.075, 0.075, 0.075), u_segs=10, v_segs=8)
    lib.add_cylinder(bm_brass, (pav_x, pav_y, 8.56), 0.018, 0.70, segments=8, rot_euler=(0.0, math.pi * 0.5, 0.0))
    lib.add_cylinder(bm_brass, (pav_x, pav_y, 8.56), 0.018, 0.70, segments=8, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    lib.finalize_bmesh(bm_brass, "Avondale_Clock_Brass_Finial_Bezels", mat_brass, col, smooth=True)
    lib.finalize_bmesh(bm_hands, "Avondale_Clock_Hands", mat_clock_hand, col)

    # 7. Crystal-Clear Shopfront Glass (Alpha=0.08) + Aluminum Mullions + Upper Security Transom Bars!
    bm_mull = bmesh.new()
    bm_glass = bmesh.new()
    for bx in bay_centers:
        wx0, wx1 = bx - 3.15, bx + 1.25
        for mx in (wx0, wx0 + 1.46, wx0 + 2.92, wx1):
            lib.add_box(bm_mull, (mx, 3.55, 2.24), (0.065, 0.11, 2.48))
        for mz in (1.02, 2.76, 3.45):
            lib.add_box(bm_mull, ((wx0 + wx1) * 0.5, 3.55, mz), (wx1 - wx0 + 0.06, 0.11, 0.065))
        # Upper security transom grille bars (characteristic Harare retail shopfront detail in ref photo!)
        for gx_i in range(1, 14):
            gx = wx0 + gx_i * ((wx1 - wx0) / 14.0)
            lib.add_box(bm_mull, (gx, 3.52, 3.10), (0.018, 0.025, 0.64))
        lib.add_box(bm_glass, ((wx0 + wx1) * 0.5, 3.55, 2.24), (wx1 - wx0 - 0.06, 0.025, 2.40))

        dx0, dx1 = bx + 1.56, bx + 3.15
        lib.add_box(bm_mull, (dx0, 3.55, 1.90), (0.07, 0.13, 3.14))
        lib.add_box(bm_mull, (dx1, 3.55, 1.90), (0.07, 0.13, 3.14))
        lib.add_box(bm_mull, ((dx0 + dx1) * 0.5, 3.55, 2.55), (dx1 - dx0, 0.13, 0.07))
        lib.add_box(bm_mull, ((dx0 + dx1) * 0.5, 3.55, 3.45), (dx1 - dx0, 0.13, 0.07))
        for gx_i in range(1, 6):
            gx = dx0 + gx_i * ((dx1 - dx0) / 6.0)
            lib.add_box(bm_mull, (gx, 3.52, 3.00), (0.018, 0.025, 0.84))
        lib.add_box(bm_glass, ((dx0 + dx1) * 0.5, 3.55, 3.00), (dx1 - dx0 - 0.08, 0.025, 0.84))
        lib.add_box(bm_glass, (dx0 + 0.45, 3.85, 1.44), (0.84, 0.025, 2.18), rot_euler=(0.0, 0.0, 0.48))

    # Upper balustrade iron railings along rooftop flea market terrace (behind louvered parapet!)
    for rx in range(-13, 14, 1):
        lib.add_box(bm_mull, (float(rx), 1.36, 5.56), (0.038, 0.038, 0.42))
    lib.add_box(bm_mull, (0.0, 1.36, 5.76), (27.6, 0.06, 0.048))
    lib.finalize_bmesh(bm_mull, "Avondale_Mullions_Railings", mat_dark_steel, col)
    lib.finalize_bmesh(bm_glass, "Avondale_Shopfront_Glass", mat_glass, col)

    # 8. Warm LED-Lit Furnished Shop Interiors Right Behind Crystal-Clear Glass!
    bm_int_f = bmesh.new()
    bm_int_w = bmesh.new()
    bm_wood_fx = bmesh.new()
    bm_white_fx = bmesh.new()
    bm_chrome = bmesh.new()
    bm_g_ora, bm_g_teal, bm_g_crm, bm_g_grn = bmesh.new(), bmesh.new(), bmesh.new(), bmesh.new()
    bm_led = bmesh.new()
    bm_cross = bmesh.new()
    bm_curio_sc = bmesh.new()

    for idx, bx in enumerate(bay_centers):
        lib.add_box(bm_int_f, (bx, 6.4, 0.34), (6.5, 5.4, 0.08))
        lib.add_box(bm_int_w, (bx, 9.02, 2.15), (6.4, 0.08, 3.6))
        lib.add_box(bm_int_w, (bx, 6.4, 3.88), (6.5, 5.4, 0.08))
        lib.add_box(bm_led, (bx - 0.6, 4.35, 3.74), (4.6, 0.16, 0.06))
        lib.add_box(bm_led, (bx - 0.2, 6.45, 3.74), (4.8, 0.18, 0.06))

        if idx == 0:  # AVONDALE FRESH MART: produce crates & grocery aisles
            for cx_o in (-2.2, -0.9, 0.4):
                lib.add_box(bm_wood_fx, (bx + cx_o, 4.55, 0.85), (1.05, 0.78, 0.78))
                lib.add_box(bm_g_ora if cx_o < 0 else bm_g_grn, (bx + cx_o, 4.55, 1.32), (0.86, 0.58, 0.22))
            for sx in (bx - 2.0, bx + 0.2, bx + 2.1):
                lib.add_box(bm_white_fx, (sx, 8.55, 1.50), (1.75, 0.48, 2.30))
                for sz in (0.95, 1.48, 2.02):
                    lib.add_box(bm_g_ora, (sx - 0.45, 8.38, sz), (0.55, 0.28, 0.28))
                    lib.add_box(bm_g_crm, (sx + 0.42, 8.38, sz), (0.55, 0.28, 0.26))
        elif idx == 1:  # KING GEORGE PHARMACY: white dispensary shelving, green cross & clinical counter
            lib.add_box(bm_cross, (bx - 2.35, 4.05, 2.28), (0.54, 0.06, 0.16))
            lib.add_box(bm_cross, (bx - 2.35, 4.05, 2.28), (0.16, 0.06, 0.54))
            lib.add_box(bm_white_fx, (bx - 0.85, 4.85, 0.86), (3.6, 0.78, 0.96))
            lib.add_box(bm_g_teal, (bx - 1.45, 4.78, 1.48), (0.72, 0.34, 0.26))
            lib.add_box(bm_g_crm, (bx - 0.35, 4.78, 1.46), (0.82, 0.34, 0.24))
            for sx in (bx - 2.1, bx, bx + 2.0):
                lib.add_box(bm_white_fx, (sx, 8.55, 1.55), (1.85, 0.46, 2.40))
                for sz in (0.95, 1.45, 1.95, 2.42):
                    lib.add_box(bm_g_teal, (sx - 0.48, 8.36, sz), (0.60, 0.26, 0.24))
                    lib.add_box(bm_g_crm, (sx + 0.45, 8.36, sz), (0.62, 0.26, 0.22))
        elif idx == 2:  # CAFE NUSH TERRACE: espresso bar, stainless machine, pastry case & bistro tables
            lib.add_box(bm_wood_fx, (bx - 0.95, 5.10, 0.86), (3.8, 0.82, 0.98))
            lib.add_box(bm_chrome, (bx - 1.75, 5.05, 1.60), (0.88, 0.50, 0.48))
            lib.add_cylinder(bm_chrome, (bx - 1.05, 5.05, 1.56), 0.12, 0.40, segments=10)
            lib.add_box(bm_g_crm, (bx + 0.15, 5.05, 1.48), (1.05, 0.48, 0.26))
            lib.add_cylinder(bm_wood_fx, (bx - 2.2, 4.25, 1.05), 0.42, 0.06, segments=12)
            lib.add_cylinder(bm_chrome, (bx - 2.2, 4.25, 0.70), 0.05, 0.68, segments=8)
            lib.add_box(bm_wood_fx, (bx - 0.3, 8.85, 2.15), (3.6, 0.10, 1.25))
            lib.add_box(bm_g_ora, (bx - 0.3, 8.78, 2.15), (3.3, 0.05, 0.98))
        else:  # AVONDALE FLEA & CURIO: carved Shona soapstone sculptures & woven Tonga baskets
            for px_c in (-2.2, -0.95, 0.35):
                lib.add_box(bm_wood_fx, (bx + px_c, 4.55, 0.82), (0.68, 0.68, 0.90))
                lib.add_cone(bm_curio_sc, (bx + px_c, 4.55, 1.56), 0.18, 0.10, 0.56, segments=10)
                lib.add_uv_sphere(bm_curio_sc, (bx + px_c, 4.55, 1.94), scale_xyz=(0.13, 0.13, 0.17), u_segs=10, v_segs=8)
            for sx in (bx - 1.9, bx + 0.3, bx + 2.1):
                lib.add_box(bm_wood_fx, (sx, 8.55, 1.50), (1.7, 0.48, 2.25))
                for sz in (1.0, 1.65, 2.25):
                    lib.add_cylinder(bm_g_crm, (sx - 0.35, 8.38, sz), 0.22, 0.24, segments=10)
                    lib.add_box(bm_g_ora, (sx + 0.40, 8.38, sz), (0.50, 0.28, 0.30))

    lib.finalize_bmesh(bm_int_f, "Avondale_Interior_Floors", mat_tile_floor, col, uv_scale=0.55)
    lib.finalize_bmesh(bm_int_w, "Avondale_Interior_Walls", mat_plaster_int, col, uv_scale=0.4)
    lib.finalize_bmesh(bm_wood_fx, "Avondale_Shop_Wood_Fixtures", mat_timber, col, uv_scale=0.6)
    lib.finalize_bmesh(bm_white_fx, "Avondale_Pharmacy_Fixtures", mat_white_shelf, col)
    lib.finalize_bmesh(bm_chrome, "Avondale_Cafe_Espresso_Chrome", mat_chrome, col, smooth=True)
    lib.finalize_bmesh(bm_g_ora, "Avondale_Shop_Goods_Orange", mat_goods_a, col)
    lib.finalize_bmesh(bm_g_teal, "Avondale_Shop_Goods_Teal", mat_goods_b, col)
    lib.finalize_bmesh(bm_g_crm, "Avondale_Shop_Goods_Cream", mat_goods_c, col)
    lib.finalize_bmesh(bm_g_grn, "Avondale_Shop_Goods_Produce", mat_goods_green, col)
    lib.finalize_bmesh(bm_led, "Avondale_Interior_LED_Strips", mat_led_strip, col)
    lib.finalize_bmesh(bm_cross, "Avondale_Pharmacy_GreenCross", mat_pharm_cross, col)
    lib.finalize_bmesh(bm_curio_sc, "Avondale_Window_Shona_Sculptures", mat_soapstone, col, smooth=True)

    # 9. Crisp 3D Extruded DejaVuSans-Bold.ttf Lightbox Signboards Proud on the Silver Louvered Fascia!
    # Sized slightly narrower than bay width so the gleaming silver horizontal louvers remain vividly visible between signs!
    sign_specs = [
        ("Sign_FreshMart", -10.5, "AVONDALE FRESH MART", "GROCERIES & DELI", mat_sign_board_green, mat_letter_cream, mat_letter_gold),
        ("Sign_Pharmacy", -3.5, "KING GEORGE PHARMACY", "DISPENSARY & CLINIC", mat_sign_board_blue, mat_letter_cream, mat_letter_mint),
        ("Sign_CafeNush", 3.5, "CAFE NUSH TERRACE", "ESPRESSO & BAKERY", mat_sign_board_crimson, mat_letter_cream, mat_letter_gold),
        ("Sign_CurioCrafts", 10.5, "AVONDALE FLEA & CURIO", "SHONA SCULPTURE DECK", mat_sign_board_charcoal, mat_letter_gold, mat_letter_cream),
    ]
    for sname, sx, title, sub, bmat, lmat, smat in sign_specs:
        lib.add_3d_text_sign(
            col,
            sname,
            title=title,
            subtitle=sub,
            center=(sx, 0.72, 4.64),
            width=4.85,
            height=1.06,
            board_mat=bmat,
            letter_mat=lmat,
            subtitle_mat=smat,
            accent_bar_mat=smat,
            frame_mat=mat_sign_case_white,
            yaw_rad=0.0,
            thickness=0.14,
            letter_extrude=0.036,
        )

    # 10. Rooftop Flea Market Craft Stalls (5 textured fabric canopy stalls on upper deck)
    canopy_mats = [mat_canopy_green, mat_canopy_gold, mat_canopy_crimson, mat_canopy_cobalt, mat_canopy_gold]
    bm_stall_frames = bmesh.new()
    bm_sculpt = bmesh.new()
    for i, sx in enumerate([-10.5, -5.2, 0.0, 5.2, 10.5]):
        for px in (-1.55, 1.55):
            for py in (-1.05, 1.05):
                lib.add_cylinder(bm_stall_frames, (sx + px, 3.8 + py, 5.58), 0.036, 2.38, segments=8)
        lib.add_box(bm_stall_frames, (sx, 3.8, 5.14), (2.95, 1.18, 0.09))
        lib.add_box(bm_stall_frames, (sx - 1.25, 3.8, 4.74), (0.12, 1.0, 0.76))
        lib.add_box(bm_stall_frames, (sx + 1.25, 3.8, 4.74), (0.12, 1.0, 0.76))
        for wx in (-0.85, 0.0, 0.85):
            lib.add_cone(bm_sculpt, (sx + wx, 3.8, 5.44), 0.15, 0.09, 0.50, segments=10)
            lib.add_uv_sphere(bm_sculpt, (sx + wx, 3.8, 5.76), scale_xyz=(0.11, 0.11, 0.14), u_segs=10, v_segs=8)
        bm_c = bmesh.new()
        lib.add_pitched_roof_hip_uv(bm_c, sx, 3.8, 6.66, 3.35, 2.35, 0.80, overhang=0.20, uv_scale=0.8)
        lib.add_box(bm_c, (sx, 2.46, 6.56), (3.72, 0.04, 0.22))
        lib.finalize_bmesh(bm_c, f"FleaMarket_Canopy_{i}", canopy_mats[i], col, preserve_uvs=False, uv_scale=0.8)
    lib.finalize_bmesh(bm_stall_frames, "FleaMarket_Tables_Poles", mat_timber, col, uv_scale=0.7)
    lib.finalize_bmesh(bm_sculpt, "FleaMarket_Shona_Sculptures", mat_soapstone, col, smooth=True)

    # 11. Shaded Patio Mukwa Timber Pergola & Cafe Seating (East plaza)
    bm_perg = bmesh.new()
    bm_shoes = bmesh.new()
    px0, px1, py0, py1 = 3.2, 11.0, -7.2, -2.6
    for cx in (px0, 7.1, px1):
        for cy in (py0, py1):
            lib.add_box(bm_shoes, (cx, cy, 0.24), (0.28, 0.28, 0.16))
            lib.add_box(bm_perg, (cx, cy, 1.72), (0.20, 0.20, 2.86))
    for cy in (py0, py1):
        lib.add_box(bm_perg, (7.1, cy, 3.18), (8.5, 0.18, 0.24))
    for rx in range(0, 12):
        fx = px0 - 0.2 + rx * 0.74
        lib.add_box(bm_perg, (fx, (py0 + py1) * 0.5, 3.38), (0.08, 5.2, 0.16))
    for tx in (4.8, 7.1, 9.4):
        lib.add_cylinder(bm_perg, (tx, -4.9, 0.94), 0.54, 0.06, segments=16)
        lib.add_cylinder(bm_shoes, (tx, -4.9, 0.56), 0.065, 0.74, segments=10)
        lib.add_cylinder(bm_shoes, (tx, -4.9, 0.20), 0.34, 0.04, segments=12)
        for off, sgn in ((-0.84, -1.0), (0.84, 1.0)):
            lib.add_box(bm_perg, (tx, -4.9 + off, 0.60), (0.54, 0.44, 0.06))
            lib.add_box(bm_perg, (tx, -4.9 + off + sgn * 0.20, 0.88), (0.52, 0.06, 0.52))
            lib.add_box(bm_shoes, (tx, -4.9 + off, 0.38), (0.44, 0.36, 0.40))
    for bx, by, yaw in ((pav_x, -9.2, 0.0), (-9.4, pav_y, math.pi * 0.5), (0.4, -7.2, -0.35)):
        lib.add_box(bm_perg, (bx, by, 0.62), (1.95, 0.48, 0.07), rot_euler=(0.0, 0.0, yaw))
        lib.add_box(bm_perg, (bx, by, 0.94), (1.95, 0.06, 0.36), rot_euler=(0.0, 0.0, yaw))
        lib.add_box(bm_shoes, (bx, by, 0.39), (1.68, 0.42, 0.40), rot_euler=(0.0, 0.0, yaw))
    lib.finalize_bmesh(bm_perg, "Avondale_Pergola_Seating", mat_timber, col, uv_scale=0.55, bevel_width=0.008)
    lib.finalize_bmesh(bm_shoes, "Avondale_Pergola_SteelBase", mat_dark_steel, col)

    # Lush Climbing Bougainvillea & Green Vine Leaf-Cards draped over pergola
    bm_boug = bmesh.new()
    bm_fol = bmesh.new()
    for i, vx in enumerate([3.5, 5.2, 7.0, 8.9, 10.7]):
        lib.add_leaf_card_cluster(bm_boug, (vx, -2.6, 3.50), radius=1.22, card_count=12, card_size=0.88, seed=101 + i)
        lib.add_leaf_card_cluster(bm_fol, (vx, -7.2, 3.48), radius=1.15, card_count=11, card_size=0.88, seed=201 + i)
        lib.add_leaf_card_cluster(bm_fol, (vx, -4.9, 3.54), radius=0.95, card_count=7, card_size=0.78, seed=251 + i)
    for bmesh_c, bname, bmat in (
        (bm_boug, "Avondale_Pergola_Bougainvillea", mat_boug),
        (bm_fol, "Avondale_Pergola_Greenery", mat_foliage),
    ):
        m = bpy.data.meshes.new(bname)
        bmesh_c.to_mesh(m)
        bmesh_c.free()
        o = bpy.data.objects.new(bname, m)
        o.data.materials.append(bmat)
        lib.link_obj(o, col)

    # 12. Two Organic Furrowed-Bark Multi-Fork Harare Jacaranda Trees + Fallen Blossom Petals
    lib.build_jacaranda_tree(col, "Avondale_Jacaranda_West", (-12.8, -5.8), height=6.9, crown_r=3.3, seed=17, base_z=0.35)
    lib.build_jacaranda_tree(col, "Avondale_Jacaranda_East", (12.8, -5.6), height=6.6, crown_r=3.1, seed=29, base_z=0.35)

    bm_pet = bmesh.new()
    for tx, ty in ((-12.8, -5.8), (12.8, -5.6)):
        for k in range(14):
            ang = (k / 14.0) * math.tau + (tx * 0.3)
            rad = 1.60 + (k % 3) * 0.58
            lib.add_cylinder(bm_pet, (tx + math.cos(ang) * rad, ty + math.sin(ang) * rad, 0.194), 0.16 + (k % 2) * 0.08, 0.008, segments=6)
    lib.finalize_bmesh(bm_pet, "Avondale_Fallen_Jacaranda_Petals", mat_petal_scatter, col)

    # Export compact photoreal PBR GLB (strictly <= 2.4 MB)
    out_glb = os.path.join(lib.OUT_MODEL_DIR, "avondale_shopping_arcade.glb")
    lib.export_glb(out_glb, max_mb=2.4)

    # Ground on full Harare urban site (asphalt_harare + kerb + grass_highveld + harare_earth) AFTER export!
    lib.add_harare_preview_site(col, mode="avondale")

    # Render 1280x720 Cycles AgX (48 samples, denoised, 2 threads) with crisp Harare afternoon sun!
    out_png = os.path.join(lib.PREVIEW_DIR, "01_avondale_arcade.png")
    lib.render_cycles_agx_preview(
        out_png,
        cam_loc=(9.4, -19.2, 3.8),
        cam_target=(-1.4, 2.2, 3.3),
        lens=26.0,
        samples=48,
        res_x=1280,
        res_y=720,
        sun_elev_deg=29.0,
        sun_azim_deg=134.0,
        exposure=-0.30,
        sky_strength=0.36,
        interior_lights=[
            {"type": "AREA", "loc": (-10.5, 4.7, 3.45), "rot": (0.0, 0.0, 0.0), "size": 3.8, "size_y": 1.6, "energy": 560.0, "color": (1.0, 0.90, 0.72)},
            {"type": "AREA", "loc": (-3.5, 4.7, 3.45), "rot": (0.0, 0.0, 0.0), "size": 3.8, "size_y": 1.6, "energy": 600.0, "color": (0.98, 0.95, 0.88)},
            {"type": "AREA", "loc": (3.5, 4.7, 3.45), "rot": (0.0, 0.0, 0.0), "size": 3.8, "size_y": 1.6, "energy": 620.0, "color": (1.0, 0.84, 0.60)},
            {"type": "AREA", "loc": (10.5, 4.7, 3.45), "rot": (0.0, 0.0, 0.0), "size": 3.8, "size_y": 1.6, "energy": 560.0, "color": (1.0, 0.88, 0.68)},
        ],
    )


if __name__ == "__main__":
    build_avondale_shopping_arcade()
