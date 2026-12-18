"""
LOC-09 (ZoneRoot_Borrowdale) — Walkable Upscale Borrowdale Wine Bar & Terrace PBR Builder (v3 Real-Ref)
Exports: assets/models/borrowdale_loc09/borrowdale_wine_bar_interior.glb (<= 2.35 MB)

Layout preserved strictly for Godot colliders & mission sockets:
- Walkable interior room: X in [-7.0, +7.0] (14m wide), Y in [-5.0, +5.0] (10m deep), Z in [0, 4.0]
- Wide open south entrance archway at Y = -5.0 (Godot Z = +5.0): 3.4m wide x 2.9m high
- Rear service corridor exit at Y = +5.0, X = +4.4 (Godot Z = -5.0): 1.65m wide x 2.55m high
- Outdoor courtyard terrace on south side: X in [-7.0, +7.0], Y in [-10.5, -5.0] with 4.0m south entrance gap

Real-Reference Photorealism Upgrades:
- Weathered earthy brown/taupe ribbed concrete tile roof (matching Sam Levy's loc09_sbm_0.jpg, zero neon orange!)
- Iconic Sam Levy's pitched Harare red-brick + black-and-white Mock-Tudor grid-lattice front gable
  with crisp white fascia & tiled gable roof return
- Full reddish-brown interlocking herringbone clay brick terrace paving (zero flat grey slab!)
- Crisp 3D extruded gold-leaf THE CELLAR WINE BAR signboard + crystal-clear mullioned glass windows
  revealing the warmly glowing backlit wine bottle wall, dark teak/walnut bar counter, oxblood leather
  stools & booths, and amber globe pendants
- Outdoor bistro terrace with wood-grain tables, crisp white linen runners, wine bottles, stemware,
  4-legged wooden chairs, warm terracotta-canvas market umbrellas & terracotta potted shrubs!
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import bpy
import common_borrowdale_pbr as pbr


def _add_wooden_cafe_chair(name: str, cx: float, cy: float, facing_ang: float,
                           wood_mat, cushion_mat, col) -> None:
    """Authentic 4-legged wooden bistro cafe chair with slatted backrest."""
    ca, sa = math.cos(facing_ang), math.sin(facing_ang)
    pbr.add_box(f"{name}_Seat", (cx, cy, 0.45), (0.44, 0.44, 0.045), mat=wood_mat, col=col, bevel=0.01, rot_euler=(0, 0, facing_ang))
    pbr.add_box(f"{name}_Pad", (cx, cy, 0.482), (0.38, 0.38, 0.032), mat=cushion_mat, col=col, bevel=0.012, rot_euler=(0, 0, facing_ang))
    for lx in (-0.18, 0.18):
        for ly in (-0.18, 0.18):
            wx = cx + ca * lx - sa * ly
            wy = cy + sa * lx + ca * ly
            pbr.add_cylinder(f"{name}_Leg_{lx:.1f}_{ly:.1f}", (wx, wy, 0.225), 0.016, 0.022, 0.45, segments=6, mat=wood_mat, col=col)
    for ly in (-0.18, 0.18):
        wx = cx + ca * (-0.19) - sa * ly
        wy = cy + sa * (-0.19) + ca * ly
        pbr.add_cylinder(f"{name}_Stile_{ly:.1f}", (wx, wy, 0.67), 0.018, 0.016, 0.44, segments=6, mat=wood_mat, col=col)
    for rz, rh in ((0.86, 0.075), (0.68, 0.055)):
        wx = cx + ca * (-0.20)
        wy = cy + sa * (-0.20)
        pbr.add_box(f"{name}_Rail_{rz:.2f}", (wx, wy, rz), (0.032, 0.42, rh), mat=wood_mat, col=col, bevel=0.008, rot_euler=(0, 0, facing_ang))


def _add_wine_glass(name: str, x: float, y: float, z: float, glass_mat, wine_mat, col) -> None:
    pbr.add_cylinder(f"{name}_Foot", (x, y, z + 0.006), 0.034, 0.012, 0.012, segments=8, mat=glass_mat, col=col)
    pbr.add_cylinder(f"{name}_Stem", (x, y, z + 0.055), 0.005, 0.005, 0.095, segments=6, mat=glass_mat, col=col)
    pbr.add_cylinder(f"{name}_Bowl", (x, y, z + 0.135), 0.022, 0.036, 0.085, segments=10, mat=glass_mat, col=col)
    pbr.add_cylinder(f"{name}_Wine", (x, y, z + 0.120), 0.020, 0.030, 0.038, segments=8, mat=wine_mat, col=col)


def _add_wine_bottle(name: str, x: float, y: float, z: float, bottle_mat, label_mat, brass_mat, col) -> None:
    pbr.add_cylinder(f"{name}_Body", (x, y, z + 0.10), 0.040, 0.040, 0.20, segments=10, mat=bottle_mat, col=col)
    pbr.add_cylinder(f"{name}_Neck", (x, y, z + 0.245), 0.038, 0.014, 0.105, segments=10, mat=bottle_mat, col=col)
    pbr.add_cylinder(f"{name}_Label", (x, y, z + 0.11), 0.042, 0.042, 0.082, segments=10, mat=label_mat, col=col)
    pbr.add_cylinder(f"{name}_Foil", (x, y, z + 0.295), 0.015, 0.015, 0.032, segments=8, mat=brass_mat, col=col)


def build_wine_bar(out_path: str) -> dict:
    pbr.reset_scene()
    col_shell = pbr.ensure_collection("WineBarShell")
    col_bar = pbr.ensure_collection("WineBarCounter")
    col_seating = pbr.ensure_collection("WineBarSeating")
    col_terrace = pbr.ensure_collection("WineBarTerrace")

    # Materials backed by real PolyHaven photogrammetry (pbr_fp07) matched to Sam Levy's Village
    mat_brick = pbr.make_brick_red_mat("Mat_WB_Brick", size=384)
    mat_herringbone = pbr.make_herringbone_paver_mat("Mat_WB_HerringboneTerrace", size=384)
    mat_sandstone = pbr.make_carved_sandstone_mat("Mat_WB_Sandstone", size=256, warm_tint=(0.98, 0.90, 0.78), ashlar=False)
    mat_plaster = pbr.make_stucco_mat("Mat_WB_WarmPlaster", base_rgb=(0.91, 0.87, 0.78), rough=0.74, size=256)
    mat_white_fascia = pbr.make_stucco_mat("Mat_WB_WhiteFascia", base_rgb=(0.95, 0.94, 0.90), rough=0.68, size=128)
    mat_ac_white = pbr.make_stucco_mat("Mat_WB_ACWhite", base_rgb=(0.86, 0.85, 0.82), rough=0.52, size=64)
    # Authentic Sam Levy's weathered earthy brown/taupe concrete tile roof (real PolyHaven roof_brown_tile!)
    mat_tile = pbr.make_terracotta_tile_mat("Mat_WB_WeatheredRoofTile", size=384, palette="weathered_brown")
    mat_tudor_black = pbr.make_metal_mat("Mat_WB_TudorTimber", base_rgb=(0.06, 0.06, 0.07), metallic=0.12, rough=0.52)
    mat_floor_wood = pbr.make_wood_parquet_mat("Mat_WB_HerringboneOak", size=384)
    mat_walnut = pbr.make_wood_mat("Mat_WB_Walnut", base_rgb=(0.22, 0.12, 0.06), rough=0.30, planks=6, size=256)
    mat_bistro_oak = pbr.make_wood_mat("Mat_WB_BistroTeak", base_rgb=(0.44, 0.27, 0.14), rough=0.40, planks=6, size=256)
    mat_granite = pbr.make_stone_granite_mat("Mat_WB_BlackGranite", base_rgb=(0.08, 0.08, 0.09), vein_rgb=(0.36, 0.32, 0.26), rough=0.16, size=256)
    mat_leather = pbr.make_leather_mat("Mat_WB_OxbloodLeather", base_rgb=(0.28, 0.05, 0.06), rough=0.38)
    mat_seat_cream = pbr.make_stucco_mat("Mat_WB_SeatLinen", base_rgb=(0.86, 0.81, 0.72), rough=0.82, size=128)
    mat_linen = pbr.make_stucco_mat("Mat_WB_CrispLinen", base_rgb=(0.96, 0.94, 0.89), rough=0.80, size=128)
    # Rich sun-baked terracotta market umbrella canvas (matching Harare outdoor patios like loc09_brooke_sbm_0.jpg!)
    mat_canvas = pbr.make_stucco_mat("Mat_WB_TerracottaParasol", base_rgb=(0.66, 0.26, 0.16), rough=0.84, size=128)
    mat_brass = pbr.make_metal_mat("Mat_WB_BrushedBrass", base_rgb=(0.82, 0.64, 0.26), metallic=0.92, rough=0.24)
    mat_gold = pbr.make_gold_leaf_mat("Mat_WB_GoldLeaf")
    mat_board_charcoal = pbr.make_heritage_board_mat("Mat_WB_SignCharcoal", base_rgb=(0.07, 0.08, 0.09))
    mat_iron = pbr.make_metal_mat("Mat_WB_DarkIron", base_rgb=(0.08, 0.09, 0.10), metallic=0.84, rough=0.36)
    mat_copper = pbr.make_metal_mat("Mat_WB_GutterCopper", base_rgb=(0.24, 0.20, 0.17), metallic=0.72, rough=0.42)
    mat_glass = pbr.make_glass_mat("Mat_WB_ClearGlass", tint=(0.82, 0.90, 0.94), alpha=0.08, rough=0.03, ior=1.12)
    mat_gable_glass = pbr.make_glass_mat("Mat_WB_GableGlass", tint=(0.74, 0.82, 0.86), alpha=0.20, rough=0.06, ior=1.22)
    mat_stemware = pbr.make_glass_mat("Mat_WB_CrystalGlass", tint=(0.92, 0.96, 0.98), alpha=0.22, rough=0.02, ior=1.22)
    mat_wine_ruby = pbr.make_metal_mat("Mat_WB_RubyWine", base_rgb=(0.24, 0.02, 0.04), metallic=0.05, rough=0.08)
    mat_bottle_green = pbr.make_metal_mat("Mat_WB_WineBottleGreen", base_rgb=(0.05, 0.17, 0.07), metallic=0.08, rough=0.10)
    mat_bottle_amber = pbr.make_metal_mat("Mat_WB_BottleAmber", base_rgb=(0.45, 0.22, 0.06), metallic=0.08, rough=0.12)
    mat_label_cream = pbr.make_stucco_mat("Mat_WB_BottleLabel", base_rgb=(0.95, 0.91, 0.82), rough=0.65, size=64)
    mat_pendant = pbr.make_emissive_mat("Mat_WB_AmberGlobe", color=(1.0, 0.74, 0.34), strength=7.2)
    mat_backlight = pbr.make_emissive_mat("Mat_WB_ShelfBacklight", color=(1.0, 0.72, 0.32), strength=5.8)
    mat_candle = pbr.make_emissive_mat("Mat_WB_CandleGlow", color=(1.0, 0.78, 0.36), strength=5.2)
    mat_pot = pbr.make_stucco_mat("Mat_WB_TerracottaPot", base_rgb=(0.56, 0.27, 0.16), rough=0.72, size=128)
    mat_soil = pbr.make_stucco_mat("Mat_WB_PlanterSoil", base_rgb=(0.20, 0.14, 0.09), rough=0.92, size=64)
    mat_bark = pbr.make_msasa_bark_mat("Mat_WB_OliveBark", size=128)
    mat_olive_leaf = pbr.make_leaf_card_mat("Mat_WB_OliveLeaves", base_green=(0.16, 0.32, 0.12), tip_tint=(0.36, 0.46, 0.22), size=128)
    mat_hibiscus = pbr.make_hibiscus_leaf_mat("Mat_WB_Hibiscus", blossom_rgb=(0.86, 0.10, 0.16), size=192)

    # 1. Walkable Interior Floor & Reddish-Brown Herringbone Clay Brick Terrace Deck
    pbr.add_box("WineBar_InteriorFloor", (0.0, 0.0, -0.10), (14.2, 10.2, 0.20), mat=mat_floor_wood, col=col_shell, uv_scale=0.55)
    pbr.add_box("WineBar_TerraceFloor", (0.0, -7.8, -0.11), (14.4, 5.6, 0.20), mat=mat_herringbone, col=col_terrace, uv_scale=0.38)
    pbr.add_box("WineBar_TerraceBorderS", (0.0, -10.52, -0.02), (14.5, 0.26, 0.04), mat=mat_sandstone, col=col_terrace, uv_scale=0.60)
    # Interior ceiling slab + exposed walnut acoustic beams
    pbr.add_box("WineBar_CeilingSlab", (0.0, 0.0, 4.08), (14.4, 10.4, 0.20), mat=mat_plaster, col=col_shell)
    for bx in (-5.0, -2.5, 0.0, 2.5, 5.0):
        pbr.add_box(f"CeilingBeam_{bx:.1f}", (bx, 0.0, 3.86), (0.24, 9.8, 0.26), mat=mat_walnut, col=col_shell, bevel=0.02)

    # Crisp white eaves fascia band + Weathered Brown/Taupe Ribbed Concrete Tile Roof + Sam Levy's Tudor Grid Gable!
    pbr.add_box("WineBar_EavesFascia", (0.0, 0.0, 4.10), (14.56, 10.56, 0.24), mat=mat_white_fascia, col=col_shell, bevel=0.02)
    pbr.add_prism_roof(
        "WineBar_PitchedRoof", (0.0, 0.0, 4.22), 14.6, 10.6, 2.75,
        mat=mat_tile, col=col_shell, ridge_along="X", overhang=0.50,
        uv_scale=0.56, gutter_mat=mat_copper, ridge_mat=mat_tile,
    )
    # Iconic Sam Levy's Mock-Tudor black-and-white grid-lattice front gable tying seamlessly into the Village!
    pbr.add_sam_levys_tudor_gable(
        "WineBar_TudorFrontGable", (0.0, -5.12, 4.16),
        width=6.2, height=3.85, depth=0.46,
        brick_mat=mat_brick, cream_mat=mat_plaster, timber_mat=mat_tudor_black,
        roof_mat=mat_tile, fascia_mat=mat_white_fascia, glass_mat=mat_gable_glass,
        col=col_shell, rot_z=0.0, cols=7, rows=5, roof_return_depth=3.6,
    )

    # 2. Perimeter Walls with TRUE Walkable Open Doorways & Crystal-Clear Mullioned Windows
    pbr.add_wall_with_opening(
        "Wall_South_Left", (-4.35, -5.0, 0.0), width=5.3, height=4.0, thickness=0.34,
        open_w=3.2, open_h=2.15, sill_h=0.95, open_offset_x=0.0, mat=mat_brick, col=col_shell, uv_scale=0.52,
    )
    pbr.add_wall_with_opening(
        "Wall_South_Right", (4.35, -5.0, 0.0), width=5.3, height=4.0, thickness=0.34,
        open_w=3.2, open_h=2.15, sill_h=0.95, open_offset_x=0.0, mat=mat_brick, col=col_shell, uv_scale=0.52,
    )
    pbr.add_box("Wall_South_DoorHeader", (0.0, -5.0, 3.45), (3.6, 0.36, 1.10), mat=mat_brick, col=col_shell, uv_scale=0.52)
    pbr.add_box("SouthWinSill_L", (-4.35, -5.10, 0.92), (3.35, 0.24, 0.09), mat=mat_sandstone, col=col_shell, bevel=0.015)
    pbr.add_box("SouthWinSill_R", (4.35, -5.10, 0.92), (3.35, 0.24, 0.09), mat=mat_sandstone, col=col_shell, bevel=0.015)
    # Strictly outside 3.4m walkable clearance (X: -1.7..+1.7)
    pbr.add_box("DoorJamb_Left", (-1.76, -5.0, 1.48), (0.14, 0.44, 2.96), mat=mat_walnut, col=col_shell, bevel=0.02)
    pbr.add_box("DoorJamb_Right", (1.76, -5.0, 1.48), (0.14, 0.44, 2.96), mat=mat_walnut, col=col_shell, bevel=0.02)
    pbr.add_box("DoorTransom", (0.0, -5.0, 2.94), (3.68, 0.44, 0.14), mat=mat_brass, col=col_shell, bevel=0.02)
    pbr.add_mullioned_window("SouthWin_Left", (-4.35, -5.0, 2.02), 3.16, 2.12, mat_iron, mat_glass, col=col_shell, cols=3, rows=2)
    pbr.add_mullioned_window("SouthWin_Right", (4.35, -5.0, 2.02), 3.16, 2.12, mat_iron, mat_glass, col=col_shell, cols=3, rows=2)

    # Crisp 3D Extruded Gold-Leaf THE CELLAR WINE BAR Signboard
    pbr.add_3d_signboard(
        "Sign_TheCellarWineBar", (0.0, -5.24, 3.55), width=5.15, height=0.98,
        line1="THE CELLAR WINE BAR", line2="BORROWDALE VILLAGE TERRACE",
        board_mat=mat_board_charcoal, frame_mat=mat_brass, letter_mat=mat_gold,
        col=col_shell, rot_z=0.0, depth=0.12,
        add_lamps=True, lamp_mat=mat_pendant, iron_mat=mat_iron,
    )

    # North Back Wall with Rear Service Exit Doorway (X = +4.4, 1.65m wide x 2.55m high)
    pbr.add_wall_with_opening(
        "Wall_North_Back", (0.0, 5.0, 0.0), width=14.0, height=4.0, thickness=0.34,
        open_w=1.65, open_h=2.55, sill_h=0.0, open_offset_x=4.4, mat=mat_brick, col=col_shell, uv_scale=0.52,
    )
    pbr.add_box("RearDoor_JambL", (3.54, 5.0, 1.28), (0.10, 0.40, 2.56), mat=mat_walnut, col=col_shell)
    pbr.add_box("RearDoor_JambR", (5.26, 5.0, 1.28), (0.10, 0.40, 2.56), mat=mat_walnut, col=col_shell)

    # West & East Side Walls with tall crystal-clear windows
    pbr.add_wall_with_opening(
        "Wall_West", (-7.0, 0.0, 0.0), width=10.0, height=4.0, thickness=0.34,
        open_w=4.4, open_h=2.1, sill_h=1.0, open_offset_x=0.0, mat=mat_brick, col=col_shell, rot_z=math.pi * 0.5, uv_scale=0.52,
    )
    pbr.add_mullioned_window("WestWin", (-7.0, 0.0, 2.05), 4.35, 2.06, mat_iron, mat_glass, col=col_shell, rot_z=math.pi * 0.5, cols=4, rows=2)
    pbr.add_wall_with_opening(
        "Wall_East", (7.0, 0.0, 0.0), width=10.0, height=4.0, thickness=0.34,
        open_w=4.4, open_h=2.1, sill_h=1.0, open_offset_x=0.0, mat=mat_brick, col=col_shell, rot_z=-math.pi * 0.5, uv_scale=0.52,
    )
    pbr.add_mullioned_window("EastWin", (7.0, 0.0, 2.05), 4.35, 2.06, mat_iron, mat_glass, col=col_shell, rot_z=-math.pi * 0.5, cols=4, rows=2)

    # 3. Hero Warm Glowing Interior: Dark Teak/Walnut & Granite Bar Counter + Backlit Wine Bottle Wall
    pbr.add_box("BarCounter_Base", (-1.1, 1.9, 0.52), (6.6, 0.78, 1.04), mat=mat_walnut, col=col_bar, bevel=0.02)
    for i in range(18):
        fx = -4.25 + i * 0.37
        pbr.add_box(f"BarFlute_{i}", (fx, 1.49, 0.52), (0.045, 0.04, 0.92), mat=mat_brass, col=col_bar)
    pbr.add_box("BarCounter_UnderGlow", (-1.1, 1.45, 0.99), (6.4, 0.04, 0.04), mat=mat_backlight, col=col_bar)
    pbr.add_box("BarCounter_GraniteTop", (-1.1, 1.84, 1.08), (6.9, 1.04, 0.09), mat=mat_granite, col=col_bar, bevel=0.02, bevel_segs=2)
    pbr.add_cylinder("BarCounter_Footrail", (-1.1, 1.24, 0.18), 0.026, 0.026, 6.5, segments=10, mat=mat_brass, col=col_bar, rot_euler=(0, math.pi * 0.5, 0))
    pbr.add_box("BarReturn_Base", (-4.15, 3.05, 0.52), (0.72, 1.8, 1.04), mat=mat_walnut, col=col_bar, bevel=0.02)
    pbr.add_box("BarReturn_Top", (-4.15, 3.05, 1.08), (0.94, 1.95, 0.09), mat=mat_granite, col=col_bar, bevel=0.02)
    for bx in (-2.6, -0.5, 1.2):
        _add_wine_bottle(f"BarTopBottle_{bx:.1f}", bx, 1.92, 1.125, mat_bottle_green, mat_label_cream, mat_brass, col_bar)
        _add_wine_glass(f"BarTopGlass_{bx:.1f}", bx + 0.18, 1.72, 1.125, mat_stemware, mat_wine_ruby, col_bar)

    # 5 Upholstered Oxblood-Leather Bar Stools
    for idx in range(5):
        sx = -3.5 + idx * 1.2
        pbr.add_cylinder(f"BarStool_Base_{idx}", (sx, 0.92, 0.03), 0.22, 0.18, 0.06, segments=12, mat=mat_brass, col=col_bar)
        pbr.add_cylinder(f"BarStool_Stem_{idx}", (sx, 0.92, 0.38), 0.035, 0.035, 0.68, segments=10, mat=mat_iron, col=col_bar)
        pbr.add_cylinder(f"BarStool_Cushion_{idx}", (sx, 0.92, 0.74), 0.22, 0.21, 0.09, segments=14, mat=mat_leather, col=col_bar)

    # Glowing Backlit Wine Bottle Wall directly visible through the 3.4m open south doorway
    pbr.add_box("BottleWall_Cabinet", (-1.0, 4.62, 1.90), (6.9, 0.44, 3.6), mat=mat_walnut, col=col_bar, bevel=0.02)
    pbr.add_box("BottleWall_GlowPanel", (-1.0, 4.45, 2.15), (6.5, 0.04, 2.45), mat=mat_backlight, col=col_bar)
    for s_idx, sz in enumerate((1.10, 1.66, 2.22, 2.78)):
        pbr.add_box(f"WineShelf_{s_idx}", (-1.0, 4.42, sz), (6.5, 0.36, 0.055), mat=mat_walnut, col=col_bar)
        pbr.add_box(f"WineShelfBrass_{s_idx}", (-1.0, 4.24, sz), (6.5, 0.025, 0.04), mat=mat_brass, col=col_bar)
        for b_idx in range(15):
            bx = -4.05 + b_idx * 0.44 + (0.05 if s_idx % 2 else 0.0)
            bmat = mat_bottle_green if (b_idx + s_idx) % 3 != 0 else mat_bottle_amber
            pbr.add_cylinder(f"BottleBody_{s_idx}_{b_idx}", (bx, 4.38, sz + 0.14), 0.042, 0.042, 0.22, segments=8, mat=bmat, col=col_bar)
            pbr.add_cylinder(f"BottleNeck_{s_idx}_{b_idx}", (bx, 4.38, sz + 0.30), 0.036, 0.015, 0.12, segments=8, mat=bmat, col=col_bar)
            pbr.add_cylinder(f"BottleLabel_{s_idx}_{b_idx}", (bx, 4.38, sz + 0.15), 0.044, 0.044, 0.08, segments=8, mat=mat_label_cream, col=col_bar)

    # Suspended Brass & Glowing Amber Opal Globe Pendants
    pendant_xy = [
        (-3.6, 1.85, 2.42), (-2.3, 1.85, 2.34), (-1.0, 1.85, 2.42), (0.3, 1.85, 2.34), (1.6, 1.85, 2.42),
        (-4.5, -2.2, 2.25), (4.5, -2.2, 2.25), (4.5, 1.2, 2.30), (0.0, -2.0, 2.48),
    ]
    for idx, (px, py, pz) in enumerate(pendant_xy):
        rod_len = 4.0 - pz - 0.14
        pbr.add_cylinder(f"PendantRod_{idx}", (px, py, pz + 0.14 + rod_len * 0.5), 0.014, 0.014, rod_len, segments=8, mat=mat_brass, col=col_bar)
        pbr.add_cylinder(f"PendantCap_{idx}", (px, py, pz + 0.18), 0.075, 0.04, 0.08, segments=10, mat=mat_brass, col=col_bar)
        bm_mesh = bpy.data.meshes.new(f"PendantGlobe_{idx}")
        b = bmesh.new()
        bmesh.ops.create_uvsphere(b, u_segments=14, v_segments=10, radius=0.18)
        b.to_mesh(bm_mesh)
        b.free()
        for poly in bm_mesh.polygons:
            poly.use_smooth = True
        g_obj = bpy.data.objects.new(f"PendantGlobe_{idx}", bm_mesh)
        g_obj.location = (px, py, pz)
        g_obj.data.materials.append(mat_pendant)
        pbr.link_obj(g_obj, col_bar)

    # 4. Upscale Leather Lounge Booths & Intel Meet Tables
    booth_configs = [
        ("Booth_WestVIP", -5.5, -2.2, 0.0),
        ("Booth_EastLounge1", 5.5, -2.2, math.pi),
        ("Booth_EastLounge2", 5.5, 1.2, math.pi),
    ]
    for bname, bx, by, rot in booth_configs:
        s = 1.0 if rot == 0.0 else -1.0
        pbr.add_box(f"{bname}_Seat", (bx - s * 0.72, by, 0.44), (0.68, 2.2, 0.16), mat=mat_leather, col=col_seating, bevel=0.03)
        pbr.add_box(f"{bname}_Base", (bx - s * 0.72, by, 0.20), (0.64, 2.16, 0.34), mat=mat_walnut, col=col_seating)
        pbr.add_box(f"{bname}_Back", (bx - s * 1.02, by, 0.88), (0.18, 2.2, 0.78), mat=mat_leather, col=col_seating, bevel=0.035)
        tx = bx + s * 0.25
        pbr.add_box(f"{bname}_TableTop", (tx, by, 0.74), (0.88, 1.65, 0.06), mat=mat_bistro_oak, col=col_seating, bevel=0.015)
        pbr.add_box(f"{bname}_Linen", (tx, by, 0.774), (0.44, 1.62, 0.012), mat=mat_linen, col=col_seating)
        pbr.add_cylinder(f"{bname}_TablePed1", (tx, by - 0.42, 0.37), 0.04, 0.04, 0.72, segments=10, mat=mat_brass, col=col_seating)
        pbr.add_cylinder(f"{bname}_TablePed2", (tx, by + 0.42, 0.37), 0.04, 0.04, 0.72, segments=10, mat=mat_brass, col=col_seating)
        _add_wine_bottle(f"{bname}_Bottle", tx, by - 0.22, 0.78, mat_bottle_green, mat_label_cream, mat_brass, col_seating)
        pbr.add_cylinder(f"{bname}_LampBase", (tx, by + 0.26, 0.80), 0.06, 0.04, 0.04, segments=10, mat=mat_brass, col=col_seating)
        pbr.add_cylinder(f"{bname}_LampGlow", (tx, by + 0.26, 0.88), 0.048, 0.048, 0.12, segments=10, mat=mat_candle, col=col_seating)
        for cy in (by - 0.48, by + 0.48):
            cx = bx + s * 1.08
            _add_wooden_cafe_chair(f"{bname}_Chair_{cy:.1f}", cx, cy, (math.pi if s > 0 else 0.0), mat_walnut, mat_leather, col_seating)

    # 5. Upscale Wine Bar Terrace: Wood Bistro Tables, Linen Runners, Wine & Stemware, Terracotta Market Umbrellas!
    terrace_tables = [(-4.8, -7.8, True), (-2.3, -8.3, False), (2.3, -8.3, False), (4.8, -7.8, True)]
    for idx, (tx, ty, has_umbrella) in enumerate(terrace_tables):
        pbr.add_cylinder(f"TerraceTable_Top_{idx}", (tx, ty, 0.75), 0.62, 0.62, 0.055, segments=20, mat=mat_bistro_oak, col=col_terrace, uv_scale=0.9)
        pbr.add_cylinder(f"TerraceTable_Apron_{idx}", (tx, ty, 0.70), 0.54, 0.56, 0.045, segments=16, mat=mat_walnut, col=col_terrace)
        pbr.add_box(f"TerraceTable_Linen_{idx}", (tx, ty, 0.782), (0.36, 1.24, 0.012), mat=mat_linen, col=col_terrace, bevel=0.004)
        pbr.add_box(f"TerraceTable_LinenDropN_{idx}", (tx, ty + 0.625, 0.70), (0.36, 0.014, 0.16), mat=mat_linen, col=col_terrace)
        pbr.add_box(f"TerraceTable_LinenDropS_{idx}", (tx, ty - 0.625, 0.70), (0.36, 0.014, 0.16), mat=mat_linen, col=col_terrace)
        pbr.add_cylinder(f"TerraceTable_Ped_{idx}", (tx, ty, 0.37), 0.055, 0.042, 0.68, segments=12, mat=mat_walnut, col=col_terrace)
        pbr.add_box(f"TerraceTable_FootA_{idx}", (tx, ty, 0.035), (0.58, 0.07, 0.05), mat=mat_iron, col=col_terrace, bevel=0.01)
        pbr.add_box(f"TerraceTable_FootB_{idx}", (tx, ty, 0.035), (0.07, 0.58, 0.05), mat=mat_iron, col=col_terrace, bevel=0.01)

        _add_wine_bottle(f"TerraceBottle_{idx}", tx - 0.14, ty + 0.06, 0.788, mat_bottle_green, mat_label_cream, mat_brass, col_terrace)
        _add_wine_glass(f"TerraceGlassA_{idx}", tx + 0.22, ty + 0.16, 0.782, mat_stemware, mat_wine_ruby, col_terrace)
        _add_wine_glass(f"TerraceGlassB_{idx}", tx - 0.22, ty - 0.18, 0.782, mat_stemware, mat_wine_ruby, col_terrace)
        pbr.add_cylinder(f"TerraceCandleBase_{idx}", (tx + 0.04, ty - 0.06, 0.805), 0.045, 0.045, 0.03, segments=10, mat=mat_brass, col=col_terrace)
        pbr.add_cylinder(f"TerraceCandleGlow_{idx}", (tx + 0.04, ty - 0.06, 0.86), 0.034, 0.034, 0.09, segments=10, mat=mat_candle, col=col_terrace)

        if has_umbrella:
            pbr.add_cylinder(f"Umbrella_StoneBase_{idx}", (tx, ty, 0.09), 0.26, 0.22, 0.14, segments=12, mat=mat_sandstone, col=col_terrace)
            pbr.add_cylinder(f"Umbrella_Pole_{idx}", (tx, ty, 1.56), 0.032, 0.028, 2.72, segments=10, mat=mat_bistro_oak, col=col_terrace)
            pbr.add_cylinder(f"Umbrella_Canopy_{idx}", (tx, ty, 2.74), 1.62, 0.08, 0.44, segments=8, mat=mat_canvas, col=col_terrace, smooth=False)
            pbr.add_cylinder(f"Umbrella_Valance_{idx}", (tx, ty, 2.46), 1.63, 1.61, 0.14, segments=8, mat=mat_canvas, col=col_terrace, smooth=False)
            pbr.add_cylinder(f"Umbrella_Finial_{idx}", (tx, ty, 3.02), 0.045, 0.012, 0.14, segments=10, mat=mat_brass, col=col_terrace)
            for r_i in range(8):
                ra = (math.tau * r_i) / 8.0
                rx = tx + math.cos(ra) * 0.72
                ry = ty + math.sin(ra) * 0.72
                pbr.add_box(
                    f"Umbrella_Rib_{idx}_{r_i}", (rx, ry, 2.66), (1.42, 0.025, 0.025),
                    mat=mat_walnut, col=col_terrace, rot_euler=(0.0, 0.22, ra),
                )

        chair_angs = (0.35, 2.45, 4.55) if idx % 2 == 0 else (0.95, 3.05, 5.15)
        for c_i, ang in enumerate(chair_angs):
            cx = tx + math.cos(ang) * 0.90
            cy = ty + math.sin(ang) * 0.90
            _add_wooden_cafe_chair(
                f"CafeChair_{idx}_{c_i}", cx, cy, ang + math.pi,
                mat_bistro_oak, mat_seat_cream, col_terrace,
            )

    # Potted Terracotta Olive Trees, Flowering Hibiscus Shrubs, Cafe A-Frame Menu Board & Side Eave AC Unit
    pbr.build_potted_olive_tree("TerraceOlive_L", (-2.25, -5.55, 0.0), mat_pot, mat_soil, mat_bark, mat_olive_leaf, col=col_terrace, scale=0.98, seed=721)
    pbr.build_potted_olive_tree("TerraceOlive_R", (2.25, -5.55, 0.0), mat_pot, mat_soil, mat_bark, mat_olive_leaf, col=col_terrace, scale=0.98, seed=722)
    pbr.build_terracotta_potted_shrub("TerraceHibiscus_SW", (-6.60, -9.85, 0.0), mat_pot, mat_soil, mat_hibiscus, col=col_terrace, scale=1.08, seed=723)
    pbr.build_terracotta_potted_shrub("TerraceHibiscus_SE", (6.60, -9.85, 0.0), mat_pot, mat_soil, mat_hibiscus, col=col_terrace, scale=1.08, seed=724)
    # Cafe sidewalk A-frame chalkboard menu beside Wine Bar entrance (strictly clear of 3.4m doorway!)
    pbr.build_cafe_aframe_board(
        "WineBar_MenuAFrame", (-2.55, -6.55, 0.0), rot_z=-0.24,
        wood_mat=mat_walnut, board_mat=mat_board_charcoal, letter_mat=mat_gold,
        line1="CELLAR MENU", line2="CAPE WINES", col=col_terrace,
    )
    # Discreet wall-mounted split AC outdoor unit tucked under upper west eave
    pbr.build_wall_ac_unit("WineBar_AC_West", (-7.32, 2.2, 3.28), math.pi * 0.5, mat_ac_white, mat_iron, mat_copper, col=col_shell)

    # Terrace Perimeter Wrought-Iron Balustrade + Brick Entrance Piers (preserves 4.0m south gap X: -2..+2!)
    for side_x in (-4.6, 4.6):
        pbr.add_box(f"TerraceRail_Top_{side_x:.1f}", (side_x, -10.45, 0.96), (5.0, 0.07, 0.055), mat=mat_iron, col=col_terrace)
        pbr.add_box(f"TerraceRail_Bot_{side_x:.1f}", (side_x, -10.45, 0.16), (5.0, 0.06, 0.05), mat=mat_iron, col=col_terrace)
        for p in range(11):
            px = side_x - 2.3 + p * 0.46
            pbr.add_box(f"TerracePost_{side_x:.1f}_{p}", (px, -10.45, 0.54), (0.032, 0.032, 0.86), mat=mat_iron, col=col_terrace)
    for px in (-2.05, 2.05, -7.05, 7.05):
        pbr.add_box(f"TerracePier_{px:.1f}", (px, -10.45, 0.54), (0.46, 0.46, 1.08), mat=mat_brick, col=col_terrace, bevel=0.02)
        pbr.add_box(f"TerracePierCap_{px:.1f}", (px, -10.45, 1.12), (0.56, 0.56, 0.10), mat=mat_sandstone, col=col_terrace, bevel=0.02)
        if abs(px) < 3.0:
            pbr.add_cylinder(f"TerracePierLamp_{px:.1f}", (px, -10.45, 1.32), 0.11, 0.14, 0.28, segments=6, mat=mat_pendant, col=col_terrace, smooth=False)
            pbr.add_cylinder(f"TerracePierHood_{px:.1f}", (px, -10.45, 1.50), 0.18, 0.03, 0.12, segments=6, mat=mat_iron, col=col_terrace, smooth=False)

    return pbr.export_and_audit_glb(out_path, max_mb=2.38)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "borrowdale_wine_bar_interior.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_wine_bar(out_file)
