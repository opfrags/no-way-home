"""LOC-08 Builder 2 (v2 Photorealistic): 60kVA Generator House & Walkable Subterranean Vault.
Exports: assets/models/highlands_loc08/highlands_genset_and_vault.glb (strictly <= 2.4 MB)
Walkable interior layout (Blender Z-up):
  - 60kVA Brick Generator House: X in [-3.2, 3.2], Y in [-2.4, 2.4], Z in [0, 3.2]
    Open doorway on South wall (Y = -2.4, X in [-0.9, 0.9], height 2.35m)
    Weathered industrial yellow/charcoal 60kVA diesel genset centered at (1.48, 0.15, 0)
    Sabotagable diesel fuel day-tank, sight-glass, bund tray & spoked red valve at (-2.25, 0.35, 0)
  - Walkable Concrete Stairwell descending North from Y=+2.55 down to Z=-3.6m with anti-slip nosings
  - Walkable Subterranean Vault: X in [-4.2, 4.2], Y in [6.15, 12.6], Z in [-3.6, -0.5]
    Open armored steel vault door at Y=6.20 (clear 1.7m walk-through!), biometric 3D keypad,
    bullion/ledger/Pelican-case racks, blast ribs, caged red emergency strobes.
"""
import argparse
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import highlands_pbr_common as C


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    return p.parse_args(argv)


def build_genset_and_vault() -> None:
    C.clear_scene()
    root = bpy.data.objects.new("HighlandsGensetVaultRoot", None)
    bpy.context.collection.objects.link(root)

    # -------------------------------------------------------------------------
    # Real CC0 PolyHaven Scanned Photogrammetry PBR Materials (384/256/128!)
    # -------------------------------------------------------------------------
    mat_brick = C.make_polyhaven_pbr_mat(
        "GensetHouseBrick", "brick_red", uv_scale=(1.4, 1.4, 1.0),
        grade_rgb=(0.94, 0.88, 0.82), contrast=1.18, weather_streaks=0.28,
        roughness_mult=1.0, normal_strength=1.20, tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_concrete = C.make_polyhaven_pbr_mat(
        "VaultReinforcedConcrete", "concrete_raw", uv_scale=(1.3, 1.3, 1.0),
        grade_rgb=(0.82, 0.84, 0.85), contrast=1.22, weather_streaks=0.35,
        roughness_mult=1.04, normal_strength=1.15, tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_floor = C.make_polyhaven_pbr_mat(
        "VaultFloorSlab", "concrete_raw", uv_scale=(1.8, 1.8, 1.0),
        grade_rgb=(0.62, 0.64, 0.66), contrast=1.20, roughness_mult=0.88,
        normal_strength=0.95, tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_kerb = C.make_polyhaven_pbr_mat(
        "GensetConcretePlinth", "stone_ashlar", uv_scale=(1.3, 1.3, 1.0),
        grade_rgb=(0.90, 0.88, 0.83), contrast=1.15, roughness_mult=1.0,
        normal_strength=1.0, tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_apron = C.make_polyhaven_pbr_mat(
        "GensetApproachSlabs", "pavers_interlock", uv_scale=(1.7, 1.7, 1.0),
        grade_rgb=(0.90, 0.88, 0.84), contrast=1.16, roughness_mult=0.96, normal_strength=1.12,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_corrugated_roof = C.make_polyhaven_pbr_mat(
        "GensetCorrugatedRoof", "corrugated_metal", uv_scale=(1.5, 1.5, 1.0),
        grade_rgb=(0.56, 0.59, 0.62), contrast=1.22, roughness_mult=0.78,
        normal_strength=1.30, metallic=0.76, tex_size=384, nrm_size=256, rgh_size=128,
    )

    # Weathered Industrial Acoustic Genset & Vault Metals (procedural brushed/grime PBR!)
    mat_genset_yellow = C.make_weathered_metal_mat(
        "GensetCanopyYellowPBR", base_rgb=(0.86, 0.60, 0.06), metallic=0.32, roughness=0.38, grime=0.28, seed=101,
    )
    mat_genset_grey = C.make_weathered_metal_mat(
        "GensetChassisCharcoalPBR", base_rgb=(0.15, 0.17, 0.19), metallic=0.76, roughness=0.44, grime=0.32, seed=102,
    )
    mat_exhaust = C.make_weathered_metal_mat(
        "ExhaustHeatSteelPBR", base_rgb=(0.30, 0.24, 0.19), metallic=0.84, roughness=0.52, grime=0.42, seed=103,
    )
    mat_vault_steel = C.make_weathered_metal_mat(
        "VaultArmoredSteelPBR", base_rgb=(0.24, 0.27, 0.31), metallic=0.88, roughness=0.34, grime=0.22, seed=104,
    )
    mat_valve_red = C.make_solid_pbr_mat("SabotageValveRed", (0.82, 0.07, 0.05, 1.0), roughness=0.30, metallic=0.40)
    mat_chrome = C.make_solid_pbr_mat("VaultChromeBolts", (0.82, 0.85, 0.88, 1.0), roughness=0.14, metallic=0.98)
    mat_copper = C.make_solid_pbr_mat("FuelBrassFitting", (0.76, 0.56, 0.20, 1.0), roughness=0.26, metallic=0.92)
    mat_rubber = C.make_solid_pbr_mat("AcousticDoorGasket", (0.04, 0.04, 0.045, 1.0), roughness=0.82)
    mat_glass = C.make_clear_glass_mat("ControlPanelGlass", tint=(0.88, 0.96, 0.96, 1.0), alpha=0.18, roughness=0.04)
    mat_gold = C.make_solid_pbr_mat("BullionGoldIngot", (0.94, 0.72, 0.18, 1.0), roughness=0.18, metallic=0.98)
    mat_ledger = C.make_solid_pbr_mat("LedgerBinderNavy", (0.08, 0.15, 0.29, 1.0), roughness=0.68, metallic=0.05)
    mat_case = C.make_solid_pbr_mat("PelicanCaseOlive", (0.17, 0.20, 0.15, 1.0), roughness=0.50, metallic=0.12)
    mat_sign_plate = C.make_solid_pbr_mat("IndustrialPlateDark", (0.07, 0.08, 0.09, 1.0), roughness=0.40, metallic=0.55)
    mat_warn_yellow = C.make_solid_pbr_mat("HazardStripesYellow", (0.94, 0.72, 0.05, 1.0), roughness=0.38, metallic=0.10)
    mat_led_green = C.make_solid_pbr_mat(
        "StatusGreenLED", (0.12, 0.94, 0.36, 1.0), roughness=0.18,
        emission=(0.15, 1.0, 0.38, 1.0), emission_strength=4.5,
    )
    mat_led_amber = C.make_solid_pbr_mat(
        "StatusAmberLED", (1.0, 0.64, 0.08, 1.0), roughness=0.18,
        emission=(1.0, 0.62, 0.06, 1.0), emission_strength=4.2,
    )
    mat_strobe_red = C.make_solid_pbr_mat(
        "VaultEmergencyRedLens", (0.94, 0.08, 0.05, 1.0), roughness=0.16,
        emission=(1.0, 0.08, 0.04, 1.0), emission_strength=5.5,
    )
    mat_white_led = C.make_solid_pbr_mat(
        "VaultWhiteStripLED", (0.95, 0.97, 1.0, 1.0), roughness=0.18,
        emission=(0.95, 0.98, 1.0, 1.0), emission_strength=3.2,
    )

    # -------------------------------------------------------------------------
    # 1. Walkable 60kVA Acoustically Louvered Brick Generator House (Z=0..3.2)
    # -------------------------------------------------------------------------
    C.add_box("GensetHouse_Floor", (0.0, 0.0, -0.10), (6.8, 5.2, 0.20), mat_floor, uv_scale=0.4, parent=root)
    C.add_box("GensetHouse_ApproachApron", (0.0, -3.7, -0.09), (7.6, 2.4, 0.16), mat_apron, uv_scale=0.35, parent=root)
    # Concrete base plinth skirt around brick exterior
    C.add_box("GensetHouse_PlinthW", (-3.22, 0.0, 0.22), (0.34, 4.95, 0.44), mat_kerb, bevel=0.015, parent=root)
    C.add_box("GensetHouse_PlinthE", (3.22, 0.0, 0.22), (0.34, 4.95, 0.44), mat_kerb, bevel=0.015, parent=root)

    # South front wall with open 1.8m doorway at X in [-0.9, 0.9]
    C.add_box("GensetHouse_SouthW", (-2.05, -2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, uv_scale=0.5, parent=root)
    C.add_box("GensetHouse_SouthE", (2.05, -2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, uv_scale=0.5, parent=root)
    C.add_box("GensetHouse_SouthLintel", (0.0, -2.4, 2.75), (2.05, 0.34, 0.70), mat_concrete, bevel=0.02, uv_scale=0.45, parent=root)
    # Heavy steel doorframe jambs + threshold kickplate
    for dx in (-0.91, 0.91):
        C.add_box(f"GensetDoorJamb_{dx:.1f}", (dx, -2.40, 1.20), (0.09, 0.34, 2.40), mat_genset_grey, parent=root)
    C.add_box("GensetDoorThreshold", (0.0, -2.40, 0.02), (1.82, 0.34, 0.04), mat_vault_steel, parent=root)
    # Swung-open louvered steel security door on west jamb with crash bar & hinge barrels
    door_rot = (0.0, 0.0, math.radians(-35.0))
    C.add_box("GensetHouse_OpenDoor", (-1.55, -2.85, 1.20), (0.08, 1.15, 2.34), mat_genset_grey, rot=door_rot, bevel=0.01, parent=root)
    C.add_box("GensetHouse_DoorVent", (-1.52, -2.85, 0.65), (0.10, 0.72, 0.46), mat_vault_steel, rot=door_rot, parent=root)
    C.add_box("GensetHouse_DoorHandle", (-1.82, -3.22, 1.06), (0.14, 0.18, 0.05), mat_chrome, rot=door_rot, parent=root)

    # North wall with doorway opening to subterranean stairwell (X in [-0.9, 0.9])
    C.add_box("GensetHouse_NorthW", (-2.05, 2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, uv_scale=0.5, parent=root)
    C.add_box("GensetHouse_NorthE", (2.05, 2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, uv_scale=0.5, parent=root)
    C.add_box("GensetHouse_NorthLintel", (0.0, 2.4, 2.75), (2.05, 0.34, 0.70), mat_concrete, bevel=0.02, uv_scale=0.45, parent=root)

    # East & West brick walls with framed recessed acoustic steel intake/exhaust louver banks
    for sx, side in [(-3.2, "West"), (3.2, "East")]:
        C.add_box(f"GensetHouse_{side}Low", (sx, 0.0, 0.55), (0.28, 4.8, 1.10), mat_brick, uv_scale=0.5, parent=root)
        C.add_box(f"GensetHouse_{side}High", (sx, 0.0, 2.65), (0.28, 4.8, 0.90), mat_brick, uv_scale=0.5, parent=root)
        C.add_box(f"GensetHouse_{side}PierS", (sx, -1.85, 1.65), (0.28, 1.1, 1.10), mat_brick, uv_scale=0.5, parent=root)
        C.add_box(f"GensetHouse_{side}PierN", (sx, 1.85, 1.65), (0.28, 1.1, 1.10), mat_brick, uv_scale=0.5, parent=root)
        C.add_box(f"AcousticFrame_{side}_T", (sx, 0.0, 2.22), (0.34, 2.72, 0.08), mat_genset_grey, parent=root)
        C.add_box(f"AcousticFrame_{side}_B", (sx, 0.0, 1.10), (0.34, 2.72, 0.08), mat_kerb, bevel=0.015, parent=root)
        for li in range(8):
            lz = 1.20 + li * 0.135
            C.add_box(
                f"AcousticLouver_{side}_{li}", (sx, 0.0, lz), (0.24, 2.55, 0.032),
                mat_genset_grey, rot=(0, math.radians(28 if sx > 0 else -28), 0), parent=root,
            )

    # Reinforced concrete roof slab w/ weathered corrugated metal acoustic cap, drip fascia, downpipe & 3D sign!
    C.add_box("GensetHouse_Roof", (0.0, 0.0, 3.22), (7.1, 5.5, 0.24), mat_concrete, bevel=0.025, uv_scale=0.4, parent=root)
    C.add_box("GensetHouse_CorrugatedCap", (0.0, 0.0, 3.38), (6.85, 5.25, 0.08), mat_corrugated_roof, uv_scale=0.45, parent=root)
    C.add_box("GensetHouse_RoofFascia", (0.0, 0.0, 3.28), (7.18, 5.58, 0.14), mat_genset_grey, bevel=0.012, parent=root)
    C.add_cylinder("GensetHouse_Downpipe", (-3.38, -2.52, 1.60), 0.045, 3.15, mat_genset_grey, segments=8, parent=root)
    # Exterior bulkhead work light over South doorway
    C.add_box("GensetHouse_EntryLightBox", (0.0, -2.58, 2.58), (0.34, 0.12, 0.16), mat_genset_grey, bevel=0.015, parent=root)
    C.add_box("GensetHouse_EntryLightLens", (0.0, -2.64, 2.58), (0.28, 0.04, 0.10), mat_white_led, parent=root)

    # True 3D Extruded DejaVuSans-Bold Industrial Spec Plate on South Wall!
    C.add_box("GensetSpecPlate_Back", (1.85, -2.56, 1.82), (1.16, 0.035, 0.64), mat_sign_plate, bevel=0.008, parent=root)
    C.add_box("GensetSpecPlate_TrimT", (1.85, -2.575, 2.11), (1.14, 0.015, 0.04), mat_warn_yellow, parent=root)
    C.add_box("GensetSpecPlate_TrimB", (1.85, -2.575, 1.53), (1.14, 0.015, 0.04), mat_warn_yellow, parent=root)
    C.add_3d_text("GensetSpec_L1", "60 kVA DIESEL", (1.85, -2.59, 1.94), mat_warn_yellow, size=0.115, extrude=0.006, font_path=C.FONT_SANS_BOLD, resolution=2, bevel=0.0, parent=root)
    C.add_3d_text("GensetSpec_L2", "ATS BACKUP GENSET", (1.85, -2.59, 1.78), mat_chrome, size=0.072, extrude=0.005, font_path=C.FONT_SANS_BOLD, resolution=2, bevel=0.0, parent=root)
    C.add_3d_text("GensetSpec_L3", "FUEL VALVE - WEST", (1.85, -2.59, 1.64), mat_warn_yellow, size=0.068, extrude=0.005, font_path=C.FONT_SANS_BOLD, resolution=2, bevel=0.0, parent=root)

    # -------------------------------------------------------------------------
    # 2. Detailed 60kVA Acoustic-Canopy Diesel Genset + Exhaust Stack + Control Panel
    #    Positioned on east side (X=+1.48, Y=+0.15) leaving clear central walkway X in [-1.1, +0.4]
    # -------------------------------------------------------------------------
    gx, gy = 1.48, 0.15
    # Heavy welded base skid frame with forklift pockets & anti-vibration rubber mounts
    C.add_box("Genset_ConcretePad", (gx, gy, 0.04), (1.58, 3.05, 0.08), mat_kerb, bevel=0.015, parent=root)
    C.add_box("Genset_SkidBase", (gx, gy, 0.20), (1.36, 2.86, 0.26), mat_genset_grey, bevel=0.02, parent=root)
    for py_f in (-0.82, 0.82):
        C.add_box(f"Genset_ForkPocket_{py_f:.1f}", (gx - 0.69, gy + py_f, 0.18), (0.04, 0.28, 0.12), mat_rubber, parent=root)
    # Acoustic powder-coated yellow steel canopy with chamfered rain-shedding roof & lifting eye-lugs
    C.add_box("Genset_CanopyMain", (gx, gy, 1.08), (1.24, 2.66, 1.48), mat_genset_yellow, bevel=0.04, uv_scale=0.55, parent=root)
    C.add_box("Genset_CanopyRoofCap", (gx, gy, 1.85), (1.28, 2.70, 0.08), mat_genset_grey, bevel=0.02, parent=root)
    for ey in (-0.75, 0.75):
        C.add_box(f"Genset_LiftLug_{ey:.1f}", (gx, gy + ey, 1.98), (0.14, 0.06, 0.18), mat_vault_steel, bevel=0.01, parent=root)
    # Dual recessed acoustic service doors with rubber gaskets, chrome T-latches & stainless hinges on West face!
    for dy in (-0.68, 0.68):
        C.add_box(f"Genset_DoorGasket_{dy:.1f}", (gx - 0.625, gy + dy, 1.04), (0.03, 1.12, 1.20), mat_rubber, parent=root)
        C.add_box(f"Genset_DoorPanel_{dy:.1f}", (gx - 0.64, gy + dy, 1.04), (0.035, 1.04, 1.12), mat_genset_yellow, bevel=0.01, parent=root)
        C.add_box(f"Genset_DoorVent_{dy:.1f}", (gx - 0.655, gy + dy, 0.82), (0.025, 0.72, 0.36), mat_genset_grey, parent=root)
        C.add_box(f"Genset_Latch_{dy:.1f}", (gx - 0.67, gy + dy - 0.36, 1.08), (0.04, 0.11, 0.06), mat_chrome, parent=root)
        for hz in (0.72, 1.36):
            C.add_box(f"Genset_Hinge_{dy:.1f}_{hz:.1f}", (gx - 0.66, gy + dy + 0.50, hz), (0.035, 0.05, 0.08), mat_chrome, parent=root)
    # 3D "60 kVA" stencil badge on West acoustic canopy flank
    C.add_3d_text(
        "GensetCanopyBadge", "60 kVA", (gx - 0.665, gy, 1.66), mat_sign_plate,
        size=0.17, extrude=0.008, font_path=C.FONT_SANS_BOLD,
        rot=(math.radians(90.0), 0.0, math.radians(-90.0)), resolution=2, bevel=0.0, parent=root,
    )

    # Radiator exhaust louver grille at North end & recessed DeepSea-style ATS Digital Control Panel at South end!
    C.add_box("Genset_RadiatorFrame", (gx, gy + 1.34, 1.12), (0.98, 0.07, 1.08), mat_genset_grey, bevel=0.012, parent=root)
    for ri in range(6):
        C.add_box(f"Genset_RadSlit_{ri}", (gx, gy + 1.38, 0.72 + ri * 0.15), (0.86, 0.04, 0.035), mat_vault_steel, rot=(math.radians(24), 0, 0), parent=root)
    C.add_box("Genset_ControlBezel", (gx, gy - 1.34, 1.26), (0.68, 0.10, 0.58), mat_genset_grey, bevel=0.015, parent=root)
    C.add_box("Genset_ControlWindow", (gx, gy - 1.40, 1.32), (0.44, 0.02, 0.28), mat_glass, parent=root)
    C.add_box("Genset_StatusDisplay", (gx, gy - 1.385, 1.32), (0.36, 0.02, 0.20), mat_led_green, parent=root)
    # Red emergency E-Stop mushroom button + rotary key switch + amber warning LED
    C.add_box("Genset_EStopCollar", (gx + 0.22, gy - 1.40, 1.08), (0.11, 0.03, 0.11), mat_warn_yellow, parent=root)
    C.add_cylinder("Genset_EStopBtn", (gx + 0.22, gy - 1.43, 1.08), 0.038, 0.05, mat_valve_red, rot=(math.radians(90), 0, 0), segments=10, parent=root)
    C.add_cylinder("Genset_AlertLED", (gx - 0.18, gy - 1.40, 1.08), 0.022, 0.03, mat_led_amber, rot=(math.radians(90), 0, 0), segments=8, parent=root)

    # Flanged acoustic exhaust manifold -> heat-shielded silencer drum -> roof thimble -> tall exhaust stack w/ hinged rain cap!
    C.add_cylinder("Genset_ExhaustRiser", (gx, gy - 0.05, 1.98), 0.085, 0.32, mat_exhaust, segments=10, parent=root)
    C.add_cylinder("Genset_SilencerDrum", (gx, gy + 0.55, 2.12), 0.22, 1.22, mat_exhaust, rot=(math.radians(90), 0, 0), segments=14, parent=root)
    for fl_y in (gy - 0.02, gy + 1.12):
        C.add_cylinder(f"Genset_SilencerBand_{fl_y:.1f}", (gx, fl_y, 2.12), 0.235, 0.06, mat_genset_grey, rot=(math.radians(90), 0, 0), segments=14, parent=root)
    C.add_cylinder("Genset_RoofThimble", (gx, gy + 1.05, 3.22), 0.16, 0.34, mat_genset_grey, segments=12, parent=root)
    C.add_cylinder("Genset_ExhaustStack", (gx, gy + 1.05, 3.05), 0.085, 2.15, mat_exhaust, segments=12, parent=root)
    C.add_cylinder("Genset_RainFlap", (gx, gy + 1.05, 4.16), 0.115, 0.03, mat_chrome, rot=(math.radians(18), 0, 0), segments=12, parent=root)

    # Sabotagable Auxiliary Diesel Fuel Day-Tank, Spill Bund Tray, Sight-Glass & Spoked Red Gate Valve (X=-2.25, Y=0.35)
    fx, fy = -2.25, 0.35
    C.add_box("FuelTank_BundTray", (fx, fy, 0.09), (1.16, 1.72, 0.18), mat_vault_steel, bevel=0.015, parent=root)
    C.add_box("FuelTank_Stand", (fx, fy, 0.42), (0.92, 1.48, 0.62), mat_genset_grey, parent=root)
    C.add_cylinder("FuelDayTank_Drum", (fx, fy, 1.15), 0.44, 1.44, mat_genset_grey, rot=(math.radians(90), 0, 0), segments=16, parent=root)
    for band_y in (fy - 0.45, fy + 0.45):
        C.add_cylinder(f"FuelTank_Strap_{band_y:.1f}", (fx, band_y, 1.15), 0.455, 0.055, mat_vault_steel, rot=(math.radians(90), 0, 0), segments=16, parent=root)
    C.add_box("FuelTank_FillerCap", (fx, fy - 0.35, 1.65), (0.16, 0.16, 0.14), mat_valve_red, bevel=0.015, parent=root)
    # Sight-glass diesel level gauge & brass pressure dial on south tank head
    C.add_cylinder("FuelTank_SightGlass", (fx + 0.18, fy - 0.76, 1.15), 0.022, 0.64, mat_glass, segments=8, parent=root)
    C.add_cylinder("FuelTank_GaugeDial", (fx - 0.12, fy - 0.76, 1.28), 0.065, 0.04, mat_copper, rot=(math.radians(90), 0, 0), segments=12, parent=root)
    # Fuel feed pipe + inline sediment filter + prominent SPOKED RED SABOTAGE VALVE WHEEL!
    C.add_tube_between("FuelFeedPipe", (fx + 0.44, fy - 0.55, 0.85), (gx - 0.62, gy - 0.55, 0.60), 0.032, mat_exhaust, segments=8, parent=root)
    C.add_cylinder("FuelInlineFilter", (fx + 0.88, fy - 0.55, 0.78), 0.068, 0.24, mat_copper, segments=10, parent=root)
    vx, vy, vz = fx + 0.56, fy - 0.55, 1.08
    C.add_cylinder("SabotageValveBody", (vx, vy, 0.86), 0.065, 0.14, mat_copper, segments=10, parent=root)
    C.add_cylinder("SabotageValveStem", (vx, vy, 0.96), 0.028, 0.22, mat_chrome, segments=8, parent=root)
    C.add_cylinder("SabotageValveRim", (vx, vy, vz), 0.17, 0.038, mat_valve_red, segments=14, parent=root)
    for sp_a in (0.0, math.pi * 0.5):
        C.add_box(f"SabotageValveSpoke_{sp_a:.1f}", (vx, vy, vz), (0.31, 0.028, 0.028), mat_valve_red, rot=(0, 0, sp_a), parent=root)

    # Wall-mounted ATS Automatic Transfer Switch Cabinet + Conduits + Hazard Plaque
    C.add_box("ATS_SwitchBox", (-2.94, -1.45, 1.56), (0.26, 0.82, 0.98), mat_vault_steel, bevel=0.02, parent=root)
    C.add_box("ATS_BreakerLever", (-2.80, -1.25, 1.48), (0.08, 0.06, 0.22), mat_valve_red, parent=root)
    C.add_box("ATS_StatusLED", (-2.80, -1.55, 1.82), (0.03, 0.16, 0.08), mat_led_green, parent=root)
    for cy_c in (-1.65, -1.25):
        C.add_cylinder(f"ATS_Conduit_{cy_c:.1f}", (-2.96, cy_c, 2.55), 0.026, 1.15, mat_genset_grey, segments=8, parent=root)
    # Interior ceiling fluorescent work light fixture
    C.add_box("GensetHouse_CeilLight", (-0.2, 0.0, 3.04), (1.45, 0.22, 0.08), mat_white_led, parent=root)

    # -------------------------------------------------------------------------
    # 3. Walkable Reinforced Concrete Stairwell (Y=2.55 -> Y=6.15, Z=0 -> Z=-3.6)
    # -------------------------------------------------------------------------
    n_steps = 16
    stair_y0, stair_y1 = 2.55, 6.15
    step_dy = (stair_y1 - stair_y0) / n_steps
    step_dz = 3.6 / n_steps
    bm_nosings = bmesh.new()
    for i in range(n_steps):
        sy = stair_y0 + (i + 0.5) * step_dy
        sz = -(i + 1) * step_dz
        C.add_box(f"VaultStair_{i}", (0.0, sy, sz - 0.09), (1.85, step_dy + 0.04, 0.18), mat_concrete, uv_scale=0.5, parent=root)
        # Yellow safety anti-slip steel nosing strip along front lip of each step!
        m_n = Matrix.Translation((0.0, sy - step_dy * 0.44, sz + 0.004)) @ Matrix.Diagonal((1.78, 0.042, 0.012, 1.0))
        bmesh.ops.create_cube(bm_nosings, size=1.0, matrix=m_n)
    C._apply_box_uvs(bm_nosings, 1.0)
    m_nos = bpy.data.meshes.new("VaultStairNosings")
    bm_nosings.to_mesh(m_nos)
    bm_nosings.free()
    o_nos = bpy.data.objects.new("VaultStairNosings", m_nos)
    bpy.context.collection.objects.link(o_nos)
    o_nos.data.materials.append(mat_warn_yellow)
    o_nos.parent = root

    # Stairwell concrete side walls, sloped ceiling, bulkhead emergency lights & tubular chrome handrails
    C.add_box("StairWall_W", (-1.02, 4.35, -1.1), (0.24, 4.0, 4.8), mat_concrete, uv_scale=0.42, parent=root)
    C.add_box("StairWall_E", (1.02, 4.35, -1.1), (0.24, 4.0, 4.8), mat_concrete, uv_scale=0.42, parent=root)
    C.add_box("StairCeiling", (0.0, 4.35, 1.45), (2.28, 4.0, 0.25), mat_concrete, rot=(math.radians(-38), 0, 0), uv_scale=0.42, parent=root)
    C.add_tube_between("StairHandrail_W", (-0.84, 2.55, 0.95), (-0.84, 6.15, -2.65), 0.028, mat_chrome, segments=8, parent=root)
    C.add_tube_between("StairHandrail_E", (0.84, 2.55, 0.95), (0.84, 6.15, -2.65), 0.028, mat_chrome, segments=8, parent=root)
    for bi_y, bi_z in [(3.4, 0.35), (5.2, -1.45)]:
        C.add_box(f"StairBulkheadLight_{bi_y:.0f}", (-0.88, bi_y, bi_z + 0.95), (0.08, 0.28, 0.14), mat_white_led, parent=root)

    # -------------------------------------------------------------------------
    # 4. Walkable Subterranean Reinforced Steel Vault (X in [-4.2, 4.2], Y in [6.15, 12.6], Z in [-3.6, -0.5])
    # -------------------------------------------------------------------------
    vz0 = -3.60
    vh = 3.10
    vmid_z = vz0 + vh * 0.5
    C.add_box("Vault_Floor", (0.0, 9.35, vz0 - 0.14), (8.8, 6.8, 0.28), mat_floor, uv_scale=0.42, parent=root)
    C.add_box("Vault_Ceiling", (0.0, 9.35, vz0 + vh + 0.14), (8.8, 6.8, 0.28), mat_concrete, uv_scale=0.42, parent=root)
    # South bulkhead wall with heavy steel vault door frame (open 1.7m clearance at X in [-0.85, 0.85])
    C.add_box("Vault_WallSouthW", (-2.60, 6.20, vmid_z), (3.5, 0.42, vh), mat_concrete, uv_scale=0.42, parent=root)
    C.add_box("Vault_WallSouthE", (2.60, 6.20, vmid_z), (3.5, 0.42, vh), mat_concrete, uv_scale=0.42, parent=root)
    C.add_box("Vault_WallSouthLintel", (0.0, 6.20, vz0 + vh - 0.35), (1.75, 0.46, 0.70), mat_vault_steel, bevel=0.02, parent=root)
    C.add_3d_text("VaultHeaderTxt", "VAULT SEC-08", (0.0, 5.95, vz0 + vh - 0.35), mat_chrome, size=0.14, extrude=0.008, font_path=C.FONT_SANS_BOLD, resolution=2, bevel=0.0, parent=root)

    # North, West, East reinforced concrete walls + armored steel blast ribs
    C.add_box("Vault_WallNorth", (0.0, 12.60, vmid_z), (8.6, 0.42, vh), mat_concrete, uv_scale=0.42, parent=root)
    C.add_box("Vault_WallWest", (-4.20, 9.40, vmid_z), (0.42, 6.6, vh), mat_concrete, uv_scale=0.42, parent=root)
    C.add_box("Vault_WallEast", (4.20, 9.40, vmid_z), (0.42, 6.6, vh), mat_concrete, uv_scale=0.42, parent=root)
    for ry in (7.2, 9.2, 11.2):
        C.add_box(f"VaultRib_W_{ry:.0f}", (-3.92, ry, vmid_z), (0.16, 0.24, vh), mat_vault_steel, bevel=0.015, parent=root)
        C.add_box(f"VaultRib_E_{ry:.0f}", (3.92, ry, vmid_z), (0.16, 0.24, vh), mat_vault_steel, bevel=0.015, parent=root)
        C.add_box(f"VaultRib_Ceil_{ry:.0f}", (0.0, ry, vz0 + vh - 0.10), (8.0, 0.24, 0.20), mat_vault_steel, bevel=0.015, parent=root)

    # Heavy Bank-Grade Open Steel Vault Door (swung open inward-east so center corridor is 100% walkable!)
    C.add_box("VaultJamb_W", (-0.92, 6.20, vz0 + 1.22), (0.18, 0.54, 2.44), mat_vault_steel, bevel=0.015, parent=root)
    C.add_box("VaultJamb_E", (0.92, 6.20, vz0 + 1.22), (0.18, 0.54, 2.44), mat_vault_steel, bevel=0.015, parent=root)
    # Heavy barrel hinges on East jamb
    for hz in (vz0 + 0.55, vz0 + 1.92):
        C.add_cylinder(f"VaultDoor_Hinge_{hz:.1f}", (0.98, 6.44, hz), 0.068, 0.26, mat_chrome, segments=12, parent=root)

    door_cx, door_cy = 1.22, 7.22
    door_rot = (0.0, 0.0, math.radians(-78.0))
    C.add_box("VaultDoor_ArmoredSlab", (door_cx, door_cy, vz0 + 1.20), (1.62, 0.34, 2.32), mat_vault_steel, rot=door_rot, bevel=0.03, parent=root)
    C.add_box("VaultDoor_InnerTrim", (door_cx - 0.16, door_cy + 0.04, vz0 + 1.20), (1.36, 0.04, 2.02), mat_chrome, rot=door_rot, parent=root)
    for bi in range(5):
        bz = vz0 + 0.42 + bi * 0.39
        C.add_cylinder(f"VaultDoor_Bolt_{bi}", (door_cx + 0.18, door_cy + 0.84, bz), 0.042, 0.24, mat_chrome, rot=(math.radians(90), 0, math.radians(-12)), segments=10, parent=root)
    # 4-spoke stainless vault locking wheel
    C.add_cylinder("VaultDoor_WheelHub", (door_cx - 0.22, door_cy + 0.06, vz0 + 1.24), 0.075, 0.14, mat_chrome, rot=(0, math.radians(90), math.radians(-78)), segments=10, parent=root)
    C.add_cylinder("VaultDoor_WheelRim", (door_cx - 0.28, door_cy + 0.08, vz0 + 1.24), 0.28, 0.04, mat_chrome, rot=(0, math.radians(90), math.radians(-78)), segments=14, parent=root)

    # Biometric Security Keypad mounted outside West Jamb (Y=5.96, X=-1.35) with 3D tactile keys & glowing readout!
    kx, ky, kz = -1.35, 5.96, vz0 + 1.42
    C.add_box("Vault_KeypadBody", (kx, ky, kz), (0.26, 0.10, 0.38), mat_genset_grey, bevel=0.015, parent=root)
    C.add_box("Vault_KeypadScreen", (kx, ky - 0.055, kz + 0.11), (0.18, 0.015, 0.08), mat_led_green, parent=root)
    bm_keys = bmesh.new()
    for kr in range(4):
        for kc in range(3):
            mk = Matrix.Translation((kx - 0.055 + kc * 0.055, ky - 0.056, kz + 0.02 - kr * 0.048)) @ Matrix.Diagonal((0.036, 0.018, 0.032, 1.0))
            bmesh.ops.create_cube(bm_keys, size=1.0, matrix=mk)
    C._apply_box_uvs(bm_keys, 2.0)
    m_keys = bpy.data.meshes.new("Vault_KeypadButtons")
    bm_keys.to_mesh(m_keys)
    bm_keys.free()
    o_keys = bpy.data.objects.new("Vault_KeypadButtons", m_keys)
    bpy.context.collection.objects.link(o_keys)
    o_keys.data.materials.append(mat_chrome)
    o_keys.parent = root

    # Bullion, Ledger & Pelican-Case Shelving Racks
    def build_bullion_rack(rname: str, cx: float, cy: float, yaw: float, gold_bars: bool = True) -> None:
        rack_root = bpy.data.objects.new(rname, None)
        bpy.context.collection.objects.link(rack_root)
        rack_root.location = (cx, cy, vz0)
        rack_root.rotation_euler = (0.0, 0.0, yaw)
        rack_root.parent = root
        for ux in (-1.15, 1.15):
            for uy in (-0.36, 0.36):
                C.add_box(f"{rname}_Post_{ux:.1f}_{uy:.1f}", (ux, uy, 1.12), (0.06, 0.06, 2.24), mat_vault_steel, parent=rack_root)
        for si, sz in enumerate([0.32, 0.92, 1.52, 2.12]):
            C.add_box(f"{rname}_Shelf_{si}", (0.0, 0.0, sz), (2.36, 0.78, 0.045), mat_vault_steel, parent=rack_root)
            if gold_bars and si in (0, 1):
                for bi in range(6):
                    bx = -0.92 + bi * 0.36
                    C.add_box(f"{rname}_Gold_{si}_{bi}", (bx, 0.0, sz + 0.08), (0.24, 0.14, 0.10), mat_gold, bevel=0.015, parent=rack_root)
            elif si == 2:
                for li in range(8):
                    lx = -0.96 + li * 0.26
                    C.add_box(f"{rname}_Ledger_{li}", (lx, 0.0, sz + 0.18), (0.14, 0.34, 0.32), mat_ledger, bevel=0.008, parent=rack_root)
            elif si == 3:
                for ci in range(3):
                    C.add_box(f"{rname}_Case_{ci}", (-0.75 + ci * 0.75, 0.0, sz + 0.16), (0.58, 0.44, 0.26), mat_case, bevel=0.02, parent=rack_root)

    build_bullion_rack("VaultRack_West", -3.35, 9.65, math.radians(90.0), gold_bars=True)
    build_bullion_rack("VaultRack_NorthW", -1.45, 11.85, 0.0, gold_bars=True)
    build_bullion_rack("VaultRack_NorthE", 1.55, 11.85, 0.0, gold_bars=True)
    build_bullion_rack("VaultRack_East", 3.35, 10.15, math.radians(-90.0), gold_bars=False)

    # Central Stainless Bullion Inspection Table (at X=-0.4, Y=9.5, plenty of walking room!)
    C.add_box("VaultTable_Top", (-0.4, 9.5, vz0 + 0.88), (1.85, 0.95, 0.07), mat_chrome, bevel=0.015, parent=root)
    for tx in (-1.22, 0.42):
        for ty in (9.10, 9.90):
            C.add_box(f"VaultTable_Leg_{tx:.1f}_{ty:.1f}", (tx, ty, vz0 + 0.44), (0.06, 0.06, 0.88), mat_vault_steel, parent=root)
    for gi in range(3):
        C.add_box(f"TableGold_{gi}", (-0.85 + gi * 0.28, 9.45, vz0 + 0.96), (0.22, 0.12, 0.09), mat_gold, bevel=0.012, parent=root)
    C.add_box("TableSyndicateLedger", (0.12, 9.55, vz0 + 0.94), (0.42, 0.30, 0.05), mat_ledger, bevel=0.008, parent=root)

    # Overhead White LED Strip Bars & Dual Caged Red Emergency Strobe Beacons on Vault Ceiling
    for ly in (8.0, 10.8):
        C.add_box(f"VaultLED_Housing_{ly:.0f}", (0.0, ly, vz0 + vh - 0.07), (3.52, 0.22, 0.06), mat_genset_grey, parent=root)
        C.add_box(f"VaultLED_Bar_{ly:.0f}", (0.0, ly, vz0 + vh - 0.12), (3.4, 0.16, 0.06), mat_white_led, parent=root)
    for sx in (-2.4, 2.4):
        C.add_cylinder(f"VaultRedStrobeBase_{sx:.0f}", (sx, 9.4, vz0 + vh - 0.08), 0.14, 0.10, mat_genset_grey, segments=12, parent=root)
        C.add_cylinder(f"VaultRedStrobeLens_{sx:.0f}", (sx, 9.4, vz0 + vh - 0.22), 0.10, 0.18, mat_strobe_red, segments=12, parent=root)
        # Protective steel cage ring around emergency strobe
        C.add_cylinder(f"VaultRedStrobeCage_{sx:.0f}", (sx, 9.4, vz0 + vh - 0.24), 0.135, 0.03, mat_chrome, segments=12, parent=root)


def main() -> None:
    args = parse_args()
    build_genset_and_vault()
    C.export_glb(args.out)


if __name__ == "__main__":
    main()
