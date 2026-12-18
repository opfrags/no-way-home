"""
LOC-09 (ZoneRoot_Borrowdale) — Walkable Upscale Borrowdale Wine Bar & Terrace PBR Builder
Exports: assets/models/borrowdale_loc09/borrowdale_wine_bar_interior.glb (<= 2.5 MB)

Layout (Blender coords -> Godot coords: X->X, Y->-Z, Z->Y):
- Walkable interior room: X in [-7.0, +7.0] (14m wide), Y in [-5.0, +5.0] (10m deep), Z in [0, 4.0]
- Wide open south entrance archway at Y = -5.0 (Godot Z = +5.0): 3.4m wide x 2.9m high
- Rear service corridor exit at Y = +5.0, X = +4.4 (Godot Z = -5.0): 1.6m wide x 2.5m high
- Outdoor courtyard terrace on south side: X in [-7.0, +7.0], Y in [-10.5, -5.0]
- Supports solo + 2-player co-op seamless walk-in / walk-out (M06, M17, M23)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bpy
import common_borrowdale_pbr as pbr


def build_wine_bar(out_path: str) -> dict:
    pbr.reset_scene()
    col_shell = pbr.ensure_collection("WineBarShell")
    col_bar = pbr.ensure_collection("WineBarCounter")
    col_seating = pbr.ensure_collection("WineBarSeating")
    col_terrace = pbr.ensure_collection("WineBarTerrace")

    # Materials
    mat_brick = pbr.make_pbr_mat_from_repo(
        "Mat_WB_Brick", "facades/brick_terracotta", max_dim=512,
        tint_rgb=(0.90, 0.72, 0.64), brightness=0.88, normal_strength=0.85,
    )
    mat_terrace_stone = pbr.make_pbr_mat_from_repo(
        "Mat_WB_TerracePaver", "harare_sidewalk_slabs", prefix="plaza_", max_dim=512,
        tint_rgb=(0.95, 0.89, 0.80), brightness=0.92, normal_strength=0.75,
    )
    mat_plaster = pbr.make_stucco_mat("Mat_WB_WarmPlaster", base_rgb=(0.88, 0.82, 0.72), rough=0.72)
    mat_tile = pbr.make_terracotta_tile_mat("Mat_WB_RoofTile", size=384)
    mat_floor_wood = pbr.make_wood_mat("Mat_WB_HerringboneOak", base_rgb=(0.24, 0.14, 0.08), rough=0.30, planks=10)
    mat_walnut = pbr.make_wood_mat("Mat_WB_Walnut", base_rgb=(0.18, 0.10, 0.06), rough=0.28, planks=6)
    mat_granite = pbr.make_stone_granite_mat("Mat_WB_BlackGranite", base_rgb=(0.08, 0.08, 0.09), vein_rgb=(0.38, 0.34, 0.28), rough=0.16)
    mat_leather = pbr.make_leather_mat("Mat_WB_OxbloodLeather", base_rgb=(0.28, 0.05, 0.06), rough=0.38)
    mat_brass = pbr.make_metal_mat("Mat_WB_BrushedBrass", base_rgb=(0.80, 0.64, 0.28), metallic=0.92, rough=0.24)
    mat_iron = pbr.make_metal_mat("Mat_WB_DarkIron", base_rgb=(0.10, 0.10, 0.11), metallic=0.84, rough=0.36)
    mat_glass = pbr.make_glass_mat("Mat_WB_ClearGlass", tint=(0.18, 0.26, 0.30), alpha=0.20, rough=0.05)
    mat_bottle_red = pbr.make_metal_mat("Mat_WB_WineBottleGreen", base_rgb=(0.06, 0.18, 0.08), metallic=0.08, rough=0.10)
    mat_bottle_amber = pbr.make_metal_mat("Mat_WB_BottleAmber", base_rgb=(0.45, 0.22, 0.06), metallic=0.08, rough=0.12)
    mat_label_cream = pbr.make_stucco_mat("Mat_WB_BottleLabel", base_rgb=(0.94, 0.90, 0.80), rough=0.65, size=64)
    mat_pendant = pbr.make_emissive_mat("Mat_WB_WarmGlobe", color=(1.0, 0.82, 0.52), strength=4.2)
    mat_backlight = pbr.make_emissive_mat("Mat_WB_ShelfBacklight", color=(1.0, 0.74, 0.38), strength=3.0)
    mat_canvas = pbr.make_stucco_mat("Mat_WB_ParasolCanvas", base_rgb=(0.93, 0.89, 0.80), rough=0.84, size=128)
    mat_sign = pbr.make_sign_mat(
        "Mat_Sign_TheCellar", "THE CELLAR WINE BAR", "BORROWDALE VILLAGE TERRACE",
        bg_rgb=(0.16, 0.05, 0.06), border_rgb=(0.86, 0.70, 0.32), text_rgb=(0.98, 0.92, 0.76),
        emissive=0.35,
    )

    # 1. Walkable Floor & Outdoor Terrace Deck
    pbr.add_box("WineBar_InteriorFloor", (0.0, 0.0, -0.10), (14.2, 10.2, 0.20), mat=mat_floor_wood, col=col_shell, uv_scale=0.55)
    pbr.add_box("WineBar_TerraceFloor", (0.0, -7.8, -0.11), (14.4, 5.6, 0.20), mat=mat_terrace_stone, col=col_terrace, uv_scale=0.4)
    # Interior ceiling slab + exposed walnut acoustic ceiling beams
    pbr.add_box("WineBar_CeilingSlab", (0.0, 0.0, 4.08), (14.4, 10.4, 0.20), mat=mat_plaster, col=col_shell)
    for bx in (-5.0, -2.5, 0.0, 2.5, 5.0):
        pbr.add_box(f"CeilingBeam_{bx:.1f}", (bx, 0.0, 3.86), (0.24, 9.8, 0.26), mat=mat_walnut, col=col_shell, bevel=0.02)

    # Pitched Terracotta Cape-Dutch Roof & Front Gable
    pbr.add_prism_roof("WineBar_PitchedRoof", (0.0, 0.0, 4.18), 14.6, 10.6, 2.65, mat=mat_tile, col=col_shell, ridge_along="X", overhang=0.5)
    pbr.add_cape_dutch_gable(
        "WineBar_FrontGable", (0.0, -5.18, 4.05), width=6.8, height=2.95, thickness=0.38,
        mat=mat_plaster, trim_mat=mat_brick, col=col_shell,
    )

    # 2. Perimeter Walls with TRUE Walkable Open Doorways & Crystal-Clear Windows
    # South Front Wall (Y = -5.0): Wide 3.4m open central doorway (no blocking collider!) + flanking windows
    # Left & Right segments flanking the open doorway
    pbr.add_wall_with_opening(
        "Wall_South_Left", (-4.35, -5.0, 0.0), width=5.3, height=4.0, thickness=0.34,
        open_w=3.2, open_h=2.15, sill_h=0.95, open_offset_x=0.0, mat=mat_brick, col=col_shell,
    )
    pbr.add_wall_with_opening(
        "Wall_South_Right", (4.35, -5.0, 0.0), width=5.3, height=4.0, thickness=0.34,
        open_w=3.2, open_h=2.15, sill_h=0.95, open_offset_x=0.0, mat=mat_brick, col=col_shell,
    )
    # Header lintel over central 3.4m wide open entrance (X: -1.7..+1.7, Z: 2.9..4.0)
    pbr.add_box("Wall_South_DoorHeader", (0.0, -5.0, 3.45), (3.6, 0.36, 1.10), mat=mat_brick, col=col_shell)
    # Brass doorway frame jambs (kept cleanly outside the 3.4m walkable clearance)
    pbr.add_box("DoorJamb_Left", (-1.74, -5.0, 1.48), (0.14, 0.42, 2.96), mat=mat_walnut, col=col_shell, bevel=0.02)
    pbr.add_box("DoorJamb_Right", (1.74, -5.0, 1.48), (0.14, 0.42, 2.96), mat=mat_walnut, col=col_shell, bevel=0.02)
    pbr.add_box("DoorTransom", (0.0, -5.0, 2.94), (3.64, 0.42, 0.14), mat=mat_brass, col=col_shell, bevel=0.02)
    # Crystal-clear shopfront windows left & right of entrance
    pbr.add_mullioned_window("SouthWin_Left", (-4.35, -5.0, 2.02), 3.16, 2.12, mat_iron, mat_glass, col=col_shell, cols=3, rows=2)
    pbr.add_mullioned_window("SouthWin_Right", (4.35, -5.0, 2.02), 3.16, 2.12, mat_iron, mat_glass, col=col_shell, cols=3, rows=2)

    # Illuminated THE CELLAR WINE BAR sign above front entrance
    pbr.add_box("Sign_WineBar_Frame", (0.0, -5.22, 3.55), (5.0, 0.14, 0.92), mat=mat_brass, col=col_shell, bevel=0.02)
    pbr.add_box("Sign_WineBar_Face", (0.0, -5.30, 3.55), (4.82, 0.04, 0.78), mat=mat_sign, col=col_shell, planar_uv_axis="Y")

    # North Back Wall (Y = +5.0) with Rear Service Exit Doorway (X = +4.4, 1.6m wide x 2.5m high)
    pbr.add_wall_with_opening(
        "Wall_North_Back", (0.0, 5.0, 0.0), width=14.0, height=4.0, thickness=0.34,
        open_w=1.65, open_h=2.55, sill_h=0.0, open_offset_x=4.4, mat=mat_brick, col=col_shell,
    )
    pbr.add_box("RearDoor_JambL", (3.54, 5.0, 1.28), (0.10, 0.40, 2.56), mat=mat_walnut, col=col_shell)
    pbr.add_box("RearDoor_JambR", (5.26, 5.0, 1.28), (0.10, 0.40, 2.56), mat=mat_walnut, col=col_shell)

    # West & East Side Walls with tall windows
    pbr.add_wall_with_opening(
        "Wall_West", (-7.0, 0.0, 0.0), width=10.0, height=4.0, thickness=0.34,
        open_w=4.4, open_h=2.1, sill_h=1.0, open_offset_x=0.0, mat=mat_plaster, col=col_shell, rot_z=math.pi * 0.5,
    )
    pbr.add_mullioned_window("WestWin", (-7.0, 0.0, 2.05), 4.35, 2.06, mat_iron, mat_glass, col=col_shell, rot_z=math.pi * 0.5, cols=4, rows=2)
    pbr.add_wall_with_opening(
        "Wall_East", (7.0, 0.0, 0.0), width=10.0, height=4.0, thickness=0.34,
        open_w=4.4, open_h=2.1, sill_h=1.0, open_offset_x=0.0, mat=mat_plaster, col=col_shell, rot_z=-math.pi * 0.5,
    )
    pbr.add_mullioned_window("EastWin", (7.0, 0.0, 2.05), 4.35, 2.06, mat_iron, mat_glass, col=col_shell, rot_z=-math.pi * 0.5, cols=4, rows=2)

    # 3. Hero Feature: Granite Bar Counter & Backlit Wine Bottle Wall (North-West / Center-North)
    # Bar counter centered at X = -1.6, Y = 1.9 (walkable aisle > 2.6m all around)
    pbr.add_box("BarCounter_Base", (-1.6, 1.9, 0.52), (6.4, 0.78, 1.04), mat=mat_walnut, col=col_bar, bevel=0.02)
    # Fluted brass vertical slats on bar front
    for i in range(17):
        fx = -4.6 + i * 0.375
        pbr.add_box(f"BarFlute_{i}", (fx, 1.49, 0.52), (0.045, 0.04, 0.92), mat=mat_brass, col=col_bar)
    # Polished black granite countertop slab with generous overhang
    pbr.add_box("BarCounter_GraniteTop", (-1.6, 1.84, 1.08), (6.7, 1.02, 0.09), mat=mat_granite, col=col_bar, bevel=0.02, bevel_segs=2)
    # Brass footrail
    pbr.add_cylinder("BarCounter_Footrail", (-1.6, 1.24, 0.18), 0.026, 0.026, 6.3, segments=10, mat=mat_brass, col=col_bar, rot_euler=(0, math.pi * 0.5, 0))
    # L-return wing on west end of bar
    pbr.add_box("BarReturn_Base", (-4.55, 3.05, 0.52), (0.72, 1.8, 1.04), mat=mat_walnut, col=col_bar, bevel=0.02)
    pbr.add_box("BarReturn_Top", (-4.55, 3.05, 1.08), (0.94, 1.95, 0.09), mat=mat_granite, col=col_bar, bevel=0.02)

    # 5 Upholstered Bar Stools along counter front
    for idx in range(5):
        sx = -4.0 + idx * 1.2
        pbr.add_cylinder(f"BarStool_Base_{idx}", (sx, 0.92, 0.03), 0.22, 0.18, 0.06, segments=12, mat=mat_brass, col=col_bar)
        pbr.add_cylinder(f"BarStool_Stem_{idx}", (sx, 0.92, 0.38), 0.035, 0.035, 0.68, segments=10, mat=mat_iron, col=col_bar)
        pbr.add_cylinder(f"BarStool_Cushion_{idx}", (sx, 0.92, 0.74), 0.22, 0.21, 0.09, segments=14, mat=mat_leather, col=col_bar)

    # Backlit Wine Bottle Wall against North Wall (X: -4.8..+1.8, Y = +4.6)
    pbr.add_box("BottleWall_Cabinet", (-1.5, 4.62, 1.85), (6.8, 0.44, 3.5), mat=mat_walnut, col=col_bar, bevel=0.02)
    pbr.add_box("BottleWall_GlowPanel", (-1.5, 4.46, 2.25), (6.3, 0.04, 2.2), mat=mat_backlight, col=col_bar)
    # 4 tiered illuminated wine shelves + bottle silhouettes + labels
    for s_idx, sz in enumerate((1.15, 1.72, 2.29, 2.86)):
        pbr.add_box(f"WineShelf_{s_idx}", (-1.5, 4.42, sz), (6.4, 0.36, 0.055), mat=mat_walnut, col=col_bar)
        pbr.add_box(f"WineShelfBrass_{s_idx}", (-1.5, 4.24, sz), (6.4, 0.025, 0.04), mat=mat_brass, col=col_bar)
        for b_idx in range(14):
            bx = -4.35 + b_idx * 0.44 + (0.06 if s_idx % 2 else 0.0)
            bmat = mat_bottle_red if (b_idx + s_idx) % 3 != 0 else mat_bottle_amber
            pbr.add_cylinder(f"BottleBody_{s_idx}_{b_idx}", (bx, 4.38, sz + 0.14), 0.042, 0.042, 0.22, segments=8, mat=bmat, col=col_bar)
            pbr.add_cylinder(f"BottleNeck_{s_idx}_{b_idx}", (bx, 4.38, sz + 0.30), 0.036, 0.015, 0.12, segments=8, mat=bmat, col=col_bar)
            pbr.add_cylinder(f"BottleLabel_{s_idx}_{b_idx}", (bx, 4.38, sz + 0.15), 0.044, 0.044, 0.08, segments=8, mat=mat_label_cream, col=col_bar)

    # Suspended Brass & Opal Pendant Globes over bar counter (5) + lounge booths (3)
    pendant_xy = [(-4.0, 1.85), (-2.8, 1.85), (-1.6, 1.85), (-0.4, 1.85), (0.8, 1.85),
                  (-4.6, -2.3), (4.6, -2.3), (4.6, 1.2)]
    for idx, (px, py) in enumerate(pendant_xy):
        pbr.add_cylinder(f"PendantRod_{idx}", (px, py, 3.25), 0.014, 0.014, 1.45, segments=8, mat=mat_brass, col=col_bar)
        pbr.add_cylinder(f"PendantCap_{idx}", (px, py, 2.52), 0.07, 0.04, 0.08, segments=10, mat=mat_brass, col=col_bar)
        # Faceted opal globe (octa-sphere built cleanly via smooth UV sphere with low segs)
        bm = bpy.data.meshes.new(f"PendantGlobe_{idx}")
        import bmesh
        b = bmesh.new()
        bmesh.ops.create_uvsphere(b, u_segments=12, v_segments=8, radius=0.17)
        b.to_mesh(bm)
        b.free()
        for poly in bm.polygons:
            poly.use_smooth = True
        g_obj = bpy.data.objects.new(f"PendantGlobe_{idx}", bm)
        g_obj.location = (px, py, 2.34)
        g_obj.data.materials.append(mat_pendant)
        pbr.link_obj(g_obj, col_bar)

    # 4. Upscale Leather Lounge Booths & Intel Meet Tables (West & East Walls)
    # West VIP Booth (M06 Architect's Test / M17 Counter Ledger meet booth)
    booth_configs = [
        ("Booth_WestVIP", -5.5, -2.2, 0.0),
        ("Booth_EastLounge1", 5.5, -2.2, math.pi),
        ("Booth_EastLounge2", 5.5, 1.2, math.pi),
    ]
    for bname, bx, by, rot in booth_configs:
        s = 1.0 if rot == 0.0 else -1.0
        # Backrest + seat bench against outer wall
        pbr.add_box(f"{bname}_Seat", (bx - s * 0.72, by, 0.44), (0.68, 2.2, 0.16), mat=mat_leather, col=col_seating, bevel=0.03)
        pbr.add_box(f"{bname}_Base", (bx - s * 0.72, by, 0.20), (0.64, 2.16, 0.34), mat=mat_walnut, col=col_seating)
        pbr.add_box(f"{bname}_Back", (bx - s * 1.02, by, 0.86), (0.16, 2.2, 0.76), mat=mat_leather, col=col_seating, bevel=0.03)
        # Walnut dining table + brass base + wine glasses
        tx = bx + s * 0.25
        pbr.add_box(f"{bname}_TableTop", (tx, by, 0.74), (0.88, 1.65, 0.06), mat=mat_walnut, col=col_seating, bevel=0.015)
        pbr.add_cylinder(f"{bname}_TablePed1", (tx, by - 0.42, 0.37), 0.04, 0.04, 0.72, segments=10, mat=mat_brass, col=col_seating)
        pbr.add_cylinder(f"{bname}_TablePed2", (tx, by + 0.42, 0.37), 0.04, 0.04, 0.72, segments=10, mat=mat_brass, col=col_seating)
        # Opposing lounge chairs
        for cy in (by - 0.48, by + 0.48):
            cx = bx + s * 1.08
            pbr.add_box(f"{bname}_ChairSeat_{cy:.1f}", (cx, cy, 0.44), (0.48, 0.48, 0.08), mat=mat_leather, col=col_seating, bevel=0.02)
            pbr.add_box(f"{bname}_ChairBack_{cy:.1f}", (cx + s * 0.21, cy, 0.72), (0.07, 0.46, 0.50), mat=mat_leather, col=col_seating, bevel=0.02)
            pbr.add_cylinder(f"{bname}_ChairLeg_{cy:.1f}", (cx, cy, 0.22), 0.03, 0.16, 0.42, segments=8, mat=mat_iron, col=col_seating)

    # 5. Outdoor Courtyard Terrace Tables, Canvas Parasols & Wrought-Iron Balustrade
    terrace_tables = [(-4.8, -7.8), (-2.2, -8.3), (2.2, -8.3), (4.8, -7.8)]
    for idx, (tx, ty) in enumerate(terrace_tables):
        pbr.add_cylinder(f"TerraceTable_Top_{idx}", (tx, ty, 0.74), 0.58, 0.58, 0.05, segments=16, mat=mat_walnut, col=col_terrace)
        pbr.add_cylinder(f"TerraceTable_Leg_{idx}", (tx, ty, 0.37), 0.04, 0.04, 0.72, segments=10, mat=mat_iron, col=col_terrace)
        pbr.add_cylinder(f"TerraceTable_Foot_{idx}", (tx, ty, 0.02), 0.30, 0.24, 0.04, segments=12, mat=mat_iron, col=col_terrace)
        # Canvas patio umbrella / parasol on outer two tables
        if idx in (0, 3):
            pbr.add_cylinder(f"Parasol_Pole_{idx}", (tx, ty, 1.65), 0.028, 0.028, 2.5, segments=8, mat=mat_walnut, col=col_terrace)
            pbr.add_cylinder(f"Parasol_Canopy_{idx}", (tx, ty, 2.75), 1.48, 0.08, 0.46, segments=8, mat=mat_canvas, col=col_terrace, smooth=False)
        # 2 bistro chairs per table
        for ang in (0.4, math.pi + 0.4):
            cx = tx + math.cos(ang) * 0.85
            cy = ty + math.sin(ang) * 0.85
            pbr.add_cylinder(f"BistroChair_{idx}_{ang:.1f}", (cx, cy, 0.44), 0.22, 0.22, 0.06, segments=10, mat=mat_iron, col=col_terrace)
            pbr.add_cylinder(f"BistroLeg_{idx}_{ang:.1f}", (cx, cy, 0.22), 0.03, 0.16, 0.42, segments=8, mat=mat_iron, col=col_terrace)

    # Terrace Perimeter Balustrade (leaves wide 4.0m south entrance gap at X: -2..+2!)
    for side_x in (-4.6, 4.6):
        pbr.add_box(f"TerraceRail_Top_{side_x:.1f}", (side_x, -10.45, 0.96), (5.0, 0.08, 0.06), mat=mat_iron, col=col_terrace)
        pbr.add_box(f"TerraceRail_Bot_{side_x:.1f}", (side_x, -10.45, 0.18), (5.0, 0.07, 0.05), mat=mat_iron, col=col_terrace)
        for p in range(6):
            px = side_x - 2.3 + p * 0.92
            pbr.add_box(f"TerracePost_{side_x:.1f}_{p}", (px, -10.45, 0.54), (0.06, 0.06, 0.92), mat=mat_iron, col=col_terrace)

    return pbr.export_and_audit_glb(out_path, max_mb=2.5)


if __name__ == "__main__":
    out_file = os.path.join(pbr.REPO_ROOT, "assets", "models", "borrowdale_loc09", "borrowdale_wine_bar_interior.glb")
    if "--out" in sys.argv:
        out_file = sys.argv[sys.argv.index("--out") + 1]
    build_wine_bar(out_file)
