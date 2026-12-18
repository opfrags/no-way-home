"""LOC-08 Builder 3: Highlands Park & Queen of Hearts Night Market (1 Hurworth Rd).
Exports: assets/models/highlands_loc08/queen_of_hearts_market.glb (<= 2.5 MB)
Preview: 02_queen_of_hearts_night_market.png (960x540 Cycles AgX, 24 samples, denoised)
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
    p.add_argument("--preview", default="")
    p.add_argument("--samples", type=int, default=24)
    return p.parse_args(argv)


def build_queen_of_hearts_market() -> None:
    C.clear_scene()
    root = bpy.data.objects.new("QueenOfHeartsMarketRoot", None)
    bpy.context.collection.objects.link(root)

    # PBR Materials
    mat_plaza = C.make_repo_pbr_mat(
        "MarketCourtyardSlabs", "harare_sidewalk_slabs", uv_scale=(2.6, 2.6, 1.0),
        albedo_file="plaza_albedo.jpg", normal_file="plaza_normal.jpg", rough_file="plaza_roughness.jpg",
        roughness_mult=0.95, normal_strength=0.75, tex_size=384,
    )
    mat_brick = C.make_repo_pbr_mat(
        "MarketWarmBrick", "facades/brick_terracotta", uv_scale=(1.5, 1.5, 1.0),
        roughness_mult=1.0, normal_strength=0.82, tex_size=384,
    )
    mat_kerb = C.make_repo_pbr_mat(
        "GardenPlanterKerb", "kerb_stone", uv_scale=(1.5, 1.5, 1.0),
        roughness_mult=1.0, normal_strength=0.65, tex_size=384, use_rough_map=False,
    )
    mat_lawn = C.make_repo_pbr_mat(
        "HurworthGardenLawn", "grass_highveld", uv_scale=(3.0, 3.0, 1.0),
        tint=(0.20, 0.36, 0.14, 1.0), tint_fac=0.35, roughness_mult=1.1, normal_strength=0.45,
        tex_size=384, use_rough_map=False,
    )
    mat_timber = C.make_timber_plank_mat("CraftBarTimber", base_rgb=(0.38, 0.21, 0.10), roughness=0.42, seed=41)
    mat_dark_wood = C.make_timber_plank_mat("StallCedarWood", base_rgb=(0.24, 0.13, 0.07), roughness=0.52, seed=53)
    mat_steel = C.make_solid_pbr_mat("WroughtIronDark", (0.09, 0.10, 0.11, 1.0), roughness=0.38, metallic=0.84)
    mat_corrugated = C.make_solid_pbr_mat("CorrugatedRoofZinc", (0.34, 0.37, 0.40, 1.0), roughness=0.40, metallic=0.75)
    mat_brass = C.make_solid_pbr_mat("WarmBrassTrim", (0.78, 0.58, 0.22, 1.0), roughness=0.25, metallic=0.92)
    mat_awning_cream = C.make_solid_pbr_mat("MarketCanvasCream", (0.90, 0.85, 0.74, 1.0), roughness=0.82)
    mat_awning_burg = C.make_solid_pbr_mat("MarketCanvasBurgundy", (0.48, 0.10, 0.14, 1.0), roughness=0.80)
    mat_awning_teal = C.make_solid_pbr_mat("MarketCanvasTeal", (0.10, 0.36, 0.34, 1.0), roughness=0.80)
    mat_awning_ochre = C.make_solid_pbr_mat("MarketCanvasOchre", (0.74, 0.46, 0.12, 1.0), roughness=0.80)
    mat_glass = C.make_clear_glass_mat("BarDisplayGlass", tint=(0.90, 0.96, 0.96, 1.0), alpha=0.24, roughness=0.06)
    mat_bottle_amber = C.make_solid_pbr_mat("BottleAmber", (0.58, 0.26, 0.05, 1.0), roughness=0.12, metallic=0.05, coat_weight=0.8)
    mat_bottle_green = C.make_solid_pbr_mat("BottleEmerald", (0.08, 0.42, 0.16, 1.0), roughness=0.12, metallic=0.05, coat_weight=0.8)
    mat_cable = C.make_solid_pbr_mat("FestoonCableBlack", (0.03, 0.03, 0.04, 1.0), roughness=0.55)
    mat_bulb_glow = C.make_solid_pbr_mat(
        "FestoonWarmEdison", (1.0, 0.88, 0.62, 1.0), roughness=0.12,
        emission=(1.0, 0.76, 0.36, 1.0), emission_strength=16.0,
    )
    mat_lantern_glow = C.make_solid_pbr_mat(
        "TableCandleGlow", (1.0, 0.86, 0.56, 1.0), roughness=0.18,
        emission=(1.0, 0.72, 0.30, 1.0), emission_strength=10.0,
    )
    mat_sign_qoh = C.make_signage_mat(
        "QueenOfHeartsHeroSign",
        ["QUEEN OF HEARTS", "1 HURWORTH RD - HIGHLANDS", "CRAFT BAR & NIGHT MARKET"],
        bg_rgb=(0.12, 0.05, 0.06),
        fg_rgb=(0.98, 0.86, 0.54),
        border_rgb=(0.82, 0.56, 0.20),
        emission_strength=1.4,
        w=512, h=192,
    )
    mat_sign_coffee = C.make_signage_mat(
        "SignVumbaCoffee", ["VUMBA COFFEE", "ARTISAN ROAST & PASTRY"],
        bg_rgb=(0.10, 0.08, 0.07), fg_rgb=(0.96, 0.90, 0.76), border_rgb=(0.76, 0.52, 0.24),
        emission_strength=0.9, w=384, h=144,
    )
    mat_sign_braai = C.make_signage_mat(
        "SignHighveldBraai", ["HIGHVELD GRILL", "BILTONG & CRAFT PLATES"],
        bg_rgb=(0.14, 0.06, 0.05), fg_rgb=(0.98, 0.84, 0.44), border_rgb=(0.82, 0.34, 0.14),
        emission_strength=0.9, w=384, h=144,
    )
    mat_sign_curios = C.make_signage_mat(
        "SignHararePrints", ["HARARE PRINTS", "CHITENGE & STONE ART"],
        bg_rgb=(0.06, 0.14, 0.13), fg_rgb=(0.95, 0.90, 0.74), border_rgb=(0.82, 0.64, 0.26),
        emission_strength=0.9, w=384, h=144,
    )
    mat_sign_vinyl = C.make_signage_mat(
        "SignZimVinyl", ["ZIM VINYL & PA", "HIGHLANDS NIGHT SESSIONS"],
        bg_rgb=(0.09, 0.07, 0.15), fg_rgb=(0.96, 0.82, 0.50), border_rgb=(0.70, 0.44, 0.88),
        emission_strength=1.0, w=384, h=144,
    )
    mat_bark = C.make_solid_pbr_mat("GardenTreeBark", (0.20, 0.15, 0.11, 1.0), roughness=0.88)
    mat_msasa = C.make_leaf_card_mat("MarketMsasaLeaf", leaf_rgb=(0.14, 0.31, 0.11), seed=61)
    mat_jacaranda = C.make_leaf_card_mat(
        "MarketJacarandaLeaf", leaf_rgb=(0.13, 0.28, 0.12), blossom_rgb=(0.50, 0.36, 0.78), seed=73
    )

    # -------------------------------------------------------------------------
    # 1. Garden Courtyard Plaza (26m x 22m) & Low Brick Garden Perimeter Walls
    # -------------------------------------------------------------------------
    C.add_box("GardenLawnBorder", (0.0, 0.0, -0.08), (27.5, 23.5, 0.16), mat_lawn, uv_scale=0.25, parent=root)
    C.add_box("CourtyardPlazaSlabs", (0.0, -0.4, 0.02), (22.0, 18.0, 0.05), mat_plaza, uv_scale=0.35, parent=root)
    # Low brick garden border walls (1.05m) with open 6m South entrance & 5m East path toward Footbridge
    C.add_box("GardenWall_North", (0.0, 10.6, 0.62), (24.0, 0.36, 1.24), mat_brick, bevel=0.02, parent=root)
    C.add_box("GardenWall_West", (-12.0, 0.0, 0.62), (0.36, 21.4, 1.24), mat_brick, bevel=0.02, parent=root)
    C.add_box("GardenWall_SouthW", (-7.8, -10.5, 0.55), (8.4, 0.36, 1.10), mat_brick, bevel=0.02, parent=root)
    C.add_box("GardenWall_SouthE", (7.8, -10.5, 0.55), (8.4, 0.36, 1.10), mat_brick, bevel=0.02, parent=root)
    C.add_box("GardenWall_EastN", (12.0, 6.2, 0.55), (0.36, 8.8, 1.10), mat_brick, bevel=0.02, parent=root)
    C.add_box("GardenWall_EastS", (12.0, -6.5, 0.55), (0.36, 8.0, 1.10), mat_brick, bevel=0.02, parent=root)
    # South Garden Entry Timber Archway with warm lanterns
    for ax in [-3.4, 3.4]:
        C.add_box(f"EntryArchPost_{ax:.1f}", (ax, -10.5, 1.95), (0.34, 0.34, 3.90), mat_brick, bevel=0.02, parent=root)
        C.add_box(f"EntryArchLantern_{ax:.1f}", (ax, -10.5, 4.08), (0.28, 0.28, 0.36), mat_lantern_glow, bevel=0.02, parent=root)
    C.add_box("EntryArchBeam", (0.0, -10.5, 3.65), (7.4, 0.28, 0.28), mat_timber, bevel=0.02, parent=root)

    # -------------------------------------------------------------------------
    # 2. North Hero Craft Bar Pavilion ("QUEEN OF HEARTS • 1 HURWORTH RD")
    # Centered at X=0.0, Y=+6.6 (faces south into courtyard)
    # -------------------------------------------------------------------------
    bx, by = 0.0, 6.6
    C.add_box("CraftBar_Deck", (bx, by, 0.12), (10.4, 4.4, 0.24), mat_timber, uv_scale=0.4, parent=root)
    # Brick front bar counter base + overhanging mukwa hardwood countertop
    C.add_box("CraftBar_BrickFront", (bx, by - 1.55, 0.64), (8.6, 0.58, 1.04), mat_brick, bevel=0.02, parent=root)
    C.add_box("CraftBar_CounterTop", (bx, by - 1.55, 1.20), (8.9, 0.88, 0.09), mat_timber, bevel=0.02, parent=root)
    C.add_box("CraftBar_BrassFootrail", (bx, by - 1.98, 0.28), (8.4, 0.045, 0.045), mat_brass, parent=root)
    # Back bar brick wall & illuminated bottle display shelving
    C.add_box("CraftBar_BackWall", (bx, by + 1.65, 1.75), (9.8, 0.32, 3.30), mat_brick, parent=root)
    C.add_box("CraftBar_BackCounter", (bx, by + 1.15, 0.58), (8.8, 0.68, 0.92), mat_dark_wood, bevel=0.02, parent=root)
    for si, sz in enumerate([1.45, 1.95, 2.45]):
        C.add_box(f"BackBarShelf_{si}", (bx, by + 1.32, sz), (7.8, 0.34, 0.05), mat_timber, parent=root)
        for bi in range(14):
            b_x = (bx - 3.4) + bi * 0.52
            b_mat = mat_bottle_amber if (bi + si) % 2 == 0 else mat_bottle_green
            C.add_cylinder(f"BarBottle_{si}_{bi}", (b_x, by + 1.32, sz + 0.17), radius=0.045, depth=0.28, mat=b_mat, segments=8, parent=root)
    # Brass draft beer taps & espresso machine on bar
    for tx in [-1.8, -1.4, -1.0]:
        C.add_cylinder(f"CraftTap_{tx:.1f}", (tx, by - 1.45, 1.44), 0.03, 0.40, mat_brass, segments=8, parent=root)
    C.add_box("BarEspressoMachine", (2.4, by + 1.12, 1.28), (0.78, 0.52, 0.48), mat_brass, bevel=0.02, parent=root)

    # Bar Pavilion Timber Posts, Corrugated Pitched Roof & Illuminated Hero Signboard
    for px in [-4.8, -1.6, 1.6, 4.8]:
        C.add_box(f"BarPostF_{px:.1f}", (px, by - 1.85, 1.88), (0.20, 0.20, 3.55), mat_dark_wood, bevel=0.015, parent=root)
        C.add_box(f"BarPostB_{px:.1f}", (px, by + 1.85, 1.72), (0.20, 0.20, 3.25), mat_dark_wood, bevel=0.015, parent=root)
    C.add_box("BarRoofSlope", (bx, by, 3.65), (10.8, 4.9, 0.12), mat_corrugated, rot=(math.radians(-6.0), 0, 0), bevel=0.015, parent=root)
    C.add_box("BarRoofFascia", (bx, by - 2.38, 3.82), (10.8, 0.14, 0.34), mat_dark_wood, bevel=0.015, parent=root)
    # Hero Queen of Hearts illuminated fascia sign facing South courtyard
    C.add_box("QueenOfHearts_Sign", (bx, by - 2.48, 3.92), (5.4, 0.08, 1.15), mat_sign_qoh, fit_uv=True, parent=root)
    # 5 Bar Stools along south counter
    for si in range(5):
        sx = -3.2 + si * 1.6
        C.add_cylinder(f"BarStoolSeat_{si}", (sx, by - 2.45, 0.78), 0.20, 0.06, mat_timber, segments=10, parent=root)
        C.add_cylinder(f"BarStoolLeg_{si}", (sx, by - 2.45, 0.39), 0.032, 0.76, mat_steel, segments=8, parent=root)
        C.add_cylinder(f"BarStoolFoot_{si}", (sx, by - 2.45, 0.03), 0.18, 0.04, mat_steel, segments=10, parent=root)

    # -------------------------------------------------------------------------
    # 3. 4 Distinct Artisan Market Stalls framing West & East Courtyard Flanks
    # -------------------------------------------------------------------------
    def build_market_stall(
        sname: str, loc: tuple, yaw: float, sign_mat: bpy.types.Material, awning_mat: bpy.types.Material
    ) -> None:
        st = bpy.data.objects.new(sname, None)
        bpy.context.collection.objects.link(st)
        st.location = loc
        st.rotation_euler = (0.0, 0.0, yaw)
        st.parent = root
        # Timber deck, rear corrugated backdrop, wooden serving counter
        C.add_box(f"{sname}_Base", (0.0, 0.0, 0.08), (4.2, 2.6, 0.16), mat_dark_wood, parent=st)
        C.add_box(f"{sname}_Back", (0.0, 1.18, 1.48), (4.0, 0.12, 2.68), mat_corrugated, parent=st)
        C.add_box(f"{sname}_Counter", (0.0, -0.82, 0.58), (3.8, 0.72, 0.96), mat_timber, bevel=0.02, parent=st)
        C.add_box(f"{sname}_CounterTop", (0.0, -0.82, 1.09), (3.95, 0.88, 0.07), mat_dark_wood, bevel=0.015, parent=st)
        # 4 corner timber posts
        for px in [-1.92, 1.92]:
            for py in [-1.12, 1.12]:
                C.add_box(f"{sname}_Post_{px:.1f}_{py:.1f}", (px, py, 1.48), (0.14, 0.14, 2.82), mat_dark_wood, parent=st)
        # Sloped canvas/corrugated awning roof + front valance
        C.add_box(f"{sname}_Awning", (0.0, -0.10, 2.92), (4.5, 3.1, 0.10), awning_mat, rot=(math.radians(-10.0), 0, 0), bevel=0.015, parent=st)
        C.add_box(f"{sname}_Sign", (0.0, -1.62, 3.05), (3.1, 0.06, 0.78), sign_mat, fit_uv=True, parent=st)
        # Back stock shelf + display goods + hanging warm pendant lamp
        C.add_box(f"{sname}_Shelf", (0.0, 0.85, 1.55), (3.6, 0.42, 0.05), mat_timber, parent=st)
        for gi in range(5):
            gx = -1.35 + gi * 0.68
            C.add_box(f"{sname}_Goods_{gi}", (gx, 0.85, 1.76), (0.36, 0.28, 0.34), mat_awning_cream if gi % 2 == 0 else mat_brass, bevel=0.015, parent=st)
        C.add_box(f"{sname}_GlassDisplay", (-0.85, -0.78, 1.36), (1.15, 0.56, 0.46), mat_glass, parent=st)
        C.add_cylinder(f"{sname}_Lamp", (0.0, -0.65, 2.48), 0.11, 0.14, mat_lantern_glow, segments=8, parent=st)

    # West flank stalls facing East (+X -> yaw = -90 deg so local -Y faces +X)
    build_market_stall("Stall_VumbaCoffee", (-8.8, 1.2, 0.0), math.radians(-90.0), mat_sign_coffee, mat_awning_burg)
    build_market_stall("Stall_HighveldBraai", (-8.8, -4.6, 0.0), math.radians(-90.0), mat_sign_braai, mat_awning_ochre)
    # East flank stalls facing West (-X -> yaw = +90 deg so local -Y faces -X)
    build_market_stall("Stall_HararePrints", (8.8, 2.2, 0.0), math.radians(90.0), mat_sign_curios, mat_awning_teal)
    build_market_stall("Stall_ZimVinylPA", (8.8, -4.4, 0.0), math.radians(90.0), mat_sign_vinyl, mat_awning_cream)

    # -------------------------------------------------------------------------
    # 4. Leafy Timber Garden Pergola (Center-North) & 6 Warm Bistro Table Sets
    # -------------------------------------------------------------------------
    px0, py0 = 0.0, -1.2
    for cx in [-4.4, 4.4]:
        for cy in [py0 - 3.6, py0 + 3.6]:
            C.add_box(f"PergolaPost_{cx:.0f}_{cy:.0f}", (cx, cy, 1.72), (0.20, 0.20, 3.44), mat_dark_wood, bevel=0.015, parent=root)
    C.add_box("PergolaMainBeamW", (-4.4, py0, 3.48), (0.22, 7.8, 0.22), mat_dark_wood, parent=root)
    C.add_box("PergolaMainBeamE", (4.4, py0, 3.48), (0.22, 7.8, 0.22), mat_dark_wood, parent=root)
    for ri in range(8):
        ry = (py0 - 3.5) + ri * 1.0
        C.add_box(f"PergolaCrossBeam_{ri}", (0.0, ry, 3.62), (9.4, 0.12, 0.18), mat_timber, parent=root)

    # 6 Circular Bistro Tables with Chairs & Glowing Table Lanterns (leaving clear central aisle!)
    table_coords = [(-2.6, 0.6), (2.6, 0.6), (-2.6, -2.8), (2.6, -2.8), (-4.2, -7.2), (4.2, -7.2)]
    for ti, (tx, ty) in enumerate(table_coords):
        C.add_cylinder(f"BistroTop_{ti}", (tx, ty, 0.76), 0.58, 0.055, mat_timber, segments=14, parent=root)
        C.add_cylinder(f"BistroPed_{ti}", (tx, ty, 0.38), 0.045, 0.72, mat_steel, segments=8, parent=root)
        C.add_cylinder(f"BistroBase_{ti}", (tx, ty, 0.03), 0.34, 0.04, mat_steel, segments=12, parent=root)
        # Warm glowing table candle lantern
        C.add_cylinder(f"TableLantern_{ti}", (tx, ty, 0.90), 0.065, 0.20, mat_lantern_glow, segments=8, parent=root)
        # 2 wrought-iron & wood chairs per bistro table
        for ci, ang in enumerate([math.radians(30), math.radians(210)]):
            chx, chy = tx + math.cos(ang) * 0.88, ty + math.sin(ang) * 0.88
            C.add_box(f"ChairSeat_{ti}_{ci}", (chx, chy, 0.46), (0.42, 0.42, 0.05), mat_timber, rot=(0, 0, ang), parent=root)
            C.add_box(f"ChairBack_{ti}_{ci}", (chx + math.cos(ang) * 0.19, chy + math.sin(ang) * 0.19, 0.74), (0.05, 0.40, 0.52), mat_steel, rot=(0, 0, ang), parent=root)
            C.add_cylinder(f"ChairLeg_{ti}_{ci}", (chx, chy, 0.23), 0.035, 0.46, mat_steel, segments=6, parent=root)

    # PA Audio Amplifier & Mixer Deck near East Vinyl Stall (S07_01 Tendai PA Relay link)
    C.add_box("PA_SpeakerStackL", (6.2, 4.8, 0.72), (0.62, 0.54, 1.38), mat_steel, bevel=0.02, parent=root)
    C.add_box("PA_SpeakerStackR", (6.2, 2.8, 0.72), (0.62, 0.54, 1.38), mat_steel, bevel=0.02, parent=root)
    C.add_box("PA_MixerConsole", (6.5, 3.8, 0.95), (0.72, 1.15, 0.24), mat_steel, bevel=0.015, parent=root)

    # -------------------------------------------------------------------------
    # 5. Overhead Criss-Cross Warm Festoon Fairy-Light Cables & Glowing Bulbs!
    # 6 Dark-Steel Festoon Poles around Courtyard + 8 Criss-Cross Catenary Strings (80+ Bulbs!)
    # -------------------------------------------------------------------------
    poles = [
        (-8.2, 5.2, 4.45),
        (8.2, 5.2, 4.45),
        (-8.2, -1.5, 4.35),
        (8.2, -1.5, 4.35),
        (-7.6, -8.4, 4.35),
        (7.6, -8.4, 4.35),
    ]
    for pi, (px, py, ph) in enumerate(poles):
        C.add_cylinder(f"FestoonPole_{pi}", (px, py, ph * 0.5), 0.055, ph, mat_steel, segments=8, parent=root)
        C.add_box(f"FestoonPlinth_{pi}", (px, py, 0.16), (0.34, 0.34, 0.32), mat_kerb, parent=root)

    festoon_runs = [
        (poles[0], poles[1], 0.45, 11),
        (poles[2], poles[3], 0.48, 11),
        (poles[4], poles[5], 0.45, 10),
        (poles[0], poles[3], 0.58, 12),  # criss-cross diagonal 1
        (poles[1], poles[2], 0.58, 12),  # criss-cross diagonal 2
        (poles[2], poles[5], 0.55, 11),  # criss-cross diagonal 3
        (poles[3], poles[4], 0.55, 11),  # criss-cross diagonal 4
        ((-4.8, 4.6, 3.85), (4.8, 4.6, 3.85), 0.30, 9),  # bar eaves string
    ]
    for fi, (p0, p1, sag, nbulbs) in enumerate(festoon_runs):
        C.add_catenary_cable_with_bulbs(
            f"FestoonString_{fi}", p0, p1, sag=sag,
            cable_mat=mat_cable, bulb_mat=mat_bulb_glow, socket_mat=mat_steel,
            n_segments=10, n_bulbs=nbulbs, parent=root,
        )

    # -------------------------------------------------------------------------
    # 6. Leaf-Card Jacaranda & Msasa Garden Trees framing Courtyard Corners
    # -------------------------------------------------------------------------
    C.add_leaf_card_tree("QOH_Jacaranda_NW", (-10.2, 8.2, 0.0), mat_bark, mat_jacaranda, height=6.6, canopy_radius=3.1, seed=501, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_NE", (10.2, 8.2, 0.0), mat_bark, mat_msasa, height=6.4, canopy_radius=2.9, seed=502, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_SW", (-10.4, -8.8, 0.0), mat_bark, mat_msasa, height=6.0, canopy_radius=2.7, seed=503, parent=root)
    C.add_leaf_card_tree("QOH_Jacaranda_SE", (10.4, -8.8, 0.0), mat_bark, mat_jacaranda, height=6.2, canopy_radius=2.8, seed=504, parent=root)


def main() -> None:
    args = parse_args()
    build_queen_of_hearts_market()
    C.export_glb(args.out)
    if args.preview:
        # Rich warm night-market Cycles AgX render showcasing criss-cross fairy lights & stalls!
        C.render_cycles_agx_preview(
            out_png=args.preview,
            cam_loc=(-2.6, -9.8, 5.4),
            target_loc=(0.3, 2.6, 2.0),
            lens=24.0,
            night_mode=True,
            samples=args.samples,
            extra_lights=[
                {"loc": (0.0, 4.2, 3.4), "energy": 680.0, "color": (1.0, 0.74, 0.36), "radius": 0.8},
                {"loc": (-4.5, -0.5, 3.6), "energy": 520.0, "color": (1.0, 0.76, 0.38), "radius": 0.9},
                {"loc": (4.5, -0.5, 3.6), "energy": 520.0, "color": (1.0, 0.76, 0.38), "radius": 0.9},
                {"loc": (0.0, -5.8, 3.6), "energy": 480.0, "color": (1.0, 0.74, 0.36), "radius": 0.8},
                {"loc": (-7.2, -3.5, 2.3), "energy": 280.0, "color": (1.0, 0.72, 0.34), "radius": 0.4},
                {"loc": (7.2, -2.5, 2.3), "energy": 280.0, "color": (1.0, 0.72, 0.34), "radius": 0.4},
                {"loc": (0.0, 6.2, 2.4), "energy": 360.0, "color": (1.0, 0.80, 0.46), "radius": 0.5},
            ],
        )


if __name__ == "__main__":
    main()
