"""LOC-08 Builder 3 (v2 Photorealistic): Highlands Park & Queen of Hearts Night Market (1 Hurworth Rd).
Exports: assets/models/highlands_loc08/queen_of_hearts_market.glb (strictly <= 2.2 MB)
Preview: 02_queen_of_hearts_night_market.png (1280x720 Cycles AgX, 36 samples, denoised, Harare twilight dusk)
"""
import argparse
import math
import os
import random
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import highlands_pbr_common as C


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--preview", default="")
    p.add_argument("--samples", type=int, default=48)
    return p.parse_args(argv)


def _bm_add_box(bm: bmesh.types.BMesh, loc: tuple, size: tuple, rot_eul: tuple = (0.0, 0.0, 0.0)) -> None:
    m = Matrix.Translation(loc) @ Euler(rot_eul).to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=m)


def _bm_add_cyl(
    bm: bmesh.types.BMesh, loc: tuple, r1: float, depth: float, r2: float | None = None,
    rot_eul: tuple = (0.0, 0.0, 0.0), segments: int = 8,
) -> None:
    m = Matrix.Translation(loc) @ Euler(rot_eul).to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm, cap_ends=True, cap_tris=False, segments=segments,
        radius1=r1, radius2=(r1 if r2 is None else r2), depth=depth, matrix=m,
    )


def _finish_batched_mesh(name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, parent: bpy.types.Object, uv_scale: float = 0.8, smooth: bool = False) -> bpy.types.Object:
    C._apply_box_uvs(bm, uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if smooth:
        for p in mesh.polygons:
            p.use_smooth = True
    obj.parent = parent
    return obj


def build_queen_of_hearts_market() -> dict:
    C.clear_scene()
    root = bpy.data.objects.new("QueenOfHeartsMarketRoot", None)
    bpy.context.collection.objects.link(root)

    # -------------------------------------------------------------------------
    # Photorealistic Harare Night Market PBR Materials
    # -------------------------------------------------------------------------
    mat_plaza = C.make_repo_pbr_mat(
        "MarketCourtyardSlabs", "harare_sidewalk_slabs", uv_scale=(2.4, 2.4, 1.0),
        albedo_file="plaza_albedo.jpg", normal_file="plaza_normal.jpg", rough_file="plaza_roughness.jpg",
        grade_rgb=(0.96, 0.92, 0.86), contrast=1.16, roughness_mult=0.92, normal_strength=0.95,
        tex_size=512, nrm_size=256,
    )
    mat_brick = C.make_repo_pbr_mat(
        "MarketWarmBrick", "facades/brick_terracotta", uv_scale=(1.5, 1.5, 1.0),
        contrast=1.14, roughness_mult=1.0, normal_strength=0.95, tex_size=512, nrm_size=256,
    )
    mat_kerb = C.make_repo_pbr_mat(
        "GardenPlanterKerb", "kerb_stone", uv_scale=(1.4, 1.4, 1.0),
        grade_rgb=(0.95, 0.91, 0.85), roughness_mult=1.05, normal_strength=0.80,
        tex_size=384, nrm_size=256, use_rough_map=False,
    )
    mat_lawn = C.make_repo_pbr_mat(
        "HurworthGardenLawn", "grass_highveld", uv_scale=(2.6, 2.6, 1.0),
        grade_rgb=(0.76, 1.48, 0.56), gamma=0.86, contrast=1.24, roughness_mult=1.12,
        normal_strength=0.95, tex_size=512, nrm_size=256, use_rough_map=False,
    )
    mat_boxwood = C.make_boxwood_hedge_mat(
        "QOH_BoxwoodHedge", dark_rgb=(0.06, 0.22, 0.04), bright_rgb=(0.30, 0.52, 0.09), seed=64,
    )
    mat_fountain_stone = C.make_repo_pbr_mat(
        "ClassicalFountainStone", "facades/sandstone", uv_scale=(1.2, 1.2, 1.0),
        grade_rgb=(1.12, 1.08, 0.98), lift_rgb=(0.08, 0.08, 0.06), gamma=0.92, contrast=1.16,
        roughness_mult=1.02, normal_strength=0.90, tex_size=384, nrm_size=256, use_rough_map=False,
    )
    mat_fountain_water = C.make_solid_pbr_mat(
        "FountainPoolWater", (0.14, 0.42, 0.48, 1.0), roughness=0.04, metallic=0.05,
        alpha=0.68, coat_weight=0.95,
    )
    mat_water_jet = C.make_solid_pbr_mat(
        "FountainWaterStream", (0.78, 0.92, 0.98, 1.0), roughness=0.08, alpha=0.45,
        emission=(0.55, 0.72, 0.85, 1.0), emission_strength=0.45,
    )
    mat_marquee_white = C.make_solid_pbr_mat(
        "StretchMarqueeWhite", (0.94, 0.92, 0.87, 1.0), roughness=0.72,
        emission=(1.0, 0.88, 0.68, 1.0), emission_strength=0.14,
    )
    mat_marquee_white.use_backface_culling = False
    mat_umbrella_navy = C.make_solid_pbr_mat("MarketUmbrellaNavy", (0.09, 0.11, 0.19, 1.0), roughness=0.80)
    mat_umbrella_navy.use_backface_culling = False
    mat_umbrella_cream = C.make_solid_pbr_mat("MarketUmbrellaCream", (0.90, 0.86, 0.78, 1.0), roughness=0.82)
    mat_umbrella_cream.use_backface_culling = False
    mat_galv_pole = C.make_solid_pbr_mat("UmbrellaGalvPole", (0.70, 0.73, 0.76, 1.0), roughness=0.28, metallic=0.88)
    mat_dark_brick = C.make_repo_pbr_mat(
        "PlanterDarkBrick", "facades/brick_terracotta", uv_scale=(1.8, 1.8, 1.0),
        grade_rgb=(0.48, 0.44, 0.42), contrast=1.18, roughness_mult=1.05, normal_strength=0.95,
        tex_size=384, nrm_size=256, use_rough_map=False,
    )
    mat_soil = C.make_repo_pbr_mat(
        "PlanterHarareSoil", "harare_earth", uv_scale=(2.4, 2.4, 1.0),
        grade_rgb=(0.88, 0.80, 0.72), roughness_mult=1.18, normal_strength=1.0,
        tex_size=256, nrm_size=256, use_rough_map=False,
    )

    # Real Aged Dark Timber Wood-Grain PBR (512px fibrous grain + normal + roughness=0.62 — NO glossy plastic!)
    mat_aged_timber = C.make_timber_plank_mat(
        "AgedDarkMarketTimber", base_rgb=(0.18, 0.11, 0.068), roughness=0.62, seed=41, planks=8, tex_size=512,
    )
    mat_reclaimed_wood = C.make_timber_plank_mat(
        "ReclaimedBarTimber", base_rgb=(0.26, 0.16, 0.095), roughness=0.60, seed=53, planks=6, tex_size=512,
    )
    mat_rattan = C.make_timber_plank_mat(
        "WovenRattanChair", base_rgb=(0.46, 0.34, 0.19), roughness=0.72, seed=79, planks=12, tex_size=256,
    )
    mat_terracotta = C.make_solid_pbr_mat("TerracottaPot", (0.52, 0.22, 0.12, 1.0), roughness=0.76)
    mat_iron = C.make_solid_pbr_mat("WroughtIronBlack", (0.045, 0.048, 0.055, 1.0), roughness=0.40, metallic=0.86)
    mat_corrugated = C.make_solid_pbr_mat("CorrugatedZincRoof", (0.28, 0.31, 0.34, 1.0), roughness=0.46, metallic=0.74)
    mat_brass = C.make_solid_pbr_mat("AgedBrassTap", (0.76, 0.56, 0.20, 1.0), roughness=0.24, metallic=0.94)
    mat_chrome = C.make_solid_pbr_mat("PolishedSteelChrome", (0.78, 0.81, 0.85, 1.0), roughness=0.18, metallic=0.96)
    mat_ceramic = C.make_solid_pbr_mat("CeramicPlateCream", (0.90, 0.87, 0.80, 1.0), roughness=0.22, coat_weight=0.5)
    mat_shona_stone = C.make_solid_pbr_mat("ShonaSerpentineStone", (0.09, 0.12, 0.10, 1.0), roughness=0.22, metallic=0.06, coat_weight=0.65)
    mat_charcoal = C.make_solid_pbr_mat("CharredFirewood", (0.06, 0.045, 0.038, 1.0), roughness=0.92)
    mat_chalkboard = C.make_chalkboard_mat("MarketChalkboard")
    mat_chalk_txt = C.make_solid_pbr_mat("ChalkWhiteText", (0.92, 0.90, 0.84, 1.0), roughness=0.78)

    # Canvas awnings & authentic Zimbabwean chitenge wax-print cloth stalls
    mat_awning_burg = C.make_solid_pbr_mat("CanvasBurgundy", (0.44, 0.09, 0.12, 1.0), roughness=0.86)
    mat_awning_ochre = C.make_solid_pbr_mat("CanvasOchre", (0.68, 0.42, 0.11, 1.0), roughness=0.86)
    mat_awning_teal = C.make_solid_pbr_mat("CanvasTeal", (0.09, 0.34, 0.32, 1.0), roughness=0.86)
    mat_awning_cream = C.make_solid_pbr_mat("CanvasCream", (0.86, 0.80, 0.68, 1.0), roughness=0.86)
    mat_chitenge1 = C.make_chitenge_fabric_mat("ChitengeOchreIndigo", (0.10, 0.16, 0.34), (0.86, 0.56, 0.10), (0.88, 0.22, 0.12), seed=11)
    mat_chitenge2 = C.make_chitenge_fabric_mat("ChitengeEmeraldGold", (0.08, 0.32, 0.22), (0.90, 0.72, 0.16), (0.76, 0.16, 0.18), seed=23)

    # Crystal-clear glassware & colorful backlit bar bottles!
    mat_glass = C.make_clear_glass_mat("MarketClearGlass", tint=(0.90, 0.96, 0.98, 1.0), alpha=0.14, roughness=0.04, ior=1.14)
    mat_btl_amber = C.make_solid_pbr_mat("BottleWhiskeyAmber", (0.68, 0.28, 0.04, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.72, 0.30, 0.04, 1.0), emission_strength=0.45)
    mat_btl_green = C.make_solid_pbr_mat("BottleCraftEmerald", (0.08, 0.52, 0.18, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.08, 0.55, 0.18, 1.0), emission_strength=0.38)
    mat_btl_ruby = C.make_solid_pbr_mat("BottleWineRuby", (0.58, 0.06, 0.12, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.65, 0.08, 0.14, 1.0), emission_strength=0.42)
    mat_btl_cobalt = C.make_solid_pbr_mat("BottleGinCobalt", (0.08, 0.26, 0.72, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.12, 0.34, 0.85, 1.0), emission_strength=0.45)

    # Warm 2200K lighting & backlit 3D typography materials!
    mat_cable = C.make_solid_pbr_mat("FestoonCableBlack", (0.025, 0.025, 0.03, 1.0), roughness=0.58)
    mat_bulb_2200k = C.make_solid_pbr_mat(
        "FestoonFilament2200K", (1.0, 0.80, 0.44, 1.0), roughness=0.10,
        emission=(1.0, 0.64, 0.22, 1.0), emission_strength=26.0,
    )
    mat_sign_gold_glow = C.make_solid_pbr_mat(
        "HeroSignBacklitGold", (1.0, 0.86, 0.54, 1.0), roughness=0.22, metallic=0.25,
        emission=(1.0, 0.74, 0.32, 1.0), emission_strength=5.8,
    )
    mat_sign_cream_glow = C.make_solid_pbr_mat(
        "SubSignBacklitCream", (0.98, 0.90, 0.72, 1.0), roughness=0.28,
        emission=(1.0, 0.80, 0.48, 1.0), emission_strength=3.6,
    )
    mat_shelf_led = C.make_solid_pbr_mat(
        "BarShelfWarmLED", (1.0, 0.84, 0.50, 1.0), roughness=0.15,
        emission=(1.0, 0.70, 0.28, 1.0), emission_strength=14.0,
    )
    mat_lantern_flame = C.make_solid_pbr_mat(
        "TableCandle2200K", (1.0, 0.78, 0.38, 1.0), roughness=0.15,
        emission=(1.0, 0.62, 0.18, 1.0), emission_strength=18.0,
    )
    mat_fire_ember = C.make_solid_pbr_mat(
        "FirePitGlowingEmbers", (1.0, 0.38, 0.06, 1.0), roughness=0.45,
        emission=(1.0, 0.34, 0.04, 1.0), emission_strength=20.0,
    )
    mat_heater_glow = C.make_solid_pbr_mat(
        "PatioHeaterRadiant", (1.0, 0.46, 0.10, 1.0), roughness=0.30,
        emission=(1.0, 0.42, 0.08, 1.0), emission_strength=16.0,
    )

    # Furrowed Bark PBR + Gnarled Jacaranda/Msasa & Potted Olive/Herb Planters!
    mat_bark = C.make_bark_pbr_mat("GardenFurrowedBark", base_rgb=(0.19, 0.14, 0.10), seed=51)
    mat_msasa = C.make_leaf_card_mat("MarketMsasaSprig", leaf_rgb=(0.10, 0.26, 0.09), highlight_rgb=(0.22, 0.38, 0.12), seed=61)
    mat_jacaranda = C.make_leaf_card_mat(
        "MarketJacarandaSprig", leaf_rgb=(0.10, 0.24, 0.10), highlight_rgb=(0.19, 0.32, 0.14),
        blossom_rgb=(0.48, 0.32, 0.80), seed=73,
    )
    mat_olive_herb = C.make_shrub_card_mat(
        "PottedOliveHerb", leaf_rgb=(0.16, 0.30, 0.14), flower_rgb=None, seed=91,
    )

    # -------------------------------------------------------------------------
    # 1. Queen of Hearts 2-Acre Garden Oasis Courtyard:
    #    Winding Grey-Tan Interlocking Brick Pathways Weaving Between Emerald Lawn Islands!
    #    (Central walkway X in [-1.5, +1.5] kept 100% clear & flat for Godot co-op walk-through!)
    # -------------------------------------------------------------------------
    C.add_box("GardenLawnBorder", (0.0, 0.0, -0.08), (27.6, 23.6, 0.16), mat_lawn, uv_scale=0.18, parent=root)
    C.add_box("CourtyardPlazaSlabs", (0.0, -0.4, 0.02), (22.0, 18.0, 0.05), mat_plaza, uv_scale=0.38, parent=root)

    def _add_lawn_island(iname: str, cx: float, cy: float, rx: float, ry: float, yaw: float = 0.0, segs: int = 20) -> None:
        """Organic rounded emerald lawn island edged with beveled cobble-stone kerb (matches real 1 Hurworth Rd!)."""
        for layer, (dr, h_z, z0, mat_l, uvs) in enumerate([
            (0.11, 0.075, 0.045, mat_kerb, 0.8),
            (0.0, 0.095, 0.055, mat_lawn, 0.32),
        ]):
            mesh = bpy.data.meshes.new(f"{iname}_{layer}")
            obj = bpy.data.objects.new(f"{iname}_{layer}", mesh)
            bpy.context.collection.objects.link(obj)
            bm = bmesh.new()
            bot_v, top_v = [], []
            for i in range(segs):
                a = (i / segs) * math.tau
                # Gentle natural bean/oval curve
                wob = 1.0 + 0.09 * math.sin(a * 2.0 + 0.5) + 0.05 * math.cos(a * 3.0)
                lx = math.cos(a) * (rx + dr) * wob
                ly = math.sin(a) * (ry + dr) * wob
                ca, sa = math.cos(yaw), math.sin(yaw)
                wx = cx + lx * ca - ly * sa
                wy = cy + lx * sa + ly * ca
                bot_v.append(bm.verts.new((wx, wy, z0 - h_z * 0.5)))
                top_v.append(bm.verts.new((wx, wy, z0 + h_z * 0.5)))
            bm.faces.new(top_v)
            for i in range(segs):
                ni = (i + 1) % segs
                f = bm.faces.new([bot_v[i], bot_v[ni], top_v[ni], top_v[i]])
                f.smooth = True
            C._apply_box_uvs(bm, uvs)
            bm.to_mesh(mesh)
            bm.free()
            obj.data.materials.append(mat_l)
            obj.parent = root

    # Manicured emerald green lawn islands flanking the winding brick pathway (strictly outside X in [-1.5, +1.5]!)
    _add_lawn_island("LawnIsland_ForegroundWest", -4.45, -6.55, 2.35, 1.95, yaw=0.22)
    _add_lawn_island("LawnIsland_ForegroundEast", 3.95, -5.85, 2.05, 1.48, yaw=-0.34)
    _add_lawn_island("LawnIsland_MidEast", 5.85, -1.65, 1.25, 1.65, yaw=0.15)

    # -------------------------------------------------------------------------
    # 1B. Signature Tiered Classical Stone Garden Fountain Ringed by Trimmed Boxwood Hedge!
    #     Positioned prominently at (-3.55, -1.85) — exact 1 Hurworth Rd focal landmark!
    # -------------------------------------------------------------------------
    fx_f, fy_f = -3.55, -1.85
    # Low circular classical stone fountain basin + molded coping rim + glowing water pool
    C.add_cylinder("Fountain_BasinWall", (fx_f, fy_f, 0.28), 1.18, 0.54, mat_fountain_stone, radius2=1.22, segments=20, parent=root)
    C.add_cylinder("Fountain_BasinRim", (fx_f, fy_f, 0.56), 1.28, 0.08, mat_fountain_stone, radius2=1.28, segments=20, parent=root)
    C.add_cylinder("Fountain_WaterPool", (fx_f, fy_f, 0.49), 1.06, 0.06, mat_fountain_water, segments=20, parent=root)
    # 3-Tier Fluted Classical Pedestal & Cascading Stone Bowls
    C.add_cylinder("Fountain_Pedestal1", (fx_f, fy_f, 0.78), 0.24, 0.56, mat_fountain_stone, radius2=0.16, segments=14, parent=root)
    C.add_cylinder("Fountain_Bowl1", (fx_f, fy_f, 1.12), 0.24, 0.18, mat_fountain_stone, radius2=0.68, segments=18, parent=root)
    C.add_cylinder("Fountain_Bowl1Water", (fx_f, fy_f, 1.19), 0.60, 0.03, mat_fountain_water, segments=16, parent=root)
    C.add_cylinder("Fountain_Pedestal2", (fx_f, fy_f, 1.44), 0.15, 0.46, mat_fountain_stone, radius2=0.11, segments=12, parent=root)
    C.add_cylinder("Fountain_Bowl2", (fx_f, fy_f, 1.70), 0.15, 0.14, mat_fountain_stone, radius2=0.42, segments=16, parent=root)
    C.add_cylinder("Fountain_Finial", (fx_f, fy_f, 1.92), 0.10, 0.30, mat_fountain_stone, radius2=0.04, segments=12, parent=root)
    # Subtle shimmering falling water streams around upper bowls
    for wi in range(6):
        wa = (wi / 6.0) * math.tau
        C.add_cylinder(
            f"Fountain_Stream1_{wi}", (fx_f + math.cos(wa) * 0.56, fy_f + math.sin(wa) * 0.56, 0.84),
            0.014, 0.66, mat_water_jet, radius2=0.008, segments=6, parent=root,
        )
        C.add_cylinder(
            f"Fountain_Stream2_{wi}", (fx_f + math.cos(wa + 0.5) * 0.34, fy_f + math.sin(wa + 0.5) * 0.34, 1.44),
            0.010, 0.50, mat_water_jet, radius2=0.006, segments=6, parent=root,
        )

    # Lush Trimmed Bright-Green Boxwood Hedge Ring snugly encircling the fountain (organic torus ring!)
    hedge_mesh = bpy.data.meshes.new("FountainBoxwoodHedgeRing")
    hedge_obj = bpy.data.objects.new("FountainBoxwoodHedgeRing", hedge_mesh)
    bpy.context.collection.objects.link(hedge_obj)
    bm_h = bmesh.new()
    rng_h = random.Random(404)
    n_ring, n_prof = 28, 10
    r_major = 1.42
    ring_loops = []
    for ir in range(n_ring):
        ang = (ir / n_ring) * math.tau
        ca, sa = math.cos(ang), math.sin(ang)
        loop_v = []
        # Rounded-top clipped boxwood hedge profile (0.44m wide x 0.44m tall)
        prof = [
            (-0.22, 0.02), (-0.23, 0.24), (-0.20, 0.40), (-0.10, 0.46),
            (0.0, 0.47), (0.10, 0.46), (0.20, 0.40), (0.23, 0.24), (0.22, 0.02), (0.0, 0.02),
        ]
        for dr_p, dz_p in prof:
            jitter_r = rng_h.uniform(-0.028, 0.028)
            jitter_z = rng_h.uniform(-0.024, 0.024) if dz_p > 0.1 else 0.0
            rr = r_major + dr_p + jitter_r
            loop_v.append(bm_h.verts.new((fx_f + ca * rr, fy_f + sa * rr, dz_p + jitter_z)))
        ring_loops.append(loop_v)
    for ir in range(n_ring):
        nir = (ir + 1) % n_ring
        for ip in range(n_prof):
            nip = (ip + 1) % n_prof
            f = bm_h.faces.new([ring_loops[ir][ip], ring_loops[nir][ip], ring_loops[nir][nip], ring_loops[ir][nip]])
            f.smooth = True
    C._apply_box_uvs(bm_h, 1.4)
    bm_h.to_mesh(hedge_mesh)
    bm_h.free()
    hedge_obj.data.materials.append(mat_boxwood)
    hedge_obj.parent = root

    # Low dark-brick raised planter borders holding Classical Stone Topiary Urns (from real QOH photo!)
    for pname, ploc, psize in [
        ("PlanterBorder_EastMid", (4.55, 0.45, 0.22), (3.4, 0.72, 0.44)),
        ("PlanterBorder_EastSouth", (5.45, -3.55, 0.22), (2.4, 0.72, 0.44)),
        ("PlanterBorder_WestBar", (-5.45, 2.35, 0.22), (2.2, 0.68, 0.44)),
    ]:
        C.add_box(pname, ploc, psize, mat_dark_brick, bevel=0.018, uv_scale=0.65, parent=root)
        C.add_box(f"{pname}_Cap", (ploc[0], ploc[1], ploc[2] + psize[2] * 0.5 + 0.03), (psize[0] + 0.08, psize[1] + 0.08, 0.06), mat_kerb, bevel=0.012, parent=root)

    for ui, (ux, uy, uz, usc) in enumerate([
        (3.35, 0.45, 0.47, 0.95),
        (5.75, 0.45, 0.47, 0.95),
        (4.85, -3.55, 0.47, 0.92),
        (-5.45, 2.35, 0.47, 0.96),
        (-2.85, -9.65, 0.04, 1.02),
        (2.85, -9.65, 0.04, 1.02),
    ]):
        C.add_topiary_urn(f"QOH_TopiaryUrn_{ui}", (ux, uy, uz), mat_fountain_stone, mat_boxwood, scale=usc, parent=root)

    # -------------------------------------------------------------------------
    # 1C. Iconic White Peaked Stretch Marquee Tent over West-North Open-Air Deck/Stage!
    #     Positioned cleanly at (-7.8, 6.4) (clear of CraftBar X>=-5.3 & Coffee Stall Y<=3.3)
    # -------------------------------------------------------------------------
    C.add_box("MarqueeStageDeck", (-7.8, 6.4, 0.14), (4.8, 4.6, 0.28), mat_aged_timber, uv_scale=0.38, parent=root)
    for si in range(2):
        C.add_box(f"MarqueeStep_{si}", (-7.8, 3.92 - si * 0.30, 0.20 - si * 0.10), (4.2, 0.32, 0.10), mat_aged_timber, bevel=0.01, parent=root)
    C.add_stretch_marquee(
        "QOH_WhiteStretchMarquee", (-7.8, 6.4, 0.28),
        size_x=5.2, size_y=5.2, eave_z=2.75, peak_z=5.15,
        mat_canvas=mat_marquee_white, mat_pole=mat_galv_pole,
        peaks=[(-0.85, 0.35, 5.15), (0.95, -0.35, 4.65)],
        parent=root,
    )
    # Low brick garden perimeter walls with beveled stone coping
    garden_walls = [
        ("GardenWall_North", (0.0, 10.6, 0.62), (24.0, 0.36, 1.24)),
        ("GardenWall_West", (-12.0, 0.0, 0.62), (0.36, 21.4, 1.24)),
        ("GardenWall_SouthW", (-7.8, -10.5, 0.55), (8.4, 0.36, 1.10)),
        ("GardenWall_SouthE", (7.8, -10.5, 0.55), (8.4, 0.36, 1.10)),
        ("GardenWall_EastN", (12.0, 6.2, 0.55), (0.36, 8.8, 1.10)),
        ("GardenWall_EastS", (12.0, -6.5, 0.55), (0.36, 8.0, 1.10)),
    ]
    for wname, wloc, wsize in garden_walls:
        C.add_box(wname, wloc, wsize, mat_brick, bevel=0.02, uv_scale=0.5, parent=root)
        C.add_box(f"{wname}_Cap", (wloc[0], wloc[1], wloc[2] + wsize[2] * 0.5 + 0.045), (wsize[0] + 0.08, wsize[1] + 0.08, 0.09), mat_kerb, bevel=0.015, parent=root)

    # Welcoming South Garden Entry Archway (clear X in [-3.2, +3.2])
    for ax in [-3.4, 3.4]:
        C.add_box(f"EntryArchPost_{ax:.1f}", (ax, -10.5, 1.95), (0.36, 0.36, 3.90), mat_brick, bevel=0.02, parent=root)
        C.add_box(f"EntryArchLanternCage_{ax:.1f}", (ax, -10.5, 4.10), (0.28, 0.28, 0.34), mat_iron, bevel=0.015, parent=root)
        C.add_cylinder(f"EntryArchLanternCore_{ax:.1f}", (ax, -10.5, 4.10), 0.08, 0.22, mat_lantern_flame, segments=8, parent=root)
    C.add_box("EntryArchBeam", (0.0, -10.5, 3.72), (7.4, 0.16, 0.22), mat_aged_timber, bevel=0.015, parent=root)

    # -------------------------------------------------------------------------
    # 2. North Hero Craft Bar Pavilion ("QUEEN OF HEARTS • 1 HURWORTH RD")
    #    Centered at X=0.0, Y=+6.6 (counter front at Y=+5.05 -> Godot Z=-5.05!)
    # -------------------------------------------------------------------------
    bx, by = 0.0, 6.6
    C.add_box("CraftBar_Deck", (bx, by, 0.12), (10.6, 4.5, 0.24), mat_aged_timber, uv_scale=0.38, parent=root)
    # Brick front bar base + thick aged-mukwa countertop + brass footrail
    C.add_box("CraftBar_BrickFront", (bx, by - 1.55, 0.64), (8.6, 0.58, 1.04), mat_brick, bevel=0.02, uv_scale=0.55, parent=root)
    C.add_box("CraftBar_CounterTop", (bx, by - 1.55, 1.20), (8.95, 0.90, 0.09), mat_reclaimed_wood, bevel=0.018, uv_scale=0.45, parent=root)
    C.add_cylinder("CraftBar_BrassFootrail", (bx, by - 1.98, 0.26), 0.024, 8.4, mat_brass, rot=(0, math.radians(90), 0), segments=8, parent=root)
    for fx in [-3.8, -1.9, 0.0, 1.9, 3.8]:
        C.add_box(f"FootrailBracket_{fx:.1f}", (fx, by - 1.91, 0.26), (0.04, 0.16, 0.04), mat_brass, parent=root)

    # Back-bar warm brick wall, timber cabinet & 3 glowing backlit bottle shelves packed with 54 colorful bottles!
    C.add_box("CraftBar_BackWall", (bx, by + 1.68, 1.82), (10.0, 0.30, 3.45), mat_brick, uv_scale=0.5, parent=root)
    C.add_box("CraftBar_BackCounter", (bx, by + 1.15, 0.58), (8.8, 0.70, 0.92), mat_aged_timber, bevel=0.02, parent=root)

    # Batched colorful liquor & craft-beer bottles across 3 glowing back-bar shelves!
    bm_bottles = [bmesh.new() for _ in range(4)]  # amber, green, ruby, cobalt
    bm_caps = bmesh.new()
    rng_btl = random.Random(707)
    for si, sz in enumerate([1.42, 1.96, 2.50]):
        C.add_box(f"BackBarShelf_{si}", (bx, by + 1.32, sz), (8.2, 0.34, 0.05), mat_reclaimed_wood, bevel=0.008, parent=root)
        # Warm glowing LED backlight strip tucked along shelf rear!
        C.add_box(f"BackBarShelfLED_{si}", (bx, by + 1.48, sz + 0.045), (8.0, 0.04, 0.035), mat_shelf_led, parent=root)
        for bi in range(13):
            btl_x = (bx - 3.70) + bi * 0.61 + rng_btl.uniform(-0.04, 0.04)
            btl_y = by + 1.28 + rng_btl.uniform(-0.05, 0.05)
            h_body = rng_btl.uniform(0.18, 0.27)
            rad = rng_btl.uniform(0.034, 0.048)
            bm_c = bm_bottles[(bi * 3 + si) % 4]
            # Bottle body + tapered shoulder + slender neck
            _bm_add_cyl(bm_c, (btl_x, btl_y, sz + 0.025 + h_body * 0.5), rad, h_body, rad * 0.96, segments=5)
            _bm_add_cyl(bm_c, (btl_x, btl_y, sz + 0.025 + h_body + 0.06), rad * 0.75, 0.12, rad * 0.34, segments=5)
            _bm_add_cyl(bm_caps, (btl_x, btl_y, sz + 0.025 + h_body + 0.132), rad * 0.38, 0.024, segments=4)

    for cname, bm_b, mat_b in [
        ("BarBottles_Amber", bm_bottles[0], mat_btl_amber),
        ("BarBottles_Emerald", bm_bottles[1], mat_btl_green),
        ("BarBottles_Ruby", bm_bottles[2], mat_btl_ruby),
        ("BarBottles_Cobalt", bm_bottles[3], mat_btl_cobalt),
    ]:
        _finish_batched_mesh(cname, bm_b, mat_b, root, uv_scale=2.0, smooth=True)
    _finish_batched_mesh("BarBottleCaps", bm_caps, mat_brass, root, uv_scale=2.0, smooth=True)

    # Craft-Beer & Cocktail Tap Tower (4 curved brass taps + drip tray) + Espresso Machine + Hanging Glass Rack
    C.add_box("TapTowerBase", (-1.5, by - 1.44, 1.44), (0.68, 0.16, 0.42), mat_brass, bevel=0.015, parent=root)
    C.add_box("TapDripTray", (-1.5, by - 1.56, 1.255), (0.76, 0.22, 0.03), mat_chrome, parent=root)
    for ti, tx in enumerate([-1.74, -1.58, -1.42, -1.26]):
        C.add_cylinder(f"CraftTapSpout_{ti}", (tx, by - 1.54, 1.58), 0.016, 0.14, mat_chrome, rot=(math.radians(55), 0, 0), segments=8, parent=root)
        C.add_cylinder(f"CraftTapHandle_{ti}", (tx, by - 1.48, 1.72), 0.018, 0.16, mat_reclaimed_wood, rot=(math.radians(-18), 0, 0), segments=8, parent=root)
    # Stainless & brass dual-group espresso machine + stacked mugs
    C.add_box("BarEspressoBody", (2.4, by + 1.10, 1.28), (0.82, 0.54, 0.48), mat_chrome, bevel=0.025, parent=root)
    C.add_box("BarEspressoTrim", (2.4, by + 0.82, 1.38), (0.78, 0.05, 0.16), mat_brass, parent=root)
    for mi in range(4):
        C.add_cylinder(f"EspressoCup_{mi}", (2.15 + mi * 0.16, by + 1.10, 1.56), 0.045, 0.08, mat_ceramic, segments=8, parent=root)
    # Overhead black-iron wine glass rack hanging over front bar counter
    C.add_box("BarGlassRackFrame", (0.2, by - 1.52, 2.75), (3.8, 0.65, 0.04), mat_iron, parent=root)
    for rx in [-1.5, 1.9]:
        C.add_cylinder(f"BarGlassRackRod_{rx:.1f}", (rx, by - 1.52, 3.22), 0.014, 0.92, mat_iron, segments=6, parent=root)

    # Chalkboard Menu Boards flanking the craft bar!
    for ch_name, ch_x, ch_lines in [
        ("BarMenuLeft", -4.45, ("CRAFT BEERS", "ZIM PILSNER", "HIGHVELD IPA")),
        ("BarMenuRight", 4.45, ("COCKTAILS", "MARULA SOUR", "VUMBA ESPRESSO")),
    ]:
        C.add_box(f"{ch_name}_Frame", (ch_x, by - 1.82, 2.22), (0.98, 0.06, 1.28), mat_reclaimed_wood, bevel=0.012, parent=root)
        C.add_box(f"{ch_name}_Slate", (ch_x, by - 1.85, 2.22), (0.86, 0.02, 1.16), mat_chalkboard, fit_uv=True, parent=root)
        for li, ltxt in enumerate(ch_lines):
            C.add_3d_text(
                f"{ch_name}_Txt_{li}", ltxt, (ch_x, by - 1.87, 2.55 - li * 0.28),
                mat_sign_cream_glow if li == 0 else mat_chalk_txt,
                size=0.095 if li == 0 else 0.068, extrude=0.004,
                font_path=C.FONT_SANS_BOLD, resolution=1, bevel=0.0, parent=root,
            )

    # Slim Realistic Timber Bar Pavilion Posts, Pitched Corrugated Roof & HERO 3D TTF SIGNBOARD!
    for px in [-4.95, -1.65, 1.65, 4.95]:
        C.add_box(f"BarPostF_{px:.1f}", (px, by - 1.85, 1.92), (0.16, 0.16, 3.64), mat_aged_timber, bevel=0.012, parent=root)
        C.add_box(f"BarPostB_{px:.1f}", (px, by + 1.85, 1.76), (0.16, 0.16, 3.32), mat_aged_timber, bevel=0.012, parent=root)
    C.add_box("BarRoofSlope", (bx, by, 3.68), (11.0, 5.0, 0.11), mat_corrugated, rot=(math.radians(-6.0), 0, 0), bevel=0.012, parent=root)
    C.add_box("BarRoofFascia", (bx, by - 2.40, 3.84), (11.0, 0.12, 0.26), mat_aged_timber, bevel=0.012, parent=root)

    # HERO SIGN: Reclaimed Timber Plank Backboard + Aged Brass & Black Iron Frame + 3D Extruded DejaVuSerif-Bold Backlit Lettering!
    sign_y = by - 2.48
    sign_z = 4.42
    C.add_box("QOH_SignIronFrame", (bx, sign_y + 0.02, sign_z), (6.58, 0.12, 1.40), mat_iron, bevel=0.015, parent=root)
    C.add_box("QOH_SignBrassTrimT", (bx, sign_y - 0.04, sign_z + 0.66), (6.46, 0.06, 0.045), mat_brass, bevel=0.006, parent=root)
    C.add_box("QOH_SignBrassTrimB", (bx, sign_y - 0.04, sign_z - 0.66), (6.46, 0.06, 0.045), mat_brass, bevel=0.006, parent=root)
    C.add_box("QOH_SignTimberBoard", (bx, sign_y - 0.02, sign_z), (6.32, 0.08, 1.18), mat_aged_timber, uv_scale=0.35, parent=root)
    # Real 3D extruded DejaVuSerif-Bold warm backlit lettering: "QUEEN OF HEARTS"
    C.add_3d_text(
        "QOH_Title_3D", "QUEEN OF HEARTS", (bx, sign_y - 0.09, sign_z + 0.20),
        mat_sign_gold_glow, size=0.48, extrude=0.032, font_path=C.FONT_SERIF_BOLD,
        space_char=1.06, resolution=2, bevel=0.002, parent=root,
    )
    # Real 3D extruded DejaVuSans-Bold warm subtitle: "1 HURWORTH RD · HIGHLANDS"
    C.add_3d_text(
        "QOH_Sub_3D", "1 HURWORTH RD · HIGHLANDS", (bx, sign_y - 0.08, sign_z - 0.28),
        mat_sign_cream_glow, size=0.22, extrude=0.020, font_path=C.FONT_SANS_BOLD,
        space_char=1.08, resolution=1, bevel=0.0, parent=root,
    )
    # 3 Curved Black-Iron Gooseneck Spotlights illuminating the Hero Signboard!
    for gx in [-2.15, 0.0, 2.15]:
        C.add_tube_between(f"SignGooseneckArm1_{gx:.1f}", (gx, sign_y, sign_z + 0.66), (gx, sign_y - 0.55, sign_z + 0.88), 0.016, mat_iron, segments=6, parent=root)
        C.add_tube_between(f"SignGooseneckArm2_{gx:.1f}", (gx, sign_y - 0.55, sign_z + 0.88), (gx, sign_y - 0.68, sign_z + 0.72), 0.016, mat_iron, segments=6, parent=root)
        C.add_cylinder(f"SignSpotlightShade_{gx:.1f}", (gx, sign_y - 0.66, sign_z + 0.64), 0.11, 0.14, mat_iron, radius2=0.035, rot=(math.radians(28), 0, 0), segments=10, parent=root)
        C.add_cylinder(f"SignSpotlightBulb_{gx:.1f}", (gx, sign_y - 0.64, sign_z + 0.60), 0.045, 0.06, mat_bulb_2200k, segments=8, parent=root)

    # 5 Detailed Bar Stools (4 splayed iron legs, footrest ring, contoured wood seat, curved slatted backrest!)
    bm_stool_iron = bmesh.new()
    bm_stool_wood = bmesh.new()
    for si in range(5):
        sx = -3.2 + si * 1.6
        sy = by - 2.48
        _bm_add_cyl(bm_stool_wood, (sx, sy, 0.78), 0.19, 0.045, 0.19, segments=12)
        # 4 splayed legs + footrest ring
        for la in [0.6, 2.54, 3.74, 5.68]:
            lx0, ly0 = sx + math.cos(la) * 0.14, sy + math.sin(la) * 0.14
            lx1, ly1 = sx + math.cos(la) * 0.21, sy + math.sin(la) * 0.21
            _bm_add_cyl(bm_stool_iron, ((lx0 + lx1) * 0.5, (ly0 + ly1) * 0.5, 0.39), 0.014, 0.78, 0.014, rot_eul=(-(ly1 - ly0) * 0.6, (lx1 - lx0) * 0.6, 0), segments=6)
        _bm_add_cyl(bm_stool_iron, (sx, sy, 0.28), 0.19, 0.018, 0.19, segments=12)
        # Low curved backrest posts + timber rail
        for rx_off in (-0.13, 0.13):
            _bm_add_cyl(bm_stool_iron, (sx + rx_off, sy - 0.18, 0.94), 0.012, 0.32, 0.012, segments=6)
        _bm_add_box(bm_stool_wood, (sx, sy - 0.19, 1.07), (0.34, 0.035, 0.10))
    _finish_batched_mesh("BarStools_IronFrames", bm_stool_iron, mat_iron, root, uv_scale=1.0, smooth=True)
    _finish_batched_mesh("BarStools_WoodSeats", bm_stool_wood, mat_reclaimed_wood, root, uv_scale=0.6, smooth=True)

    # -------------------------------------------------------------------------
    # 3. 4 Vibrant Artisan Market Stalls (Canvas Awnings, 3D Signs, Chitenge Fabrics, Shona Sculptures!)
    # -------------------------------------------------------------------------
    def build_market_stall(
        sname: str, loc: tuple, yaw: float, title: str, subtitle: str,
        awning_mat: bpy.types.Material, is_curio: bool = False,
    ) -> None:
        st = bpy.data.objects.new(sname, None)
        bpy.context.collection.objects.link(st)
        st.location = loc
        st.rotation_euler = (0.0, 0.0, yaw)
        st.parent = root
        C.add_box(f"{sname}_Base", (0.0, 0.0, 0.08), (4.2, 2.6, 0.16), mat_aged_timber, uv_scale=0.45, parent=st)
        C.add_box(f"{sname}_Back", (0.0, 1.18, 1.48), (4.0, 0.12, 2.68), mat_corrugated, parent=st)
        C.add_box(f"{sname}_Counter", (0.0, -0.82, 0.58), (3.8, 0.72, 0.96), mat_reclaimed_wood, bevel=0.018, uv_scale=0.45, parent=st)
        C.add_box(f"{sname}_CounterTop", (0.0, -0.82, 1.09), (3.96, 0.88, 0.07), mat_aged_timber, bevel=0.015, uv_scale=0.45, parent=st)
        for px in [-1.92, 1.92]:
            for py in [-1.12, 1.12]:
                C.add_box(f"{sname}_Post_{px:.1f}_{py:.1f}", (px, py, 1.48), (0.12, 0.12, 2.82), mat_aged_timber, parent=st)
        # Sloped canvas awning with draped front valance flap
        C.add_box(f"{sname}_Awning", (0.0, -0.14, 2.92), (4.55, 3.15, 0.07), awning_mat, rot=(math.radians(-11.0), 0, 0), bevel=0.015, parent=st)
        C.add_box(f"{sname}_Valance", (0.0, -1.68, 2.52), (4.55, 0.04, 0.24), awning_mat, parent=st)
        # Rustic dark-timber fascia board with crisp 3D extruded DejaVuSans-Bold lettering!
        C.add_box(f"{sname}_SignBoard", (0.0, -1.66, 3.04), (3.35, 0.06, 0.68), mat_aged_timber, bevel=0.01, parent=st)
        C.add_3d_text(
            f"{sname}_SignTitle", title, (0.0, -1.71, 3.14), mat_sign_gold_glow,
            size=0.22, extrude=0.016, font_path=C.FONT_SANS_BOLD, resolution=1, bevel=0.0, parent=st,
        )
        C.add_3d_text(
            f"{sname}_SignSub", subtitle, (0.0, -1.70, 2.86), mat_sign_cream_glow,
            size=0.11, extrude=0.010, font_path=C.FONT_SANS_BOLD, resolution=1, bevel=0.0, parent=st,
        )
        # Back stock shelf + artisan merchandise (chitenge cloth bolts, Shona stone sculptures, glass pastry display)
        C.add_box(f"{sname}_Shelf", (0.0, 0.85, 1.56), (3.6, 0.42, 0.05), mat_reclaimed_wood, parent=st)
        if is_curio:
            # Vibrant folded Zimbabwean chitenge fabric rolls & Shona serpentine sculptures!
            for fi in range(6):
                fx = -1.45 + fi * 0.56
                fmat = mat_chitenge1 if fi % 2 == 0 else mat_chitenge2
                C.add_cylinder(f"{sname}_ChitengeRoll_{fi}", (fx, 0.86, 1.78), 0.09, 0.42, fmat, rot=(0, 0, fi * 0.3), segments=10, parent=st)
            # Carved Shona stone busts on front counter
            for si_s, sx_s in enumerate([-0.95, 0.35, 1.15]):
                C.add_cylinder(f"{sname}_ShonaSculpt_{si_s}", (sx_s, -0.78, 1.32), 0.11, 0.38, mat_shona_stone, radius2=0.07, segments=10, parent=st)
            # Draped chitenge table runner hanging down counter front
            C.add_box(f"{sname}_ChitengeDrape", (0.0, -1.20, 0.78), (2.2, 0.03, 0.62), mat_chitenge1, fit_uv=True, parent=st)
        else:
            for gi in range(5):
                gx = -1.35 + gi * 0.68
                C.add_box(f"{sname}_Goods_{gi}", (gx, 0.85, 1.75), (0.34, 0.26, 0.32), mat_ceramic if gi % 2 == 0 else mat_brass, bevel=0.015, parent=st)
            C.add_box(f"{sname}_GlassDisplay", (-0.85, -0.78, 1.36), (1.15, 0.56, 0.46), mat_glass, parent=st)
            for ci in range(3):
                C.add_cylinder(f"{sname}_DisplayPlate_{ci}", (-1.15 + ci * 0.30, -0.78, 1.18), 0.10, 0.04, mat_ceramic, segments=10, parent=st)
        # Dual warm hanging Edison pendant bulbs inside each stall
        for lx in (-0.95, 0.95):
            C.add_cylinder(f"{sname}_LampCord_{lx:.1f}", (lx, -0.58, 2.66), 0.008, 0.42, mat_cable, segments=5, parent=st)
            C.add_cylinder(f"{sname}_LampBulb_{lx:.1f}", (lx, -0.58, 2.40), 0.055, 0.10, mat_bulb_2200k, segments=8, parent=st)

    build_market_stall("Stall_VumbaCoffee", (-8.8, 1.2, 0.0), math.radians(-90.0), "VUMBA COFFEE", "ARTISAN ROAST & PASTRY", mat_awning_burg, is_curio=False)
    build_market_stall("Stall_HighveldBraai", (-8.8, -4.6, 0.0), math.radians(-90.0), "HIGHVELD GRILL", "BILTONG & CRAFT PLATES", mat_awning_ochre, is_curio=False)
    build_market_stall("Stall_HararePrints", (8.8, 2.2, 0.0), math.radians(90.0), "HARARE PRINTS", "CHITENGE & SHONA ART", mat_awning_teal, is_curio=True)
    build_market_stall("Stall_ZimVinylPA", (8.8, -4.4, 0.0), math.radians(90.0), "ZIM VINYL & ART", "HIGHLANDS NIGHT SESSIONS", mat_awning_cream, is_curio=True)

    # -------------------------------------------------------------------------
    # 4. Slim Open-Air Vine-Draped Timber Pergola Framing (Open center sightline!)
    #    Placed cleanly on West & East courtyard flanks at X = ±5.4, Z = 3.85m
    # -------------------------------------------------------------------------
    vine_pts = []
    for sx in (-5.4, 5.4):
        for sy in (-5.2, 1.8):
            C.add_box(f"GardenPost_{sx:.0f}_{sy:.0f}", (sx, sy, 1.92), (0.13, 0.13, 3.84), mat_aged_timber, bevel=0.01, parent=root)
        # Slim longitudinal tie beam connecting the two flanking posts (open center sightline!)
        C.add_box(f"GardenSideBeam_{sx:.0f}", (sx, -1.7, 3.88), (0.11, 7.6, 0.14), mat_aged_timber, bevel=0.01, parent=root)
        for vy in (-4.4, -2.6, -0.8, 1.0):
            vine_pts.append((sx, vy, 3.55))
    C.add_shrub_cluster("PergolaClimbingVines", vine_pts, mat_msasa, radius=0.58, height=0.68, seed=142, parent=root)

    # -------------------------------------------------------------------------
    # 5. Photorealistic Café/Bistro Tables w/ Navy & Cream Market Umbrellas, Wine Glasses & Candle Lanterns!
    #    Clear central walkway X in [-1.5, +1.5] strictly preserved for Godot co-op walk-through!
    # -------------------------------------------------------------------------
    table_coords = [
        (-2.85, 1.45), (3.15, 1.95),
        (2.85, -1.55), (5.25, -5.05),
        (-6.25, -3.15), (4.65, -8.15),
    ]
    # Crisp Navy-Charcoal & Cream Market Umbrellas shading garden café tables (matches 1 Hurworth Rd photo!)
    umbrella_specs = [
        ("QOH_Umbrella_Navy1", (3.25, -2.15, 0.04), mat_umbrella_navy, 1.55, 2.52, 0.18),
        ("QOH_Umbrella_Navy2", (3.55, 2.10, 0.04), mat_umbrella_navy, 1.50, 2.48, -0.22),
        ("QOH_Umbrella_Navy3", (5.25, -5.45, 0.04), mat_umbrella_navy, 1.58, 2.55, 0.35),
        ("QOH_Umbrella_Cream1", (-3.15, 1.75, 0.04), mat_umbrella_cream, 1.45, 2.46, -0.10),
    ]
    for uname, uloc, umat, urad, uh, uyaw in umbrella_specs:
        C.add_market_umbrella(uname, uloc, umat, mat_galv_pole, mat_kerb, radius=urad, height=uh, sides=8, yaw=uyaw, parent=root)
    bm_tbl_wood = bmesh.new()
    bm_tbl_iron = bmesh.new()
    bm_chair_iron = bmesh.new()
    bm_chair_rattan = bmesh.new()
    bm_wine_glass = bmesh.new()
    bm_plates = bmesh.new()
    bm_lantern_core = bmesh.new()

    for ti, (tx, ty) in enumerate(table_coords):
        # Rounded dark-wood bistro tabletop + cast-iron pedestal + ornate tripod base
        _bm_add_cyl(bm_tbl_wood, (tx, ty, 0.76), 0.62, 0.045, 0.62, segments=16)
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.39), 0.036, 0.70, 0.036, segments=10)
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.035), 0.32, 0.05, 0.14, segments=12)

        # Hurricane glass candle lantern at center of table
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.795), 0.075, 0.025, 0.075, segments=10)
        _bm_add_cyl(bm_wine_glass, (tx, ty, 0.895), 0.068, 0.18, 0.064, segments=10)
        _bm_add_cyl(bm_lantern_core, (tx, ty, 0.865), 0.036, 0.10, 0.032, segments=8)
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.99), 0.072, 0.018, 0.052, segments=10)

        # Stemmed wine glasses & ceramic sharing plates on each table!
        for gi, ga in enumerate([0.65, 3.80]):
            gx = tx + math.cos(ga) * 0.34
            gy = ty + math.sin(ga) * 0.34
            # Wine glass foot + stem + goblet bowl
            _bm_add_cyl(bm_wine_glass, (gx, gy, 0.79), 0.034, 0.008, 0.034, segments=8)
            _bm_add_cyl(bm_wine_glass, (gx, gy, 0.845), 0.006, 0.10, 0.006, segments=6)
            _bm_add_cyl(bm_wine_glass, (gx, gy, 0.935), 0.024, 0.095, 0.042, segments=10)
            # Ceramic plate beside glass
            px_p = tx + math.cos(ga - 0.65) * 0.36
            py_p = ty + math.sin(ga - 0.65) * 0.36
            _bm_add_cyl(bm_plates, (px_p, py_p, 0.795), 0.12, 0.018, 0.135, segments=12)

        # 3 Realistic Woven & Slatted Bistro Chairs around each table (4 splayed curved legs + slatted curved backrest!)
        chair_angles = [math.radians(40 + ti * 18), math.radians(165 + ti * 18), math.radians(280 + ti * 18)]
        for ang in chair_angles:
            chx = tx + math.cos(ang) * 0.90
            chy = ty + math.sin(ang) * 0.90
            ca, sa = math.cos(ang), math.sin(ang)
            # Local chair basis: outward radial = (ca, sa), tangent = (-sa, ca)
            # Contoured rounded woven-rattan seat
            _bm_add_cyl(bm_chair_rattan, (chx, chy, 0.46), 0.22, 0.036, 0.22, segments=8)
            _bm_add_cyl(bm_chair_iron, (chx, chy, 0.44), 0.225, 0.022, 0.225, segments=8)
            # 4 slender slightly-splayed wrought-iron legs!
            for lx_l, ly_l in [(-0.15, -0.15), (0.15, -0.15), (-0.15, 0.15), (0.15, 0.15)]:
                # Top of leg under seat -> bottom splayed outward
                wx0 = chx + ca * lx_l - sa * ly_l
                wy0 = chy + sa * lx_l + ca * ly_l
                wx1 = chx + ca * (lx_l * 1.28) - sa * (ly_l * 1.28)
                wy1 = chy + sa * (lx_l * 1.28) + ca * (ly_l * 1.28)
                mid_x, mid_y = (wx0 + wx1) * 0.5, (wy0 + wy1) * 0.5
                tilt_x = -(wy1 - wy0) * 1.8
                tilt_y = (wx1 - wx0) * 1.8
                _bm_add_cyl(bm_chair_iron, (mid_x, mid_y, 0.225), 0.012, 0.45, 0.011, rot_eul=(tilt_x, tilt_y, 0.0), segments=5)
            # 2 curved-back upright iron stiles + 3 horizontal woven/slatted backrest rails!
            for s_side in (-0.17, 0.17):
                bx_s = chx + ca * 0.20 - sa * s_side
                by_s = chy + sa * 0.20 + ca * s_side
                _bm_add_cyl(bm_chair_iron, (bx_s, by_s, 0.67), 0.012, 0.44, 0.011, rot_eul=(-sa * 0.14, ca * 0.14, 0.0), segments=4)
            for slat_z in (0.61, 0.73, 0.85):
                sx_a = chx + ca * (0.22 + (slat_z - 0.55) * 0.14)
                sy_a = chy + sa * (0.22 + (slat_z - 0.55) * 0.14)
                _bm_add_box(bm_chair_rattan, (sx_a, sy_a, slat_z), (0.024, 0.36, 0.056), rot_eul=(0.0, 0.0, ang))

    _finish_batched_mesh("BistroTables_WoodTops", bm_tbl_wood, mat_reclaimed_wood, root, uv_scale=0.5, smooth=True)
    _finish_batched_mesh("BistroTables_IronBases", bm_tbl_iron, mat_iron, root, uv_scale=1.0, smooth=True)
    _finish_batched_mesh("WovenChairs_IronLegs", bm_chair_iron, mat_iron, root, uv_scale=1.0, smooth=True)
    _finish_batched_mesh("WovenChairs_SlattedSeats", bm_chair_rattan, mat_rattan, root, uv_scale=0.8, smooth=True)
    _finish_batched_mesh("TableGlassware_WineAndLanterns", bm_wine_glass, mat_glass, root, uv_scale=2.0, smooth=True)
    _finish_batched_mesh("TableCeramicPlates", bm_plates, mat_ceramic, root, uv_scale=2.0, smooth=True)
    _finish_batched_mesh("TableLanternFlames", bm_lantern_core, mat_lantern_flame, root, uv_scale=2.0, smooth=True)

    # -------------------------------------------------------------------------
    # 6. Brick Courtyard Fire-Pit, Tall Patio Mushroom Heaters & Potted Olive/Herb Planters!
    # -------------------------------------------------------------------------
    # Circular brick fire-pit at (-6.0, -0.3) — glowing warmly in courtyard (clear of fountain at -3.55,-1.85)!
    fpx, fpy = -6.2, -0.35
    C.add_cylinder("CourtyardFirePit_BrickRing", (fpx, fpy, 0.28), 0.78, 0.52, mat_brick, radius2=0.76, segments=18, uv_scale=0.6, parent=root)
    C.add_cylinder("CourtyardFirePit_Coping", (fpx, fpy, 0.56), 0.84, 0.07, mat_kerb, radius2=0.84, segments=18, parent=root)
    C.add_cylinder("CourtyardFirePit_EmberBed", (fpx, fpy, 0.44), 0.56, 0.14, mat_fire_ember, segments=14, parent=root)
    # Crossed charred firewood logs over glowing embers
    for li, la in enumerate([0.2, 1.35, 2.45, 3.85]):
        C.add_cylinder(
            f"FirePitLog_{li}", (fpx + math.cos(la) * 0.10, fpy + math.sin(la) * 0.10, 0.56),
            0.055, 0.68, mat_charcoal, rot=(math.radians(72), 0.0, la), segments=7, parent=root,
        )

    # 2 Tall Stainless/Black Patio Mushroom Heaters glowing warm amber!
    for hi, (hx, hy) in enumerate([(-5.2, 3.2), (5.2, -0.8)]):
        C.add_cylinder(f"PatioHeater_Base_{hi}", (hx, hy, 0.44), 0.24, 0.88, mat_iron, radius2=0.18, segments=12, parent=root)
        C.add_cylinder(f"PatioHeater_Pole_{hi}", (hx, hy, 1.42), 0.036, 1.15, mat_chrome, segments=10, parent=root)
        C.add_cylinder(f"PatioHeater_Emitter_{hi}", (hx, hy, 2.08), 0.12, 0.28, mat_heater_glow, segments=12, parent=root)
        C.add_cylinder(f"PatioHeater_Hood_{hi}", (hx, hy, 2.28), 0.42, 0.14, mat_chrome, radius2=0.06, segments=14, parent=root)

    # Potted Terracotta Olive & Herb Planters around courtyard, bar deck & stall fronts!
    planter_coords = [
        (-5.1, 4.4), (5.1, 4.4), (-6.3, 1.8), (6.3, 1.8),
        (-6.2, -4.2), (6.2, -4.2), (-2.9, -9.6), (2.9, -9.6),
    ]
    herb_centers = []
    for pi, (plx, ply) in enumerate(planter_coords):
        C.add_cylinder(f"TerracottaPot_{pi}", (plx, ply, 0.28), 0.26, 0.56, mat_terracotta, radius2=0.34, segments=12, parent=root)
        C.add_cylinder(f"TerracottaSoil_{pi}", (plx, ply, 0.54), 0.30, 0.05, mat_soil, segments=10, parent=root)
        herb_centers.append((plx, ply, 0.54))
    C.add_shrub_cluster("PottedOliveHerbSprays", herb_centers, mat_olive_herb, radius=0.46, height=0.72, seed=95, parent=root)

    # PA Audio Amplifier & Mixer Deck near East Vinyl Stall (S07_01 Tendai PA Relay link preserved!)
    C.add_box("PA_SpeakerStackL", (6.2, 4.8, 0.72), (0.62, 0.54, 1.38), mat_iron, bevel=0.02, parent=root)
    C.add_box("PA_SpeakerStackR", (6.2, 2.8, 0.72), (0.62, 0.54, 1.38), mat_iron, bevel=0.02, parent=root)
    C.add_box("PA_MixerConsole", (6.5, 3.8, 0.95), (0.72, 1.15, 0.24), mat_iron, bevel=0.015, parent=root)

    # -------------------------------------------------------------------------
    # 7. Overhead Criss-Cross Warm 2200K Filament Festoon Fairy-Light Strings!
    # -------------------------------------------------------------------------
    poles = [
        (-8.2, 5.2, 4.65), (8.2, 5.2, 4.65),
        (-8.2, -1.5, 4.55), (8.2, -1.5, 4.55),
        (-7.6, -8.4, 4.55), (7.6, -8.4, 4.55),
    ]
    for pi, (px, py, ph) in enumerate(poles):
        C.add_cylinder(f"FestoonPole_{pi}", (px, py, ph * 0.5), 0.05, ph, mat_iron, segments=8, parent=root)
        C.add_box(f"FestoonPlinth_{pi}", (px, py, 0.16), (0.32, 0.32, 0.32), mat_kerb, parent=root)

    festoon_runs = [
        (poles[0], poles[1], 0.42, 12),
        (poles[2], poles[3], 0.46, 12),
        (poles[4], poles[5], 0.44, 11),
        (poles[0], poles[3], 0.55, 13),
        (poles[1], poles[2], 0.55, 13),
        (poles[2], poles[5], 0.52, 12),
        (poles[3], poles[4], 0.52, 12),
        ((-4.9, 4.4, 3.80), (4.9, 4.4, 3.80), 0.28, 10),  # bar eaves string
    ]
    for fi, (p0, p1, sag, nbulbs) in enumerate(festoon_runs):
        C.add_catenary_cable_with_bulbs(
            f"FestoonString_{fi}", p0, p1, sag=sag,
            cable_mat=mat_cable, bulb_mat=mat_bulb_2200k, socket_mat=mat_iron,
            n_segments=12, n_bulbs=nbulbs, parent=root,
        )

    # -------------------------------------------------------------------------
    # 8. Towering Mature Crooked-Bark Harare Garden Trees framing Courtyard (7.4m - 9.2m!)
    # -------------------------------------------------------------------------
    C.add_leaf_card_tree("QOH_Jacaranda_NW", (-10.2, 8.6, 0.0), mat_bark, mat_jacaranda, height=8.6, canopy_radius=3.6, seed=501, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_NE", (10.0, 8.4, 0.0), mat_bark, mat_msasa, height=9.0, canopy_radius=3.8, seed=502, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_SW", (-10.4, -8.8, 0.0), mat_bark, mat_msasa, height=7.6, canopy_radius=3.2, seed=503, parent=root)
    C.add_leaf_card_tree("QOH_Jacaranda_SE", (10.4, -8.4, 0.0), mat_bark, mat_jacaranda, height=8.2, canopy_radius=3.5, seed=504, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_EastCanopy", (10.6, 0.8, 0.0), mat_bark, mat_msasa, height=8.8, canopy_radius=3.7, seed=505, parent=root)

    return {"mat_bark": mat_bark, "mat_msasa": mat_msasa, "mat_jacaranda": mat_jacaranda, "mat_lawn": mat_lawn}


def add_preview_twilight_surround(mats: dict) -> None:
    """Preview-only grounded Highlands garden surround & silhouette treeline (added AFTER GLB export)."""
    sur = bpy.data.objects.new("PreviewNightMarketSurround", None)
    bpy.context.collection.objects.link(sur)
    C.add_box("TwilightGroundExtend", (0.0, 4.0, -0.18), (150.0, 150.0, 0.14), mats["mat_lawn"], uv_scale=0.14, parent=sur)
    # Distant dark Highlands Msasa & Jacaranda tree silhouettes along the glowing amber dusk horizon!
    for idx, (tx, ty, th, tr, is_jac) in enumerate([
        (-18.0, 16.0, 8.4, 3.8, True),
        (-6.0, 19.5, 7.8, 3.6, False),
        (7.5, 19.0, 8.2, 3.7, True),
        (19.0, 15.0, 8.0, 3.5, False),
        (-19.5, 2.0, 7.6, 3.3, False),
        (19.5, 1.0, 7.8, 3.4, True),
    ]):
        C.add_leaf_card_tree(
            f"DuskBgTree_{idx}", (tx, ty, 0.0), mats["mat_bark"],
            mats["mat_jacaranda"] if is_jac else mats["mat_msasa"],
            height=th, canopy_radius=tr, seed=910 + idx, parent=sur,
        )


def main() -> None:
    args = parse_args()
    mats = build_queen_of_hearts_market()
    C.export_glb(args.out)
    if args.preview:
        add_preview_twilight_surround(mats)
        C.render_cycles_agx_preview(
            out_png=args.preview,
            cam_loc=(-0.2, -10.5, 2.55),
            target_loc=(-0.45, 2.5, 2.15),
            lens=23.5,
            night_mode=True,
            samples=args.samples,
            res_x=1280,
            res_y=720,
            exposure=0.65,
            extra_lights=[
                # Hero Craft Bar warm interior & bottle shelf backlight
                {"loc": (0.0, 7.6, 2.35), "energy": 560.0, "color": (1.0, 0.72, 0.30), "radius": 0.65},
                {"loc": (-2.6, 5.2, 2.6), "energy": 360.0, "color": (1.0, 0.74, 0.34), "radius": 0.55},
                {"loc": (2.6, 5.2, 2.6), "energy": 360.0, "color": (1.0, 0.74, 0.34), "radius": 0.55},
                # White Stretch Marquee warm glowing interior wash!
                {"loc": (-7.8, 6.4, 3.3), "energy": 560.0, "color": (1.0, 0.82, 0.50), "radius": 0.90},
                # Gooseneck spotlight pools washing the 3D "QUEEN OF HEARTS" timber-and-brass signboard!
                {"loc": (-1.8, 3.5, 4.9), "energy": 240.0, "color": (1.0, 0.78, 0.38), "radius": 0.25},
                {"loc": (1.8, 3.5, 4.9), "energy": 240.0, "color": (1.0, 0.78, 0.38), "radius": 0.25},
                # Classical Tiered Stone Fountain & Boxwood Hedge gentle warm + aqua uplight!
                {"loc": (-3.55, -1.85, 0.95), "energy": 140.0, "color": (0.72, 0.90, 1.0), "radius": 0.30},
                {"loc": (-3.1, -3.6, 2.1), "energy": 220.0, "color": (1.0, 0.78, 0.42), "radius": 0.50},
                # Overhead warm 2200K festoon canopy & umbrella bounce lights
                {"loc": (-3.6, 0.4, 3.8), "energy": 420.0, "color": (1.0, 0.70, 0.30), "radius": 0.9},
                {"loc": (3.4, 0.2, 3.8), "energy": 440.0, "color": (1.0, 0.70, 0.30), "radius": 0.9},
                {"loc": (3.2, -2.1, 1.85), "energy": 180.0, "color": (1.0, 0.74, 0.34), "radius": 0.35},
                {"loc": (0.2, -5.8, 3.6), "energy": 420.0, "color": (1.0, 0.76, 0.38), "radius": 0.95},
                # Brick fire-pit warm orange flicker glow & patio heater glow
                {"loc": (-6.2, -0.35, 0.95), "energy": 260.0, "color": (1.0, 0.44, 0.10), "radius": 0.35},
                {"loc": (5.2, -0.8, 2.05), "energy": 160.0, "color": (1.0, 0.52, 0.14), "radius": 0.30},
                # Flanking artisan stalls interior warm pendant lights
                {"loc": (-7.4, 1.2, 2.4), "energy": 240.0, "color": (1.0, 0.74, 0.34), "radius": 0.45},
                {"loc": (-7.4, -4.6, 2.4), "energy": 240.0, "color": (1.0, 0.72, 0.32), "radius": 0.45},
                {"loc": (7.4, 2.2, 2.4), "energy": 240.0, "color": (1.0, 0.74, 0.36), "radius": 0.45},
                {"loc": (7.4, -4.4, 2.4), "energy": 240.0, "color": (1.0, 0.74, 0.34), "radius": 0.45},
            ],
        )


if __name__ == "__main__":
    main()
