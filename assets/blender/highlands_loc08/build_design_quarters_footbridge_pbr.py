"""LOC-08 Builder 4: Design Quarters Contemporary Retail Pavilion & Arched Pedestrian Footbridge.
Exports: assets/models/highlands_loc08/design_quarters_footbridge.glb (<= 2.5 MB)
Layout (Blender Z-up):
  - Design Quarters Pavilion: centered at X=0.0, Y=+9.0 (18m x 9m x 7.5m, glass/steel/timber brise-soleil)
  - Arched Steel-and-Timber Pedestrian Footbridge spanning X in [-9.0, +9.0] at Y=-4.5 (clear walkable width 3.4m)
  - Sunken landscaped garden stream beneath bridge span (X in [-5.2, +5.2], Z=-0.75)
  - PA Relay Box mounted on North midspan arch pier at (0.0, -2.65, 2.05) for S07_01 / NITE-01 Tendai PA Relay Tap!
"""
import argparse
import math
import os
import sys
import bpy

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

    mat_concrete = C.make_repo_pbr_mat(
        "DQ_ModernConcrete", "facades/modern_concrete", uv_scale=(1.6, 1.6, 1.0),
        tint=(0.76, 0.77, 0.78, 1.0), tint_fac=0.35, roughness_mult=1.0, normal_strength=0.65, tex_size=384,
    )
    mat_sandstone = C.make_repo_pbr_mat(
        "DQ_SandstoneClad", "facades/sandstone", uv_scale=(1.4, 1.4, 1.0),
        roughness_mult=1.0, normal_strength=0.80, tex_size=384,
    )
    mat_plaza = C.make_repo_pbr_mat(
        "DQ_PlazaSlabs", "harare_sidewalk_slabs", uv_scale=(2.4, 2.4, 1.0),
        albedo_file="plaza_albedo.jpg", normal_file="plaza_normal.jpg", rough_file="plaza_roughness.jpg",
        roughness_mult=0.95, normal_strength=0.72, tex_size=384,
    )
    mat_kerb = C.make_repo_pbr_mat(
        "DQ_KerbStone", "kerb_stone", uv_scale=(1.6, 1.6, 1.0),
        roughness_mult=1.0, normal_strength=0.65, tex_size=384, use_rough_map=False,
    )
    mat_timber = C.make_timber_plank_mat("DQ_CedarLouvers", base_rgb=(0.44, 0.25, 0.12), roughness=0.40, seed=81)
    mat_deck = C.make_timber_plank_mat("BridgeHardwoodDeck", base_rgb=(0.30, 0.17, 0.09), roughness=0.48, seed=91)
    mat_steel = C.make_solid_pbr_mat("DQ_StructuralSteel", (0.10, 0.11, 0.13, 1.0), roughness=0.34, metallic=0.86)
    mat_cable = C.make_solid_pbr_mat("BridgeTensionCable", (0.76, 0.80, 0.84, 1.0), roughness=0.22, metallic=0.95)
    mat_glass = C.make_clear_glass_mat("DQ_CurtainGlass", tint=(0.84, 0.94, 0.98, 1.0), alpha=0.22, roughness=0.04)
    mat_water = C.make_solid_pbr_mat("GardenStreamWater", (0.07, 0.22, 0.26, 1.0), roughness=0.06, metallic=0.12, coat_weight=0.9)
    mat_showroom_glow = C.make_solid_pbr_mat(
        "DQ_ShowroomWarm", (0.96, 0.90, 0.78, 1.0), roughness=0.55,
        emission=(1.0, 0.88, 0.66, 1.0), emission_strength=1.35,
    )
    mat_strip_glow = C.make_solid_pbr_mat(
        "BridgeDeckLightStrip", (1.0, 0.86, 0.56, 1.0), roughness=0.18,
        emission=(1.0, 0.80, 0.42, 1.0), emission_strength=5.5,
    )
    mat_relay_led = C.make_solid_pbr_mat(
        "PARelayAmberLED", (1.0, 0.62, 0.08, 1.0), roughness=0.2,
        emission=(1.0, 0.58, 0.06, 1.0), emission_strength=6.0,
    )
    mat_dq_sign = C.make_signage_mat(
        "DesignQuartersSign",
        ["DESIGN QUARTERS", "HIGHLANDS PARK - HARARE"],
        bg_rgb=(0.07, 0.08, 0.10),
        fg_rgb=(0.98, 0.95, 0.88),
        border_rgb=(0.68, 0.44, 0.18),
        emission_strength=1.4,
        w=512, h=160,
    )
    mat_relay_plate = C.make_signage_mat(
        "PARelayBoxPlate",
        ["HIGHLANDS PA RELAY", "UHF LINK - UNIT 07"],
        bg_rgb=(0.14, 0.16, 0.18),
        fg_rgb=(0.96, 0.82, 0.24),
        border_rgb=(0.86, 0.55, 0.10),
        w=256, h=160,
    )
    mat_bark = C.make_solid_pbr_mat("DQ_TreeBark", (0.20, 0.15, 0.11, 1.0), roughness=0.88)
    mat_msasa = C.make_leaf_card_mat("DQ_MsasaLeaf", leaf_rgb=(0.15, 0.32, 0.12), seed=88)

    # -------------------------------------------------------------------------
    # 1. Highlands Park Promenade Plaza & Ornamental Sunken Garden Stream
    # -------------------------------------------------------------------------
    # North plaza apron in front of Design Quarters (Y in [-1.8, +14.5])
    C.add_box("DQ_NorthPlaza", (0.0, 6.2, -0.05), (26.0, 16.0, 0.12), mat_plaza, uv_scale=0.32, parent=root)
    # West & East bridgehead plaza pads (outside sunken stream X in [-5.2, +5.2])
    C.add_box("BridgeheadPad_W", (-10.2, -4.5, -0.05), (8.2, 8.5, 0.12), mat_plaza, uv_scale=0.32, parent=root)
    C.add_box("BridgeheadPad_E", (10.2, -4.5, -0.05), (8.2, 8.5, 0.12), mat_plaza, uv_scale=0.32, parent=root)
    # Sunken landscaped garden stream channel beneath footbridge (X in [-5.4, 5.4], Y in [-9.2, -1.6])
    C.add_box("StreamBed", (0.0, -5.2, -0.82), (11.2, 7.6, 0.16), mat_kerb, parent=root)
    C.add_box("StreamWaterSurface", (0.0, -5.2, -0.58), (10.6, 7.2, 0.08), mat_water, parent=root)
    C.add_box("StreamBankWall_W", (-5.55, -5.2, -0.34), (0.55, 7.6, 0.88), mat_sandstone, bevel=0.02, parent=root)
    C.add_box("StreamBankWall_E", (5.55, -5.2, -0.34), (0.55, 7.6, 0.88), mat_sandstone, bevel=0.02, parent=root)
    # Ornamental stepping boulders in stream
    for bi, (bx, by) in enumerate([(-2.8, -6.2), (-0.6, -4.6), (1.9, -5.9), (3.4, -3.9)]):
        C.add_box(f"StreamBoulder_{bi}", (bx, by, -0.48), (0.85, 0.65, 0.34), mat_sandstone, rot=(0, 0, bi * 0.6), bevel=0.09, parent=root)

    # -------------------------------------------------------------------------
    # 2. Design Quarters Contemporary Glass / Steel / Timber Retail Pavilion
    # Centered at X=0.0, Y=+9.2 (south facade at Y=+4.7)
    # -------------------------------------------------------------------------
    px, py = 0.0, 9.2
    C.add_box("DQ_Podium", (px, py, 0.14), (19.2, 10.0, 0.28), mat_concrete, bevel=0.02, parent=root)
    # Core concrete side piers & rear showroom core
    C.add_box("DQ_BackWall", (px, py + 4.35, 3.90), (18.4, 0.45, 7.40), mat_concrete, parent=root)
    C.add_box("DQ_WestPier", (px - 8.95, py, 3.90), (1.15, 9.2, 7.40), mat_sandstone, bevel=0.03, parent=root)
    C.add_box("DQ_EastPier", (px + 8.95, py, 3.90), (1.15, 9.2, 7.40), mat_sandstone, bevel=0.03, parent=root)
    # Intermediate steel floor slab & overhanging steel roof slab
    C.add_box("DQ_Level2Slab", (px, py - 0.15, 3.85), (18.4, 9.6, 0.34), mat_steel, bevel=0.02, parent=root)
    C.add_box("DQ_RoofSlab", (px, py - 0.35, 7.55), (19.8, 10.6, 0.36), mat_steel, bevel=0.03, parent=root)
    # Cantilevered Entrance Canopy + Illuminated "DESIGN QUARTERS" Fascia
    C.add_box("DQ_EntryCanopy", (px, py - 5.65, 3.72), (14.6, 2.35, 0.22), mat_steel, bevel=0.02, parent=root)
    C.add_box("DQ_CanopyTimberSoffit", (px, py - 5.65, 3.58), (14.2, 2.15, 0.06), mat_timber, parent=root)
    C.add_box("DQ_HeroSign", (px, py - 6.86, 3.96), (6.6, 0.10, 1.05), mat_dq_sign, fit_uv=True, parent=root)

    # Double-height crystal-clear curtain-wall glazing + warm interior showroom backdrop & display plinths
    C.add_box("DQ_ShowroomBackdropGF", (px, py + 1.8, 1.95), (15.8, 0.24, 3.30), mat_showroom_glow, parent=root)
    C.add_box("DQ_ShowroomBackdropL2", (px, py + 1.8, 5.65), (15.8, 0.24, 3.20), mat_showroom_glow, parent=root)
    # Interior gallery display plinths visible through clear glass
    for gi, gx in enumerate([-5.2, -1.8, 1.8, 5.2]):
        C.add_box(f"DQ_DisplayPlinth_{gi}", (gx, py - 2.2, 0.68), (1.2, 0.85, 0.82), mat_concrete, bevel=0.02, parent=root)
    # Clear curtain wall glass panels (GF & L2)
    C.add_box("DQ_CurtainGlass_GF", (px, py - 4.45, 1.98), (16.4, 0.06, 3.42), mat_glass, parent=root)
    C.add_box("DQ_CurtainGlass_L2", (px, py - 4.45, 5.68), (16.4, 0.06, 3.35), mat_glass, parent=root)
    # Anodized structural steel mullions & columns
    for mi in range(9):
        mx = (px - 8.2) + mi * 2.05
        C.add_box(f"DQ_SteelMullion_{mi}", (mx, py - 4.48, 3.85), (0.12, 0.22, 7.25), mat_steel, parent=root)
    # Warm vertical cedar-timber brise-soleil louvers across upper left & right bays
    for bx_start in [-8.0, 2.2]:
        for li in range(18):
            lx = bx_start + li * 0.32
            C.add_box(f"DQ_TimberLouver_{bx_start:.0f}_{li}", (lx, py - 4.88, 5.68), (0.07, 0.24, 3.25), mat_timber, parent=root)

    # -------------------------------------------------------------------------
    # 3. Arched Steel-and-Timber Pedestrian Footbridge (X in [-9.0, +9.0], Y=-4.5)
    # Clear walkable deck width = 3.4m (Y in [-6.2, -2.8]), gentle arch crest at Z=+0.92m
    # -------------------------------------------------------------------------
    by = -4.5
    half_span = 9.0
    deck_w = 3.4
    crest_h = 0.88

    def deck_z(x: float) -> float:
        u = min(abs(x) / half_span, 1.0)
        return crest_h * (1.0 - u * u)

    # Stone bridgehead abutments
    for sx, side in [(-9.1, "West"), (9.1, "East")]:
        C.add_box(f"BridgeAbutment_{side}", (sx, by, -0.15), (1.4, deck_w + 0.9, 1.15), mat_sandstone, bevel=0.03, parent=root)

    # Walkable arched hardwood deck planks & twin steel stringer beams (18 smooth segments)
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
        # Hardwood deck segment
        C.add_box(f"BridgeDeck_{i}", (xm, by, zm - 0.06), (sl, deck_w, 0.12), mat_deck, rot=(0.0, pitch, 0.0), parent=root)
        # Steel underside edge girders + subtle deck LED strip
        for sy_off in [-deck_w * 0.48, deck_w * 0.48]:
            C.add_box(f"BridgeGirder_{i}_{sy_off:.1f}", (xm, by + sy_off, zm - 0.22), (sl, 0.18, 0.26), mat_steel, rot=(0.0, pitch, 0.0), parent=root)
            if i % 2 == 0:
                C.add_box(f"BridgeLED_{i}_{sy_off:.1f}", (xm, by + sy_off * 0.92, zm + 0.04), (sl * 0.72, 0.04, 0.04), mat_strip_glow, rot=(0.0, pitch, 0.0), parent=root)

    # Sculptural Twin Overhead Parabolic Steel Arches (North & South edges of deck)
    arch_segs = 16
    for side_idx, sy in enumerate([by - deck_w * 0.52, by + deck_w * 0.52]):
        side_lbl = "S" if side_idx == 0 else "N"
        prev_pt = None
        for i in range(arch_segs + 1):
            t = -1.0 + 2.0 * (i / arch_segs)
            ax = t * (half_span - 0.3)
            az = 0.08 + 3.45 * (1.0 - t * t)  # graceful 3.53m arch crest above ground
            pt = (ax, sy, az)
            if prev_pt is not None:
                C.add_tube_between(f"BridgeArch_{side_lbl}_{i}", prev_pt, pt, 0.13, mat_steel, segments=8, parent=root)
            prev_pt = pt
            # Vertical stainless tension-cable hangers from arch down to deck + railing posts
            if 1 <= i <= arch_segs - 1:
                dz = deck_z(ax)
                C.add_tube_between(f"BridgeHanger_{side_lbl}_{i}", (ax, sy, dz), pt, 0.016, mat_cable, segments=6, parent=root)
                # Railing stanchion post (1.12m above deck)
                C.add_box(f"RailPost_{side_lbl}_{i}", (ax, sy, dz + 0.56), (0.055, 0.055, 1.12), mat_steel, parent=root)

        # Continuous warm timber top handrail & 3 horizontal stainless safety cables along bridge deck
        for i in range(n_seg):
            x0 = -half_span + i * seg_len
            x1 = x0 + seg_len
            z0, z1 = deck_z(x0), deck_z(x1)
            C.add_tube_between(f"TimberHandrail_{side_lbl}_{i}", (x0, sy, z0 + 1.12), (x1, sy, z1 + 1.12), 0.038, mat_timber, segments=8, parent=root)
            for ci, cz in enumerate([0.32, 0.60, 0.88]):
                C.add_tube_between(f"RailCable_{side_lbl}_{i}_{ci}", (x0, sy, z0 + cz), (x1, sy, z1 + cz), 0.009, mat_cable, segments=4, parent=root)

    # Overhead lateral steel wind-bracing crossbars tying the North & South arches near crown
    for bx_bar in [-3.2, 0.0, 3.2]:
        t = bx_bar / (half_span - 0.3)
        bz = 0.08 + 3.45 * (1.0 - t * t)
        C.add_tube_between(f"ArchCrossBrace_{bx_bar:.1f}", (bx_bar, by - deck_w * 0.52, bz), (bx_bar, by + deck_w * 0.52, bz), 0.085, mat_steel, segments=8, parent=root)

    # -------------------------------------------------------------------------
    # 4. Mounted PA Relay Junction Box on North Midspan Arch (S07_01 / NITE-01 Tap Target!)
    # Positioned right at walkway height on North edge midspan (X=0.0, Y=by+1.82, Z=1.78)
    # -------------------------------------------------------------------------
    rx, ry, rz = 0.0, by + deck_w * 0.52 + 0.04, crest_h + 1.12
    C.add_box("PA_Relay_Cabinet", (rx, ry, rz), (0.52, 0.28, 0.68), mat_steel, bevel=0.02, parent=root)
    C.add_box("PA_Relay_Faceplate", (rx, ry - 0.15, rz + 0.04), (0.42, 0.02, 0.34), mat_relay_plate, fit_uv=True, parent=root)
    C.add_box("PA_Relay_StatusLED", (rx + 0.16, ry - 0.16, rz + 0.24), (0.06, 0.03, 0.06), mat_relay_led, parent=root)
    # Dual UHF whip antennas + armored cable conduit down to deck girder
    C.add_cylinder("PA_Relay_AntL", (rx - 0.14, ry, rz + 0.68), 0.012, 0.72, mat_cable, segments=6, parent=root)
    C.add_cylinder("PA_Relay_AntR", (rx + 0.14, ry, rz + 0.68), 0.012, 0.72, mat_cable, segments=6, parent=root)
    C.add_cylinder("PA_Relay_Conduit", (rx, ry + 0.06, rz - 0.72), 0.026, 0.86, mat_steel, segments=6, parent=root)

    # Leaf-Card Ornamental Msasa Trees flanking the bridgeheads
    C.add_leaf_card_tree("DQ_BridgeTree_W", (-11.6, -1.2, 0.0), mat_bark, mat_msasa, height=5.8, canopy_radius=2.6, seed=701, parent=root)
    C.add_leaf_card_tree("DQ_BridgeTree_E", (11.6, -1.2, 0.0), mat_bark, mat_msasa, height=6.1, canopy_radius=2.7, seed=702, parent=root)


def main() -> None:
    args = parse_args()
    build_design_quarters_and_footbridge()
    C.export_glb(args.out)


if __name__ == "__main__":
    main()
