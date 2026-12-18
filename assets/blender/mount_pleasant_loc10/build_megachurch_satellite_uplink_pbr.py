#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Rooftop / Service-Yard Satellite Broadcast Uplink Station
& 350 kVA Standby Diesel Generator Pad.
Supports M28 (Public Burn broadcast hijack), S03_03 (Prophet's Lamb signal tap), & SYS-02 ZESA
12.0 s ATS switchover / 90.0 s contaminated-diesel sabotage.

Features:
  - Concrete equipment service pad + perimeter galvanized cable trays & yellow hazard bollards
  - 3.8m Parabolic Ku/C-Band Broadcast Satellite Dish built with curved parabolic radial ribs,
    backing truss hub, tripod feedhorn struts & Ku-band LNB waveguide transceiver
  - Galvanized steel lattice truss pedestal with azimuth/elevation motorized yoke & slewing ring
  - Weatherproof RF Encoder & Modulator Shelter w/ louvered HVAC intake, glowing RF status bay,
    waveguide bridge conduit & interactive signal tap junction box
  - 350 kVA Acoustic-Canopy Backup Diesel Generator on concrete plinth w/ exhaust stack,
    ATS switchgear kiosk & accessible diesel fuel fill cap (sabotagable!)

Exports: assets/models/mount_pleasant_loc10/megachurch_satellite_uplink.glb
"""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(__file__))
import pbr_materials_common as pbr


def build_parabolic_dish_assembly(col, base_loc, mats):
    """Detailed 3.8m parabolic Ku/C-band broadcast dish on galvanized steel truss pedestal."""
    bx, by, bz = base_loc
    # Concrete ballast anchor plinth
    pbr.add_box("SatDish_ConcretePlinth", (3.2, 3.2, 0.42), location=(bx, by, bz + 0.21), mat=mats["concrete"], bevel=0.04, uv_scale=0.30, col=col)

    # Galvanized steel lattice truss pedestal (2.6m tall, 4 corner legs + horizontal/diagonal braces)
    ped_h = 2.55
    for lx in (-0.65, 0.65):
        for ly in (-0.65, 0.65):
            pbr.add_cylinder(f"SatTrussLeg_{int(lx*10)}_{int(ly*10)}", 0.065, ped_h, 10, (bx + lx, by + ly, bz + 0.42 + ped_h * 0.5), mat=mats["galv_steel"], col=col)
    for hz in (0.95, 1.75, 2.55):
        pbr.add_box(f"SatTrussRingN_{int(hz*10)}", (1.42, 0.07, 0.07), location=(bx, by + 0.65, bz + hz), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"SatTrussRingS_{int(hz*10)}", (1.42, 0.07, 0.07), location=(bx, by - 0.65, bz + hz), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"SatTrussRingE_{int(hz*10)}", (0.07, 1.42, 0.07), location=(bx + 0.65, by, bz + hz), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"SatTrussRingW_{int(hz*10)}", (0.07, 1.42, 0.07), location=(bx - 0.65, by, bz + hz), mat=mats["galv_steel"], col=col)
    # Cross diagonal X-braces
    for side in (-1.0, 1.0):
        pbr.add_box(f"SatTrussDiagY_{'E' if side > 0 else 'W'}", (0.05, 1.85, 0.05), location=(bx + side * 0.65, by, bz + 1.75), rotation=(math.radians(42.0), 0.0, 0.0), mat=mats["galv_steel"], col=col)
        pbr.add_box(f"SatTrussDiagX_{'N' if side > 0 else 'S'}", (1.85, 0.05, 0.05), location=(bx, by + side * 0.65, bz + 1.75), rotation=(0.0, math.radians(-42.0), 0.0), mat=mats["galv_steel"], col=col)

    # Azimuth slewing ring & elevation motorized yoke
    hub_z = bz + 0.42 + ped_h + 0.35
    pbr.add_cylinder("SatMount_SlewRing", 0.52, 0.28, 18, (bx, by, hub_z - 0.16), mat=mats["dark_steel"], col=col)
    pbr.add_box("SatMount_ElevYoke", (0.85, 0.56, 0.68), location=(bx, by, hub_z + 0.25), mat=mats["dark_steel"], bevel=0.03, col=col)
    # Elevation jackscrew actuator piston
    pbr.add_cylinder("SatMount_Actuator", 0.065, 1.35, 10, (bx, by + 0.52, hub_z + 0.52), rotation=(math.radians(32.0), 0.0, 0.0), mat=mats["chrome"], col=col)

    # True Parabolic Reflector Dish (3.8m diameter, aimed skyward at 38 deg elevation toward equatorial orbit!)
    dish_center = Vector((bx, by, hub_z + 1.25))
    dish_rot = Euler((math.radians(52.0), 0.0, math.radians(-18.0)), "XYZ")
    rot_m = dish_rot.to_matrix().to_4x4()

    bm = bmesh.new()
    n_rings = 6
    n_segs = 24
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
    # Center fan
    for s_i in range(n_segs):
        bm.faces.new((center_v, ring_verts[0][s_i], ring_verts[0][(s_i + 1) % n_segs]))
    # Concentric dish panels
    for r_i in range(n_rings - 1):
        for s_i in range(n_segs):
            ns = (s_i + 1) % n_segs
            bm.faces.new((ring_verts[r_i][s_i], ring_verts[r_i + 1][s_i], ring_verts[r_i + 1][ns], ring_verts[r_i][ns]))
    # Solidify dish shell slightly so both front & back render cleanly in Godot
    bmesh.ops.solidify(bm, geom=list(bm.faces), thickness=0.055)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)

    mesh = bpy.data.meshes.new("SatDish_ParabolicReflector")
    bm.to_mesh(mesh)
    bm.free()
    dish_obj = bpy.data.objects.new("SatDish_ParabolicReflector", mesh)
    dish_obj.location = dish_center
    dish_obj.rotation_euler = dish_rot
    dish_obj.data.materials.append(mats["dish_white"])
    pbr.apply_box_uv(dish_obj, 0.4)
    pbr.set_smooth_by_angle(dish_obj)
    pbr.link_obj(dish_obj, col)

    # 8 Radial structural backing stiffening ribs + circular rim flange
    for r_idx in range(8):
        ang = (r_idx / 8.0) * math.tau
        local_pos = Vector((math.cos(ang) * 0.92, math.sin(ang) * 0.92, 0.14))
        wpos = dish_center + (rot_m.to_3x3() @ local_pos)
        rib_rot = (rot_m @ Euler((0.0, math.radians(-16.0), ang)).to_matrix().to_4x4()).to_euler()
        pbr.add_box(f"SatDish_BackRib_{r_idx}", (1.75, 0.05, 0.12), location=tuple(wpos), rotation=tuple(rib_rot), mat=mats["galv_steel"], col=col)

    # Tripod Feedhorn Struts + Focal-Point Ku-Band LNB Transceiver Assembly
    focal_local = Vector((0.0, 0.0, focal_len))
    focal_world = dish_center + (rot_m.to_3x3() @ focal_local)
    pbr.add_cylinder(
        "SatDish_FeedhornLNB",
        radius=0.14,
        radius2=0.08,
        depth=0.46,
        segments=14,
        location=tuple(focal_world),
        rotation=tuple(dish_rot),
        mat=mats["dark_steel"],
        col=col,
    )
    pbr.add_cylinder(
        "SatDish_FeedBeacon",
        radius=0.075,
        depth=0.09,
        segments=12,
        location=tuple(dish_center + (rot_m.to_3x3() @ Vector((0.0, 0.0, focal_len + 0.25)))),
        rotation=tuple(dish_rot),
        mat=mats["red_beacon"],
        col=col,
    )
    for f_i in range(3):
        ang = (f_i / 3.0) * math.tau + 0.4
        rim_local = Vector((math.cos(ang) * 1.48, math.sin(ang) * 1.48, (1.48 * 1.48) / (4.0 * focal_len)))
        rim_world = dish_center + (rot_m.to_3x3() @ rim_local)
        mid = (rim_world + focal_world) * 0.5
        vec = focal_world - rim_world
        q = Vector((0, 0, 1)).rotation_difference(vec.normalized())
        pbr.add_cylinder(
            f"SatDish_FeedStrut_{f_i}",
            radius=0.028,
            depth=vec.length,
            segments=8,
            location=tuple(mid),
            rotation=tuple(q.to_euler()),
            mat=mats["galv_steel"],
            col=col,
        )


def build_rf_encoder_shelter_and_genset(col, mats):
    """Weatherproof RF encoder cabinet, waveguide bridge, signal tap box & 350 kVA diesel backup genset."""
    # Main concrete service yard pad (15m W x 11m D)
    pbr.add_box("UplinkPad_ConcreteBase", (15.0, 11.0, 0.22), location=(0.0, 0.0, -0.11), mat=mats["concrete"], uv_scale=0.18, col=col)

    # RF Encoder & Satellite Modulator Equipment Shelter (East-North quadrant: X = +3.2, Y = +1.5)
    sx, sy = 3.2, 1.5
    pbr.add_box("RfShelter_MainCabinet", (3.6, 2.4, 2.55), location=(sx, sy, 1.275), mat=mats["shelter_grey"], bevel=0.04, uv_scale=0.25, col=col)
    pbr.add_box("RfShelter_RoofOverhang", (3.9, 2.7, 0.16), location=(sx, sy, 2.62), mat=mats["dark_steel"], bevel=0.03, col=col)
    # Recessed double access service doors + louver vents
    for side in (-1.0, 1.0):
        pbr.add_box(f"RfShelter_Door_{'E' if side > 0 else 'W'}", (1.28, 0.08, 2.05), location=(sx + side * 0.72, sy - 1.21, 1.08), mat=mats["galv_steel"], bevel=0.02, col=col)
        pbr.add_box(f"RfShelter_Handle_{'E' if side > 0 else 'W'}", (0.06, 0.10, 0.24), location=(sx + side * 0.18, sy - 1.27, 1.12), mat=mats["chrome"], col=col)
    # Side HVAC cooling unit mounted on East end of RF shelter
    pbr.add_box("RfShelter_HvacUnit", (0.62, 1.15, 1.35), location=(sx + 2.05, sy, 1.15), mat=mats["galv_steel"], bevel=0.03, col=col)
    # Glowing RF Signal Tap Junction Box on front-west corner (M28 / S03_03 objective!)
    pbr.add_box("RfSignalTap_Cabinet", (0.58, 0.34, 0.76), location=(sx - 1.42, sy - 1.32, 1.28), mat=mats["dark_steel"], bevel=0.02, col=col)
    pbr.add_box("RfSignalTap_StatusStrip", (0.42, 0.05, 0.12), location=(sx - 1.42, sy - 1.50, 1.46), mat=mats["cyan_led"], col=col)
    # Overhead steel waveguide cable bridge linking RF Shelter to Satellite Dish pedestal
    pbr.add_box("WaveguideBridge_Span", (5.2, 0.36, 0.14), location=(-0.1, 1.15, 2.35), mat=mats["galv_steel"], col=col)
    pbr.add_cylinder("WaveguideBridge_Post", 0.06, 2.35, 10, (-0.1, 1.15, 1.175), mat=mats["galv_steel"], col=col)

    # 350 kVA Acoustic-Canopy Backup Diesel Generator (South-East quadrant: X = +3.2, Y = -2.8)
    # Wired to SYS-02 ZESA 12s ATS switchover & 90s contaminated diesel sabotage!
    gx, gy = 3.2, -2.8
    pbr.add_box("Genset_ConcretePlinth", (4.4, 2.2, 0.26), location=(gx, gy, 0.13), mat=mats["concrete"], bevel=0.03, col=col)
    pbr.add_box("Genset_AcousticCanopy", (3.85, 1.65, 1.85), location=(gx, gy, 1.18), mat=mats["genset_yellow"], bevel=0.05, col=col)
    pbr.add_box("Genset_BaseSkid", (3.95, 1.72, 0.24), location=(gx, gy, 0.36), mat=mats["dark_steel"], bevel=0.02, col=col)
    # Exhaust silencer stack & rain flap
    pbr.add_cylinder("Genset_ExhaustStack", 0.11, 1.45, 12, (gx - 1.35, gy + 0.45, 2.75), mat=mats["dark_steel"], col=col)
    # Radiator louver grille on West face
    for li in range(5):
        pbr.add_box(f"Genset_Louver_{li}", (0.08, 1.15, 0.12), location=(gx - 1.94, gy, 0.72 + li * 0.22), mat=mats["dark_steel"], col=col)
    # Accessible Diesel Fuel Fill Neck & Cap (Sabotage target for 90s extended ZESA blackout!)
    pbr.add_cylinder("Genset_DieselFillNeck", 0.09, 0.26, 12, (gx + 1.55, gy - 0.88, 0.82), rotation=(math.radians(65.0), 0.0, 0.0), mat=mats["red_beacon"], col=col)
    # ATS Automatic Transfer Switch Cabinet beside genset
    pbr.add_box("Genset_AtsCabinet", (0.78, 0.52, 1.55), location=(gx + 2.55, gy + 0.2, 0.78), mat=mats["shelter_grey"], bevel=0.03, col=col)
    pbr.add_box("Genset_AtsStatusLED", (0.28, 0.05, 0.10), location=(gx + 2.55, gy - 0.08, 1.32), mat=mats["amber_led"], col=col)

    # Yellow & black perimeter hazard bollards protecting satellite dish & genset
    for bx, by in [(-5.6, -3.8), (-5.6, 3.8), (0.0, -4.6), (6.4, -4.6), (6.4, 3.8)]:
        pbr.add_cylinder(f"HazardBollard_{int(bx*10)}_{int(by*10)}", 0.09, 1.02, 10, (bx, by, 0.51), mat=mats["genset_yellow"], col=col)
        pbr.add_cylinder(f"HazardBollardCap_{int(bx*10)}_{int(by*10)}", 0.095, 0.14, 10, (bx, by, 0.96), mat=mats["dark_steel"], col=col)


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_Satellite_Uplink")

    mats = {
        "concrete": pbr.make_repo_pbr_mat("Mat_UplinkPadConcrete", "facades/modern_concrete", tint=(0.76, 0.75, 0.73), uv_scale=(1.2, 1.2, 1.0), roughness_mult=0.92),
        "galv_steel": pbr.make_solid_pbr_mat("Mat_GalvTrussSteel", (0.68, 0.71, 0.74), metallic=0.88, roughness=0.30),
        "dark_steel": pbr.make_solid_pbr_mat("Mat_UplinkDarkSteel", (0.10, 0.11, 0.13), metallic=0.75, roughness=0.40),
        "chrome": pbr.make_solid_pbr_mat("Mat_ActuatorChrome", (0.88, 0.90, 0.92), metallic=0.95, roughness=0.14),
        "dish_white": pbr.make_solid_pbr_mat("Mat_ParabolicDishCoat", (0.88, 0.89, 0.91), metallic=0.18, roughness=0.36),
        "shelter_grey": pbr.make_solid_pbr_mat("Mat_RfShelterEnamel", (0.52, 0.55, 0.58), metallic=0.32, roughness=0.48),
        "genset_yellow": pbr.make_solid_pbr_mat("Mat_GensetCaterpillarYellow", (0.84, 0.62, 0.12), metallic=0.38, roughness=0.42),
        "cyan_led": pbr.make_solid_pbr_mat("Mat_RfTapCyanLED", (0.18, 0.92, 1.0), roughness=0.15, emission=(0.14, 0.88, 1.0), emission_strength=3.8),
        "amber_led": pbr.make_solid_pbr_mat("Mat_AtsAmberLED", (1.0, 0.70, 0.16), roughness=0.15, emission=(1.0, 0.64, 0.10), emission_strength=3.6),
        "red_beacon": pbr.make_solid_pbr_mat("Mat_UplinkRedBeacon", (0.95, 0.14, 0.12), roughness=0.22, emission=(0.98, 0.10, 0.08), emission_strength=4.0),
    }

    build_parabolic_dish_assembly(col, (-3.4, 0.8, 0.0), mats)
    build_rf_encoder_shelter_and_genset(col, mats)

    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_satellite_uplink.glb")
    pbr.audit_and_export_glb(out_glb)


if __name__ == "__main__":
    main()
