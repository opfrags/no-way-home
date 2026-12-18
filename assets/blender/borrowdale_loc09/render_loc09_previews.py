"""
LOC-09 (ZoneRoot_Borrowdale) — Cycles AgX 1280x720 Denoised AAA ArchViz Preview Renderer (v3 FP-07)
Renders:
  1. 01_borrowdale_village_winebar.png  (Sam Levy's Courtyard + Walkable Wine Bar + Village Context)
  2. 02_borrowdale_brooke_fortress.png  (Borrowdale Brooke Gatehouse + Board Fortress + Golf Estate)
"""

import math
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import bmesh
import bpy
from mathutils import Vector
import common_borrowdale_pbr as pbr

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
MODELS_DIR = os.path.join(REPO_ROOT, "assets", "models", "borrowdale_loc09")
DEFAULT_OUT_DIR = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/loc09_v3_previews"
HDRI_AFTERNOON = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/hdri_fp07/harare_afternoon.hdr"


def _setup_cycles_agx_hdri(samples: int = 56, width: int = 1280, height: int = 720,
                           hdri_rot_z_deg: float = 42.0, hdri_strength: float = 1.15,
                           sun_elev_deg: float = 34.0, sun_azim_deg: float = 136.0,
                           sun_energy: float = 3.2, exposure: float = -0.25):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.threads_mode = "FIXED"
    scene.render.threads = 2
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    try:
        scene.cycles.denoiser = "OPENIMAGEDENOISE"
    except Exception:
        pass
    scene.cycles.max_bounces = 8
    scene.cycles.diffuse_bounces = 4
    scene.cycles.glossy_bounces = 4
    scene.cycles.transmission_bounces = 6
    scene.cycles.transparent_max_bounces = 8

    scene.render.resolution_x = width
    scene.render.resolution_y = height
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"

    scene.view_settings.view_transform = "AgX"
    try:
        scene.view_settings.look = "AgX - Medium High Contrast"
    except Exception:
        scene.view_settings.look = "None"
    scene.view_settings.exposure = exposure
    scene.view_settings.gamma = 1.0

    # Real Southern African HDRI Sky (Kloofendal partly-cloudy blue sky!) — NEVER packed into GLBs
    world = bpy.data.worlds.new("HarareAfternoonHDRI")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = hdri_strength
    if os.path.exists(HDRI_AFTERNOON):
        tc = nt.nodes.new("ShaderNodeTexCoord")
        mp = nt.nodes.new("ShaderNodeMapping")
        mp.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(hdri_rot_z_deg))
        env = nt.nodes.new("ShaderNodeTexEnvironment")
        env.image = bpy.data.images.load(HDRI_AFTERNOON, check_existing=True)
        nt.links.new(tc.outputs["Generated"], mp.inputs["Vector"])
        nt.links.new(mp.outputs["Vector"], env.inputs["Vector"])
        nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    else:
        sky = nt.nodes.new("ShaderNodeTexSky")
        sky.sky_type = "NISHITA"
        sky.sun_disc = True
        sky.sun_elevation = math.radians(sun_elev_deg)
        sky.sun_rotation = math.radians(sun_azim_deg)
        sky.altitude = 1490.0
        nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Crisp physical Harare highveld afternoon sun aligned with HDRI for tactile palm & eaves shadows
    if sun_energy > 0.0:
        sun_data = bpy.data.lights.new("HarareHighveldSun", type="SUN")
        sun_data.energy = sun_energy
        sun_data.color = (1.0, 0.96, 0.89)
        sun_data.angle = math.radians(0.75)
        sun_obj = bpy.data.objects.new("HarareHighveldSun", sun_data)
        bpy.context.scene.collection.objects.link(sun_obj)
        # Direction pointing from sun down toward origin
        el = math.radians(sun_elev_deg)
        az = math.radians(sun_azim_deg)
        sun_pos = Vector((math.cos(el) * math.sin(az), math.cos(el) * math.cos(az), math.sin(el)))
        sun_obj.rotation_euler = (-sun_pos).to_track_quat("-Z", "Y").to_euler()

    # Compositor subtle Fog Glow glare (threshold=1.8, mix=-0.65)
    scene.use_nodes = True
    cnt = scene.node_tree
    cnt.nodes.clear()
    rl = cnt.nodes.new("CompositorNodeRLayers")
    glare = cnt.nodes.new("CompositorNodeGlare")
    glare.glare_type = "FOG_GLOW"
    glare.quality = "HIGH"
    glare.threshold = 1.8
    glare.mix = -0.65
    glare.size = 7
    comp = cnt.nodes.new("CompositorNodeComposite")
    cnt.links.new(rl.outputs["Image"], glare.inputs["Image"])
    cnt.links.new(glare.outputs["Image"], comp.inputs["Image"])


def _import_glb_at(glb_path: str, offset=(0.0, 0.0, 0.0), rot_z_deg: float = 0.0):
    before = set(bpy.context.scene.objects)
    bpy.ops.import_scene.gltf(filepath=glb_path)
    after = set(bpy.context.scene.objects)
    new_objs = list(after - before)
    root = bpy.data.objects.new(os.path.basename(glb_path) + "_Root", None)
    bpy.context.scene.collection.objects.link(root)
    for o in new_objs:
        if o.parent is None:
            o.parent = root
    root.location = Vector(offset)
    root.rotation_euler = (0.0, 0.0, math.radians(rot_z_deg))
    return root


def _add_point_light(name: str, pos, energy: float, color=(1.0, 0.84, 0.56), radius: float = 0.5):
    ld = bpy.data.lights.new(name, type="POINT")
    ld.energy = energy
    ld.color = color
    ld.shadow_soft_size = radius
    lo = bpy.data.objects.new(name, ld)
    lo.location = Vector(pos)
    bpy.context.scene.collection.objects.link(lo)
    return lo


def _place_camera(pos, target, lens: float = 28.0, fstop: float = 7.1):
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = lens
    cam_data.clip_end = 800.0
    cam_data.dof.use_dof = True
    cam_data.dof.aperture_fstop = fstop
    direction = Vector(target) - Vector(pos)
    cam_data.dof.focus_distance = direction.length
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(pos)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj
    return cam_obj


def _add_village_surround_context():
    """
    Continuous realistic Sam Levy's Village Harare context:
    - Seamless clay brick pedestrian plaza & alley walkway (ZERO pitch-black void!)
    - Sunlit rear brick courtyard shopfront closing the alley gap between Village & Wine Bar
    - Wrought-iron flowering bougainvillea archway spanning the alley
    - Distant Queen Palms & Highveld trees rising behind the rooftops
    - Foreground textured weathered asphalt boulevard with concrete kerbs & road edge markings
    """
    col = pbr.ensure_collection("VillagePreviewContext")
    mat_paver = pbr.make_herringbone_paver_mat("Mat_Prev_VillagePaver", size=384)
    mat_brick = pbr.make_brick_red_mat("Mat_Prev_RearBrick", size=384)
    mat_tile = pbr.make_terracotta_tile_mat("Mat_Prev_RearRoofTile", size=384, palette="weathered_brown")
    mat_white = pbr.make_stucco_mat("Mat_Prev_WhiteFascia", base_rgb=(0.95, 0.94, 0.90), rough=0.68, size=128)
    mat_cream = pbr.make_stucco_mat("Mat_Prev_CreamStucco", base_rgb=(0.91, 0.87, 0.78), rough=0.74, size=256)
    mat_asphalt = pbr.make_asphalt_worn_mat("Mat_Prev_HarareBoulevard", size=384, brightness=1.18)
    mat_kerb = pbr.make_concrete_raw_mat("Mat_Prev_StreetKerb", size=256, brightness=1.14)
    mat_grass = pbr.make_fairway_grass_mat("Mat_Prev_HorizonLawn", size=384)
    mat_iron = pbr.make_metal_mat("Mat_Prev_ArchIron", base_rgb=(0.07, 0.08, 0.09), metallic=0.84, rough=0.36)
    mat_glass = pbr.make_glass_mat("Mat_Prev_RearShopGlass", tint=(0.82, 0.90, 0.94), alpha=0.14, rough=0.04, ior=1.14)
    mat_shop_glow = pbr.make_emissive_mat("Mat_Prev_RearShopGlow", color=(1.0, 0.84, 0.54), strength=2.6)
    mat_road_paint = pbr.make_stucco_mat("Mat_Prev_RoadLine", base_rgb=(0.92, 0.91, 0.86), rough=0.62, size=64)
    mat_palm_bark = pbr.make_palm_bark_mat("Mat_Prev_PalmBark", size=256)
    mat_msasa_bark = pbr.make_msasa_bark_mat("Mat_Prev_MsasaBark", size=256)
    mat_crownshaft = pbr.make_stucco_mat("Mat_Prev_Crownshaft", base_rgb=(0.16, 0.36, 0.13), rough=0.45, size=64)
    mat_palm = pbr.make_palm_frond_mat("Mat_Prev_PalmFrond", size=256)
    mat_leaf = pbr.make_leaf_card_mat("Mat_Prev_TreeLeaf", base_green=(0.13, 0.30, 0.10), tip_tint=(0.34, 0.45, 0.14), size=192)
    mat_boug = pbr.make_hibiscus_leaf_mat("Mat_Prev_Bougainvillea", blossom_rgb=(0.78, 0.10, 0.46), size=192)

    # 1. Continuous flush clay-brick pedestrian plaza & alley floor (top at z = -0.025, seamlessly under GLBs!)
    pbr.add_box("Surround_BrickPlaza", (4.0, 4.0, -0.125), (96.0, 46.0, 0.20), mat=mat_paver, col=col, uv_scale=0.38)

    # 2. Foreground Harare Boulevard (Y: -32..-11.2): Concrete sidewalk kerb + weathered asphalt + crisp lane lines!
    pbr.add_box("Surround_SidewalkStrip", (2.0, -11.4, -0.07), (96.0, 1.35, 0.18), mat=mat_kerb, col=col, bevel=0.02, uv_scale=0.45)
    pbr.add_box("Surround_KerbDrop", (2.0, -12.12, -0.10), (96.0, 0.24, 0.18), mat=mat_kerb, col=col, bevel=0.02, uv_scale=0.60)
    pbr.add_box("Surround_BoulevardAsphalt", (2.0, -21.5, -0.22), (160.0, 19.0, 0.16), mat=mat_asphalt, col=col, uv_scale=0.22)
    # Crisp white roadside edge line + dashed center boulevard markings
    pbr.add_box("Surround_RoadEdgeLineN", (2.0, -12.65, -0.132), (110.0, 0.16, 0.012), mat=mat_road_paint, col=col)
    for dx in range(-28, 36, 6):
        pbr.add_box(f"Surround_CenterDash_{dx}", (float(dx), -17.2, -0.132), (3.0, 0.16, 0.012), mat=mat_road_paint, col=col)
    # Far southern verge lawn beyond the boulevard
    pbr.add_box("Surround_HorizonLawn", (0.0, 26.0, -0.34), (280.0, 180.0, 0.12), mat=mat_grass, col=col, uv_scale=0.08)

    # 3. Sunlit Rear Sam Levy's Village Brick Courtyard Shopfront closing the alley (X: +3..+11, Y: +13..+19)!
    # Positioned neatly behind the alley gap between Courtyard (X=-8.5, max X=+6.5) and Wine Bar (X=+14, min X=+7.0)
    pbr.add_box("AlleyRear_ShopBody", (6.5, 16.5, 2.25), (12.8, 5.2, 4.5), mat=mat_brick, col=col, uv_scale=0.52)
    pbr.add_box("AlleyRear_Fascia", (6.5, 16.4, 4.55), (13.3, 5.5, 0.28), mat=mat_white, col=col, bevel=0.02)
    pbr.add_box("AlleyRear_Upper", (6.5, 16.6, 5.55), (12.4, 4.8, 1.8), mat=mat_cream, col=col, uv_scale=0.45)
    pbr.add_prism_roof(
        "AlleyRear_Roof", (6.5, 16.6, 6.45), 12.8, 5.1, 2.2,
        mat=mat_tile, col=col, ridge_along="X", overhang=0.42, uv_scale=0.56, ridge_mat=mat_tile,
    )
    pbr.add_mullioned_window("AlleyRear_ShopWin", (6.2, 13.86, 1.95), 4.8, 2.6, mat_iron, mat_glass, col=col, cols=4, rows=2)
    pbr.add_box("AlleyRear_ShopBack", (6.2, 14.25, 1.95), (4.6, 0.10, 2.4), mat=mat_cream, col=col)
    pbr.add_box("AlleyRear_ShopGlow", (6.2, 14.12, 2.95), (4.2, 0.10, 0.16), mat=mat_shop_glow, col=col)
    # Matching East-side brick return shopfront behind Wine Bar so zero background gap exists on far right
    pbr.add_box("EastAnnex_Body", (24.5, 10.5, 2.2), (8.4, 8.0, 4.4), mat=mat_brick, col=col, uv_scale=0.52)
    pbr.add_box("EastAnnex_Fascia", (24.5, 10.4, 4.46), (8.8, 8.4, 0.26), mat=mat_white, col=col)
    pbr.add_prism_roof("EastAnnex_Roof", (24.5, 10.5, 4.62), 8.6, 8.2, 2.1, mat=mat_tile, col=col, ridge_along="X", overhang=0.40, uv_scale=0.56, ridge_mat=mat_tile)

    # 4. Wrought-Iron Flowering Bougainvillea Archway spanning the sunlit pedestrian alley!
    arch_x, arch_y = 6.2, 5.2
    for side in (-1.0, 1.0):
        pbr.add_box(f"AlleyArch_Post_{int(side)}", (arch_x + side * 1.55, arch_y, 1.85), (0.12, 0.12, 3.70), mat=mat_iron, col=col)
        pbr.add_box(f"AlleyArch_Base_{int(side)}", (arch_x + side * 1.55, arch_y, 0.35), (0.42, 0.42, 0.70), mat=mat_brick, col=col, bevel=0.02)
    # Curved iron trellis arch span across the top
    segs = 10
    for i in range(segs):
        a0 = math.pi * (i / float(segs))
        a1 = math.pi * ((i + 1) / float(segs))
        am = (a0 + a1) * 0.5
        ax = arch_x - math.cos(am) * 1.55
        az = 3.55 + math.sin(am) * 1.15
        pbr.add_box(
            f"AlleyArch_Rib_{i}", (ax, arch_y, az), (0.58, 0.32, 0.08),
            mat=mat_iron, col=col, rot_euler=(0.0, -(math.pi * 0.5 - am), 0.0),
        )
        if i % 2 == 0:
            pbr.build_ornamental_shrub(
                f"AlleyBoug_{i}", (ax, arch_y - 0.08, az - 0.15),
                mat_boug, col=col, radius=0.72, height=0.68, seed=1100 + i * 19,
            )
    pbr.build_ornamental_shrub("AlleyBoug_BaseL", (arch_x - 1.45, arch_y - 0.10, 0.72), mat_boug, col=col, radius=0.65, height=1.15, seed=1141)
    pbr.build_ornamental_shrub("AlleyBoug_BaseR", (arch_x + 1.45, arch_y - 0.10, 0.72), mat_boug, col=col, radius=0.65, height=1.15, seed=1142)

    # 5. Distant Queen Palms & Highveld Msasa Treeline rising naturally behind the Village rooftops!
    distant_palms = [
        (-16.5, 15.5, 11.2, 1201),
        (-3.0, 16.5, 12.0, 1202),
        (5.4, 12.2, 9.8, 1203),
        (10.8, 13.8, 11.4, 1204),
        (22.0, 14.5, 10.6, 1205),
    ]
    for idx, (px, py, ph, sd) in enumerate(distant_palms):
        pbr.build_royal_palm(
            f"VillageBgPalm_{idx}", (px, py, -0.05), mat_palm_bark, mat_palm,
            col=col, height=ph, seed=sd, crownshaft_mat=mat_crownshaft,
        )
    distant_trees = [
        (-25.0, 12.0, 8.2, 3.6, 1221),
        (24.0, 2.5, 7.6, 3.4, 1222),
        (14.5, 19.0, 8.8, 3.8, 1223),
        (-9.5, 19.5, 9.0, 4.0, 1224),
    ]
    for idx, (tx, ty, th, tr, sd) in enumerate(distant_trees):
        pbr.build_organic_tree(
            f"VillageBgTree_{idx}", (tx, ty, -0.08), mat_msasa_bark, mat_leaf,
            col=col, height=th, canopy_radius=tr, seed=sd,
        )


def _add_golf_estate_context():
    """
    Lush manicured Borrowdale Brooke golf-estate world (ZERO flat dark-brown void!):
    - Sweeping sunlit manicured golf-course fairways (real PolyHaven grass_lawn)
    - Real scanned asphalt_worn estate avenue with crisp white road markings & concrete kerbs
    - Curved estate boulevard connecting gatehouse to Board Fortress arrival forecourt
    - Sculpted golf-course sand bunker on the sunlit fairway
    - Neighboring estate boundary hedges & plastered walls + mature highveld treeline backdrop!
    """
    col = pbr.ensure_collection("BrookePreviewContext")
    mat_grass = pbr.make_fairway_grass_mat("Mat_Prev_BrookeGolfTurf", size=384)
    mat_asphalt = pbr.make_asphalt_worn_mat("Mat_Prev_BrookeAsphalt", size=384, brightness=1.15)
    mat_kerb = pbr.make_concrete_raw_mat("Mat_Prev_BrookeKerb", size=256, brightness=1.14)
    mat_sand = pbr.make_stucco_mat("Mat_Prev_GolfBunkerSand", base_rgb=(0.86, 0.79, 0.62), rough=0.92, size=192)
    mat_wall = pbr.make_stucco_mat("Mat_Prev_EstateWallCream", base_rgb=(0.91, 0.87, 0.77), rough=0.72, size=192)
    mat_road_paint = pbr.make_stucco_mat("Mat_Prev_EstateRoadPaint", base_rgb=(0.94, 0.93, 0.88), rough=0.58, size=64)
    mat_bark = pbr.make_msasa_bark_mat("Mat_Prev_BrookeBark", size=256)
    mat_palm_bark = pbr.make_palm_bark_mat("Mat_Prev_BrookePalmBark", size=256)
    mat_crownshaft = pbr.make_stucco_mat("Mat_Prev_BrookeCrownshaft", base_rgb=(0.16, 0.36, 0.13), rough=0.45, size=64)
    mat_palm = pbr.make_palm_frond_mat("Mat_Prev_BrookePalmFrond", size=256)
    mat_leaf = pbr.make_leaf_card_mat("Mat_Prev_BrookeLeaf", base_green=(0.14, 0.33, 0.11), tip_tint=(0.35, 0.48, 0.16), size=192)
    mat_jac = pbr.make_hibiscus_leaf_mat("Mat_Prev_BrookeJacaranda", blossom_rgb=(0.48, 0.26, 0.80), size=192)
    mat_hedge = pbr.make_leaf_card_mat("Mat_Prev_BrookeHedge", base_green=(0.11, 0.30, 0.08), tip_tint=(0.24, 0.44, 0.13), size=128)

    # 1. Sweeping Manicured Borrowdale Brooke Golf-Course Fairways (gentle rolling terrain across 260m!)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    nx, ny = 42, 42
    span_x, span_y = 260.0, 240.0
    verts = []
    for iy in range(ny + 1):
        row = []
        y = -80.0 + (span_y * iy) / float(ny)
        for ix in range(nx + 1):
            x = -span_x * 0.5 + (span_x * ix) / float(nx)
            # Keep level beneath gatehouse (-12.5, -5) & Board Fortress (+13, +8.2), roll gently into golf fairways beyond!
            d_gate = math.hypot((x + 12.5) * 0.8, (y + 5.0))
            d_fort = math.hypot((x - 13.0) * 0.75, (y - 8.2))
            d_clear = max(0.0, min(d_gate, d_fort) - 18.0)
            mound = (
                math.sin(x * 0.055) * math.cos(y * 0.048) * 1.4
                + math.sin((x * 0.025 + y * 0.032)) * 1.1
                + max(0.0, (y - 38.0) * 0.06)
            )
            z = -0.14 + min(1.0, d_clear / 20.0) * mound
            row.append(bm.verts.new((x, y, z)))
        verts.append(row)
    for iy in range(ny):
        for ix in range(nx):
            f = bm.faces.new([verts[iy][ix], verts[iy][ix + 1], verts[iy + 1][ix + 1], verts[iy + 1][ix]])
            f.smooth = True
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_layer].uv = (co.x * 0.14, co.y * 0.14)
    pbr.add_mesh_object("Surround_BrookeGolfFairway", bm, mat=mat_grass, col=col, preserve_smooth=True)

    # 2. Real Scanned Asphalt Estate Entrance Avenue + Concrete Kerbs + Crisp White Road Markings!
    # Main entrance boulevard approaching Gatehouse from south (aligned with rot_z = -6 deg at (-12.5, -5.0))
    ang_g = math.radians(-6.0)
    ca, sa = math.cos(ang_g), math.sin(ang_g)
    # Approach road slab running south from gatehouse (Y = -13 down to -42)
    pbr.add_box("Surround_EstateAvenueSouth", (-14.7, -25.8, -0.10), (15.4, 28.0, 0.20), mat=mat_asphalt, col=col, uv_scale=0.25, rot_euler=(0, 0, ang_g))
    for side in (-7.9, 7.9):
        kx = -14.7 + ca * side
        ky = -25.8 + sa * side
        pbr.add_box(f"Surround_AvenueKerb_{side:.1f}", (kx, ky, 0.02), (0.36, 28.0, 0.16), mat=mat_kerb, col=col, bevel=0.02, rot_euler=(0, 0, ang_g))
        ex = -14.7 + ca * (side * 0.90)
        ey = -25.8 + sa * (side * 0.90)
        pbr.add_box(f"Surround_AvenueEdgeLine_{side:.1f}", (ex, ey, 0.008), (0.14, 27.0, 0.012), mat=mat_road_paint, col=col, rot_euler=(0, 0, ang_g))
    # Center dashed white road markings on approach boulevard
    for k in range(5):
        dy = -14.0 - k * 4.4
        mx = -12.5 - sa * dy
        my = -5.0 + ca * dy
        pbr.add_box(f"Surround_CenterDash_{k}", (mx, my, 0.008), (0.18, 2.2, 0.012), mat=mat_road_paint, col=col, rot_euler=(0, 0, ang_g))

    # Sweeping Foreground Estate Boulevard & Driveway Loop across bottom-right connecting to Board Fortress forecourt!
    pbr.add_box("Surround_ForegroundBoulevard", (6.0, -23.5, -0.105), (42.0, 10.5, 0.20), mat=mat_asphalt, col=col, uv_scale=0.25, rot_euler=(0, 0, math.radians(10.0)))
    pbr.add_box("Surround_BoulevardKerbN", (5.1, -18.2, 0.015), (36.0, 0.34, 0.16), mat=mat_kerb, col=col, bevel=0.02, rot_euler=(0, 0, math.radians(10.0)))
    pbr.add_box("Surround_BoulevardKerbS", (6.9, -28.8, 0.015), (42.0, 0.34, 0.16), mat=mat_kerb, col=col, bevel=0.02, rot_euler=(0, 0, math.radians(10.0)))
    pbr.add_box("Surround_BoulevardEdgeN", (5.2, -18.7, 0.005), (35.0, 0.14, 0.012), mat=mat_road_paint, col=col, rot_euler=(0, 0, math.radians(10.0)))
    for k in range(6):
        dx = -6.0 + k * 5.2
        pbr.add_box(f"Surround_FGDash_{k}", (dx, -23.2 + (dx - 6.0) * math.tan(math.radians(10.0)), 0.005), (2.5, 0.16, 0.012), mat=mat_road_paint, col=col, rot_euler=(0, 0, math.radians(10.0)))
    # Driveway spur connecting boulevard straight into the Board Fortress diamond-inlay forecourt
    pbr.add_box("Surround_FortressDriveSpur", (14.4, -10.5, -0.10), (11.2, 16.5, 0.20), mat=mat_asphalt, col=col, uv_scale=0.28, rot_euler=(0, 0, math.radians(10.0)))
    for side in (-5.75, 5.75):
        pbr.add_box(f"Surround_SpurKerb_{side:.1f}", (14.4 + side * math.cos(math.radians(10.0)), -10.5 + side * math.sin(math.radians(10.0)), 0.015), (0.34, 15.0, 0.16), mat=mat_kerb, col=col, bevel=0.02, rot_euler=(0, 0, math.radians(10.0)))

    # 3. Sculpted Golf-Course Sand Bunker on sunlit foreground-right & distant-left fairways!
    for b_idx, (bx, by, rx, ry, rz) in enumerate(((26.5, -9.5, 4.2, 2.5, 0.35), (-25.5, 16.5, 5.2, 3.0, -0.4))):
        sand = pbr.add_cylinder(f"GolfBunker_Sand_{b_idx}", (bx, by, -0.07), rx, rx * 0.94, 0.14, segments=20, mat=mat_sand, col=col, smooth=True)
        sand.scale = (1.0, ry / rx, 1.0)
        sand.rotation_euler = (0.0, 0.0, rz)
        lip = pbr.add_torus_ring(f"GolfBunker_Lip_{b_idx}", (bx, by, -0.02), major_r=rx * 0.98, minor_r=0.22, major_segs=24, minor_segs=6, mat=mat_grass, col=col)
        lip.scale = (1.0, ry / rx, 0.75)
        lip.rotation_euler = (0.0, 0.0, rz)

    # 4. Neighboring Estate Boundary Plastered Wall & Manicured Hedgerow Flanking the Estate
    pbr.add_box("NeighborWall_East", (33.0, 4.5, 0.85), (14.0, 0.42, 1.70), mat=mat_wall, col=col, bevel=0.02, rot_euler=(0, 0, math.radians(10.0)))
    pbr.add_box("NeighborWall_West", (-31.5, -1.5, 0.85), (14.0, 0.42, 1.70), mat=mat_wall, col=col, bevel=0.02, rot_euler=(0, 0, math.radians(-6.0)))
    for i in range(6):
        pbr.build_ornamental_shrub(f"NeighborHedge_E_{i}", (27.5 + i * 2.1, 3.2 + i * 0.38, -0.05), mat_hedge, col=col, radius=1.15, height=1.45, seed=1300 + i * 11)
        pbr.build_ornamental_shrub(f"NeighborHedge_W_{i}", (-25.5 - i * 2.1, -2.0 + i * 0.22, -0.05), mat_hedge, col=col, radius=1.15, height=1.45, seed=1350 + i * 11)

    # 5. Mature Harare Highveld Treeline Backdrop (Msasa, Jacaranda & Queen Palms framing the horizon!)
    bg_trees = [
        (-36.0, 14.0, 8.8, 4.0, mat_leaf, 1401),
        (-28.0, 22.0, 9.6, 4.4, mat_leaf, 1402),
        (-19.5, 19.0, 8.5, 3.8, mat_jac, 1403),
        (-10.0, 24.0, 9.8, 4.5, mat_leaf, 1404),
        (-1.5, 21.5, 9.2, 4.2, mat_leaf, 1405),
        (7.0, 26.0, 10.2, 4.6, mat_leaf, 1406),
        (19.5, 25.0, 9.8, 4.4, mat_jac, 1407),
        (29.0, 19.5, 9.0, 4.1, mat_leaf, 1408),
        (37.5, 14.0, 8.6, 3.9, mat_leaf, 1409),
        (-21.0, 34.0, 11.0, 5.0, mat_leaf, 1410),
        (-4.0, 36.0, 11.4, 5.2, mat_jac, 1411),
        (15.0, 36.5, 11.2, 5.0, mat_leaf, 1412),
        (33.0, 30.0, 10.5, 4.8, mat_leaf, 1413),
    ]
    for idx, (tx, ty, th, tr, lmat, sd) in enumerate(bg_trees):
        pbr.build_organic_tree(
            f"BrookeBgTree_{idx}", (tx, ty, -0.10), mat_bark, lmat,
            col=col, height=th, canopy_radius=tr, seed=sd,
        )
    bg_palms = [
        (-23.0, 10.5, 9.4, 1451),
        (-3.5, 14.0, 10.2, 1452),
        (26.5, 12.5, 9.6, 1453),
        (34.0, 5.5, 9.0, 1454),
    ]
    for idx, (px, py, ph, sd) in enumerate(bg_palms):
        pbr.build_royal_palm(
            f"BrookeBgPalm_{idx}", (px, py, -0.08), mat_palm_bark, mat_palm,
            col=col, height=ph, seed=sd, crownshaft_mat=mat_crownshaft,
        )


def render_village_and_winebar(out_png: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    # Build surround context first under raw identity settings, then activate Cycles AgX + HDRI
    _add_village_surround_context()
    _setup_cycles_agx_hdri(
        samples=56, width=1280, height=720,
        hdri_rot_z_deg=52.0, hdri_strength=1.18,
        sun_elev_deg=33.0, sun_azim_deg=134.0, sun_energy=3.4, exposure=-0.22,
    )

    courtyard_glb = os.path.join(MODELS_DIR, "borrowdale_village_courtyard.glb")
    winebar_glb = os.path.join(MODELS_DIR, "borrowdale_wine_bar_interior.glb")
    _import_glb_at(courtyard_glb, offset=(-8.5, 0.0, 0.0), rot_z_deg=0.0)
    _import_glb_at(winebar_glb, offset=(14.0, 1.2, 0.0), rot_z_deg=0.0)

    # Warm inviting interior glow inside the walkable Wine Bar & Victorian courtyard lanterns
    _add_point_light("WineBar_BarGlow", (13.0, 3.0, 2.7), energy=950.0, color=(1.0, 0.78, 0.44), radius=0.9)
    _add_point_light("WineBar_DoorGlow", (14.0, -2.5, 2.5), energy=650.0, color=(1.0, 0.82, 0.50), radius=0.7)
    _add_point_light("Courtyard_FountainFill", (-8.5, -2.2, 3.4), energy=260.0, color=(1.0, 0.94, 0.82), radius=1.2)

    _place_camera(pos=(4.6, -24.2, 7.2), target=(2.4, 2.4, 3.0), lens=27.0, fstop=7.1)
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {out_png}")


def render_brooke_and_fortress(out_png: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _add_golf_estate_context()
    _setup_cycles_agx_hdri(
        samples=56, width=1280, height=720,
        hdri_rot_z_deg=38.0, hdri_strength=1.15,
        sun_elev_deg=36.0, sun_azim_deg=142.0, sun_energy=3.2, exposure=-0.22,
    )

    gate_glb = os.path.join(MODELS_DIR, "borrowdale_brooke_gatehouse.glb")
    fortress_glb = os.path.join(MODELS_DIR, "board_fortress_mansion.glb")
    _import_glb_at(gate_glb, offset=(-12.5, -5.0, 0.0), rot_z_deg=-6.0)
    _import_glb_at(fortress_glb, offset=(13.0, 8.2, 0.0), rot_z_deg=10.0)

    # Architectural interior glow inside Board Fortress Foyer/Boardroom & Gatehouse guardhouse
    _add_point_light("Fortress_FoyerLight", (12.2, 3.6, 3.1), energy=1100.0, color=(1.0, 0.86, 0.62), radius=0.9)
    _add_point_light("Fortress_BoardroomLight", (13.0, 10.2, 3.2), energy=1100.0, color=(0.86, 0.95, 1.0), radius=0.9)
    _add_point_light("Fortress_UpperLight", (13.0, 5.2, 6.2), energy=850.0, color=(1.0, 0.86, 0.62), radius=0.8)
    _add_point_light("Gatehouse_CanopyFill", (-12.5, -5.5, 3.6), energy=520.0, color=(1.0, 0.88, 0.68), radius=0.8)

    _place_camera(pos=(-3.2, -31.5, 8.8), target=(1.2, 2.2, 3.2), lens=26.0, fstop=7.1)
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {out_png}")


if __name__ == "__main__":
    out_dir = DEFAULT_OUT_DIR
    if "--out-dir" in sys.argv:
        out_dir = sys.argv[sys.argv.index("--out-dir") + 1]
    os.makedirs(out_dir, exist_ok=True)
    render_village_and_winebar(os.path.join(out_dir, "01_borrowdale_village_winebar.png"))
    render_brooke_and_fortress(os.path.join(out_dir, "02_borrowdale_brooke_fortress.png"))
