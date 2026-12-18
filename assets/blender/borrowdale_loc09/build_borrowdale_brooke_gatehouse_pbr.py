"""
LOC-09 (ZoneRoot_Borrowdale) — Borrowdale Brooke Gated Golf-Estate Gatehouse PBR Builder (v3 Real-Ref)
Exports: assets/models/borrowdale_loc09/borrowdale_brooke_gatehouse.glb (<= 2.35 MB)

Preserves exact Godot controller contract:
- Hinged BoomArm_Inbound at (2.29, -0.6, 1.02) & BoomArm_Outbound at (-2.29, -0.6, 1.02)
- Dual-lane clearance (X: -7.6..-1.7 outbound, +1.7..+7.6 inbound), ZERO static cars

Real-Reference Photorealism Upgrades (matched to real Borrowdale Brooke estate architecture):
- Low-pitched 4-sided hipped weathered earthy brown-terracotta ribbed concrete pantile roof
  (ZERO bright neon orange!) with crisp white eaves fascia & half-round gutters
- Honed warm cream travertine stone piers, segmental stone bay arches & dressed granite bases
- Crisp 3D extruded BORROWDALE BROOKE / GOLF ESTATE • PRIVATE stone monument signs + overhead frieze
- Crystal-clear guardhouse glazing revealing interior security console & glowing CCTV monitor
- Manicured sunlit Borrowdale Brooke golf-estate lawn, sculptural rosette Agave plants,
  flowering hedges, tall silvery-ringed Queen Palms & Highveld Msasa trees
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import bpy
from mathutils import Vector
import common_borrowdale_pbr as pbr


def _add_striped_boom_arm(name: str, hinge_pos, length: float, direction_x: float,
                          mat_red, mat_white, col) -> bpy.types.Object:
    """Single hinged boom arm mesh whose local origin is strictly at the pivot hinge."""
    bm = bmesh.new()
    segs = 8
    seg_len = length / segs
    mesh = bpy.data.meshes.new(name)
    mesh.materials.append(mat_white)
    mesh.materials.append(mat_red)
    for i in range(segs):
        x0 = direction_x * (i * seg_len)
        x1 = direction_x * ((i + 1) * seg_len)
        cx = (x0 + x1) * 0.5
        ret = bmesh.ops.create_cube(bm, size=1.0)
        bmesh.ops.scale(bm, vec=(seg_len * 0.996, 0.065, 0.115), verts=ret["verts"])
        bmesh.ops.translate(bm, vec=(cx, 0.0, 0.0), verts=ret["verts"])
        mat_idx = 1 if (i % 2 == 1) else 0
        for f in bm.faces:
            if all(v in ret["verts"] for v in f.verts):
                f.material_index = mat_idx
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    pbr.apply_box_uv(mesh, 1.0)
    obj = bpy.data.objects.new(name, mesh)
    obj.location = Vector(hinge_pos)
    pbr.link_obj(obj, col)
    return obj


def _add_stone_arch_spandrel(name: str, center, span_w: float, arch_h: float,
                             depth: float, mat, col) -> bpy.types.Object:
    bm = bmesh.new()
    hw = span_w * 0.5
    segs = 14
    hy = depth * 0.5
    arc_pts = []
    for i in range(segs + 1):
        t = i / float(segs)
        x = -hw + span_w * t
        z = arch_h * 0.72 * math.sin(t * math.pi)
        arc_pts.append((x, z))
    for i in range(segs):
        x0, z0 = arc_pts[i]
        x1, z1 = arc_pts[i + 1]
        p = [
            (x0, -hy, z0), (x1, -hy, z1), (x1, -hy, arch_h), (x0, -hy, arch_h),
            (x0, hy, z0), (x1, hy, z1), (x1, hy, arch_h), (x0, hy, arch_h),
        ]
        vs = [bm.verts.new(pt) for pt in p]
        bm.faces.new([vs[0], vs[1], vs[2], vs[3]])
        bm.faces.new([vs[7], vs[6], vs[5], vs[4]])
        bm.faces.new([vs[0], vs[4], vs[5], vs[1]])
        bm.faces.new([vs[3], vs[2], vs[6], vs[7]])
    obj = pbr.add_mesh_object(name, bm, mat=mat, col=col, uv_scale=0.55)
    obj.location = Vector(center)
    return obj


def build_gatehouse(out_path: str) -> dict:
    pbr.reset_scene()
    col_road = pbr.ensure_collection("EstateApproachRoad")
    col_gate = pbr.ensure_collection("GatehouseArchitecture")
    col_sec = pbr.ensure_collection("SecurityInfrastructure")
    col_land = pbr.ensure_collection("GolfEstateLandscaping")

    # Real-Reference Borrowdale Brooke Photogrammetry Materials (pbr_fp07)
    mat_asphalt = pbr.make_asphalt_worn_mat("Mat_BB_Asphalt", size=384, brightness=1.06)
    mat_travertine = pbr.make_travertine_panel_mat("Mat_BB_Travertine", size=384)
    mat_sandstone = pbr.make_carved_sandstone_mat(
        "Mat_BB_Sandstone", size=256, warm_tint=(0.98, 0.90, 0.78), ashlar=True,
    )
    mat_kerb = pbr.make_concrete_raw_mat("Mat_BB_Kerb", size=256, brightness=1.10)
    mat_grass = pbr.make_fairway_grass_mat("Mat_BB_FairwayGrass", size=384)
    mat_granite = pbr.make_stone_granite_mat(
        "Mat_BB_DressedGranite", base_rgb=(0.12, 0.13, 0.14), vein_rgb=(0.28, 0.29, 0.31), rough=0.30, size=256,
    )
    mat_stucco = pbr.make_stucco_mat("Mat_BB_EstateCream", base_rgb=(0.92, 0.88, 0.78), rough=0.70, size=256)
    mat_white_fascia = pbr.make_stucco_mat("Mat_BB_WhiteFascia", base_rgb=(0.96, 0.95, 0.92), rough=0.64, size=128)
    # Weathered earthy brown-terracotta ribbed concrete pantiles (ZERO neon orange!)
    mat_tile = pbr.make_terracotta_tile_mat("Mat_BB_WeatheredPantile", size=384, palette="weathered_brown")
    mat_copper = pbr.make_metal_mat("Mat_BB_Downspout", base_rgb=(0.24, 0.21, 0.18), metallic=0.72, rough=0.40)
    mat_iron = pbr.make_metal_mat("Mat_BB_PalisadeIron", base_rgb=(0.07, 0.08, 0.09), metallic=0.86, rough=0.34)
    mat_bronze = pbr.make_metal_mat("Mat_BB_BronzeFrame", base_rgb=(0.14, 0.12, 0.10), metallic=0.84, rough=0.30)
    mat_steel = pbr.make_metal_mat("Mat_BB_Stainless", base_rgb=(0.72, 0.74, 0.76), metallic=0.92, rough=0.22)
    mat_brass = pbr.make_metal_mat("Mat_BB_BrassCrest", base_rgb=(0.82, 0.64, 0.26), metallic=0.92, rough=0.24)
    mat_gold = pbr.make_gold_leaf_mat("Mat_BB_GoldLeaf")
    mat_board_green = pbr.make_heritage_board_mat("Mat_BB_EstateGreen", base_rgb=(0.04, 0.13, 0.08))
    mat_glass = pbr.make_glass_mat("Mat_BB_SecurityGlass", tint=(0.80, 0.90, 0.94), alpha=0.08, rough=0.03, ior=1.12)
    mat_boom_red = pbr.make_stucco_mat("Mat_BB_BoomRed", base_rgb=(0.76, 0.10, 0.09), rough=0.30, size=64)
    mat_boom_white = pbr.make_stucco_mat("Mat_BB_BoomWhite", base_rgb=(0.95, 0.95, 0.93), rough=0.30, size=64)
    mat_beacon_green = pbr.make_emissive_mat("Mat_BB_AccessGreen", color=(0.18, 0.96, 0.44), strength=3.6)
    mat_lamp = pbr.make_emissive_mat("Mat_BB_GuardLamp", color=(1.0, 0.86, 0.58), strength=5.0)
    mat_uplight = pbr.make_emissive_mat("Mat_BB_PylonUplight", color=(1.0, 0.80, 0.44), strength=6.0)
    mat_monitor = pbr.make_tactical_screen_mat(
        "Mat_BB_GuardCCTV", "BROOKE GATE CCTV", "LANE 1/2 BIOMETRIC OK",
        accent_rgb=(0.22, 0.88, 0.58), width=384, height=216, emission=2.8,
    )
    mat_palm_bark = pbr.make_palm_bark_mat("Mat_BB_PalmBark", size=256)
    mat_msasa_bark = pbr.make_msasa_bark_mat("Mat_BB_MsasaBark", size=256)
    mat_crownshaft = pbr.make_stucco_mat("Mat_BB_Crownshaft", base_rgb=(0.16, 0.36, 0.13), rough=0.45, size=64)
    mat_leaf = pbr.make_leaf_card_mat("Mat_BB_MsasaLeaves", base_green=(0.14, 0.32, 0.11), tip_tint=(0.35, 0.46, 0.16))
    mat_shrub_leaf = pbr.make_leaf_card_mat("Mat_BB_ShrubLeaves", base_green=(0.12, 0.30, 0.09), tip_tint=(0.26, 0.44, 0.14), size=128)
    mat_agave = pbr.make_stucco_mat("Mat_BB_AgaveSucculent", base_rgb=(0.18, 0.36, 0.14), rough=0.52, size=64)
    mat_palm = pbr.make_palm_frond_mat("Mat_BB_PalmFronds", size=384)

    # 1. Dual-Lane Estate Approach Road + Manicured Golf Fairway Verges (28m x 16m)
    pbr.add_box("ApproachRoad_Asphalt", (0.0, 0.0, -0.10), (15.6, 16.0, 0.20), mat=mat_asphalt, col=col_road, uv_scale=0.35)
    pbr.add_box("FairwayVerge_West", (-11.2, 0.0, -0.09), (6.8, 16.0, 0.22), mat=mat_grass, col=col_land, uv_scale=0.22)
    pbr.add_box("FairwayVerge_East", (11.2, 0.0, -0.09), (6.8, 16.0, 0.22), mat=mat_grass, col=col_land, uv_scale=0.22)
    pbr.add_box("MedianIsland_Kerb", (0.0, 0.0, 0.09), (3.4, 11.2, 0.18), mat=mat_kerb, col=col_road, bevel=0.03)
    pbr.add_box("RoadKerb_West", (-7.9, 0.0, 0.09), (0.36, 16.0, 0.18), mat=mat_kerb, col=col_road, bevel=0.02)
    pbr.add_box("RoadKerb_East", (7.9, 0.0, 0.09), (0.36, 16.0, 0.18), mat=mat_kerb, col=col_road, bevel=0.02)
    for lx in (-5.1, 5.1):
        pbr.add_box(f"StopLine_{lx:.1f}", (lx, -3.4, 0.012), (3.6, 0.28, 0.012), mat=mat_boom_white, col=col_road)
        pbr.add_box(f"ApproachBar_{lx:.1f}", (lx, -6.2, 0.012), (0.18, 2.2, 0.010), mat=mat_boom_white, col=col_road)

    # 2. Central Borrowdale Brooke Travertine & Cream Security Guardhouse Pavilion
    pbr.add_box("Guardhouse_TravertineBase", (0.0, 0.0, 0.65), (2.94, 5.64, 1.15), mat=mat_travertine, col=col_gate, bevel=0.03, uv_scale=0.55)
    pbr.add_box("Guardhouse_GraniteSill", (0.0, 0.0, 1.24), (3.08, 5.78, 0.10), mat=mat_granite, col=col_gate, bevel=0.02)
    for px in (-1.32, 1.32):
        for py in (-2.62, 2.62):
            pbr.add_box(f"GuardPier_{px:.1f}_{py:.1f}", (px, py, 1.90), (0.32, 0.32, 2.50), mat=mat_stucco, col=col_gate, bevel=0.02)
    # Dark bronze mullioned clear wrap-around security glass revealing guard console & CCTV screen
    pbr.add_mullioned_window("GuardWin_East", (1.36, 0.0, 2.02), 4.85, 1.48, mat_bronze, mat_glass, col=col_gate, rot_z=math.pi * 0.5, cols=4, rows=1)
    pbr.add_mullioned_window("GuardWin_West", (-1.36, 0.0, 2.02), 4.85, 1.48, mat_bronze, mat_glass, col=col_gate, rot_z=-math.pi * 0.5, cols=4, rows=1)
    pbr.add_mullioned_window("GuardWin_South", (0.0, -2.68, 2.02), 2.32, 1.48, mat_bronze, mat_glass, col=col_gate, cols=2, rows=1)
    pbr.add_mullioned_window("GuardWin_North", (0.0, 2.68, 2.02), 2.32, 1.48, mat_bronze, mat_glass, col=col_gate, cols=2, rows=1)
    pbr.add_box("GuardDesk_Counter", (0.0, -1.2, 0.92), (2.1, 0.85, 0.08), mat=mat_granite, col=col_gate)
    pbr.add_box("GuardMonitor_Screen", (0.0, -1.35, 1.32), (1.25, 0.06, 0.68), mat=mat_monitor, col=col_gate, planar_uv_axis="Y")
    pbr.add_box("GuardInterior_Lamp", (0.0, 0.0, 3.04), (1.4, 0.25, 0.05), mat=mat_lamp, col=col_gate)

    # Overhead wide-span canopy with Travertine Arch Pilasters & Low-Pitched Hipped Weathered Pantile Roof!
    pbr.add_box("Guardhouse_FasciaBeam", (0.0, 0.0, 3.25), (3.4, 6.2, 0.36), mat=mat_stucco, col=col_gate, bevel=0.03)
    pbr.add_box("GateCanopy_SpanBeam", (0.0, 0.0, 4.35), (18.4, 4.8, 0.42), mat=mat_stucco, col=col_gate, bevel=0.04)
    pbr.add_box("GateCanopy_CorniceMolding", (0.0, 0.0, 4.58), (18.8, 5.15, 0.16), mat=mat_white_fascia, col=col_gate, bevel=0.03)
    pbr.add_hipped_roof(
        "GateCanopy_HippedRoof", (0.0, 0.0, 4.68), 18.4, 5.1, 2.15,
        mat=mat_tile, col=col_gate, overhang=0.62, uv_scale=0.58,
        fascia_mat=mat_white_fascia, ridge_mat=mat_tile,
    )
    for bay_x in (-5.1, 5.1):
        for bay_y in (-2.15, 2.15):
            _add_stone_arch_spandrel(
                f"GateArch_{bay_x:.1f}_{bay_y:.1f}", (bay_x, bay_y, 3.35),
                span_w=6.3, arch_h=0.84, depth=0.38, mat=mat_travertine, col=col_gate,
            )
            pbr.add_box(f"GateKeystone_{bay_x:.1f}_{bay_y:.1f}", (bay_x, bay_y - (0.06 if bay_y < 0 else -0.06), 4.02), (0.38, 0.46, 0.44), mat=mat_sandstone, col=col_gate, bevel=0.025)

    for lx in (-5.1, 0.0, 5.1):
        pbr.add_box(f"CanopyLamp_{lx:.1f}", (lx, 0.0, 4.13), (1.35, 0.24, 0.04), mat=mat_lamp, col=col_gate)
    # Canopy-mounted security CCTV cameras overlooking both inbound & outbound lanes!
    for cam_x, tag in ((-5.1, "OutLane"), (5.1, "InLane")):
        pbr.add_box(f"CanopyCCTV_Mount_{tag}", (cam_x, -2.42, 4.12), (0.09, 0.24, 0.09), mat=mat_iron, col=col_sec)
        pbr.add_box(f"CanopyCCTV_Cam_{tag}", (cam_x, -2.58, 4.02), (0.14, 0.30, 0.12), mat=mat_boom_white, col=col_sec, bevel=0.015, rot_euler=(-0.42, 0.0, 0.0))
        pbr.add_cylinder(f"CanopyCCTV_Lens_{tag}", (cam_x, -2.74, 3.95), 0.038, 0.038, 0.05, segments=10, mat=mat_iron, col=col_sec, rot_euler=(math.pi * 0.5 - 0.42, 0.0, 0.0))

    # 3. Travertine Stone Piers & Monumental BORROWDALE BROOKE Entry Pylons with 3D Signage & Uplights
    for side_x, tag in ((-8.6, "West"), (8.6, "East")):
        pbr.add_box(f"CanopyColPlinth_{tag}", (side_x, 0.0, 0.48), (1.42, 1.42, 0.96), mat=mat_granite, col=col_gate, bevel=0.03)
        pbr.add_box(f"CanopyColumn_{tag}", (side_x, 0.0, 2.52), (1.18, 1.18, 3.30), mat=mat_travertine, col=col_gate, bevel=0.035, uv_scale=0.55)
        for py in (-0.62, 0.62):
            pbr.add_box(f"CanopyPilaster_{tag}_{py:.1f}", (side_x, py, 2.52), (0.56, 0.14, 3.15), mat=mat_stucco, col=col_gate, bevel=0.02)
        pbr.add_box(f"CanopyColCap_{tag}", (side_x, 0.0, 4.24), (1.46, 1.46, 0.24), mat=mat_white_fascia, col=col_gate, bevel=0.03)
        pbr.add_cylinder(f"CanopyDownspout_{tag}", (side_x + (0.64 if side_x > 0 else -0.64), -2.25, 2.30), 0.048, 0.048, 4.65, segments=8, mat=mat_white_fascia, col=col_gate)

        # Forward Monumental Travertine & Granite Stone Monument Sign at Y = -4.8
        px = side_x * 1.18
        pbr.add_box(f"EntryPylon_Base_{tag}", (px, -4.8, 0.38), (3.95, 1.05, 0.76), mat=mat_granite, col=col_gate, bevel=0.035)
        pbr.add_box(f"EntryPylon_Wall_{tag}", (px, -4.8, 1.62), (3.65, 0.82, 1.80), mat=mat_travertine, col=col_gate, bevel=0.035, uv_scale=0.55)
        pbr.add_box(f"EntryPylon_Cap_{tag}", (px, -4.8, 2.60), (3.92, 0.98, 0.20), mat=mat_sandstone, col=col_gate, bevel=0.03)
        pbr.add_3d_signboard(
            f"EntryPylon_Sign_{tag}", (px, -5.24, 1.64), width=3.15, height=1.18,
            line1="BORROWDALE BROOKE", line2="GOLF ESTATE • PRIVATE",
            board_mat=mat_board_green, frame_mat=mat_brass, letter_mat=mat_gold,
            col=col_gate, rot_z=0.0, depth=0.08,
        )
        for ux in (-1.05, 1.05):
            pbr.add_cylinder(f"PylonUplightBody_{tag}_{ux:.1f}", (px + ux, -5.58, 0.12), 0.085, 0.075, 0.22, segments=10, mat=mat_iron, col=col_gate, rot_euler=(-0.32, 0, 0))
            pbr.add_cylinder(f"PylonUplightLens_{tag}_{ux:.1f}", (px + ux, -5.54, 0.22), 0.068, 0.068, 0.03, segments=10, mat=mat_uplight, col=col_gate, rot_euler=(-0.32, 0, 0))
        # Sculptural Agaves & ornamental shrubs framing each stone monument sign (loc09_brooke_sbm_0.jpg)
        pbr.build_agave_plant(f"PylonAgaveL_{tag}", (px - 2.15, -5.1, 0.02), mat_agave, col=col_land, scale=0.95, seed=810 + (1 if side_x > 0 else 0))
        pbr.build_ornamental_shrub(f"PylonShrubR_{tag}", (px + 2.15, -5.0, 0.0), mat_shrub_leaf, col=col_land, radius=0.68, height=0.72, seed=812 + (1 if side_x > 0 else 0))

    # Central Gatehouse Overhead Canopy 3D Gold Signboard
    pbr.add_3d_signboard(
        "GateOverhead_Sign", (0.0, -2.46, 4.35), width=6.4, height=0.92,
        line1="BORROWDALE BROOKE", line2="GOLF ESTATE • PRIVATE",
        board_mat=mat_board_green, frame_mat=mat_brass, letter_mat=mat_gold,
        col=col_gate, rot_z=0.0, depth=0.12,
    )

    # 4. Dual Security Boom Housings + Hinged Boom Arms + RFID Biometric Pedestals (EXACT pivot contract!)
    boom_configs = [
        ("BoomHousing_Inbound", "BoomArm_Inbound", 2.05, 1.0, 5.2),
        ("BoomHousing_Outbound", "BoomArm_Outbound", -2.05, -1.0, 5.2),
    ]
    for h_name, arm_name, hx, dir_x, arm_len in boom_configs:
        pbr.add_box(h_name, (hx, -0.6, 0.62), (0.46, 0.42, 1.18), mat=mat_granite, col=col_sec, bevel=0.025)
        pbr.add_box(f"{h_name}_TopBeacon", (hx, -0.6, 1.25), (0.34, 0.30, 0.10), mat=mat_beacon_green, col=col_sec)
        _add_striped_boom_arm(arm_name, (hx + dir_x * 0.24, -0.6, 1.02), arm_len, dir_x, mat_boom_red, mat_boom_white, col_sec)
        kx = hx + dir_x * 0.35
        pbr.add_box(f"BiometricKiosk_{arm_name}", (kx, -2.6, 0.64), (0.34, 0.28, 1.28), mat=mat_granite, col=col_sec, bevel=0.02)
        pbr.add_box(f"BiometricScreen_{arm_name}", (kx + dir_x * 0.18, -2.6, 1.06), (0.04, 0.22, 0.28), mat=mat_beacon_green, col=col_sec)
        # Gooseneck stainless-steel visitor intercom & call pedestal on median edge (clear of vehicle lanes!)
        ix = hx - dir_x * 0.68
        pbr.add_cylinder(f"IntercomPost_{arm_name}", (ix, -4.15, 0.58), 0.048, 0.042, 1.16, segments=10, mat=mat_steel, col=col_sec)
        pbr.add_box(f"IntercomHead_{arm_name}", (ix + dir_x * 0.08, -4.15, 1.18), (0.16, 0.22, 0.28), mat=mat_granite, col=col_sec, bevel=0.015)
        pbr.add_box(f"IntercomPlate_{arm_name}", (ix + dir_x * 0.17, -4.15, 1.18), (0.025, 0.16, 0.20), mat=mat_steel, col=col_sec)
        pbr.add_cylinder(f"IntercomButton_{arm_name}", (ix + dir_x * 0.185, -4.15, 1.12), 0.022, 0.022, 0.02, segments=10, mat=mat_beacon_green, col=col_sec, rot_euler=(0.0, math.pi * 0.5, 0.0))

    # 5. Perimeter Estate Walls, Palisade Fence, Electric Fence & CCTV Masts
    for side_x, tag in ((-11.6, "West"), (11.6, "East")):
        pbr.add_box(f"PerimeterWall_{tag}", (side_x, 0.0, 0.65), (5.2, 0.44, 1.30), mat=mat_travertine, col=col_sec, bevel=0.02, uv_scale=0.55)
        pbr.add_box(f"PerimeterCoping_{tag}", (side_x, 0.0, 1.35), (5.32, 0.56, 0.12), mat=mat_sandstone, col=col_sec, bevel=0.02)
        pbr.add_box(f"PalisadeRailTop_{tag}", (side_x, 0.0, 2.38), (5.1, 0.07, 0.06), mat=mat_iron, col=col_sec)
        pbr.add_box(f"PalisadeRailBot_{tag}", (side_x, 0.0, 1.54), (5.1, 0.07, 0.06), mat=mat_iron, col=col_sec)
        for p in range(14):
            px_b = side_x - 2.35 + p * 0.36
            pbr.add_box(f"PalisadeBar_{tag}_{p}", (px_b, 0.0, 1.98), (0.04, 0.04, 1.15), mat=mat_iron, col=col_sec)
        for bx in (side_x - 2.3, side_x, side_x + 2.3):
            pbr.add_box(f"ElecBracket_{tag}_{bx:.1f}", (bx, 0.0, 2.82), (0.05, 0.05, 0.72), mat=mat_steel, col=col_sec)
        for wz in (2.64, 2.82, 3.00, 3.16):
            pbr.add_box(f"ElecWire_{tag}_{wz:.2f}", (side_x, 0.0, wz), (5.2, 0.015, 0.015), mat=mat_steel, col=col_sec)
        for hx_off in (-1.6, 0.0, 1.6):
            pbr.build_ornamental_shrub(
                f"WallHedge_{tag}_{hx_off:.1f}", (side_x + hx_off, -0.58, 0.0),
                mat_shrub_leaf, col=col_land, radius=0.72, height=0.82, seed=830 + int(abs(side_x + hx_off) * 10),
            )

    for cx, cy, tag in ((-8.2, -3.2, "West"), (8.2, -3.2, "East")):
        pbr.add_cylinder(f"CCTVMast_{tag}", (cx, cy, 2.65), 0.105, 0.072, 5.3, segments=10, mat=mat_steel, col=col_sec)
        pbr.add_box(f"CCTVArm_{tag}", (cx - (0.35 if cx > 0 else -0.35), cy, 5.05), (0.75, 0.07, 0.07), mat=mat_iron, col=col_sec)
        cam_x = cx - (0.68 if cx > 0 else -0.68)
        pbr.add_box(f"CCTVCamera_{tag}", (cam_x, cy - 0.12, 4.98), (0.18, 0.38, 0.15), mat=mat_boom_white, col=col_sec, bevel=0.02, rot_euler=(-0.38, 0.0, 0.0))
        pbr.add_cylinder(f"CCTVLens_{tag}", (cam_x, cy - 0.32, 4.90), 0.045, 0.045, 0.06, segments=10, mat=mat_iron, col=col_sec, rot_euler=(math.pi * 0.5 - 0.38, 0, 0))

    # 6. Tall Slender Silvery-Ringed Queen Palms, Sculptural Agaves & Highveld Msasa Trees
    pbr.build_royal_palm("BrookePalm_SW", (-12.2, -6.2, 0.0), mat_palm_bark, mat_palm, col=col_land, height=7.4, seed=501, crownshaft_mat=mat_crownshaft)
    pbr.build_royal_palm("BrookePalm_SE", (12.2, -6.2, 0.0), mat_palm_bark, mat_palm, col=col_land, height=7.8, seed=502, crownshaft_mat=mat_crownshaft)
    pbr.build_agave_plant("BrookeAgave_SW", (-9.4, -7.2, 0.02), mat_agave, col=col_land, scale=1.05, seed=511)
    pbr.build_agave_plant("BrookeAgave_SE", (9.4, -7.2, 0.02), mat_agave, col=col_land, scale=1.05, seed=512)
    pbr.build_organic_tree("BrookeMsasa_NW", (-12.2, 4.8, 0.0), mat_msasa_bark, mat_leaf, col=col_land, height=6.0, canopy_radius=2.8, seed=503)
    pbr.build_organic_tree("BrookeMsasa_NE", (12.2, 4.8, 0.0), mat_msasa_bark, mat_leaf, col=col_land, height=5.7, canopy_radius=2.6, seed=504)

    return pbr.export_and_audit_glb(out_path, max_mb=2.38)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "borrowdale_brooke_gatehouse.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_gatehouse(out_file)
