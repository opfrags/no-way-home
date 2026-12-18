#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Walkable Elevated Glass-Fronted AV & Broadcast Control Booth
PLUS Walkable Backstage Tithe/Bullion Counting Room & Vault (v2 — Real Celebration Centre Harare Reference).

Matched directly to real Celebration Centre Harare d&b 30D amplifier rack photography (loc10_mondo_2.png):
1. Elevated AV & Broadcast Control Booth (Blender X=0, Y=-14.5, Z=3.6 -> Godot X=0, Y=3.6, Z=+14.5):
   - Walkable open rear doorway (X in [-1.4, +1.4]) + East access staircase down to Z=0.0 concourse
   - Angled crystal-clear low-glare acoustic observation glass (Alpha=0.12) overlooking the 6,000-seat auditorium
   - TRIPLE Yamaha CL3/CL5 digital mixing consoles across curved walnut/steel studio desk w/ Centralogic touchscreens,
     motorized fader banks, rotary encoders, glowing mute/solo LED strips & talkback mics
   - Dual quad broadcast multi-view monitors (stage feeds, 94 dB SPL spectrum analyzer & RF status)
   - Twin 42U matte-black 19-inch d&b audiotechnik 30D amplifier racks (loc10_mondo_2.png!) with stacked 2U 30D faceplates,
     crisp lime-green/amber LED status arrays, protruding silver rack-mount screws, perforated side rails,
     bottom PDU with illuminated amber/red/green rockers & M08/S03 signal-tap patch bay!

2. Walkable Backstage Tithe/Bullion Counting Room & Vault (Blender X=0, Y=+21.5, Z=0.0 -> Godot X=0, Y=0.0, Z=-21.5):
   - Reinforced PBR concrete bunker shell with wide OPEN steel vault doorway (X in [-1.2, +1.2] unobstructed!)
   - Heavy brushed-steel vault door swung open -108 deg on heavy pintle hinges w/ true 5-spoke chrome locking wheel,
     4 sliding chrome steel bolts, riveted armor frame & backlit biometric security keypad
   - Brushed stainless-steel currency/bullion counting tables w/ electronic bill-counter machines, strapped USD cash stacks & gold bullion bars
   - Heavy steel vault shelving racks, locked strongboxes, security wire-mesh cage framing & red emergency backup strobe lamp

Exports: assets/models/mount_pleasant_loc10/megachurch_av_booth_and_vault.glb (<= 2.38 MB)
"""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(__file__))
import pbr_materials_common as pbr


def _build_yamaha_cl_console(col, prefix: str, cx: float, cy: float, fz: float, rot_z: float, mats):
    """Build a detailed Yamaha CL3/CL5 digital broadcast mixing console with tilted touchscreen & motorized faders."""
    rot_m = Euler((0.0, 0.0, rot_z), "XYZ").to_matrix()

    def wpos(lx, ly, lz):
        return tuple(Vector((cx, cy, fz)) + rot_m @ Vector((lx, ly, lz)))

    # Main sloped dark anodized aluminum chassis + walnut side cheeks
    pbr.add_box(f"{prefix}_Chassis", (1.92, 0.86, 0.22), location=wpos(0.0, 0.0, 0.88), rotation=(math.radians(-12.0), 0.0, rot_z), mat=mats["dark_metal"], bevel=0.025, col=col)
    for side in (-1.0, 1.0):
        pbr.add_box(f"{prefix}_Cheek_{'E' if side > 0 else 'W'}", (0.06, 0.88, 0.25), location=wpos(side * 0.96, 0.0, 0.89), rotation=(math.radians(-12.0), 0.0, rot_z), mat=mats["teak"], bevel=0.015, col=col)
    # Angled upper meter bridge & glowing Yamaha Centralogic touchscreen
    pbr.add_box(f"{prefix}_MeterBridge", (1.88, 0.16, 0.30), location=wpos(0.0, 0.36, 1.08), rotation=(math.radians(-28.0), 0.0, rot_z), mat=mats["dark_metal"], bevel=0.02, col=col)
    pbr.add_uv_quad(f"{prefix}_TouchScreen", width=0.62, height=0.34, location=wpos(0.0, 0.27, 1.11), rotation=(math.radians(-28.0), 0.0, rot_z), mat=mats["yamaha_screen"], col=col)
    # Glowing cyan/green channel scribble LED strip
    pbr.add_box(f"{prefix}_ScribbleStrip", (1.76, 0.08, 0.025), location=wpos(0.0, -0.10, 0.99), rotation=(math.radians(-12.0), 0.0, rot_z), mat=mats["cyan_led"], col=col)
    # 12 motorized silver fader caps across 2 banks
    for fi in range(12):
        lx = -0.78 + fi * 0.142
        ly = -0.22 + ((fi * 5) % 4 - 1.5) * 0.042
        pbr.add_box(f"{prefix}_Fader_{fi}", (0.036, 0.068, 0.032), location=wpos(lx, ly, 0.985), rotation=(math.radians(-12.0), 0.0, rot_z), mat=mats["chrome"], col=col)
    # Talkback gooseneck mic
    pbr.add_cylinder(f"{prefix}_TalkbackMic", 0.008, 0.32, 8, wpos(-0.82, 0.28, 1.18), rotation=(math.radians(24.0), 0.0, rot_z), mat=mats["dark_metal"], col=col)


def build_elevated_av_booth(col, mats):
    """Elevated walkable glass-fronted AV & Broadcast Control Room (floor at Z = 3.6m)."""
    cx, cy, fz = 0.0, -14.5, 3.6
    bw, bd, bh = 12.0, 5.6, 3.3

    # Supporting concrete deck, charcoal acoustic carpet floor & pedestal piers
    pbr.add_box("AvBooth_FloorSlab", (bw, bd, 0.32), location=(cx, cy, fz - 0.16), mat=mats["concrete"], bevel=0.03, uv_scale=0.22, col=col)
    pbr.add_box("AvBooth_AcousticCarpet", (bw - 0.4, bd - 0.4, 0.03), location=(cx, cy, fz + 0.015), mat=mats["carpet"], uv_scale=0.40, col=col)
    for sx in (-5.4, -2.2, 2.2, 5.4):
        pbr.add_cylinder(f"AvBooth_SupportCol_{int(sx*10)}", 0.24, fz - 0.2, 12, (sx, cy + 1.8, (fz - 0.2) * 0.5), mat=mats["concrete"], col=col)

    # Walkable side access staircase on East flank (X = +6.9, rising from Z=0.0 at Y=-11.4 up to Z=3.6 at Y=-16.5)
    n_steps = 12
    for s in range(n_steps):
        sz = (s + 1) * (fz / n_steps)
        sy = -11.4 - s * 0.38
        pbr.add_box(f"AvStairStep_{s}", (1.75, 0.38, 0.16), location=(6.9, sy, sz - 0.08), mat=mats["dark_metal"], bevel=0.02, col=col)
    pbr.add_box("AvStairLanding", (1.95, 1.8, 0.24), location=(6.9, -16.5, fz - 0.12), mat=mats["dark_metal"], bevel=0.02, col=col)
    pbr.add_box("AvStairHandrail", (0.06, 5.2, 0.06), location=(7.72, -13.8, 2.65), rotation=(math.radians(-37.0), 0.0, 0.0), mat=mats["chrome"], col=col)

    # Booth Roof slab & recessed acoustic ceiling panel
    pbr.add_box("AvBooth_RoofSlab", (bw + 0.4, bd + 0.4, 0.26), location=(cx, cy, fz + bh + 0.13), mat=mats["concrete"], bevel=0.03, col=col)
    pbr.add_box("AvBooth_CeilingCloud", (bw - 1.2, bd - 1.2, 0.10), location=(cx, cy, fz + bh - 0.05), mat=mats["acoustic_fabric"], uv_scale=0.35, col=col)

    # Front (+Y) low knee wall + angled crystal-clear acoustic observation glass overlooking auditorium
    pbr.add_box("AvBooth_FrontKneeWall", (bw, 0.28, 1.02), location=(cx, cy + bd * 0.5 - 0.14, fz + 0.51), mat=mats["acoustic_fabric"], bevel=0.03, uv_scale=0.32, col=col)
    pbr.add_box("AvBooth_FrontTopHeader", (bw, 0.28, 0.45), location=(cx, cy + bd * 0.5 - 0.14, fz + bh - 0.225), mat=mats["dark_metal"], bevel=0.02, col=col)
    pbr.add_box(
        "AvBooth_ObservationGlass",
        (bw - 0.6, 0.06, 1.92),
        location=(cx, cy + bd * 0.5 - 0.06, fz + 1.95),
        rotation=(math.radians(-8.0), 0.0, 0.0),
        mat=mats["glass"],
        col=col,
    )
    for mx in (-5.6, -2.8, 0.0, 2.8, 5.6):
        pbr.add_box(f"AvBooth_WindowMullion_{int(mx*10)}", (0.10, 0.18, 1.92), location=(mx, cy + bd * 0.5 - 0.08, fz + 1.95), rotation=(math.radians(-8.0), 0.0, 0.0), mat=mats["dark_metal"], col=col)

    # West acoustic timber-slat wall & East wall with OPEN walkable doorway (to AvStairLanding)
    pbr.add_box("AvBooth_WestWall", (0.24, bd, bh), location=(cx - bw * 0.5 + 0.12, cy, fz + bh * 0.5), mat=mats["acoustic_fabric"], bevel=0.02, uv_scale=0.30, col=col)
    pbr.add_box("AvBooth_EastWallFront", (0.24, 3.2, bh), location=(cx + bw * 0.5 - 0.12, cy + 1.2, fz + bh * 0.5), mat=mats["timber_slats"], bevel=0.02, uv_scale=0.35, col=col)
    pbr.add_box("AvBooth_EastDoorHeader", (0.26, 2.4, 0.85), location=(cx + bw * 0.5 - 0.12, cy - 1.6, fz + bh - 0.425), mat=mats["dark_metal"], col=col)
    # Rear (-Y) wall with wide OPEN center doorway (X in [-1.4, 1.4], walkable for solo & 2P co-op!)
    for side in (-1.0, 1.0):
        pbr.add_box(f"AvBooth_RearWall_{'E' if side > 0 else 'W'}", (4.5, 0.24, bh), location=(side * 3.75, cy - bd * 0.5 + 0.12, fz + bh * 0.5), mat=mats["timber_slats"], bevel=0.02, uv_scale=0.35, col=col)
    pbr.add_box("AvBooth_RearDoorHeader", (3.0, 0.26, 0.85), location=(0.0, cy - bd * 0.5 + 0.12, fz + bh - 0.425), mat=mats["dark_metal"], col=col)

    # Full-width Rhodesian Teak & Dark Steel Studio Control Desk + TRIPLE Yamaha CL3/CL5 Digital Mixing Consoles!
    desk_y = cy + 1.45
    pbr.add_box("AvDesk_MainCounter", (8.2, 1.18, 0.78), location=(0.35, desk_y, fz + 0.39), mat=mats["teak"], bevel=0.03, uv_scale=0.35, col=col)
    pbr.add_box("AvDesk_FrontKickPlate", (8.1, 0.08, 0.72), location=(0.35, desk_y - 0.56, fz + 0.36), mat=mats["dark_metal"], col=col)

    _build_yamaha_cl_console(col, "YamahaCL3_Left", -2.20, desk_y - 0.02, fz, math.radians(10.0), mats)
    _build_yamaha_cl_console(col, "YamahaCL5_Center", 0.15, desk_y + 0.04, fz, 0.0, mats)
    _build_yamaha_cl_console(col, "YamahaCL3_Right", 2.50, desk_y - 0.02, fz, math.radians(-10.0), mats)

    # Dual Elevated Broadcast Quad Multi-View Monitors mounted above the right/center console bridge
    for idx, mx in enumerate((1.55, 3.05)):
        pbr.add_box(f"AvMonitorBezel_{idx}", (1.18, 0.08, 0.66), location=(mx, desk_y + 0.44, fz + 1.56), rotation=(0.0, 0.0, math.radians(-8.0 * idx)), mat=mats["dark_metal"], bevel=0.02, col=col)
        pbr.add_uv_quad(f"AvMonitorScreen_{idx}", width=1.10, height=0.58, location=(mx, desk_y + 0.39, fz + 1.56), rotation=(0.0, 0.0, math.radians(-8.0 * idx)), mat=mats["av_screen"], col=col)
        pbr.add_cylinder(f"AvMonitorStand_{idx}", 0.036, 0.72, 10, (mx, desk_y + 0.48, fz + 1.12), mat=mats["dark_metal"], col=col)

    # REAL Celebration Centre Harare 19-Inch d&b 30D Amplifier Racks (loc10_mondo_2.png!) on West wall
    for r_idx, ry in enumerate((cy + 0.92, cy - 0.52)):
        # 42U matte-black steel rack enclosure
        pbr.add_box(f"Dnb30DRackChassis_{r_idx}", (0.86, 1.10, 2.32), location=(-4.95, ry, fz + 1.16), mat=mats["dark_metal"], bevel=0.03, col=col)
        # Side perforated vertical steel rail bezels
        for dy_rail in (-0.48, 0.48):
            pbr.add_box(f"Dnb30DRackRail_{r_idx}_{int(dy_rail*10)}", (0.06, 0.08, 2.24), location=(-4.50, ry + dy_rail, fz + 1.16), mat=mats["steel_brushed"], col=col)
        # High-resolution UV-mapped stacked 2U d&b audiotechnik 30D amplifier faceplate + bottom PDU (loc10_mondo_2.png!)
        pbr.add_uv_quad(
            f"Dnb30DRackFaceplate_{r_idx}",
            width=0.98,
            height=2.14,
            location=(-4.505, ry, fz + 1.16),
            rotation=(0.0, 0.0, math.radians(-90.0)),
            mat=mats["dnb_30d_rack"],
            col=col,
        )
        # 3D protruding silver rack-mount corner screws & unit divider bevels (6 stacked 30D amps)
        for u in range(6):
            uz = fz + 0.52 + u * 0.285
            pbr.add_box(f"Dnb30DUnitLip_{r_idx}_{u}", (0.03, 0.94, 0.018), location=(-4.49, ry, uz), mat=mats["dark_metal"], col=col)
            for dy_sc in (-0.44, 0.44):
                pbr.add_cylinder(
                    f"Dnb30DScrew_{r_idx}_{u}_{int(dy_sc*10)}",
                    radius=0.012, depth=0.025, segments=8,
                    location=(-4.485, ry + dy_sc, uz + 0.08),
                    rotation=(0.0, math.radians(90.0), 0.0), mat=mats["chrome"], col=col,
                )
    # Highlighted M08 / S03 RF Signal Tap Junction Box mounted cleanly on Rack 1
    pbr.add_box("AvSignalTapSocketBox", (0.16, 0.34, 0.28), location=(-4.43, cy - 0.52, fz + 1.32), mat=mats["dark_metal"], bevel=0.02, col=col)
    pbr.add_box("AvSignalTapSocketLED", (0.03, 0.26, 0.07), location=(-4.34, cy - 0.52, fz + 1.38), mat=mats["amber_led"], col=col)

    # 3 Operator Swivel Chairs
    for idx, chx in enumerate((-2.1, 0.15, 2.4)):
        pbr.add_cylinder(f"OpChairBase_{idx}", 0.28, 0.08, 10, (chx, desk_y - 0.98, fz + 0.05), mat=mats["dark_metal"], col=col)
        pbr.add_cylinder(f"OpChairStem_{idx}", 0.04, 0.42, 8, (chx, desk_y - 0.98, fz + 0.28), mat=mats["chrome"], col=col)
        pbr.add_box(f"OpChairSeat_{idx}", (0.52, 0.48, 0.10), location=(chx, desk_y - 0.98, fz + 0.50), mat=mats["dark_metal"], bevel=0.03, col=col)
        pbr.add_box(f"OpChairBack_{idx}", (0.48, 0.10, 0.58), location=(chx, desk_y - 1.20, fz + 0.82), mat=mats["dark_metal"], bevel=0.03, col=col)


def build_backstage_counting_vault(col, mats):
    """Walkable Backstage Reinforced Tithe/Bullion Counting Room & Vault (Blender Y=+21.5, Z=0.0)."""
    cx, cy, fz = 0.0, 21.5, 0.0
    vw, vd, vh = 11.2, 8.6, 3.5

    # Reinforced poured-concrete bunker floor, ceiling & thick perimeter blast walls
    pbr.add_box("Vault_FloorSlab", (vw, vd, 0.26), location=(cx, cy, fz - 0.13), mat=mats["concrete"], uv_scale=0.25, col=col)
    pbr.add_box("Vault_CeilingSlab", (vw + 0.6, vd + 0.6, 0.36), location=(cx, cy, fz + vh + 0.18), mat=mats["concrete"], bevel=0.04, col=col)
    pbr.add_box("Vault_NorthWall", (vw, 0.52, vh), location=(cx, cy + vd * 0.5 - 0.26, fz + vh * 0.5), mat=mats["concrete"], bevel=0.03, uv_scale=0.22, col=col)
    for side in (-1.0, 1.0):
        pbr.add_box(f"Vault_SideWall_{'E' if side > 0 else 'W'}", (0.52, vd, vh), location=(side * (vw * 0.5 - 0.26), cy, fz + vh * 0.5), mat=mats["concrete"], bevel=0.03, uv_scale=0.22, col=col)
        # South front blast wall wings leaving wide OPEN 2.4m vault doorway (X in [-1.2, +1.2] unobstructed!)
        pbr.add_box(f"Vault_SouthWall_{'E' if side > 0 else 'W'}", (4.4, 0.55, vh), location=(side * 3.4, cy - vd * 0.5 + 0.275, fz + vh * 0.5), mat=mats["concrete"], bevel=0.03, uv_scale=0.22, col=col)
    pbr.add_box("Vault_SouthDoorHeader", (2.6, 0.58, 0.95), location=(0.0, cy - vd * 0.5 + 0.275, fz + vh - 0.475), mat=mats["dark_metal"], bevel=0.03, col=col)

    # Heavy Reinforced Brushed-Steel Vault Door Frame + SWUNG-OPEN (-108 deg) Bank-Grade Vault Door!
    door_y = cy - vd * 0.5 + 0.28
    for side in (-1.0, 1.0):
        pbr.add_box(f"VaultFrameJamb_{'E' if side > 0 else 'W'}", (0.26, 0.68, 2.55), location=(side * 1.24, door_y, 1.275), mat=mats["steel_brushed"], bevel=0.03, col=col)
    # Massive steel pintle hinges on West jamb
    hinge_x, hinge_y = -1.24, door_y - 0.30
    for hz in (0.55, 1.95):
        pbr.add_cylinder(f"VaultDoor_HingeBarrel_{int(hz*10)}", 0.085, 0.34, 14, (hinge_x, hinge_y, hz), mat=mats["chrome"], col=col)

    open_ang = math.radians(-108.0)  # Swung wide open toward -Y/-X leaving X in [-1.1, +1.1] completely clear!
    rot_door = Euler((0.0, 0.0, open_ang), "XYZ").to_matrix()

    def dpos(lx, ly, lz):
        return tuple(Vector((hinge_x, hinge_y, 0.0)) + rot_door @ Vector((lx, ly, lz)))

    # Main 28cm thick brushed-steel bank vault door slab + recessed armor border plate
    pbr.add_box("VaultDoor_Slab", (2.18, 0.28, 2.42), location=dpos(1.10, 0.0, 1.24), rotation=(0.0, 0.0, open_ang), mat=mats["steel_brushed"], bevel=0.04, uv_scale=0.45, col=col)
    pbr.add_box("VaultDoor_InnerArmorPlate", (1.82, 0.04, 2.08), location=dpos(1.10, -0.15, 1.24), rotation=(0.0, 0.0, open_ang), mat=mats["dark_metal"], bevel=0.02, col=col)

    # True 5-Spoke Chrome Bank-Vault Locking Wheel (hub + 5 radial spokes + rim ring) on outer face!
    wheel_center = Vector(dpos(1.22, -0.24, 1.28))
    pbr.add_cylinder("VaultDoor_WheelHub", 0.11, 0.16, 16, tuple(wheel_center), rotation=(math.radians(90.0), 0.0, open_ang), mat=mats["chrome"], col=col)
    for sp_i in range(5):
        ang_s = (sp_i / 5.0) * math.tau
        # Spoke pointing radially in door XZ plane
        local_dir = Vector((math.cos(ang_s), 0.0, math.sin(ang_s)))
        sp_world = wheel_center + rot_door @ (local_dir * 0.20)
        q_sp = Vector((0.0, 0.0, 1.0)).rotation_difference((rot_door @ local_dir).normalized())
        pbr.add_cylinder(f"VaultDoor_WheelSpoke_{sp_i}", 0.022, 0.36, 10, tuple(sp_world), rotation=tuple(q_sp.to_euler()), mat=mats["chrome"], col=col)
        # Outer rim segment connecting spoke tips
        ang_n = ((sp_i + 1) / 5.0) * math.tau
        p0_r = wheel_center + rot_door @ Vector((math.cos(ang_s) * 0.36, 0.0, math.sin(ang_s) * 0.36))
        p1_r = wheel_center + rot_door @ Vector((math.cos(ang_n) * 0.36, 0.0, math.sin(ang_n) * 0.36))
        vec_r = p1_r - p0_r
        q_r = Vector((0.0, 0.0, 1.0)).rotation_difference(vec_r.normalized())
        pbr.add_cylinder(f"VaultDoor_WheelRim_{sp_i}", 0.026, vec_r.length + 0.03, 10, tuple((p0_r + p1_r) * 0.5), rotation=tuple(q_r.to_euler()), mat=mats["chrome"], col=col)

    # 4 heavy sliding chrome locking bolts protruding from leading edge of vault door
    for bz in (0.48, 0.98, 1.48, 1.98):
        pbr.add_cylinder(f"VaultDoor_Bolt_{int(bz*10)}", 0.045, 0.26, 12, dpos(2.22, 0.0, bz), rotation=(0.0, math.radians(90.0), open_ang), mat=mats["chrome"], col=col)

    # Backlit Biometric/PIN Vault Keypad Panel on East jamb
    pbr.add_box("VaultKeypad_Housing", (0.24, 0.12, 0.40), location=(1.62, door_y - 0.32, 1.38), mat=mats["dark_metal"], bevel=0.02, col=col)
    pbr.add_box("VaultKeypad_Display", (0.16, 0.03, 0.14), location=(1.62, door_y - 0.38, 1.46), mat=mats["green_led"], col=col)
    pbr.add_box("VaultKeypad_Pad", (0.14, 0.025, 0.14), location=(1.62, door_y - 0.38, 1.28), mat=mats["steel_brushed"], col=col)

    # Emergency Red Backup Bulkhead Strobe Lamp (glows during ZESA 12s ATS switchover blind spot!)
    pbr.add_box("Vault_EmergencyRedLampBase", (0.42, 0.22, 0.22), location=(0.0, door_y + 0.36, 2.95), mat=mats["dark_metal"], bevel=0.02, col=col)
    pbr.add_cylinder("Vault_EmergencyRedStrobe", 0.10, 0.18, 12, (0.0, door_y + 0.42, 2.95), rotation=(math.radians(90.0), 0.0, 0.0), mat=mats["red_emergency"], col=col)

    # Twin Brushed Stainless-Steel Currency & Bullion Counting Tables inside vault
    for idx, tx in enumerate((-2.35, 2.35)):
        ty = cy + 0.35
        pbr.add_box(f"CountingTableTop_{idx}", (2.6, 1.15, 0.08), location=(tx, ty, 0.88), mat=mats["steel_brushed"], bevel=0.02, col=col)
        pbr.add_box(f"CountingTableShelf_{idx}", (2.4, 0.96, 0.04), location=(tx, ty, 0.26), mat=mats["steel_brushed"], col=col)
        for lx in (-1.18, 1.18):
            for ly in (-0.48, 0.48):
                pbr.add_cylinder(f"CountingTableLeg_{idx}_{int(lx*10)}_{int(ly*10)}", 0.035, 0.86, 8, (tx + lx, ty + ly, 0.43), mat=mats["chrome"], col=col)
        # Electronic USD Bill-Counter Machine on each table
        pbr.add_box(f"BillCounterBody_{idx}", (0.38, 0.32, 0.26), location=(tx - 0.72, ty + 0.12, 1.05), mat=mats["dark_metal"], bevel=0.02, col=col)
        pbr.add_box(f"BillCounterLED_{idx}", (0.16, 0.04, 0.06), location=(tx - 0.72, ty - 0.04, 1.12), mat=mats["green_led"], col=col)
        # Strapped USD Cash Bundles
        for bi in range(4):
            pbr.add_box(f"UsdCashBundle_{idx}_{bi}", (0.20, 0.11, 0.07), location=(tx + 0.12 + bi * 0.24, ty - 0.16, 0.955), mat=mats["usd_green"], bevel=0.01, col=col)
        # Gold Bullion Lockbox Case & Bars on East counting table (M08 "The Miracle Wash"!)
        if idx == 1:
            pbr.add_box("BullionCase_Tray", (0.76, 0.48, 0.12), location=(tx + 0.42, ty + 0.22, 0.98), mat=mats["dark_metal"], bevel=0.02, col=col)
            for gi in range(3):
                pbr.add_box(f"GoldBullionBar_{gi}", (0.19, 0.095, 0.065), location=(tx + 0.20 + gi * 0.22, ty + 0.22, 1.055), mat=mats["gold"], bevel=0.015, col=col)

    # Heavy Steel Safe Shelving Racks along North rear vault wall (Y = cy + 3.35)
    for rx in (-3.6, -1.2, 1.2, 3.6):
        pbr.add_box(f"VaultSafeRackBack_{int(rx*10)}", (1.95, 0.08, 2.38), location=(rx, cy + 3.76, 1.19), mat=mats["dark_metal"], col=col)
        for px_off in (-0.94, 0.94):
            for py_off in (-0.42, 0.42):
                pbr.add_box(f"VaultSafePost_{int(rx*10)}_{int(px_off*10)}_{int(py_off*10)}", (0.06, 0.06, 2.38), location=(rx + px_off, cy + 3.35 + py_off, 1.19), mat=mats["dark_metal"], col=col)
        for sz in (0.18, 0.84, 1.50, 2.16):
            pbr.add_box(f"VaultSafeShelf_{int(rx*10)}_{int(sz*10)}", (1.92, 0.88, 0.05), location=(rx, cy + 3.35, sz), mat=mats["steel_brushed"], col=col)
        for bx in (-0.50, 0.50):
            pbr.add_box(f"Strongbox_{int(rx*10)}_{int(bx*10)}", (0.58, 0.48, 0.36), location=(rx + bx, cy + 3.32, 1.05), mat=mats["steel_brushed"], bevel=0.02, col=col)
            pbr.add_box(f"StrongboxGoldBar_{int(rx*10)}_{int(bx*10)}", (0.48, 0.38, 0.32), location=(rx + bx, cy + 3.32, 1.69), mat=mats["gold"], bevel=0.02, col=col)


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_AV_Booth_And_Vault")

    # Full REAL PolyHaven Photogrammetry PBR Material Library (concrete_raw, fabric_upholstery, wood_parquet, wood_weathered + d&b 30D & Yamaha CL)
    mats = {
        "concrete": pbr.make_fp07_pbr_mat("Mat_VaultConcrete", "concrete_raw", tint=(0.66, 0.67, 0.70), uv_scale=(1.1, 1.1, 1.0), roughness_mult=0.92, normal_strength=0.95, albedo_dim=384, normal_dim=256, rough_dim=128),
        "acoustic_fabric": pbr.make_acoustic_fabric_pbr_mat("Mat_AvAcousticFabric", tint=(0.065, 0.070, 0.085), size=256),
        "carpet": pbr.make_acoustic_carpet_pbr_mat("Mat_AvBoothCarpet", tint=(0.070, 0.074, 0.088), size=256),
        "timber_slats": pbr.make_acoustic_timber_mat("Mat_AvTimberSlats", size=384),
        "teak": pbr.make_rhodesian_teak_plank_pbr_mat("Mat_AvConsoleTeak", size=384),
        "dark_metal": pbr.make_brushed_metal_pbr_mat("Mat_RackDarkAnodized", (0.065, 0.070, 0.080), metallic=0.80, rough_base=0.34, size=192),
        "steel_brushed": pbr.make_brushed_metal_pbr_mat("Mat_VaultBrushedSteel", (0.58, 0.61, 0.65), metallic=0.90, rough_base=0.26, size=256),
        "chrome": pbr.make_solid_pbr_mat("Mat_ChromeHardware", (0.88, 0.90, 0.92), metallic=0.96, roughness=0.14),
        "glass": pbr.make_solid_pbr_mat("Mat_AvBoothGlass", (0.68, 0.84, 0.92), metallic=0.04, roughness=0.04, alpha=0.12, transmission=0.0, ior=1.12),
        "av_screen": pbr.make_emissive_graphic_mat("Mat_AvMultiviewScreen", pbr.generate_av_multiview_rgba(512, 256), emission_strength=2.6, roughness=0.16),
        "yamaha_screen": pbr.make_emissive_graphic_mat("Mat_YamahaCLScreen", pbr.generate_yamaha_cl_screen_rgba(384, 256), emission_strength=2.4, roughness=0.18),
        "dnb_30d_rack": pbr.make_emissive_graphic_mat("Mat_Dnb30DAmpRack", pbr.generate_dnb_30d_amp_rack_rgba(512, 512), emission_strength=1.45, roughness=0.34, metallic=0.25),
        "cyan_led": pbr.make_solid_pbr_mat("Mat_CyanStatusLED", (0.20, 0.92, 1.0), roughness=0.15, emission=(0.15, 0.85, 1.0), emission_strength=3.6),
        "green_led": pbr.make_solid_pbr_mat("Mat_GreenStatusLED", (0.18, 0.95, 0.42), roughness=0.15, emission=(0.12, 0.92, 0.35), emission_strength=3.6),
        "amber_led": pbr.make_solid_pbr_mat("Mat_AmberTapLED", (1.0, 0.72, 0.18), roughness=0.15, emission=(1.0, 0.65, 0.10), emission_strength=4.0),
        "red_emergency": pbr.make_solid_pbr_mat("Mat_VaultRedEmergency", (1.0, 0.12, 0.10), roughness=0.15, emission=(1.0, 0.08, 0.06), emission_strength=5.0),
        "usd_green": pbr.make_solid_pbr_mat("Mat_UsdCashBundle", (0.42, 0.54, 0.40), roughness=0.78),
        "gold": pbr.make_solid_pbr_mat("Mat_GoldBullion", (0.94, 0.76, 0.22), metallic=0.96, roughness=0.18),
    }

    build_elevated_av_booth(col, mats)
    build_backstage_counting_vault(col, mats)

    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_av_booth_and_vault.glb")
    pbr.audit_and_export_glb(out_glb)


if __name__ == "__main__":
    main()
