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

    # Sweeping cantilevered curved entrance canopy roof with dark bronze fascia trim & ribbed soffit beams
    for seg in range(7):
        t0 = (seg / 7.0) - 0.5
        t1 = ((seg + 1) / 7.0) - 0.5
        x0, x1 = t0 * 35.4, t1 * 35.4
        y0 = -24.8 + abs(x0) * 0.09
        y1 = -24.8 + abs(x1) * 0.09
        seg_len = math.hypot(x1 - x0, y1 - y0) + 0.12
        ang_z = math.atan2(y1 - y0, x1 - x0)
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        pbr.add_box(
            f"CanopyFasciaSeg_{seg}",
            (seg_len, 9.8, 0.92),
            location=(mx, my + 3.6, 10.65),
            rotation=(math.radians(-4.5), 0.0, ang_z),
            mat=mat_concrete,
            bevel=0.05,
            uv_scale=0.18,
            col=col,
        )
        # Crisp dark anodized-bronze fascia nose lip
        pbr.add_box(
            f"CanopyBronzeNose_{seg}",
            (seg_len, 0.22, 0.26),
            location=(mx, my - 1.24, 10.30),
            rotation=(0.0, 0.0, ang_z),
            mat=mat_bronze,
            bevel=0.02,
            col=col,
        )
        # Warm recessed linear LED under-canopy downlight strip
        pbr.add_box(
            f"CanopySoffitGlow_{seg}",
            (seg_len * 0.85, 0.22, 0.08),
            location=(mx, my + 1.4, 10.14),
            rotation=(0.0, 0.0, ang_z),
            mat=mat_warm_glow,
            col=col,
        )

    # Clerestory spandrel wall sealing the vaulted arch cleanly above curtain-wall glass (Z = 12.6..17.6)
    pbr.add_box("FrontArchSpandrel_Center", (28.4, 0.88, 5.2), location=(0.0, -16.8, 15.2), mat=mat_concrete, bevel=0.04, uv_scale=0.18, col=col)
    pbr.add_box("FrontArchSpandrel_GlassStrip", (22.4, 0.12, 2.2), location=(0.0, -17.28, 14.3), mat=mat_glass, col=col)
    pbr.add_box("FrontArchSpandrel_TimberBack", (22.6, 0.18, 2.3), location=(0.0, -16.25, 14.3), mat=mat_timber_slats, uv_scale=0.35, col=col)
    for mx in (-11.0, -7.3, -3.65, 0.0, 3.65, 7.3, 11.0):
        pbr.add_box(f"FrontArchMullion_{int(mx*10)}", (0.18, 0.36, 2.45), location=(mx, -17.26, 14.3), mat=mat_bronze, col=col)

    # CRISP ARCHITECTURAL SIGNAGE: Dark Honed Zimbabwe Black Granite Fascia Panel + 3D Extruded Brushed-Brass DejaVuSans-Bold Text!
    pbr.add_box(
        "SignageBackingPanel",
        (20.6, 0.48, 2.65),
        location=(0.0, -25.18, 11.92),
        mat=mat_granite,
        bevel=0.05,
        uv_scale=0.35,
        col=col,
    )
    # Recessed brushed-brass architectural surround frame & warm wash strip
    pbr.add_box("SignageGoldRailTop", (19.8, 0.10, 0.09), location=(0.0, -25.44, 13.02), mat=mat_gold, bevel=0.015, col=col)
    pbr.add_box("SignageGoldRailBot", (19.8, 0.10, 0.09), location=(0.0, -25.44, 10.82), mat=mat_gold, bevel=0.015, col=col)
    pbr.add_box("SignageWashStrip", (19.4, 0.06, 0.05), location=(0.0, -25.46, 10.70), mat=mat_warm_glow, col=col)

    # Real 3D extruded brushed-brass DejaVuSans-Bold primary architectural lettering (ZERO garbled blocks!)
    txt_obj = pbr.add_extruded_3d_text(
        "Signage_3DGoldText",
        text="CELEBRATION CENTRE",
        size=1.08,
        extrude=0.065,
        bevel_depth=0.015,
        space_character=1.08,
        location=(0.0, -25.48, 12.26),
        rotation=(math.radians(90.0), 0.0, 0.0),
        mat=mat_gold,
        col=col,
    )
    bpy.context.view_layer.update()
    if txt_obj.dimensions.x > 18.2:
        scale_fit = 18.2 / txt_obj.dimensions.x
        txt_obj.scale = (scale_fit, scale_fit, scale_fit)

    # Crisp 3D extruded subtitle: "MOUNT PLEASANT · HARARE"
    sub_obj = pbr.add_extruded_3d_text(
        "Signage_3DGoldSubtitle",
        text="MOUNT PLEASANT · HARARE",
        size=0.44,
        extrude=0.045,
        bevel_depth=0.008,
        space_character=1.18,
        location=(0.0, -25.47, 11.28),
        rotation=(math.radians(90.0), 0.0, 0.0),
        mat=mat_gold,
        col=col,
    )
    bpy.context.view_layer.update()
    if sub_obj.dimensions.x > 15.6:
        scale_fit_s = 15.6 / sub_obj.dimensions.x
        sub_obj.scale = (scale_fit_s, scale_fit_s, scale_fit_s)

    # Monumental freestanding architectural brushed-gold & anodized-bronze cross spire rising above canopy
    pbr.add_box("SpireCross_Vertical", (0.58, 0.56, 10.6), location=(0.0, -20.6, 16.8), mat=mat_gold, bevel=0.04, col=col)
    pbr.add_box("SpireCross_Horizontal", (4.6, 0.48, 0.56), location=(0.0, -20.6, 19.3), mat=mat_gold, bevel=0.04, col=col)
    pbr.add_box("SpireCross_AccentFin", (0.26, 2.3, 8.2), location=(0.0, -19.85, 15.3), mat=mat_bronze, bevel=0.03, col=col)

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


def build_waving_flag(col, name: str, mast_x: float, mast_y: float, z_bot: float, mat_cloth, phase: float = 0.0):
    """Gracefully curved double-ripple cloth-wave banner mesh with crisp 0..1 UVs."""
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    nx_s, nz_s = 14, 6
    fw, fh = 2.65, 1.55
    grid = []
    for iz in range(nz_s + 1):
        row = []
        v = iz / float(nz_s)
        for ix in range(nx_s + 1):
            u = ix / float(nx_s)
            # Natural wind-billow S-wave + gentle gravity droop at fly edge
            wave_y = (0.24 * math.sin(u * 5.2 + phase) + 0.08 * math.cos(u * 9.5 - v * 2.2 + phase)) * (u ** 0.85)
            droop_z = -0.14 * (u * u)
            pt = Vector((mast_x + 0.07 + u * fw, mast_y + wave_y, z_bot + v * fh + droop_z))
            row.append(bm.verts.new(pt))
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

        build_waving_flag(col, f"FlagBannerCloth_{idx}", fx, -39.2, 10.10, fmat, phase=ph)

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
    """Temporary grounded Harare Mount Pleasant site surroundings & warm atrium interior lights for Preview 01 ONLY."""
    pcol = pbr.ensure_collection("PreviewOnly_HarareSite")
    # Vast continuous Harare Highveld grass & red-earth site terrain (ZERO floating slab edges!)
    pbr.add_box("PreviewSite_HighveldTerrain", (380.0, 380.0, 0.20), location=(0.0, -40.0, -0.68), mat=mat_grass, uv_scale=0.06, col=pcol)
    # Extended Churchill Ave / Second St Ext asphalt approach & cross-avenue
    pbr.add_box("PreviewSite_ApproachRoad", (360.0, 22.0, 0.12), location=(0.0, -78.0, -0.54), mat=mat_asphalt, uv_scale=0.08, col=pcol)
    pbr.add_box("PreviewSite_RoadKerbN", (360.0, 0.50, 0.22), location=(0.0, -67.0, -0.48), mat=mat_kerb, uv_scale=0.25, col=pcol)
    pbr.add_box("PreviewSite_EastWestApron", (240.0, 26.0, 0.12), location=(0.0, -56.5, -0.55), mat=mat_asphalt, uv_scale=0.09, col=pcol)
    # Low Mount Pleasant Harare sandstone perimeter garden walls + dense foliage treeline in background
    for side in (-1.0, 1.0):
        pbr.add_box(f"PreviewSite_BoundaryWall_{'E' if side > 0 else 'W'}", (85.0, 0.55, 2.1), location=(side * 72.0, -28.0, 0.45), mat=mat_sandstone, uv_scale=0.22, col=pcol)
        pbr.add_box(f"PreviewSite_EarthVerge_{'E' if side > 0 else 'W'}", (65.0, 46.0, 0.12), location=(side * 76.0, -4.0, -0.56), mat=mat_earth, uv_scale=0.14, col=pcol)

    # Background Mount Pleasant jacarandas & palms framing the megachurch skyline naturally
    bg_jacs = [
        (-36.0, -24.0, -0.52, 1.35, 301),
        (-46.0, -34.0, -0.52, 1.25, 302),
        (-38.0, -6.0, -0.52, 1.45, 303),
        (36.0, -24.0, -0.52, 1.30, 304),
        (45.0, -36.0, -0.52, 1.22, 305),
        (38.0, -4.0, -0.52, 1.40, 306),
    ]
    for i, (jx, jy, jz, sc, sd) in enumerate(bg_jacs):
        pbr.add_organic_jacaranda(f"PreviewSite_BgJac_{i}", (jx, jy, jz), sc, mat_jac_bark, mat_jac_leaf, seed=sd, col=pcol)

    bg_palms = [
        (-32.0, -48.0, -0.52, 8.2, 401),
        (32.0, -48.0, -0.52, 8.5, 402),
        (-42.0, -52.0, -0.52, 7.6, 403),
        (42.0, -52.0, -0.52, 7.8, 404),
    ]
    for i, (px, py, pz, ph, sd) in enumerate(bg_palms):
        pbr.add_organic_palm(f"PreviewSite_BgPalm_{i}", (px, py, pz), ph, mat_palm_bark, mat_palm_frond, seed=sd, col=pcol)

    # Warm inviting interior atrium foyer lights shining cleanly out through crystal-clear curtain-wall glass!
    interior_lights = [
        ("PrevAtriumLight_C", (0.0, -14.0, 8.8), 16000.0, (1.0, 0.80, 0.50), 5.0),
        ("PrevAtriumLight_W", (-8.8, -14.2, 8.2), 11000.0, (1.0, 0.78, 0.46), 4.0),
        ("PrevAtriumLight_E", (8.8, -14.2, 8.2), 11000.0, (1.0, 0.78, 0.46), 4.0),
        ("PrevAtriumLight_Low", (0.0, -14.8, 3.2), 6500.0, (1.0, 0.84, 0.56), 3.0),
        ("PrevFasciaWash_C", (0.0, -26.4, 11.2), 4500.0, (1.0, 0.88, 0.64), 2.5),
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

    # Authentic Harare repo PBR materials — carefully calibrated tints for AgX photorealism!
    mat_concrete = pbr.make_repo_pbr_mat(
        "Mat_PrecastConcrete", "facades/modern_concrete",
        tint=(0.82, 0.80, 0.76), uv_scale=(1.1, 1.1, 1.0), roughness_mult=0.92, normal_strength=0.90, max_dim=256,
    )
    mat_sandstone = pbr.make_repo_pbr_mat(
        "Mat_HarareSandstone", "facades/sandstone",
        tint=(0.86, 0.78, 0.66), uv_scale=(1.1, 1.1, 1.0), roughness_mult=0.90, normal_strength=0.95, max_dim=256,
    )
    # Rich deep real Harare terracotta face-brick (NOT washed-out pink!)
    mat_brick = pbr.make_repo_pbr_mat(
        "Mat_TerracottaBrick", "facades/brick_terracotta",
        tint=(0.48, 0.25, 0.17), uv_scale=(1.7, 1.7, 1.0), roughness_mult=0.98, normal_strength=1.25, max_dim=320,
    )
    mat_roof = pbr.make_repo_pbr_mat(
        "Mat_RoofRibConcrete", "facades/roof_concrete",
        tint=(0.42, 0.44, 0.48), uv_scale=(1.2, 1.2, 1.0), roughness_mult=0.72, metallic=0.28, max_dim=192,
    )
    mat_plaza = pbr.make_repo_pbr_mat(
        "Mat_ForecourtPlazaSlabs", "harare_sidewalk_slabs", prefix="plaza_",
        tint=(0.80, 0.77, 0.72), uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.88, normal_strength=0.90, max_dim=256,
    )
    mat_asphalt = pbr.make_repo_pbr_mat(
        "Mat_OverflowAsphalt", "asphalt_harare",
        tint=(0.56, 0.56, 0.58), uv_scale=(1.6, 1.6, 1.0), roughness_mult=0.95, normal_strength=0.95, max_dim=256,
    )
    mat_kerb = pbr.make_repo_pbr_mat(
        "Mat_HarareKerb", "kerb_stone",
        tint=(0.76, 0.73, 0.68), uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.92, normal_strength=0.85, max_dim=192,
    )
    # Lush vibrant Harare highveld green lawn turf (NOT flat khaki sand!)
    mat_grass = pbr.make_repo_pbr_mat(
        "Mat_HighveldGrass", "grass_highveld",
        tint=(0.36, 0.62, 0.26), uv_scale=(2.2, 2.2, 1.0), roughness_mult=0.96, normal_strength=1.05, max_dim=224,
    )
    mat_earth = pbr.make_repo_pbr_mat(
        "Mat_HarareRedEarth", "harare_earth",
        tint=(0.48, 0.28, 0.18), uv_scale=(1.6, 1.6, 1.0), roughness_mult=0.98, normal_strength=1.10, max_dim=192,
    )
    mat_granite = pbr.make_dark_honed_granite_pbr_mat("Mat_DarkHonedGranite", size=224)

    # Architectural metallic, crystal-clear glass, timber & organic foliage PBR materials
    mat_bronze = pbr.make_brushed_metal_pbr_mat("Mat_AnodizedBronze", (0.11, 0.095, 0.082), metallic=0.84, rough_base=0.32, size=128)
    mat_alum_pole = pbr.make_brushed_metal_pbr_mat("Mat_BrushedAluminumPole", (0.78, 0.80, 0.82), metallic=0.92, rough_base=0.22, size=128)
    mat_gold = pbr.make_solid_pbr_mat("Mat_BrushedLiturgicalGold", (0.88, 0.68, 0.22), metallic=0.94, roughness=0.20)
    # Crystal-clear dark-mullioned curtain-wall glass (Alpha=0.10, IOR=1.12) revealing warm atrium foyer inside!
    mat_glass = pbr.make_solid_pbr_mat("Mat_CurtainWallGlass", (0.68, 0.84, 0.92), metallic=0.05, roughness=0.04, alpha=0.10, transmission=0.0, ior=1.12)
    mat_warm_glow = pbr.make_solid_pbr_mat("Mat_WarmCanopyLED", (1.0, 0.86, 0.58), roughness=0.2, emission=(1.0, 0.80, 0.44), emission_strength=4.2)
    mat_timber_slats = pbr.make_acoustic_timber_mat("Mat_AtriumTimberSlats", size=192)

    # Furrowed real bark PBR + upgraded alpha leaf-cards & waving authentic cloth banners
    mat_palm_bark = pbr.make_palm_bark_pbr_mat("Mat_PalmFurrowedBark", size=192)
    mat_jac_bark = pbr.make_jacaranda_bark_pbr_mat("Mat_JacarandaRoughBark", size=192)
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

    # Export clean GLB strictly <= 2.38 MB BEFORE adding preview-only Harare site surroundings!
    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_exterior_shell.glb")
    pbr.audit_and_export_glb(out_glb)

    # Add grounded Harare landscaped surroundings & warm atrium interior lights for 1280x720 Cycles AgX preview
    add_preview_only_harare_site_and_lights(
        mat_grass, mat_earth, mat_asphalt, mat_kerb, mat_sandstone,
        mat_palm_bark, mat_jac_bark, mat_jac_leaf, mat_palm_frond, mat_hedge_leaf,
    )
    out_png = os.path.join(pbr.PREVIEW_OUT_DIR, "01_megachurch_exterior.png")
    pbr.render_cycles_agx_preview(
        out_png,
        cam_location=(19.5, -54.5, 8.8),
        look_at=(0.0, -21.5, 7.8),
        lens=28.0,
        samples=48,
        width=1280,
        height=720,
        sky_mode="harare_sun",
        exposure=-1.30,
        sun_elevation_deg=27.0,
        sun_rotation_deg=128.0,
    )


if __name__ == "__main__":
    main()
