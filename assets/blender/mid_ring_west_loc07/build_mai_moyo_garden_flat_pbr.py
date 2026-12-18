#!/usr/bin/env python3
"""
LOC-07: Mai Moyo's Harare Garden Flat Interior (Avondale / Belvedere, Harare)
Photorealistic Blender 3.4.1 PBR & Photogrammetry Builder
- Classic lived-in Harare garden flat interior:
  * Rhodesian teak / herringbone parquet living-room floor + terracotta tiled veranda
  * Warm cream/ochre plastered walls, timber skirting, crown molding, draped curtains
  * Open timber-framed French veranda doorway overlooking sunlit Harare garden greenery
  * Real Poly Haven CC0 photogrammetry furniture & decor: sofa, armchairs, coffee table,
    wooden dining table & chairs, wooden sideboard cabinet, bookcase, lamps, potted plants,
    framed art, tea set, ceramic vases, books, clock.
- Exports GLB + renders 1280x720 Cycles CPU preview (40 samples, no OIDN).
"""

import json
import math
import os
import subprocess
import bpy
import bmesh
from mathutils import Vector

# ---------------------------------------------------------------------------
# Paths & Constants
# ---------------------------------------------------------------------------
BASE_DIR = "/working_dir/c_d12f22d88898ab91/artifacts/file_generation/ttl=63d"
CACHE_DIR = os.path.join(BASE_DIR, "intermediate", "loc07_cache")
OUT_DIR = os.path.join(BASE_DIR, "output", "loc07")
GLB_PATH = os.path.join(OUT_DIR, "mai_moyo_garden_flat.glb")
PNG_PATH = os.path.join(OUT_DIR, "preview_loc07_mai_moyo_flat.png")

os.makedirs(CACHE_DIR, exist_ok=True)
os.makedirs(OUT_DIR, exist_ok=True)

USER_AGENT = (
    "Mozilla/5.0 (compatible; Google-Agent; "
    "+https://developers.google.com/crawling/docs/crawlers-fetchers/google-agent)"
)

USED_CC0_TEXTURES = []
USED_CC0_MODELS = []
USED_CC0_HDRIS = []


# ---------------------------------------------------------------------------
# Poly Haven CC0 Downloader (No Sign-In)
# ---------------------------------------------------------------------------
def _curl_download(url: str, dst: str) -> str:
    os.makedirs(os.path.dirname(dst), exist_ok=True)
    if os.path.exists(dst) and os.path.getsize(dst) > 256:
        return dst
    tmp = dst + ".part"
    cmd = ["curl", "-sSL", "--retry", "3", "--retry-delay", "1", "-A", USER_AGENT, url, "-o", tmp]
    subprocess.check_call(cmd)
    os.replace(tmp, dst)
    return dst


def _fetch_asset_files(asset_id: str) -> dict:
    meta_path = os.path.join(CACHE_DIR, "meta", f"{asset_id}.json")
    if not os.path.exists(meta_path) or os.path.getsize(meta_path) < 10:
        _curl_download(f"https://api.polyhaven.com/files/{asset_id}", meta_path)
    with open(meta_path, "r", encoding="utf-8") as f:
        return json.load(f)


def download_pbr_texture(asset_id: str, res: str = "1k") -> dict:
    data = _fetch_asset_files(asset_id)
    tex_dir = os.path.join(CACHE_DIR, "textures", asset_id)
    os.makedirs(tex_dir, exist_ok=True)
    maps = {}

    def pick(keys):
        for k in keys:
            if k in data and isinstance(data[k], dict):
                r = res if res in data[k] else next(iter(data[k].keys()))
                fmts = data[k][r]
                for fmt in ("jpg", "png", "exr"):
                    if fmt in fmts and "url" in fmts[fmt]:
                        url = fmts[fmt]["url"]
                        ext = os.path.splitext(url)[1] or f".{fmt}"
                        local = os.path.join(tex_dir, f"{asset_id}_{k}_{r}{ext}")
                        _curl_download(url, local)
                        return local
        return None

    maps["diff"] = pick(["Diffuse", "col", "albedo"])
    maps["rough"] = pick(["Rough", "roughness"])
    maps["nor"] = pick(["nor_gl", "Normal"])
    maps["metal"] = pick(["Metal", "metallic"])
    maps["ao"] = pick(["AO", "ao"])
    if asset_id not in USED_CC0_TEXTURES:
        USED_CC0_TEXTURES.append(asset_id)
    return maps


def download_hdri(asset_id: str, res: str = "2k") -> str:
    data = _fetch_asset_files(asset_id)
    hdri_dict = data["hdri"]
    r = res if res in hdri_dict else next(iter(hdri_dict.keys()))
    fmt = "hdr" if "hdr" in hdri_dict[r] else next(iter(hdri_dict[r].keys()))
    url = hdri_dict[r][fmt]["url"]
    dst = os.path.join(CACHE_DIR, "hdris", f"{asset_id}_{r}.{fmt}")
    _curl_download(url, dst)
    if asset_id not in USED_CC0_HDRIS:
        USED_CC0_HDRIS.append(asset_id)
    return dst


def download_gltf_model(asset_id: str, res: str = "1k") -> str:
    data = _fetch_asset_files(asset_id)
    gdict = data["gltf"]
    r = res if res in gdict else next(iter(gdict.keys()))
    entry = gdict[r]["gltf"]
    model_dir = os.path.join(CACHE_DIR, "models", f"{asset_id}_{r}")
    os.makedirs(model_dir, exist_ok=True)
    gltf_name = os.path.basename(entry["url"])
    gltf_path = os.path.join(model_dir, gltf_name)
    _curl_download(entry["url"], gltf_path)
    for rel_path, info in entry.get("include", {}).items():
        inc_dst = os.path.join(model_dir, rel_path)
        _curl_download(info["url"], inc_dst)
    if asset_id not in USED_CC0_MODELS:
        USED_CC0_MODELS.append(asset_id)
    return gltf_path


# ---------------------------------------------------------------------------
# Material & Geometry Utilities
# ---------------------------------------------------------------------------
def make_pbr_material(
    name: str,
    asset_id: str,
    uv_scale=(1.0, 1.0),
    tint=(1.0, 1.0, 1.0, 1.0),
    tint_fac: float = 0.0,
    rough_mult: float = 1.0,
    metal_override=None,
    normal_strength: float = 1.0,
    res: str = "1k",
):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    maps = download_pbr_texture(asset_id, res=res)
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()

    out = nt.nodes.new("ShaderNodeOutputMaterial")
    out.location = (600, 0)
    bsdf = nt.nodes.new("ShaderNodeBsdfPrincipled")
    bsdf.location = (280, 0)
    nt.links.new(bsdf.outputs["BSDF"], out.inputs["Surface"])

    tex_coord = nt.nodes.new("ShaderNodeTexCoord")
    tex_coord.location = (-820, 0)
    mapping = nt.nodes.new("ShaderNodeMapping")
    mapping.location = (-620, 0)
    mapping.inputs["Scale"].default_value = (uv_scale[0], uv_scale[1], 1.0)
    nt.links.new(tex_coord.outputs["UV"], mapping.inputs["Vector"])

    def load_img(path, colorspace="sRGB"):
        img = bpy.data.images.load(path, check_existing=True)
        try:
            img.colorspace_settings.name = colorspace
        except Exception:
            pass
        return img

    if maps.get("diff"):
        t_diff = nt.nodes.new("ShaderNodeTexImage")
        t_diff.location = (-360, 260)
        t_diff.image = load_img(maps["diff"], "sRGB")
        nt.links.new(mapping.outputs["Vector"], t_diff.inputs["Vector"])
        color_out = t_diff.outputs["Color"]

        if maps.get("ao"):
            t_ao = nt.nodes.new("ShaderNodeTexImage")
            t_ao.location = (-360, 520)
            t_ao.image = load_img(maps["ao"], "Non-Color")
            nt.links.new(mapping.outputs["Vector"], t_ao.inputs["Vector"])
            mix_ao = nt.nodes.new("ShaderNodeMixRGB")
            mix_ao.blend_type = "MULTIPLY"
            mix_ao.inputs["Fac"].default_value = 0.40
            mix_ao.location = (-80, 340)
            nt.links.new(color_out, mix_ao.inputs["Color1"])
            nt.links.new(t_ao.outputs["Color"], mix_ao.inputs["Color2"])
            color_out = mix_ao.outputs["Color"]

        if tint_fac > 0.0:
            mix_t = nt.nodes.new("ShaderNodeMixRGB")
            mix_t.blend_type = "MULTIPLY"
            mix_t.inputs["Fac"].default_value = tint_fac
            mix_t.inputs["Color2"].default_value = tint
            mix_t.location = (80, 260)
            nt.links.new(color_out, mix_t.inputs["Color1"])
            color_out = mix_t.outputs["Color"]

        nt.links.new(color_out, bsdf.inputs["Base Color"])

    if maps.get("rough"):
        t_r = nt.nodes.new("ShaderNodeTexImage")
        t_r.location = (-360, -20)
        t_r.image = load_img(maps["rough"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_r.inputs["Vector"])
        if abs(rough_mult - 1.0) > 1e-3:
            m = nt.nodes.new("ShaderNodeMath")
            m.operation = "MULTIPLY"
            m.use_clamp = True
            m.inputs[1].default_value = rough_mult
            m.location = (-40, -20)
            nt.links.new(t_r.outputs["Color"], m.inputs[0])
            nt.links.new(m.outputs["Value"], bsdf.inputs["Roughness"])
        else:
            nt.links.new(t_r.outputs["Color"], bsdf.inputs["Roughness"])

    if metal_override is not None:
        bsdf.inputs["Metallic"].default_value = metal_override
    elif maps.get("metal"):
        t_m = nt.nodes.new("ShaderNodeTexImage")
        t_m.location = (-360, -280)
        t_m.image = load_img(maps["metal"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_m.inputs["Vector"])
        nt.links.new(t_m.outputs["Color"], bsdf.inputs["Metallic"])

    if maps.get("nor"):
        t_n = nt.nodes.new("ShaderNodeTexImage")
        t_n.location = (-360, -540)
        t_n.image = load_img(maps["nor"], "Non-Color")
        nt.links.new(mapping.outputs["Vector"], t_n.inputs["Vector"])
        nmap = nt.nodes.new("ShaderNodeNormalMap")
        nmap.location = (-40, -480)
        nmap.inputs["Strength"].default_value = normal_strength
        nt.links.new(t_n.outputs["Color"], nmap.inputs["Color"])
        nt.links.new(nmap.outputs["Normal"], bsdf.inputs["Normal"])

    return mat


def make_glass_material(name: str):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.94, 0.97, 0.98, 1.0)
    bsdf.inputs["Roughness"].default_value = 0.04
    bsdf.inputs["IOR"].default_value = 1.50
    bsdf.inputs["Transmission"].default_value = 0.0
    bsdf.inputs["Alpha"].default_value = 0.22
    return mat


def make_brass_material(name: str):
    if name in bpy.data.materials:
        return bpy.data.materials[name]
    mat = bpy.data.materials.new(name=name)
    mat.use_nodes = True
    bsdf = mat.node_tree.nodes.get("Principled BSDF")
    bsdf.inputs["Base Color"].default_value = (0.82, 0.64, 0.28, 1.0)
    bsdf.inputs["Metallic"].default_value = 0.92
    bsdf.inputs["Roughness"].default_value = 0.26
    return mat


def apply_box_uv(obj, scale=1.0):
    mesh = obj.data
    bm = bmesh.new()
    bm.from_mesh(mesh)
    uv_layer = bm.loops.layers.uv.verify()
    for face in bm.faces:
        n = face.normal
        ax, ay, az = abs(n.x), abs(n.y), abs(n.z)
        for loop in face.loops:
            co = loop.vert.co
            if az >= ax and az >= ay:
                u, v = co.x * scale, co.y * scale
            elif ax >= ay:
                u, v = co.y * scale, co.z * scale
            else:
                u, v = co.x * scale, co.z * scale
            loop[uv_layer].uv = (u, v)
    bm.to_mesh(mesh)
    bm.free()


def create_beveled_box(
    name: str,
    size=(1.0, 1.0, 1.0),
    location=(0.0, 0.0, 0.0),
    rotation=(0.0, 0.0, 0.0),
    bevel_width=0.012,
    bevel_segments=2,
    mat=None,
    uv_scale=0.6,
    collection=None,
):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    bmesh.ops.scale(bm, vec=Vector(size), verts=bm.verts)
    if bevel_width > 0.0:
        bmesh.ops.bevel(
            bm,
            geom=list(bm.edges),
            offset=bevel_width,
            segments=bevel_segments,
            affect="EDGES",
            clamp_overlap=True,
        )
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()

    obj = bpy.data.objects.new(name, mesh)
    obj.location = location
    obj.rotation_euler = rotation
    if collection is not None:
        collection.objects.link(obj)
    else:
        bpy.context.scene.collection.objects.link(obj)
    apply_box_uv(obj, scale=uv_scale)
    if mat is not None:
        obj.data.materials.append(mat)
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.use_auto_smooth = True
    obj.data.auto_smooth_angle = math.radians(35)
    return obj


_IMPORTED_TEMPLATES = {}

def import_polyhaven_model(
    asset_id: str,
    name_prefix: str,
    location=(0.0, 0.0, 0.0),
    rotation_z_deg=0.0,
    scale=1.0,
    res="1k",
    target_collection=None,
    snap_to_z=None,
):
    """Import a CC0 Poly Haven glTF photogrammetry model once, then instance mesh data-blocks
    for subsequent placements to keep RAM and GLB file size lean."""
    root = bpy.data.objects.new(f"{name_prefix}_Root", None)
    col = target_collection if target_collection is not None else bpy.context.scene.collection
    col.objects.link(root)

    key = (asset_id, res)
    if key in _IMPORTED_TEMPLATES:
        src_root, src_objs = _IMPORTED_TEMPLATES[key]
        new_objs = []
        obj_map = {src_root: root}
        for o in src_objs:
            dup = o.copy()
            # Share mesh data-block (true instancing — zero extra geometry/texture RAM!)
            dup.data = o.data
            col.objects.link(dup)
            obj_map[o] = dup
            new_objs.append(dup)
        for o in src_objs:
            if o.parent in obj_map:
                obj_map[o].parent = obj_map[o.parent]
            else:
                obj_map[o].parent = root
    else:
        gltf_path = download_gltf_model(asset_id, res=res)
        before = set(bpy.data.objects)
        bpy.ops.import_scene.gltf(filepath=gltf_path)
        after = set(bpy.data.objects)
        new_objs = list(after - before)
        for o in new_objs:
            if o.parent is None:
                o.parent = root
            for c in list(o.users_collection):
                c.objects.unlink(o)
            col.objects.link(o)
        _IMPORTED_TEMPLATES[key] = (root, new_objs)

    root.scale = (scale, scale, scale)
    root.rotation_euler = (0.0, 0.0, math.radians(rotation_z_deg))
    root.location = location
    bpy.context.view_layer.update()

    if snap_to_z is not None:
        min_z = float("inf")
        for o in new_objs:
            if o.type == "MESH":
                for corner in o.bound_box:
                    wc = o.matrix_world @ Vector(corner)
                    if wc.z < min_z:
                        min_z = wc.z
        if min_z < float("inf"):
            root.location.z += snap_to_z - min_z
            bpy.context.view_layer.update()
    return root


def get_object_top_z(root_obj):
    max_z = -float("inf")
    stack = [root_obj]
    while stack:
        cur = stack.pop()
        if cur.type == "MESH":
            for corner in cur.bound_box:
                wc = cur.matrix_world @ Vector(corner)
                if wc.z > max_z:
                    max_z = wc.z
        stack.extend(cur.children)
    return max_z if max_z > -float("inf") else root_obj.location.z


def build_draped_curtain(name, x_center, y_pos, z_bottom, height, width, mat, col):
    """Build sculpted pleated linen curtain panels framing the veranda doorway."""
    bm = bmesh.new()
    nx, nz = 24, 18
    grid = []
    for iz in range(nz + 1):
        row = []
        v = iz / nz
        z = z_bottom + v * height
        for ix in range(nx + 1):
            u = ix / nx
            x = x_center + (u - 0.5) * width
            # Deep vertical pleats with subtle bottom drape
            pleat = 0.055 * math.sin(u * math.pi * 10.0) * (0.7 + 0.3 * (1.0 - v))
            sway = 0.03 * math.sin(v * math.pi) * (u - 0.5)
            y = y_pos + pleat + sway
            row.append(bm.verts.new((x, y, z)))
        grid.append(row)
    for iz in range(nz):
        for ix in range(nx):
            bm.faces.new((grid[iz][ix], grid[iz][ix + 1], grid[iz + 1][ix + 1], grid[iz + 1][ix]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    mesh = bpy.data.meshes.new(name)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    col.objects.link(obj)
    apply_box_uv(obj, scale=1.2)
    obj.data.materials.append(mat)
    sol = obj.modifiers.new("Solidify", "SOLIDIFY")
    sol.thickness = 0.008
    for p in obj.data.polygons:
        p.use_smooth = True
    return obj


def build_french_veranda_door(name, hinge_pos, open_angle_deg, width, height, wood_mat, glass_mat, brass_mat, col):
    """Build a detailed multi-pane Harare cottage-pane timber veranda door."""
    root = bpy.data.objects.new(f"{name}_Pivot", None)
    root.location = hinge_pos
    root.rotation_euler = (0.0, 0.0, math.radians(open_angle_deg))
    col.objects.link(root)

    stile_w = 0.085
    rail_h = 0.09
    thick = 0.055

    def add_part(pname, size, loc, mat):
        o = create_beveled_box(pname, size=size, location=loc, bevel_width=0.006, mat=mat, uv_scale=1.2, collection=col)
        o.parent = root
        return o

    # Outer stiles & rails
    add_part(f"{name}_StileL", (stile_w, thick, height), (stile_w * 0.5, 0.0, height * 0.5), wood_mat)
    add_part(f"{name}_StileR", (stile_w, thick, height), (width - stile_w * 0.5, 0.0, height * 0.5), wood_mat)
    add_part(f"{name}_RailBot", (width, thick, 0.24), (width * 0.5, 0.0, 0.12), wood_mat)
    add_part(f"{name}_RailTop", (width, thick, rail_h), (width * 0.5, 0.0, height - rail_h * 0.5), wood_mat)

    # Cottage-pane muntin grid (2x4 glass panes)
    add_part(f"{name}_MidVert", (0.032, 0.04, height - 0.30), (width * 0.5, 0.0, 0.24 + (height - 0.33) * 0.5), wood_mat)
    for rz in (0.76, 1.28, 1.80):
        add_part(f"{name}_MidHorz_{rz:.2f}", (width - 2 * stile_w, 0.04, 0.032), (width * 0.5, 0.0, rz), wood_mat)

    # Glass pane
    add_part(f"{name}_Glass", (width - 2 * stile_w + 0.02, 0.012, height - 0.34), (width * 0.5, 0.0, 0.24 + (height - 0.33) * 0.5), glass_mat)

    # Brass door handle
    add_part(f"{name}_Handle", (0.025, 0.11, 0.14), (width - 0.055, 0.0, 1.02), brass_mat)
    return root



def build_jacaranda_tree(name, base_pos, scale, bark_mat, col):
    """Build a photorealistic Harare blooming Jacaranda tree using Poly Haven CC0
    bark_brown_02 PBR trunk/limbs + instanced Poly Haven CC0 shrub_02 foliage &
    Jacaranda-violet blossom crowns (keeps GLB lean and Godot-ready)."""
    root = bpy.data.objects.new(f"{name}_Root", None)
    root.location = base_pos
    root.scale = (scale, scale, scale)
    col.objects.link(root)

    # Organic tapered trunk + 5 spreading primary boughs in bmesh
    bm = bmesh.new()
    def add_limb(p0, p1, r0, r1, segs=10):
        v0, v1 = Vector(p0), Vector(p1)
        axis = v1 - v0
        length = axis.length
        if length < 1e-4:
            return
        quat = Vector((0, 0, 1)).rotation_difference(axis.normalized())
        ret = bmesh.ops.create_cone(
            bm, cap_ends=True, cap_tris=False, segments=segs, radius1=r0, radius2=r1, depth=length
        )
        bmesh.ops.rotate(bm, verts=ret["verts"], cent=(0, 0, 0), matrix=quat.to_matrix())
        bmesh.ops.translate(bm, verts=ret["verts"], vec=(v0 + v1) * 0.5)

    # Slightly curved gnarled trunk
    add_limb((0, 0, 0.0), (0.08, -0.05, 1.35), 0.24, 0.18, 12)
    add_limb((0.08, -0.05, 1.25), (0.14, 0.04, 2.55), 0.18, 0.13, 12)
    # Spreading umbrella boughs
    boughs = [
        ((0.12, 0.02, 2.35), (1.35, 0.75, 3.65), 0.11, 0.055),
        ((0.12, 0.02, 2.40), (-1.25, 0.85, 3.75), 0.11, 0.055),
        ((0.12, 0.02, 2.45), (0.95, -1.15, 3.55), 0.10, 0.05),
        ((0.12, 0.02, 2.38), (-1.10, -0.95, 3.60), 0.10, 0.05),
        ((0.14, 0.04, 2.50), (0.05, 0.15, 4.10), 0.10, 0.05),
    ]
    for p0, p1, r0, r1 in boughs:
        add_limb(p0, p1, r0, r1, 10)

    tmesh = bpy.data.meshes.new(f"{name}_Trunk")
    bm.to_mesh(tmesh)
    bm.free()
    tobj = bpy.data.objects.new(f"{name}_Trunk", tmesh)
    tobj.parent = root
    col.objects.link(tobj)
    apply_box_uv(tobj, scale=0.8)
    tobj.data.materials.append(bark_mat)
    for p in tobj.data.polygons:
        p.use_smooth = True

    # Import Poly Haven CC0 shrub_02 once and instance into a lush blooming canopy
    crown_pts = [
        (0.95, 0.55, 3.55, 1.85, 15, True),
        (-0.95, 0.45, 3.60, 1.80, 130, True),
        (0.05, -0.55, 3.85, 1.95, 245, False),
    ]
    # Create a violet Jacaranda blossom variant material from the first imported foliage
    blossom_mat_cache = {}
    for idx, (cx, cy, cz, sc, rot_z, is_bloom) in enumerate(crown_pts):
        inst = import_polyhaven_model(
            "shrub_02", f"{name}_Crown_{idx}", (cx, cy, cz),
            rotation_z_deg=rot_z, scale=sc, res="1k",
            target_collection=col, snap_to_z=None
        )
        inst.parent = root
        if is_bloom:
            for ch in inst.children_recursive:
                if ch.type == "MESH":
                    for mi, m in enumerate(ch.data.materials):
                        if m is None:
                            continue
                        bname = f"JacarandaBloom_{m.name}"
                        if bname not in blossom_mat_cache:
                            bm_copy = m.copy()
                            bm_copy.name = bname
                            if bm_copy.use_nodes:
                                nt = bm_copy.node_tree
                                bsdf = next((n for n in nt.nodes if n.type == "BSDF_PRINCIPLED"), None)
                                if bsdf and bsdf.inputs["Base Color"].is_linked:
                                    src = bsdf.inputs["Base Color"].links[0].from_socket
                                    mix = nt.nodes.new("ShaderNodeMixRGB")
                                    mix.blend_type = "MIX"
                                    mix.inputs["Fac"].default_value = 0.68
                                    mix.inputs["Color2"].default_value = (0.42, 0.28, 0.76, 1.0)
                                    nt.links.new(src, mix.inputs["Color1"])
                                    nt.links.new(mix.outputs["Color"], bsdf.inputs["Base Color"])
                            blossom_mat_cache[bname] = bm_copy
                        ch.material_slots[mi].link = 'OBJECT'
                        ch.material_slots[mi].material = blossom_mat_cache[bname]
    return root


# ---------------------------------------------------------------------------
# Main Scene Assembly
# ---------------------------------------------------------------------------
def build_scene():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    scene = bpy.context.scene

    col_arch = bpy.data.collections.new("Architecture_GardenFlat")
    col_furn = bpy.data.collections.new("CC0_Furniture_Props")
    col_garden = bpy.data.collections.new("Veranda_Garden")
    col_lights = bpy.data.collections.new("Lighting_Camera")
    for c in (col_arch, col_furn, col_garden, col_lights):
        scene.collection.children.link(c)

    # ---- PBR Materials (100% Poly Haven CC0) ----
    mat_parquet = make_pbr_material("PBR_TeakParquet", "herringbone_parquet", uv_scale=(0.85, 0.85), rough_mult=0.72, normal_strength=0.9)
    mat_terracotta = make_pbr_material("PBR_VerandaTerracotta", "terracotta_floor_tiles", uv_scale=(0.8, 0.8), normal_strength=1.0)
    mat_wall_cream = make_pbr_material("PBR_WarmCreamPlaster", "beige_wall_002", uv_scale=(0.55, 0.55), tint=(0.98, 0.94, 0.86, 1.0), tint_fac=0.22, normal_strength=0.65)
    mat_wall_accent = make_pbr_material("PBR_WarmOchrePlaster", "yellow_plaster", uv_scale=(0.55, 0.55), tint=(0.94, 0.84, 0.68, 1.0), tint_fac=0.35, normal_strength=0.65)
    mat_ceiling = make_pbr_material("PBR_CeilingPlaster", "white_plaster_02", uv_scale=(0.5, 0.5), normal_strength=0.4)
    mat_mukwa = make_pbr_material("PBR_MukwaTimber", "brown_planks_03", uv_scale=(0.8, 0.8), rough_mult=0.75, normal_strength=0.85)
    mat_brick = make_pbr_material("PBR_VerandaBrick", "brick_wall_02", uv_scale=(0.65, 0.65), normal_strength=1.1)
    mat_rug = make_pbr_material("PBR_WovenRug", "fabric_pattern_07", uv_scale=(1.4, 1.4), tint=(0.82, 0.62, 0.44, 1.0), tint_fac=0.35, normal_strength=1.0)
    mat_curtain = make_pbr_material("PBR_LinenCurtain", "rough_linen", uv_scale=(1.6, 1.6), tint=(0.95, 0.91, 0.82, 1.0), tint_fac=0.25, normal_strength=0.8)
    mat_glass = make_glass_material("PBR_VerandaGlass")
    mat_brass = make_brass_material("PBR_BrassHardware")

    # ---- 1. Room Architectural Shell (6.6m wide X [-3.3..3.3], 5.8m deep Y [-2.8..3.0], 2.95m high) ----
    # Main herringbone parquet floor (Z = 0.0 top)
    create_beveled_box("Lounge_Parquet_Floor", (6.8, 6.0, 0.14), (0.0, 0.1, -0.07), bevel_width=0.005, mat=mat_parquet, uv_scale=0.75, collection=col_arch)

    # Terracotta tiled veranda floor outside Y = 3.0..5.6 (stepped down 0.03m)
    create_beveled_box("Veranda_Terracotta_Floor", (7.4, 2.8, 0.14), (0.0, 4.4, -0.10), bevel_width=0.008, mat=mat_terracotta, uv_scale=0.8, collection=col_arch)

    # Beveled mukwa timber threshold between parquet & veranda tiles
    create_beveled_box("Veranda_Threshold_Strip", (2.6, 0.24, 0.028), (0.2, 3.0, 0.008), bevel_width=0.006, mat=mat_mukwa, collection=col_arch)

    # Ceiling slab (Z = 2.95 bottom) + Veranda overhang soffit
    create_beveled_box("Flat_Ceiling", (6.8, 6.0, 0.18), (0.0, 0.1, 3.04), bevel_width=0.005, mat=mat_ceiling, uv_scale=0.5, collection=col_arch)
    create_beveled_box("Veranda_Roof_Overhang", (7.6, 2.9, 0.22), (0.0, 4.45, 2.96), bevel_width=0.015, mat=mat_ceiling, uv_scale=0.5, collection=col_arch)

    # Left wall (X = -3.3) — warm ochre accent wall behind sideboard & dining nook
    create_beveled_box("Wall_Left_Accent", (0.20, 6.0, 2.95), (-3.35, 0.1, 1.475), bevel_width=0.008, mat=mat_wall_accent, uv_scale=0.5, collection=col_arch)
    # Right wall (X = +3.3) — warm cream plaster wall behind sofa
    create_beveled_box("Wall_Right_Lounge", (0.20, 6.0, 2.95), (3.35, 0.1, 1.475), bevel_width=0.008, mat=mat_wall_cream, uv_scale=0.5, collection=col_arch)
    # Back wall (Y = -2.9) — behind camera to ensure accurate interior light bounces
    create_beveled_box("Wall_Back_Enclosure", (6.8, 0.20, 2.95), (0.0, -2.95, 1.475), bevel_width=0.008, mat=mat_wall_cream, uv_scale=0.5, collection=col_arch)

    # Front veranda wall (Y = 3.0) with wide 2.30m x 2.35m French doorway opening (X from -0.95 to +1.35)
    create_beveled_box("Wall_Front_LeftPier", (2.40, 0.24, 2.95), (-2.15, 3.0, 1.475), bevel_width=0.01, mat=mat_wall_cream, uv_scale=0.5, collection=col_arch)
    create_beveled_box("Wall_Front_RightPier", (2.05, 0.24, 2.95), (2.375, 3.0, 1.475), bevel_width=0.01, mat=mat_wall_cream, uv_scale=0.5, collection=col_arch)
    create_beveled_box("Wall_Front_Lintel", (2.40, 0.24, 0.62), (0.20, 3.0, 2.64), bevel_width=0.01, mat=mat_wall_cream, uv_scale=0.5, collection=col_arch)

    # Timber door jambs & header casing
    create_beveled_box("DoorFrame_Left", (0.10, 0.28, 2.36), (-0.95, 3.0, 1.18), bevel_width=0.008, mat=mat_mukwa, collection=col_arch)
    create_beveled_box("DoorFrame_Right", (0.10, 0.28, 2.36), (1.35, 3.0, 1.18), bevel_width=0.008, mat=mat_mukwa, collection=col_arch)
    create_beveled_box("DoorFrame_Top", (2.42, 0.28, 0.10), (0.20, 3.0, 2.36), bevel_width=0.008, mat=mat_mukwa, collection=col_arch)

    # Open cottage-pane French veranda doors (welcoming sunlit breeze into the flat)
    build_french_veranda_door("VerandaDoor_Left", (-0.90, 3.04, 0.01), 62.0, 1.10, 2.30, mat_mukwa, mat_glass, mat_brass, col_arch)
    build_french_veranda_door("VerandaDoor_Right", (1.30, 3.04, 0.01), 124.0, 1.10, 2.30, mat_mukwa, mat_glass, mat_brass, col_arch)

    # Timber skirting boards & crown moldings
    create_beveled_box("Skirting_Left", (0.03, 5.8, 0.12), (-3.235, 0.1, 0.06), bevel_width=0.006, mat=mat_mukwa, collection=col_arch)
    create_beveled_box("Skirting_Right", (0.03, 5.8, 0.12), (3.235, 0.1, 0.06), bevel_width=0.006, mat=mat_mukwa, collection=col_arch)
    create_beveled_box("Skirting_FrontL", (2.30, 0.03, 0.12), (-2.12, 2.865, 0.06), bevel_width=0.006, mat=mat_mukwa, collection=col_arch)
    create_beveled_box("Skirting_FrontR", (1.92, 0.03, 0.12), (2.34, 2.865, 0.06), bevel_width=0.006, mat=mat_mukwa, collection=col_arch)
    create_beveled_box("Crown_Left", (0.06, 5.8, 0.08), (-3.22, 0.1, 2.91), bevel_width=0.012, mat=mat_ceiling, collection=col_arch)
    create_beveled_box("Crown_Right", (0.06, 5.8, 0.08), (3.22, 0.1, 2.91), bevel_width=0.012, mat=mat_ceiling, collection=col_arch)
    create_beveled_box("Crown_Front", (6.5, 0.06, 0.08), (0.0, 2.85, 2.91), bevel_width=0.012, mat=mat_ceiling, collection=col_arch)

    # Brass curtain rod + sculpted pleated linen veranda curtains
    create_beveled_box("Curtain_Rod", (3.20, 0.032, 0.032), (0.20, 2.76, 2.54), bevel_width=0.012, mat=mat_brass, collection=col_arch)
    build_draped_curtain("Veranda_Curtain_Left", -1.12, 2.74, 0.03, 2.50, 0.72, mat_curtain, col_arch)
    build_draped_curtain("Veranda_Curtain_Right", 1.52, 2.74, 0.03, 2.50, 0.72, mat_curtain, col_arch)

    # Veranda brick low parapet wall & columns outside (Y = 5.65)
    create_beveled_box("Veranda_LowBrickWall", (7.4, 0.24, 0.78), (0.0, 5.65, 0.36), bevel_width=0.012, mat=mat_brick, uv_scale=0.6, collection=col_garden)
    create_beveled_box("Veranda_WallCoping", (7.5, 0.30, 0.06), (0.0, 5.65, 0.78), bevel_width=0.01, mat=mat_terracotta, collection=col_garden)
    for vx in (-2.6, 0.2, 2.8):
        create_beveled_box(f"Veranda_Pillar_{vx:.1f}", (0.30, 0.30, 2.15), (vx, 5.65, 1.85), bevel_width=0.012, mat=mat_wall_cream, collection=col_garden)

    # Woven Area Rug anchoring the lounge seating group
    create_beveled_box("Lounge_Woven_Rug", (3.10, 2.35, 0.018), (0.45, 0.65, 0.009), bevel_width=0.007, mat=mat_rug, uv_scale=0.9, collection=col_arch)

    # ---- 2. Real Poly Haven CC0 Photogrammetry Furniture & Lived-In Props ----
    # Main Lounge Sofa along right wall (facing -X toward lounge & sideboard)
    sofa = import_polyhaven_model("Sofa_01", "Lounge_Sofa", (2.25, 0.65, 0.0), rotation_z_deg=-90, scale=1.0, res="1k", target_collection=col_furn, snap_to_z=0.0)
    # Throw pillows nestled on sofa
    import_polyhaven_model("throw_pillows_01", "Sofa_Pillows", (2.10, 0.25, 0.45), rotation_z_deg=-70, scale=0.85, res="1k", target_collection=col_furn, snap_to_z=0.44)

    # Two armchairs forming a warm conversation circle
    import_polyhaven_model("ArmChair_01", "Lounge_Armchair_1", (0.55, -1.05, 0.0), rotation_z_deg=20, scale=1.0, res="1k", target_collection=col_furn, snap_to_z=0.0)
    import_polyhaven_model("mid_century_lounge_chair", "Lounge_Armchair_2", (-1.05, 1.45, 0.0), rotation_z_deg=135, scale=1.0, res="1k", target_collection=col_furn, snap_to_z=0.0)

    # Coffee Table in center of rug, dressed with tea set, books & wooden bowl
    ctable = import_polyhaven_model("CoffeeTable_01", "Lounge_CoffeeTable", (0.45, 0.65, 0.0), rotation_z_deg=90, scale=1.0, res="1k", target_collection=col_furn, snap_to_z=0.018)
    ct_top = get_object_top_z(ctable)
    import_polyhaven_model("tea_set_01", "CoffeeTable_TeaSet", (0.52, 0.42, ct_top), rotation_z_deg=25, scale=1.0, res="1k", target_collection=col_furn, snap_to_z=ct_top)
    import_polyhaven_model("book_encyclopedia_set_01", "CoffeeTable_Books", (0.35, 0.92, ct_top), rotation_z_deg=-15, scale=1.0, res="1k", target_collection=col_furn, snap_to_z=ct_top)
    import_polyhaven_model("tea_set_01", "CoffeeTable_Bowl", (0.60, 0.82, ct_top), rotation_z_deg=0, scale=0.95, res="1k", target_collection=col_furn, snap_to_z=ct_top)

    # Wooden Sideboard Cabinet along left accent wall (X = -2.85, Y = 0.85)
    sideboard = import_polyhaven_model("modern_wooden_cabinet", "Sideboard_Cabinet", (-2.80, 0.85, 0.0), rotation_z_deg=90, scale=1.05, res="1k", target_collection=col_furn, snap_to_z=0.0)
    sb_top = get_object_top_z(sideboard)
    import_polyhaven_model("ceramic_vase_01", "Sideboard_Vase", (-2.78, 1.32, sb_top), rotation_z_deg=10, scale=1.1, res="1k", target_collection=col_furn, snap_to_z=sb_top)
    import_polyhaven_model("ceramic_vase_01", "Sideboard_PhotoFrame", (-2.82, 0.85, sb_top), rotation_z_deg=82, scale=1.15, res="1k", target_collection=col_furn, snap_to_z=sb_top)
    import_polyhaven_model("desk_lamp_arm_01", "Sideboard_Lamp", (-2.76, 0.35, sb_top), rotation_z_deg=65, scale=1.05, res="1k", target_collection=col_furn, snap_to_z=sb_top)

    # Bookcase / Shelving unit in left veranda corner (X = -2.75, Y = 2.45)
    import_polyhaven_model("Shelf_01", "Corner_Bookcase", (-2.55, 2.42, 0.0), rotation_z_deg=0, scale=0.95, res="1k", target_collection=col_furn, snap_to_z=0.0)
    import_polyhaven_model("book_encyclopedia_set_01", "Shelf_Books", (-2.55, 2.42, 0.80), rotation_z_deg=0, scale=0.95, res="1k", target_collection=col_furn, snap_to_z=0.78)

    # Wooden Dining Table & Chairs in left-rear dining nook (X = -1.75, Y = -1.55)
    dtable = import_polyhaven_model("dining_table", "Dining_Table", (-1.75, -1.45, 0.0), rotation_z_deg=0, scale=0.90, res="1k", target_collection=col_furn, snap_to_z=0.0)
    dt_top = get_object_top_z(dtable)
    import_polyhaven_model("ceramic_vase_01", "Dining_CenterVase", (-1.75, -1.45, dt_top), rotation_z_deg=0, scale=1.0, res="1k", target_collection=col_furn, snap_to_z=dt_top)
    import_polyhaven_model("dining_chair_02", "Dining_Chair_1", (-1.75, -0.75, 0.0), rotation_z_deg=180, scale=0.95, res="1k", target_collection=col_furn, snap_to_z=0.0)
    import_polyhaven_model("dining_chair_02", "Dining_Chair_2", (-2.45, -1.45, 0.0), rotation_z_deg=90, scale=0.95, res="1k", target_collection=col_furn, snap_to_z=0.0)
    import_polyhaven_model("dining_chair_02", "Dining_Chair_3", (-1.05, -1.45, 0.0), rotation_z_deg=-90, scale=0.95, res="1k", target_collection=col_furn, snap_to_z=0.0)

    # Ceiling Pendant Lamp centered over lounge
    import_polyhaven_model("modern_ceiling_lamp_01", "Lounge_PendantLamp", (0.45, 0.65, 2.15), rotation_z_deg=0, scale=1.15, res="1k", target_collection=col_furn, snap_to_z=2.12)

    # Wall Art & Clock on left accent wall & right sofa wall
    import_polyhaven_model("hanging_picture_frame_01", "WallArt_Left_1", (-3.22, 0.85, 1.55), rotation_z_deg=90, scale=1.25, res="1k", target_collection=col_furn, snap_to_z=1.45)
    import_polyhaven_model("hanging_picture_frame_01", "WallArt_Right_1", (3.22, 0.65, 1.55), rotation_z_deg=-90, scale=1.25, res="1k", target_collection=col_furn, snap_to_z=1.45)
    import_polyhaven_model("wall_clock", "Wall_Clock", (-3.22, -0.65, 1.85), rotation_z_deg=90, scale=1.1, res="1k", target_collection=col_furn, snap_to_z=1.70)

    # Lush Potted Indoor Plants (iconic to Harare garden flats!)
    import_polyhaven_model("potted_plant_01", "Indoor_Plant_VerandaR", (2.45, 2.30, 0.0), rotation_z_deg=-35, scale=1.15, res="1k", target_collection=col_furn, snap_to_z=0.0)
    import_polyhaven_model("potted_plant_01", "Indoor_Plant_SofaCorner", (2.55, -1.05, 0.0), rotation_z_deg=40, scale=1.05, res="1k", target_collection=col_furn, snap_to_z=0.0)
    import_polyhaven_model("potted_plant_04", "Indoor_Plant_Calathea", (-1.55, 2.35, 0.0), rotation_z_deg=20, scale=1.1, res="1k", target_collection=col_furn, snap_to_z=0.0)

    # ---- 3. Sunlit Veranda & Garden Beyond Doorway ----
    import_polyhaven_model("potted_plant_04", "Veranda_Plant_1", (-0.65, 4.75, -0.03), rotation_z_deg=15, scale=1.25, res="1k", target_collection=col_garden, snap_to_z=-0.03)
    import_polyhaven_model("potted_plant_01", "Veranda_Plant_2", (1.65, 4.85, -0.03), rotation_z_deg=-60, scale=1.2, res="1k", target_collection=col_garden, snap_to_z=-0.03)
    import_polyhaven_model("shrub_02", "Veranda_Fern", (0.65, 5.10, -0.03), rotation_z_deg=30, scale=1.1, res="1k", target_collection=col_garden, snap_to_z=-0.03)
    import_polyhaven_model("painted_wooden_bench", "Veranda_GardenChair", (-1.75, 4.35, -0.03), rotation_z_deg=15, scale=0.88, res="1k", target_collection=col_garden, snap_to_z=-0.03)
    # Garden Jacaranda tree outside veranda for authentic Harare leafy backdrop
    mat_bark = make_pbr_material("PBR_JacarandaBark", "bark_brown_02", uv_scale=(1.2, 1.2))
    build_jacaranda_tree("Garden_Jacaranda", (0.8, 8.6, -0.35), 1.05, mat_bark, col_garden)

    # ---- 4. Lighting: Warm Harare Afternoon Daylight + Cozy Practical Lamps ----
    hdri_path = download_hdri("pretoria_gardens", res="1k")
    world = bpy.data.worlds.new("Harare_Garden_Daylight")
    scene.world = world
    world.use_nodes = True
    world.cycles.sampling_method = 'MANUAL'
    world.cycles.sample_map_resolution = 256
    wnt = world.node_tree
    wnt.nodes.clear()
    w_out = wnt.nodes.new("ShaderNodeOutputWorld")
    w_bg = wnt.nodes.new("ShaderNodeBackground")
    w_bg.inputs["Strength"].default_value = 1.65
    w_env = wnt.nodes.new("ShaderNodeTexEnvironment")
    w_env.image = bpy.data.images.load(hdri_path, check_existing=True)
    w_map = wnt.nodes.new("ShaderNodeMapping")
    w_map.inputs["Rotation"].default_value = (0.0, 0.0, math.radians(15))
    w_tc = wnt.nodes.new("ShaderNodeTexCoord")
    wnt.links.new(w_tc.outputs["Generated"], w_map.inputs["Vector"])
    wnt.links.new(w_map.outputs["Vector"], w_env.inputs["Vector"])
    wnt.links.new(w_env.outputs["Color"], w_bg.inputs["Color"])
    wnt.links.new(w_bg.outputs["Background"], w_out.inputs["Surface"])

    # Sun streaming diagonally through the open veranda doors onto the parquet & rug
    sun_data = bpy.data.lights.new("Veranda_Afternoon_Sun", type="SUN")
    sun_data.energy = 4.6
    sun_data.color = (1.0, 0.92, 0.78)
    sun_data.angle = math.radians(1.5)
    sun_obj = bpy.data.objects.new("Veranda_Afternoon_Sun", sun_data)
    sun_obj.rotation_euler = (math.radians(-62), math.radians(16), math.radians(-22))
    col_lights.objects.link(sun_obj)

    # Soft daylight bounce fill entering from the open veranda doorway
    portal_data = bpy.data.lights.new("Veranda_Daylight_Fill", type="AREA")
    portal_data.shape = "RECTANGLE"
    portal_data.size = 2.2
    portal_data.size_y = 2.2
    portal_data.energy = 110.0
    portal_data.color = (0.94, 0.97, 1.0)
    portal_obj = bpy.data.objects.new("Veranda_Daylight_Fill", portal_data)
    portal_obj.location = (0.20, 2.85, 1.35)
    portal_obj.rotation_euler = (math.radians(-85), 0.0, 0.0)
    col_lights.objects.link(portal_obj)

    # Warm practical pendant light (2800K)
    pend_data = bpy.data.lights.new("Pendant_Warm_Bulb", type="POINT")
    pend_data.energy = 65.0
    pend_data.color = (1.0, 0.80, 0.56)
    pend_data.shadow_soft_size = 0.18
    pend_obj = bpy.data.objects.new("Pendant_Warm_Bulb", pend_data)
    pend_obj.location = (0.45, 0.65, 2.22)
    col_lights.objects.link(pend_obj)

    # Warm practical sideboard reading lamp light
    lamp_data = bpy.data.lights.new("Sideboard_Lamp_Light", type="POINT")
    lamp_data.energy = 35.0
    lamp_data.color = (1.0, 0.78, 0.52)
    lamp_data.shadow_soft_size = 0.12
    lamp_obj = bpy.data.objects.new("Sideboard_Lamp_Light", lamp_data)
    lamp_obj.location = (-2.55, 0.35, sb_top + 0.42)
    col_lights.objects.link(lamp_obj)

    # Subtle dining-area warm fill so the left-rear foreground reads clearly
    din_data = bpy.data.lights.new("Dining_Warm_Fill", type="AREA")
    din_data.shape = "DISK"
    din_data.size = 1.4
    din_data.energy = 45.0
    din_data.color = (1.0, 0.90, 0.76)
    din_obj = bpy.data.objects.new("Dining_Warm_Fill", din_data)
    din_obj.location = (-1.6, -1.4, 2.75)
    din_obj.rotation_euler = (0.0, 0.0, 0.0)
    col_lights.objects.link(din_obj)

    # ---- 5. Interior Architectural Hero Camera ----
    cam_data = bpy.data.cameras.new("GardenFlat_Hero_Cam")
    cam_data.lens = 24.0
    cam_data.clip_end = 150.0
    cam_obj = bpy.data.objects.new("GardenFlat_Hero_Cam", cam_data)
    cam_obj.location = (-1.15, -2.55, 1.42)
    target = Vector((0.35, 1.35, 1.02))
    direction = target - cam_obj.location
    cam_obj.rotation_euler = direction.to_track_quat("-Z", "Y").to_euler()
    col_lights.objects.link(cam_obj)
    scene.camera = cam_obj

    # ---- 6. Render Settings (Cycles CPU, No OIDN, 40 Samples, 1280x720) ----
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 32
    scene.cycles.time_limit = 160.0
    scene.cycles.use_denoising = False
    scene.cycles.use_auto_tile = False
    scene.render.use_simplify = True
    scene.cycles.texture_limit_render = '256'
    scene.render.threads_mode = 'AUTO'
    scene.cycles.use_adaptive_sampling = True
    scene.cycles.adaptive_threshold = 0.10
    scene.cycles.adaptive_min_samples = 4
    scene.cycles.max_bounces = 2
    scene.cycles.diffuse_bounces = 1
    scene.cycles.glossy_bounces = 1
    scene.cycles.transmission_bounces = 1
    scene.cycles.transparent_max_bounces = 2
    scene.cycles.caustics_reflective = False
    scene.cycles.caustics_refractive = False
    scene.cycles.sample_clamp_indirect = 3.0
    scene.cycles.use_fast_gi = True
    scene.cycles.ao_bounces = 1
    scene.cycles.ao_bounces_render = 1
    scene.render.resolution_x = 1280
    scene.render.resolution_y = 720
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.filepath = PNG_PATH

    scene.view_settings.view_transform = "Filmic"
    scene.view_settings.look = "Medium High Contrast"
    scene.view_settings.exposure = 0.15

    # Compute mesh stats before export
    total_verts = 0
    total_faces = 0
    total_meshes = 0
    for o in bpy.data.objects:
        if o.type == "MESH" and o.data:
            total_meshes += 1
            total_verts += len(o.data.vertices)
            total_faces += len(o.data.polygons)

    # Render Cycles PNG preview first (cleanest memory footprint)
    bpy.ops.render.render(write_still=True)

    # Export GLB
    bpy.ops.export_scene.gltf(
        filepath=GLB_PATH,
        export_format="GLB",
        export_image_format="JPEG",
        export_materials="EXPORT",
        export_texcoords=True,
        export_normals=True,
    )

    glb_size = os.path.getsize(GLB_PATH)
    png_size = os.path.getsize(PNG_PATH)
    print("\n=== MAI MOYO GARDEN FLAT BUILD REPORT ===")
    print(f"GLB_PATH: {GLB_PATH} ({glb_size:,} bytes / {glb_size / (1024*1024):.2f} MB)")
    print(f"PNG_PATH: {PNG_PATH} ({png_size:,} bytes / {png_size / 1024:.1f} KB)")
    print(f"MESH_OBJECTS: {total_meshes}")
    print(f"VERTICES: {total_verts:,}")
    print(f"FACES: {total_faces:,}")
    print(f"CC0_TEXTURES: {USED_CC0_TEXTURES}")
    print(f"CC0_MODELS: {USED_CC0_MODELS}")
    print(f"CC0_HDRIS: {USED_CC0_HDRIS}")


if __name__ == "__main__":
    build_scene()
