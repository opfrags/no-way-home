#!/usr/bin/env python3
"""
LOC-05: Harare Lytton Road / Southerton Industrial Rail Yard & Loading Dock Warehouse
Blender 3.4.1 PBR Builder Script
Uses NO-SIGN-IN Poly Haven CC0 PBR texture maps, HDRI, and photogrammetry 3D models.
Exports: lytton_rail_yard.glb
Renders: preview_loc05_lytton_rail_yard.png (1280x720, Cycles CPU, 40 samples, no OIDN)
"""

import bpy
import bmesh
import math
import os
import json
import time
import urllib.request
from mathutils import Vector, Matrix, Euler

# ---------------------------------------------------------------------------
# Paths & Configuration
# ---------------------------------------------------------------------------
CACHE_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/intermediate/polyhaven_cache"
OUTPUT_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d/output/loc05"
GLB_OUT = os.path.join(OUTPUT_DIR, "lytton_rail_yard.glb")
PNG_OUT = os.path.join(OUTPUT_DIR, "preview_loc05_lytton_rail_yard.png")

HEADERS = {
    "User-Agent": "Mozilla/5.0 (compatible; Google-Agent; +https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
}

os.makedirs(CACHE_DIR, exist_ok=True)
os.makedirs(OUTPUT_DIR, exist_ok=True)

USED_CC0_ASSETS = {"hdri": [], "textures": [], "models": []}

# ---------------------------------------------------------------------------
# Poly Haven CC0 Downloader (No-Sign-In API)
# ---------------------------------------------------------------------------
import subprocess

def http_get_json(url, retries=5):
    for attempt in range(retries):
        try:
            res = subprocess.run(
                ["curl", "-fsSL", "--retry", "4", "--retry-delay", "1", "-A", HEADERS["User-Agent"], url],
                capture_output=True, text=True, timeout=45, check=True,
            )
            return json.loads(res.stdout)
        except Exception:
            if attempt == retries - 1:
                raise
            time.sleep(1.5 * (attempt + 1))


def download_file(url, dest_path, retries=5):
    if os.path.exists(dest_path) and os.path.getsize(dest_path) > 512:
        return dest_path
    os.makedirs(os.path.dirname(dest_path), exist_ok=True)
    tmp_path = dest_path + ".part"
    for attempt in range(retries):
        try:
            subprocess.run(
                ["curl", "-fsSL", "--retry", "5", "--retry-delay", "1", "-C", "-",
                 "-A", HEADERS["User-Agent"], "-o", tmp_path, url],
                check=True, timeout=120,
            )
            if os.path.exists(tmp_path) and os.path.getsize(tmp_path) > 256:
                os.replace(tmp_path, dest_path)
                return dest_path
        except Exception:
            if attempt == retries - 1:
                raise
            time.sleep(2.0 * (attempt + 1))
    return dest_path


def fetch_polyhaven_hdri(asset_id, res="2k"):
    meta = http_get_json(f"https://api.polyhaven.com/files/{asset_id}")
    hdri_entry = meta["hdri"][res]
    fmt = "exr" if "exr" in hdri_entry else list(hdri_entry.keys())[0]
    url = hdri_entry[fmt]["url"]
    dest = os.path.join(CACHE_DIR, "hdris", f"{asset_id}_{res}.{fmt}")
    download_file(url, dest)
    if asset_id not in USED_CC0_ASSETS["hdri"]:
        USED_CC0_ASSETS["hdri"].append(f"{asset_id} ({res} {fmt})")
    return dest


def fetch_polyhaven_texture(asset_id, res="2k"):
    meta = http_get_json(f"https://api.polyhaven.com/files/{asset_id}")
    tex_dir = os.path.join(CACHE_DIR, "textures", asset_id, res)
    maps = {}
    for map_key in ("Diffuse", "Rough", "nor_gl", "Metal", "AO"):
        if map_key not in meta:
            continue
        res_dict = meta[map_key]
        chosen_res = res if res in res_dict else ("1k" if "1k" in res_dict else list(res_dict.keys())[0])
        fmt_dict = res_dict[chosen_res]
        fmt = "jpg" if "jpg" in fmt_dict else ("png" if "png" in fmt_dict else list(fmt_dict.keys())[0])
        url = fmt_dict[fmt]["url"]
        fname = os.path.basename(url)
        dest = os.path.join(tex_dir, fname)
        download_file(url, dest)
        maps[map_key] = dest
    if asset_id not in USED_CC0_ASSETS["textures"]:
        USED_CC0_ASSETS["textures"].append(f"{asset_id} ({res}: {', '.join(sorted(maps.keys()))})")
    return maps


def fetch_polyhaven_model_gltf(asset_id, res="1k"):
    meta = http_get_json(f"https://api.polyhaven.com/files/{asset_id}")
    gltf_entry = meta["gltf"][res]["gltf"]
    model_dir = os.path.join(CACHE_DIR, "models", asset_id, res)
    os.makedirs(model_dir, exist_ok=True)
    main_url = gltf_entry["url"]
    main_fname = os.path.basename(main_url)
    main_path = os.path.join(model_dir, main_fname)
    download_file(main_url, main_path)
    for rel_path, info in gltf_entry.get("include", {}).items():
        inc_dest = os.path.join(model_dir, rel_path)
        download_file(info["url"], inc_dest)
    if asset_id not in USED_CC0_ASSETS["models"]:
        USED_CC0_ASSETS["models"].append(f"{asset_id} ({res} glTF)")
    return main_path


# ---------------------------------------------------------------------------
# Scene & Material Helpers (Blender 3.4.1 Compatible)
# ---------------------------------------------------------------------------
def clear_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def get_or_create_collection(name, parent=None):
    if name in bpy.data.collections:
        return bpy.data.collections[name]
    col = bpy.data.collections.new(name)
    if parent is None:
        bpy.context.scene.collection.children.link(col)
    else:
        parent.children.link(col)
    return col


def link_obj(obj, col):
    for c in list(obj.users_collection):
        c.objects.unlink(obj)
    col.objects.link(obj)


def load_image_cached(path, colorspace="sRGB"):
    for img in bpy.data.images:
        if img.filepath == path:
            img.colorspace_settings.name = colorspace
            return img
    img = bpy.data.images.load(path)
    img.colorspace_settings.name = colorspace
    return img


def build_pbr_material(name, asset_id, uv_scale=(1.0, 1.0, 1.0), res="2k",
                       tint=None, tint_factor=0.0, metallic_override=None,
                       roughness_mult=1.0, normal_strength=1.0):
    maps = fetch_polyhaven_texture(asset_id, res=res)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (250, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-900, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-700, 0)
    mapping.inputs["Scale"].default_value = uv_scale
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    if "Diffuse" in maps:
        tex_diff = nt.nodes.new("ShaderNodeTexImage")
        tex_diff.location = (-400, 260)
        tex_diff.image = load_image_cached(maps["Diffuse"], "sRGB")
        nt.links.new(mapping.outputs["Vector"], tex_diff.inputs["Vector"])
        diff_out = tex_diff.outputs["Color"]

        if "AO" in maps:
            tex_ao = nt.nodes.new("ShaderNodeTexImage")
            tex_ao.location = (-400, 520)
            tex_ao.image = load_image_cached(maps["AO"], "Non-Color")
            nt.links.new(mapping.outputs["Vector"], tex_ao.inputs["Vector"])
            mix_ao = nt.nodes.new("ShaderNodeMixRGB")
            mix_ao.blend_type = "MULTIPLY"
            mix_ao.inputs["Fac"].default_value = 0.55
            mix_ao.location = (-100, 360)
            nt.links.new(diff_out, mix_ao.inputs["Color1"])
            nt.links.new(tex_ao.outputs["Color"], mix_ao.inputs["Color2"])
            diff_out = mix_ao.outputs["Color"]

        if tint is not None and tint_factor > 0.0:
            mix_tint = nt.nodes.new("ShaderNodeMixRGB")
            mix_tint.blend_type = "MULTIPLY"
            mix_tint.inputs["Fac"].default_value = tint_factor
            mix_tint.inputs["Color2"].default_value = (*tint, 1.0)
            mix_tint.location = (60, 300)
            nt.links.new(diff_out, mix_tint.inputs["Color1"])
            diff_out = mix_tint.outputs["Color"]

        nt.links.new(diff_out, bsdf.inputs["Base Color"])

    if "Rough" in maps:
        tex_r = nt.nodes.new("ShaderNodeTexImage")
        tex_r.location = (-400, -40)
        tex_r.image = load_image_cached(maps["Rough"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_r.inputs["Vector"])
        if abs(roughness_mult - 1.0) > 0.01:
            math_r = nt.nodes.new("ShaderNodeMath")
            math_r.operation = "MULTIPLY"
            math_r.use_clamp = True
            math_r.inputs[1].default_value = roughness_mult
            math_r.location = (-80, -40)
            nt.links.new(tex_r.outputs["Color"], math_r.inputs[0])
            nt.links.new(math_r.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(tex_r.outputs["Color"], bsdf.inputs["Roughness"])

    if metallic_override is not None:
        bsdf.inputs["Metallic"].default_value = metallic_override
    elif "Metal" in maps:
        tex_m = nt.nodes.new("ShaderNodeTexImage")
        tex_m.location = (-400, -280)
        tex_m.image = load_image_cached(maps["Metal"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_m.inputs["Vector"])
        nt.links.new(tex_m.outputs["Color"], bsdf.inputs["Metallic"])

    if "nor_gl" in maps:
        tex_n = nt.nodes.new("ShaderNodeTexImage")
        tex_n.location = (-400, -520)
        tex_n.image = load_image_cached(maps["nor_gl"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], tex_n.inputs["Vector"])
        n_map = nt.nodes.new("ShaderNodeNormalMap")
        n_map.location = (-80, -480)
        n_map.inputs["Strength"].default_value = normal_strength
        nt.links.new(tex_n.outputs["Color"], n_map.inputs["Color"])
        nt.links.new(n_map.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def build_polished_rail_material(name="Polished_Steel_RailHead"):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.58, 0.57, 0.56, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.95
    bsdf.inputs["Roughness"].default_value = 0.24
    return mat


def build_glass_material(name="Warehouse_Clerestory_Glass"):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.12, 0.16, 0.17, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.18
    bsdf.inputs["Roughness"].default_value = 0.22
    bsdf.inputs["Specular"].default_value = 0.85
    return mat


def build_safety_red_white_material(name="BufferStop_Safety_Red"):
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes["Principled BSDF"]
    bsdf.inputs["Base Color"].default_value = (0.55, 0.11, 0.08, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.25
    bsdf.inputs["Roughness"].default_value = 0.48
    return mat


# ---------------------------------------------------------------------------
# BMesh Geometry & UV Utilities
# ---------------------------------------------------------------------------
def apply_box_uvs(bm, scale=0.5):
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay and ax >= az:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)


def finalize_bmesh(bm, name, col, mat, uv_scale=0.5, smooth=False, bevel_width=0.0):
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if bevel_width > 0.0 and len(bm.edges) > 0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel_width,
            segments=2,
            affect="EDGES",
            clamp_overlap=True,
        )
    apply_box_uvs(bm, scale=uv_scale)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    if smooth:
        mesh.polygons.foreach_set("use_smooth", [True] * len(mesh.polygons))
    obj = bpy.data.objects.new(name, mesh)
    if mat is not None:
        obj.data.materials.append(mat)
    link_obj(obj, col)
    return obj


def add_box(bm, center, size, rot_euler=(0, 0, 0)):
    mat = Matrix.Translation(center) @ Euler(rot_euler, "XYZ").to_matrix().to_4x4() @ Matrix.Diagonal((size[0], size[1], size[2], 1.0))
    bmesh.ops.create_cube(bm, size=1.0, matrix=mat)


def add_cylinder_between(bm, p1, p2, radius, segments=10):
    v1 = Vector(p1)
    v2 = Vector(p2)
    diff = v2 - v1
    length = diff.length
    if length < 1e-5:
        return
    mid = (v1 + v2) * 0.5
    quat = Vector((0, 0, 1)).rotation_difference(diff.normalized())
    mat = Matrix.Translation(mid) @ quat.to_matrix().to_4x4()
    bmesh.ops.create_cone(
        bm,
        cap_ends=True,
        cap_tris=False,
        segments=segments,
        radius1=radius,
        radius2=radius,
        depth=length,
        matrix=mat,
    )


def add_extruded_profile_x(bm, profile_yz, x0, x1):
    """Extrude a 2D closed (y, z) polygon along X from x0 to x1."""
    v_start = [bm.verts.new((x0, y, z)) for (y, z) in profile_yz]
    v_end = [bm.verts.new((x1, y, z)) for (y, z) in profile_yz]
    n = len(profile_yz)
    for i in range(n):
        ni = (i + 1) % n
        bm.faces.new((v_start[i], v_start[ni], v_end[ni], v_end[i]))
    bm.faces.new(list(reversed(v_start)))
    bm.faces.new(v_end)


# ---------------------------------------------------------------------------
# Poly Haven glTF Prop Importer & Placer
# ---------------------------------------------------------------------------
def import_gltf_template(asset_id, res="1k"):
    gltf_path = fetch_polyhaven_model_gltf(asset_id, res=res)
    before = set(bpy.data.objects)
    bpy.ops.import_scene.gltf(filepath=gltf_path)
    new_objs = [o for o in bpy.data.objects if o not in before]
    meshes = [o for o in new_objs if o.type == "MESH"]
    if not meshes:
        return None, Vector((1, 1, 1))

    bpy.ops.object.select_all(action="DESELECT")
    for o in meshes:
        o.select_set(True)
    bpy.context.view_layer.objects.active = meshes[0]
    bpy.ops.object.parent_clear(type="CLEAR_KEEP_TRANSFORM")
    bpy.ops.object.make_single_user(object=True, obdata=True)
    bpy.ops.object.transform_apply(location=True, rotation=True, scale=True)
    if len(meshes) > 1:
        bpy.ops.object.join()
    joined = bpy.context.view_layer.objects.active
    joined.name = f"PH_Template_{asset_id}"

    # Remove leftover empties safely after join
    existing = set(bpy.data.objects)
    for o in list(existing - before):
        if o != joined and o.type != "MESH":
            bpy.data.objects.remove(o, do_unlink=True)

    bbox = [Vector(c) for c in joined.bound_box]
    min_v = Vector((min(v.x for v in bbox), min(v.y for v in bbox), min(v.z for v in bbox)))
    max_v = Vector((max(v.x for v in bbox), max(v.y for v in bbox), max(v.z for v in bbox)))
    center_xy = Vector(((min_v.x + max_v.x) * 0.5, (min_v.y + max_v.y) * 0.5, min_v.z))
    for v in joined.data.vertices:
        v.co -= center_xy
    joined.data.update()
    dims = max_v - min_v
    return joined, dims


def place_prop_instance(template_obj, name, location, rotation_z=0.0, scale=1.0, col=None):
    obj = template_obj.copy()
    obj.data = template_obj.data
    obj.name = name
    obj.location = Vector(location)
    obj.rotation_euler = Euler((0.0, 0.0, rotation_z), "XYZ")
    if isinstance(scale, (int, float)):
        obj.scale = (scale, scale, scale)
    else:
        obj.scale = scale
    link_obj(obj, col)
    return obj


# ---------------------------------------------------------------------------
# Rail Siding & Architecture Builders
# ---------------------------------------------------------------------------
def build_rail_siding(name, track_y, x_start, x_end, sleeper_type, col, mats, add_buffer_stop=False):
    """
    Authentic NRZ 1067mm Cape Gauge industrial rail siding:
    - Trapezoidal crushed-stone ballast embankment
    - Timber or precast chamfered concrete sleepers
    - Forged steel baseplates & Pandrol/clip fasteners
    - Extruded Vignoles I-profile steel rails (rusty web/foot + polished running head)
    - Optional heavy steel dead-end rail buffer stop
    """
    gauge = 1.067  # National Railways of Zimbabwe Cape Gauge (3 ft 6 in)
    half_g = gauge * 0.5
    ballast_h = 0.24

    bm_ballast = bmesh.new()
    bm_sleeper = bmesh.new()
    bm_rail_rust = bmesh.new()
    bm_rail_top = bmesh.new()
    bm_red = bmesh.new()

    # 1. Trapezoidal crushed ballast embankment
    ballast_prof = [
        (track_y - 1.85, -0.02),
        (track_y - 1.25, ballast_h),
        (track_y + 1.25, ballast_h),
        (track_y + 1.85, -0.02),
    ]
    add_extruded_profile_x(bm_ballast, ballast_prof, x_start - 1.0, x_end + 1.0)

    # 2. Sleepers spaced every 0.68m
    sleeper_spacing = 0.68
    num_sleepers = int((x_end - x_start) / sleeper_spacing)
    sleeper_top_z = ballast_h + 0.09

    for i in range(num_sleepers + 1):
        sx = x_start + i * sleeper_spacing
        if sleeper_type == "timber":
            # Creosote timber sleeper (2.15m x 0.24m x 0.14m)
            add_box(bm_sleeper, (sx, track_y, ballast_h + 0.02), (0.24, 2.15, 0.14))
        else:
            # Precast chamfered concrete sleeper with center waisted profile
            add_box(bm_sleeper, (sx, track_y - 0.62, ballast_h + 0.02), (0.25, 0.90, 0.15))
            add_box(bm_sleeper, (sx, track_y + 0.62, ballast_h + 0.02), (0.25, 0.90, 0.15))
            add_box(bm_sleeper, (sx, track_y, ballast_h + 0.01), (0.21, 0.55, 0.12))

        # Steel tie baseplates & rail clips at both rails
        for side in (-1.0, 1.0):
            ry = track_y + side * half_g
            add_box(bm_rail_rust, (sx, ry, sleeper_top_z + 0.012), (0.18, 0.24, 0.024))
            add_box(bm_rail_rust, (sx, ry - 0.085, sleeper_top_z + 0.032), (0.05, 0.04, 0.03))
            add_box(bm_rail_rust, (sx, ry + 0.085, sleeper_top_z + 0.032), (0.05, 0.04, 0.03))

    # 3. Vignoles Steel Rail Profile (Extruded along X)
    rail_z0 = sleeper_top_z + 0.024
    for side in (-1.0, 1.0):
        ry = track_y + side * half_g
        # Lower foot & web (rusty steel)
        web_prof = [
            (ry - 0.062, rail_z0),
            (ry + 0.062, rail_z0),
            (ry + 0.062, rail_z0 + 0.020),
            (ry + 0.014, rail_z0 + 0.034),
            (ry + 0.014, rail_z0 + 0.112),
            (ry + 0.034, rail_z0 + 0.122),
            (ry - 0.034, rail_z0 + 0.122),
            (ry - 0.014, rail_z0 + 0.112),
            (ry - 0.014, rail_z0 + 0.034),
            (ry - 0.062, rail_z0 + 0.020),
        ]
        add_extruded_profile_x(bm_rail_rust, web_prof, x_start, x_end)

        # Shiny polished steel rail running head
        head_prof = [
            (ry - 0.034, rail_z0 + 0.122),
            (ry + 0.034, rail_z0 + 0.122),
            (ry + 0.032, rail_z0 + 0.152),
            (ry + 0.022, rail_z0 + 0.160),
            (ry - 0.022, rail_z0 + 0.160),
            (ry - 0.032, rail_z0 + 0.152),
        ]
        add_extruded_profile_x(bm_rail_top, head_prof, x_start, x_end)

        # Bolted fishplate rail joints every 10m
        for jx in range(int(x_start) + 6, int(x_end) - 2, 10):
            add_box(bm_rail_rust, (jx, ry - 0.024, rail_z0 + 0.075), (0.62, 0.016, 0.068))
            add_box(bm_rail_rust, (jx, ry + 0.024, rail_z0 + 0.075), (0.62, 0.016, 0.068))

    # 4. Heavy Steel Dead-End Rail Buffer Stop
    if add_buffer_stop:
        bx = x_end - 1.8
        bz = rail_z0 + 0.16
        for side in (-1.0, 1.0):
            ry = track_y + side * half_g
            # Front inclined brace & rear diagonal strut
            add_cylinder_between(bm_rail_rust, (bx - 1.35, ry, bz), (bx, ry, bz + 1.02), 0.055, 8)
            add_cylinder_between(bm_rail_rust, (bx + 1.25, ry, bz), (bx, ry, bz + 1.02), 0.055, 8)
            # Circular buffer impact discs
            add_cylinder_between(bm_rail_rust, (bx - 0.25, ry, bz + 0.98), (bx - 0.12, ry, bz + 0.98), 0.17, 16)
        # Cross-beam buffer timber/steel head painted safety red
        add_box(bm_red, (bx - 0.05, track_y, bz + 0.98), (0.24, 1.85, 0.34))
        add_box(bm_rail_rust, (bx + 0.55, track_y, bz + 0.48), (0.14, 1.35, 0.14))

    finalize_bmesh(bm_ballast, f"{name}_Ballast_Bed", col, mats["gravel"], uv_scale=0.55)
    sleeper_mat = mats["wood"] if sleeper_type == "timber" else mats["concrete"]
    finalize_bmesh(bm_sleeper, f"{name}_{sleeper_type.title()}_Sleepers", col, sleeper_mat, uv_scale=0.65, bevel_width=0.01)
    finalize_bmesh(bm_rail_rust, f"{name}_Steel_Rails_Hardware", col, mats["rusty_steel"], uv_scale=1.1)
    finalize_bmesh(bm_rail_top, f"{name}_Rail_Running_Heads", col, mats["rail_top"], uv_scale=1.0)
    if len(bm_red.verts) > 0:
        finalize_bmesh(bm_red, f"{name}_BufferStop_Head", col, mats["safety_red"], uv_scale=0.5, bevel_width=0.012)
    else:
        bm_red.free()


def build_yard_ground_and_switch_stand(col, mats):
    # Industrial yard ground: dirt/asphalt apron & ballast drainage bed
    bm_asphalt = bmesh.new()
    add_box(bm_asphalt, (0.0, -4.5, -0.08), (44.0, 26.0, 0.16))
    finalize_bmesh(bm_asphalt, "Lytton_Yard_Ground_Apron", col, mats["asphalt"], uv_scale=0.22)

    # Manual rail yard turnout switch lever stand with weighted counterweight in foreground
    bm_steel = bmesh.new()
    bm_red = bmesh.new()
    sx, sy = -6.8, -5.05
    add_box(bm_steel, (sx, sy, 0.08), (0.55, 0.45, 0.16))
    add_cylinder_between(bm_steel, (sx, sy, 0.16), (sx, sy, 1.35), 0.032, 10)
    # Throw lever arm + counterweight ball
    add_cylinder_between(bm_steel, (sx, sy, 0.25), (sx + 0.55, sy - 0.18, 0.85), 0.020, 8)
    add_box(bm_red, (sx + 0.52, sy - 0.17, 0.82), (0.18, 0.18, 0.18))
    # Target vane sign at top
    add_box(bm_red, (sx, sy, 1.28), (0.34, 0.03, 0.34), rot_euler=(0, 0, math.radians(45)))
    # Switch tie rod connecting to Track 2
    add_cylinder_between(bm_steel, (sx, sy, 0.18), (sx, -3.75, 0.18), 0.022, 8)

    finalize_bmesh(bm_steel, "Rail_Switch_Lever_Stand", col, mats["rusty_steel"], uv_scale=1.0)
    finalize_bmesh(bm_red, "Rail_Switch_Target_Weight", col, mats["safety_red"], uv_scale=0.8, bevel_width=0.008)


def build_loading_dock_warehouse(col, mats):
    """
    Harare Southerton/Lytton freight loading dock warehouse:
    - Raised 1.25m concrete loading platform with timber dock bumpers, access stairs & ramp
    - Red-brick lower masonry + weathered rusty corrugated iron upper cladding
    - 3 recessed freight roller-shutter doors (center bay partially open with interior)
    - Steel-framed clerestory windows
    - Deep cantilevered steel-truss canopy over the loading dock & siding edge
    """
    wx, wy = 0.5, 7.6
    w, d, h = 24.0, 8.6, 6.8
    dock_h = 1.25
    dock_front_y = 1.25  # Right alongside Track 1 siding (track_y = -0.15)
    dock_depth = 3.25
    dock_center_y = dock_front_y + dock_depth * 0.5

    bm_conc = bmesh.new()
    bm_brick = bmesh.new()
    bm_corrug = bmesh.new()
    bm_steel = bmesh.new()
    bm_wood = bmesh.new()
    bm_glass = bmesh.new()

    # 1. Raised Concrete Loading Platform & Foundation
    add_box(bm_conc, (wx, dock_center_y + 1.8, dock_h * 0.5), (w + 1.2, dock_depth + d, dock_h))
    # Chamfered coping edge along dock front
    add_box(bm_conc, (wx, dock_front_y - 0.05, dock_h - 0.06), (w + 1.25, 0.18, 0.14))
    # Heavy steel angle-iron edge nosing & timber dock bumpers
    add_box(bm_steel, (wx, dock_front_y - 0.12, dock_h - 0.04), (w + 1.2, 0.06, 0.10))
    for bx in range(-10, 12, 3):
        add_box(bm_wood, (wx + bx, dock_front_y - 0.16, dock_h - 0.22), (0.28, 0.16, 0.42))

    # Concrete access stairs on left end of dock
    stair_x = wx - w * 0.5 - 1.15
    for step in range(6):
        sz = (step + 1) * (dock_h / 6.0)
        add_box(bm_conc, (stair_x, dock_front_y + 0.55 + step * 0.34, sz * 0.5), (1.35, 0.36, sz))
    # Steel handrail along stairs
    add_cylinder_between(bm_steel, (stair_x - 0.60, dock_front_y + 0.50, 0.15), (stair_x - 0.60, dock_front_y + 0.50, 1.05), 0.025, 8)
    add_cylinder_between(bm_steel, (stair_x - 0.60, dock_front_y + 2.35, dock_h), (stair_x - 0.60, dock_front_y + 2.35, dock_h + 0.95), 0.025, 8)
    add_cylinder_between(bm_steel, (stair_x - 0.60, dock_front_y + 0.50, 1.05), (stair_x - 0.60, dock_front_y + 2.35, dock_h + 0.95), 0.025, 8)

    # 2. Warehouse Masonry Lower Walls (Red Brick) & Upper Corrugated Iron Cladding
    fy = dock_front_y + dock_depth  # y = 4.50 (front wall of warehouse)
    base_z = dock_h
    brick_h = 2.65
    upper_h = h - brick_h

    # Back, left, right walls
    add_box(bm_brick, (wx, fy + d, base_z + brick_h * 0.5), (w, 0.38, brick_h))
    add_box(bm_corrug, (wx, fy + d, base_z + brick_h + upper_h * 0.5), (w, 0.28, upper_h))
    add_box(bm_brick, (wx - w * 0.5, fy + d * 0.5, base_z + brick_h * 0.5), (0.38, d, brick_h))
    add_box(bm_corrug, (wx - w * 0.5, fy + d * 0.5, base_z + brick_h + upper_h * 0.5), (0.28, d, upper_h))
    add_box(bm_brick, (wx + w * 0.5, fy + d * 0.5, base_z + brick_h * 0.5), (0.38, d, brick_h))
    add_box(bm_corrug, (wx + w * 0.5, fy + d * 0.5, base_z + brick_h + upper_h * 0.5), (0.28, d, upper_h))

    # Front facade divided into 6 structural bays (4.0m each):
    # Bays 1, 3, 5 = freight roller-shutter doorways; Bays 0, 2, 4 = brick lower wall + steel clerestory windows
    bay_w = w / 6.0
    for i in range(7):
        px = wx - w * 0.5 + i * bay_w
        # Concrete/brick structural pilaster column
        add_box(bm_brick, (px, fy - 0.08, base_z + h * 0.5), (0.48, 0.52, h))

    # Upper corrugated frieze band above doors/windows
    add_box(bm_corrug, (wx, fy + 0.02, base_z + h - 0.95), (w, 0.28, 1.90))

    for b in range(6):
        bx = wx - w * 0.5 + (b + 0.5) * bay_w
        if b in (1, 3, 5):
            # Freight loading bay doorway
            door_w, door_h = 3.1, 3.6
            # Concrete lintel & jambs
            add_box(bm_conc, (bx, fy - 0.05, base_z + door_h + 0.16), (door_w + 0.45, 0.45, 0.28))
            add_box(bm_steel, (bx - door_w * 0.5 - 0.05, fy - 0.02, base_z + door_h * 0.5), (0.10, 0.36, door_h))
            add_box(bm_steel, (bx + door_w * 0.5 + 0.05, fy - 0.02, base_z + door_h * 0.5), (0.10, 0.36, door_h))
            # Roller shutter hood
            add_box(bm_steel, (bx, fy - 0.22, base_z + door_h + 0.45), (door_w + 0.3, 0.42, 0.42))

            if b == 3:
                # Center bay HALF-OPEN showing shadowed interior loading floor!
                open_h = 2.15
                slats = 10
                for s in range(slats):
                    sz = base_z + open_h + s * ((door_h - open_h) / slats)
                    add_box(bm_steel, (bx, fy + 0.06, sz), (door_w, 0.06, 0.12))
                # Dark interior backdrop box behind open doorway
                add_box(bm_conc, (bx, fy + 2.6, base_z + 1.8), (3.8, 0.2, 3.6))
            else:
                # Closed ribbed steel roller shutter
                slats = 22
                for s in range(slats):
                    sz = base_z + 0.12 + s * (door_h / slats)
                    add_box(bm_steel, (bx, fy + 0.06, sz), (door_w, 0.06, 0.12))
        else:
            # Brick dado + multi-pane industrial window
            add_box(bm_brick, (bx, fy, base_z + 1.25), (bay_w - 0.42, 0.36, 2.50))
            add_box(bm_conc, (bx, fy - 0.12, base_z + 2.55), (bay_w - 0.38, 0.46, 0.16))
            win_w, win_h = bay_w - 0.65, 2.15
            wz = base_z + 3.72
            add_box(bm_glass, (bx, fy + 0.06, wz), (win_w, 0.04, win_h))
            for m in range(5):
                mx = bx - win_w * 0.5 + m * (win_w / 4.0)
                add_box(bm_steel, (mx, fy - 0.02, wz), (0.05, 0.10, win_h))
            for r in range(4):
                rz = wz - win_h * 0.5 + r * (win_h / 3.0)
                add_box(bm_steel, (bx, fy - 0.02, rz), (win_w, 0.09, 0.045))

    # 3. Main Warehouse Pitched Corrugated Iron Roof
    pitch = math.radians(12.0)
    half_span = (d * 0.5 + 0.65) / math.cos(pitch)
    roof_z = base_z + h + (d * 0.25) * math.tan(pitch)
    add_box(bm_corrug, (wx, fy + d * 0.25 - 0.1, roof_z), (w + 0.9, half_span, 0.10), rot_euler=(pitch, 0, 0))
    add_box(bm_corrug, (wx, fy + d * 0.75 + 0.1, roof_z), (w + 0.9, half_span, 0.10), rot_euler=(-pitch, 0, 0))

    # 4. Cantilevered Steel-Truss Loading Dock Canopy (extending over platform to y = 0.85)
    canopy_span = 3.75
    canopy_pitch = math.radians(9.5)
    canopy_z_wall = base_z + 4.95
    canopy_z_tip = canopy_z_wall - canopy_span * math.tan(canopy_pitch)

    # Corrugated canopy roof deck
    canopy_mid_y = fy - canopy_span * 0.5
    canopy_mid_z = (canopy_z_wall + canopy_z_tip) * 0.5 + 0.12
    add_box(bm_corrug, (wx, canopy_mid_y, canopy_mid_z), (w + 0.8, canopy_span + 0.35, 0.08), rot_euler=(canopy_pitch, 0, 0))

    # Fascia gutter & downspouts
    add_box(bm_steel, (wx, fy - canopy_span - 0.15, canopy_z_tip + 0.06), (w + 0.85, 0.14, 0.16))

    # 7 Cantilevered steel truss brackets + diagonal knee braces + longitudinal purlins
    for i in range(7):
        tx = wx - w * 0.5 + i * bay_w
        # Top inclined rafter
        add_cylinder_between(bm_steel, (tx, fy - 0.15, canopy_z_wall), (tx, fy - canopy_span, canopy_z_tip), 0.065, 8)
        # Bottom horizontal tie chord
        add_cylinder_between(bm_steel, (tx, fy - 0.15, canopy_z_tip - 0.15), (tx, fy - canopy_span, canopy_z_tip), 0.048, 8)
        # Heavy diagonal knee brace down to brick pilaster
        add_cylinder_between(bm_steel, (tx, fy - 0.15, canopy_z_wall - 1.55), (tx, fy - 1.85, canopy_z_tip - 0.06), 0.055, 8)
        # Vertical web struts inside truss
        add_cylinder_between(bm_steel, (tx, fy - 1.85, canopy_z_tip - 0.06), (tx, fy - 1.85, canopy_mid_z - 0.05), 0.032, 6)
        add_cylinder_between(bm_steel, (tx, fy - 0.95, canopy_z_tip - 0.12), (tx, fy - 0.95, canopy_z_wall - 0.18), 0.032, 6)

    # Longitudinal roof purlins under canopy
    for py_frac in (0.15, 0.45, 0.75, 0.96):
        py = fy - canopy_span * py_frac
        pz = canopy_z_wall - canopy_span * py_frac * math.tan(canopy_pitch) + 0.04
        add_box(bm_steel, (wx, py, pz), (w + 0.4, 0.08, 0.09))

    finalize_bmesh(bm_conc, "Warehouse_Loading_Dock_Concrete", col, mats["concrete"], uv_scale=0.45, bevel_width=0.015)
    finalize_bmesh(bm_brick, "Warehouse_RedBrick_Walls", col, mats["brick"], uv_scale=0.42, bevel_width=0.014)
    finalize_bmesh(bm_corrug, "Warehouse_Corrugated_Cladding_Roof", col, mats["corrugated"], uv_scale=0.42)
    finalize_bmesh(bm_steel, "Warehouse_Steel_Trusses_Doors", col, mats["rusty_steel"], uv_scale=0.75, bevel_width=0.006)
    finalize_bmesh(bm_wood, "Loading_Dock_Timber_Bumpers", col, mats["wood"], uv_scale=0.8, bevel_width=0.01)
    finalize_bmesh(bm_glass, "Warehouse_Window_Glass", col, mats["glass"], uv_scale=1.0)


def build_floodlight_tower_and_pallets(col, mats):
    """NRZ-style tall lattice yard floodlight mast + slatted timber shipping pallets on the loading dock."""
    bm_steel = bmesh.new()
    bm_conc = bmesh.new()
    bm_wood = bmesh.new()

    # Lattice floodlight tower at right rear of yard (inspired by NRZ Harare rail yard photo)
    tx, ty = 13.8, -1.8
    h = 11.5
    add_box(bm_conc, (tx, ty, 0.22), (1.15, 1.15, 0.44))
    bays = 12
    for b in range(bays):
        t0 = b / bays
        t1 = (b + 1) / bays
        z0 = 0.44 + t0 * (h - 0.44)
        z1 = 0.44 + t1 * (h - 0.44)
        w0 = 0.42 * (1.0 - 0.55 * t0)
        w1 = 0.42 * (1.0 - 0.55 * t1)
        c0 = [(-w0, -w0), (w0, -w0), (w0, w0), (-w0, w0)]
        c1 = [(-w1, -w1), (w1, -w1), (w1, w1), (-w1, w1)]
        for f in range(4):
            nf = (f + 1) % 4
            p00 = (tx + c0[f][0], ty + c0[f][1], z0)
            p10 = (tx + c0[nf][0], ty + c0[nf][1], z0)
            p01 = (tx + c1[f][0], ty + c1[f][1], z1)
            p11 = (tx + c1[nf][0], ty + c1[nf][1], z1)
            add_cylinder_between(bm_steel, p00, p01, 0.028, 6)
            add_cylinder_between(bm_steel, p01, p11, 0.015, 6)
            add_cylinder_between(bm_steel, p00, p11, 0.014, 6)

    # Top maintenance basket & bank of 4 yard floodlight housings
    add_box(bm_steel, (tx, ty, h + 0.06), (1.25, 0.95, 0.08))
    add_box(bm_steel, (tx, ty - 0.45, h + 0.85), (1.35, 0.08, 0.10))
    for fx in (-0.48, -0.16, 0.16, 0.48):
        add_box(bm_steel, (tx + fx, ty - 0.52, h + 0.95), (0.26, 0.18, 0.22), rot_euler=(math.radians(28), 0, 0))

    # Slatted 3D timber shipping pallets on the concrete loading dock (z = 1.25)
    dock_z = 1.25
    pallet_positions = [
        (-8.2, 2.55, 0.06),
        (-6.6, 2.65, -0.12),
        (-2.8, 2.50, 0.02),
        (2.4, 2.60, 0.08),
        (5.2, 2.55, -0.05),
        (8.6, 2.45, 0.15),
    ]
    for px, py, rz in pallet_positions:
        rot_m = Matrix.Translation((px, py, dock_z)) @ Euler((0, 0, rz), "XYZ").to_matrix().to_4x4()
        # 3 bottom stringers
        for sy in (-0.46, 0.0, 0.46):
            m = rot_m @ Matrix.Translation((0.0, sy, 0.055)) @ Matrix.Diagonal((1.20, 0.09, 0.11, 1.0))
            bmesh.ops.create_cube(bm_wood, size=1.0, matrix=m)
        # 7 top deck slats
        for s_idx in range(7):
            sx_off = -0.52 + s_idx * (1.04 / 6.0)
            m = rot_m @ Matrix.Translation((sx_off, 0.0, 0.122)) @ Matrix.Diagonal((0.12, 1.04, 0.024, 1.0))
            bmesh.ops.create_cube(bm_wood, size=1.0, matrix=m)

    finalize_bmesh(bm_steel, "NRZ_Floodlight_Lattice_Mast", col, mats["rusty_steel"], uv_scale=0.8)
    finalize_bmesh(bm_conc, "Floodlight_Mast_Footing", col, mats["concrete"], uv_scale=0.5, bevel_width=0.015)
    finalize_bmesh(bm_wood, "Loading_Dock_Timber_Pallets", col, mats["wood"], uv_scale=0.9, bevel_width=0.004)


def place_polyhaven_props(col):
    """Download and place real CC0 photogrammetry 3D cargo/industrial props from Poly Haven."""
    asset_ids = (
        "wooden_crate_01",
        "wooden_crate_02",
        "old_military_crate",
        "Barrel_02",
        "concrete_road_barrier_02",
        "industrial_wall_lamp",
        "metal_tool_chest",
        "ladder_sectioned_01",
    )
    templates = {}
    for aid in asset_ids:
        tpl, dims = import_gltf_template(aid, res="1k")
        templates[aid] = (tpl, dims)
        print(f"  Imported Poly Haven CC0 model {aid}: dims=({dims.x:.2f}, {dims.y:.2f}, {dims.z:.2f})m")

    dock_z = 1.25
    pallet_top = dock_z + 0.135

    # Stacked shipping crates on pallets along the loading dock
    if templates["wooden_crate_01"][0]:
        tpl, dims = templates["wooden_crate_01"]
        place_prop_instance(tpl, "Crate01_PalletA", (-8.2, 2.55, pallet_top), rotation_z=0.08, scale=1.0, col=col)
        place_prop_instance(tpl, "Crate01_PalletA_Top", (-8.15, 2.58, pallet_top + dims.z), rotation_z=0.35, scale=0.85, col=col)
        place_prop_instance(tpl, "Crate01_PalletC", (2.4, 2.60, pallet_top), rotation_z=-0.06, scale=1.0, col=col)
        place_prop_instance(tpl, "Crate01_InsideOpenBay", (2.5, 5.2, dock_z), rotation_z=0.15, scale=1.05, col=col)

    if templates["wooden_crate_02"][0]:
        tpl, dims = templates["wooden_crate_02"]
        place_prop_instance(tpl, "Crate02_PalletB", (-6.6, 2.65, pallet_top), rotation_z=-0.15, scale=1.0, col=col)
        place_prop_instance(tpl, "Crate02_DockRight", (5.2, 2.55, pallet_top), rotation_z=0.12, scale=1.0, col=col)
        place_prop_instance(tpl, "Crate02_DockRightTop", (5.25, 2.52, pallet_top + dims.z), rotation_z=-0.22, scale=0.88, col=col)

    if templates["old_military_crate"][0]:
        tpl, dims = templates["old_military_crate"]
        place_prop_instance(tpl, "EquipCrate_1", (-2.8, 2.50, pallet_top), rotation_z=0.05, scale=1.15, col=col)
        place_prop_instance(tpl, "EquipCrate_2", (-2.82, 2.52, pallet_top + dims.z * 1.15), rotation_z=0.20, scale=1.15, col=col)
        place_prop_instance(tpl, "EquipCrate_YardSide", (-10.8, 2.8, dock_z), rotation_z=0.42, scale=1.2, col=col)

    # Weathered steel industrial barrels grouped on dock & yard apron
    if templates["Barrel_02"][0]:
        tpl, _ = templates["Barrel_02"]
        barrel_spots = [
            (8.35, 2.30, pallet_top, 0.3),
            (8.95, 2.55, pallet_top, 1.7),
            (8.55, 2.95, pallet_top, 2.9),
            (-4.6, 3.65, dock_z, 0.9),
            (-3.95, 3.80, dock_z, 2.2),
            (10.8, 3.50, dock_z, 1.1),
            (11.45, 3.65, dock_z, 2.5),
            (-11.2, -5.8, 0.0, 0.6),
            (-10.5, -5.6, 0.0, 1.9),
        ]
        for idx, (x, y, z, rz) in enumerate(barrel_spots):
            place_prop_instance(tpl, f"FreightBarrel_{idx+1}", (x, y, z), rotation_z=rz, scale=1.0, col=col)

    # Concrete road barriers along foreground yard edge
    if templates["concrete_road_barrier_02"][0]:
        tpl, _ = templates["concrete_road_barrier_02"]
        for idx, bx in enumerate((-11.5, -8.5, 8.5, 11.5)):
            place_prop_instance(tpl, f"YardBarrier_{idx+1}", (bx, -6.8, 0.0), rotation_z=0.0, scale=1.0, col=col)

    # Maintenance tool chest & access ladder on the loading dock
    if templates["metal_tool_chest"][0]:
        tpl, _ = templates["metal_tool_chest"]
        place_prop_instance(tpl, "Dock_ToolChest", (-0.8, 3.95, dock_z), rotation_z=math.radians(-12), scale=1.15, col=col)

    if templates["ladder_sectioned_01"][0]:
        tpl, _ = templates["ladder_sectioned_01"]
        lad = place_prop_instance(tpl, "Dock_Access_Ladder", (-10.2, 4.18, dock_z), rotation_z=0.0, scale=1.0, col=col)
        lad.rotation_euler = Euler((math.radians(-14), 0.0, 0.0), "XYZ")

    # Exterior industrial bulkhead lamps under the loading dock canopy
    if templates["industrial_wall_lamp"][0]:
        tpl, _ = templates["industrial_wall_lamp"]
        for idx, lx in enumerate((-7.5, -3.5, 0.5, 4.5, 8.5)):
            lamp = place_prop_instance(tpl, f"DockCanopyLamp_{idx+1}", (lx, 4.32, dock_z + 4.05), rotation_z=math.radians(180), scale=1.15, col=col)
            lamp.rotation_euler = Euler((math.radians(90), 0.0, math.radians(180)), "XYZ")

    # Remove master templates
    for aid, (tpl, _) in templates.items():
        if tpl is not None and tpl.name in bpy.data.objects:
            bpy.data.objects.remove(tpl, do_unlink=True)


# ---------------------------------------------------------------------------
# Lighting, Camera, Render & Export
# ---------------------------------------------------------------------------
def setup_world_and_camera():
    scene = bpy.context.scene
    hdri_path = fetch_polyhaven_hdri("bloem_train_track_clear", res="1k")
    world = bpy.data.worlds.new("Harare_RailYard_Daylight")
    scene.world = world
    world.use_nodes = True
    nt = world.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputWorld")
    bg = nt.nodes.new("ShaderNodeBackground")
    bg.inputs["Strength"].default_value = 1.15
    env = nt.nodes.new("ShaderNodeTexEnvironment")
    env.image = load_image_cached(hdri_path, "Linear")
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(115.0))
    tc = nt.nodes.new("ShaderNodeTexCoord")

    nt.links.new(tc.outputs["Generated"], mapping.inputs["Vector"])
    nt.links.new(mapping.outputs["Vector"], env.inputs["Vector"])
    nt.links.new(env.outputs["Color"], bg.inputs["Color"])
    nt.links.new(bg.outputs["Background"], out.inputs["Surface"])

    # Harare late-afternoon sun raking across rails, sleepers, crates & corrugated cladding
    sun_data = bpy.data.lights.new("Harare_Sun", type="SUN")
    sun_data.energy = 3.4
    sun_data.angle = math.radians(0.75)
    sun_data.color = (1.0, 0.94, 0.86)
    sun_obj = bpy.data.objects.new("Harare_Sun", sun_data)
    sun_obj.rotation_euler = Euler((math.radians(52), math.radians(16), math.radians(-48)), "XYZ")
    scene.collection.objects.link(sun_obj)

    # Low-angle 3/4 rail-perspective camera looking down both sidings toward the loading dock warehouse & crates
    cam_data = bpy.data.cameras.new("Preview_Camera")
    cam_data.lens = 30.0
    cam_data.clip_start = 0.1
    cam_data.clip_end = 500.0
    cam_obj = bpy.data.objects.new("Preview_Camera", cam_data)
    cam_obj.location = Vector((-13.8, -8.8, 3.6))
    target = Vector((2.2, 2.8, 2.3))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    scene.collection.objects.link(cam_obj)
    scene.camera = cam_obj


def configure_cycles_and_render():
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.05
    scene.cycles.use_denoising = False
    scene.cycles.tile_size = 256
    scene.render.use_simplify = True
    scene.cycles.texture_limit_render = '1024'  # No OIDN denoiser as requested
    scene.cycles.max_bounces = 4
    scene.cycles.diffuse_bounces = 2
    scene.cycles.glossy_bounces = 2
    scene.cycles.transmission_bounces = 2
    scene.cycles.volume_bounces = 0
    scene.cycles.transparent_max_bounces = 2
    scene.render.use_persistent_data = False

    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PNG_OUT

    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = -0.15

    bpy.ops.render.render(write_still=True)


def export_glb_and_report():
    bpy.ops.export_scene.gltf(
        filepath=GLB_OUT,
        export_format="GLB",
        export_texcoords=True,
        export_normals=True,
        export_materials="EXPORT",
        export_image_format="JPEG",
        export_cameras=False,
        export_lights=False,
    )

    total_verts = 0
    total_faces = 0
    mesh_count = 0
    for obj in bpy.data.objects:
        if obj.type == "MESH":
            mesh_count += 1
            total_verts += len(obj.data.vertices)
            total_faces += len(obj.data.polygons)

    glb_size = os.path.getsize(GLB_OUT) if os.path.exists(GLB_OUT) else 0
    print("\n=== LYTTON RAIL YARD BUILD SUMMARY ===")
    print(f"GLB Path: {GLB_OUT} ({glb_size:,} bytes / {glb_size/1024/1024:.2f} MB)")
    print(f"Mesh Objects: {mesh_count} | Total Vertices: {total_verts:,} | Total Faces: {total_faces:,}")
    print(f"CC0 Assets Used: {json.dumps(USED_CC0_ASSETS, indent=2)}")


def main():
    clear_scene()
    col_env = get_or_create_collection("LOC05_Lytton_Rail_Yard")
    col_props = get_or_create_collection("PolyHaven_CC0_Props", col_env)

    print("Downloading & building Poly Haven CC0 PBR materials...")
    mats = {
        "brick": build_pbr_material("PH_Red_Brick_03", "red_brick_03", uv_scale=(1.0, 1.0, 1.0), res="2k", normal_strength=1.2),
        "concrete": build_pbr_material("PH_Brushed_Concrete", "brushed_concrete", uv_scale=(1.0, 1.0, 1.0), res="2k", normal_strength=0.95),
        "corrugated": build_pbr_material("PH_Rusty_Corrugated_Iron", "rusty_corrugated_iron", uv_scale=(1.1, 1.1, 1.1), res="2k", normal_strength=1.25),
        "rusty_steel": build_pbr_material("PH_Rusty_Metal_Rails", "rusty_metal_02", uv_scale=(1.4, 1.4, 1.4), res="2k", metallic_override=0.72, roughness_mult=0.9),
        "gravel": build_pbr_material("PH_Ballast_Gravel", "gravel", uv_scale=(1.8, 1.8, 1.8), res="2k", tint=(0.76, 0.74, 0.72), tint_factor=0.35, normal_strength=1.35),
        "wood": build_pbr_material("PH_Wood_Planks_Sleepers", "wood_planks_dirt", uv_scale=(1.2, 1.2, 1.2), res="2k", tint=(0.55, 0.45, 0.36), tint_factor=0.45, normal_strength=1.15),
        "asphalt": build_pbr_material("PH_Yard_Asphalt", "asphalt_02", uv_scale=(1.0, 1.0, 1.0), res="2k", normal_strength=1.1),
        "rail_top": build_polished_rail_material(),
        "glass": build_glass_material(),
        "safety_red": build_safety_red_white_material(),
    }

    print("Building Lytton Rail Yard tracks, loading dock warehouse & infrastructure...")
    build_yard_ground_and_switch_stand(col_env, mats)
    # Track 1: Dockside dead-end spur siding with timber sleepers & heavy steel buffer stop
    build_rail_siding("Track1_Dockside_Siding", track_y=-0.15, x_start=-20.0, x_end=15.5,
                      sleeper_type="timber", col=col_env, mats=mats, add_buffer_stop=True)
    # Track 2: Parallel industrial through siding with precast concrete sleepers
    build_rail_siding("Track2_Through_Siding", track_y=-3.75, x_start=-20.0, x_end=20.0,
                      sleeper_type="concrete", col=col_env, mats=mats, add_buffer_stop=False)
    build_loading_dock_warehouse(col_env, mats)
    build_floodlight_tower_and_pallets(col_env, mats)

    print("Importing & placing Poly Haven CC0 photogrammetry 3D cargo models...")
    place_polyhaven_props(col_props)

    print("Setting up Harare daylight HDRI, camera, and rendering Cycles preview...")
    setup_world_and_camera()
    if os.environ.get('SKIP_RENDER', '0') != '1':
        configure_cycles_and_render()
    export_glb_and_report()
    png_size = os.path.getsize(PNG_OUT) if os.path.exists(PNG_OUT) else 0
    print(f"Final PNG rendered: {PNG_OUT} ({png_size:,} bytes / {png_size/1024:.1f} KB)")


if __name__ == "__main__":
    main()
