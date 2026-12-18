"""
LOC-07: Second Street Extension Ex-Japanese Car Dealership Showground (v2 Photoreal)
Exports: assets/models/mid_ring_west_loc07/second_st_dealership_yard.glb (<= 2.4 MB)

Strict Requirements & v2 Upgrades:
  - ZERO static toy vehicles! Preserves all 6 empty brushed-concrete display plinth bays ready
    for runtime VEH-04 (Mark X / Altezza / E30 Gusheshe) & VEH-08 (Wish / Vitz) anchors.
  - Woven HDPE shade-cloth canopy PBR (`make_shadecloth_pbr`) over cantilevered galvanized steel
    tubular trusses + corrugated IBR showroom roof cladding (`make_corrugated_iron_pbr`).
  - Crystal-clear glass sales showroom (`shopfront_glass`, Alpha=0.08) with tiled ceramic floor,
    warm LED ceiling light strips, Mukwa desks, chairs, monitors, and waiting sofa.
  - Crisp 3D extruded `DejaVuSans-Bold.ttf` architectural fascia & street totem signage (zero
    blurry bitmap headers!), plus black-and-white painted Harare entrance kerbstones.
  - Crooked furrowed-bark Jacaranda tree framing the lot entrance + fluttering triangular bunting.
"""

import math
import os
import sys
import bpy
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loc07_pbr_lib as lib


def build_second_st_dealership_yard():
    col = lib.reset_scene()

    # Core Harare Dealership Real Photogrammetry PBR Materials (PolyHaven pbr_fp07)
    mat_asphalt = lib.make_fp07_pbr_material(
        "dealer_asphalt", "asphalt_worn", grade_key="dlr_asp",
        gain=1.08, lift=0.04, tint=(1.02, 0.99, 0.94), normal_strength=0.82, rough_clamp=(0.64, 0.95)
    )
    mat_concrete = lib.make_fp07_pbr_material(
        "dealer_concrete_plinth", "concrete_raw", grade_key="dlr_conc",
        gain=1.30, lift=0.12, tint=(1.02, 1.00, 0.95), normal_strength=0.68, rough_clamp=(0.60, 0.92)
    )
    mat_kerb = lib.make_fp07_pbr_material(
        "dealer_kerb", "stone_ashlar", grade_key="dlr_krb",
        gain=1.02, tint=(0.98, 0.96, 0.91), normal_strength=0.62, rough_clamp=(0.58, 0.92)
    )
    mat_kerb_white = lib.make_weathered_kerb_paint_pbr("dealer_kerb_white", is_white=True)
    mat_kerb_black = lib.make_weathered_kerb_paint_pbr("dealer_kerb_black", is_white=False)

    mat_steel = lib.make_pbr_solid("dealer_galvanized_steel", (0.58, 0.61, 0.64), roughness=0.34, metallic=0.84)
    mat_dark_steel = lib.make_pbr_solid("dealer_charcoal_frame", (0.10, 0.11, 0.13), roughness=0.38, metallic=0.78)
    mat_ibr_cladding = lib.make_corrugated_iron_pbr("dealer_ibr_fascia", base_rgb=(0.62, 0.65, 0.69), seed=83)
    mat_shade_green = lib.make_shadecloth_pbr("dealer_shadecloth_green", (0.09, 0.36, 0.20), seed=79)
    mat_shade_navy = lib.make_shadecloth_pbr("dealer_shadecloth_navy", (0.10, 0.22, 0.44), seed=81)
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.84, 0.93, 0.97), alpha=0.08)
    mat_office_wall = lib.make_repo_pbr_material(
        "dealer_office_cladding", "facades/modern_concrete", tint=(0.94, 0.93, 0.90), normal_strength=0.35, max_dim=256
    )
    mat_office_floor = lib.make_ceramic_kitchen_tile_pbr(
        "dealer_office_tile", tiles_per_side=4, base_rgb=(0.82, 0.82, 0.80), base_rough=0.22, seed=91
    )
    mat_desk_wood = lib.make_mukwa_wood_pbr("dealer_desk_mukwa", base_rgb=(0.26, 0.14, 0.07), roughness=0.38, seed=67)
    mat_sofa_wait = lib.make_fabric_pbr("dealer_wait_sofa", (0.14, 0.22, 0.34), roughness=0.86, seed=69)
    mat_flood_emit = lib.make_pbr_solid(
        "dealer_flood_lamp", (0.98, 0.96, 0.90), roughness=0.15, emission=(1.0, 0.95, 0.85), emission_strength=3.6
    )
    mat_led_strip = lib.make_pbr_solid(
        "dealer_office_led", (0.96, 0.98, 1.0), roughness=0.16, emission=(0.94, 0.97, 1.0), emission_strength=4.2
    )
    mat_yellow_chock = lib.make_pbr_solid("dealer_wheel_chock", (0.92, 0.72, 0.10), roughness=0.52)

    # 3D Signage materials
    mat_sign_navy = lib.make_pbr_solid("dealer_sign_board_navy", (0.05, 0.12, 0.26), roughness=0.34, metallic=0.15)
    mat_sign_red = lib.make_pbr_solid("dealer_sign_board_red", (0.48, 0.07, 0.08), roughness=0.34, metallic=0.15)
    mat_letter_white = lib.make_pbr_solid(
        "dealer_letter_white", (0.98, 0.98, 1.0), roughness=0.22, emission=(0.98, 0.98, 1.0), emission_strength=0.45
    )
    mat_letter_gold = lib.make_pbr_solid(
        "dealer_letter_gold", (0.96, 0.76, 0.14), roughness=0.24, metallic=0.5, emission=(0.96, 0.76, 0.14), emission_strength=0.35
    )

    pennant_mats = [
        lib.make_pbr_solid("pennant_red", (0.82, 0.14, 0.14), roughness=0.65),
        lib.make_pbr_solid("pennant_gold", (0.94, 0.74, 0.12), roughness=0.65),
        lib.make_pbr_solid("pennant_green", (0.10, 0.54, 0.24), roughness=0.65),
        lib.make_pbr_solid("pennant_white", (0.94, 0.95, 0.96), roughness=0.65),
    ]
    mat_spec_board = lib.make_sign_material(
        "dealer_bay_spec",
        ["BAY READY", "EX-JAP STOCK"],
        bg_rgb=(0.08, 0.12, 0.18),
        fg_rgb=(0.96, 0.96, 0.96),
        accent_rgb=(0.22, 0.86, 0.48),
        width=256,
        height=128,
        emit_from_albedo=0.18,
    )

    # 1. Weathered Harare Asphalt Showground Lot (34m x 24m)
    bm_asp = bmesh.new()
    lib.add_box(bm_asp, (0.0, 0.0, 0.05), (34.0, 24.0, 0.10))
    lib.finalize_bmesh(bm_asp, "Dealership_Asphalt_Lot", mat_asphalt, col, uv_scale=0.18)

    # 2. Six Empty Brushed-Concrete Display Plinths (ZERO static vehicles!)
    bay_coords = [
        (-10.5, -5.2), (-4.0, -5.2), (2.5, -5.2),
        (-10.5, 4.8), (-4.0, 4.8), (2.5, 4.8),
    ]
    bm_plinth = bmesh.new()
    bm_kerb = bmesh.new()
    bm_chock = bmesh.new()
    for bx, by in bay_coords:
        lib.add_box(bm_plinth, (bx, by, 0.14), (4.8, 3.0, 0.10))
        lib.add_box(bm_kerb, (bx, by, 0.13), (5.08, 3.28, 0.08))
        lib.add_box(bm_chock, (bx - 1.75, by - 0.65, 0.23), (0.18, 0.55, 0.10))
        lib.add_box(bm_chock, (bx - 1.75, by + 0.65, 0.23), (0.18, 0.55, 0.10))
    lib.add_box(bm_plinth, (11.5, 0.0, 0.16), (8.6, 8.8, 0.14))
    lib.finalize_bmesh(bm_plinth, "Dealership_Display_Plinths", mat_concrete, col, uv_scale=0.35)
    lib.finalize_bmesh(bm_kerb, "Dealership_Bay_Kerbs", mat_kerb, col, uv_scale=0.5, bevel_width=0.015)
    lib.finalize_bmesh(bm_chock, "Dealership_Bay_Stoppers", mat_yellow_chock, col)

    # Black-and-white painted Harare entrance driveway kerbstones along South street edge (Y = -11.9)
    bm_kw, bm_kb = bmesh.new(), bmesh.new()
    for side_x0 in (-16.6, 4.8):
        for i in range(16):
            kx = side_x0 + (i + 0.5) * 0.74
            tgt = bm_kw if i % 2 == 0 else bm_kb
            lib.add_box(tgt, (kx, -11.92, 0.14), (0.72, 0.26, 0.18))
    lib.finalize_bmesh(bm_kw, "Dealership_HarareKerbs_White", mat_kerb_white, col, bevel_width=0.015)
    lib.finalize_bmesh(bm_kb, "Dealership_HarareKerbs_Black", mat_kerb_black, col, bevel_width=0.015)

    # 3. Tubular Steel Cantilevered Woven HDPE Shade-Cloth Canopy Bays
    bm_steel = bmesh.new()
    bm_shade_g = bmesh.new()
    bm_shade_n = bmesh.new()
    for row_idx, ry in enumerate((-5.2, 4.8)):
        col_y = ry + 2.35 if row_idx == 1 else ry - 2.35
        cant_dir = -1.0 if row_idx == 1 else 1.0
        for cx in (-13.2, -7.25, -0.75, 5.2):
            lib.add_box(bm_steel, (cx, col_y, 0.28), (0.42, 0.42, 0.36))
            lib.add_cylinder(bm_steel, (cx, col_y, 2.05), 0.09, 3.55, segments=10)
            lib.add_cylinder(
                bm_steel,
                (cx, col_y + cant_dir * 2.1, 3.72),
                0.065,
                4.5,
                segments=8,
                rot_euler=(math.pi * 0.5 - cant_dir * 0.10, 0.0, 0.0),
            )
            lib.add_cylinder(
                bm_steel,
                (cx, col_y + cant_dir * 1.0, 3.05),
                0.045,
                2.2,
                segments=8,
                rot_euler=(math.pi * 0.5 - cant_dir * 0.58, 0.0, 0.0),
            )
        for off in (0.3, 2.2, 4.1):
            lib.add_cylinder(
                bm_steel,
                (-4.0, col_y + cant_dir * off, 3.55 + off * 0.08),
                0.045,
                18.8,
                segments=8,
                rot_euler=(0.0, math.pi * 0.5, 0.0),
            )
        for bay_i, bx in enumerate((-10.22, -4.0, 2.22)):
            target_sh = bm_shade_g if (bay_i + row_idx) % 2 == 0 else bm_shade_n
            lib.add_box(
                target_sh,
                (bx, col_y + cant_dir * 2.2, 3.82),
                (5.85, 4.45, 0.05),
                rot_euler=(cant_dir * 0.09, 0.0, 0.0),
            )

    # 4 Tall Yard Floodlight Masts at lot corners + rainwater downpipes on sales office
    bm_flood = bmesh.new()
    for mx, my in ((-15.4, -10.5), (15.4, -10.5), (-15.4, 10.5), (15.4, 10.5)):
        lib.add_cylinder(bm_steel, (mx, my, 4.2), 0.11, 8.2, segments=10)
        lib.add_box(bm_steel, (mx, my, 8.25), (1.35, 0.14, 0.14))
        for fx in (-0.42, 0.42):
            lib.add_box(bm_flood, (mx + fx, my, 8.12), (0.36, 0.22, 0.16))
    for bx, by in bay_coords:
        sy = by - 1.95 if by < 0 else by + 1.95
        lib.add_cylinder(bm_steel, (bx + 1.65, sy, 0.72), 0.03, 1.32, segments=6)
    for dy_p in (-3.2, 3.2):
        lib.add_cylinder(bm_steel, (15.22, dy_p, 2.05), 0.048, 3.8, segments=8)

    lib.finalize_bmesh(bm_steel, "Dealership_Canopy_Steelwork", mat_steel, col, smooth=True)
    lib.finalize_bmesh(bm_shade_g, "Dealership_ShadeCloth_Green", mat_shade_green, col, uv_scale=0.65)
    lib.finalize_bmesh(bm_shade_n, "Dealership_ShadeCloth_Navy", mat_shade_navy, col, uv_scale=0.65)
    lib.finalize_bmesh(bm_flood, "Dealership_Floodlights", mat_flood_emit, col)

    for idx, (bx, by) in enumerate(bay_coords):
        sy = by - 1.95 if by < 0 else by + 1.95
        yaw = 0.0 if by < 0 else math.pi
        lib.add_sign_panel(col, f"BaySpec_{idx+1}", (bx + 1.65, sy, 1.32), 0.62, 0.42, mat_spec_board, yaw_rad=yaw, thickness=0.03, frame_mat=mat_dark_steel)

    # 4. Glass-Walled Dealership Sales Office + Corrugated IBR Roof/Parapet Cladding
    bm_off_w = bmesh.new()
    bm_off_ibr = bmesh.new()
    bm_off_f = bmesh.new()
    bm_mull = bmesh.new()
    bm_glass = bmesh.new()
    bm_led = bmesh.new()

    lib.add_box(bm_off_f, (11.6, 0.0, 0.26), (7.0, 6.6, 0.08))
    lib.add_box(bm_off_w, (15.05, 0.0, 1.95), (0.26, 6.8, 3.5))
    lib.add_box(bm_off_w, (11.6, 3.30, 1.95), (7.0, 0.26, 3.5))
    lib.add_box(bm_off_w, (11.6, 0.0, 3.74), (7.8, 7.6, 0.28))
    # Ribbed corrugated IBR parapet & monopitch roof deck
    lib.add_box(bm_off_ibr, (11.6, 0.0, 4.35), (7.88, 7.68, 0.84))
    lib.add_sloped_awning_uv(bm_off_ibr, (11.6, 0.0, 4.86), 7.95, 7.75, 0.09, math.radians(4.5), uv_scale=0.55)
    # Interior bright LED ceiling battens
    lib.add_box(bm_led, (10.5, -1.2, 3.56), (3.8, 0.16, 0.06))
    lib.add_box(bm_led, (10.5, 1.2, 3.56), (3.8, 0.16, 0.06))

    # Crystal-clear full-height glass curtain wall on West (X=8.1) & South (Y=-3.3)
    for gy in (-3.25, -1.62, 0.0, 1.62, 3.25):
        lib.add_box(bm_mull, (8.10, gy, 1.95), (0.10, 0.09, 3.40))
    for gz in (0.30, 2.48, 3.60):
        lib.add_box(bm_mull, (8.10, 0.0, gz), (0.10, 6.6, 0.09))
    lib.add_box(bm_glass, (8.10, 0.0, 1.95), (0.025, 6.42, 3.22))

    for gx in (8.10, 9.85, 11.6, 13.35, 15.05):
        lib.add_box(bm_mull, (gx, -3.30, 1.95), (0.09, 0.10, 3.40))
    for gz in (0.30, 2.48, 3.60):
        lib.add_box(bm_mull, (11.6, -3.30, gz), (7.0, 0.10, 0.09))
    lib.add_box(bm_glass, (11.6, -3.30, 1.95), (6.82, 0.025, 3.22))

    # Perimeter Steel Palisade Fence along West, North, & South street edge (wide 9m open entrance)
    for fx in range(-16, 17, 2):
        lib.add_box(bm_mull, (float(fx), 11.8, 1.15), (0.08, 0.08, 2.2))
        if fx <= -5 or fx >= 5:
            lib.add_box(bm_mull, (float(fx), -11.8, 1.05), (0.08, 0.08, 2.0))
    lib.add_box(bm_mull, (0.0, 11.8, 1.85), (33.4, 0.05, 0.06))
    lib.add_box(bm_mull, (0.0, 11.8, 0.55), (33.4, 0.05, 0.06))
    lib.add_box(bm_mull, (-10.8, -11.8, 1.75), (11.8, 0.05, 0.06))
    lib.add_box(bm_mull, (10.8, -11.8, 1.75), (11.8, 0.05, 0.06))

    lib.finalize_bmesh(bm_off_w, "Dealership_Office_Shell", mat_office_wall, col, uv_scale=0.4, bevel_width=0.015)
    lib.finalize_bmesh(bm_off_ibr, "Dealership_Office_IBR_Cladding", mat_ibr_cladding, col, uv_scale=0.55)
    lib.finalize_bmesh(bm_off_f, "Dealership_Office_Floor", mat_office_floor, col, uv_scale=0.55)
    lib.finalize_bmesh(bm_mull, "Dealership_Mullions_Fence", mat_dark_steel, col)
    lib.finalize_bmesh(bm_glass, "Dealership_Showroom_Glass", mat_glass, col)
    lib.finalize_bmesh(bm_led, "Dealership_Office_LEDs", mat_led_strip, col)

    # Furnished Showroom Sales Office Interior (visible through crystal-clear glass!)
    bm_desk = bmesh.new()
    for dy in (-1.35, 1.35):
        lib.add_box(bm_desk, (11.2, dy, 0.78), (1.55, 0.82, 0.06))
        lib.add_box(bm_desk, (10.55, dy, 0.52), (0.08, 0.74, 0.50))
        lib.add_box(bm_desk, (11.85, dy, 0.52), (0.08, 0.74, 0.50))
        lib.add_box(bm_desk, (11.2, dy + 0.65, 0.58), (0.52, 0.50, 0.07))
        lib.add_box(bm_desk, (11.2, dy + 0.88, 0.92), (0.50, 0.07, 0.62))
        lib.add_box(bm_desk, (11.2, dy - 0.15, 1.08), (0.54, 0.05, 0.36))
    lib.finalize_bmesh(bm_desk, "Dealership_Office_Desks", mat_desk_wood, col, uv_scale=0.7)

    bm_ws = bmesh.new()
    lib.add_rounded_box(bm_ws, (13.6, 0.0, 0.50), (0.78, 1.85, 0.42), bevel=0.05, segments=2)
    lib.add_rounded_box(bm_ws, (13.92, 0.0, 0.86), (0.22, 1.85, 0.52), bevel=0.04, segments=2)
    lib.finalize_bmesh(bm_ws, "Dealership_Waiting_Sofa", mat_sofa_wait, col, smooth=True)

    # Crisp 3D Extruded DejaVuSans-Bold Fascia Signboards on Sales Office + Street Totem Pylon!
    lib.add_3d_text_sign(
        col,
        "Dealership_Fascia_West",
        title="SECOND ST EX-JAP MOTORS",
        subtitle="MARK X - ALTEZZA - FIT - WISH",
        center=(7.58, 0.0, 4.35),
        width=7.1,
        height=1.10,
        board_mat=mat_sign_navy,
        letter_mat=mat_letter_white,
        subtitle_mat=mat_letter_gold,
        accent_bar_mat=mat_letter_gold,
        frame_mat=mat_dark_steel,
        yaw_rad=-math.pi * 0.5,
        thickness=0.10,
        letter_extrude=0.036,
    )
    lib.add_3d_text_sign(
        col,
        "Dealership_Fascia_South",
        title="SECOND ST EX-JAP MOTORS",
        subtitle="DIRECT JAPAN IMPORTS USD",
        center=(11.6, -3.92, 4.35),
        width=7.1,
        height=1.10,
        board_mat=mat_sign_navy,
        letter_mat=mat_letter_white,
        subtitle_mat=mat_letter_gold,
        accent_bar_mat=mat_letter_gold,
        frame_mat=mat_dark_steel,
        yaw_rad=0.0,
        thickness=0.10,
        letter_extrude=0.036,
    )
    bm_py = bmesh.new()
    lib.add_box(bm_py, (6.2, -11.0, 2.4), (0.35, 0.35, 4.8))
    lib.finalize_bmesh(bm_py, "Dealership_Totem_Post", mat_dark_steel, col)
    lib.add_3d_text_sign(
        col,
        "Dealership_Totem_Board",
        title="EX-JAP IMPORTS",
        subtitle="SECOND ST EXT",
        center=(6.2, -11.24, 3.85),
        width=2.65,
        height=1.25,
        board_mat=mat_sign_red,
        letter_mat=mat_letter_white,
        subtitle_mat=mat_letter_gold,
        accent_bar_mat=mat_letter_gold,
        frame_mat=mat_dark_steel,
        yaw_rad=0.0,
        thickness=0.12,
        letter_extrude=0.032,
    )

    # 5. Fluttering Triangular Pennant Bunting Lines strung across the lot
    bunting_spans = [
        ((-15.0, -10.5, 5.2), (6.0, -10.5, 4.8)),
        ((-15.0, -0.2, 4.9), (7.6, -0.2, 4.5)),
        ((-15.0, 10.2, 5.2), (14.5, 10.2, 5.0)),
    ]
    bm_flags = [bmesh.new() for _ in range(4)]
    bm_wire = bmesh.new()
    for p0, p1 in bunting_spans:
        x0, y0, z0 = p0
        x1, y1, z1 = p1
        steps = 22
        for i in range(steps):
            t = (i + 0.5) / float(steps)
            sag = 0.65 * 4.0 * t * (1.0 - t)
            fx = x0 + (x1 - x0) * t
            fy = y0 + (y1 - y0) * t
            fz = z0 + (z1 - z0) * t - sag
            bm_f = bm_flags[i % 4]
            v0 = bm_f.verts.new((fx - 0.16, fy - 0.01, fz))
            v1 = bm_f.verts.new((fx + 0.16, fy - 0.01, fz))
            v2 = bm_f.verts.new((fx + 0.03, fy + 0.07, fz - 0.36))
            bm_f.faces.new((v0, v1, v2))
            vb0 = bm_f.verts.new((fx - 0.16, fy + 0.01, fz))
            vb1 = bm_f.verts.new((fx + 0.16, fy + 0.01, fz))
            vb2 = bm_f.verts.new((fx + 0.03, fy + 0.09, fz - 0.36))
            bm_f.faces.new((vb2, vb1, vb0))
        mid = ((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5 - 0.32)
        length = math.hypot(x1 - x0, y1 - y0)
        lib.add_cylinder(bm_wire, mid, 0.012, length, segments=4, rot_euler=(0.0, math.pi * 0.5, 0.0))

    lib.finalize_bmesh(bm_wire, "Dealership_Bunting_Wires", mat_dark_steel, col)
    for idx, bm_f in enumerate(bm_flags):
        lib.finalize_bmesh(bm_f, f"Dealership_Pennants_{idx}", pennant_mats[idx], col)

    # 6. Furrowed-Bark Harare Jacaranda Tree framing the SW entrance corner
    lib.build_jacaranda_tree(col, "Dealership_BlossomTree_SW", (-15.0, -9.2), height=6.4, crown_r=3.0, seed=43, base_z=0.10)

    out_glb = os.path.join(lib.OUT_MODEL_DIR, "second_st_dealership_yard.glb")
    lib.export_glb(out_glb, max_mb=2.38)


if __name__ == "__main__":
    build_second_st_dealership_yard()
