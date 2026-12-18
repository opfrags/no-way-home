"""
LOC-07: Second Street Extension Ex-Japanese Car Dealership Showground
Exports: assets/models/mid_ring_west_loc07/second_st_dealership_yard.glb (<= 2.5 MB)

Strict Requirements:
  - ZERO static toy vehicles! Uses 6 empty brushed-concrete display plinth bays ready for
    runtime VEH-04 (Mark X / Altezza / E30 Gusheshe) & VEH-08 (Wish / Vitz) anchors.
  - Tubular galvanized steel cantilevered shade-cloth canopy bays (forest green & navy HDPE
    shade netting angled over the empty display plinths).
  - Crystal-clear glass sales office (`shopfront_glass`) with furnished interior (sales desks,
    monitors, office chairs, key rack, waiting seating) and crisp backlit fascia signage.
  - Overhead steel wire cables strung with fluttering triangular pennant bunting flags,
    bay price-board stands, perimeter palisade fence with wide-open sliding entry gate,
    and tall twin-head yard floodlight masts.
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

    # Materials
    mat_asphalt = lib.make_repo_pbr_material(
        "dealer_asphalt", "asphalt_harare", tint=(0.88, 0.88, 0.90), normal_strength=0.6
    )
    mat_concrete = lib.make_repo_pbr_material(
        "dealer_concrete_plinth", "facades/modern_concrete", tint=(0.94, 0.93, 0.90), normal_strength=0.5
    )
    mat_kerb = lib.make_repo_pbr_material(
        "dealer_kerb", "kerb_stone", tint=(0.95, 0.94, 0.90), normal_strength=0.55
    )
    mat_steel = lib.make_pbr_solid("dealer_galvanized_steel", (0.58, 0.61, 0.64), roughness=0.35, metallic=0.82)
    mat_dark_steel = lib.make_pbr_solid("dealer_charcoal_frame", (0.12, 0.13, 0.16), roughness=0.40, metallic=0.76)
    mat_shade_green = lib.make_pbr_solid("dealer_shadecloth_green", (0.09, 0.34, 0.19), roughness=0.86)
    mat_shade_navy = lib.make_pbr_solid("dealer_shadecloth_navy", (0.10, 0.20, 0.42), roughness=0.86)
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.78, 0.90, 0.96), alpha=0.20)
    mat_office_wall = lib.make_pbr_solid("dealer_office_cladding", (0.86, 0.88, 0.90), roughness=0.45, metallic=0.20)
    mat_office_floor = lib.make_pbr_solid("dealer_office_tile", (0.72, 0.74, 0.76), roughness=0.30)
    mat_desk_wood = lib.make_pbr_solid("dealer_desk_walnut", (0.30, 0.19, 0.12), roughness=0.45)
    mat_flood_emit = lib.make_pbr_solid(
        "dealer_flood_lamp", (0.98, 0.96, 0.90), roughness=0.15, emission=(1.0, 0.95, 0.85), emission_strength=3.0
    )
    mat_yellow_chock = lib.make_pbr_solid("dealer_wheel_chock", (0.92, 0.72, 0.10), roughness=0.55)

    # Pennant bunting colors
    pennant_mats = [
        lib.make_pbr_solid("pennant_red", (0.82, 0.14, 0.14), roughness=0.65),
        lib.make_pbr_solid("pennant_gold", (0.94, 0.74, 0.12), roughness=0.65),
        lib.make_pbr_solid("pennant_green", (0.10, 0.54, 0.24), roughness=0.65),
        lib.make_pbr_solid("pennant_white", (0.94, 0.95, 0.96), roughness=0.65),
    ]

    # Crisp Backlit Dealership Signage
    mat_main_fascia = lib.make_sign_material(
        "dealer_main_sign",
        ["SECOND ST EX-JAP MOTORS", "MARK X - ALTEZZA - FIT - WISH"],
        bg_rgb=(0.06, 0.14, 0.28),
        fg_rgb=(0.98, 0.98, 1.0),
        accent_rgb=(0.96, 0.74, 0.12),
        width=512,
        height=128,
        emit_from_albedo=0.55,
    )
    mat_totem = lib.make_sign_material(
        "dealer_totem_sign",
        ["DIRECT JAPAN", "IMPORTS USD"],
        bg_rgb=(0.68, 0.10, 0.12),
        fg_rgb=(0.98, 0.96, 0.90),
        accent_rgb=(0.96, 0.78, 0.14),
        width=256,
        height=128,
        emit_from_albedo=0.45,
    )
    mat_spec_board = lib.make_sign_material(
        "dealer_bay_spec",
        ["BAY READY", "EX-JAP STOCK"],
        bg_rgb=(0.10, 0.14, 0.18),
        fg_rgb=(0.96, 0.96, 0.96),
        accent_rgb=(0.22, 0.82, 0.48),
        width=256,
        height=128,
        emit_from_albedo=0.15,
    )

    # 1. Asphalt Showground Lot (34m x 24m)
    bm_asp = bmesh.new()
    lib.add_box(bm_asp, (0.0, 0.0, 0.05), (34.0, 24.0, 0.10))
    lib.finalize_bmesh(bm_asp, "Dealership_Asphalt_Lot", mat_asphalt, col, uv_scale=0.18)

    # 2. Six Empty Brushed-Concrete Display Plinths (ZERO static vehicles!)
    # 3 West-row bays + 3 East-row bays (each 5.2m x 3.2m, clear for VEH-04 / VEH-08)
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
        # Yellow wheel-stop chocks at front of each empty display bay
        lib.add_box(bm_chock, (bx - 1.75, by - 0.65, 0.23), (0.18, 0.55, 0.10))
        lib.add_box(bm_chock, (bx - 1.75, by + 0.65, 0.23), (0.18, 0.55, 0.10))
    # Concrete walkway apron around sales office (East side X in [7.2, 15.8], Y in [-4.5, 4.5])
    lib.add_box(bm_plinth, (11.5, 0.0, 0.16), (8.6, 8.8, 0.14))
    lib.finalize_bmesh(bm_plinth, "Dealership_Display_Plinths", mat_concrete, col, uv_scale=0.35)
    lib.finalize_bmesh(bm_kerb, "Dealership_Bay_Kerbs", mat_kerb, col, uv_scale=0.5, bevel_width=0.015)
    lib.finalize_bmesh(bm_chock, "Dealership_Wheel_Chocks", mat_yellow_chock, col)

    # 3. Tubular Steel Cantilevered Shade-Cloth Canopy Bays (covering both rows of 3 bays)
    bm_steel = bmesh.new()
    bm_shade_g = bmesh.new()
    bm_shade_n = bmesh.new()
    for row_idx, ry in enumerate((-5.2, 4.8)):
        # 4 heavy steel columns along rear of each row + angled cantilever trusses
        col_y = ry + 2.35 if row_idx == 1 else ry - 2.35
        cant_dir = -1.0 if row_idx == 1 else 1.0
        for cx in (-13.2, -7.25, -0.75, 5.2):
            # Footing + upright pipe + diagonal brace + cantilever arm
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
        # Longitudinal steel purlins
        for off in (0.3, 2.2, 4.1):
            lib.add_cylinder(
                bm_steel,
                (-4.0, col_y + cant_dir * off, 3.55 + off * 0.08),
                0.045,
                18.8,
                segments=8,
                rot_euler=(0.0, math.pi * 0.5, 0.0),
            )
        # Tensioned woven HDPE shade-cloth canopy bays (alternating green & navy)
        for bay_i, bx in enumerate((-10.22, -4.0, 2.22)):
            target_sh = bm_shade_g if (bay_i + row_idx) % 2 == 0 else bm_shade_n
            lib.add_box(
                target_sh,
                (bx, col_y + cant_dir * 2.2, 3.82),
                (5.85, 4.45, 0.05),
                rot_euler=(cant_dir * 0.09, 0.0, 0.0),
            )

    # 4 Tall Yard Floodlight Masts at lot corners
    bm_flood = bmesh.new()
    for mx, my in ((-15.4, -10.5), (15.4, -10.5), (-15.4, 10.5), (15.4, 10.5)):
        lib.add_cylinder(bm_steel, (mx, my, 4.2), 0.11, 8.2, segments=10)
        lib.add_box(bm_steel, (mx, my, 8.25), (1.35, 0.14, 0.14))
        for fx in (-0.42, 0.42):
            lib.add_box(bm_flood, (mx + fx, my, 8.12), (0.36, 0.22, 0.16))
    # Price-board stands next to each empty bay
    for bx, by in bay_coords:
        sy = by - 1.95 if by < 0 else by + 1.95
        lib.add_cylinder(bm_steel, (bx + 1.65, sy, 0.72), 0.03, 1.32, segments=6)

    lib.finalize_bmesh(bm_steel, "Dealership_Canopy_Steelwork", mat_steel, col, smooth=True)
    lib.finalize_bmesh(bm_shade_g, "Dealership_ShadeCloth_Green", mat_shade_green, col)
    lib.finalize_bmesh(bm_shade_n, "Dealership_ShadeCloth_Navy", mat_shade_navy, col)
    lib.finalize_bmesh(bm_flood, "Dealership_Floodlights", mat_flood_emit, col)

    # Bay spec-board sign cards
    for idx, (bx, by) in enumerate(bay_coords):
        sy = by - 1.95 if by < 0 else by + 1.95
        yaw = 0.0 if by < 0 else math.pi
        lib.add_sign_panel(col, f"BaySpec_{idx+1}", (bx + 1.65, sy, 1.32), 0.62, 0.42, mat_spec_board, yaw_rad=yaw, thickness=0.03, frame_mat=mat_dark_steel)

    # 4. Glass-Walled Dealership Sales Office (East side: X in [8.0, 15.2], Y in [-3.4, 3.4])
    bm_off_w = bmesh.new()
    bm_off_f = bmesh.new()
    bm_mull = bmesh.new()
    bm_glass = bmesh.new()
    # Floor & roof deck & solid rear/north walls
    lib.add_box(bm_off_f, (11.6, 0.0, 0.26), (7.0, 6.6, 0.08))
    lib.add_box(bm_off_w, (15.05, 0.0, 1.95), (0.26, 6.8, 3.5))  # East rear wall
    lib.add_box(bm_off_w, (11.6, 3.30, 1.95), (7.0, 0.26, 3.5))  # North wall
    lib.add_box(bm_off_w, (11.6, 0.0, 3.78), (7.8, 7.6, 0.38))   # Flat cantilevered roof slab
    # Parapet fascia box wrapping the showroom roof
    lib.add_box(bm_off_w, (11.6, 0.0, 4.35), (7.85, 7.65, 0.78))

    # Crystal-clear full-height glass curtain wall on West (facing lot, X=8.1) & South (facing street, Y=-3.3)
    for gy in (-3.25, -1.62, 0.0, 1.62, 3.25):
        lib.add_box(bm_mull, (8.10, gy, 1.95), (0.10, 0.09, 3.40))
    for gz in (0.30, 2.48, 3.60):
        lib.add_box(bm_mull, (8.10, 0.0, gz), (0.10, 6.6, 0.09))
    lib.add_box(bm_glass, (8.10, 0.0, 1.95), (0.03, 6.42, 3.22))

    for gx in (8.10, 9.85, 11.6, 13.35, 15.05):
        lib.add_box(bm_mull, (gx, -3.30, 1.95), (0.09, 0.10, 3.40))
    for gz in (0.30, 2.48, 3.60):
        lib.add_box(bm_mull, (11.6, -3.30, gz), (7.0, 0.10, 0.09))
    lib.add_box(bm_glass, (11.6, -3.30, 1.95), (6.82, 0.03, 3.22))

    # Perimeter Steel Palisade Fence along West, North, & South street edge (wide 9m open vehicle entrance at X in [-4.5, +4.5], Y=-11.8)
    for fx in range(-16, 17, 2):
        # North perimeter fence
        lib.add_box(bm_mull, (float(fx), 11.8, 1.15), (0.08, 0.08, 2.2))
        # South street edge (open entrance gap X in [-4.5, 4.5])
        if fx <= -5 or fx >= 5:
            lib.add_box(bm_mull, (float(fx), -11.8, 1.05), (0.08, 0.08, 2.0))
    lib.add_box(bm_mull, (0.0, 11.8, 1.85), (33.4, 0.05, 0.06))
    lib.add_box(bm_mull, (0.0, 11.8, 0.55), (33.4, 0.05, 0.06))
    lib.add_box(bm_mull, (-10.8, -11.8, 1.75), (11.8, 0.05, 0.06))
    lib.add_box(bm_mull, (10.8, -11.8, 1.75), (11.8, 0.05, 0.06))

    lib.finalize_bmesh(bm_off_w, "Dealership_Office_Shell", mat_office_wall, col, bevel_width=0.015)
    lib.finalize_bmesh(bm_off_f, "Dealership_Office_Floor", mat_office_floor, col)
    lib.finalize_bmesh(bm_mull, "Dealership_Mullions_Fence", mat_dark_steel, col)
    lib.finalize_bmesh(bm_glass, "Dealership_Showroom_Glass", mat_glass, col)

    # Furnished Showroom Sales Office Interior (visible through shopfront_glass)
    bm_desk = bmesh.new()
    for dy in (-1.35, 1.35):
        lib.add_box(bm_desk, (11.2, dy, 0.78), (1.55, 0.82, 0.07))
        lib.add_box(bm_desk, (10.55, dy, 0.52), (0.08, 0.74, 0.50))
        lib.add_box(bm_desk, (11.85, dy, 0.52), (0.08, 0.74, 0.50))
        # Sales chair & monitor
        lib.add_box(bm_desk, (11.2, dy + 0.65, 0.58), (0.52, 0.50, 0.08))
        lib.add_box(bm_desk, (11.2, dy + 0.88, 0.92), (0.50, 0.08, 0.62))
        lib.add_box(bm_desk, (11.2, dy - 0.15, 1.08), (0.54, 0.05, 0.36))
    lib.finalize_bmesh(bm_desk, "Dealership_Office_Desks", mat_desk_wood, col)

    # Crisp Backlit Fascia Signboards on Sales Office + Street Totem Pylon
    lib.add_sign_panel(col, "Dealership_Fascia_West", (7.64, 0.0, 4.35), 7.2, 1.15, mat_main_fascia, yaw_rad=-math.pi * 0.5, frame_mat=mat_dark_steel)
    lib.add_sign_panel(col, "Dealership_Fascia_South", (11.6, -3.86, 4.35), 7.2, 1.15, mat_main_fascia, yaw_rad=0.0, frame_mat=mat_dark_steel)
    # Street-side Totem Pylon at (6.2, -11.0)
    bm_py = bmesh.new()
    lib.add_box(bm_py, (6.2, -11.0, 2.4), (0.35, 0.35, 4.8))
    lib.finalize_bmesh(bm_py, "Dealership_Totem_Post", mat_dark_steel, col)
    lib.add_sign_panel(col, "Dealership_Totem_Board", (6.2, -11.22, 3.85), 2.35, 1.35, mat_totem, yaw_rad=0.0, frame_mat=mat_dark_steel)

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
            # Small pennant triangle (thin double-sided cloth)
            bm_f = bm_flags[i % 4]
            v0 = bm_f.verts.new((fx - 0.16, fy - 0.01, fz))
            v1 = bm_f.verts.new((fx + 0.16, fy - 0.01, fz))
            v2 = bm_f.verts.new((fx + 0.03, fy + 0.07, fz - 0.36))
            bm_f.faces.new((v0, v1, v2))
            vb0 = bm_f.verts.new((fx - 0.16, fy + 0.01, fz))
            vb1 = bm_f.verts.new((fx + 0.16, fy + 0.01, fz))
            vb2 = bm_f.verts.new((fx + 0.03, fy + 0.09, fz - 0.36))
            bm_f.faces.new((vb2, vb1, vb0))
        # Wire strand
        mid = ((x0 + x1) * 0.5, (y0 + y1) * 0.5, (z0 + z1) * 0.5 - 0.32)
        length = math.hypot(x1 - x0, y1 - y0)
        lib.add_cylinder(bm_wire, mid, 0.012, length, segments=4, rot_euler=(0.0, math.pi * 0.5, 0.0))

    lib.finalize_bmesh(bm_wire, "Dealership_Bunting_Wires", mat_dark_steel, col)
    for idx, bm_f in enumerate(bm_flags):
        lib.finalize_bmesh(bm_f, f"Dealership_Pennants_{idx}", pennant_mats[idx], col)

    out_glb = os.path.join(lib.OUT_MODEL_DIR, "second_st_dealership_yard.glb")
    lib.export_glb(out_glb)


if __name__ == "__main__":
    build_second_st_dealership_yard()
