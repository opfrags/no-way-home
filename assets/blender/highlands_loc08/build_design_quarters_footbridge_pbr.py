"""LOC-08 Builder 4 (v2 Photorealistic): Design Quarters Retail Pavilion & Arched Pedestrian Footbridge.
Exports: assets/models/highlands_loc08/design_quarters_footbridge.glb (strictly <= 2.4 MB)
Layout (Blender Z-up):
  - Design Quarters Pavilion: centered at X=0.0, Y=+9.2 (19.2m x 10.0m x 7.7m, crystal-clear glass,
    brushed structural steel, dressed ashlar travertine piers, warm mukwa timber brise-soleil & 3D brass signage)
  - Arched Steel-and-Hardwood Pedestrian Footbridge spanning X in [-9.0, +9.0] at Y=-4.5 (clear walkable width 3.4m)
  - Sunken landscaped garden stream beneath bridge span (X in [-5.2, +5.2], Z=-0.75) w/ boulders & reeds
  - Industrial PA Relay Cabinet mounted on North midspan arch at (0.0, -2.65, 2.05) for S07_01 / NITE-01!
"""
import argparse
import math
import os
import sys
import bpy
import bmesh
from mathutils import Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import highlands_pbr_common as C


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    return p.parse_args(argv)


def build_design_quarters_and_footbridge() -> None:
    C.clear_scene()
    root = bpy.data.objects.new("DesignQuartersFootbridgeRoot", None)
    bpy.context.collection.objects.link(root)

    # -------------------------------------------------------------------------
    # Real CC0 PolyHaven Scanned Photogrammetry PBR Materials (384/256/128!)
    # -------------------------------------------------------------------------
    mat_concrete = C.make_polyhaven_pbr_mat(
        "DQ_ModernConcrete", "concrete_raw", uv_scale=(1.35, 1.35, 1.0),
        grade_rgb=(1.04, 1.02, 0.98), contrast=1.18, weather_streaks=0.22,
        roughness_mult=0.98, normal_strength=1.08, tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_travertine = C.make_polyhaven_pbr_mat(
        "DQ_TravertineAshlar", "stone_ashlar", uv_scale=(1.15, 1.15, 1.0),
        grade_rgb=(1.04, 0.97, 0.86), gamma=0.95, contrast=1.22,
        roughness_mult=0.96, normal_strength=1.22, tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_plaza = C.make_polyhaven_pbr_mat(
        "DQ_PlazaSlabs", "pavers_interlock", uv_scale=(1.65, 1.65, 1.0),
        grade_rgb=(0.95, 0.92, 0.87), contrast=1.16, roughness_mult=0.92, normal_strength=1.14,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_kerb = C.make_polyhaven_pbr_mat(
        "DQ_KerbStone", "concrete_raw", uv_scale=(1.4, 1.4, 1.0),
        grade_rgb=(0.92, 0.89, 0.84), contrast=1.15, roughness_mult=1.02, normal_strength=1.0,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_lawn = C.make_polyhaven_pbr_mat(
        "DQ_StreamVergeLawn", "grass_lawn", uv_scale=(1.8, 1.8, 1.0),
        grade_rgb=(0.80, 1.22, 0.60), gamma=0.92, contrast=1.20, roughness_mult=1.06,
        normal_strength=1.12, tex_size=384, nrm_size=256, rgh_size=128,
    )

    mat_timber = C.make_polyhaven_pbr_mat(
        "DQ_MukwaCedarLouvers", "wood_weathered", uv_scale=(1.2, 1.2, 1.0),
        grade_rgb=(0.86, 0.62, 0.40), contrast=1.18, roughness_mult=0.82, normal_strength=1.20,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_deck = C.make_polyhaven_pbr_mat(
        "BridgeHardwoodDeck", "wood_weathered", uv_scale=(1.15, 1.15, 1.0),
        grade_rgb=(0.62, 0.46, 0.34), contrast=1.22, roughness_mult=0.88, normal_strength=1.26,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_steel = C.make_weathered_metal_mat(
        "DQ_BrushedStructuralSteel", base_rgb=(0.11, 0.12, 0.14), metallic=0.86, roughness=0.34, grime=0.16, seed=111,
    )
    mat_relay_box = C.make_weathered_metal_mat(
        "PARelayCabinetSteel", base_rgb=(0.20, 0.22, 0.25), metallic=0.82, roughness=0.38, grime=0.22, seed=112,
    )
    mat_cable = C.make_solid_pbr_mat("BridgeStainlessCable", (0.78, 0.82, 0.86, 1.0), roughness=0.20, metallic=0.96)
    mat_brass = C.make_solid_pbr_mat("DQ_BrushedBrassSign", (0.82, 0.62, 0.24, 1.0), roughness=0.26, metallic=0.92)
    mat_glass = C.make_clear_glass_mat("DQ_CurtainGlass", tint=(0.86, 0.95, 0.98, 1.0), alpha=0.10, roughness=0.03, ior=1.12)
    mat_water = C.make_solid_pbr_mat("GardenStreamWater", (0.08, 0.26, 0.30, 1.0), roughness=0.05, metallic=0.10, coat_weight=0.92)

    # Lit gallery showroom interior & architectural warm lighting
    mat_int_wall = C.make_solid_pbr_mat("DQ_ShowroomPlaster", (0.86, 0.82, 0.75, 1.0), roughness=0.78)
    mat_int_art = C.make_solid_pbr_mat("DQ_GalleryAccent", (0.58, 0.24, 0.12, 1.0), roughness=0.62)
    mat_sign_glow = C.make_solid_pbr_mat(
        "DQ_SignBacklitCream", (1.0, 0.94, 0.82, 1.0), roughness=0.22,
        emission=(1.0, 0.88, 0.62, 1.0), emission_strength=4.5,
    )
    mat_pendant_glow = C.make_solid_pbr_mat(
        "DQ_GalleryPendantLED", (1.0, 0.90, 0.72, 1.0), roughness=0.16,
        emission=(1.0, 0.84, 0.56, 1.0), emission_strength=10.0,
    )
    mat_strip_glow = C.make_solid_pbr_mat(
        "BridgeDeckLightStrip", (1.0, 0.86, 0.56, 1.0), roughness=0.18,
        emission=(1.0, 0.80, 0.42, 1.0), emission_strength=6.5,
    )
    mat_relay_led = C.make_solid_pbr_mat(
        "PARelayAmberLED", (1.0, 0.62, 0.08, 1.0), roughness=0.18,
        emission=(1.0, 0.58, 0.06, 1.0), emission_strength=7.5,
    )
    mat_relay_txt = C.make_solid_pbr_mat("PARelayLabelYellow", (0.95, 0.76, 0.14, 1.0), roughness=0.36, metallic=0.15)

    # Real Scanned Furrowed Bark PBR + Lush Harare Msasa, Jacaranda & Stream-Bank Agapanthus Foliage!
    mat_bark = C.make_polyhaven_pbr_mat(
        "DQ_MsasaBarkPBR", "bark_furrowed", uv_scale=(1.5, 1.5, 1.0),
        grade_rgb=(0.74, 0.64, 0.55), contrast=1.22, roughness_mult=1.02, normal_strength=1.35,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_msasa = C.make_leaf_card_mat("DQ_MsasaLeafSprig", leaf_rgb=(0.10, 0.26, 0.09), highlight_rgb=(0.24, 0.40, 0.12), seed=88)
    mat_jacaranda = C.make_leaf_card_mat(
        "DQ_JacarandaSprig", leaf_rgb=(0.11, 0.24, 0.10), highlight_rgb=(0.20, 0.34, 0.14),
        blossom_rgb=(0.45, 0.31, 0.78), seed=94,
    )
    mat_reeds = C.make_shrub_card_mat(
        "StreamBankAgapanthus", leaf_rgb=(0.09, 0.28, 0.09), flower_rgb=(0.32, 0.38, 0.82), seed=98,
    )

    # -------------------------------------------------------------------------
    # 1. Highlands Park Promenade Plaza & Ornamental Sunken Garden Stream
    # -------------------------------------------------------------------------
    C.add_box("DQ_NorthPlaza", (0.0, 6.2, -0.05), (26.0, 16.0, 0.12), mat_plaza, uv_scale=0.34, parent=root)
    C.add_box("BridgeheadPad_W", (-10.2, -4.5, -0.05), (8.2, 8.5, 0.12), mat_plaza, uv_scale=0.34, parent=root)
    C.add_box("BridgeheadPad_E", (10.2, -4.5, -0.05), (8.2, 8.5, 0.12), mat_plaza, uv_scale=0.34, parent=root)
    # Green landscaped verges flanking stream banks
    C.add_box("StreamVerge_W", (-6.2, -5.2, 0.04), (1.3, 7.8, 0.08), mat_lawn, uv_scale=0.28, parent=root)
    C.add_box("StreamVerge_E", (6.2, -5.2, 0.04), (1.3, 7.8, 0.08), mat_lawn, uv_scale=0.28, parent=root)

    # Sunken landscaped garden stream channel beneath footbridge (X in [-5.4, 5.4], Y in [-9.2, -1.6])
    C.add_box("StreamBed", (0.0, -5.2, -0.82), (11.2, 7.6, 0.16), mat_kerb, uv_scale=0.4, parent=root)
    C.add_box("StreamWaterSurface", (0.0, -5.2, -0.58), (10.6, 7.2, 0.08), mat_water, parent=root)
    C.add_box("StreamBankWall_W", (-5.55, -5.2, -0.34), (0.55, 7.6, 0.88), mat_travertine, bevel=0.02, uv_scale=0.45, parent=root)
    C.add_box("StreamBankWall_E", (5.55, -5.2, -0.34), (0.55, 7.6, 0.88), mat_travertine, bevel=0.02, uv_scale=0.45, parent=root)
    C.add_box("StreamBankCap_W", (-5.55, -5.2, 0.12), (0.64, 7.7, 0.08), mat_kerb, bevel=0.015, parent=root)
    C.add_box("StreamBankCap_E", (5.55, -5.2, 0.12), (0.64, 7.7, 0.08), mat_kerb, bevel=0.015, parent=root)
    for bi, (bx, by_s) in enumerate([(-2.8, -6.2), (-0.6, -4.6), (1.9, -5.9), (3.4, -3.9)]):
        C.add_box(f"StreamBoulder_{bi}", (bx, by_s, -0.48), (0.85, 0.65, 0.34), mat_travertine, rot=(0, 0, bi * 0.6), bevel=0.09, parent=root)
    # Ornamental stream-bank agapanthus & reeds
    reed_pts = [
        (-6.1, -8.2, 0.08), (-6.1, -6.8, 0.08), (-6.1, -2.4, 0.08),
        (6.1, -8.2, 0.08), (6.1, -6.8, 0.08), (6.1, -2.4, 0.08),
    ]
    C.add_shrub_cluster("StreamBankReeds", reed_pts, mat_reeds, radius=0.58, height=0.82, seed=115, parent=root)

    # -------------------------------------------------------------------------
    # 2. Design Quarters Contemporary Glass / Brushed Steel / Travertine / Timber Pavilion
    #    Centered at X=0.0, Y=+9.2 (south facade at Y=+4.7)
    # -------------------------------------------------------------------------
    px, py = 0.0, 9.2
    C.add_box("DQ_Podium", (px, py, 0.14), (19.2, 10.0, 0.28), mat_travertine, bevel=0.025, uv_scale=0.45, parent=root)
    C.add_box("DQ_BackWall", (px, py + 4.35, 3.90), (18.4, 0.45, 7.40), mat_concrete, uv_scale=0.35, parent=root)
    C.add_box("DQ_WestPier", (px - 8.95, py, 3.90), (1.15, 9.2, 7.40), mat_travertine, bevel=0.03, uv_scale=0.42, parent=root)
    C.add_box("DQ_EastPier", (px + 8.95, py, 3.90), (1.15, 9.2, 7.40), mat_travertine, bevel=0.03, uv_scale=0.42, parent=root)
    # Architectural dark horizontal shadow reveals on both dressed-travertine end piers
    for rz in (2.2, 4.0, 5.8):
        C.add_box(f"DQ_WestReveal_{rz:.0f}", (px - 8.95, py - 4.62, rz), (1.18, 0.04, 0.05), mat_steel, parent=root)
        C.add_box(f"DQ_EastReveal_{rz:.0f}", (px + 8.95, py - 4.62, rz), (1.18, 0.04, 0.05), mat_steel, parent=root)

    # Intermediate steel floor slab & overhanging brushed-steel roof canopy w/ warm timber eaves soffit
    C.add_box("DQ_Level2Slab", (px, py - 0.15, 3.85), (18.4, 9.6, 0.34), mat_steel, bevel=0.02, parent=root)
    C.add_box("DQ_RoofSlab", (px, py - 0.35, 7.55), (19.8, 10.6, 0.36), mat_steel, bevel=0.03, parent=root)
    C.add_box("DQ_RoofTimberSoffit", (px, py - 5.0, 7.36), (19.4, 1.2, 0.05), mat_timber, uv_scale=0.45, parent=root)

    # Cantilevered Entrance Canopy + True 3D Extruded Brushed-Brass & Backlit "DESIGN QUARTERS" Signage!
    C.add_box("DQ_EntryCanopy", (px, py - 5.65, 3.72), (14.8, 2.35, 0.24), mat_steel, bevel=0.02, parent=root)
    C.add_box("DQ_CanopyTimberSoffit", (px, py - 5.65, 3.58), (14.4, 2.15, 0.05), mat_timber, uv_scale=0.45, parent=root)
    C.add_box("DQ_SignBackplate", (px, py - 6.84, 4.18), (7.6, 0.12, 1.08), mat_steel, bevel=0.015, parent=root)
    C.add_box("DQ_SignBrassTrimT", (px, py - 6.90, 4.70), (7.5, 0.04, 0.045), mat_brass, parent=root)
    C.add_box("DQ_SignBrassTrimB", (px, py - 6.90, 3.66), (7.5, 0.04, 0.045), mat_brass, parent=root)
    C.add_3d_text(
        "DQ_SignTitle_3D", "DESIGN QUARTERS", (px, py - 6.93, 4.32), mat_sign_glow,
        size=0.44, extrude=0.028, font_path=C.FONT_SERIF_BOLD, space_char=1.08, resolution=3, bevel=0.003, parent=root,
    )
    C.add_3d_text(
        "DQ_SignSub_3D", "HIGHLANDS PARK · HARARE", (px, py - 6.92, 3.88), mat_brass,
        size=0.18, extrude=0.016, font_path=C.FONT_SANS_BOLD, space_char=1.10, resolution=2, bevel=0.002, parent=root,
    )

    # Double-height lit interior gallery showroom behind crystal-clear curtain-wall glass (Alpha=0.10!)
    C.add_box("DQ_ShowroomFloorGF", (px, py - 0.5, 0.30), (16.2, 7.6, 0.06), mat_timber, uv_scale=0.42, parent=root)
    C.add_box("DQ_ShowroomBackGF", (px, py + 2.1, 1.98), (16.2, 0.18, 3.32), mat_int_wall, parent=root)
    C.add_box("DQ_ShowroomBackL2", (px, py + 2.1, 5.65), (16.2, 0.18, 3.22), mat_int_wall, parent=root)
    for gi, gx in enumerate([-5.2, -1.8, 1.8, 5.2]):
        # Gallery display plinth + designer sculptural piece + hanging pendant light
        C.add_box(f"DQ_DisplayPlinth_{gi}", (gx, py - 2.2, 0.72), (1.25, 0.85, 0.84), mat_concrete, bevel=0.02, parent=root)
        C.add_cylinder(f"DQ_GallerySculpt_{gi}", (gx, py - 2.2, 1.42), 0.18, 0.56, mat_brass if gi % 2 == 0 else mat_int_art, radius2=0.12, segments=10, parent=root)
        C.add_cylinder(f"DQ_GalleryPendantGF_{gi}", (gx, py - 2.2, 3.12), 0.18, 0.22, mat_pendant_glow, radius2=0.10, segments=10, parent=root)
        C.add_cylinder(f"DQ_GalleryPendantL2_{gi}", (gx, py - 2.0, 6.72), 0.20, 0.24, mat_pendant_glow, radius2=0.12, segments=10, parent=root)
    # Framed gallery wall art visible on back showroom wall
    for ax in (-4.4, 0.0, 4.4):
        C.add_box(f"DQ_WallArtFrame_{ax:.0f}", (ax, py + 1.96, 2.15), (2.2, 0.06, 1.35), mat_steel, parent=root)
        C.add_box(f"DQ_WallArtCanvas_{ax:.0f}", (ax, py + 1.93, 2.15), (2.02, 0.04, 1.18), mat_int_art, parent=root)

    # Crystal-clear curtain-wall glass (Alpha=0.10) + structural steel mullions & batched timber brise-soleil louvers
    C.add_box("DQ_CurtainGlass_GF", (px, py - 4.45, 1.98), (16.4, 0.05, 3.42), mat_glass, parent=root)
    C.add_box("DQ_CurtainGlass_L2", (px, py - 4.45, 5.68), (16.4, 0.05, 3.35), mat_glass, parent=root)
    for mi in range(9):
        mx_m = (px - 8.2) + mi * 2.05
        C.add_box(f"DQ_SteelMullion_{mi}", (mx_m, py - 4.48, 3.85), (0.12, 0.22, 7.25), mat_steel, parent=root)
    bm_louv = bmesh.new()
    for bx_start in (-8.0, 2.2):
        for li in range(18):
            lx = bx_start + li * 0.32
            m_l = Matrix.Translation((lx, py - 4.88, 5.68)) @ Matrix.Diagonal((0.07, 0.24, 3.25, 1.0))
            bmesh.ops.create_cube(bm_louv, size=1.0, matrix=m_l)
    C._apply_box_uvs(bm_louv, 0.45)
    m_louv = bpy.data.meshes.new("DQ_TimberBriseSoleil")
    bm_louv.to_mesh(m_louv)
    bm_louv.free()
    o_louv = bpy.data.objects.new("DQ_TimberBriseSoleil", m_louv)
    bpy.context.collection.objects.link(o_louv)
    o_louv.data.materials.append(mat_timber)
    o_louv.parent = root

    # -------------------------------------------------------------------------
    # 3. Arched Steel-and-Hardwood Pedestrian Footbridge (X in [-9.0, +9.0], Y=-4.5)
    #    Clear walkable deck width = 3.4m (Y in [-6.2, -2.8]), arch crest at Z=+0.88m
    # -------------------------------------------------------------------------
    by = -4.5
    half_span = 9.0
    deck_w = 3.4
    crest_h = 0.88

    def deck_z(x: float) -> float:
        u = min(abs(x) / half_span, 1.0)
        return crest_h * (1.0 - u * u)

    for sx, side in [(-9.1, "West"), (9.1, "East")]:
        C.add_box(f"BridgeAbutment_{side}", (sx, by, -0.15), (1.45, deck_w + 0.95, 1.15), mat_travertine, bevel=0.03, uv_scale=0.45, parent=root)
        C.add_box(f"BridgeAbutmentCap_{side}", (sx, by, 0.46), (1.52, deck_w + 1.02, 0.08), mat_kerb, bevel=0.015, parent=root)

    n_seg = 18
    seg_len = (2.0 * half_span) / n_seg
    for i in range(n_seg):
        x0 = -half_span + i * seg_len
        x1 = x0 + seg_len
        xm = (x0 + x1) * 0.5
        z0, z1 = deck_z(x0), deck_z(x1)
        zm = (z0 + z1) * 0.5
        pitch = -math.atan2(z1 - z0, seg_len)
        sl = math.hypot(seg_len, z1 - z0) + 0.04
        C.add_box(f"BridgeDeck_{i}", (xm, by, zm - 0.06), (sl, deck_w, 0.12), mat_deck, rot=(0.0, pitch, 0.0), uv_scale=0.45, parent=root)
        for sy_off in (-deck_w * 0.48, deck_w * 0.48):
            C.add_box(f"BridgeGirder_{i}_{sy_off:.1f}", (xm, by + sy_off, zm - 0.22), (sl, 0.18, 0.26), mat_steel, rot=(0.0, pitch, 0.0), parent=root)
            if i % 2 == 0:
                C.add_box(f"BridgeLED_{i}_{sy_off:.1f}", (xm, by + sy_off * 0.92, zm + 0.04), (sl * 0.72, 0.04, 0.04), mat_strip_glow, rot=(0.0, pitch, 0.0), parent=root)

    # Sculptural Twin Overhead Parabolic Steel Arches + Stainless Hangers + Timber Handrails & Glass Balustrades
    arch_segs = 16
    for side_idx, sy in enumerate([by - deck_w * 0.52, by + deck_w * 0.52]):
        side_lbl = "S" if side_idx == 0 else "N"
        prev_pt = None
        for i in range(arch_segs + 1):
            t = -1.0 + 2.0 * (i / arch_segs)
            ax = t * (half_span - 0.3)
            az = 0.08 + 3.45 * (1.0 - t * t)
            pt = (ax, sy, az)
            if prev_pt is not None:
                C.add_tube_between(f"BridgeArch_{side_lbl}_{i}", prev_pt, pt, 0.13, mat_steel, segments=8, parent=root)
            prev_pt = pt
            if 1 <= i <= arch_segs - 1:
                dz = deck_z(ax)
                C.add_tube_between(f"BridgeHanger_{side_lbl}_{i}", (ax, sy, dz), pt, 0.016, mat_cable, segments=6, parent=root)
                C.add_box(f"RailPost_{side_lbl}_{i}", (ax, sy, dz + 0.56), (0.055, 0.055, 1.12), mat_steel, parent=root)

        for i in range(n_seg):
            x0 = -half_span + i * seg_len
            x1 = x0 + seg_len
            z0, z1 = deck_z(x0), deck_z(x1)
            C.add_tube_between(f"TimberHandrail_{side_lbl}_{i}", (x0, sy, z0 + 1.12), (x1, sy, z1 + 1.12), 0.038, mat_timber, segments=8, parent=root)
            for ci, cz in enumerate([0.32, 0.60, 0.88]):
                C.add_tube_between(f"RailCable_{side_lbl}_{i}_{ci}", (x0, sy, z0 + cz), (x1, sy, z1 + cz), 0.009, mat_cable, segments=4, parent=root)

    for bx_bar in (-3.2, 0.0, 3.2):
        t = bx_bar / (half_span - 0.3)
        bz = 0.08 + 3.45 * (1.0 - t * t)
        C.add_tube_between(f"ArchCrossBrace_{bx_bar:.1f}", (bx_bar, by - deck_w * 0.52, bz), (bx_bar, by + deck_w * 0.52, bz), 0.085, mat_steel, segments=8, parent=root)

    # -------------------------------------------------------------------------
    # 4. Industrial PA Relay Junction Cabinet on North Midspan Arch (S07_01 / NITE-01 Tap Target!)
    #    Positioned at walkway height on North edge midspan (X=0.0, Y=-2.70, Z=2.00)
    # -------------------------------------------------------------------------
    rx, ry, rz = 0.0, by + deck_w * 0.52 + 0.04, crest_h + 1.12
    C.add_box("PA_Relay_Cabinet", (rx, ry, rz), (0.56, 0.30, 0.72), mat_relay_box, bevel=0.02, parent=root)
    C.add_box("PA_Relay_DoorBezel", (rx, ry - 0.155, rz), (0.48, 0.025, 0.62), mat_steel, bevel=0.008, parent=root)
    C.add_box("PA_Relay_Latch", (rx - 0.19, ry - 0.175, rz), (0.04, 0.03, 0.12), mat_cable, parent=root)
    C.add_box("PA_Relay_StatusLED", (rx + 0.17, ry - 0.172, rz + 0.22), (0.065, 0.03, 0.065), mat_relay_led, parent=root)
    # Crisp 3D extruded PA Relay signage
    C.add_3d_text("PA_Relay_Txt1", "PA RELAY", (rx, ry - 0.175, rz + 0.06), mat_relay_txt, size=0.072, extrude=0.004, font_path=C.FONT_SANS_BOLD, resolution=2, bevel=0.0, parent=root)
    C.add_3d_text("PA_Relay_Txt2", "UHF CH-07", (rx, ry - 0.175, rz - 0.06), mat_cable, size=0.056, extrude=0.004, font_path=C.FONT_SANS_BOLD, resolution=2, bevel=0.0, parent=root)
    # Dual UHF whip antennas + armored cable conduit down to deck girder
    C.add_cylinder("PA_Relay_AntL", (rx - 0.15, ry, rz + 0.72), 0.012, 0.76, mat_cable, segments=6, parent=root)
    C.add_cylinder("PA_Relay_AntR", (rx + 0.15, ry, rz + 0.72), 0.012, 0.76, mat_cable, segments=6, parent=root)
    C.add_cylinder("PA_Relay_Conduit", (rx, ry + 0.06, rz - 0.74), 0.026, 0.88, mat_steel, segments=6, parent=root)

    # Furrowed-Bark Leaf-Card Harare Msasa & Jacaranda Trees flanking the bridgeheads
    C.add_leaf_card_tree("DQ_BridgeTree_W", (-11.6, -1.2, 0.0), mat_bark, mat_msasa, height=6.4, canopy_radius=2.8, seed=701, parent=root)
    C.add_leaf_card_tree("DQ_BridgeTree_E", (11.6, -1.2, 0.0), mat_bark, mat_jacaranda, height=6.8, canopy_radius=2.9, seed=702, parent=root)


def main() -> None:
    args = parse_args()
    build_design_quarters_and_footbridge()
    C.export_glb(args.out)


if __name__ == "__main__":
    main()
