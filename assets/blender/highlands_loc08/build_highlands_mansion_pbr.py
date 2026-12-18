#!/usr/bin/env python3
"""
LOC-08 Harare Highlands — Modern Luxury Solar Mansion Compound (PBR + Photogrammetry)
Blender 3.4.1 headless script.
Downloads NO-SIGN-IN CC0 PBR texture maps, HDRI sky, and photogrammetry 3D models
from Poly Haven (api.polyhaven.com), builds a detailed Harare Highlands luxury compound:
  - Two-storey modern plastered & stone-clad villa with recessed glazing & cantilevered balcony
  - 18-panel monocrystalline rooftop solar PV array on aluminum racking + rooftop solar geyser
  - 3.0m plastered durawall with pilasters, coping caps, globe lamps, automated slatted gate,
    and 6-strand angled electric fence with insulators
  - 60kVA acoustic generator house with louvered vents, double steel doors, exhaust stack,
    and elevated 5,000L JoJo borehole water tank
  - Interlocking brick-paved driveway, landscaped courtyard, plunge pool, and Poly Haven CC0 trees/plants/furniture
Exports:
  /working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc08/highlands_solar_mansion.glb
  /working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc08/preview_loc08_highlands_mansion.png
"""

import os
import sys
import math
import json
import urllib.request
import urllib.error
import bpy
import bmesh
from mathutils import Vector, Matrix, Euler

UA = "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
CACHE_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/loc08_staged/polyhaven_cache"
OUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc08"
GLB_PATH = os.path.join(OUT_DIR, "highlands_solar_mansion.glb")
PNG_PATH = os.path.join(OUT_DIR, "preview_loc08_highlands_mansion.png")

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
    """Download Diffuse, Rough, nor_gl (and arm/AO if present) for a Poly Haven texture."""
    data = _fetch_api_files(asset_id)
    tex_dir = os.path.join(CACHE_DIR, "textures", asset_id)
    maps = {}
    for key in ["Diffuse", "Rough", "nor_gl"]:
        if key not in data:
            continue
        r = res if res in data[key] else sorted(data[key].keys())[0]
        fmt = "jpg" if "jpg" in data[key][r] else ("png" if "png" in data[key][r] else list(data[key][r].keys())[0])
        url = data[key][r][fmt]["url"]
        fname = os.path.basename(url)
        maps[key] = _download(url, os.path.join(tex_dir, fname))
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
        inc_dst = os.path.join(model_dir, rel_path)
        _download(info["url"], inc_dst)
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

    # Diffuse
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
            mix.inputs["Fac"].default_value = 0.65
            mix.inputs["Color2"].default_value = (*tint, 1.0)
            mix.location = (40, 260)
            links.new(tex_d.outputs["Color"], mix.inputs["Color1"])
            links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
        else:
            links.new(tex_d.outputs["Color"], bsdf.inputs["Base Color"])

    # Roughness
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

    # Normal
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


def make_metal_material(name, color, metallic=0.9, roughness=0.28):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Metallic"].default_value = metallic
    bsdf.inputs["Roughness"].default_value = roughness
    return mat


def make_glass_material(name, color=(0.76, 0.88, 0.92), roughness=0.04, alpha=0.22):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Roughness"].default_value = roughness
    bsdf.inputs["IOR"].default_value = 1.52
    bsdf.inputs["Transmission"].default_value = 0.82
    bsdf.inputs["Alpha"].default_value = alpha
    mat.blend_method = "BLEND"
    return mat


def make_emissive_material(name, color=(1.0, 0.82, 0.55), strength=8.0):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (*color, 1.0)
    bsdf.inputs["Emission"].default_value = (*color, 1.0)
    bsdf.inputs["Emission Strength"].default_value = strength
    bsdf.inputs["Roughness"].default_value = 0.2
    return mat


def make_solar_cell_material(name="SolarPVCellMat"):
    """Detailed monocrystalline silicon PV cell grid shader with silver busbars & glass coat."""
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    nodes.clear()

    out = nodes.new("ShaderNodeOutputMaterial")
    out.location = (700, 0)
    bsdf = nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (400, 0)
    bsdf.inputs["Metallic"].default_value = 0.22
    bsdf.inputs["Roughness"].default_value = 0.08
    bsdf.inputs["Clearcoat"].default_value = 1.0
    bsdf.inputs["Clearcoat Roughness"].default_value = 0.03
    links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tc = nodes.new("ShaderNodeTexCoord")
    tc.location = (-500, 0)
    brick = nodes.new("ShaderNodeTexBrick")
    brick.location = (-160, 120)
    brick.offset = 0.0
    brick.inputs["Scale"].default_value = 6.0
    brick.inputs["Mortar Size"].default_value = 0.025
    brick.inputs["Mortar Smooth"].default_value = 0.1
    brick.inputs["Brick Width"].default_value = 0.5
    brick.inputs["Row Height"].default_value = 0.5
    brick.inputs["Color1"].default_value = (0.015, 0.035, 0.095, 1.0)
    brick.inputs["Color2"].default_value = (0.022, 0.052, 0.135, 1.0)
    brick.inputs["Mortar"].default_value = (0.72, 0.76, 0.82, 1.0)
    links.new(tc.outputs["UV"], brick.inputs["Vector"])
    links.new(brick.outputs["Color"], bsdf.inputs["Base Color"])

    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.08
    bump.location = (120, -140)
    links.new(brick.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


def make_pool_water_material(name="PoolWaterMat"):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nodes = nt.nodes
    links = nt.links
    bsdf = nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.04, 0.42, 0.58, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.04
    bsdf.inputs["Transmission"].default_value = 0.72
    bsdf.inputs["IOR"].default_value = 1.333
    bsdf.inputs["Clearcoat"].default_value = 0.8

    tc = nodes.new("ShaderNodeTexCoord")
    noise = nodes.new("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = 14.0
    noise.inputs["Detail"].default_value = 6.0
    bump = nodes.new("ShaderNodeBump")
    bump.inputs["Strength"].default_value = 0.08
    links.new(tc.outputs["Object"], noise.inputs["Vector"])
    links.new(noise.outputs["Fac"], bump.inputs["Height"])
    links.new(bump.outputs["Normal"], bsdf.inputs["Normal"])
    return mat


# ---------------------------------------------------------------------------
# Architectural Geometry Builders (Beveled + World-Scale Box UV Projected)
# ---------------------------------------------------------------------------
def apply_box_uv(obj, scale=0.5):
    """Apply clean world-scale triplanar/box UV projection to a mesh object."""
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


def create_box(name, center, size, mat, bevel=0.02, uv_scale=0.35, rot=(0, 0, 0), parent=None):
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
    if parent:
        obj.parent = parent
    return obj


def create_cylinder(name, center, radius, depth, mat, segments=20, rot=(0, 0, 0), uv_scale=0.5):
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


def create_sphere(name, center, radius, mat, u_seg=18, v_seg=12):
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


def import_gltf_asset(asset_id, name_prefix, location=(0, 0, 0), rotation=(0, 0, 0), scale=(1, 1, 1), res="1k"):
    """Import a Poly Haven CC0 glTF photogrammetry model and return a parent empty controlling it."""
    gltf_path = fetch_gltf_model(asset_id, res=res)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    root = bpy.data.objects.new(f"{name_prefix}_{asset_id}", None)
    bpy.context.collection.objects.link(root)
    roots = [o for o in new_objs if o.parent is None]
    for o in roots:
        o.parent = root
    root.location = location
    root.rotation_euler = rotation
    root.scale = scale
    return root


def duplicate_asset(src_root, new_name, location, rotation=(0, 0, 0), scale=None):
    """Instance-duplicate an imported model hierarchy (fast, shares mesh data!)."""
    new_root = bpy.data.objects.new(new_name, None)
    bpy.context.collection.objects.link(new_root)
    new_root.location = location
    new_root.rotation_euler = rotation
    new_root.scale = scale if scale is not None else src_root.scale

    def _clone_children(orig_parent, dest_parent):
        for ch in orig_parent.children:
            copy = ch.copy()
            # Keep shared mesh & materials for memory/GLB efficiency
            bpy.context.collection.objects.link(copy)
            copy.parent = dest_parent
            _clone_children(ch, copy)

    _clone_children(src_root, new_root)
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
# Detailed Sub-Assemblies
# ---------------------------------------------------------------------------
def build_window_unit(name, center, width, height, depth, frame_mat, glass_mat, interior_mat, facing="Y-", mullions=2):
    """Recessed aluminum-framed luxury window/sliding door unit with mullions & dark interior depth."""
    cx, cy, cz = center
    # Frame perimeter
    ft = 0.07
    if facing in ("Y-", "Y+"):
        sign = -1.0 if facing == "Y-" else 1.0
        # Outer frame bars
        create_box(f"{name}_top", (cx, cy, cz + height / 2 - ft / 2), (width, depth, ft), frame_mat, bevel=0.008)
        create_box(f"{name}_bot", (cx, cy, cz - height / 2 + ft / 2), (width, depth + 0.04, ft), frame_mat, bevel=0.008)
        create_box(f"{name}_l", (cx - width / 2 + ft / 2, cy, cz), (ft, depth, height), frame_mat, bevel=0.008)
        create_box(f"{name}_r", (cx + width / 2 - ft / 2, cy, cz), (ft, depth, height), frame_mat, bevel=0.008)
        # Vertical mullions
        for i in range(1, mullions):
            mx = cx - width / 2 + width * (i / mullions)
            create_box(f"{name}_m{i}", (mx, cy, cz), (0.045, depth * 0.85, height - ft), frame_mat, bevel=0.005)
        # Glass pane
        create_box(f"{name}_glass", (cx, cy + sign * 0.01, cz), (width - ft, 0.02, height - ft), glass_mat, bevel=0.0)
        # Warm interior backing recessed behind glass
        create_box(f"{name}_int", (cx, cy - sign * 0.14, cz), (width - ft, 0.04, height - ft), interior_mat, bevel=0.0)
    else:
        sign = -1.0 if facing == "X-" else 1.0
        create_box(f"{name}_top", (cx, cy, cz + height / 2 - ft / 2), (depth, width, ft), frame_mat, bevel=0.008)
        create_box(f"{name}_bot", (cx, cy, cz - height / 2 + ft / 2), (depth + 0.04, width, ft), frame_mat, bevel=0.008)
        create_box(f"{name}_l", (cx, cy - width / 2 + ft / 2, cz), (depth, ft, height), frame_mat, bevel=0.008)
        create_box(f"{name}_r", (cx, cy + width / 2 - ft / 2, cz), (depth, ft, height), frame_mat, bevel=0.008)
        for i in range(1, mullions):
            my = cy - width / 2 + width * (i / mullions)
            create_box(f"{name}_m{i}", (cx, my, cz), (depth * 0.85, 0.045, height - ft), frame_mat, bevel=0.005)
        create_box(f"{name}_glass", (cx + sign * 0.01, cy, cz), (0.02, width - ft, height - ft), glass_mat, bevel=0.0)
        create_box(f"{name}_int", (cx - sign * 0.14, cy, cz), (0.04, width - ft, height - ft), interior_mat, bevel=0.0)


def build_solar_array(origin, alum_mat, pv_mat, dark_metal, tank_mat):
    """18-panel monocrystalline PV array (2 rows x 9) on tilted aluminum racking + solar geyser."""
    ox, oy, oz = origin
    tilt = math.radians(16.0)  # Harare ~17.8 deg S latitude, tilted north/front
    panel_w = 1.08
    panel_h = 1.72
    gap_x = 0.06
    row_spacing = 2.05

    for row in range(2):
        ry = oy + row * row_spacing
        # Continuous extruded aluminum racking rails
        total_w = 9 * panel_w + 8 * gap_x + 0.3
        for rail_off in (-0.42, 0.42):
            rz = oz + 0.28 + rail_off * math.sin(tilt)
            create_box(
                f"SolarRail_r{row}_{rail_off:.2f}",
                (ox, ry + rail_off * math.cos(tilt), rz),
                (total_w, 0.045, 0.045),
                alum_mat,
                bevel=0.004,
                rot=(tilt, 0, 0),
            )
            # Vertical L-bracket mounting feet
            for leg_i in range(6):
                lx = ox - total_w / 2 + 0.4 + leg_i * (total_w - 0.8) / 5.0
                leg_h = max(0.14, rz - oz)
                create_box(
                    f"SolarLeg_r{row}_{rail_off:.2f}_{leg_i}",
                    (lx, ry + rail_off * math.cos(tilt), oz + leg_h / 2),
                    (0.05, 0.05, leg_h),
                    dark_metal,
                    bevel=0.004,
                )

        # 9 panels per row
        for col in range(9):
            px = ox - (4 * (panel_w + gap_x)) + col * (panel_w + gap_x)
            pz = oz + 0.33
            # Anodized aluminum outer frame
            create_box(f"SolarFrame_r{row}_c{col}", (px, ry, pz), (panel_w, panel_h, 0.045), alum_mat, bevel=0.005, rot=(tilt, 0, 0))
            # Monocrystalline cell surface slightly proud on top
            create_box(
                f"SolarCell_r{row}_c{col}",
                (px, ry - 0.008 * math.sin(tilt), pz + 0.014 * math.cos(tilt)),
                (panel_w - 0.05, panel_h - 0.05, 0.025),
                pv_mat,
                bevel=0.002,
                uv_scale=1.0,
                rot=(tilt, 0, 0),
            )

    # Rooftop pressurized solar geyser (signature Harare luxury home feature)
    gx, gy, gz = ox + 6.4, oy + 0.8, oz + 0.55
    create_cylinder("SolarGeyserTank", (gx, gy, gz + 0.42), 0.24, 1.55, tank_mat, segments=24, rot=(0, math.pi / 2, 0))
    create_box("SolarGeyserCollector", (gx, gy - 0.55, gz - 0.05), (1.45, 1.25, 0.06), pv_mat, bevel=0.006, rot=(math.radians(22), 0, 0))
    for sx in (-0.55, 0.55):
        create_box(f"GeyserStand_{sx}", (gx + sx, gy, gz - 0.1), (0.05, 0.7, 0.9), dark_metal, bevel=0.004)


def build_durawall_and_electric_fence(wall_mat, coping_mat, dark_steel, wire_mat, lamp_glow, warn_mat):
    """3.0m plastered Harare durawall with pilasters, globe lamps, automated slatted gate & 6-strand electric fence."""
    wall_h = 3.0
    wall_t = 0.26

    # Define perimeter segments: (x1, y1, x2, y2, has_fence)
    # Front wall at Y = -14.0 with a 5.6m driveway gate opening from X = -4.2 to X = +1.4
    segments = [
        (-16.0, -14.0, -4.2, -14.0),   # Front-left wall
        (1.4, -14.0, 16.0, -14.0),     # Front-right wall
        (-16.0, -14.0, -16.0, 14.0),   # Left side wall
        (16.0, -14.0, 16.0, 14.0),     # Right side wall
        (-16.0, 14.0, 16.0, 14.0),     # Rear wall
    ]

    for idx, (x1, y1, x2, y2) in enumerate(segments):
        dx, dy = x2 - x1, y2 - y1
        length = math.hypot(dx, dy)
        angle = math.atan2(dy, dx)
        mx, my = (x1 + x2) / 2.0, (y1 + y2) / 2.0

        # Main plastered masonry wall
        create_box(f"Durawall_{idx}", (mx, my, wall_h / 2.0), (length, wall_t, wall_h), wall_mat, bevel=0.015, uv_scale=0.32, rot=(0, 0, angle))
        # Concrete coping cap on top
        create_box(f"DurawallCoping_{idx}", (mx, my, wall_h + 0.05), (length + 0.06, wall_t + 0.08, 0.10), coping_mat, bevel=0.015, uv_scale=0.4, rot=(0, 0, angle))

        # Pilasters every ~3.6m + angled 6-strand electric fence brackets
        n_bays = max(1, int(round(length / 3.6)))
        for bi in range(n_bays + 1):
            t = bi / n_bays
            px = x1 + dx * t
            py = y1 + dy * t
            create_box(f"Pilaster_{idx}_{bi}", (px, py, wall_h / 2.0 + 0.06), (0.42, 0.42, wall_h + 0.12), wall_mat, bevel=0.02, uv_scale=0.35, rot=(0, 0, angle))
            create_box(f"PilasterCap_{idx}_{bi}", (px, py, wall_h + 0.16), (0.50, 0.50, 0.08), coping_mat, bevel=0.015, rot=(0, 0, angle))

            # Angled black powder-coated steel electric fence bracket (0.72m tall, angled slightly inward)
            create_box(
                f"EFBracket_{idx}_{bi}",
                (px, py, wall_h + 0.52),
                (0.035, 0.035, 0.76),
                dark_steel,
                bevel=0.003,
                rot=(math.radians(14), 0, angle),
            )
            # Pillar-top frosted globe security lamps on front durawall pilasters
            if idx in (0, 1) and bi % 2 == 0:
                create_cylinder(f"LampBase_{idx}_{bi}", (px, py, wall_h + 0.24), 0.06, 0.10, dark_steel, segments=12)
                create_sphere(f"LampGlobe_{idx}_{bi}", (px, py, wall_h + 0.38), 0.13, lamp_glow)

        # 6 taut galvanized electric fence wire strands along the segment
        for s in range(6):
            wz = wall_h + 0.24 + s * 0.115
            # Offset slightly inward to match 14-deg bracket lean
            inward_off = (wz - (wall_h + 0.16)) * math.sin(math.radians(14))
            nx = -math.sin(angle) * inward_off
            ny = math.cos(angle) * inward_off
            create_cylinder(
                f"EFWire_{idx}_s{s}",
                (mx + nx, my + ny, wz),
                0.008,
                length,
                wire_mat,
                segments=8,
                rot=(0, math.pi / 2, angle),
            )

        # Yellow electric fence warning sign plaques on front wall
        if idx in (0, 1):
            create_box(f"EFWarn_{idx}", (mx, my - 0.16, wall_h + 0.48), (0.28, 0.02, 0.18), warn_mat, bevel=0.003)

    # Automated Horizontal-Slat Charcoal Steel Driveway Gate (partially open so compound is visible!)
    gate_w = 5.6
    gate_h = 2.65
    gate_cx = -5.6  # Slid halfway open to the left behind front-left durawall
    gate_y = -13.72
    create_box("GateFrameTop", (gate_cx, gate_y, gate_h), (gate_w, 0.08, 0.10), dark_steel, bevel=0.01)
    create_box("GateFrameBot", (gate_cx, gate_y, 0.12), (gate_w, 0.08, 0.10), dark_steel, bevel=0.01)
    create_box("GateFrameL", (gate_cx - gate_w / 2, gate_y, gate_h / 2), (0.10, 0.08, gate_h), dark_steel, bevel=0.01)
    create_box("GateFrameR", (gate_cx + gate_w / 2, gate_y, gate_h / 2), (0.10, 0.08, gate_h), dark_steel, bevel=0.01)
    for si in range(14):
        sz = 0.26 + si * 0.17
        create_box(f"GateSlat_{si}", (gate_cx, gate_y, sz), (gate_w - 0.16, 0.04, 0.12), dark_steel, bevel=0.005)
    # Intercom & gate motor housing
    create_box("GateMotorBox", (-4.6, -13.45, 0.25), (0.45, 0.35, 0.45), dark_steel, bevel=0.015)
    create_box("IntercomPanel", (1.65, -14.22, 1.45), (0.22, 0.06, 0.34), dark_steel, bevel=0.008)


def build_generator_house_and_tank(origin, wall_mat, roof_mat, dark_steel, tank_green, warn_mat):
    """60kVA Acoustic Generator House + elevated 5,000L JoJo borehole water tank."""
    gx, gy, gz = origin
    # Concrete plinth
    create_box("GenPlinth", (gx, gy, gz + 0.12), (4.6, 3.2, 0.24), wall_mat, bevel=0.02, uv_scale=0.4)
    # Main plastered masonry enclosure
    create_box("GenBody", (gx, gy, gz + 1.44), (4.2, 2.8, 2.40), wall_mat, bevel=0.02, uv_scale=0.38)
    # Pitched corrugated metal roof with overhang
    create_box("GenRoof", (gx, gy, gz + 2.74), (4.7, 3.3, 0.12), roof_mat, bevel=0.01, uv_scale=0.45, rot=(math.radians(6), 0, 0))
    # Heavy-duty double acoustic steel access doors facing courtyard (-X)
    create_box("GenDoorFrame", (gx - 2.11, gy, gz + 1.28), (0.08, 1.75, 2.12), dark_steel, bevel=0.01)
    for dy_off in (-0.42, 0.42):
        create_box(f"GenDoor_{dy_off}", (gx - 2.13, gy + dy_off, gz + 1.28), (0.06, 0.80, 2.02), dark_steel, bevel=0.008)
    # Louvered acoustic air intake vents on front (-Y) face
    create_box("GenLouverFrame", (gx, gy - 1.41, gz + 1.55), (2.2, 0.08, 1.05), dark_steel, bevel=0.01)
    for li in range(8):
        lz = gz + 1.12 + li * 0.12
        create_box(f"GenLouver_{li}", (gx, gy - 1.44, lz), (2.05, 0.06, 0.05), dark_steel, bevel=0.004, rot=(math.radians(28), 0, 0))
    # External vertical galvanized exhaust silencer stack + rain cap
    create_cylinder("GenExhaustPipe", (gx + 1.7, gy - 1.52, gz + 2.35), 0.085, 2.3, dark_steel, segments=16)
    create_cylinder("GenExhaustMuffler", (gx + 1.7, gy - 1.52, gz + 2.15), 0.17, 0.78, dark_steel, segments=16)
    create_box("GenExhaustCap", (gx + 1.7, gy - 1.52, gz + 3.55), (0.24, 0.24, 0.03), dark_steel, bevel=0.004, rot=(math.radians(15), 0, 0))
    # 60kVA yellow safety placard
    create_box("GenPlacard", (gx - 1.45, gy - 1.43, gz + 1.55), (0.36, 0.02, 0.24), warn_mat, bevel=0.003)

    # Elevated 5,000L Dark-Green JoJo Borehole Water Tank on steel stand behind generator house
    tx, ty = gx + 0.2, gy + 3.1
    stand_h = 2.6
    for sx in (-0.85, 0.85):
        for sy in (-0.85, 0.85):
            create_box(f"TankLeg_{sx}_{sy}", (tx + sx, ty + sy, gz + stand_h / 2), (0.10, 0.10, stand_h), dark_steel, bevel=0.006)
    create_box("TankPlatform", (tx, ty, gz + stand_h), (2.0, 2.0, 0.12), dark_steel, bevel=0.01)
    create_cylinder("JoJoTankBody", (tx, ty, gz + stand_h + 1.18), 0.92, 2.15, tank_green, segments=28)
    create_cylinder("JoJoTankLid", (tx, ty, gz + stand_h + 2.30), 0.28, 0.14, dark_steel, segments=18)


def build_mansion(plaster_mat, stone_mat, roof_mat, wood_mat, dark_frame, glass_mat, interior_mat, lamp_glow, alum_mat, pv_mat, tank_mat):
    """Two-storey modern Harare Highlands luxury villa."""
    # Raised foundation plinth
    create_box("MansionPlinth", (-0.5, 4.2, 0.22), (18.6, 12.2, 0.44), stone_mat, bevel=0.02, uv_scale=0.35)

    # Ground floor main mass
    create_box("GroundMain", (-0.5, 4.5, 2.14), (17.8, 10.6, 3.40), plaster_mat, bevel=0.025, uv_scale=0.30)

    # Ground floor double-garage wing (right-front projection)
    create_box("GarageWing", (5.8, -1.2, 1.94), (5.6, 3.6, 3.00), plaster_mat, bevel=0.025, uv_scale=0.30)
    create_box("GarageDoor", (5.8, -3.02, 1.48), (4.6, 0.10, 2.25), wood_mat, bevel=0.01, uv_scale=0.5)
    create_box("GarageRoof", (5.8, -1.2, 3.56), (6.0, 4.1, 0.24), dark_frame, bevel=0.015)

    # Grand double-height entrance portico (center-left) with stone feature piers & timber soffit
    create_box("PorticoStep1", (-2.2, -2.4, 0.12), (4.8, 2.6, 0.24), stone_mat, bevel=0.02, uv_scale=0.4)
    create_box("PorticoStep2", (-2.2, -1.8, 0.30), (4.2, 1.8, 0.16), stone_mat, bevel=0.015, uv_scale=0.4)
    create_box("PorticoCanopy", (-2.2, -1.7, 3.82), (5.4, 3.4, 0.32), plaster_mat, bevel=0.02, uv_scale=0.35)
    create_box("PorticoSoffit", (-2.2, -1.7, 3.64), (5.0, 3.0, 0.06), wood_mat, bevel=0.005, uv_scale=0.5)
    for px in (-4.4, 0.0):
        create_box(f"PorticoPier_{px}", (px, -2.95, 2.02), (0.68, 0.68, 3.65), stone_mat, bevel=0.02, uv_scale=0.45)

    # Upper storey main luxury volume (modern stepped massing with cantilevered terrace)
    create_box("UpperMain", (-0.8, 4.7, 5.54), (16.4, 9.8, 3.40), plaster_mat, bevel=0.025, uv_scale=0.30)
    # Stone accent vertical feature blade on upper facade
    create_box("UpperStoneBlade", (-5.8, -0.35, 4.05), (2.4, 0.42, 6.90), stone_mat, bevel=0.02, uv_scale=0.42)
    # Cantilevered upper balcony slab + frameless glass balustrade
    create_box("UpperBalconySlab", (1.2, -1.25, 3.84), (9.6, 2.2, 0.26), plaster_mat, bevel=0.02, uv_scale=0.35)
    create_box("BalconyGlassFront", (1.2, -2.28, 4.48), (9.4, 0.03, 1.05), glass_mat, bevel=0.0)
    create_box("BalconyRailTop", (1.2, -2.28, 5.02), (9.46, 0.06, 0.045), alum_mat, bevel=0.005)
    for bx in (-3.4, -1.1, 1.2, 3.5, 5.8):
        create_box(f"BalconyPost_{bx}", (bx, -2.28, 4.48), (0.045, 0.045, 1.06), alum_mat, bevel=0.004)

    # Low-pitched dark IBR standing-seam mono-slope roof with deep overhanging eaves & timber soffit
    roof_tilt = math.radians(-5.5)  # Gently sloping toward front for dramatic solar display
    create_box("MainRoofDeck", (-0.8, 4.7, 7.52), (18.0, 11.4, 0.26), roof_mat, bevel=0.015, uv_scale=0.35, rot=(roof_tilt, 0, 0))
    create_box("MainRoofFascia", (-0.8, -0.95, 7.12), (18.1, 0.16, 0.34), dark_frame, bevel=0.01)
    create_box("MainRoofSoffit", (-0.8, -0.45, 7.00), (17.6, 1.2, 0.06), wood_mat, bevel=0.005, uv_scale=0.5)

    # Recessed Aluminum-Framed Windows & Double-Height Entrance Door
    build_window_unit("EntranceDoor", (-2.2, -0.82, 1.98), 2.8, 3.1, 0.22, dark_frame, glass_mat, interior_mat, facing="Y-", mullions=3)
    build_window_unit("GroundLoungeWin", (1.8, -0.82, 1.92), 3.6, 2.7, 0.22, dark_frame, glass_mat, interior_mat, facing="Y-", mullions=3)
    build_window_unit("GroundLeftWin", (-7.6, -0.82, 1.98), 2.4, 2.4, 0.22, dark_frame, glass_mat, interior_mat, facing="Y-", mullions=2)
    build_window_unit("UpperMasterSliding", (1.2, -0.22, 5.38), 6.2, 2.55, 0.22, dark_frame, glass_mat, interior_mat, facing="Y-", mullions=4)
    build_window_unit("UpperLeftWin", (-2.8, -0.22, 5.38), 2.2, 2.3, 0.22, dark_frame, glass_mat, interior_mat, facing="Y-", mullions=2)
    build_window_unit("UpperRightWin", (6.0, -0.22, 5.38), 2.4, 2.3, 0.22, dark_frame, glass_mat, interior_mat, facing="Y-", mullions=2)
    # Side elevation windows (right side visible to 3/4 camera)
    build_window_unit("RightGroundWin", (8.42, 4.8, 1.95), 3.6, 2.3, 0.22, dark_frame, glass_mat, interior_mat, facing="X+", mullions=3)
    build_window_unit("RightUpperWin", (7.42, 4.8, 5.38), 3.8, 2.3, 0.22, dark_frame, glass_mat, interior_mat, facing="X+", mullions=3)

    # Warm exterior architectural wall sconce glows flanking portico & garage
    for lx, ly, lz in [(-4.4, -3.32, 2.35), (0.0, -3.32, 2.35), (3.1, -3.05, 2.2), (8.5, -3.05, 2.2)]:
        create_box(f"Sconce_{lx}_{ly}", (lx, ly, lz), (0.12, 0.10, 0.28), dark_frame, bevel=0.008)
        create_box(f"SconceGlow_{lx}_{ly}", (lx, ly - 0.03, lz), (0.08, 0.04, 0.20), lamp_glow, bevel=0.0)

    # Rooftop 18-panel Solar Array + Solar Geyser
    build_solar_array((-1.5, 2.6, 7.62), alum_mat, pv_mat, dark_frame, tank_mat)


# ---------------------------------------------------------------------------
# Main Build & Render Pipeline
# ---------------------------------------------------------------------------
def main():
    clear_scene()
    scene = bpy.context.scene

    # 1. PBR Materials from Poly Haven CC0
    plaster_mat = make_pbr_material("HararePlaster", "beige_wall_001", uv_scale=(1.0, 1.0), tint=(0.98, 0.96, 0.92), roughness_mult=0.95)
    durawall_mat = make_pbr_material("DurawallPlaster", "concrete_wall_001", uv_scale=(1.0, 1.0), tint=(0.92, 0.89, 0.84), roughness_mult=1.0)
    gen_wall_mat = make_pbr_material("GenHouseWall", "concrete_wall_003", uv_scale=(1.0, 1.0), tint=(0.86, 0.85, 0.82), roughness_mult=1.0)
    stone_mat = make_pbr_material("FeatureStone", "castle_wall_slates", uv_scale=(1.2, 1.2), roughness_mult=0.9)
    roof_mat = make_pbr_material("IBRCharcoalRoof", "corrugated_iron_03", uv_scale=(1.5, 1.5), tint=(0.24, 0.26, 0.29), roughness_mult=0.75, metallic=0.65)
    wood_mat = make_pbr_material("HardwoodSoffit", "brown_planks_04", uv_scale=(1.0, 1.0), roughness_mult=0.82)
    paver_mat = make_pbr_material("DrivewayPavers", "brick_pavement", uv_scale=(1.2, 1.2), roughness_mult=0.92)
    grass_mat = make_pbr_material("HighlandsLawn", "grass_ground", uv_scale=(1.6, 1.6), tint=(0.76, 0.92, 0.68), roughness_mult=1.0)

    dark_frame = make_metal_material("CharcoalAluminum", (0.10, 0.11, 0.13), metallic=0.82, roughness=0.28)
    alum_mat = make_metal_material("AnodizedAlum", (0.76, 0.78, 0.82), metallic=0.92, roughness=0.22)
    wire_mat = make_metal_material("ElectricFenceWire", (0.82, 0.85, 0.88), metallic=0.95, roughness=0.18)
    tank_green = make_metal_material("JoJoTankGreen", (0.08, 0.24, 0.12), metallic=0.05, roughness=0.38)
    tank_white = make_metal_material("GeyserWhiteMetal", (0.86, 0.88, 0.90), metallic=0.35, roughness=0.25)
    warn_mat = make_metal_material("SafetyYellow", (0.95, 0.72, 0.04), metallic=0.05, roughness=0.35)
    glass_mat = make_glass_material("ArchGlass")
    interior_mat = make_emissive_material("WarmInteriorGlow", (1.0, 0.84, 0.60), strength=1.2)
    lamp_glow = make_emissive_material("SecurityLampGlow", (1.0, 0.88, 0.65), strength=9.0)
    pv_mat = make_solar_cell_material()
    water_mat = make_pool_water_material()

    # 2. Ground, Lawn, Interlocking Paved Driveway & Plunge Pool
    create_box("LawnGround", (0.0, 0.0, -0.15), (44.0, 42.0, 0.30), grass_mat, bevel=0.0, uv_scale=0.22)
    # Exterior road strip outside durawall
    create_box("RoadApron", (0.0, -17.5, -0.04), (44.0, 6.8, 0.10), gen_wall_mat, bevel=0.0, uv_scale=0.18)
    # Paved driveway from gate opening into courtyard & garage
    create_box("MainDriveway", (0.5, -8.2, 0.02), (14.5, 11.8, 0.08), paver_mat, bevel=0.02, uv_scale=0.35)
    create_box("GateApron", (-1.4, -14.8, 0.02), (6.0, 2.8, 0.08), paver_mat, bevel=0.02, uv_scale=0.35)
    # Raised granite kerbs along courtyard lawn edges
    create_box("KerbLeft", (-6.8, -8.2, 0.08), (0.24, 11.8, 0.16), durawall_mat, bevel=0.02)
    create_box("KerbRight", (7.8, -8.2, 0.08), (0.24, 11.8, 0.16), durawall_mat, bevel=0.02)

    # Plunge Pool & Hardwood Deck on left courtyard (-11.2, -6.5)
    create_box("PoolDeck", (-11.0, -6.2, 0.06), (6.8, 7.6, 0.14), wood_mat, bevel=0.02, uv_scale=0.45)
    create_box("PoolCoping", (-11.0, -6.2, 0.15), (5.0, 5.8, 0.08), stone_mat, bevel=0.015, uv_scale=0.45)
    create_box("PoolWater", (-11.0, -6.2, 0.17), (4.4, 5.2, 0.05), water_mat, bevel=0.0)

    # 3. Main Architecture
    build_mansion(plaster_mat, stone_mat, roof_mat, wood_mat, dark_frame, glass_mat, interior_mat, lamp_glow, alum_mat, pv_mat, tank_white)
    build_durawall_and_electric_fence(durawall_mat, gen_wall_mat, dark_frame, wire_mat, lamp_glow, warn_mat)
    build_generator_house_and_tank((12.4, -6.4, 0.0), gen_wall_mat, roof_mat, dark_frame, tank_green, warn_mat)

    # 4. Import Real Poly Haven CC0 Photogrammetry 3D Models (Memory-safe high-detail assets)
    bark_mat = make_pbr_material("HighlandsBark", "chinese_cedar_bark", uv_scale=(1.2, 1.2), roughness_mult=0.95)
    shrub2 = import_gltf_asset("shrub_02", "GardenShrubBase", location=(-8.0, -12.6, 0.0), rotation=(0, 0, 0.2), scale=(1.25, 1.25, 1.25))
    for i, pos in enumerate([(-6.2, -12.8, 0.0), (-9.6, -12.6, 0.0), (3.4, -12.8, 0.0), (5.2, -12.8, 0.0), (8.6, -12.6, 0.0), (-7.8, -2.0, 0.0), (9.4, -2.8, 0.0)]):
        duplicate_asset(shrub2, f"Shrub2_{i}", location=pos, rotation=(0, 0, i * 0.9), scale=(1.2, 1.2, 1.2))

    # Multi-branch canopy trees using Poly Haven bark PBR + instanced photogrammetry shrub_02 crowns
    build_canopy_tree("HeroCanopyL", (-12.4, -11.0, 0.0), bark_mat, shrub2, scale=1.25)
    build_canopy_tree("RearCanopyR", (12.2, 9.6, 0.0), bark_mat, shrub2, scale=1.35)
    build_canopy_tree("RearCanopyL", (-13.0, 7.2, 0.0), bark_mat, shrub2, scale=1.25)

    # Authentic Southern African sculptural Quiver Tree accent in courtyard bed
    import_gltf_asset("quiver_tree_02", "CourtyardQuiverTree", location=(9.2, -11.4, 0.0), rotation=(0, 0, 0.5), scale=(0.85, 0.85, 0.85))

    fern = import_gltf_asset("fern_02", "CourtyardFern", location=(-5.4, -2.5, 0.0), rotation=(0, 0, 0.5), scale=(1.4, 1.4, 1.4))
    for i, pos in enumerate([(-4.8, -1.6, 0.0), (0.8, -2.2, 0.0), (9.6, -4.5, 0.0), (-7.5, -9.8, 0.0)]):
        duplicate_asset(fern, f"Fern_{i}", location=pos, rotation=(0, 0, i * 1.3), scale=(1.35, 1.35, 1.35))

    pot4 = import_gltf_asset("potted_plant_04", "PorticoPotL", location=(-4.9, -3.5, 0.05), rotation=(0, 0, 0.3), scale=(1.45, 1.45, 1.45))
    duplicate_asset(pot4, "PorticoPotR", location=(0.5, -3.5, 0.05), rotation=(0, 0, 1.8), scale=(1.45, 1.45, 1.45))

    pot2 = import_gltf_asset("potted_plant_02", "BalconyPotL", location=(-2.4, -1.5, 3.97), rotation=(0, 0, 0.0), scale=(1.2, 1.2, 1.2))
    duplicate_asset(pot2, "BalconyPotR", location=(4.8, -1.5, 3.97), rotation=(0, 0, 1.5), scale=(1.2, 1.2, 1.2))

    import_gltf_asset("planter_box_01", "TerracePlanter", location=(2.8, -3.2, 0.06), rotation=(0, 0, 0.0), scale=(1.2, 1.2, 1.2))
    import_gltf_asset("outdoor_table_chair_set_01", "PatioDining", location=(-8.6, -4.4, 0.13), rotation=(0, 0, 0.35), scale=(1.05, 1.05, 1.05))
    lounge = import_gltf_asset("mid_century_lounge_chair", "PoolLounge1", location=(-12.8, -4.6, 0.13), rotation=(0, 0, 0.6), scale=(1.05, 1.05, 1.05))
    duplicate_asset(lounge, "PoolLounge2", location=(-12.8, -7.2, 0.13), rotation=(0, 0, 0.9), scale=(1.05, 1.05, 1.05))

    # 5. World HDRI + Golden Afternoon Harare Sun
    hdri_path = fetch_hdri("kloofendal_48d_partly_cloudy_puresky", res="2k")
    world = bpy.data.worlds.new("HighlandsDayWorld")
    scene.world = world
    world.use_nodes = True
    wnodes = world.node_tree.nodes
    wlinks = world.node_tree.links
    wnodes.clear()
    wout = wnodes.new("ShaderNodeOutputWorld")
    bg = wnodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.15
    env = wnodes.new("ShaderNodeTexEnvironment")
    env.image = bpy.data.images.load(hdri_path, check_existing=True)
    wlinks.new(env.outputs["Color"], bg.inputs["Color"])
    wlinks.new(bg.outputs["Background"], wout.inputs["Surface"])

    sun_data = bpy.data.lights.new(name="HarareSun", type="SUN")
    sun_data.energy = 3.8
    sun_data.color = (1.0, 0.94, 0.84)
    sun_data.angle = math.radians(1.2)
    sun_obj = bpy.data.objects.new(name="HarareSun", object_data=sun_data)
    bpy.context.collection.objects.link(sun_obj)
    sun_obj.rotation_euler = (math.radians(48), math.radians(12), math.radians(-38))

    # 6. Hero Architectural 3/4 Camera
    cam_data = bpy.data.cameras.new("HeroCam")
    cam_data.lens = 28.0
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("HeroCam", cam_data)
    bpy.context.collection.objects.link(cam_obj)
    cam_obj.location = (11.8, -23.5, 7.6)
    target = Vector((0.2, 0.8, 3.4))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.camera = cam_obj

    # 7. Cycles CPU Render Config (NO OIDN denoiser, 40 samples, 1280x720)
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 40
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.02
    scene.cycles.use_denoising = False
    scene.cycles.max_bounces = 6
    scene.cycles.diffuse_bounces = 3
    scene.cycles.glossy_bounces = 3
    scene.cycles.transmission_bounces = 4
    scene.cycles.transparent_max_bounces = 6
    scene.cycles.sample_clamp_indirect = 5.0

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PNG_PATH

    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.15

    # 8. Scene Mesh Stats
    total_verts = 0
    total_faces = 0
    mesh_count = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            mesh_count += 1
            total_verts += len(obj.data.vertices)
            total_faces += len(obj.data.polygons)

    # 9. Export GLB (geometry + PBR materials)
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

    # 10. Render 1280x720 Cycles Preview
    bpy.ops.render.render(write_still=True)

    glb_size = os.path.getsize(GLB_PATH) if os.path.exists(GLB_PATH) else 0
    png_size = os.path.getsize(PNG_PATH) if os.path.exists(PNG_PATH) else 0
    print("=== LOC-08 HIGHLANDS MANSION SUMMARY ===")
    print(f"GLB: {GLB_PATH} ({glb_size:,} bytes)")
    print(f"PNG: {PNG_PATH} ({png_size:,} bytes)")
    print(f"Mesh Objects: {mesh_count} | Vertices: {total_verts:,} | Faces: {total_faces:,}")
    print(f"CC0 Assets Used: {json.dumps(USED_CC0_ASSETS)}")


if __name__ == "__main__":
    main()
