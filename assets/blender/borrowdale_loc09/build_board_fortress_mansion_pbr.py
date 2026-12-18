"""
LOC-09 (ZoneRoot_Borrowdale) — Walkable Board Fortress Mansion & War-Room / Boardroom PBR Builder
Exports: assets/models/borrowdale_loc09/board_fortress_mansion.glb (<= 2.5 MB)

Layout (Blender coords -> Godot coords: X->X, Y->-Z, Z->Y):
- Contemporary cantilevered concrete / dark slate / cedar timber / floor-to-ceiling glass estate
- Walkable Double-Height Foyer: X in [-8.0, +8.0], Y in [-7.2, -1.2], Z in [0, 7.2]
  Open front portico doorway at Y = -7.2 (Godot Z = +7.2): 3.8m wide x 3.6m high
- Walkable Flagship Boardroom & War-Room (M32 / E02): X in [-8.0, +8.0], Y in [-1.2, +7.2], Z in [0, 4.2]
  Connected to foyer via wide 3.4m open passage at Y = -1.2
- East Backup Diesel Genset & Solar Inverter Service Bay: X in [+8.0, +13.0], Y in [-1.5, +5.5]
  Accessible via open east doorway at X = +8.0, Y = +2.2 (1.8m wide x 2.6m high)
- ZERO static cars (driveway apron holds empty vehicle markers in Godot for VEH-06 / VEH-07)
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

    # Materials
    mat_concrete = pbr.make_pbr_mat_from_repo(
        "Mat_BF_Concrete", "facades/modern_concrete", max_dim=512,
        tint_rgb=(0.94, 0.93, 0.90), brightness=0.96, normal_strength=0.75,
    )
    mat_roof_conc = pbr.make_pbr_mat_from_repo(
        "Mat_BF_RoofConcrete", "facades/roof_concrete", max_dim=512, brightness=0.75, normal_strength=0.65,
    )
    mat_travertine = pbr.make_pbr_mat_from_repo(
        "Mat_BF_Travertine", "facades/sandstone", max_dim=512,
        tint_rgb=(1.0, 0.97, 0.90), brightness=1.08, normal_strength=0.45,
    )
    mat_grass = pbr.make_pbr_mat_from_repo(
        "Mat_BF_EstateLawn", "grass_highveld", max_dim=512,
        tint_rgb=(0.82, 1.0, 0.78), brightness=0.90, normal_strength=0.6,
    )
    mat_slate = pbr.make_stone_granite_mat("Mat_BF_CharcoalSlate", base_rgb=(0.12, 0.13, 0.15), vein_rgb=(0.24, 0.26, 0.28), rough=0.42)
    mat_cedar = pbr.make_wood_mat("Mat_BF_CedarTimber", base_rgb=(0.42, 0.24, 0.12), rough=0.42, planks=8)
    mat_walnut = pbr.make_wood_mat("Mat_BF_BoardWalnut", base_rgb=(0.17, 0.10, 0.06), rough=0.22, planks=6)
    mat_leather = pbr.make_leather_mat("Mat_BF_ExecLeather", base_rgb=(0.11, 0.11, 0.12), rough=0.36)
    mat_steel = pbr.make_metal_mat("Mat_BF_BrushedSteel", base_rgb=(0.74, 0.76, 0.78), metallic=0.92, rough=0.22)
    mat_alum = pbr.make_metal_mat("Mat_BF_DarkAluminum", base_rgb=(0.09, 0.10, 0.11), metallic=0.86, rough=0.30)
    mat_genset_yellow = pbr.make_metal_mat("Mat_BF_GensetCanopy", base_rgb=(0.76, 0.58, 0.16), metallic=0.42, rough=0.48)
    mat_glass = pbr.make_glass_mat("Mat_BF_CurtainGlass", tint=(0.16, 0.26, 0.32), alpha=0.20, rough=0.04)
    mat_water = pbr.make_water_mat("Mat_BF_PoolWater")
    mat_warm_led = pbr.make_emissive_mat("Mat_BF_SoffitLED", color=(1.0, 0.88, 0.66), strength=3.6)
    mat_cool_led = pbr.make_emissive_mat("Mat_BF_BoardroomStrip", color=(0.86, 0.94, 1.0), strength=3.2)
    mat_red_led = pbr.make_emissive_mat("Mat_BF_SecurityStatus", color=(0.95, 0.18, 0.14), strength=3.2)

    # 3 Crisp Tactical Wall Monitors inside the Executive Boardroom (M32 / E02)
    mat_scr_center = pbr.make_tactical_screen_mat(
        "Mat_BF_Screen_Zesa", "HARARE ZESA GRID", "BOARDROOM OVERRIDE - M32",
        accent_rgb=(0.16, 0.88, 0.82), width=512, height=288,
    )
    mat_scr_left = pbr.make_tactical_screen_mat(
        "Mat_BF_Screen_Ledger", "BOARD LEDGER E02", "OFFSHORE ASSETS LOCKED",
        accent_rgb=(0.95, 0.68, 0.18), width=384, height=216,
    )
    mat_scr_right = pbr.make_tactical_screen_mat(
        "Mat_BF_Screen_Sector", "BORROWDALE SEC", "ATS 12S / GENSET ARMED",
        accent_rgb=(0.30, 0.86, 0.48), width=384, height=216,
    )
    mat_sign_plaque = pbr.make_sign_mat(
        "Mat_BF_FortressPlaque", "ESTATE 14 BROOKE", "EXECUTIVE RESIDENCE",
        bg_rgb=(0.10, 0.11, 0.13), border_rgb=(0.74, 0.76, 0.78), text_rgb=(0.92, 0.94, 0.96),
        width=384, height=128, emissive=0.18,
    )
    mat_bark = pbr.make_wood_mat("Mat_BF_Bark", base_rgb=(0.26, 0.20, 0.15), rough=0.86, planks=10, size=128)
    mat_leaf = pbr.make_leaf_card_mat("Mat_BF_MsasaLeaves", base_green=(0.16, 0.34, 0.13), tip_tint=(0.38, 0.46, 0.18))

    # 1. Estate Terrace Plinth, Arrival Driveway Apron & West Infinity Pool Deck
    pbr.add_box("EstateLawn_Base", (0.0, 0.0, -0.18), (32.0, 26.0, 0.24), mat=mat_grass, col=col_site, uv_scale=0.25)
    # Travertine main interior floor + arrival forecourt
    pbr.add_box("Mansion_MainFloor", (0.0, 0.0, -0.09), (16.6, 15.0, 0.20), mat=mat_travertine, col=col_site, uv_scale=0.45)
    pbr.add_box("Arrival_PorticoApron", (0.0, -10.0, -0.10), (14.0, 5.8, 0.18), mat=mat_slate, col=col_site, uv_scale=0.38)
    # West timber pool deck & infinity pool
    pbr.add_box("WestPool_Deck", (-11.2, -1.5, -0.08), (6.2, 11.5, 0.18), mat=mat_cedar, col=col_site, uv_scale=0.5)
    pbr.add_box("WestPool_Coping", (-11.2, -1.5, 0.04), (4.6, 8.8, 0.10), mat=mat_travertine, col=col_site)
    pbr.add_box("WestPool_Water", (-11.2, -1.5, 0.06), (4.1, 8.2, 0.06), mat=mat_water, col=col_site)
    # East genset concrete pad
    pbr.add_box("GensetBay_Pad", (10.6, 2.0, -0.08), (5.2, 7.0, 0.18), mat=mat_concrete, col=col_site, uv_scale=0.45)

    # 2. Ground-Floor Architectural Fortress Walls (100% Walkable Open Foyers & Passages!)
    # South Entrance Facade (Y = -7.2): wide 3.8m open portico doorway + crystal-clear curtain glass wings
    pbr.add_wall_with_opening(
        "Wall_South_Left", (-5.05, -7.2, 0.0), width=6.1, height=4.2, thickness=0.38,
        open_w=4.4, open_h=3.2, sill_h=0.3, open_offset_x=0.0, mat=mat_concrete, col=col_shell,
    )
    pbr.add_wall_with_opening(
        "Wall_South_Right", (5.05, -7.2, 0.0), width=6.1, height=4.2, thickness=0.38,
        open_w=4.4, open_h=3.2, sill_h=0.3, open_offset_x=0.0, mat=mat_concrete, col=col_shell,
    )
    pbr.add_box("Wall_South_EntryHeader", (0.0, -7.2, 3.92), (4.2, 0.42, 0.60), mat=mat_slate, col=col_shell)
    pbr.add_mullioned_window("SouthCurtain_Left", (-5.05, -7.2, 1.90), 4.35, 3.16, mat_alum, mat_glass, col=col_shell, cols=3, rows=2)
    pbr.add_mullioned_window("SouthCurtain_Right", (5.05, -7.2, 1.90), 4.35, 3.16, mat_alum, mat_glass, col=col_shell, cols=3, rows=2)
    # Entrance pivot frame jambs (outside 3.8m walkable gap)
    pbr.add_box("EntryJamb_L", (-1.96, -7.2, 1.82), (0.14, 0.46, 3.64), mat=mat_cedar, col=col_shell)
    pbr.add_box("EntryJamb_R", (1.96, -7.2, 1.82), (0.14, 0.46, 3.64), mat=mat_cedar, col=col_shell)

    # Interior Divider Wall between Foyer (Y < -1.2) and Executive Boardroom (Y > -1.2)
    # Wide 3.4m open walkthrough portal in center!
    pbr.add_wall_with_opening(
        "Wall_FoyerBoardroomDivider", (0.0, -1.2, 0.0), width=16.0, height=4.2, thickness=0.32,
        open_w=3.4, open_h=3.1, sill_h=0.0, open_offset_x=0.0, mat=mat_slate, col=col_shell,
    )
    # Cedar architectural accent slats flanking the Boardroom portal
    for sx in (-2.2, -2.5, -2.8, 2.2, 2.5, 2.8):
        pbr.add_box(f"PortalCedarSlat_{sx:.1f}", (sx, -1.40, 2.05), (0.10, 0.10, 4.0), mat=mat_cedar, col=col_shell)

    # North Solid Fortress Wall (Y = +7.2) backing the Boardroom Tactical Monitors
    pbr.add_box("Wall_North_Boardroom", (0.0, 7.2, 2.10), (16.4, 0.42, 4.20), mat=mat_slate, col=col_shell)
    # West Facade overlooking Infinity Pool (floor-to-ceiling mullioned glazing)
    pbr.add_wall_with_opening(
        "Wall_West_Poolside", (-8.0, 0.0, 0.0), width=14.4, height=4.2, thickness=0.38,
        open_w=9.6, open_h=3.2, sill_h=0.25, open_offset_x=0.0, mat=mat_concrete, col=col_shell, rot_z=math.pi * 0.5,
    )
    pbr.add_mullioned_window("WestPoolGlass", (-8.0, 0.0, 1.85), 9.55, 3.16, mat_alum, mat_glass, col=col_shell, rot_z=math.pi * 0.5, cols=6, rows=2)

    # East Facade with walkable 1.8m Service Doorway to Genset Bay (at Y = +2.2)
    pbr.add_wall_with_opening(
        "Wall_East_Service", (8.0, 0.0, 0.0), width=14.4, height=4.2, thickness=0.38,
        open_w=1.85, open_h=2.65, sill_h=0.0, open_offset_x=2.2, mat=mat_concrete, col=col_shell, rot_z=-math.pi * 0.5,
    )

    # 3. Signature Cantilevered Upper Floor Wing & Overhanging Flat Roof Slabs
    # Ground ceiling / cantilevered portico overhang slab (cantilevers 3.4m south over arrival porch!)
    pbr.add_box("Cantilever_MidSlab", (0.0, -0.8, 4.34), (18.4, 18.6, 0.34), mat=mat_concrete, col=col_shell, bevel=0.04)
    # Warm soffit LED strip under front cantilever portico
    pbr.add_box("Portico_SoffitLED", (0.0, -8.8, 4.16), (11.5, 0.20, 0.04), mat=mat_warm_led, col=col_shell)
    # Twin monolithic concrete columns supporting south cantilever corners
    for cx in (-7.6, 7.6):
        pbr.add_box(f"PorticoCol_{cx:.1f}", (cx, -9.2, 2.10), (0.68, 0.68, 4.20), mat=mat_slate, col=col_shell, bevel=0.03)
    # Estate address plaque on east portico column
    pbr.add_box("EstatePlaque_Face", (7.6, -9.58, 1.75), (1.10, 0.04, 0.42), mat=mat_sign_plaque, col=col_shell, planar_uv_axis="Y")

    # Upper Executive Penthouse / Cantilevered Glass Pavilion (Z: 4.5..7.5, spans X: -7.5..+9.5, Y: -4.5..+6.8)
    pbr.add_box("UpperWing_BackWall", (1.0, 6.8, 6.0), (17.2, 0.38, 3.0), mat=mat_concrete, col=col_shell)
    pbr.add_box("UpperWing_WestWall", (-7.4, 1.2, 6.0), (0.38, 11.4, 3.0), mat=mat_slate, col=col_shell)
    pbr.add_box("UpperWing_EastWall", (9.4, 1.2, 6.0), (0.38, 11.4, 3.0), mat=mat_concrete, col=col_shell)
    # Front upper glass ribbon + cedar architectural sun-screen louvers
    pbr.add_mullioned_window("UpperWing_SouthGlass", (1.0, -4.4, 6.0), 15.8, 2.7, mat_alum, mat_glass, col=col_shell, cols=8, rows=1)
    for lx in range(2, 10):
        pbr.add_box(f"UpperCedarLouver_{lx}", (float(lx) * 0.92, -4.62, 6.0), (0.14, 0.32, 2.9), mat=mat_cedar, col=col_shell)
    # Upper floating roof slab (cantilevers past east wall over genset bay!)
    pbr.add_box("Cantilever_TopRoof", (1.2, 0.6, 7.62), (20.8, 15.4, 0.38), mat=mat_roof_conc, col=col_shell, bevel=0.05)
    pbr.add_box("Cantilever_TopFascia", (1.2, 0.6, 7.62), (20.9, 15.5, 0.24), mat=mat_alum, col=col_shell)
    # Rooftop solar array (authentic Borrowdale Brooke self-sufficiency)
    for sx in (-4.5, -1.0, 2.5, 6.0):
        pbr.add_box(f"SolarPanel_{sx:.1f}", (sx, 2.2, 8.02), (2.8, 3.6, 0.08), mat=mat_alum, col=col_sec, rot_euler=(0.24, 0.0, 0.0))

    # 4. Double-Height Foyer Detailing (Floating Feature Stair & Reflection Pool)
    # Floating timber stair along West foyer wall (X = -6.8..-4.8, Y = -5.5..-1.8)
    for step in range(10):
        pbr.add_box(
            f"FoyerStairTread_{step}", (-6.2, -5.6 + step * 0.36, 0.34 + step * 0.32),
            (1.65, 0.32, 0.08), mat=mat_cedar, col=col_boardroom, bevel=0.015,
        )
    pbr.add_box("FoyerStairGlassRail", (-5.35, -3.9, 2.2), (0.04, 3.6, 1.05), mat=mat_glass, col=col_boardroom, rot_euler=(0.68, 0.0, 0.0))
    # East foyer reception console & interior reflection strip
    pbr.add_box("FoyerConsole_Desk", (5.4, -4.2, 0.48), (1.1, 2.8, 0.96), mat=mat_slate, col=col_boardroom, bevel=0.02)
    pbr.add_box("FoyerConsole_Top", (5.4, -4.2, 0.98), (1.2, 2.9, 0.06), mat=mat_walnut, col=col_boardroom, bevel=0.015)

    # 5. Flagship Executive Boardroom & War-Room (M32 / E02, Y in [-1.0, +7.0])
    # Monolithic 7.2m x 2.2m Executive Walnut & Brushed-Steel Boardroom Table at (0.0, 2.9)
    pbr.add_box("BoardTable_Top", (0.0, 2.9, 0.78), (7.2, 2.2, 0.09), mat=mat_walnut, col=col_boardroom, bevel=0.02, bevel_segs=2)
    pbr.add_box("BoardTable_Inlay", (0.0, 2.9, 0.83), (5.8, 0.62, 0.02), mat=mat_slate, col=col_boardroom)
    for px in (-2.4, 0.0, 2.4):
        pbr.add_box(f"BoardTable_Pedestal_{px:.1f}", (px, 2.9, 0.38), (0.55, 1.35, 0.74), mat=mat_steel, col=col_boardroom, bevel=0.02)

    # 10 Executive Leather Swivel Chairs around the Boardroom table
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

    # 3 Large Wall-Mounted Glowing Tactical Screens on North Wall (Y = +6.92)
    pbr.add_box("MonitorFrame_Center", (0.0, 6.94, 2.35), (4.55, 0.10, 2.48), mat=mat_alum, col=col_boardroom, bevel=0.02)
    pbr.add_box("MonitorScreen_Center", (0.0, 6.86, 2.35), (4.35, 0.04, 2.30), mat=mat_scr_center, col=col_boardroom, planar_uv_axis="Y")
    pbr.add_box("MonitorFrame_Left", (-4.45, 6.94, 2.35), (3.15, 0.10, 1.85), mat=mat_alum, col=col_boardroom, bevel=0.02)
    pbr.add_box("MonitorScreen_Left", (-4.45, 6.86, 2.35), (2.98, 0.04, 1.70), mat=mat_scr_left, col=col_boardroom, planar_uv_axis="Y")
    pbr.add_box("MonitorFrame_Right", (4.45, 6.94, 2.35), (3.15, 0.10, 1.85), mat=mat_alum, col=col_boardroom, bevel=0.02)
    pbr.add_box("MonitorScreen_Right", (4.45, 6.86, 2.35), (2.98, 0.04, 1.70), mat=mat_scr_right, col=col_boardroom, planar_uv_axis="Y")
    # Recessed Boardroom ceiling linear LED fixtures
    for ly in (1.5, 4.3):
        pbr.add_box(f"BoardroomCeilingLED_{ly:.1f}", (0.0, ly, 4.14), (8.4, 0.18, 0.04), mat=mat_cool_led, col=col_boardroom)

    # 6. East Backup Diesel Genset Bay (12s ATS / 90s Sabotage Target), CCTV Brackets & Security Bollards
    pbr.add_box("GensetBay_ScreenWall", (12.9, 2.0, 1.35), (0.30, 6.8, 2.70), mat=mat_slate, col=col_sec)
    # 500kVA Acoustic Diesel Generator Canopy + Exhaust Stack + Fuel Cap
    pbr.add_box("FortressGenset_Skid", (10.5, 3.6, 0.16), (3.4, 1.65, 0.32), mat=mat_alum, col=col_sec, bevel=0.02)
    pbr.add_box("FortressGenset_Canopy", (10.5, 3.6, 1.12), (3.2, 1.48, 1.62), mat=mat_genset_yellow, col=col_sec, bevel=0.04)
    pbr.add_box("FortressGenset_Louvers", (10.5, 2.84, 1.15), (2.2, 0.06, 0.85), mat=mat_alum, col=col_sec)
    pbr.add_cylinder("FortressGenset_Exhaust", (9.2, 3.6, 2.32), 0.08, 0.08, 0.85, segments=10, mat=mat_steel, col=col_sec)
    pbr.add_box("FortressGenset_ATSBox", (8.42, 0.6, 1.45), (0.36, 0.92, 1.25), mat=mat_steel, col=col_sec, bevel=0.02)
    pbr.add_box("FortressGenset_StatusLED", (8.62, 0.6, 1.85), (0.04, 0.18, 0.10), mat=mat_red_led, col=col_sec)

    # Stainless-Steel Perimeter Security Bollards along arrival forecourt (leaves wide 7m driveway clear)
    for bx in (-6.5, -5.0, -3.5, 3.5, 5.0, 6.5):
        pbr.add_cylinder(f"SecurityBollard_{bx:.1f}", (bx, -12.2, 0.48), 0.12, 0.12, 0.96, segments=14, mat=mat_steel, col=col_sec)
        pbr.add_cylinder(f"BollardBand_{bx:.1f}", (bx, -12.2, 0.86), 0.124, 0.124, 0.07, segments=14, mat=mat_warm_led, col=col_sec)

    # Wall-Mounted Fortress CCTV Brackets (SW, SE, NE corners)
    for cx, cy, rz, tag in ((-7.8, -7.4, -0.5, "SW"), (7.8, -7.4, 0.5, "SE"), (8.2, 6.8, 2.4, "NE")):
        pbr.add_box(f"FortressCCTV_Mount_{tag}", (cx, cy, 3.85), (0.14, 0.36, 0.14), mat=mat_alum, col=col_sec, rot_euler=(0, 0, rz))
        pbr.add_box(f"FortressCCTV_Cam_{tag}", (cx, cy - 0.18, 3.74), (0.16, 0.34, 0.14), mat=mat_steel, col=col_sec, bevel=0.02, rot_euler=(-0.35, 0, rz))

    # 7. Ornamental Highveld Msasa Trees flanking the Estate (ZERO sphere/cone trees!)
    pbr.build_organic_tree("EstateMsasa_SW", (-13.2, -9.2, 0.0), mat_bark, mat_leaf, col=col_foliage, height=6.2, canopy_radius=2.9, seed=601)
    pbr.build_organic_tree("EstateMsasa_NW", (-13.6, 6.8, 0.0), mat_bark, mat_leaf, col=col_foliage, height=6.6, canopy_radius=3.1, seed=602)
    pbr.build_organic_tree("EstateMsasa_SE", (13.4, -8.8, 0.0), mat_bark, mat_leaf, col=col_foliage, height=5.9, canopy_radius=2.7, seed=603)

    return pbr.export_and_audit_glb(out_path, max_mb=2.5)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "board_fortress_mansion.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_board_fortress(out_file)
