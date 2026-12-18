#!/usr/bin/env python3
"""
LOC-10 (ZoneRoot_MountPleasant) — Mount Pleasant Megachurch Grand Architectural Shell & Forecourt Plaza.
Inspired by real Harare Celebration Centre / contemporary Zimbabwean mega-auditorium architecture:
  - Faceted curved precast concrete & warm sandstone sanctuary drum (56m W x 44m D x 18m H)
  - Sweeping cantilevered curved roof canopy with ribbed soffit fins & bronze architectural cross fin
  - Double-height crystal-clear glass curtain-wall foyer with dark bronze mullions & OPEN grand double doors
  - Monumental 8-column colonnade portico, wide terraced granite amphitheatre steps & stainless handrails
  - Illuminated contemporary bronze fascia signage (emit_from_albedo)
  - Twin ceremonial flagpoles, modern bollard lamps, leaf-card Jacaranda & Queen Palm avenues
  - Asphalt & kerb-stone overflow parking apron (ZERO static cars!)

Blender coords (Z-up, -Y front/south -> Godot Y-up, +Z front/south).
Exports: assets/models/mount_pleasant_loc10/megachurch_exterior_shell.glb
Preview: .../scratch/loc10_previews/01_megachurch_exterior.png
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
    """Monumental contemporary faceted precast & sandstone auditorium envelope with OPEN south foyer."""
    # Rear (north, +Y) curved faceted sanctuary wall: 9 faceted segments forming a sweeping arc
    # Opening on south (-Y = -18.0) leaves X in [-6.5, +6.5], Z in [0, 5.2] cleanly open for walk-in!
    wall_h = 15.2
    # East & West main sanctuary walls with recessed rhythmic precast buttress ribs
    for side in (-1.0, 1.0):
        wx = side * 25.5
        pbr.add_box(
            f"Sanctuary_SideWall_{'E' if side > 0 else 'W'}",
            (1.1, 34.0, wall_h),
            location=(wx, 2.0, wall_h * 0.5),
            mat=mat_concrete,
            bevel=0.06,
            uv_scale=0.14,
            col=col,
        )
        # Warm Zimbabwean sandstone horizontal dado & upper band
        pbr.add_box(
            f"Sanctuary_SandstoneBand_{'E' if side > 0 else 'W'}",
            (1.35, 34.4, 3.4),
            location=(wx, 2.0, 1.7),
            mat=mat_sandstone,
            bevel=0.05,
            uv_scale=0.18,
            col=col,
        )
        # 7 deep tapered structural concrete buttress fins along each flank
        for i in range(7):
            by = -13.0 + i * 5.0
            pbr.add_box(
                f"ButtressFin_{'E' if side > 0 else 'W'}_{i}",
                (1.6, 0.72, wall_h + 0.8),
                location=(wx + side * 0.75, by, (wall_h + 0.8) * 0.5),
                mat=mat_concrete,
                bevel=0.06,
                uv_scale=0.22,
                col=col,
            )
            # Clerestory bronze-framed architectural vertical slit accents
            if i < 6:
                pbr.add_box(
                    f"SideAccentTrim_{'E' if side > 0 else 'W'}_{i}",
                    (0.28, 1.8, 7.6),
                    location=(wx + side * 0.58, by + 2.5, 9.2),
                    mat=mat_bronze,
                    bevel=0.03,
                    col=col,
                )
        # Terracotta brick acoustic wing extensions flanking the front facade
        pbr.add_box(
            f"FrontWingWall_{'E' if side > 0 else 'W'}",
            (11.5, 1.4, 13.8),
            location=(side * 19.6, -15.2, 6.9),
            rotation=(0.0, 0.0, -side * math.radians(11.0)),
            mat=mat_brick,
            bevel=0.06,
            uv_scale=0.22,
            col=col,
        )
        # Sandstone coping cap on front wings
        pbr.add_box(
            f"FrontWingCap_{'E' if side > 0 else 'W'}",
            (12.0, 1.75, 0.55),
            location=(side * 19.6, -15.2, 14.0),
            rotation=(0.0, 0.0, -side * math.radians(11.0)),
            mat=mat_sandstone,
            bevel=0.05,
            col=col,
        )

    # Rear (north) curved faceted apse wall behind stage & vault corridor (with backstage service arch)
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
    # Rear upper lintel over backstage vault connection (walkable passage X in [-7.2, 7.2], Z in [0, 4.2])
    pbr.add_box(
        "RearWallLintel",
        (15.2, 1.2, wall_h - 4.2),
        location=(0.0, 19.0, 4.2 + (wall_h - 4.2) * 0.5),
        mat=mat_concrete,
        bevel=0.05,
        uv_scale=0.16,
        col=col,
    )

    # Sweeping vaulted/faceted barrel roof deck with dramatic raised clerestory ribs
    n_roof_facets = 7
    roof_span_x = 53.0
    for i in range(n_roof_facets):
        t0 = (i / float(n_roof_facets)) - 0.5
        t1 = ((i + 1) / float(n_roof_facets)) - 0.5
        tm = 0.5 * (t0 + t1)
        x0, x1 = t0 * roof_span_x, t1 * roof_span_x
        z0 = 15.2 + 3.4 * math.cos(t0 * math.pi)
        z1 = 15.2 + 3.4 * math.cos(t1 * math.pi)
        seg_w = math.hypot(x1 - x0, z1 - z0) + 0.15
        ang_y = -math.atan2(z1 - z0, x1 - x0)
        pbr.add_box(
            f"RoofFacet_{i}",
            (seg_w, 39.5, 0.72),
            location=((x0 + x1) * 0.5, 1.2, (z0 + z1) * 0.5),
            rotation=(0.0, ang_y, 0.0),
            mat=mat_roof,
            bevel=0.04,
            uv_scale=0.12,
            col=col,
        )
        # Exposed bronze-clad roof ridge ribs
        pbr.add_box(
            f"RoofRib_{i}",
            (0.45, 40.4, 0.95),
            location=(x0, 1.2, z0 + 0.2),
            mat=mat_bronze,
            bevel=0.03,
            col=col,
        )


def build_portico_canopy_and_curtainwall(col, mat_concrete, mat_sandstone, mat_bronze, mat_glass, mat_sign, mat_gold, mat_warm_glow):
    """Sweeping Celebration-style cantilevered portico canopy, 8 monumental columns, glass atrium & OPEN doors."""
    # Elevated granite-clad portico landing deck (Z = 0.0 to 0.0 at door threshold; steps drop gently to -0.9?
    # Keep ground plane at Z = 0.0 for seamless walkability, with broad plinth steps rising Z=0.0 -> 0.65 at entry!)
    # Wait: keep floor at Z = 0.0 inside sanctuary & foyer so player walks smoothly over gentle 0.08m threshold!
    # Let's place broad decorative forecourt steps on the south plaza stepping smoothly up from Z = -0.36 to Z = 0.0!
    for step_i in range(3):
        sz = -0.36 + step_i * 0.12
        sy = -26.5 + step_i * 1.15
        sw = 34.0 - step_i * 1.8
        pbr.add_box(
            f"AmphitheatreStep_{step_i}",
            (sw, 1.4, 0.14),
            location=(0.0, sy, sz + 0.07),
            mat=mat_sandstone,
            bevel=0.02,
            uv_scale=0.25,
            col=col,
        )

    # Grand colonnade portico slab (Z = 0.0 flush floor surface)
    pbr.add_box(
        "PorticoForecourtDeck",
        (38.0, 9.6, 0.24),
        location=(0.0, -21.0, -0.12),
        mat=mat_sandstone,
        bevel=0.03,
        uv_scale=0.18,
        col=col,
    )

    # 8 Monumental cylindrical/chamfered stone colonnade columns supporting cantilevered canopy
    col_xs = [-15.2, -11.4, -7.6, -4.0, 4.0, 7.6, 11.4, 15.2]
    for idx, cx in enumerate(col_xs):
        cy = -23.6 + abs(cx) * 0.08  # gentle sweeping concave crescent curve!
        # Plinth base
        pbr.add_box(
            f"PorticoColBase_{idx}",
            (1.15, 1.15, 0.55),
            location=(cx, cy, 0.275),
            mat=mat_sandstone,
            bevel=0.04,
            col=col,
        )
        # Main column shaft
        pbr.add_cylinder(
            f"PorticoColShaft_{idx}",
            radius=0.42,
            radius2=0.38,
            depth=9.6,
            segments=18,
            location=(cx, cy, 5.35),
            mat=mat_concrete,
            uv_scale=0.25,
            col=col,
        )
        # Bronze architectural neck collar + capital
        pbr.add_cylinder(
            f"PorticoColCollar_{idx}",
            radius=0.47,
            depth=0.32,
            segments=18,
            location=(cx, cy, 9.85),
            mat=mat_bronze,
            col=col,
        )

    # Sweeping cantilevered curved entrance canopy roof (Z = 10.2..11.2, overhanging portico)
    for seg in range(7):
        t0 = (seg / 7.0) - 0.5
        t1 = ((seg + 1) / 7.0) - 0.5
        x0, x1 = t0 * 35.0, t1 * 35.0
        y0 = -24.8 + abs(x0) * 0.09
        y1 = -24.8 + abs(x1) * 0.09
        seg_len = math.hypot(x1 - x0, y1 - y0) + 0.12
        ang_z = math.atan2(y1 - y0, x1 - x0)
        pbr.add_box(
            f"CanopyFasciaSeg_{seg}",
            (seg_len, 9.8, 0.92),
            location=((x0 + x1) * 0.5, (y0 + y1) * 0.5 + 3.6, 10.65),
            rotation=(math.radians(-4.5), 0.0, ang_z),
            mat=mat_concrete,
            bevel=0.05,
            uv_scale=0.16,
            col=col,
        )
        # Warm recessed linear LED under-canopy downlight strip
        pbr.add_box(
            f"CanopySoffitGlow_{seg}",
            (seg_len * 0.85, 0.24, 0.08),
            location=((x0 + x1) * 0.5, (y0 + y1) * 0.5 + 1.4, 10.12),
            rotation=(0.0, 0.0, ang_z),
            mat=mat_warm_glow,
            col=col,
        )

    # Clerestory spandrel wall sealing the vaulted arch cleanly above curtain-wall glass (Z = 12.6..17.6)
    pbr.add_box("FrontArchSpandrel_Center", (28.0, 0.85, 5.2), location=(0.0, -16.8, 15.2), mat=mat_concrete, bevel=0.04, uv_scale=0.16, col=col)
    pbr.add_box("FrontArchSpandrel_GlassStrip", (22.0, 0.25, 2.2), location=(0.0, -17.25, 14.3), mat=mat_glass, col=col)
    for mx in (-10.0, -5.0, 0.0, 5.0, 10.0):
        pbr.add_box(f"FrontArchMullion_{int(mx)}", (0.22, 0.42, 2.4), location=(mx, -17.25, 14.3), mat=mat_bronze, col=col)

    # Illuminated architectural fascia signage panel ("MOUNT PLEASANT CELEBRATION CENTRE")
    pbr.add_box(
        "SignageBackingFrame",
        (17.6, 0.42, 2.35),
        location=(0.0, -25.15, 11.75),
        mat=mat_bronze,
        bevel=0.05,
        col=col,
    )
    pbr.add_uv_quad(
        "SignageIlluminatedFace",
        width=16.8,
        height=1.95,
        location=(0.0, -25.38, 11.75),
        rotation=(0.0, 0.0, 0.0),
        mat=mat_sign,
        col=col,
    )

    # Monumental freestanding architectural bronze & gold cross spire rising above canopy
    pbr.add_box("SpireCross_Vertical", (0.58, 0.58, 10.5), location=(0.0, -20.5, 16.6), mat=mat_gold, bevel=0.04, col=col)
    pbr.add_box("SpireCross_Horizontal", (4.6, 0.48, 0.56), location=(0.0, -20.5, 19.1), mat=mat_gold, bevel=0.04, col=col)
    pbr.add_box("SpireCross_AccentFin", (0.24, 2.4, 8.2), location=(0.0, -19.8, 15.2), mat=mat_bronze, bevel=0.03, col=col)

    # Double-height Glass Curtain-Wall Atrium (at Y = -17.0) with OPEN Grand Double Foyer Entrance!
    # Left & right curtain-wall glass bays (X in [-13.5, -5.5] and [5.5, 13.5])
    for side in (-1.0, 1.0):
        pbr.add_box(
            f"AtriumGlassBay_{'E' if side > 0 else 'W'}",
            (7.8, 0.14, 12.6),
            location=(side * 9.5, -17.0, 6.3),
            mat=mat_glass,
            col=col,
        )
        # Vertical bronze mullions
        for m in range(5):
            mx = side * (5.6 + m * 1.95)
            pbr.add_box(
                f"AtriumMullion_{'E' if side > 0 else 'W'}_{m}",
                (0.16, 0.34, 12.8),
                location=(mx, -17.0, 6.4),
                mat=mat_bronze,
                bevel=0.02,
                col=col,
            )
        # Horizontal transoms
        for tz in (3.2, 6.4, 9.6, 12.7):
            pbr.add_box(
                f"AtriumTransom_{'E' if side > 0 else 'W'}_{int(tz)}",
                (8.0, 0.30, 0.18),
                location=(side * 9.5, -17.0, tz),
                mat=mat_bronze,
                bevel=0.02,
                col=col,
            )

    # Upper transom glass above the OPEN grand foyer entrance (X in [-5.5, 5.5], Z in [4.6, 12.8])
    pbr.add_box("FoyerUpperGlass", (11.0, 0.14, 8.0), location=(0.0, -17.0, 8.6), mat=mat_glass, col=col)
    pbr.add_box("FoyerHeaderBeam", (11.6, 0.55, 0.42), location=(0.0, -17.0, 4.65), mat=mat_bronze, bevel=0.03, col=col)
    for mx in (-3.6, 0.0, 3.6):
        pbr.add_box(f"FoyerUpperMullion_{int(mx)}", (0.15, 0.30, 8.0), location=(mx, -17.0, 8.6), mat=mat_bronze, col=col)

    # WIDE-OPEN grand double glass-and-bronze entrance doors (hinged 95 deg inward so X in [-4.8, 4.8] is 100% open!)
    for side in (-1.0, 1.0):
        hx = side * 5.2
        pbr.add_box(
            f"GrandEntryDoorLeaf_{'E' if side > 0 else 'W'}",
            (2.2, 0.10, 4.2),
            location=(hx - side * 0.25, -15.9, 2.1),
            rotation=(0.0, 0.0, side * math.radians(82.0)),
            mat=mat_glass,
            col=col,
        )
        pbr.add_box(
            f"GrandEntryDoorFrame_{'E' if side > 0 else 'W'}",
            (2.25, 0.16, 0.14),
            location=(hx - side * 0.25, -15.9, 4.18),
            rotation=(0.0, 0.0, side * math.radians(82.0)),
            mat=mat_bronze,
            col=col,
        )
        pbr.add_cylinder(
            f"GrandEntryPullHandle_{'E' if side > 0 else 'W'}",
            radius=0.035,
            depth=1.45,
            segments=10,
            location=(hx - side * 0.42, -15.1, 1.35),
            mat=mat_gold,
            col=col,
        )

    # Stainless handrails flanking central amphitheatre steps
    for rx in (-6.2, 6.2):
        pbr.add_box(
            f"StepHandrail_{int(rx)}",
            (0.08, 4.2, 0.08),
            location=(rx, -25.4, 0.85),
            rotation=(math.radians(7.0), 0.0, 0.0),
            mat=mat_gold,
            col=col,
        )
        for py in (-27.0, -25.3, -23.6):
            pbr.add_cylinder(
                f"StepRailPost_{int(rx)}_{int(abs(py))}",
                radius=0.035,
                depth=1.05,
                segments=8,
                location=(rx, py, 0.35),
                mat=mat_gold,
                col=col,
            )


def build_forecourt_landscaping_and_apron(col, mat_plaza, mat_asphalt, mat_kerb, mat_grass, mat_bark, mat_jac_leaf, mat_palm_frond, mat_bronze, mat_warm_glow, mat_flag_zw, mat_flag_church):
    """Paved Harare forecourt plaza, overflow parking apron (ZERO static cars!), flagpoles, bollards, Jacaranda & Palm avenues."""
    # Main forecourt plaza stone slabs
    pbr.add_box(
        "ForecourtPlazaSlabs",
        (64.0, 22.0, 0.22),
        location=(0.0, -34.0, -0.47),
        mat=mat_plaza,
        uv_scale=0.16,
        col=col,
    )
    # Overflow parking apron (crisp asphalt + kerbstone perimeter + painted stall stripes, ZERO static toy cars!)
    pbr.add_box(
        "OverflowParkingApron",
        (86.0, 26.0, 0.18),
        location=(0.0, -56.5, -0.49),
        mat=mat_asphalt,
        uv_scale=0.12,
        col=col,
    )
    pbr.add_box(
        "ParkingKerbDivider",
        (68.0, 0.55, 0.24),
        location=(0.0, -44.6, -0.34),
        mat=mat_kerb,
        bevel=0.04,
        uv_scale=0.30,
        col=col,
    )
    # Subtle painted parking bay markings (white/yellow thermoplastic lines)
    mat_stripe = pbr.make_solid_pbr_mat("Mat_ParkingStripe", (0.86, 0.85, 0.80), roughness=0.65)
    for i in range(-8, 9):
        sx = i * 3.4
        if abs(sx) < 5.0:
            continue  # Leave central ceremonial drop-off driveway clear
        pbr.add_box(
            f"ParkingStripe_{i}",
            (0.14, 5.2, 0.02),
            location=(sx, -50.2, -0.39),
            mat=mat_stripe,
            col=col,
        )

    # Raised sandstone planter beds flanking forecourt & colonnade
    for side in (-1.0, 1.0):
        px = side * 21.5
        pbr.add_box(
            f"PlanterWall_{'E' if side > 0 else 'W'}",
            (11.0, 13.0, 0.65),
            location=(px, -31.5, -0.05),
            mat=mat_kerb,
            bevel=0.04,
            uv_scale=0.25,
            col=col,
        )
        pbr.add_box(
            f"PlanterTurf_{'E' if side > 0 else 'W'}",
            (10.2, 12.2, 0.18),
            location=(px, -31.5, 0.22),
            mat=mat_grass,
            uv_scale=0.30,
            col=col,
        )

    # Twin ceremonial flagpoles with gently curved waving fabric flags
    for idx, (fx, fmat) in enumerate([(-11.5, mat_flag_zw), (11.5, mat_flag_church)]):
        pbr.add_cylinder(
            f"FlagpoleBase_{idx}",
            radius=0.38,
            depth=0.45,
            segments=12,
            location=(fx, -33.5, -0.15),
            mat=mat_kerb,
            col=col,
        )
        pbr.add_cylinder(
            f"FlagpoleMast_{idx}",
            radius=0.07,
            radius2=0.045,
            depth=11.5,
            segments=12,
            location=(fx, -33.5, 5.7),
            mat=mat_bronze,
            col=col,
        )
        # Gently rippled flag mesh
        bm = bmesh.new()
        nx_s, nz_s = 6, 3
        fw, fh = 2.4, 1.35
        grid = []
        for iz in range(nz_s + 1):
            row = []
            for ix in range(nx_s + 1):
                u = ix / float(nx_s)
                v = iz / float(nz_s)
                wave = 0.18 * math.sin(u * 4.5 + idx) * u
                pt = Vector((fx + 0.08 + u * fw, -33.5 + wave, 10.0 + v * fh))
                row.append(bm.verts.new(pt))
            grid.append(row)
        for iz in range(nz_s):
            for ix in range(nx_s):
                bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
        mesh = bpy.data.meshes.new(f"FlagCloth_{idx}")
        bm.to_mesh(mesh)
        bm.free()
        fobj = bpy.data.objects.new(f"FlagCloth_{idx}", mesh)
        fobj.data.materials.append(fmat)
        pbr.set_smooth_by_angle(fobj)
        pbr.link_obj(fobj, col)

    # Modern architectural forecourt bollard lamps
    for bx in (-14.0, -7.2, 7.2, 14.0):
        for by in (-28.8, -38.5):
            pbr.add_cylinder(f"BollardBody_{int(bx)}_{int(abs(by))}", 0.11, 0.95, 12, (bx, by, 0.12), mat=mat_bronze, col=col)
            pbr.add_cylinder(f"BollardLens_{int(bx)}_{int(abs(by))}", 0.105, 0.18, 12, (bx, by, 0.68), mat=mat_warm_glow, col=col)

    # Leaf-card Jacaranda trees (Harare signature violet blossoms) & Queen Palm avenue!
    jacaranda_spots = [
        (-22.5, -29.0, 0.22, 1.05, 11),
        (22.5, -29.0, 0.22, 1.02, 22),
        (-24.0, -40.5, -0.35, 1.12, 33),
        (24.0, -40.5, -0.35, 1.08, 44),
    ]
    for i, (jx, jy, jz, sc, sd) in enumerate(jacaranda_spots):
        pbr.add_leaf_card_jacaranda(f"Jacaranda_{i}", (jx, jy, jz), sc, mat_bark, mat_jac_leaf, seed=sd, col=col)

    palm_spots = [
        (-16.5, -34.5, -0.35, 6.8, 51),
        (16.5, -34.5, -0.35, 7.1, 62),
        (-16.5, -42.5, -0.35, 6.5, 73),
        (16.5, -42.5, -0.35, 6.9, 84),
    ]
    for i, (px, py, pz, ph, sd) in enumerate(palm_spots):
        pbr.add_leaf_card_palm(f"QueenPalm_{i}", (px, py, pz), ph, mat_bark, mat_palm_frond, seed=sd, col=col)


def main():
    pbr.clear_scene()
    col = pbr.ensure_collection("MountPleasant_Megachurch_Exterior")

    # Authentic Harare repo PBR materials
    mat_concrete = pbr.make_repo_pbr_mat("Mat_PrecastConcrete", "facades/modern_concrete", tint=(0.94, 0.92, 0.88), uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.92, normal_strength=0.75)
    mat_sandstone = pbr.make_repo_pbr_mat("Mat_HarareSandstone", "facades/sandstone", tint=(0.96, 0.90, 0.80), uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.90, normal_strength=0.80)
    mat_brick = pbr.make_repo_pbr_mat("Mat_TerracottaBrick", "facades/brick_terracotta", tint=(0.88, 0.80, 0.75), uv_scale=(1.4, 1.4, 1.0), roughness_mult=0.95, normal_strength=0.85)
    mat_roof = pbr.make_repo_pbr_mat("Mat_RoofRibConcrete", "facades/roof_concrete", tint=(0.55, 0.57, 0.62), uv_scale=(1.2, 1.2, 1.0), roughness_mult=0.72, metallic=0.22)
    mat_plaza = pbr.make_repo_pbr_mat("Mat_ForecourtPlazaSlabs", "harare_sidewalk_slabs", prefix="plaza_", tint=(0.92, 0.90, 0.86), uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.88)
    mat_asphalt = pbr.make_repo_pbr_mat("Mat_OverflowAsphalt", "asphalt_harare", tint=(0.75, 0.75, 0.78), uv_scale=(1.5, 1.5, 1.0), roughness_mult=0.95)
    mat_kerb = pbr.make_repo_pbr_mat("Mat_HarareKerb", "kerb_stone", tint=(0.88, 0.86, 0.82), uv_scale=(1.0, 1.0, 1.0), roughness_mult=0.92)
    mat_grass = pbr.make_repo_pbr_mat("Mat_HighveldGrass", "grass_highveld", tint=(0.78, 0.88, 0.70), uv_scale=(1.5, 1.5, 1.0), roughness_mult=0.96)

    # Architectural metallic, glass, glowing fascia & leaf-card foliage materials
    mat_bronze = pbr.make_solid_pbr_mat("Mat_AnodizedBronze", (0.14, 0.12, 0.10), metallic=0.82, roughness=0.30)
    mat_gold = pbr.make_solid_pbr_mat("Mat_BrushedLiturgicalGold", (0.86, 0.68, 0.24), metallic=0.92, roughness=0.24)
    mat_glass = pbr.make_solid_pbr_mat("Mat_CurtainWallGlass", (0.58, 0.76, 0.86), metallic=0.05, roughness=0.06, alpha=0.42, transmission=0.65, ior=1.52)
    mat_warm_glow = pbr.make_solid_pbr_mat("Mat_WarmCanopyLED", (1.0, 0.86, 0.62), roughness=0.2, emission=(1.0, 0.82, 0.48), emission_strength=3.6)
    mat_sign = pbr.make_emissive_graphic_mat("Mat_MegachurchFasciaSign", pbr.generate_fascia_sign_rgba(512, 128), emission_strength=2.2)
    mat_bark = pbr.make_solid_pbr_mat("Mat_TreeBark", (0.24, 0.19, 0.15), roughness=0.88)
    mat_jac_leaf = pbr.make_alpha_leaf_card_mat("Mat_JacarandaBlossomCards", pbr.generate_jacaranda_leaf_card_rgba(256))
    mat_palm_frond = pbr.make_alpha_leaf_card_mat("Mat_QueenPalmFrondCards", pbr.generate_palm_frond_rgba(256))
    mat_flag_zw = pbr.make_solid_pbr_mat("Mat_FlagGreenGold", (0.14, 0.46, 0.18), roughness=0.72)
    mat_flag_church = pbr.make_solid_pbr_mat("Mat_FlagRoyalIndigo", (0.16, 0.14, 0.48), roughness=0.70)

    build_faceted_sanctuary_walls(col, mat_concrete, mat_sandstone, mat_brick, mat_bronze, mat_roof)
    build_portico_canopy_and_curtainwall(col, mat_concrete, mat_sandstone, mat_bronze, mat_glass, mat_sign, mat_gold, mat_warm_glow)
    build_forecourt_landscaping_and_apron(col, mat_plaza, mat_asphalt, mat_kerb, mat_grass, mat_bark, mat_jac_leaf, mat_palm_frond, mat_bronze, mat_warm_glow, mat_flag_zw, mat_flag_church)

    # Export clean GLB first (before adding preview camera/world)
    out_glb = os.path.join(pbr.MODELS_OUT_DIR, "megachurch_exterior_shell.glb")
    pbr.audit_and_export_glb(out_glb)

    # Render Cycles AgX preview PNG (960x540, 24 samples, denoised)
    out_png = os.path.join(pbr.PREVIEW_OUT_DIR, "01_megachurch_exterior.png")
    pbr.render_cycles_agx_preview(
        out_png,
        cam_location=(28.0, -64.0, 12.0),
        look_at=(0.0, -21.0, 7.2),
        lens=26.0,
        samples=24,
        sky_mode="harare_sun",
    )


if __name__ == "__main__":
    main()
