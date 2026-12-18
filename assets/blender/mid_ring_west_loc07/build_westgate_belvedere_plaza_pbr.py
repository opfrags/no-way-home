"""
LOC-07: Westgate Terracotta Arched Colonnade & Fountain Court + Belvedere Brick Arcade (v2 Photoreal)
Exports: assets/models/mid_ring_west_loc07/westgate_belvedere_plaza.glb (<= 2.4 MB)

Real Harare Architectural References & v2 Photoreal Upgrades:
  - Westgate Shopping Centre (1995, Old Mutual Properties / Clinton & Evans):
    Spanish Colonial / Mediterranean Revival warm sandstone & ochre stucco colonnade with
    broad semicircular ground-floor arches, 512px ribbed Spanish terracotta clay tile roofs
    (slope-aligned UVs + half-barrel ridge/hip caps + charcoal fascia + galvanized gutters),
    wrought-iron upper Juliet balconies draped with bougainvillea, and open sunlit Fountain
    Court with octagonal tiered stone water basin.
  - Belvedere Corner Brick Arcade (East wing): classic mid-century Harare red-brick corner
    shops with open pedestrian arcade, crystal-clear shopfront_glass (Alpha=0.08) showing
    warm LED-lit retail interiors, crisp 3D extruded DejaVuSans-Bold signage, Mukwa benches,
    and crooked furrowed-bark Harare Jacaranda courtyard trees.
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

    # Core Real Photogrammetry PBR Materials (PolyHaven pbr_fp07)
    mat_sandstone = lib.make_fp07_pbr_material(
        "westgate_ochre_stucco", "plaster_stucco", grade_key="wg_ochre",
        target_mean=(0.86, 0.77, 0.62), detail_strength=0.55, normal_strength=0.62, rough_clamp=(0.64, 0.94)
    )
    mat_brick = lib.make_fp07_pbr_material(
        "belvedere_red_brick", "brick_red", grade_key="belv_brk",
        gain=1.08, lift=0.02, tint=(1.04, 0.94, 0.88), normal_strength=0.95, rough_clamp=(0.56, 0.94)
    )
    mat_plaza = lib.make_fp07_pbr_material(
        "westgate_plaza_slabs", "pavers_interlock", grade_key="wg_pave",
        gain=1.22, lift=0.06, tint=(1.03, 0.98, 0.92), normal_strength=0.72, rough_clamp=(0.58, 0.92)
    )
    mat_kerb = lib.make_fp07_pbr_material(
        "westgate_fountain_stone", "stone_ashlar", grade_key="wg_ftn",
        gain=1.02, tint=(0.98, 0.95, 0.88), normal_strength=0.68, rough_clamp=(0.55, 0.92)
    )
    mat_terracotta = lib.make_terracotta_tile_pbr("westgate_terracotta_tiles", seed=21)
    mat_ridge_clay = lib.make_pbr_solid("westgate_ridge_clay", (0.36, 0.12, 0.06), roughness=0.66)
    mat_galv = lib.make_pbr_solid("westgate_galv_gutters", (0.58, 0.61, 0.64), roughness=0.34, metallic=0.84)
    mat_iron = lib.make_pbr_solid("westgate_wrought_iron", (0.09, 0.10, 0.11), roughness=0.38, metallic=0.82)
    mat_glass = lib.make_shopfront_glass("shopfront_glass", tint=(0.84, 0.93, 0.97), alpha=0.08)
    mat_water = lib.make_water_material("westgate_fountain_water")
    mat_interior = lib.make_repo_pbr_material(
        "westgate_shop_interior", "facades/modern_concrete", tint=(0.98, 0.94, 0.86), rough_mult=1.1, normal_strength=0.2, max_dim=256
    )
    mat_shop_floor = lib.make_ceramic_kitchen_tile_pbr(
        "westgate_shop_tile", tiles_per_side=4, base_rgb=(0.88, 0.83, 0.75), base_rough=0.24, seed=77
    )
    mat_warm_light = lib.make_pbr_solid(
        "westgate_lantern_glow", (1.0, 0.90, 0.66), roughness=0.18, emission=(1.0, 0.86, 0.54), emission_strength=3.8
    )
    mat_timber = lib.make_mukwa_wood_pbr("westgate_mukwa_timber", base_rgb=(0.24, 0.12, 0.055), roughness=0.42, seed=67)
    mat_goods_a = lib.make_pbr_solid("westgate_display_terra", (0.80, 0.32, 0.12), roughness=0.52)
    mat_goods_b = lib.make_pbr_solid("westgate_display_teal", (0.14, 0.52, 0.54), roughness=0.48)
    mat_boug = lib.make_leaf_card_material(
        "westgate_bougainvillea",
        base_rgb=(0.74, 0.09, 0.38),
        tip_rgb=(0.95, 0.28, 0.58),
        accent_rgb=(0.98, 0.48, 0.72),
        seed=43,
        style="blossom",
    )

    # 3D Extruded Signage Materials
    mat_wg_board = lib.make_pbr_solid("westgate_sign_board", (0.36, 0.11, 0.07), roughness=0.36, metallic=0.14)
    mat_belv_board = lib.make_pbr_solid("belvedere_sign_board", (0.05, 0.18, 0.13), roughness=0.36, metallic=0.14)
    mat_letter_cream = lib.make_pbr_solid(
        "westgate_letter_cream", (0.98, 0.95, 0.86), roughness=0.24, emission=(0.98, 0.94, 0.82), emission_strength=0.35
    )
    mat_letter_gold = lib.make_pbr_solid(
        "westgate_letter_gold", (0.94, 0.74, 0.20), roughness=0.24, metallic=0.60, emission=(0.94, 0.72, 0.18), emission_strength=0.28
    )

    # 1. Sunlit Open Plaza Paving (30m x 24m)
    bm_pl = bmesh.new()
    lib.add_box(bm_pl, (0.0, 0.0, 0.08), (30.0, 24.0, 0.16))
    lib.finalize_bmesh(bm_pl, "Westgate_Plaza_Floor", mat_plaza, col, uv_scale=0.24)

    # 2. Central Octagonal Tiered Fountain Basin at (0.0, -2.5)
    fx, fy = 0.0, -2.5
    bm_ft = bmesh.new()
    lib.add_cylinder(bm_ft, (fx, fy, 0.24), 4.35, 0.18, segments=8)
    for i in range(8):
        ang = (i / 8.0) * math.tau + math.pi / 8.0
        wx = fx + math.cos(ang) * 3.55
        wy = fy + math.sin(ang) * 3.55
        lib.add_box(bm_ft, (wx, wy, 0.62), (0.42, 2.85, 0.68), rot_euler=(0.0, 0.0, ang))
    lib.add_cylinder(bm_ft, (fx, fy, 1.25), 0.58, 1.95, segments=14)
    lib.add_cone(bm_ft, (fx, fy, 1.72), 0.70, 1.65, 0.42, segments=14)
    lib.add_cone(bm_ft, (fx, fy, 2.55), 0.42, 0.98, 0.34, segments=14)
    lib.add_cone(bm_ft, (fx, fy, 3.15), 0.32, 0.08, 0.62, segments=12)
    for px, py in ((-9.8, -8.2), (9.8, -8.2)):
        lib.add_cylinder(bm_ft, (px, py, 0.34), 1.35, 0.38, segments=10)
        lib.add_cylinder(bm_ft, (px, py, 0.54), 1.44, 0.08, segments=10)
    lib.finalize_bmesh(bm_ft, "Westgate_Fountain_Stonework", mat_kerb, col, uv_scale=0.45, bevel_width=0.02)

    bm_w = bmesh.new()
    lib.add_cylinder(bm_w, (fx, fy, 0.78), 3.38, 0.08, segments=8)
    lib.add_cylinder(bm_w, (fx, fy, 1.88), 1.48, 0.06, segments=14)
    lib.add_cylinder(bm_w, (fx, fy, 2.68), 0.85, 0.05, segments=14)
    # Central water plume spire
    lib.add_cone(bm_w, (fx, fy, 3.68), 0.14, 0.03, 0.65, segments=10)
    lib.finalize_bmesh(bm_w, "Westgate_Fountain_Water", mat_water, col, smooth=True)

    # 3. Westgate North Mediterranean Arched Colonnade Wing (X in [-13.5, 5.5], Y in [3.2, 10.6])
    bm_wg = bmesh.new()
    arch_centers = [-11.2, -7.6, -4.0, -0.4, 3.2]
    pier_xs = [-13.0, -9.4, -5.8, -2.2, 1.4, 5.0]
    for px in pier_xs:
        lib.add_box(bm_wg, (px, 3.5, 0.40), (0.72, 0.72, 0.48))
        lib.add_box(bm_wg, (px, 3.5, 1.65), (0.58, 0.58, 2.15))
        lib.add_box(bm_wg, (px, 3.5, 2.78), (0.70, 0.70, 0.18))
    for ax in arch_centers:
        lib.add_arch_spandrel(bm_wg, ax, 3.5, z_spring=2.75, span_w=3.6, arch_r=1.52, wall_thick=0.56, spandrel_top_z=4.55, axis="X", segs=12)
    lib.add_box(bm_wg, (-4.0, 3.5, 6.10), (18.6, 0.52, 3.10))
    lib.add_box(bm_wg, (-4.0, 10.4, 3.90), (18.6, 0.36, 7.5))
    lib.add_box(bm_wg, (-13.1, 7.0, 3.90), (0.36, 7.2, 7.5))
    lib.add_box(bm_wg, (5.1, 7.0, 3.90), (0.36, 7.2, 7.5))
    lib.add_box(bm_wg, (-4.0, 7.0, 4.45), (18.4, 7.0, 0.28))
    for px in pier_xs:
        lib.add_box(bm_wg, (px, 6.5, 2.25), (0.45, 0.30, 4.15))
    lib.add_box(bm_wg, (-4.0, 6.5, 4.05), (18.2, 0.30, 0.72))
    lib.add_box(bm_wg, (-4.0, 3.22, 4.55), (18.9, 0.22, 0.22))
    lib.add_box(bm_wg, (-4.0, 3.22, 7.62), (19.0, 0.30, 0.24))
    lib.finalize_bmesh(bm_wg, "Westgate_Mediterranean_Colonnade", mat_sandstone, col, uv_scale=0.35, bevel_width=0.015)

    # 4. Belvedere Red-Brick Corner Arcade Wing (East side: X in [6.8, 13.8], Y in [-4.5, 9.8])
    bm_belv = bmesh.new()
    for py in (-4.0, -0.5, 3.0, 6.5, 9.5):
        lib.add_box(bm_belv, (7.2, py, 0.45), (0.64, 0.64, 0.56))
        lib.add_box(bm_belv, (7.2, py, 2.25), (0.50, 0.50, 3.10))
    lib.add_box(bm_belv, (7.2, 2.75, 4.35), (0.58, 14.2, 1.15))
    lib.add_box(bm_belv, (10.5, 2.75, 4.65), (6.6, 14.2, 0.30))
    lib.add_box(bm_belv, (13.65, 2.75, 2.45), (0.34, 14.2, 4.6))
    lib.add_box(bm_belv, (11.5, -4.15, 2.45), (4.5, 0.34, 4.6))
    lib.add_box(bm_belv, (11.5, 9.65, 2.45), (4.5, 0.34, 4.6))
    lib.add_box(bm_belv, (9.5, 2.75, 0.58), (0.28, 13.4, 0.85))
    lib.add_box(bm_belv, (9.5, 2.75, 4.10), (0.32, 13.6, 0.85))
    lib.finalize_bmesh(bm_belv, "Belvedere_Brick_Arcade", mat_brick, col, uv_scale=0.45, bevel_width=0.015)

    # 5. Ribbed Spanish Terracotta Tiled Pitched Roofs + Half-Barrel Clay Ridge Caps + Rain Gutters!
    bm_rf = bmesh.new()
    bm_rdg = bmesh.new()
    lib.add_pitched_roof_hip_uv(bm_rf, -4.0, 7.0, 7.65, 19.0, 7.4, 2.55, overhang=0.68, uv_scale=0.52, ridge_bm=bm_rdg)
    lib.add_pitched_roof_hip_uv(bm_rf, 10.5, 2.75, 4.80, 6.8, 14.4, 2.05, overhang=0.58, uv_scale=0.52, ridge_bm=bm_rdg)
    lib.finalize_bmesh(bm_rf, "Westgate_Belvedere_Terracotta_Roofs", mat_terracotta, col, preserve_uvs=True)
    lib.finalize_bmesh(bm_rdg, "Westgate_Roof_Ridge_Caps", mat_ridge_clay, col, smooth=True)

    bm_gut = bmesh.new()
    lib.add_cylinder(bm_gut, (-4.0, 2.56, 7.58), 0.075, 20.4, segments=10, rot_euler=(0.0, math.pi * 0.5, 0.0))
    lib.add_cylinder(bm_gut, (6.46, 2.75, 4.74), 0.070, 15.6, segments=10, rot_euler=(math.pi * 0.5, 0.0, 0.0))
    for dx in (-13.1, 5.0):
        lib.add_cylinder(bm_gut, (dx, 3.15, 3.85), 0.048, 7.4, segments=8)
    for py in (-4.0, 9.5):
        lib.add_cylinder(bm_gut, (6.85, py, 2.40), 0.045, 4.6, segments=8)
    lib.finalize_bmesh(bm_gut, "Westgate_Belvedere_Gutters", mat_galv, col, smooth=True)

    # 6. Crystal-Clear Shopfront Glass, Wrought-Iron Juliet Balconies & Colonnade Lanterns
    bm_gl = bmesh.new()
    bm_ir = bmesh.new()
    bm_lt = bmesh.new()
    for ax in arch_centers:
        lib.add_box(bm_gl, (ax, 6.5, 2.15), (3.1, 0.025, 3.2))
        lib.add_box(bm_ir, (ax - 1.55, 6.5, 2.15), (0.07, 0.12, 3.3))
        lib.add_box(bm_ir, (ax + 1.55, 6.5, 2.15), (0.07, 0.12, 3.3))
        lib.add_box(bm_ir, (ax, 6.5, 3.72), (3.18, 0.12, 0.08))
        lib.add_box(bm_ir, (ax, 3.12, 5.05), (1.85, 0.42, 0.08))
        for bx_i in range(7):
            lib.add_cylinder(bm_ir, (ax - 0.84 + bx_i * 0.28, 2.94, 5.52), 0.014, 0.90, segments=6)
        lib.add_box(bm_ir, (ax, 2.94, 5.96), (1.85, 0.04, 0.04))
        lib.add_box(bm_gl, (ax, 3.24, 6.05), (1.55, 0.025, 1.85))
        lib.add_cylinder(bm_lt, (ax, 5.0, 3.85), 0.14, 0.28, segments=10)
        # Warm interior shop LED strip right behind glass
        lib.add_box(bm_lt, (ax, 7.2, 3.65), (2.4, 0.14, 0.05))

    for by in (-2.25, 1.25, 4.75, 8.0):
        lib.add_box(bm_gl, (9.5, by, 2.30), (0.025, 3.05, 2.65))
        lib.add_box(bm_ir, (9.5, by - 1.55, 2.30), (0.12, 0.07, 2.75))
        lib.add_box(bm_ir, (9.5, by + 1.55, 2.30), (0.12, 0.07, 2.75))
        lib.add_cylinder(bm_lt, (8.35, by, 3.95), 0.14, 0.26, segments=10)
        lib.add_box(bm_lt, (10.4, by, 3.72), (0.14, 2.4, 0.05))

    lib.finalize_bmesh(bm_gl, "Westgate_Belvedere_Glass", mat_glass, col)
    lib.finalize_bmesh(bm_ir, "Westgate_Ironwork_Mullions", mat_iron, col)
    lib.finalize_bmesh(bm_lt, "Westgate_Colonnade_Lanterns", mat_warm_light, col, smooth=True)

    # Furnished Warm-Lit Shop Interiors + Mukwa Courtyard Benches
    bm_in = bmesh.new()
    bm_fl = bmesh.new()
    bm_ga = bmesh.new()
    bm_gb = bmesh.new()
    lib.add_box(bm_in, (-4.0, 9.6, 2.1), (17.6, 0.14, 3.8))
    lib.add_box(bm_in, (12.8, 2.75, 2.1), (0.14, 13.0, 3.8))
    lib.add_box(bm_fl, (-4.0, 8.1, 0.20), (17.6, 3.2, 0.08))
    lib.add_box(bm_fl, (11.2, 2.75, 0.20), (3.4, 13.0, 0.08))
    for i, ax in enumerate(arch_centers):
        lib.add_box(bm_ga if i % 2 == 0 else bm_gb, (ax, 7.6, 0.92), (1.8, 0.65, 0.95))
    for i, by in enumerate((-2.25, 1.25, 4.75, 8.0)):
        lib.add_box(bm_gb if i % 2 == 0 else bm_ga, (10.8, by, 0.92), (0.68, 1.8, 0.95))
    lib.finalize_bmesh(bm_in, "Westgate_Shop_Interiors", mat_interior, col, uv_scale=0.4)
    lib.finalize_bmesh(bm_fl, "Westgate_Shop_Floors", mat_shop_floor, col, uv_scale=0.55)
    lib.finalize_bmesh(bm_ga, "Westgate_Shop_Displays_A", mat_goods_a, col)
    lib.finalize_bmesh(bm_gb, "Westgate_Shop_Displays_B", mat_goods_b, col)

    bm_bn = bmesh.new()
    for bx, by, yaw in ((-5.8, -2.5, math.pi * 0.5), (4.8, -6.8, 0.0), (-4.8, -6.8, 0.0)):
        lib.add_box(bm_bn, (bx, by, 0.56), (1.85, 0.48, 0.07), rot_euler=(0.0, 0.0, yaw))
        lib.add_box(bm_bn, (bx, by, 0.88), (1.85, 0.06, 0.34), rot_euler=(0.0, 0.0, yaw))
        lib.add_box(bm_bn, (bx, by, 0.34), (1.65, 0.36, 0.38), rot_euler=(0.0, 0.0, yaw))
    lib.finalize_bmesh(bm_bn, "Westgate_Plaza_Benches", mat_timber, col, uv_scale=0.6, bevel_width=0.008)

    # Bougainvillea sprays cascading from upper Mediterranean Juliet balconies
    bm_bg = bmesh.new()
    for i, ax in enumerate(arch_centers):
        if i % 2 == 0:
            lib.add_leaf_card_cluster(bm_bg, (ax, 2.86, 5.25), radius=0.68, card_count=9, card_size=0.58, seed=181 + i)
    m_bg = bpy.data.meshes.new("Westgate_Balcony_Bougainvillea")
    bm_bg.to_mesh(m_bg)
    bm_bg.free()
    o_bg = bpy.data.objects.new("Westgate_Balcony_Bougainvillea", m_bg)
    o_bg.data.materials.append(mat_boug)
    lib.link_obj(o_bg, col)

    # 7. Crisp 3D Extruded DejaVuSans-Bold Architectural Fascia Signage!
    lib.add_3d_text_sign(
        col,
        "Westgate_Main_Fascia",
        title="WESTGATE FOUNTAIN COURT",
        subtitle="COLONNADE & CAFES",
        center=(-4.0, 3.06, 4.65),
        width=7.6,
        height=1.10,
        board_mat=mat_wg_board,
        letter_mat=mat_letter_cream,
        subtitle_mat=mat_letter_gold,
        accent_bar_mat=mat_letter_gold,
        frame_mat=mat_iron,
        yaw_rad=0.0,
        thickness=0.10,
        letter_extrude=0.036,
    )
    lib.add_3d_text_sign(
        col,
        "Belvedere_Arcade_Fascia",
        title="BELVEDERE CORNER ARCADE",
        subtitle="BISHOP GAUL AVE",
        center=(6.80, 2.75, 4.35),
        width=7.4,
        height=1.02,
        board_mat=mat_belv_board,
        letter_mat=mat_letter_cream,
        subtitle_mat=mat_letter_gold,
        accent_bar_mat=mat_letter_gold,
        frame_mat=mat_iron,
        yaw_rad=-math.pi * 0.5,
        thickness=0.10,
        letter_extrude=0.034,
    )

    # 8. Two Crooked Furrowed-Bark Harare Jacaranda Courtyard Trees (Leaf-Cards)
    lib.build_jacaranda_tree(col, "Westgate_Courtyard_Tree_W", (-9.8, -8.2), height=5.8, crown_r=2.8, seed=61, base_z=0.35)
    lib.build_jacaranda_tree(col, "Westgate_Courtyard_Tree_E", (9.8, -8.2), height=5.6, crown_r=2.7, seed=73, base_z=0.35)

    out_glb = os.path.join(lib.OUT_MODEL_DIR, "westgate_belvedere_plaza.glb")
    lib.export_glb(out_glb, max_mb=2.38)


if __name__ == "__main__":
    build_westgate_belvedere_plaza()
