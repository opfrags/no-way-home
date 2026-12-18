"""LOC-08 Builder 3 (v3 FP-07 AAA Photogrammetry & NITE-01 Visual Target):
Highlands Park & Queen of Hearts Night Market (1 Hurworth Rd).
Exports: assets/models/highlands_loc08/queen_of_hearts_market.glb (strictly <= 2.38 MB)
Preview: 02_queen_of_hearts_night_market.png (1280x720 Cycles AgX, 56 samples, denoised,
         harare_twilight.hdr Southern African dusk + Compositor FOG_GLOW bokeh + DoF)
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

HDRI_TWILIGHT = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/hdri_fp07/harare_twilight.hdr"


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--preview", default="")
    p.add_argument("--samples", type=int, default=56)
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


def _finish_batched_mesh(
    name: str, bm: bmesh.types.BMesh, mat: bpy.types.Material, parent: bpy.types.Object,
    uv_scale: float = 0.8, smooth: bool = False,
) -> bpy.types.Object:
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


def _add_water_arc_jet(
    bm: bmesh.types.BMesh, p_start: Vector, p_end: Vector, arch_h: float,
    r0: float = 0.011, r1: float = 0.007, steps: int = 7,
) -> None:
    """Append a graceful parabolic sparkling water stream arc into bm."""
    pts = []
    rads = []
    for i in range(steps + 1):
        t = i / steps
        p = p_start.lerp(p_end, t)
        p.z += 4.0 * arch_h * t * (1.0 - t)
        pts.append(p)
        rads.append(r0 * (1.0 - t) + r1 * t)
    C._bm_add_tapered_limb(bm, pts, rads, segments=5, uv_v_scale=1.2)


def build_queen_of_hearts_market() -> dict:
    C.clear_scene()
    root = bpy.data.objects.new("QueenOfHeartsMarketRoot", None)
    bpy.context.collection.objects.link(root)

    # -------------------------------------------------------------------------
    # REAL CC0 PolyHaven Scanned Photogrammetry PBR Materials (384/256/128!)
    # -------------------------------------------------------------------------
    # Worn interlocking courtyard pavers with realistic evening sheen variation
    mat_plaza = C.make_polyhaven_pbr_mat(
        "MarketCourtyardSlabs", "pavers_interlock", uv_scale=(1.55, 1.55, 1.0),
        grade_rgb=(0.82, 0.78, 0.73), gamma=1.08, contrast=1.22,
        roughness_mult=0.68, roughness_bias=-0.04, normal_strength=1.20,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Real scanned Zimbabwean warm red clay masonry brick
    mat_brick = C.make_polyhaven_pbr_mat(
        "MarketWarmBrick", "brick_red", uv_scale=(1.25, 1.25, 1.0),
        grade_rgb=(0.94, 0.86, 0.80), contrast=1.18, weather_streaks=0.18,
        roughness_mult=0.95, normal_strength=1.18,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Dark weathered brick paving for raised garden planter borders
    mat_dark_brick = C.make_polyhaven_pbr_mat(
        "PlanterDarkBrick", "brick_paving", uv_scale=(1.4, 1.4, 1.0),
        grade_rgb=(0.56, 0.52, 0.49), contrast=1.20,
        roughness_mult=0.92, normal_strength=1.10,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Real carved ashlar stone for coping kerbs & steps
    mat_kerb = C.make_polyhaven_pbr_mat(
        "GardenPlanterKerb", "stone_ashlar", uv_scale=(1.1, 1.1, 1.0),
        grade_rgb=(0.88, 0.84, 0.77), contrast=1.16, weather_streaks=0.20,
        roughness_mult=0.95, normal_strength=1.05,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Carved weathered mossy limestone for the signature 1 Hurworth Rd tiered fountain!
    mat_fountain_stone = C.make_polyhaven_pbr_mat(
        "ClassicalFountainStone", "stone_ashlar", uv_scale=(1.35, 1.35, 1.0),
        grade_rgb=(0.90, 0.87, 0.78), gamma=0.98, contrast=1.26,
        weather_streaks=0.28, moss_tint=0.45,
        roughness_mult=0.78, normal_strength=1.28,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Lush real scanned leafy lawn grass
    mat_lawn = C.make_polyhaven_pbr_mat(
        "HurworthGardenLawn", "grass_lawn", uv_scale=(1.8, 1.8, 1.0),
        grade_rgb=(0.74, 1.16, 0.56), gamma=0.94, contrast=1.22,
        roughness_mult=1.04, normal_strength=1.15,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Dark recessed core + ragged fine alpha-cutout boxwood leaf cards (kills cylinder hedge!)
    mat_boxwood_core = C.make_solid_pbr_mat("QOH_BoxwoodCore", (0.03, 0.11, 0.022, 1.0), roughness=0.88)
    mat_boxwood_cards = C.make_boxwood_leaf_card_mat(
        "QOH_BoxwoodLeafSprig", dark_rgb=(0.04, 0.15, 0.028), bright_rgb=(0.24, 0.44, 0.075),
        floral_rgb=(0.96, 0.94, 0.80), seed=164,
    )
    # Deep shimmering reflective fountain pool water & delicate sparkling falling arcs
    mat_fountain_water = C.make_solid_pbr_mat(
        "FountainPoolWater", (0.04, 0.16, 0.20, 1.0), roughness=0.025, metallic=0.08,
        alpha=0.76, coat_weight=1.0,
    )
    mat_water_jet = C.make_solid_pbr_mat(
        "FountainWaterStream", (0.86, 0.94, 1.0, 1.0), roughness=0.04, alpha=0.48,
        coat_weight=1.0, emission=(0.72, 0.82, 0.92, 1.0), emission_strength=0.65,
    )

    # Real scanned weathered dark mukwa/aged timber & reclaimed wood planks!
    mat_aged_timber = C.make_polyhaven_pbr_mat(
        "AgedDarkMarketTimber", "wood_weathered", uv_scale=(1.1, 1.1, 1.0),
        grade_rgb=(0.56, 0.43, 0.32), gamma=1.12, contrast=1.20,
        roughness_mult=0.88, normal_strength=1.25,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    mat_reclaimed_wood = C.make_polyhaven_pbr_mat(
        "ReclaimedBarTimber", "wood_weathered", uv_scale=(1.25, 1.25, 1.0),
        grade_rgb=(0.86, 0.68, 0.50), gamma=1.04, contrast=1.18,
        roughness_mult=0.76, normal_strength=1.18,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Real scanned corrugated galvanized/painted iron for stall & bar roofs
    mat_corrugated = C.make_polyhaven_pbr_mat(
        "CorrugatedZincRoof", "corrugated_metal", uv_scale=(1.6, 1.6, 1.0),
        grade_rgb=(0.48, 0.51, 0.54), contrast=1.22,
        roughness_mult=0.78, normal_strength=1.35, metallic=0.74,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Real scanned gnarled tree bark (zero procedural stripe bark!)
    mat_bark = C.make_polyhaven_pbr_mat(
        "GardenFurrowedBark", "bark_furrowed", uv_scale=(1.5, 1.5, 1.0),
        grade_rgb=(0.70, 0.60, 0.52), contrast=1.22,
        roughness_mult=1.02, normal_strength=1.35,
        tex_size=384, nrm_size=256, rgh_size=128,
    )
    # Real woven fabric normal+roughness on umbrellas, stretch marquee & market awnings! (shared roughness map!)
    mat_marquee_white = C.make_polyhaven_pbr_mat(
        "StretchMarqueeWhite", "fabric_upholstery", uv_scale=(4.0, 4.0, 1.0),
        fallback_color=(0.92, 0.88, 0.80, 1.0), roughness_mult=0.94, normal_strength=0.45,
        nrm_size=256, rgh_size=128, double_sided=True,
    )
    bsdf_mq = mat_marquee_white.node_tree.nodes.get("Principled BSDF")
    bsdf_mq.inputs["Emission Color"].default_value = (1.0, 0.80, 0.52, 1.0)
    bsdf_mq.inputs["Emission Strength"].default_value = 0.22

    mat_umbrella_navy = C.make_polyhaven_pbr_mat(
        "MarketUmbrellaNavy", "fabric_upholstery", uv_scale=(3.5, 3.5, 1.0),
        fallback_color=(0.08, 0.10, 0.17, 1.0), roughness_mult=0.94, normal_strength=0.65,
        nrm_size=256, rgh_size=128, double_sided=True,
    )
    mat_umbrella_cream = C.make_polyhaven_pbr_mat(
        "MarketUmbrellaCream", "fabric_upholstery", uv_scale=(3.5, 3.5, 1.0),
        fallback_color=(0.86, 0.81, 0.72, 1.0), roughness_mult=0.94, normal_strength=0.65,
        nrm_size=256, rgh_size=128, double_sided=True,
    )
    mat_awning_burg = C.make_polyhaven_pbr_mat(
        "CanvasBurgundy", "fabric_upholstery", uv_scale=(3.2, 3.2, 1.0),
        fallback_color=(0.38, 0.08, 0.10, 1.0), roughness_mult=0.94, normal_strength=0.65,
        nrm_size=256, rgh_size=128, double_sided=True,
    )
    mat_awning_ochre = C.make_polyhaven_pbr_mat(
        "CanvasOchre", "fabric_upholstery", uv_scale=(3.2, 3.2, 1.0),
        fallback_color=(0.62, 0.36, 0.10, 1.0), roughness_mult=0.94, normal_strength=0.65,
        nrm_size=256, rgh_size=128, double_sided=True,
    )
    mat_awning_teal = C.make_polyhaven_pbr_mat(
        "CanvasTeal", "fabric_upholstery", uv_scale=(3.2, 3.2, 1.0),
        fallback_color=(0.08, 0.28, 0.26, 1.0), roughness_mult=0.94, normal_strength=0.65,
        nrm_size=256, rgh_size=128, double_sided=True,
    )
    mat_awning_cream = C.make_polyhaven_pbr_mat(
        "CanvasCream", "fabric_upholstery", uv_scale=(3.2, 3.2, 1.0),
        fallback_color=(0.80, 0.72, 0.58, 1.0), roughness_mult=0.94, normal_strength=0.65,
        nrm_size=256, rgh_size=128, double_sided=True,
    )

    mat_soil = C.make_solid_pbr_mat("PlanterHarareSoil", (0.20, 0.14, 0.10, 1.0), roughness=0.92)
    mat_rattan = C.make_polyhaven_pbr_mat(
        "WovenRattanChair", "wood_parquet", uv_scale=(2.4, 2.4, 1.0),
        grade_rgb=(0.78, 0.58, 0.34), contrast=1.18, roughness_mult=0.92, normal_strength=1.0,
        tex_size=192, nrm_size=128, use_rough_map=False,
    )

    mat_galv_pole = C.make_solid_pbr_mat("UmbrellaGalvPole", (0.64, 0.67, 0.70, 1.0), roughness=0.30, metallic=0.88)
    mat_terracotta = C.make_solid_pbr_mat("TerracottaPot", (0.48, 0.20, 0.11, 1.0), roughness=0.76)
    mat_iron = C.make_solid_pbr_mat("WroughtIronBlack", (0.04, 0.043, 0.050, 1.0), roughness=0.38, metallic=0.88)
    mat_brass = C.make_solid_pbr_mat("AgedBrassTap", (0.74, 0.54, 0.20, 1.0), roughness=0.26, metallic=0.94)
    mat_chrome = C.make_solid_pbr_mat("PolishedSteelChrome", (0.76, 0.79, 0.83, 1.0), roughness=0.18, metallic=0.96)
    mat_ceramic = C.make_solid_pbr_mat("CeramicPlateCream", (0.88, 0.84, 0.76, 1.0), roughness=0.22, coat_weight=0.5)
    mat_shona_stone = C.make_solid_pbr_mat("ShonaSerpentineStone", (0.08, 0.11, 0.09, 1.0), roughness=0.20, metallic=0.06, coat_weight=0.75)
    mat_charcoal = C.make_solid_pbr_mat("CharredFirewood", (0.04, 0.032, 0.026, 1.0), roughness=0.94)
    mat_chalkboard = C.make_chalkboard_mat("MarketChalkboard")
    mat_chalk_txt = C.make_solid_pbr_mat("ChalkWhiteText", (0.92, 0.89, 0.82, 1.0), roughness=0.78)

    mat_chitenge1 = C.make_chitenge_fabric_mat("ChitengeOchreIndigo", (0.10, 0.16, 0.34), (0.86, 0.56, 0.10), (0.88, 0.22, 0.12), seed=11)
    mat_chitenge2 = C.make_chitenge_fabric_mat("ChitengeEmeraldGold", (0.08, 0.32, 0.22), (0.90, 0.72, 0.16), (0.76, 0.16, 0.18), seed=23)

    # Crystal-clear glassware & colorful backlit bar bottles
    mat_glass = C.make_clear_glass_mat("MarketClearGlass", tint=(0.90, 0.96, 0.98, 1.0), alpha=0.14, roughness=0.04, ior=1.14)
    mat_btl_amber = C.make_solid_pbr_mat("BottleWhiskeyAmber", (0.68, 0.28, 0.04, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.82, 0.34, 0.05, 1.0), emission_strength=0.65)
    mat_btl_green = C.make_solid_pbr_mat("BottleCraftEmerald", (0.08, 0.52, 0.18, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.08, 0.58, 0.20, 1.0), emission_strength=0.52)
    mat_btl_ruby = C.make_solid_pbr_mat("BottleWineRuby", (0.58, 0.06, 0.12, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.72, 0.08, 0.14, 1.0), emission_strength=0.55)
    mat_btl_cobalt = C.make_solid_pbr_mat("BottleGinCobalt", (0.08, 0.26, 0.72, 1.0), roughness=0.08, coat_weight=0.95, emission=(0.12, 0.36, 0.88, 1.0), emission_strength=0.55)

    # Warm 2200K Amber Filament Lighting & Backlit 3D Typography (drives FOG_GLOW bokeh halos!)
    mat_cable = C.make_solid_pbr_mat("FestoonCableBlack", (0.025, 0.025, 0.03, 1.0), roughness=0.58)
    mat_bulb_2200k = C.make_solid_pbr_mat(
        "FestoonFilament2200K", (1.0, 0.72, 0.30, 1.0), roughness=0.08,
        emission=(1.0, 0.56, 0.14, 1.0), emission_strength=34.0,
    )
    mat_sign_gold_glow = C.make_solid_pbr_mat(
        "HeroSignBacklitGold", (1.0, 0.84, 0.48, 1.0), roughness=0.22, metallic=0.25,
        emission=(1.0, 0.70, 0.24, 1.0), emission_strength=6.5,
    )
    mat_sign_cream_glow = C.make_solid_pbr_mat(
        "SubSignBacklitCream", (0.98, 0.88, 0.68, 1.0), roughness=0.28,
        emission=(1.0, 0.76, 0.40, 1.0), emission_strength=4.2,
    )
    mat_shelf_led = C.make_solid_pbr_mat(
        "BarShelfWarmLED", (1.0, 0.78, 0.36, 1.0), roughness=0.15,
        emission=(1.0, 0.64, 0.20, 1.0), emission_strength=18.0,
    )
    mat_lantern_flame = C.make_solid_pbr_mat(
        "TableCandle2200K", (1.0, 0.72, 0.28, 1.0), roughness=0.15,
        emission=(1.0, 0.54, 0.12, 1.0), emission_strength=26.0,
    )
    mat_fire_ember = C.make_solid_pbr_mat(
        "FirePitGlowingEmbers", (1.0, 0.32, 0.04, 1.0), roughness=0.45,
        emission=(1.0, 0.28, 0.03, 1.0), emission_strength=28.0,
    )
    mat_fire_flame = C.make_solid_pbr_mat(
        "FirePitFlameCore", (1.0, 0.55, 0.10, 1.0), roughness=0.20, alpha=0.82,
        emission=(1.0, 0.45, 0.06, 1.0), emission_strength=24.0,
    )
    mat_heater_glow = C.make_solid_pbr_mat(
        "PatioHeaterRadiant", (1.0, 0.42, 0.08, 1.0), roughness=0.30,
        emission=(1.0, 0.38, 0.06, 1.0), emission_strength=20.0,
    )

    # Mature Jacaranda & Msasa Foliage + Flowering Garden Borders
    mat_msasa = C.make_leaf_card_mat("MarketMsasaSprig", leaf_rgb=(0.08, 0.23, 0.07), highlight_rgb=(0.19, 0.36, 0.10), seed=61)
    mat_jacaranda = C.make_leaf_card_mat(
        "MarketJacarandaSprig", leaf_rgb=(0.08, 0.21, 0.09), highlight_rgb=(0.16, 0.30, 0.12),
        blossom_rgb=(0.48, 0.30, 0.84), seed=73,
    )
    mat_olive_herb = C.make_shrub_card_mat(
        "PottedOliveHerb", leaf_rgb=(0.12, 0.28, 0.11), flower_rgb=None, seed=91,
    )
    mat_garden_flower = C.make_shrub_card_mat(
        "CourtyardAgapanthus", leaf_rgb=(0.08, 0.25, 0.08), flower_rgb=(0.42, 0.42, 0.88), seed=97,
    )
    mat_boug = C.make_shrub_card_mat(
        "CourtyardBougainvillea", leaf_rgb=(0.08, 0.24, 0.07), flower_rgb=(0.78, 0.14, 0.44), seed=103,
    )

    # -------------------------------------------------------------------------
    # 1. Queen of Hearts 2-Acre Garden Oasis Courtyard:
    #    Winding Interlocking Brick Pathways Weaving Between Emerald Lawn Islands!
    #    (Central walkway X in [-1.5, +1.5] kept 100% clear & flat for Godot co-op walk-through!)
    # -------------------------------------------------------------------------
    C.add_box("GardenLawnBorder", (0.0, 0.0, -0.08), (27.6, 23.6, 0.16), mat_lawn, uv_scale=0.22, parent=root)
    C.add_box("CourtyardPlazaSlabs", (0.0, -0.4, 0.02), (22.0, 18.0, 0.05), mat_plaza, uv_scale=0.45, parent=root)

    def _add_lawn_island(iname: str, cx: float, cy: float, rx: float, ry: float, yaw: float = 0.0, segs: int = 22) -> None:
        """Organic rounded emerald lawn island edged with beveled ashlar kerb (matches real 1 Hurworth Rd!)."""
        for layer, (dr, h_z, z0, mat_l, uvs) in enumerate([
            (0.11, 0.075, 0.045, mat_kerb, 0.85),
            (0.0, 0.095, 0.055, mat_lawn, 0.36),
        ]):
            mesh = bpy.data.meshes.new(f"{iname}_{layer}")
            obj = bpy.data.objects.new(f"{iname}_{layer}", mesh)
            bpy.context.collection.objects.link(obj)
            bm = bmesh.new()
            bot_v, top_v = [], []
            for i in range(segs):
                a = (i / segs) * math.tau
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

    # Manicured emerald lawn islands flanking the winding brick pathway (strictly outside X in [-1.5, +1.5]!)
    _add_lawn_island("LawnIsland_ForegroundWest", -4.45, -6.55, 2.35, 1.95, yaw=0.22)
    _add_lawn_island("LawnIsland_ForegroundEast", 3.95, -5.85, 2.05, 1.48, yaw=-0.34)
    _add_lawn_island("LawnIsland_MidEast", 5.85, -1.65, 1.25, 1.65, yaw=0.15)

    # Lush flowering garden borders softening the lawn island edges & courtyard flanks
    border_flowers = [
        (-5.8, -6.8, 0.09), (-5.2, -7.8, 0.09), (-3.6, -7.9, 0.09),
        (4.8, -6.6, 0.09), (5.5, -5.8, 0.09), (6.4, -1.6, 0.09), (6.1, -2.5, 0.09),
        (-5.6, -2.6, 0.05), (-6.8, -1.8, 0.05), (6.5, 0.45, 0.45),
    ]
    C.add_shrub_cluster("LawnBorderFlowers", border_flowers, mat_garden_flower, radius=0.46, height=0.58, seed=211, parent=root)
    boug_borders = [
        (-6.2, -6.0, 0.09), (5.4, -6.8, 0.09), (-6.6, 3.6, 0.06), (6.6, 4.2, 0.06),
        (-4.5, -9.8, 0.06), (4.5, -9.8, 0.06),
    ]
    C.add_shrub_cluster("LawnBorderBougainvillea", boug_borders, mat_boug, radius=0.56, height=0.78, seed=223, parent=root)

    # -------------------------------------------------------------------------
    # 1B. Signature Carved Weathered Stone Tiered Fountain + Rippled Water + Sparkling Arcs
    #     Ringed by Lush Organic Leafy Boxwood Hedge! (Exact 1 Hurworth Rd landmark!)
    # -------------------------------------------------------------------------
    fx_f, fy_f = -3.55, -1.85
    # Stepped carved limestone basin plinth, fluted wall, molded cornice coping & rippled dark-aqua pool
    C.add_cylinder("Fountain_PlinthStep", (fx_f, fy_f, 0.08), 1.30, 0.14, mat_fountain_stone, radius2=1.26, segments=24, uv_scale=0.95, parent=root)
    C.add_cylinder("Fountain_BasinWall", (fx_f, fy_f, 0.34), 1.18, 0.46, mat_fountain_stone, radius2=1.22, segments=24, uv_scale=1.05, parent=root)
    C.add_cylinder("Fountain_BasinBead", (fx_f, fy_f, 0.54), 1.25, 0.05, mat_fountain_stone, radius2=1.25, segments=24, uv_scale=1.1, parent=root)
    C.add_cylinder("Fountain_BasinRim", (fx_f, fy_f, 0.60), 1.30, 0.09, mat_fountain_stone, radius2=1.28, segments=24, uv_scale=1.1, parent=root)
    C.add_cylinder("Fountain_WaterPool", (fx_f, fy_f, 0.53), 1.09, 0.04, mat_fountain_water, segments=24, parent=root)
    # 3-Tier Carved Classical Pedestal & Cascading Limestone Bowls with molded lips
    C.add_cylinder("Fountain_PedestalBase", (fx_f, fy_f, 0.64), 0.32, 0.24, mat_fountain_stone, radius2=0.22, segments=16, uv_scale=1.2, parent=root)
    C.add_cylinder("Fountain_Pedestal1", (fx_f, fy_f, 0.90), 0.21, 0.38, mat_fountain_stone, radius2=0.15, segments=14, uv_scale=1.2, parent=root)
    C.add_cylinder("Fountain_Bowl1Under", (fx_f, fy_f, 1.13), 0.20, 0.16, mat_fountain_stone, radius2=0.66, segments=20, uv_scale=1.1, parent=root)
    C.add_cylinder("Fountain_Bowl1Rim", (fx_f, fy_f, 1.23), 0.69, 0.06, mat_fountain_stone, radius2=0.70, segments=20, uv_scale=1.2, parent=root)
    C.add_cylinder("Fountain_Bowl1Water", (fx_f, fy_f, 1.24), 0.62, 0.025, mat_fountain_water, segments=18, parent=root)
    C.add_cylinder("Fountain_Pedestal2", (fx_f, fy_f, 1.48), 0.15, 0.44, mat_fountain_stone, radius2=0.10, segments=12, uv_scale=1.3, parent=root)
    C.add_cylinder("Fountain_Bowl2Under", (fx_f, fy_f, 1.72), 0.14, 0.12, mat_fountain_stone, radius2=0.40, segments=18, uv_scale=1.2, parent=root)
    C.add_cylinder("Fountain_Bowl2Rim", (fx_f, fy_f, 1.80), 0.43, 0.05, mat_fountain_stone, radius2=0.44, segments=18, uv_scale=1.2, parent=root)
    C.add_cylinder("Fountain_Bowl2Water", (fx_f, fy_f, 1.81), 0.36, 0.02, mat_fountain_water, segments=16, parent=root)
    C.add_cylinder("Fountain_Finial", (fx_f, fy_f, 2.00), 0.11, 0.34, mat_fountain_stone, radius2=0.035, segments=12, uv_scale=1.3, parent=root)

    # Graceful parabolic sparkling water arcs arching from finial & both bowls into the pool!
    bm_jets = bmesh.new()
    for wi in range(6):
        wa = (wi / 6.0) * math.tau
        ca, sa = math.cos(wa), math.sin(wa)
        _add_water_arc_jet(
            bm_jets,
            Vector((fx_f + ca * 0.04, fy_f + sa * 0.04, 2.15)),
            Vector((fx_f + ca * 0.28, fy_f + sa * 0.28, 1.82)),
            arch_h=0.14, r0=0.008, r1=0.005, steps=4,
        )
        _add_water_arc_jet(
            bm_jets,
            Vector((fx_f + ca * 0.40, fy_f + sa * 0.40, 1.80)),
            Vector((fx_f + ca * 0.56, fy_f + sa * 0.56, 1.24)),
            arch_h=0.06, r0=0.010, r1=0.006, steps=4,
        )
        _add_water_arc_jet(
            bm_jets,
            Vector((fx_f + ca * 0.67, fy_f + sa * 0.67, 1.22)),
            Vector((fx_f + ca * 0.90, fy_f + sa * 0.90, 0.53)),
            arch_h=0.07, r0=0.012, r1=0.008, steps=5,
        )
    _finish_batched_mesh("Fountain_SparklingWaterArcs", bm_jets, mat_water_jet, root, uv_scale=1.0, smooth=True)

    # LUSH ORGANIC BOXWOOD HEDGE RING: Dark recessed core + 300 varied-angle fine boxwood leaf cards!
    C.add_organic_boxwood_hedge_ring(
        "FountainBoxwoodHedgeRing",
        center=(fx_f, fy_f, 0.02),
        r_major=1.45,
        half_width=0.25,
        height=0.50,
        mat_core=mat_boxwood_core,
        mat_leaf_card=mat_boxwood_cards,
        n_cards=300,
        seed=404,
        parent=root,
    )

    # Low dark-brick raised planter borders holding Carved Limestone Topiary Urns with real leafy boxwood!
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
        C.add_topiary_urn(
            f"QOH_TopiaryUrn_{ui}", (ux, uy, uz), mat_fountain_stone, mat_boxwood_core,
            scale=usc, mat_leaf_card=mat_boxwood_cards, parent=root,
        )

    # -------------------------------------------------------------------------
    # 1C. Iconic White Peaked Stretch Marquee Tent over West-North Open-Air Deck/Stage!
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
    # Low weathered brick garden perimeter walls with ashlar stone coping
    garden_walls = [
        ("GardenWall_North", (0.0, 10.6, 0.66), (24.0, 0.36, 1.32)),
        ("GardenWall_West", (-12.0, 0.0, 0.66), (0.36, 21.4, 1.32)),
        ("GardenWall_SouthW", (-7.8, -10.5, 0.58), (8.4, 0.36, 1.16)),
        ("GardenWall_SouthE", (7.8, -10.5, 0.58), (8.4, 0.36, 1.16)),
        ("GardenWall_EastN", (12.0, 6.2, 0.58), (0.36, 8.8, 1.16)),
        ("GardenWall_EastS", (12.0, -6.5, 0.58), (0.36, 8.0, 1.16)),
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
    # -------------------------------------------------------------------------
    bx, by = 0.0, 6.6
    C.add_box("CraftBar_Deck", (bx, by, 0.12), (10.6, 4.5, 0.24), mat_aged_timber, uv_scale=0.38, parent=root)
    C.add_box("CraftBar_BrickFront", (bx, by - 1.55, 0.64), (8.6, 0.58, 1.04), mat_brick, bevel=0.02, uv_scale=0.55, parent=root)
    C.add_box("CraftBar_CounterTop", (bx, by - 1.55, 1.20), (8.95, 0.90, 0.09), mat_reclaimed_wood, bevel=0.018, uv_scale=0.45, parent=root)
    C.add_cylinder("CraftBar_BrassFootrail", (bx, by - 1.98, 0.26), 0.024, 8.4, mat_brass, rot=(0, math.radians(90), 0), segments=8, parent=root)
    for fx in [-3.8, -1.9, 0.0, 1.9, 3.8]:
        C.add_box(f"FootrailBracket_{fx:.1f}", (fx, by - 1.91, 0.26), (0.04, 0.16, 0.04), mat_brass, parent=root)

    C.add_box("CraftBar_BackWall", (bx, by + 1.68, 1.82), (10.0, 0.30, 3.45), mat_brick, uv_scale=0.5, parent=root)
    C.add_box("CraftBar_BackCounter", (bx, by + 1.15, 0.58), (8.8, 0.70, 0.92), mat_aged_timber, bevel=0.02, parent=root)

    bm_bottles = [bmesh.new() for _ in range(4)]
    bm_caps = bmesh.new()
    rng_btl = random.Random(707)
    for si, sz in enumerate([1.42, 1.96, 2.50]):
        C.add_box(f"BackBarShelf_{si}", (bx, by + 1.32, sz), (8.2, 0.34, 0.05), mat_reclaimed_wood, bevel=0.008, parent=root)
        C.add_box(f"BackBarShelfLED_{si}", (bx, by + 1.48, sz + 0.045), (8.0, 0.04, 0.035), mat_shelf_led, parent=root)
        for bi in range(10):
            btl_x = (bx - 3.60) + bi * 0.80 + rng_btl.uniform(-0.05, 0.05)
            btl_y = by + 1.28 + rng_btl.uniform(-0.05, 0.05)
            h_body = rng_btl.uniform(0.18, 0.27)
            rad = rng_btl.uniform(0.034, 0.048)
            bm_c = bm_bottles[(bi * 3 + si) % 4]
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

    # Craft-Beer Tap Tower, Espresso Machine & Hanging Glass Rack
    C.add_box("TapTowerBase", (-1.5, by - 1.44, 1.44), (0.68, 0.16, 0.42), mat_brass, bevel=0.015, parent=root)
    C.add_box("TapDripTray", (-1.5, by - 1.56, 1.255), (0.76, 0.22, 0.03), mat_chrome, parent=root)
    for ti, tx in enumerate([-1.74, -1.58, -1.42, -1.26]):
        C.add_cylinder(f"CraftTapSpout_{ti}", (tx, by - 1.54, 1.58), 0.016, 0.14, mat_chrome, rot=(math.radians(55), 0, 0), segments=8, parent=root)
        C.add_cylinder(f"CraftTapHandle_{ti}", (tx, by - 1.48, 1.72), 0.018, 0.16, mat_reclaimed_wood, rot=(math.radians(-18), 0, 0), segments=8, parent=root)
    C.add_box("BarEspressoBody", (2.4, by + 1.10, 1.28), (0.82, 0.54, 0.48), mat_chrome, bevel=0.025, parent=root)
    C.add_box("BarEspressoTrim", (2.4, by + 0.82, 1.38), (0.78, 0.05, 0.16), mat_brass, parent=root)
    for mi in range(4):
        C.add_cylinder(f"EspressoCup_{mi}", (2.15 + mi * 0.16, by + 1.10, 1.56), 0.045, 0.08, mat_ceramic, segments=8, parent=root)
    C.add_box("BarGlassRackFrame", (0.2, by - 1.52, 2.75), (3.8, 0.65, 0.04), mat_iron, parent=root)
    for rx in [-1.5, 1.9]:
        C.add_cylinder(f"BarGlassRackRod_{rx:.1f}", (rx, by - 1.52, 3.22), 0.014, 0.92, mat_iron, segments=6, parent=root)

    # Chalkboard Menu Boards flanking the craft bar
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

    # Bar Pavilion Posts, Scanned Corrugated Iron Roof & HERO 3D TTF SIGNBOARD (unobstructed!)
    for px in [-4.95, -1.65, 1.65, 4.95]:
        C.add_box(f"BarPostF_{px:.1f}", (px, by - 1.85, 1.92), (0.16, 0.16, 3.64), mat_aged_timber, bevel=0.012, parent=root)
        C.add_box(f"BarPostB_{px:.1f}", (px, by + 1.85, 1.76), (0.16, 0.16, 3.32), mat_aged_timber, bevel=0.012, parent=root)
    C.add_box("BarRoofSlope", (bx, by, 3.68), (11.0, 5.0, 0.11), mat_corrugated, rot=(math.radians(-6.0), 0, 0), bevel=0.012, uv_scale=0.5, parent=root)
    C.add_box("BarRoofFascia", (bx, by - 2.40, 3.84), (11.0, 0.12, 0.26), mat_aged_timber, bevel=0.012, parent=root)

    # HERO SIGN raised cleanly to Z=4.62 so no festoon bulb ever collides with "1 HURWORTH RD • HIGHLANDS"!
    sign_y = by - 2.48
    sign_z = 4.62
    C.add_box("QOH_SignIronFrame", (bx, sign_y + 0.02, sign_z), (6.58, 0.12, 1.40), mat_iron, bevel=0.015, parent=root)
    C.add_box("QOH_SignBrassTrimT", (bx, sign_y - 0.04, sign_z + 0.66), (6.46, 0.06, 0.045), mat_brass, bevel=0.006, parent=root)
    C.add_box("QOH_SignBrassTrimB", (bx, sign_y - 0.04, sign_z - 0.66), (6.46, 0.06, 0.045), mat_brass, bevel=0.006, parent=root)
    C.add_box("QOH_SignTimberBoard", (bx, sign_y - 0.02, sign_z), (6.32, 0.08, 1.18), mat_aged_timber, uv_scale=0.35, parent=root)
    C.add_3d_text(
        "QOH_Title_3D", "QUEEN OF HEARTS", (bx, sign_y - 0.09, sign_z + 0.20),
        mat_sign_gold_glow, size=0.48, extrude=0.032, font_path=C.FONT_SERIF_BOLD,
        space_char=1.06, resolution=2, bevel=0.002, parent=root,
    )
    C.add_3d_text(
        "QOH_Sub_3D", "1 HURWORTH RD · HIGHLANDS", (bx, sign_y - 0.08, sign_z - 0.28),
        mat_sign_cream_glow, size=0.22, extrude=0.020, font_path=C.FONT_SANS_BOLD,
        space_char=1.08, resolution=1, bevel=0.0, parent=root,
    )
    for gx in [-2.15, 0.0, 2.15]:
        C.add_tube_between(f"SignGooseneckArm1_{gx:.1f}", (gx, sign_y, sign_z + 0.66), (gx, sign_y - 0.55, sign_z + 0.88), 0.016, mat_iron, segments=6, parent=root)
        C.add_tube_between(f"SignGooseneckArm2_{gx:.1f}", (gx, sign_y - 0.55, sign_z + 0.88), (gx, sign_y - 0.68, sign_z + 0.72), 0.016, mat_iron, segments=6, parent=root)
        C.add_cylinder(f"SignSpotlightShade_{gx:.1f}", (gx, sign_y - 0.66, sign_z + 0.64), 0.11, 0.14, mat_brass, radius2=0.035, rot=(math.radians(28), 0, 0), segments=10, parent=root)
        C.add_cylinder(f"SignSpotlightBulb_{gx:.1f}", (gx, sign_y - 0.64, sign_z + 0.60), 0.045, 0.06, mat_bulb_2200k, segments=8, parent=root)

    # 5 Detailed Bar Stools
    bm_stool_iron = bmesh.new()
    bm_stool_wood = bmesh.new()
    for si in range(5):
        sx = -3.2 + si * 1.6
        sy = by - 2.48
        _bm_add_cyl(bm_stool_wood, (sx, sy, 0.78), 0.19, 0.045, 0.19, segments=12)
        for la in [0.6, 2.54, 3.74, 5.68]:
            lx0, ly0 = sx + math.cos(la) * 0.14, sy + math.sin(la) * 0.14
            lx1, ly1 = sx + math.cos(la) * 0.21, sy + math.sin(la) * 0.21
            _bm_add_cyl(bm_stool_iron, ((lx0 + lx1) * 0.5, (ly0 + ly1) * 0.5, 0.39), 0.014, 0.78, 0.014, rot_eul=(-(ly1 - ly0) * 0.6, (lx1 - lx0) * 0.6, 0), segments=6)
        _bm_add_cyl(bm_stool_iron, (sx, sy, 0.28), 0.19, 0.018, 0.19, segments=12)
        for rx_off in (-0.13, 0.13):
            _bm_add_cyl(bm_stool_iron, (sx + rx_off, sy - 0.18, 0.94), 0.012, 0.32, 0.012, segments=6)
        _bm_add_box(bm_stool_wood, (sx, sy - 0.19, 1.07), (0.34, 0.035, 0.10))
    _finish_batched_mesh("BarStools_IronFrames", bm_stool_iron, mat_iron, root, uv_scale=1.0, smooth=True)
    _finish_batched_mesh("BarStools_WoodSeats", bm_stool_wood, mat_reclaimed_wood, root, uv_scale=0.6, smooth=True)

    # -------------------------------------------------------------------------
    # 3. 4 Handcrafted Artisan Market Stalls FACING INTO THE COURTYARD!
    #    ZERO blank white drywall boxes: Real scanned wood_weathered timber slats,
    #    brick_red masonry half-walls, corrugated_metal roofs, chalkboards, hanging shelves,
    #    woven market baskets, warm iron-shaded Edison pendants & Zimbabwean artisan crafts!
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

        # Weathered timber raised deck + brick lower half-walls (front counter & side returns!)
        C.add_box(f"{sname}_Base", (0.0, 0.0, 0.08), (4.4, 2.7, 0.16), mat_aged_timber, uv_scale=0.45, parent=st)
        C.add_box(f"{sname}_BackWallBrick", (0.0, 1.18, 0.56), (4.1, 0.20, 0.96), mat_brick, uv_scale=0.55, parent=st)
        C.add_box(f"{sname}_BackWallTimber", (0.0, 1.20, 1.92), (4.1, 0.10, 1.82), mat_aged_timber, uv_scale=0.42, parent=st)

        # Front masonry brick half-wall counter + thick reclaimed timber serving slab!
        C.add_box(f"{sname}_CounterBrick", (0.0, -0.82, 0.58), (3.85, 0.64, 0.96), mat_brick, uv_scale=0.55, parent=st)
        C.add_box(f"{sname}_CounterTop", (0.0, -0.82, 1.09), (4.06, 0.88, 0.08), mat_reclaimed_wood, uv_scale=0.45, parent=st)

        # Left & Right side masonry half-walls + open vertical dark timber slat screens (warm light spills out!)
        for side_x in (-1.94, 1.94):
            C.add_box(f"{sname}_SideBrick_{side_x:.1f}", (side_x, 0.22, 0.56), (0.20, 1.96, 0.96), mat_brick, uv_scale=0.55, parent=st)
            C.add_box(f"{sname}_SideLedge_{side_x:.1f}", (side_x, 0.22, 1.06), (0.26, 2.02, 0.06), mat_reclaimed_wood, parent=st)
            for sl_i in range(4):
                sy_s = -0.52 + sl_i * 0.44
                C.add_box(f"{sname}_SideSlat_{side_x:.1f}_{sl_i}", (side_x, sy_s, 1.90), (0.048, 0.19, 1.68), mat_aged_timber, uv_scale=0.5, parent=st)

        # Heavy corner timber posts & overhead beam rafters
        for px in (-1.96, 1.96):
            for py in (-1.12, 1.12):
                C.add_box(f"{sname}_Post_{px:.1f}_{py:.1f}", (px, py, 1.52), (0.14, 0.14, 2.92), mat_aged_timber, parent=st)
        for rx_r in (-1.96, -0.66, 0.66, 1.96):
            C.add_box(f"{sname}_Rafter_{rx_r:.1f}", (rx_r, -0.05, 2.90), (0.08, 3.15, 0.12), mat_aged_timber, rot=(math.radians(-10.0), 0, 0), parent=st)

        # Real scanned Corrugated Iron pitched roof + textured canvas front awning skirt!
        C.add_box(f"{sname}_CorrugatedRoof", (0.0, 0.02, 3.04), (4.68, 3.10, 0.08), mat_corrugated, rot=(math.radians(-10.0), 0, 0), uv_scale=0.55, parent=st)
        C.add_box(f"{sname}_AwningValance", (0.0, -1.56, 2.66), (4.60, 0.04, 0.24), awning_mat, parent=st)

        # Weathered timber fascia signboard with crisp 3D backlit lettering!
        C.add_box(f"{sname}_SignBoard", (0.0, -1.52, 3.14), (3.45, 0.07, 0.68), mat_aged_timber, uv_scale=0.4, parent=st)
        C.add_box(f"{sname}_SignBrassEdge", (0.0, -1.56, 3.47), (3.40, 0.03, 0.03), mat_brass, parent=st)
        C.add_3d_text(
            f"{sname}_SignTitle", title, (0.0, -1.58, 3.24), mat_sign_gold_glow,
            size=0.22, extrude=0.016, font_path=C.FONT_SANS_BOLD, resolution=1, bevel=0.0, parent=st,
        )
        C.add_3d_text(
            f"{sname}_SignSub", subtitle, (0.0, -1.57, 2.96), mat_sign_cream_glow,
            size=0.11, extrude=0.010, font_path=C.FONT_SANS_BOLD, resolution=1, bevel=0.0, parent=st,
        )

        # Framed Chalkboard Menu mounted prominently on the front-side post!
        C.add_box(f"{sname}_ChalkFrame", (1.84, -1.16, 1.82), (0.68, 0.05, 0.96), mat_reclaimed_wood, bevel=0.01, parent=st)
        C.add_box(f"{sname}_ChalkSlate", (1.84, -1.19, 1.82), (0.58, 0.02, 0.86), mat_chalkboard, fit_uv=True, parent=st)

        # Dual hanging back timber shelves + woven market baskets + artisan goods!
        for sh_z in (1.52, 2.08):
            C.add_box(f"{sname}_Shelf_{sh_z:.1f}", (0.0, 0.88, sh_z), (3.6, 0.40, 0.05), mat_reclaimed_wood, parent=st)
        # Woven market baskets beside counter front (authentic Harare market prop!)
        for bi, (bkx, bky, bkr) in enumerate([(-1.55, -1.32, 0.22), (-1.05, -1.38, 0.18), (1.42, -1.34, 0.21)]):
            C.add_cylinder(f"{sname}_Basket_{bi}", (bkx, bky, 0.24), bkr * 0.78, 0.36, mat_rattan, radius2=bkr, segments=10, uv_scale=0.9, parent=st)
            C.add_cylinder(f"{sname}_BasketRim_{bi}", (bkx, bky, 0.43), bkr * 1.03, 0.035, mat_aged_timber, radius2=bkr * 1.03, segments=10, parent=st)

        if is_curio:
            # Vibrant folded Zimbabwean chitenge fabric rolls & Shona serpentine stone sculptures!
            for fi in range(6):
                fx = -1.45 + fi * 0.56
                fmat = mat_chitenge1 if fi % 2 == 0 else mat_chitenge2
                C.add_cylinder(f"{sname}_ChitengeRoll_{fi}", (fx, 0.88, 1.74), 0.09, 0.40, fmat, rot=(0, 0, fi * 0.3), segments=10, parent=st)
                if fi < 4:
                    C.add_cylinder(f"{sname}_UpperJar_{fi}", (-1.1 + fi * 0.72, 0.88, 2.28), 0.09, 0.30, mat_terracotta if fi % 2 == 0 else mat_brass, radius2=0.06, segments=10, parent=st)
            for si_s, sx_s in enumerate([-0.95, 0.25, 1.10]):
                C.add_cylinder(f"{sname}_ShonaSculpt_{si_s}", (sx_s, -0.78, 1.32), 0.11, 0.38, mat_shona_stone, radius2=0.07, segments=10, parent=st)
            C.add_box(f"{sname}_ChitengeDrape", (0.0, -1.18, 0.76), (2.2, 0.03, 0.62), mat_chitenge1, fit_uv=True, parent=st)
        else:
            for gi in range(5):
                gx = -1.35 + gi * 0.68
                C.add_box(f"{sname}_Goods_{gi}", (gx, 0.88, 1.72), (0.34, 0.26, 0.32), mat_ceramic if gi % 2 == 0 else mat_brass, bevel=0.015, parent=st)
                C.add_cylinder(f"{sname}_Canister_{gi}", (gx, 0.88, 2.26), 0.09, 0.26, mat_terracotta if gi % 2 == 0 else mat_chrome, segments=10, parent=st)
            C.add_box(f"{sname}_GlassDisplay", (-0.75, -0.78, 1.36), (1.15, 0.56, 0.46), mat_glass, parent=st)
            for ci in range(3):
                C.add_cylinder(f"{sname}_DisplayPlate_{ci}", (-1.05 + ci * 0.30, -0.78, 1.18), 0.10, 0.04, mat_ceramic, segments=10, parent=st)

        # 3 Warm Industrial Brass/Iron-Shaded Edison Pendant Lamps illuminating counter & merchandise!
        for lx in (-1.15, 0.0, 1.15):
            C.add_cylinder(f"{sname}_LampCord_{lx:.1f}", (lx, -0.72, 2.66), 0.008, 0.50, mat_cable, segments=5, parent=st)
            C.add_cylinder(f"{sname}_LampShade_{lx:.1f}", (lx, -0.72, 2.40), 0.15, 0.10, mat_iron, radius2=0.04, segments=10, parent=st)
            C.add_cylinder(f"{sname}_LampBulb_{lx:.1f}", (lx, -0.72, 2.33), 0.048, 0.085, mat_bulb_2200k, segments=8, parent=st)

    # FIXED ORIENTATION: West stalls (+90 deg) face EAST (+X) into courtyard; East stalls (-90 deg) face WEST (-X)!
    build_market_stall("Stall_VumbaCoffee", (-8.8, 1.2, 0.0), math.radians(90.0), "VUMBA COFFEE", "ARTISAN ROAST & PASTRY", mat_awning_burg, is_curio=False)
    build_market_stall("Stall_HighveldBraai", (-8.8, -4.6, 0.0), math.radians(90.0), "HIGHVELD GRILL", "BILTONG & CRAFT PLATES", mat_awning_ochre, is_curio=False)
    build_market_stall("Stall_HararePrints", (8.8, 2.2, 0.0), math.radians(-90.0), "HARARE PRINTS", "CHITENGE & SHONA ART", mat_awning_teal, is_curio=True)
    build_market_stall("Stall_ZimVinylPA", (8.8, -4.4, 0.0), math.radians(-90.0), "ZIM VINYL & ART", "HIGHLANDS NIGHT SESSIONS", mat_awning_cream, is_curio=True)

    # -------------------------------------------------------------------------
    # 4. Open-Air Vine-Draped Weathered Timber Pergola Framing (Open center sightline!)
    # -------------------------------------------------------------------------
    vine_pts = []
    for sx in (-5.4, 5.4):
        for sy in (-5.2, 1.8):
            C.add_box(f"GardenPost_{sx:.0f}_{sy:.0f}", (sx, sy, 1.92), (0.14, 0.14, 3.84), mat_aged_timber, bevel=0.01, parent=root)
        C.add_box(f"GardenSideBeam_{sx:.0f}", (sx, -1.7, 3.88), (0.12, 7.6, 0.15), mat_aged_timber, bevel=0.01, parent=root)
        for vy in (-4.4, -2.6, -0.8, 1.0):
            vine_pts.append((sx, vy, 3.55))
    C.add_shrub_cluster("PergolaClimbingVines", vine_pts, mat_msasa, radius=0.62, height=0.72, seed=142, parent=root)

    # -------------------------------------------------------------------------
    # 5. Bistro Tables w/ Textured Fabric Market Umbrellas, Wine Glasses & Candle Lanterns!
    #    Clear central walkway X in [-1.5, +1.5] strictly preserved for Godot co-op walk-through!
    # -------------------------------------------------------------------------
    table_coords = [
        (-2.85, 1.45), (3.15, 1.95),
        (2.85, -1.55), (5.25, -5.05),
        (-6.25, -3.15), (4.65, -8.15),
    ]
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
        _bm_add_cyl(bm_tbl_wood, (tx, ty, 0.76), 0.62, 0.045, 0.62, segments=16)
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.39), 0.036, 0.70, 0.036, segments=10)
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.035), 0.32, 0.05, 0.14, segments=12)

        # Hurricane glass candle lantern at center of table
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.795), 0.075, 0.025, 0.075, segments=10)
        _bm_add_cyl(bm_wine_glass, (tx, ty, 0.895), 0.068, 0.18, 0.064, segments=10)
        _bm_add_cyl(bm_lantern_core, (tx, ty, 0.865), 0.036, 0.10, 0.032, segments=8)
        _bm_add_cyl(bm_tbl_iron, (tx, ty, 0.99), 0.072, 0.018, 0.052, segments=10)

        for gi, ga in enumerate([0.65, 3.80]):
            gx = tx + math.cos(ga) * 0.34
            gy = ty + math.sin(ga) * 0.34
            _bm_add_cyl(bm_wine_glass, (gx, gy, 0.79), 0.034, 0.008, 0.034, segments=8)
            _bm_add_cyl(bm_wine_glass, (gx, gy, 0.845), 0.006, 0.10, 0.006, segments=6)
            _bm_add_cyl(bm_wine_glass, (gx, gy, 0.935), 0.024, 0.095, 0.042, segments=10)
            px_p = tx + math.cos(ga - 0.65) * 0.36
            py_p = ty + math.sin(ga - 0.65) * 0.36
            _bm_add_cyl(bm_plates, (px_p, py_p, 0.795), 0.12, 0.018, 0.135, segments=12)

        chair_angles = [math.radians(40 + ti * 18), math.radians(165 + ti * 18), math.radians(280 + ti * 18)]
        for ang in chair_angles:
            chx = tx + math.cos(ang) * 0.90
            chy = ty + math.sin(ang) * 0.90
            ca, sa = math.cos(ang), math.sin(ang)
            _bm_add_cyl(bm_chair_rattan, (chx, chy, 0.46), 0.22, 0.036, 0.22, segments=8)
            _bm_add_cyl(bm_chair_iron, (chx, chy, 0.44), 0.225, 0.022, 0.225, segments=8)
            for lx_l, ly_l in [(-0.15, -0.15), (0.15, -0.15), (-0.15, 0.15), (0.15, 0.15)]:
                wx0 = chx + ca * lx_l - sa * ly_l
                wy0 = chy + sa * lx_l + ca * ly_l
                wx1 = chx + ca * (lx_l * 1.28) - sa * (ly_l * 1.28)
                wy1 = chy + sa * (lx_l * 1.28) + ca * (ly_l * 1.28)
                mid_x, mid_y = (wx0 + wx1) * 0.5, (wy0 + wy1) * 0.5
                tilt_x = -(wy1 - wy0) * 1.8
                tilt_y = (wx1 - wx0) * 1.8
                _bm_add_cyl(bm_chair_iron, (mid_x, mid_y, 0.225), 0.012, 0.45, 0.011, rot_eul=(tilt_x, tilt_y, 0.0), segments=4)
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
    # 6. Recessed Brick Courtyard Fire-Pit (Glowing Embers + Charred Logs + Flames!),
    #    Tall Patio Mushroom Heaters & Potted Terracotta Olive/Herb Planters!
    # -------------------------------------------------------------------------
    fpx, fpy = -6.05, -0.35
    # Hollow segmented brick fire-pit ring (so embers & burning logs sit INSIDE a real pit, not on a flat cap!)
    n_fp = 12
    for fi in range(n_fp):
        fa = (fi / n_fp) * math.tau
        wx = fpx + math.cos(fa) * 0.68
        wy = fpy + math.sin(fa) * 0.68
        C.add_box(f"FirePitBrickSeg_{fi}", (wx, wy, 0.28), (0.38, 0.24, 0.54), mat_brick, rot=(0, 0, fa + math.pi * 0.5), uv_scale=0.75, parent=root)
        C.add_box(f"FirePitCopingSeg_{fi}", (wx, wy, 0.58), (0.40, 0.28, 0.07), mat_kerb, rot=(0, 0, fa + math.pi * 0.5), uv_scale=0.85, parent=root)
    C.add_cylinder("CourtyardFirePit_AshBed", (fpx, fpy, 0.28), 0.58, 0.14, mat_charcoal, segments=14, parent=root)
    C.add_cylinder("CourtyardFirePit_EmberBed", (fpx, fpy, 0.42), 0.44, 0.12, mat_fire_ember, segments=12, parent=root)
    for li, la in enumerate([0.15, 1.15, 2.25, 3.30, 4.45, 5.40]):
        C.add_cylinder(
            f"FirePitLog_{li}", (fpx + math.cos(la) * 0.12, fpy + math.sin(la) * 0.12, 0.56),
            0.052, 0.62, mat_charcoal, rot=(math.radians(56), 0.0, la), segments=7, parent=root,
        )
    # Glowing flame tongues rising from charred logs!
    for fli, (flx, fly, flh, flr) in enumerate([
        (0.0, 0.0, 0.46, 0.12), (-0.11, 0.07, 0.34, 0.08), (0.10, -0.08, 0.36, 0.085),
    ]):
        C.add_cylinder(f"FirePitFlame_{fli}", (fpx + flx, fpy + fly, 0.56 + flh * 0.45), flr, flh, mat_fire_flame, radius2=0.012, segments=7, parent=root)

    # 2 Tall Stainless/Black Patio Mushroom Heaters glowing warm amber
    for hi, (hx, hy) in enumerate([(-5.2, 3.2), (5.2, -0.8)]):
        C.add_cylinder(f"PatioHeater_Base_{hi}", (hx, hy, 0.44), 0.24, 0.88, mat_iron, radius2=0.18, segments=12, parent=root)
        C.add_cylinder(f"PatioHeater_Pole_{hi}", (hx, hy, 1.42), 0.036, 1.15, mat_chrome, segments=10, parent=root)
        C.add_cylinder(f"PatioHeater_Emitter_{hi}", (hx, hy, 2.08), 0.12, 0.28, mat_heater_glow, segments=12, parent=root)
        C.add_cylinder(f"PatioHeater_Hood_{hi}", (hx, hy, 2.28), 0.42, 0.14, mat_chrome, radius2=0.06, segments=14, parent=root)

    # Potted Terracotta Olive & Herb Planters
    planter_coords = [
        (-5.1, 4.4), (5.1, 4.4), (-6.3, 1.8), (6.3, 1.8),
        (-6.2, -4.2), (6.2, -4.2), (-2.9, -9.6), (2.9, -9.6),
    ]
    herb_centers = []
    for pi, (plx, ply) in enumerate(planter_coords):
        C.add_cylinder(f"TerracottaPot_{pi}", (plx, ply, 0.28), 0.26, 0.56, mat_terracotta, radius2=0.34, segments=12, parent=root)
        C.add_cylinder(f"TerracottaSoil_{pi}", (plx, ply, 0.54), 0.30, 0.05, mat_soil, segments=10, parent=root)
        herb_centers.append((plx, ply, 0.54))
    C.add_shrub_cluster("PottedOliveHerbSprays", herb_centers, mat_olive_herb, radius=0.48, height=0.76, seed=95, parent=root)

    # PA Audio Amplifier & Mixer Deck near East Vinyl Stall (S07_01 Tendai PA Relay link preserved!)
    C.add_box("PA_SpeakerStackL", (6.2, 4.8, 0.72), (0.62, 0.54, 1.38), mat_iron, bevel=0.02, parent=root)
    C.add_box("PA_SpeakerStackR", (6.2, 2.8, 0.72), (0.62, 0.54, 1.38), mat_iron, bevel=0.02, parent=root)
    C.add_box("PA_MixerConsole", (6.5, 3.8, 0.95), (0.72, 1.15, 0.24), mat_iron, bevel=0.015, parent=root)

    # -------------------------------------------------------------------------
    # 7. Overhead Criss-Cross Warm 2200K Amber Festoon Fairy-Light Strings!
    #    Positioned cleanly to frame "QUEEN OF HEARTS" without overlapping letters!
    # -------------------------------------------------------------------------
    poles = [
        (-8.2, 5.2, 5.10), (8.2, 5.2, 5.10),
        (-8.2, -1.5, 4.85), (8.2, -1.5, 4.85),
        (-7.6, -8.4, 4.80), (7.6, -8.4, 4.80),
    ]
    for pi, (px, py, ph) in enumerate(poles):
        C.add_cylinder(f"FestoonPole_{pi}", (px, py, ph * 0.5), 0.05, ph, mat_iron, segments=8, parent=root)
        C.add_box(f"FestoonPlinth_{pi}", (px, py, 0.16), (0.32, 0.32, 0.32), mat_kerb, parent=root)

    festoon_runs = [
        (poles[0], poles[1], 0.34, 10),
        (poles[2], poles[3], 0.44, 10),
        (poles[4], poles[5], 0.42, 9),
        (poles[0], poles[3], 0.48, 10),
        (poles[1], poles[2], 0.48, 10),
        (poles[2], poles[5], 0.50, 9),
        (poles[3], poles[4], 0.50, 9),
        ((-4.9, 4.4, 3.74), (4.9, 4.4, 3.74), 0.22, 9),  # bar eaves string cleanly below signboard!
    ]
    for fi, (p0, p1, sag, nbulbs) in enumerate(festoon_runs):
        C.add_catenary_cable_with_bulbs(
            f"FestoonString_{fi}", p0, p1, sag=sag,
            cable_mat=mat_cable, bulb_mat=mat_bulb_2200k, socket_mat=mat_iron,
            n_segments=8, n_bulbs=nbulbs, parent=root,
        )

    # -------------------------------------------------------------------------
    # 8. Mature Overhanging Crooked-Bark Jacaranda & Msasa Trees framing Courtyard!
    # -------------------------------------------------------------------------
    C.add_leaf_card_tree("QOH_Jacaranda_NW", (-9.6, 8.2, 0.0), mat_bark, mat_jacaranda, height=8.8, canopy_radius=3.9, seed=501, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_NE", (9.6, 8.2, 0.0), mat_bark, mat_msasa, height=9.2, canopy_radius=4.0, seed=502, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_SW", (-10.0, -7.8, 0.0), mat_bark, mat_msasa, height=8.2, canopy_radius=3.5, seed=503, parent=root)
    C.add_leaf_card_tree("QOH_Jacaranda_SE", (10.0, -7.4, 0.0), mat_bark, mat_jacaranda, height=8.6, canopy_radius=3.7, seed=504, parent=root)
    C.add_leaf_card_tree("QOH_Msasa_EastCanopy", (10.4, 0.6, 0.0), mat_bark, mat_msasa, height=9.0, canopy_radius=3.9, seed=505, parent=root)

    return {
        "mat_bark": mat_bark,
        "mat_msasa": mat_msasa,
        "mat_jacaranda": mat_jacaranda,
        "mat_lawn": mat_lawn,
        "mat_brick": mat_brick,
        "mat_boxwood_core": mat_boxwood_core,
        "mat_boxwood_cards": mat_boxwood_cards,
        "mat_fountain_water": mat_fountain_water,
    }


def add_preview_twilight_surround(mats: dict) -> None:
    """Preview-only continuous lush Highlands garden treeline, hedges & water ripples (added AFTER GLB export!)."""
    sur = bpy.data.objects.new("PreviewNightMarketSurround", None)
    bpy.context.collection.objects.link(sur)

    # Cycles-only micro-ripple bump on the fountain water surface so reflections shimmer realistically!
    mat_w = mats.get("mat_fountain_water")
    if mat_w and mat_w.use_nodes:
        nt = mat_w.node_tree
        bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
        if bsdf:
            noise = nt.nodes.new("ShaderNodeTexNoise")
            noise.inputs["Scale"].default_value = 38.0
            noise.inputs["Detail"].default_value = 5.0
            bump = nt.nodes.new("ShaderNodeBump")
            bump.inputs["Strength"].default_value = 0.14
            bump.inputs["Distance"].default_value = 0.015
            nt.links.new(noise.outputs["Fac"], bump.inputs["Height"])
            nt.links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])

    C.add_box("TwilightGroundExtend", (0.0, 4.0, -0.18), (180.0, 180.0, 0.14), mats["mat_lawn"], uv_scale=0.14, parent=sur)

    # Continuous leafy perimeter garden hedgerow behind the marquee tent & bar so ZERO black void exists!
    C.add_box("BgHedgeWall_North", (0.0, 12.2, 1.45), (36.0, 1.8, 2.9), mats["mat_boxwood_core"], uv_scale=0.8, parent=sur)
    C.add_box("BgHedgeWall_West", (-13.6, 4.0, 1.45), (1.8, 26.0, 2.9), mats["mat_boxwood_core"], uv_scale=0.8, parent=sur)
    C.add_box("BgHedgeWall_East", (13.6, 4.0, 1.45), (1.8, 26.0, 2.9), mats["mat_boxwood_core"], uv_scale=0.8, parent=sur)

    # Dense continuous Highlands mature Jacaranda & Msasa forest enclosure behind the entire market horizon!
    bg_trees = [
        (-2.6, 10.6, 9.6, 4.1, True),
        (-10.6, -1.6, 8.8, 3.8, True),
        (-16.5, 11.0, 9.5, 4.2, True),
        (-11.8, 12.8, 9.8, 4.4, False),
        (-7.4, 13.5, 10.4, 4.5, True),
        (-2.5, 14.2, 9.8, 4.2, False),
        (3.2, 14.0, 10.2, 4.4, True),
        (8.4, 13.4, 9.6, 4.2, False),
        (13.5, 12.2, 9.8, 4.3, True),
        (18.0, 10.5, 9.4, 4.0, False),
        (-15.5, 5.5, 9.2, 4.0, False),
        (-14.5, -0.5, 8.8, 3.8, True),
        (15.2, 5.2, 9.0, 3.9, True),
        (15.0, -1.2, 8.8, 3.8, False),
        (-22.0, 16.5, 11.0, 4.8, False),
        (-9.0, 20.5, 11.2, 4.8, True),
        (4.5, 20.0, 10.8, 4.6, False),
        (18.5, 17.5, 10.6, 4.5, True),
    ]
    for idx, (tx, ty, th, tr, is_jac) in enumerate(bg_trees):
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
            exposure=0.35,
            hdri_path=HDRI_TWILIGHT,
            hdri_rotation_deg=145.0,
            hdri_strength=0.62,
            dof_fstop=3.2,
            dof_focus_dist=10.5,
            enable_glare=True,
            glare_threshold=1.1,
            glare_mix=-0.25,
            glare_size=8,
            extra_lights=[
                # Hero Craft Bar warm interior & glowing bottle shelf backlight
                {"loc": (0.0, 7.6, 2.35), "energy": 680.0, "color": (1.0, 0.68, 0.24), "radius": 0.65},
                {"loc": (-2.6, 5.2, 2.6), "energy": 360.0, "color": (1.0, 0.70, 0.28), "radius": 0.55},
                {"loc": (2.6, 5.2, 2.6), "energy": 360.0, "color": (1.0, 0.70, 0.28), "radius": 0.55},
                # White Stretch Marquee warm golden interior wash
                {"loc": (-7.8, 6.4, 3.1), "energy": 620.0, "color": (1.0, 0.78, 0.42), "radius": 0.90},
                # Gooseneck spotlight pools washing the 3D "QUEEN OF HEARTS" signboard cleanly
                {"loc": (-2.0, 3.4, 5.1), "energy": 220.0, "color": (1.0, 0.74, 0.30), "radius": 0.22},
                {"loc": (2.0, 3.4, 5.1), "energy": 220.0, "color": (1.0, 0.74, 0.30), "radius": 0.22},
                # Classical Carved Limestone Fountain warm grazing uplight + subtle shimmering aqua pool glow
                {"loc": (-3.55, -1.85, 0.85), "energy": 115.0, "color": (0.68, 0.88, 1.0), "radius": 0.25},
                {"loc": (-2.6, -3.4, 2.0), "energy": 240.0, "color": (1.0, 0.74, 0.34), "radius": 0.45},
                # Overhead moody warm 2200K festoon pools (deeper twilight shadow contrast on pavers!)
                {"loc": (-3.6, 0.4, 4.1), "energy": 340.0, "color": (1.0, 0.64, 0.22), "radius": 0.85},
                {"loc": (3.4, 0.2, 4.1), "energy": 360.0, "color": (1.0, 0.64, 0.22), "radius": 0.85},
                {"loc": (3.2, -2.1, 1.85), "energy": 195.0, "color": (1.0, 0.70, 0.28), "radius": 0.35},
                {"loc": (0.2, -5.8, 3.8), "energy": 260.0, "color": (1.0, 0.68, 0.28), "radius": 0.90},
                # Brick fire-pit intense warm orange flicker glow & patio heater glow
                {"loc": (-6.05, -0.35, 0.92), "energy": 420.0, "color": (1.0, 0.38, 0.06), "radius": 0.30},
                {"loc": (5.2, -0.8, 2.05), "energy": 180.0, "color": (1.0, 0.48, 0.10), "radius": 0.28},
                # Flanking artisan stalls warm interior pendant lights (now visible & glowing directly into courtyard!)
                {"loc": (-7.6, 1.2, 2.25), "energy": 340.0, "color": (1.0, 0.68, 0.24), "radius": 0.40},
                {"loc": (-7.6, -4.6, 2.25), "energy": 340.0, "color": (1.0, 0.66, 0.22), "radius": 0.40},
                {"loc": (7.6, 2.2, 2.25), "energy": 340.0, "color": (1.0, 0.68, 0.26), "radius": 0.40},
                {"loc": (7.6, -4.4, 2.25), "energy": 340.0, "color": (1.0, 0.68, 0.24), "radius": 0.40},
            ],
        )


if __name__ == "__main__":
    main()
