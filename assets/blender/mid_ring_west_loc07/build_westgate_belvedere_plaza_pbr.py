"""
LOC-07: Westgate Terracotta Arched Colonnade & Fountain Court + Belvedere Brick Arcade
Exports: assets/models/mid_ring_west_loc07/westgate_belvedere_plaza.glb (<= 2.5 MB)

Real Harare Architectural References:
  - Westgate Shopping Centre (1995, Old Mutual Properties / Clinton & Evans):
    Spanish Colonial / Mediterranean Revival warm sandstone & ochre stucco colonnade with
    broad semicircular ground-floor arches, pitched terracotta barrel-tile roofs, wrought-iron
    upper Juliet balconies, and open sunlit Fountain Court with octagonal tiered water basin.
  - Belvedere Corner Brick Arcade (East wing): classic mid-century Harare red-brick corner
    shops with open pedestrian arcade, crystal-clear shopfront_glass, crisp backlit signage,
    and leaf-card courtyard trees/planters.
"""

import math
import os
import sys
import bpy
import bmesh

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import loc07_pbr_lib as lib


def build_westgate_belvedere_plaza():
    col = lib.reset_scene()

    # Materials
    mat_sandstone = lib.make_repo_pbr_material(
        "westgate_ochre_stucco", "facades/sandstone", tint=(1.0, 0.91, 0.78), normal_strength=0.65
    )
    mat_brick = lib.make_repo_pbr_material(
        "belvedere_red_brick", "facades/brick_terracotta", tint=(0.92, 0.80, 0.74), normal_strength=0.85
    )
    mat_plaza = lib.make_repo_pbr_material(
        "westgate_plaza_slabs",
        "harare_sidewalk_slabs",
        albedo_file="plaza_albedo.jpg",
        normal_file="plaza_normal.jpg",
        tint=(0.98, 0.93, 0.86),
        normal_strength=0.55,
    )
    mat_kerb = lib.make_repo_pbr_material(
        "westgate_fountain_stone", "kerb_stone", tint=(0.96, 0.92, 0.84), normal_strength=0.6
    )
    mat_roof = lib.make_pbr_solid("westgate_terracotta_tiles", (0.38, 0.11, 0.06), roughness=0.68)
    mat_iron = lib.make_pbr_solid("westgate_wrought_iron", (0.11, 0.12, 0.13), roughness=0.40, metallic=0.80)
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.80, 0.91, 0.95), alpha=0.20)
    mat_water = lib.make_water_material("westgate_fountain_water")
    mat_interior = lib.make_pbr_solid("westgate_shop_interior", (0.90, 0.86, 0.78), roughness=0.78)
    mat_warm_light = lib.make_pbr_solid(
        "westgate_lantern_glow", (1.0, 0.88, 0.62), roughness=0.2, emission=(1.0, 0.84, 0.50), emission_strength=2.5
    )
    mat_timber = lib.make_pbr_solid("westgate_bench_timber", (0.34, 0.19, 0.10), roughness=0.58)

    # Crisp Backlit Signs
    mat_wg_sign = lib.make_sign_material(
        "westgate_court_sign",
        ["WESTGATE FOUNTAIN COURT", "COLONNADE & CAFES"],
        bg_rgb=(0.48, 0.17, 0.10),
        fg_rgb=(0.98, 0.94, 0.82),
        accent_rgb=(0.92, 0.72, 0.22),
        emit_from_albedo=0.42,
    )
    mat_belv_sign = lib.make_sign_material(
        "belvedere_arcade_sign",
        ["BELVEDERE CORNER ARCADE", "BISHOP GAUL AVE"],
        bg_rgb=(0.08, 0.24, 0.18),
        fg_rgb=(0.98, 0.95, 0.84),
        accent_rgb=(0.90, 0.70, 0.18),
        emit_from_albedo=0.42,
    )

    # 1. Sunlit Open Plaza Paving (30m x 24m)
    bm_pl = bmesh.new()
    lib.add_box(bm_pl, (0.0, 0.0, 0.08), (30.0, 24.0, 0.16))
    lib.finalize_bmesh(bm_pl, "Westgate_Plaza_Floor", mat_plaza, col, uv_scale=0.24)

    # 2. Central Octagonal Tiered Fountain Basin at (0.0, -2.5)
    fx, fy = 0.0, -2.5
    bm_ft = bmesh.new()
    # Stepped rim + main octagonal basin wall + central tiered stone pedestals
    lib.add_cylinder(bm_ft, (fx, fy, 0.24), 4.35, 0.18, segments=8)
    # 8 outer coping walls forming hollow basin
    for i in range(8):
        ang = (i / 8.0) * math.tau + math.pi / 8.0
        wx = fx + math.cos(ang) * 3.55
        wy = fy + math.sin(ang) * 3.55
        lib.add_box(bm_ft, (wx, wy, 0.62), (0.42, 2.85, 0.68), rot_euler=(0.0, 0.0, ang))
    # Sculpted center column + 2 tiered bowls
    lib.add_cylinder(bm_ft, (fx, fy, 1.25), 0.58, 1.95, segments=12)
    lib.add_cone(bm_ft, (fx, fy, 1.72), 0.70, 1.65, 0.42, segments=12)
    lib.add_cone(bm_ft, (fx, fy, 2.55), 0.42, 0.98, 0.34, segments=12)
    lib.add_cone(bm_ft, (fx, fy, 3.15), 0.32, 0.08, 0.62, segments=12)
    # Courtyard kerb planters
    for px, py in ((-9.8, -8.2), (9.8, -8.2)):
        lib.add_cylinder(bm_ft, (px, py, 0.34), 1.35, 0.38, segments=8)
    lib.finalize_bmesh(bm_ft, "Westgate_Fountain_Stonework", mat_kerb, col, uv_scale=0.45, bevel_width=0.02)

    bm_w = bmesh.new()
    lib.add_cylinder(bm_w, (fx, fy, 0.78), 3.38, 0.08, segments=8)
    lib.add_cylinder(bm_w, (fx, fy, 1.88), 1.48, 0.06, segments=12)
    lib.add_cylinder(bm_w, (fx, fy, 2.68), 0.85, 0.05, segments=12)
    lib.finalize_bmesh(bm_w, "Westgate_Fountain_Water", mat_water, col)

    # 3. Westgate North Mediterranean Arched Colonnade Wing (X in [-13.5, 5.5], Y in [3.2, 10.6])
    # Front arcade line at Y = 3.5 with 5 generous semicircular arches (span 3.6m each!)
    bm_wg = bmesh.new()
    arch_centers = [-11.2, -7.6, -4.0, -0.4, 3.2]
    # Colonnade piers at Y = 3.5 (Z in [0.16, 2.70])
    pier_xs = [-13.0, -9.4, -5.8, -2.2, 1.4, 5.0]
    for px in pier_xs:
        lib.add_box(bm_wg, (px, 3.5, 0.40), (0.72, 0.72, 0.48))
        lib.add_box(bm_wg, (px, 3.5, 1.65), (0.58, 0.58, 2.15))
        lib.add_box(bm_wg, (px, 3.5, 2.78), (0.70, 0.70, 0.18))
    # True semicircular arched spandrels above each colonnade bay
    for ax in arch_centers:
        lib.add_arch_spandrel(bm_wg, ax, 3.5, z_spring=2.75, span_w=3.6, arch_r=1.52, wall_thick=0.56, spandrel_top_z=4.55, axis="X", segs=10)
    # Upper second-story Mediterranean facade (Y = 3.5, Z in [4.55, 7.65]) with recessed window niches
    lib.add_box(bm_wg, (-4.0, 3.5, 6.10), (18.6, 0.52, 3.10))
    # Rear & side walls + colonnade ceiling deck (open hollow walkway at Y in [3.8, 6.4])
    lib.add_box(bm_wg, (-4.0, 10.4, 3.90), (18.6, 0.36, 7.5))
    lib.add_box(bm_wg, (-13.1, 7.0, 3.90), (0.36, 7.2, 7.5))
    lib.add_box(bm_wg, (5.1, 7.0, 3.90), (0.36, 7.2, 7.5))
    lib.add_box(bm_wg, (-4.0, 7.0, 4.45), (18.4, 7.0, 0.28))
    # Inner shopfront bulkhead wall at Y = 6.5 (between walkway & shop interiors)
    for px in pier_xs:
        lib.add_box(bm_wg, (px, 6.5, 2.25), (0.45, 0.30, 4.15))
    lib.add_box(bm_wg, (-4.0, 6.5, 4.05), (18.2, 0.30, 0.72))
    # Cornice trim belt
    lib.add_box(bm_wg, (-4.0, 3.22, 4.55), (18.9, 0.22, 0.22))
    lib.add_box(bm_wg, (-4.0, 3.22, 7.62), (19.0, 0.30, 0.24))
    lib.finalize_bmesh(bm_wg, "Westgate_Mediterranean_Colonnade", mat_sandstone, col, uv_scale=0.35, bevel_width=0.015)

    # 4. Belvedere Red-Brick Corner Arcade Wing (East side: X in [6.8, 13.8], Y in [-4.5, 9.8])
    bm_belv = bmesh.new()
    # Front brick colonnade piers facing West toward Fountain Court (X = 7.2)
    for py in (-4.0, -0.5, 3.0, 6.5, 9.5):
        lib.add_box(bm_belv, (7.2, py, 0.45), (0.64, 0.64, 0.56))
        lib.add_box(bm_belv, (7.2, py, 2.25), (0.50, 0.50, 3.10))
    # Upper arcade lintel & solid brick shop box behind walkway (X in [9.4, 13.8])
    lib.add_box(bm_belv, (7.2, 2.75, 4.35), (0.58, 14.2, 1.15))
    lib.add_box(bm_belv, (10.5, 2.75, 4.65), (6.6, 14.2, 0.30))
    lib.add_box(bm_belv, (13.65, 2.75, 2.45), (0.34, 14.2, 4.6))
    lib.add_box(bm_belv, (11.5, -4.15, 2.45), (4.5, 0.34, 4.6))
    lib.add_box(bm_belv, (11.5, 9.65, 2.45), (4.5, 0.34, 4.6))
    # Knee walls under Belvedere shopfront glass along X = 9.5
    lib.add_box(bm_belv, (9.5, 2.75, 0.58), (0.28, 13.4, 0.85))
    lib.add_box(bm_belv, (9.5, 2.75, 4.10), (0.32, 13.6, 0.85))
    lib.finalize_bmesh(bm_belv, "Belvedere_Brick_Arcade", mat_brick, col, uv_scale=0.45, bevel_width=0.015)

    # 5. Terracotta Barrel-Tile Pitched Roofs (Westgate + Belvedere)
    bm_rf = bmesh.new()
    lib.add_pitched_roof_hip(bm_rf, -4.0, 7.0, 7.65, 19.0, 7.4, 2.45, overhang=0.65)
    lib.add_pitched_roof_hip(bm_rf, 10.5, 2.75, 4.80, 6.8, 14.4, 1.95, overhang=0.55)
    lib.finalize_bmesh(bm_rf, "Westgate_Belvedere_Roofs", mat_roof, col, uv_scale=0.5)

    # 6. Shopfront Glass, Wrought-Iron Juliet Balconies & Colonnade Lanterns
    bm_gl = bmesh.new()
    bm_ir = bmesh.new()
    bm_lt = bmesh.new()
    # Westgate shopfronts recessed behind arched walkway (Y=6.5) + upper Juliet balconies (Y=3.2)
    for ax in arch_centers:
        lib.add_box(bm_gl, (ax, 6.5, 2.15), (3.1, 0.03, 3.2))
        lib.add_box(bm_ir, (ax - 1.55, 6.5, 2.15), (0.07, 0.12, 3.3))
        lib.add_box(bm_ir, (ax + 1.55, 6.5, 2.15), (0.07, 0.12, 3.3))
        lib.add_box(bm_ir, (ax, 6.5, 3.72), (3.18, 0.12, 0.08))
        # Upper Juliet balcony iron grille at Y = 3.12, Z = 5.45
        lib.add_box(bm_ir, (ax, 3.12, 5.05), (1.85, 0.42, 0.08))
        for bx_i in range(7):
            lib.add_cylinder(bm_ir, (ax - 0.84 + bx_i * 0.28, 2.94, 5.52), 0.014, 0.90, segments=6)
        lib.add_box(bm_ir, (ax, 2.94, 5.96), (1.85, 0.04, 0.04))
        lib.add_box(bm_gl, (ax, 3.24, 6.05), (1.55, 0.03, 1.85))
        # Hanging colonnade lantern inside each arch
        lib.add_cylinder(bm_lt, (ax, 5.0, 3.85), 0.14, 0.28, segments=8)

    # Belvedere shopfront glass along X = 9.5
    for by in (-2.25, 1.25, 4.75, 8.0):
        lib.add_box(bm_gl, (9.5, by, 2.30), (0.03, 3.05, 2.65))
        lib.add_box(bm_ir, (9.5, by - 1.55, 2.30), (0.12, 0.07, 2.75))
        lib.add_box(bm_ir, (9.5, by + 1.55, 2.30), (0.12, 0.07, 2.75))
        lib.add_cylinder(bm_lt, (8.35, by, 3.95), 0.14, 0.26, segments=8)

    lib.finalize_bmesh(bm_gl, "Westgate_Belvedere_Glass", mat_glass, col)
    lib.finalize_bmesh(bm_ir, "Westgate_Ironwork_Mullions", mat_iron, col)
    lib.finalize_bmesh(bm_lt, "Westgate_Colonnade_Lanterns", mat_warm_light, col, smooth=True)

    # Visible bright interior backdrop behind shopfronts + courtyard benches
    bm_in = bmesh.new()
    lib.add_box(bm_in, (-4.0, 8.8, 2.1), (17.2, 0.14, 3.8))
    lib.add_box(bm_in, (11.8, 2.75, 2.1), (0.14, 13.0, 3.8))
    lib.finalize_bmesh(bm_in, "Westgate_Shop_Interiors", mat_interior, col)

    bm_bn = bmesh.new()
    for bx, by, yaw in ((-5.8, -2.5, math.pi * 0.5), (4.8, -6.8, 0.0), (-4.8, -6.8, 0.0)):
        lib.add_box(bm_bn, (bx, by, 0.56), (1.85, 0.48, 0.08), rot_euler=(0.0, 0.0, yaw))
        lib.add_box(bm_bn, (bx, by, 0.34), (1.65, 0.36, 0.38), rot_euler=(0.0, 0.0, yaw))
    lib.finalize_bmesh(bm_bn, "Westgate_Plaza_Benches", mat_timber, col)

    # 7. Crisp Signage Panels
    lib.add_sign_panel(col, "Westgate_Main_Fascia", (-4.0, 3.10, 4.65), 7.8, 1.15, mat_wg_sign, yaw_rad=0.0, frame_mat=mat_iron)
    lib.add_sign_panel(col, "Belvedere_Arcade_Fascia", (6.84, 2.75, 4.35), 7.6, 1.05, mat_belv_sign, yaw_rad=-math.pi * 0.5, frame_mat=mat_iron)

    # 8. Two Forked Jacaranda Courtyard Trees (Leaf-Cards)
    lib.build_jacaranda_tree(col, "Westgate_Courtyard_Tree_W", (-9.8, -8.2), height=5.8, crown_r=2.8, seed=61)
    lib.build_jacaranda_tree(col, "Westgate_Courtyard_Tree_E", (9.8, -8.2), height=5.6, crown_r=2.7, seed=73)

    out_glb = os.path.join(lib.OUT_MODEL_DIR, "westgate_belvedere_plaza.glb")
    lib.export_glb(out_glb)


if __name__ == "__main__":
    build_westgate_belvedere_plaza()
