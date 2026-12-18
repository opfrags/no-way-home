"""
LOC-09 (ZoneRoot_Borrowdale) — Borrowdale Village (Sam Levy's Village) Courtyard PBR Builder
Exports: assets/models/borrowdale_loc09/borrowdale_village_courtyard.glb (<= 2.5 MB)

Features:
- Iconic Sam Levy's Village red-brick & cream-plaster Cape-Dutch gabled retail arcade
- Central clock-gable centerpiece with illuminated clock face & SAM LEVY'S VILLAGE fascia
- Terracotta barrel-tile pitched roofs with ridge coping & dormers
- Multi-pane crystal-clear retail shopfronts with printed signs (VILLAGE VINTNERS,
  BORROWDALE BOOKS, THE CELLAR PATIO) & brick colonnade piers
- Cobbled courtyard paving (repo Harare plaza/kerb PBR), 2-tier octagonal stone fountain,
  raised planter beds, wrought-iron streetlamps, teak benches, and leaf-card palms & msasa trees
- ZERO static toy cars, ZERO sphere/cone trees
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import common_borrowdale_pbr as pbr


def build_courtyard(out_path: str) -> dict:
    pbr.reset_scene()
    col_ground = pbr.ensure_collection("CourtyardGround")
    col_arcade = pbr.ensure_collection("VillageArcade")
    col_props = pbr.ensure_collection("CourtyardProps")
    col_foliage = pbr.ensure_collection("CourtyardFoliage")

    # Materials (repo Harare PBR + procedural terracotta/stucco/signage/leaf-cards)
    mat_cobble = pbr.make_pbr_mat_from_repo(
        "Mat_VillageCobble", "harare_sidewalk_slabs", prefix="plaza_", max_dim=512,
        tint_rgb=(0.96, 0.90, 0.82), brightness=0.92, normal_strength=0.85,
    )
    mat_kerb = pbr.make_pbr_mat_from_repo(
        "Mat_VillageKerb", "kerb_stone", max_dim=384, normal_strength=0.75,
    )
    mat_brick = pbr.make_pbr_mat_from_repo(
        "Mat_SamLevyBrick", "facades/brick_terracotta", max_dim=512,
        tint_rgb=(0.95, 0.72, 0.62), brightness=0.94, normal_strength=0.85,
    )
    mat_sandstone = pbr.make_pbr_mat_from_repo(
        "Mat_VillageSandstone", "facades/sandstone", max_dim=384, normal_strength=0.70,
    )
    mat_cream = pbr.make_stucco_mat("Mat_CapeDutchCream", base_rgb=(0.92, 0.87, 0.76), rough=0.76)
    mat_tile = pbr.make_terracotta_tile_mat("Mat_VillageRoofTile", size=384)
    mat_timber = pbr.make_wood_mat("Mat_TeakTimber", base_rgb=(0.32, 0.19, 0.10), rough=0.45, planks=6)
    mat_iron = pbr.make_metal_mat("Mat_WroughtIron", base_rgb=(0.10, 0.11, 0.12), metallic=0.82, rough=0.38)
    mat_brass = pbr.make_metal_mat("Mat_HeritageBrass", base_rgb=(0.76, 0.60, 0.25), metallic=0.90, rough=0.26)
    mat_glass = pbr.make_glass_mat("Mat_ShopfrontGlass", tint=(0.16, 0.24, 0.28), alpha=0.22, rough=0.05)
    mat_lantern = pbr.make_emissive_mat("Mat_WarmLantern", color=(1.0, 0.84, 0.54), strength=3.6)
    mat_water = pbr.make_water_mat("Mat_CourtyardWater")
    mat_soil = pbr.make_stucco_mat("Mat_PlanterSoil", base_rgb=(0.24, 0.17, 0.12), rough=0.92, size=128)
    mat_bark = pbr.make_wood_mat("Mat_TreeBark", base_rgb=(0.28, 0.22, 0.17), rough=0.86, planks=12, size=128)
    mat_leaf = pbr.make_leaf_card_mat("Mat_VillageLeafCards", base_green=(0.16, 0.35, 0.14), tip_tint=(0.32, 0.49, 0.18))
    mat_palm = pbr.make_palm_frond_mat("Mat_VillagePalmFrond")
    mat_clock = pbr.make_clock_face_mat("Mat_SamLevyClockFace")

    # Crisp printed Sam Levy's Village signs
    mat_sign_main = pbr.make_sign_mat(
        "Mat_Sign_SamLevys", "SAM LEVY'S VILLAGE", "BORROWDALE COURTYARD",
        bg_rgb=(0.11, 0.16, 0.13), border_rgb=(0.85, 0.70, 0.32), text_rgb=(0.97, 0.91, 0.72),
    )
    mat_sign_vintners = pbr.make_sign_mat(
        "Mat_Sign_Vintners", "VILLAGE VINTNERS", "EST. 1990 HARARE",
        bg_rgb=(0.24, 0.08, 0.09), border_rgb=(0.84, 0.70, 0.36), text_rgb=(0.96, 0.90, 0.76),
    )
    mat_sign_books = pbr.make_sign_mat(
        "Mat_Sign_Books", "BORROWDALE BOOKS", "& ESPRESSO ARCADE",
        bg_rgb=(0.09, 0.13, 0.21), border_rgb=(0.82, 0.68, 0.35), text_rgb=(0.95, 0.92, 0.82),
    )
    mat_sign_gallery = pbr.make_sign_mat(
        "Mat_Sign_Gallery", "HIGHVELD GALLERY", "FINE ART & COFFEE",
        bg_rgb=(0.15, 0.13, 0.11), border_rgb=(0.82, 0.66, 0.32), text_rgb=(0.96, 0.91, 0.78),
    )

    # 1. Cobbled Pedestrian Courtyard Plinth & Kerb Border (30m x 22m)
    pbr.add_box("Courtyard_PavingSlab", (0.0, 0.0, -0.10), (30.0, 22.0, 0.20), mat=mat_cobble, col=col_ground, uv_scale=0.35)
    # Decorative herringbone central promenade inlay
    pbr.add_box("Courtyard_PromenadeWalk", (0.0, -1.0, 0.012), (24.0, 12.0, 0.024), mat=mat_sandstone, col=col_ground, uv_scale=0.45)
    # Perimeter stone kerb edges (south open for pedestrian arrival)
    pbr.add_box("Courtyard_KerbNorth", (0.0, 10.85, 0.08), (30.0, 0.35, 0.16), mat=mat_kerb, col=col_ground, bevel=0.02)
    pbr.add_box("Courtyard_KerbWest", (-14.85, 0.0, 0.08), (0.35, 22.0, 0.16), mat=mat_kerb, col=col_ground, bevel=0.02)
    pbr.add_box("Courtyard_KerbEast", (14.85, 0.0, 0.08), (0.35, 22.0, 0.16), mat=mat_kerb, col=col_ground, bevel=0.02)

    # 2. North Main Cape-Dutch Retail Arcade (spans X: -13..+13, Y: +6.0..+10.5)
    # Ground-floor red brick arcade + upper cream stucco level + terracotta pitched roof
    pbr.add_box("NorthArcade_GroundBrick", (0.0, 8.2, 2.0), (26.0, 4.6, 4.0), mat=mat_brick, col=col_arcade, uv_scale=0.45)
    pbr.add_box("NorthArcade_BeltCourse", (0.0, 8.15, 4.08), (26.4, 4.9, 0.22), mat=mat_cream, col=col_arcade, bevel=0.03)
    pbr.add_box("NorthArcade_UpperWall", (0.0, 8.3, 5.4), (25.6, 4.3, 2.5), mat=mat_cream, col=col_arcade, uv_scale=0.45)
    pbr.add_box("NorthArcade_Cornice", (0.0, 8.2, 6.72), (26.3, 4.8, 0.24), mat=mat_cream, col=col_arcade, bevel=0.04)
    pbr.add_prism_roof("NorthArcade_Roof", (0.0, 8.3, 6.82), 26.2, 4.8, 2.35, mat=mat_tile, col=col_arcade, ridge_along="X", overhang=0.45)
    # Decorative terracotta ridge bar
    pbr.add_box("NorthArcade_RidgeCap", (0.0, 8.3, 9.15), (26.6, 0.24, 0.22), mat=mat_tile, col=col_arcade, bevel=0.04)

    # Central Clock-Tower Gable Pavilion (signature Sam Levy's focal centerpiece)
    pbr.add_box("ClockPavilion_Body", (0.0, 7.6, 4.6), (6.4, 5.2, 9.2), mat=mat_brick, col=col_arcade, uv_scale=0.45)
    pbr.add_box("ClockPavilion_Plinth", (0.0, 7.55, 0.45), (6.7, 5.4, 0.90), mat=mat_sandstone, col=col_arcade, bevel=0.03)
    pbr.add_box("ClockPavilion_CreamBand", (0.0, 7.55, 4.15), (6.7, 5.4, 0.26), mat=mat_cream, col=col_arcade, bevel=0.03)
    pbr.add_box("ClockPavilion_UpperPanel", (0.0, 5.02, 7.0), (5.2, 0.14, 3.6), mat=mat_cream, col=col_arcade, bevel=0.03)
    pbr.add_cape_dutch_gable(
        "ClockPavilion_CapeGable", (0.0, 5.15, 9.0), width=6.5, height=3.1, thickness=0.44,
        mat=mat_cream, trim_mat=mat_sandstone, col=col_arcade,
    )
    # Illuminated Clock Face & Brass Bezel on the centerpiece gable
    pbr.add_cylinder(
        "ClockPavilion_Bezel", (0.0, 4.92, 8.2), 1.05, 1.05, 0.18, segments=24,
        mat=mat_brass, col=col_arcade, rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    pbr.add_cylinder(
        "ClockPavilion_Face", (0.0, 4.86, 8.2), 0.92, 0.92, 0.06, segments=24,
        mat=mat_clock, col=col_arcade, rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    # Apply planar UV on cylinder cap plane (local Z axis before X rotation)
    pbr.apply_planar_uv(bpy.data.objects["ClockPavilion_Face"].data, axis="Z")
    # Main SAM LEVY'S VILLAGE fascia sign
    pbr.add_box("Sign_SamLevys_Backing", (0.0, 4.95, 4.72), (5.5, 0.14, 1.15), mat=mat_iron, col=col_arcade, bevel=0.02)
    pbr.add_box(
        "Sign_SamLevys_Face", (0.0, 4.86, 4.72), (5.25, 0.04, 0.98),
        mat=mat_sign_main, col=col_arcade, planar_uv_axis="Y",
    )

    # Flanking Cape-Dutch Gables along the North Arcade
    for gx in (-9.2, 9.2):
        side_tag = "West" if gx < 0 else "East"
        pbr.add_cape_dutch_gable(
            f"NorthArcade_Gable_{side_tag}", (gx, 6.08, 6.65), width=5.2, height=2.65,
            thickness=0.38, mat=mat_cream, trim_mat=mat_sandstone, col=col_arcade,
        )
        # Upper multi-pane arched-style windows
        pbr.add_mullioned_window(
            f"NorthArcade_UpperWin_{side_tag}", (gx, 6.12, 5.45), 2.1, 1.55,
            mat_cream, mat_glass, col=col_arcade, cols=3, rows=2,
        )

    # Ground-floor shopfront bays & recessed display windows with printed fascia signs
    shop_bays = [
        (-9.4, mat_sign_vintners, "Vintners"),
        (0.0, None, "CentralArch"),
        (9.4, mat_sign_books, "Books"),
    ]
    for sx, smat, tag in shop_bays:
        pbr.add_mullioned_window(
            f"Shopfront_{tag}", (sx, 5.88, 1.85), 4.4, 2.7,
            mat_iron, mat_glass, col=col_arcade, cols=4, rows=2, depth=0.18,
        )
        # Warm interior shop glow backdrop behind glazing
        pbr.add_box(f"ShopGlow_{tag}", (sx, 6.15, 2.85), (3.8, 0.08, 0.25), mat=mat_lantern, col=col_arcade)
        if smat is not None:
            pbr.add_box(f"SignFrame_{tag}", (sx, 5.82, 3.65), (4.1, 0.12, 0.82), mat=mat_iron, col=col_arcade, bevel=0.02)
            pbr.add_box(f"SignFace_{tag}", (sx, 5.74, 3.65), (3.9, 0.04, 0.68), mat=smat, col=col_arcade, planar_uv_axis="Y")

    # Covered Brick Colonnade Arcade + Timber Pergola Beams along North Frontage
    for px in (-12.4, -6.2, -3.3, 3.3, 6.2, 12.4):
        pbr.add_box(f"ColonnadePier_{px:.1f}", (px, 3.65, 1.90), (0.58, 0.58, 3.80), mat=mat_brick, col=col_arcade, bevel=0.02)
        pbr.add_box(f"ColonnadeBase_{px:.1f}", (px, 3.65, 0.22), (0.72, 0.72, 0.44), mat=mat_sandstone, col=col_arcade, bevel=0.02)
        pbr.add_box(f"ColonnadeCap_{px:.1f}", (px, 3.65, 3.72), (0.72, 0.72, 0.20), mat=mat_cream, col=col_arcade, bevel=0.02)
    pbr.add_box("Colonnade_BeamMain", (0.0, 3.65, 3.92), (25.6, 0.34, 0.28), mat=mat_timber, col=col_arcade, bevel=0.02)
    # Cross timber pergola rafters
    for rx in range(-12, 13, 2):
        pbr.add_box(f"PergolaRafter_{rx}", (float(rx), 4.78, 4.02), (0.14, 2.5, 0.18), mat=mat_timber, col=col_arcade)

    # 3. West Return Retail Wing (framing the courtyard on X = -12.5, Y: -6..+5)
    pbr.add_box("WestWing_Brick", (-12.5, -0.5, 2.0), (4.4, 11.4, 4.0), mat=mat_brick, col=col_arcade, uv_scale=0.45)
    pbr.add_box("WestWing_Upper", (-12.5, -0.5, 5.05), (4.2, 11.2, 2.1), mat=mat_cream, col=col_arcade, uv_scale=0.45)
    pbr.add_prism_roof("WestWing_Roof", (-12.5, -0.5, 6.12), 4.4, 11.4, 1.95, mat=mat_tile, col=col_arcade, ridge_along="Y", overhang=0.4)
    pbr.add_cape_dutch_gable(
        "WestWing_Gable", (-10.35, -0.5, 5.95), width=4.8, height=2.3, thickness=0.36,
        mat=mat_cream, trim_mat=mat_sandstone, col=col_arcade, rot_z=-math.pi * 0.5,
    )
    pbr.add_mullioned_window(
        "WestWing_Shopfront1", (-10.26, 2.0, 1.85), 3.6, 2.5,
        mat_iron, mat_glass, col=col_arcade, rot_z=-math.pi * 0.5, cols=3, rows=2,
    )
    pbr.add_mullioned_window(
        "WestWing_Shopfront2", (-10.26, -3.0, 1.85), 3.6, 2.5,
        mat_iron, mat_glass, col=col_arcade, rot_z=-math.pi * 0.5, cols=3, rows=2,
    )
    pbr.add_box("WestWing_SignFrame", (-10.20, -0.5, 3.62), (0.12, 3.8, 0.78), mat=mat_iron, col=col_arcade, bevel=0.02)
    pbr.add_box("WestWing_SignFace", (-10.12, -0.5, 3.62), (0.04, 3.6, 0.64), mat=mat_sign_gallery, col=col_arcade, planar_uv_axis="X")

    # 4. East Low Courtyard Balustrade & Gateway Arch (leaves East open toward Wine Bar!)
    pbr.add_box("EastLowWall_North", (13.4, 2.2, 0.55), (0.45, 5.0, 1.1), mat=mat_brick, col=col_arcade, bevel=0.02)
    pbr.add_box("EastLowWall_NorthCap", (13.4, 2.2, 1.15), (0.58, 5.15, 0.12), mat=mat_sandstone, col=col_arcade, bevel=0.02)
    pbr.add_box("EastLowWall_South", (13.4, -6.2, 0.55), (0.45, 4.6, 1.1), mat=mat_brick, col=col_arcade, bevel=0.02)
    pbr.add_box("EastLowWall_SouthCap", (13.4, -6.2, 1.15), (0.58, 4.75, 0.12), mat=mat_sandstone, col=col_arcade, bevel=0.02)
    for gy in (-0.4, -3.8):
        pbr.add_box(f"EastGatewayPier_{gy:.1f}", (13.4, gy, 1.25), (0.76, 0.76, 2.5), mat=mat_brick, col=col_arcade, bevel=0.02)
        pbr.add_box(f"EastGatewayFinial_{gy:.1f}", (13.4, gy, 2.62), (0.88, 0.88, 0.24), mat=mat_sandstone, col=col_arcade, bevel=0.03)
        pbr.add_cylinder(f"EastGatewayLantern_{gy:.1f}", (13.4, gy, 2.98), 0.18, 0.24, 0.44, segments=8, mat=mat_lantern, col=col_props)
        pbr.add_cylinder(f"EastGatewayCap_{gy:.1f}", (13.4, gy, 3.28), 0.28, 0.04, 0.20, segments=8, mat=mat_iron, col=col_props)

    # 5. Centerpiece 2-Tier Octagonal Stone Courtyard Fountain (at 0, -2.2)
    fc = (0.0, -2.2)
    pbr.add_cylinder("Fountain_BaseStep", (fc[0], fc[1], 0.12), 3.15, 3.05, 0.24, segments=8, mat=mat_kerb, col=col_props, smooth=False)
    pbr.add_cylinder("Fountain_BasinWall", (fc[0], fc[1], 0.48), 2.55, 2.62, 0.68, segments=8, mat=mat_sandstone, col=col_props, smooth=False)
    pbr.add_cylinder("Fountain_BasinRim", (fc[0], fc[1], 0.86), 2.74, 2.74, 0.12, segments=8, mat=mat_cream, col=col_props, smooth=False)
    pbr.add_cylinder("Fountain_WaterDisc", (fc[0], fc[1], 0.74), 2.32, 2.32, 0.06, segments=16, mat=mat_water, col=col_props)
    pbr.add_cylinder("Fountain_Pedestal", (fc[0], fc[1], 1.25), 0.52, 0.36, 1.35, segments=12, mat=mat_sandstone, col=col_props)
    pbr.add_cylinder("Fountain_MidBowl", (fc[0], fc[1], 1.92), 0.42, 1.18, 0.34, segments=12, mat=mat_cream, col=col_props)
    pbr.add_cylinder("Fountain_UpperSpire", (fc[0], fc[1], 2.42), 0.24, 0.14, 0.72, segments=12, mat=mat_sandstone, col=col_props)
    pbr.add_cylinder("Fountain_TopBowl", (fc[0], fc[1], 2.78), 0.20, 0.56, 0.22, segments=12, mat=mat_cream, col=col_props)
    pbr.add_cylinder("Fountain_BrassNozzle", (fc[0], fc[1], 3.02), 0.08, 0.03, 0.32, segments=10, mat=mat_brass, col=col_props)

    # 6. Ornate Wrought-Iron Courtyard Streetlamps (4 around promenade)
    lamp_coords = [(-6.6, 1.4), (6.6, 1.4), (-6.6, -6.2), (6.6, -6.2)]
    for idx, (lx, ly) in enumerate(lamp_coords):
        pbr.add_cylinder(f"Lamp_Plinth_{idx}", (lx, ly, 0.35), 0.22, 0.15, 0.70, segments=10, mat=mat_iron, col=col_props)
        pbr.add_cylinder(f"Lamp_Pole_{idx}", (lx, ly, 2.15), 0.09, 0.055, 3.10, segments=10, mat=mat_iron, col=col_props)
        pbr.add_box(f"Lamp_Crossbar_{idx}", (lx, ly, 3.55), (0.85, 0.07, 0.07), mat=mat_iron, col=col_props)
        for side_x in (-0.34, 0.34):
            pbr.add_cylinder(f"Lamp_Globe_{idx}_{side_x:.1f}", (lx + side_x, ly, 3.84), 0.14, 0.19, 0.38, segments=8, mat=mat_lantern, col=col_props)
            pbr.add_cylinder(f"Lamp_Roof_{idx}_{side_x:.1f}", (lx + side_x, ly, 4.10), 0.23, 0.03, 0.18, segments=8, mat=mat_iron, col=col_props)

    # 7. Heritage Teak & Wrought-Iron Courtyard Benches (4 facing the fountain)
    benches = [
        (-5.2, -2.2, math.pi * 0.5),
        (5.2, -2.2, -math.pi * 0.5),
        (-3.2, -6.8, 0.0),
        (3.2, -6.8, 0.0),
    ]
    for idx, (bx, by, rot) in enumerate(benches):
        ca, sa = math.cos(rot), math.sin(rot)
        pbr.add_box(f"Bench_Seat_{idx}", (bx, by, 0.46), (1.85, 0.52, 0.07), mat=mat_timber, col=col_props, bevel=0.015, rot_euler=(0, 0, rot))
        back_x = bx - sa * 0.24
        back_y = by + ca * 0.24
        pbr.add_box(f"Bench_Back_{idx}", (back_x, back_y, 0.80), (1.85, 0.06, 0.42), mat=mat_timber, col=col_props, bevel=0.015, rot_euler=(0.15, 0, rot))
        for side in (-0.78, 0.78):
            lx = bx + ca * side
            ly = by + sa * side
            pbr.add_box(f"Bench_Leg_{idx}_{side:.1f}", (lx, ly, 0.30), (0.08, 0.54, 0.60), mat=mat_iron, col=col_props, rot_euler=(0, 0, rot))

    # 8. Raised Brick Planter Beds + Leaf-Card Msasa Trees & Royal Palms (ZERO sphere/cone trees!)
    planter_palms = [(-9.0, 2.2, 6.2, 301), (9.0, 2.2, 6.5, 302), (-8.8, -7.8, 5.8, 303), (8.8, -7.8, 6.1, 304)]
    for idx, (px, py, ph, seed) in enumerate(planter_palms):
        pbr.add_cylinder(f"Planter_Wall_{idx}", (px, py, 0.30), 1.35, 1.38, 0.60, segments=8, mat=mat_brick, col=col_props, smooth=False)
        pbr.add_cylinder(f"Planter_Rim_{idx}", (px, py, 0.63), 1.46, 1.46, 0.10, segments=8, mat=mat_sandstone, col=col_props, smooth=False)
        pbr.add_cylinder(f"Planter_Soil_{idx}", (px, py, 0.54), 1.24, 1.24, 0.08, segments=8, mat=mat_soil, col=col_props)
        pbr.build_royal_palm(f"CourtyardPalm_{idx}", (px, py, 0.56), mat_bark, mat_palm, col=col_foliage, height=ph, seed=seed)

    # Flanking Msasa shade trees with branching trunks & intersecting alpha leaf cards
    pbr.build_organic_tree("CourtyardMsasa_West", (-12.5, -8.4, 0.0), mat_bark, mat_leaf, col=col_foliage, height=5.5, canopy_radius=2.5, seed=401)
    pbr.build_organic_tree("CourtyardMsasa_East", (12.2, -9.2, 0.0), mat_bark, mat_leaf, col=col_foliage, height=5.2, canopy_radius=2.4, seed=402)

    return pbr.export_and_audit_glb(out_path, max_mb=2.5)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "borrowdale_village_courtyard.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_courtyard(out_file)
