#!/usr/bin/env python3
"""
LOC-08 Harare Highlands — Queen of Hearts / Highlands Park Twilight Garden Market Lounge (1 Hurworth Rd)
Blender 3.4.1 headless script.
Downloads NO-SIGN-IN CC0 PBR texture maps, twilight HDRI sky, and photogrammetry 3D models
from Poly Haven (api.polyhaven.com), builds a warm twilight fairy-lit garden market lounge:
  - Heavy-timber pergola & craft bar pavilion with brick/plaster bar counter, back-bar shelving,
    caged pendant lamps, wine barrels, bottles, coffee cart, and bar stools
  - Two timber artisan market stalls with pitched woven canvas awnings & displayed wares
  - Arched timber pedestrian footbridge with chamfered planks & balustrades spanning a stone-lined garden stream
  - Criss-crossing catenary fairy-light / Edison festoon canopy casting warm golden twilight pools
  - Garden lounge seating (sofa, lounge chairs, coffee table, cafe sets, picnic tables) & abundant
    potted tropical plants, ferns, shrubs, and mature Jacaranda/canopy trees
Exports:
  /working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc08/queen_of_hearts_market.glb
  /working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc08/preview_loc08_queen_of_hearts.png
"""

import os
import sys
import math
import json
import urllib.request
import bpy
import bmesh
from mathutils import Vector

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
CACHE_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/loc08_staged/polyhaven_cache"
OUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc08"
GLB_PATH = os.path.join(OUT_DIR, "queen_of_hearts_market.glb")
PNG_PATH = os.path.join(OUT_DIR, "preview_loc08_queen_of_hearts.png")

os.makedirs(CACHE_DIR, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)

USED_CC0_ASSETS = {"textures": [], "models": [], "hdris": []}


# ---------------------------------------------------------------------------
# Poly Haven CC0 Download & Cache Utilities
# ---------------------------------------------------------------------------
def _download(url, dst_path):
    if os.path.exists(dst_path) and os.path.getsize(dst_path) > 0:
        return dst_path
    os.makedirs(os.path.dirname(dst_path), exist_ok=True)
    tmp_path = dst_path + ".part"
    import subprocess
    subprocess.run(
        ["curl", "-fsSL", "--retry", "5", "--retry-delay", "1", "--connect-timeout", "20", "-A", UA, "-o", tmp_path, url],
        check=True,
    )
    os.replace(tmp_path, dst_path)
    return dst_path


def _fetch_api_files(asset_id):
    meta_path = os.path.join(CACHE_DIR, "meta", f"{asset_id}.json")
    if os.path.exists(meta_path) and os.path.getsize(meta_path) > 0:
        with open(meta_path, "r") as f:
            return json.load(f)
    url = f"https://api.polyhaven.com/files/{asset_id}"
    _download(url, meta_path)
    with open(meta_path, "r") as f:
        return json.load(f)


def fetch_pbr_texture(asset_id, res="1k"):
    data = _fetch_api_files(asset_id)
    tex_dir = os.path.join(CACHE_DIR, "textures", asset_id)
    maps = {}
    for key in ["Diffuse", "Rough", "nor_gl"]:
        if key not in data:
            continue
        r = res if res in data[key] else sorted(data[key].keys())[0]
        fmt = "jpg" if "jpg" in data[key][r] else ("png" if "png" in data[key][r] else list(data[key][r].keys())[0])
        url = data[key][r][fmt]["url"]
        maps[key] = _download(url, os.path.join(tex_dir, os.path.basename(url)))
    if asset_id not in USED_CC0_ASSETS["textures"]:
        USED_CC0_ASSETS["textures"].append(asset_id)
    return maps


def fetch_hdri(asset_id, res="2k"):
    data = _fetch_api_files(asset_id)
    r = res if res in data["hdri"] else "1k"
    fmt = "hdr" if "hdr" in data["hdri"][r] else list(data["hdri"][r].keys())[0]
    url = data["hdri"][r][fmt]["url"]
    dst = os.path.join(CACHE_DIR, "hdris", os.path.basename(url))
    _download(url, dst)
    if asset_id not in USED_CC0_ASSETS["hdris"]:
        USED_CC0_ASSETS["hdris"].append(asset_id)
    return dst


def fetch_gltf_model(asset_id, res="1k"):
    data = _fetch_api_files(asset_id)
    gltf_block = data["gltf"]
    r = res if res in gltf_block else sorted(gltf_block.keys())[0]
    entry = gltf_block[r]["gltf"]
    model_dir = os.path.join(CACHE_DIR, "models", f"{asset_id}_{r}")
    gltf_url = entry["url"]
    gltf_local = os.path.join(model_dir, os.path.basename(gltf_url))
    _download(gltf_url, gltf_local)
    for rel_path, info in entry.get("include", {}).items():
        _download(info["url"], os.path.join(model_dir, rel_path))
    if asset_id not in USED_CC0_ASSETS["models"]:
        USED_CC0_ASSETS["models"].append(asset_id)
    return gltf_local


# ---------------------------------------------------------------------------
# Blender Scene & Material Helpers
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def make_pbr_material(name, asset_id, uv_scale=(1.0, 1.0), tint=None, roughness_mult=1.0, normal_strength=1.0, metallic=0.0):
    maps = fetch_pbr_texture(asset_id, res="1k")
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (300, 0)
    bsdf.inputs["Metallic"].default_value = metallic
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-700, 0)
    mapping = nodes.new("ShaderNodeMapping")
    mapping.location = (-500, 0)
    mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    if "Diffuse" in maps:
        img_d = bpy.data.images.load(maps["Diffuse"], check_existing=True)
        img_d.colorspace_settings.name = "sRGB"
        tex_d = nodes.new("ShaderNodeTexImage")
        tex_d.image = img_d
        tex_d.location = (-220, 260)
        links.new(mapping.outputs["Vector"], tex_d.inputs["Vector"])
        if tint is not None:
            mix = nodes.new("ShaderNodeMixRGB")
            mix.blend_type = "MULTIPLY"
            mix.inputs["Fac"].default_value = 0.6
            mix.inputs["Color2"].default_value = (*tint, 1.0)
            mix.location = (40, 260)
            links.new(tex_d.outputs["Color"], mix.inputs["Color1"])
            links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            links.new(tex_d.outputs["Color"], bsdf.inputs["Base Color"])

    if "Rough" in maps:
        img_r = bpy.data.images.load(maps["Rough"], check_existing=True)
        img_r.colorspace_settings.name = "Non-Color"
        tex_r = nodes.new("ShaderNodeTexImage")
        tex_r.image = img_r
        tex_r.location = (-220, -20)
        links.new(mapping.outputs["Vector"], tex_r.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 0.01:
            math_r = nodes.new("ShaderNodeMath")
            math_r.operation = "MULTIPLY"
            math_r.use_clamp = True
            math_r.inputs[1].default_value = roughness_mult
            math_r.location = (40, -20)
            links.new(tex_r.outputs["Color"], math_r.inputs[0])
            links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    if "nor_gl" in maps:
        img_n = bpy.data.images.load(maps["nor_gl"], check_existing=True)
        img_n.colorspace_settings.name = "Non-Color"
        tex_n = nodes.new("ShaderNodeTexImage")
        tex_n.image = img_n
        tex_n.location = (-220, -300)
        links.new(mapping.outputs["Vector"], tex_n.inputs["Vector"])
        norm = nodes.new("ShaderNodeNormalMap")
        norm.inputs["Strength"].default_value = normal_strength
        norm.location = (40, -300)
        links.new(tex_n.outputs["Color"], norm.inputs["Color"])
        links.new(norm.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_simple_pbr(name, color, metallic=0.0, roughness=0.5, sheen=0.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["Sheen"].default_value = sheen
    return mat


def make_emissive_material(name, color=(1.0, 0.76, 0.36), strength=22.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    bsdf.inputs["Roughness"].default_value = 0.15
    mat.cycles.sample_as_light = False
    return mat


def make_stream_water_material(name="GardenStreamWater"):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.02, 0.06, 0.08, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.05
    bsdf.inputs["IOR"].default_value = 1.333
    bsdf.inputs["Specular"].default_value = 0.9
    bsdf.inputs["Clearcoat"].default_value = 1.0

    tc = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 9.0
    noise.inputs["Detail"].default_value = 5.0
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.05
    links.new(tc.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def apply_box_uv(obj, scale=0.5):
    mesh = obj.data
    if not mesh.uv_layers:
        mesh.uv_layers.new(name="UVMap")
    uv_layer = mesh.uv_layers.active.data
    for poly in mesh.polygons:
        n = poly.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop_idx in poly.loop_indices:
            v = mesh.vertices[mesh.loops[loop_idx].vertex_index].co
            if az >= ax and az >= ay:
                uv_layer[loop_idx].uv = (v.x * scale, v.y * scale)
            elif ax >= ay and ax >= az:
                uv_layer[loop_idx].uv = (v.y * scale, v.z * scale)
            else:
                uv_layer[loop_idx].uv = (v.x * scale, v.z * scale)


def create_box(name, center, size, mat, bevel=0.015, uv_scale=0.4, rot=(0, 0, 0)):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=size, verts=bm.verts)
    if bevel > 0.0 and min(size) > bevel * 2.5:
        bmesh.ops.bevel(bm, geom=list(bm.edges), offset=bevel, segments=2, affect="EDGES", clamp_overlap=True)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = center
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    apply_box_uv(obj, scale=uv_scale)
    return obj


def create_cylinder(name, center, radius, depth, mat, segments=16, rot=(0, 0, 0), uv_scale=0.5):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=segments, radius1=radius, radius2=radius, depth=depth)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = center
    obj.rotation_euler = rot
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    apply_box_uv(obj, scale=uv_scale)
    return obj


def create_sphere(name, center, radius, mat, u_seg=12, v_seg=8):
    bm = bmesh.new()
    bmesh.ops.create_uvsphere(bm, u_segments=u_seg, v_segments=v_seg, radius=radius)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.collection.objects.link(obj)
    obj.location = center
    if mat:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def add_point_light(name, location, energy=120.0, color=(1.0, 0.72, 0.36), radius=0.25):
    ldata = bpy.data.lights.new(name=name, type="POINT")
    ldata.energy = energy
    ldata.color = color
    ldata.shadow_soft_size = radius
    lobj = bpy.data.objects.new(name=name, object_data=ldata)
    bpy.context.collection.objects.link(lobj)
    lobj.location = location
    return lobj


def import_gltf_asset(asset_id, name_prefix, location=(0, 0, 0), rotation=(0, 0, 0), scale=(1, 1, 1), res="1k"):
    gltf_path = fetch_gltf_model(asset_id, res=res)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new(f"{name_prefix}_{asset_id}", None)
    bpy.context.collection.objects.link(root)
    for o in [o for o in new_objs if o.parent is None]:
        o.parent = root
    root.location = location
    root.rotation_euler = rotation
    root.scale = scale
    return root


def duplicate_asset(src_root, new_name, location, rotation=(0, 0, 0), scale=None):
    new_root = bpy.data.objects.new(new_name, None)
    bpy.context.collection.objects.link(new_root)
    new_root.location = location
    new_root.rotation_euler = rotation
    new_root.scale = scale if scale is not None else src_root.scale

    def _clone(orig, dest):
        for ch in orig.children:
            c = ch.copy()
            bpy.context.collection.objects.link(c)
            c.parent = dest
            _clone(ch, c)

    _clone(src_root, new_root)
    return new_root



def build_canopy_tree(name, origin, bark_mat, foliage_src, scale=1.0):
    """Multi-branched PBR bark trunk crowned with instanced Poly Haven CC0 photogrammetry foliage."""
    ox, oy, oz = origin
    # Main tapered trunk
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=14, radius1=0.28 * scale, radius2=0.14 * scale, depth=2.8 * scale)
    mesh = bpy.data.meshes.new(f"{name}_trunk")
    bm.to_mesh(mesh)
    bm.free()
    trunk = bpy.data.objects.new(f"{name}_trunk", mesh)
    bpy.context.collection.objects.link(trunk)
    trunk.location = (ox, oy, oz + 1.4 * scale)
    trunk.data.materials.append(bark_mat)
    for p in trunk.data.polygons:
        p.use_smooth = True
    apply_box_uv(trunk, scale=0.6)

    # 5 forked spreading limbs + photogrammetry shrub_02 foliage clusters at each limb tip
    limb_specs = [
        (0.0, 0.0, 3.0, 0.12, 0.08, 1.5, (0.05, 0.05, 0.0), (0.0, 0.0, 3.55), 2.1),
        (0.65, 0.45, 2.55, 0.11, 0.06, 1.8, (-0.38, 0.48, 0.5), (1.15, 0.85, 3.15), 1.85),
        (-0.68, 0.40, 2.50, 0.11, 0.06, 1.8, (-0.35, -0.50, 1.9), (-1.20, 0.78, 3.10), 1.85),
        (0.50, -0.65, 2.45, 0.10, 0.06, 1.7, (0.45, 0.38, -0.8), (0.95, -1.15, 3.00), 1.75),
        (-0.55, -0.58, 2.48, 0.10, 0.06, 1.7, (0.42, -0.42, 2.5), (-1.05, -1.05, 3.05), 1.75),
    ]
    for i, (lx, ly, lz, r1, r2, ln, rot, fpos, fsc) in enumerate(limb_specs):
        bm2 = bmesh.new()
        bmesh.ops.create_cone(bm2, cap_ends=True, cap_tris=False, segments=10, radius1=r1 * scale, radius2=r2 * scale, depth=ln * scale)
        m2 = bpy.data.meshes.new(f"{name}_limb_{i}")
        bm2.to_mesh(m2)
        bm2.free()
        lobj = bpy.data.objects.new(f"{name}_limb_{i}", m2)
        bpy.context.collection.objects.link(lobj)
        lobj.location = (ox + lx * scale, oy + ly * scale, oz + lz * scale)
        lobj.rotation_euler = rot
        lobj.data.materials.append(bark_mat)
        for p in lobj.data.polygons:
            p.use_smooth = True
        apply_box_uv(lobj, scale=0.6)
        duplicate_asset(
            foliage_src,
            f"{name}_crown_{i}",
            location=(ox + fpos[0] * scale, oy + fpos[1] * scale, oz + fpos[2] * scale),
            rotation=(0.15 * (i % 2), -0.12 * ((i + 1) % 2), i * 1.25),
            scale=(fsc * scale, fsc * scale, fsc * 0.85 * scale),
        )

# ---------------------------------------------------------------------------
# Queen of Hearts Architectural Sub-Assemblies
# ---------------------------------------------------------------------------
def build_pergola_craft_bar(origin, timber_dark, timber_warm, brick_mat, plaster_mat, roof_mat, dark_metal, bulb_mat, sign_mat):
    """Heavy-timber open pergola + craft bar pavilion with slatted rafters, brick bar counter, shelves & signage."""
    ox, oy, oz = origin
    w, d, h = 9.6, 5.4, 3.35

    # Raised timber deck floor under pergola
    create_box("PergolaDeck", (ox, oy, oz + 0.08), (w + 0.8, d + 0.8, 0.16), timber_warm, bevel=0.02, uv_scale=0.45)

    # 8 Heavy-timber structural columns with stone/metal base shoes
    post_xs = [ox - w / 2 + 0.25, ox - w / 6, ox + w / 6, ox + w / 2 - 0.25]
    post_ys = [oy - d / 2 + 0.25, oy + d / 2 - 0.25]
    for xi, px in enumerate(post_xs):
        for yi, py in enumerate(post_ys):
            create_box(f"PergPostBase_{xi}_{yi}", (px, py, oz + 0.22), (0.26, 0.26, 0.16), dark_metal, bevel=0.01)
            create_box(f"PergPost_{xi}_{yi}", (px, py, oz + 0.16 + h / 2), (0.20, 0.20, h), timber_dark, bevel=0.015, uv_scale=0.5)

    # Main perimeter header beams
    for yi, py in enumerate(post_ys):
        create_box(f"PergBeamX_{yi}", (ox, py, oz + 0.16 + h - 0.10), (w + 0.6, 0.18, 0.24), timber_dark, bevel=0.015, uv_scale=0.4)
    for xi, px in enumerate(post_xs):
        create_box(f"PergBeamY_{xi}", (px, oy, oz + 0.16 + h + 0.06), (0.16, d + 0.7, 0.20), timber_dark, bevel=0.015, uv_scale=0.4)

    # Overhead slatted pergola rafters (21 timber slats)
    for ri in range(21):
        rx = ox - w / 2 - 0.15 + ri * ((w + 0.3) / 20.0)
        create_box(f"PergRafter_{ri}", (rx, oy, oz + 0.16 + h + 0.22), (0.07, d + 0.9, 0.14), timber_warm, bevel=0.008, uv_scale=0.5)

    # Back-half weatherproof pitched corrugated roof over the bar counter & shelves
    create_box(
        "BarMetalRoof",
        (ox, oy + 1.05, oz + 0.16 + h + 0.42),
        (w + 0.8, d * 0.62, 0.08),
        roof_mat,
        bevel=0.008,
        uv_scale=0.4,
        rot=(math.radians(-6), 0, 0),
    )

    # Back feature brick/plaster wall behind the craft bar
    create_box("BarBackWall", (ox, oy + d / 2 - 0.22, oz + 0.16 + 1.55), (w - 0.4, 0.24, 3.10), brick_mat, bevel=0.015, uv_scale=0.42)
    # 3 Illuminated back-bar hardwood display shelves
    for si, sz in enumerate([1.25, 1.80, 2.35]):
        create_box(f"BarShelf_{si}", (ox, oy + d / 2 - 0.52, oz + 0.16 + sz), (5.8, 0.36, 0.06), timber_warm, bevel=0.006, uv_scale=0.5)
        # Warm under-shelf LED strip glow
        create_box(f"BarShelfGlow_{si}", (ox, oy + d / 2 - 0.45, oz + 0.16 + sz - 0.04), (5.4, 0.04, 0.025), bulb_mat, bevel=0.0)

    # Front Craft Bar Counter (L-shaped masonry + timber-slat front + thick polished hardwood bar top)
    bar_y = oy - 0.45
    create_box("BarCounterBase", (ox - 0.4, bar_y, oz + 0.16 + 0.52), (6.4, 0.72, 1.04), plaster_mat, bevel=0.015, uv_scale=0.45)
    create_box("BarCounterReturn", (ox + 2.8, oy + 0.65, oz + 0.16 + 0.52), (0.72, 2.8, 1.04), plaster_mat, bevel=0.015, uv_scale=0.45)
    # Vertical decorative timber slats cladding front of bar
    for sli in range(36):
        sx = ox - 3.52 + sli * 0.175
        create_box(f"BarFrontSlat_{sli}", (sx, bar_y - 0.38, oz + 0.16 + 0.52), (0.08, 0.04, 0.96), timber_dark, bevel=0.005)
    # Polished overhanging hardwood bar counter top
    create_box("BarTopMain", (ox - 0.4, bar_y - 0.06, oz + 0.16 + 1.08), (6.7, 0.96, 0.09), timber_warm, bevel=0.012, uv_scale=0.5)
    create_box("BarTopReturn", (ox + 2.8, oy + 0.65, oz + 0.16 + 1.08), (0.94, 3.0, 0.09), timber_warm, bevel=0.012, uv_scale=0.5)
    # Brass/metal footrail along front of bar
    create_cylinder("BarFootRail", (ox - 0.4, bar_y - 0.52, oz + 0.16 + 0.22), 0.025, 6.2, dark_metal, segments=12, rot=(0, math.pi / 2, 0))

    # Hanging wooden menu chalkboard fascia above front pergola beam
    create_box("QOHSignBoard", (ox, oy - d / 2 + 0.12, oz + 0.16 + h - 0.45), (3.8, 0.08, 0.58), sign_mat, bevel=0.01)
    create_box("QOHSignFrameTop", (ox, oy - d / 2 + 0.12, oz + 0.16 + h - 0.16), (3.92, 0.12, 0.06), timber_warm, bevel=0.008)
    create_box("QOHSignFrameBot", (ox, oy - d / 2 + 0.12, oz + 0.16 + h - 0.74), (3.92, 0.12, 0.06), timber_warm, bevel=0.008)

    # Warm bar lighting pools
    add_point_light("BarWarmLight1", (ox - 1.8, bar_y - 0.1, oz + 2.65), energy=260.0, color=(1.0, 0.72, 0.35), radius=0.35)
    add_point_light("BarWarmLight2", (ox + 1.4, bar_y - 0.1, oz + 2.65), energy=260.0, color=(1.0, 0.72, 0.35), radius=0.35)
    add_point_light("BarBackGlow", (ox, oy + 1.4, oz + 2.4), energy=180.0, color=(1.0, 0.68, 0.30), radius=0.40)


def build_market_stall(name, origin, rot_z, timber_dark, timber_warm, awning_mat, bulb_mat):
    """Artisan timber garden market booth with pitched canvas awning, counter & warm under-canopy lights."""
    ox, oy, oz = origin
    w, d, h = 3.2, 2.2, 2.65
    parent = bpy.data.objects.new(name, None)
    bpy.context.collection.objects.link(parent)
    parent.location = origin
    parent.rotation_euler = (0, 0, rot_z)

    def _pbox(sub, loc, sz, mat, bev=0.012, rot=(0, 0, 0)):
        o = create_box(f"{name}_{sub}", loc, sz, mat, bevel=bev, uv_scale=0.45, rot=rot)
        o.parent = parent
        return o

    # 4 corner timber posts
    for sx in (-w / 2 + 0.1, w / 2 - 0.1):
        for sy in (-d / 2 + 0.1, d / 2 - 0.1):
            _pbox(f"post_{sx:.1f}_{sy:.1f}", (sx, sy, h / 2), (0.12, 0.12, h), timber_dark)

    # Counter & lower slatted apron
    _pbox("counter_base", (0, -d / 2 + 0.38, 0.45), (w - 0.15, 0.65, 0.90), timber_dark)
    _pbox("counter_top", (0, -d / 2 + 0.35, 0.94), (w + 0.12, 0.82, 0.07), timber_warm)
    # Rear display shelf
    _pbox("rear_shelf", (0, d / 2 - 0.32, 1.35), (w - 0.25, 0.40, 0.06), timber_warm)
    # Pitched woven canvas awning (two sloped panels + ridge beam)
    _pbox("ridge", (0, 0, h + 0.45), (w + 0.4, 0.10, 0.10), timber_dark)
    _pbox("awning_front", (0, -d * 0.28, h + 0.22), (w + 0.5, d * 0.68, 0.05), awning_mat, bev=0.006, rot=(math.radians(22), 0, 0))
    _pbox("awning_back", (0, d * 0.28, h + 0.22), (w + 0.5, d * 0.68, 0.05), awning_mat, bev=0.006, rot=(math.radians(-22), 0, 0))
    # Front scalloped awning valance
    _pbox("valance", (0, -d * 0.56, h - 0.08), (w + 0.48, 0.04, 0.24), awning_mat, bev=0.004)
    # 5 warm glowing Edison bulbs under front awning edge
    for bi in range(5):
        bx = -w / 2 + 0.3 + bi * ((w - 0.6) / 4.0)
        b = create_sphere(f"{name}_bulb_{bi}", (bx, -d / 2 + 0.1, h - 0.18), 0.045, bulb_mat)
        b.parent = parent

    # Add warm local light in world space
    wx = ox - math.sin(rot_z) * (-0.3)
    wy = oy + math.cos(rot_z) * (-0.3)
    add_point_light(f"{name}_Light", (wx, wy, oz + 2.2), energy=150.0, color=(1.0, 0.72, 0.36), radius=0.3)
    return parent


def build_arched_footbridge(origin, timber_dark, timber_warm, rope_mat, bulb_mat):
    """Curved timber garden footbridge with arched stringers, individual deck planks & balustrades spanning the stream."""
    ox, oy, oz = origin
    span = 5.4   # Along Y axis (crossing stream running along X)
    width = 2.2
    arch_h = 0.62
    n_planks = 24

    # Individual chamfered deck planks following parabolic arch
    for i in range(n_planks):
        t = (i + 0.5) / n_planks  # 0..1
        u = (t - 0.5) * 2.0       # -1..+1
        py = oy + u * (span / 2.0)
        pz = oz + 0.10 + arch_h * (1.0 - u * u)
        # Slope derivative dz/dy = -2 * arch_h * u / (span / 2)
        slope = math.atan2(-2.0 * arch_h * u, span / 2.0)
        create_box(f"BridgePlank_{i}", (ox, py, pz), (width, (span / n_planks) * 0.84, 0.06), timber_warm, bevel=0.008, uv_scale=0.5, rot=(slope, 0, 0))

    # Twin arched side stringer segments & timber balustrade posts + handrails
    n_seg = 10
    for side in (-1.0, 1.0):
        sx = ox + side * (width / 2.0 - 0.08)
        for i in range(n_seg):
            u0 = -1.0 + 2.0 * (i / n_seg)
            u1 = -1.0 + 2.0 * ((i + 1) / n_seg)
            y0, y1 = oy + u0 * (span / 2.0), oy + u1 * (span / 2.0)
            z0, z1 = oz + 0.06 + arch_h * (1.0 - u0 * u0), oz + 0.06 + arch_h * (1.0 - u1 * u1)
            ym, zm = (y0 + y1) / 2.0, (z0 + z1) / 2.0
            seg_len = math.hypot(y1 - y0, z1 - z0)
            ang = math.atan2(z1 - z0, y1 - y0)
            # Lower arch stringer beam
            create_box(f"BridgeStringer_{side}_{i}", (sx, ym, zm - 0.06), (0.14, seg_len + 0.04, 0.22), timber_dark, bevel=0.01, rot=(ang, 0, 0))
            # Top handrail following arch
            create_box(f"BridgeHandrail_{side}_{i}", (sx, ym, zm + 0.96), (0.09, seg_len + 0.05, 0.08), timber_warm, bevel=0.01, rot=(ang, 0, 0))
            # Mid decorative rail / rope
            create_box(f"BridgeMidrail_{side}_{i}", (sx, ym, zm + 0.50), (0.05, seg_len + 0.04, 0.05), rope_mat, bevel=0.005, rot=(ang, 0, 0))

        # 6 Vertical balustrade posts per side + warm pillar cap lights on entrance posts
        for pi in range(6):
            u = -1.0 + 2.0 * (pi / 5.0)
            py = oy + u * (span / 2.0)
            pz = oz + 0.08 + arch_h * (1.0 - u * u)
            post_h = 1.08 if pi in (0, 5) else 0.96
            create_box(f"BridgePost_{side}_{pi}", (sx, py, pz + post_h / 2.0), (0.12, 0.12, post_h), timber_dark, bevel=0.012)
            if pi in (0, 2, 5):
                create_sphere(f"BridgeGlow_{side}_{pi}", (sx, py, pz + post_h + 0.07), 0.06, bulb_mat)

    add_point_light("BridgeGlowLight", (ox, oy, oz + 1.6), energy=140.0, color=(1.0, 0.74, 0.38), radius=0.35)


def build_fairy_light_strand(name, p1, p2, sag, n_bulbs, wire_mat, bulb_mat, add_mid_light=True):
    """Catenary dark wire strand draped between p1 and p2 with glowing Edison/fairy bulbs."""
    v1 = Vector(p1)
    v2 = Vector(p2)
    pts = []
    n_segs = max(12, n_bulbs * 2)
    for i in range(n_segs + 1):
        t = i / n_segs
        p = v1.lerp(v2, t)
        p.z -= sag * 4.0 * t * (1.0 - t)
        pts.append(p)

    # Wire mesh segments
    for i in range(n_segs):
        a, b = pts[i], pts[i + 1]
        mid = (a + b) * 0.5
        diff = b - a
        length = diff.length
        if length < 1e-4:
            continue
        rot = diff.to_track_quat("Z", "Y").to_euler()
        create_cylinder(f"{name}_w{i}", mid, 0.008, length + 0.006, wire_mat, segments=6, rot=rot)

    # Glowing bulbs evenly spaced along the catenary
    for bi in range(1, n_bulbs):
        t = bi / n_bulbs
        p = v1.lerp(v2, t)
        p.z -= sag * 4.0 * t * (1.0 - t)
        # Small bulb socket + warm glowing globe
        create_cylinder(f"{name}_sock{bi}", (p.x, p.y, p.z - 0.03), 0.014, 0.04, wire_mat, segments=8)
        create_sphere(f"{name}_bulb{bi}", (p.x, p.y, p.z - 0.085), 0.042, bulb_mat, u_seg=8, v_seg=6)

    if add_mid_light:
        mid_p = v1.lerp(v2, 0.5)
        mid_p.z -= sag + 0.25
        add_point_light(f"{name}_PtLight", mid_p, energy=115.0, color=(1.0, 0.72, 0.34), radius=0.45)


# ---------------------------------------------------------------------------
# Main Build & Render Pipeline
# ---------------------------------------------------------------------------
def main():
    clear_scene()
    scene = bpy.context.scene

    # 1. Poly Haven CC0 PBR Materials
    grass_mat = make_pbr_material("QOHGardenLawn", "grass_ground", uv_scale=(1.6, 1.6), tint=(0.68, 0.86, 0.60), roughness_mult=1.0)
    cobble_mat = make_pbr_material("GardenCobble", "cobblestone_01", uv_scale=(1.3, 1.3), roughness_mult=0.88)
    brick_paver_mat = make_pbr_material("BrickPatio", "brick_pavement", uv_scale=(1.2, 1.2), roughness_mult=0.88)
    timber_dark = make_pbr_material("DarkPergolaTimber", "brown_planks_08", uv_scale=(1.0, 1.0), tint=(0.55, 0.42, 0.32), roughness_mult=0.85)
    timber_warm = make_pbr_material("WarmHardwood", "brown_planks_04", uv_scale=(1.0, 1.0), roughness_mult=0.72)
    brick_wall = make_pbr_material("BarBrickWall", "brick_wall_04", uv_scale=(1.2, 1.2), roughness_mult=0.92)
    plaster_mat = make_pbr_material("WarmPlaster", "beige_wall_001", uv_scale=(1.0, 1.0), tint=(0.94, 0.89, 0.80), roughness_mult=0.95)
    roof_mat = make_pbr_material("BarCorrugatedRoof", "corrugated_iron_02", uv_scale=(1.4, 1.4), tint=(0.28, 0.26, 0.25), roughness_mult=0.75, metallic=0.6)

    dark_metal = make_simple_pbr("WroughtIron", (0.08, 0.08, 0.09), metallic=0.85, roughness=0.35)
    awning_cream = make_simple_pbr("CanvasCream", (0.90, 0.83, 0.70), roughness=0.82, sheen=0.4)
    awning_terra = make_simple_pbr("CanvasTerracotta", (0.66, 0.26, 0.16), roughness=0.82, sheen=0.4)
    rope_mat = make_simple_pbr("TimberRope", (0.52, 0.40, 0.24), roughness=0.88)
    sign_mat = make_simple_pbr("ChalkboardSlate", (0.07, 0.08, 0.09), roughness=0.72)
    bulb_mat = make_emissive_material("WarmFairyBulb", (1.0, 0.76, 0.34), strength=24.0)
    stream_water = make_stream_water_material()

    # 2. Lush Garden Terrain, Paved Courtyard & Ornamental Garden Stream
    # Main lawn ground plane
    create_box("GardenLawnBack", (0.0, 5.5, -0.15), (38.0, 22.0, 0.30), grass_mat, bevel=0.0, uv_scale=0.22)
    create_box("GardenLawnFront", (0.0, -13.0, -0.15), (38.0, 9.0, 0.30), grass_mat, bevel=0.0, uv_scale=0.22)
    # Sunken reflective garden stream channel running across Y = -7.0 (width 3.6m)
    create_box("StreamBed", (0.0, -7.0, -0.45), (38.0, 4.4, 0.20), cobble_mat, bevel=0.0, uv_scale=0.3)
    create_box("StreamWater", (0.0, -7.0, -0.10), (38.0, 3.8, 0.08), stream_water, bevel=0.0)
    # Stone-paved central market courtyard & garden walkways leading from bridge
    create_box("CentralCourtyard", (0.0, 0.2, 0.02), (14.5, 9.6, 0.08), cobble_mat, bevel=0.02, uv_scale=0.35)
    create_box("LoungePatio", (-4.8, -1.6, 0.04), (5.8, 4.6, 0.08), brick_paver_mat, bevel=0.02, uv_scale=0.40)
    create_box("FrontPath", (0.0, -11.4, 0.02), (3.0, 4.6, 0.08), cobble_mat, bevel=0.02, uv_scale=0.38)
    # Low plastered garden boundary wall in far background
    create_box("GardenBackWall", (0.0, 12.2, 1.35), (32.0, 0.30, 2.70), plaster_mat, bevel=0.02, uv_scale=0.35)

    # 3. Main Architecture: Pergola Craft Bar, 2 Artisan Market Stalls, Arched Footbridge
    build_pergola_craft_bar((0.5, 6.2, 0.0), timber_dark, timber_warm, brick_wall, plaster_mat, roof_mat, dark_metal, bulb_mat, sign_mat)
    build_market_stall("CraftStallLeft", (-8.4, 2.8, 0.0), math.radians(-26), timber_dark, timber_warm, awning_cream, bulb_mat)
    build_market_stall("CraftStallRight", (8.2, 1.8, 0.0), math.radians(28), timber_dark, timber_warm, awning_terra, bulb_mat)
    build_arched_footbridge((0.0, -7.0, 0.0), timber_dark, timber_warm, rope_mat, bulb_mat)

    # 4. Timber Fairy-Light Support Poles & Criss-Crossing Edison Festoon Canopy
    poles = [
        (-7.2, -4.4, 3.45),
        (7.2, -4.4, 3.45),
        (-2.6, -4.4, 3.35),
        (2.6, -4.4, 3.35),
    ]
    for i, (px, py, ph) in enumerate(poles):
        create_cylinder(f"StringPole_{i}", (px, py, ph / 2.0), 0.075, ph, timber_dark, segments=12)

    strands = [
        ((-4.2, 3.6, 3.48), (-7.2, -4.4, 3.35), 0.55, 11, True),
        ((0.5, 3.6, 3.48), (-2.6, -4.4, 3.25), 0.50, 10, True),
        ((0.5, 3.6, 3.48), (2.6, -4.4, 3.25), 0.50, 10, True),
        ((5.2, 3.6, 3.48), (7.2, -4.4, 3.35), 0.55, 11, True),
        ((-4.2, 3.6, 3.48), (2.6, -4.4, 3.25), 0.65, 13, True),
        ((5.2, 3.6, 3.48), (-2.6, -4.4, 3.25), 0.65, 13, True),
        ((-7.2, -4.4, 3.35), (-2.6, -4.4, 3.25), 0.35, 7, False),
        ((-2.6, -4.4, 3.25), (2.6, -4.4, 3.25), 0.35, 8, True),
        ((2.6, -4.4, 3.25), (7.2, -4.4, 3.35), 0.35, 7, False),
    ]
    for idx, (p1, p2, sag, nb, add_l) in enumerate(strands):
        build_fairy_light_strand(f"FairyStrand_{idx}", p1, p2, sag, nb, dark_metal, bulb_mat, add_mid_light=add_l)

    # 5. Import Real Poly Haven CC0 Photogrammetry 3D Models (12 high-impact CC0 models, memory-safe)
    bark_mat = make_pbr_material("GardenBark", "chinese_cedar_bark", uv_scale=(1.2, 1.2), roughness_mult=0.95)
    shrub_canopy = import_gltf_asset("shrub_02", "GardenCanopyFoliage", location=(-8.2, -5.2, 0.0), rotation=(0, 0, 0.2), scale=(1.25, 1.25, 1.25))
    for i, pos in enumerate([(8.5, -5.2, 0.0), (-9.6, -1.5, 0.0), (9.8, -1.5, 0.0), (-8.2, -4.2, 0.0)]):
        duplicate_asset(shrub_canopy, f"GardenShrub_{i}", location=pos, rotation=(0, 0, i * 1.4), scale=(1.2, 1.2, 1.2))

    build_canopy_tree("QOHCanopyL", (-11.2, 5.2, 0.0), bark_mat, shrub_canopy, scale=1.35)
    build_canopy_tree("QOHCanopyR", (11.4, 6.2, 0.0), bark_mat, shrub_canopy, scale=1.30)
    build_canopy_tree("QOHCanopyFrontL", (-9.8, -9.2, 0.0), bark_mat, shrub_canopy, scale=1.15)
    build_canopy_tree("QOHCanopyFrontR", (10.2, -8.5, 0.0), bark_mat, shrub_canopy, scale=1.10)

    # Stream bank boulders
    boulder = import_gltf_asset("boulder_01", "StreamBoulder0", location=(-3.4, -5.2, -0.15), rotation=(0, 0, 0.4), scale=(0.85, 0.85, 0.7))
    for i, (bx, by, sc) in enumerate([
        (-5.6, -5.4, 1.0), (-2.4, -8.6, 0.75), (2.6, -5.3, 0.9), (4.8, -5.5, 1.1), (3.2, -8.7, 0.85), (6.5, -8.4, 1.0)
    ]):
        duplicate_asset(boulder, f"StreamBoulder_{i+1}", location=(bx, by, -0.15), rotation=(0, 0, i * 1.1), scale=(sc, sc, sc * 0.75))

    # Abundant Potted Tropical Plants & Ferns
    pot4 = import_gltf_asset("potted_plant_04", "TropPot1", location=(-1.6, -4.1, 0.06), rotation=(0, 0, 0.2), scale=(1.45, 1.45, 1.45))
    for i, pos in enumerate([(1.6, -4.1, 0.06), (-4.4, 3.2, 0.16), (5.4, 3.2, 0.16), (-6.8, -0.2, 0.08), (-3.6, -3.5, 0.08), (3.6, -3.5, 0.08)]):
        duplicate_asset(pot4, f"TropPot1_{i}", location=pos, rotation=(0, 0, i * 1.2), scale=(1.4, 1.4, 1.4))

    pot2 = import_gltf_asset("potted_plant_02", "TropPot2", location=(-1.8, -9.8, 0.02), rotation=(0, 0, 0.8), scale=(1.35, 1.35, 1.35))
    for i, pos in enumerate([(1.8, -9.8, 0.02), (6.2, -1.5, 0.06), (-7.2, 1.2, 0.06), (-2.4, -3.7, 0.06)]):
        duplicate_asset(pot2, f"TropPot2_{i}", location=pos, rotation=(0, 0, i * 1.5), scale=(1.3, 1.3, 1.3))

    fern = import_gltf_asset("fern_02", "GardenFern", location=(-5.0, -5.0, 0.0), rotation=(0, 0, 0.5), scale=(1.5, 1.5, 1.5))
    for i, pos in enumerate([(5.2, -5.0, 0.0), (-2.4, -5.0, 0.0), (2.4, -5.0, 0.0), (-2.0, -8.8, 0.0), (2.1, -8.8, 0.0), (-6.8, -8.8, 0.0), (6.4, -8.8, 0.0), (-7.8, 4.4, 0.0), (8.6, 4.4, 0.0)]):
        duplicate_asset(fern, f"GardenFern_{i}", location=pos, rotation=(0, 0, i * 0.9), scale=(1.45, 1.45, 1.45))

    # Garden Lounge Seating & Cafe Tables
    import_gltf_asset("sofa_02", "LoungeSofa", location=(-5.4, -0.4, 0.08), rotation=(0, 0, math.radians(-35)), scale=(1.05, 1.05, 1.05))
    chair = import_gltf_asset("mid_century_lounge_chair", "LoungeChair1", location=(-3.4, -2.1, 0.08), rotation=(0, 0, math.radians(145)), scale=(1.05, 1.05, 1.05))
    duplicate_asset(chair, "LoungeChair2", location=(-6.2, -2.5, 0.08), rotation=(0, 0, math.radians(55)), scale=(1.05, 1.05, 1.05))
    import_gltf_asset("modern_coffee_table_01", "LoungeCoffeeTable", location=(-4.7, -1.7, 0.08), rotation=(0, 0, math.radians(-20)), scale=(1.1, 1.1, 1.1))

    cafe = import_gltf_asset("outdoor_table_chair_set_01", "CafeSet1", location=(1.8, -0.8, 0.06), rotation=(0, 0, 0.2), scale=(1.05, 1.05, 1.05))
    duplicate_asset(cafe, "CafeSet2", location=(5.0, -2.2, 0.06), rotation=(0, 0, 0.9), scale=(1.05, 1.05, 1.05))
    duplicate_asset(cafe, "CafeSet3", location=(4.2, 1.2, 0.06), rotation=(0, 0, 0.5), scale=(1.05, 1.05, 1.05))

    # Craft Bar Stools, Barrels, Bottles & Glowing Lanterns
    stool = import_gltf_asset("bar_chair_round_01", "BarStool0", location=(-2.2, 4.75, 0.16), rotation=(0, 0, 0.0), scale=(1.05, 1.05, 1.05))
    for i, bx in enumerate([-1.0, 0.2, 1.4, 2.6]):
        duplicate_asset(stool, f"BarStool_{i+1}", location=(bx, 4.75, 0.16), rotation=(0, 0, i * 0.4), scale=(1.05, 1.05, 1.05))

    barrel = import_gltf_asset("wine_barrel_01", "BarBarrel1", location=(-3.9, 5.2, 0.16), rotation=(0, 0, 0.2), scale=(1.0, 1.0, 1.0))
    duplicate_asset(barrel, "BarBarrel2", location=(4.6, 5.2, 0.16), rotation=(0, 0, 1.4), scale=(1.0, 1.0, 1.0))
    duplicate_asset(barrel, "StallBarrelL", location=(-7.6, 2.2, 0.04), rotation=(0, 0, 0.4), scale=(0.95, 0.95, 0.95))
    duplicate_asset(barrel, "StallBarrelR", location=(7.5, 1.2, 0.04), rotation=(0, 0, -0.5), scale=(0.95, 0.95, 0.95))

    # Craft bar glassware & bottles accents on back shelves
    for bi in range(8):
        create_cylinder(f"BarBottle_{bi}", (-2.2 + bi * 0.62, 8.38, 1.56), 0.042, 0.28, dark_metal, segments=10)

    lantern = import_gltf_asset("wooden_lantern_01", "TableLantern1", location=(-4.7, -1.7, 0.56), rotation=(0, 0, 0.3), scale=(0.9, 0.9, 0.9))
    duplicate_asset(lantern, "TableLantern2", location=(1.8, -0.8, 0.82), rotation=(0, 0, 1.1), scale=(0.85, 0.85, 0.85))
    duplicate_asset(lantern, "BridgeLantern", location=(-1.1, -9.6, 1.15), rotation=(0, 0, 0.0), scale=(0.85, 0.85, 0.85))
    add_point_light("LanternLight1", (-4.7, -1.7, 0.72), energy=55.0, color=(1.0, 0.68, 0.28), radius=0.14)
    add_point_light("LanternLight2", (1.8, -0.8, 0.96), energy=55.0, color=(1.0, 0.68, 0.28), radius=0.14)

    # 6. Warm Twilight Dusk HDRI Sky (Poly Haven CC0)
    hdri_path = fetch_hdri("qwantani_dusk_2_puresky", res="1k")
    world = bpy.data.worlds.new("TwilightGardenWorld")
    scene.world = world
    world.cycles.sampling_method = "MANUAL"
    world.cycles.sample_map_resolution = 256
    world.use_nodes = True
    wnodes = world.node_tree.nodes
    wlinks = world.node_tree.links
    wnodes.clear()
    wout = wnodes.new("ShaderNodeOutputWorld")
    bg = wnodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 0.42
    env = wnodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(hdri_path, check_existing=True)
    wlinks.new(env.outputs["Color"], bg.inputs["Color"])
    wlinks.new(bg.outputs["Background"], wout.inputs["Surface"])

    # Gentle cool-blue twilight moon/sky rim fill so foliage silhouettes read crisply
    moon_data = bpy.data.lights.new(name="TwilightRim", type="SUN")
    moon_data.energy = 0.35
    moon_data.color = (0.55, 0.68, 1.0)
    moon_data.angle = math.radians(4.0)
    moon_obj = bpy.data.objects.new(name="TwilightRim", object_data=moon_data)
    bpy.context.collection.objects.link(moon_obj)
    moon_obj.rotation_euler = (math.radians(52), math.radians(-18), math.radians(35))

    # 7. Hero Twilight Camera (across the arched footbridge into the fairy-lit lounge & craft bar)
    cam_data = bpy.data.cameras.new("TwilightHeroCam")
    cam_data.lens = 26.0
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("TwilightHeroCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (6.4, -14.8, 3.25)
    target = Vector((-0.6, 1.8, 1.85))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    # 8. Cycles CPU Render Config (NO OIDN denoiser, 40 samples, 1280x720)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.render.threads_mode = "AUTO"
    scene.render.threads = 2
    scene.cycles.samples = 32
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.use_auto_tile = False
    scene.render.use_simplify = True
    scene.cycles.texture_limit_render = "256"
    scene.cycles.adaptive_threshold = 0.03
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 4
    scene.cycles.sample_clamp_indirect = 4.0

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PNG_PATH

    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = 0.15

    # 9. Mesh Stats
    total_verts = 0
    total_faces = 0
    mesh_count = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            mesh_count += 1
            total_verts += len(obj.data.vertices)
            total_faces += len(obj.data.polygons)

    # 10. Render 1280x720 Cycles Preview FIRST (keeps peak RSS ultra-low before glTF export)
    bpy.ops.render.render(write_still=True)

    # 11. Export GLB (full 1K PBR textures + photogrammetry geometry)
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_cameras=False,
        export_lights=False,
        export_apply=True,
    )

    glb_size = os.path.getsize(GLB_PATH) if os.path.exists(GLB_PATH) else 0
    png_size = os.path.getsize(PNG_PATH) if os.path.exists(PNG_PATH) else 0
    print("=== LOC-08 QUEEN OF HEARTS MARKET SUMMARY ===")
    print(f"GLB: {GLB_PATH} ({glb_size:,} bytes)")
    print(f"PNG: {PNG_PATH} ({png_size:,} bytes)")
    print(f"Mesh Objects: {mesh_count} | Vertices: {total_verts:,} | Faces: {total_faces:,}")
    print(f"CC0 Assets Used: {json.dumps(USED_CC0_ASSETS)}")


if __name__ == "__main__":
    main()
