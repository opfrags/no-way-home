"""
LOC-09 (ZoneRoot_Borrowdale) — Cycles AgX 1280x720 Denoised Photorealism Preview Renderer (v2 Real-Ref)
Renders:
  1. 01_borrowdale_village_winebar.png  (Sam Levy's Courtyard + Walkable Wine Bar)
  2. 02_borrowdale_brooke_fortress.png  (Borrowdale Brooke Gatehouse + Board Fortress Mansion)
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
DEFAULT_OUT_DIR = "/home/sprite/.gemini/antigravity-cli/brain/9af26cd0-32b4-47de-877f-a17744a102e2/scratch/loc09_v2_previews"


def _setup_cycles_agx(samples: int = 48, width: int = 1280, height: int = 720,
                      sun_elev_deg: float = 34.0, sun_rot_deg: float = 138.0,
                      exposure: float = -2.05):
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
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.cycles.transmission_bounces = 4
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

    # Nishita physical Harare highveld sky (deep crisp cobalt sky like loc09_sbm_0.jpg & loc09_brooke_sbm_0.jpg!)
    world = bpy.data.worlds.new("HarareSky")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()
    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    sky = nt.nodes.new("ShaderNodeTexSky")
    sky.sky_type = "NISHITA"
    sky.sun_disc = True
    sky.sun_elevation = math.radians(sun_elev_deg)
    sky.sun_rotation = math.radians(sun_rot_deg)
    sky.altitude = 1490.0  # Harare highveld elevation (~1490 m)
    sky.air_density = 1.0
    sky.dust_density = 0.85
    sky.ozone_density = 1.35
    bg.inputs["Strength"].default_value = 0.34
    nt.links.new(sky.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])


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


def _place_camera(pos, target, lens: float = 28.0):
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = lens
    cam_data.clip_end = 600.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(pos)
    direction = Vector(target) - Vector(pos)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj
    return cam_obj


def _add_village_surround_ground():
    """Textured reddish herringbone brick plaza apron + Harare approach asphalt (ZERO flat beige void!)."""
    mat_paver = pbr.make_herringbone_paver_mat("Mat_Prev_VillagePaver", size=384)
    mat_asphalt = pbr.make_pbr_mat_from_repo("Mat_Prev_HarareRoad", "asphalt_harare", max_dim=384, brightness=0.80)
    mat_grass = pbr.make_fairway_grass_mat("Mat_Prev_DistGrass", size=384)
    pbr.add_box("Surround_VillageApron", (2.0, -4.0, -0.24), (82.0, 48.0, 0.10), mat=mat_paver, uv_scale=0.36)
    pbr.add_box("Surround_ApproachRoad", (2.0, -24.0, -0.22), (160.0, 18.0, 0.08), mat=mat_asphalt, uv_scale=0.22)
    pbr.add_box("Surround_HorizonLawn", (0.0, 28.0, -0.28), (260.0, 140.0, 0.10), mat=mat_grass, uv_scale=0.08)


def _add_golf_estate_terrain():
    """Lush manicured Borrowdale Brooke golf-estate undulating grass terrain (ZERO flat olive void!)."""
    mat_grass = pbr.make_fairway_grass_mat("Mat_Prev_BrookeGolfTurf", size=384)
    mat_asphalt = pbr.make_pbr_mat_from_repo("Mat_Prev_BrookeRoad", "asphalt_harare", max_dim=384, brightness=0.80)
    bm = bmesh.new()
    uv_layer = bm.loops.layers.uv.verify()
    nx, ny = 36, 36
    span = 220.0
    verts = []
    for iy in range(ny + 1):
        row = []
        y = -span * 0.45 + (span * iy) / float(ny)
        for ix in range(nx + 1):
            x = -span * 0.5 + (span * ix) / float(nx)
            # Keep flat beneath the gatehouse & fortress footprint, add gentle golf-course fairway undulations beyond
            d_clear = max(0.0, math.hypot(x * 0.7, (y - 2.0)) - 26.0)
            mound = math.sin(x * 0.065) * math.cos(y * 0.055) * 1.45 + math.sin((x + y) * 0.035) * 0.85
            z = -0.24 + min(1.0, d_clear / 22.0) * mound
            row.append(bm.verts.new((x, y, z)))
        verts.append(row)
    for iy in range(ny):
        for ix in range(nx):
            f = bm.faces.new([verts[iy][ix], verts[iy][ix + 1], verts[iy + 1][ix + 1], verts[iy + 1][ix]])
            f.smooth = True
            for lp in f.loops:
                co = lp.vert.co
                lp[uv_layer].uv = (co.x * 0.14, co.y * 0.14)
    pbr.add_mesh_object("Surround_BrookeGolfFairway", bm, mat=mat_grass, preserve_smooth=True)
    # Estate connecting boulevard asphalt leading through gatehouse toward mansion
    pbr.add_box("Surround_EstateBoulevard", (-12.5, -22.0, -0.21), (15.4, 24.0, 0.10), mat=mat_asphalt, uv_scale=0.30, rot_euler=(0, 0, math.radians(-6.0)))
    pbr.add_box("Surround_EstateDriveLink", (1.5, -1.5, -0.215), (26.0, 9.2, 0.10), mat=mat_asphalt, uv_scale=0.30, rot_euler=(0, 0, math.radians(24.0)))


def render_village_and_winebar(out_png: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _setup_cycles_agx(samples=48, width=1280, height=720, sun_elev_deg=32.0, sun_rot_deg=134.0, exposure=-2.05)
    _add_village_surround_ground()

    courtyard_glb = os.path.join(MODELS_DIR, "borrowdale_village_courtyard.glb")
    winebar_glb = os.path.join(MODELS_DIR, "borrowdale_wine_bar_interior.glb")
    _import_glb_at(courtyard_glb, offset=(-8.5, 0.0, 0.0), rot_z_deg=0.0)
    _import_glb_at(winebar_glb, offset=(14.0, 1.2, 0.0), rot_z_deg=0.0)

    # Warm inviting interior glow inside the walkable Wine Bar & Victorian courtyard lanterns
    _add_point_light("WineBar_BarGlow", (13.0, 3.0, 2.7), energy=2200.0, color=(1.0, 0.78, 0.44), radius=0.9)
    _add_point_light("WineBar_DoorGlow", (14.0, -2.5, 2.5), energy=1400.0, color=(1.0, 0.82, 0.50), radius=0.7)
    _add_point_light("Courtyard_FountainFill", (-8.5, -2.2, 3.6), energy=750.0, color=(1.0, 0.92, 0.76), radius=1.2)

    _place_camera(pos=(4.6, -24.8, 7.6), target=(2.4, 2.4, 3.0), lens=26.5)
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {out_png}")


def render_brooke_and_fortress(out_png: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _setup_cycles_agx(samples=48, width=1280, height=720, sun_elev_deg=36.0, sun_rot_deg=142.0, exposure=-2.05)
    _add_golf_estate_terrain()

    gate_glb = os.path.join(MODELS_DIR, "borrowdale_brooke_gatehouse.glb")
    fortress_glb = os.path.join(MODELS_DIR, "board_fortress_mansion.glb")
    _import_glb_at(gate_glb, offset=(-12.5, -5.0, 0.0), rot_z_deg=-6.0)
    _import_glb_at(fortress_glb, offset=(13.0, 8.2, 0.0), rot_z_deg=10.0)

    # Architectural interior glow inside Board Fortress Foyer/Boardroom & Gatehouse guardhouse
    _add_point_light("Fortress_FoyerLight", (12.2, 3.6, 3.1), energy=2600.0, color=(1.0, 0.88, 0.68), radius=0.9)
    _add_point_light("Fortress_BoardroomLight", (13.0, 10.2, 3.2), energy=2600.0, color=(0.82, 0.94, 1.0), radius=0.9)
    _add_point_light("Fortress_UpperLight", (13.0, 5.2, 6.2), energy=1800.0, color=(1.0, 0.88, 0.66), radius=0.8)
    _add_point_light("Gatehouse_CanopyFill", (-12.5, -5.5, 3.6), energy=1400.0, color=(1.0, 0.90, 0.70), radius=0.8)

    _place_camera(pos=(-3.2, -32.0, 9.2), target=(0.8, 1.8, 3.2), lens=25.5)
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
