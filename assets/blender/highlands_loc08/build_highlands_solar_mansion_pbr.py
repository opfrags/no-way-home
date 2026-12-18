"""LOC-08 Builder 1 (v2 Photorealistic): Highlands Fortified Solar Mansion.
Exports: assets/models/highlands_loc08/highlands_solar_mansion.glb (strictly <= 2.2 MB)
Preview: 01_solar_mansion_durawall.png (1280x720 Cycles AgX, 36 samples, denoised, golden-hour Harare surround)
"""
import argparse
import math
import os
import sys
import bpy
import bmesh
from mathutils import Vector, Matrix

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import highlands_pbr_common as C


def parse_args() -> argparse.Namespace:
    argv = sys.argv[sys.argv.index("--") + 1 :] if "--" in sys.argv else []
    p = argparse.ArgumentParser()
    p.add_argument("--out", required=True)
    p.add_argument("--preview", default="")
    p.add_argument("--samples", type=int, default=48)
    return p.parse_args(argv)


def _add_draped_curtain(
    name: str,
    loc: tuple,
    width: float,
    height: float,
    mat: bpy.types.Material,
    folds: int = 5,
    parent: bpy.types.Object | None = None,
) -> bpy.types.Object:
    """Create a realistic softly pleated linen curtain panel behind window glazing."""
    mesh = bpy.data.meshes.new(name)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    bm = bmesh.new()
    segs_x = folds * 3
    segs_z = 4
    grid = []
    for iz in range(segs_z + 1):
        vz = -height * 0.5 + (iz / segs_z) * height
        row = []
        for ix in range(segs_x + 1):
            t = ix / segs_x
            vx = -width * 0.5 + t * width
            # Gentle sinusoidal drape pleats, slightly fuller near bottom
            amp = 0.055 * (1.0 + 0.25 * (1.0 - iz / segs_z))
            vy = math.sin(t * folds * math.tau) * amp
            row.append(bm.verts.new((vx, vy, vz)))
        grid.append(row)
    uv_layer = bm.loops.layers.uv.verify()
    for iz in range(segs_z):
        for ix in range(segs_x):
            f = bm.faces.new([grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]])
            f.smooth = True
            for loop in f.loops:
                co = loop.vert.co
                loop[uv_layer].uv = ((co.x / max(width, 0.1)) + 0.5, (co.z / max(height, 0.1)) + 0.5)
    bm.to_mesh(mesh)
    bm.free()
    obj.location = loc
    obj.data.materials.append(mat)
    if parent is not None:
        obj.parent = parent
    return obj


def build_solar_mansion() -> dict:
    C.clear_scene()
    root = bpy.data.objects.new("HighlandsSolarMansionRoot", None)
    bpy.context.collection.objects.link(root)

    # -------------------------------------------------------------------------
    # Photorealistic Graded Harare PBR Materials (100% glTF-faithful, no Mix washout!)
    # -------------------------------------------------------------------------
    # Warm cream-sand rendered Harare architectural walls (matches real SBM Highlands luxury residence!)
    mat_stucco = C.make_repo_pbr_mat(
        "MansionArchitecturalStucco", "facades/modern_concrete", uv_scale=(1.4, 1.4, 1.0),
        grade_rgb=(1.48, 1.37, 1.16), lift_rgb=(0.15, 0.125, 0.085), gamma=0.84, contrast=1.18,
        weather_streaks=0.20, roughness_mult=1.08, normal_strength=0.72, tex_size=512, nrm_size=256,
    )
    # Weathered Highlands durawall plaster with subtle coping rain-streaks
    mat_durawall = C.make_repo_pbr_mat(
        "DurawallWeatheredPlaster", "facades/modern_concrete", uv_scale=(1.2, 1.2, 1.0),
        grade_rgb=(1.34, 1.25, 1.10), lift_rgb=(0.09, 0.08, 0.06), gamma=0.88, contrast=1.22,
        weather_streaks=0.40, roughness_mult=1.12, normal_strength=0.85, tex_size=512, nrm_size=256,
    )
    # Zimbabwean dressed travertine stone cladding (ashlar courses + rich stone normal relief!)
    mat_travertine = C.make_repo_pbr_mat(
        "ZimbabweanTravertineClad", "facades/sandstone", uv_scale=(1.0, 1.0, 1.0),
        grade_rgb=(1.04, 0.97, 0.86), gamma=0.95, contrast=1.28, ashlar_courses=8,
        roughness_mult=1.04, normal_strength=1.18, tex_size=512, nrm_size=256,
    )
    mat_brick = C.make_repo_pbr_mat(
        "GatehouseTerracottaBrick", "facades/brick_terracotta", uv_scale=(1.5, 1.5, 1.0),
        contrast=1.12, roughness_mult=1.0, normal_strength=0.95, tex_size=512, nrm_size=256,
    )
    mat_pavers = C.make_repo_pbr_mat(
        "DrivewayCobblePavers", "harare_sidewalk_slabs", uv_scale=(2.4, 2.4, 1.0),
        albedo_file="plaza_albedo.jpg", normal_file="plaza_normal.jpg", rough_file="plaza_roughness.jpg",
        grade_rgb=(1.02, 0.99, 0.95), contrast=1.12, roughness_mult=0.98, normal_strength=0.95,
        tex_size=512, nrm_size=256,
    )
    mat_kerb = C.make_repo_pbr_mat(
        "DressedKerbCoping", "kerb_stone", uv_scale=(1.4, 1.4, 1.0),
        grade_rgb=(0.98, 0.95, 0.90), contrast=1.12, roughness_mult=1.05, normal_strength=0.85,
        tex_size=384, nrm_size=256, use_rough_map=False,
    )
    # Real grass_highveld PBR graded to lush Highlands irrigated lawn (zero flat olive!)
    mat_lawn = C.make_repo_pbr_mat(
        "HighlandsManicuredLawn", "grass_highveld", uv_scale=(2.2, 2.2, 1.0),
        grade_rgb=(0.88, 1.38, 0.72), gamma=0.88, contrast=1.24, roughness_mult=1.15,
        normal_strength=0.95, tex_size=512, nrm_size=256, use_rough_map=True,
    )
    mat_soil = C.make_repo_pbr_mat(
        "HarareFlowerbedEarth", "harare_earth", uv_scale=(2.2, 2.2, 1.0),
        grade_rgb=(0.95, 0.88, 0.82), contrast=1.15, roughness_mult=1.18,
        normal_strength=1.05, tex_size=384, nrm_size=256, use_rough_map=False,
    )
    mat_roof = C.make_roof_tile_mat(
        "HarareHippedConcreteTile", base_rgb=(0.76, 0.72, 0.65), seed=41,
    )
    mat_fascia_cream = C.make_solid_pbr_mat("RoofFasciaCream", (0.86, 0.82, 0.74, 1.0), roughness=0.58)
    mat_geyser_tank = C.make_solid_pbr_mat("SolarGeyserCylinder", (0.72, 0.75, 0.78, 1.0), roughness=0.24, metallic=0.88)
    mat_copper = C.make_solid_pbr_mat("SolarCopperPipe", (0.76, 0.42, 0.24, 1.0), roughness=0.28, metallic=0.92)
    mat_terracotta_urn = C.make_solid_pbr_mat("PatioTerracottaUrn", (0.64, 0.36, 0.22, 1.0), roughness=0.72)
    mat_umbrella_terra = C.make_solid_pbr_mat("PatioUmbrellaTerracotta", (0.62, 0.24, 0.15, 1.0), roughness=0.82)
    mat_umbrella_terra.use_backface_culling = False
    mat_agave = C.make_solid_pbr_mat("HighveldAgaveLeaf", (0.14, 0.34, 0.16, 1.0), roughness=0.48, coat_weight=0.25)

    mat_solar = C.make_solar_panel_mat("MansionMonoSolarPV")
    mat_timber = C.make_timber_plank_mat(
        "MansionMukwaTimber", base_rgb=(0.30, 0.17, 0.09), roughness=0.58, seed=19, planks=8, tex_size=512,
    )
    # Crystal-clear architectural glass (Alpha=0.09, IOR=1.12!) revealing warm furnished interiors
    mat_glass = C.make_clear_glass_mat("MansionClearGlass", tint=(0.88, 0.96, 0.98, 1.0), alpha=0.09, roughness=0.03, ior=1.12)
    mat_bal_glass = C.make_clear_glass_mat("BalconySafetyGlass", tint=(0.84, 0.94, 0.96, 1.0), alpha=0.14, roughness=0.04, ior=1.14)

    mat_aluminum = C.make_solid_pbr_mat("DarkBronzeAluminum", (0.07, 0.075, 0.085, 1.0), roughness=0.34, metallic=0.86)
    mat_steel = C.make_solid_pbr_mat("CharcoalSteel", (0.10, 0.11, 0.13, 1.0), roughness=0.38, metallic=0.82)
    mat_galv = C.make_solid_pbr_mat("GalvanizedSteel", (0.62, 0.66, 0.70, 1.0), roughness=0.30, metallic=0.90)
    mat_wire = C.make_solid_pbr_mat("ElectricFenceWire", (0.80, 0.84, 0.88, 1.0), roughness=0.20, metallic=0.96)
    mat_insulator = C.make_solid_pbr_mat("FenceBobbinBlack", (0.03, 0.03, 0.035, 1.0), roughness=0.35, metallic=0.05)
    mat_jojo = C.make_solid_pbr_mat("JoJoTankGreen", (0.07, 0.26, 0.13, 1.0), roughness=0.45, metallic=0.04)
    mat_dome_glass = C.make_solid_pbr_mat("CCTVDomeTint", (0.03, 0.035, 0.045, 1.0), roughness=0.08, metallic=0.25, coat_weight=0.9)

    # Interior furnishings & warm lighting materials (clearly visible through Alpha=0.09 glass!)
    mat_int_wall = C.make_solid_pbr_mat("InteriorWarmPlaster", (0.76, 0.69, 0.58, 1.0), roughness=0.82)
    mat_int_ceil = C.make_solid_pbr_mat("InteriorCeilingWhite", (0.86, 0.83, 0.77, 1.0), roughness=0.78)
    mat_curtain = C.make_solid_pbr_mat("DrapedLinenCurtain", (0.85, 0.80, 0.71, 1.0), roughness=0.88)
    mat_sofa = C.make_solid_pbr_mat("LoungeFabricSofa", (0.34, 0.31, 0.28, 1.0), roughness=0.85)
    mat_cushion = C.make_solid_pbr_mat("AccentOchreCushion", (0.62, 0.34, 0.12, 1.0), roughness=0.82)
    mat_art = C.make_solid_pbr_mat("WallArtCanvas", (0.58, 0.28, 0.14, 1.0), roughness=0.65)
    mat_downlight = C.make_solid_pbr_mat(
        "RecessedCeilingLED", (1.0, 0.90, 0.70, 1.0), roughness=0.15,
        emission=(1.0, 0.80, 0.46, 1.0), emission_strength=18.0,
    )
    mat_lamp_shade = C.make_solid_pbr_mat(
        "InteriorLampGlow", (1.0, 0.88, 0.65, 1.0), roughness=0.35,
        emission=(1.0, 0.76, 0.40, 1.0), emission_strength=9.5,
    )
    mat_sconce = C.make_solid_pbr_mat(
        "WarmPillarUplight", (1.0, 0.90, 0.66, 1.0), roughness=0.18,
        emission=(1.0, 0.80, 0.42, 1.0), emission_strength=7.5,
    )
    mat_warn_yellow = C.make_solid_pbr_mat("ElectricWarnYellow", (0.94, 0.72, 0.04, 1.0), roughness=0.38, metallic=0.08)
    mat_warn_black = C.make_solid_pbr_mat("ElectricWarnBlack", (0.025, 0.025, 0.03, 1.0), roughness=0.40, metallic=0.10)

    # Furrowed dark bark PBR + lush Msasa, Jacaranda & Agapanthus foliage!
    mat_bark = C.make_bark_pbr_mat("MsasaFurrowedBark", base_rgb=(0.20, 0.15, 0.11), seed=29)
    mat_msasa = C.make_leaf_card_mat(
        "MsasaEmeraldSprig", leaf_rgb=(0.09, 0.24, 0.08), highlight_rgb=(0.23, 0.39, 0.12), seed=21,
    )
    mat_jacaranda = C.make_leaf_card_mat(
        "JacarandaVioletSprig", leaf_rgb=(0.11, 0.25, 0.10), highlight_rgb=(0.20, 0.34, 0.14),
        blossom_rgb=(0.44, 0.30, 0.78), seed=33,
    )
    mat_agapanthus = C.make_shrub_card_mat(
        "HighlandsAgapanthus", leaf_rgb=(0.09, 0.28, 0.09), flower_rgb=(0.32, 0.36, 0.82), seed=47,
    )
    mat_hedge = C.make_shrub_card_mat(
        "HighlandsOrnamentalShrub", leaf_rgb=(0.10, 0.29, 0.08), flower_rgb=None, seed=59,
    )
    mat_bougainvillea = C.make_shrub_card_mat(
        "HarareBougainvillea", leaf_rgb=(0.10, 0.27, 0.08), flower_rgb=(0.76, 0.12, 0.42), seed=71,
    )

    # -------------------------------------------------------------------------
    # 1. Compound Ground, Manicured Lawn, Cobble Driveway, Kerbs & Flowerbeds
    # Compound footprint: X in [-16, 16] (32m), Y in [-13, 13] (26m)
    # South gate opening at X in [-0.6, 2.2], Y = -13.0. Mansion at (-0.5, +4.2).
    # -------------------------------------------------------------------------
    C.add_box("CompoundLawnBase", (0.0, 0.0, -0.06), (31.8, 25.8, 0.12), mat_lawn, uv_scale=0.18, parent=root)
    # Interlocking cobbled motor court & driveway apron extending cleanly to gate threshold
    C.add_box("MotorCourtPavers", (-0.8, -6.4, 0.015), (14.4, 13.6, 0.03), mat_pavers, uv_scale=0.32, parent=root)
    C.add_box("EastServiceWalk", (11.2, 1.5, 0.015), (7.6, 20.0, 0.03), mat_pavers, uv_scale=0.32, parent=root)
    # Beveled stone kerbs along driveway
    C.add_box("DriveKerbWest", (-8.12, -6.4, 0.065), (0.24, 13.6, 0.13), mat_kerb, bevel=0.02, parent=root)
    C.add_box("DriveKerbEast", (6.52, -8.5, 0.065), (0.24, 8.8, 0.13), mat_kerb, bevel=0.02, parent=root)

    # Landscaped Harare-Earth Flowerbeds framed by stone edging
    flowerbeds = [
        ("Bed_VerandaFront", (-1.8, -4.45, 0.09), (9.8, 1.15, 0.18)),
        ("Bed_WestDrive", (-9.05, -7.2, 0.08), (1.45, 9.6, 0.16)),
        ("Bed_SouthWestWall", (-10.4, -12.15, 0.08), (10.4, 1.25, 0.16)),
        ("Bed_SouthEastWall", (11.2, -12.15, 0.08), (8.2, 1.25, 0.16)),
        ("Bed_EastEntry", (7.4, -5.2, 0.08), (1.5, 4.6, 0.16)),
    ]
    for bname, bloc, bsize in flowerbeds:
        C.add_box(f"{bname}_Border", bloc, (bsize[0] + 0.18, bsize[1] + 0.18, bsize[2] * 0.95), mat_kerb, bevel=0.02, parent=root)
        C.add_box(f"{bname}_Soil", (bloc[0], bloc[1], bloc[2] + 0.02), bsize, mat_soil, uv_scale=0.5, parent=root)

    # Ornamental Agapanthus & Leaf-Card Garden Shrubs planted in flowerbeds
    agapanthus_pts = [
        (-5.6, -4.45, 0.16), (-3.8, -4.45, 0.16), (-2.0, -4.45, 0.16), (-0.2, -4.45, 0.16), (1.6, -4.45, 0.16),
        (-9.05, -10.8, 0.15), (-9.05, -8.6, 0.15), (-9.05, -6.2, 0.15), (-9.05, -4.0, 0.15),
        (-6.8, -12.15, 0.15), (-10.2, -12.15, 0.15), (-13.6, -12.15, 0.15),
        (8.6, -12.15, 0.15), (11.4, -12.15, 0.15), (14.2, -12.15, 0.15),
        (7.4, -6.5, 0.15), (7.4, -4.5, 0.15),
    ]
    C.add_shrub_cluster("GardenAgapanthusClumps", agapanthus_pts, mat_agapanthus, radius=0.52, height=0.72, seed=41, parent=root)
    hedge_pts = [
        (-4.7, -4.45, 0.16), (-2.9, -4.45, 0.16), (-1.1, -4.45, 0.16), (0.7, -4.45, 0.16),
        (-9.05, -9.7, 0.15), (-9.05, -7.4, 0.15), (-9.05, -5.1, 0.15),
        (-8.5, -12.15, 0.15), (-12.0, -12.15, 0.15), (10.0, -12.15, 0.15), (12.8, -12.15, 0.15),
        (7.4, -5.5, 0.15), (7.4, -3.5, 0.15),
    ]
    C.add_shrub_cluster("GardenOrnamentalShrubs", hedge_pts, mat_hedge, radius=0.55, height=0.62, seed=67, parent=root)

    # Sculpted 3D Highveld Agave rosettes, garden palms & magenta Bougainvillea (matching real Harare SBM residence!)
    agave_pts = [
        (-10.8, -5.2, 0.02), (-9.8, -6.1, 0.02), (-11.3, -6.5, 0.02),
        (-9.05, -3.2, 0.14), (7.4, -7.2, 0.14), (-6.3, -4.45, 0.16),
    ]
    C.add_agave_rosette("HighlandsAgaveRosettes", agave_pts, mat_agave, radius=0.78, seed=131, parent=root)
    boug_pts = [
        (-12.2, -12.15, 0.18), (-7.6, -12.15, 0.18), (9.5, -12.15, 0.18),
        (13.4, -12.15, 0.18), (-9.05, -8.2, 0.18),
    ]
    C.add_shrub_cluster("DurawallBougainvillea", boug_pts, mat_bougainvillea, radius=0.68, height=0.92, seed=89, parent=root)
    C.add_garden_palm("CourtyardPalm_West", (-10.6, -3.4, 0.0), mat_bark, mat_msasa, height=3.4, seed=211, parent=root)
    C.add_garden_palm("EntryPalm_East", (5.4, -4.2, 0.0), mat_bark, mat_msasa, height=2.9, seed=223, parent=root)

    # -------------------------------------------------------------------------
    # 2. 3m Weathered Plastered Durawall + Coping Stones + 6-Strand Electric Fence
    #    + 3D-Extruded Yellow/Black Warning Signs + Subtle Pillar Uplights
    # -------------------------------------------------------------------------
    def build_durawall_run(tag: str, x0: float, y0: float, x1: float, y1: float, plaques: int = 2, uplights: bool = False) -> None:
        dx, dy = x1 - x0, y1 - y0
        length = math.hypot(dx, dy)
        ang = math.atan2(dy, dx)
        mx, my = (x0 + x1) * 0.5, (y0 + y1) * 0.5
        # Dressed travertine base plinth (0.58m), weathered plastered body (2.32m), beveled coping stones (0.14m)
        C.add_box(f"{tag}_Plinth", (mx, my, 0.29), (length, 0.44, 0.58), mat_travertine, rot=(0, 0, ang), bevel=0.02, uv_scale=0.45, parent=root)
        C.add_box(f"{tag}_Body", (mx, my, 1.74), (length, 0.34, 2.32), mat_durawall, rot=(0, 0, ang), uv_scale=0.36, parent=root)
        C.add_box(f"{tag}_Coping", (mx, my, 2.97), (length + 0.08, 0.48, 0.14), mat_kerb, rot=(0, 0, ang), bevel=0.02, uv_scale=0.5, parent=root)
        # Subtle drip overhang fillet beneath coping
        C.add_box(f"{tag}_CopingLip", (mx, my, 2.88), (length + 0.04, 0.40, 0.04), mat_steel, rot=(0, 0, ang), parent=root)

        n_bays = max(2, int(round(length / 3.4)))
        ux, uy = dx / length, dy / length
        nx, ny = -uy, ux

        # Batch fence posts & black bobbins into 2 clean meshes per wall run (saves huge GLB overhead!)
        bm_posts = bmesh.new()
        bm_bobs = bmesh.new()
        rot_z = Matrix.Rotation(ang, 4, "Z")
        for i in range(n_bays + 1):
            t = i / n_bays
            px, py = x0 + dx * t, y0 + dy * t
            C.add_box(f"{tag}_Pier_{i}", (px, py, 1.54), (0.54, 0.54, 3.08), mat_travertine, rot=(0, 0, ang), bevel=0.02, uv_scale=0.45, parent=root)
            C.add_box(f"{tag}_PierCap_{i}", (px, py, 3.13), (0.64, 0.64, 0.11), mat_kerb, rot=(0, 0, ang), bevel=0.018, parent=root)
            # Subtle warm architectural pillar uplight on south-facing piers
            if uplights and (i % 2 == 1):
                up_x, up_y = px - nx * 0.29, py - ny * 0.29
                C.add_box(f"{tag}_UplightBody_{i}", (up_x, up_y, 2.15), (0.12, 0.10, 0.26), mat_aluminum, rot=(0, 0, ang), bevel=0.01, parent=root)
                C.add_box(f"{tag}_UplightLens_{i}", (up_x, up_y, 2.29), (0.09, 0.08, 0.03), mat_sconce, rot=(0, 0, ang), parent=root)

            # Galvanized 8-strand electric-fence steel bracket post + bobbins
            m_p = Matrix.Translation((px, py, 3.60)) @ rot_z @ Matrix.Diagonal((0.044, 0.044, 1.06, 1.0))
            bmesh.ops.create_cube(bm_posts, size=1.0, matrix=m_p)
            if "South" in tag or (i % 2 == 0):
                for si in range(8 if "South" in tag else 4):
                    sz = 3.16 + si * (0.125 if "South" in tag else 0.25)
                    m_b = Matrix.Translation((px, py, sz)) @ rot_z @ Matrix.Diagonal((0.058, 0.072, 0.028, 1.0))
                    bmesh.ops.create_cube(bm_bobs, size=1.0, matrix=m_b)

        for suffix, bm_x, mat_x in [("FencePosts", bm_posts, mat_galv), ("FenceBobbins", bm_bobs, mat_insulator)]:
            C._apply_box_uvs(bm_x, 1.0)
            m_dat = bpy.data.meshes.new(f"{tag}_{suffix}")
            bm_x.to_mesh(m_dat)
            bm_x.free()
            o_x = bpy.data.objects.new(f"{tag}_{suffix}", m_dat)
            bpy.context.collection.objects.link(o_x)
            o_x.data.materials.append(mat_x)
            o_x.parent = root

        # 8 taut energized strands
        for si in range(8):
            sz = 3.16 + si * 0.125
            C.add_tube_between(f"{tag}_Strand_{si}", (x0, y0, sz), (x1, y1, sz), 0.008, mat_wire, segments=4, parent=root)

        # Crisp 3D-extruded yellow/black electric-fence warning signs facing outward!
        for pi in range(plaques):
            t = (pi + 0.5) / plaques
            wx, wy = x0 + dx * t - nx * 0.18, y0 + dy * t - ny * 0.18
            plaque_root = bpy.data.objects.new(f"{tag}_WarnSign_{pi}", None)
            bpy.context.collection.objects.link(plaque_root)
            plaque_root.location = (wx, wy, 3.48)
            plaque_root.rotation_euler = (0.0, 0.0, ang)
            plaque_root.parent = root
            # Yellow aluminum plate + crisp black frame border
            C.add_box(f"{tag}_WarnPlate_{pi}", (0.0, 0.0, 0.0), (0.42, 0.022, 0.28), mat_warn_yellow, bevel=0.004, parent=plaque_root)
            C.add_box(f"{tag}_WarnFrameT_{pi}", (0.0, -0.012, 0.13), (0.42, 0.012, 0.022), mat_warn_black, parent=plaque_root)
            C.add_box(f"{tag}_WarnFrameB_{pi}", (0.0, -0.012, -0.13), (0.42, 0.012, 0.022), mat_warn_black, parent=plaque_root)
            # Only add 3D TTF lettering on prominent South front plaques (saves tris on rear/side walls)
            if "South" in tag:
                C.add_3d_text(
                    f"{tag}_WarnTxt1_{pi}", "DANGER", (0.0, -0.016, 0.048), mat_warn_black,
                    size=0.072, extrude=0.005, font_path=C.FONT_SANS_BOLD, resolution=1, bevel=0.0, parent=plaque_root,
                )
                C.add_3d_text(
                    f"{tag}_WarnTxt2_{pi}", "ELECTRIC FENCE", (0.0, -0.016, -0.048), mat_warn_black,
                    size=0.042, extrude=0.004, font_path=C.FONT_SANS_BOLD, resolution=1, bevel=0.0, parent=plaque_root,
                )

    # South durawall split around motorized driveway gate (X in [-4.4, +2.4])
    build_durawall_run("Durawall_SouthWest", -16.0, -13.0, -4.4, -13.0, plaques=2, uplights=True)
    build_durawall_run("Durawall_SouthEast", 2.4, -13.0, 16.0, -13.0, plaques=2, uplights=True)
    build_durawall_run("Durawall_West", -16.0, -13.0, -16.0, 13.0, plaques=2)
    build_durawall_run("Durawall_North", -16.0, 13.0, 16.0, 13.0, plaques=2)
    build_durawall_run("Durawall_EastSouth", 16.0, -13.0, 16.0, -9.5, plaques=1)
    build_durawall_run("Durawall_EastNorth", 16.0, -5.5, 16.0, 13.0, plaques=1)

    # -------------------------------------------------------------------------
    # 3. Motorized Steel Sliding Gate, Pillar Uplights & Brick Guardhouse w/ Louvers + CCTV Dome
    # -------------------------------------------------------------------------
    for gx, gname in [(-4.4, "GatePierW"), (2.4, "GatePierE")]:
        C.add_box(gname, (gx, -13.0, 1.72), (0.88, 0.88, 3.44), mat_travertine, bevel=0.03, uv_scale=0.45, parent=root)
        C.add_box(f"{gname}_Cap", (gx, -13.0, 3.50), (0.98, 0.98, 0.12), mat_kerb, bevel=0.02, parent=root)
        # Architectural lantern cage + pillar uplight washer
        C.add_box(f"{gname}_LampFrame", (gx, -13.0, 3.74), (0.34, 0.34, 0.36), mat_aluminum, bevel=0.015, parent=root)
        C.add_box(f"{gname}_LampCore", (gx, -13.0, 3.74), (0.26, 0.36, 0.26), mat_sconce, parent=root)
        C.add_box(f"{gname}_Uplight", (gx, -13.48, 2.25), (0.14, 0.12, 0.28), mat_aluminum, bevel=0.01, parent=root)
        C.add_box(f"{gname}_UplightGlow", (gx, -13.48, 2.40), (0.10, 0.08, 0.03), mat_sconce, parent=root)
    # Brass street number plaque "42 ENTERPRISE" on East Gate Pier
    C.add_box("GateHouseNumberBacking", (2.4, -13.46, 1.85), (0.52, 0.03, 0.24), mat_aluminum, bevel=0.008, parent=root)
    C.add_3d_text("GateHouseNumberTxt", "42", (2.4, -13.49, 1.85), mat_sconce, size=0.14, extrude=0.008, font_path=C.FONT_SERIF_BOLD, resolution=2, parent=root)

    # Sliding gate (slid left so driveway opening X in [-0.6, 2.2] stays 100% walkable!)
    C.add_box("GateTrackRail", (-1.0, -12.65, 0.03), (12.8, 0.14, 0.06), mat_steel, parent=root)
    gate_cx = -3.8
    C.add_box("SlidingGateFrameTop", (gate_cx, -12.65, 2.68), (6.4, 0.12, 0.12), mat_aluminum, bevel=0.015, parent=root)
    C.add_box("SlidingGateFrameBot", (gate_cx, -12.65, 0.20), (6.4, 0.12, 0.16), mat_aluminum, bevel=0.015, parent=root)
    C.add_box("SlidingGateLowerPanel", (gate_cx, -12.65, 0.84), (6.2, 0.06, 1.14), mat_steel, parent=root)
    C.add_box("SlidingGateTimberInlay", (gate_cx, -12.68, 0.84), (5.8, 0.04, 0.92), mat_timber, uv_scale=0.5, parent=root)
    # Batch gate pickets
    bm_pickets = bmesh.new()
    for bi in range(18):
        bx = gate_cx - 2.95 + bi * 0.345
        m_pk = Matrix.Translation((bx, -12.65, 1.98)) @ Matrix.Diagonal((0.042, 0.042, 1.28, 1.0))
        bmesh.ops.create_cube(bm_pickets, size=1.0, matrix=m_pk)
    C._apply_box_uvs(bm_pickets, 1.0)
    m_pk_mesh = bpy.data.meshes.new("SlidingGatePickets")
    bm_pickets.to_mesh(m_pk_mesh)
    bm_pickets.free()
    o_pk = bpy.data.objects.new("SlidingGatePickets", m_pk_mesh)
    bpy.context.collection.objects.link(o_pk)
    o_pk.data.materials.append(mat_aluminum)
    o_pk.parent = root

    C.add_box("GateMotorUnit", (-5.2, -12.15, 0.34), (0.48, 0.38, 0.56), mat_steel, bevel=0.02, parent=root)
    C.add_box("IntercomPedestal", (3.25, -13.55, 0.68), (0.24, 0.24, 1.36), mat_aluminum, bevel=0.015, parent=root)
    C.add_box("IntercomScreen", (3.25, -13.68, 1.16), (0.14, 0.03, 0.20), mat_sconce, parent=root)

    # Brick Guardhouse Kiosk (X=5.0, Y=-11.0) with recessed clear window, steel louvers, CCTV dome & downpipe!
    C.add_box("GuardhouseBase", (5.0, -11.0, 0.09), (3.7, 3.3, 0.18), mat_travertine, bevel=0.02, parent=root)
    # Split south wall around real recessed window opening
    C.add_box("Guardhouse_WallN", (5.0, -9.72, 1.50), (3.2, 0.26, 2.66), mat_brick, uv_scale=0.55, parent=root)
    C.add_box("Guardhouse_WallE", (6.47, -11.0, 1.50), (0.26, 2.8, 2.66), mat_brick, uv_scale=0.55, parent=root)
    C.add_box("Guardhouse_WallW", (3.53, -11.0, 1.50), (0.26, 2.8, 2.66), mat_brick, uv_scale=0.55, parent=root)
    C.add_box("Guardhouse_SouthLow", (5.0, -12.27, 0.68), (3.2, 0.26, 1.02), mat_brick, uv_scale=0.55, parent=root)
    C.add_box("Guardhouse_SouthTop", (5.0, -12.27, 2.54), (3.2, 0.26, 0.58), mat_brick, uv_scale=0.55, parent=root)
    C.add_box("Guardhouse_SouthPierW", (3.72, -12.27, 1.72), (0.64, 0.26, 1.08), mat_brick, uv_scale=0.55, parent=root)
    C.add_box("Guardhouse_SouthPierE", (6.28, -12.27, 1.72), (0.64, 0.26, 1.08), mat_brick, uv_scale=0.55, parent=root)
    # Interior warm guard desk & glowing security monitor behind clear glass
    C.add_box("Guardhouse_IntDesk", (5.0, -11.55, 0.92), (2.2, 0.72, 0.08), mat_timber, parent=root)
    C.add_box("Guardhouse_IntLight", (5.0, -11.1, 2.74), (0.8, 0.35, 0.06), mat_downlight, parent=root)
    C.add_box("Guardhouse_WindowGlass", (5.0, -12.27, 1.72), (1.92, 0.04, 1.06), mat_glass, parent=root)
    C.add_box("Guardhouse_WinLintel", (5.0, -12.30, 2.30), (2.15, 0.32, 0.12), mat_kerb, bevel=0.015, parent=root)
    C.add_box("Guardhouse_WinSill", (5.0, -12.32, 1.16), (2.15, 0.34, 0.10), mat_kerb, bevel=0.015, parent=root)
    for gmx in [4.04, 5.0, 5.96]:
        C.add_box(f"Guardhouse_WinFrame_{gmx:.1f}", (gmx, -12.29, 1.72), (0.06, 0.12, 1.08), mat_aluminum, parent=root)
    # Steel security louvers on west guardhouse wall facing driveway!
    C.add_box("Guardhouse_LouverFrame", (3.38, -11.0, 1.78), (0.08, 1.25, 0.88), mat_aluminum, parent=root)
    for li in range(7):
        C.add_box(
            f"Guardhouse_Louver_{li}", (3.36, -11.0, 1.42 + li * 0.12), (0.10, 1.15, 0.026),
            mat_steel, rot=(0, math.radians(-30), 0), parent=root,
        )
    # Roof slab, drip-edge steel fascia, wood soffit, downpipe & CCTV dome camera!
    C.add_box("GuardhouseRoof", (5.0, -11.0, 3.00), (4.2, 3.8, 0.24), mat_roof, bevel=0.025, parent=root)
    C.add_box("GuardhouseFascia", (5.0, -11.0, 2.94), (4.28, 3.88, 0.16), mat_aluminum, bevel=0.015, parent=root)
    C.add_box("GuardhouseSoffit", (5.0, -11.0, 2.84), (4.05, 3.65, 0.05), mat_timber, uv_scale=0.5, parent=root)
    C.add_cylinder("GuardhouseDownpipe", (3.40, -12.38, 1.48), 0.042, 2.75, mat_aluminum, segments=8, parent=root)
    # CCTV dome camera under guardhouse eaves + security pole bullet cam
    C.add_cylinder("GuardhouseCCTVDomeBase", (3.42, -12.55, 2.78), 0.10, 0.06, mat_stucco, segments=12, parent=root)
    C.add_cylinder("GuardhouseCCTVDomeLens", (3.42, -12.55, 2.72), 0.08, 0.08, mat_dome_glass, segments=12, parent=root)
    C.add_cylinder("CCTVPole", (3.0, -12.1, 2.15), 0.055, 4.3, mat_galv, segments=8, parent=root)
    C.add_box("CCTVCamHousing", (3.0, -12.38, 4.15), (0.14, 0.36, 0.14), mat_stucco, rot=(math.radians(-18), 0, 0), bevel=0.02, parent=root)

    # -------------------------------------------------------------------------
    # 4. Double-Storey Luxury Harare Solar Mansion (16m x 11.5m x 7.5m)
    #    REAL Recessed Furnished Warm Interiors behind Crystal-Clear Glass!
    #    Centered at X=-0.5, Y=+4.2 (south glass wall at Y=-0.55)
    # -------------------------------------------------------------------------
    mx, my = -0.5, 4.2
    # Raised dressed-travertine podium & warm mukwa veranda timber deck
    C.add_box("MansionPodium", (mx, my - 0.5, 0.20), (17.4, 13.5, 0.40), mat_travertine, bevel=0.03, uv_scale=0.45, parent=root)
    C.add_box("VerandaTimberDeck", (mx - 1.2, my - 6.3, 0.42), (10.6, 3.2, 0.08), mat_timber, uv_scale=0.38, parent=root)
    for si in range(3):
        C.add_box(f"EntryStep_{si}", (mx + 3.2, my - 7.35 - si * 0.34, 0.34 - si * 0.11), (3.5, 0.36, 0.12), mat_kerb, bevel=0.015, parent=root)

    # --- GROUND FLOOR OPEN SHELL (Real interior lounge cavity Y in [my-4.7, my-0.5]!) ---
    # Solid rear/north core behind the open lounge (Y in [my-0.6, my+5.5])
    C.add_box("GF_RearCore", (mx, my + 2.45, 2.05), (15.6, 6.1, 3.30), mat_stucco, bevel=0.02, uv_scale=0.35, parent=root)
    # West wall & East wing solid enclosure flanking the wide recessed lounge opening
    C.add_box("GF_WestWall", (mx - 7.55, my - 2.65, 2.05), (0.65, 4.4, 3.30), mat_stucco, uv_scale=0.35, parent=root)
    C.add_box("GF_WestStonePier", (mx - 7.45, my - 4.78, 2.05), (1.35, 0.88, 3.30), mat_travertine, bevel=0.03, uv_scale=0.45, parent=root)
    C.add_box("GF_EastWingBody", (mx + 5.75, my - 2.65, 2.05), (4.2, 4.4, 3.30), mat_stucco, uv_scale=0.35, parent=root)
    # Prominent dressed travertine double-height East stone feature tower + crisp shadow reveals!
    C.add_box("GF_EastStoneFeature", (mx + 5.65, my - 4.78, 3.88), (4.55, 0.78, 6.95), mat_travertine, bevel=0.03, uv_scale=0.42, parent=root)
    # Architectural horizontal dark reveal grooves across East stone tower & stucco flanks
    for rz in [1.95, 3.82, 5.55]:
        C.add_box(f"EastTowerReveal_{rz:.1f}", (mx + 5.65, my - 5.18, rz), (4.60, 0.05, 0.055), mat_aluminum, parent=root)
    # Ground-floor interior warm lounge room (Y from my-4.5 to my-0.65, X from mx-6.9 to mx+3.6)
    C.add_box("GF_IntFloor", (mx - 1.6, my - 2.65, 0.43), (10.6, 4.2, 0.06), mat_timber, uv_scale=0.45, parent=root)
    C.add_box("GF_IntBackWall", (mx - 1.6, my - 0.65, 2.02), (10.6, 0.14, 3.20), mat_int_wall, parent=root)
    C.add_box("GF_IntWestWall", (mx - 6.85, my - 2.65, 2.02), (0.14, 4.1, 3.20), mat_int_wall, parent=root)
    C.add_box("GF_IntEastWall", (mx + 3.65, my - 2.65, 2.02), (0.14, 4.1, 3.20), mat_int_wall, parent=root)
    C.add_box("GF_IntCeiling", (mx - 1.6, my - 2.65, 3.58), (10.6, 4.2, 0.08), mat_int_ceil, parent=root)
    # Recessed ceiling LED downlights visible inside lounge
    for dlx in [mx - 5.2, mx - 2.8, mx - 0.4, mx + 2.0]:
        C.add_cylinder(f"GF_Downlight_{dlx:.1f}", (dlx, my - 2.7, 3.52), 0.14, 0.04, mat_downlight, segments=10, parent=root)
    # Lounge furnishings visible through crystal-clear glass: L-sofa, cushions, coffee table, warm floor lamp, dining set, wall art!
    C.add_box("GF_SofaBase", (mx - 3.6, my - 2.0, 0.72), (3.4, 0.96, 0.48), mat_sofa, bevel=0.04, parent=root)
    C.add_box("GF_SofaBack", (mx - 3.6, my - 1.56, 1.06), (3.4, 0.24, 0.56), mat_sofa, bevel=0.04, parent=root)
    C.add_box("GF_SofaChaise", (mx - 4.95, my - 2.65, 0.72), (0.98, 1.75, 0.48), mat_sofa, bevel=0.04, parent=root)
    for ci, cx in enumerate([mx - 4.6, mx - 3.2, mx - 2.3]):
        C.add_box(f"GF_Cushion_{ci}", (cx, my - 1.78, 1.05), (0.42, 0.16, 0.36), mat_cushion, bevel=0.03, parent=root)
    C.add_box("GF_CoffeeTable", (mx - 3.1, my - 3.15, 0.66), (1.55, 0.82, 0.08), mat_timber, bevel=0.015, parent=root)
    C.add_cylinder("GF_FloorLampPole", (mx - 1.5, my - 1.8, 1.22), 0.025, 1.55, mat_aluminum, segments=8, parent=root)
    C.add_cylinder("GF_FloorLampShade", (mx - 1.5, my - 1.8, 2.02), 0.28, 0.34, mat_lamp_shade, radius2=0.20, segments=12, parent=root)
    # Framed abstract artwork on backlit interior rear wall
    C.add_box("GF_ArtFrame", (mx - 3.5, my - 0.76, 2.15), (2.15, 0.06, 1.25), mat_aluminum, parent=root)
    C.add_box("GF_ArtCanvas", (mx - 3.5, my - 0.79, 2.15), (1.98, 0.04, 1.08), mat_art, parent=root)
    # Dining table & warm hanging pendant in east half of lounge
    C.add_box("GF_DiningTable", (mx + 0.6, my - 2.7, 1.14), (2.1, 1.05, 0.08), mat_timber, bevel=0.015, parent=root)
    C.add_cylinder("GF_DiningPendant", (mx + 0.6, my - 2.7, 2.42), 0.24, 0.22, mat_lamp_shade, radius2=0.14, segments=12, parent=root)
    # Draped linen curtains framing left & right edges of ground-floor glass!
    _add_draped_curtain("GF_CurtainWest", (mx - 6.15, my - 4.46, 1.98), 1.15, 2.90, mat_curtain, folds=5, parent=root)
    _add_draped_curtain("GF_CurtainEast", (mx + 1.65, my - 4.46, 1.98), 1.05, 2.90, mat_curtain, folds=5, parent=root)

    # Recessed dark-charcoal aluminum frame, sliding track, mullions & crystal-clear glass (Alpha=0.09!)
    C.add_box("GF_SlidingGlass", (mx - 2.25, my - 4.68, 1.96), (8.6, 0.04, 2.92), mat_glass, parent=root)
    C.add_box("GF_WindowLintelStone", (mx - 2.25, my - 4.78, 3.52), (8.95, 0.34, 0.16), mat_kerb, bevel=0.015, parent=root)
    C.add_box("GF_GlassHeader", (mx - 2.25, my - 4.70, 3.42), (8.75, 0.18, 0.10), mat_aluminum, parent=root)
    C.add_box("GF_GlassSillTrack", (mx - 2.25, my - 4.70, 0.48), (8.75, 0.18, 0.08), mat_aluminum, parent=root)
    for mi in range(5):
        m_x = (mx - 6.55) + mi * 2.15
        C.add_box(f"GF_Mullion_{mi}", (m_x, my - 4.70, 1.96), (0.075, 0.15, 2.96), mat_aluminum, parent=root)

    # Veranda Timber Pergola Beams & Slender Charcoal Steel Columns + Warm Timber Soffit!
    C.add_box("PergolaBeamFront", (mx - 2.2, my - 7.65, 3.48), (9.6, 0.22, 0.24), mat_aluminum, bevel=0.015, parent=root)
    for cx in [mx - 6.8, mx - 2.2, mx + 2.4]:
        C.add_box(f"PergolaCol_{cx:.1f}", (cx, my - 7.65, 1.94), (0.18, 0.18, 3.04), mat_aluminum, bevel=0.012, parent=root)
    # Batch veranda pergola timber rafters
    bm_raf = bmesh.new()
    for ri in range(13):
        rx = (mx - 6.6) + ri * 0.74
        m_r = Matrix.Translation((rx, my - 6.2, 3.56)) @ Matrix.Diagonal((0.075, 3.1, 0.15, 1.0))
        bmesh.ops.create_cube(bm_raf, size=1.0, matrix=m_r)
    C._apply_box_uvs(bm_raf, 0.5)
    m_raf = bpy.data.meshes.new("VerandaPergolaRafters")
    bm_raf.to_mesh(m_raf)
    bm_raf.free()
    o_raf = bpy.data.objects.new("VerandaPergolaRafters", m_raf)
    bpy.context.collection.objects.link(o_raf)
    o_raf.data.materials.append(mat_timber)
    o_raf.parent = root

    # Double-Height Entry Portico w/ Twin Classical Cylindrical Columns (from real SBM entry photo!) & Mukwa Pivot Door
    for col_x in [mx + 1.92, mx + 4.35]:
        C.add_box(f"PorticoColBase_{col_x:.1f}", (col_x, my - 5.95, 0.65), (0.48, 0.48, 0.52), mat_stucco, bevel=0.015, parent=root)
        C.add_cylinder(f"PorticoColumn_{col_x:.1f}", (col_x, my - 5.95, 2.24), 0.18, 2.75, mat_stucco, segments=16, parent=root)
    C.add_box("PivotDoorFrame", (mx + 3.12, my - 4.72, 1.92), (2.25, 0.18, 2.98), mat_aluminum, parent=root)
    C.add_box("PivotDoorTimber", (mx + 3.25, my - 4.76, 1.88), (1.58, 0.10, 2.86), mat_timber, bevel=0.018, uv_scale=0.45, parent=root)
    C.add_box("PivotDoorSidelight", (mx + 2.28, my - 4.72, 1.90), (0.42, 0.04, 2.86), mat_glass, parent=root)
    C.add_box("PivotDoorHandle", (mx + 2.70, my - 4.86, 1.56), (0.045, 0.08, 1.42), mat_galv, parent=root)
    C.add_box("PorticoCanopy", (mx + 3.2, my - 5.95, 3.68), (3.85, 2.45, 0.22), mat_fascia_cream, bevel=0.02, parent=root)
    C.add_box("PorticoWoodSoffit", (mx + 3.2, my - 5.95, 3.55), (3.65, 2.25, 0.04), mat_timber, uv_scale=0.45, parent=root)

    # Terracotta Ribbed Amphora Patio Urns & Terracotta Patio Umbrellas on Veranda Terrace (from SBM photo!)
    for ui, (ux, uy, us) in enumerate([
        (mx - 6.1, my - 6.7, 1.05),
        (mx - 0.1, my - 6.9, 1.12),
        (mx + 1.4, my - 6.8, 0.95),
    ]):
        C.add_cylinder(f"TerracottaUrnBase_{ui}", (ux, uy, 0.56), 0.16 * us, 0.22 * us, mat_terracotta_urn, radius2=0.22 * us, segments=12, parent=root)
        C.add_cylinder(f"TerracottaUrnBelly_{ui}", (ux, uy, 0.86 * us + 0.05), 0.22 * us, 0.44 * us, mat_terracotta_urn, radius2=0.27 * us, segments=14, parent=root)
        C.add_cylinder(f"TerracottaUrnNeck_{ui}", (ux, uy, 1.18 * us + 0.05), 0.26 * us, 0.24 * us, mat_terracotta_urn, radius2=0.16 * us, segments=12, parent=root)
        C.add_cylinder(f"TerracottaUrnLip_{ui}", (ux, uy, 1.32 * us + 0.05), 0.20 * us, 0.06 * us, mat_terracotta_urn, radius2=0.22 * us, segments=12, parent=root)

    C.add_market_umbrella(
        "VerandaUmbrella_W", (mx - 3.9, my - 6.45, 0.45), mat_umbrella_terra, mat_galv, mat_kerb,
        radius=1.55, height=2.45, sides=8, yaw=0.25, parent=root,
    )
    C.add_market_umbrella(
        "VerandaUmbrella_E", (mx - 1.2, my - 6.55, 0.45), mat_umbrella_terra, mat_galv, mat_kerb,
        radius=1.45, height=2.38, sides=8, yaw=-0.15, parent=root,
    )

    # --- UPPER STOREY: Cantilevered Balcony w/ Wood Soffit + Recessed Furnished Suite ---
    C.add_box("UF_CantileverSlab", (mx - 0.6, my - 1.2, 3.84), (16.5, 13.8, 0.34), mat_stucco, bevel=0.025, uv_scale=0.35, parent=root)
    C.add_box("UF_SlabFasciaTrim", (mx - 0.6, my - 8.12, 3.84), (16.56, 0.06, 0.36), mat_aluminum, parent=root)
    # Warm mukwa timber soffit lining the underside of the cantilevered balcony overhang!
    C.add_box("UF_BalconyWoodSoffit", (mx - 1.4, my - 6.3, 3.65), (14.4, 3.3, 0.05), mat_timber, uv_scale=0.42, parent=root)

    # Upper-floor real recessed interior shell (NOT a solid box hiding the glass!)
    C.add_box("UF_RearCore", (mx - 0.8, my + 2.4, 5.56), (14.8, 5.8, 3.14), mat_stucco, bevel=0.02, uv_scale=0.35, parent=root)
    C.add_box("UF_WestWing", (mx - 7.25, my - 2.35, 5.56), (1.95, 3.9, 3.14), mat_stucco, uv_scale=0.35, parent=root)
    C.add_box("UF_EastWing", (mx + 4.85, my - 2.35, 5.56), (3.55, 3.9, 3.14), mat_stucco, uv_scale=0.35, parent=root)
    # Architectural stucco reveal grooves on upper west & east wings
    for rz in [4.75, 5.65, 6.55]:
        C.add_box(f"UF_EastReveal_{rz:.1f}", (mx + 4.85, my - 4.32, rz), (3.58, 0.04, 0.045), mat_aluminum, parent=root)
    # Recessed upper master suite interior (X in [mx-6.3, mx+3.1], Y in [my-4.2, my-0.55])
    C.add_box("UF_IntFloor", (mx - 1.6, my - 2.35, 4.04), (9.6, 3.8, 0.06), mat_timber, uv_scale=0.45, parent=root)
    C.add_box("UF_IntBackWall", (mx - 1.6, my - 0.58, 5.54), (9.6, 0.14, 3.04), mat_int_wall, parent=root)
    C.add_box("UF_IntCeiling", (mx - 1.6, my - 2.35, 7.04), (9.6, 3.8, 0.08), mat_int_ceil, parent=root)
    for dlx in [mx - 4.6, mx - 1.8, mx + 1.0]:
        C.add_cylinder(f"UF_Downlight_{dlx:.1f}", (dlx, my - 2.5, 6.98), 0.14, 0.04, mat_downlight, segments=10, parent=root)
    # Master bed, headboard, warm glowing bedside lamps & draped linen curtains visible through glass!
    C.add_box("UF_BedFrame", (mx - 2.2, my - 1.75, 4.35), (2.25, 2.05, 0.45), mat_sofa, bevel=0.03, parent=root)
    C.add_box("UF_BedHeadboard", (mx - 2.2, my - 0.72, 4.92), (2.45, 0.16, 1.15), mat_timber, bevel=0.02, parent=root)
    C.add_box("UF_BedDuvet", (mx - 2.2, my - 1.92, 4.66), (2.15, 1.65, 0.22), mat_curtain, bevel=0.05, parent=root)
    for blx in [mx - 3.65, mx - 0.75]:
        C.add_cylinder(f"UF_BedLamp_{blx:.1f}", (blx, my - 1.15, 4.82), 0.16, 0.28, mat_lamp_shade, radius2=0.12, segments=10, parent=root)
    # Lounge reading chair & glowing floor lamp in upper east corner
    C.add_box("UF_LoungeChair", (mx + 1.35, my - 2.2, 4.42), (0.92, 0.90, 0.68), mat_cushion, bevel=0.04, parent=root)
    C.add_cylinder("UF_EastLamp", (mx + 2.25, my - 1.65, 5.45), 0.22, 0.28, mat_lamp_shade, radius2=0.16, segments=10, parent=root)
    _add_draped_curtain("UF_CurtainWest", (mx - 5.75, my - 3.96, 5.48), 1.05, 2.82, mat_curtain, folds=5, parent=root)
    _add_draped_curtain("UF_CurtainEast", (mx + 2.45, my - 3.96, 5.48), 1.05, 2.82, mat_curtain, folds=5, parent=root)

    # Upper crystal-clear sliding glass doors + clerestory transom bar + stone lintel + dark-bronze aluminum mullions
    C.add_box("UF_SlidingGlass", (mx - 1.65, my - 4.22, 5.48), (9.4, 0.04, 2.84), mat_glass, parent=root)
    C.add_box("UF_WindowLintel", (mx - 1.65, my - 4.30, 6.96), (9.65, 0.28, 0.14), mat_kerb, bevel=0.015, parent=root)
    C.add_box("UF_GlassHeader", (mx - 1.65, my - 4.24, 6.88), (9.50, 0.16, 0.09), mat_aluminum, parent=root)
    # Horizontal clerestory transom rail matching SBM Harare upper windows!
    C.add_box("UF_ClerestoryTransom", (mx - 1.65, my - 4.24, 6.26), (9.50, 0.12, 0.075), mat_aluminum, parent=root)
    C.add_box("UF_GlassTrack", (mx - 1.65, my - 4.24, 4.05), (9.50, 0.16, 0.07), mat_aluminum, parent=root)
    for mi in range(6):
        C.add_box(f"UF_Mullion_{mi}", ((mx - 6.35) + mi * 1.88, my - 4.24, 5.48), (0.075, 0.14, 2.86), mat_aluminum, parent=root)

    # Refined Dark-Bronze Metal Vertical-Baluster Balcony Balustrade (directly matching SBM Harare photo!)
    bal_y = my - 7.95
    C.add_box("BalconyHandrailFront", (mx - 1.4, bal_y, 5.06), (13.7, 0.07, 0.05), mat_aluminum, bevel=0.01, parent=root)
    C.add_box("BalconyBottomChannel", (mx - 1.4, bal_y, 4.04), (13.7, 0.06, 0.05), mat_aluminum, parent=root)
    C.add_box("BalconySubRail", (mx - 1.4, bal_y, 4.94), (13.7, 0.04, 0.03), mat_aluminum, parent=root)
    bm_bal = bmesh.new()
    for bi in range(44):
        bx = (mx - 8.15) + bi * 0.315
        is_post = (bi % 6 == 0)
        w_p = 0.045 if is_post else 0.018
        m_b = Matrix.Translation((bx, bal_y, 4.55)) @ Matrix.Diagonal((w_p, w_p, 1.02, 1.0))
        bmesh.ops.create_cube(bm_bal, size=1.0, matrix=m_b)
    # West & East return balustrades
    for side_x in [mx - 8.20, mx + 5.40]:
        for ri in range(10):
            ry = bal_y + 0.25 + ri * 0.34
            m_r = Matrix.Translation((side_x, ry, 4.55)) @ Matrix.Diagonal((0.018, 0.018, 1.02, 1.0))
            bmesh.ops.create_cube(bm_bal, size=1.0, matrix=m_r)
        C.add_box(f"BalconySideRail_{side_x:.1f}", (side_x, bal_y + 1.75, 5.06), (0.06, 3.55, 0.05), mat_aluminum, parent=root)
    C._apply_box_uvs(bm_bal, 1.0)
    m_bal = bpy.data.meshes.new("BalconyMetalBalusters")
    bm_bal.to_mesh(m_bal)
    bm_bal.free()
    o_bal = bpy.data.objects.new("BalconyMetalBalusters", m_bal)
    bpy.context.collection.objects.link(o_bal)
    o_bal.data.materials.append(mat_aluminum)
    o_bal.parent = root

    # Warm aged mukwa timber vertical louver screen on upper west wing (batched!)
    bm_louv = bmesh.new()
    for li in range(11):
        lx = (mx - 8.15) + li * 0.25
        m_l = Matrix.Translation((lx, my - 5.15, 5.54)) @ Matrix.Diagonal((0.065, 0.21, 3.06, 1.0))
        bmesh.ops.create_cube(bm_louv, size=1.0, matrix=m_l)
    C._apply_box_uvs(bm_louv, 0.45)
    m_louv = bpy.data.meshes.new("UpperTimberLouvers")
    bm_louv.to_mesh(m_louv)
    bm_louv.free()
    o_louv = bpy.data.objects.new("UpperTimberLouvers", m_louv)
    bpy.context.collection.objects.link(o_louv)
    o_louv.data.materials.append(mat_timber)
    o_louv.parent = root

    # Authentic Harare Low-Pitched Hipped Concrete-Tile Main Roof + Timber Eaves + Cream Chimney Stack!
    # Main roof base at Z=7.22, peak_h=2.05 (pitch ~17.5 deg matching real SBM Harare residence!)
    roof_cx, roof_cy, roof_z0 = mx - 0.45, my - 0.15, 7.22
    roof_sx, roof_sy, roof_peak = 17.8, 13.4, 2.05
    C.add_hipped_roof(
        "MansionHippedTileRoof", (roof_cx, roof_cy, roof_z0),
        size_x=roof_sx, size_y=roof_sy, peak_h=roof_peak,
        mat_tile=mat_roof, mat_fascia=mat_fascia_cream, mat_soffit=mat_timber,
        ridge_frac=0.46, eave_thick=0.18, parent=root,
    )
    # Plastered cream chimney stack rising cleanly through west roof slope (just like SBM photo!)
    C.add_box("MansionChimneyStack", (mx - 4.9, my + 0.45, 9.15), (0.68, 0.62, 1.85), mat_stucco, bevel=0.02, parent=root)
    C.add_cylinder("MansionChimneyCowl", (mx - 4.9, my + 0.45, 10.16), 0.22, 0.18, mat_aluminum, segments=12, parent=root)

    # Architectural rainwater downpipes with wall strap brackets at West & East front corners!
    for dname, dx, dy in [("Downpipe_SW", mx - 8.05, my - 4.78), ("Downpipe_SE", mx + 7.98, my - 4.78)]:
        C.add_cylinder(dname, (dx, dy, 3.68), 0.048, 6.75, mat_fascia_cream, segments=10, parent=root)
        for bz in [1.2, 3.2, 5.2, 6.8]:
            C.add_box(f"{dname}_Clip_{bz:.0f}", (dx, dy + 0.04, bz), (0.12, 0.09, 0.05), mat_galv, parent=root)

    # -------------------------------------------------------------------------
    # 5. Twin Rooftop Solar Geysers (Collector + Cylindrical Water Tanks)
    #    + Angled Monocrystalline PV Solar Array mounted cleanly along South Hipped Slope!
    # -------------------------------------------------------------------------
    # South roof slope rises from y_eave = roof_cy - roof_sy/2 (Z=7.22) to y_ridge = roof_cy (Z=9.27)
    slope_run = roof_sy * 0.5  # 6.7m
    slope_angle = math.atan2(roof_peak, slope_run)  # ~17.0 deg

    def roof_south_z(y_world: float) -> float:
        t = max(0.0, min(1.0, (y_world - (roof_cy - slope_run)) / slope_run))
        return roof_z0 + t * roof_peak

    # Twin Rooftop Solar Geysers with silver cylindrical insulated tanks (exact SBM Harare feature!)
    for gi, gx in enumerate([mx - 2.6, mx + 2.1]):
        gy_col = roof_cy - 1.95
        gz_col = roof_south_z(gy_col) + 0.14
        # Flat thermal collector panel flush on south roof slope
        C.add_box(
            f"SolarGeyserCollector_{gi}", (gx, gy_col, gz_col), (1.75, 1.95, 0.08),
            mat_solar, rot=(slope_angle, 0.0, 0.0), fit_uv=True, parent=root,
        )
        # Galvanized mounting rails under collector
        C.add_box(f"SolarGeyserFrame_{gi}", (gx, gy_col, gz_col - 0.06), (1.82, 2.02, 0.05), mat_galv, rot=(slope_angle, 0.0, 0.0), parent=root)
        # Horizontal cylindrical silver-galvanized 250L water tank mounted directly above collector!
        gy_tank = gy_col + 1.15
        gz_tank = roof_south_z(gy_tank) + 0.34
        C.add_cylinder(
            f"SolarGeyserTank_{gi}", (gx, gy_tank, gz_tank), 0.25, 1.62,
            mat_geyser_tank, rot=(0.0, math.radians(90.0), 0.0), segments=18, parent=root,
        )
        for ex_s in (-0.82, 0.82):
            C.add_cylinder(
                f"SolarGeyserEndCap_{gi}_{ex_s:.1f}", (gx + ex_s, gy_tank, gz_tank), 0.255, 0.06,
                mat_aluminum, rot=(0.0, math.radians(90.0), 0.0), segments=16, parent=root,
            )
            C.add_box(f"SolarGeyserCradle_{gi}_{ex_s:.1f}", (gx + ex_s * 0.65, gy_tank, gz_tank - 0.24), (0.08, 0.36, 0.28), mat_galv, parent=root)
        # Copper thermo-siphon feed pipes connecting collector to cylindrical tank
        for cp_x in (-0.42, 0.42):
            C.add_tube_between(
                f"SolarGeyserPipe_{gi}_{cp_x:.1f}",
                (gx + cp_x, gy_col + 0.85, gz_col + 0.16),
                (gx + cp_x, gy_tank - 0.12, gz_tank - 0.08),
                0.018, mat_copper, segments=6, parent=root,
            )

    # 12 Monocrystalline PV Solar Panels flush-racked in 2 lower rows across the south roof slope!
    panel_w, panel_d, panel_t = 1.10, 1.72, 0.055
    for row_idx, ry in enumerate([roof_cy - 4.75, roof_cy - 2.65]):
        rz = roof_south_z(ry) + 0.13
        xs = [mx - 5.4, mx - 4.1, mx - 2.8, mx - 1.5, mx - 0.2, mx + 1.1, mx + 2.4, mx + 3.7, mx + 5.0] if row_idx == 0 else [mx - 5.2, mx - 0.25, mx + 4.6]
        for ci, px in enumerate(xs):
            C.add_box(
                f"SolarPanel_R{row_idx}_C{ci}", (px, ry, rz), (panel_w, panel_d, panel_t),
                mat_solar, rot=(slope_angle, 0.0, 0.0), fit_uv=True, parent=root,
            )
            C.add_box(
                f"SolarRail_R{row_idx}_C{ci}", (px, ry, rz - 0.06), (panel_w + 0.08, 0.06, 0.06),
                mat_galv, rot=(slope_angle, 0.0, 0.0), parent=root,
            )

    C.add_box("RoofSolarCombiner", (mx + 6.4, my + 3.4, 7.65), (0.75, 0.45, 0.85), mat_galv, bevel=0.02, parent=root)
    # Dual Green 5000L JoJo Borehole Tanks on Rear West Stand
    C.add_box("JoJoStandDeck", (-12.2, 9.2, 2.25), (4.6, 2.5, 0.14), mat_steel, parent=root)
    for sx in [-14.3, -10.1]:
        for sy in [8.1, 10.3]:
            C.add_box(f"JoJoLeg_{sx:.0f}_{sy:.0f}", (sx, sy, 1.12), (0.14, 0.14, 2.24), mat_steel, parent=root)
    for ti, tx in enumerate([-13.3, -11.1]):
        C.add_cylinder(f"JoJoTank_{ti}", (tx, 9.2, 3.45), 0.98, 2.25, mat_jojo, segments=16, parent=root)
        C.add_cylinder(f"JoJoLid_{ti}", (tx, 9.2, 4.62), 0.32, 0.14, mat_steel, segments=10, parent=root)

    # Architectural Up/Down Wall Sconces on Travertine Feature Piers
    for sx in [mx - 7.45, mx + 4.05, mx + 7.25]:
        C.add_box(f"FacadeSconceBody_{sx:.1f}", (sx, my - 5.20, 2.38), (0.13, 0.12, 0.36), mat_aluminum, bevel=0.012, parent=root)
        C.add_box(f"FacadeSconceGlow_{sx:.1f}", (sx, my - 5.21, 2.38), (0.09, 0.08, 0.40), mat_sconce, parent=root)

    # -------------------------------------------------------------------------
    # 6. Gnarled Furrowed-Bark Leaf-Card Msasa & Jacaranda Trees!
    # -------------------------------------------------------------------------
    C.add_leaf_card_tree("MsasaTree_SW", (-12.6, -7.6, 0.0), mat_bark, mat_msasa, height=6.5, canopy_radius=2.85, seed=101, parent=root)
    C.add_leaf_card_tree("JacarandaTree_SE", (12.0, -8.6, 0.0), mat_bark, mat_jacaranda, height=6.9, canopy_radius=3.15, seed=202, parent=root)
    C.add_leaf_card_tree("MsasaTree_NW", (-12.8, 3.8, 0.0), mat_bark, mat_msasa, height=7.2, canopy_radius=3.1, seed=303, parent=root)
    C.add_leaf_card_tree("JacarandaTree_NE", (12.8, 9.2, 0.0), mat_bark, mat_jacaranda, height=6.6, canopy_radius=2.9, seed=404, parent=root)

    return {"mat_bark": mat_bark, "mat_msasa": mat_msasa, "mat_jacaranda": mat_jacaranda, "mat_lawn": mat_lawn, "mat_kerb": mat_kerb, "mat_pavers": mat_pavers}


def add_preview_harare_street_surround(mats: dict) -> None:
    """Preview-only grounded Harare suburban street surround (added AFTER GLB export!)."""
    sur = bpy.data.objects.new("PreviewHarareStreetSurround", None)
    bpy.context.collection.objects.link(sur)

    mat_asphalt = C.make_repo_pbr_mat(
        "HarareSuburbanAsphalt", "asphalt_harare", uv_scale=(3.5, 3.5, 1.0),
        grade_rgb=(0.78, 0.78, 0.80), contrast=1.18, roughness_mult=1.05, normal_strength=0.95,
        tex_size=512, nrm_size=256,
    )
    mat_sidewalk = C.make_repo_pbr_mat(
        "HarareVergeSidewalk", "concrete_sidewalk", uv_scale=(3.0, 3.0, 1.0),
        grade_rgb=(1.02, 0.99, 0.94), contrast=1.12, roughness_mult=1.05, normal_strength=0.80,
        tex_size=384, nrm_size=256,
    )
    mat_earth_verge = C.make_repo_pbr_mat(
        "HarareRoadsideEarth", "harare_earth", uv_scale=(4.0, 4.0, 1.0),
        grade_rgb=(0.92, 0.84, 0.78), roughness_mult=1.15, normal_strength=0.90,
        tex_size=384, nrm_size=256, use_rough_map=False,
    )
    mat_lane_paint = C.make_solid_pbr_mat("RoadCenterLine", (0.86, 0.84, 0.76, 1.0), roughness=0.72)

    # Expansive grounded Highlands lawn/earth backdrop so ZERO black void exists anywhere!
    C.add_box("SurroundHighveldTerrain", (0.0, 12.0, -0.18), (180.0, 160.0, 0.16), mats["mat_lawn"], uv_scale=0.14, parent=sur)
    # Roadside verge strip outside south durawall (Y in [-16.6, -13.1])
    C.add_box("SouthGrassVerge", (0.0, -14.8, -0.05), (96.0, 3.6, 0.08), mats["mat_lawn"], uv_scale=0.20, parent=sur)
    C.add_box("DrivewayApronCrossover", (-0.8, -14.9, 0.005), (7.6, 3.8, 0.04), mats["mat_pavers"], uv_scale=0.32, parent=sur)
    C.add_box("SouthSidewalkWalk", (0.0, -14.3, -0.01), (96.0, 1.4, 0.04), mat_sidewalk, uv_scale=0.35, parent=sur)
    C.add_box("StreetKerbNorth", (0.0, -16.6, 0.02), (110.0, 0.28, 0.18), mats["mat_kerb"], bevel=0.02, parent=sur)
    # Harare tarred suburban road (Enterprise / Hurworth Rd style)
    C.add_box("HarareAsphaltRoad", (0.0, -21.2, -0.06), (130.0, 9.2, 0.12), mat_asphalt, uv_scale=0.14, parent=sur)
    C.add_box("RoadRedEarthShoulder", (0.0, -26.4, -0.08), (130.0, 2.2, 0.10), mat_earth_verge, uv_scale=0.22, parent=sur)
    for di in range(-4, 5):
        C.add_box(f"RoadDash_{di}", (di * 6.5, -21.2, 0.006), (2.8, 0.14, 0.01), mat_lane_paint, parent=sur)

    # Background neighbouring Highlands trees framing the horizon naturally
    bg_trees = [
        ("BgJacaranda_W1", (-23.0, -8.0, 0.0), mats["mat_jacaranda"], 7.4, 3.3, 801),
        ("BgMsasa_W2", (-24.0, 10.0, 0.0), mats["mat_msasa"], 8.0, 3.5, 802),
        ("BgMsasa_N1", (-6.0, 22.0, 0.0), mats["mat_msasa"], 8.2, 3.6, 803),
        ("BgJacaranda_N2", (9.0, 21.0, 0.0), mats["mat_jacaranda"], 7.8, 3.4, 804),
        ("BgMsasa_E1", (24.0, 4.0, 0.0), mats["mat_msasa"], 7.6, 3.4, 805),
        ("BgJacaranda_E2", (23.0, -11.0, 0.0), mats["mat_jacaranda"], 7.2, 3.2, 806),
    ]
    for tname, tloc, tleaf, th, tr, tseed in bg_trees:
        C.add_leaf_card_tree(tname, tloc, mats["mat_bark"], tleaf, height=th, canopy_radius=tr, seed=tseed, parent=sur)


def main() -> None:
    args = parse_args()
    mats = build_solar_mansion()
    C.export_glb(args.out)
    if args.preview:
        add_preview_harare_street_surround(mats)
        C.render_cycles_agx_preview(
            out_png=args.preview,
            cam_loc=(-14.2, -21.8, 6.4),
            target_loc=(0.4, 1.8, 3.8),
            lens=30.0,
            night_mode=False,
            samples=args.samples,
            res_x=1280,
            res_y=720,
            exposure=-1.35,
            sun_elevation_deg=24.0,
            sun_rotation_deg=136.0,
            extra_lights=[
                # Warm backlit interior room lights shining through Alpha=0.09 crystal-clear glass!
                {"loc": (-2.6, 1.8, 2.7), "energy": 680.0, "color": (1.0, 0.78, 0.44), "radius": 0.65},
                {"loc": (0.2, 1.8, 2.7), "energy": 540.0, "color": (1.0, 0.80, 0.48), "radius": 0.55},
                {"loc": (-2.2, 2.1, 6.2), "energy": 640.0, "color": (1.0, 0.78, 0.45), "radius": 0.65},
                {"loc": (1.0, 2.1, 6.2), "energy": 420.0, "color": (1.0, 0.76, 0.42), "radius": 0.55},
                # Subtle warm guardhouse interior & gate pier uplight accents
                {"loc": (5.0, -11.2, 2.2), "energy": 180.0, "color": (1.0, 0.84, 0.54), "radius": 0.35},
                {"loc": (-4.4, -13.7, 2.5), "energy": 120.0, "color": (1.0, 0.78, 0.42), "radius": 0.25},
                {"loc": (2.4, -13.7, 2.5), "energy": 120.0, "color": (1.0, 0.78, 0.42), "radius": 0.25},
            ],
        )


if __name__ == "__main__":
    main()
