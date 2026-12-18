#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Mount Pleasant Megachurch Grand Architectural Shell & Forecourt Plaza (v2).
Photorealistic Harare Celebration Centre / contemporary Zimbabwean mega-auditorium architecture:
  - Rich Harare terracotta face-brick wing walls (brick_terracotta + deep warm clay tint + normal map)
  - Architectural fluted precast concrete pilasters & 8 monumental fluted colonnade columns (modern_concrete + sandstone)
  - Crisp 3D extruded brushed-gold DejaVuSans-Bold lettering ("MOUNT PLEASANT TABERNACLE") on dark anodized-bronze fascia
  - Crystal-clear dark-mullioned curtain-wall lobby glass (Alpha=0.10, IOR=1.12) revealing warm lit atrium foyer & grand steps inside
  - Open grand double foyer entrance (X in [-4.8, 4.8] completely unobstructed for solo & 2P co-op walk-in/walk-out)
  - Organic gently curved tapered furrowed-bark Queen Palms + arched natural leaflet fronds & Harare Jacarandas
  - Real harare_earth + grass_highveld lawns + dense ornamental leaf-card hedge planter beds
  - Curved cloth-wave Zimbabwean national flag & ceremonial church banner on tapered brushed-aluminum flagpoles w/ brass finials
  - Grounded Harare asphalt & landscaped site context for Cycles AgX 1280x720 preview (ZERO floating slab edges!)

Blender coords (Z-up, -Y front/south -> Godot Y-up, +Z front/south).
Exports: assets/models/mount_pleasant_loc10/megachurch_exterior_shell.glb (<= 2.2 MB)
Preview: .../scratch/loc10_previews_v2/01_megachurch_exterior.png (1280x720, 36 samples, AgX)
"""

import math
import os
import sys
import bmesh
import bpy
from mathutils import Euler, Vector

sys.path.insert(0, os.path.dirname(__file__))
import pbr_materials_common as pbr


def build_faceted_sanctuary_walls(col, mat_concrete, mat_sandstone, mat_brick, mat_bronze, mat_roof):
    """Monumental contemporary precast concrete, sandstone & Harare terracotta face-brick auditorium envelope."""
    wall_h = 15.2
    for side in (-1.0, 1.0):
        wx = side * 25.5
        s_tag = "E" if side > 0 else "W"
        pbr.add_box(
            f"Sanctuary_SideWall_{s_tag}",
            (1.1, 34.0, wall_h),
            location=(wx, 2.0, wall_h * 0.5),
            mat=mat_concrete,
            bevel=0.06,
            uv_scale=0.16,
            col=col,
        )
        # Warm Zimbabwean sandstone horizontal dado plinth
        pbr.add_box(
            f"Sanctuary_SandstoneBand_{s_tag}",
            (1.38, 34.4, 3.4),
            location=(wx, 2.0, 1.7),
            mat=mat_sandstone,
            bevel=0.05,
            uv_scale=0.20,
            col=col,
        )
        # 7 deep tapered architectural concrete buttress fins along each flank
        for i in range(7):
            by = -13.0 + i * 5.0
            pbr.add_box(
                f"ButtressFin_{s_tag}_{i}",
                (1.65, 0.76, wall_h + 0.8),
                location=(wx + side * 0.75, by, (wall_h + 0.8) * 0.5),
                mat=mat_concrete,
                bevel=0.05,
                uv_scale=0.22,
                col=col,
            )
            if i < 6:
                pbr.add_box(
                    f"SideAccentTrim_{s_tag}_{i}",
                    (0.28, 1.8, 7.6),
                    location=(wx + side * 0.58, by + 2.5, 9.2),
                    mat=mat_bronze,
                    bevel=0.03,
                    col=col,
                )

        # Rich Harare face-brick acoustic wing extensions flanking the front facade
        wing_rot_z = -side * math.radians(11.0)
        wing_cx, wing_cy = side * 19.6, -15.2
        pbr.add_box(
            f"FrontWingWall_{s_tag}",
            (11.6, 1.45, 13.8),
            location=(wing_cx, wing_cy, 6.9),
            rotation=(0.0, 0.0, wing_rot_z),
            mat=mat_brick,
            bevel=0.06,
            uv_scale=0.26,
            col=col,
        )
        # Architectural sandstone base plinth & horizontal string courses breaking up brick expanse
        for band_i, (bz, bh, bd) in enumerate([(1.0, 2.0, 1.66), (6.8, 0.42, 1.62), (14.0, 0.62, 1.82)]):
            pbr.add_box(
                f"FrontWingStoneCourse_{s_tag}_{band_i}",
                (12.0, bd, bh),
                location=(wing_cx, wing_cy, bz),
                rotation=(0.0, 0.0, wing_rot_z),
                mat=mat_sandstone,
                bevel=0.04,
                uv_scale=0.22,
                col=col,
            )
        # Architectural fluted precast concrete pilasters articulated across each brick wing!
        cos_w, sin_w = math.cos(wing_rot_z), math.sin(wing_rot_z)
        for p_idx, local_x in enumerate((-4.6, -1.5, 1.6, 4.7)):
            px = wing_cx + local_x * cos_w + 0.68 * sin_w
            py = wing_cy + local_x * sin_w - 0.68 * cos_w
            pbr.add_box(
                f"FrontWingPilaster_{s_tag}_{p_idx}",
                (0.68, 0.42, 13.4),
                location=(px, py, 6.9),
                rotation=(0.0, 0.0, wing_rot_z),
                mat=mat_concrete,
                bevel=0.04,
                uv_scale=0.25,
                col=col,
            )
            # Recessed dark bronze vertical shadow reveal flanking pilaster
            rx = wing_cx + (local_x + 0.36) * cos_w + 0.74 * sin_w
            ry = wing_cy + (local_x + 0.36) * sin_w - 0.74 * cos_w
            pbr.add_box(
                f"FrontWingReveal_{s_tag}_{p_idx}",
                (0.08, 0.16, 11.4),
                location=(rx, ry, 7.6),
                rotation=(0.0, 0.0, wing_rot_z),
                mat=mat_bronze,
                col=col,
            )
        # Architectural rainwater downpipe w/ roof hopper box & wall clamp collars on outer brick wing corner
        dp_lx = side * 4.95
        dp_x = wing_cx + dp_lx * cos_w + 0.82 * sin_w
        dp_y = wing_cy + dp_lx * sin_w - 0.82 * cos_w
        pbr.add_cylinder(f"WingDownpipe_{s_tag}", 0.072, 13.2, 10, (dp_x, dp_y, 6.75), mat=mat_bronze, col=col)
        pbr.add_box(f"WingDownpipeHopper_{s_tag}", (0.34, 0.28, 0.38), location=(dp_x, dp_y, 13.45), rotation=(0.0, 0.0, wing_rot_z), mat=mat_bronze, bevel=0.02, col=col)
        for ci, cz in enumerate((2.4, 5.6, 8.8, 11.8)):
            pbr.add_cylinder(f"WingDownpipeClamp_{s_tag}_{ci}", 0.095, 0.08, 10, (dp_x, dp_y, cz), mat=mat_bronze, col=col)

    # Rear (north) wall behind stage & vault corridor (preserving open walkable passage X in [-7.2, 7.2])
    for side in (-1.0, 1.0):
        pbr.add_box(
            f"RearWallWing_{'E' if side > 0 else 'W'}",
            (18.5, 1.2, wall_h),
            location=(side * 16.5, 19.0, wall_h * 0.5),
            mat=mat_concrete,
            bevel=0.06,
            uv_scale=0.14,
            col=col,
        )
    pbr.add_box(
        "RearWallLintel",
        (15.2, 1.2, wall_h - 4.2),
        location=(0.0, 19.0, 4.2 + (wall_h - 4.2) * 0.5),
        mat=mat_concrete,
        bevel=0.05,
        uv_scale=0.16,
        col=col,
    )

    # Sweeping vaulted/faceted barrel roof deck with standing-seam bronze ridge ribs
    n_roof_facets = 7
    roof_span_x = 53.0
    for i in range(n_roof_facets):
        t0 = (i / float(n_roof_facets)) - 0.5
        t1 = ((i + 1) / float(n_roof_facets)) - 0.5
        x0, x1 = t0 * roof_span_x, t1 * roof_span_x
        z0 = 15.2 + 3.4 * math.cos(t0 * math.pi)
        z1 = 15.2 + 3.4 * math.cos(t1 * math.pi)
        seg_w = math.hypot(x1 - x0, z1 - z0) + 0.16
        ang_y = -math.atan2(z1 - z0, x1 - x0)
        pbr.add_box(
            f"RoofFacet_{i}",
            (seg_w, 39.8, 0.72),
            location=((x0 + x1) * 0.5, 1.2, (z0 + z1) * 0.5),
            rotation=(0.0, ang_y, 0.0),
            mat=mat_roof,
            bevel=0.04,
            uv_scale=0.14,
            col=col,
        )
        pbr.add_box(
            f"RoofRib_{i}",
            (0.42, 40.6, 0.96),
            location=(x0, 1.2, z0 + 0.22),
            mat=mat_bronze,
            bevel=0.03,
            col=col,
        )


def build_portico_canopy_and_curtainwall(
    col, mat_concrete, mat_sandstone, mat_granite, mat_bronze, mat_stainless, mat_glass, mat_gold, mat_warm_glow, mat_timber_slats
):
    """Sweeping cantilevered portico, 8 fluted colonnade columns, 3D brass text on honed granite fascia, crystal-clear glass & warm atrium foyer."""
    # Broad terraced honed-granite amphitheatre entrance steps stepping gently from plaza (Z=-0.36) up to flush deck (Z=0.0)
    for step_i in range(3):
        sz = -0.36 + step_i * 0.12
        sy = -26.6 + step_i * 1.15
        sw = 34.4 - step_i * 1.8
        pbr.add_box(
            f"AmphitheatreStep_{step_i}",
            (sw, 1.42, 0.14),
            location=(0.0, sy, sz + 0.07),
            mat=mat_granite,
            bevel=0.02,
            uv_scale=0.25,
            col=col,
        )
        # Subtle warm architectural step-lip LED nosing
        pbr.add_box(
            f"AmphitheatreStepGlow_{step_i}",
            (sw - 1.2, 0.05, 0.03),
            location=(0.0, sy - 0.70, sz + 0.12),
            mat=mat_warm_glow,
            col=col,
        )

    # Grand colonnade portico deck (Z = 0.0 flush walkable floor)
    pbr.add_box(
        "PorticoForecourtDeck",
        (38.0, 9.8, 0.24),
        location=(0.0, -21.1, -0.12),
        mat=mat_sandstone,
        bevel=0.03,
        uv_scale=0.20,
        col=col,
    )

    # 8 Monumental FLUTED Precast Concrete Colonnade Columns supporting cantilevered portico canopy
    col_xs = [-15.2, -11.4, -7.6, -4.0, 4.0, 7.6, 11.4, 15.2]
    for idx, cx in enumerate(col_xs):
        cy = -23.6 + abs(cx) * 0.08
        # Two-tier sandstone plinth base
        pbr.add_box(f"PorticoColPlinthLow_{idx}", (1.26, 1.26, 0.34), location=(cx, cy, 0.17), mat=mat_sandstone, bevel=0.03, col=col)
        pbr.add_box(f"PorticoColPlinthTop_{idx}", (1.04, 1.04, 0.36), location=(cx, cy, 0.52), mat=mat_sandstone, bevel=0.03, col=col)
        pbr.add_cylinder(f"PorticoColBaseRing_{idx}", 0.48, 0.14, 18, (cx, cy, 0.75), mat=mat_bronze, col=col)
        # Fluted precast architectural column shaft (12 crisp flutes!)
        pbr.add_fluted_column(
            f"PorticoColFlutedShaft_{idx}",
            radius=0.45,
            radius_top=0.40,
            height=9.05,
            n_flutes=12,
            flute_depth=0.035,
            location=(cx, cy, 5.32),
            mat=mat_concrete,
            uv_scale=0.26,
            col=col,
        )
        # Bronze neck collar + stepped concrete capital
        pbr.add_cylinder(f"PorticoColCollar_{idx}", 0.46, 0.24, 18, (cx, cy, 9.76), mat=mat_bronze, col=col)
        pbr.add_box(f"PorticoColCapital_{idx}", (1.12, 1.12, 0.30), location=(cx, cy, 10.02), mat=mat_sandstone, bevel=0.04, col=col)

    # Sweeping cantilevered curved entrance canopy roof with dark bronze fascia trim & recessed soffit downlights
    for seg in range(7):
        t0 = (seg / 7.0) - 0.5
        t1 = ((seg + 1) / 7.0) - 0.5
        x0, x1 = t0 * 35.4, t1 * 35.4
        y0 = -24.35 + abs(x0) * 0.085
        y1 = -24.35 + abs(x1) * 0.085
        seg_len = math.hypot(x1 - x0, y1 - y0) + 0.12
        ang_z = math.atan2(y1 - y0, x1 - x0)
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        pbr.add_box(
            f"CanopyFasciaSeg_{seg}",
            (seg_len, 9.0, 0.86),
            location=(mx, my + 3.65, 10.52),
            rotation=(math.radians(-2.2), 0.0, ang_z),
            mat=mat_concrete,
            bevel=0.05,
            uv_scale=0.18,
            col=col,
        )
        # Crisp dark anodized-bronze fascia nose lip
        pbr.add_box(
            f"CanopyBronzeNose_{seg}",
            (seg_len, 0.22, 0.26),
            location=(mx, my - 0.86, 10.22),
            rotation=(0.0, 0.0, ang_z),
            mat=mat_bronze,
            bevel=0.02,
            col=col,
        )
        # Warm recessed linear LED under-canopy accent strip
        pbr.add_box(
            f"CanopySoffitGlow_{seg}",
            (seg_len * 0.78, 0.16, 0.06),
            location=(mx, my + 1.85, 10.09),
            rotation=(0.0, 0.0, ang_z),
            mat=mat_warm_glow,
            col=col,
        )
        # Recessed circular architectural soffit downlight cans (2 per bay)
        for dl_off in (-1.35, 1.35):
            dl_x = mx + dl_off * math.cos(ang_z)
            dl_y = my + 0.55 + dl_off * math.sin(ang_z)
            pbr.add_cylinder(f"CanopyDownlightBezel_{seg}_{int(dl_off*10)}", 0.145, 0.06, 12, (dl_x, dl_y, 10.08), mat=mat_bronze, col=col)
            pbr.add_cylinder(f"CanopyDownlightLens_{seg}_{int(dl_off*10)}", 0.105, 0.04, 12, (dl_x, dl_y, 10.055), mat=mat_warm_glow, col=col)

    # Security CCTV Dome Cameras mounted neatly under outer portico soffit & entrance lintel
    mat_cctv_white = pbr.make_solid_pbr_mat("Mat_CctvHousingWhite", (0.86, 0.86, 0.84), roughness=0.35)
    mat_cctv_dome = pbr.make_solid_pbr_mat("Mat_CctvSmokedDome", (0.04, 0.045, 0.055), metallic=0.15, roughness=0.06, coat_weight=0.9)
    for c_idx, (cx_c, cy_c, cz_c) in enumerate([(-15.1, -22.2, 9.96), (15.1, -22.2, 9.96), (-5.4, -17.35, 4.78), (5.4, -17.35, 4.78)]):
        pbr.add_cylinder(f"CctvBase_{c_idx}", 0.12, 0.08, 12, (cx_c, cy_c, cz_c), mat=mat_cctv_white, col=col)
        bm_d = bmesh.new()
        bmesh.ops.create_uvsphere(bm_d, u_segments=12, v_segments=8, radius=0.095)
        md = bpy.data.meshes.new(f"CctvDome_{c_idx}")
        bm_d.to_mesh(md)
        bm_d.free()
        od = bpy.data.objects.new(f"CctvDome_{c_idx}", md)
        od.location = Vector((cx_c, cy_c, cz_c - 0.055))
        od.data.materials.append(mat_cctv_dome)
        pbr.set_smooth_by_angle(od)
        pbr.link_obj(od, col)

    # Clerestory spandrel wall sealing the vaulted arch cleanly above curtain-wall glass (Z = 12.6..17.6)
    pbr.add_box("FrontArchSpandrel_Center", (28.4, 0.88, 5.2), location=(0.0, -16.8, 15.2), mat=mat_concrete, bevel=0.04, uv_scale=0.18, col=col)
    pbr.add_box("FrontArchSpandrel_GlassStrip", (22.4, 0.12, 2.2), location=(0.0, -17.28, 14.3), mat=mat_glass, col=col)
    pbr.add_box("FrontArchSpandrel_TimberBack", (22.6, 0.18, 2.3), location=(0.0, -16.25, 14.3), mat=mat_timber_slats, uv_scale=0.35, col=col)
    for mx in (-11.0, -7.3, -3.65, 0.0, 3.65, 7.3, 11.0):
        pbr.add_box(f"FrontArchMullion_{int(mx*10)}", (0.18, 0.36, 2.45), location=(mx, -17.26, 14.3), mat=mat_bronze, col=col)

    # CRISP ARCHITECTURAL SIGNAGE: Positioned cleanly PROUD & ABOVE portico canopy (ZERO intersection!) casting crisp drop shadow!
    # Canopy top lip ends at Y = -25.25, Z = 11.12; sign spans Y in [-26.10, -25.66], Z in [11.42, 13.98]!
    pbr.add_box(
        "SignageBackingPanel",
        (20.8, 0.44, 2.56),
        location=(0.0, -25.88, 12.70),
        mat=mat_granite,
        bevel=0.05,
        uv_scale=0.35,
        col=col,
    )
    # 6 anodized-bronze steel structural standoff brackets anchoring the proud granite fascia cleanly to the canopy beam
    for bi, bx in enumerate((-9.2, -5.6, -2.0, 2.0, 5.6, 9.2)):
        pbr.add_box(f"SignageStandoffBracket_{bi}", (0.24, 1.05, 0.65), location=(bx, -25.18, 11.55), mat=mat_bronze, bevel=0.02, col=col)
        pbr.add_box(f"SignageStandoffGusset_{bi}", (0.16, 0.90, 0.22), location=(bx, -25.22, 12.45), mat=mat_bronze, col=col)

    # Recessed brushed-brass architectural surround frame & warm wash strip
    pbr.add_box("SignageGoldRailTop", (20.0, 0.10, 0.09), location=(0.0, -26.12, 13.80), mat=mat_gold, bevel=0.015, col=col)
    pbr.add_box("SignageGoldRailBot", (20.0, 0.10, 0.09), location=(0.0, -26.12, 11.60), mat=mat_gold, bevel=0.015, col=col)
    pbr.add_box("SignageWashStrip", (19.6, 0.06, 0.05), location=(0.0, -26.14, 11.48), mat=mat_warm_glow, col=col)

    # Real 3D extruded brushed-brass DejaVuSans-Bold primary architectural lettering (ZERO clipping!)
    txt_obj = pbr.add_extruded_3d_text(
        "Signage_3DGoldText",
        text="CELEBRATION CENTRE",
        size=1.10,
        extrude=0.070,
        bevel_depth=0.016,
        space_character=1.08,
        location=(0.0, -26.17, 12.98),
        rotation=(math.radians(90.0), 0.0, 0.0),
        mat=mat_gold,
        col=col,
    )
    bpy.context.view_layer.update()
    if txt_obj.dimensions.x > 18.4:
        scale_fit = 18.4 / txt_obj.dimensions.x
        txt_obj.scale = (scale_fit, scale_fit, scale_fit)

    # Crisp 3D extruded subtitle cleanly visible below main title: "MOUNT PLEASANT · HARARE"
    sub_obj = pbr.add_extruded_3d_text(
        "Signage_3DGoldSubtitle",
        text="MOUNT PLEASANT · HARARE",
        size=0.45,
        extrude=0.048,
        bevel_depth=0.008,
        space_character=1.18,
        location=(0.0, -26.16, 12.04),
        rotation=(math.radians(90.0), 0.0, 0.0),
        mat=mat_gold,
        col=col,
    )
    bpy.context.view_layer.update()
    if sub_obj.dimensions.x > 15.6:
        scale_fit_s = 15.6 / sub_obj.dimensions.x
        sub_obj.scale = (scale_fit_s, scale_fit_s, scale_fit_s)

    # Monumental freestanding architectural brushed-gold & anodized-bronze cross spire crowning cleanly behind the sign
    pbr.add_box("SpireCross_Vertical", (0.58, 0.56, 10.6), location=(0.0, -23.6, 17.6), mat=mat_gold, bevel=0.04, col=col)
    pbr.add_box("SpireCross_Horizontal", (4.6, 0.48, 0.56), location=(0.0, -23.6, 20.1), mat=mat_gold, bevel=0.04, col=col)
    pbr.add_box("SpireCross_AccentFin", (0.26, 2.3, 8.2), location=(0.0, -22.85, 16.1), mat=mat_bronze, bevel=0.03, col=col)

    # Double-height Crystal-Clear Curtain-Wall Atrium (at Y = -17.0) with OPEN Grand Double Foyer Entrance!
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        pbr.add_box(
            f"AtriumGlassBay_{s_tag}",
            (7.8, 0.08, 12.6),
            location=(side * 9.5, -17.0, 6.3),
            mat=mat_glass,
            col=col,
        )
        for m in range(5):
            mx = side * (5.6 + m * 1.95)
            pbr.add_box(
                f"AtriumMullion_{s_tag}_{m}",
                (0.16, 0.34, 12.8),
                location=(mx, -17.0, 6.4),
                mat=mat_bronze,
                bevel=0.02,
                col=col,
            )
        for tz in (3.2, 6.4, 9.6, 12.7):
            pbr.add_box(
                f"AtriumTransom_{s_tag}_{int(tz)}",
                (8.0, 0.30, 0.18),
                location=(side * 9.5, -17.0, tz),
                mat=mat_bronze,
                bevel=0.02,
                col=col,
            )

    # Upper transom glass above OPEN grand foyer entrance (X in [-5.5, 5.5], Z in [4.6, 12.8])
    pbr.add_box("FoyerUpperGlass", (11.0, 0.08, 8.0), location=(0.0, -17.0, 8.6), mat=mat_glass, col=col)
    pbr.add_box("FoyerHeaderBeam", (11.6, 0.55, 0.42), location=(0.0, -17.0, 4.65), mat=mat_bronze, bevel=0.03, col=col)
    for mx in (-3.6, 0.0, 3.6):
        pbr.add_box(f"FoyerUpperMullion_{int(mx)}", (0.15, 0.30, 8.0), location=(mx, -17.0, 8.6), mat=mat_bronze, col=col)

    # WIDE-OPEN grand double glass-and-bronze entrance doors (X in [-4.8, 4.8] 100% open & walkable!)
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        hx = side * 5.2
        pbr.add_box(
            f"GrandEntryDoorLeaf_{s_tag}",
            (2.2, 0.08, 4.2),
            location=(hx - side * 0.25, -15.9, 2.1),
            rotation=(0.0, 0.0, side * math.radians(82.0)),
            mat=mat_glass,
            col=col,
        )
        pbr.add_box(
            f"GrandEntryDoorFrame_{s_tag}",
            (2.25, 0.16, 0.14),
            location=(hx - side * 0.25, -15.9, 4.18),
            rotation=(0.0, 0.0, side * math.radians(82.0)),
            mat=mat_bronze,
            col=col,
        )
        # Anodized-bronze bottom door kickplate & horizontal stainless panic push-bar + vertical gold pull handle
        pbr.add_box(
            f"GrandEntryKickplate_{s_tag}",
            (2.22, 0.12, 0.34),
            location=(hx - side * 0.25, -15.9, 0.18),
            rotation=(0.0, 0.0, side * math.radians(82.0)),
            mat=mat_bronze,
            col=col,
        )
        pbr.add_box(
            f"GrandEntryPushBar_{s_tag}",
            (1.65, 0.055, 0.065),
            location=(hx - side * 0.34, -15.9, 1.06),
            rotation=(0.0, 0.0, side * math.radians(82.0)),
            mat=mat_stainless,
            bevel=0.01,
            col=col,
        )
        pbr.add_cylinder(
            f"GrandEntryPullHandle_{s_tag}",
            radius=0.035,
            depth=1.45,
            segments=10,
            location=(hx - side * 0.42, -15.1, 1.35),
            mat=mat_gold,
            col=col,
        )

    # WARM LIT ATRIUM FOYER INTERIOR (visible through crystal-clear curtain-wall glass! Keeps X in [-5.0, 5.0] clear!)
    pbr.add_box("AtriumFoyer_TravertineFloor", (27.0, 7.2, 0.12), location=(0.0, -13.2, -0.06), mat=mat_sandstone, uv_scale=0.22, col=col)
    # Interior mezzanine gallery balcony above foyer at Z = 5.4 (does NOT block ground walk-in!)
    pbr.add_box("AtriumFoyer_MezzanineDeck", (27.0, 3.2, 0.38), location=(0.0, -11.4, 5.4), mat=mat_sandstone, bevel=0.03, uv_scale=0.20, col=col)
    pbr.add_box("AtriumFoyer_MezzGlassRail", (26.4, 0.08, 1.05), location=(0.0, -12.95, 6.1), mat=mat_glass, col=col)
    pbr.add_box("AtriumFoyer_MezzTopRail", (26.6, 0.12, 0.08), location=(0.0, -12.95, 6.65), mat=mat_gold, col=col)
    pbr.add_box("AtriumFoyer_MezzCoveLED", (26.0, 0.16, 0.08), location=(0.0, -12.88, 5.18), mat=mat_warm_glow, col=col)
    # Warm Mukwa timber-slat interior foyer feature walls & flanking grand interior staircases (X = ±10.5)
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        pbr.add_box(f"AtriumFoyer_TimberWall_{s_tag}", (0.38, 6.8, 12.0), location=(side * 13.2, -13.4, 6.0), mat=mat_timber_slats, uv_scale=0.32, col=col)
        pbr.add_box(f"AtriumFoyer_BackWall_{s_tag}", (6.2, 0.42, 11.8), location=(side * 9.8, -10.0, 5.9), mat=mat_timber_slats, uv_scale=0.32, col=col)
        # Flanking grand atrium stairs rising gracefully from Z=0 up toward mezzanine (completely outside central aisle!)
        for st in range(10):
            st_z = (st + 1) * 0.46
            st_x = side * (7.2 + st * 0.42)
            pbr.add_box(f"AtriumGrandStep_{s_tag}_{st}", (0.48, 2.2, 0.16), location=(st_x, -13.6, st_z - 0.08), mat=mat_sandstone, bevel=0.02, col=col)
        # Warm glowing pendant chandelier halo rings hanging inside the double-height glass foyer
        pbr.add_cylinder(f"AtriumChandelierRing_{s_tag}", 1.45, 0.14, 24, (side * 8.6, -14.8, 9.6), mat=mat_warm_glow, col=col)
        pbr.add_cylinder(f"AtriumChandelierRim_{s_tag}", 1.50, 0.10, 24, (side * 8.6, -14.8, 9.72), mat=mat_gold, col=col)
    # Center grand foyer chandelier halo (high at Z = 9.8, visible through upper transom glass)
    pbr.add_cylinder("AtriumChandelierRing_Center", 2.1, 0.16, 28, (0.0, -14.6, 9.9), mat=mat_warm_glow, col=col)
    pbr.add_cylinder("AtriumChandelierRim_Center", 2.16, 0.12, 28, (0.0, -14.6, 10.04), mat=mat_gold, col=col)

    # Brushed stainless-steel handrails flanking central granite amphitheatre entrance stairs
    for rx in (-6.2, 6.2):
        pbr.add_box(
            f"StepHandrail_{int(rx)}",
            (0.075, 4.2, 0.075),
            location=(rx, -25.4, 0.85),
            rotation=(math.radians(7.0), 0.0, 0.0),
            mat=mat_stainless,
            bevel=0.015,
            col=col,
        )
        for py in (-27.0, -25.3, -23.6):
            pbr.add_cylinder(
                f"StepRailPost_{int(rx)}_{int(abs(py))}",
                radius=0.032,
                depth=1.05,
                segments=10,
                location=(rx, py, 0.35),
                mat=mat_stainless,
                col=col,
            )


def build_waving_flag(col, name: str, mast_x: float, mast_y: float, z_bot: float, mat_cloth, phase: float = 0.0, yaw_deg: float = -26.0):
    """Sculptural wind-rippled cloth-wave banner mesh with diagonal fabric pleats, natural gravity drape & 0..1 UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    nx_s, nz_s = 22, 10
    fw, fh = 2.65, 1.55
    yaw = math.radians(yaw_deg)
    cy, sy = math.cos(yaw), math.sin(yaw)
    grid = []
    for iz in range(nz_s + 1):
        row = []
        v = iz / float(nz_s)
        for ix in range(nx_s + 1):
            u = ix / float(nx_s)
            # Natural multi-harmonic wind ripples + diagonal cloth fold troughs from hoist to fly edge
            env = (u ** 0.78)
            diag_fold = 0.30 * math.sin(u * 6.8 - v * 2.4 + phase)
            sec_ripple = 0.11 * math.cos(u * 13.5 + v * 3.1 + phase * 1.4)
            hem_flutter = 0.055 * (1.0 - v) * math.sin(u * 19.0 + phase * 2.0)
            local_y = (diag_fold + sec_ripple + hem_flutter) * env
            # Physical cloth foreshortening so folds compress realistically rather than stretching flat
            fold_pull = 0.095 * (u * u) + 0.045 * (1.0 - v) * env
            local_x = 0.07 + u * fw - fold_pull
            droop_z = -0.22 * (u ** 1.7) + 0.04 * math.sin(u * 7.0 - v * 2.0 + phase) * env
            wx = mast_x + local_x * cy - local_y * sy
            wy = mast_y + local_x * sy + local_y * cy
            wz = z_bot + v * fh + droop_z
            row.append(bm.verts.new(Vector((wx, wy, wz))))
        grid.append(row)
    for iz in range(nz_s):
        for ix in range(nx_s):
            f = bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
            u0, u1 = ix / float(nx_s), (ix + 1) / float(nx_s)
            v0, v1 = iz / float(nz_s), (iz + 1) / float(nz_s)
            for loop, uv in zip(f.loops, [(u0, v0), (u1, v0), (u1, v1), (u0, v1)]):
                loop[uv_layer].uv = uv
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    obj.data.materials.append(mat_cloth)
    pbr.set_smooth_by_angle(obj)
    return pbr.link_obj(obj, col)


def _add_potted_stair_palm(col, name: str, loc, mat_urn, mat_earth, mat_frond, seed: int = 1):
    """Architectural fluted stone urn planter with dwarf tropical palm fronds flanking the grand granite entrance steps."""
    px, py, pz = loc
    pbr.add_box(f"{name}_Plinth", (0.98, 0.98, 0.20), location=(px, py, pz + 0.10), mat=mat_urn, bevel=0.025, col=col)
    pbr.add_cylinder(f"{name}_UrnBody", 0.36, 0.72, 16, (px, py, pz + 0.56), radius2=0.48, mat=mat_urn, col=col)
    pbr.add_cylinder(f"{name}_UrnLip", 0.52, 0.11, 16, (px, py, pz + 0.94), mat=mat_urn, col=col)
    pbr.add_cylinder(f"{name}_Soil", 0.43, 0.08, 12, (px, py, pz + 0.96), mat=mat_earth, col=col)

    rng = __import__("numpy").random.default_rng(seed)
    crown = Vector((px, py, pz + 1.00))
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    for i in range(11):
        ang = (i / 11.0) * math.tau + rng.uniform(-0.18, 0.18)
        pitch = rng.uniform(0.45, 1.05)
        flen = rng.uniform(1.15, 1.55)
        fw = rng.uniform(0.46, 0.62)
        dir_xy = Vector((math.cos(ang), math.sin(ang), 0.0))
        side_xy = Vector((-math.sin(ang), math.cos(ang), 0.0))
        prev_l = prev_c = prev_r = None
        for k in range(5):
            frac = k / 4.0
            dist = flen * frac
            z_off = math.sin(pitch) * dist - 0.62 * (frac ** 2.1) * flen * 0.45
            center = crown + dir_xy * dist + Vector((0.0, 0.0, z_off))
            w_here = fw * 0.5 * (0.28 + 0.72 * math.sin(math.pi * min(0.92, max(0.10, frac))))
            v_drop = -0.10 * w_here
            vl = bm.verts.new(center - side_xy * w_here + Vector((0.0, 0.0, v_drop)))
            vc = bm.verts.new(center)
            vr = bm.verts.new(center + side_xy * w_here + Vector((0.0, 0.0, v_drop)))
            if prev_c is not None:
                v0, v1 = (k - 1) / 4.0, k / 4.0
                f1 = bm.faces.new((prev_l, prev_c, vc, vl))
                for loop, uv in zip(f1.loops, [(0.0, v0), (0.5, v0), (0.5, v1), (0.0, v1)]):
                    loop[uv_layer].uv = uv
                f2 = bm.faces.new((prev_c, prev_r, vr, vc))
                for loop, uv in zip(f2.loops, [(0.5, v0), (1.0, v0), (1.0, v1), (0.5, v1)]):
                    loop[uv_layer].uv = uv
            prev_l, prev_c, prev_r = vl, vc, vr
    mesh = bpy.data.meshes.new(f"{name}_Fronds")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(f"{name}_Fronds", mesh)
    obj.data.materials.append(mat_frond)
    pbr.set_smooth_by_angle(obj)
    pbr.link_obj(obj, col)


def build_forecourt_landscaping_and_apron(
    col,
    mat_plaza,
    mat_asphalt,
    mat_kerb,
    mat_grass,
    mat_earth,
    mat_palm_bark,
    mat_jac_bark,
    mat_jac_leaf,
    mat_palm_frond,
    mat_hedge_leaf,
    mat_bronze,
    mat_alum_pole,
    mat_gold,
    mat_warm_glow,
    mat_flag_zw,
    mat_flag_church,
):
    """Paved Harare forecourt plaza, asphalt apron (ZERO static cars!), waving flags, organic palms & hedge beds."""
    # Main forecourt plaza stone slabs
    pbr.add_box("ForecourtPlazaSlabs", (64.0, 22.0, 0.22), location=(0.0, -34.0, -0.47), mat=mat_plaza, uv_scale=0.16, col=col)

    # Overflow parking apron (crisp Harare asphalt + kerbstone divider + painted stall stripes, ZERO static cars!)
    pbr.add_box("OverflowParkingApron", (86.0, 26.0, 0.18), location=(0.0, -56.5, -0.49), mat=mat_asphalt, uv_scale=0.12, col=col)
    pbr.add_box("ParkingKerbDivider", (68.0, 0.55, 0.24), location=(0.0, -44.6, -0.34), mat=mat_kerb, bevel=0.04, uv_scale=0.30, col=col)
    # Flanking landscaped highveld grass lawn verges integrated cleanly alongside plaza
    for side in (-1.0, 1.0):
        pbr.add_box(f"SideLawnVerge_{'E' if side > 0 else 'W'}", (16.0, 62.0, 0.18), location=(side * 38.0, -12.0, -0.49), mat=mat_grass, uv_scale=0.18, col=col)

    # Thermoplastic parking bay stripes
    mat_stripe = pbr.make_solid_pbr_mat("Mat_ParkingStripe", (0.86, 0.85, 0.80), roughness=0.65)
    for i in range(-8, 9):
        sx = i * 3.4
        if abs(sx) < 5.0:
            continue
        pbr.add_box(f"ParkingStripe_{i}", (0.14, 5.2, 0.02), location=(sx, -50.2, -0.39), mat=mat_stripe, col=col)

    # Raised sandstone-kerb planter beds with REAL harare_earth + grass_highveld + dense ornamental hedge beds!
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        px = side * 21.5
        pbr.add_box(f"PlanterWall_{s_tag}", (11.2, 13.4, 0.68), location=(px, -31.5, -0.04), mat=mat_kerb, bevel=0.04, uv_scale=0.25, col=col)
        pbr.add_ornamental_hedge_bed(
            f"PlanterBed_{s_tag}",
            center_xy=(px, -31.5),
            size_xy=(10.3, 12.5),
            top_z=0.28,
            earth_mat=mat_earth,
            grass_mat=mat_grass,
            hedge_mat=mat_hedge_leaf,
            seed=101 if side < 0 else 202,
            col=col,
        )

    # Twin tapered brushed-aluminum flagpoles framed wide outside portico sightlines so signage stays 100% unobstructed!
    for idx, (fx, fmat, ph) in enumerate([(-18.8, mat_flag_zw, 0.4), (18.8, mat_flag_church, 1.9)]):
        pbr.add_cylinder(f"FlagpolePlinth_{idx}", 0.44, 0.48, 16, (fx, -39.2, -0.14), mat=mat_kerb, col=col)
        pbr.add_cylinder(f"FlagpoleCollar_{idx}", 0.14, 0.22, 14, (fx, -39.2, 0.16), mat=mat_bronze, col=col)
        pbr.add_cylinder(f"FlagpoleMast_{idx}", 0.082, 11.8, 16, (fx, -39.2, 5.95), radius2=0.040, mat=mat_alum_pole, col=col)
        # Brass spherical finial + finial neck collar at mast tip
        pbr.add_cylinder(f"FlagpoleFinialNeck_{idx}", 0.058, 0.14, 12, (fx, -39.2, 11.90), mat=mat_gold, col=col)
        bm_sp = bmesh.new()
        bmesh.ops.create_uvsphere(bm_sp, u_segments=14, v_segments=10, radius=0.125)
        m_sp = bpy.data.meshes.new(f"FlagpoleFinialBall_{idx}")
        bm_sp.to_mesh(m_sp)
        bm_sp.free()
        sp_obj = bpy.data.objects.new(f"FlagpoleFinialBall_{idx}", m_sp)
        sp_obj.location = Vector((fx, -39.2, 12.06))
        sp_obj.data.materials.append(mat_gold)
        pbr.set_smooth_by_angle(sp_obj)
        pbr.link_obj(sp_obj, col)

        build_waving_flag(col, f"FlagBannerCloth_{idx}", fx, -39.2, 10.10, fmat, phase=ph, yaw_deg=-26.0)

    # Potted architectural palms in stone urn planters flanking the grand granite entrance stairs (leaves X in [-6.0, 6.0] wide open!)
    for pidx, (ux, uy, uz, usd) in enumerate([
        (-7.4, -26.8, -0.36, 901),
        (7.4, -26.8, -0.36, 902),
        (-16.2, -25.4, -0.36, 903),
        (16.2, -25.4, -0.36, 904),
    ]):
        _add_potted_stair_palm(col, f"StairPottedPalm_{pidx}", (ux, uy, uz), mat_kerb, mat_earth, mat_palm_frond, seed=usd)

    # Modern architectural forecourt bollard lamps
    for bx in (-14.0, -7.2, 7.2, 14.0):
        for by in (-28.8, -38.5):
            pbr.add_cylinder(f"BollardBody_{int(bx)}_{int(abs(by))}", 0.11, 0.95, 12, (bx, by, 0.12), mat=mat_bronze, col=col)
            pbr.add_cylinder(f"BollardLens_{int(bx)}_{int(abs(by))}", 0.105, 0.18, 12, (bx, by, 0.68), mat=mat_warm_glow, col=col)

    # Organic furrowed-bark Harare Jacaranda trees (ZERO segmented cylinders!)
    jacaranda_spots = [
        (-22.2, -29.2, 0.25, 1.06, 11),
        (22.2, -29.2, 0.25, 1.04, 22),
        (-24.2, -40.5, -0.36, 1.14, 33),
        (24.2, -40.5, -0.36, 1.10, 44),
    ]
    for i, (jx, jy, jz, sc, sd) in enumerate(jacaranda_spots):
        pbr.add_organic_jacaranda(f"Jacaranda_{i}", (jx, jy, jz), sc, mat_jac_bark, mat_jac_leaf, seed=sd, col=col)

    # Organic gently curved tapered furrowed-bark Queen Palms + arched multi-tier natural leaflet fronds!
    palm_spots = [
        (-16.2, -34.2, -0.38, 7.2, 51),
        (16.2, -34.2, -0.38, 7.5, 62),
        (-16.4, -42.2, -0.38, 6.8, 73),
        (16.4, -42.2, -0.38, 7.1, 84),
    ]
    for i, (px, py, pz, ph, sd) in enumerate(palm_spots):
        # Small circular kerb tree-ring with Harare red earth around each plaza palm base
        pbr.add_cylinder(f"PalmTreeRing_{i}", 0.92, 0.18, 16, (px, py, pz + 0.06), mat=mat_kerb, col=col)
        pbr.add_cylinder(f"PalmTreeSoil_{i}", 0.78, 0.14, 14, (px, py, pz + 0.11), mat=mat_earth, col=col)
        pbr.add_organic_palm(f"QueenPalm_{i}", (px, py, pz + 0.12), ph, mat_palm_bark, mat_palm_frond, seed=sd, col=col)


def add_preview_only_harare_site_and_lights(
    mat_grass, mat_earth, mat_asphalt, mat_kerb, mat_sandstone, mat_palm_bark, mat_jac_bark, mat_jac_leaf, mat_palm_frond, mat_hedge_leaf
):
    """Temporary lush Mount Pleasant Harare campus grounds, curved retaining walls, mature Jacaranda & Msasa treeline, distant rooftops & warm atrium lights for Preview 01 ONLY."""
    pcol = pbr.ensure_collection("PreviewOnly_HarareSite")
    mat_msasa_leaf = pbr.make_alpha_leaf_card_mat("PrevMat_MsasaCanopyCards", pbr.generate_msasa_leaf_card_rgba(256))
    mat_suburb_wall = pbr.make_fp07_pbr_mat("PrevMat_SuburbPlaster", "plaster_stucco", tint=(0.88, 0.84, 0.76), uv_scale=(0.8, 0.8, 1.0), roughness_mult=0.95)
    mat_suburb_roof_t = pbr.make_fp07_pbr_mat("PrevMat_SuburbTerracottaRoof", "roof_terracotta", tint=(0.82, 0.56, 0.42), uv_scale=(1.4, 1.4, 1.0), roughness_mult=0.88)
    mat_suburb_roof_b = pbr.make_fp07_pbr_mat("PrevMat_SuburbBrownRoof", "roof_brown_tile", tint=(0.74, 0.66, 0.58), uv_scale=(1.4, 1.4, 1.0), roughness_mult=0.88)

    # Vast continuous manicured Mount Pleasant Highveld green lawn grounds (ZERO flat orange-brown void!)
    pbr.add_box("PreviewSite_HighveldTerrain", (520.0, 520.0, 0.24), location=(0.0, -20.0, -0.68), mat=mat_grass, uv_scale=0.055, col=pcol)
    # Extended Churchill Ave / Second St Ext asphalt campus driveway & parking apron (ZERO static cars!)
    pbr.add_box("PreviewSite_ApproachRoad", (440.0, 22.0, 0.12), location=(0.0, -78.0, -0.54), mat=mat_asphalt, uv_scale=0.08, col=pcol)
    pbr.add_box("PreviewSite_RoadKerbN", (440.0, 0.50, 0.22), location=(0.0, -67.0, -0.48), mat=mat_kerb, uv_scale=0.25, col=pcol)
    pbr.add_box("PreviewSite_EastWestApron", (280.0, 26.0, 0.12), location=(0.0, -56.5, -0.55), mat=mat_asphalt, uv_scale=0.09, col=pcol)

    # Curved ashlar-stone retaining wall bordering the West & East campus lawns (eliminates barren left lawn transition!)
    for side in (-1.0, 1.0):
        s_tag = "E" if side > 0 else "W"
        for seg_i in range(9):
            t = seg_i / 8.0
            ang = math.radians(-16.0 + t * 52.0) * side
            wx = side * (30.5 + t * 38.0)
            wy = -34.0 + math.sin(t * math.pi * 0.85) * 14.0 + t * 24.0
            pbr.add_box(f"PreviewSite_RetainWall_{s_tag}_{seg_i}", (6.4, 0.52, 1.28), location=(wx, wy, 0.08), rotation=(0.0, 0.0, ang), mat=mat_sandstone, bevel=0.03, uv_scale=0.25, col=pcol)
            pbr.add_box(f"PreviewSite_RetainCap_{s_tag}_{seg_i}", (6.5, 0.66, 0.12), location=(wx, wy, 0.76), rotation=(0.0, 0.0, ang), mat=mat_kerb, bevel=0.02, uv_scale=0.30, col=pcol)
        # Raised manicured campus lawn terrace behind curved retaining wall
        pbr.add_box(f"PreviewSite_UpperLawn_{s_tag}", (95.0, 88.0, 0.68), location=(side * 76.0, 12.0, -0.22), mat=mat_grass, uv_scale=0.08, col=pcol)

    # Dense mature Mount Pleasant Harare treeline blocking the entire empty left, rear & right horizon!
    # Layered purple-blooming Jacarandas + rich emerald Zimbabwean Msasa canopy trees
    bg_jacs = [
        (-33.5, -24.5, -0.45, 1.38, 301),
        (-42.0, -32.0, -0.45, 1.32, 302),
        (-38.0, -10.0, -0.10, 1.55, 303),
        (-52.0, -18.0, -0.10, 1.65, 304),
        (-62.0, -28.0, -0.10, 1.58, 305),
        (-48.0, 8.0, 0.05, 1.72, 306),
        (-66.0, 2.0, 0.05, 1.78, 307),
        (-82.0, -12.0, 0.05, 1.85, 308),
        (35.0, -24.0, -0.45, 1.32, 309),
        (45.0, -34.0, -0.45, 1.28, 310),
        (39.0, -4.0, -0.10, 1.48, 311),
        (54.0, -16.0, -0.10, 1.62, 312),
    ]
    for i, (jx, jy, jz, sc, sd) in enumerate(bg_jacs):
        pbr.add_organic_jacaranda(f"PreviewSite_BgJac_{i}", (jx, jy, jz), sc, mat_jac_bark, mat_jac_leaf, seed=sd, col=pcol)

    bg_msasas = [
        (-30.5, -14.0, -0.40, 1.50, 501),
        (-44.0, -21.0, -0.10, 1.68, 502),
        (-56.0, -8.0, 0.05, 1.80, 503),
        (-72.0, -22.0, 0.05, 1.90, 504),
        (-36.0, 6.0, 0.05, 1.75, 505),
        (-58.0, 18.0, 0.05, 1.95, 506),
        (-76.0, 10.0, 0.05, 2.05, 507),
        (-92.0, -2.0, 0.05, 2.10, 508),
        (-104.0, -18.0, 0.05, 2.00, 509),
        (-88.0, 22.0, 0.05, 2.15, 510),
        (-42.0, 24.0, 0.05, 1.85, 511),
        (32.0, -14.0, -0.40, 1.45, 512),
        (48.0, -22.0, -0.10, 1.62, 513),
        (60.0, 4.0, 0.05, 1.85, 514),
    ]
    for i, (mx, my, mz, sc, sd) in enumerate(bg_msasas):
        pbr.add_organic_jacaranda(f"PreviewSite_BgMsasa_{i}", (mx, my, mz), sc, mat_jac_bark, mat_msasa_leaf, seed=sd, col=pcol)

    # Low sculpted foliage hedgerow along retaining wall base for seamless ground-to-tree integration
    pbr.add_ornamental_hedge_bed(
        "PreviewSite_WestHedgeRow",
        center_xy=(-39.0, -24.0),
        size_xy=(18.0, 5.5),
        top_z=-0.32,
        earth_mat=mat_earth,
        grass_mat=mat_grass,
        hedge_mat=mat_hedge_leaf,
        seed=611,
        col=pcol,
    )

    bg_palms = [
        (-32.0, -48.0, -0.52, 8.2, 401),
        (32.0, -48.0, -0.52, 8.5, 402),
        (-44.0, -42.0, -0.48, 8.8, 403),
        (42.0, -50.0, -0.52, 7.8, 404),
    ]
    for i, (px, py, pz, ph, sd) in enumerate(bg_palms):
        pbr.add_organic_palm(f"PreviewSite_BgPalm_{i}", (px, py, pz), ph, mat_palm_bark, mat_palm_frond, seed=sd, col=pcol)

    # Distant Mount Pleasant Harare suburban villas & terracotta/brown tile rooftops tucked behind the treeline
    distant_homes = [
        (-68.0, 24.0, 0.1, 14.0, 9.5, 3.8, 0.18, mat_suburb_roof_t),
        (-86.0, 14.0, 0.1, 16.0, 10.5, 4.2, -0.12, mat_suburb_roof_b),
        (-98.0, 32.0, 0.1, 15.0, 10.0, 4.0, 0.25, mat_suburb_roof_t),
        (-54.0, 36.0, 0.1, 13.5, 9.0, 3.8, -0.08, mat_suburb_roof_b),
        (66.0, 20.0, 0.1, 14.5, 9.5, 3.9, -0.22, mat_suburb_roof_t),
    ]
    for hi, (hx, hy, hz, hw, hd, hh, hrot, rmat) in enumerate(distant_homes):
        pbr.add_box(f"PreviewSite_HarareVillaWall_{hi}", (hw, hd, hh), location=(hx, hy, hz + hh * 0.5), rotation=(0.0, 0.0, hrot), mat=mat_suburb_wall, uv_scale=0.18, col=pcol)
        # Pitched hipped roof prism
        bm_r = bmesh.new()
        bmesh.ops.create_cone(bm_r, cap_ends=True, cap_tris=False, segments=4, radius1=max(hw, hd) * 0.72, radius2=0.8, depth=2.6)
        bmesh.ops.recalc_face_normals(bm_r, faces=bm_r.faces)
        mr = bpy.data.meshes.new(f"PreviewSite_HarareVillaRoof_{hi}")
        bm_r.to_mesh(mr)
        bm_r.free()
        or_obj = bpy.data.objects.new(f"PreviewSite_HarareVillaRoof_{hi}", mr)
        or_obj.location = Vector((hx, hy, hz + hh + 1.22))
        or_obj.rotation_euler = Euler((0.0, 0.0, hrot + math.radians(45.0)), "XYZ")
        or_obj.scale = (1.0, hd / float(hw), 1.0)
        or_obj.data.materials.append(rmat)
        pbr.apply_box_uv(or_obj, 0.25)
        pbr.set_flat_shading(or_obj)
        pbr.link_obj(or_obj, pcol)

    # Warm inviting interior atrium foyer lights + subtle directional sunlight key reinforcing Harare afternoon sun
    interior_lights = [
        ("PrevAtriumLight_C", (0.0, -14.0, 8.8), 18000.0, (1.0, 0.80, 0.50), 5.0),
        ("PrevAtriumLight_W", (-8.8, -14.2, 8.2), 12000.0, (1.0, 0.78, 0.46), 4.0),
        ("PrevAtriumLight_E", (8.8, -14.2, 8.2), 12000.0, (1.0, 0.78, 0.46), 4.0),
        ("PrevAtriumLight_Low", (0.0, -14.8, 3.2), 7200.0, (1.0, 0.84, 0.56), 3.0),
        ("PrevFasciaWash_C", (0.0, -26.8, 11.4), 5200.0, (1.0, 0.88, 0.64), 2.4),
    ]
    for lname, loc, energy, rgb, rad in interior_lights:
        ld = bpy.data.lights.new(lname, type="POINT")
        ld.energy = energy
        ld.color = rgb
        ld.shadow_soft_size = rad
        lo = bpy.data.objects.new(lname, ld)
        lo.location = Vector(loc)
        pcol.objects.link(lo)


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_Megachurch_Exterior")

    # REAL CC0 PolyHaven Photogrammetry PBR materials (384px albedo / 256px normal / 128px roughness -> GLB <= 2.38 MB!)
    mat_concrete = pbr.make_fp07_pbr_mat(
        "Mat_PrecastConcrete", "concrete_raw",
        tint=(0.86, 0.84, 0.80), uv_scale=(0.85, 0.85, 1.0), roughness_mult=0.90, normal_strength=0.95,
        albedo_dim=384, normal_dim=256, rough_dim=128,
    )
    mat_sandstone = pbr.make_fp07_pbr_mat(
        "Mat_HarareSandstone", "stone_ashlar",
        tint=(0.86, 0.80, 0.70), uv_scale=(0.90, 0.90, 1.0), roughness_mult=0.88, normal_strength=1.05,
        albedo_dim=384, normal_dim=256, rough_dim=128,
    )
    # Rich authentic Harare red-clay face-brick sanctuary side wings
    mat_brick = pbr.make_fp07_pbr_mat(
        "Mat_TerracottaBrick", "brick_red",
        tint=(0.76, 0.56, 0.46), uv_scale=(1.45, 1.45, 1.0), roughness_mult=0.96, normal_strength=1.22,
        albedo_dim=384, normal_dim=256, rough_dim=128,
    )
    mat_roof = pbr.make_fp07_pbr_mat(
        "Mat_RoofRibConcrete", "corrugated_metal",
        tint=(0.30, 0.32, 0.36), uv_scale=(1.2, 1.2, 1.0), roughness_mult=0.68, metallic=0.45, normal_strength=0.85,
        albedo_dim=256, normal_dim=192, rough_dim=128,
    )
    # Toned-down realistic sun-baked weathered grey-tan granite interlocking church plaza pavers w/ worn specular breakup!
    mat_plaza = pbr.make_fp07_pbr_mat(
        "Mat_ForecourtPlazaSlabs", "pavers_interlock",
        tint=(0.56, 0.53, 0.48), uv_scale=(1.15, 1.15, 1.0), roughness_mult=0.80, normal_strength=1.05, specular_ior=0.52,
        albedo_dim=384, normal_dim=256, rough_dim=128,
    )
    mat_asphalt = pbr.make_fp07_pbr_mat(
        "Mat_OverflowAsphalt", "asphalt_worn",
        tint=(0.64, 0.64, 0.66), uv_scale=(1.4, 1.4, 1.0), roughness_mult=0.92, normal_strength=1.00,
        albedo_dim=384, normal_dim=256, rough_dim=128,
    )
    mat_kerb = pbr.make_fp07_pbr_mat(
        "Mat_HarareKerb", "stone_ashlar",
        tint=(0.74, 0.71, 0.66), uv_scale=(1.1, 1.1, 1.0), roughness_mult=0.90, normal_strength=0.92,
        albedo_dim=384, normal_dim=256, rough_dim=128,
    )
    # Lush manicured Mount Pleasant campus lawn turf (real PolyHaven grass_lawn!)
    mat_grass = pbr.make_fp07_pbr_mat(
        "Mat_HighveldGrass", "grass_lawn",
        tint=(0.62, 0.76, 0.48), uv_scale=(1.8, 1.8, 1.0), roughness_mult=0.96, normal_strength=1.05,
        albedo_dim=384, normal_dim=256, rough_dim=128,
    )
    mat_earth = pbr.make_repo_pbr_mat(
        "Mat_HarareRedEarth", "harare_earth",
        tint=(0.40, 0.25, 0.16), uv_scale=(1.6, 1.6, 1.0), roughness_mult=0.98, normal_strength=1.05, max_dim=160,
    )
    mat_granite = pbr.make_dark_honed_granite_pbr_mat("Mat_DarkHonedGranite", size=224)

    # Architectural metallic, crystal-clear glass, real wood_weathered slats & organic foliage PBR materials
    mat_bronze = pbr.make_brushed_metal_pbr_mat("Mat_AnodizedBronze", (0.10, 0.088, 0.076), metallic=0.84, rough_base=0.30, size=128)
    mat_alum_pole = pbr.make_brushed_metal_pbr_mat("Mat_BrushedAluminumPole", (0.78, 0.80, 0.82), metallic=0.92, rough_base=0.22, size=128)
    mat_gold = pbr.make_solid_pbr_mat("Mat_BrushedLiturgicalGold", (0.88, 0.68, 0.22), metallic=0.94, roughness=0.19)
    # Crystal-clear dark-mullioned curtain-wall glass (Alpha=0.11, IOR=1.12) revealing warm atrium foyer inside!
    mat_glass = pbr.make_solid_pbr_mat("Mat_CurtainWallGlass", (0.64, 0.80, 0.88), metallic=0.06, roughness=0.04, alpha=0.11, transmission=0.0, ior=1.12)
    mat_warm_glow = pbr.make_solid_pbr_mat("Mat_WarmCanopyLED", (1.0, 0.86, 0.58), roughness=0.2, emission=(1.0, 0.80, 0.44), emission_strength=4.5)
    mat_timber_slats = pbr.make_acoustic_timber_mat("Mat_AtriumTimberSlats", size=256)

    # Real PolyHaven bark_furrowed PBR + upgraded alpha leaf-cards & waving authentic cloth banners
    mat_palm_bark = pbr.make_palm_bark_pbr_mat("Mat_PalmFurrowedBark", size=384)
    mat_jac_bark = pbr.make_jacaranda_bark_pbr_mat("Mat_JacarandaRoughBark", size=384)
    mat_jac_leaf = pbr.make_alpha_leaf_card_mat("Mat_JacarandaBlossomCards", pbr.generate_jacaranda_leaf_card_rgba(256))
    mat_palm_frond = pbr.make_alpha_leaf_card_mat("Mat_QueenPalmFrondCards", pbr.generate_palm_frond_rgba(256))
    mat_hedge_leaf = pbr.make_alpha_leaf_card_mat("Mat_OrnamentalHedgeCards", pbr.generate_ornamental_hedge_rgba(224))
    mat_flag_zw = pbr.make_zimbabwe_flag_pbr_mat("Mat_FlagZimbabwe", w=256, h=160)
    mat_flag_church = pbr.make_church_banner_pbr_mat("Mat_FlagChurchBanner", w=256, h=160)

    build_faceted_sanctuary_walls(col, mat_concrete, mat_sandstone, mat_brick, mat_bronze, mat_roof)
    build_portico_canopy_and_curtainwall(col, mat_concrete, mat_sandstone, mat_granite, mat_bronze, mat_alum_pole, mat_glass, mat_gold, mat_warm_glow, mat_timber_slats)
    build_forecourt_landscaping_and_apron(
        col, mat_plaza, mat_asphalt, mat_kerb, mat_grass, mat_earth,
        mat_palm_bark, mat_jac_bark, mat_jac_leaf, mat_palm_frond, mat_hedge_leaf,
        mat_bronze, mat_alum_pole, mat_gold, mat_warm_glow, mat_flag_zw, mat_flag_church,
    )

    # Export clean GLB strictly <= 2.38 MB BEFORE adding preview-only Harare campus grounds, HDRI & AO crevices!
    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_exterior_shell.glb")
    pbr.audit_and_export_glb(out_glb)

    # Add lush Mount Pleasant Harare campus surroundings, AO crevice darkening & real Southern African HDRI for Preview 01
    add_preview_only_harare_site_and_lights(
        mat_grass, mat_earth, mat_asphalt, mat_kerb, mat_sandstone,
        mat_palm_bark, mat_jac_bark, mat_jac_leaf, mat_palm_frond, mat_hedge_leaf,
    )
    pbr.enable_preview_ao_crevices(strength=0.34, distance=0.65)
    out_png = os.path.join(pbr.PREVIEW_OUT_DIR, "01_megachurch_exterior.png")
    hdri_file = os.path.join(pbr.HDRI_FP07_DIR, "harare_afternoon.hdr")
    pbr.render_cycles_agx_preview(
        out_png,
        cam_location=(19.2, -53.8, 8.6),
        look_at=(-0.5, -22.0, 8.2),
        lens=28.0,
        samples=56,
        width=1280,
        height=720,
        hdri_path=hdri_file,
        hdri_rotation_deg=118.0,
        hdri_strength=1.15,
        exposure=-0.55,
        dof_fstop=7.1,
        glare_threshold=1.8,
        glare_mix=-0.65,
        glare_size=7,
    )


if __name__ == "__main__":
    main()
