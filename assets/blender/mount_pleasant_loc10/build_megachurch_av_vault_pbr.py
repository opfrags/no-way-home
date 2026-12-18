#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Walkable Elevated Glass-Fronted AV & Broadcast Control Booth
PLUS Walkable Backstage Tithe/Bullion Counting Room & Vault.

1. Elevated AV & Broadcast Control Booth (centered at Blender X=0, Y=-14.5, Z=3.6 -> Godot X=0, Y=3.6, Z=+14.5):
   - Walkable open rear doorway + side access staircase down to Z=0.0 auditorium concourse
   - Angled acoustic low-glare viewing glass overlooking the 6,000-seat auditorium (+Y -> Godot -Z)
   - Multi-fader Yamaha/digital broadcast mixing console with glowing mute/solo LED strips
   - Dual broadcast vision-mixer desks with quad multi-view monitors (94 dB SPL & camera feeds, emit_from_albedo)
   - Twin 19-inch rack-mount RF/audio patch panels & glowing signal-tap bay (M08 / S03_01-03)

2. Walkable Backstage Tithe/Bullion Counting Vault (centered at Blender X=0, Y=+21.5, Z=0.0 -> Godot X=0, Y=0.0, Z=-21.5):
   - Reinforced poured-concrete bunker shell with wide OPEN steel vault doorway at Y=+17.25
   - Heavy reinforced steel vault door swung open 75 deg on thick pintle hinges w/ 5-spoke chrome wheel,
     locking steel bolts & backlit security keypad panel
   - Stainless steel currency/bullion counting tables w/ electronic bill-counter machines, strapped USD cash
     bundles & gold-bullion lockboxes
   - Heavy steel safe racks, security wire-mesh cage framing & red emergency backup strobe bulkhead lamp

Exports: assets/models/mount_pleasant_loc10/megachurch_av_booth_and_vault.glb
"""

import math
import os
import sys
import bpy
from mathutils import Vector

sys.path.insert(0, os.path.dirname(__file__))
import pbr_materials_common as pbr


def build_elevated_av_booth(col, mats):
    """Elevated walkable glass-fronted AV & Broadcast Control Room (floor at Z = 3.6m)."""
    cx, cy, fz = 0.0, -14.5, 3.6
    bw, bd, bh = 12.0, 5.6, 3.3

    # Supporting concrete deck & acoustic pedestal piers beneath elevated booth
    pbr.add_box("AvBooth_FloorSlab", (bw, bd, 0.34), location=(cx, cy, fz - 0.17), mat=mats["concrete"], bevel=0.03, uv_scale=0.20, col=col)
    for sx in (-5.4, -2.2, 2.2, 5.4):
        pbr.add_cylinder(f"AvBooth_SupportCol_{int(sx*10)}", 0.24, fz - 0.2, 12, (sx, cy + 1.8, (fz - 0.2) * 0.5), mat=mats["concrete"], col=col)

    # Walkable side access staircase on East flank (X = +6.9, rising from Z=0.0 at Y=-11.8 up to Z=3.6 at Y=-16.4)
    n_steps = 12
    for s in range(n_steps):
        sz = (s + 1) * (fz / n_steps)
        sy = -11.4 - s * 0.38
        pbr.add_box(f"AvStairStep_{s}", (1.75, 0.38, 0.16), location=(6.9, sy, sz - 0.08), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box("AvStairLanding", (1.95, 1.8, 0.24), location=(6.9, -16.5, fz - 0.12), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box("AvStairHandrail", (0.06, 5.2, 0.06), location=(7.72, -13.8, 2.65), rotation=(math.radians(-37.0), 0.0, 0.0), mat=mats["chrome"], col=col)

    # Booth Roof slab & recessed acoustic diffuser clouds
    pbr.add_box("AvBooth_RoofSlab", (bw + 0.4, bd + 0.4, 0.26), location=(cx, cy, fz + bh + 0.13), mat=mats["concrete"], bevel=0.03, col=col)

    # Front (+Y) low knee wall + angled crystal-clear acoustic observation glass overlooking stage
    pbr.add_box("AvBooth_FrontKneeWall", (bw, 0.28, 1.02), location=(cx, cy + bd * 0.5 - 0.14, fz + 0.51), mat=mats["acoustic_wall"], bevel=0.03, col=col)
    pbr.add_box("AvBooth_FrontTopHeader", (bw, 0.28, 0.45), location=(cx, cy + bd * 0.5 - 0.14, fz + bh - 0.225), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box(
        "AvBooth_ObservationGlass",
        (bw - 0.6, 0.08, 1.92),
        location=(cx, cy + bd * 0.5 - 0.06, fz + 1.95),
        rotation=(math.radians(-8.0), 0.0, 0.0),
        mat=mats["glass"],
        col=col,
    )
    for mx in (-5.6, -2.8, 0.0, 2.8, 5.6):
        pbr.add_box(f"AvBooth_WindowMullion_{int(mx*10)}", (0.10, 0.18, 1.92), location=(mx, cy + bd * 0.5 - 0.08, fz + 1.95), rotation=(math.radians(-8.0), 0.0, 0.0), mat=mats["dark_steel"], col=col)

    # West solid wall & East wall with OPEN walkable doorway (connecting to AvStairLanding at Y = -16.5)
    pbr.add_box("AvBooth_WestWall", (0.24, bd, bh), location=(cx - bw * 0.5 + 0.12, cy, fz + bh * 0.5), mat=mats["acoustic_wall"], bevel=0.02, col=col)
    pbr.add_box("AvBooth_EastWallFront", (0.24, 3.2, bh), location=(cx + bw * 0.5 - 0.12, cy + 1.2, fz + bh * 0.5), mat=mats["acoustic_wall"], bevel=0.02, col=col)
    pbr.add_box("AvBooth_EastDoorHeader", (0.26, 2.4, 0.85), location=(cx + bw * 0.5 - 0.12, cy - 1.6, fz + bh - 0.425), mat=mats["dark_steel"], col=col)
    # Rear (-Y) wall with wide OPEN center doorway (X in [-1.4, 1.4], walkable!)
    for side in (-1.0, 1.0):
        pbr.add_box(f"AvBooth_RearWall_{'E' if side > 0 else 'W'}", (4.5, 0.24, bh), location=(side * 3.75, cy - bd * 0.5 + 0.12, fz + bh * 0.5), mat=mats["acoustic_wall"], bevel=0.02, col=col)
    pbr.add_box("AvBooth_RearDoorHeader", (3.0, 0.26, 0.85), location=(0.0, cy - bd * 0.5 + 0.12, fz + bh - 0.425), mat=mats["dark_steel"], col=col)

    # Main Multi-Fader Digital Audio Mixing Console (Yamaha CL5 / Rivage style) facing +Y auditorium
    desk_y = cy + 1.45
    pbr.add_box("AvDesk_MainCounter", (7.6, 1.15, 0.78), location=(0.0, desk_y, fz + 0.39), mat=mats["walnut"], bevel=0.03, col=col)
    pbr.add_box("AvMixer_Chassis", (3.2, 0.88, 0.24), location=(-0.8, desk_y + 0.04, fz + 0.88), rotation=(math.radians(-12.0), 0.0, 0.0), mat=mats["dark_steel"], bevel=0.03, col=col)
    pbr.add_box("AvMixer_MeterBridge", (3.1, 0.16, 0.28), location=(-0.8, desk_y + 0.44, fz + 1.06), rotation=(math.radians(-22.0), 0.0, 0.0), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box("AvMixer_LedFaderStrip", (2.8, 0.14, 0.03), location=(-0.8, desk_y - 0.12, fz + 0.99), rotation=(math.radians(-12.0), 0.0, 0.0), mat=mats["cyan_led"], col=col)
    # 16 motorized fader caps across 2 banks
    for fi in range(16):
        fx = -2.05 + fi * 0.165
        fy_off = ((fi * 7) % 5 - 2) * 0.055
        pbr.add_box(f"AvMixer_Fader_{fi}", (0.045, 0.08, 0.04), location=(fx, desk_y + 0.04 + fy_off, fz + 1.03), mat=mats["chrome"], col=col)

    # Dual Broadcast Multi-View Monitors (showing stage cameras, 94 dB SPL meter & RF uplink status!)
    for idx, mx in enumerate((1.8, 3.15)):
        pbr.add_box(f"AvMonitorBezel_{idx}", (1.18, 0.08, 0.66), location=(mx, desk_y + 0.36, fz + 1.24), rotation=(0.0, 0.0, math.radians(-10.0 * idx)), mat=mats["dark_steel"], bevel=0.02, col=col)
        pbr.add_uv_quad(f"AvMonitorScreen_{idx}", width=1.10, height=0.58, location=(mx, desk_y + 0.31, fz + 1.24), rotation=(0.0, 0.0, math.radians(-10.0 * idx)), mat=mats["av_screen"], col=col)
        pbr.add_cylinder(f"AvMonitorStand_{idx}", 0.04, 0.38, 10, (mx, desk_y + 0.40, fz + 0.94), mat=mats["dark_steel"], col=col)

    # Twin 19-Inch Equipment Racks & Signal Tap Patch Bay (West side of AV booth — M08 / S03_01-03 objective!)
    for r_idx, ry in enumerate((cy + 0.9, cy - 0.6)):
        pbr.add_box(f"AvEquipmentRack_{r_idx}", (0.86, 1.05, 2.25), location=(-4.95, ry, fz + 1.125), mat=mats["dark_steel"], bevel=0.03, col=col)
        # Illuminated rack patch panels & amber/cyan/green status bars
        for u in range(7):
            uz = fz + 0.35 + u * 0.27
            led_m = mats["amber_led"] if (r_idx == 1 and u == 3) else (mats["cyan_led"] if u % 2 == 0 else mats["green_led"])
            pbr.add_box(f"RackFaceplate_{r_idx}_{u}", (0.04, 0.88, 0.18), location=(-4.51, ry, uz), mat=mats["steel_brushed"], col=col)
            pbr.add_box(f"RackStatusLED_{r_idx}_{u}", (0.045, 0.46, 0.035), location=(-4.49, ry, uz + 0.04), mat=led_m, col=col)
    # Signal Tap Socket highlight box (M08 / S03 patch bay)
    pbr.add_box("AvSignalTapSocketBox", (0.16, 0.34, 0.28), location=(-4.46, cy - 0.6, fz + 1.28), mat=mats["amber_led"], bevel=0.02, col=col)

    # 2 Operator Swivel Chairs
    for idx, chx in enumerate((-0.8, 2.1)):
        pbr.add_cylinder(f"OpChairBase_{idx}", 0.28, 0.08, 10, (chx, desk_y - 0.95, fz + 0.05), mat=mats["dark_steel"], col=col)
        pbr.add_cylinder(f"OpChairStem_{idx}", 0.04, 0.42, 8, (chx, desk_y - 0.95, fz + 0.28), mat=mats["chrome"], col=col)
        pbr.add_box(f"OpChairSeat_{idx}", (0.52, 0.48, 0.10), location=(chx, desk_y - 0.95, fz + 0.50), mat=mats["dark_steel"], bevel=0.03, col=col)
        pbr.add_box(f"OpChairBack_{idx}", (0.48, 0.10, 0.58), location=(chx, desk_y - 1.18, fz + 0.82), mat=mats["dark_steel"], bevel=0.03, col=col)


def build_backstage_counting_vault(col, mats):
    """Walkable Backstage Reinforced Tithe/Bullion Counting Room & Vault (Blender Y=+21.5, Z=0.0)."""
    cx, cy, fz = 0.0, 21.5, 0.0
    vw, vd, vh = 11.2, 8.6, 3.5

    # Reinforced concrete bunker floor, ceiling & thick perimeter blast walls
    pbr.add_box("Vault_FloorSlab", (vw, vd, 0.26), location=(cx, cy, fz - 0.13), mat=mats["concrete"], uv_scale=0.25, col=col)
    pbr.add_box("Vault_CeilingSlab", (vw + 0.6, vd + 0.6, 0.36), location=(cx, cy, fz + vh + 0.18), mat=mats["concrete"], bevel=0.04, col=col)
    pbr.add_box("Vault_NorthWall", (vw, 0.52, vh), location=(cx, cy + vd * 0.5 - 0.26, fz + vh * 0.5), mat=mats["concrete"], bevel=0.03, uv_scale=0.22, col=col)
    for side in (-1.0, 1.0):
        pbr.add_box(f"Vault_SideWall_{'E' if side > 0 else 'W'}", (0.52, vd, vh), location=(side * (vw * 0.5 - 0.26), cy, fz + vh * 0.5), mat=mats["concrete"], bevel=0.03, uv_scale=0.22, col=col)
        # South front wall wings leaving wide OPEN 2.4m vault doorway (X in [-1.2, +1.2] walkable!)
        pbr.add_box(f"Vault_SouthWall_{'E' if side > 0 else 'W'}", (4.4, 0.55, vh), location=(side * 3.4, cy - vd * 0.5 + 0.275, fz + vh * 0.5), mat=mats["concrete"], bevel=0.03, uv_scale=0.22, col=col)
    pbr.add_box("Vault_SouthDoorHeader", (2.6, 0.58, 0.95), location=(0.0, cy - vd * 0.5 + 0.275, fz + vh - 0.475), mat=mats["dark_steel"], bevel=0.03, col=col)

    # Heavy Reinforced Steel Vault Door Frame + SWUNG-OPEN 75-deg Vault Door (cleanly out of player path!)
    door_y = cy - vd * 0.5 + 0.28
    for side in (-1.0, 1.0):
        pbr.add_box(f"VaultFrameJamb_{'E' if side > 0 else 'W'}", (0.24, 0.66, 2.55), location=(side * 1.24, door_y, 1.275), mat=mats["steel_brushed"], bevel=0.03, col=col)
    # Swung-open massive steel door hinged on West jamb (X = -1.24), angled outward into backstage vestibule
    hinge_x, hinge_y = -1.24, door_y - 0.30
    open_ang = math.radians(-108.0)  # Swung wide open toward -Y/-X leaving X in [-1.1, +1.1] completely clear!
    dx = math.cos(open_ang) * 1.10
    dy = math.sin(open_ang) * 1.10
    pbr.add_box("VaultDoor_Slab", (2.15, 0.28, 2.42), location=(hinge_x + dx, hinge_y + dy, 1.24), rotation=(0.0, 0.0, open_ang), mat=mats["steel_brushed"], bevel=0.04, col=col)
    # Chrome 5-spoke locking wheel mounted on vault door face
    pbr.add_cylinder("VaultDoor_WheelHub", 0.34, 0.14, 16, (hinge_x + dx * 1.15 - 0.16, hinge_y + dy * 1.15, 1.28), rotation=(0.0, math.radians(90.0), open_ang), mat=mats["chrome"], col=col)
    # Locking bolts along door edge
    for bz in (0.55, 1.25, 1.95):
        pbr.add_cylinder(f"VaultDoor_Bolt_{int(bz*10)}", 0.045, 0.24, 10, (hinge_x + dx * 1.92, hinge_y + dy * 1.92, bz), rotation=(0.0, math.radians(90.0), open_ang), mat=mats["chrome"], col=col)

    # Backlit Biometric/PIN Vault Keypad Panel on East jamb
    pbr.add_box("VaultKeypad_Housing", (0.24, 0.12, 0.38), location=(1.62, door_y - 0.32, 1.38), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box("VaultKeypad_Display", (0.16, 0.03, 0.14), location=(1.62, door_y - 0.38, 1.44), mat=mats["green_led"], col=col)

    # Emergency Red Backup Bulkhead Lamp (glows during ZESA 12s ATS switchover blind spot!)
    pbr.add_box("Vault_EmergencyRedLampBase", (0.42, 0.22, 0.22), location=(0.0, door_y + 0.36, 2.95), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_cylinder("Vault_EmergencyRedStrobe", 0.10, 0.18, 12, (0.0, door_y + 0.42, 2.95), rotation=(math.radians(90.0), 0.0, 0.0), mat=mats["red_emergency"], col=col)

    # Twin Stainless Steel Currency & Bullion Counting Tables inside vault
    for idx, tx in enumerate((-2.3, 2.3)):
        ty = cy + 0.35
        pbr.add_box(f"CountingTableTop_{idx}", (2.6, 1.15, 0.08), location=(tx, ty, 0.88), mat=mats["steel_brushed"], bevel=0.02, col=col)
        for lx in (-1.18, 1.18):
            for ly in (-0.48, 0.48):
                pbr.add_cylinder(f"CountingTableLeg_{idx}_{int(lx*10)}_{int(ly*10)}", 0.035, 0.86, 8, (tx + lx, ty + ly, 0.43), mat=mats["chrome"], col=col)
        # Electronic USD Bill-Counter Machine on each table
        pbr.add_box(f"BillCounterBody_{idx}", (0.38, 0.32, 0.26), location=(tx - 0.72, ty + 0.12, 1.05), mat=mats["dark_steel"], bevel=0.02, col=col)
        pbr.add_box(f"BillCounterLED_{idx}", (0.16, 0.04, 0.06), location=(tx - 0.72, ty - 0.04, 1.12), mat=mats["green_led"], col=col)
        # Strapped USD Cash Bundles & Bullion Tray
        for bi in range(4):
            pbr.add_box(f"UsdCashBundle_{idx}_{bi}", (0.20, 0.11, 0.07), location=(tx + 0.15 + bi * 0.24, ty - 0.15, 0.955), mat=mats["usd_green"], bevel=0.01, col=col)
        # Gold Bullion Case / Bars on East counting table (M08 "The Miracle Wash" bullion laundering!)
        if idx == 1:
            pbr.add_box("BullionCase_Tray", (0.72, 0.46, 0.12), location=(tx + 0.45, ty + 0.22, 0.98), mat=mats["dark_steel"], bevel=0.02, col=col)
            for gi in range(3):
                pbr.add_box(f"GoldBullionBar_{gi}", (0.18, 0.09, 0.06), location=(tx + 0.24 + gi * 0.21, ty + 0.22, 1.05), mat=mats["gold"], bevel=0.015, col=col)

    # Heavy Steel Safe Racks along North rear vault wall (Y = cy + 3.4)
    for rx in (-3.6, -1.2, 1.2, 3.6):
        pbr.add_box(f"VaultSafeRack_{int(rx*10)}", (1.95, 0.92, 2.35), location=(rx, cy + 3.35, 1.175), mat=mats["dark_steel"], bevel=0.03, col=col)
        for sz in (0.65, 1.35, 2.02):
            pbr.add_box(f"VaultSafeShelf_{int(rx*10)}_{int(sz*10)}", (1.82, 0.84, 0.05), location=(rx, cy + 3.35, sz), mat=mats["steel_brushed"], col=col)
        # Locked steel tithe deposit strongboxes on shelves
        for bx in (-0.52, 0.52):
            pbr.add_box(f"Strongbox_{int(rx*10)}_{int(bx*10)}", (0.58, 0.48, 0.36), location=(rx + bx, cy + 3.32, 0.88), mat=mats["steel_brushed"], bevel=0.02, col=col)
            pbr.add_box(f"StrongboxGoldBar_{int(rx*10)}_{int(bx*10)}", (0.48, 0.38, 0.32), location=(rx + bx, cy + 3.32, 1.56), mat=mats["gold"], bevel=0.02, col=col)


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_AV_Booth_And_Vault")

    mats = {
        "concrete": pbr.make_repo_pbr_mat("Mat_VaultConcrete", "facades/modern_concrete", tint=(0.68, 0.69, 0.72), uv_scale=(1.2, 1.2, 1.0), roughness_mult=0.92),
        "acoustic_wall": pbr.make_repo_pbr_mat("Mat_AvAcousticWall", "facades/modern_concrete", tint=(0.24, 0.25, 0.28), uv_scale=(1.4, 1.4, 1.0), roughness_mult=0.95),
        "dark_steel": pbr.make_solid_pbr_mat("Mat_RackDarkSteel", (0.09, 0.10, 0.12), metallic=0.72, roughness=0.38),
        "steel_brushed": pbr.make_solid_pbr_mat("Mat_VaultBrushedSteel", (0.56, 0.59, 0.62), metallic=0.88, roughness=0.28),
        "chrome": pbr.make_solid_pbr_mat("Mat_ChromeHardware", (0.86, 0.88, 0.90), metallic=0.96, roughness=0.14),
        "walnut": pbr.make_solid_pbr_mat("Mat_AvConsoleWalnut", (0.24, 0.14, 0.08), roughness=0.40),
        "glass": pbr.make_solid_pbr_mat("Mat_AvBoothGlass", (0.65, 0.82, 0.90), metallic=0.02, roughness=0.04, alpha=0.28, transmission=0.82),
        "av_screen": pbr.make_emissive_graphic_mat("Mat_AvMultiviewScreen", pbr.generate_av_multiview_rgba(512, 256), emission_strength=2.6, roughness=0.16),
        "cyan_led": pbr.make_solid_pbr_mat("Mat_CyanStatusLED", (0.20, 0.92, 1.0), roughness=0.15, emission=(0.15, 0.85, 1.0), emission_strength=3.8),
        "green_led": pbr.make_solid_pbr_mat("Mat_GreenStatusLED", (0.18, 0.95, 0.42), roughness=0.15, emission=(0.12, 0.92, 0.35), emission_strength=3.6),
        "amber_led": pbr.make_solid_pbr_mat("Mat_AmberTapLED", (1.0, 0.72, 0.18), roughness=0.15, emission=(1.0, 0.65, 0.10), emission_strength=4.2),
        "red_emergency": pbr.make_solid_pbr_mat("Mat_VaultRedEmergency", (1.0, 0.12, 0.10), roughness=0.15, emission=(1.0, 0.08, 0.06), emission_strength=5.0),
        "usd_green": pbr.make_solid_pbr_mat("Mat_UsdCashBundle", (0.44, 0.56, 0.42), roughness=0.78),
        "gold": pbr.make_solid_pbr_mat("Mat_GoldBullion", (0.94, 0.76, 0.22), metallic=0.96, roughness=0.18),
    }

    build_elevated_av_booth(col, mats)
    build_backstage_counting_vault(col, mats)

    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_av_booth_and_vault.glb")
    pbr.audit_and_export_glb(out_glb)


if __name__ == "__main__":
    main()
