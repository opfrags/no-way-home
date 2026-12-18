#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Walkable 6,000-Seat Megachurch Auditorium & Worship Stage (v3 — Real Celebration Centre Harare Reference).
Matched directly to real Celebration Centre Harare (Mondo-DR Awards) photography:
  - Monumental crisp matte-white architectural proscenium surround & acoustic side wings with vertical ministry banners
  - Recessed matte-black proscenium stage box with black velvet side drapes & vertical ribbed Rhodesian teak flanking slats
  - THREE flown curved black d&b Y-Series line-array clusters (Left, Center, Right) + flown subwoofers suspended from angled dark ceiling ports
  - Straight upstage & angled diagonal overhead aluminum concert trusses rigged with moving-head lights
  - High-contrast split panoramic stage LED walls (vivid cobalt/cyan left + hot-magenta/violet/cobalt streaking main screen)
  - 512px dark walnut / Rhodesian teak hardwood stage floor + dark charcoal acoustic curved fascia
  - Clear multi-panel acrylic drum shield w/ full drum kit, tiered choir risers w/ chrome rails, ebony baby grand piano + synth rig, clear acrylic pulpit
  - Curved rows of plush deep-burgundy auditorium seats w/ dark wood/steel armrests & charcoal carpeted stepped aisles
  - Dramatic royal-blue, electric-magenta & warm-amber concert lighting + subtle bounded stage haze for Cycles AgX 1280x720 preview

Blender coords (Z-up, -Y south entry -> +Y north stage; Godot Y-up, +Z south entry -> -Z north stage).
Exports: assets/models/mount_pleasant_loc10/megachurch_auditorium_stage.glb (<= 2.38 MB)
Preview: .../scratch/loc10_v2_previews/02_auditorium_stage_av.png (1280x720, 48 samples, AgX)
"""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Euler, Matrix, Vector

sys.path.insert(0, os.path.dirname(__file__))
import pbr_materials_common as pbr


def build_auditorium_floor_and_terraced_bowl(
    col, mat_carpet, mat_aisle, mat_step_glow, mat_burgundy, mat_seat_steel, mat_arm_wood, mat_acoustic_fabric, mat_timber_slats, mat_bronze
):
    """Walkable central/side aisles, charcoal carpet risers, contoured deep-burgundy theater seats & architectural acoustic walls."""
    # Main sanctuary floor slab (Z = 0.0 flush walkable top surface)
    pbr.add_box("AuditoriumFloorBase", (50.0, 37.5, 0.24), location=(0.0, 0.8, -0.12), mat=mat_carpet, uv_scale=0.35, col=col)
    # Central grand aisle carpet runner (X in [-2.6, 2.6], Y from -17.5 foyer to +4.2 stage apron)
    pbr.add_box("CentralGrandAisle", (4.8, 22.0, 0.025), location=(0.0, -6.5, 0.012), mat=mat_aisle, uv_scale=0.45, col=col)
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        pbr.add_box(f"AisleBronzeEdge_{s_tag}", (0.10, 21.8, 0.026), location=(side * 2.44, -6.5, 0.014), mat=mat_bronze, col=col)
        pbr.add_box(f"AisleGuideStrip_{s_tag}", (0.06, 21.4, 0.028), location=(side * 2.34, -6.5, 0.018), mat=mat_step_glow, col=col)

    # Curved terraced stadium seating bowl — plush deep-burgundy upholstered seats w/ wooden armrest caps & dark steel frames!
    bm_cush = bmesh.new()
    bm_frame = bmesh.new()
    bm_wood_arm = bmesh.new()
    bm_step_led = bmesh.new()

    def _bm_box(bm, cx, cy, cz, sx, sy, sz, rot_z=0.0, rot_x=0.0):
        m = Euler((rot_x, 0.0, rot_z), "XYZ").to_matrix().to_4x4()
        m.translation = Vector((cx, cy, cz))
        res = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=Vector((sx, sy, sz)), verts=res["verts"])
        bmesh.ops.transform(bm, matrix=m, verts=res["verts"])

    for row in range(7):
        tier_z = 0.0 if row < 2 else (row - 1) * 0.30
        radius = 16.4 + row * 2.05
        for sector_start, sector_end in [(-56.0, -34.0), (-29.0, -11.0), (11.0, 29.0), (34.0, 56.0)]:
            mid_deg = 0.5 * (sector_start + sector_end)
            arc_rad = math.radians(sector_end - sector_start)
            chord_w = radius * arc_rad * 0.99
            ang_m = math.radians(mid_deg)
            rx = math.sin(ang_m) * radius
            ry = 14.2 - math.cos(ang_m) * radius
            if ry < -13.5 or abs(rx) > 22.8:
                continue
            # Terraced charcoal acoustic carpet riser platform + recessed warm LED step nosing
            if tier_z > 0.01:
                pbr.add_box(
                    f"SeatingRiser_R{row}_{int(mid_deg)}",
                    (chord_w, 1.82, tier_z),
                    location=(rx, ry, tier_z * 0.5),
                    rotation=(0.0, 0.0, ang_m),
                    mat=mat_carpet,
                    bevel=0.02,
                    uv_scale=0.38,
                    col=col,
                )
                nx = math.sin(ang_m) * (radius - 0.90)
                ny = 14.2 - math.cos(ang_m) * (radius - 0.90)
                _bm_box(bm_step_led, nx, ny, tier_z - 0.03, chord_w * 0.96, 0.045, 0.035, ang_m)

            # Plush contoured deep-burgundy theater chairs along curved row (lean 4-box silhouette per chair!)
            n_chairs = max(4, int(chord_w / 0.86))
            for ci in range(n_chairs):
                frac = (ci + 0.5) / float(n_chairs)
                c_deg = sector_start + frac * (sector_end - sector_start)
                c_ang = math.radians(c_deg)
                cx = math.sin(c_ang) * radius
                cy = 14.2 - math.cos(c_ang) * radius
                if cy < -13.4 or abs(cx) > 22.5:
                    continue
                fwd_x, fwd_y = -math.sin(c_ang), math.cos(c_ang)
                right_x, right_y = math.cos(c_ang), math.sin(c_ang)

                # Plush cushioned seat pan + ergonomic angled backrest
                _bm_box(bm_cush, cx, cy, tier_z + 0.44, 0.56, 0.48, 0.12, c_ang, rot_x=math.radians(4.0))
                bx = cx - fwd_x * 0.22
                by = cy - fwd_y * 0.22
                _bm_box(bm_cush, bx, by, tier_z + 0.80, 0.56, 0.12, 0.62, c_ang, rot_x=math.radians(-11.0))

                # Shared steel stanchion leg + dark Rhodesian teak wooden armrest cap
                arm_offsets = [0.32] if ci > 0 else [-0.32, 0.32]
                for a_off in arm_offsets:
                    ax = cx + right_x * a_off
                    ay = cy + right_y * a_off
                    _bm_box(bm_frame, ax, ay, tier_z + 0.30, 0.06, 0.10, 0.60, c_ang)
                    _bm_box(bm_wood_arm, ax - fwd_x * 0.02, ay - fwd_y * 0.02, tier_z + 0.615, 0.08, 0.44, 0.055, c_ang)

    for bname, bm, mat, uvs in [
        ("AuditoriumChairs_BurgundyCushions", bm_cush, mat_burgundy, 0.9),
        ("AuditoriumChairs_CharcoalFrames", bm_frame, mat_seat_steel, 0.6),
        ("AuditoriumChairs_WoodArmrests", bm_wood_arm, mat_arm_wood, 0.8),
        ("AuditoriumRiser_StepNosingsLED", bm_step_led, mat_step_glow, 0.5),
    ]:
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        mesh = bpy.data.meshes.new(bname)
        bm.to_mesh(mesh)
        bm.free()
        obj = bpy.data.objects.new(bname, mesh)
        obj.data.materials.append(mat)
        pbr.apply_box_uv(obj, uvs)
        pbr.set_smooth_by_angle(obj)
        pbr.link_obj(obj, col)

    # Outer Auditorium Side Walls (alternating vertical Rhodesian teak slats & dark charcoal acoustic panels)
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        pbr.add_box(f"AuditoriumSideEnclosure_{s_tag}", (0.42, 36.5, 15.8), location=(side * 24.8, 0.5, 7.9), mat=mat_acoustic_fabric, uv_scale=0.28, col=col)
        for i in range(9):
            py = -12.5 + i * 3.5
            panel_mat = mat_timber_slats if i % 2 == 0 else mat_acoustic_fabric
            pbr.add_box(
                f"AcousticWallPanel_{s_tag}_{i}",
                (0.46, 2.85, 10.6),
                location=(side * 24.15, py, 6.6),
                rotation=(0.0, 0.0, side * math.radians(12.0)),
                mat=panel_mat,
                bevel=0.04,
                uv_scale=0.35,
                col=col,
            )
            pbr.add_box(
                f"AcousticPanelFrame_{s_tag}_{i}",
                (0.14, 2.95, 0.16),
                location=(side * 23.92, py, 1.35),
                rotation=(0.0, 0.0, side * math.radians(12.0)),
                mat=mat_bronze,
                col=col,
            )

    # Full dark acoustic ceiling roof deck
    pbr.add_box("AuditoriumCeilingDeck", (51.0, 38.0, 0.35), location=(0.0, 0.5, 15.8), mat=mat_acoustic_fabric, uv_scale=0.20, col=col)


def build_celebration_proscenium_surround(
    col, mat_white_plaster, mat_black_stage, mat_timber_slats, mat_ministry_banner, mat_bronze, mat_dark_steel
):
    """
    REAL Celebration Centre Harare (loc10_mondo_1.png) monumental crisp matte-white architectural proscenium surround,
    vertical cloth ministry banners, recessed matte-black stage box, pleated black stage drapes & angled ceiling speaker ports!
    """
    # 1. Monumental White Architectural Proscenium Side Wings flanking the recessed matte-black stage opening (X in [-11.4, +11.4])
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        wing_x = side * 15.8
        wing_y = 4.65
        wing_rot = side * math.radians(9.0)
        pbr.add_box(
            f"ProsceniumWhiteWing_{s_tag}",
            (9.2, 0.85, 15.2),
            location=(wing_x, wing_y, 7.6),
            rotation=(0.0, 0.0, wing_rot),
            mat=mat_white_plaster,
            bevel=0.04,
            uv_scale=0.18,
            col=col,
        )
        # Subtle recessed architectural vertical reveal trim on inner proscenium jamb edge
        pbr.add_box(
            f"ProsceniumInnerReveal_{s_tag}",
            (0.28, 1.25, 11.4),
            location=(side * 11.35, 5.25, 5.7),
            mat=mat_dark_steel,
            bevel=0.02,
            col=col,
        )
        # Tall Vertical Woven Ministry Cloth Banner mounted on each white proscenium side wing (loc10_mondo_1.png!)
        bx = side * 14.35
        by = 4.02
        pbr.add_box(
            f"MinistryBannerRailTop_{s_tag}",
            (2.82, 0.08, 0.08),
            location=(bx, by, 7.98),
            rotation=(0.0, 0.0, wing_rot),
            mat=mat_dark_steel,
            col=col,
        )
        pbr.add_box(
            f"MinistryBannerRailBot_{s_tag}",
            (2.82, 0.08, 0.08),
            location=(bx, by, 2.92),
            rotation=(0.0, 0.0, wing_rot),
            mat=mat_dark_steel,
            col=col,
        )
        pbr.add_uv_quad(
            f"MinistryBannerCloth_{s_tag}",
            width=2.72,
            height=4.98,
            location=(bx - side * 0.03, by - 0.04, 5.45),
            rotation=(0.0, 0.0, wing_rot),
            mat=mat_ministry_banner,
            col=col,
        )
        # Outer white architectural splayed transition wall tying proscenium wings seamlessly to auditorium side walls
        pbr.add_box(
            f"ProsceniumOuterSplay_{s_tag}",
            (6.4, 0.72, 15.2),
            location=(side * 22.0, 3.0, 7.6),
            rotation=(0.0, 0.0, side * math.radians(26.0)),
            mat=mat_white_plaster,
            bevel=0.04,
            uv_scale=0.18,
            col=col,
        )

    # 2. Massive Crisp Off-White Proscenium Header Beam spanning above the stage opening (Z = 10.9..14.4)
    pbr.add_box(
        "ProsceniumWhiteHeaderBeam",
        (25.0, 0.95, 3.65),
        location=(0.0, 5.05, 12.75),
        mat=mat_white_plaster,
        bevel=0.04,
        uv_scale=0.18,
        col=col,
    )
    # Recessed dark steel header soffit lip along the top of the stage opening
    pbr.add_box("ProsceniumHeaderLip", (23.2, 1.35, 0.24), location=(0.0, 5.30, 10.92), mat=mat_dark_steel, col=col)

    # 3. Sloped White Architectural Acoustic Ceiling Fascia with 3 Recessed Dark Ceiling Speaker Ports (loc10_mondo_1.png!)
    pbr.add_box(
        "ProsceniumCeilingFascia_W",
        (11.5, 4.4, 0.36),
        location=(-16.5, 2.5, 14.35),
        rotation=(math.radians(10.0), 0.0, 0.0),
        mat=mat_white_plaster,
        uv_scale=0.18,
        col=col,
    )
    pbr.add_box(
        "ProsceniumCeilingFascia_E",
        (11.5, 4.4, 0.36),
        location=(16.5, 2.5, 14.35),
        rotation=(math.radians(10.0), 0.0, 0.0),
        mat=mat_white_plaster,
        uv_scale=0.18,
        col=col,
    )
    pbr.add_box(
        "ProsceniumCeilingFascia_MidL",
        (7.4, 4.4, 0.36),
        location=(-5.4, 2.5, 14.35),
        rotation=(math.radians(10.0), 0.0, 0.0),
        mat=mat_white_plaster,
        uv_scale=0.18,
        col=col,
    )
    pbr.add_box(
        "ProsceniumCeilingFascia_MidR",
        (7.4, 4.4, 0.36),
        location=(5.4, 2.5, 14.35),
        rotation=(math.radians(10.0), 0.0, 0.0),
        mat=mat_white_plaster,
        uv_scale=0.18,
        col=col,
    )
    # 3 Recessed Dark Acoustic Speaker Rigging Ports with warm mahogany/bronze trim frames (Left, Center, Right)
    for port_name, px, pw in [("Left", -10.5, 3.0), ("Center", 0.0, 4.0), ("Right", 10.5, 3.0)]:
        pbr.add_box(
            f"CeilingSpeakerPortRecess_{port_name}",
            (pw, 3.8, 0.55),
            location=(px, 2.5, 14.65),
            rotation=(math.radians(10.0), 0.0, 0.0),
            mat=mat_black_stage,
            col=col,
        )
        pbr.add_box(
            f"CeilingSpeakerPortFrame_{port_name}",
            (pw + 0.28, 3.95, 0.14),
            location=(px, 2.48, 14.15),
            rotation=(math.radians(10.0), 0.0, 0.0),
            mat=mat_bronze,
            col=col,
        )

    # 4. Recessed Matte-Black Proscenium Stage Box (Y = 5.2..16.4) + Vertical Ribbed Teak Acoustic Flanks
    pbr.add_box("StageBox_BackBlackWall", (28.0, 0.45, 14.6), location=(0.0, 16.35, 7.6), mat=mat_black_stage, uv_scale=0.25, col=col)
    pbr.add_box("StageBox_UpperBlackWall", (48.0, 0.45, 4.5), location=(0.0, 16.5, 13.8), mat=mat_black_stage, uv_scale=0.25, col=col)
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        # Matte-black stage wing enclosure walls
        pbr.add_box(f"StageBox_SideBlackWall_{s_tag}", (0.45, 11.4, 14.6), location=(side * 13.4, 10.8, 7.6), mat=mat_black_stage, uv_scale=0.25, col=col)
        # Pleated matte-black stage velvet leg curtains framing proscenium opening
        for p_i in range(4):
            pbr.add_cylinder(
                f"StageProsceniumDrape_{s_tag}_{p_i}",
                radius=0.18,
                depth=10.2,
                segments=10,
                location=(side * (11.15 - p_i * 0.22), 5.85 + p_i * 0.12, 6.1),
                mat=mat_black_stage,
                col=col,
            )
        # Vertical ribbed Rhodesian teak acoustic slat flank panels tucked cleanly inside the stage wings!
        pbr.add_box(
            f"StageFlankTeakSlats_{s_tag}",
            (0.32, 7.6, 8.8),
            location=(side * 12.6, 11.6, 5.8),
            rotation=(0.0, 0.0, side * math.radians(6.0)),
            mat=mat_timber_slats,
            bevel=0.03,
            uv_scale=0.38,
            col=col,
        )


def build_podium_drumkit_and_grand_piano(
    col, stage_h, mat_brushed_steel, mat_clear_acrylic, mat_walnut, mat_gold, mat_ebony, mat_dark_steel, mat_chrome, mat_burgundy, mat_ivory
):
    """Clear acrylic architectural pulpit w/ gooseneck mics, full drum kit behind clear multi-panel acrylic drum shield, ebony baby grand piano & synth rig."""
    # 1. Clear Acrylic & Brushed-Steel Architectural Pulpit at Front Center Apron (0.0, 3.55, stage_h)
    px, py, pz = 0.0, 3.55, stage_h
    pbr.add_box("PulpitBaseWalnut", (1.24, 0.78, 0.08), location=(px, py, pz + 0.04), mat=mat_walnut, bevel=0.02, uv_scale=0.5, col=col)
    pbr.add_box("PulpitBaseSteelTrim", (1.12, 0.66, 0.045), location=(px, py, pz + 0.105), mat=mat_brushed_steel, bevel=0.015, col=col)
    for sx in (-0.38, 0.38):
        pbr.add_box(
            f"PulpitAcrylicSide_{int(sx*100)}",
            (0.045, 0.28, 1.06),
            location=(px + sx, py, pz + 0.64),
            rotation=(math.radians(-6.0), 0.0, 0.0),
            mat=mat_clear_acrylic,
            bevel=0.008,
            col=col,
        )
        pbr.add_cylinder(
            f"PulpitChromeRod_{int(sx*100)}",
            0.018, 1.08, 10, (px + sx, py - 0.12, pz + 0.64),
            rotation=(math.radians(-6.0), 0.0, 0.0), mat=mat_chrome, col=col,
        )
    pbr.add_box(
        "PulpitClearAcrylicFront",
        (0.76, 0.03, 0.98),
        location=(px, py - 0.14, pz + 0.64),
        rotation=(math.radians(-6.0), 0.0, 0.0),
        mat=mat_clear_acrylic,
        bevel=0.006,
        col=col,
    )
    pbr.add_box("PulpitCrossV", (0.032, 0.022, 0.40), location=(px, py - 0.165, pz + 0.72), rotation=(math.radians(-6.0), 0.0, 0.0), mat=mat_gold, col=col)
    pbr.add_box("PulpitCrossH", (0.22, 0.022, 0.032), location=(px, py - 0.175, pz + 0.81), rotation=(math.radians(-6.0), 0.0, 0.0), mat=mat_gold, col=col)
    pbr.add_box("PulpitAcrylicDeck", (1.16, 0.62, 0.042), location=(px, py, pz + 1.18), rotation=(math.radians(15.0), 0.0, 0.0), mat=mat_clear_acrylic, bevel=0.01, col=col)
    pbr.add_box("PulpitPaperLip", (1.06, 0.03, 0.045), location=(px, py + 0.27, pz + 1.28), rotation=(math.radians(15.0), 0.0, 0.0), mat=mat_chrome, col=col)
    for side in (-1.0, 1.0):
        mx = px + side * 0.28
        s_tag = "E" if side > 0 else "W"
        pbr.add_cylinder(f"PulpitMicBase_{s_tag}", 0.032, 0.03, 10, (mx, py - 0.18, pz + 1.16), mat=mat_dark_steel, col=col)
        pbr.add_cylinder(f"PulpitMicStemLow_{s_tag}", 0.008, 0.22, 8, (mx, py - 0.16, pz + 1.28), rotation=(math.radians(12.0), 0.0, 0.0), mat=mat_dark_steel, col=col)
        pbr.add_cylinder(f"PulpitMicStemTop_{s_tag}", 0.007, 0.18, 8, (mx - side * 0.04, py - 0.08, pz + 1.41), rotation=(math.radians(52.0), side * math.radians(16.0), 0.0), mat=mat_dark_steel, col=col)
        pbr.add_cylinder(f"PulpitMicCapsule_{s_tag}", 0.018, 0.055, 10, (mx - side * 0.08, py - 0.01, pz + 1.46), rotation=(math.radians(65.0), side * math.radians(20.0), 0.0), mat=mat_dark_steel, col=col)

    # 2. Acoustic Drum Kit behind Clear 5-Panel Hinged Acrylic Drum Shield (Center-Right: X = +2.2, Y = 9.4 — exact loc10_mondo_1.png placement!)
    dx, dy, dz = 2.2, 9.4, stage_h
    pbr.add_box("DrumRiserPlatform", (3.6, 3.0, 0.22), location=(dx, dy, dz + 0.11), mat=mat_dark_steel, bevel=0.02, col=col)
    dz_d = dz + 0.22
    # 5-panel curved crystal-clear acrylic drum shield + bright vertical chrome hinge strips (iconic silhouette in loc10_mondo_1.png!)
    for panel_i in range(5):
        ang = math.radians(-58.0 + panel_i * 29.0)
        sx = dx + math.sin(ang) * 1.62
        sy = dy - math.cos(ang) * 1.62
        pbr.add_box(f"DrumShieldPanel_{panel_i}", (0.84, 0.025, 1.82), location=(sx, sy, dz_d + 0.91), rotation=(0.0, 0.0, ang), mat=mat_clear_acrylic, col=col)
        pbr.add_box(f"DrumShieldTopTrim_{panel_i}", (0.85, 0.032, 0.032), location=(sx, sy, dz_d + 1.82), rotation=(0.0, 0.0, ang), mat=mat_chrome, col=col)
        if panel_i < 4:
            ang_h = math.radians(-43.5 + panel_i * 29.0)
            hx = dx + math.sin(ang_h) * 1.62
            hy = dy - math.cos(ang_h) * 1.62
            pbr.add_cylinder(f"DrumShieldHinge_{panel_i}", 0.020, 1.84, 8, (hx, hy, dz_d + 0.92), mat=mat_chrome, col=col)

    # Kick drum, rack toms, snare, floor tom, bronze cymbals & throne inside shield
    pbr.add_cylinder("Drum_KickShell", 0.35, 0.50, 20, (dx, dy - 0.12, dz_d + 0.39), rotation=(math.radians(90.0), 0.0, 0.0), mat=mat_burgundy, col=col)
    pbr.add_cylinder("Drum_KickFrontHead", 0.33, 0.03, 20, (dx, dy - 0.38, dz_d + 0.39), rotation=(math.radians(90.0), 0.0, 0.0), mat=mat_ivory, col=col)
    pbr.add_cylinder("Drum_RackTom1", 0.16, 0.24, 14, (dx - 0.20, dy + 0.02, dz_d + 0.88), rotation=(math.radians(-28.0), 0.0, 0.0), mat=mat_burgundy, col=col)
    pbr.add_cylinder("Drum_RackTom2", 0.18, 0.26, 14, (dx + 0.20, dy + 0.04, dz_d + 0.86), rotation=(math.radians(-26.0), 0.0, 0.0), mat=mat_burgundy, col=col)
    pbr.add_cylinder("Drum_Snare", 0.19, 0.15, 16, (dx - 0.42, dy + 0.34, dz_d + 0.68), mat=mat_chrome, col=col)
    pbr.add_cylinder("Drum_SnareStand", 0.02, 0.62, 8, (dx - 0.42, dy + 0.34, dz_d + 0.31), mat=mat_chrome, col=col)
    pbr.add_cylinder("Drum_FloorTom", 0.24, 0.44, 16, (dx + 0.56, dy + 0.28, dz_d + 0.46), mat=mat_burgundy, col=col)
    for cname, ox, oy, cz_h, crad, tilt_deg in [
        ("HiHat", -0.68, 0.18, 1.06, 0.19, 0.0),
        ("CrashL", -0.66, -0.22, 1.38, 0.26, 16.0),
        ("CrashR", 0.54, -0.24, 1.42, 0.28, -15.0),
        ("Ride", 0.72, 0.12, 1.24, 0.31, -22.0),
    ]:
        pbr.add_cylinder(f"DrumStand_{cname}", 0.015, cz_h, 8, (dx + ox, dy + oy, dz_d + cz_h * 0.5), mat=mat_chrome, col=col)
        pbr.add_cylinder(
            f"DrumCymbal_{cname}", crad, 0.014, 18, (dx + ox, dy + oy, dz_d + cz_h),
            rotation=(math.radians(tilt_deg), math.radians(tilt_deg * 0.4), 0.0), mat=mat_gold, col=col,
        )
    pbr.add_cylinder("DrumThroneSeat", 0.19, 0.10, 14, (dx - 0.05, dy + 0.68, dz_d + 0.54), mat=mat_dark_steel, col=col)
    pbr.add_cylinder("DrumThroneLeg", 0.025, 0.50, 8, (dx - 0.05, dy + 0.68, dz_d + 0.25), mat=mat_chrome, col=col)

    # 3. Glossy Ebony Baby Grand Piano + Dual-Tier Worship Synth Rig (Stage East: X = +7.4, Y = 8.8)
    gx, gy, gz = 7.4, 8.8, stage_h
    piano_rot = math.radians(-148.0)
    outline_2d = [
        (-0.76, -0.82), (0.76, -0.82),
        (0.76, -0.30), (0.66, 0.10), (0.48, 0.55), (0.28, 0.92),
        (0.02, 1.12), (-0.36, 1.14), (-0.64, 0.95), (-0.76, 0.55),
    ]
    bm_p = bmesh.new()
    bot_vs = [bm_p.verts.new(Vector((x, y, 0.68))) for x, y in outline_2d]
    top_vs = [bm_p.verts.new(Vector((x, y, 0.98))) for x, y in outline_2d]
    bm_p.faces.new(list(reversed(bot_vs)))
    bm_p.faces.new(top_vs)
    n_o = len(outline_2d)
    for i in range(n_o):
        ni = (i + 1) % n_o
        bm_p.faces.new((bot_vs[i], bot_vs[ni], top_vs[ni], top_vs[i]))
    bmesh.ops.recalc_face_normals(bm_p, faces=bm_p.faces)
    m_piano = bpy.data.meshes.new("GrandPiano_Body")
    bm_p.to_mesh(m_piano)
    bm_p.free()
    obj_piano = bpy.data.objects.new("GrandPiano_Body", m_piano)
    obj_piano.location = Vector((gx, gy, gz))
    obj_piano.rotation_euler = Euler((0.0, 0.0, piano_rot), "XYZ")
    obj_piano.data.materials.append(mat_ebony)
    pbr.apply_box_uv(obj_piano, 0.5)
    pbr.set_smooth_by_angle(obj_piano)
    pbr.link_obj(obj_piano, col)

    bm_lid = bmesh.new()
    l_bot = [bm_lid.verts.new(Vector((x, y, 0.0))) for x, y in outline_2d]
    l_top = [bm_lid.verts.new(Vector((x, y, 0.04))) for x, y in outline_2d]
    bm_lid.faces.new(list(reversed(l_bot)))
    bm_lid.faces.new(l_top)
    for i in range(n_o):
        ni = (i + 1) % n_o
        bm_lid.faces.new((l_bot[i], l_bot[ni], l_top[ni], l_top[i]))
    bmesh.ops.recalc_face_normals(bm_lid, faces=bm_lid.faces)
    m_lid = bpy.data.meshes.new("GrandPiano_ProppedLid")
    bm_lid.to_mesh(m_lid)
    bm_lid.free()
    obj_lid = bpy.data.objects.new("GrandPiano_ProppedLid", m_lid)
    obj_lid.location = Vector((gx, gy, gz + 1.00))
    obj_lid.rotation_euler = Euler((0.0, math.radians(-30.0), piano_rot), "XYZ")
    obj_lid.data.materials.append(mat_ebony)
    pbr.set_smooth_by_angle(obj_lid)
    pbr.link_obj(obj_lid, col)

    rot_m = Euler((0.0, 0.0, piano_rot)).to_matrix()
    for li, (lx, ly) in enumerate([(-0.62, -0.64), (0.62, -0.64), (-0.18, 0.88)]):
        lp = Vector((gx, gy, gz + 0.34)) + rot_m @ Vector((lx, ly, 0.0))
        pbr.add_cylinder(f"GrandPiano_Leg_{li}", 0.055, 0.68, 10, tuple(lp), radius2=0.032, mat=mat_ebony, col=col)
    keys_p = Vector((gx, gy, gz + 0.78)) + rot_m @ Vector((0.0, -0.84, 0.0))
    pbr.add_box("GrandPiano_Keys", (1.32, 0.16, 0.05), location=tuple(keys_p), rotation=(0.0, 0.0, piano_rot), mat=mat_ivory, col=col)
    lyre_p = Vector((gx, gy, gz + 0.34)) + rot_m @ Vector((0.0, -0.45, 0.0))
    pbr.add_box("GrandPiano_Lyre", (0.28, 0.08, 0.62), location=tuple(lyre_p), rotation=(0.0, 0.0, piano_rot), mat=mat_gold, col=col)
    bench_p = Vector((gx, gy, gz + 0.48)) + rot_m @ Vector((0.0, -1.28, 0.0))
    pbr.add_box("GrandPiano_Bench", (0.86, 0.38, 0.10), location=tuple(bench_p), rotation=(0.0, 0.0, piano_rot), mat=mat_ebony, bevel=0.02, col=col)

    # Dual-tier Worship Synth Keyboard Rig beside piano
    kx, ky = 9.4, 7.2
    krot = math.radians(-24.0)
    pbr.add_box("WorshipSynth_Lower", (1.52, 0.42, 0.12), location=(kx, ky, gz + 0.84), rotation=(0.0, 0.0, krot), mat=mat_dark_steel, bevel=0.02, col=col)
    pbr.add_box("WorshipSynth_Upper", (1.32, 0.34, 0.10), location=(kx + 0.05, ky + 0.12, gz + 1.12), rotation=(math.radians(14.0), 0.0, krot), mat=mat_dark_steel, bevel=0.02, col=col)
    pbr.add_box("WorshipSynth_Keys", (1.38, 0.18, 0.03), location=(kx - 0.04, ky - 0.10, gz + 0.90), rotation=(0.0, 0.0, krot), mat=mat_ivory, col=col)
    for sx in (-0.56, 0.56):
        lp = Vector((kx, ky, gz + 0.42)) + Euler((0.0, 0.0, krot)).to_matrix() @ Vector((sx, 0.0, 0.0))
        pbr.add_cylinder(f"WorshipSynth_Leg_{int(sx*100)}", 0.028, 0.84, 8, tuple(lp), mat=mat_dark_steel, col=col)


def build_worship_stage_led_and_choir(
    col,
    mat_stage_teak,
    mat_acoustic_fabric,
    mat_carpet,
    mat_led_left,
    mat_led_right,
    mat_gold,
    mat_brushed_steel,
    mat_clear_acrylic,
    mat_dark_steel,
    mat_chrome,
    mat_ebony,
    mat_burgundy,
    mat_ivory,
    mat_cove_glow,
    mat_blue_lip_led,
    mat_speaker_grille,
):
    """Dark Rhodesian teak stage deck, charcoal acoustic curved fascia, split panoramic Celebration LED walls, choir risers & instruments."""
    stage_h = 1.35

    # Main stage structure: dark charcoal acoustic fascia + dark Rhodesian teak plank deck!
    pbr.add_box("WorshipStage_FasciaBase", (23.0, 11.4, stage_h - 0.08), location=(0.0, 10.2, (stage_h - 0.08) * 0.5), mat=mat_acoustic_fabric, uv_scale=0.32, col=col)
    pbr.add_box("WorshipStage_TeakDeck", (23.2, 11.6, 0.09), location=(0.0, 10.2, stage_h - 0.045), mat=mat_stage_teak, bevel=0.02, uv_scale=0.32, col=col)

    # Curved front stage apron: dark charcoal acoustic fascia + overhanging dark teak deck + subtle cool-blue/warm lip glow
    pbr.add_cylinder("WorshipStageApron_AcousticFascia", radius=7.55, depth=stage_h - 0.09, segments=36, location=(0.0, 5.2, (stage_h - 0.09) * 0.5), mat=mat_acoustic_fabric, uv_scale=0.32, col=col)
    pbr.add_cylinder("WorshipStageApron_TeakDeck", radius=7.72, depth=0.09, segments=36, location=(0.0, 5.2, stage_h - 0.045), mat=mat_stage_teak, uv_scale=0.32, col=col)
    n_arc_leds = 14
    for li in range(n_arc_leds):
        a0 = math.radians(-162.0 + li * (144.0 / n_arc_leds))
        a1 = math.radians(-162.0 + (li + 1) * (144.0 / n_arc_leds))
        am = 0.5 * (a0 + a1)
        lx = math.cos(am) * 7.62
        ly = 5.2 + math.sin(am) * 7.62
        seg_w = 2.0 * 7.62 * math.sin(0.5 * (a1 - a0))
        pbr.add_box(f"ApronCurveLED_{li}", (seg_w, 0.05, 0.042), location=(lx, ly, stage_h - 0.115), rotation=(0.0, 0.0, am + math.pi * 0.5), mat=mat_blue_lip_led, col=col)

    # Walkable stage access stairs on East & West flanks
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        for s in range(5):
            sh = (s + 1) * (stage_h / 5.0)
            sy = 2.3 + s * 0.46
            pbr.add_box(f"StageStepRiser_{s_tag}_{s}", (2.6, 0.48, sh - 0.05), location=(side * 9.8, sy, (sh - 0.05) * 0.5), mat=mat_acoustic_fabric, uv_scale=0.35, col=col)
            pbr.add_box(f"StageStepTread_{s_tag}_{s}", (2.68, 0.54, 0.06), location=(side * 9.8, sy - 0.02, sh - 0.03), mat=mat_stage_teak, bevel=0.015, uv_scale=0.35, col=col)
            pbr.add_box(f"StageStepNosingLED_{s_tag}_{s}", (2.56, 0.04, 0.03), location=(side * 9.8, sy - 0.28, sh - 0.065), mat=mat_cove_glow, col=col)

    # REAL Celebration Centre Harare Split Panoramic Stage LED Backdrop (loc10_mondo_1.png!)
    # Left cobalt/electric-cyan panoramic LED wall (8.6m W x 2.65m H) behind the choir risers
    pbr.add_box("LedWallLeft_Frame", (8.85, 0.28, 2.85), location=(-5.6, 15.05, 5.45), mat=mat_dark_steel, bevel=0.03, col=col)
    pbr.add_uv_quad("LedWallLeft_Surface", width=8.55, height=2.55, location=(-5.6, 14.88, 5.45), rotation=(0.0, 0.0, 0.0), mat=mat_led_left, col=col)
    # Main Center-Right vibrant hot-magenta/violet/cobalt panoramic LED wall (10.4m W x 4.35m H) behind drum shield & band!
    pbr.add_box("LedWallRight_Frame", (10.70, 0.30, 4.60), location=(4.7, 15.05, 5.55), mat=mat_dark_steel, bevel=0.03, col=col)
    pbr.add_uv_quad("LedWallRight_Surface", width=10.35, height=4.28, location=(4.7, 14.87, 5.55), rotation=(0.0, 0.0, 0.0), mat=mat_led_right, col=col)
    # Slim steel suspension rigging frames holding LED screens to overhead back truss
    for lx in (-9.2, -2.0, 0.4, 9.0):
        pbr.add_cylinder(f"LedRigDrop_{int(lx*10)}", 0.032, 4.8, 8, (lx, 15.05, 9.8), mat=mat_dark_steel, col=col)

    # 3-Tier Choir Risers on Stage Left (X = -5.6, Y = 10.6..13.8 — matching loc10_mondo_1.png!) with brushed-chrome safety rails!
    for tier in range(3):
        th = 0.36 * (tier + 1)
        ty = 10.6 + tier * 1.15
        tw = 9.2 + tier * 0.4
        pbr.add_box(f"ChoirRiserBase_{tier}", (tw, 1.12, th - 0.05), location=(-5.5, ty, stage_h + (th - 0.05) * 0.5), mat=mat_acoustic_fabric, col=col)
        pbr.add_box(f"ChoirRiserTop_{tier}", (tw + 0.08, 1.16, 0.06), location=(-5.5, ty, stage_h + th - 0.03), mat=mat_carpet, bevel=0.015, uv_scale=0.35, col=col)
        pbr.add_box(f"ChoirRiserGlow_{tier}", (tw * 0.96, 0.05, 0.04), location=(-5.5, ty - 0.58, stage_h + th - 0.065), mat=mat_blue_lip_led, col=col)
    # Brushed-chrome rear & side choir safety railings
    pbr.add_box("ChoirRearSafetyRailTop", (10.0, 0.055, 0.055), location=(-5.5, 13.52, stage_h + 2.02), mat=mat_chrome, col=col)
    pbr.add_box("ChoirRearSafetyRailMid", (10.0, 0.045, 0.045), location=(-5.5, 13.52, stage_h + 1.56), mat=mat_chrome, col=col)
    for rx in (-10.2, -7.8, -5.5, -3.2, -0.8):
        pbr.add_cylinder(f"ChoirRailPost_{int(rx*10)}", 0.026, 0.98, 8, (rx, 13.52, stage_h + 1.54), mat=mat_chrome, col=col)
    # 4 vocal/choir floor mic stands across stage front
    for cmx, cmy in [(-6.8, 8.8), (-4.2, 8.6), (-1.6, 8.5), (5.2, 7.8)]:
        pbr.add_cylinder(f"StageMicBase_{int(cmx*10)}", 0.14, 0.03, 12, (cmx, cmy, stage_h + 0.015), mat=mat_dark_steel, col=col)
        pbr.add_cylinder(f"StageMicStand_{int(cmx*10)}", 0.013, 1.55, 8, (cmx, cmy, stage_h + 0.78), mat=mat_chrome, col=col)

    # 6 matte-black d&b M4/MAX2 floor monitor wedges along front stage apron lip (w/ perforated speaker grilles!)
    for mx in (-5.8, -3.5, -1.4, 1.4, 3.5, 5.8):
        my = 2.0 + 0.10 * (mx * mx) * 0.12
        pbr.add_box(f"StageMonitorWedge_{int(mx*10)}", (0.64, 0.42, 0.30), location=(mx, my, stage_h + 0.15), rotation=(math.radians(28.0), 0.0, 0.0), mat=mat_dark_steel, bevel=0.025, col=col)
        pbr.add_box(f"StageMonitorGrille_{int(mx*10)}", (0.56, 0.36, 0.03), location=(mx, my + 0.02, stage_h + 0.295), rotation=(math.radians(28.0), 0.0, 0.0), mat=mat_speaker_grille, col=col)

    # Clear acrylic pulpit, clear acrylic drum shield + full drum kit & ebony baby grand piano + worship synth rig
    build_podium_drumkit_and_grand_piano(
        col, stage_h, mat_brushed_steel, mat_clear_acrylic, mat_stage_teak,
        mat_gold, mat_ebony, mat_dark_steel, mat_chrome, mat_burgundy, mat_ivory,
    )


def _add_truss_segment(col, prefix: str, p0: Vector, p1: Vector, width: float, mat_truss, n_bays: int = 8):
    """Build a crisp 4-chord galvanized aluminum concert box truss between any two 3D points p0 -> p1."""
    vec = p1 - p0
    length = vec.length
    mid = (p0 + p1) * 0.5
    q = Vector((1.0, 0.0, 0.0)).rotation_difference(vec.normalized())
    rot_m = q.to_matrix()
    rot_e = tuple(q.to_euler())
    hw = width * 0.5
    for dy in (-hw, hw):
        for dz in (-hw, hw):
            off = rot_m @ Vector((0.0, dy, dz))
            pbr.add_box(f"{prefix}_Chord_{int(dy*100)}_{int(dz*100)}", (length, 0.055, 0.055), location=tuple(mid + off), rotation=rot_e, mat=mat_truss, col=col)
    for b in range(n_bays + 1):
        frac = (b / float(n_bays)) - 0.5
        bpos = mid + rot_m @ Vector((frac * length, 0.0, 0.0))
        pbr.add_box(f"{prefix}_Frame_{b}", (0.045, width + 0.04, width + 0.04), location=tuple(bpos), rotation=rot_e, mat=mat_truss, col=col)


def build_dnb_line_arrays_and_concert_trusses(
    col, mat_truss, mat_speaker, mat_speaker_grille, mat_dark_steel, mat_chrome, mat_lens_blue, mat_lens_magenta, mat_lens_amber
):
    """
    REAL Celebration Centre Harare (loc10_mondo_1.png) audio & lighting rig:
      - THREE flown curved black d&b Y-Series line-array clusters (Left, Center, Right) w/ perforated front grilles,
        side rigging bumpers, flying frames, chain hoists, safety cables & flown cardioid subwoofers
      - Straight upstage aluminum concert truss + TWO angled diagonal overhead aluminum stage trusses
      - Moving-head concert fixtures glowing royal-blue, electric-magenta & warm-amber!
    """
    # 1. THREE Flown Curved Black d&b Y-Series Line-Array Clusters (Left, Center, Right) hung from ceiling speaker ports!
    cluster_specs = [
        ("Left", -10.5, 3.05, 10, 4, math.radians(10.0), 12.65),
        ("Center", 0.0, 3.00, 6, 3, 0.0, 12.85),
        ("Right", 10.5, 3.05, 10, 4, math.radians(-10.0), 12.65),
    ]
    for tag, ax, ay, n_cabs, n_subs, yaw, top_z in cluster_specs:
        cab_w = 1.18 if tag != "Center" else 1.28
        # Heavy black steel flying bumper frame, top spreader crossbars, chain hoists & angled safety cables
        pbr.add_box(f"DnbRigFrame_{tag}", (cab_w + 0.42, 1.48, 0.16), location=(ax, ay + 0.28, top_z + 0.34), rotation=(0.0, 0.0, yaw), mat=mat_dark_steel, bevel=0.02, col=col)
        pbr.add_box(f"DnbFlyBumperBeam_{tag}", (0.18, 1.62, 0.22), location=(ax, ay + 0.24, top_z + 0.48), rotation=(0.0, 0.0, yaw), mat=mat_dark_steel, bevel=0.02, col=col)
        for ch_x in (-0.52, 0.52):
            for ch_y in (-0.32, 0.52):
                pbr.add_cylinder(f"DnbHoistChain_{tag}_{int(ch_x*10)}_{int(ch_y*10)}", 0.022, 2.2, 8, (ax + ch_x, ay + ch_y, top_z + 1.42), mat=mat_dark_steel, col=col)
            # Angled steel safety wire cables flanking the hoist chains into the ceiling port
            pbr.add_cylinder(
                f"DnbSafetyCable_{tag}_{int(ch_x*10)}",
                0.011, 2.45, 6,
                (ax + ch_x * 1.18, ay + 0.10, top_z + 1.46),
                rotation=(math.radians(8.0), math.radians(-10.0 if ch_x > 0 else 10.0), 0.0),
                mat=mat_chrome,
                col=col,
            )

        # Curved J-array of matte-black d&b Y-Series cabinets with recessed perforated acoustic grilles & side rigging bumpers!
        for c in range(n_cabs):
            tilt = math.radians(2.8 * c + (4.0 if tag == "Center" else 0.0))
            cz = top_z - c * 0.34
            cy = ay - 0.045 * (c * c) * 0.32
            rot_m = Euler((tilt, 0.0, yaw), "XYZ").to_matrix()
            pbr.add_box(
                f"DnbLineArrayCab_{tag}_{c}",
                (cab_w, 0.56, 0.305),
                location=(ax, cy, cz),
                rotation=(tilt, 0.0, yaw),
                mat=mat_speaker,
                bevel=0.02,
                col=col,
            )
            # Front perforated acoustic steel grille plate facing the audience (-Y local)
            g_off = rot_m @ Vector((0.0, -0.285, 0.0))
            pbr.add_box(
                f"DnbCabGrille_{tag}_{c}",
                (cab_w - 0.10, 0.03, 0.265),
                location=(ax + g_off.x, cy + g_off.y, cz + g_off.z),
                rotation=(tilt, 0.0, yaw),
                mat=mat_speaker_grille,
                uv_scale=2.4,
                col=col,
            )
            # Left & right side rigging bumper bars + silver locking splay pins
            for s_side in (-1.0, 1.0):
                b_off = rot_m @ Vector((s_side * (cab_w * 0.5 + 0.025), -0.06, 0.0))
                pbr.add_box(
                    f"DnbSideBumper_{tag}_{c}_{int(s_side)}",
                    (0.045, 0.34, 0.27),
                    location=(ax + b_off.x, cy + b_off.y, cz + b_off.z),
                    rotation=(tilt, 0.0, yaw),
                    mat=mat_dark_steel,
                    col=col,
                )
            if c % 2 == 0:
                pbr.add_box(f"DnbLink_{tag}_{c}", (cab_w + 0.11, 0.06, 0.075), location=(ax, cy - 0.10, cz), rotation=(tilt, 0.0, yaw), mat=mat_chrome, col=col)

        # Flown Cardioid Subwoofers directly behind each line array cluster (matching loc10_mondo_1.png!)
        for s in range(n_subs):
            sz = top_z - 0.18 - s * 0.68
            sub_w = 1.26 if tag != "Center" else 1.65
            pbr.add_box(
                f"DnbFlownSub_{tag}_{s}",
                (sub_w, 0.88, 0.62),
                location=(ax, ay + 0.85, sz),
                rotation=(0.0, 0.0, yaw),
                mat=mat_speaker,
                bevel=0.025,
                col=col,
            )
            pbr.add_box(
                f"DnbFlownSubGrille_{tag}_{s}",
                (sub_w - 0.12, 0.03, 0.54),
                location=(ax, ay + 0.40, sz),
                rotation=(0.0, 0.0, yaw),
                mat=mat_speaker_grille,
                uv_scale=2.0,
                col=col,
            )

    # 2. Upstage Straight Aluminum Box Truss across the recessed black stage box (Y = 12.6, Z = 9.7)
    _add_truss_segment(col, "UpstageTruss", Vector((-10.8, 12.6, 9.7)), Vector((10.8, 12.6, 9.7)), 0.48, mat_truss, n_bays=12)
    # Mid-stage higher lighting bar truss (Y = 8.4, Z = 10.6)
    _add_truss_segment(col, "MidStageTruss", Vector((-10.4, 8.4, 10.6)), Vector((10.4, 8.4, 10.6)), 0.44, mat_truss, n_bays=10)
    # TWO Iconic Angled Diagonal Aluminum Stage Trusses (exact loc10_mondo_1.png silhouette!)
    _add_truss_segment(col, "AngledTruss_W", Vector((-9.4, 7.6, 9.95)), Vector((-3.2, 11.4, 10.55)), 0.44, mat_truss, n_bays=7)
    _add_truss_segment(col, "AngledTruss_E", Vector((3.2, 11.4, 10.55)), Vector((9.4, 7.6, 9.95)), 0.44, mat_truss, n_bays=7)

    # Moving-head concert spotlights rigged across upstage & angled trusses (vivid royal-blue, magenta & amber lenses!)
    lens_cycle = [mat_lens_blue, mat_lens_amber, mat_lens_magenta, mat_lens_blue, mat_lens_amber]
    # Upstage truss fixtures
    for idx, sx in enumerate(range(-9, 10, 2)):
        lmat = lens_cycle[idx % len(lens_cycle)]
        pbr.add_box(f"UpstageSpotYoke_{idx}", (0.30, 0.24, 0.34), location=(float(sx), 12.6, 9.25), mat=mat_speaker, bevel=0.02, col=col)
        pbr.add_cylinder(f"UpstageSpotLens_{idx}", 0.13, 0.28, 12, (float(sx), 12.48, 9.02), rotation=(math.radians(48.0), 0.0, 0.0), mat=lmat, col=col)

    # Mid-stage & angled truss royal-blue + magenta wash fixtures
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        for k in range(5):
            t = (k + 0.5) / 5.0
            px = side * (3.2 + t * 6.2)
            py = 11.4 - t * 3.8
            pz = 10.55 - t * 0.60
            lmat = mat_lens_blue if k % 2 == 0 else mat_lens_magenta
            pbr.add_box(f"AngledSpotYoke_{s_tag}_{k}", (0.28, 0.24, 0.32), location=(px, py, pz - 0.42), mat=mat_speaker, bevel=0.02, col=col)
            pbr.add_cylinder(f"AngledSpotLens_{s_tag}_{k}", 0.13, 0.26, 12, (px, py - 0.06, pz - 0.64), rotation=(math.radians(38.0), 0.0, 0.0), mat=lmat, col=col)

    # High Front-of-House Technical Catwalk Truss (placed high at Z = 13.8, Y = -4.5 so it NEVER blocks the proscenium view!)
    _add_truss_segment(col, "FohCatwalkTruss", Vector((-16.0, -4.5, 13.8)), Vector((16.0, -4.5, 13.8)), 0.52, mat_truss, n_bays=14)
    pbr.add_box("FohCatwalkDeck", (34.0, 0.95, 0.08), location=(0.0, -5.45, 13.9), mat=mat_dark_steel, col=col)
    for sx in (-10.0, -5.0, 0.0, 5.0, 10.0):
        pbr.add_box(f"FohSpotYoke_{int(sx)}", (0.34, 0.28, 0.36), location=(sx, -4.5, 13.35), mat=mat_speaker, col=col)
        pbr.add_cylinder(f"FohSpotLens_{int(sx)}", 0.14, 0.30, 12, (sx, -4.35, 13.10), rotation=(math.radians(52.0), 0.0, 0.0), mat=mat_lens_blue if abs(sx) > 6.0 else mat_lens_amber, col=col)


def _make_soft_volumetric_beam_mat(name: str, rgb, strength: float = 0.65):
    """Preview-ONLY feathered Fresnel+gradient additive-style volumetric spotlight shaft shader (ZERO hard cone edges!)."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    mat.blend_method = "BLEND"
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (620, 0)
    mix_sh = nt.nodes.new("ShaderNodeMixShader")
    mix_sh.location = (380, 0)
    transp = nt.nodes.new("ShaderNodeBsdfTransparent")
    transp.location = (120, 120)
    emit = nt.nodes.new("ShaderNodeEmission")
    emit.location = (120, -120)
    emit.inputs["Color"].default_value = (rgb[0], rgb[1], rgb[2], 1.0)
    emit.inputs["Strength"].default_value = strength

    # Soft radial edge falloff via Layer Weight Facing (1 at center, 0 at silhouette edge -> power 2.4)
    lw = nt.nodes.new("ShaderNodeLayerWeight")
    lw.location = (-520, 200)
    lw.inputs["Blend"].default_value = 0.5
    inv_f = nt.nodes.new("ShaderNodeMath")
    inv_f.operation = "SUBTRACT"
    inv_f.inputs[0].default_value = 1.0
    inv_f.location = (-320, 200)
    pow_f = nt.nodes.new("ShaderNodeMath")
    pow_f.operation = "POWER"
    pow_f.inputs[1].default_value = 2.6
    pow_f.use_clamp = True
    pow_f.location = (-140, 200)

    # Smooth longitudinal attenuation along UV.y (0 at wide floor end -> 1 near top lens -> smooth fade right at rim)
    tc = nt.nodes.new("ShaderNodeTexCoord")
    tc.location = (-680, -120)
    sep = nt.nodes.new("ShaderNodeSeparateXYZ")
    sep.location = (-480, -120)
    ramp = nt.nodes.new("ShaderNodeValToRGB")
    ramp.location = (-240, -120)
    cr = ramp.color_ramp
    cr.interpolation = "B_SPLINE"
    cr.elements[0].position = 0.0
    cr.elements[0].color = (0.0, 0.0, 0.0, 1.0)
    cr.elements[1].position = 0.78
    cr.elements[1].color = (0.42, 0.42, 0.42, 1.0)
    e_top = cr.elements.new(0.96)
    e_top.color = (0.88, 0.88, 0.88, 1.0)
    e_tip = cr.elements.new(1.0)
    e_tip.color = (0.25, 0.25, 0.25, 1.0)

    mul = nt.nodes.new("ShaderNodeMath")
    mul.operation = "MULTIPLY"
    mul.use_clamp = True
    mul.location = (120, 240)

    # Restrict beam contribution cleanly to Camera & Glossy reflections (so dark teak stage reflects beams, zero shadow blocking!)
    lp = nt.nodes.new("ShaderNodeLightPath")
    lp.location = (-140, 420)
    ray_max = nt.nodes.new("ShaderNodeMath")
    ray_max.operation = "MAXIMUM"
    ray_max.location = (40, 420)
    mul_ray = nt.nodes.new("ShaderNodeMath")
    mul_ray.operation = "MULTIPLY"
    mul_ray.use_clamp = True
    mul_ray.location = (230, 240)

    nt.links.new(lw.outputs["Facing"], inv_f.inputs[1])
    nt.links.new(inv_f.outputs["Value"], pow_f.inputs[0])
    nt.links.new(tc.outputs["UV"], sep.inputs["Vector"])
    nt.links.new(sep.outputs["Y"], ramp.inputs["Fac"])
    nt.links.new(pow_f.outputs["Value"], mul.inputs[0])
    nt.links.new(ramp.outputs["Color"], mul.inputs[1])
    nt.links.new(lp.outputs["Is Camera Ray"], ray_max.inputs[0])
    nt.links.new(lp.outputs["Is Glossy Ray"], ray_max.inputs[1])
    nt.links.new(mul.outputs["Value"], mul_ray.inputs[0])
    nt.links.new(ray_max.outputs["Value"], mul_ray.inputs[1])

    nt.links.new(mul_ray.outputs["Value"], mix_sh.inputs["Fac"])
    nt.links.new(transp.outputs["BSDF"], mix_sh.inputs[1])
    nt.links.new(emit.outputs["Emission"], mix_sh.inputs[2])
    nt.links.new(mix_sh.outputs["Shader"], out.inputs["Surface"])
    return mat


def _add_volumetric_beam_cone(pcol, name: str, origin, target, r_top: float, r_bot: float, mat):
    """Create an open-ended smooth tapered volumetric light-beam cone from origin (lens) -> target (stage)."""
    p0 = Vector(origin)
    p1 = Vector(target)
    vec = p1 - p0
    length = vec.length
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    n_seg = 24
    n_ring = 8
    rings = []
    for ir in range(n_ring + 1):
        t = ir / float(n_ring)  # 0 = bottom (p1), 1 = top lens (p0)
        z = (t - 0.5) * length
        rad = r_bot * (1.0 - t) + r_top * t
        row = []
        for iseg in range(n_seg):
            ang = (iseg / float(n_seg)) * math.tau
            row.append(bm.verts.new(Vector((math.cos(ang) * rad, math.sin(ang) * rad, z))))
        rings.append(row)
    for ir in range(n_ring):
        v0, v1 = ir / float(n_ring), (ir + 1) / float(n_ring)
        for iseg in range(n_seg):
            ns = (iseg + 1) % n_seg
            u0, u1 = iseg / float(n_seg), (iseg + 1) / float(n_seg)
            f = bm.faces.new((rings[ir][iseg], rings[ir][ns], rings[ir + 1][ns], rings[ir + 1][iseg]))
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.location = (p0 + p1) * 0.5
    # Local +Z points from p1 (bottom) toward p0 (lens top)
    q = Vector((0.0, 0.0, 1.0)).rotation_difference((p0 - p1).normalized())
    obj.rotation_euler = q.to_euler()
    obj.data.materials.append(mat)
    pbr.set_smooth_by_angle(obj)
    try:
        obj.visible_shadow = False
        obj.visible_diffuse = False
        obj.visible_volume_scatter = False
    except Exception:
        pass
    pcol.objects.link(obj)
    return obj


def _add_preview_celebration_concert_lighting():
    """
    REAL Celebration Centre Harare (loc10_mondo_1.png) dramatic DSLR concert lighting for Preview 02 ONLY:
      - Deep moody cinema contrast (low house ambient so stage beams & LED screens POP!)
      - Visible feathered volumetric royal-blue, golden-amber & electric-magenta spotlight shafts slicing through stage air
      - Intense royal-blue / violet architectural uplights grazing the crisp white proscenium wings & ministry banners
      - Glossy colored specular light pools dancing across the dark varnished Rhodesian teak stage floor
      - Bounded theatrical haze box inside the recessed proscenium stage
    """
    pcol = pbr.ensure_collection("PreviewOnly_ConcertLights")
    specs = [
        # Intense Royal-Blue overhead stage wash spotlights cutting down from trusses
        ("PrevConcert_BlueL", "SPOT", (-6.8, 9.0, 10.1), (math.radians(16.0), math.radians(-18.0), 0.0), 54000.0, (0.04, 0.18, 1.0), 28.0, 0.42),
        ("PrevConcert_BlueC", "SPOT", (0.0, 9.4, 10.2), (math.radians(14.0), 0.0, 0.0), 48000.0, (0.05, 0.24, 1.0), 30.0, 0.48),
        ("PrevConcert_BlueR", "SPOT", (6.8, 9.0, 10.1), (math.radians(16.0), math.radians(18.0), 0.0), 54000.0, (0.04, 0.18, 1.0), 28.0, 0.42),
        # Electric-Magenta accent beams sweeping over the drum shield, grand piano & right stage floor
        ("PrevConcert_MagR", "SPOT", (5.2, 11.4, 9.2), (math.radians(-24.0), math.radians(18.0), 0.0), 46000.0, (1.0, 0.04, 0.62), 26.0, 0.40),
        ("PrevConcert_MagL", "SPOT", (-5.0, 11.4, 9.2), (math.radians(-22.0), math.radians(-14.0), 0.0), 32000.0, (0.96, 0.06, 0.78), 28.0, 0.45),
        # Warm Golden-Amber / Lemon-Gold concert beams slashing dramatically onto choir risers, pulpit & drum kit (loc10_mondo_1.png!)
        ("PrevConcert_AmberL", "SPOT", (-4.8, 12.2, 9.1), (math.radians(-26.0), math.radians(-12.0), 0.0), 52000.0, (1.0, 0.80, 0.12), 22.0, 0.35),
        ("PrevConcert_AmberC", "SPOT", (-0.8, 12.2, 9.1), (math.radians(-30.0), math.radians(-4.0), 0.0), 44000.0, (1.0, 0.84, 0.18), 20.0, 0.35),
        ("PrevConcert_AmberR", "SPOT", (3.8, 12.2, 9.1), (math.radians(-25.0), math.radians(14.0), 0.0), 48000.0, (1.0, 0.82, 0.14), 22.0, 0.35),
        # Focused warm-white FOH key light carving the acrylic pulpit & front varnished teak apron without flooding the house!
        ("PrevConcert_FohKey", "SPOT", (0.0, -3.8, 12.4), (math.radians(44.0), 0.0, 0.0), 24000.0, (1.0, 0.88, 0.70), 34.0, 0.55),
        # Iconic Royal-Blue / Violet uplights dramatically grazing the WHITE proscenium side wings & banners (loc10_mondo_1.png!)
        ("PrevProsceniumUplight_W", "SPOT", (-14.6, 2.3, 0.7), (math.radians(160.0), math.radians(-7.0), 0.0), 26000.0, (0.20, 0.30, 1.0), 62.0, 0.65),
        ("PrevProsceniumUplight_E", "SPOT", (14.6, 2.3, 0.7), (math.radians(160.0), math.radians(7.0), 0.0), 26000.0, (0.34, 0.24, 1.0), 62.0, 0.65),
        # Restrained cool-violet architectural graze on upper white proscenium header so the 3 black d&b arrays cast real dark contrast shadows!
        ("PrevProsceniumHeaderFill", "AREA", (0.0, -4.2, 11.4), (math.radians(74.0), 0.0, 0.0), 2100.0, (0.76, 0.80, 1.0), 0.0, 0.0),
        # Moody low-key house seating accent so foreground burgundy seats look dark, rich & cinema-lit (NOT bright flat grey!)
        ("PrevHouseBowl_W", "SPOT", (-9.5, -8.8, 10.6), (math.radians(16.0), 0.0, math.radians(-10.0)), 1450.0, (0.95, 0.72, 0.62), 68.0, 0.75),
        ("PrevHouseBowl_E", "SPOT", (9.5, -8.8, 10.6), (math.radians(16.0), 0.0, math.radians(10.0)), 1450.0, (0.95, 0.72, 0.62), 68.0, 0.75),
    ]
    for name, ltype, loc, rot, energy, col_rgb, spot_deg, blend in specs:
        ld = bpy.data.lights.new(name, type=ltype)
        ld.energy = energy
        ld.color = col_rgb
        if ltype == "SPOT":
            ld.spot_size = math.radians(spot_deg)
            ld.spot_blend = blend
            ld.shadow_soft_size = 0.35
        elif ltype == "AREA":
            ld.size = 14.0
        lo = bpy.data.objects.new(name, ld)
        lo.location = Vector(loc)
        lo.rotation_euler = Euler(rot, "XYZ")
        pcol.objects.link(lo)

    # Preview-ONLY feathered volumetric concert spotlight shafts anchored to overhead truss moving-head fixtures!
    mat_beam_blue = _make_soft_volumetric_beam_mat("PrevBeam_RoyalBlue", (0.08, 0.32, 1.0), strength=1.55)
    mat_beam_amber = _make_soft_volumetric_beam_mat("PrevBeam_WarmGold", (1.0, 0.84, 0.16), strength=1.65)
    mat_beam_mag = _make_soft_volumetric_beam_mat("PrevBeam_ElectricMagenta", (1.0, 0.08, 0.68), strength=1.50)

    beam_specs = [
        # Royal-blue diagonal sweeping shafts from angled & upstage trusses
        ("Beam_Blue_W1", (-8.4, 8.2, 9.35), (-5.2, 6.2, 1.4), 0.14, 1.75, mat_beam_blue),
        ("Beam_Blue_W2", (-6.0, 9.6, 9.65), (-2.2, 7.6, 1.5), 0.14, 1.85, mat_beam_blue),
        ("Beam_Blue_C1", (-1.0, 12.4, 8.95), (-3.8, 8.8, 1.8), 0.13, 1.65, mat_beam_blue),
        ("Beam_Blue_C2", (1.0, 12.4, 8.95), (3.4, 8.6, 1.8), 0.13, 1.65, mat_beam_blue),
        ("Beam_Blue_E1", (6.0, 9.6, 9.65), (2.4, 7.4, 1.5), 0.14, 1.85, mat_beam_blue),
        ("Beam_Blue_E2", (8.4, 8.2, 9.35), (5.8, 6.4, 1.4), 0.14, 1.75, mat_beam_blue),
        # Warm golden-amber worship rays slashing down through stage air (signature look of loc10_mondo_1.png!)
        ("Beam_Amber_L1", (-7.0, 12.4, 8.95), (-4.2, 9.6, 2.0), 0.13, 1.45, mat_beam_amber),
        ("Beam_Amber_L2", (-3.0, 12.4, 8.95), (-5.6, 9.8, 2.0), 0.13, 1.50, mat_beam_amber),
        ("Beam_Amber_R1", (3.0, 12.4, 8.95), (0.6, 6.2, 1.6), 0.13, 1.55, mat_beam_amber),
        ("Beam_Amber_R2", (7.0, 12.4, 8.95), (4.6, 9.2, 1.8), 0.13, 1.50, mat_beam_amber),
        # Electric hot-magenta cross-beams over drum shield, piano & stage center
        ("Beam_Mag_L1", (-4.8, 10.4, 9.80), (-0.8, 6.8, 1.5), 0.14, 1.65, mat_beam_mag),
        ("Beam_Mag_R1", (4.8, 10.4, 9.80), (1.8, 8.6, 1.6), 0.14, 1.70, mat_beam_mag),
        ("Beam_Mag_R2", (5.0, 12.4, 8.95), (7.6, 8.4, 1.6), 0.13, 1.55, mat_beam_mag),
    ]
    for bname, b_orig, b_targ, rt, rb, bmat in beam_specs:
        _add_volumetric_beam_cone(pcol, bname, b_orig, b_targ, rt, rb, bmat)

    # Bounded subtle theatrical stage haze volume inside the recessed stage box ONLY (fast, volume_bounces=0)
    mat_haze = bpy.data.materials.new("PreviewOnly_StageHazeVol")
    mat_haze.use_nodes = True
    nt = mat_haze.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputMaterial")
    vol = nt.nodes.new("ShaderNodeVolumeScatter")
    vol.inputs["Color"].default_value = (0.76, 0.84, 1.0, 1.0)
    vol.inputs["Density"].default_value = 0.011
    vol.inputs["Anisotropy"].default_value = 0.78
    nt.links.new(vol.outputs["Volume"], out.inputs["Volume"])
    pbr.add_box("PreviewOnly_StageHazeBox", (22.4, 10.8, 9.8), location=(0.0, 10.5, 6.2), mat=mat_haze, col=pcol)


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_Megachurch_Auditorium")

    # REAL PolyHaven Photogrammetry PBR materials calibrated against Celebration Centre Harare (loc10_mondo_1.png)
    mat_stage_teak = pbr.make_rhodesian_teak_plank_pbr_mat("Mat_StageRhodesianTeak", size=384)
    mat_carpet = pbr.make_acoustic_carpet_pbr_mat("Mat_CharcoalAcousticCarpet", tint=(0.052, 0.055, 0.068), size=256)
    mat_aisle = pbr.make_acoustic_carpet_pbr_mat("Mat_GrandAisleCharcoalRunner", tint=(0.088, 0.032, 0.044), size=256)
    mat_burgundy = pbr.make_burgundy_theater_fabric_pbr_mat("Mat_DeepBurgundyTheaterSeat", size=256)
    mat_acoustic_fabric = pbr.make_acoustic_fabric_pbr_mat("Mat_CharcoalAcousticFabric", tint=(0.040, 0.043, 0.054), size=256)
    mat_black_stage = pbr.make_acoustic_fabric_pbr_mat("Mat_ProsceniumMatteBlack", tint=(0.014, 0.015, 0.020), size=256)
    mat_white_plaster = pbr.make_architectural_white_plaster_pbr_mat("Mat_ProsceniumWhitePlaster", size=384)
    mat_timber_slats = pbr.make_acoustic_timber_mat("Mat_AcousticTimberSlats", size=384)
    mat_ministry_banner = pbr.make_proscenium_ministry_banner_pbr_mat("Mat_ProsceniumMinistryBanner", w=256, h=512)
    mat_speaker_grille = pbr.make_dnb_speaker_grille_pbr_mat("Mat_DnbSpeakerGrille", size=192)

    # Split DEEP HIGH-CONTRAST vibrant LED stage walls matching loc10_mondo_1.png (ZERO washed-out pastel!)
    mat_led_left = pbr.make_emissive_graphic_mat("Mat_CelebrationLedLeft", pbr.generate_celebration_led_left_rgba(512, 256), emission_strength=2.25, roughness=0.18)
    mat_led_right = pbr.make_emissive_graphic_mat("Mat_CelebrationLedRight", pbr.generate_celebration_led_right_rgba(512, 256), emission_strength=2.55, roughness=0.18)

    mat_brushed_steel = pbr.make_brushed_metal_pbr_mat("Mat_LecternBrushedSteel", (0.74, 0.76, 0.80), metallic=0.90, rough_base=0.25, size=192)
    mat_bronze = pbr.make_solid_pbr_mat("Mat_StageBronze", (0.14, 0.10, 0.075), metallic=0.82, roughness=0.32)
    mat_gold = pbr.make_solid_pbr_mat("Mat_StageBrassGold", (0.86, 0.66, 0.22), metallic=0.92, roughness=0.24)
    mat_chrome = pbr.make_solid_pbr_mat("Mat_StageChrome", (0.88, 0.90, 0.92), metallic=0.96, roughness=0.14)
    mat_clear_acrylic = pbr.make_solid_pbr_mat("Mat_ClearAcrylicShield", (0.86, 0.94, 0.98), metallic=0.02, roughness=0.04, alpha=0.16, transmission=0.0, ior=1.15)
    mat_ebony = pbr.make_solid_pbr_mat("Mat_GrandPianoEbony", (0.022, 0.022, 0.028), metallic=0.05, roughness=0.08, coat_weight=0.90)
    mat_ivory = pbr.make_solid_pbr_mat("Mat_InstrumentIvory", (0.88, 0.86, 0.80), roughness=0.42)
    mat_dark_steel = pbr.make_solid_pbr_mat("Mat_StageRigBlackSteel", (0.042, 0.045, 0.052), metallic=0.70, roughness=0.36)
    mat_seat_steel = pbr.make_solid_pbr_mat("Mat_TheaterSeatFrameSteel", (0.040, 0.042, 0.050), metallic=0.55, roughness=0.44)
    mat_truss = pbr.make_solid_pbr_mat("Mat_GalvanizedTrussAlum", (0.72, 0.75, 0.79), metallic=0.90, roughness=0.24)
    mat_speaker = pbr.make_solid_pbr_mat("Mat_DnbLineArrayBlack", (0.024, 0.026, 0.030), metallic=0.22, roughness=0.58)

    mat_step_glow = pbr.make_solid_pbr_mat("Mat_AisleStepLED", (1.0, 0.74, 0.30), roughness=0.2, emission=(1.0, 0.72, 0.24), emission_strength=3.0)
    mat_cove_glow = pbr.make_solid_pbr_mat("Mat_StageCoveWarmLED", (1.0, 0.80, 0.46), roughness=0.2, emission=(1.0, 0.76, 0.38), emission_strength=3.2)
    mat_blue_lip_led = pbr.make_solid_pbr_mat("Mat_StageBlueLipLED", (0.20, 0.52, 1.0), roughness=0.2, emission=(0.16, 0.46, 1.0), emission_strength=3.5)
    mat_lens_blue = pbr.make_solid_pbr_mat("Mat_ConcertLensBlue", (0.12, 0.38, 1.0), roughness=0.08, emission=(0.10, 0.36, 1.0), emission_strength=15.0)
    mat_lens_magenta = pbr.make_solid_pbr_mat("Mat_ConcertLensMagenta", (1.0, 0.12, 0.72), roughness=0.08, emission=(1.0, 0.08, 0.68), emission_strength=15.0)
    mat_lens_amber = pbr.make_solid_pbr_mat("Mat_ConcertLensAmber", (1.0, 0.86, 0.26), roughness=0.08, emission=(1.0, 0.82, 0.20), emission_strength=15.0)

    build_auditorium_floor_and_terraced_bowl(
        col, mat_carpet, mat_aisle, mat_step_glow, mat_burgundy, mat_seat_steel, mat_stage_teak, mat_acoustic_fabric, mat_timber_slats, mat_bronze
    )
    build_celebration_proscenium_surround(
        col, mat_white_plaster, mat_black_stage, mat_timber_slats, mat_ministry_banner, mat_bronze, mat_dark_steel
    )
    build_worship_stage_led_and_choir(
        col, mat_stage_teak, mat_acoustic_fabric, mat_carpet, mat_led_left, mat_led_right,
        mat_gold, mat_brushed_steel, mat_clear_acrylic, mat_dark_steel, mat_chrome, mat_ebony,
        mat_burgundy, mat_ivory, mat_cove_glow, mat_blue_lip_led, mat_speaker_grille,
    )
    build_dnb_line_arrays_and_concert_trusses(
        col, mat_truss, mat_speaker, mat_speaker_grille, mat_dark_steel, mat_chrome, mat_lens_blue, mat_lens_magenta, mat_lens_amber
    )

    # Export clean GLB strictly <= 2.38 MB BEFORE adding temporary preview concert lights, volumetric beams & haze!
    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_auditorium_stage.glb")
    pbr.audit_and_export_glb(out_glb)

    # Add dramatic Celebration Centre Harare royal-blue / magenta / amber concert lighting, volumetric beams & Fog Glow for Preview 02
    _add_preview_celebration_concert_lighting()
    pbr.enable_preview_ao_crevices(strength=0.28, distance=0.50)
    out_png = os.path.join(pbr.PREVIEW_OUT_DIR, "02_auditorium_stage_av.png")
    pbr.render_cycles_agx_preview(
        out_png,
        cam_location=(0.0, -13.8, 4.5),
        look_at=(0.0, 9.0, 5.5),
        lens=25.0,
        samples=56,
        width=1280,
        height=720,
        sky_mode="interior_worship",
        world_ambient_strength=0.035,
        exposure=-0.05,
        dof_fstop=5.0,
        glare_threshold=1.0,
        glare_mix=-0.25,
        glare_size=8,
    )


if __name__ == "__main__":
    main()
