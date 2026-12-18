"""
LOC-09 (ZoneRoot_Borrowdale) — Borrowdale Brooke Gated Golf-Estate Gatehouse PBR Builder
Exports: assets/models/borrowdale_loc09/borrowdale_brooke_gatehouse.glb (<= 2.5 MB)

Features:
- Dressed sandstone & dark slate estate entry pylons with printed BORROWDALE BROOKE /
  GOLF ESTATE emblem plaques
- Central pitched terracotta-tiled guardhouse pavilion with wrap-around security glazing,
  guard desk & CCTV monitor bank
- Dual automated barrier housings with cleanly hinged BoomArm_Inbound & BoomArm_Outbound
- Biometric/keycard access kiosks, CCTV security poles, perimeter palisade & electric fence
- Manicured golf-fairway verges (repo grass_highveld), Royal Palms & Msasa leaf-card trees
- ZERO static cars (empty vehicle anchor markers placed in Godot for VEH-06 / VEH-07)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import bpy
from mathutils import Euler, Vector
import common_borrowdale_pbr as pbr


def _add_striped_boom_arm(name: str, hinge_pos, length: float, direction_x: float,
                          mat_red, mat_white, col) -> bpy.types.Object:
    """Build a single hinged boom arm mesh whose local origin is at the pivot hinge."""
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
        bmesh.ops.scale(bm, vec=(seg_len * 0.995, 0.06, 0.11), verts=ret["verts"])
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


def build_gatehouse(out_path: str) -> dict:
    pbr.reset_scene()
    col_road = pbr.ensure_collection("EstateApproachRoad")
    col_gate = pbr.ensure_collection("GatehouseArchitecture")
    col_sec = pbr.ensure_collection("SecurityInfrastructure")
    col_land = pbr.ensure_collection("GolfEstateLandscaping")

    # Materials
    mat_asphalt = pbr.make_pbr_mat_from_repo(
        "Mat_BB_Asphalt", "asphalt_harare", max_dim=512, brightness=0.88, normal_strength=0.7,
    )
    mat_sandstone = pbr.make_pbr_mat_from_repo(
        "Mat_BB_Sandstone", "facades/sandstone", max_dim=512, normal_strength=0.8,
    )
    mat_kerb = pbr.make_pbr_mat_from_repo(
        "Mat_BB_Kerb", "kerb_stone", max_dim=384, normal_strength=0.75,
    )
    mat_grass = pbr.make_pbr_mat_from_repo(
        "Mat_BB_FairwayGrass", "grass_highveld", max_dim=512,
        tint_rgb=(0.82, 1.02, 0.78), brightness=0.90, normal_strength=0.65,
    )
    mat_slate = pbr.make_stone_granite_mat("Mat_BB_DarkSlate", base_rgb=(0.15, 0.16, 0.18), vein_rgb=(0.28, 0.30, 0.32), rough=0.58)
    mat_stucco = pbr.make_stucco_mat("Mat_BB_EstateCream", base_rgb=(0.91, 0.88, 0.80), rough=0.72)
    mat_tile = pbr.make_terracotta_tile_mat("Mat_BB_RoofTile", size=384)
    mat_iron = pbr.make_metal_mat("Mat_BB_PalisadeIron", base_rgb=(0.09, 0.10, 0.11), metallic=0.85, rough=0.35)
    mat_steel = pbr.make_metal_mat("Mat_BB_Stainless", base_rgb=(0.72, 0.74, 0.76), metallic=0.92, rough=0.22)
    mat_brass = pbr.make_metal_mat("Mat_BB_BrassCrest", base_rgb=(0.80, 0.65, 0.28), metallic=0.90, rough=0.24)
    mat_glass = pbr.make_glass_mat("Mat_BB_SecurityGlass", tint=(0.14, 0.22, 0.25), alpha=0.26, rough=0.05)
    mat_boom_red = pbr.make_stucco_mat("Mat_BB_BoomRed", base_rgb=(0.78, 0.12, 0.10), rough=0.34, size=64)
    mat_boom_white = pbr.make_stucco_mat("Mat_BB_BoomWhite", base_rgb=(0.94, 0.94, 0.92), rough=0.34, size=64)
    mat_beacon_green = pbr.make_emissive_mat("Mat_BB_AccessGreen", color=(0.18, 0.95, 0.42), strength=3.4)
    mat_lamp = pbr.make_emissive_mat("Mat_BB_GuardLamp", color=(1.0, 0.88, 0.64), strength=3.0)
    mat_monitor = pbr.make_tactical_screen_mat(
        "Mat_BB_GuardCCTV", "BROOKE GATE CCTV", "LANE 1/2 BIOMETRIC OK",
        accent_rgb=(0.22, 0.86, 0.56), width=384, height=216,
    )
    mat_sign_pylon = pbr.make_sign_mat(
        "Mat_Sign_BorrowdaleBrooke", "BORROWDALE BROOKE", "GOLF ESTATE - PRIVATE",
        bg_rgb=(0.08, 0.17, 0.12), border_rgb=(0.84, 0.70, 0.34), text_rgb=(0.96, 0.92, 0.78),
        emissive=0.22,
    )
    mat_sign_sec = pbr.make_sign_mat(
        "Mat_Sign_SecurityCheck", "RESIDENT / VISITOR", "BIOMETRIC CLEARANCE",
        bg_rgb=(0.12, 0.13, 0.15), border_rgb=(0.86, 0.62, 0.20), text_rgb=(0.96, 0.94, 0.88),
        width=384, height=128, emissive=0.20,
    )
    mat_bark = pbr.make_wood_mat("Mat_BB_Bark", base_rgb=(0.27, 0.21, 0.16), rough=0.86, planks=10, size=128)
    mat_leaf = pbr.make_leaf_card_mat("Mat_BB_MsasaLeaves", base_green=(0.15, 0.34, 0.13), tip_tint=(0.35, 0.48, 0.18))
    mat_palm = pbr.make_palm_frond_mat("Mat_BB_PalmFronds")

    # 1. Dual-Lane Estate Approach Road + Manicured Golf Fairway Verges (28m x 16m)
    pbr.add_box("ApproachRoad_Asphalt", (0.0, 0.0, -0.10), (15.6, 16.0, 0.20), mat=mat_asphalt, col=col_road, uv_scale=0.35)
    # Golf-estate fairway grass aprons flanking the road
    pbr.add_box("FairwayVerge_West", (-11.2, 0.0, -0.09), (6.8, 16.0, 0.22), mat=mat_grass, col=col_land, uv_scale=0.3)
    pbr.add_box("FairwayVerge_East", (11.2, 0.0, -0.09), (6.8, 16.0, 0.22), mat=mat_grass, col=col_land, uv_scale=0.3)
    # Dressed kerb islands (central guardhouse median + road edges)
    pbr.add_box("MedianIsland_Kerb", (0.0, 0.0, 0.09), (3.4, 11.2, 0.18), mat=mat_kerb, col=col_road, bevel=0.03)
    pbr.add_box("RoadKerb_West", (-7.9, 0.0, 0.09), (0.36, 16.0, 0.18), mat=mat_kerb, col=col_road, bevel=0.02)
    pbr.add_box("RoadKerb_East", (7.9, 0.0, 0.09), (0.36, 16.0, 0.18), mat=mat_kerb, col=col_road, bevel=0.02)
    # Crisp painted lane markings (stop lines & directional arrows)
    for lx in (-5.1, 5.1):
        pbr.add_box(f"StopLine_{lx:.1f}", (lx, -3.4, 0.012), (3.6, 0.28, 0.012), mat=mat_boom_white, col=col_road)

    # 2. Central Cape-Style Security Guardhouse Pavilion (on median island, X: -1.5..+1.5, Y: -3.2..+3.2)
    pbr.add_box("Guardhouse_StoneBase", (0.0, 0.0, 0.65), (2.9, 5.6, 1.15), mat=mat_sandstone, col=col_gate, bevel=0.03)
    # Corner masonry piers supporting roof & wrap-around security glazing
    for px in (-1.32, 1.32):
        for py in (-2.62, 2.62):
            pbr.add_box(f"GuardPier_{px:.1f}_{py:.1f}", (px, py, 1.90), (0.30, 0.30, 2.50), mat=mat_stucco, col=col_gate, bevel=0.02)
    # Wrap-around tinted security windows on all 4 sides
    pbr.add_mullioned_window("GuardWin_East", (1.36, 0.0, 2.02), 4.85, 1.48, mat_iron, mat_glass, col=col_gate, rot_z=math.pi * 0.5, cols=4, rows=1)
    pbr.add_mullioned_window("GuardWin_West", (-1.36, 0.0, 2.02), 4.85, 1.48, mat_iron, mat_glass, col=col_gate, rot_z=-math.pi * 0.5, cols=4, rows=1)
    pbr.add_mullioned_window("GuardWin_South", (0.0, -2.68, 2.02), 2.32, 1.48, mat_iron, mat_glass, col=col_gate, cols=2, rows=1)
    pbr.add_mullioned_window("GuardWin_North", (0.0, 2.68, 2.02), 2.32, 1.48, mat_iron, mat_glass, col=col_gate, cols=2, rows=1)
    # Guardhouse interior desk + glowing CCTV screen
    pbr.add_box("GuardDesk_Counter", (0.0, -1.2, 0.92), (2.1, 0.85, 0.08), mat=mat_slate, col=col_gate)
    pbr.add_box("GuardMonitor_Screen", (0.0, -1.35, 1.32), (1.15, 0.06, 0.64), mat=mat_monitor, col=col_gate, planar_uv_axis="Y")
    # Overhead wide-span canopy & pitched terracotta roof covering guardhouse + both lanes!
    pbr.add_box("Guardhouse_FasciaBeam", (0.0, 0.0, 3.25), (3.4, 6.2, 0.36), mat=mat_stucco, col=col_gate, bevel=0.03)
    pbr.add_box("GateCanopy_SpanBeam", (0.0, 0.0, 4.35), (17.2, 4.6, 0.38), mat=mat_stucco, col=col_gate, bevel=0.04)
    pbr.add_prism_roof("GateCanopy_TileRoof", (0.0, 0.0, 4.54), 17.6, 4.9, 2.15, mat=mat_tile, col=col_gate, ridge_along="X", overhang=0.45)
    pbr.add_box("GateCanopy_RidgeCap", (0.0, 0.0, 6.68), (18.0, 0.24, 0.22), mat=mat_tile, col=col_gate, bevel=0.04)
    # Canopy recessed downlight bars
    for lx in (-5.0, 0.0, 5.0):
        pbr.add_box(f"CanopyLamp_{lx:.1f}", (lx, 0.0, 4.14), (1.2, 0.22, 0.04), mat=mat_lamp, col=col_gate)

    # 3. Monumental Dressed-Stone Entry Pylons & BORROWDALE BROOKE Signage
    for side_x, tag in ((-8.6, "West"), (8.6, "East")):
        pbr.add_box(f"CanopyColumn_{tag}", (side_x, 0.0, 2.25), (1.15, 1.15, 4.50), mat=mat_sandstone, col=col_gate, bevel=0.04)
        pbr.add_box(f"CanopyColCap_{tag}", (side_x, 0.0, 4.30), (1.35, 1.35, 0.22), mat=mat_slate, col=col_gate, bevel=0.03)
        # Forward monumental stone signage pylon at Y = -4.8
        px = side_x * 1.18
        pbr.add_box(f"EntryPylon_Base_{tag}", (px, -4.8, 0.35), (3.6, 0.95, 0.70), mat=mat_slate, col=col_gate, bevel=0.03)
        pbr.add_box(f"EntryPylon_Wall_{tag}", (px, -4.8, 1.55), (3.3, 0.74, 1.75), mat=mat_sandstone, col=col_gate, bevel=0.03)
        pbr.add_box(f"EntryPylon_Cap_{tag}", (px, -4.8, 2.50), (3.55, 0.90, 0.18), mat=mat_slate, col=col_gate, bevel=0.03)
        pbr.add_box(f"EntryPylon_Crest_{tag}", (px, -5.22, 1.62), (2.75, 0.06, 1.05), mat=mat_sign_pylon, col=col_gate, planar_uv_axis="Y")
        pbr.add_box(f"EntryPylon_BrassTrim_{tag}", (px, -5.18, 1.62), (2.86, 0.05, 1.16), mat=mat_brass, col=col_gate, bevel=0.02)

    # Central Gatehouse Overhead Signboard
    pbr.add_box("GateOverheadSign_Back", (0.0, -2.35, 4.35), (5.8, 0.14, 1.10), mat=mat_slate, col=col_gate, bevel=0.02)
    pbr.add_box("GateOverheadSign_Face", (0.0, -2.44, 4.35), (5.55, 0.04, 0.94), mat=mat_sign_pylon, col=col_gate, planar_uv_axis="Y")

    # 4. Dual Security Boom Housings + Hinged Boom Arms + Biometric Pedestals
    # Inbound lane = East side (+X: +1.7..+7.6), Outbound lane = West side (-X: -7.6..-1.7)
    boom_configs = [
        ("BoomHousing_Inbound", "BoomArm_Inbound", 2.05, 1.0, 5.2),
        ("BoomHousing_Outbound", "BoomArm_Outbound", -2.05, -1.0, 5.2),
    ]
    for h_name, arm_name, hx, dir_x, arm_len in boom_configs:
        pbr.add_box(h_name, (hx, -0.6, 0.62), (0.46, 0.42, 1.18), mat=mat_slate, col=col_sec, bevel=0.02)
        pbr.add_box(f"{h_name}_TopBeacon", (hx, -0.6, 1.25), (0.34, 0.30, 0.10), mat=mat_beacon_green, col=col_sec)
        # Hinged arm placed cleanly at (hx + dir_x*0.24, -0.6, 1.02)
        _add_striped_boom_arm(arm_name, (hx + dir_x * 0.24, -0.6, 1.02), arm_len, dir_x, mat_boom_red, mat_boom_white, col_sec)
        # Biometric / Keycard scanner pedestal ahead of the boom
        kx = hx + dir_x * 0.35
        pbr.add_box(f"BiometricKiosk_{arm_name}", (kx, -2.6, 0.64), (0.34, 0.28, 1.28), mat=mat_slate, col=col_sec, bevel=0.02)
        pbr.add_box(f"BiometricScreen_{arm_name}", (kx + dir_x * 0.18, -2.6, 1.06), (0.04, 0.22, 0.28), mat=mat_beacon_green, col=col_sec)
        pbr.add_box(f"ClearanceSign_{arm_name}", (kx, -2.78, 0.68), (0.28, 0.04, 0.34), mat=mat_sign_sec, col=col_sec, planar_uv_axis="Y")

    # 5. Perimeter Estate Walls, Wrought-Iron Palisade Fence, Electric Fence & CCTV Masts
    for side_x, tag in ((-11.6, "West"), (11.6, "East")):
        # Sandstone base wall + coping
        pbr.add_box(f"PerimeterWall_{tag}", (side_x, 0.0, 0.65), (5.2, 0.42, 1.30), mat=mat_sandstone, col=col_sec, bevel=0.02)
        pbr.add_box(f"PerimeterCoping_{tag}", (side_x, 0.0, 1.34), (5.3, 0.52, 0.10), mat=mat_slate, col=col_sec, bevel=0.02)
        # Wrought-iron palisade rails & spikes
        pbr.add_box(f"PalisadeRailTop_{tag}", (side_x, 0.0, 2.38), (5.1, 0.07, 0.06), mat=mat_iron, col=col_sec)
        pbr.add_box(f"PalisadeRailBot_{tag}", (side_x, 0.0, 1.54), (5.1, 0.07, 0.06), mat=mat_iron, col=col_sec)
        for p in range(14):
            px = side_x - 2.35 + p * 0.36
            pbr.add_box(f"PalisadeBar_{tag}_{p}", (px, 0.0, 1.98), (0.04, 0.04, 1.15), mat=mat_iron, col=col_sec)
        # Electric fence multi-strand brackets & energized wire strands above palisade
        for bx in (side_x - 2.3, side_x, side_x + 2.3):
            pbr.add_box(f"ElecBracket_{tag}_{bx:.1f}", (bx, 0.0, 2.82), (0.05, 0.05, 0.72), mat=mat_steel, col=col_sec)
        for wz in (2.64, 2.82, 3.00, 3.16):
            pbr.add_box(f"ElecWire_{tag}_{wz:.2f}", (side_x, 0.0, wz), (5.2, 0.015, 0.015), mat=mat_steel, col=col_sec)

    # Dual CCTV Surveillance Masts flanking the approach
    for cx, cy, tag in ((-8.2, -3.2, "West"), (8.2, -3.2, "East")):
        pbr.add_cylinder(f"CCTVMast_{tag}", (cx, cy, 2.65), 0.11, 0.075, 5.3, segments=10, mat=mat_steel, col=col_sec)
        pbr.add_box(f"CCTVArm_{tag}", (cx - (0.35 if cx > 0 else -0.35), cy, 5.05), (0.75, 0.07, 0.07), mat=mat_iron, col=col_sec)
        cam_x = cx - (0.68 if cx > 0 else -0.68)
        pbr.add_box(f"CCTVCamera_{tag}", (cam_x, cy - 0.12, 4.98), (0.18, 0.38, 0.15), mat=mat_boom_white, col=col_sec, bevel=0.02, rot_euler=(-0.38, 0.0, 0.0))
        pbr.add_cylinder(f"CCTVLens_{tag}", (cam_x, cy - 0.32, 4.90), 0.045, 0.045, 0.06, segments=10, mat=mat_iron, col=col_sec, rot_euler=(math.pi * 0.5 - 0.38, 0, 0))

    # 6. Manicured Borrowdale Brooke Palms & Msasa Trees (ZERO sphere/cone trees!)
    pbr.build_royal_palm("BrookePalm_SW", (-11.8, -6.2, 0.0), mat_bark, mat_palm, col=col_land, height=6.6, seed=501)
    pbr.build_royal_palm("BrookePalm_SE", (11.8, -6.2, 0.0), mat_bark, mat_palm, col=col_land, height=6.9, seed=502)
    pbr.build_organic_tree("BrookeMsasa_NW", (-12.2, 4.8, 0.0), mat_bark, mat_leaf, col=col_land, height=5.8, canopy_radius=2.8, seed=503)
    pbr.build_organic_tree("BrookeMsasa_NE", (12.2, 4.8, 0.0), mat_bark, mat_leaf, col=col_land, height=5.4, canopy_radius=2.6, seed=504)

    return pbr.export_and_audit_glb(out_path, max_mb=2.5)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "borrowdale_brooke_gatehouse.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_gatehouse(out_file)
