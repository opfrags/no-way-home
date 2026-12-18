#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Rooftop / Service-Yard Satellite Broadcast Uplink Station
& 350 kVA Standby Diesel Generator Pad (v2 — Full Photorealistic PBR Upgrade).
Supports M28 (Public Burn broadcast hijack), S03_03 (Prophet's Lamb signal tap), & SYS-02 ZESA
12.0 s ATS switchover / 90.0 s contaminated-diesel sabotage.

Features:
  - Full PBR materials: Harare concrete pad, spangled hot-dip galvanized steel, brushed dark anodized steel,
    weathered industrial enamel (RF shelter, Caterpillar-yellow genset, dish coat), copper flex-waveguide & alpha-masked chain-link fence
  - 3.8m Parabolic Ku/C-Band Broadcast Satellite Dish with curved parabolic radial ribs, perimeter rim flange,
    motorized azimuth/elevation slewing yoke, jackscrew actuator, tripod feedhorn struts, corrugated Ku-band feedhorn & LNB,
    plus curved copper/brass waveguides & black coaxial runs into the overhead cable tray bridge!
  - Galvanized steel lattice truss tower pedestal w/ concrete anchor baseplates, diagonal X-bracing & maintenance ladder
  - Weatherproof RF Encoder & Modulator Shelter w/ louvered HVAC condenser, glowing RF status bay & M28/S03_03 signal tap box
  - 350 kVA Acoustic-Canopy Backup Diesel Generator on concrete plinth w/ exhaust muffler stack, ATS switchgear kiosk & sabotagable diesel fill cap
  - Galvanized diamond chain-link perimeter security fence w/ angled barbed-wire outriggers & WIDE OPEN access gate!

Exports: assets/models/mount_pleasant_loc10/megachurch_satellite_uplink.glb (<= 2.38 MB)
"""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(__file__))
import pbr_materials_common as pbr


def _add_swept_cable(col, name: str, points, radius: float, mat):
    """Build a smooth swept waveguide or coax conduit cable along 3D waypoints."""
    bm = bmesh.new()
    pbr._build_swept_tube_bmesh(bm, [Vector(p) for p in points], [radius] * len(points), n_radial=10, uv_v_scale=1.2)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat)
    pbr.set_smooth_by_angle(obj)
    return pbr.link_obj(obj, col)


def build_parabolic_dish_assembly(col, base_loc, mats):
    """Detailed 3.8m parabolic Ku/C-band broadcast dish on hot-dip galvanized steel lattice truss tower w/ waveguides."""
    bx, by, bz = base_loc
    # Concrete ballast anchor plinth + chamfered kerb collar
    pbr.add_box("SatDish_ConcretePlinth", (3.2, 3.2, 0.42), location=(bx, by, bz + 0.21), mat=mats["concrete"], bevel=0.04, uv_scale=0.30, col=col)

    # Hot-dip galvanized steel lattice truss pedestal (2.6m tall, flanged anchor baseplates, 4 legs, cross rings & X-braces)
    ped_h = 2.55
    for lx in (-0.65, 0.65):
        for ly in (-0.65, 0.65):
            pbr.add_box(f"SatTrussAnchorPlate_{int(lx*10)}_{int(ly*10)}", (0.28, 0.28, 0.04), location=(bx + lx, by + ly, bz + 0.44), mat=mats["galv_steel"], col=col)
            pbr.add_cylinder(f"SatTrussLeg_{int(lx*10)}_{int(ly*10)}", 0.068, ped_h, 12, (bx + lx, by + ly, bz + 0.42 + ped_h * 0.5), mat=mats["galv_steel"], col=col)
    for hz in (0.95, 1.75, 2.55, 2.95):
        pbr.add_box(f"SatTrussRingN_{int(hz*10)}", (1.42, 0.07, 0.07), location=(bx, by + 0.65, bz + hz), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"SatTrussRingS_{int(hz*10)}", (1.42, 0.07, 0.07), location=(bx, by - 0.65, bz + hz), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"SatTrussRingE_{int(hz*10)}", (0.07, 1.42, 0.07), location=(bx + 0.65, by, bz + hz), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"SatTrussRingW_{int(hz*10)}", (0.07, 1.42, 0.07), location=(bx - 0.65, by, bz + hz), mat=mats["galv_steel"], col=col)
    # Cross diagonal X-braces on all 4 faces across 2 tiers
    for tz in (1.35, 2.15):
        for side in (-1.0, 1.0):
            s_tag = "P" if side > 0 else "N"
            pbr.add_box(f"SatTrussDiagY1_{int(tz*10)}_{s_tag}", (0.045, 1.50, 0.045), location=(bx + side * 0.65, by, bz + tz), rotation=(math.radians(32.0), 0.0, 0.0), mat=mats["galv_steel"], col=col)
            pbr.add_box(f"SatTrussDiagY2_{int(tz*10)}_{s_tag}", (0.045, 1.50, 0.045), location=(bx + side * 0.65, by, bz + tz), rotation=(math.radians(-32.0), 0.0, 0.0), mat=mats["galv_steel"], col=col)
            pbr.add_box(f"SatTrussDiagX1_{int(tz*10)}_{s_tag}", (1.50, 0.045, 0.045), location=(bx, by + side * 0.65, bz + tz), rotation=(0.0, math.radians(32.0), 0.0), mat=mats["galv_steel"], col=col)
            pbr.add_box(f"SatTrussDiagX2_{int(tz*10)}_{s_tag}", (1.50, 0.045, 0.045), location=(bx, by + side * 0.65, bz + tz), rotation=(0.0, math.radians(-32.0), 0.0), mat=mats["galv_steel"], col=col)
    # Galvanized steel maintenance climbing ladder on West face of pedestal
    for ly_off in (-0.22, 0.22):
        pbr.add_cylinder(f"SatLadderRail_{int(ly_off*100)}", 0.022, ped_h, 8, (bx - 0.80, by + ly_off, bz + 0.42 + ped_h * 0.5), mat=mats["galv_steel"], col=col)
    for rung_i in range(7):
        rz = bz + 0.65 + rung_i * 0.36
        pbr.add_cylinder(f"SatLadderRung_{rung_i}", 0.015, 0.46, 8, (bx - 0.80, by, rz), rotation=(math.radians(90.0), 0.0, 0.0), mat=mats["galv_steel"], col=col)

    # Azimuth slewing ring, motorized elevation yoke & jackscrew actuator
    hub_z = bz + 0.42 + ped_h + 0.35
    pbr.add_box("SatMount_TopDeckPlate", (1.55, 1.55, 0.08), location=(bx, by, hub_z - 0.34), mat=mats["galv_steel"], bevel=0.02, col=col)
    pbr.add_cylinder("SatMount_SlewRing", 0.54, 0.28, 20, (bx, by, hub_z - 0.16), mat=mats["dark_steel"], col=col)
    pbr.add_box("SatMount_ElevYoke", (0.88, 0.58, 0.72), location=(bx, by, hub_z + 0.25), mat=mats["dark_steel"], bevel=0.03, col=col)
    pbr.add_cylinder("SatMount_ActuatorCylinder", 0.085, 0.85, 12, (bx, by + 0.44, hub_z + 0.34), rotation=(math.radians(32.0), 0.0, 0.0), mat=mats["dark_steel"], col=col)
    pbr.add_cylinder("SatMount_ActuatorRod", 0.048, 0.95, 12, (bx, by + 0.64, hub_z + 0.68), rotation=(math.radians(32.0), 0.0, 0.0), mat=mats["chrome"], col=col)

    # True Parabolic Reflector Dish (3.8m diameter, aimed skyward at 38 deg elevation toward equatorial orbit!)
    dish_center = Vector((bx, by, hub_z + 1.25))
    dish_rot = Euler((math.radians(52.0), 0.0, math.radians(-18.0)), "XYZ")
    rot_m = dish_rot.to_matrix().to_4x4()

    bm = bmesh.new()
    n_rings = 7
    n_segs = 28
    radius_max = 1.92
    focal_len = 1.48
    ring_verts = []
    center_v = bm.verts.new(Vector((0.0, 0.0, 0.0)))
    for r_i in range(1, n_rings + 1):
        rad = radius_max * (r_i / float(n_rings))
        z_parab = (rad * rad) / (4.0 * focal_len)
        row = []
        for s_i in range(n_segs):
            ang = (s_i / float(n_segs)) * math.tau
            row.append(bm.verts.new(Vector((math.cos(ang) * rad, math.sin(ang) * rad, z_parab))))
        ring_verts.append(row)
    for s_i in range(n_segs):
        bm.faces.new((center_v, ring_verts[0][s_i], ring_verts[0][(s_i + 1) % n_segs]))
    for r_i in range(n_rings - 1):
        for s_i in range(n_segs):
            ns = (s_i + 1) % n_segs
            bm.faces.new((ring_verts[r_i][s_i], ring_verts[r_i + 1][s_i], ring_verts[r_i + 1][ns], ring_verts[r_i][ns]))
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.055)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new("SatDish_ParabolicReflector")
    bm.to_mesh(mesh)
    bm.free()
    dish_obj = bpy.data.objects.new("SatDish_ParabolicReflector", mesh)
    dish_obj.location = dish_center
    dish_obj.rotation_euler = dish_rot
    dish_obj.data.materials.append(mats["dish_white"])
    pbr.apply_box_uv(dish_obj, 0.45)
    pbr.set_smooth_by_angle(dish_obj)
    pbr.link_obj(dish_obj, col)

    # 8 Radial structural backing ribs + rear mounting hub drum
    hub_back_world = dish_center + (rot_m.to_3x3() @ Vector((0.0, 0.0, -0.18)))
    pbr.add_cylinder("SatDish_BackHubDrum", 0.58, 0.26, 20, tuple(hub_back_world), rotation=tuple(dish_rot), mat=mats["galv_steel"], col=col)
    for r_idx in range(8):
        ang = (r_idx / 8.0) * math.tau
        local_pos = Vector((math.cos(ang) * 0.94, math.sin(ang) * 0.94, 0.14))
        wpos = dish_center + (rot_m.to_3x3() @ local_pos)
        rib_rot = (rot_m @ Euler((0.0, math.radians(-16.0), ang)).to_matrix().to_4x4()).to_euler()
        pbr.add_box(f"SatDish_BackRib_{r_idx}", (1.76, 0.055, 0.13), location=tuple(wpos), rotation=tuple(rib_rot), mat=mats["galv_steel"], col=col)

    # Tripod Feedhorn Struts + Corrugated Ku/C-Band Feedhorn, BUC Transceiver & Red Aircraft Obstruction Beacon
    focal_local = Vector((0.0, 0.0, focal_len))
    focal_world = dish_center + (rot_m.to_3x3() @ focal_local)
    pbr.add_cylinder("SatDish_FeedhornCore", 0.14, 0.44, 16, tuple(focal_world), rotation=tuple(dish_rot), radius2=0.075, mat=mats["dark_steel"], col=col)
    pbr.add_cylinder("SatDish_FeedWaveguideCollar", 0.11, 0.14, 16, tuple(dish_center + (rot_m.to_3x3() @ Vector((0.0, 0.0, focal_len - 0.18)))), rotation=tuple(dish_rot), mat=mats["copper_waveguide"], col=col)
    pbr.add_box("SatDish_KuBandBUC", (0.24, 0.20, 0.28), location=tuple(dish_center + (rot_m.to_3x3() @ Vector((0.14, 0.0, focal_len + 0.12)))), rotation=tuple(dish_rot), mat=mats["galv_steel"], bevel=0.02, col=col)
    pbr.add_cylinder("SatDish_FeedBeacon", 0.072, 0.09, 12, tuple(dish_center + (rot_m.to_3x3() @ Vector((0.0, 0.0, focal_len + 0.26)))), rotation=tuple(dish_rot), mat=mats["red_beacon"], col=col)
    for f_i in range(3):
        ang = (f_i / 3.0) * math.tau + 0.4
        rim_local = Vector((math.cos(ang) * 1.48, math.sin(ang) * 1.48, (1.48 * 1.48) / (4.0 * focal_len)))
        rim_world = dish_center + (rot_m.to_3x3() @ rim_local)
        mid = (rim_world + focal_world) * 0.5
        vec = focal_world - rim_world
        q = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        pbr.add_cylinder(f"SatDish_FeedStrut_{f_i}", 0.028, vec.length, 8, tuple(mid), rotation=tuple(q.to_euler()), mat=mats["galv_steel"], col=col)

    # Curved Copper Flex-Waveguide & Twin Heavy Black Coaxial Runs routing from dish rear hub down into the overhead cable tray bridge!
    _add_swept_cable(
        col,
        "SatDish_CopperWaveguideRun",
        [
            tuple(hub_back_world),
            (bx + 0.35, by + 0.25, hub_z + 0.55),
            (bx + 0.55, by + 0.45, 2.55),
            (bx + 1.15, 1.15, 2.44),
            (2.2, 1.15, 2.44),
        ],
        radius=0.036,
        mat=mats["copper_waveguide"],
    )
    _add_swept_cable(
        col,
        "SatDish_CoaxFeedRun",
        [
            tuple(hub_back_world + Vector((0.0, -0.14, -0.06))),
            (bx + 0.38, by + 0.10, hub_z + 0.42),
            (bx + 0.62, by + 0.32, 2.48),
            (bx + 1.20, 1.05, 2.42),
            (2.2, 1.05, 2.42),
        ],
        radius=0.026,
        mat=mats["dark_steel"],
    )


def build_rf_encoder_shelter_genset_and_fence(col, mats):
    """Concrete equipment pad, RF encoder shelter, 350 kVA diesel genset & galvanized chain-link perimeter security fence w/ OPEN gate."""
    # Main concrete service yard pad (15m W x 11m D) + chamfered concrete perimeter kerb
    pbr.add_box("UplinkPad_ConcreteBase", (15.0, 11.0, 0.22), location=(0.0, 0.0, -0.11), mat=mats["concrete"], bevel=0.03, uv_scale=0.18, col=col)
    pbr.add_box("UplinkPad_GravelApron", (16.4, 12.4, 0.08), location=(0.0, 0.0, -0.22), mat=mats["asphalt"], uv_scale=0.14, col=col)

    # RF Encoder & Satellite Modulator Equipment Shelter (East-North quadrant: X = +3.2, Y = +1.5)
    sx, sy = 3.2, 1.5
    pbr.add_box("RfShelter_MainCabinet", (3.6, 2.4, 2.55), location=(sx, sy, 1.275), mat=mats["shelter_grey"], bevel=0.04, uv_scale=0.25, col=col)
    pbr.add_box("RfShelter_RoofOverhang", (3.92, 2.72, 0.16), location=(sx, sy, 2.62), mat=mats["dark_steel"], bevel=0.03, col=col)
    pbr.add_box("RfShelter_BaseSkirt", (3.68, 2.48, 0.14), location=(sx, sy, 0.07), mat=mats["dark_steel"], col=col)
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        pbr.add_box(f"RfShelter_Door_{s_tag}", (1.28, 0.08, 2.05), location=(sx + side * 0.72, sy - 1.21, 1.08), mat=mats["galv_steel"], bevel=0.02, col=col)
        pbr.add_box(f"RfShelter_Handle_{s_tag}", (0.06, 0.10, 0.24), location=(sx + side * 0.18, sy - 1.27, 1.12), mat=mats["chrome"], col=col)
        # Door louver intake vents
        for lv in range(4):
            pbr.add_box(f"RfShelter_DoorLouver_{s_tag}_{lv}", (0.72, 0.05, 0.05), location=(sx + side * 0.72, sy - 1.25, 0.42 + lv * 0.09), mat=mats["dark_steel"], col=col)
    # Side HVAC condenser unit w/ dark fan grille on East end
    pbr.add_box("RfShelter_HvacUnit", (0.62, 1.15, 1.35), location=(sx + 2.05, sy, 1.15), mat=mats["galv_steel"], bevel=0.03, col=col)
    pbr.add_cylinder("RfShelter_HvacFanGrille", 0.34, 0.06, 16, (sx + 2.36, sy, 1.32), rotation=(0.0, math.radians(90.0), 0.0), mat=mats["dark_steel"], col=col)
    # Glowing RF Signal Tap Junction Box on front-west corner (M28 / S03_03 objective!)
    pbr.add_box("RfSignalTap_Cabinet", (0.58, 0.34, 0.76), location=(sx - 1.42, sy - 1.32, 1.28), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box("RfSignalTap_StatusStrip", (0.42, 0.05, 0.12), location=(sx - 1.42, sy - 1.50, 1.46), mat=mats["cyan_led"], col=col)
    # Overhead hot-dip galvanized waveguide cable tray bridge linking RF Shelter to Dish pedestal
    pbr.add_box("WaveguideBridge_Span", (5.4, 0.42, 0.14), location=(-0.1, 1.15, 2.35), mat=mats["galv_steel"], bevel=0.02, col=col)
    for dy_rail in (-0.20, 0.20):
        pbr.add_box(f"WaveguideBridge_SideRail_{int(dy_rail*100)}", (5.4, 0.04, 0.14), location=(-0.1, 1.15 + dy_rail, 2.44), mat=mats["galv_steel"], col=col)
    pbr.add_cylinder("WaveguideBridge_Post", 0.06, 2.35, 10, (-0.1, 1.15, 1.175), mat=mats["galv_steel"], col=col)

    # 350 kVA Acoustic-Canopy Backup Diesel Generator (South-East quadrant: X = +3.2, Y = -2.8)
    gx, gy = 3.2, -2.8
    pbr.add_box("Genset_ConcretePlinth", (4.4, 2.2, 0.26), location=(gx, gy, 0.13), mat=mats["concrete"], bevel=0.03, col=col)
    pbr.add_box("Genset_BaseSkid", (3.98, 1.74, 0.26), location=(gx, gy, 0.38), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box("Genset_AcousticCanopy", (3.85, 1.65, 1.85), location=(gx, gy, 1.20), mat=mats["genset_yellow"], bevel=0.05, uv_scale=0.30, col=col)
    # Side acoustic maintenance access doors & chrome T-handles
    for d_i, dx_off in enumerate((-1.05, 0.0, 1.05)):
        pbr.add_box(f"Genset_AccessDoor_{d_i}", (0.88, 0.04, 1.38), location=(gx + dx_off, gy - 0.83, 1.22), mat=mats["genset_yellow"], bevel=0.015, col=col)
        pbr.add_box(f"Genset_DoorLatch_{d_i}", (0.10, 0.06, 0.14), location=(gx + dx_off + 0.30, gy - 0.86, 1.20), mat=mats["chrome"], col=col)
    # Exhaust muffler cylinder + curved rain-cap stack
    pbr.add_cylinder("Genset_ExhaustMuffler", 0.18, 0.72, 14, (gx - 1.35, gy + 0.45, 2.32), mat=mats["dark_steel"], col=col)
    pbr.add_cylinder("Genset_ExhaustStack", 0.095, 1.15, 12, (gx - 1.35, gy + 0.45, 3.05), mat=mats["dark_steel"], col=col)
    pbr.add_cylinder("Genset_ExhaustCap", 0.12, 0.04, 12, (gx - 1.35, gy + 0.45, 3.66), rotation=(math.radians(18.0), 0.0, 0.0), mat=mats["chrome"], col=col)
    # Radiator intake louver grille on West face
    for li in range(5):
        pbr.add_box(f"Genset_Louver_{li}", (0.08, 1.18, 0.12), location=(gx - 1.94, gy, 0.74 + li * 0.22), mat=mats["dark_steel"], col=col)
    # Accessible Diesel Fuel Fill Neck & Red Cap (Sabotage target for 90s extended ZESA blackout!)
    pbr.add_cylinder("Genset_DieselFillNeck", 0.095, 0.28, 12, (gx + 1.55, gy - 0.88, 0.82), rotation=(math.radians(65.0), 0.0, 0.0), mat=mats["red_beacon"], col=col)
    # ATS Automatic Transfer Switch Cabinet beside genset
    pbr.add_box("Genset_AtsCabinet", (0.78, 0.52, 1.55), location=(gx + 2.55, gy + 0.2, 0.78), mat=mats["shelter_grey"], bevel=0.03, col=col)
    pbr.add_box("Genset_AtsStatusLED", (0.28, 0.05, 0.10), location=(gx + 2.55, gy - 0.08, 1.32), mat=mats["amber_led"], col=col)

    # Yellow & black perimeter hazard bollards
    for bx, by in [(-5.6, -3.8), (-5.6, 3.8), (0.0, -4.6), (6.4, -4.6), (6.4, 3.8)]:
        pbr.add_cylinder(f"HazardBollard_{int(bx*10)}_{int(by*10)}", 0.09, 1.02, 10, (bx, by, 0.51), mat=mats["genset_yellow"], col=col)
        pbr.add_cylinder(f"HazardBollardCap_{int(bx*10)}_{int(by*10)}", 0.095, 0.14, 10, (bx, by, 0.96), mat=mats["dark_steel"], col=col)

    # Perimeter Galvanized Chain-Link Security Fence (X = ±7.35, Y = ±5.35, H = 2.4m) with WIDE OPEN 3.8m South-West entry gate!
    fx_max, fy_max, fh = 7.35, 5.35, 2.35
    fence_segments = [
        # North continuous fence (Y = +5.35)
        ("FenceN", (-fx_max, fy_max), (fx_max, fy_max), 5),
        # East continuous fence (X = +7.35)
        ("FenceE", (fx_max, -fy_max), (fx_max, fy_max), 4),
        # West continuous fence (X = -7.35)
        ("FenceW", (-fx_max, -fy_max), (-fx_max, fy_max), 4),
        # South fence split leaving WIDE OPEN 4.4m walkable vehicle/pedestrian gate at X in [-3.4, +1.0]!
        ("FenceS_West", (-fx_max, -fy_max), (-3.4, -fy_max), 2),
        ("FenceS_East", (1.0, -fy_max), (fx_max, -fy_max), 3),
    ]
    for tag, p0_xy, p1_xy, n_bays in fence_segments:
        p0 = Vector((p0_xy[0], p0_xy[1], 0.0))
        p1 = Vector((p1_xy[0], p1_xy[1], 0.0))
        seg_v = p1 - p0
        seg_len = seg_v.length
        yaw = math.atan2(seg_v.y, seg_v.x)
        mid = (p0 + p1) * 0.5
        # Top & bottom galvanized horizontal fence rails
        pbr.add_box(f"{tag}_TopRail", (seg_len, 0.048, 0.048), location=(mid.x, mid.y, fh), rotation=(0.0, 0.0, yaw), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"{tag}_MidRail", (seg_len, 0.036, 0.036), location=(mid.x, mid.y, fh * 0.52), rotation=(0.0, 0.0, yaw), mat=mats["galv_steel"], col=col)
        # Galvanized fence posts + angled barbed-wire security outrigger arms
        for bi in range(n_bays + 1):
            t = bi / float(n_bays)
            pos = p0.lerp(p1, t)
            pbr.add_cylinder(f"{tag}_Post_{bi}", 0.038, fh + 0.12, 8, (pos.x, pos.y, (fh + 0.12) * 0.5), mat=mats["galv_steel"], col=col)
            # Angled top security outrigger arm
            pbr.add_cylinder(f"{tag}_Outrigger_{bi}", 0.020, 0.45, 6, (pos.x, pos.y, fh + 0.24), rotation=(math.radians(38.0), 0.0, yaw), mat=mats["galv_steel"], col=col)
        # Alpha-masked diamond chain-link mesh panels (1 quad per bay for crisp tiling!)
        bay_w = seg_len / float(n_bays)
        for bi in range(n_bays):
            bmid = p0.lerp(p1, (bi + 0.5) / float(n_bays))
            pbr.add_uv_quad(f"{tag}_Mesh_{bi}", width=bay_w, height=fh - 0.08, location=(bmid.x, bmid.y, fh * 0.5), rotation=(0.0, 0.0, yaw), mat=mats["chainlink"], col=col)

    # Swung-open heavy galvanized steel gate leaf parked cleanly out of entry path (at X = -3.4, Y = -5.35, swung outward -105 deg!)
    gate_ang = math.radians(-105.0)
    gx_h, gy_h = -3.4, -fy_max
    gmid_x = gx_h + math.cos(gate_ang) * 1.15
    gmid_y = gy_h + math.sin(gate_ang) * 1.15
    pbr.add_box("SecurityGate_TopBar", (2.3, 0.055, 0.055), location=(gmid_x, gmid_y, fh), rotation=(0.0, 0.0, gate_ang), mat=mats["galv_steel"], col=col)
    pbr.add_box("SecurityGate_BotBar", (2.3, 0.055, 0.055), location=(gmid_x, gmid_y, 0.18), rotation=(0.0, 0.0, gate_ang), mat=mats["galv_steel"], col=col)
    pbr.add_uv_quad("SecurityGate_Mesh", width=2.25, height=fh - 0.22, location=(gmid_x, gmid_y, fh * 0.52), rotation=(0.0, 0.0, gate_ang), mat=mats["chainlink"], col=col)


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_Satellite_Uplink")

    # Full REAL PolyHaven Photogrammetry PBR Material Library (concrete_raw, asphalt_worn, corrugated_metal + spangled galv steel & copper waveguide)
    mats = {
        "concrete": pbr.make_fp07_pbr_mat("Mat_UplinkPadConcrete", "concrete_raw", tint=(0.76, 0.75, 0.72), uv_scale=(1.1, 1.1, 1.0), roughness_mult=0.92, normal_strength=0.95, albedo_dim=384, normal_dim=256, rough_dim=128),
        "asphalt": pbr.make_fp07_pbr_mat("Mat_UplinkApronAsphalt", "asphalt_worn", tint=(0.62, 0.62, 0.64), uv_scale=(1.3, 1.3, 1.0), roughness_mult=0.94, normal_strength=1.0, albedo_dim=384, normal_dim=256, rough_dim=128),
        "galv_steel": pbr.make_galvanized_steel_pbr_mat("Mat_HotDipGalvSteel", size=256),
        "dark_steel": pbr.make_brushed_metal_pbr_mat("Mat_UplinkDarkSteel", (0.09, 0.10, 0.12), metallic=0.80, rough_base=0.36, size=192),
        "chrome": pbr.make_solid_pbr_mat("Mat_ActuatorChrome", (0.88, 0.90, 0.92), metallic=0.95, roughness=0.14),
        "copper_waveguide": pbr.make_brushed_metal_pbr_mat("Mat_CopperWaveguide", (0.80, 0.44, 0.22), metallic=0.92, rough_base=0.28, size=192),
        "dish_white": pbr.make_industrial_enamel_pbr_mat("Mat_ParabolicDishCoat", (0.86, 0.87, 0.89), metallic=0.14, rough_base=0.36, size=256),
        "shelter_grey": pbr.make_industrial_enamel_pbr_mat("Mat_RfShelterEnamel", (0.48, 0.52, 0.56), metallic=0.26, rough_base=0.46, size=256),
        "genset_yellow": pbr.make_industrial_enamel_pbr_mat("Mat_GensetCaterpillarYellow", (0.82, 0.58, 0.10), metallic=0.28, rough_base=0.40, size=256),
        "chainlink": pbr.make_alpha_leaf_card_mat("Mat_GalvChainlinkFence", pbr.generate_chainlink_fence_rgba(256), roughness=0.35),
        "cyan_led": pbr.make_solid_pbr_mat("Mat_RfTapCyanLED", (0.18, 0.92, 1.0), roughness=0.15, emission=(0.14, 0.88, 1.0), emission_strength=3.8),
        "amber_led": pbr.make_solid_pbr_mat("Mat_AtsAmberLED", (1.0, 0.70, 0.16), roughness=0.15, emission=(1.0, 0.64, 0.10), emission_strength=3.6),
        "red_beacon": pbr.make_solid_pbr_mat("Mat_UplinkRedBeacon", (0.95, 0.14, 0.12), roughness=0.22, emission=(0.98, 0.10, 0.08), emission_strength=4.0),
    }

    build_parabolic_dish_assembly(col, (-3.4, 0.8, 0.0), mats)
    build_rf_encoder_shelter_genset_and_fence(col, mats)

    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_satellite_uplink.glb")
    pbr.audit_and_export_glb(out_glb)


if __name__ == "__main__":
    main()
