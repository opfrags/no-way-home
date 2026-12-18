"""
LOC-09 (ZoneRoot_Borrowdale) — Borrowdale Village (Sam Levy's Village) Courtyard PBR Builder (v3 Real-Ref)
Exports: assets/models/borrowdale_loc09/borrowdale_village_courtyard.glb (<= 2.35 MB)

Real Harare Reference Upgrades (matched to SBM Architects real photos of Sam Levy's Village):
- Iconic repeating Harare red face-brick gables with bold black-and-white Mock-Tudor timber-framed
  glass/cream square grid lattices & crisp white fascia trim (loc09_sbm_0.jpg)
- Weathered earthy brown/taupe ribbed concrete pantile roofs (ZERO bright neon orange!)
- Central red-brick Clock Tower Pavilion with smooth 48-seg Cape-Dutch crown molding,
  architectural 3D Roman-numeral clock face & crisp 3D extruded SAM LEVY'S VILLAGE signage
- Authentic low octagonal heavily rusticated golden-sandstone ashlar courtyard fountain basin
  with dark reflective water & radial starburst/dandelion jet spray (loc09_sbm_2.jpg)
- Full reddish-brown interlocking herringbone clay brick courtyard paving (ZERO flat grey slabs!)
- 4 Victorian fluted black cast-iron streetlamps with glowing hexagonal lantern glass (loc09_sbm_2.jpg)
- Raised red-brick planter beds bursting with crimson hibiscus/bougainvillea shrubs, terracotta
  potted shrubs along smooth cream colonnade columns & tall slender silvery-ringed Queen Palms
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

    # Core Real-Reference Architectural & Natural PBR Materials
    mat_herringbone = pbr.make_herringbone_paver_mat("Mat_SamLevyHerringbone", size=384)
    mat_sandstone_walk = pbr.make_carved_sandstone_mat(
        "Mat_VillageSandstoneTrim", size=256, warm_tint=(0.94, 0.84, 0.68), ashlar=True,
    )
    mat_fountain_ashlar = pbr.make_rusticated_ashlar_mat("Mat_FountainRusticatedAshlar", size=384)
    mat_wet_stone = pbr.make_wet_stone_mat("Mat_FountainWetStone", size=192)
    mat_kerb = pbr.make_concrete_raw_mat("Mat_VillageKerb", size=192, brightness=1.10)
    mat_brick = pbr.make_brick_red_mat("Mat_SamLevyBrick", size=384)
    mat_cream = pbr.make_stucco_mat("Mat_VillageCreamPlaster", base_rgb=(0.91, 0.87, 0.78), rough=0.76, size=256)
    mat_white_fascia = pbr.make_stucco_mat("Mat_VillageWhiteFascia", base_rgb=(0.95, 0.94, 0.90), rough=0.68, size=64)
    mat_ac_white = pbr.make_stucco_mat("Mat_ACCondenserWhite", base_rgb=(0.86, 0.85, 0.82), rough=0.52, size=64)
    mat_bin_green = pbr.make_stucco_mat("Mat_MunicipalBinGreen", base_rgb=(0.14, 0.34, 0.16), rough=0.62, size=64)
    # Authentic weathered earthy taupe-brown concrete tile roof (loc09_sbm_0.jpg — NOT bright orange!)
    mat_tile = pbr.make_terracotta_tile_mat("Mat_SamLevyWeatheredTile", size=384, palette="weathered_brown")
    mat_tudor_black = pbr.make_metal_mat("Mat_TudorBlackTimber", base_rgb=(0.06, 0.06, 0.07), metallic=0.12, rough=0.52)
    mat_timber = pbr.make_wood_mat("Mat_TeakTimber", base_rgb=(0.34, 0.20, 0.10), rough=0.44, planks=6, size=256)
    mat_iron = pbr.make_metal_mat("Mat_VictorianCastIron", base_rgb=(0.06, 0.07, 0.08), metallic=0.86, rough=0.34)
    mat_copper = pbr.make_metal_mat("Mat_WeatheredGutter", base_rgb=(0.24, 0.20, 0.17), metallic=0.72, rough=0.42)
    mat_brass = pbr.make_metal_mat("Mat_HeritageBrass", base_rgb=(0.82, 0.64, 0.26), metallic=0.92, rough=0.24)
    mat_gold = pbr.make_gold_leaf_mat("Mat_SamLevyGoldLeaf")
    mat_board_charcoal = pbr.make_heritage_board_mat("Mat_SignCharcoal", base_rgb=(0.07, 0.08, 0.09))
    mat_board_green = pbr.make_heritage_board_mat("Mat_HeritageDarkGreen", base_rgb=(0.04, 0.12, 0.07))
    mat_board_burgundy = pbr.make_heritage_board_mat("Mat_HeritageBurgundy", base_rgb=(0.18, 0.04, 0.05))
    mat_glass = pbr.make_glass_mat("Mat_ShopfrontGlass", tint=(0.82, 0.90, 0.94), alpha=0.08, rough=0.03, ior=1.12)
    mat_gable_glass = pbr.make_glass_mat("Mat_TudorGableGlass", tint=(0.74, 0.82, 0.86), alpha=0.20, rough=0.06, ior=1.22)
    mat_lantern = pbr.make_emissive_mat("Mat_WarmLantern", color=(1.0, 0.86, 0.56), strength=5.8)
    mat_shop_glow = pbr.make_emissive_mat("Mat_ShopInteriorWarm", color=(1.0, 0.80, 0.46), strength=2.8)
    # Dark reflective basin water like loc09_sbm_2.jpg & loc09_samlevys_web_0.jpg
    mat_water = pbr.make_water_mat("Mat_CourtyardWater", tint=(0.04, 0.14, 0.18), alpha=0.68)
    mat_spout = pbr.make_water_spout_mat("Mat_FountainSpray")
    mat_basin_floor = pbr.make_stone_granite_mat("Mat_BasinDarkSlate", base_rgb=(0.04, 0.07, 0.09), vein_rgb=(0.10, 0.18, 0.22), rough=0.28, size=128)
    mat_soil = pbr.make_stucco_mat("Mat_PlanterSoil", base_rgb=(0.20, 0.14, 0.09), rough=0.94, size=64)
    mat_terracotta_pot = pbr.make_stucco_mat("Mat_TerracottaPot", base_rgb=(0.56, 0.27, 0.16), rough=0.72, size=64)
    mat_palm_bark = pbr.make_palm_bark_mat("Mat_QueenPalmBark", size=256)
    mat_msasa_bark = pbr.make_msasa_bark_mat("Mat_VillageMsasaBark", size=256)
    mat_crownshaft = pbr.make_stucco_mat("Mat_VillageCrownshaft", base_rgb=(0.16, 0.36, 0.13), rough=0.45, size=64)
    mat_leaf = pbr.make_leaf_card_mat("Mat_VillageLeafCards", base_green=(0.13, 0.30, 0.10), tip_tint=(0.34, 0.45, 0.14), size=160)
    mat_bright_shrub = pbr.make_leaf_card_mat("Mat_PottedBrightShrub", base_green=(0.16, 0.38, 0.10), tip_tint=(0.44, 0.56, 0.14), size=128)
    mat_hibiscus = pbr.make_hibiscus_leaf_mat("Mat_HibiscusCrimson", blossom_rgb=(0.86, 0.10, 0.16), size=128)
    mat_bougainvillea = pbr.make_hibiscus_leaf_mat("Mat_BougainvilleaMagenta", blossom_rgb=(0.76, 0.10, 0.44), size=128)
    mat_palm = pbr.make_palm_frond_mat("Mat_VillagePalmFrond", size=224)
    mat_clock_dial = pbr.make_clock_dial_backing_mat("Mat_SamLevyClockDial", size=192)

    # 1. Full Reddish-Brown Herringbone Clay Brick Courtyard Plaza (30m x 22m — ZERO flat grey slabs!)
    pbr.add_box("Courtyard_HerringbonePlaza", (0.0, 0.0, -0.10), (30.0, 22.0, 0.20), mat=mat_herringbone, col=col_ground, uv_scale=0.38)
    # Recessed sandstone drainage border band & octagonal brick-and-stone apron around fountain
    pbr.add_box("Courtyard_PromenadeBandN", (0.0, 3.4, 0.008), (26.4, 0.42, 0.018), mat=mat_sandstone_walk, col=col_ground, uv_scale=0.55)
    pbr.add_box("Courtyard_PromenadeBandS", (0.0, -7.8, 0.008), (26.4, 0.42, 0.018), mat=mat_sandstone_walk, col=col_ground, uv_scale=0.55)
    pbr.add_cylinder("Courtyard_FountainApronStone", (0.0, -2.2, 0.012), 4.15, 4.15, 0.020, segments=8, mat=mat_sandstone_walk, col=col_ground, smooth=False, uv_scale=0.55)
    pbr.add_cylinder("Courtyard_FountainApronBrick", (0.0, -2.2, 0.020), 3.72, 3.72, 0.018, segments=8, mat=mat_herringbone, col=col_ground, smooth=False, uv_scale=0.45)
    # Perimeter dressed kerb edges
    pbr.add_box("Courtyard_KerbNorth", (0.0, 10.85, 0.08), (30.0, 0.36, 0.16), mat=mat_kerb, col=col_ground, bevel=0.025)
    pbr.add_box("Courtyard_KerbWest", (-14.85, 0.0, 0.08), (0.36, 22.0, 0.16), mat=mat_kerb, col=col_ground, bevel=0.025)
    pbr.add_box("Courtyard_KerbEast", (14.85, 0.0, 0.08), (0.36, 22.0, 0.16), mat=mat_kerb, col=col_ground, bevel=0.025)
    pbr.add_box("Courtyard_KerbSouth", (0.0, -10.88, 0.05), (30.0, 0.28, 0.10), mat=mat_kerb, col=col_ground, bevel=0.02)

    # 2. North Main Sam Levy's Village Brick Arcade (X: -13..+13, Y: +6.0..+10.5)
    # Full Harare red face-brick lower & upper facade with crisp white fascia trim (matching loc09_sbm_0.jpg)
    pbr.add_box("NorthArcade_GroundBrick", (0.0, 8.2, 2.0), (26.0, 4.6, 4.0), mat=mat_brick, col=col_arcade, uv_scale=0.52)
    pbr.add_box("NorthArcade_BeltFascia", (0.0, 8.12, 4.06), (26.5, 4.96, 0.28), mat=mat_white_fascia, col=col_arcade, bevel=0.025)
    pbr.add_box("NorthArcade_UpperBrick", (0.0, 8.3, 5.45), (25.6, 4.3, 2.6), mat=mat_brick, col=col_arcade, uv_scale=0.52)
    pbr.add_box("NorthArcade_EavesFascia", (0.0, 8.2, 6.76), (26.5, 4.92, 0.26), mat=mat_white_fascia, col=col_arcade, bevel=0.03)
    pbr.add_prism_roof(
        "NorthArcade_Roof", (0.0, 8.3, 6.88), 26.2, 4.8, 2.42,
        mat=mat_tile, col=col_arcade, ridge_along="X", overhang=0.46,
        uv_scale=0.56, gutter_mat=mat_copper, ridge_mat=mat_tile,
    )
    for dx in (-12.9, 12.9):
        pbr.add_cylinder(f"NorthArcade_Downspout_{dx:.1f}", (dx, 5.88, 3.4), 0.045, 0.045, 6.7, segments=8, mat=mat_copper, col=col_arcade)

    # Iconic Repeating Sam Levy's Mock-Tudor Black-and-White Grid-Lattice Brick Gables (4 flanking bays!)
    # Directly inspired by the rhythmic row of pitched grid-lattice gables in loc09_sbm_0.jpg!
    for gx, tag in ((-10.4, "WestOuter"), (-5.7, "WestInner"), (5.7, "EastInner"), (10.4, "EastOuter")):
        pbr.add_sam_levys_tudor_gable(
            f"NorthArcade_TudorGable_{tag}", (gx, 6.02, 4.22),
            width=4.35, height=4.75, depth=0.48,
            brick_mat=mat_brick, cream_mat=mat_cream, timber_mat=mat_tudor_black,
            roof_mat=mat_tile, fascia_mat=mat_white_fascia, glass_mat=mat_gable_glass,
            col=col_arcade, rot_z=0.0, cols=6, rows=5, roof_return_depth=2.8,
        )

    # Central Sam Levy's Clock-Tower Pavilion (brick tower + 48-seg Cape-Dutch crown + Roman clock)
    pbr.add_box("ClockPavilion_Body", (0.0, 7.6, 4.6), (6.0, 5.2, 9.2), mat=mat_brick, col=col_arcade, uv_scale=0.52)
    pbr.add_box("ClockPavilion_Plinth", (0.0, 7.55, 0.45), (6.36, 5.44, 0.90), mat=mat_sandstone_walk, col=col_arcade, bevel=0.03)
    for qx in (-3.02, 3.02):
        for qz in (1.35, 2.35, 3.35, 5.35, 6.35, 7.35, 8.35):
            pbr.add_box(f"ClockQuoin_{qx:.1f}_{qz:.1f}", (qx, 5.04, qz), (0.34, 0.16, 0.42), mat=mat_sandstone_walk, col=col_arcade, bevel=0.02)
    pbr.add_box("ClockPavilion_WhiteBand", (0.0, 7.55, 4.12), (6.40, 5.48, 0.28), mat=mat_white_fascia, col=col_arcade, bevel=0.03)
    pbr.add_box("ClockPavilion_UpperPanel", (0.0, 5.02, 7.05), (4.9, 0.14, 3.65), mat=mat_cream, col=col_arcade, bevel=0.03)
    pbr.add_box("ClockPavilion_UpperCornice", (0.0, 5.02, 8.95), (6.4, 0.34, 0.24), mat=mat_white_fascia, col=col_arcade, bevel=0.035)
    # Smooth 48-segment Cape-Dutch Centerpiece Gable crown
    pbr.add_cape_dutch_gable(
        "ClockPavilion_CapeGable", (0.0, 5.15, 9.04), width=6.2, height=3.15, thickness=0.44,
        mat=mat_cream, trim_mat=mat_white_fascia, col=col_arcade, add_medallion=True,
    )
    # Architectural 3D Roman-Numeral Sam Levy's Clock Face
    pbr.build_architectural_clock(
        "SamLevys_Clock", (0.0, 4.94, 7.55), radius=1.02,
        brass_mat=mat_brass, iron_mat=mat_iron, dial_mat=mat_clock_dial,
        col=col_arcade, rot_z=0.0,
    )
    # Crisp 3D Extruded SAM LEVY'S VILLAGE Signboard
    pbr.add_3d_signboard(
        "Sign_SamLevys", (0.0, 4.90, 4.78), width=5.4, height=1.14,
        line1="SAM LEVY'S VILLAGE", line2="BORROWDALE COURTYARD",
        board_mat=mat_board_charcoal, frame_mat=mat_brass, letter_mat=mat_gold,
        col=col_arcade, rot_z=0.0, depth=0.14,
        add_lamps=True, lamp_mat=mat_lantern, iron_mat=mat_iron,
    )

    # Ground-floor shopfront bays with crystal-clear glass + warm recessed interior shelving + 3D signage
    shop_bays = [
        (-9.8, mat_board_charcoal, "VIGANO BOUTIQUE", "HARARE • VILLAGE ARCADE", "Vigano"),
        (0.0, None, "", "", "CentralArch"),
        (9.8, mat_board_burgundy, "VILLAGE VINTNERS", "FINE WINES • ESPRESSO", "Vintners"),
    ]
    for sx, bmat, l1, l2, tag in shop_bays:
        pbr.add_mullioned_window(
            f"Shopfront_{tag}", (sx, 5.88, 1.85), 4.4, 2.7,
            mat_iron, mat_glass, col=col_arcade, cols=4, rows=2, depth=0.18,
        )
        pbr.add_box(f"ShopBack_{tag}", (sx, 6.26, 1.85), (4.15, 0.08, 2.45), mat=mat_cream, col=col_arcade)
        pbr.add_box(f"ShopGlowTop_{tag}", (sx, 6.12, 2.95), (3.9, 0.10, 0.16), mat=mat_shop_glow, col=col_arcade)
        for sh_z in (1.15, 1.75, 2.35):
            pbr.add_box(f"ShopShelf_{tag}_{sh_z:.2f}", (sx, 6.14, sh_z), (3.8, 0.22, 0.045), mat=mat_timber, col=col_arcade)
        if bmat is not None:
            pbr.add_3d_signboard(
                f"Sign_{tag}", (sx, 5.74, 3.65), width=4.15, height=0.80,
                line1=l1, line2=l2,
                board_mat=bmat, frame_mat=mat_brass, letter_mat=mat_gold,
                col=col_arcade, rot_z=0.0, depth=0.10,
            )

    # Covered Colonnade Arcade (smooth cream round columns + brick end piers + white fascia beam + timber pergola!)
    for px in (-12.4, -7.8, -3.3, 3.3, 7.8, 12.4):
        if abs(px) > 10.0:
            pbr.add_box(f"ColonnadePier_{px:.1f}", (px, 3.65, 1.90), (0.58, 0.58, 3.80), mat=mat_brick, col=col_arcade, bevel=0.02)
        else:
            # Smooth cream cylindrical colonnade columns like left foreground of loc09_sbm_0.jpg!
            pbr.add_cylinder(f"ColonnadeCol_{px:.1f}", (px, 3.65, 1.90), 0.28, 0.26, 3.64, segments=18, mat=mat_cream, col=col_arcade, smooth=True)
        pbr.add_box(f"ColonnadeBase_{px:.1f}", (px, 3.65, 0.20), (0.72, 0.72, 0.40), mat=mat_sandstone_walk, col=col_arcade, bevel=0.025)
        pbr.add_box(f"ColonnadeCap_{px:.1f}", (px, 3.65, 3.74), (0.72, 0.72, 0.22), mat=mat_white_fascia, col=col_arcade, bevel=0.025)
    pbr.add_box("Colonnade_FasciaBeam", (0.0, 3.65, 3.92), (25.6, 0.36, 0.30), mat=mat_white_fascia, col=col_arcade, bevel=0.02)
    for rx in range(-12, 13, 2):
        pbr.add_box(f"PergolaRafter_{rx}", (float(rx), 4.78, 4.02), (0.14, 2.5, 0.18), mat=mat_timber, col=col_arcade, bevel=0.015)

    # 3. West Return Retail Wing (X = -12.5, Y: -6..+5) with 2 Iconic Sam Levy's Mock-Tudor Grid Gables!
    pbr.add_box("WestWing_Brick", (-12.5, -0.5, 2.0), (4.4, 11.4, 4.0), mat=mat_brick, col=col_arcade, uv_scale=0.52)
    pbr.add_box("WestWing_BeltFascia", (-12.5, -0.5, 4.06), (4.72, 11.65, 0.26), mat=mat_white_fascia, col=col_arcade, bevel=0.025)
    pbr.add_box("WestWing_UpperBrick", (-12.5, -0.5, 5.15), (4.2, 11.2, 2.1), mat=mat_brick, col=col_arcade, uv_scale=0.52)
    pbr.add_prism_roof(
        "WestWing_Roof", (-12.5, -0.5, 6.22), 4.4, 11.4, 2.05,
        mat=mat_tile, col=col_arcade, ridge_along="Y", overhang=0.42,
        uv_scale=0.56, gutter_mat=mat_copper, ridge_mat=mat_tile,
    )
    for wy, wtag in ((2.1, "North"), (-3.1, "South")):
        pbr.add_sam_levys_tudor_gable(
            f"WestWing_TudorGable_{wtag}", (-10.35, wy, 4.20),
            width=4.4, height=4.4, depth=0.44,
            brick_mat=mat_brick, cream_mat=mat_cream, timber_mat=mat_tudor_black,
            roof_mat=mat_tile, fascia_mat=mat_white_fascia, glass_mat=mat_gable_glass,
            col=col_arcade, rot_z=-math.pi * 0.5, cols=6, rows=5, roof_return_depth=2.5,
        )
    pbr.add_mullioned_window(
        "WestWing_Shopfront1", (-10.26, 2.0, 1.85), 3.6, 2.5,
        mat_iron, mat_glass, col=col_arcade, rot_z=-math.pi * 0.5, cols=3, rows=2,
    )
    pbr.add_mullioned_window(
        "WestWing_Shopfront2", (-10.26, -3.0, 1.85), 3.6, 2.5,
        mat_iron, mat_glass, col=col_arcade, rot_z=-math.pi * 0.5, cols=3, rows=2,
    )
    pbr.add_3d_signboard(
        "Sign_HighveldGallery", (-10.14, -0.5, 3.62), width=3.8, height=0.78,
        line1="HIGHVELD GALLERY", line2="FINE ART • COFFEE",
        board_mat=mat_board_charcoal, frame_mat=mat_brass, letter_mat=mat_gold,
        col=col_arcade, rot_z=-math.pi * 0.5, depth=0.10,
    )
    # Terracotta potted bright-green shrubs along West colonnade walkway (matching loc09_sbm_0.jpg foreground!)
    for idx, py in enumerate((3.5, 0.8, -1.8, -4.6)):
        pbr.build_terracotta_potted_shrub(
            f"WestColonnadePot_{idx}", (-9.55, py, 0.02),
            mat_terracotta_pot, mat_soil, mat_bright_shrub, col=col_foliage, scale=0.95, seed=760 + idx,
        )

    # 4. East Low Brick Courtyard Wall & Gateway Piers (leaves East open toward Wine Bar!)
    pbr.add_box("EastLowWall_North", (13.4, 2.2, 0.55), (0.45, 5.0, 1.1), mat=mat_brick, col=col_arcade, bevel=0.02)
    pbr.add_box("EastLowWall_NorthCap", (13.4, 2.2, 1.15), (0.60, 5.18, 0.14), mat=mat_sandstone_walk, col=col_arcade, bevel=0.025)
    pbr.add_box("EastLowWall_South", (13.4, -6.2, 0.55), (0.45, 4.6, 1.1), mat=mat_brick, col=col_arcade, bevel=0.02)
    pbr.add_box("EastLowWall_SouthCap", (13.4, -6.2, 1.15), (0.60, 4.78, 0.14), mat=mat_sandstone_walk, col=col_arcade, bevel=0.025)
    for gy in (-0.4, -3.8):
        pbr.add_box(f"EastGatewayPier_{gy:.1f}", (13.4, gy, 1.25), (0.76, 0.76, 2.5), mat=mat_brick, col=col_arcade, bevel=0.02)
        pbr.add_box(f"EastGatewayFinial_{gy:.1f}", (13.4, gy, 2.62), (0.90, 0.90, 0.24), mat=mat_sandstone_walk, col=col_arcade, bevel=0.03)
        pbr.add_cylinder(f"EastGatewayLantern_{gy:.1f}", (13.4, gy, 2.98), 0.16, 0.22, 0.44, segments=6, mat=mat_lantern, col=col_props, smooth=False)
        pbr.add_cylinder(f"EastGatewayCap_{gy:.1f}", (13.4, gy, 3.28), 0.26, 0.04, 0.20, segments=6, mat=mat_iron, col=col_props, smooth=False)

    # Wall-mounted split AC outdoor condenser units tucked discreetly on upper side eaves (like loc09_sbm_0.jpg!)
    pbr.build_wall_ac_unit("NorthArcade_AC_West", (-3.55, 5.95, 5.15), 0.0, mat_ac_white, mat_iron, mat_copper, col=col_arcade)
    pbr.build_wall_ac_unit("NorthArcade_AC_East", (3.55, 5.95, 5.15), 0.0, mat_ac_white, mat_iron, mat_copper, col=col_arcade)

    # 5. Authentic REAL Sam Levy's Village Rusticated Golden-Sandstone Ashlar Fountain Basin
    #    with Wet Glossy Darkened Stone Rim & Subtle Translucent Crystal Water Arcs (matching loc09_sbm_2.jpg!)
    fc = (0.0, -2.2)
    # Stepped low sandstone apron plinth + wet glossy darkened splash collar around fountain base
    pbr.add_cylinder("Fountain_BaseApron", (fc[0], fc[1], 0.055), 3.38, 3.30, 0.11, segments=8, mat=mat_sandstone_walk, col=col_props, smooth=False, uv_scale=0.55)
    pbr.add_cylinder("Fountain_WetSplashApron", (fc[0], fc[1], 0.068), 3.18, 3.12, 0.09, segments=8, mat=mat_wet_stone, col=col_props, smooth=False, uv_scale=0.60)
    # Low hollow octagonal basin built from real scanned sandstone ashlar masonry blocks
    r_in, r_out = 2.45, 2.94
    for i in range(8):
        a0 = (math.tau * i) / 8.0 + math.pi / 8.0
        a_mid = a0 + math.pi / 8.0
        seg_w = 2.0 * r_out * math.sin(math.pi / 8.0) + 0.06
        r_mid = (r_in + r_out) * 0.5 * math.cos(math.pi / 8.0)
        wx = fc[0] + math.cos(a_mid) * r_mid
        wy = fc[1] + math.sin(a_mid) * r_mid
        # Real sandstone ashlar block courses
        pbr.add_box(
            f"Fountain_AshlarWall_{i}", (wx, wy, 0.46), (seg_w, r_out - r_in, 0.72),
            mat=mat_fountain_ashlar, col=col_props, bevel=0.025, rot_euler=(0, 0, a_mid + math.pi * 0.5), uv_scale=0.58,
        )
        # Wide dressed sandstone coping bench rim capping the ashlar wall
        pbr.add_box(
            f"Fountain_CopingRim_{i}", (wx, wy, 0.88), (seg_w + 0.08, (r_out - r_in) + 0.16, 0.13),
            mat=mat_sandstone_walk, col=col_props, bevel=0.025, rot_euler=(0, 0, a_mid + math.pi * 0.5), uv_scale=0.60,
        )
        # Wet glossy darkened inner water-splash stone lip hugging the basin interior!
        r_in_lip = (r_in - 0.02) * math.cos(math.pi / 8.0)
        lx = fc[0] + math.cos(a_mid) * r_in_lip
        ly = fc[1] + math.sin(a_mid) * r_in_lip
        pbr.add_box(
            f"Fountain_WetInnerLip_{i}", (lx, ly, 0.83), (seg_w * 0.86, 0.14, 0.22),
            mat=mat_wet_stone, col=col_props, bevel=0.015, rot_euler=(0, 0, a_mid + math.pi * 0.5), uv_scale=0.70,
        )
    # Dark reflective basin pool floor + rippling reflective water surface
    pbr.add_cylinder("Fountain_BasinFloor", (fc[0], fc[1], 0.24), 2.52, 2.52, 0.08, segments=8, mat=mat_basin_floor, col=col_props, smooth=False)
    pbr.add_cylinder("Fountain_WaterSurface", (fc[0], fc[1], 0.72), 2.48, 2.48, 0.04, segments=24, mat=mat_water, col=col_props, smooth=True, uv_scale=0.45)

    # Subtle Translucent Crystal Water Arcs & Graceful Fountain Spray (ZERO chunky white sticks!)
    pbr.add_cylinder("Fountain_CenterPlinth", (fc[0], fc[1], 0.56), 0.36, 0.26, 0.62, segments=12, mat=mat_wet_stone, col=col_props)
    pbr.add_cylinder("Fountain_CenterRiser", (fc[0], fc[1], 1.12), 0.11, 0.065, 0.92, segments=12, mat=mat_brass, col=col_props)
    pbr.add_cylinder("Fountain_NozzleHub", (fc[0], fc[1], 1.62), 0.11, 0.10, 0.14, segments=14, mat=mat_brass, col=col_props)
    # 8 graceful parabolic translucent crystal water arcs fanning from central nozzle into pool!
    for i in range(8):
        ang = (math.tau * i) / 8.0
        p0 = (fc[0] + math.cos(ang) * 0.08, fc[1] + math.sin(ang) * 0.08, 1.66)
        p1 = (fc[0] + math.cos(ang) * 1.48, fc[1] + math.sin(ang) * 1.48, 0.72)
        pbr.add_water_arc(
            f"Fountain_CrystalArc_{i}", p0, p1, apex_z=2.36 if i % 2 == 0 else 2.12,
            r_start=0.009, r_end=0.017, segs=8, radial_segs=5, mat=mat_spout, col=col_props,
        )
    # Central vertical feather jet (delicate slender translucent stream)
    pbr.add_cylinder("Fountain_CenterJet", (fc[0], fc[1], 2.08), 0.014, 0.026, 0.92, segments=6, mat=mat_spout, col=col_props, smooth=True)
    # 4 low graceful perimeter rim water arcs curving inward from stone coping like loc09_sbm_2.jpg
    for i in range(4):
        ang = (math.tau * i) / 4.0 + math.pi * 0.25
        p0 = (fc[0] + math.cos(ang) * 2.18, fc[1] + math.sin(ang) * 2.18, 0.78)
        p1 = (fc[0] + math.cos(ang) * 1.12, fc[1] + math.sin(ang) * 1.12, 0.72)
        pbr.add_water_arc(
            f"Fountain_RimArc_{i}", p0, p1, apex_z=1.34,
            r_start=0.009, r_end=0.015, segs=7, radial_segs=5, mat=mat_spout, col=col_props,
        )
    # Subtle translucent surface ripple rings where water arcs land
    pbr.add_torus_ring("Fountain_SplashRingOuter", (fc[0], fc[1], 0.742), 1.48, 0.018, major_segs=24, minor_segs=6, mat=mat_spout, col=col_props)
    pbr.add_torus_ring("Fountain_SplashRingInner", (fc[0], fc[1], 0.744), 1.10, 0.016, major_segs=20, minor_segs=6, mat=mat_spout, col=col_props)

    # 6. Authentic Victorian Fluted Black Cast-Iron Streetlamps WITH Hanging Flower Baskets!
    lamp_coords = [(-5.4, 0.6), (5.4, 0.6), (-5.4, -5.2), (5.4, -5.2)]
    for idx, (lx, ly) in enumerate(lamp_coords):
        pbr.build_victorian_streetlamp(
            f"VictorianLamp_{idx}", (lx, ly, 0.0), mat_iron, mat_lantern, col=col_props, height=4.25,
            flower_mat=(mat_hibiscus if idx % 2 == 0 else mat_bougainvillea),
            basket_mat=mat_terracotta_pot, seed=910 + idx * 31,
        )

    # Municipal heritage litter bins tucked naturally beside planters (like loc09_sbm_0.jpg)
    pbr.build_municipal_bin("CourtyardBin_West", (-6.65, 2.55, 0.0), mat_bin_green, mat_iron, col=col_props)
    pbr.build_municipal_bin("CourtyardBin_East", (6.65, -6.95, 0.0), mat_bin_green, mat_iron, col=col_props)

    # 7. Heritage Teak & Cast-Iron Courtyard Benches (4 facing the fountain)
    benches = [
        (-5.6, -2.2, math.pi * 0.5),
        (5.6, -2.2, -math.pi * 0.5),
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

    # Terracotta Potted Lush Shrubs lining ALL North colonnade columns (directly matching loc09_sbm_0.jpg!)
    for idx, px in enumerate((-11.8, -8.3, -7.3, -3.9, -2.7, 2.7, 3.9, 7.3, 8.3, 11.8)):
        pbr.build_terracotta_potted_shrub(
            f"ArcadePotShrub_{idx}", (px, 3.05, 0.02),
            mat_terracotta_pot, mat_soil, mat_bright_shrub, col=col_foliage, scale=0.95, seed=710 + idx,
        )

    # 8. Raised Red-Brick Planter Beds with Hibiscus/Bougainvillea Shrubs & Tall Slender Ringed Queen Palms!
    planter_palms = [
        (-8.2, 2.0, 7.6, 301, mat_hibiscus),
        (8.2, 2.0, 8.0, 302, mat_bougainvillea),
        (-8.2, -7.6, 7.2, 303, mat_bougainvillea),
        (8.2, -7.6, 7.5, 304, mat_hibiscus),
    ]
    for idx, (px, py, ph, seed, f_mat) in enumerate(planter_palms):
        # Rectangular/elongated raised red face-brick planter bed like loc09_sbm_0.jpg
        pbr.add_box(f"PlanterBed_Brick_{idx}", (px, py, 0.32), (2.75, 2.05, 0.64), mat=mat_brick, col=col_props, bevel=0.02, uv_scale=0.65)
        pbr.add_box(f"PlanterBed_Coping_{idx}", (px, py, 0.67), (2.92, 2.22, 0.09), mat=mat_sandstone_walk, col=col_props, bevel=0.02)
        pbr.add_box(f"PlanterBed_Soil_{idx}", (px, py, 0.58), (2.48, 1.78, 0.08), mat=mat_soil, col=col_props)
        # Tall slender silvery-ringed Queen Palm rising from the planter bed
        pbr.build_royal_palm(
            f"CourtyardQueenPalm_{idx}", (px, py, 0.58), mat_palm_bark, mat_palm,
            col=col_foliage, height=ph, seed=seed, crownshaft_mat=mat_crownshaft,
        )
        # Lush hibiscus / bougainvillea flowering shrubs spilling over the brick planter edges!
        pbr.build_ornamental_shrub(f"PlanterFlowerA_{idx}", (px - 0.72, py - 0.25, 0.58), f_mat, col=col_foliage, radius=0.68, height=0.82, seed=seed + 40)
        pbr.build_ornamental_shrub(f"PlanterFlowerB_{idx}", (px + 0.72, py + 0.22, 0.58), f_mat, col=col_foliage, radius=0.64, height=0.76, seed=seed + 80)

    # Flanking Highveld Msasa shade trees with furrowed bark & natural umbrella canopies
    pbr.build_organic_tree("CourtyardMsasa_West", (-12.5, -8.4, 0.0), mat_msasa_bark, mat_leaf, col=col_foliage, height=5.8, canopy_radius=2.6, seed=401)
    pbr.build_organic_tree("CourtyardMsasa_East", (12.2, -9.2, 0.0), mat_msasa_bark, mat_leaf, col=col_foliage, height=5.5, canopy_radius=2.5, seed=402)

    return pbr.export_and_audit_glb(out_path, max_mb=2.38)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "borrowdale_village_courtyard.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_courtyard(out_file)
