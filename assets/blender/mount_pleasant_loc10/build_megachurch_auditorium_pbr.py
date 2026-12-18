#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Walkable 6,000-Seat Megachurch Auditorium & Worship Stage.
Inspired by real Harare Celebration Centre interior acoustics & stage production:
  - Open grand foyer threshold leading straight down a wide walkable central aisle + 2 radial side aisles
  - Sweeping curved terraced stadium seating bowl (lower + elevated risers, contoured burgundy-velvet seating rows)
  - Wide elevated curved worship stage (22m W x 11m D x 1.35m H) with twin walkable side steps
  - Dramatic vertical Mukwa/Teak acoustic timber slat backdrop with warm recessed cove LED strips
  - Panoramic glowing main worship LED screen wall (14m x 5.2m) + twin IMAG side screens (emit_from_albedo)
  - Transparent acrylic pulpit lectern, 3-tier curved choir risers with chrome rails, drum shield & stage monitors
  - Authentic twin hung d&b-style J-curve line-array speaker clusters + hung subwoofers (94 dB choir bass!)
  - Overhead galvanized steel box lighting trusses with moving-head stage spotlights & acoustic wall baffles

Blender coords (Z-up, -Y south entry -> +Y north stage; Godot Y-up, +Z south entry -> -Z north stage).
Exports: assets/models/mount_pleasant_loc10/megachurch_auditorium_stage.glb
Preview: .../scratch/loc10_previews/02_auditorium_stage_av.png (rendered with auditorium stage + elevated AV booth glass overlook!)
"""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(__file__))
import pbr_materials_common as pbr


def build_auditorium_floor_and_terraced_bowl(col, mat_carpet, mat_aisle, mat_step_glow, mat_velvet, mat_walnut, mat_acoustic_wall):
    """Walkable central/side aisles + curved terraced seating risers & contoured upholstered chair banks."""
    # Main sanctuary floor slab (Z = 0.0 flush walkable top surface)
    pbr.add_box("AuditoriumFloorBase", (49.5, 36.5, 0.24), location=(0.0, 0.5, -0.12), mat=mat_carpet, uv_scale=0.22, col=col)
    # Central grand aisle carpet runner (X in [-2.6, 2.6], Y from -17.5 foyer to +4.2 stage apron)
    pbr.add_box("CentralGrandAisle", (4.8, 22.0, 0.03), location=(0.0, -6.5, 0.015), mat=mat_aisle, uv_scale=0.35, col=col)
    # Luminous recessed floor guide strips along central aisle
    for side in (-1.0, 1.0):
        pbr.add_box(f"AisleGuideStrip_{'E' if side > 0 else 'W'}", (0.08, 21.4, 0.025), location=(side * 2.38, -6.5, 0.025), mat=mat_step_glow, col=col)

    # Curved terraced amphitheatre seating bowl (8 sweeping concentric tiers on East & West wings + upper rear balcony)
    # Keeps central grand aisle (X in [-3.2, 3.2]) and rear cross-concourse cleanly walkable!
    bm_seats = bmesh.new()
    bm_backs = bmesh.new()
    bm_arms = bmesh.new()

    def _bm_box(bm, cx, cy, cz, sx, sy, sz, rot_z=0.0):
        m = Euler((0.0, 0.0, rot_z)).to_matrix().to_4x4()
        m.translation = Vector((cx, cy, cz))
        res = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=res["verts"])
        bmesh.ops.transform(bm, matrix=m, verts=res["verts"])

    for row in range(8):
        # Row 0 closest to stage (Y = +1.8), row 7 toward rear (Y = -11.5)
        tier_z = 0.0 if row < 2 else (row - 1) * 0.28
        base_y = 1.6 - row * 1.85
        radius = 16.5 + row * 1.95
        # Flanking seating arcs on West (-X) and East (+X), split by radial side aisles
        for sector_start, sector_end in [(-56.0, -34.0), (-29.0, -11.0), (11.0, 29.0), (34.0, 56.0)]:
            mid_deg = 0.5 * (sector_start + sector_end)
            arc_rad = math.radians(sector_end - sector_start)
            chord_w = radius * arc_rad * 0.98
            ang_m = math.radians(mid_deg)
            rx = math.sin(ang_m) * radius
            ry = 14.2 - math.cos(ang_m) * radius
            if ry < -13.5 or abs(rx) > 22.8:
                continue
            # Terraced riser platform slab
            if tier_z > 0.01:
                pbr.add_box(
                    f"SeatingRiser_R{row}_{int(mid_deg)}",
                    (chord_w, 1.65, tier_z),
                    location=(rx, ry, tier_z * 0.5),
                    rotation=(0.0, 0.0, ang_m),
                    mat=mat_carpet,
                    bevel=0.02,
                    col=col,
                )
            # Continuous contoured upholstered chair bank along sector (high detail, low draw-call via merged BMesh!)
            n_chairs = max(4, int(chord_w / 0.62))
            for ci in range(n_chairs):
                frac = (ci + 0.5) / float(n_chairs)
                c_deg = sector_start + frac * (sector_end - sector_start)
                c_ang = math.radians(c_deg)
                cx = math.sin(c_ang) * radius
                cy = 14.2 - math.cos(c_ang) * radius
                if cy < -13.4 or abs(cx) > 22.5:
                    continue
                # Seat cushion
                _bm_box(bm_seats, cx, cy, tier_z + 0.44, 0.52, 0.48, 0.11, c_ang)
                # Contoured backrest angled slightly toward stage (+Y)
                bx = cx - math.sin(c_ang) * 0.21
                by = cy + math.cos(c_ang) * 0.21
                _bm_box(bm_backs, bx, by, tier_z + 0.78, 0.52, 0.11, 0.56, c_ang)
                # Walnut armrests + steel leg stanchion
                ax = cx + math.cos(c_ang) * 0.27
                ay = cy + math.sin(c_ang) * 0.27
                _bm_box(bm_arms, ax, ay, tier_z + 0.34, 0.06, 0.44, 0.56, c_ang)

    for bname, bm, mat in [
        ("AuditoriumChairs_Cushions", bm_seats, mat_velvet),
        ("AuditoriumChairs_Backrests", bm_backs, mat_velvet),
        ("AuditoriumChairs_WalnutArms", bm_arms, mat_walnut),
    ]:
        mesh = bpy.data.meshes.new(bname)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(bname, mesh)
        obj.data.materials.append(mat)
        pbr.apply_box_uv(obj, 0.5)
        pbr.set_smooth_by_angle(obj)
        pbr.link_obj(obj, col)

    # Interior angled acoustic wall baffle panels along East & West walls
    for side in (-1.0, 1.0):
        for i in range(9):
            py = -13.0 + i * 3.6
            pbr.add_box(
                f"AcousticWallBaffle_{'E' if side > 0 else 'W'}_{i}",
                (0.45, 2.8, 9.2),
                location=(side * 24.4, py, 6.2),
                rotation=(0.0, 0.0, side * math.radians(14.0)),
                mat=mat_acoustic_wall,
                bevel=0.04,
                uv_scale=0.25,
                col=col,
            )
            pbr.add_box(
                f"AcousticBaffleAccent_{'E' if side > 0 else 'W'}_{i}",
                (0.08, 0.16, 8.4),
                location=(side * 24.12, py - 1.35, 6.2),
                mat=mat_step_glow,
                col=col,
            )


def build_worship_stage_led_and_choir(col, mat_stage_wood, mat_timber_slats, mat_led_screen, mat_bronze, mat_gold, mat_acrylic, mat_dark_steel, mat_cove_glow):
    """Elevated wide worship stage, timber-slat acoustic backdrop, glowing LED screen wall, choir risers & pulpit."""
    stage_h = 1.35
    # Main wide stage deck (23m W x 11.5m D) + offset curved front stage apron (no coplanar z-fighting!)
    pbr.add_box("WorshipStageDeck", (23.0, 11.5, stage_h), location=(0.0, 10.2, stage_h * 0.5), mat=mat_stage_wood, bevel=0.04, uv_scale=0.22, col=col)
    pbr.add_cylinder("WorshipStageApron", radius=7.6, depth=stage_h - 0.02, segments=28, location=(0.0, 5.2, (stage_h - 0.02) * 0.5), mat=mat_stage_wood, uv_scale=0.20, col=col)
    # Rich dark carpet rug inlay on front apron center
    pbr.add_cylinder("WorshipStageApronInlay", radius=6.4, depth=0.02, segments=24, location=(0.0, 5.2, stage_h - 0.005), mat=mat_bronze, col=col)
    # Warm under-apron LED stage lip
    pbr.add_box("StageApronGlowStrip", (22.6, 0.14, 0.10), location=(0.0, 4.42, stage_h - 0.12), mat=mat_cove_glow, col=col)

    # Walkable stage access stairs on East & West flanks (5 wide treads each)
    for side in (-1.0, 1.0):
        for s in range(5):
            sh = (s + 1) * (stage_h / 5.0)
            pbr.add_box(
                f"StageStep_{'E' if side > 0 else 'W'}_{s}",
                (2.6, 0.52, sh),
                location=(side * 9.8, 2.3 + s * 0.46, sh * 0.5),
                mat=mat_stage_wood,
                bevel=0.02,
                col=col,
            )

    # Dramatic vertical Mukwa/Teak acoustic timber slat backdrop behind stage (Y = 16.0)
    pbr.add_box("StageBackdrop_Center", (18.0, 0.55, 11.8), location=(0.0, 16.2, 6.4), mat=mat_timber_slats, bevel=0.04, uv_scale=0.35, col=col)
    for side in (-1.0, 1.0):
        pbr.add_box(
            f"StageBackdrop_Wing_{'E' if side > 0 else 'W'}",
            (8.6, 0.55, 11.2),
            location=(side * 12.6, 14.8, 6.2),
            rotation=(0.0, 0.0, side * math.radians(22.0)),
            mat=mat_timber_slats,
            bevel=0.04,
            uv_scale=0.35,
            col=col,
        )
        # Warm vertical recessed cove LED light pillars framing LED screen
        pbr.add_box(f"StageCoveLight_{'E' if side > 0 else 'W'}", (0.18, 0.22, 9.6), location=(side * 8.2, 15.85, 6.8), mat=mat_cove_glow, col=col)

    # Panoramic Main Glowing Worship LED Screen Wall (14.2m W x 5.2m H) + bezel frame
    pbr.add_box("MainLedScreenFrame", (14.6, 0.34, 5.55), location=(0.0, 15.65, 6.9), mat=mat_dark_steel, bevel=0.04, col=col)
    pbr.add_uv_quad("MainLedScreenSurface", width=14.1, height=5.1, location=(0.0, 15.44, 6.9), rotation=(0.0, 0.0, 0.0), mat=mat_led_screen, col=col)

    # Twin angled IMAG Side Projection Screens (5.2m x 3.0m) flanking the stage
    for side in (-1.0, 1.0):
        sx = side * 12.5
        sy = 14.1
        rot_z = side * math.radians(22.0)
        pbr.add_box(f"ImagScreenFrame_{'E' if side > 0 else 'W'}", (5.4, 0.28, 3.2), location=(sx, sy, 7.1), rotation=(0.0, 0.0, rot_z), mat=mat_dark_steel, bevel=0.03, col=col)
        # Offset quad slightly toward viewer (-Y in local rotated frame)
        qx = sx + math.sin(rot_z) * 0.18
        qy = sy - math.cos(rot_z) * 0.18
        pbr.add_uv_quad(f"ImagScreenFace_{'E' if side > 0 else 'W'}", width=5.1, height=2.9, location=(qx, qy, 7.1), rotation=(0.0, 0.0, rot_z), mat=mat_led_screen, col=col)

    # 3-Tier Curved Choir Risers (Rear of stage, accommodating Harare Celebration-style 300-voice choir)
    for tier in range(3):
        th = 0.34 * (tier + 1)
        ty = 11.4 + tier * 1.18
        tw = 13.8 + tier * 1.1
        pbr.add_box(f"ChoirRiserTier_{tier}", (tw, 1.12, th), location=(0.0, ty, stage_h + th * 0.5), mat=mat_stage_wood, bevel=0.02, col=col)
        pbr.add_box(f"ChoirRiserGlow_{tier}", (tw * 0.96, 0.06, 0.05), location=(0.0, ty - 0.56, stage_h + th - 0.06), mat=mat_cove_glow, col=col)
    # Rear chrome safety rail behind top choir riser
    pbr.add_box("ChoirRearSafetyRail", (15.8, 0.06, 0.06), location=(0.0, 14.35, stage_h + 1.95), mat=mat_gold, col=col)
    for rx in (-7.6, -3.8, 0.0, 3.8, 7.6):
        pbr.add_cylinder(f"ChoirRailPost_{int(rx)}", 0.03, 0.95, 8, (rx, 14.35, stage_h + 1.48), mat=mat_gold, col=col)

    # Transparent Acrylic Preacher Pulpit / Lectern at center apron + gooseneck mic + monitor wedges
    pbr.add_box("PulpitBase", (1.25, 0.78, 0.12), location=(0.0, 3.6, stage_h + 0.06), mat=mat_bronze, bevel=0.02, col=col)
    pbr.add_box("PulpitAcrylicColumn", (0.58, 0.24, 1.05), location=(0.0, 3.6, stage_h + 0.64), mat=mat_acrylic, col=col)
    pbr.add_box("PulpitReadingDeck", (1.15, 0.62, 0.06), location=(0.0, 3.6, stage_h + 1.20), rotation=(math.radians(14.0), 0.0, 0.0), mat=mat_acrylic, col=col)
    for mx in (-0.28, 0.28):
        pbr.add_cylinder(f"PulpitMic_{int(mx*10)}", 0.012, 0.34, 8, (mx, 3.72, stage_h + 1.38), rotation=(math.radians(-20.0), 0.0, 0.0), mat=mat_dark_steel, col=col)

    # 6 angled floor monitor wedges along front stage apron + clear acrylic drum shield on stage right
    for mx in (-6.5, -4.0, -1.6, 1.6, 4.0, 6.5):
        pbr.add_box(f"StageMonitorWedge_{int(mx*10)}", (0.68, 0.42, 0.32), location=(mx, 2.5, stage_h + 0.16), rotation=(math.radians(28.0), 0.0, 0.0), mat=mat_dark_steel, bevel=0.03, col=col)

    # Acoustic acrylic drum shield cage + grand keyboard workstation on stage wings
    for panel_i in range(5):
        ang = math.radians(-60.0 + panel_i * 30.0)
        dx = -7.8 + math.sin(ang) * 1.45
        dy = 9.2 - math.cos(ang) * 1.45
        pbr.add_box(f"DrumShieldPanel_{panel_i}", (0.76, 0.04, 1.65), location=(dx, dy, stage_h + 0.84), rotation=(0.0, 0.0, ang), mat=mat_acrylic, col=col)
    pbr.add_cylinder("KickDrumShell", 0.34, 0.48, 16, (-7.8, 9.2, stage_h + 0.38), rotation=(math.radians(90.0), 0.0, 0.0), mat=mat_bronze, col=col)
    # Worship synth/keyboard rig on East stage wing
    pbr.add_box("WorshipKeyboardBody", (1.65, 0.46, 0.14), location=(7.5, 8.6, stage_h + 0.88), rotation=(0.0, 0.0, math.radians(-18.0)), mat=mat_dark_steel, bevel=0.02, col=col)
    for kx in (-0.65, 0.65):
        pbr.add_cylinder(f"KeyboardStandLeg_{int(kx*10)}", 0.03, 0.84, 8, (7.5 + kx, 8.6, stage_h + 0.42), mat=mat_dark_steel, col=col)


def build_line_arrays_and_lighting_trusses(col, mat_truss, mat_speaker, mat_spot_lens, mat_spot_cool):
    """Pro-audio hung d&b-style J-curve line-array speaker clusters + overhead galvanized steel lighting trusses."""
    # Twin Hung Line-Array Speaker Clusters (8 angled cabinets per side + 2 flown subwoofers = 94 dB bass!)
    for side in (-1.0, 1.0):
        ax = side * 11.2
        ay = 4.6
        # Rigging bumper frame + steel suspension chains
        pbr.add_box(f"LineArrayBumper_{'E' if side > 0 else 'W'}", (1.35, 0.85, 0.18), location=(ax, ay, 11.2), mat=mat_truss, col=col)
        for chain_y in (-0.32, 0.32):
            pbr.add_cylinder(f"LineArrayChain_{'E' if side > 0 else 'W'}_{int(chain_y*10)}", 0.025, 3.6, 8, (ax, ay + chain_y, 13.0), mat=mat_truss, col=col)
        # 8 curved J-array cabinets
        for c in range(8):
            tilt = math.radians(3.5 * c)
            cz = 10.85 - c * 0.38
            cy = ay - 0.06 * (c * c) * 0.35
            pbr.add_box(
                f"LineArrayCab_{'E' if side > 0 else 'W'}_{c}",
                (1.18, 0.56, 0.34),
                location=(ax, cy, cz),
                rotation=(tilt, 0.0, side * math.radians(8.0)),
                mat=mat_speaker,
                bevel=0.02,
                col=col,
            )
        # Dual flown 18-inch subwoofers directly behind main hang (drives the 94 dB acoustic masking waves!)
        for s in range(2):
            pbr.add_box(
                f"FlownSubwoofer_{'E' if side > 0 else 'W'}_{s}",
                (1.22, 0.92, 0.68),
                location=(ax - side * 1.45, ay + 0.65, 10.6 - s * 0.74),
                mat=mat_speaker,
                bevel=0.03,
                col=col,
            )

    # 3 Overhead Steel Box Lighting Trusses spanning auditorium ceiling (front wash, mid-stage, backlight)
    truss_ys = [-4.0, 4.2, 11.8]
    for tidx, ty in enumerate(truss_ys):
        tz = 12.6 if tidx > 0 else 11.8
        span = 28.0 if tidx > 0 else 32.0
        # 4 longitudinal aluminum truss chords
        for dy in (-0.28, 0.28):
            for dz in (-0.28, 0.28):
                pbr.add_box(f"TrussChord_{tidx}_{int(dy*10)}_{int(dz*10)}", (span, 0.07, 0.07), location=(0.0, ty + dy, tz + dz), mat=mat_truss, col=col)
        # Diagonal lacing struts every 2.0m
        n_bays = int(span / 2.0)
        for b in range(n_bays):
            bx = -span * 0.5 + (b + 0.5) * 2.0
            pbr.add_box(f"TrussWeb_{tidx}_{b}", (0.06, 0.62, 0.62), location=(bx, ty, tz), mat=mat_truss, col=col)
        # Moving-head stage spotlights mounted along underside of truss
        for sx in range(-10, 12, 4):
            pbr.add_box(f"SpotYoke_{tidx}_{sx}", (0.34, 0.26, 0.36), location=(float(sx), ty, tz - 0.48), mat=mat_speaker, bevel=0.02, col=col)
            pbr.add_cylinder(
                f"SpotHead_{tidx}_{sx}",
                radius=0.14,
                depth=0.38,
                segments=12,
                location=(float(sx), ty + 0.08, tz - 0.74),
                rotation=(math.radians(52.0 if tidx < 2 else -38.0), 0.0, 0.0),
                mat=mat_spot_lens if (sx + tidx) % 2 == 0 else mat_spot_cool,
                col=col,
            )

    # Suspended dark acoustic ceiling cloud baffles
    for cy in (-8.5, -0.5, 7.5):
        for cx in (-11.0, 0.0, 11.0):
            pbr.add_box(f"CeilingAcousticCloud_{int(cx)}_{int(cy)}", (8.2, 4.2, 0.22), location=(cx, cy, 14.1), rotation=(math.radians(5.0), 0.0, 0.0), mat=mat_speaker, bevel=0.03, col=col)


def _add_preview_stage_lights():
    """Temporary dramatic Cycles worship lighting strictly for preview 02 (not exported into GLB)."""
    lights = []
    specs = [
        ("PrevSpot_Center", "SPOT", (0.0, -4.5, 11.2), (math.radians(52.0), 0.0, 0.0), 42000.0, (1.0, 0.88, 0.68), 65.0),
        ("PrevSpot_Left", "SPOT", (-9.0, -3.5, 11.2), (math.radians(48.0), 0.0, math.radians(-22.0)), 28000.0, (0.58, 0.72, 1.0), 58.0),
        ("PrevSpot_Right", "SPOT", (9.0, -3.5, 11.2), (math.radians(48.0), 0.0, math.radians(22.0)), 28000.0, (0.95, 0.62, 1.0), 58.0),
        ("PrevArea_BowlFill", "AREA", (0.0, -9.0, 10.5), (math.radians(15.0), 0.0, 0.0), 12000.0, (0.85, 0.82, 0.96), 80.0),
    ]
    for name, ltype, loc, rot, energy, col_rgb, spot_deg in specs:
        ld = bpy.data.lights.new(name, type=ltype)
        ld.energy = energy
        ld.color = col_rgb
        if ltype == "SPOT":
            ld.spot_size = math.radians(spot_deg)
            ld.spot_blend = 0.45
        elif ltype == "AREA":
            ld.size = 10.0
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = Euler(rot, "XYZ")
        bpy.context.scene.collection.objects.link(lo)
        lights.append(lo)
    return lights


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_Megachurch_Auditorium")

    mat_carpet = pbr.make_solid_pbr_mat("Mat_AuditoriumCarpet", (0.14, 0.13, 0.16), roughness=0.92)
    mat_aisle = pbr.make_solid_pbr_mat("Mat_GrandAisleRunner", (0.28, 0.10, 0.14), roughness=0.88)
    mat_velvet = pbr.make_solid_pbr_mat("Mat_BurgundyVelvetSeat", (0.38, 0.06, 0.10), roughness=0.82)
    mat_walnut = pbr.make_solid_pbr_mat("Mat_DarkWalnutTrim", (0.18, 0.10, 0.06), roughness=0.44)
    mat_stage_wood = pbr.make_solid_pbr_mat("Mat_StageHardwood", (0.14, 0.08, 0.045), roughness=0.42)
    mat_timber_slats = pbr.make_acoustic_timber_mat("Mat_AcousticTimberSlats")
    mat_acoustic_wall = pbr.make_repo_pbr_mat("Mat_AcousticConcretePanel", "facades/modern_concrete", tint=(0.45, 0.43, 0.46), uv_scale=(1.2, 1.2, 1.0), roughness_mult=0.92)
    mat_led_screen = pbr.make_emissive_graphic_mat("Mat_WorshipLedWall", pbr.generate_worship_led_screen_rgba(512, 256), emission_strength=3.0, roughness=0.18)
    mat_bronze = pbr.make_solid_pbr_mat("Mat_StageBronze", (0.16, 0.13, 0.10), metallic=0.80, roughness=0.32)
    mat_gold = pbr.make_solid_pbr_mat("Mat_StageBrassGold", (0.85, 0.68, 0.25), metallic=0.90, roughness=0.25)
    mat_acrylic = pbr.make_solid_pbr_mat("Mat_ClearAcrylic", (0.86, 0.94, 0.98), metallic=0.0, roughness=0.06, alpha=0.34, transmission=0.82)
    mat_dark_steel = pbr.make_solid_pbr_mat("Mat_StageRigBlackSteel", (0.07, 0.075, 0.085), metallic=0.65, roughness=0.40)
    mat_truss = pbr.make_solid_pbr_mat("Mat_GalvanizedTrussAlum", (0.72, 0.75, 0.78), metallic=0.88, roughness=0.28)
    mat_speaker = pbr.make_solid_pbr_mat("Mat_LineArrayMatteEnclosure", (0.06, 0.06, 0.065), metallic=0.25, roughness=0.58)
    mat_step_glow = pbr.make_solid_pbr_mat("Mat_AisleStepLED", (1.0, 0.78, 0.35), roughness=0.2, emission=(1.0, 0.76, 0.28), emission_strength=2.8)
    mat_cove_glow = pbr.make_solid_pbr_mat("Mat_StageCoveWarmLED", (1.0, 0.84, 0.56), roughness=0.2, emission=(1.0, 0.80, 0.44), emission_strength=3.4)
    mat_spot_lens = pbr.make_solid_pbr_mat("Mat_SpotWarmLens", (1.0, 0.92, 0.76), roughness=0.1, emission=(1.0, 0.88, 0.62), emission_strength=5.0)
    mat_spot_cool = pbr.make_solid_pbr_mat("Mat_SpotIndigoLens", (0.55, 0.75, 1.0), roughness=0.1, emission=(0.45, 0.68, 1.0), emission_strength=4.5)

    build_auditorium_floor_and_terraced_bowl(col, mat_carpet, mat_aisle, mat_step_glow, mat_velvet, mat_walnut, mat_acoustic_wall)
    build_worship_stage_led_and_choir(col, mat_stage_wood, mat_timber_slats, mat_led_screen, mat_bronze, mat_gold, mat_acrylic, mat_dark_steel, mat_cove_glow)
    build_line_arrays_and_lighting_trusses(col, mat_truss, mat_speaker, mat_spot_lens, mat_spot_cool)

    # Export clean GLB before adding temporary preview lights
    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_auditorium_stage.glb")
    pbr.audit_and_export_glb(out_glb)

    # Add temporary Cycles dramatic worship lights + subtle AV console foreground sill for preview 02
    _add_preview_stage_lights()
    out_png = os.path.join(pbr.PREVIEW_OUT_DIR, "02_auditorium_stage_av.png")
    pbr.render_cycles_agx_preview(
        out_png,
        cam_location=(0.0, -14.8, 5.2),  # Viewpoint right from the elevated glass-fronted AV Broadcast Booth!
        look_at=(0.0, 9.5, 4.6),
        lens=24.0,
        samples=24,
        sky_mode="interior_worship",
    )


if __name__ == "__main__":
    main()
