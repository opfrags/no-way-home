"""
LOC-09 (ZoneRoot_Borrowdale) — Walkable Board Fortress Mansion & Executive Boardroom PBR Builder (v3 Real-Ref)
Exports: assets/models/borrowdale_loc09/board_fortress_mansion.glb (<= 2.35 MB)

Preserves exact Godot walkable & collider layout:
- Double-Height Foyer: X in [-8.0, +8.0], Y in [-7.2, -1.2]; open south doorway 3.8m wide at Y=-7.2
- Executive Boardroom (M32/E02): X in [-8.0, +8.0], Y in [-1.2, +7.2]; open portal 3.4m wide at Y=-1.2
- East Backup Diesel Genset Service Bay: X in [+8.0, +13.0], open east doorway 1.85m wide at X=+8.0, Y=+2.2
- ZERO static cars (empty VEH-06 / VEH-07 anchors in Godot)

Real-Reference Photorealism Upgrades (matched to SBM Architects Borrowdale Brooke photos loc09_brooke_sbm_0 & _1):
- Warm cream/ivory rendered architectural walls & honed travertine accents with crisp white eaves & gutters
- Authentic low-pitched 4-sided hipped light stone-taupe concrete tile main roof + twin projecting
  flanking hipped wing roofs (loc09_brooke_sbm_0.jpg & loc09_brooke_sbm_1.jpg)
- Rooftop solar thermal water heaters (angled black collector panels with horizontal cylindrical
  silver-grey geyser tanks at top!) + cream plastered chimney stack + photovoltaic panels (loc09_brooke_sbm_0.jpg)
- Monumental recessed columned entrance portico: twin tall smooth cream cylindrical columns on square
  plinth bases framing the 3.8m walkable portal + tall bronze-framed oval-medallion transom (loc09_brooke_sbm_1.jpg)
- Dark bronze multi-pane windows & upper veranda balcony with slender dark vertical steel balustrades,
  sheer white interior curtain panels & warmly glowing Executive Boardroom / upper penthouse interiors
- Clay-brick/cobble diamond-inlay entry walkway, tall ribbed terracotta urns, terracotta patio umbrellas,
  sculptural rosette Agaves, Queen Palms, Jacaranda & Msasa trees on lush sunlit golf-estate lawn!
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import common_borrowdale_pbr as pbr


def build_board_fortress(out_path: str) -> dict:
    pbr.reset_scene()
    col_site = pbr.ensure_collection("EstateSiteDeck")
    col_shell = pbr.ensure_collection("FortressArchitecture")
    col_boardroom = pbr.ensure_collection("ExecutiveBoardroom")
    col_sec = pbr.ensure_collection("SecurityAndGenset")
    col_foliage = pbr.ensure_collection("EstateFoliage")

    # Core Real-Reference Borrowdale Brooke Residence Materials
    mat_cream_wall = pbr.make_stucco_mat("Mat_BF_EstateCream", base_rgb=(0.91, 0.87, 0.77), rough=0.72, size=256)
    mat_white_trim = pbr.make_stucco_mat("Mat_BF_WhiteFascia", base_rgb=(0.96, 0.95, 0.92), rough=0.64, size=128)
    mat_travertine = pbr.make_travertine_panel_mat("Mat_BF_TravertinePanels", size=384)
    # Authentic Borrowdale Brooke light stone-taupe concrete roof tiles (real PolyHaven roof map!)
    mat_roof_tile = pbr.make_terracotta_tile_mat("Mat_BF_StoneTaupeTile", size=384, palette="stone_taupe")
    mat_concrete = pbr.make_concrete_raw_mat("Mat_BF_ConcretePad", size=256, brightness=1.12)
    mat_garden_stone = pbr.make_carved_sandstone_mat("Mat_BF_GardenWallStone", size=256, warm_tint=(0.90, 0.84, 0.72), ashlar=True)
    mat_herringbone = pbr.make_herringbone_paver_mat("Mat_BF_EntryBrickWalk", size=384)
    mat_grass = pbr.make_fairway_grass_mat("Mat_BF_EstateLawn", size=384)
    mat_slate = pbr.make_stone_granite_mat("Mat_BF_CharcoalSlate", base_rgb=(0.12, 0.13, 0.14), vein_rgb=(0.25, 0.27, 0.29), rough=0.38, size=256)
    mat_cedar = pbr.make_wood_mat("Mat_BF_CedarSoffit", base_rgb=(0.48, 0.28, 0.14), rough=0.40, planks=10, size=256)
    mat_walnut = pbr.make_wood_mat("Mat_BF_BoardWalnut", base_rgb=(0.22, 0.12, 0.06), rough=0.24, planks=6, size=256)
    mat_leather = pbr.make_leather_mat("Mat_BF_ExecLeather", base_rgb=(0.10, 0.10, 0.11), rough=0.34)
    mat_steel = pbr.make_metal_mat("Mat_BF_BrushedSteel", base_rgb=(0.76, 0.78, 0.80), metallic=0.88, rough=0.24)
    mat_bronze = pbr.make_metal_mat("Mat_BF_DarkBronzeAlum", base_rgb=(0.11, 0.10, 0.09), metallic=0.84, rough=0.28)
    mat_brass = pbr.make_metal_mat("Mat_BF_BrassTrim", base_rgb=(0.82, 0.64, 0.26), metallic=0.92, rough=0.24)
    mat_gold = pbr.make_gold_leaf_mat("Mat_BF_EstateGold")
    mat_genset_yellow = pbr.make_metal_mat("Mat_BF_GensetCanopy", base_rgb=(0.76, 0.56, 0.14), metallic=0.42, rough=0.46)
    mat_solar = pbr.make_metal_mat("Mat_BF_SolarCollector", base_rgb=(0.05, 0.08, 0.13), metallic=0.62, rough=0.14)
    mat_glass = pbr.make_glass_mat("Mat_BF_BronzeGlass", tint=(0.78, 0.86, 0.90), alpha=0.10, rough=0.03, ior=1.14)
    mat_sheer = pbr.make_stucco_mat("Mat_BF_SheerCurtain", base_rgb=(0.94, 0.93, 0.89), rough=0.86, size=64)
    mat_water = pbr.make_water_mat("Mat_BF_PoolWater", tint=(0.06, 0.48, 0.56), alpha=0.58)
    mat_pool_floor = pbr.make_stone_granite_mat("Mat_BF_PoolTile", base_rgb=(0.05, 0.22, 0.28), vein_rgb=(0.12, 0.40, 0.48), rough=0.24, size=128)
    mat_warm_led = pbr.make_emissive_mat("Mat_BF_WarmDownlight", color=(1.0, 0.84, 0.54), strength=6.4)
    mat_cove_led = pbr.make_emissive_mat("Mat_BF_InteriorCove", color=(1.0, 0.80, 0.48), strength=5.0)
    mat_cool_led = pbr.make_emissive_mat("Mat_BF_BoardroomStrip", color=(0.88, 0.95, 1.0), strength=4.5)
    mat_red_led = pbr.make_emissive_mat("Mat_BF_SecurityStatus", color=(0.95, 0.18, 0.14), strength=3.4)
    mat_linen = pbr.make_stucco_mat("Mat_BF_LoungeCushion", base_rgb=(0.93, 0.90, 0.84), rough=0.80, size=64)
    mat_terracotta_pot = pbr.make_stucco_mat("Mat_BF_TerracottaUrn", base_rgb=(0.64, 0.36, 0.22), rough=0.72, size=128)
    mat_umbrella = pbr.make_stucco_mat("Mat_BF_TerracottaUmbrella", base_rgb=(0.70, 0.28, 0.18), rough=0.82, size=128)
    mat_soil = pbr.make_stucco_mat("Mat_BF_Soil", base_rgb=(0.20, 0.14, 0.09), rough=0.92, size=64)

    # 3 Bright Glowing Tactical Wall Monitors inside the Executive Boardroom (M32 / E02)
    mat_scr_center = pbr.make_tactical_screen_mat(
        "Mat_BF_Screen_Zesa", "HARARE ZESA GRID", "BOARDROOM OVERRIDE - M32",
        accent_rgb=(0.16, 0.90, 0.84), width=384, height=216, emission=3.4,
    )
    mat_scr_left = pbr.make_tactical_screen_mat(
        "Mat_BF_Screen_Ledger", "BOARD LEDGER E02", "OFFSHORE ASSETS LOCKED",
        accent_rgb=(0.96, 0.70, 0.18), width=384, height=216, emission=3.0,
    )
    mat_scr_right = pbr.make_tactical_screen_mat(
        "Mat_BF_Screen_Sector", "BORROWDALE SEC", "ATS 12S / GENSET ARMED",
        accent_rgb=(0.28, 0.88, 0.50), width=384, height=216, emission=3.0,
    )
    mat_bark = pbr.make_msasa_bark_mat("Mat_BF_MsasaBark", size=256)
    mat_palm_bark = pbr.make_palm_bark_mat("Mat_BF_PalmBark", size=256)
    mat_crownshaft = pbr.make_stucco_mat("Mat_BF_Crownshaft", base_rgb=(0.16, 0.36, 0.13), rough=0.45, size=64)
    mat_palm = pbr.make_palm_frond_mat("Mat_BF_PalmFronds", size=384)
    mat_leaf = pbr.make_leaf_card_mat("Mat_BF_MsasaLeaves", base_green=(0.14, 0.32, 0.11), tip_tint=(0.35, 0.46, 0.16))
    # Purple-blossom Harare Jacaranda tree accent (signature Borrowdale Brooke boulevard color!)
    mat_jacaranda = pbr.make_hibiscus_leaf_mat("Mat_BF_JacarandaBlossom", blossom_rgb=(0.46, 0.24, 0.78), size=192)
    mat_shrub = pbr.make_leaf_card_mat("Mat_BF_GardenShrubs", base_green=(0.12, 0.30, 0.09), tip_tint=(0.28, 0.46, 0.15), size=128)
    mat_agave = pbr.make_stucco_mat("Mat_BF_AgaveGreen", base_rgb=(0.18, 0.38, 0.14), rough=0.50, size=64)

    # 1. Lush Sunlit Golf-Estate Lawn, Honed Travertine Plinth, Diamond-Inlay Brick Entry Walk & Pool Deck
    pbr.add_box("EstateLawn_Base", (0.0, 0.0, -0.18), (34.0, 28.0, 0.24), mat=mat_grass, col=col_site, uv_scale=0.18)
    pbr.add_box("Mansion_MainFloor", (0.0, 0.0, -0.09), (16.6, 15.0, 0.20), mat=mat_travertine, col=col_site, uv_scale=0.42)
    # Textured clay-brick arrival forecourt & diamond-inlay central walkway (matching loc09_brooke_sbm_1.jpg!)
    pbr.add_box("Arrival_BrickForecourt", (0.0, -10.2, -0.10), (14.4, 6.2, 0.18), mat=mat_herringbone, col=col_site, uv_scale=0.40)
    # Travertine diamond paving inlays marching up to the monumental entrance portico
    for sy in (-8.2, -9.4, -10.6, -11.8):
        pbr.add_box(f"EntryDiamond_{sy:.1f}", (0.0, sy, -0.004), (0.68, 0.68, 0.022), mat=mat_travertine, col=col_site, rot_euler=(0, 0, math.pi * 0.25))
    # Recessed bronze/iron driveway drainage grate across forecourt threshold (loc09_brooke_sbm_1.jpg!)
    pbr.add_box("DrivewayDrainGrate", (0.0, -12.6, -0.004), (14.0, 0.32, 0.024), mat=mat_bronze, col=col_site)

    # West Veranda Infinity Pool Deck + Terracotta Patio Umbrellas & Ribbed Terracotta Urns (loc09_brooke_sbm_0.jpg!)
    pbr.add_box("WestPool_Deck", (-11.2, -1.5, -0.08), (6.2, 11.5, 0.18), mat=mat_travertine, col=col_site, uv_scale=0.42)
    pbr.add_box("WestPool_Coping", (-11.2, -1.5, 0.04), (4.7, 8.9, 0.10), mat=mat_white_trim, col=col_site)
    pbr.add_box("WestPool_Floor", (-11.2, -1.5, 0.01), (4.15, 8.25, 0.04), mat=mat_pool_floor, col=col_site)
    pbr.add_box("WestPool_Water", (-11.2, -1.5, 0.075), (4.12, 8.22, 0.03), mat=mat_water, col=col_site, uv_scale=0.4)
    for ly in (-3.6, -1.2):
        pbr.add_box(f"PoolLoungerBase_{ly:.1f}", (-13.5, ly, 0.18), (0.85, 1.85, 0.16), mat=mat_cedar, col=col_site, bevel=0.02)
        pbr.add_box(f"PoolLoungerPad_{ly:.1f}", (-13.5, ly, 0.30), (0.76, 1.72, 0.08), mat=mat_linen, col=col_site, bevel=0.02)
    # Terracotta poolside patio umbrella matching loc09_brooke_sbm_0.jpg!
    pbr.add_cylinder("PoolUmbrella_Pole", (-13.3, -5.8, 1.48), 0.032, 0.028, 2.85, segments=10, mat=mat_cedar, col=col_site)
    pbr.add_cylinder("PoolUmbrella_Canopy", (-13.3, -5.8, 2.75), 1.85, 0.10, 0.46, segments=8, mat=mat_umbrella, col=col_site, smooth=False)

    # East genset concrete pad
    pbr.add_box("GensetBay_Pad", (10.6, 2.0, -0.08), (5.2, 7.0, 0.18), mat=mat_concrete, col=col_site, uv_scale=0.42)

    # 2. Ground-Floor Warm Cream & Travertine Walls with Bronze Multi-Pane Windows + Sheer Curtains!
    pbr.add_wall_with_opening(
        "Wall_South_Left", (-5.05, -7.2, 0.0), width=6.1, height=4.2, thickness=0.38,
        open_w=4.4, open_h=3.05, sill_h=0.32, open_offset_x=0.0, mat=mat_cream_wall, col=col_shell, uv_scale=0.42,
    )
    pbr.add_wall_with_opening(
        "Wall_South_Right", (5.05, -7.2, 0.0), width=6.1, height=4.2, thickness=0.38,
        open_w=4.4, open_h=3.05, sill_h=0.32, open_offset_x=0.0, mat=mat_cream_wall, col=col_shell, uv_scale=0.42,
    )
    pbr.add_box("Wall_South_EntryHeader", (0.0, -7.2, 3.92), (4.2, 0.42, 0.60), mat=mat_cream_wall, col=col_shell)
    pbr.add_mullioned_window("SouthCurtain_Left", (-5.05, -7.2, 1.84), 4.35, 3.02, mat_bronze, mat_glass, col=col_shell, cols=4, rows=2)
    pbr.add_mullioned_window("SouthCurtain_Right", (5.05, -7.2, 1.84), 4.35, 3.02, mat_bronze, mat_glass, col=col_shell, cols=4, rows=2)
    # Sheer white interior curtains framing window edges (loc09_brooke_sbm_0.jpg) while leaving centers crystal clear!
    for wx in (-6.85, -3.25, 3.25, 6.85):
        pbr.add_box(f"SheerCurtain_{wx:.1f}", (wx, -6.92, 1.85), (0.62, 0.06, 2.95), mat=mat_sheer, col=col_shell)

    # Entrance bronze jambs (strictly outside 3.8m walkable opening X: -1.9..+1.9!)
    pbr.add_box("EntryJamb_L", (-1.96, -7.2, 1.82), (0.14, 0.46, 3.64), mat=mat_bronze, col=col_shell)
    pbr.add_box("EntryJamb_R", (1.96, -7.2, 1.82), (0.14, 0.46, 3.64), mat=mat_bronze, col=col_shell)

    # Signature Monumental Recessed Columned Entrance Portico (directly from loc09_brooke_sbm_1.jpg!):
    # Two tall smooth cream cylindrical columns on square plinth bases + bronze oval-medallion transom above!
    for cx in (-2.38, 2.38):
        pbr.add_box(f"PorticoPlinth_{cx:.1f}", (cx, -7.75, 0.44), (0.86, 0.86, 0.88), mat=mat_cream_wall, col=col_shell, bevel=0.025)
        pbr.add_cylinder(f"PorticoRoundCol_{cx:.1f}", (cx, -7.75, 2.55), 0.32, 0.30, 3.40, segments=22, mat=mat_cream_wall, col=col_shell, smooth=True)
        pbr.add_box(f"PorticoCap_{cx:.1f}", (cx, -7.75, 4.28), (0.82, 0.82, 0.16), mat=mat_white_trim, col=col_shell, bevel=0.02)
    # Tall bronze-framed transom window above the entrance with central oval medallion (loc09_brooke_sbm_1.jpg!)
    pbr.add_mullioned_window("EntryOvalTransom", (0.0, -7.20, 5.18), 3.76, 1.65, mat_bronze, mat_glass, col=col_shell, cols=3, rows=1)
    oval_ring = pbr.add_torus_ring(
        "EntryOvalMedallion", (0.0, -7.28, 5.18), major_r=0.52, minor_r=0.045,
        major_segs=28, minor_segs=8, mat=mat_bronze, col=col_shell, rot_euler=(math.pi * 0.5, 0.0, 0.0),
    )
    oval_ring.scale = (0.78, 1.0, 1.15)

    # Projecting West & East Flanking Wing Portico Pavilions with Hipped Stone-Taupe Roofs (loc09_brooke_sbm_0 & _1!)
    for side_x, tag in ((-6.0, "West"), (6.0, "East")):
        # Forward wing flank piers (well clear of the 3.8m central entrance walkway!)
        pbr.add_box(f"WingColOuter_{tag}", (side_x + (-1.75 if side_x < 0 else 1.75), -9.4, 2.10), (0.58, 0.58, 4.20), mat=mat_cream_wall, col=col_shell, bevel=0.02)
        pbr.add_box(f"WingColInner_{tag}", (side_x + (1.75 if side_x < 0 else -1.75), -9.4, 2.10), (0.48, 0.48, 4.20), mat=mat_cream_wall, col=col_shell, bevel=0.02)
        pbr.add_box(f"WingFasciaBeam_{tag}", (side_x, -8.35, 4.26), (4.35, 2.65, 0.34), mat=mat_cream_wall, col=col_shell, bevel=0.02)
        pbr.add_box(f"WingCedarSoffit_{tag}", (side_x, -8.35, 4.06), (4.15, 2.45, 0.06), mat=mat_cedar, col=col_shell, uv_scale=0.55)
        # Projecting low-pitched hipped concrete-tile wing roof (exact silhouette from loc09_brooke_sbm_0.jpg!)
        pbr.add_hipped_roof(
            f"WingHippedRoof_{tag}", (side_x, -8.35, 4.42), 4.45, 2.85, 1.12,
            mat=mat_roof_tile, col=col_shell, overhang=0.52, uv_scale=0.62,
            fascia_mat=mat_white_trim, ridge_mat=mat_roof_tile,
        )
        # Crisp white corner rainwater downpipes & offset elbows from wing eaves (directly from loc09_brooke_sbm_1.jpg!)
        dp_x = side_x + (2.08 if side_x < 0 else -2.08)
        pbr.add_cylinder(f"WingDownpipe_{tag}", (dp_x, -9.42, 2.12), 0.042, 0.042, 4.24, segments=8, mat=mat_white_trim, col=col_shell)
        pbr.add_box(f"WingGutterElbow_{tag}", (dp_x, -9.56, 4.30), (0.09, 0.34, 0.09), mat=mat_white_trim, col=col_shell, rot_euler=(-0.45, 0.0, 0.0))
        # Warm LED soffit downlights under each projecting wing roof
        pbr.add_cylinder(f"WingLED_{tag}", (side_x, -8.65, 4.02), 0.11, 0.11, 0.022, segments=10, mat=mat_warm_led, col=col_shell)
        # Tall ribbed terracotta urn planter beside each flanking wing (loc09_brooke_sbm_0.jpg!)
        ux = side_x + (1.65 if side_x < 0 else -1.65)
        pbr.add_cylinder(f"WingUrnBody_{tag}", (ux, -9.95, 0.52), 0.22, 0.34, 1.04, segments=14, mat=mat_terracotta_pot, col=col_site, smooth=True)
        for rz in (0.35, 0.55, 0.75):
            pbr.add_torus_ring(f"WingUrnRib_{tag}_{rz:.2f}", (ux, -9.95, rz), 0.28 + rz * 0.06, 0.022, major_segs=16, minor_segs=6, mat=mat_terracotta_pot, col=col_site)
        pbr.add_torus_ring(f"WingUrnRim_{tag}", (ux, -9.95, 1.03), 0.34, 0.04, major_segs=16, minor_segs=6, mat=mat_terracotta_pot, col=col_site)
        pbr.build_ornamental_shrub(f"WingUrnPlant_{tag}", (ux, -9.95, 0.96), mat_shrub, col=col_foliage, radius=0.40, height=0.52, seed=870 + (1 if side_x > 0 else 0))

    # Crisp 3D Extruded Estate Address Plaque on East Wing Column
    pbr.add_3d_signboard(
        "EstatePlaque_14Brooke", (7.75, -9.74, 1.78), width=1.18, height=0.46,
        line1="ESTATE 14", line2="BORROWDALE BROOKE",
        board_mat=mat_slate, frame_mat=mat_brass, letter_mat=mat_gold,
        col=col_shell, rot_z=0.0, depth=0.06,
    )

    # Interior Divider Wall between Foyer (Y < -1.2) and Executive Boardroom (Y > -1.2) — 3.4m open portal!
    pbr.add_wall_with_opening(
        "Wall_FoyerBoardroomDivider", (0.0, -1.2, 0.0), width=16.0, height=4.2, thickness=0.32,
        open_w=3.4, open_h=3.15, sill_h=0.0, open_offset_x=0.0, mat=mat_travertine, col=col_shell, uv_scale=0.42,
    )
    for sx in (-2.2, -2.5, -2.8, 2.2, 2.5, 2.8):
        pbr.add_box(f"PortalCedarSlat_{sx:.1f}", (sx, -1.40, 2.05), (0.10, 0.10, 4.0), mat=mat_cedar, col=col_shell)
    pbr.add_box("PortalHeaderGlow", (0.0, -1.36, 3.22), (3.5, 0.05, 0.06), mat=mat_warm_led, col=col_shell)

    # North, West Poolside & East Service Ground Walls (preserves 1.85m east genset doorway at X=+8, Y=+2.2!)
    pbr.add_box("Wall_North_Boardroom", (0.0, 7.2, 2.10), (16.4, 0.42, 4.20), mat=mat_cream_wall, col=col_shell)
    pbr.add_wall_with_opening(
        "Wall_West_Poolside", (-8.0, 0.0, 0.0), width=14.4, height=4.2, thickness=0.38,
        open_w=9.6, open_h=3.05, sill_h=0.30, open_offset_x=0.0, mat=mat_cream_wall, col=col_shell, rot_z=math.pi * 0.5, uv_scale=0.42,
    )
    pbr.add_mullioned_window("WestPoolGlass", (-8.0, 0.0, 1.82), 9.55, 3.02, mat_bronze, mat_glass, col=col_shell, rot_z=math.pi * 0.5, cols=6, rows=2)
    pbr.add_wall_with_opening(
        "Wall_East_Service", (8.0, 0.0, 0.0), width=14.4, height=4.2, thickness=0.38,
        open_w=1.85, open_h=2.65, sill_h=0.0, open_offset_x=2.2, mat=mat_cream_wall, col=col_shell, rot_z=-math.pi * 0.5, uv_scale=0.42,
    )

    # 3. Upper Borrowdale Brooke Residence Level: Cream Walls, Balcony with Vertical Steel Balustrades,
    #    Horizontal Multi-Pane Bronze Clerestory Windows, Hipped Stone-Taupe Tile Roof & Solar Geysers!
    pbr.add_box("MidFloor_Slab", (0.0, 0.0, 4.32), (16.8, 15.2, 0.28), mat=mat_cream_wall, col=col_shell, bevel=0.025)
    pbr.add_box("MidFloor_BalconyDeck", (0.0, -7.85, 4.30), (16.4, 1.8, 0.22), mat=mat_travertine, col=col_shell)
    pbr.add_box("Foyer_CedarSoffit", (0.0, -4.4, 4.16), (16.0, 6.4, 0.06), mat=mat_cedar, col=col_shell, uv_scale=0.55)
    for dx in (-5.0, -1.6, 1.6, 5.0):
        pbr.add_cylinder(f"FoyerLED_{dx:.1f}", (dx, -4.5, 4.12), 0.11, 0.11, 0.022, segments=10, mat=mat_warm_led, col=col_shell)

    # Upper Balcony Slender Dark Bronze Vertical Steel Balustrade (exact detail from loc09_brooke_sbm_0.jpg!)
    for side_x in (-5.2, 5.2):
        pbr.add_box(f"BalconyRailTop_{side_x:.1f}", (side_x, -8.62, 5.38), (5.8, 0.055, 0.05), mat=mat_bronze, col=col_shell)
        pbr.add_box(f"BalconyRailBot_{side_x:.1f}", (side_x, -8.62, 4.46), (5.8, 0.045, 0.04), mat=mat_bronze, col=col_shell)
        for bi in range(15):
            bx = side_x - 2.8 + bi * 0.40
            pbr.add_box(f"BalconySpindle_{side_x:.1f}_{bi}", (bx, -8.62, 4.92), (0.026, 0.026, 0.92), mat=mat_bronze, col=col_shell)

    # Upper Residence Walls (warm cream rendered plaster, Z: 4.45..7.45)
    pbr.add_box("Upper_NorthWall", (0.0, 6.8, 5.95), (16.4, 0.38, 3.0), mat=mat_cream_wall, col=col_shell)
    pbr.add_box("Upper_WestWall", (-8.0, 0.0, 5.95), (0.40, 14.2, 3.0), mat=mat_cream_wall, col=col_shell)
    pbr.add_box("Upper_EastWall", (8.0, 0.0, 5.95), (0.40, 14.2, 3.0), mat=mat_cream_wall, col=col_shell)
    # Upper South Wall with broad horizontal multi-pane bronze windows flanking the oval entry transom (loc09_brooke_sbm_0.jpg!)
    pbr.add_wall_with_opening(
        "Upper_SouthLeft", (-5.0, -6.95, 4.45), width=6.2, height=3.0, thickness=0.36,
        open_w=4.8, open_h=2.15, sill_h=0.25, open_offset_x=0.0, mat=mat_cream_wall, col=col_shell,
    )
    pbr.add_wall_with_opening(
        "Upper_SouthRight", (5.0, -6.95, 4.45), width=6.2, height=3.0, thickness=0.36,
        open_w=4.8, open_h=2.15, sill_h=0.25, open_offset_x=0.0, mat=mat_cream_wall, col=col_shell,
    )
    pbr.add_box("Upper_SouthCenterTop", (0.0, -6.95, 6.75), (4.2, 0.38, 1.40), mat=mat_cream_wall, col=col_shell)
    pbr.add_mullioned_window("UpperWin_Left", (-5.0, -6.95, 5.78), 4.75, 2.12, mat_bronze, mat_glass, col=col_shell, cols=4, rows=2)
    pbr.add_mullioned_window("UpperWin_Right", (5.0, -6.95, 5.78), 4.75, 2.12, mat_bronze, mat_glass, col=col_shell, cols=4, rows=2)

    # Warm glowing Upper Residence interior gallery & sheer curtains visible through upper windows
    pbr.add_box("UpperInterior_BackWall", (0.0, 1.6, 5.95), (14.8, 0.24, 2.85), mat=mat_travertine, col=col_boardroom, uv_scale=0.45)
    pbr.add_box("UpperInterior_CoveLED", (0.0, -3.5, 7.25), (14.0, 0.22, 0.05), mat=mat_cove_led, col=col_boardroom)
    for ux in (-6.9, -3.1, 3.1, 6.9):
        pbr.add_box(f"UpperSheer_{ux:.1f}", (ux, -6.68, 5.78), (0.65, 0.05, 2.08), mat=mat_sheer, col=col_boardroom)

    # Authentic Borrowdale Brooke Low-Pitched 4-Sided Hipped Light Stone-Taupe Tile Main Roof (loc09_brooke_sbm_0.jpg!)
    pbr.add_hipped_roof(
        "Mansion_MainHippedRoof", (0.0, -0.1, 7.45), 16.8, 14.4, 2.65,
        mat=mat_roof_tile, col=col_shell, overhang=0.95, uv_scale=0.58,
        fascia_mat=mat_white_trim, ridge_mat=mat_roof_tile,
    )
    # Main roof crisp white corner rainwater downpipes (just like loc09_brooke_sbm_0 & _1.jpg!)
    for dx, dy, tag in ((-8.12, -7.12, "SW"), (8.12, -7.12, "SE"), (-8.12, 7.08, "NW"), (8.12, 7.08, "NE")):
        pbr.add_cylinder(f"MainDownpipe_{tag}", (dx, dy, 3.68), 0.046, 0.046, 7.36, segments=8, mat=mat_white_trim, col=col_shell)
        pbr.add_box(f"MainDownpipeBracket_{tag}", (dx, dy + (-0.36 if dy < 0 else 0.36), 7.30), (0.09, 0.78, 0.09), mat=mat_white_trim, col=col_shell, rot_euler=((0.35 if dy < 0 else -0.35), 0.0, 0.0))

    # Cream plastered chimney stack rising cleanly through the west roof slope (exact match to loc09_brooke_sbm_0.jpg!)
    pbr.add_box("Roof_ChimneyStack", (-4.8, -1.6, 9.65), (0.95, 0.95, 2.15), mat=mat_cream_wall, col=col_shell, bevel=0.02)
    pbr.add_box("Roof_ChimneyCap", (-4.8, -1.6, 10.76), (1.12, 1.12, 0.12), mat=mat_white_trim, col=col_shell, bevel=0.02)
    pbr.add_cylinder("Roof_ChimneyFlue", (-4.8, -1.6, 10.92), 0.18, 0.16, 0.24, segments=12, mat=mat_bronze, col=col_shell)

    # Signature Harare Rooftop Solar Thermal Water Heaters (angled black collectors + horizontal silver cylindrical geyser tanks!)
    # Directly matched to loc09_brooke_sbm_0.jpg!
    for sx in (-2.2, 2.6):
        # Angled black solar thermal collector panel lying flush on the south roof slope
        pbr.add_box(f"SolarCollectorFrame_{sx:.1f}", (sx, -3.2, 8.92), (2.45, 2.05, 0.09), mat=mat_steel, col=col_sec, rot_euler=(0.31, 0.0, 0.0))
        pbr.add_box(f"SolarCollectorGlass_{sx:.1f}", (sx, -3.2, 8.97), (2.32, 1.92, 0.03), mat=mat_solar, col=col_sec, rot_euler=(0.31, 0.0, 0.0))
        # Horizontal cylindrical brushed-steel rooftop solar geyser tank mounted at top edge of collector!
        pbr.add_cylinder(
            f"SolarGeyserTank_{sx:.1f}", (sx, -2.15, 9.48), 0.28, 0.28, 2.25, segments=16,
            mat=mat_steel, col=col_sec, rot_euler=(0.0, math.pi * 0.5, 0.0), smooth=True,
        )
    # Additional photovoltaic panel on east roof slope
    pbr.add_box("SolarPV_Frame_E", (5.6, -2.8, 8.78), (2.1, 1.8, 0.08), mat=mat_bronze, col=col_sec, rot_euler=(0.31, 0.0, 0.0))
    pbr.add_box("SolarPV_Cell_E", (5.6, -2.8, 8.83), (1.98, 1.68, 0.03), mat=mat_solar, col=col_sec, rot_euler=(0.31, 0.0, 0.0))

    # 4. Double-Height Foyer Detailing (Architectural Floating Cedar Stair + Reception Console)
    for step in range(10):
        sy = -5.6 + step * 0.36
        sz = 0.34 + step * 0.32
        pbr.add_box(f"FoyerStairTread_{step}", (-6.1, sy, sz), (1.72, 0.33, 0.085), mat=mat_cedar, col=col_boardroom, bevel=0.015)
        pbr.add_box(f"FoyerStairLED_{step}", (-6.1, sy - 0.15, sz - 0.03), (1.55, 0.03, 0.022), mat=mat_warm_led, col=col_boardroom)
    pbr.add_box("FoyerStairStringer", (-6.92, -3.9, 1.85), (0.14, 3.8, 0.24), mat=mat_bronze, col=col_boardroom, rot_euler=(0.72, 0.0, 0.0))
    pbr.add_box("FoyerStairGlassRail", (-5.24, -3.9, 2.2), (0.035, 3.6, 1.05), mat=mat_glass, col=col_boardroom, rot_euler=(0.68, 0.0, 0.0))
    pbr.add_box("FoyerStairHandrail", (-5.24, -3.9, 2.75), (0.06, 3.7, 0.05), mat=mat_cedar, col=col_boardroom, rot_euler=(0.68, 0.0, 0.0))

    pbr.add_box("FoyerConsole_Desk", (5.4, -4.2, 0.48), (1.1, 2.8, 0.96), mat=mat_slate, col=col_boardroom, bevel=0.02)
    pbr.add_box("FoyerConsole_Top", (5.4, -4.2, 0.98), (1.22, 2.92, 0.06), mat=mat_walnut, col=col_boardroom, bevel=0.015)
    pbr.add_cylinder("FoyerLampBase", (5.4, -4.8, 1.15), 0.10, 0.06, 0.28, segments=12, mat=mat_brass, col=col_boardroom)
    pbr.add_cylinder("FoyerLampShade", (5.4, -4.8, 1.38), 0.22, 0.16, 0.24, segments=14, mat=mat_warm_led, col=col_boardroom)

    # 5. Flagship Executive Boardroom & War-Room (M32 / E02, Y in [-1.0, +7.0])
    pbr.add_box("BoardTable_Top", (0.0, 2.9, 0.78), (7.2, 2.2, 0.09), mat=mat_walnut, col=col_boardroom, bevel=0.02, bevel_segs=2)
    pbr.add_box("BoardTable_Inlay", (0.0, 2.9, 0.83), (5.8, 0.62, 0.02), mat=mat_slate, col=col_boardroom)
    pbr.add_box("BoardTable_BrassTrim", (0.0, 2.9, 0.76), (7.24, 2.24, 0.025), mat=mat_brass, col=col_boardroom)
    for px in (-2.4, 0.0, 2.4):
        pbr.add_box(f"BoardTable_Pedestal_{px:.1f}", (px, 2.9, 0.38), (0.55, 1.35, 0.74), mat=mat_steel, col=col_boardroom, bevel=0.02)

    chair_coords = [
        (-2.4, 1.32, 0.0), (-1.2, 1.32, 0.0), (0.0, 1.32, 0.0), (1.2, 1.32, 0.0), (2.4, 1.32, 0.0),
        (-2.4, 4.48, math.pi), (-1.2, 4.48, math.pi), (0.0, 4.48, math.pi), (1.2, 4.48, math.pi), (2.4, 4.48, math.pi),
    ]
    for idx, (cx, cy, rot) in enumerate(chair_coords):
        dy = -0.24 if rot == 0.0 else 0.24
        pbr.add_cylinder(f"ExecChair_Base_{idx}", (cx, cy, 0.05), 0.28, 0.08, 0.08, segments=10, mat=mat_steel, col=col_boardroom)
        pbr.add_cylinder(f"ExecChair_Stem_{idx}", (cx, cy, 0.26), 0.04, 0.04, 0.38, segments=8, mat=mat_steel, col=col_boardroom)
        pbr.add_box(f"ExecChair_Seat_{idx}", (cx, cy, 0.48), (0.56, 0.54, 0.10), mat=mat_leather, col=col_boardroom, bevel=0.02)
        pbr.add_box(f"ExecChair_Back_{idx}", (cx, cy + dy, 0.88), (0.54, 0.10, 0.74), mat=mat_leather, col=col_boardroom, bevel=0.03)

    pbr.add_box("MonitorFrame_Center", (0.0, 6.94, 2.35), (4.55, 0.10, 2.48), mat=mat_bronze, col=col_boardroom, bevel=0.02)
    pbr.add_box("MonitorScreen_Center", (0.0, 6.86, 2.35), (4.35, 0.04, 2.30), mat=mat_scr_center, col=col_boardroom, planar_uv_axis="Y")
    pbr.add_box("MonitorFrame_Left", (-4.45, 6.94, 2.35), (3.15, 0.10, 1.85), mat=mat_bronze, col=col_boardroom, bevel=0.02)
    pbr.add_box("MonitorScreen_Left", (-4.45, 6.86, 2.35), (2.98, 0.04, 1.70), mat=mat_scr_left, col=col_boardroom, planar_uv_axis="Y")
    pbr.add_box("MonitorFrame_Right", (4.45, 6.94, 2.35), (3.15, 0.10, 1.85), mat=mat_bronze, col=col_boardroom, bevel=0.02)
    pbr.add_box("MonitorScreen_Right", (4.45, 6.86, 2.35), (2.98, 0.04, 1.70), mat=mat_scr_right, col=col_boardroom, planar_uv_axis="Y")

    pbr.add_box("BoardroomPendant_Bar", (0.0, 2.9, 3.25), (6.4, 0.18, 0.08), mat=mat_bronze, col=col_boardroom)
    pbr.add_box("BoardroomPendant_Glow", (0.0, 2.9, 3.20), (6.2, 0.14, 0.03), mat=mat_warm_led, col=col_boardroom)
    for rx in (-2.6, 2.6):
        pbr.add_cylinder(f"BoardroomPendant_Rod_{rx:.1f}", (rx, 2.9, 3.72), 0.015, 0.015, 0.90, segments=8, mat=mat_bronze, col=col_boardroom)
    for ly in (1.2, 4.6):
        pbr.add_box(f"BoardroomCeilingLED_{ly:.1f}", (0.0, ly, 4.14), (8.4, 0.18, 0.04), mat=mat_cool_led, col=col_boardroom)

    # 6. East Backup Diesel Genset Bay (12s ATS / 90s Sabotage Target), Low Garden Walls & Path Bollards
    pbr.add_box("GensetBay_ScreenWall", (12.9, 2.0, 1.35), (0.34, 6.8, 2.70), mat=mat_cream_wall, col=col_sec, uv_scale=0.55)
    pbr.add_box("GensetBay_ScreenCap", (12.9, 2.0, 2.74), (0.44, 6.9, 0.10), mat=mat_garden_stone, col=col_sec, bevel=0.02)
    pbr.add_box("FortressGenset_Skid", (10.5, 3.6, 0.16), (3.4, 1.65, 0.32), mat=mat_bronze, col=col_sec, bevel=0.02)
    pbr.add_box("FortressGenset_Canopy", (10.5, 3.6, 1.12), (3.2, 1.48, 1.62), mat=mat_genset_yellow, col=col_sec, bevel=0.04)
    pbr.add_box("FortressGenset_Louvers", (10.5, 2.84, 1.15), (2.2, 0.06, 0.85), mat=mat_bronze, col=col_sec)
    pbr.add_cylinder("FortressGenset_Exhaust", (9.2, 3.6, 2.32), 0.08, 0.08, 0.85, segments=10, mat=mat_steel, col=col_sec)
    pbr.add_box("FortressGenset_ATSBox", (8.42, 0.6, 1.45), (0.36, 0.92, 1.25), mat=mat_steel, col=col_sec, bevel=0.02)
    pbr.add_box("FortressGenset_StatusLED", (8.62, 0.6, 1.85), (0.04, 0.18, 0.10), mat=mat_red_led, col=col_sec)

    for wx, wy, sx, sy, tag in (
        (-11.4, -12.6, 7.6, 0.42, "SouthWest"),
        (11.4, -12.6, 7.6, 0.42, "SouthEast"),
        (-15.2, -4.5, 0.42, 16.0, "WestGarden"),
        (15.2, -4.5, 0.42, 16.0, "EastGarden"),
    ):
        pbr.add_box(f"GardenWall_{tag}", (wx, wy, 0.48), (sx, sy, 0.96), mat=mat_garden_stone, col=col_site, bevel=0.02, uv_scale=0.6)
        pbr.add_box(f"GardenWallCap_{tag}", (wx, wy, 0.99), (sx + 0.10, sy + 0.10, 0.10), mat=mat_travertine, col=col_site, bevel=0.02)

    # Dark Bronze Architectural Path Bollards (leaves wide 7m driveway clear!)
    for bx in (-6.5, -5.0, -3.5, 3.5, 5.0, 6.5):
        pbr.add_box(f"PathBollardBase_{bx:.1f}", (bx, -12.2, 0.05), (0.24, 0.24, 0.10), mat=mat_slate, col=col_sec, bevel=0.01)
        pbr.add_box(f"PathBollardShaft_{bx:.1f}", (bx, -12.2, 0.46), (0.15, 0.15, 0.74), mat=mat_bronze, col=col_sec, bevel=0.015)
        pbr.add_box(f"PathBollardLens_{bx:.1f}", (bx, -12.2, 0.74), (0.14, 0.14, 0.16), mat=mat_warm_led, col=col_sec)
        pbr.add_box(f"PathBollardCap_{bx:.1f}", (bx, -12.2, 0.86), (0.18, 0.18, 0.07), mat=mat_bronze, col=col_sec, bevel=0.01)

    for cx, cy, rz, tag in ((-7.8, -7.4, -0.5, "SW"), (7.8, -7.4, 0.5, "SE"), (8.2, 6.8, 2.4, "NE")):
        pbr.add_box(f"FortressCCTV_Mount_{tag}", (cx, cy, 3.85), (0.14, 0.36, 0.14), mat=mat_bronze, col=col_sec, rot_euler=(0, 0, rz))
        pbr.add_box(f"FortressCCTV_Cam_{tag}", (cx, cy - 0.18, 3.74), (0.16, 0.34, 0.14), mat=mat_steel, col=col_sec, bevel=0.02, rot_euler=(-0.35, 0, rz))

    # 7. Lush Borrowdale Brooke Landscaping: Sculptural Agaves, Tropical Palms, Jacaranda & Msasa Trees!
    # Foreground sculptural Agave rosettes directly inspired by loc09_brooke_sbm_0.jpg!
    agave_coords = [
        (-8.8, -11.4, 1.15, 911), (-10.6, -11.6, 1.00, 912), (-12.2, -10.8, 0.92, 913),
        (8.8, -11.4, 1.15, 914), (10.6, -11.6, 1.00, 915), (12.2, -10.8, 0.92, 916),
    ]
    for idx, (ax, ay, asc, aseed) in enumerate(agave_coords):
        pbr.build_agave_plant(f"EstateAgave_{idx}", (ax, ay, 0.02), mat_agave, col=col_foliage, scale=asc, seed=aseed)

    # Lush tropical ferns, parlor palms & ornamental beds flanking the twin-column oval-transom portico (loc09_brooke_sbm_1.jpg!)
    shrub_coords = [
        (-2.95, -8.4, 0.76, 851), (-3.15, -9.8, 0.80, 852), (-3.05, -11.1, 0.74, 855),
        (2.95, -8.4, 0.76, 853), (3.15, -9.8, 0.80, 854), (3.05, -11.1, 0.74, 856),
        (-9.4, -7.8, 0.78, 857), (9.4, -7.8, 0.78, 858), (11.6, -5.2, 0.84, 859),
    ]
    for idx, (sx, sy, sr, seed) in enumerate(shrub_coords):
        pbr.build_ornamental_shrub(f"EstateShrub_{idx}", (sx, sy, 0.0), mat_shrub, col=col_foliage, radius=sr, height=sr * 1.12, seed=seed)
    # Flanking ornamental entryway parlor palms & agaves framing the diamond-inlay brick portico walk (clear of 3.8m doorway!)
    pbr.build_royal_palm("PorticoParlorPalm_L", (-2.75, -8.15, 0.0), mat_palm_bark, mat_palm, col=col_foliage, height=3.15, seed=641, crownshaft_mat=mat_crownshaft)
    pbr.build_royal_palm("PorticoParlorPalm_R", (2.75, -8.15, 0.0), mat_palm_bark, mat_palm, col=col_foliage, height=3.25, seed=642, crownshaft_mat=mat_crownshaft)
    pbr.build_agave_plant("PorticoAgave_L", (-2.95, -11.4, 0.02), mat_agave, col=col_foliage, scale=0.82, seed=643)
    pbr.build_agave_plant("PorticoAgave_R", (2.95, -11.4, 0.02), mat_agave, col=col_foliage, scale=0.82, seed=644)

    # Feathery Palms, purple-blossom Jacaranda & Highveld Msasa shade trees
    pbr.build_royal_palm("EstatePalm_SW", (-11.6, -8.8, 0.0), mat_palm_bark, mat_palm, col=col_foliage, height=6.9, seed=621, crownshaft_mat=mat_crownshaft)
    pbr.build_royal_palm("EstatePalm_SE", (11.6, -8.4, 0.0), mat_palm_bark, mat_palm, col=col_foliage, height=7.3, seed=622, crownshaft_mat=mat_crownshaft)
    pbr.build_organic_tree("EstateJacaranda_SW", (-13.6, -10.2, 0.0), mat_bark, mat_jacaranda, col=col_foliage, height=6.4, canopy_radius=3.1, seed=601)
    pbr.build_organic_tree("EstateMsasa_NW", (-13.6, 6.8, 0.0), mat_bark, mat_leaf, col=col_foliage, height=6.8, canopy_radius=3.2, seed=602)
    pbr.build_organic_tree("EstateJacaranda_SE", (13.6, -9.2, 0.0), mat_bark, mat_jacaranda, col=col_foliage, height=6.1, canopy_radius=2.9, seed=603)

    return pbr.export_and_audit_glb(out_path, max_mb=2.38)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "board_fortress_mansion.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_board_fortress(out_file)
