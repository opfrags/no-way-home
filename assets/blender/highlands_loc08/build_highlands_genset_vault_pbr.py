"""LOC-08 Builder 2: 60kVA Generator House & Walkable Subterranean Vault.
Exports: assets/models/highlands_loc08/highlands_genset_and_vault.glb (<= 2.5 MB)
Walkable interior layout (Blender Z-up):
  - 60kVA Brick Generator House: X in [-3.2, 3.2], Y in [-2.4, 2.4], Z in [0, 3.2]
    Open doorway on South wall (Y = -2.4, X in [-0.9, 0.9], height 2.35m)
    Yellow/grey 60kVA diesel genset centered at (0.6, 0.4, 0)
    Sabotagable diesel fuel day-tank & red valve at (-2.2, 0.6, 0)
  - Walkable Concrete Stairwell descending East-North from Y=+2.4 down to Z=-3.6m
  - Walkable Subterranean Vault: X in [-4.2, 4.2], Y in [5.4, 12.2], Z in [-3.6, -0.5]
    Open reinforced steel vault door at Y=5.4 (clear 1.6m walk-through!), bullion/ledger racks, keypad, red emergency strobes.
"""
import argparse
import math
import os
import sys
import bpy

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

    mat_brick = C.make_repo_pbr_mat(
        "GensetHouseBrick", "facades/brick_terracotta", uv_scale=(1.5, 1.5, 1.0),
        roughness_mult=1.0, normal_strength=0.82, tex_size=384,
    )
    mat_concrete = C.make_repo_pbr_mat(
        "VaultReinforcedConcrete", "facades/modern_concrete", uv_scale=(1.4, 1.4, 1.0),
        tint=(0.56, 0.58, 0.60, 1.0), tint_fac=0.35, roughness_mult=1.1, normal_strength=0.72, tex_size=384,
    )
    mat_floor = C.make_repo_pbr_mat(
        "VaultFloorSlab", "facades/roof_concrete", uv_scale=(2.0, 2.0, 1.0),
        tint=(0.42, 0.44, 0.46, 1.0), tint_fac=0.4, roughness_mult=0.95, normal_strength=0.55, tex_size=384, use_rough_map=False,
    )
    mat_genset_yellow = C.make_solid_pbr_mat("GensetCanopyYellow", (0.86, 0.62, 0.07, 1.0), roughness=0.34, metallic=0.35, coat_weight=0.35)
    mat_genset_grey = C.make_solid_pbr_mat("GensetChassisGrey", (0.16, 0.18, 0.20, 1.0), roughness=0.45, metallic=0.78)
    mat_exhaust = C.make_solid_pbr_mat("ExhaustHeatSteel", (0.28, 0.25, 0.22, 1.0), roughness=0.52, metallic=0.86)
    mat_valve_red = C.make_solid_pbr_mat("SabotageValveRed", (0.82, 0.08, 0.06, 1.0), roughness=0.30, metallic=0.45)
    mat_vault_steel = C.make_solid_pbr_mat("VaultArmoredSteel", (0.26, 0.29, 0.33, 1.0), roughness=0.34, metallic=0.90)
    mat_chrome = C.make_solid_pbr_mat("VaultChromeBolts", (0.82, 0.85, 0.88, 1.0), roughness=0.14, metallic=0.98)
    mat_gold = C.make_solid_pbr_mat("BullionGoldIngot", (0.94, 0.72, 0.18, 1.0), roughness=0.18, metallic=0.98)
    mat_ledger = C.make_solid_pbr_mat("LedgerBinderNavy", (0.09, 0.16, 0.30, 1.0), roughness=0.68, metallic=0.05)
    mat_case = C.make_solid_pbr_mat("PelicanCaseOlive", (0.18, 0.21, 0.16, 1.0), roughness=0.52, metallic=0.15)
    mat_led_green = C.make_solid_pbr_mat(
        "StatusGreenLED", (0.12, 0.92, 0.35, 1.0), roughness=0.2,
        emission=(0.15, 1.0, 0.38, 1.0), emission_strength=3.5,
    )
    mat_strobe_red = C.make_solid_pbr_mat(
        "VaultEmergencyRedLens", (0.92, 0.08, 0.06, 1.0), roughness=0.18,
        emission=(1.0, 0.08, 0.05, 1.0), emission_strength=4.0,
    )
    mat_white_led = C.make_solid_pbr_mat(
        "VaultWhiteStripLED", (0.95, 0.97, 1.0, 1.0), roughness=0.2,
        emission=(0.95, 0.98, 1.0, 1.0), emission_strength=2.5,
    )
    mat_sign_gen = C.make_signage_mat(
        "GensetSpecPlate",
        ["60 KVA DIESEL", "ATS BACKUP GENSET", "FUEL VALVE - WEST"],
        bg_rgb=(0.10, 0.11, 0.12),
        fg_rgb=(0.96, 0.80, 0.18),
        border_rgb=(0.86, 0.62, 0.07),
        w=256, h=192,
    )
    mat_keypad = C.make_signage_mat(
        "VaultKeypadFace",
        ["VAULT SEC-08", "1 2 3", "4 5 6", "7 8 9"],
        bg_rgb=(0.06, 0.08, 0.10),
        fg_rgb=(0.25, 0.95, 0.65),
        border_rgb=(0.45, 0.50, 0.56),
        emission_strength=1.2,
        w=192, h=256,
    )

    # -------------------------------------------------------------------------
    # 1. Walkable 60kVA Acoustically Louvered Brick Generator House (Z=0..3.2)
    # -------------------------------------------------------------------------
    C.add_box("GensetHouse_Floor", (0.0, 0.0, -0.10), (6.8, 5.2, 0.20), mat_floor, parent=root)
    # South front wall with open 1.8m doorway at X in [-0.9, 0.9]
    C.add_box("GensetHouse_SouthW", (-2.05, -2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, parent=root)
    C.add_box("GensetHouse_SouthE", (2.05, -2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, parent=root)
    C.add_box("GensetHouse_SouthLintel", (0.0, -2.4, 2.75), (1.8, 0.30, 0.70), mat_concrete, bevel=0.015, parent=root)
    # Swung-open louvered steel entry door on west jamb
    C.add_box("GensetHouse_OpenDoor", (-1.55, -2.85, 1.20), (0.08, 1.15, 2.34), mat_genset_grey, rot=(0, 0, math.radians(-35)), parent=root)
    # North wall with doorway opening to subterranean stairwell (X in [-0.9, 0.9])
    C.add_box("GensetHouse_NorthW", (-2.05, 2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, parent=root)
    C.add_box("GensetHouse_NorthE", (2.05, 2.4, 1.55), (2.3, 0.28, 3.10), mat_brick, bevel=0.015, parent=root)
    C.add_box("GensetHouse_NorthLintel", (0.0, 2.4, 2.75), (1.8, 0.30, 0.70), mat_concrete, bevel=0.015, parent=root)
    # East & West brick walls with recessed acoustic steel louver banks
    for sx, side in [(-3.2, "West"), (3.2, "East")]:
        C.add_box(f"GensetHouse_{side}Low", (sx, 0.0, 0.55), (0.28, 4.8, 1.10), mat_brick, parent=root)
        C.add_box(f"GensetHouse_{side}High", (sx, 0.0, 2.65), (0.28, 4.8, 0.90), mat_brick, parent=root)
        C.add_box(f"GensetHouse_{side}PierS", (sx, -1.85, 1.65), (0.28, 1.1, 1.10), mat_brick, parent=root)
        C.add_box(f"GensetHouse_{side}PierN", (sx, 1.85, 1.65), (0.28, 1.1, 1.10), mat_brick, parent=root)
        # Slanted acoustic intake/exhaust louvers
        for li in range(7):
            lz = 1.20 + li * 0.15
            C.add_box(f"AcousticLouver_{side}_{li}", (sx, 0.0, lz), (0.22, 2.55, 0.035), mat_genset_grey, rot=(0, math.radians(28 if sx > 0 else -28), 0), parent=root)
    # Reinforced roof overhang + fascia
    C.add_box("GensetHouse_Roof", (0.0, 0.0, 3.22), (7.1, 5.5, 0.24), mat_concrete, bevel=0.025, parent=root)
    C.add_box("GensetHouse_SpecSign", (1.65, -2.56, 1.85), (0.85, 0.03, 0.62), mat_sign_gen, fit_uv=True, parent=root)

    # -------------------------------------------------------------------------
    # 2. Detailed 60kVA Yellow/Grey Diesel Genset + Sabotagable Fuel Valve
    # Positioned on east side (X=+1.45, Y=+0.15) leaving clear central walkway X in [-1.1, +0.4]
    # -------------------------------------------------------------------------
    gx, gy = 1.48, 0.15
    C.add_box("Genset_SkidBase", (gx, gy, 0.14), (1.35, 2.85, 0.28), mat_genset_grey, bevel=0.02, parent=root)
    C.add_box("Genset_CanopyMain", (gx, gy, 1.02), (1.24, 2.65, 1.48), mat_genset_yellow, bevel=0.04, parent=root)
    # Recessed dark-grey inspection doors & handles on west-facing canopy side
    for dy in [-0.72, 0.72]:
        C.add_box(f"Genset_Door_{dy:.1f}", (gx - 0.63, gy + dy, 0.98), (0.04, 1.08, 1.16), mat_genset_grey, bevel=0.01, parent=root)
        C.add_box(f"Genset_Latch_{dy:.1f}", (gx - 0.66, gy + dy - 0.35, 1.02), (0.04, 0.12, 0.05), mat_chrome, parent=root)
    # Radiator louver grille at north end & digital ATS control panel at south end
    C.add_box("Genset_RadiatorGrille", (gx, gy + 1.34, 1.08), (0.94, 0.06, 1.05), mat_genset_grey, parent=root)
    C.add_box("Genset_ControlBezel", (gx, gy - 1.34, 1.24), (0.62, 0.08, 0.52), mat_genset_grey, bevel=0.015, parent=root)
    C.add_box("Genset_StatusDisplay", (gx, gy - 1.39, 1.30), (0.34, 0.02, 0.20), mat_led_green, parent=root)
    # Exhaust silencer drum & vertical pipe rising through roof with rain cap
    C.add_cylinder("Genset_SilencerDrum", (gx, gy + 0.55, 2.02), 0.20, 1.15, mat_exhaust, rot=(math.radians(90), 0, 0), segments=12, parent=root)
    C.add_cylinder("Genset_ExhaustStack", (gx, gy + 1.05, 2.95), 0.085, 1.95, mat_exhaust, segments=10, parent=root)
    C.add_cylinder("Genset_RainFlap", (gx, gy + 1.05, 3.96), 0.11, 0.03, mat_chrome, rot=(math.radians(16), 0, 0), segments=10, parent=root)

    # Sabotagable Auxiliary Diesel Fuel Day-Tank & Red Wheel Valve (West Interior Wall: X=-2.25, Y=0.35)
    fx, fy = -2.25, 0.35
    C.add_box("FuelTank_Stand", (fx, fy, 0.35), (0.92, 1.48, 0.70), mat_genset_grey, parent=root)
    C.add_cylinder("FuelDayTank_Drum", (fx, fy, 1.12), 0.44, 1.42, mat_genset_grey, rot=(math.radians(90), 0, 0), segments=14, parent=root)
    C.add_box("FuelTank_FillerCap", (fx, fy - 0.35, 1.62), (0.16, 0.16, 0.14), mat_valve_red, bevel=0.015, parent=root)
    # Fuel line pipe from tank toward genset + prominent RED SABOTAGE VALVE WHEEL
    C.add_tube_between("FuelFeedPipe", (fx + 0.44, fy - 0.55, 0.85), (gx - 0.62, gy - 0.55, 0.60), 0.032, mat_exhaust, segments=8, parent=root)
    C.add_cylinder("SabotageValveStem", (fx + 0.56, fy - 0.55, 0.94), 0.035, 0.22, mat_chrome, segments=8, parent=root)
    C.add_cylinder("SabotageValveWheel", (fx + 0.56, fy - 0.55, 1.08), 0.16, 0.045, mat_valve_red, segments=12, parent=root)
    # Wall-mounted ATS Transfer Switch Box
    C.add_box("ATS_SwitchBox", (-2.96, -1.45, 1.55), (0.24, 0.78, 0.95), mat_vault_steel, bevel=0.02, parent=root)
    C.add_box("ATS_StatusLED", (-2.83, -1.45, 1.80), (0.03, 0.14, 0.08), mat_led_green, parent=root)

    # -------------------------------------------------------------------------
    # 3. Walkable Reinforced Concrete Stairwell (Y=2.4 -> Y=6.0, Z=0 -> Z=-3.6)
    # -------------------------------------------------------------------------
    n_steps = 16
    stair_y0, stair_y1 = 2.55, 6.15
    step_dy = (stair_y1 - stair_y0) / n_steps
    step_dz = 3.6 / n_steps
    for i in range(n_steps):
        sy = stair_y0 + (i + 0.5) * step_dy
        sz = -(i + 1) * step_dz
        C.add_box(f"VaultStair_{i}", (0.0, sy, sz - 0.09), (1.85, step_dy + 0.04, 0.18), mat_concrete, parent=root)
    # Stairwell concrete side walls & sloped ceiling enclosure
    C.add_box("StairWall_W", (-1.02, 4.35, -1.1), (0.24, 4.0, 4.8), mat_concrete, parent=root)
    C.add_box("StairWall_E", (1.02, 4.35, -1.1), (0.24, 4.0, 4.8), mat_concrete, parent=root)
    C.add_box("StairCeiling", (0.0, 4.35, 1.45), (2.28, 4.0, 0.25), mat_concrete, rot=(math.radians(-38), 0, 0), parent=root)
    # Steel handrail descending stairs
    C.add_tube_between("StairHandrail_W", (-0.84, 2.55, 0.95), (-0.84, 6.15, -2.65), 0.028, mat_chrome, segments=8, parent=root)
    C.add_tube_between("StairHandrail_E", (0.84, 2.55, 0.95), (0.84, 6.15, -2.65), 0.028, mat_chrome, segments=8, parent=root)

    # -------------------------------------------------------------------------
    # 4. Walkable Subterranean Reinforced Steel Vault (X in [-4.2, 4.2], Y in [6.15, 12.6], Z in [-3.6, -0.4])
    # -------------------------------------------------------------------------
    vz0 = -3.60
    vh = 3.10
    vmid_z = vz0 + vh * 0.5
    # Floor & Ceiling
    C.add_box("Vault_Floor", (0.0, 9.35, vz0 - 0.14), (8.8, 6.8, 0.28), mat_floor, parent=root)
    C.add_box("Vault_Ceiling", (0.0, 9.35, vz0 + vh + 0.14), (8.8, 6.8, 0.28), mat_concrete, parent=root)
    # South bulkhead wall with heavy steel vault door frame (open 1.7m clearance at X in [-0.85, 0.85])
    C.add_box("Vault_WallSouthW", (-2.60, 6.20, vmid_z), (3.5, 0.42, vh), mat_concrete, parent=root)
    C.add_box("Vault_WallSouthE", (2.60, 6.20, vmid_z), (3.5, 0.42, vh), mat_concrete, parent=root)
    C.add_box("Vault_WallSouthLintel", (0.0, 6.20, vz0 + vh - 0.35), (1.75, 0.44, 0.70), mat_vault_steel, parent=root)
    # North, West, East reinforced concrete walls + armored steel blast ribs
    C.add_box("Vault_WallNorth", (0.0, 12.60, vmid_z), (8.6, 0.42, vh), mat_concrete, parent=root)
    C.add_box("Vault_WallWest", (-4.20, 9.40, vmid_z), (0.42, 6.6, vh), mat_concrete, parent=root)
    C.add_box("Vault_WallEast", (4.20, 9.40, vmid_z), (0.42, 6.6, vh), mat_concrete, parent=root)
    for ry in [7.2, 9.2, 11.2]:
        C.add_box(f"VaultRib_W_{ry:.0f}", (-3.92, ry, vmid_z), (0.16, 0.22, vh), mat_vault_steel, parent=root)
        C.add_box(f"VaultRib_E_{ry:.0f}", (3.92, ry, vmid_z), (0.16, 0.22, vh), mat_vault_steel, parent=root)
        C.add_box(f"VaultRib_Ceil_{ry:.0f}", (0.0, ry, vz0 + vh - 0.10), (8.0, 0.22, 0.20), mat_vault_steel, parent=root)

    # Heavy Bank-Grade Open Steel Vault Door (swung open inward-east at 105 deg so center corridor is 100% walkable!)
    # Jamb casing
    C.add_box("VaultJamb_W", (-0.92, 6.20, vz0 + 1.22), (0.18, 0.54, 2.44), mat_vault_steel, parent=root)
    C.add_box("VaultJamb_E", (0.92, 6.20, vz0 + 1.22), (0.18, 0.54, 2.44), mat_vault_steel, parent=root)
    # Open door slab hinged at east jamb (X=0.92, Y=6.42), extending into vault along +Y
    door_cx, door_cy = 1.22, 7.22
    door_rot = (0.0, 0.0, math.radians(-78.0))
    C.add_box("VaultDoor_ArmoredSlab", (door_cx, door_cy, vz0 + 1.20), (1.62, 0.34, 2.32), mat_vault_steel, rot=door_rot, bevel=0.03, parent=root)
    # 5 cylindrical chrome locking bolts protruding from open door leading edge
    for bi in range(5):
        bz = vz0 + 0.42 + bi * 0.39
        C.add_cylinder(f"VaultDoor_Bolt_{bi}", (door_cx + 0.18, door_cy + 0.84, bz), 0.042, 0.22, mat_chrome, rot=(math.radians(90), 0, math.radians(-12)), segments=10, parent=root)
    # 4-spoke stainless vault wheel on front face
    C.add_cylinder("VaultDoor_WheelHub", (door_cx - 0.22, door_cy + 0.06, vz0 + 1.24), 0.075, 0.14, mat_chrome, rot=(0, math.radians(90), math.radians(-78)), segments=10, parent=root)
    C.add_cylinder("VaultDoor_WheelRim", (door_cx - 0.28, door_cy + 0.08, vz0 + 1.24), 0.28, 0.04, mat_chrome, rot=(0, math.radians(90), math.radians(-78)), segments=14, parent=root)
    # Biometric Security Keypad mounted outside West Jamb (Y=5.95, X=-1.35)
    C.add_box("Vault_KeypadBody", (-1.35, 5.96, vz0 + 1.42), (0.24, 0.09, 0.34), mat_genset_grey, bevel=0.015, parent=root)
    C.add_box("Vault_KeypadFace", (-1.35, 5.91, vz0 + 1.42), (0.19, 0.02, 0.28), mat_keypad, fit_uv=True, parent=root)

    # Bullion & Ledger Shelving Racks (West wall, North wall, East-North wall)
    def build_bullion_rack(rname: str, cx: float, cy: float, yaw: float, gold_bars: bool = True) -> None:
        rack_root = bpy.data.objects.new(rname, None)
        bpy.context.collection.objects.link(rack_root)
        rack_root.location = (cx, cy, vz0)
        rack_root.rotation_euler = (0.0, 0.0, yaw)
        rack_root.parent = root
        # 4 upright steel posts + 4 shelves
        for ux in [-1.15, 1.15]:
            for uy in [-0.36, 0.36]:
                C.add_box(f"{rname}_Post_{ux:.1f}_{uy:.1f}", (ux, uy, 1.12), (0.06, 0.06, 2.24), mat_vault_steel, parent=rack_root)
        for si, sz in enumerate([0.32, 0.92, 1.52, 2.12]):
            C.add_box(f"{rname}_Shelf_{si}", (0.0, 0.0, sz), (2.36, 0.78, 0.045), mat_vault_steel, parent=rack_root)
            if gold_bars and si in (0, 1):
                for bi in range(6):
                    bx = -0.92 + bi * 0.36
                    C.add_box(f"{rname}_Gold_{si}_{bi}", (bx, 0.0, sz + 0.08), (0.24, 0.14, 0.10), mat_gold, bevel=0.015, parent=rack_root)
            elif si == 2:
                # Archive ledger binders in neat row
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

    # Central Stainless Bullion Inspection Table (at X=-0.4, Y=9.5, plenty of walking room around it!)
    C.add_box("VaultTable_Top", (-0.4, 9.5, vz0 + 0.88), (1.85, 0.95, 0.07), mat_chrome, bevel=0.015, parent=root)
    for tx in [-1.22, 0.42]:
        for ty in [9.10, 9.90]:
            C.add_box(f"VaultTable_Leg_{tx:.1f}_{ty:.1f}", (tx, ty, vz0 + 0.44), (0.06, 0.06, 0.88), mat_vault_steel, parent=root)
    # Gold bar stack + open syndicate ledger on inspection table
    for gi in range(3):
        C.add_box(f"TableGold_{gi}", (-0.85 + gi * 0.28, 9.45, vz0 + 0.96), (0.22, 0.12, 0.09), mat_gold, bevel=0.012, parent=root)
    C.add_box("TableSyndicateLedger", (0.12, 9.55, vz0 + 0.94), (0.42, 0.30, 0.05), mat_ledger, bevel=0.008, parent=root)

    # Overhead White LED Strip Bars & Dual Caged Red Emergency Strobe Fixtures on Vault Ceiling
    for ly in [8.0, 10.8]:
        C.add_box(f"VaultLED_Bar_{ly:.0f}", (0.0, ly, vz0 + vh - 0.12), (3.4, 0.16, 0.08), mat_white_led, parent=root)
    for sx in [-2.4, 2.4]:
        C.add_cylinder(f"VaultRedStrobeBase_{sx:.0f}", (sx, 9.4, vz0 + vh - 0.08), 0.14, 0.10, mat_genset_grey, segments=10, parent=root)
        C.add_cylinder(f"VaultRedStrobeLens_{sx:.0f}", (sx, 9.4, vz0 + vh - 0.22), 0.10, 0.18, mat_strobe_red, segments=10, parent=root)


def main() -> None:
    args = parse_args()
    build_genset_and_vault()
    C.export_glb(args.out)


if __name__ == "__main__":
    main()
