"""
LOC-09 (ZoneRoot_Borrowdale) — Cycles AgX 960x540 Denoised Preview Renderer
Renders:
  1. 01_borrowdale_village_winebar.png  (Sam Levy's Courtyard + Upscale Wine Bar)
  2. 02_borrowdale_brooke_fortress.png  (Borrowdale Brooke Gatehouse + Board Fortress Mansion)
"""

import math
import os
import sys

import bpy
from mathutils import Vector

REPO_ROOT = os.path.abspath(os.path.join(os.path.dirname(__file__), "..", "..", ".."))
MODELS_DIR = os.path.join(REPO_ROOT, "assets", "models", "borrowdale_loc09")
DEFAULT_OUT_DIR = "/home/sprite/.gemini/antigravity-cli/brain/a006c5c9-31b0-480e-abe7-5279544c35f0/scratch/loc09_previews"


def _setup_cycles_agx(samples: int = 24, width: int = 960, height: int = 540,
                      sun_elev_deg: float = 28.0, sun_rot_deg: float = 42.0):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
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
    scene.view_settings.exposure = -2.15
    # Nishita physical Harare highveld sky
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
    sky.dust_density = 1.15
    bg.inputs["Strength"].default_value = 0.32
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


def _add_point_light(name: str, pos, energy: float, color=(1.0, 0.86, 0.62), radius: float = 0.4):
    ld = bpy.data.lights.new(name, type="POINT")
    ld.energy = energy
    ld.color = color
    ld.shadow_soft_size = radius
    lo = bpy.data.objects.new(name, ld)
    lo.location = Vector(pos)
    bpy.context.scene.collection.objects.link(lo)
    return lo


def _place_camera(pos, target, lens: float = 30.0):
    cam_data = bpy.data.cameras.new("PreviewCam")
    cam_data.lens = lens
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("PreviewCam", cam_data)
    bpy.context.scene.collection.objects.link(cam_obj)
    cam_obj.location = Vector(pos)
    direction = Vector(target) - Vector(pos)
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    bpy.context.scene.camera = cam_obj
    return cam_obj


def _add_surround_ground(size: float = 160.0, color=(0.24, 0.25, 0.22)):
    bpy.ops.mesh.primitive_plane_add(size=size, location=(0.0, 0.0, -0.22))
    ground = bpy.context.active_object
    mat = bpy.data.materials.new("Mat_PreviewGround")
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.92
    ground.data.materials.append(mat)


def render_village_and_winebar(out_png: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _setup_cycles_agx(samples=24, sun_elev_deg=24.0, sun_rot_deg=135.0)
    _add_surround_ground(color=(0.30, 0.27, 0.23))

    courtyard_glb = os.path.join(MODELS_DIR, "borrowdale_village_courtyard.glb")
    winebar_glb = os.path.join(MODELS_DIR, "borrowdale_wine_bar_interior.glb")
    _import_glb_at(courtyard_glb, offset=(-8.5, 0.0, 0.0), rot_z_deg=0.0)
    _import_glb_at(winebar_glb, offset=(13.0, 1.5, 0.0), rot_z_deg=0.0)

    # Warm architectural interior glow inside the open Wine Bar doorway
    _add_point_light("WineBar_BarGlow", (11.8, 3.2, 2.7), energy=1400.0, color=(1.0, 0.78, 0.45), radius=0.8)
    _add_point_light("WineBar_DoorGlow", (13.0, -2.5, 2.5), energy=900.0, color=(1.0, 0.82, 0.52), radius=0.6)
    _add_point_light("Courtyard_FountainFill", (-8.5, -2.2, 3.5), energy=600.0, color=(1.0, 0.90, 0.72), radius=1.2)

    _place_camera(pos=(5.0, -24.5, 8.8), target=(2.2, 2.2, 2.6), lens=26.0)
    bpy.context.scene.render.filepath = out_png
    bpy.ops.render.render(write_still=True)
    print(f"[PREVIEW] Rendered {out_png}")


def render_brooke_and_fortress(out_png: str):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _setup_cycles_agx(samples=24, sun_elev_deg=30.0, sun_rot_deg=148.0)
    _add_surround_ground(color=(0.18, 0.27, 0.14))

    gate_glb = os.path.join(MODELS_DIR, "borrowdale_brooke_gatehouse.glb")
    fortress_glb = os.path.join(MODELS_DIR, "board_fortress_mansion.glb")
    _import_glb_at(gate_glb, offset=(-12.5, -5.0, 0.0), rot_z_deg=-6.0)
    _import_glb_at(fortress_glb, offset=(13.0, 8.5, 0.0), rot_z_deg=10.0)

    # Subtle architectural uplights & interior Boardroom screen fill
    _add_point_light("Fortress_FoyerLight", (12.0, 3.8, 3.2), energy=2200.0, color=(1.0, 0.90, 0.74), radius=0.8)
    _add_point_light("Fortress_BoardroomLight", (13.0, 10.5, 3.3), energy=2400.0, color=(0.76, 0.94, 1.0), radius=0.9)
    _add_point_light("Gatehouse_CanopyFill", (-12.5, -5.5, 3.6), energy=1200.0, color=(1.0, 0.90, 0.70), radius=0.8)

    _place_camera(pos=(-3.0, -32.5, 10.6), target=(0.8, 1.5, 2.6), lens=25.0)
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
